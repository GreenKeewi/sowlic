import Foundation
import Testing

@testable import SowlicCore

private let now = Date(timeIntervalSince1970: 1_000_000)

@MainActor
private final class FakeMac: Machine {
    var conditions = Conditions()
    var lidClosed = false
    var hasExternalDisplay = false
    var preventingIdleSleep = false
    var log: [String] = []
    func setIdleSleepPrevented(_ prevented: Bool) { preventingIdleSleep = prevented }
    func sleepNow() { log.append("sleep") }
    func sleepDisplay() { log.append("display off") }
}

@MainActor
private final class FakeLid: LidControl {
    var isInstalled = true
    var held = false
    func install() {}
    func setHeld(_ held: Bool) { self.held = held }
}

@MainActor
private final class FakeAgent: AgentDetector {
    let kind = AgentKind.claude
    var count = 0
    func workingCount(in processes: [Processes.Info]) -> Int { count }
}

@MainActor
struct ControllerTests {
    private let mac = FakeMac()
    private let lid = FakeLid()
    private let agent = FakeAgent()

    private func make(_ mode: Mode) -> WakeController {
        let controller = WakeController(mode: mode, machine: mac, lid: lid, detectors: [agent])
        controller.update(now: now)
        return controller
    }

    @Test func offHoldsNothing() {
        agent.count = 3
        #expect(make(.off).state == .off)
        #expect(!mac.preventingIdleSleep && !lid.held)
    }

    @Test func alwaysHoldsBoth() {
        #expect(make(.always).state == .awake)
        #expect(mac.preventingIdleSleep && lid.held)
    }

    @Test func worksWithoutLidAccess() {
        lid.isInstalled = false
        _ = make(.always)
        #expect(mac.preventingIdleSleep && !lid.held)
    }

    @Test func agentsHoldThenReleaseAfterGrace() {
        let controller = make(.agents)
        #expect(controller.state == .waitingForAgents && !lid.held)
        agent.count = 1
        controller.update(now: now)
        #expect(controller.state == .awake && lid.held)
        agent.count = 0
        controller.update(now: now + 119)
        #expect(controller.state == .awake)
        controller.update(now: now + 121)
        #expect(controller.state == .waitingForAgents)
        #expect(!mac.preventingIdleSleep && !lid.held)
        #expect(mac.log.isEmpty, "lid is open, so nothing is forced")
    }

    @Test func closingLidTurnsDisplayOffOnce() {
        let controller = make(.always)
        mac.lidClosed = true
        controller.update(now: now)
        controller.update(now: now)
        #expect(mac.log == ["display off"])
    }

    @Test func finishingWithLidClosedSleepsOnce() {
        agent.count = 1
        let controller = make(.agents)
        mac.lidClosed = true
        controller.update(now: now)
        agent.count = 0
        controller.update(now: now + 121)
        controller.update(now: now + 126)
        #expect(mac.log == ["display off", "sleep"])
    }

    @Test func externalDisplayIsLeftAlone() {
        mac.hasExternalDisplay = true
        let controller = make(.always)
        mac.lidClosed = true
        controller.update(now: now)
        controller.setMode(.off, now: now)
        #expect(mac.log.isEmpty)
    }

    @Test func unpluggingTheDisplayWithLidClosedTurnsScreenOff() {
        mac.hasExternalDisplay = true
        mac.lidClosed = true
        let controller = make(.always)
        #expect(mac.log.isEmpty)
        mac.hasExternalDisplay = false
        controller.update(now: now)
        #expect(mac.log == ["display off"])
    }

    @Test func pollsOnlyForAgents() {
        #expect(make(.off).pollInterval == nil)
        #expect(make(.always).pollInterval == nil)
        let controller = make(.agents)
        #expect(controller.pollInterval == 5)
        agent.count = 1
        controller.update(now: now)
        #expect(controller.pollInterval == 20)
        mac.conditions.tooHot = true
        controller.update(now: now)
        #expect(controller.pollInterval == nil)
    }

    @Test func lowBatteryAndHeatPause() {
        mac.conditions = Conditions(onBattery: true, batteryPercent: 10)
        let controller = make(.always)
        #expect(controller.state == .paused(.lowBattery) && !lid.held)
        mac.conditions = Conditions(onBattery: false, batteryPercent: 10)
        controller.update(now: now)
        #expect(controller.state == .awake)
        mac.conditions.tooHot = true
        controller.update(now: now)
        #expect(controller.state == .paused(.tooHot) && !lid.held)
    }

    @Test func shutDownReleasesButKeepsMode() {
        let controller = make(.always)
        controller.shutDown()
        #expect(!mac.preventingIdleSleep && !lid.held)
        #expect(controller.mode == .always)
    }
}
