import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var state: AppState!
    private var iconObservation: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let state = AppState()
        self.state = state

        // Menu bar: icon only (whale mark), no text. SPEC §5.
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleProportionallyDown
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "DeepSeek Balance"
            button.setAccessibilityLabel("DeepSeek Balance")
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
        button.setAccessibilityLabel(below ? "DeepSeek Balance, below threshold" : "DeepSeek Balance")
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
