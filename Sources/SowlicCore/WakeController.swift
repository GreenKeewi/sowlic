import Foundation

/// Everything the controller needs from the computer.
@MainActor
public protocol Machine: AnyObject {
    var conditions: Conditions { get }
    var lidClosed: Bool { get }
    var hasExternalDisplay: Bool { get }
    func setIdleSleepPrevented(_ prevented: Bool)
    func sleepNow()
    func sleepDisplay()
}

/// Stops the Mac sleeping when its lid closes, which needs admin rights.
/// A shared build can replace `SudoLidControl` with a privileged helper behind this.
@MainActor
public protocol LidControl: AnyObject {
    var isInstalled: Bool { get }
    func install() throws
    func setHeld(_ held: Bool)
}

@MainActor
public final class WakeController {
    public private(set) var mode: Mode
    public private(set) var state: WakeState = .off
    public private(set) var agents: [AgentActivity] = []

    private let machine: Machine
    private let lid: LidControl
    private let detectors: [AgentDetector]
    private var lastAgentActivity: Date?
    private var wasCovered = false

    public init(mode: Mode, machine: Machine, lid: LidControl, detectors: [AgentDetector]) {
        self.mode = mode
        self.machine = machine
        self.lid = lid
        self.detectors = detectors
    }

    public var workingCount: Int { AgentActivity.total(agents) }

    /// How soon to look at agents again, or nil when system events are enough.
    public var pollInterval: TimeInterval? {
        guard mode == .agents else { return nil }
        return switch state {
        case .waitingForAgents: 5  // catch new work before the Mac dozes off
        case .awake: 20  // the grace period easily covers the gap
        case .off, .paused: nil
        }
    }

    public func setMode(_ newMode: Mode, now: Date = Date()) {
        mode = newMode
        lastAgentActivity = nil
        update(now: now)
    }

    public func refreshAgents() {
        let processes = Processes.all()
        agents = detectors.compactMap { detector in
            let count = detector.workingCount(in: processes)
            return count > 0 ? AgentActivity(kind: detector.kind, count: count) : nil
        }
    }

    /// Re-reads the world and applies the policy. Safe to call at any time.
    public func update(now: Date = Date()) {
        if mode == .agents {
            refreshAgents()
            if workingCount > 0 { lastAgentActivity = now }
        }

        let wasAwake = state == .awake
        state = WakePolicy.state(
            mode: mode, conditions: machine.conditions, lastAgentActivity: lastAgentActivity, now: now)
        let awake = state == .awake
        machine.setIdleSleepPrevented(awake)
        lid.setHeld(awake && lid.isInstalled)

        // Closed with no other screen, so nobody can see or use it.
        let covered = machine.lidClosed && !machine.hasExternalDisplay
        if covered {
            if awake, !wasCovered {
                machine.sleepDisplay()
            } else if wasAwake, !awake {
                // The lid closed long ago, so macOS may not act on it again by itself.
                machine.sleepNow()
            }
        }
        wasCovered = covered
    }

    /// Lets go of everything without forgetting the chosen mode.
    public func shutDown() {
        machine.setIdleSleepPrevented(false)
        lid.setHeld(false)
        state = .off
    }
}
