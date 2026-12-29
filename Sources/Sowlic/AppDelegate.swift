import AppKit
import ServiceManagement
import SowlicCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum Key {
        static let mode = "mode"
        static let askedAboutLid = "askedAboutLid"
        static let loginDefaultApplied = "loginDefaultApplied"
    }

    private let defaults = UserDefaults.standard
    private let lid = SudoLidControl()
    private let updates = UpdateChecker(
        current: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0")
    private lazy var controller = WakeController(
        mode: defaults.string(forKey: Key.mode).flatMap(Mode.init) ?? .off,
        machine: Mac(), lid: lid,
        detectors: [ClaudeDetector(), CodexDetector(), T3Detector()])

    private var events: SystemEvents?
    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private var shownMood: CatGlyph.Mood?

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let statusLine = NSMenuItem()
    private var modeItems: [Mode: NSMenuItem] = [:]
    private lazy var lidItem = item("Allow with Lid Closed…", #selector(setUpLid))
    private lazy var loginItem = item("Launch at Login", #selector(toggleLogin))
    private lazy var updateItem = item("", #selector(openUpdate), symbol: "arrow.down.circle")

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        events = SystemEvents { [weak self] in self?.refresh() }
        controller.setMode(controller.mode)
        settle()
        launchAtLoginByDefault()
        checkForUpdate()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.shutDown()
    }

    // MARK: - Staying up to date with the world

    private func refresh() {
        // Off means off: ignore events and do no work.
        guard controller.mode != .off else { return }
        controller.update()
        settle()
    }

    /// Shows the current state and plans the next look at agents, if one is needed.
    private func settle() {
        showState()
        timer?.invalidate()
        timer = nil
        guard let interval = controller.pollInterval else {
            if let activity { ProcessInfo.processInfo.endActivity(activity) }
            activity = nil
            return
        }
        if activity == nil {
            // Without this, macOS may slow the timer down and miss an agent starting.
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Watching for agents")
        }
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer.tolerance = interval / 4
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func showState() {
        let mood: CatGlyph.Mood = switch controller.state {
        case .off: .asleep
        case .awake: .awake
        case .waitingForAgents, .paused: .oneEyeOpen
        }
        let text = statusText
        statusLine.title = text
        statusItem.button?.toolTip = text
        statusItem.button?.setAccessibilityLabel("Sowlic: \(text)")
        if mood != shownMood {
            statusItem.button?.image = CatGlyph.image(mood)
            shownMood = mood
        }
    }

    private var statusText: String {
        switch controller.state {
        case .off: "Your Mac sleeps as usual"
        case .awake: SudoLidControl.sleepDisabled ? "Keeping your Mac awake" : "Awake while the lid is open"
        case .waitingForAgents: "No agents working, sleep allowed"
        case .paused(.lowBattery): "Paused: battery at \(WakePolicy.lowBatteryPercent)% or less"
        case .paused(.tooHot): "Paused: your Mac is too hot"
        }
    }

    // MARK: - Menu

    private func buildMenu() {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        for mode in Mode.allCases {
            let entry = item(mode.title, #selector(chooseMode), symbol: mode.symbol)
            entry.representedObject = mode.rawValue
            modeItems[mode] = entry
            menu.addItem(entry)
        }
        menu.addItem(.separator())
        updateItem.isHidden = true
        let quit = NSMenuItem(title: "Quit Sowlic", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        quit.target = NSApp
        for entry in [updateItem, lidItem, loginItem, quit] { menu.addItem(entry) }
        statusItem.menu = menu
    }

    private func item(_ title: String, _ action: Selector, symbol: String? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if controller.mode == .off { controller.refreshAgents() } else { refresh() }
        for (mode, item) in modeItems { item.state = mode == controller.mode ? .on : .off }
        let count = controller.workingCount
        modeItems[.agents]?.badge = count > 0 ? NSMenuItemBadge(string: "\(count) working") : nil
        modeItems[.agents]?.toolTip = controller.agents.map { "\($0.kind.rawValue): \($0.count)" }.joined(separator: "\n")
        lidItem.isHidden = lid.isInstalled
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        checkForUpdate()
    }

    @objc private func chooseMode(_ item: NSMenuItem) {
        guard let mode = (item.representedObject as? String).flatMap(Mode.init) else { return }
        defaults.set(mode.rawValue, forKey: Key.mode)
        controller.setMode(mode)
        settle()
        if mode != .off, !lid.isInstalled, !defaults.bool(forKey: Key.askedAboutLid) {
            defaults.set(true, forKey: Key.askedAboutLid)
            setUpLid()
        }
    }

    // MARK: - Lid access

    @objc private func setUpLid() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Stay awake with the lid closed too?"
        alert.informativeText = """
            macOS needs your password once to allow this. Sowlic only gets permission to turn lid sleep on and off.

            A working Mac gets warm, so don't put it in a bag while Sowlic is keeping it awake.
            """
        alert.addButton(withTitle: "Allow…")
        alert.addButton(withTitle: "Not Now")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try lid.install()
            refresh()
        } catch let error as SudoLidControl.InstallError where error.cancelled {
        } catch {
            let failure = NSAlert(error: error)
            failure.messageText = "Lid-closed access couldn't be set up"
            failure.informativeText = error.localizedDescription
            failure.runModal()
        }
    }

    // MARK: - Updates

    private func checkForUpdate() {
        updates.checkIfDue { [weak self] in
            guard let self, let version = updates.available else { return }
            updateItem.title = "Update to \(version)…"
            updateItem.isHidden = false
        }
    }

    @objc private func openUpdate() {
        NSWorkspace.shared.open(UpdateChecker.page)
    }

    // MARK: - Launch at login

    /// On by default, but only once, so turning it off sticks. Skipped when run from a disk image or build folder.
    private func launchAtLoginByDefault() {
        guard !defaults.bool(forKey: Key.loginDefaultApplied),
            Bundle.main.bundleURL.deletingLastPathComponent().lastPathComponent == "Applications"
        else { return }
        defaults.set(true, forKey: Key.loginDefaultApplied)
        try? SMAppService.mainApp.register()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
        if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}

extension Mode {
    var title: String {
        switch self {
        case .off: "Off"
        case .always: "Keep Awake"
        case .agents: "While Agents Run"
        }
    }

    var symbol: String {
        switch self {
        case .off: "moon.zzz"
        case .always: "bolt"
        case .agents: "sparkles"
        }
    }
}
