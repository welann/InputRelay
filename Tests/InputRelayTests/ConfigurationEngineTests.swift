import Foundation
import GameController
import Testing
@testable import InputRelay

@MainActor
struct ConfigurationEngineTests {
    private final class Output {
        var events: [CGEvent] = []
        var cursor = CGPoint(x: 100, y: 100)
    }

    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func engine(manager: GamepadManager = GamepadManager(controllers: { [] }),
                        output: Output = Output()) -> ConfigurationEngine {
        ConfigurationEngine(gamepadManager: manager,
            mouseSimulator: MouseSimulator(cursorLocation: { output.cursor }, displayBounds: { [] },
                postEvent: { event in
                    output.events.append(event)
                    output.cursor = event.location
                }),
            keyboardSimulator: KeyboardSimulator(postEvent: { _ in }),
            store: ProfileStore(directory: directory), observeWorkspace: false)
    }

    private func cleanup() { try? FileManager.default.removeItem(at: directory) }
    private func url(_ profile: Profile) -> URL {
        directory.appendingPathComponent("\(profile.id.uuidString).json")
    }

    @Test func deletingActiveProfileDoesNotRecreateItEvenWithPendingEdits() throws {
        defer { cleanup() }
        let config = engine()
        let global = try #require(config.activeProfile)
        var custom = Profile(name: "A")
        config.saveProfile(custom)
        config.activateProfile(custom)
        config.toggleProfileLock()
        custom.name = "B"
        config.saveProfile(custom, deferred: true)
        #expect(config.deleteProfile(custom))
        #expect(!config.isProfileLocked)
        #expect(config.activeProfileID == global.id)
        config.loadProfiles()
        #expect(!config.profiles.contains { $0.id == custom.id })
        #expect(!FileManager.default.fileExists(atPath: url(custom).path))
        config.activateProfile(custom)
        #expect(config.activeProfileID == global.id)
    }

    @Test func deletingGlobalAndThenLastProfileSurvivesRestart() throws {
        defer { cleanup() }
        let config = engine()
        let global = try #require(config.activeProfile)
        config.deleteProfile(global)
        #expect(config.activeProfile == nil)
        let browser = try #require(config.profiles.first)
        config.activateProfile(browser)
        #expect(!FileManager.default.fileExists(atPath: url(global).path))
        config.deleteProfile(browser)
        #expect(engine().profiles.isEmpty)
    }

