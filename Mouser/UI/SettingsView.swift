import AppKit
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case buttons
    case pointerScroll
    case smoothScroll
    case battery
    case general

    var id: Self { self }

    var title: String {
        switch self {
        case .buttons: String(localized: "Buttons")
        case .pointerScroll: String(localized: "Pointer & Scroll")
        case .smoothScroll: String(localized: "Smooth Scrolling")
        case .battery: String(localized: "Battery")
        case .general: String(localized: "General")
        }
    }
}

@MainActor
@Observable
final class SettingsNavigation {
    static let shared = SettingsNavigation()

    var selectedTab: SettingsTab? = .buttons

    private init() {}
}

struct SettingsView: View {
    private static let sidebarWidth: CGFloat = 228

    @State private var navigation = SettingsNavigation.shared
    @State private var navigationHistory: [SettingsTab] = [.buttons]
    @State private var historyIndex = 0
    @State private var isHistoryNavigation = false

    private var activeTab: SettingsTab {
        navigation.selectedTab ?? .buttons
    }

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            SettingsSidebarView(selectedTab: $navigation.selectedTab)
                .frame(width: Self.sidebarWidth)
                .navigationSplitViewColumnWidth(Self.sidebarWidth)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            SettingsDetailView(tab: activeTab)
        }
        .navigationTitle(String(localized: "Mouser Settings"))
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 700, minHeight: 480)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button { goBack() } label: {
                    Image(systemName: "chevron.left")
                }
                .accessibilityLabel("Go Back")
                .help("Go Back")
                .disabled(!canGoBack)

                Button { goForward() } label: {
                    Image(systemName: "chevron.right")
                }
                .accessibilityLabel("Go Forward")
                .help("Go Forward")
                .disabled(!canGoForward)
            }
        }
        .onChange(of: navigation.selectedTab) { _, _ in
            recordNavigation()
        }
    }

    private var canGoBack: Bool { historyIndex > 0 }
    private var canGoForward: Bool { historyIndex < navigationHistory.count - 1 }

    private func goBack() {
        guard canGoBack else { return }
        isHistoryNavigation = true
        historyIndex -= 1
        navigation.selectedTab = navigationHistory[historyIndex]
        DispatchQueue.main.async { isHistoryNavigation = false }
    }

    private func goForward() {
        guard canGoForward else { return }
        isHistoryNavigation = true
        historyIndex += 1
        navigation.selectedTab = navigationHistory[historyIndex]
        DispatchQueue.main.async { isHistoryNavigation = false }
    }

    private func recordNavigation() {
        guard !isHistoryNavigation, let tab = navigation.selectedTab else { return }
        if navigationHistory.last == tab { return }
        if historyIndex < navigationHistory.count - 1 {
            navigationHistory = Array(navigationHistory.prefix(historyIndex + 1))
        }
        navigationHistory.append(tab)
        historyIndex = navigationHistory.count - 1
    }
}

private struct SettingsSidebarView: View {
    @Binding var selectedTab: SettingsTab?
    @State private var deviceState = DeviceState.shared
    @State private var permissions = PermissionManager.shared

    var body: some View {
        List(selection: $selectedTab) {
            Section {
                ForEach(SettingsTab.allCases.filter { $0 != .general }) { tab in
                    Label {
                        Text(tab.title)
                    } icon: {
                        SidebarIcon(tab: tab)
                    }
                    .padding(.vertical, 4)
                    .badge(tab == .battery && ConfigStore.shared.lowBatteryAlertEnabled &&
                           [.denied, .quiet, .undecided].contains(Notifier.shared.access) ? "!" : "")
                    .tag(tab)
                }
            } header: {
                DeviceHeaderView(
                    connected: deviceState.connected,
                    name: deviceState.deviceName,
                    inputMonitoringGranted: permissions.inputMonitoringGranted
                )
            }

            Section {
                Label {
                    Text(SettingsTab.general.title)
                } icon: {
                    SidebarIcon(tab: .general)
                }
                .padding(.vertical, 4)
                .tag(SettingsTab.general)
            }
        }
        .listStyle(.sidebar)
        .scrollEdgeEffectStyleSoftIfAvailable()
        .navigationTitle(String(localized: "Mouser Settings"))
    }
}

private struct SidebarIcon: View {
    let tab: SettingsTab

    // All glyphs share a 20 pt canvas. Even-odd cutouts let the selection
    // background show through in both appearances.
    var body: some View {
        Path { path in
            switch tab {
            case .buttons: mouse(&path)
            case .pointerScroll: pointer(&path)
            case .smoothScroll: scrollingPage(&path)
            case .battery: battery(&path)
            case .general: gear(&path)
            }
        }
        .fill(style: FillStyle(eoFill: true))
        .foregroundStyle(.primary)
        .frame(width: 20, height: 20)
        .frame(width: 22)
        .accessibilityHidden(true)
    }

