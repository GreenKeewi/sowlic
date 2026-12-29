import Foundation

/// Asks GitHub, at most once a day, whether a newer release exists. It never downloads or installs anything.
@MainActor
public final class UpdateChecker {
    public static let repository = "GreenKeewi/sowlic"
    public static let page = URL(string: "https://github.com/\(repository)/releases/latest")!
    private static let interval: TimeInterval = 24 * 60 * 60

    /// The newer version, once one is found.
    public private(set) var available: String?
    private let current: String
    private var lastCheck: Date?

    public init(current: String) {
        self.current = current
    }

    public func checkIfDue(now: Date = Date(), onFound: @escaping @MainActor () -> Void) {
        if let lastCheck, now.timeIntervalSince(lastCheck) < Self.interval { return }
        lastCheck = now
        Task {
            var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repository)/releases/latest")!)
            request.timeoutInterval = 15
            let session = URLSession(configuration: .ephemeral)
            defer { session.finishTasksAndInvalidate() }
            guard let (data, response) = try? await session.data(for: request) else {
                lastCheck = nil  // offline, so try again next time
                return
            }
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                let version = Self.newerVersion(in: data, than: current)
            else { return }
            available = version
            onFound()
        }
    }

    nonisolated static func newerVersion(in release: Data, than current: String) -> String? {
        struct Release: Decodable { let tag_name: String }
        guard let tag = try? JSONDecoder().decode(Release.self, from: release).tag_name else { return nil }
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        guard version.wholeMatch(of: /\d+(\.\d+){0,3}/) != nil,
            version.compare(current, options: .numeric) == .orderedDescending
        else { return nil }
        return version
    }
}
