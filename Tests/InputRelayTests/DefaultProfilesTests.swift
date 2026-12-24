import Carbon
import Foundation
import Testing
@testable import InputRelay

struct DefaultProfilesTests {
    @Test func firstLaunchCreatesOnlyGlobalAndBrowserWithFreshIDs() throws {
        let profiles = DefaultProfiles.make()
        let next = DefaultProfiles.make()
        #expect(profiles.map(\.name) == ["全局配置", "浏览器专用"])
        #expect(profiles.map(\.isGlobal) == [true, false])
        #expect(Set(profiles.map(\.id)).isDisjoint(with: next.map(\.id)))
        let ids = profiles.flatMap(\.mappings).map(\.id)
        #expect(Set(ids).count == 18)
        #expect(Set(ids).isDisjoint(with: next.flatMap(\.mappings).map(\.id)))

        let global = try #require(profiles.first)
        #expect(global.appRules.isEmpty)
        #expect(global.mappings.count == 10)
        #expect(global.mappings.first { $0.button == .buttonB }?.action ==
                .keyboardShortcut(.init(keyCode: kVK_Escape, modifiers: [])))
        #expect(global.mappings.first { $0.button == .dpadUp }?.action ==
                .keyboardShortcut(.init(keyCode: kVK_UpArrow, modifiers: [])))
    }

    @Test func browserPresetMatchesPublishedBindings() throws {
        let browser = try DefaultProfiles.load(.browser)
        #expect(browser.matches(bundleID: "com.apple.Safari", appName: "Safari"))
        #expect(browser.matches(bundleID: "com.google.Chrome", appName: "Google Chrome"))
        #expect(browser.matches(bundleID: "org.mozilla.firefox", appName: "Firefox"))
        #expect(browser.stickSettings.rightStickMode == .scroll)
        #expect(browser.mappings.count == 8)
        #expect(browser.mappings.allSatisfy { $0.enabled })
        #expect(browser.mappings.first { $0.button == .buttonA }?.action ==
                .keyboardShortcut(.init(keyCode: kVK_Return, modifiers: [])))
        let keys: [(GamepadButton, Int)] = [
            (.buttonB, kVK_ANSI_W), (.buttonX, kVK_ANSI_T), (.buttonY, kVK_ANSI_R),
            (.leftShoulder, kVK_ANSI_LeftBracket), (.rightShoulder, kVK_ANSI_RightBracket)
        ]
        for (button, code) in keys {
            #expect(browser.mappings.first { $0.button == button }?.action ==
                    .keyboardShortcut(.init(keyCode: code, modifiers: .command)))
        }
        #expect(browser.mappings.first { $0.button == .leftTrigger }?.action == .mouseAction(.leftClick))
        #expect(browser.mappings.first { $0.button == .rightTrigger }?.action == .mouseAction(.rightClick))
    }

    @Test func videoPresetCanBeInstantiatedSeparately() throws {
        let video = try DefaultProfiles.load(.videoPlayer)
        #expect(!video.isGlobal)
        #expect(video.matches(bundleID: "com.colliderli.iina", appName: "IINA"))
        #expect(video.stickSettings.rightStickMode == .disabled)
        #expect(video.mappings.count == 6)
        #expect(video.mappings.first { $0.button == .buttonA }?.action ==
                .keyboardShortcut(.init(keyCode: kVK_Space, modifiers: [])))
    }

    @Test func existingRulesStayWithOriginalProfile() throws {
        let existing = Profile(name: "电影", appRules: [.appName(" iina "), .bundleID("ORG.VIDEOLAN.VLC")])
        let video = try DefaultProfiles.load(.videoPlayer, excludingRulesIn: [existing])
        #expect(video.appRules.count == 4)
        #expect(!video.appRules.contains { $0.isEquivalent(to: .appName("IINA")) })
        #expect(!video.appRules.contains { $0.isEquivalent(to: .bundleID("org.videolan.vlc")) })
        let browser = try DefaultProfiles.load(.browser, excludingRulesIn: DefaultProfiles.make())
        #expect(browser.appRules.isEmpty)
        #expect(browser.mappings.count == 8)
    }
}
