import Carbon
import Foundation

enum DefaultProfiles {
    enum Preset: String {
        case browser
        case videoPlayer = "video-player"
    }

    static func makeGlobal() -> Profile {
        Profile(
            name: "全局配置",
            mappings: [
                key(.buttonA, kVK_Return), key(.buttonB, kVK_Escape),
                key(.leftShoulder, kVK_ANSI_LeftBracket, .command),
                key(.rightShoulder, kVK_ANSI_RightBracket, .command),
                ButtonMapping(button: .leftTrigger, action: .mouseAction(.leftClick)),
                ButtonMapping(button: .rightTrigger, action: .mouseAction(.rightClick)),
                key(.dpadUp, kVK_UpArrow), key(.dpadDown, kVK_DownArrow),
                key(.dpadLeft, kVK_LeftArrow), key(.dpadRight, kVK_RightArrow)
            ],
            isGlobal: true
        )
    }

    static func make() -> [Profile] {
        let global = makeGlobal()
        do {
            return [global, try load(.browser)]
        } catch {
            // 资源缺失时仍然提供完整的全局控制，避免阻止首次启动。
            print("无法加载浏览器预设：\(error)")
            return [global]
        }
    }

    static func load(_ preset: Preset, excludingRulesIn existing: [Profile] = []) throws -> Profile {
        guard let url = presetBundle?.url(forResource: preset.rawValue, withExtension: "json") else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        let template = try JSONDecoder().decode(Profile.self, from: Data(contentsOf: url))
        // 相同模板可以多次使用，配置和映射都需要独立标识。
        return Profile(
            name: template.name,
            mappings: template.mappings.map {
                ButtonMapping(button: $0.button, action: $0.action, enabled: $0.enabled)
            },
            appRules: template.appRules.filter { rule in
                !existing.contains { $0.appRules.contains(where: { $0.isEquivalent(to: rule) }) }
            },
            stickSettings: template.stickSettings,
            isGlobal: false
        )
    }

    private static var presetBundle: Bundle? {
        // build.sh 将 SwiftPM 资源放在 Contents/Resources 内。直接使用
        // Bundle.module 会让部分 SwiftPM 版本在找不到编译时目录时退出。
        let main = Bundle.main
        if main.bundleURL.pathExtension == "app" || main.executableURL?.lastPathComponent == "InputRelay" {
            guard let resources = main.resourceURL else { return nil }
            return Bundle(url: resources.appendingPathComponent("InputRelay_InputRelay.bundle"))
        }
        return .module
    }

    private static func key(_ button: GamepadButton, _ code: Int,
                            _ modifiers: KeyboardShortcut.ModifierFlags = []) -> ButtonMapping {
        ButtonMapping(button: button, action: .keyboardShortcut(.init(keyCode: code, modifiers: modifiers)))
    }
}
