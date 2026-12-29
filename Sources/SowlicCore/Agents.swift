import Foundation

public enum AgentKind: String, Sendable {
    case claude = "Claude Code"
    case codex = "Codex"
    case t3 = "T3 Code"
}

public struct AgentActivity: Equatable, Sendable {
    public let kind: AgentKind
    public let count: Int

    public init(kind: AgentKind, count: Int) {
        self.kind = kind
        self.count = count
    }

    /// T3 Code runs Claude Code and Codex, so its own signal only counts when it's the only one.
    public static func total(_ activity: [AgentActivity]) -> Int {
        let direct = activity.filter { $0.kind != .t3 }.reduce(0) { $0 + $1.count }
        return direct > 0 ? direct : activity.reduce(0) { $0 + $1.count }
    }
}

@MainActor
public protocol AgentDetector: AnyObject {
    var kind: AgentKind { get }
    /// How many sessions are working right now, not merely open.
    func workingCount(in processes: [Processes.Info]) -> Int
}

/// Claude Code writes ~/.claude/sessions/<pid>.json with a live `status`.
public final class ClaudeDetector: AgentDetector {
    public let kind = AgentKind.claude
    private let folder: URL
    private let processStart: (Int32) -> Date?

    public init(
        folder: URL = .homeDirectory.appending(path: ".claude/sessions"),
        processStart: @escaping (Int32) -> Date? = Processes.startTime
    ) {
        self.folder = folder
        self.processStart = processStart
    }

    private struct Session: Decodable {
        let pid: Int32
        let status: String?
        let startedAt: Double
    }

    public func workingCount(in processes: [Processes.Info]) -> Int {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.count { file in
            guard let data = try? Data(contentsOf: file),
                let session = try? JSONDecoder().decode(Session.self, from: data),
                session.status == "busy",
                let started = processStart(session.pid)
            else { return false }
            // A process newer than the session means a crash left the file and the pid was reused.
            return started.timeIntervalSince1970 <= session.startedAt / 1000 + 1
        }
    }
}

/// Codex keeps each session's log open while it runs, and logs when a task starts and ends.
public final class CodexDetector: AgentDetector {
    public let kind = AgentKind.codex
    private let openLogs: ([Processes.Info]) -> Set<String>
    private var seen: [String: (size: Int, working: Bool)] = [:]

    public init(openLogs: @escaping ([Processes.Info]) -> Set<String> = CodexDetector.logsHeldOpen) {
        self.openLogs = openLogs
    }

    nonisolated public static func logsHeldOpen(by processes: [Processes.Info]) -> Set<String> {
        var logs = Set<String>()
        for process in processes where process.name.hasPrefix("codex") {
            for path in Processes.openFiles(process.pid)
            where path.contains("/sessions/") && path.hasSuffix(".jsonl") {
                logs.insert(path)
            }
        }
        return logs
    }

    public func workingCount(in processes: [Processes.Info]) -> Int {
        let logs = openLogs(processes)
        seen = seen.filter { logs.contains($0.key) }
        return logs.count(where: isWorking)
    }

    // Quotes inside logged text are escaped, so only real events can match these.
    private static func marker(_ event: String) -> Data {
        Data(#""type":"event_msg","payload":{"type":"\#(event)""#.utf8)
    }
    private static let started = marker("task_started")
    private static let ended = [marker("task_complete"), marker("turn_aborted")]
    private static let overlap = 128

    private func isWorking(_ path: String) -> Bool {
        guard let data = try? Data(contentsOf: URL(filePath: path), options: .mappedIfSafe) else { return false }
        let previous = seen[path].flatMap { $0.size <= data.count ? $0 : nil }
        if let previous, previous.size == data.count { return previous.working }

        // Only look at what was added since last time.
        let fresh = max(0, (previous?.size ?? 0) - Self.overlap)..<data.count
        func last(_ marker: Data) -> Int? { data.range(of: marker, options: .backwards, in: fresh)?.lowerBound }
        let start = last(Self.started)
        let end = Self.ended.compactMap(last).max()

        let working: Bool
        switch (start, end) {
        case (nil, nil): working = previous?.working ?? false
        case (_?, nil): working = true
        case (nil, _?): working = false
        case let (start?, end?): working = start > end
        }
        seen[path] = (data.count, working)
        return working
    }
}

/// T3 Code runs `caffeinate` as a direct child while its agents work (its
/// "keep awake while agents work" setting, on by default).
public final class T3Detector: AgentDetector {
    public let kind = AgentKind.t3
    public init() {}

    public func workingCount(in processes: [Processes.Info]) -> Int {
        processes.contains { process in
            process.name == "caffeinate"
                && Processes.path(process.parent)?.contains("/T3 Code") == true
        } ? 1 : 0
    }
}
