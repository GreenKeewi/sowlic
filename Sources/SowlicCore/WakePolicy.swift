import Foundation

public enum Mode: String, CaseIterable, Sendable {
    case off, always, agents
}

public enum PauseReason: Equatable, Sendable {
    case lowBattery, tooHot
}

public enum WakeState: Equatable, Sendable {
    case off
    case awake
    case waitingForAgents
    case paused(PauseReason)
}

public struct Conditions: Equatable, Sendable {
    public var onBattery: Bool
    /// 0...100, or nil on a Mac without a battery.
    public var batteryPercent: Int?
    public var tooHot: Bool

    public init(onBattery: Bool = false, batteryPercent: Int? = nil, tooHot: Bool = false) {
        self.onBattery = onBattery
        self.batteryPercent = batteryPercent
        self.tooHot = tooHot
    }
}

/// Decides whether the Mac should be held awake. Pure, so every rule is easy to test.
public enum WakePolicy {
    public static let lowBatteryPercent = 10
    /// Agents pause between steps; don't let the Mac sleep in those gaps.
    public static let agentGrace: TimeInterval = 120

    public static func state(
        mode: Mode, conditions: Conditions, lastAgentActivity: Date?, now: Date
    ) -> WakeState {
        if mode == .off { return .off }
        if conditions.tooHot { return .paused(.tooHot) }
        if conditions.onBattery, let percent = conditions.batteryPercent, percent <= lowBatteryPercent {
            return .paused(.lowBattery)
        }
        if mode == .always { return .awake }
        guard let last = lastAgentActivity else { return .waitingForAgents }
        return now.timeIntervalSince(last) < agentGrace ? .awake : .waitingForAgents
    }
}
