// Bean — a tiny menu bar toggle for `caffeinate`.
// Left-click: toggle. Right-click (or ⌃-click): menu.

import AppKit
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var caffeinate: Process?

    private var isActive: Bool { caffeinate?.isRunning == true }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stop()
    }

    // MARK: - Actions

    @objc private func clicked() {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showMenu()
        } else {
            toggle()
        }
    }

    @objc private func toggle() {
        isActive ? stop() : start()
    }

    private func start() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        // -w: exit automatically when this app exits.
        p.arguments = ["-w", String(ProcessInfo.processInfo.processIdentifier)]
        p.terminationHandler = { [weak self] proc in
            let pid = proc.processIdentifier
            Task { @MainActor in
                guard let self, self.caffeinate?.processIdentifier == pid else { return }
                self.caffeinate = nil
                self.refresh()
            }
        }
        do {
            try p.run()
            caffeinate = p
        } catch {
            NSSound.beep()
        }
        refresh()
    }

    private func stop() {
        caffeinate?.terminate()
        caffeinate = nil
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
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
    }

    // MARK: - Icon

    private func refresh() {
        guard let button = statusItem.button else { return }
        button.image = Self.beanIcon(filled: isActive)
        let label = isActive ? "Bean: keeping Mac awake" : "Bean: off"
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    /// 18×18 pt template image of a tilted coffee bean.
    static func beanIcon(filled: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let transform = NSAffineTransform()
            transform.translateX(by: 9, yBy: 9)
            transform.rotate(byDegrees: -30)
            transform.concat()

            // Bean body
            let bean = NSBezierPath(ovalIn: NSRect(x: -6, y: -7.75, width: 12, height: 15.5))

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
                // Punch the crease out of the filled bean.
                NSGraphicsContext.current?.compositingOperation = .clear
                crease.lineWidth = 2
                crease.stroke()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
            } else {
                bean.lineWidth = 1.5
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