    @Test func legacyGlobalSurvivesRenameAndDelayedSave() throws {
        defer { cleanup() }
        let config = engine()
        var profile = try #require(config.activeProfile)
        var json = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url(profile))) as? [String: Any])
        json["isGlobal"] = nil
        json["isActive"] = false
        try JSONSerialization.data(withJSONObject: json).write(to: url(profile))
        config.loadProfiles()
        profile = try #require(config.activeProfile)
        #expect(profile.isGlobal)
        let previous = try Data(contentsOf: url(profile))
        profile.name = "我的桌面"
        config.saveProfile(profile, deferred: true)
        profile.stickSettings.sensitivity = 2
        config.saveProfile(profile, deferred: true)
        #expect(try Data(contentsOf: url(profile)) == previous)
        config.prepareForTermination()
        let restored = try #require(engine().activeProfile)
        #expect(restored.name == "我的桌面")
        #expect(restored.stickSettings.sensitivity == 2)
        #expect(restored.isGlobal)
    }

    @Test func appSwitchesDoNotWriteAndLockTracksLatestApplication() throws {
        defer { cleanup() }
        let config = engine()
        let initial = try #require(config.activeProfile)
        let snapshot = try config.profiles.map { try Data(contentsOf: url($0)) }
        config.toggleProfileLock()
        config.handleAppSwitch(bundleID: "com.apple.Safari", appName: "Safari")
        #expect(config.activeProfileID == initial.id)
        config.toggleProfileLock()
        #expect(config.activeProfile?.name == "浏览器专用")
        config.handleAppSwitch(bundleID: "com.apple.finder", appName: "Finder")
        #expect(config.activeProfileID == initial.id)
        let after = try config.profiles.map { try Data(contentsOf: url($0)) }
        #expect(snapshot == after)
    }

    @Test func exactNamesAndTieBreakersSurviveReload() throws {
        defer { cleanup() }
        let config = engine()
        let broad = Profile(name: "broad", appRules: [.appName("Foo")])
        let first = Profile(id: try #require(UUID(uuidString: "FFFFFFFF-FFFF-4FFF-8FFF-FFFFFFFFFFFF")),
                            name: "first", appRules: [.appName("foobar")])
        let second = Profile(id: try #require(UUID(uuidString: "00000000-0000-4000-8000-000000000000")),
                             name: "second", appRules: [.appName("FooBar")])
        for profile in [broad, first, second] { config.saveProfile(profile) }
        config.handleAppSwitch(bundleID: "", appName: "FooBar")
        #expect(config.activeProfileID == second.id)
        config.loadProfiles()
        #expect(config.activeProfileID == second.id)
    }

    @Test func duplicateIsIndependentAndDoesNotCompeteForApps() throws {
        defer { cleanup() }
        let config = engine()
        let original = try #require(config.profiles.first { !$0.isGlobal })
        let copy = try #require(config.duplicateProfile(original))
        #expect(copy.id != original.id)
        #expect(!copy.isGlobal && copy.appRules.isEmpty)
        #expect(config.activeProfileID != copy.id)
        #expect(copy.mappings.map(\.action) == original.mappings.map(\.action))
        #expect(Set(copy.mappings.map(\.id)).isDisjoint(with: original.mappings.map(\.id)))
        #expect(config.duplicateProfile(original)?.name != copy.name)
    }

    @Test func corruptFilesArePreservedWithoutCreatingNewDefaults() throws {
        defer { cleanup() }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("broken.json")
        let broken = Data("{".utf8)
        try broken.write(to: file)
        let config = engine()
        #expect(config.profiles.isEmpty)
        #expect(config.message?.contains("broken.json") == true)
        #expect(try Data(contentsOf: file) == broken)
    }

    @Test func failedSaveAndDeleteDoNotChangeLoadedProfiles() throws {
        defer { cleanup() }
        let config = engine()
        var edited = try #require(config.activeProfile)
        let original = edited.name
        edited.name = "未保存"
        try FileManager.default.removeItem(at: directory)
        #expect(!config.saveProfile(edited))
        #expect(config.activeProfile?.name == original)
        #expect(!config.deleteProfile(edited))
        #expect(config.message != nil)
        #expect(config.activeProfileID == edited.id)
    }

    @Test func dragReleasesExactlyOnceAcrossLifecycleChanges() throws {
        defer { cleanup() }
        let controller = GCController.withExtendedGamepad()
        let pad = try #require(controller.extendedGamepad)
        var devices = [controller]
        let manager = GamepadManager(controllers: { devices })
        let output = Output()
        let config = engine(manager: manager, output: output)
        let other = try #require(config.activeProfile)
        let drag = Profile(name: "拖拽", mappings: [ButtonMapping(button: .buttonA, action: .mouseAction(.leftDrag))])
        config.saveProfile(drag)
        for reason in ["release", "pause", "disconnect", "capture", "switch", "edit", "quit"] {
            output.events.removeAll()
            devices = [controller]
            manager.refreshControllers()
            config.saveProfile(drag)
            config.activateProfile(drag)
            config.isEnabled = true
            manager.isCapturingInput = false
            pad.buttonA.setValue(1)
            manager.sampleInput(advanceSticks: false)
            pad.leftThumbstick.setValueForXAxis(1, yAxis: 0)
            manager.sampleInput(timestamp: 1)
            pad.leftThumbstick.setValueForXAxis(0, yAxis: 0)
            manager.sampleInput(advanceSticks: false)
            #expect(output.events.map(\.type) == [.leftMouseDown, .leftMouseDragged])
            switch reason {
            case "pause": config.isEnabled = false
            case "disconnect": devices = []; manager.refreshControllers()
            case "capture": manager.isCapturingInput = true
            case "switch": config.activateProfile(other)
            case "edit":
                var edit = drag
                edit.mappings.removeAll()
                config.saveProfile(edit)
            case "quit": config.prepareForTermination()
            default: pad.buttonA.setValue(0); manager.sampleInput(advanceSticks: false)
            }
            #expect(output.events.map(\.type) == [.leftMouseDown, .leftMouseDragged, .leftMouseUp])
            #expect(output.events.last?.location == output.events.first { $0.type == .leftMouseDragged }?.location)
            pad.buttonA.setValue(0)
            manager.sampleInput(advanceSticks: false)
            #expect(output.events.count == 3)
        }
    }
}
