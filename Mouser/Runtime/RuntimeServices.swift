import AppKit
import Foundation
import ServiceManagement
import UserNotifications

/// Detects a running Logi Options+ process, which fights us for HID++ access.
@MainActor
final class OptionsPlusDetector {
    static let shared = OptionsPlusDetector()

    private init() {}

    var conflictingAppName: String? {
        for app in NSWorkspace.shared.runningApplications {
            let bundleID = app.bundleIdentifier?.lowercased() ?? ""
            let name = app.localizedName?.lowercased() ?? ""
            let isLogitechOptions =
                (bundleID.hasPrefix("com.logi.") && (bundleID.contains("options") || name.contains("options")))
                || name.contains("logi options")
            if isLogitechOptions {
                return app.localizedName ?? "Logi Options+"
            }
        }
        return nil
    }
}

/// Launch-at-login via SMAppService.
@MainActor
@Observable
final class LoginItemManager {
    static let shared = LoginItemManager()

    private(set) var enabled = false

    private init() {
        refresh()
    }

    func refresh() {
        enabled = SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            Notifier.shared.notifyFailure(String(localized: "Login item update failed"))
        }
        refresh()
    }
}

/// System notifications for action failures and low battery.
@MainActor
@Observable
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    enum Access { case checking, undecided, denied, quiet, allowed }
    private(set) var access: Access = .checking
    private(set) var errorMessage: String?
    private(set) var requesting = false
    private(set) var canDeliver = false
    private var settingsTask: Task<Void, Never>?

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func refresh() async {
        if let settingsTask {
            await settingsTask.value
            return
        }
        let task = Task { @MainActor in
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            apply(settings)
            settingsTask = nil
        }
        settingsTask = task
        await task.value
    }

    private func apply(_ settings: UNNotificationSettings) {
        canDeliver = false
        switch settings.authorizationStatus {
        case .notDetermined: access = .undecided
        case .authorized, .provisional:
            let banners = settings.alertSetting == .enabled && settings.alertStyle != .none
            access = banners ? .allowed : .quiet
            canDeliver = banners || settings.notificationCenterSetting == .enabled
        default: access = .denied
        }
    }

    func refreshAndCheck() {
        Task {
            await refresh()
            DeviceManager.shared.checkLowBattery()
        }
    }

    func requestAuthorizationIfNeeded() {
        guard !requesting else { return }
        requesting = true
        Task {
            defer { requesting = false }
            await refresh()
            if access == .undecided {
                do {
                    _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                    errorMessage = nil
                } catch {
                    errorMessage = error.localizedDescription
                }
                await refresh()
            }
            DeviceManager.shared.checkLowBattery()
        }
    }

    func openSettings() {
        let pane = "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        let target = pane + "?id=" + (Bundle.main.bundleIdentifier ?? "")
        if let url = URL(string: target), NSWorkspace.shared.open(url) { return }
        if let fallback = URL(string: pane) { NSWorkspace.shared.open(fallback) }
    }

    func test() async -> Bool {
        await refresh()
        guard canDeliver else { return false }
        let content = UNMutableNotificationContent()
        content.title = "Mouser"
        content.body = String(localized: "This is a test of mouse battery notifications.")
        content.sound = .default
        do {
            try await send(content, identifier: "batteryTest")
            return true
        } catch { return false }
    }

    private func send(_ content: UNNotificationContent, identifier: String) async throws {
        do {
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
            try await UNUserNotificationCenter.current().add(request)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func notifyFailure(_ message: String) {
        guard ConfigStore.shared.notifyOnActionFailure else { return }
        let content = UNMutableNotificationContent()
        content.title = "Mouser"
        content.body = message
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    func notifyLowBattery(_ alert: LowBatteryAlertTracker.Alert, deviceName: String) async throws {
        let device = deviceName.isEmpty ? String(localized: "Mouse") : deviceName
        let content = UNMutableNotificationContent()
        switch alert {
        case .low(let level):
            content.title = String(localized: "Low Mouse Battery")
            content.body = String(format: String(localized: "%@ is at %d%%. Charge it soon."), device, level)
        case .critical(let level):
            content.title = String(localized: "Mouse Battery Critically Low")
            content.body = String(format: String(localized: "%@ is at %d%%. Charge it now."), device, level)
        }
        content.sound = .default
        // A fixed identifier replaces the previous low-battery banner instead of stacking.
        try await send(content, identifier: "lowBattery")
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
