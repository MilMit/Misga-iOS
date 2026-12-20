import Foundation

enum FilterAction: String, Codable, CaseIterable { case allow, junk, promotion, transaction }
enum RuleCategory: String, Codable, CaseIterable { case normal, unknown, promotion, spam, scam, transaction, banking, otp, government, delivery, personal }
enum RuleListType: String, Codable, CaseIterable { case allow, block }
enum MatchKind: String, Codable, CaseIterable { case exact, contains, prefix, suffix, regex }
enum MatchTarget: String, Codable, CaseIterable { case sender, body }
enum FilterMode: String, Codable, CaseIterable { case safe, balanced, strict, compatibility }
typealias RulePriority = Int

struct FilterRule: Codable, Equatable {
    var id = UUID().uuidString
    var name = ""
    var nameFA = ""
    var description = ""
    var pattern = ""
    var kind = MatchKind.contains
    var target = MatchTarget.body
    var sender: String?
    var category = RuleCategory.spam
    var action = FilterAction.junk
    var list = RuleListType.block
    var priority: RulePriority = 0
    var confidence = 100
    var enabled = true
    var source = "user"
    var revision = "1"
    var schema = 1
    var created = String(ISO8601DateFormatter().string(from: Date()).prefix(10))
    var updated = String(ISO8601DateFormatter().string(from: Date()).prefix(10))
}

struct RulePack: Codable {
    var schema: Int
    var version: String
    var rules: [FilterRule]
}

struct SenderPreference: Codable { var address: String; var action: FilterAction }
struct Preferences: Codable {
    var schema = 1
    var mode = FilterMode.balanced
    var joinSpaces = false
    var automaticUpdates = false
    var legacyDark = false
    var custom: [FilterRule] = []
    var hidden: [String] = []
    var senders: [SenderPreference] = []

    func rules(in pack: RulePack) -> [FilterRule] {
        let replaced = Set(custom.map(\.id) + hidden)
        return pack.rules.filter { !replaced.contains($0.id) } + custom
    }
}

struct FilterResult: Equatable {
    let action: FilterAction
    let category: RuleCategory
    let confidence: Int
    let ids: [String]
    let explanation: String
    static let uncertain = FilterResult(action: .allow, category: .unknown, confidence: 0, ids: [], explanation: "insufficient")
}

enum DataIssue: String, LocalizedError {
    case schema, size, duplicate, conflict, pattern, value, storage, signature, version, network
    var errorDescription: String? { NSLocalizedString("error." + rawValue, comment: "") }
}

struct SemanticVersion: Comparable {
    let parts: [Int]
    init?(_ string: String) {
        let fields = string.split(separator: ".", omittingEmptySubsequences: false)
        guard fields.count == 3, fields.allSatisfy({ !$0.isEmpty && $0.count <= 8 && $0.allSatisfy { ("0"..."9").contains($0) } && ($0 == "0" || $0.first != "0") }) else { return nil }
        parts = fields.compactMap { Int($0) }
    }
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.parts.lexicographicallyPrecedes(rhs.parts) }
}
