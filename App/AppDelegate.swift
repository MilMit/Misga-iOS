import UIKit

func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }
let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
var usesPersian: Bool { Bundle.main.preferredLocalizations.first == "fa" }
func ruleName(_ rule: FilterRule) -> String { usesPersian && !rule.nameFA.isEmpty ? rule.nameFA : rule.name }

final class AppState {
    let store: RuleStore
    var snapshot: Snapshot
    var notice: String?
    var lastTest: FilterResult?
    var checking = false
    var pack: RulePack { snapshot.installed ?? store.embedded }
    var rules: [FilterRule] { snapshot.settings.rules(in: pack) }
    init() throws {
        store = try RuleStore()
        do { snapshot = try store.load(); _ = try PreparedFilterRules(pack: snapshot.installed ?? store.embedded, preferences: snapshot.settings) }
        catch { snapshot = Snapshot(); notice = L("Configuration could not be read. Restore defaults in Settings.") }
    }
    func change(_ update: (inout Snapshot) throws -> Void) throws {
        var next = snapshot
        try update(&next)
        try store.save(next)
        snapshot = next
        notice = nil
    }
    func update(_ callback: @escaping (String) -> Void) {
        guard !checking else { return callback(L("Checking for updates")) }
        checking = true
        RuleUpdater.check { result in DispatchQueue.main.async {
            defer { self.checking = false }
            do {
                let (new, notes) = try result.get()
                guard let current = SemanticVersion(self.pack.version), let version = SemanticVersion(new.version), version > current else { return callback(L("No newer rules")) }
                try self.change { $0.previous = self.pack; $0.installed = new }
                callback(notes)
            } catch { callback(error.localizedDescription) }
        } }
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    var state: AppState?
    private var lastCheck = Date.distantPast
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        self.window = window
        do {
            let state = try AppState()
            self.state = state
            let home = Dashboard(state: state, page: .home)
            let navigation = UINavigationController(rootViewController: home)
            navigation.navigationBar.prefersLargeTitles = true
            navigation.view.tintColor = UIColor(red: 0.0, green: 0.48, blue: 0.43, alpha: 1)
            window.rootViewController = navigation
            if !UserDefaults.standard.bool(forKey: "didShowGuide") {
                navigation.pushViewController(Dashboard(state: state, page: .guide), animated: false)
                UserDefaults.standard.set(true, forKey: "didShowGuide")
            }
        } catch {
            let view = UIViewController()
            let label = UILabel()
            label.text = L("The bundled rules could not be loaded.")
            label.numberOfLines = 0
            label.textAlignment = .center
            view.view = label
            window.rootViewController = view
        }
        window.makeKeyAndVisible()
        return true
    }
    func applicationDidBecomeActive(_ application: UIApplication) {
        if let state = state, state.snapshot.settings.automaticUpdates, Date().timeIntervalSince(lastCheck) > 86400 {
            lastCheck = Date()
            state.update { state.notice = $0 }
        }
    }
}

extension UIViewController {
    func message(_ text: String) {
        let alert = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("OK"), style: .default))
        present(alert, animated: true)
    }
    func choose(_ title: String, items: [String], selected: @escaping (Int) -> Void) {
        let controller = UIAlertController(title: L(title), message: nil, preferredStyle: .actionSheet)
        for (index, item) in items.enumerated() {
            controller.addAction(UIAlertAction(title: item, style: .default) { _ in selected(index) })
        }
        controller.addAction(UIAlertAction(title: L("Cancel"), style: .cancel))
        controller.popoverPresentationController?.sourceView = view
        controller.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        present(controller, animated: true)
    }
    func confirm(_ title: String, action: @escaping () -> Void) {
        let alert = UIAlertController(title: L(title), message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: L("Confirm"), style: .destructive) { _ in action() })
        present(alert, animated: true)
    }
}
