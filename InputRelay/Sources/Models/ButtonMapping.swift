import Foundation
import Carbon

/// 映射动作类型
enum MappingAction: Codable, Equatable {
    case keyboardShortcut(KeyboardShortcut)
    case mouseAction(MouseAction)
    case customScript(String)
    case mouseMovement(axis: MouseAxis, sensitivity: Float)
    
    enum MouseAxis: String, Codable {
        case horizontal
        case vertical
    }

    var displayName: String {
        switch self {
        case .keyboardShortcut(let shortcut): return shortcut.displayString
        case .mouseAction(let action): return action.displayName
        case .customScript(let script): return "脚本: \(script.prefix(30))"
        case .mouseMovement(let axis, _): return "鼠标\(axis == .horizontal ? "水平" : "垂直")移动"
        }
    }
}

/// 鼠标动作
enum MouseAction: String, Codable, CaseIterable {
    case leftClick = "Left Click"
    case leftDrag = "Left Drag"
    case rightClick = "Right Click"
    case middleClick = "Middle Click"
    case scrollUp = "Scroll Up"
    case scrollDown = "Scroll Down"

    var displayName: String {
        switch self {
        case .leftClick: "左键单击"
        case .leftDrag: "按住左键拖拽"
        case .rightClick: "右键单击"
        case .middleClick: "中键单击"
        case .scrollUp: "向上滚动"
        case .scrollDown: "向下滚动"
        }
    }
}

/// 单个按键的映射配置
struct ButtonMapping: Codable, Identifiable {
    let id: UUID
    let button: GamepadButton
    var action: MappingAction
    var enabled: Bool
    
    init(id: UUID = UUID(), button: GamepadButton, action: MappingAction, enabled: Bool = true) {
        self.id = id
        self.button = button
        self.action = action
        self.enabled = enabled
    }
}
