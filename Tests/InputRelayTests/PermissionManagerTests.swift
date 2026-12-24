import AppKit
import Testing
@testable import InputRelay

@MainActor
struct PermissionManagerTests {
    @Test func scopedTargetsMustBeExplicitlyAllowed() {
        let allowed = { (id: String) in id == "com.example.allowed" }
        #expect(EventDestination.resolve(global: false, pid: 42, bundleID: "com.example.allowed", allowed: allowed) == .application(42))
        #expect(EventDestination.resolve(global: false, pid: 42, bundleID: "com.example.other", allowed: allowed) == .blocked)
        #expect(EventDestination.resolve(global: false, pid: nil, bundleID: "com.example.allowed", allowed: allowed) == .blocked)
        #expect(EventDestination.resolve(global: true, pid: nil, bundleID: nil, allowed: allowed) == .system)
    }

    @Test func systemProvidesTargetAuthorizationKeys() {
        if #available(macOS 27.3, *) {
            #expect(EventDestination.targetKey != nil)
            #expect(EventDestination.allApplications != nil)
        }
    }

    @Test func selectedAppTrustDoesNotImplyGlobalPosting() {
        var global = false
        let manager = PermissionManager(accessibilityCheck: { true }, postEventCheck: { global })
        #expect(manager.hasAccessibilityPermission)
        #expect(!manager.allPermissionsGranted)
        global = true
        manager.checkPermissions()
        #expect(manager.allPermissionsGranted)
        global = false
        manager.checkPermissions()
        #expect(!manager.allPermissionsGranted)
    }

    @Test func reflectsGrantsAndRevocations() {
        var trusted = false
        let manager = PermissionManager(accessibilityCheck: { trusted }, postEventCheck: { trusted })
        #expect(!manager.allPermissionsGranted)
        trusted = true
        manager.checkPermissions()
        #expect(manager.allPermissionsGranted)
        trusted = false
        manager.checkPermissions()
        #expect(!manager.allPermissionsGranted)
    }

    @Test func returningFromSystemSettingsRefreshesPermission() {
        var trusted = false
        let manager = PermissionManager(accessibilityCheck: { trusted }, postEventCheck: { trusted })
        manager.startMonitoring()
        manager.startMonitoring()
        trusted = true
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        #expect(manager.allPermissionsGranted)
        trusted = false
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        #expect(!manager.allPermissionsGranted)
    }
}
