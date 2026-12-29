import CoreGraphics
import Foundation
import IOKit.ps
import IOKit.pwr_mgt

@MainActor
public final class Mac: Machine {
    private var assertion: IOPMAssertionID?

    public init() {}

    public var conditions: Conditions {
        var result = Conditions(tooHot: ProcessInfo.processInfo.thermalState == .critical)
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return result }
        let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        result.onBattery = source == kIOPMBatteryPowerKey
        let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] ?? []
        for item in list {
            guard let details = IOPSGetPowerSourceDescription(info, item)?.takeUnretainedValue() as? [String: Any],
                details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let current = details[kIOPSCurrentCapacityKey] as? Int,
                let maximum = details[kIOPSMaxCapacityKey] as? Int, maximum > 0
            else { continue }
            result.batteryPercent = current * 100 / maximum
        }
        return result
    }

    public var lidClosed: Bool { Self.powerFlag("AppleClamshellState") }

    public var hasExternalDisplay: Bool {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(16, &displays, &count) == .success else { return false }
        return displays.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) == 0 }
    }

    public func setIdleSleepPrevented(_ prevented: Bool) {
        if prevented, assertion == nil {
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertPreventUserIdleSystemSleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Sowlic is keeping this Mac awake" as CFString, &id)
            if result == kIOReturnSuccess { assertion = id }
        } else if !prevented, let id = assertion {
            IOPMAssertionRelease(id)
            assertion = nil
        }
    }

    public func sleepNow() { Shell.run("/usr/bin/pmset", ["sleepnow"], wait: false) }
    public func sleepDisplay() { Shell.run("/usr/bin/pmset", ["displaysleepnow"], wait: false) }

    static func powerFlag(_ key: String) -> Bool {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != 0 else { return false }
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, key as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Bool ?? false
    }
}

enum Shell {
    @discardableResult
    static func run(_ path: String, _ arguments: [String], wait: Bool = true) -> Bool {
        let process = Process()
        process.executableURL = URL(filePath: path)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return false }
        guard wait else { return true }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }
}
