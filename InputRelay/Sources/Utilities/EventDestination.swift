import AppKit
import ApplicationServices

/// 先确定系统允许的发送范围，再构造一组事件。限制模式绝不重试全局 HID。
enum EventDestination: Equatable {
    case blocked
    case system
    case application(pid_t)

    // 允许用旧 SDK 构建。只解析 macOS 27.3 中 AXUIElement.h 公开的两个常量。
    private static func publicAXString(_ symbol: String) -> String? {
        guard let framework = CFBundleGetBundleWithIdentifier("com.apple.HIServices" as CFString),
              let address = CFBundleGetDataPointerForName(framework, symbol as CFString) else { return nil }
        return address.load(as: Unmanaged<CFString>.self).takeUnretainedValue() as String
    }

    static let targetKey = publicAXString("kAXTrustedCheckOptionTargetBundleIdentifier")
    static let allApplications = publicAXString("kAXTrustedCheckTargetAllApplications")

    static func isAllowed(_ bundleID: String) -> Bool {
        guard let targetKey else { return false }
        return AXIsProcessTrustedWithOptions([targetKey: bundleID] as CFDictionary)
    }

    static func hasGlobalAccess() -> Bool {
        guard CGPreflightPostEventAccess() else { return false }
        if #available(macOS 27.3, *) {
            guard let allApplications else { return false }
            return isAllowed(allApplications)
        }
        return true
    }

    static func resolve(global: Bool, pid: pid_t?, bundleID: String?, allowed: (String) -> Bool) -> Self {
        if global { return .system }
        guard let pid, pid > 0, let bundleID, !bundleID.isEmpty, allowed(bundleID) else { return .blocked }
        return .application(pid)
    }

    static func current() -> Self {
        if hasGlobalAccess() { return .system }
        guard #available(macOS 27.3, *), let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return .blocked }
        return resolve(global: false, pid: app.processIdentifier, bundleID: app.bundleIdentifier, allowed: isAllowed)
    }

    func send(_ event: CGEvent) {
        switch self {
        case .blocked:
            return
        case .system:
            event.post(tap: .cghidEventTap)
        case .application(let pid):
            switch event.type {
            case .keyDown, .keyUp, .flagsChanged:
                // 按下和松开投递到同一进程，期间切换窗口也不发送到新前台。
                event.postToPid(pid)
            default:
                // 指针位置由 WindowServer 管理，由系统按会话中的实际目标执行权限检查。
                guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
                    // 点击或拖拽中途切换应用，只将收尾事件交回原目标。
                    if [.leftMouseUp, .rightMouseUp, .otherMouseUp].contains(event.type) {
                        event.postToPid(pid)
                    }
                    return
                }
                event.post(tap: .cgSessionEventTap)
            }
        }
    }
}
