import UIKit

enum Page: String {
    case home = "Misga", guide = "Setup guide", studio = "Filter Studio", allow = "Allowlist", block = "Blocklist"
    case categories = "Categories", senders = "Sender preferences", lab = "Test Lab", updates = "Rule updates"
    case files = "Import and export", settings = "Settings", privacy = "Privacy", diagnostics = "Diagnostics", about = "About"
}

final class Dashboard: UITableViewController, UISearchResultsUpdating, UIDocumentPickerDelegate {
    struct Row {
        var title: String
        var detail: String = ""
        var tap: (() -> Void)?
    }
    let state: AppState
    let page: Page
    var category: RuleCategory?
    var rows: [Row] = []
    var query = ""
    var sortByPriority = false
    private var exportURL: URL?
    init(state: AppState, page: Page) {
        self.state = state
        self.page = page
        super.init(style: .grouped)
        title = L(page.rawValue)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.estimatedRowHeight = 64
        tableView.rowHeight = UITableView.automaticDimension
        if [.studio, .allow, .block].contains(page) {
            let search = UISearchController(searchResultsController: nil)
            search.obscuresBackgroundDuringPresentation = false
            search.searchResultsUpdater = self
            navigationItem.searchController = search
            definesPresentationContext = true
            navigationItem.rightBarButtonItems = [UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(newRule)),
                UIBarButtonItem(title: L("Sort"), style: .plain, target: self, action: #selector(sort))]
        }
    }
    override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); refresh() }
    func updateSearchResults(for searchController: UISearchController) { query = searchController.searchBar.text ?? ""; refresh() }
    @objc func sort() { sortByPriority.toggle(); refresh() }
    @objc func newRule() {
        var rule = FilterRule()
        if page == .allow { rule.list = .allow; rule.action = .allow }
        if let category = category { rule.category = category }
        editor(rule)
    }
    func editor(_ rule: FilterRule) { navigationController?.pushViewController(RuleEditor(state: state, rule: rule), animated: true) }
    func go(_ target: Page, category: RuleCategory? = nil) {
        let controller = Dashboard(state: state, page: target)
        controller.category = category
        navigationController?.pushViewController(controller, animated: true)
    }
    func write(_ update: (inout Snapshot) throws -> Void) {
        do { try state.change(update); refresh() } catch { message(error.localizedDescription) }
    }
    func refresh() {
        // Rows retain their action closures until the next refresh.
        rows.removeAll()
        func line(_ title: String, _ detail: String = "", action: (() -> Void)? = nil) { rows.append(Row(title: title, detail: detail, tap: action)) }
        func pageRow(_ page: Page) { line(L(page.rawValue)) { [weak self] in self?.go(page) } }
        let settings = state.snapshot.settings
        switch page {
        case .home:
            line(L("App version") + " " + appVersion, L("Rule database") + " " + state.pack.version)
            let active = state.rules.filter(\.enabled).count
            line(L("Enabled") + " · \(active)", L("Disabled") + " · \(state.rules.count - active)")
            line(L(settings.mode.rawValue), L(state.store.url == nil ? "Built-in rules only" : "Shared settings available"))
            if let note = state.notice { line(note) }
            if let last = state.lastTest { line(L("Last local test"), describe(last)) }
            for p: Page in [.studio,.lab,.allow,.block,.categories,.senders,.updates,.files,.settings,.guide,.privacy,.diagnostics,.about] { pageRow(p) }
        case .guide:
            line(L("Enable message filtering"), L("Open Settings, find Messages, then Unknown & Spam or Text Message Filter. Enable unknown sender filtering and select Misga."))
            line(L("Verify on your device"), L("Use an eligible SMS from an unknown sender. Settings labels depend on iOS and language."))
            line(L("Offline filtering"), L("iOS starts the extension when eligible SMS or MMS arrives. iMessage and known contacts are outside its scope."))
        case .studio, .allow, .block:
            var list = state.rules.filter { (page != .allow || $0.list == .allow) && (page != .block || $0.list == .block) && (category == nil || $0.category == category) }
            if !query.isEmpty { list = list.filter { [$0.name,$0.nameFA,$0.pattern,$0.description].contains { $0.localizedCaseInsensitiveContains(query) } } }
            list.sort { a,b in sortByPriority && a.priority != b.priority ? a.priority > b.priority : ruleName(a).localizedStandardCompare(ruleName(b)) == .orderedAscending }
            for r in list { line(ruleName(r), [L(r.category.rawValue), L(r.enabled ? "Enabled" : "Disabled"), String(r.priority)].joined(separator: " · ")) { [weak self] in self?.editor(r) } }
        case .categories:
            for c in RuleCategory.allCases { line(L(c.rawValue), String(state.rules.filter { $0.category == c }.count)) { [weak self] in self?.go(.studio, category: c) } }
        case .senders:
            line(L("Add sender")) { [weak self] in self?.editSender() }
            for sender in settings.senders { line(sender.address, L(sender.action.rawValue)) { [weak self] in self?.editSender(sender) } }
        case .lab:
            line(L("Run local test"), L("Test a sender and message against your current rules.")) { [weak self] in self?.test() }
            if let last = state.lastTest { line(L("Result"), describe(last)) }
        case .settings:
            line(L("Filtering mode"), L(settings.mode.rawValue)) { [weak self] in self?.choose("Filtering mode", items: FilterMode.allCases.map { L($0.rawValue) }) { i in self?.write { $0.settings.mode = FilterMode.allCases[i] } } }
            line(L("Strict mode may filter more legitimate messages."))
            line(L("Ignore spaces in literal matches"), L(settings.joinSpaces ? "Enabled" : "Disabled")) { [weak self] in self?.write { $0.settings.joinSpaces.toggle() } }
            if #available(iOS 13, *) {} else {
                line(L("Dark appearance"), L(settings.legacyDark ? "Enabled" : "Disabled")) { [weak self] in self?.write { $0.settings.legacyDark.toggle() } }
            }
            line(L("Restore default rules")) { [weak self] in self?.confirm("Restore default rules?") { self?.write { $0.settings.custom = []; $0.settings.hidden = [] } } }
        case .updates:
            line(L("Rule database"), state.pack.version)
            line(L("Check for updates")) { [weak self] in
                guard let self = self else { return }
                self.state.update { [weak self] outcome in self?.refresh(); self?.message(outcome) }
            }
            line(L("Check daily while active"), L(settings.automaticUpdates ? "Enabled" : "Disabled")) { [weak self] in self?.write { $0.settings.automaticUpdates.toggle() } }
            if let old = state.snapshot.previous { line(L("Roll back"), old.version) { [weak self] in self?.write { $0.installed = old; $0.previous = nil } } }
        case .files:
            line(L("Import JSON"), L("A complete backup replaces preferences. Rule imports merge by ID.")) { [weak self] in self?.pickImport() }
            for label in ["Complete backup","All rules","Allowlist","Blocklist","Custom rules","Sender preferences","Filtering preset"] {
                line(L(label)) { [weak self] in self?.export(label) }
            }
        case .privacy:
            line(L("On-device processing"), L("Message text stays in memory during evaluation. No message history, contacts, analytics or account is collected."))
            line(L("Rule updates"), L("Only the host app contacts GitHub to fetch signed rule files."))
        case .diagnostics:
            line(L("Shared storage"), L(state.store.url == nil ? "Built-in rules only" : "Shared settings available"))
            line(L("Extension selection"), L("Verify in Messages settings"))
            line(L("Export diagnostics")) { [weak self] in self?.export("Diagnostics") }
        case .about:
            line(L("App version") + " " + appVersion, "MilMit · GPL-3.0-only")
            line("mirarr-app/Misga", L("Original Android application and Persian rules"))
        }
        if #available(iOS 13, *) {} else {
            tableView.backgroundColor = settings.legacyDark ? .black : .groupTableViewBackground
            navigationController?.navigationBar.barStyle = settings.legacyDark ? .black : .default
        }
        tableView.reloadData()
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rows.count }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "row") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "row")
        let row = rows[indexPath.row]
        cell.textLabel?.text = row.title
        cell.detailTextLabel?.text = row.detail
        cell.textLabel?.font = .preferredFont(forTextStyle: .headline)
        cell.detailTextLabel?.font = .preferredFont(forTextStyle: .subheadline)
        for label in [cell.textLabel,cell.detailTextLabel] { label?.numberOfLines = 0; label?.adjustsFontForContentSizeCategory = true }
        if #available(iOS 13, *) {} else {
            let dark = state.snapshot.settings.legacyDark
            cell.backgroundColor = dark ? .darkGray : .white
            cell.textLabel?.textColor = dark ? .white : .black
            cell.detailTextLabel?.textColor = dark ? .white : .darkGray
        }
        cell.accessoryType = row.tap == nil ? .none : .disclosureIndicator
        cell.selectionStyle = row.tap == nil ? .none : .default
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        rows[indexPath.row].tap?()
    }
    func describe(_ r: FilterResult) -> String {
        [L(r.action.rawValue), L(r.category.rawValue), L(r.explanation), "\(r.confidence)/100", r.ids.joined(separator: ", ")].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    func test() {
        let alert = UIAlertController(title: L("Run local test"), message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = L("Sender") }
        alert.addTextField { $0.placeholder = L("Message") }
        alert.addAction(UIAlertAction(title: L("Test"), style: .default) { _ in
            do {
                let engine = try SmsFilterEngine(pack: self.state.pack, preferences: self.state.snapshot.settings)
                self.state.lastTest = engine.evaluate(sender: alert.textFields?[0].text ?? "", body: alert.textFields?[1].text ?? "")
                self.refresh()
            } catch { self.message(error.localizedDescription) }
        })
        alert.addAction(UIAlertAction(title: L("Cancel"), style: .cancel)); present(alert, animated: true)
    }
    func editSender(_ item: SenderPreference? = nil) {
        let alert = UIAlertController(title: L("Sender"), message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = L("Sender"); $0.text = item?.address }
        for action in FilterAction.allCases {
            alert.addAction(UIAlertAction(title: L(action.rawValue), style: .default) { _ in
                let address = alert.textFields?.first?.text ?? ""
                self.write { snapshot in
                    snapshot.settings.senders.removeAll { $0.address == item?.address }
                    snapshot.settings.senders.append(SenderPreference(address: address, action: action))
                }
            })
        }
        if let item = item { alert.addAction(UIAlertAction(title: L("Delete"), style: .destructive) { _ in self.write { $0.settings.senders.removeAll { $0.address == item.address } } }) }
        alert.addAction(UIAlertAction(title: L("Cancel"), style: .cancel)); present(alert, animated: true)
    }
    func pickImport() {
        let picker = UIDocumentPickerViewController(documentTypes: ["public.json","public.text"], in: .import)
        picker.delegate = self; present(picker, animated: true)
    }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard controller.documentPickerMode == .import, let url = urls.first else { cleanExport(); return }
        defer { try? FileManager.default.removeItem(at: url) }
        do {
            let value = try Backup.decode(Files.read(url), current: state.snapshot.settings, pack: state.pack)
            confirm("Apply imported settings?") { self.write { $0.settings = value } }
        } catch { message(error.localizedDescription) }
    }
    func cleanExport() { if let url = exportURL { try? FileManager.default.removeItem(at: url); exportURL = nil } }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { cleanExport() }
    func export(_ scope: String) {
        do {
            cleanExport()
            let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
            let data: Data
            switch scope {
            case "Diagnostics":
                data = try encoder.encode(["app":"1.0.0","rules":state.pack.version,"shared":String(state.store.url != nil),"mode":state.snapshot.settings.mode.rawValue])
            case "Sender preferences": data = try encoder.encode(SenderBackup(schema: 1, senderPreferences: state.snapshot.settings.senders))
            case "Filtering preset": data = try encoder.encode(ModePreset(schema: 1, filteringMode: state.snapshot.settings.mode, joinSpaces: state.snapshot.settings.joinSpaces))
            case "Complete backup": data = try encoder.encode(state.snapshot.settings)
            default:
                let rules = state.rules.filter { scope == "All rules" || (scope == "Custom rules" && state.snapshot.settings.custom.contains($0)) || (scope == "Allowlist" && $0.list == .allow) || (scope == "Blocklist" && $0.list == .block) }
                data = try encoder.encode(rules)
            }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("Misga-" + scope + ".json")
            try data.write(to: url, options: [.atomic,.completeFileProtection])
            exportURL = url
            let picker = UIDocumentPickerViewController(url: url, in: .exportToService)
            picker.delegate = self; present(picker, animated: true)
        } catch { message(error.localizedDescription) }
    }
}
