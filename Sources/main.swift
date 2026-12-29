import Cocoa
import SwiftUI

final class ClickThroughHostingView<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static var shared: AppDelegate!

    var mochiWindow: NSWindow!
    var dashboard: NSPanel?
    var statusItem: NSStatusItem!
    private var mochiToggleItem: NSMenuItem!

    func applicationDidFinishLaunching(_ note: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.accessory)
        makeMochiWindow()
        makeStatusItem()
        Brain.shared.start()
    }

    // MARK: Mochi window

    private func makeMochiWindow() {
        let size = NSSize(width: 250, height: 216)
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                         styleMask: .borderless, backing: .buffered, defer: false)
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.level = .floating
        w.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        w.contentView = ClickThroughHostingView(rootView: MochiWidget())

        let d = UserDefaults.standard
        if d.object(forKey: "mochiX") != nil {
            w.setFrameOrigin(NSPoint(x: d.double(forKey: "mochiX"), y: d.double(forKey: "mochiY")))
        }
        if d.object(forKey: "mochiX") == nil || !NSScreen.screens.contains(where: { $0.frame.intersects(w.frame) }) {
            let vf = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            w.setFrameOrigin(NSPoint(x: vf.maxX - size.width - 24, y: vf.minY + 12))
        }
        w.orderFrontRegardless()
        mochiWindow = w
    }

    func saveMochiPosition() {
        UserDefaults.standard.set(mochiWindow.frame.origin.x, forKey: "mochiX")
        UserDefaults.standard.set(mochiWindow.frame.origin.y, forKey: "mochiY")
    }

    func setMochiVisible(_ visible: Bool) {
        if visible { mochiWindow.orderFrontRegardless() } else { mochiWindow.orderOut(nil) }
    }

    // MARK: Dashboard

    @objc func toggleDashboard() {
        if let p = dashboard, p.isVisible { p.orderOut(nil); return }
        let p = dashboard ?? makeDashboard()
        dashboard = p
        positionDashboard(p)
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
    }

    @objc func quickAdd() {
        if !(dashboard?.isVisible ?? false) { toggleDashboard() }
        NSApp.activate(ignoringOtherApps: true)
        dashboard?.makeKeyAndOrderFront(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            NotificationCenter.default.post(name: .nookFocusTask, object: nil)
        }
    }

    private func makeDashboard() -> NSPanel {
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 370, height: 660),
                        styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                        backing: .buffered, defer: false)
        p.titlebarAppearsTransparent = true
        p.titleVisibility = .hidden
        p.isMovableByWindowBackground = true
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.level = .floating
        p.isOpaque = false
        p.backgroundColor = .clear
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.standardWindowButton(.miniaturizeButton)?.isHidden = true
        p.standardWindowButton(.zoomButton)?.isHidden = true
        p.contentView = NSHostingView(rootView: Dashboard())
        return p
    }

    private func positionDashboard(_ p: NSPanel) {
        let m = mochiWindow.frame
        let screen = mochiWindow.screen ?? NSScreen.main!
        let vf = screen.visibleFrame
        let size = p.frame.size
        var x = m.minX - size.width - 4
        if x < vf.minX { x = m.maxX + 4 }
        x = min(max(x, vf.minX + 8), vf.maxX - size.width - 8)
        var y = m.minY
        y = min(max(y, vf.minY + 8), vf.maxY - size.height - 8)
        p.setFrameOrigin(NSPoint(x: x, y: y))
    }

    // MARK: Menu bar

    private func makeStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🍡"
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(withTitle: "Open Nook", action: #selector(toggleDashboard), keyEquivalent: "o")
        menu.addItem(withTitle: "Quick Add Task…", action: #selector(quickAdd), keyEquivalent: "n")
        menu.addItem(withTitle: "What's next, Mochi?", action: #selector(askMochi), keyEquivalent: "")
        menu.addItem(.separator())
        mochiToggleItem = menu.addItem(withTitle: "Hide Mochi", action: #selector(toggleMochi), keyEquivalent: "")
        menu.addItem(withTitle: "Reset Mochi Position", action: #selector(resetMochi), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Nook", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        for item in menu.items where item.action != #selector(NSApplication.terminate(_:)) { item.target = self }
        statusItem.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        mochiToggleItem.title = mochiWindow.isVisible ? "Hide Mochi" : "Show Mochi"
        let n = Store.shared.openCount
        statusItem.button?.toolTip = "\(n) open task\(n == 1 ? "" : "s")"
    }

    @objc private func askMochi() {
        setMochiVisible(true)
        if let l = Brain.shared.chatter() { Brain.shared.say(l) }
    }
    @objc private func toggleMochi() { setMochiVisible(!mochiWindow.isVisible) }
    @objc private func resetMochi() {
        let vf = NSScreen.main?.visibleFrame ?? .zero
        mochiWindow.setFrameOrigin(NSPoint(x: vf.maxX - mochiWindow.frame.width - 24, y: vf.minY + 12))
        saveMochiPosition()
        setMochiVisible(true)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
