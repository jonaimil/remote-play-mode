import AppKit
import RemotePlayModeCore

@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var mode = Mode(autoEnabled: UserDefaults.standard.object(forKey: "autoEnabled") as? Bool ?? true)
    private var caffeinate: Process?
    private var guardTimer: Timer?
    private var didShutDown = false

    func applicationDidFinishLaunching(_ note: Notification) {
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(appLaunched(_:)), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        ws.addObserver(self, selector: #selector(appTerminated(_:)), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        ws.addObserver(self, selector: #selector(enforce), name: NSWorkspace.didWakeNotification, object: nil)

        if !AWDL.hasPermission { grantPermission() }
        let running = NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == Mode.remotePlayBundleID }
        apply(mode.handle(.appStarted(remotePlayRunning: running)))
    }

    func applicationWillTerminate(_ note: Notification) { shutDown() }

    // MARK: Events

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            apply(mode.handle(.userToggled))
        }
    }

    @objc private func appLaunched(_ note: Notification) {
        guard isRemotePlay(note) else { return }
        apply(mode.handle(.remotePlayLaunched))
    }

    @objc private func appTerminated(_ note: Notification) {
        guard isRemotePlay(note) else { return }
        apply(mode.handle(.remotePlayQuit))
    }

    private func isRemotePlay(_ note: Notification) -> Bool {
        (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier == Mode.remotePlayBundleID
    }

    // MARK: Effects

    private func apply(_ effect: Mode.Effect) {
        switch effect {
        case .turnOn: turnOn()
        case .turnOff: turnOff()
        case .none: break
        }
        refreshIcon()
    }

    private func turnOn() {
        if !AWDL.hasPermission { grantPermission() }
        enforce()
        if caffeinate == nil {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
            // -w ties it to this app: if we crash, caffeinate exits too.
            p.arguments = ["-dis", "-w", String(ProcessInfo.processInfo.processIdentifier)]
            try? p.run()
            caffeinate = p
        }
        if guardTimer == nil {
            // macOS re-enables awdl0 on its own; put it back down. Reading the state is a cheap kernel call.
            let t = Timer(timeInterval: 2, repeats: true) { _ in
                MainActor.assumeIsolated { AppController.enforceStatic() }
            }
            t.tolerance = 1
            RunLoop.main.add(t, forMode: .common)
            guardTimer = t
        }
    }

    private func turnOff() {
        guardTimer?.invalidate()
        guardTimer = nil
        caffeinate?.terminate()
        caffeinate = nil
        AWDL.set(up: true)
    }

    @objc private func enforce() {
        if mode.isOn { AppController.enforceStatic() }
    }

    private static func enforceStatic() {
        if AWDL.isUp() == true { AWDL.set(up: false) }
    }

    private func shutDown() {
        guard !didShutDown else { return }
        didShutDown = true
        _ = mode.handle(.quitting)
        turnOff()
    }

    // MARK: UI

    private var shownProgress: CGFloat?
    private var animation: Timer?

    /// Animates the badge between off (0) and on (1): ink floods in, controller punches through (~240ms).
    private func refreshIcon() {
        let on = mode.isOn
        let target: CGFloat = on ? 1 : 0
        animation?.invalidate()
        if let from = shownProgress, from != target {
            let start = Date(), duration = 0.24
            let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    let f = min(1, Date().timeIntervalSince(start) / duration)
                    self?.showIcon(progress: from + (target - from) * CGFloat(f))
                    if f >= 1 { self?.animation?.invalidate() }
                }
            }
            RunLoop.main.add(t, forMode: .common)
            animation = t
        } else {
            showIcon(progress: target)
        }
        statusItem.button?.setAccessibilityLabel(on ? "Streaming Mode on" : "Streaming Mode off")
        statusItem.button?.toolTip = on
            ? "Streaming Mode ON: AirDrop paused, Mac stays awake. Click to turn off."
            : "Streaming Mode off. Click to turn on."
    }

    private func showIcon(progress: CGFloat) {
        shownProgress = progress
        statusItem.button?.image = AppController.badgeImage(progress: progress)
    }

    static func badgeImage(progress: CGFloat, size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.scaleBy(x: size / 24, y: size / 24)
            ctx.setFillColor(NSColor.black.cgColor)
            for layer in BadgeIcon.layers(progress: progress) {
                ctx.addPath(layer)
                ctx.fillPath(using: .evenOdd)
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private func showMenu() {
        let menu = NSMenu()
        let status = NSMenuItem(title: mode.isOn ? "Streaming Mode: On" : "Streaming Mode: Off",
                                action: #selector(toggleFromMenu), keyEquivalent: "")
        status.state = mode.isOn ? .on : .off
        menu.addItem(status)
        let auto = NSMenuItem(title: "Turn on automatically with Remote Play", action: #selector(toggleAuto), keyEquivalent: "")
        auto.state = mode.autoEnabled ? .on : .off
        menu.addItem(auto)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Uninstall…", action: #selector(uninstall), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items { item.target = self }
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func toggleFromMenu() { apply(mode.handle(.userToggled)) }

    @objc private func toggleAuto() {
        mode.autoEnabled.toggle()
        UserDefaults.standard.set(mode.autoEnabled, forKey: "autoEnabled")
    }

    @objc private func quit() {
        shutDown()
        NSApp.terminate(nil)
    }

    /// Restores AirDrop, removes the permission rule (asks for the password), deletes the app and settings, quits.
    @objc private func uninstall() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Uninstall Remote Play Mode?"
        alert.informativeText = "AirDrop goes back to normal and the app is removed. macOS will ask for your password once."
        alert.addButton(withTitle: "Uninstall")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        shutDown()
        let shell = "/sbin/ifconfig awdl0 up; rm -f \(AWDL.sudoersPath)"
        let source = "do shell script \"\(shell)\" with prompt \"Remote Play Mode needs your password to remove its permission.\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if error != nil, AWDL.hasPermission { return } // cancelled: leave the app in place

        UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier ?? "local.remoteplaymode")
        try? FileManager.default.removeItem(at: Bundle.main.bundleURL)
        NSApp.terminate(nil)
    }

    // MARK: One-time permission

    /// Installs a sudoers rule allowing only `ifconfig awdl0 up/down` without a password. Asks once via the standard macOS dialog.
    private func grantPermission() {
        let rule = AWDL.sudoersRule(user: NSUserName())
        let shell = """
        t=$(mktemp) && printf '%s' '\(rule)' > "$t" && /usr/sbin/visudo -cf "$t" >/dev/null && \
        /usr/bin/install -m 0440 -o root -g wheel "$t" \(AWDL.sudoersPath); r=$?; rm -f "$t"; exit $r
        """
        let escaped = shell.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with prompt \"Remote Play Mode needs your password once, so it can pause AirDrop's Wi-Fi link during streaming.\" with administrator privileges"
        NSApp.activate()
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
    }
}

// Dev aid: `RemotePlayMode --render-frames out.png` writes the off→on animation as a filmstrip.
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--render-frames" {
    MainActor.assumeIsolated {
        let frames = 11, cell: CGFloat = 96
        let strip = NSImage(size: NSSize(width: cell * CGFloat(frames), height: cell * 2), flipped: true) { _ in
            for (row, bg) in [NSColor(white: 0.91, alpha: 1), NSColor(white: 0.11, alpha: 1)].enumerated() {
                for i in 0..<frames {
                    let r = NSRect(x: CGFloat(i) * cell, y: CGFloat(row) * cell, width: cell, height: cell)
                    bg.setFill(); r.fill()
                    let icon = AppController.badgeImage(progress: CGFloat(i) / CGFloat(frames - 1), size: 72)
                    let tinted = NSImage(size: icon.size, flipped: false) { rect in
                        icon.draw(in: rect)
                        (row == 0 ? NSColor.black : NSColor.white).set()
                        rect.fill(using: .sourceAtop)
                        return true
                    }
                    tinted.draw(in: r.insetBy(dx: 12, dy: 12))
                }
            }
            return true
        }
        let rep = NSBitmapImageRep(data: strip.tiffRepresentation!)!
        try? rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
    }
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = AppController()
app.delegate = controller
app.run()
