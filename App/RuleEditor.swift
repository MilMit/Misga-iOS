import UIKit

final class RuleEditor: UIViewController {
    let state: AppState
    var rule: FilterRule
    private let stack = UIStackView()
    private let scroll = UIScrollView()
    private var inputs: [String: UITextField] = [:]
    init(state: AppState, rule: FilterRule) {
        self.state = state; self.rule = rule
        super.init(nibName: nil, bundle: nil)
        title = L("Rule editor")
    }
    required init?(coder: NSCoder) { fatalError() }
    override func viewDidLoad() {
        super.viewDidLoad()
        if #available(iOS 13, *) { view.backgroundColor = .systemBackground }
        else { view.backgroundColor = state.snapshot.settings.legacyDark ? .darkGray : .white }
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .save, target: self, action: #selector(save))
        view.addSubview(scroll); scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical; stack.spacing = 10
        scroll.addSubview(stack); stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor), scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12), stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 16), stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -16),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -32)])
        scroll.keyboardDismissMode = .interactive
        NotificationCenter.default.addObserver(self, selector: #selector(keyboard(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        field("Name", rule.name); field("Persian name", rule.nameFA); field("Description", rule.description)
        field("Pattern", rule.pattern); field("Restrict to sender", rule.sender ?? ""); field("Priority", String(rule.priority))
        option("Match type", MatchKind.allCases, rule.kind) { [weak self] in self?.rule.kind = $0 }
        option("Match target", MatchTarget.allCases, rule.target) { [weak self] in self?.rule.target = $0 }
        option("List", RuleListType.allCases, rule.list) { [weak self] in self?.rule.list = $0 }
        option("Action", FilterAction.allCases, rule.action) { [weak self] in self?.rule.action = $0 }
        option("Category", RuleCategory.allCases, rule.category) { [weak self] in self?.rule.category = $0 }
        let toggle = UISwitch(); toggle.isOn = rule.enabled; toggle.accessibilityLabel = L("Enabled")
        toggle.addTarget(self, action: #selector(toggled(_:)), for: .valueChanged)
        let label = UILabel(); label.text = L("Enabled")
        let row = UIStackView(arrangedSubviews: [label,toggle]); stack.addArrangedSubview(row)
        field("Test sender", ""); field("Test message", "")
        button("Preview", #selector(preview))
        if state.rules.contains(where: { $0.id == rule.id }) { button("Duplicate", #selector(duplicate)); button("Delete", #selector(remove)) }
    }
    @objc private func keyboard(_ event: Notification) {
        guard let end = event.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let overlap = view.bounds.intersection(view.convert(end, from: nil)).height
        scroll.contentInset.bottom = overlap
    }
    private func field(_ key: String, _ value: String) {
        let label = UILabel(); label.text = L(key); label.font = .preferredFont(forTextStyle: .caption1)
        label.adjustsFontForContentSizeCategory = true
        let input = UITextField(); input.text = value; input.accessibilityLabel = L(key); input.borderStyle = .roundedRect
        input.font = .preferredFont(forTextStyle: .body); input.adjustsFontForContentSizeCategory = true
        input.autocorrectionType = .no; input.autocapitalizationType = .none
        inputs[key] = input
        stack.addArrangedSubview(label); stack.addArrangedSubview(input)
    }
    private func button(_ title: String, _ action: Selector) {
        let b = UIButton(type: .system); b.setTitle(L(title), for: .normal)
        b.addTarget(self, action: action, for: .touchUpInside); stack.addArrangedSubview(b)
    }
    private func option<T: RawRepresentable>(_ key: String, _ values: [T], _ current: T, set: @escaping (T) -> Void) where T.RawValue == String {
        let selector = ChoiceButton(type: .system)
        selector.setTitle(L(key) + " · " + L(current.rawValue), for: .normal)
        selector.contentHorizontalAlignment = .leading
        selector.onTap = { [weak self, weak selector] in
            self?.choose(key, items: values.map { L($0.rawValue) }) { i in
                set(values[i]); selector?.setTitle(L(key) + " · " + L(values[i].rawValue), for: .normal)
            }
        }
        selector.addTarget(selector, action: #selector(ChoiceButton.tap), for: .touchUpInside)
        stack.addArrangedSubview(selector)
    }
    @objc func toggled(_ sender: UISwitch) { rule.enabled = sender.isOn }
    private func draft() throws -> Preferences {
        rule.name = inputs["Name"]?.text ?? ""; rule.nameFA = inputs["Persian name"]?.text ?? ""
        rule.description = inputs["Description"]?.text ?? ""; rule.pattern = inputs["Pattern"]?.text ?? ""
        rule.sender = inputs["Restrict to sender"]?.text.flatMap { $0.isEmpty ? nil : $0 }
        guard let priority = Int(inputs["Priority"]?.text ?? "") else { throw DataIssue.value }
        rule.priority = priority
        if rule.list == .allow { rule.action = .allow }
        rule.updated = String(ISO8601DateFormatter().string(from: Date()).prefix(10))
        var prefs = state.snapshot.settings
        for other in state.rules where other.id != rule.id && other.kind == rule.kind && other.target == rule.target && other.pattern == rule.pattern && other.sender == rule.sender && other.enabled && rule.enabled {
            throw other.action == rule.action ? DataIssue.duplicate : DataIssue.conflict
        }
        prefs.custom.removeAll { $0.id == rule.id }
        prefs.custom.append(rule)
        _ = try PreparedFilterRules(pack: state.pack, preferences: prefs)
        return prefs
    }
    @objc func save() {
        do { let value = try draft(); try state.change { $0.settings = value }; navigationController?.popViewController(animated: true) }
        catch { message(error.localizedDescription) }
    }
    @objc func preview() {
        do {
            let settings = try draft()
            let engine = try SmsFilterEngine(pack: state.pack, preferences: settings)
            let r = engine.evaluate(sender: inputs["Test sender"]?.text ?? "", body: inputs["Test message"]?.text ?? "")
            let single = RegexTestResult.test(rule: rule, sender: inputs["Test sender"]?.text ?? "", body: inputs["Test message"]?.text ?? "", preferences: settings, pack: state.pack)
            message([L(single.matches ? "Rule matches" : "Rule does not match"), L(r.action.rawValue),L(r.category.rawValue),L(r.explanation),r.ids.joined(separator: ", ")].joined(separator: " · "))
        } catch { message(error.localizedDescription) }
    }
    @objc func duplicate() {
        var copy = rule; copy.id = UUID().uuidString; copy.enabled = false
        copy.name += " (2)"; copy.source = "user"
        navigationController?.pushViewController(RuleEditor(state: state, rule: copy), animated: true)
    }
    @objc func remove() {
        confirm("Delete rule?") {
            do {
                try self.state.change { snapshot in
                    snapshot.settings.custom.removeAll { $0.id == self.rule.id }
                    if self.state.pack.rules.contains(where: { $0.id == self.rule.id }) { snapshot.settings.hidden.append(self.rule.id) }
                }
                self.navigationController?.popViewController(animated: true)
            } catch { self.message(error.localizedDescription) }
        }
    }
}

private final class ChoiceButton: UIButton {
    var onTap: (() -> Void)?
    @objc func tap() { onTap?() }
}
