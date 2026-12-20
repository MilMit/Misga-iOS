import Foundation

struct RegexTestResult {
    let valid: Bool
    let matches: Bool

    static func test(rule: FilterRule, sender: String, body: String, preferences: Preferences, pack: RulePack) -> Self {
        do {
            let item = try PreparedRule(rule, preferences: preferences, trustedPatterns: Set(pack.rules.map(\.pattern)))
            let raw = rule.target == .body ? body : sender
            guard raw.utf8.count <= 8192, sender.utf8.count <= 256 else { return Self(valid: true, matches: false) }
            let normalized = Persian.text(raw, compact: preferences.joinSpaces && rule.kind != .regex, compatibility: preferences.mode == .compatibility).lowercased()
            let scoped = item.scope == nil || item.scope == Persian.sender(sender)
            return Self(valid: true, matches: scoped && (item.matches(normalized) || (rule.target == .sender && item.matches(Persian.sender(sender)))))
        } catch { return Self(valid: false, matches: false) }
    }
}
enum RuleValidationResult { case valid, invalid(DataIssue) }

struct PreparedRule {
    let rule: FilterRule
    let literal: String
    let expression: NSRegularExpression?
    let scope: String?
    init(_ rule: FilterRule, preferences: Preferences, trustedPatterns: Set<String>) throws {
        guard rule.schema == 1, !rule.id.isEmpty, !rule.name.isEmpty, rule.id.utf8.count <= 128,
              !rule.pattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              rule.pattern.utf8.count <= 2048, (0...100).contains(rule.confidence),
              (-10000...10000).contains(rule.priority), rule.list != .allow || rule.action == .allow else { throw DataIssue.value }
        self.rule = rule
        scope = rule.sender.map(Persian.sender)
        let compatibility = preferences.mode == .compatibility
        literal = Persian.text(rule.pattern, compact: preferences.joinSpaces && rule.kind != .regex, compatibility: compatibility).lowercased()
        if rule.kind == .regex {
            if !trustedPatterns.contains(rule.pattern) {
                // Reject repetition of groups, backreferences and nested unbounded scans in user expressions.
                let unsafe = #"\)\s*[+*{]|\\[1-9]|\(\?[<!=]|(?:\.\*|\.\+).*(?:\.\*|\.\+)"#
                guard rule.pattern.range(of: unsafe, options: .regularExpression) == nil else { throw DataIssue.pattern }
            }
            do { expression = try NSRegularExpression(pattern: rule.pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) }
            catch { throw DataIssue.pattern }
        } else { expression = nil }
    }
    func matches(_ value: String) -> Bool {
        switch rule.kind {
        case .exact: return value == literal
        case .contains: return value.contains(literal)
        case .prefix: return value.hasPrefix(literal)
        case .suffix: return value.hasSuffix(literal)
        case .regex:
            let deadline = ProcessInfo.processInfo.systemUptime + 0.012
            var found = false
            expression?.enumerateMatches(in: value, options: [.reportProgress], range: NSRange(value.startIndex..., in: value)) { match, _, stop in
                if match != nil { found = true }
                if found || ProcessInfo.processInfo.systemUptime >= deadline { stop.pointee = true }
            }
            return found
        }
    }
}

final class PreparedFilterRules {
    let entries: [PreparedRule]
    let preferences: Preferences
    let custom: Set<String>
    let senders: [String: FilterAction]

