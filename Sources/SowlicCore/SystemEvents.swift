import AppKit
import IOKit.ps
import IOKit.pwr_mgt

/// Calls back when the lid, battery, temperature, displays or sleep state change, so nothing needs polling.
@MainActor
public final class SystemEvents {
    private let onChange: @MainActor () -> Void
    private var notificationPort: IONotificationPortRef?
    private var rootNotification: io_object_t = 0

    /// Meant to live as long as the app, so it never unregisters.
    public init(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        watchBattery()
        watchLid()
        watch(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification)
        watch(.default, NSApplication.didChangeScreenParametersNotification)
        watch(.default, ProcessInfo.thermalStateDidChangeNotification)
    }

    private func watch(_ center: NotificationCenter, _ name: Notification.Name) {
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onChange() }
        }
    }

    private var pointer: UnsafeMutableRawPointer { Unmanaged.passUnretained(self).toOpaque() }

    private nonisolated static func fire(_ pointer: UnsafeMutableRawPointer?) {
        guard let pointer else { return }
        let events = Unmanaged<SystemEvents>.fromOpaque(pointer).takeUnretainedValue()
        MainActor.assumeIsolated { events.onChange() }
    }

    private func watchBattery() {
        guard let source = IOPSNotificationCreateRunLoopSource({ SystemEvents.fire($0) }, pointer)?.takeRetainedValue()
        else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    // kIOPMMessageClamshellStateChange, a macro Swift can't import.
    private nonisolated static let lidChanged: UInt32 = 0xE003_4100

    private func watchLid() {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != 0, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        defer { IOObjectRelease(root) }
        notificationPort = port
        IONotificationPortSetDispatchQueue(port, .main)
        IOServiceAddInterestNotification(
            port, root, kIOGeneralInterest,
            { pointer, _, message, _ in
                if message == SystemEvents.lidChanged { SystemEvents.fire(pointer) }
            }, pointer, &rootNotification)
    }
}
