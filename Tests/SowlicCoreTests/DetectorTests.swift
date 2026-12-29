import Foundation
import Testing

@testable import SowlicCore

private func temporaryFolder() throws -> URL {
    let folder = URL.temporaryDirectory.appending(path: "sowlic-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

private func event(_ name: String) -> String {
    #"{"timestamp":"t","ordinal":1,"type":"event_msg","payload":{"type":"\#(name)","x":1}}"# + "\n"
}

@MainActor
struct DetectorTests {
    @Test func claudeCountsOnlyLiveBusySessions() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        func session(_ pid: Int, _ status: String) throws {
            try #"{"pid":\#(pid),"status":"\#(status)","startedAt":1000000}"#
                .write(to: folder.appending(path: "\(pid).json"), atomically: true, encoding: .utf8)
        }
        try session(1, "busy")
        try session(2, "idle")
        try session(3, "busy")  // process is gone
        try session(4, "busy")  // pid reused by a newer process
        try "not json".write(to: folder.appending(path: "5.json"), atomically: true, encoding: .utf8)
        let starts: [Int32: Double] = [1: 999, 2: 999, 4: 5000]
        let detector = ClaudeDetector(folder: folder) { starts[$0].map(Date.init(timeIntervalSince1970:)) }
        #expect(detector.workingCount(in: []) == 1)
    }

    @Test func codexFollowsTaskEvents() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let log = folder.appending(path: "a.jsonl")
        var open: Set<String> = [log.path]
        let detector = CodexDetector { _ in open }
        func append(_ text: String) throws {
            let handle = try FileHandle(forWritingTo: log)
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(text.utf8))
            try handle.close()
        }
        try "{}\n".write(to: log, atomically: false, encoding: .utf8)
        #expect(detector.workingCount(in: []) == 0)
        try append(event("task_started"))
        #expect(detector.workingCount(in: []) == 1)
        try append(String(repeating: "x", count: 5000) + "\n")
        #expect(detector.workingCount(in: []) == 1, "output during a task changes nothing")
        try append(#"{"text":"\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\""}"# + "\n")
        #expect(detector.workingCount(in: []) == 1, "quoted text isn't an event")
        let done = event("task_complete")
        try append(String(done.prefix(60)))
        #expect(detector.workingCount(in: []) == 1)
        try append(String(done.dropFirst(60)))
        #expect(detector.workingCount(in: []) == 0, "an event split across reads is still seen")
        try append(event("task_started"))
        #expect(detector.workingCount(in: []) == 1)
        try append(event("turn_aborted"))
        #expect(detector.workingCount(in: []) == 0)
        try append(event("task_started"))
        open = []
        #expect(detector.workingCount(in: []) == 0, "Codex quit mid-task")
    }

    @Test func t3OnlyCountsAlone() {
        let t3 = AgentActivity(kind: .t3, count: 1)
        #expect(AgentActivity.total([t3]) == 1)
        #expect(AgentActivity.total([.init(kind: .claude, count: 2), .init(kind: .codex, count: 1), t3]) == 3)
        #expect(AgentActivity.total([]) == 0)
    }

    @Test func seesOwnProcess() {
        let pid = ProcessInfo.processInfo.processIdentifier
        #expect(Processes.all().contains { $0.pid == pid })
        #expect(Processes.startTime(pid) != nil)
        #expect(Processes.startTime(99_999_999) == nil)
    }
}

@MainActor
struct LidTests {
    @Test func watchdogRunsOnlyWhenNotDismissed() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let crashed = folder.appending(path: "crashed").path
        let quit = folder.appending(path: "quit").path
        Watchdog(onDeath: "touch '\(crashed)'").simulateDeath()
        #expect(FileManager.default.fileExists(atPath: crashed))
        let clean = Watchdog(onDeath: "touch '\(quit)'")
        clean.dismiss()
        clean.waitUntilExit()
        #expect(!FileManager.default.fileExists(atPath: quit))
    }

    /// Runs the real install script through AppleScript, but in a temporary folder and without admin rights.
    @Test func installScriptWritesAValidRule() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let script = SudoLidControl.installScript(uid: 501)
            .replacingOccurrences(of: "/etc/sudoers.d", with: folder.path)
            .replacingOccurrences(of: "chown root:wheel", with: "test -f")
        var error: NSDictionary?
        NSAppleScript(source: "do shell script \(SudoLidControl.quoted(script))")?.executeAndReturnError(&error)
        #expect(error == nil)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(files == ["sowlic"])
        let rule = folder.appending(path: "sowlic")
        #expect(try String(contentsOf: rule, encoding: .utf8) == SudoLidControl.rule(uid: 501) + "\n")
        let mode = try FileManager.default.attributesOfItem(atPath: rule.path)[.posixPermissions] as? Int
        #expect(mode == 0o440)
    }
}

struct UpdateTests {
    @Test(arguments: [
        ("v1.0.1", "1.0.1"), ("1.10.0", "1.10.0"), ("v2", "2"),
        ("v1.0.0", nil), ("v0.9.9", nil), ("v1.1.0-beta", nil), ("nightly", nil),
    ])
    func offersOnlyNewerReleases(tag: String, expected: String?) {
        let json = Data(#"{"tag_name":"\#(tag)","draft":false}"#.utf8)
        #expect(UpdateChecker.newerVersion(in: json, than: "1.0.0") == expected)
    }

    @Test func ignoresNonsense() {
        #expect(UpdateChecker.newerVersion(in: Data("oops".utf8), than: "1.0.0") == nil)
    }
}
