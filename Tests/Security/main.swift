import Foundation
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let manifest = try Files.read(root.appendingPathComponent("Rules/Misga-Rules-Manifest.json"))
let key = try Files.read(root.appendingPathComponent("App/rules-public.x963"))
let pack = try Files.read(root.appendingPathComponent("Rules/Misga-Rules.json"))
let verified = try RuleUpdater.verify(manifest, publicKey: key)
_ = try RuleUpdater.verifyPack(pack, manifest: verified)
func mustReject(_ block: () throws -> Void) {
    do { try block(); fatalError("Accepted invalid update") } catch {}
}
mustReject { _ = try RuleUpdater.verifyPack(pack + Data([10]), manifest: verified) }
var envelope = try JSONDecoder().decode([String: Data].self, from: manifest)
envelope["payload"]?.append(32)
mustReject { _ = try RuleUpdater.verify(JSONEncoder().encode(envelope), publicKey: key) }
mustReject { _ = try RuleUpdater.verify(manifest, publicKey: Data(repeating: 0, count: 65)) }
print("Verified signed manifest and pack; rejected modified pack, modified metadata and incorrect key.")
