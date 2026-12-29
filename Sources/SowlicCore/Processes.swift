import Darwin
import Foundation

/// Thin wrappers over libproc. None of these need special permissions for your own processes.
public enum Processes {
    public struct Info {
        public let pid: Int32
        public let parent: Int32
        public let name: String
    }

    public static func all() -> [Info] {
        var pids = [Int32](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<Int32>.stride))
        return pids.prefix(max(0, Int(count))).compactMap { pid in
            guard let info = bsdInfo(pid) else { return nil }
            let name = withUnsafeBytes(of: info.pbi_name) { string($0) }
            let short = withUnsafeBytes(of: info.pbi_comm) { string($0) }
            return Info(pid: pid, parent: Int32(info.pbi_ppid), name: name.isEmpty ? short : name)
        }
    }

    public static func startTime(_ pid: Int32) -> Date? {
        bsdInfo(pid).map {
            Date(timeIntervalSince1970: Double($0.pbi_start_tvsec) + Double($0.pbi_start_tvusec) / 1_000_000)
        }
    }

    public static func path(_ pid: Int32) -> String? {
        var buffer = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        return length > 0 ? String(decoding: buffer.prefix(Int(length)), as: UTF8.self) : nil
    }

    public static func openFiles(_ pid: Int32) -> [String] {
        let stride = MemoryLayout<proc_fdinfo>.stride
        let size = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard size > 0 else { return [] }
        var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(size) / stride + 16)
        let used = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, Int32(fds.count * stride))
        guard used > 0 else { return [] }
        return fds.prefix(Int(used) / stride).compactMap { fd in
            guard fd.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) else { return nil }
            var info = vnode_fdinfowithpath()
            let length = Int32(MemoryLayout.size(ofValue: info))
            guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDVNODEPATHINFO, &info, length) == length else { return nil }
            return withUnsafeBytes(of: info.pvip.vip_path) { string($0) }
        }
    }

    private static func bsdInfo(_ pid: Int32) -> proc_bsdinfo? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        return proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size ? info : nil
    }

    private static func string(_ bytes: UnsafeRawBufferPointer) -> String {
        String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }
}
