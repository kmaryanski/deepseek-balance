import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var state: AppState!
    private var iconObservation: AnyCancellable?
    private var activationObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installMainMenu()
        let state = AppState()
        self.state = state

        // Menu bar: icon only (rounded-square chip mark), no text. SPEC §5.
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleProportionallyDown
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "DeepSeek API Balance"
            button.setAccessibilityLabel("DeepSeek API Balance")
        }
        statusItem = item
        updateIcon(below: state.isBelow)

        iconObservation = state.$isBelow.sink { [weak self] below in
            Task { @MainActor in self?.updateIcon(below: below) }
        }

        let host = NSHostingController(rootView: PopoverView(state: state))
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        popover.behavior = .transient
        popover.animates = true

        // Permission may have changed while the user was in System Settings: re-check whenever
        // the app becomes active so the popover's notification hint clears without a relaunch.
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.state.refreshNotificationPermission() }
        }

        state.start()
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
            return
        }
        guard let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
        popover.contentViewController?.view.window?.makeKey()
        Task { await state.refreshNotificationPermission() }
    }

    private func updateIcon(below: Bool) {
        guard let button = statusItem.button else { return }
        button.image = IconAssets.menuBarIcon(alert: below)
        button.setAccessibilityLabel(below ? "DeepSeek API Balance, below threshold" : "DeepSeek API Balance")
    }

    /// Accessory apps show no menu bar, but key equivalents such as ⌘V are still routed through
    /// main-menu items. Without an Edit menu, paste/copy/select-all do nothing in text fields.
    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit DeepSeek API Balance", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: Selector(("cut:")), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: Selector(("copy:")), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: Selector(("paste:")), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: Selector(("selectAll:")), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }
}

@main
struct DeepSeekBalanceApp {
    /// `NSApplication.delegate` is weak: this static reference keeps the delegate alive for the
    /// whole process lifetime (a local variable can be released before `run()` in release builds).
    @MainActor
    private static let delegate = AppDelegate()

    @MainActor
    static func main() {
        let application = NSApplication.shared
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
    }
}
