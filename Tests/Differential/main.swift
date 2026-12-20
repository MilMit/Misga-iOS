import Foundation
let pack = try JSONDecoder().decode(RulePack.self, from: Files.read(URL(fileURLWithPath: "Rules/Misga-Rules.json")))
var settings = Preferences()
settings.mode = .compatibility
let engine = try SmsFilterEngine(pack: pack, preferences: settings)
for line in try String(contentsOfFile: "Tests/Differential/cases.tsv", encoding: .utf8).split(separator: "\n") {
    let fields = line.split(separator: "\t", maxSplits: 1)
    print(engine.evaluate(sender: String(fields[0]), body: String(fields[1])).action == .allow ? "NORMAL" : "SPAM")
}
if let path = ProcessInfo.processInfo.environment["MISGA_TRACE"] {
    let lines = try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n")
    for (index,line) in lines.enumerated() {
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map {
            String(decoding: Data(base64Encoded: String($0))!, as: UTF8.self)
        }
        if fields[0] == "pattern" {
            var r = FilterRule(); r.name = "trace"; r.pattern = fields[1]; r.kind = fields[2] == "true" ? .regex : .contains
            let check = RegexTestResult.test(rule: r, sender: "", body: fields[3], preferences: settings, pack: pack)
            precondition(check.valid == (fields[4] == "true") && check.matches == (fields[5] == "true"), "pattern mismatch at row \(index)")
        } else {
            var p = settings
            if fields[3] == "true" { p.senders = [.init(address: fields[1], action: .junk)] }
            let e = try SmsFilterEngine(pack: pack, preferences: p)
            let r = e.evaluate(sender: fields[1], body: fields[2], isContact: fields[4] == "true", protectContacts: fields[5] == "true")
            precondition((r.action == .allow) == (fields[6] == "NORMAL") && (r.explanation == "allowRule") == (fields[7] == "true"), "decision mismatch at row \(index)")
        }
    }
    FileHandle.standardError.write(Data("Replayed \(lines.count) upstream calls.\n".utf8))
}
