import Foundation

/// Asks GitHub for the latest release. Runs only when the user asks, and never downloads or installs anything.
enum UpdateChecker {
    enum Result: Equatable { case upToDate, available(String), failed }

    static let downloadPage = URL(string: "https://github.com/sz9751210/KeyboardLock/releases/latest")!
    private static let endpoint = URL(string: "https://api.github.com/repos/sz9751210/KeyboardLock/releases/latest")!

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Calls `completion` on the main thread.
    static func check(current: String = currentVersion, completion: @escaping (Result) -> Void) {
        let request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        URLSession.shared.dataTask(with: request) { data, response, _ in
            let ok = (response as? HTTPURLResponse)?.statusCode == 200
            let result = ok ? evaluate(data ?? Data(), current: current) : .failed
            DispatchQueue.main.async { completion(result) }
        }.resume()
    }

    static func evaluate(_ data: Data, current: String) -> Result {
        struct Release: Decodable { let tag_name: String }
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              let latest = components(release.tag_name), let installed = components(current)
        else { return .failed }
        // Pad with zeros so that 1.0 equals 1.0.0.
        let count = max(latest.count, installed.count)
        let pad = { (v: [Int]) in v + Array(repeating: 0, count: count - v.count) }
        guard pad(installed).lexicographicallyPrecedes(pad(latest)) else { return .upToDate }
        return .available(latest.map(String.init).joined(separator: "."))
    }

    /// "v1.2" becomes [1, 2]. Returns nil for anything that is not a plain version number.
    private static func components(_ version: String) -> [Int]? {
        let digits = version.hasPrefix("v") ? version.dropFirst() : Substring(version)
        let parts = digits.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        return parts.contains(nil) ? nil : parts.compactMap { $0 }
    }
}
