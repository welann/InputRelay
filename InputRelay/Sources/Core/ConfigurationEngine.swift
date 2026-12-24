import AppKit
import Combine
import Foundation

@MainActor
final class ConfigurationEngine: ObservableObject {
    @Published private(set) var profiles: [Profile] = []
    @Published private(set) var activeProfileID: UUID?
    @Published private(set) var isProfileLocked = false
    @Published var message: String?
    @Published var isEnabled = true {
        didSet {
            if !isEnabled { releaseDrag() }
            updateMotionConfiguration()
        }
    }

    var activeProfile: Profile? { profiles.first { $0.id == activeProfileID } }
    private let store: ProfileStore
    private let gamepadManager: GamepadManager
    private let mouseSimulator: MouseSimulator
    private let keyboardSimulator: KeyboardSimulator
    private var workspaceObserver: AnyCancellable?
    private var draggingButton: GamepadButton?
    private var pendingSaves = Set<UUID>()
    private var saveTask: Task<Void, Never>?
    private var currentApp: (bundleID: String, name: String)?

    init(gamepadManager: GamepadManager, mouseSimulator: MouseSimulator, keyboardSimulator: KeyboardSimulator,
         store: ProfileStore = ProfileStore(), observeWorkspace: Bool = true) {
        self.gamepadManager = gamepadManager
        self.mouseSimulator = mouseSimulator
        self.keyboardSimulator = keyboardSimulator
        self.store = store
        setupGamepadHandler()
        loadProfiles()
        if observeWorkspace {
            workspaceObserver = NSWorkspace.shared.notificationCenter
                .publisher(for: NSWorkspace.didActivateApplicationNotification)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] notification in
                    guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                    self?.handleAppSwitch(bundleID: app.bundleIdentifier ?? "", appName: app.localizedName ?? "")
                }
            if let app = NSWorkspace.shared.frontmostApplication {
                handleAppSwitch(bundleID: app.bundleIdentifier ?? "", appName: app.localizedName ?? "")
            }
        }
    }

    // MARK: - Profiles

    func loadProfiles() {
        guard flushPendingSaves() else { return }
        do {
            let result = try store.load()
            releaseDrag()
            profiles = result.profiles
            message = result.warnings.isEmpty ? nil : result.warnings.joined(separator: "\n")
            if activeProfile == nil { isProfileLocked = false }
            if !isProfileLocked { matchCurrentApp() }
            updateMotionConfiguration()
        } catch {
            message = "无法打开配置目录。\(error.localizedDescription)"
        }
    }

    @discardableResult
    func saveProfile(_ profile: Profile, deferred: Bool = false) -> Bool {
        let index = profiles.firstIndex { $0.id == profile.id }
        if deferred, index != nil {
            // 拖动和输入时立即预览，多次编辑只落盘最后一次。
            pendingSaves.insert(profile.id)
            saveTask?.cancel()
            saveTask = Task { [weak self] in
                do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
                self?.flushPendingSaves()
            }
        } else {
            guard write(profile) else { return false }
        }
        if let index {
            profiles[index] = profile
        } else {
            profiles.append(profile)
        }
        if activeProfileID == profile.id {
            if let button = draggingButton, !profile.mappings.contains(where: {
                $0.button == button && $0.enabled && $0.action == .mouseAction(.leftDrag)
            }) { releaseDrag() }
            updateMotionConfiguration()
        }
        return true
    }

    private func write(_ profile: Profile) -> Bool {
        do {
            try store.save(profile)
            pendingSaves.remove(profile.id)
            return true
        } catch {
            message = "未能保存「\(profile.name)」。\(error.localizedDescription)"
            return false
        }
    }

    @discardableResult
    func flushPendingSaves() -> Bool {
        saveTask?.cancel()
        saveTask = nil
        for profile in profiles where pendingSaves.contains(profile.id) { _ = write(profile) }
        return pendingSaves.isEmpty
    }

    func duplicateProfile(_ profile: Profile) -> Profile? {
        let base = profile.name + " 副本"
        var name = base
        var suffix = 2
        while profiles.contains(where: { $0.name == name }) {
            name = "\(base) \(suffix)"
            suffix += 1
        }
        let copy = Profile(name: name, mappings: profile.mappings.map {
            ButtonMapping(button: $0.button, action: $0.action, enabled: $0.enabled)
        }, stickSettings: profile.stickSettings, isGlobal: false)
        return saveProfile(copy) ? copy : nil
    }

    @discardableResult
    func deleteProfile(_ profile: Profile) -> Bool {
        do {
            try store.delete(profile)
        } catch {
            message = "未能删除「\(profile.name)」。\(error.localizedDescription)"
            return false
        }
        pendingSaves.remove(profile.id)
        profiles.removeAll { $0.id == profile.id }
        if activeProfileID == profile.id {
            isProfileLocked = false
            matchCurrentApp()
        }
        return true
    }

    func activateProfile(_ profile: Profile) {
        guard profiles.contains(where: { $0.id == profile.id }) else { return }
        select(profile.id)
    }

    private func select(_ id: UUID?) {
        guard activeProfileID != id else { return }
        releaseDrag()
        activeProfileID = id
        updateMotionConfiguration()
    }

    func toggleProfileLock() {
        guard activeProfile != nil else { return }
        isProfileLocked.toggle()
        if !isProfileLocked { matchCurrentApp() }
    }

    func handleAppSwitch(bundleID: String, appName: String) {
        currentApp = (bundleID, appName)
        if !isProfileLocked { matchCurrentApp() }
    }

    private func matchCurrentApp() {
        let match = Profile.preferredProfile(in: profiles, bundleID: currentApp?.bundleID ?? "",
                                             appName: currentApp?.name ?? "")
        select(match?.id)
    }

    // MARK: - Input

    private func updateMotionConfiguration() {
        mouseSimulator.resetMotion()
        gamepadManager.motionEnabled = isEnabled && activeProfileID != nil
        if let settings = activeProfile?.stickSettings { gamepadManager.motionSettings = settings }
    }

    private func setupGamepadHandler() {
        gamepadManager.onMotionStopped = { [weak self] in self?.mouseSimulator.resetMotion() }
        gamepadManager.onCaptureStarted = { [weak self] in self?.releaseDrag() }
        gamepadManager.setEventHandler { [weak self] event in self?.handleGamepadEvent(event) }
        gamepadManager.setStickHandler { [weak self] elapsed in
            guard let self, self.isEnabled, self.activeProfileID != nil else { return }
            let pad = self.gamepadManager
            self.mouseSimulator.handleStickFrame(left: pad.leftStick, right: pad.rightStick,
                                                 settings: pad.motionSettings, elapsed: elapsed)
        }
    }

    private func releaseDrag() {
        draggingButton = nil
        mouseSimulator.endDrag()
    }

    func prepareForTermination() {
        releaseDrag()
        flushPendingSaves()
        InputEventSequence.finishBeforeTermination()
    }

    private func handleGamepadEvent(_ event: GamepadEvent) {
        if !event.isPressed {
            if draggingButton == event.button { releaseDrag() }
            return
        }
        guard isEnabled, !event.button.isStickAxis,
              let mapping = activeProfile?.mappings.first(where: { $0.button == event.button && $0.enabled }) else { return }

        switch mapping.action {
        case .keyboardShortcut(let shortcut):
            keyboardSimulator.sendShortcut(shortcut)
        case .mouseAction(let action):
            switch action {
            case .leftClick: mouseSimulator.click(.left)
            case .leftDrag:
                guard draggingButton == nil else { return }
                draggingButton = event.button
                mouseSimulator.beginDrag()
            case .rightClick: mouseSimulator.click(.right)
            case .middleClick: mouseSimulator.click(.center)
            case .scrollUp: mouseSimulator.scroll(deltaY: 10)
            case .scrollDown: mouseSimulator.scroll(deltaY: -10)
            }
        case .customScript(let script):
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ["-c", script]
            do { try process.run() } catch { message = "无法启动脚本。\(error.localizedDescription)" }
        case .mouseMovement:
            break // 旧版摇杆映射，现由每帧采样处理。
        }
    }
}