    private func mouse(_ p: inout Path) {
        p.addRoundedRect(in: CGRect(x: 3.5, y: 1, width: 13, height: 18),
                         cornerSize: CGSize(width: 6.5, height: 6.5))
        var wheel = Path(roundedRect: CGRect(x: 8.75, y: 3.7, width: 2.5, height: 5.6),
                         cornerRadius: 1.25)
        wheel = wheel.union(Path(CGRect(x: 9.5, y: 0, width: 1, height: 5)))
        p = p.subtracting(wheel)
    }

    private func pointer(_ p: inout Path) {
        p.move(to: CGPoint(x: 2.4, y: 3.5))
        p.addQuadCurve(to: CGPoint(x: 3.5, y: 2.4), control: CGPoint(x: 1.9, y: 1.9))
        p.addLine(to: CGPoint(x: 17, y: 7.3))
        p.addQuadCurve(to: CGPoint(x: 17.1, y: 8.8), control: CGPoint(x: 18.5, y: 7.9))
        p.addLine(to: CGPoint(x: 13.1, y: 10.7))
        p.addLine(to: CGPoint(x: 17.6, y: 15.2))
        p.addQuadCurve(to: CGPoint(x: 17.6, y: 16.1), control: CGPoint(x: 18.1, y: 15.65))
        p.addLine(to: CGPoint(x: 16.1, y: 17.6))
        p.addQuadCurve(to: CGPoint(x: 15.2, y: 17.6), control: CGPoint(x: 15.65, y: 18.1))
        p.addLine(to: CGPoint(x: 10.7, y: 13.1))
        p.addLine(to: CGPoint(x: 8.8, y: 17.1))
        p.addQuadCurve(to: CGPoint(x: 7.3, y: 17), control: CGPoint(x: 7.9, y: 18.5))
        p.closeSubpath()
    }

    private func scrollingPage(_ p: inout Path) {
        // Rolled top and bottom edges, with two inset direction marks.
        p.move(to: CGPoint(x: 4, y: 13.7))
        p.addLine(to: CGPoint(x: 4, y: 5))
        p.addQuadCurve(to: CGPoint(x: 7.5, y: 1.5), control: CGPoint(x: 4, y: 1.5))
        p.addLine(to: CGPoint(x: 16, y: 1.5))
        p.addQuadCurve(to: CGPoint(x: 14.8, y: 4.5), control: CGPoint(x: 14.8, y: 2.5))
        p.addLine(to: CGPoint(x: 14.8, y: 16.3))
        p.addCurve(to: CGPoint(x: 11.4, y: 16.3), control1: CGPoint(x: 14.8, y: 19.2),
                   control2: CGPoint(x: 11.4, y: 19.2))
        p.addQuadCurve(to: CGPoint(x: 9, y: 13.7), control: CGPoint(x: 11.4, y: 13.7))
        p.closeSubpath()
        p.move(to: CGPoint(x: 16, y: 5.8))
        p.addLine(to: CGPoint(x: 16, y: 3.6))
        p.addCurve(to: CGPoint(x: 19.3, y: 3.6), control1: CGPoint(x: 16, y: 1.3),
                   control2: CGPoint(x: 19.3, y: 1.3))
        p.addLine(to: CGPoint(x: 19.3, y: 5.8))
        p.closeSubpath()
        p.move(to: CGPoint(x: 1, y: 16))
        p.addQuadCurve(to: CGPoint(x: 2.2, y: 14.9), control: CGPoint(x: 1, y: 14.9))
        p.addLine(to: CGPoint(x: 9, y: 14.9))
        p.addCurve(to: CGPoint(x: 10.7, y: 18.5), control1: CGPoint(x: 10.8, y: 14.9),
                   control2: CGPoint(x: 9.6, y: 17.1))
        p.addLine(to: CGPoint(x: 4, y: 18.5))
        p.addQuadCurve(to: CGPoint(x: 1, y: 16), control: CGPoint(x: 1, y: 18.5))
        for y: CGFloat in [4.6, 12] {
            let end = y < 8 ? y + 2.2 : y - 2.2
            var chevron = Path()
            chevron.move(to: CGPoint(x: 7, y: end))
            chevron.addLine(to: CGPoint(x: 9.4, y: y))
            chevron.addLine(to: CGPoint(x: 11.8, y: end))
            p.addPath(chevron.strokedPath(.init(lineWidth: 1.35, lineCap: .square, lineJoin: .round)))
        }
    }

