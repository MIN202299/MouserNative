import Foundation
import Observation

@MainActor
@Observable
final class UpdateChecker {
    static let shared = UpdateChecker()
    static let releases = URL(string: "https://github.com/MIN202299/MouserNative/releases/latest")!
    enum State: Equatable {
        case idle, checking, current, available(String), failed
    }

    private(set) var state = State.idle
    private let session: URLSession
    let installed: String

    init(session: URLSession = .shared,
         installed: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") {
        self.session = session
        self.installed = installed
    }

    private struct Release: Decodable {
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
    }

    private static func components(_ text: String) -> [Int]? {
        let value = text.hasPrefix("v") ? text.dropFirst() : text[...]
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(parts.count) else { return nil }
        var result = [0, 0, 0]
        for (index, part) in parts.enumerated() {
            guard part.allSatisfy({ $0.isASCII && $0.isNumber }), let number = Int(part) else { return nil }
            result[index] = number
        }
        return result
    }

    static func result(data: Data, installed: String) -> State {
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              !release.draft, !release.prerelease,
              let latest = components(release.tag_name), let local = components(installed) else { return .failed }
        return local.lexicographicallyPrecedes(latest) ? .available(release.tag_name) : .current
    }

    func check() async {
        guard state != .checking else { return }
        state = .checking
        let url = URL(string: "https://api.github.com/repos/MIN202299/MouserNative/releases/latest")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Mouser-UpdateChecker", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                state = .failed
                return
            }
            state = Self.result(data: data, installed: installed)
        } catch {
            state = .failed
        }
    }
}
