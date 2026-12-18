import AppKit
import SwiftUI

private final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? {
        return nil
    }
}

@MainActor
final class StatusBarController: NSObject {
    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private let engine: MetricsEngine
    private let settings: SettingsStore
    private var labelHostingView: ClickThroughHostingView<MenuBarLabelView>?
    private var layoutTimer: Timer?

    init(engine: MetricsEngine, settings: SettingsStore) {
        self.engine = engine
        self.settings = settings
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem.autosaveName = "local.status-viewer.main"
        self.popover = NSPopover()
        super.init()

        setupPopover()
        setupStatusItem()
        startLayoutSync()
    }

    private func setupPopover() {
        popover.contentSize = NSSize(width: 380, height: 520)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: PopoverRootView(
                engine: engine,
                settings: settings,
                onSettingsChanged: { [weak self] in
                    self?.handleSettingsChanged()
                }
            )
        )
    }

    private func setupStatusItem() {
        guard let button = statusItem.button else { return }
        button.title = ""
        button.target = self
        button.action = #selector(togglePopover(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        let hosting = ClickThroughHostingView(
            rootView: MenuBarLabelView(engine: engine, settings: settings)
        )
        hosting.translatesAutoresizingMaskIntoConstraints = true
        button.addSubview(hosting)
        self.labelHostingView = hosting
        updateStatusItemWidth()
    }

    private func startLayoutSync() {
        layoutTimer?.invalidate()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateStatusItemWidth()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        layoutTimer = t
    }

    func updateStatusItemWidth() {
        guard let button = statusItem.button, let hosting = labelHostingView else { return }
        hosting.layoutSubtreeIfNeeded()
        let fitting = hosting.fittingSize
        let width = max(26, ceil(fitting.width) + 4)
        let height = button.bounds.height > 0 ? button.bounds.height : 24
        let yOffset = (height - fitting.height) / 2.0
        hosting.frame = NSRect(x: 2, y: yOffset, width: width - 4, height: fitting.height)
        if abs(statusItem.length - width) > 0.5 {
            statusItem.length = width
        }
    }

    private func handleSettingsChanged() {
        engine.reschedule(interval: settings.refreshInterval)
        engine.sampleAll(forceAll: true)
        DispatchQueue.main.async { [weak self] in
            self?.updateStatusItemWidth()
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            engine.sampleAll(forceAll: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}
