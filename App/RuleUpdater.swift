import Foundation
import Security
import CommonCrypto

struct RuleManifest: Codable {
    let schema: Int
    let version: String
    let minimumApp: String
    let sha256: String
    let changelog: String
}

enum RuleUpdater {
    private struct Envelope: Decodable { let payload: Data; let signature: Data }
    private static let base = URL(string: "https://github.com/MilMit/Misga-iOS/releases/latest/download/")!
    static func verify(_ data: Data, publicKey: Data) throws -> RuleManifest {
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        let attributes = [kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeyClass: kSecAttrKeyClassPublic] as CFDictionary
        guard let key = SecKeyCreateWithData(publicKey as CFData, attributes, nil),
              SecKeyVerifySignature(key, .ecdsaSignatureMessageX962SHA256, envelope.payload as CFData, envelope.signature as CFData, nil)
        else { throw DataIssue.signature }
        let manifest = try JSONDecoder().decode(RuleManifest.self, from: envelope.payload)
        guard manifest.schema == 1, let minimum = SemanticVersion(manifest.minimumApp),
              minimum <= SemanticVersion(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")!, SemanticVersion(manifest.version) != nil else { throw DataIssue.version }
        return manifest
    }
    static func verifyPack(_ bytes: Data, manifest: RuleManifest) throws -> RulePack {
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        _ = bytes.withUnsafeBytes { CC_SHA256($0.baseAddress, CC_LONG(bytes.count), &digest) }
        guard digest.map({ String(format: "%02x", $0) }).joined() == manifest.sha256 else { throw DataIssue.signature }
        let pack = try JSONDecoder().decode(RulePack.self, from: bytes)
        guard pack.schema == manifest.schema, pack.version == manifest.version else { throw DataIssue.version }
        _ = try PreparedFilterRules(pack: pack, preferences: Preferences())
        return pack
    }
    private static func fetch(_ file: String, limit: Int, completion: @escaping (Result<Data, Error>) -> Void) {
        RuleDownload(limit: limit, completion: completion).start(base.appendingPathComponent(file))
    }
    static func check(completion: @escaping (Result<(RulePack, String), Error>) -> Void) {
        fetch("Misga-Rules-Manifest.json", limit: 32768) { result in
            do {
                guard let url = Bundle.main.url(forResource: "rules-public", withExtension: "x963") else { throw DataIssue.signature }
                let manifest = try verify(result.get(), publicKey: Data(contentsOf: url))
                fetch("Misga-Rules.json", limit: Files.limit / 3) { bytes in
                    completion(Result { (try verifyPack(bytes.get(), manifest: manifest), manifest.changelog) })
                }
            } catch { completion(.failure(error)) }
        }
    }
}

/// A per-file ephemeral session enforces the transfer limit even without Content-Length.
private final class RuleDownload: NSObject, URLSessionDataDelegate {
    private let limit: Int
    private var data = Data()
    private var failure: Error?
    private let completion: (Result<Data, Error>) -> Void

    init(limit: Int, completion: @escaping (Result<Data, Error>) -> Void) {
        self.limit = limit
        self.completion = completion
    }

    func start(_ url: URL) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 60
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        session.dataTask(with: url).resume()
        session.finishTasksAndInvalidate()
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let http = response as? HTTPURLResponse, http.url?.scheme == "https", http.statusCode == 200 else {
            failure = DataIssue.network; completionHandler(.cancel); return
        }
        guard response.expectedContentLength <= Int64(limit) else {
            failure = DataIssue.size; completionHandler(.cancel); return
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive bytes: Data) {
        guard failure == nil else { return }
        guard bytes.count <= limit - data.count else { failure = DataIssue.size; dataTask.cancel(); return }
        data.append(bytes)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let problem = failure ?? error { completion(.failure(problem)) }
        else { completion(.success(data)) }
    }
}
