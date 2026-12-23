import CryptoKit
import Foundation

enum OnlineActivation {
    #if PRIVATE_ACTIVATION_PREVIEW
    static let endpoint = URL(string: "http://127.0.0.1:48371/v2/")!
    static let domain = "com.kuntisa.tisadynamicisland/preview/v2/"
    #else
    static let endpoint = URL(string: "https://super-notch-activation.meng-sae-6937.chatgpt.site/v2/")!
    static let domain = "com.kuntisa.tisadynamicisland/online/v2/"

    #endif

    enum Failure: Error {
        case used, unavailable, unverified, storage, suspended, revoked, expired, update
    }

    static func hash(_ string: String) -> String {
        SHA256.hash(data: Data(string.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func randomHex(bytes: Int) -> String {
        SymmetricKey(size: .init(bitCount: bytes * 8)).withUnsafeBytes {
            $0.map { String(format: "%02x", $0) }.joined()
        }
    }

    static func proof(for code: String) throws -> String {
        let compact = code.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        guard compact.hasPrefix("SN2"), compact.count == 35,
              compact.dropFirst(3).allSatisfy({ $0.isASCII && $0.isHexDigit })
        else { throw ActivationLicense.ActivationError.invalidCode }
        return hash(compact)
    }

    static func issueMessage(digest: String, publicKey: String, plan: String = "lifetime") -> Data {
        // Preserve the original lifetime and trial authorizations.
        let purpose = plan == "lifetime" ? "issue" : plan
        return Data("\(domain)\(purpose)/\(digest)/\(publicKey)".utf8)
    }

    struct Receipt: Codable {
        let digest: String
        let authorization: String
        let publicKey: String
        let signature: String

        // Optional only to migrate verified 2.7.5 receipts through a first online check.
        var plan: String?
        var status: String?
        var issued: String?
        var expires: String?
        // The original wire field now signs the absolute end of any fixed term.
        var trialEnd: String?

        var termEnd: Date? {
            guard let seconds = Double(trialEnd ?? ""), seconds > 0 else { return nil }
            return Date(timeIntervalSince1970: seconds)
        }

        var planName: String {
            switch plan {
            case "week": return "1 week"
            case "month": return "1 month"
            case "trial": return "7-day trial"
            default: return "Lifetime"
            }
        }

        var deadline: Date { Date(timeIntervalSince1970: Double(expires ?? "") ?? 0) }
        func state(at date: Date = Date()) -> String {
            if status == "revoked" { return "revoked" }
            if let termEnd, date >= termEnd { return "expired" }
            guard let start = Double(issued ?? ""), date.timeIntervalSince1970 >= start - 300 else { return "due" }
            if status == "suspended" || status == "expired" { return status! }
            return status == "active" && date < deadline ? "active" : "due"
        }

        func verifies(token: String, owner: Curve25519.Signing.PublicKey) -> Bool {
            guard digest.count == 64, digest.allSatisfy({ $0.isASCII && $0.isHexDigit }),
                  let keyBytes = Data(base64Encoded: publicKey),
                  let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyBytes),
                  let auth = Data(base64Encoded: authorization),
                  owner.isValidSignature(auth, for: issueMessage(digest: digest, publicKey: publicKey,
                                                                 plan: plan ?? "lifetime")),
                  let sig = Data(base64Encoded: signature) else { return false }
            if plan == nil && status == nil && issued == nil && expires == nil && trialEnd == nil {
                return key.isValidSignature(sig, for: Data("\(domain)activate/\(digest)/\(token)".utf8))
            }
            guard let plan, let status, let issued, let expires, let trialEnd,
                  ["week","month","trial","lifetime"].contains(plan), ["active","suspended","expired","revoked"].contains(status),
                  let start = Double(issued), let end = Double(expires), let limit = Double(trialEnd),
                  start > 0, end >= start, end - start <= 604800,
                  plan == "lifetime" ? limit == 0 : limit > 0 && (status != "active" || end <= limit)
            else { return false }
            let fields = [digest,token,plan,status,issued,expires,trialEnd].joined(separator: "/")
            return key.isValidSignature(sig, for: Data((domain + "lease/" + fields).utf8))
        }
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    static func request(_ path: String, body: [String: String]? = nil) async throws -> (Int, Data) {
        var request = URLRequest(url: endpoint.appending(path: path))
        request.setValue("SuperNotch/2", forHTTPHeaderField: "User-Agent")
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForResource = 20
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        do {
            let (data, response) = try await session.data(for: request, delegate: NoRedirects())
            guard let http = response as? HTTPURLResponse, data.count <= 4096,
                  http.mimeType == "application/json" else { throw Failure.unavailable }
            return (http.statusCode, data)
        } catch {
            throw Failure.unavailable
        }
    }

    static func claim(proof: String, token: String) async throws -> Receipt {
        try await fetchReceipt("redeem", fields: ["proof": proof, "token": token])
    }

    static func fetchReceipt(_ path: String, fields: [String:String]) async throws -> Receipt {
        var body = fields
        body["version"] = "4"
        let (status, data) = try await request(path, body: body)
        let error = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
        if status == 426 { throw Failure.update }
        if status == 403 && error == "suspended" { throw Failure.suspended }
        if status == 403 && error == "revoked" { throw Failure.revoked }
        if status == 409 && error == "used" { throw Failure.used }
        if status == 404 && error == "invalid" { throw ActivationLicense.ActivationError.invalidCode }
        guard status == 200 else { throw Failure.unavailable }
        guard let receipt = try? JSONDecoder().decode(Receipt.self, from: data) else {
            throw Failure.unverified
        }
        return receipt
    }
}

extension ActivationLicense {
    private var tokenFile: URL { file.appendingPathExtension("installation") }
    private var receiptFile: URL { file.appendingPathExtension("online") }

    // Bind local storage to this Mac. Neither this key nor its hardware input goes on the wire.
    private var wrappingKey: SymmetricKey {
        SymmetricKey(data: SHA256.hash(data: Data((OnlineActivation.domain + "local/" + deviceID.value).utf8)))
    }

    private func token(create: Bool) throws -> String {
        if create && !FileManager.default.fileExists(atPath: tokenFile.path) {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let random = OnlineActivation.randomHex(bytes: 32)
            let box = try AES.GCM.seal(Data(random.utf8), using: wrappingKey)
            guard let data = box.combined else { throw OnlineActivation.Failure.storage }
            // Persist before the first claim. Never replace the winner of a concurrent first run.
            do { try data.write(to: tokenFile, options: .withoutOverwriting) }
            catch CocoaError.fileWriteFileExists {}
        }
        let box = try AES.GCM.SealedBox(combined: Data(contentsOf: tokenFile))
        let opened = try AES.GCM.open(box, using: wrappingKey)
        guard opened.count == 64 else { throw OnlineActivation.Failure.storage }
        return String(decoding: opened, as: UTF8.self)
    }

    var onlineReceipt: OnlineActivation.Receipt? {
        guard let data = try? Data(contentsOf: receiptFile),
              let receipt = try? JSONDecoder().decode(OnlineActivation.Receipt.self, from: data),
              let token = try? token(create: false),
              receipt.verifies(token: token, owner: publicKey) else { return nil }
        return receipt
    }

    func reportPresence(digest: String, fields: [String:String]) async throws {
        var body = fields
        body["digest"] = digest
        body["token"] = try token(create:false)
        let (status, _) = try await OnlineActivation.request("presence", body:body)
        guard status == 200 else { throw OnlineActivation.Failure.unavailable }
    }

    func refresh(_ previous: OnlineActivation.Receipt) async throws {
        let installation = try token(create: false)
        let receipt = try await OnlineActivation.fetchReceipt("check", fields: [
            "digest":previous.digest, "token":installation
        ])
        guard receipt.digest == previous.digest, receipt.publicKey == previous.publicKey,
              receipt.authorization == previous.authorization, receipt.status != nil,
              previous.plan == nil || (previous.plan == receipt.plan && previous.trialEnd == receipt.trialEnd),
              receipt.verifies(token: installation, owner: publicKey),
              (Double(receipt.issued ?? "") ?? 0) >= (Double(previous.issued ?? "") ?? 0)
        else { throw OnlineActivation.Failure.unverified }
        try JSONEncoder().encode(receipt).write(to: receiptFile, options: .atomic)
    }

    func activate(_ input: String,
                  claim: (String, String) async throws -> OnlineActivation.Receipt = OnlineActivation.claim) async throws {
        let code = input.filter { !$0.isWhitespace }
        if code.hasPrefix(Self.prefix) { return try redeem(code) }
        let proof = try OnlineActivation.proof(for: code)
        let installation = try token(create: true)
        let receipt = try await claim(proof, installation)
        guard receipt.digest == OnlineActivation.hash(proof),
              receipt.verifies(token: installation, owner: publicKey) else {
            throw OnlineActivation.Failure.unverified
        }
        switch receipt.state() {
        case "active": break
        case "expired": throw OnlineActivation.Failure.expired
        case "suspended": throw OnlineActivation.Failure.suspended
        case "revoked": throw OnlineActivation.Failure.revoked
        default: throw OnlineActivation.Failure.unverified
        }
        try JSONEncoder().encode(receipt).write(to: receiptFile, options: .atomic)
    }
}
