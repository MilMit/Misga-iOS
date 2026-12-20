import Foundation

struct Snapshot: Codable {
    var schema = 1
    var settings = Preferences()
    var installed: RulePack?
    var previous: RulePack?
}

enum Files {
    static let limit = 4 * 1024 * 1024
    static func read(_ url: URL, limit: Int = limit) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { handle.closeFile() }
        let data = handle.readData(ofLength: limit + 1)
        guard data.count <= limit else { throw DataIssue.size }
        return data
    }
}

final class RuleStore {
    let embedded: RulePack
    let url: URL?
    init(bundle: Bundle = .main) throws {
        guard let rules = bundle.url(forResource: "Misga-Rules", withExtension: "json") else { throw DataIssue.storage }
        embedded = try JSONDecoder().decode(RulePack.self, from: Files.read(rules))
        #if os(iOS)
        let group = bundle.object(forInfoDictionaryKey: "MisgaAppGroup") as? String
        url = group.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }?.appendingPathComponent("snapshot.json")
        #else
        url = nil
        #endif
    }
    init(embedded: RulePack, url: URL?) { self.embedded = embedded; self.url = url }
    func load() throws -> Snapshot {
        guard let url = url else { return Snapshot() }
        do {
            let value = try JSONDecoder().decode(Snapshot.self, from: Files.read(url))
            guard value.schema == 1 else { throw DataIssue.schema }
            return value
        } catch let error as NSError where error.domain == NSCocoaErrorDomain && [NSFileReadNoSuchFileError, NSFileNoSuchFileError].contains(error.code) {
            return Snapshot()
        }
    }
    func save(_ value: Snapshot) throws {
        guard let url = url else { throw DataIssue.storage }
        _ = try PreparedFilterRules(pack: value.installed ?? embedded, preferences: value.settings)
        let data = try JSONEncoder().encode(value)
        guard data.count <= Files.limit else { throw DataIssue.size }
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }
}

final class FilterRulesCache {
    private let store: RuleStore
    private let lock = NSLock()
    private var inode: UInt64?
    private var engine: SmsFilterEngine?
    init(store: RuleStore) { self.store = store }
    func current() -> SmsFilterEngine? {
        lock.lock()
        defer { lock.unlock() }
        let marker = store.url.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.systemFileNumber] as? NSNumber }?.uint64Value
        if let engine = engine, inode == marker { return engine }
        do {
            let snapshot = try store.load()
            engine = try SmsFilterEngine(pack: snapshot.installed ?? store.embedded, preferences: snapshot.settings)
            inode = marker
        } catch { engine = nil }
        return engine
    }
}

struct AndroidRule: Decodable {
    var id: Int64?
    var name: String
    var pattern: String
    var isRegex: Bool?
    var action: String?
    var listType: String?
    var isEnabled: Bool?
    var category: String?
    var senderTarget: String?
    var description: String?
    func converted() throws -> FilterRule {
        let categories = ["CUSTOM", "PROMO_PREFIX", "SPAM_KEYWORD", "FINANCIAL_SCAM", "OTP_ALLOWLIST", "CUSTOM_ALLOWLIST"]
        guard categories.contains(category ?? "CUSTOM"), ["ALLOWLIST","BLOCKLIST"].contains(listType ?? "BLOCKLIST"),
              ["NORMAL","SILENT","SPAM"].contains(action ?? "SPAM") else { throw DataIssue.value }
        var r = FilterRule()
        if let id = id { r.id = String(id) }
        r.name = name
        r.pattern = pattern
        r.kind = isRegex == false ? .contains : .regex
        r.target = category == "PROMO_PREFIX" ? .sender : .body
        r.list = listType == "ALLOWLIST" ? .allow : .block
        r.action = r.list == .allow || action == "NORMAL" || action == "SILENT" ? .allow : .junk
        r.category = category == "OTP_ALLOWLIST" ? .otp : category == "FINANCIAL_SCAM" ? .scam : .unknown
        r.enabled = isEnabled ?? true
        r.sender = senderTarget
        r.description = description ?? ""
        return r
    }
}

struct SenderBackup: Codable {
    let schema: Int
    let senderPreferences: [SenderPreference]
}

struct ModePreset: Codable {
    let schema: Int
    let filteringMode: FilterMode
    let joinSpaces: Bool
}

enum Backup {
    static func decode(_ data: Data, current: Preferences, pack: RulePack) throws -> Preferences {
        guard data.count <= Files.limit else { throw DataIssue.size }
        let decoder = JSONDecoder()
        var result = current
        if let senders = try? decoder.decode(SenderBackup.self, from: data) {
            guard senders.schema == 1 else { throw DataIssue.schema }
            result.senders = senders.senderPreferences
        } else if let preset = try? decoder.decode(ModePreset.self, from: data) {
            guard preset.schema == 1 else { throw DataIssue.schema }
            result.mode = preset.filteringMode
            result.joinSpaces = preset.joinSpaces
        } else if let incoming = try? decoder.decode(Preferences.self, from: data) {
            result = incoming
        } else {
            let rules: [FilterRule]
            if let native = try? decoder.decode(RulePack.self, from: data) {
                guard native.schema == 1 else { throw DataIssue.schema }
                rules = native.rules
            } else if let native = try? decoder.decode([FilterRule].self, from: data) { rules = native }
            else {
                let base = Dictionary(uniqueKeysWithValues: pack.rules.map { ($0.id, $0) })
                rules = try decoder.decode([AndroidRule].self, from: data).map { legacy in
                    let rule = try legacy.converted()
                    if var original = base[rule.id], original.pattern == rule.pattern, original.kind == rule.kind,
                       original.target == rule.target, original.list == rule.list, rule.sender == nil,
                       legacy.action == nil || legacy.action == (original.list == .allow ? "NORMAL" : "SPAM") {
                        original.enabled = rule.enabled
                        original.name = rule.name
                        return original
                    }
                    return rule
                }
            }
            let incoming = Set(rules.map(\.id))
            result.custom.removeAll { incoming.contains($0.id) }
            result.custom += rules
            result.hidden.removeAll { incoming.contains($0) }
        }
        struct Condition: Hashable { var pattern: String; var kind: MatchKind; var target: MatchTarget; var sender: String? }
        var seen: [Condition: FilterAction] = [:]
        for rule in result.rules(in: pack) where rule.enabled {
            let key = Condition(pattern: rule.kind == .regex ? rule.pattern : Persian.text(rule.pattern).lowercased(),
                                kind: rule.kind, target: rule.target, sender: rule.sender.map(Persian.sender))
            if let action = seen.updateValue(rule.action, forKey: key) {
                throw action == rule.action ? DataIssue.duplicate : DataIssue.conflict
            }
        }
        _ = try PreparedFilterRules(pack: pack, preferences: result)
        return result
    }
}
