import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore()
    private let engine = MetricsEngine()
    private var statusBarController: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        engine.start(settings: settings)
        statusBarController = StatusBarController(engine: engine, settings: settings)
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine.stop()
    }
}

@main
struct StatusViewerMain {
    static func main() {
        MainActor.assumeIsolated {
            let app = NSApplication.shared
            let delegate = AppDelegate()
            app.delegate = delegate
            app.run()
        }
    }
}
