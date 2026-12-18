import Foundation
import Observation

@MainActor
@Observable
final class SettingsStore {
    private enum Keys {
        static let menuBarModules = "statusViewer.menuBarModules"
        static let popoverModules = "statusViewer.popoverModules"
        static let moduleOrder = "statusViewer.moduleOrder"
        static let menuBarStyle = "statusViewer.menuBarStyle"
        static let refreshInterval = "statusViewer.refreshInterval"
        static let language = "statusViewer.language"
    }

    var menuBarModules: Set<MetricModule> {
        didSet { saveSet(menuBarModules, forKey: Keys.menuBarModules) }
    }

    var popoverModules: Set<MetricModule> {
        didSet { saveSet(popoverModules, forKey: Keys.popoverModules) }
    }

    var moduleOrder: [MetricModule] {
        didSet {
            UserDefaults.standard.set(moduleOrder.map(\.rawValue), forKey: Keys.moduleOrder)
        }
    }

    var menuBarStyle: MenuBarStyle {
        didSet { UserDefaults.standard.set(menuBarStyle.rawValue, forKey: Keys.menuBarStyle) }
    }

    var refreshInterval: Double {
        didSet { UserDefaults.standard.set(refreshInterval, forKey: Keys.refreshInterval) }
    }

    var launchAtLogin: Bool {
        didSet { Self.setLaunchAtLogin(enabled: launchAtLogin) }
    }

    var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Keys.language) }
    }

    var l10n: L10n {
        L10n(lang: language.resolved)
    }

    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/local.status-viewer.app.plist")
    }

    init() {
        if let loadedMenuBar = Self.loadSet(forKey: Keys.menuBarModules) {
            self.menuBarModules = loadedMenuBar
        } else {
            self.menuBarModules = [.cpu, .gpu, .memory, .network]
        }

        if let loadedPopover = Self.loadSet(forKey: Keys.popoverModules) {
            self.popoverModules = loadedPopover
        } else {
            self.popoverModules = Set(MetricModule.allCases)
        }

        if let rawOrder = UserDefaults.standard.stringArray(forKey: Keys.moduleOrder) {
            var parsed = rawOrder.compactMap(MetricModule.init(rawValue:))
            for module in MetricModule.allCases where !parsed.contains(module) {
                parsed.append(module)
            }
            self.moduleOrder = parsed
        } else {
            self.moduleOrder = MetricModule.allCases
        }

        if let rawStyle = UserDefaults.standard.string(forKey: Keys.menuBarStyle),
           let parsed = MenuBarStyle(rawValue: rawStyle) {
            self.menuBarStyle = parsed
        } else {
            self.menuBarStyle = .stacked
        }

        let storedInterval = UserDefaults.standard.double(forKey: Keys.refreshInterval)
        if storedInterval.isFinite && storedInterval >= 0.5 {
            self.refreshInterval = min(30.0, storedInterval)
        } else {
            self.refreshInterval = 2.0
        }
        self.launchAtLogin = FileManager.default.fileExists(atPath: Self.launchAgentURL.path)

        if let rawLang = UserDefaults.standard.string(forKey: Keys.language),
           let parsedLang = AppLanguage(rawValue: rawLang) {
            self.language = parsedLang
        } else {
            self.language = .auto
        }
    }

    func isShownInMenuBar(_ module: MetricModule) -> Bool {
        menuBarModules.contains(module)
    }

    func setMenuBar(_ module: MetricModule, enabled: Bool) {
        if enabled {
            menuBarModules.insert(module)
        } else {
            menuBarModules.remove(module)
        }
    }

    func isShownInPopover(_ module: MetricModule) -> Bool {
        popoverModules.contains(module)
    }

    func setPopover(_ module: MetricModule, enabled: Bool) {
        if enabled {
            popoverModules.insert(module)
        } else {
            popoverModules.remove(module)
        }
    }

    func moveModule(from source: MetricModule, to destination: MetricModule) {
        guard source != destination,
              let fromIndex = moduleOrder.firstIndex(of: source),
              let toIndex = moduleOrder.firstIndex(of: destination) else {
            return
        }
        var updated = moduleOrder
        let item = updated.remove(at: fromIndex)
        updated.insert(item, at: toIndex)
        moduleOrder = updated
    }

    func resetDefaults() {
        menuBarModules = [.cpu, .gpu, .memory, .network]
        popoverModules = Set(MetricModule.allCases)
        moduleOrder = MetricModule.allCases
        menuBarStyle = .stacked
        refreshInterval = 2.0
        language = .auto
    }

    private static func setLaunchAtLogin(enabled: Bool) {
        let url = launchAgentURL
        let fm = FileManager.default
        if enabled {
            let defaultExecutable = URL(fileURLWithPath: "/Applications/StatusViewer.app/Contents/MacOS/StatusViewer")
            let candidateURL: URL
            if fm.isExecutableFile(atPath: defaultExecutable.path) {
                candidateURL = defaultExecutable
            } else if let bundleExec = Bundle.main.executableURL, fm.isExecutableFile(atPath: bundleExec.path) {
                candidateURL = bundleExec
            } else {
                return
            }

            let resolvedURL = candidateURL.resolvingSymlinksInPath()
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: resolvedURL.path, isDirectory: &isDir), !isDir.boolValue else {
                return
            }

            let plist: [String: Any] = [
                "Label": "local.status-viewer.app",
                "ProgramArguments": [resolvedURL.path],
                "RunAtLoad": true,
                "KeepAlive": false,
                "ProcessType": "Interactive"
            ]
            try? fm.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
                try? data.write(to: url, options: .atomic)
                try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            }
        } else {
            try? fm.removeItem(at: url)
        }
    }

    private func saveSet(_ set: Set<MetricModule>, forKey key: String) {
        let rawValues = set.map(\.rawValue)
        UserDefaults.standard.set(rawValues, forKey: key)
    }

    private static func loadSet(forKey key: String) -> Set<MetricModule>? {
        guard let rawValues = UserDefaults.standard.stringArray(forKey: key) else {
            return nil
        }
        return Set(rawValues.compactMap(MetricModule.init(rawValue:)))
    }
}
