// Bean — a tiny menu bar toggle to keep your Mac awake.
// Left-click: toggle. Right-click (or ⌃-click): menu.

import AppKit
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let keepDisplayAwakeKey = "keepDisplayAwake"
    private static let activeIcon = beanIcon(filled: true)
    private static let inactiveIcon = beanIcon(filled: false)

    private var statusItem: NSStatusItem!
    private var activity: NSObjectProtocol?
    private var isMenuOpen = false

    private var isActive: Bool { activity != nil }

    private var keepDisplayAwake: Bool {
        get { UserDefaults.standard.bool(forKey: Self.keepDisplayAwakeKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.keepDisplayAwakeKey) }
    }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run only once, e.g. when Bean is opened from the DMG while the installed copy is running.
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .filter { $0 != .current }
        if !others.isEmpty {
            NSApp.terminate(nil)
            return
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(toggle) // used by accessibility (VoiceOver press)

        // Handle clicks on mouse-down, like native menu bar items. Doing it here instead of in the
        // button's action keeps the button from tracking the click, which would otherwise swallow
        // the next click after the menu closes.
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self,
                  !self.isMenuOpen,
                  !event.modifierFlags.contains(.command),
                  event.window == self.statusItem.button?.window
            else { return event }
            if event.type == .rightMouseDown || event.modifierFlags.contains(.control) {
                self.showMenu()
            } else {
                self.toggle()
            }
            return nil
        }
        refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stop()
    }

    // MARK: - Actions

    @objc private func toggle() {
        isActive ? stop() : start()
    }

    @objc private func toggleDisplayAwake() {
        keepDisplayAwake.toggle()
        if isActive {
            start()
        }
    }

    private func start() {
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
        refresh()
    }

    private func stop() {
        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
        refresh()
    }

    // MARK: - Menu

    private func showMenu() {
        let menu = NSMenu()

        let toggleItem = NSMenuItem(title: "Keep Awake", action: #selector(toggle), keyEquivalent: "")
        toggleItem.target = self
        toggleItem.state = isActive ? .on : .off
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        let displayItem = NSMenuItem(title: "Keep Display Awake", action: #selector(toggleDisplayAwake), keyEquivalent: "")
        displayItem.target = self
        displayItem.state = keepDisplayAwake ? .on : .off
        menu.addItem(displayItem)

        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
        loginItem.target = self
        switch SMAppService.mainApp.status {
        case .enabled: loginItem.state = .on
        case .requiresApproval: loginItem.state = .mixed // clicking opens System Settings
        default: loginItem.state = .off
        }
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Bean", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        // Pop up during the mouse-down, so click-release and press-drag-release both work.
        // Placed below the menu bar, left-aligned with the item; menus float a bit lower since macOS 26.
        guard let button = statusItem.button, let frame = button.window?.frame else { return }
        let gap: CGFloat = if #available(macOS 26, *) { 7 } else { 0 }
        isMenuOpen = true
        defer { isMenuOpen = false }
        button.highlight(true)
        menu.popUp(positioning: nil, at: NSPoint(x: frame.minX, y: frame.minY - gap), in: nil)
        button.highlight(false)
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
        let label = isActive
            ? "Bean: keeping \(keepDisplayAwake ? "Mac and display" : "Mac") awake"
            : "Bean: off"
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
