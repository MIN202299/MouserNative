import Foundation

@main
struct UpdateCheckerTests {
    @MainActor static func main() async {
        func result(_ tag: String, _ local: String = "1.0.5", draft: Bool = false,
                    preview: Bool = false) -> UpdateChecker.State {
            let json = #"{"tag_name":"\#(tag)","draft":\#(draft),"prerelease":\#(preview)}"#
            return UpdateChecker.result(data: Data(json.utf8), installed: local)
        }
        precondition(result("v1.0.10") == .available("v1.0.10"))
        precondition(result("v1.0.5") == .current)
        precondition(result("1.0.4") == .current)
        precondition(result("1.1", "1.1.0") == .current)
        precondition(result("v2.0.0", draft: true) == .failed)
        precondition(result("v2.0.0", preview: true) == .failed)
        precondition(result("v1..7") == .failed)
        precondition(result("v2.0.0-rc1") == .failed)
        precondition(UpdateChecker.result(data: Data(), installed: "1.0.5") == .failed)
        print("UpdateCheckerTests passed")
    }
}