    private func battery(_ p: inout Path) {
        p.addRoundedRect(in: CGRect(x: 0.5, y: 4, width: 16.5, height: 12),
                         cornerSize: CGSize(width: 3.5, height: 3.5))
        p.addRoundedRect(in: CGRect(x: 18, y: 7.5, width: 1.8, height: 5),
                         cornerSize: CGSize(width: 0.5, height: 0.5))
        p.move(to: CGPoint(x: 10.6, y: 5.4))
        p.addLine(to: CGPoint(x: 5.7, y: 10.7))
        p.addLine(to: CGPoint(x: 8.4, y: 10.7))
        p.addLine(to: CGPoint(x: 7.1, y: 14.8))
        p.addLine(to: CGPoint(x: 12, y: 9.2))
        p.addLine(to: CGPoint(x: 9.3, y: 9.2))
        p.closeSubpath()
    }

    private func gear(_ p: inout Path) {
        // Eight flat-topped teeth and a circular hub.
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4
            func point(_ offset: CGFloat, _ radius: CGFloat) -> CGPoint {
                CGPoint(x: 10 + cos(angle + offset) * radius, y: 10 + sin(angle + offset) * radius)
            }
            if i == 0 { p.move(to: point(-0.13, 9.1)) }
            p.addLine(to: point(0.13, 9.1))
            p.addLine(to: point(0.24, 7.4))
            p.addQuadCurve(to: point(.pi / 4 - 0.24, 7.4), control: point(.pi / 8, 6.9))
            p.addLine(to: point(.pi / 4 - 0.13, 9.1))
        }
        p.closeSubpath()
        p.addEllipse(in: CGRect(x: 6.7, y: 6.7, width: 6.6, height: 6.6))
    }
}

private struct DeviceHeaderView: View {
    let connected: Bool
    let name: String
    let inputMonitoringGranted: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image("MouseAnywhere3SThumb")
                .resizable()
                .interpolation(.high)
                .antialiased(true)
                .aspectRatio(contentMode: .fit)
                .frame(width: 30, height: 50)
                .accessibilityHidden(true)
                .opacity(connected ? 1 : 0.35)
                .saturation(connected ? 1 : 0)
            VStack(alignment: .leading, spacing: 3) {
                Text(connected ? name : String(localized: "No mouse connected"))
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                    Text(statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if connected, let level = DeviceState.shared.batteryLevel {
                    HStack(spacing: 5) {
                        Image(systemName: DeviceState.shared.batteryIconName)
                            .symbolRenderingMode(.monochrome)
                            .accessibilityHidden(true)
                        Text("\(level)%")
                            .monospacedDigit()
                    }
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("Battery"))
                    .accessibilityValue(Text("\(level)%"))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        }
        .padding(.bottom, 8)
        .textCase(nil)
    }

    private var statusColor: Color {
        if connected { return .green }
        return inputMonitoringGranted ? .orange : .red
    }

    private var statusText: String {
        if connected {
            return String(localized: "Connected")
        }
        if !inputMonitoringGranted {
            return String(localized: "Input Monitoring permission required")
        }
        return String(localized: "Waiting for device…")
    }
}

private struct SettingsDetailView: View {
    let tab: SettingsTab

    var body: some View {
        Group {
            switch tab {
            case .buttons: ButtonsPane()
            case .pointerScroll: PointerScrollPane()
            case .smoothScroll: SmoothScrollPane()
            case .battery: BatteryPane()
            case .general: GeneralPane()
            }
        }
        .navigationTitle(tab.title)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .safeAreaInset(edge: .top, spacing: 0) {
            PermissionBanner()
        }
    }
}

/// Shown above every pane while a required permission is missing.
private struct PermissionBanner: View {
    @State private var permissions = PermissionManager.shared

    private var missing: [PrivacyPermission] {
        PrivacyPermission.allCases.filter { !permissions.isGranted($0) }
    }

    var body: some View {
        if let first = missing.first {
            HStack(spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .font(.title3)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text(String(localized: "Mouser needs your permission"))
                        .font(.subheadline.weight(.semibold))
                    Text(missing.map(\.title).formatted(.list(type: .and)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(String(localized: "Allow…")) {
                    PermissionGuideController.shared.show(first)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.orange.opacity(0.12))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.orange.opacity(0.3), lineWidth: 1)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

extension View {
    @ViewBuilder
    func scrollEdgeEffectStyleSoftIfAvailable() -> some View {
        if #available(macOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: .all)
        } else {
            self
        }
    }
}
