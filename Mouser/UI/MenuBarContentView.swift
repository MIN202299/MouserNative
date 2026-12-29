import SwiftUI

struct MenuBarContentView: View {
    @State private var deviceState = DeviceState.shared
    @State private var permissions = PermissionManager.shared
    @State private var notifier = Notifier.shared

    var body: some View {
        Group {
            if deviceState.connected {
                Label {
                    Text(deviceState.deviceName)
                } icon: {
                    Image("MouseAnywhere3S")
                }
                if let level = deviceState.batteryLevel {
                    let format = deviceState.batteryCharging
                        ? String(localized: "Battery: %d%% (charging)")
                        : String(localized: "Battery: %d%%")
                    Label(String(format: format, level), systemImage: deviceState.batteryIconName)
                }
            } else {
                Label(String(localized: "No mouse connected"), systemImage: "computermouse")
            }

            if ConfigStore.shared.lowBatteryAlertEnabled && notifier.access != .allowed && notifier.access != .checking {
                Button {
                    SettingsWindowController.show(tab: .battery)
                } label: {
                    Label("Set Up Battery Notifications…", systemImage: "bell.badge")
                }
            }

            if !permissions.accessibilityGranted || !permissions.inputMonitoringGranted {
                Divider()

                Button {
                    OnboardingWindowController.show()
                } label: {
                    Label(String(localized: "Grant Permissions…"), systemImage: "lock.shield")
                }
            }

            Divider()

            Button {
                SettingsWindowController.show()
            } label: {
                Text(String(localized: "Settings…"))
            }

            Divider()

            Button("Check for Updates…") {
                SettingsWindowController.show(tab: .general)
                Task { await UpdateChecker.shared.check() }
            }
            .disabled(UpdateChecker.shared.state == .checking)

            Button {
                NSApp.terminate(nil)
            } label: {
                Text(String(localized: "Quit Mouser"))
            }
        }
    }
}