    init(pack: RulePack, preferences: Preferences) throws {
        guard pack.schema == 1, preferences.schema == 1, SemanticVersion(pack.version) != nil else { throw DataIssue.schema }
        let rules = preferences.rules(in: pack)
        guard rules.count <= 1024, pack.rules.count <= 1024, preferences.hidden.count <= 2048, preferences.senders.count <= 4096 else { throw DataIssue.size }
        guard Set(pack.rules.map(\.id)).count == pack.rules.count, Set(rules.map(\.id)).count == rules.count else { throw DataIssue.duplicate }
        var addresses: [String: FilterAction] = [:]
        for item in preferences.senders {
            let key = Persian.sender(item.address)
            guard !key.isEmpty, key.count <= 128 else { throw DataIssue.value }
            guard addresses.updateValue(item.action, forKey: key) == nil else { throw DataIssue.duplicate }
        }
        self.preferences = preferences
        let base = Dictionary(uniqueKeysWithValues: pack.rules.map { ($0.id, $0) })
        custom = Set(preferences.custom.filter { rule in
            guard let original = base[rule.id] else { return true }
            return rule.pattern != original.pattern || rule.action != original.action || rule.list != original.list
                || rule.kind != original.kind || rule.target != original.target || rule.sender != original.sender
        }.map(\.id))
        senders = addresses
        let trusted = Set(pack.rules.map(\.pattern))
        let compiled = try rules.enumerated().map { index, rule in
            (index, try PreparedRule(rule, preferences: preferences, trustedPatterns: trusted))
        }
        entries = compiled.filter { $0.1.rule.enabled }.sorted { a, b in
            if (a.1.scope != nil) != (b.1.scope != nil) { return a.1.scope != nil }
            if a.1.rule.priority != b.1.rule.priority { return a.1.rule.priority > b.1.rule.priority }
            return a.0 < b.0
        }.map { $0.1 }
    }
}

final class SmsFilterEngine {
    let prepared: PreparedFilterRules
    init(pack: RulePack, preferences: Preferences) throws { prepared = try PreparedFilterRules(pack: pack, preferences: preferences) }

