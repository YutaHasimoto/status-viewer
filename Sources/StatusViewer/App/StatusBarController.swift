import AppKit
import SwiftUI

@MainActor
final class StatusBarController: NSObject {
    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private let engine: MetricsEngine
    private let settings: SettingsStore

    init(engine: MetricsEngine, settings: SettingsStore) {
        self.engine = engine
        self.settings = settings
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem.autosaveName = "local.status-viewer.main"
        self.popover = NSPopover()
        super.init()

        setupPopover()
        setupStatusItem()

        engine.onMetricsUpdated = { [weak self] in
            self?.renderStatusItemImage()
        }
        renderStatusItemImage()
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
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(togglePopover(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    func renderStatusItemImage() {
        guard let button = statusItem.button else { return }

        let content = MenuBarLabelView(engine: engine, settings: settings)
            .foregroundStyle(.black)
            .environment(\.colorScheme, .light)

        let scale = max(2.0, NSScreen.main?.backingScaleFactor ?? 2.0)
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale

        guard let cgImage = renderer.cgImage else { return }
        let logicalSize = NSSize(
            width: CGFloat(cgImage.width) / scale,
            height: CGFloat(cgImage.height) / scale
        )
        let image = NSImage(cgImage: cgImage, size: logicalSize)
        image.isTemplate = true
        button.image = image
    }

    private func handleSettingsChanged() {
        engine.reschedule(interval: settings.refreshInterval)
        engine.sampleAll(forceAll: true)
        renderStatusItemImage()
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
