// Bean — a tiny menu bar toggle to keep your Mac awake.
// Left-click: toggle. Right-click (or ⌃-click): menu.

import AppKit
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let keepDisplayAwakeKey = "keepDisplayAwake"
    private static let activeIcon = beanIcon(filled: true)
    private static let inactiveIcon = beanIcon(filled: false)
    private static let presets: [(title: String, seconds: TimeInterval)] = [
        ("15 Minutes", 15 * 60),
        ("30 Minutes", 30 * 60),
        ("1 Hour", 60 * 60),
        ("2 Hours", 2 * 60 * 60),
    ]

    private var statusItem: NSStatusItem!
    private var activity: NSObjectProtocol?
    private var timer: Timer?
    private var endDate: Date?

    private var isActive: Bool { activity != nil }

    private var keepDisplayAwake: Bool {
        get { UserDefaults.standard.bool(forKey: Self.keepDisplayAwakeKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.keepDisplayAwakeKey) }
    }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseDown])
        refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stop()
    }

    // MARK: - Actions

    @objc private func clicked() {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseDown || event.modifierFlags.contains(.control) {
            showMenu()
        } else {
            toggle()
        }
    }

    @objc private func toggle() {
        isActive ? stop() : start()
    }

    @objc private func startPreset(_ sender: NSMenuItem) {
        guard let duration = sender.representedObject as? TimeInterval else { return }
        start(for: duration)
    }

    @objc private func toggleDisplayAwake() {
        keepDisplayAwake.toggle()
        if isActive {
            // Re-assert with updated display sleep option, preserving any active timer.
            replaceActivity()
            refresh()
        }
    }

    private func start(for duration: TimeInterval? = nil) {
        timer?.invalidate()
        timer = nil
        endDate = nil

        replaceActivity()

        if let duration {
            let fireDate = Date().addingTimeInterval(duration)
            endDate = fireDate
            let t = Timer(fire: fireDate, interval: 0, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.stop()
                }
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
        refresh()
    }

    private func replaceActivity() {
        let previous = activity
        var options: ProcessInfo.ActivityOptions = .idleSystemSleepDisabled
        if keepDisplayAwake {
            options.insert(.idleDisplaySleepDisabled)
        }
        activity = ProcessInfo.processInfo.beginActivity(
            options: options,
            reason: keepDisplayAwake ? "Keeping Mac and display awake" : "Keeping Mac awake"
        )
        if let previous {
            ProcessInfo.processInfo.endActivity(previous)
        }
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        endDate = nil
        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
        refresh()
    }

    // MARK: - Menu

    private func showMenu() {
        let menu = NSMenu()

        let toggleTitle: String
        if let endDate {
            toggleTitle = "Keep Awake (until \(endDate.formatted(date: .omitted, time: .shortened)))"
        } else {
            toggleTitle = "Keep Awake"
        }
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(toggle), keyEquivalent: "")
        toggleItem.target = self
        toggleItem.state = isActive ? .on : .off
        menu.addItem(toggleItem)

        let timerMenu = NSMenu()
        for preset in Self.presets {
            let item = NSMenuItem(title: preset.title, action: #selector(startPreset(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset.seconds
            timerMenu.addItem(item)
        }
        let timerItem = NSMenuItem(title: "Keep Awake For", action: nil, keyEquivalent: "")
        timerItem.submenu = timerMenu
        menu.addItem(timerItem)

        menu.addItem(.separator())

        let displayItem = NSMenuItem(title: "Keep Display Awake", action: #selector(toggleDisplayAwake), keyEquivalent: "")
        displayItem.target = self
        displayItem.state = keepDisplayAwake ? .on : .off
        menu.addItem(displayItem)

        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Bean", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil // so the next left-click toggles again
    }

    @objc private func toggleLogin() {
        do {
            switch SMAppService.mainApp.status {
            case .enabled:
                try SMAppService.mainApp.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            default:
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
    }

    // MARK: - Icon

    private func refresh() {
        guard let button = statusItem?.button else { return }
        button.image = isActive ? Self.activeIcon : Self.inactiveIcon
        let label: String
        if isActive {
            let target = keepDisplayAwake ? "Mac and display" : "Mac"
            if let endDate {
                label = "Bean: keeping \(target) awake until \(endDate.formatted(date: .omitted, time: .shortened))"
            } else {
                label = "Bean: keeping \(target) awake"
            }
        } else {
            label = "Bean: off"
        }
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    /// 18×18 pt template image of a tilted coffee bean.
    private static func beanIcon(filled: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let transform = NSAffineTransform()
            transform.translateX(by: 9, yBy: 9)
            transform.rotate(byDegrees: -30)
            transform.concat()

            // Bean body
            let bean = NSBezierPath(ovalIn: NSRect(x: -6, y: -7.75, width: 12, height: 15.5))
            bean.lineWidth = 1.5

            // Center crease (S-curve)
            let crease = NSBezierPath()
            crease.move(to: NSPoint(x: 0, y: -5.5))
            crease.curve(to: NSPoint(x: 0, y: 5.5),
                         controlPoint1: NSPoint(x: 3.5, y: -2.5),
                         controlPoint2: NSPoint(x: -3.5, y: 2.5))
            crease.lineCapStyle = .round

            NSColor.black.set()
            if filled {
                bean.fill()
                bean.stroke() // match outlined silhouette so the icon doesn't shrink when active
                // Punch the crease out of the filled bean.
                NSGraphicsContext.current?.compositingOperation = .clear
                crease.lineWidth = 2
                crease.stroke()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
            } else {
                bean.stroke()
                crease.lineWidth = 1.5
                crease.stroke()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // no Dock icon
app.run()
