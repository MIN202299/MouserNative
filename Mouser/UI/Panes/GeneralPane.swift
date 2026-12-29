import SwiftUI

struct GeneralPane: View {
    @State private var loginItems = LoginItemManager.shared
    @State private var permissions = PermissionManager.shared
    @State private var config = ConfigStore.shared
    @State private var conflictName: String?

    var body: some View {
        Form {
            Section {
                UpdateRow()
            } header: {
                Text("Software Update")
            }

            if let conflictName {
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(localized: "Logitech software detected"))
                            Text(String(localized: "\(conflictName) is running and will fight Mouser for device access. Quit it to avoid conflicts."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                    }
                }
            }

            Section {
                NotificationAccessRow()
                ForEach(PrivacyPermission.allCases) { permission in
                    PermissionRow(
                        permission: permission,
                        granted: permissions.isGranted(permission),
                        compact: true
                    )
                }
            } header: {
                Text("Permissions")
            } footer: {
                if !permissions.accessibilityGranted || !permissions.inputMonitoringGranted {
                    Text("Click Allow, then drag Mouser into the list in System Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle(isOn: launchAtLoginBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Launch at Login"))
                        Text(String(localized: "Start Mouser automatically when you sign in."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                Toggle(isOn: $config.notifyOnActionFailure) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Notify on action failure"))
                        Text(String(localized: "Show a system notification when a remapped action fails."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .onChange(of: config.notifyOnActionFailure) {
                    if config.notifyOnActionFailure { Notifier.shared.requestAuthorizationIfNeeded() }
                }
            } header: {
                Text("System")
            }

            Section {
                HStack(alignment: .center, spacing: 16) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 64, height: 64)
                        .shadow(color: .black.opacity(0.12), radius: 6, y: 3)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Mouser")
                            .font(.title2.bold())
                        Text(versionText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(String(localized: "A lightweight, fully local Logitech mouse remapper. No telemetry, no cloud, no Logitech account."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("About")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .contentMargins(.top, 8, for: .scrollContent)
        .onAppear {
            conflictName = OptionsPlusDetector.shared.conflictingAppName
            permissions.refresh()
            loginItems.refresh()
        }
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { loginItems.enabled },
            set: { loginItems.setEnabled($0) }
        )
    }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        return AppVersionFormatter.aboutText(version: version)
    }
}

private struct UpdateRow: View {
    @State private var checker = UpdateChecker.shared

    var body: some View {
        LabeledContent {
            VStack(alignment: .trailing, spacing: 6) {
                if case .available = checker.state {
                    Link("View Release", destination: UpdateChecker.releases)
                } else if checker.state == .checking {
                    ProgressView().controlSize(.small)
                }
                Button("Check for Updates…") { Task { await checker.check() } }
                    .disabled(checker.state == .checking)
            }
        } label: {
            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Mouser " + AppVersionFormatter.sidebarText(version: checker.installed))
                        .font(.headline)
                    Group {
                        switch checker.state {
                        case .idle: Text("Checks GitHub Releases only when requested.")
                        case .checking: Text("Checking for updates…")
                        case .current: Text("Mouser is up to date.")
                        case .failed: Text("Unable to check for updates. Try again later.")
                        case .available(let tag):
                            Text(String(format: String(localized: "New version available: %@"), tag))
                        }
                    }
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                Image(systemName: "arrow.down.circle.fill").foregroundStyle(Color.accentColor)
            }
        }
    }
}

struct NotificationAccessRow: View {
    @State private var notifier = Notifier.shared
    @State private var testing = false
    @State private var sent = false

    var body: some View {
        LabeledContent {
            switch notifier.access {
            case .checking:
                ProgressView().controlSize(.small)
            case .undecided:
                Button("Allow Notifications") { notifier.requestAuthorizationIfNeeded() }
                    .disabled(notifier.requesting)
                    .buttonStyle(.borderedProminent)
            case .denied, .quiet:
                Button("Open Settings…") { notifier.openSettings() }
            case .allowed:
                Button("Send Test Notification") {
                    testing = true
                    Task {
                        sent = await notifier.test()
                        testing = false
                    }
                }
                .disabled(testing)
            }
        } label: {
            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Notifications").font(.body.weight(.medium))
                    Group {
                        switch notifier.access {
                        case .checking: Text("Checking permission…")
                        case .undecided: Text("Allow Mouser to send battery and action alerts.")
                        case .denied: Text("In System Settings → Notifications → Mouser, turn on Allow Notifications.")
                        case .quiet: Text("In Notifications → Mouser, choose Banners or Alerts to see reminders.")
                        case .allowed:
                            if sent { Text("Test submitted. If hidden, check Focus settings.") }
                            else { Text("Notifications are allowed.") }
                        }
                    }
                    .foregroundStyle(.secondary)
                    if let message = notifier.errorMessage { Text(message).foregroundStyle(.red) }
                }
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: notifier.access == .allowed ? "bell.fill" : "bell.badge.fill")
                    .foregroundStyle(notifier.access == .allowed ? Color.accentColor : .orange)
            }
        }
        .onAppear { notifier.refreshAndCheck() }
        .onChange(of: notifier.access) { sent = false }
    }
}
