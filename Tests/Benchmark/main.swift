import Foundation
func now() -> Double { ProcessInfo.processInfo.systemUptime * 1000 }
let start = now()
let pack = try JSONDecoder().decode(RulePack.self, from: Files.read(URL(fileURLWithPath:"Rules/Misga-Rules.json")))
print(String(format:"Rule decoding: %.3f ms", now()-start))
let samples = try String(contentsOfFile: "Tests/Differential/cases.tsv", encoding: .utf8).split(separator: "\n").map { $0.components(separatedBy:"\t") }
for additional in [0, 900] {
    var p = Preferences()
    for i in 0..<additional { var r = FilterRule(); r.name = "Fixture \(i)"; r.pattern = "synthetic-\(i)-word"; p.custom.append(r) }
    let t = now()
    let e = try SmsFilterEngine(pack: pack, preferences:p)
    print(String(format:"%d rules; initialization: %.3f ms",pack.rules.count+additional,now()-t))
    var times: [Double] = []
    for _ in 0..<20 { for sample in samples {
        let t = now(); _ = e.evaluate(sender: sample[0], body: sample[1]); times.append(now()-t)
    } }
    times.sort()
    print(String(format:"%d calls; median %.3f ms, p95 %.3f ms, max %.3f ms",times.count,times[times.count/2],times[times.count*95/100],times.last!))
}
