import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let manager = SpankManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu-bar only — hide from Dock
        NSApp.setActivationPolicy(.accessory)

        // Status bar icon
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = statusItem.button {
            if let iconPath = Bundle.main.path(forResource: "MenuBarIcon", ofType: "png"),
               let img = NSImage(contentsOfFile: iconPath) {
                img.size = NSSize(width: 18, height: 18)
                img.isTemplate = true
                btn.image = img
            } else {
                btn.title = "👋"
            }
            btn.toolTip = "Spank My Mac"
            btn.action = #selector(togglePopover(_:))
            btn.target = self
        }

        // Popover
        popover = NSPopover()
        popover.contentSize = NSSize(width: 370, height: 600)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: ContentView(manager: manager)
        )
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let btn = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: btn.bounds, of: btn, preferredEdge: .minY)
            // Activate so popover can receive keyboard events
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
