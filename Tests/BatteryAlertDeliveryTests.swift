import Foundation

@main
struct BatteryAlertDeliveryTests {
    @MainActor static func main() async {
        let delivery = BatteryAlertDelivery()
        var accepted: [LowBatteryAlertTracker.Alert] = []
        var attempts = 0

        func run(_ level: Int, charging: Bool = false, allowed: Bool = true, fail: Bool = false) async {
            await delivery.check {
                .init(level: level, charging: charging, threshold: 20)
            } permitted: { allowed } submit: { alert in
                attempts += 1
                if fail { throw CocoaError(.userCancelled) }
                accepted.append(alert)
            }
        }

        await run(15, allowed: false)
        precondition(attempts == 0)
        await run(15, fail: true)
        await run(15)
        await run(12)
        precondition(attempts == 2 && accepted == [.low(level: 15)])
        await run(5, fail: true)
        await run(4)
        await run(3)
        precondition(accepted == [.low(level: 15), .critical(level: 4)])
        await run(6, charging: true, allowed: false)
        await run(9)
        precondition(accepted.last == .low(level: 9))
        delivery.reset()
        await run(8)
        precondition(accepted.last == .low(level: 8))
        delivery.reset()
        var level = 18
        await delivery.check {
            .init(level: level, charging: false, threshold: 20)
        } permitted: { true } submit: { alert in
            accepted.append(alert)
            if level == 18 {
                level = 4
                await run(4)
            }
        }
        precondition(accepted.suffix(2) == [.low(level: 18), .critical(level: 4)])
        print("BatteryAlertDeliveryTests passed")
    }
}
