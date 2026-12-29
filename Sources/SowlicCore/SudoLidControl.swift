import AppKit
import Foundation

/// Uses `pmset disablesleep`, allowed by a sudo rule covering exactly two commands: on and off.
@MainActor
public final class SudoLidControl: LidControl {
    public static let rulePath = "/etc/sudoers.d/sowlic"
    private static let heldKey = "lidHoldActive"

    private let defaults: UserDefaults
    private var watchdog: Watchdog?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var isInstalled: Bool { FileManager.default.fileExists(atPath: Self.rulePath) }

    /// Whether lid sleep is off right now, whoever turned it off.
    public static var sleepDisabled: Bool { Mac.powerFlag("SleepDisabled") }

    public static func rule(uid: uid_t) -> String {
        "#\(uid) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"
    }

    /// Checks the rule before putting it in place, because a broken one can disable sudo.
    static func installScript(uid: uid_t) -> String {
        """
        set -e; umask 077; mkdir -p -m 755 /etc/sudoers.d; \
        t=$(mktemp /etc/sudoers.d/.sowlic.XXXXXX); trap 'rm -f "$t"' EXIT; \
        printf '%s\\n' '\(rule(uid: uid))' > "$t"; chown root:wheel "$t"; chmod 440 "$t"; \
        /usr/sbin/visudo -cf "$t" >/dev/null; mv "$t" \(rulePath)
        """
    }

    public struct InstallError: LocalizedError {
        public let cancelled: Bool
        public let errorDescription: String?
    }

    public func install() throws {
        let source = """
            do shell script \(Self.quoted(Self.installScript(uid: getuid()))) with prompt "Sowlic wants to keep your Mac awake with the lid closed." \
            with administrator privileges
            """
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            throw InstallError(
                cancelled: error[NSAppleScript.errorNumber] as? Int == -128,
                errorDescription: error[NSAppleScript.errorMessage] as? String)
        }
    }

    static func quoted(_ text: String) -> String {
        let escaped = text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    public func setHeld(_ held: Bool) {
        if held {
            // Already off without our flag means something else did it, so it isn't ours to undo.
            guard !Self.sleepDisabled || defaults.bool(forKey: Self.heldKey) else { return }
            defaults.set(true, forKey: Self.heldKey)
            if watchdog == nil {
                watchdog = Watchdog(onDeath: "/usr/bin/sudo -n /usr/bin/pmset -a disablesleep 0")
            }
            if !Self.sleepDisabled { setDisableSleep(true) }
        } else if defaults.bool(forKey: Self.heldKey) {
            // The flag survives a crash, so this also cleans up after one.
            if Self.sleepDisabled { setDisableSleep(false) }
            guard !Self.sleepDisabled else { return }
            defaults.set(false, forKey: Self.heldKey)
            watchdog?.dismiss()
            watchdog = nil
        }
    }

    private func setDisableSleep(_ on: Bool) {
        Shell.run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", on ? "1" : "0"])
    }
}

/// A tiny shell that runs a command if this app dies without dismissing it.
/// It waits on a pipe, which macOS closes however the app ends, so it never polls.
final class Watchdog {
    private let process = Process()
    private let pipe = Pipe()

    init(onDeath command: String) {
        process.executableURL = URL(filePath: "/bin/sh")
        process.arguments = ["-c", "trap '' HUP INT TERM; read -r _ || \(command)"]
        process.standardInput = pipe
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }

    func dismiss() {
        try? pipe.fileHandleForWriting.write(contentsOf: Data("done\n".utf8))
        try? pipe.fileHandleForWriting.close()
    }

    /// What the app dying looks like from the watchdog's side.
    func simulateDeath() {
        try? pipe.fileHandleForWriting.close()
        waitUntilExit()
    }

    func waitUntilExit() { process.waitUntilExit() }
}
