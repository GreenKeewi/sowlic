import AppKit
import SowlicCore

if CommandLine.arguments.contains("--status") {
    // For debugging: what Sowlic sees, without starting it.
    let detectors: [AgentDetector] = [ClaudeDetector(), CodexDetector(), T3Detector()]
    let processes = Processes.all()
    for detector in detectors { print("\(detector.kind.rawValue): \(detector.workingCount(in: processes)) working") }
    let mac = Mac()
    let lid = SudoLidControl()
    print("Battery: \(mac.conditions.batteryPercent.map { "\($0)%" } ?? "none"), unplugged: \(mac.conditions.onBattery)")
    print("Lid closed: \(mac.lidClosed), external display: \(mac.hasExternalDisplay)")
    print("Lid-closed access: \(lid.isInstalled), lid sleep disabled: \(SudoLidControl.sleepDisabled)")
} else {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