    private static let code = try! NSRegularExpression(pattern: #"(?<![0-9])[0-9]{4,8}(?![0-9])"#)
    private static let amount = try! NSRegularExpression(pattern: #"[0-9][0-9,٬. ]*\s*(ریال|تومان)|(?:مانده|موجودی|مبلغ)\s*[:：]?\s*[0-9]"#)
    private static let link = try! NSRegularExpression(pattern: #"https?://[^\s<>]+"#, options: [.caseInsensitive])
    private static let otp = try! NSRegularExpression(pattern: #"(?i)password reset code|کد\s*تأیید|کد\s*فعال\s*سازی|رمز\s*یک\s*بار\s*مصرف|\botp\b"#)

    func evaluate(sender: String, body: String, isContact: Bool = false, protectContacts: Bool = false) -> FilterResult {
        guard body.utf8.count <= 8192, sender.utf8.count <= 256, !body.isEmpty else { return .uncertain }
        let settings = prepared.preferences
        let compat = settings.mode == .compatibility
        let text = Persian.text(body, compatibility: compat).lowercased()
        guard !text.isEmpty else { return .uncertain }
        let literal = settings.joinSpaces ? text.replacingOccurrences(of: " ", with: "") : text
        let key = Persian.sender(sender)
        let rawSender = Persian.text(sender).lowercased()
        let range = NSRange(text.startIndex..., in: text)
        func has(_ regex: NSRegularExpression) -> Bool { regex.firstMatch(in: text, range: range) != nil }
        func result(_ action: FilterAction, _ category: RuleCategory, _ ids: [String], _ reason: String, _ confidence: Int = 100) -> FilterResult {
            FilterResult(action: action, category: category, confidence: confidence, ids: ids, explanation: reason)
        }
        let deadline = ProcessInfo.processInfo.systemUptime + 0.12
        var matches: [PreparedRule] = []
        for item in prepared.entries {
            if ProcessInfo.processInfo.systemUptime > deadline { return .uncertain }
            if let scope = item.scope, scope != key { continue }
            if compat && item.rule.id.hasPrefix("ios.") { continue }
            let match: Bool
            if item.rule.target == .sender {
                match = item.matches(rawSender) || (key != rawSender && item.matches(key))
            } else {
                match = item.matches(item.rule.kind == .regex ? text : literal)
            }
            if match { matches.append(item) }
        }
        let allows = matches.filter { $0.rule.list == .allow }
        let blocks = matches.filter { $0.rule.list == .block }
        let links = Self.link.matches(in: text, range: range).compactMap { Range($0.range, in: text).map { String(text[$0]) } }
        let suspicious = links.contains { url in
            let host = URL(string: url)?.host?.lowercased() ?? ""
            return url.contains(".apk") || host == "b2n.ir" || host == "bit.ly" || host.hasPrefix("xn--")
        }
        if !compat {
            let strongRisk = suspicious || blocks.contains { $0.rule.category == .scam && !links.isEmpty }
            let promoCode = text.contains("کد تخفیف") || text.contains("discount code")
            let auth = allows.filter { $0.rule.category == .otp }
            if !promoCode, !strongRisk, EssentialStructure.hasOTP(text) || (has(Self.code) && has(Self.otp)) {
                return result(.allow, .otp, auth.map { $0.rule.id }, "essential")
            }
            if (has(Self.amount) || EssentialStructure.hasBankIdentifier(text)) && ["برداشت","واریز","انتقال وجه","تراکنش","مانده","خرید","پرداخت"].contains(where: text.contains) && !strongRisk {
                return result(.allow, .banking, [], "essential")
            }
            if !strongRisk && ["نوبت شما", "زمان مراجعه", "نتیجه آزمایش", "قطعی آب", "قطعی برق", "کد رهگیری", "بلیط شما", "بلیت شما"].contains(where: text.contains) && text.contains(where: { $0.isNumber }) {
                return result(.allow, .transaction, [], "essential")
            }
            if !links.isEmpty && links.allSatisfy({ url in
                guard let host = URL(string: url)?.host else { return false }
                return host == "adliran.ir" || host.hasSuffix(".adliran.ir")
            }) && text.contains("ابلاغ") && !suspicious {
                return result(.allow, .government, [], "essential")
            }
        }
        for item in allows {
            let r = item.rule
            if !compat && !prepared.custom.contains(r.id) {
                if r.category == .otp { continue }
                if r.id == "-106" && (suspicious || (!links.isEmpty && text.contains("پرداخت"))) { continue }
            }
            return result(.allow, r.category, [r.id], "allowRule")
        }
        let preference = prepared.senders[key]
        if let action = preference, !compat || action == .junk {
            return result(action, action == .allow ? .personal : .spam, [], "senderPreference")
        }
        if isContact && protectContacts { return result(.allow, .personal, [], "essential") }
        if let item = blocks.first(where: { prepared.custom.contains($0.rule.id) }) {
            return result(item.rule.action, item.rule.category, [item.rule.id], "customRule")
        }
        if compat {
            if let item = blocks.first { return result(.junk, item.rule.category, [item.rule.id], "upstream") }
            return preference.map { result($0, .normal, [], "senderPreference") } ?? .uncertain
        }
        var score = blocks.reduce(0) { $0 + $1.rule.confidence }
        if suspicious { score += 35 }
        if !links.isEmpty && ["فورا", "فوری", "ظرف ۲۴", "همین حالا"].contains(where: text.contains) { score += 15 }
        let threshold = settings.mode == .safe ? 90 : settings.mode == .strict ? 50 : 65
        let ids = blocks.map { $0.rule.id }
        guard score >= threshold, !blocks.isEmpty else { return result(.allow, .unknown, ids, "insufficient", min(score, 100)) }
        let category: RuleCategory = blocks.contains { $0.rule.category == .scam } ? .scam : blocks.contains { $0.rule.category == .spam } ? .spam : .promotion
        return result(category == .promotion ? .promotion : .junk, category, ids, "riskScore", min(score, 100))
    }
}

/// Structural tests run only on transient normalized input. No matched secret goes into a decision.
enum EssentialStructure {
    private static let token = #"(?:\d{3,4}[-\s]\d{3,4}|\d{4,8}|(?=[A-Z0-9]{5,8}\b)(?=[A-Z0-9]*\d)[A-Z0-9]+)"#
    private static let prefix = #"(?:کد\s*(?:ت[اأآ]یید(?:یه)?|ورود|فعال[\s\u200c]*سازی|احراز[\s\u200c]*هویت|صحت[\s\u200c]*سنجی|ثبت[\s\u200c]*نام|امنیتی|محرمانه|یک[\s\u200c]*بار[\s\u200c]*مصرف|یکبارمصرف|شما)|رمز\s*(?:یک[\s\u200c]*بار[\s\u200c]*مصرف|یکبارمصرف|1بار[\s\u200c]*مصرف|پویا|دوم(?:\s*پویا)?|موقت(?:[\s\u200c]*ورود)?|ورود|عبور(?:[\s\u200c]*موقت)?|فعال[\s\u200c]*سازی|فعالسازی|محرمانه|شما)|(?:یک|1)[\s\u200c]*بار[\s\u200c]*رمز|عدد[\s\u200c]*محرمانه|\b(?:verification|verify|auth|authentication|login|security|access|confirmation|activation)\s*code\b|\bone[\s-]*time\s*password\b|\b(?:otp|passcode|pass\s*code)\b|\b(?:your\s*code|use\s*code|enter\s*code|code)\s*(?:is)?\b|\bpin\s*(?:code)?\b|(?<![\u0600-\u06FF])کد(?:::|[:=])|(?<![\u0600-\u06FF])رمز(?:::|[:=]))"#
    private static let suffix = #"(?:کد\s*(?:ت[اأآ]یید|ورود|فعال[\s\u200c]*سازی|احراز[\s\u200c]*هویت|ثبت[\s\u200c]*نام|محرمانه)|رمز\s*(?:یک[\s\u200c]*بار[\s\u200c]*مصرف|پویا|دوم|موقت|فعال[\s\u200c]*سازی|فعالسازی|محرمانه)|(?:یک|1)[\s\u200c]*بار[\s\u200c]*رمز|عدد[\s\u200c]*محرمانه|(?:is\s*(?:your\s*)?)?(?:[a-zA-Z0-9_-]+\s*)?(?:verification|auth|login|security|confirmation|access|activation|steam|uber|instagram|telegram|whatsapp|discord|twitter|apple|google|github)?\s*(?:code|passcode)\b)"#
    private static let patterns = [
        #"\bg-([0-9]{4,8})\b"#,
        prefix + #"[^\d\n\r]{0,40}?[:=]?\s*(?:\b|#)?("# + token + #")\b"#,
        #"\b("# + token + #")[^\d\n\r]{0,40}?"# + suffix,
        #"\b(?:use|enter)\s*("# + token + #")\s*(?:as|to|for)\b"#
    ].map { try! NSRegularExpression(pattern: $0, options: .caseInsensitive) }

    static func hasOTP(_ text: String) -> Bool {
        let range = NSRange(text.startIndex..., in: text)
        for pattern in patterns {
            guard let match = pattern.firstMatch(in: text, range: range),
                  let found = Range(match.range(at: 1), in: text) else { continue }
            let candidate = text[found].filter { $0 != "-" && !$0.isWhitespace }
            if (4...8).contains(candidate.count) && !candidate.hasPrefix("09") && !candidate.hasPrefix("021") { return true }
        }
        return false
    }

    private static let card = try! NSRegularExpression(pattern: #"(?<![0-9])(?:[0-9]{4}[- ]?){3}[0-9]{4}(?![0-9])"#)
    private static let iban = try! NSRegularExpression(pattern: #"(?i)\bir\s*[0-9]{2}(?:[- ]?[0-9]{4}){5}[- ]?[0-9]{2}(?![0-9])"#)
    static func hasBankIdentifier(_ text: String) -> Bool {
        let range = NSRange(text.startIndex..., in: text)
        for regex in [card, iban] {
            for match in regex.matches(in: text, range: range) {
                guard let region = Range(match.range, in: text) else { continue }
                let digits = text[region].compactMap { $0.wholeNumberValue }
                if digits.count == 16 && Set(digits).count > 1 {
                    let sum = digits.enumerated().reduce(0) { sum, pair in
                        let n = pair.offset.isMultiple(of: 2) ? pair.element * 2 : pair.element
                        return sum + (n > 9 ? n - 9 : n)
                    }
                    if sum.isMultiple(of: 10) { return true }
                }
                if digits.count == 24 {
                    let rearranged = Array(digits.dropFirst(2)) + [1,8,2,7] + digits.prefix(2)
                    if rearranged.reduce(0, { ($0 * 10 + $1) % 97 }) == 1 { return true }
                }
            }
        }
        return false
    }
}
