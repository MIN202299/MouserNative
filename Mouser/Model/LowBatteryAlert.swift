import Foundation

/// Decides when to warn about a low mouse battery. It warns once when the
/// level drops to the threshold, once more at the critical level, and re-arms
/// only after the mouse charges or climbs back above the threshold, so a
/// reading that hovers around the line doesn't spam notifications.
struct LowBatteryAlertTracker: Equatable {
    enum Alert: Equatable {
        case low(level: Int)
        case critical(level: Int)
    }

    static let criticalLevel = 5
    static let thresholdRange: ClosedRange<Int> = 5...50
    static let defaultThreshold = 20

    private var warnedLow = false
    private var warnedCritical = false

    mutating func evaluate(level: Int, charging: Bool, threshold: Int) -> Alert? {
        if charging || level > threshold {
            warnedLow = false
            warnedCritical = false
            return nil
        }
        if level <= Self.criticalLevel, threshold > Self.criticalLevel {
            guard !warnedCritical else { return nil }
            warnedCritical = true
            warnedLow = true
            return .critical(level: level)
        }
        guard !warnedLow else { return nil }
        warnedLow = true
        return .low(level: level)
    }
}

/// Serialize readings while macOS is checking permission or accepting a request.
/// A rejected request must leave the previous warning state intact.
@MainActor
final class BatteryAlertDelivery {
    private var tracker = LowBatteryAlertTracker()
    private var running = false
    private var pending = false
    private var generation = 0

    struct Reading {
        let level: Int
        let charging: Bool
        let threshold: Int
    }

    func reset() {
        generation += 1
        tracker = LowBatteryAlertTracker()
    }

    func check(read: () -> Reading?, permitted: () async -> Bool,
               submit: (LowBatteryAlertTracker.Alert) async throws -> Void) async {
        pending = true
        guard !running else { return }
        running = true
        defer { running = false }
        while pending {
            pending = false
            guard let current = read() else { continue }
            if current.charging || current.level > current.threshold {
                reset()
                continue
            }
            guard await permitted(), let latest = read() else { continue }
            var candidate = tracker
            guard let alert = candidate.evaluate(level: latest.level, charging: latest.charging,
                                                 threshold: latest.threshold) else {
                tracker = candidate
                continue
            }
            let token = generation
            do {
                try await submit(alert)
                if generation == token { tracker = candidate }
            } catch {
                print("[Mouser] Low battery notification failed: \(error)")
            }
        }
    }
}
