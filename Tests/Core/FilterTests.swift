import XCTest
@testable import MisgaCore

final class FilterTests: XCTestCase {
    private var pack: RulePack!
    override func setUpWithError() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        pack = try JSONDecoder().decode(RulePack.self, from: Files.read(root.appendingPathComponent("Rules/Misga-Rules.json")))
    }
    func engine(_ prefs: Preferences = Preferences()) throws -> SmsFilterEngine { try SmsFilterEngine(pack: pack, preferences: prefs) }
    func testCatalog() throws { XCTAssertEqual(pack.rules.filter { $0.source == "mirarr-app/Misga" }.count, 34); _ = try engine() }
    func testNormalization() {
        XCTAssertEqual(Persian.text("  كِد ۱۲۳ ٤٥۶ يک\u{200c}بار  "), "کد 123 456 یک بار")
        XCTAssertEqual(Persian.text("ثبت‌نام", compact: true), "ثبتنام")
        XCTAssertEqual(Persian.text("ک\u{200b}د"), "کد")
    }
    func testSenderIdentity() {
        for value in ["09123456789","989123456789","+989123456789","00989123456789","۰۹۱۲۳۴۵۶۷۸۹"] { XCTAssertEqual(Persian.sender(value), "+989123456789") }
        XCTAssertNotEqual(Persian.sender("Bank42"), Persian.sender("42"))
        XCTAssertNotEqual(Persian.sender("+12025550123"), Persian.sender("02025550123"))
        XCTAssertEqual(Persian.sender("10001234"), "10001234")
    }
    func testEmergencyPrecedence() throws {
        var p = Preferences(); p.senders = [SenderPreference(address: "10001", action: .junk)]
        let e = try engine(p)
        for body in ["کد ورود ۹۸۷۶۵","رمز پویا: ١٢٣٤٥","OTP: 123456","Password reset code 123456","عدد محرمانه: ۴۵۶۷۸","یکباررمز ۱۲۳۴۵"] {
            XCTAssertEqual(e.evaluate(sender: "10001", body: body).category, .otp, body)
        }
        XCTAssertEqual(e.evaluate(sender: "10001", body: "واریز مبلغ ۱۲۳۴ ریال https://bank.example").category, .banking)
        XCTAssertEqual(e.evaluate(sender: "10001", body: "کد تخفیف OTP جایزه").action, .junk)
    }
    func testWeakSignals() throws {
        let e = try engine()
        for body in ["جلسه حاج علی","امام","وام","ثبت‌نام","تخفیف","اطلاعیه","مهلت استفاده بسته فرداست","کد رهگیری ۱۲۳۴۵۶"] {
            XCTAssertEqual(e.evaluate(sender: "02188776655", body: body).action, .allow, body)
        }
        XCTAssertEqual(e.evaluate(sender: "1000123", body: "ساعت مراجعه شما ۸ صبح").action, .allow)
        XCTAssertEqual(e.evaluate(sender: "09120000000", body: "کد تخفیف ویژه خرید، لغو ۱۱").action, .promotion)
    }
    func testJudicialAndPostalLinks() throws {
        let e = try engine()
        XCTAssertEqual(e.evaluate(sender: "ADL", body: "ابلاغیه قضایی https://my.adliran.ir/notice").action, .allow)
        XCTAssertEqual(e.evaluate(sender: "ADL", body: "ابلاغیه قضایی فوری https://notice.example/app.apk").action, .junk)
        XCTAssertEqual(e.evaluate(sender: "Post", body: "مرسوله پرداخت هزینه https://b2n.ir/parcel").action, .junk)
    }
    func testMatchTypesAndPriority() throws {
        for (kind,pattern) in [(MatchKind.exact,"test msg"),(.contains,"st m"),(.prefix,"test"),(.suffix,"msg"),(.regex,"^te.t.*g$")] {
            var r = FilterRule(); r.name = "case"; r.kind = kind; r.pattern = pattern; r.sender = "Bank42"
            var p = Preferences(); p.custom = [r]
            XCTAssertEqual(try engine(p).evaluate(sender: "bank42", body: "Test Msg").ids,[r.id])
            XCTAssertEqual(try engine(p).evaluate(sender: "Bank43", body: "Test Msg").action,.allow)
        }
        var first = FilterRule(); first.name = "A"; first.pattern = "word"
        var high = first; high.id = "high"; high.priority = 8
        var p = Preferences(); p.custom = [first, high]
        XCTAssertEqual(try engine(p).evaluate(sender: "", body: "word").ids,["high"])
        high.list = .allow; high.action = .allow; p.custom = [first,high]; p.senders = [.init(address: "X", action: .junk)]
        XCTAssertEqual(try engine(p).evaluate(sender: "X", body: "word").action,.allow)
    }
    func testRegexAndLimits() throws {
        var p = Preferences(); var r = FilterRule(); r.name = "bad"; r.kind = .regex
        for invalid in ["(", "(a+)+", ""] { r.pattern = invalid; p.custom = [r]; XCTAssertThrowsError(try engine(p)) }
        XCTAssertEqual(try engine().evaluate(sender: "", body: String(repeating: "ک",count: 9000)), .uncertain)
    }
    func testImportExport() throws {
        let data = Data(#"[{"id":97,"name":"rule","pattern":"x","isRegex":false,"action":"SPAM","senderTarget":"A"}]"#.utf8)
        let p = try Backup.decode(data,current: Preferences(),pack: pack)
        XCTAssertEqual(p.custom.first?.id,"97")
        XCTAssertEqual(try engine(p).evaluate(sender:"A",body:"x").action,.junk)
        XCTAssertEqual(try Backup.decode(JSONEncoder().encode(p),current: Preferences(),pack: pack).custom, p.custom)
        var bad = p; bad.schema = 2
        XCTAssertThrowsError(try Backup.decode(JSONEncoder().encode(bad),current:p,pack:pack))
        XCTAssertThrowsError(try Backup.decode(Data("[".utf8),current:p,pack:pack))
        XCTAssertThrowsError(try Backup.decode(Data(repeating: 0, count: Files.limit + 1),current:p,pack:pack))
        bad = p; bad.custom += p.custom; XCTAssertThrowsError(try engine(bad))
    }
    func testAtomicStorageCacheAndCorruption() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let store = RuleStore(embedded: pack,url: url)
        let cache = FilterRulesCache(store: store)
        XCTAssertEqual(cache.current()?.evaluate(sender:"X",body:"hello").action,.allow)
        var value = try store.load()
        value.settings.senders = [.init(address:"X",action:.junk)]
        try store.save(value)
        XCTAssertEqual(cache.current()?.evaluate(sender:"X",body:"hello").action,.junk)
        try Data("broken".utf8).write(to:url,options:.atomic)
        XCTAssertNil(cache.current())
        XCTAssertThrowsError(try RuleStore(embedded:pack,url:nil).save(value))
    }
    func testVersionOrdering() {
        XCTAssertLessThan(SemanticVersion("1.2.0")!, SemanticVersion("1.10.0")!)
        for bad in ["","1","1.2.-1","1.02.3","1.0.0.2"] { XCTAssertNil(SemanticVersion(bad)) }
    }
}
