import Combine
import Foundation
import AppKit
import CoreGraphics

/// 鼠标模拟器 - 负责模拟鼠标移动和点击
class MouseSimulator {
    private var currentPosition: CGPoint = .zero
    private let cursorLocation: () -> CGPoint?
    private let displayBounds: () -> [CGRect]
    private let postEvent: (CGEvent) -> Void
    private let postSequence: ([CGEvent], Int) -> Void
    private var screenObservation: AnyCancellable?
    private var cachedDisplayBounds: [CGRect]
    private var displayBoundsDirty = false
    private var movementRemainder = CGPoint.zero
    private var scrollRemainder: Double = 0
    private let dragSender: () -> (CGEvent) -> Void
    private var dragRelease: (up: CGEvent, send: (CGEvent) -> Void)?
    
    init(
        cursorLocation: @escaping () -> CGPoint? = { CGEvent(source: nil)?.location },
        displayBounds: @escaping () -> [CGRect] = { DesktopGeometry.activeDisplayBounds() },
        postEvent: ((CGEvent) -> Void)? = nil
    ) {
        self.cursorLocation = cursorLocation
        self.displayBounds = displayBounds
        self.cachedDisplayBounds = displayBounds()
        self.postEvent = postEvent ?? { EventDestination.current().send($0) }
        self.postSequence = postEvent.map { sink in { events, _ in events.forEach(sink) } }
            ?? { InputEventSequence.post($0, pauseBefore: $1) }
        self.dragSender = {
            if let postEvent { return postEvent }
            let destination = EventDestination.current()
            return { InputEventSequence.post([$0], pauseBefore: 1, emit: destination.send) }
        }
        currentPosition = cursorLocation() ?? .zero
        screenObservation = NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.invalidateDisplayBounds() }
    }

    func invalidateDisplayBounds() { displayBoundsDirty = true }

    func resetMotion() {
        movementRemainder = .zero
        scrollRemainder = 0
    }
    
    /// 移动鼠标（相对移动）
    func moveMouse(dx: CGFloat, dy: CGFloat) {
        // 系统光标位置可能被取整；累积不足一个坐标单位的位移，避免低速输入丢失。
        let totalX = dx + movementRemainder.x
        let totalY = dy + movementRemainder.y
        let stepX = totalX.rounded(.towardZero)
        let stepY = totalY.rounded(.towardZero)
        movementRemainder = CGPoint(x: totalX - stepX, y: totalY - stepY)
        guard stepX != 0 || stepY != 0 else { return }
        let origin = cursorLocation() ?? currentPosition
        let proposed = CGPoint(x: origin.x + stepX, y: origin.y + stepY)
        if displayBoundsDirty {
            cachedDisplayBounds = displayBounds()
            displayBoundsDirty = false
        }
        currentPosition = DesktopGeometry.constrain(proposed, to: cachedDisplayBounds)
        
        // 创建鼠标移动事件
        if let event = CGEvent(mouseEventSource: nil,
                              mouseType: dragRelease == nil ? .mouseMoved : .leftMouseDragged,
                              mouseCursorPosition: currentPosition,
                              mouseButton: .left) {
            if let dragRelease {
                dragRelease.send(event)
            } else {
                postEvent(event)
            }
        }
    }

    // 与点击共用串行队列，避免前一次点击的抬起事件中断本次拖拽。
    func beginDrag() {
        let point = cursorLocation() ?? currentPosition
        guard dragRelease == nil,
              let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown,
                                 mouseCursorPosition: point, mouseButton: .left),
              let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp,
                               mouseCursorPosition: point, mouseButton: .left) else { return }
        let send = dragSender()
        dragRelease = (up, send)
        send(down)
    }

    func endDrag() {
        guard let (up, send) = dragRelease else { return }
        dragRelease = nil
        up.location = cursorLocation() ?? currentPosition
        up.timestamp = DispatchTime.now().uptimeNanoseconds
        send(up)
    }
    
    /// 模拟鼠标点击
    func click(_ button: CGMouseButton, at position: CGPoint? = nil) {
        guard button != .left || dragRelease == nil else { return }
        let pos = position ?? cursorLocation() ?? currentPosition
        currentPosition = pos
        
        let downType: CGEventType
        let upType: CGEventType
        
        switch button {
        case .left:
            downType = .leftMouseDown
            upType = .leftMouseUp
        case .right:
            downType = .rightMouseDown
            upType = .rightMouseUp
        case .center:
            downType = .otherMouseDown
            upType = .otherMouseUp
        @unknown default:
            return
        }
        
        // Create the pair before posting so allocation failure cannot leave a held button.
        guard let down = CGEvent(mouseEventSource: nil, mouseType: downType,
                                 mouseCursorPosition: pos, mouseButton: button),
              let up = CGEvent(mouseEventSource: nil, mouseType: upType,
                               mouseCursorPosition: pos, mouseButton: button) else { return }
        postSequence([down, up], 1)
    }
    
    /// 模拟滚轮滚动
    /// - Parameter deltaY: 滚动量，正数向上、负数向下（单位：像素）
    func scroll(deltaY: Double) {
        guard deltaY.isFinite else { return }
        if deltaY == 0 {
            scrollRemainder = 0
            return
        }
        if scrollRemainder * deltaY < 0 { scrollRemainder = 0 }
        let total = deltaY + scrollRemainder
        let pixels = total.rounded(.towardZero)
        scrollRemainder = total - pixels
        guard pixels != 0 else { return }
        if let event = CGEvent(scrollWheelEvent2Source: nil,
                              units: .pixel,
                              wheelCount: 1,
                              wheel1: Int32(clamping: Int64(pixels)),
                              wheel2: 0,
                              wheel3: 0) {
            event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            postEvent(event)
        }
    }
    
    /// 每个摇杆独立应用死区和曲线，再按帧合并。回中的摇杆不能清空另一侧的亚像素位移。
    func handleStickFrame(left: SIMD2<Float>, right: SIMD2<Float>, settings: StickSettings, elapsed: TimeInterval) {
        func pointer(_ axes: SIMD2<Float>, _ mode: StickSettings.StickMode) -> SIMD2<Float> {
            guard mode == .mouse else { return .zero }
            // GameController 向上为正，Quartz 光标向下为正。
            return pointerVector(SIMD2(axes.x, -axes.y), deadzone: settings.deadzone, curve: settings.accelerationCurve)
        }
        func wheel(_ axes: SIMD2<Float>, _ mode: StickSettings.StickMode) -> Float {
            mode == .scroll ? CurveCalculator.applyDeadzone(axes.y, deadzone: settings.deadzone) : 0
        }

        let lhs = pointer(left, settings.leftStickMode)
        let rhs = pointer(right, settings.rightStickMode)
        let distance = 600 * elapsed * Double(settings.sensitivity)
        moveSticks(lhs, rhs, distance: distance)
        let amount = wheel(left, settings.leftStickMode) + wheel(right, settings.rightStickMode)
        scroll(deltaY: Double(amount) * distance)
    }

    /// 单摇杆入口使用光标坐标。
    func handleStickInput(x: Float, y: Float, sensitivity: Float, curve: StickSettings.AccelerationCurve, deadzone: Float, elapsed: TimeInterval = 1.0 / 60.0) {
        let vector = pointerVector(SIMD2(x, y), deadzone: deadzone, curve: curve)
        moveSticks(vector, .zero, distance: 600 * elapsed * Double(sensitivity))
    }

    private func pointerVector(_ axes: SIMD2<Float>, deadzone: Float, curve: StickSettings.AccelerationCurve) -> SIMD2<Float> {
        let magnitude = sqrt(axes.x * axes.x + axes.y * axes.y)
        guard magnitude > deadzone, magnitude > 0, deadzone < 1 else { return .zero }
        let adjusted = CurveCalculator.applyDeadzone(min(magnitude, 1), deadzone: deadzone)
        return (axes / magnitude) * curve.apply(adjusted)
    }

    private func moveSticks(_ left: SIMD2<Float>, _ right: SIMD2<Float>, distance: Double) {
        guard left != .zero || right != .zero else {
            movementRemainder = .zero
            return
        }
        let vector = left + right
        moveMouse(dx: CGFloat(Double(vector.x) * distance), dy: CGFloat(Double(vector.y) * distance))
    }
}
