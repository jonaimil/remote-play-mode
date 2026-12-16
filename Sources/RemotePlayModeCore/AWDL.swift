import Foundation

/// Reads and switches awdl0 (the Wi-Fi side channel used by AirDrop/Handoff/AirPlay).
public enum AWDL {
    public static let interface = "awdl0"
    public static let sudoersPath = "/etc/sudoers.d/remote-play-mode"

    /// Current up/down state, read straight from the kernel (no process spawned).
    public static func isUp() -> Bool? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var cursor = list
        while let entry = cursor {
            if String(cString: entry.pointee.ifa_name) == interface {
                return entry.pointee.ifa_flags & UInt32(IFF_UP) != 0
            }
            cursor = entry.pointee.ifa_next
        }
        return nil
    }

    /// Switches awdl0 via the narrow passwordless sudo rule. Only spawns ifconfig when a change is needed.
    @discardableResult
    public static func set(up: Bool) -> Bool {
        if let current = isUp(), current == up { return true }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        p.arguments = ["-n", "/sbin/ifconfig", interface, up ? "up" : "down"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    public static var hasPermission: Bool { FileManager.default.fileExists(atPath: sudoersPath) }

    /// The sudoers line: this user may run exactly these two commands as root, nothing else.
    public static func sudoersRule(user: String) -> String {
        "\(user) ALL=(root) NOPASSWD: /sbin/ifconfig \(interface) down, /sbin/ifconfig \(interface) up\n"
    }
}
