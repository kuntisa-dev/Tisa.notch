import CryptoKit
import Foundation

@main
enum ActivationTests {
    @MainActor
    static func main() async throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        typealias Device = ActivationLicense.DeviceID
        let id = Device(platformUUID: "AAEDB068-F80D-4870-BA46-284954971360")!
        let other = Device(platformUUID: "E86C5709-81A0-4BC3-A92B-E4367269F6F4")!
        precondition(Device(userInput: " \(id.value.lowercased())\n") == id)
        precondition(Device(platformUUID: "aaedb068-f80d-4870-ba46-284954971360") == id)
        precondition(Device(platformUUID: "00000000-0000-0000-0000-000000000000") == nil)
        precondition(Device(platformUUID: "unknown") == nil)
        precondition(Device(userInput: "12345678-12345678-12345678-1234567X") == nil)
        precondition(Device(userInput: id.value + "-") == nil)

        let issuer = Curve25519.Signing.PrivateKey()
        let file = dir.appending(path: "license")
        func license(_ device: Device) -> ActivationLicense {
            ActivationLicense(deviceID: device, file: file, publicKey: issuer.publicKey)
        }
        func code(_ key: Curve25519.Signing.PrivateKey) throws -> String {
            ActivationLicense.prefix + (try key.signature(for: id.message)).base64EncodedString()
        }
        let valid = try code(issuer)
        let foreign = try code(.init())
        let store = license(id)
        let plan = ProAccess(license: store)
        precondition(!plan.isPro && !ProAccess(license: nil).isPro)
        precondition(plan.canAddShelfItem(count: 2))
        precondition(!plan.canAddShelfItem(count: 3) && !plan.canAddShelfItem(count: 4))
        precondition(!store.isActivated)
        for bad in ["", "true", "SN1-", String(valid.dropLast()), valid + "!", foreign,
                    "SN2-" + valid.dropFirst(4), "SN1-!!!!" + valid.dropFirst(8)] {
            do {
                try await plan.redeem(bad)
                fatalError("Accepted invalid code")
            } catch ActivationLicense.ActivationError.invalidCode {}
            precondition(!store.isActivated && !plan.isPro)
        }

        try await plan.redeem(" \(valid.prefix(40))\n\(valid.dropFirst(40))\t")
        precondition(plan.isPro && plan.canAddShelfItem(count: 99))
        precondition(ProAccess(license: license(id)).isPro)
        precondition(!ProAccess(license: license(other)).isPro)
        precondition(license(id).isActivated)
        precondition(!license(other).isActivated)
        do {
            try license(other).redeem(valid)
            fatalError("Accepted another Mac’s code")
        } catch ActivationLicense.ActivationError.invalidCode {}
        precondition(license(id).isActivated)
        let blocked = ActivationLicense(deviceID: id, file: file.appending(path: "child"), publicKey: issuer.publicKey)
        do {
            try blocked.redeem(valid)
            fatalError("Reported success after a failed save")
        } catch { precondition(!blocked.isActivated) }

        try Data("modified".utf8).write(to: file)
        precondition(!ProAccess(license: store).isPro)
        precondition(!store.isActivated)
        try FileManager.default.removeItem(at: file)
        precondition(!store.isActivated)
        print("Offline activation tests passed.")

        if CommandLine.arguments.contains("--live") {
            guard let current = ActivationLicense.current(), let issued = readLine() else {
                fatalError("Missing online test voucher")
            }
            let live = ActivationLicense(deviceID: id, file: file, publicKey: current.publicKey)
            let otherMac = ActivationLicense(deviceID: other, file: dir.appending(path: "other"), publicKey: current.publicKey)
            try await live.activate(issued)
            precondition(live.isActivated)
            try await live.activate(issued)
            do {
                try await otherMac.activate(issued)
                fatalError("Reused a live voucher")
            } catch OnlineActivation.Failure.used {}
            print("Live activation, retry and duplicate rejection passed in temporary storage.")
            return
        }
        try await testOnline(issuer, store, license(other))
    }

    static func testOnline(_ issuer: Curve25519.Signing.PrivateKey, _ store: ActivationLicense,
                           _ other: ActivationLicense) async throws {
        let bridge = Process()
        bridge.executableURL = URL(filePath: "/usr/bin/env")
        bridge.arguments = ["node", "Scripts/tests/ActivationBridge.mjs", issuer.publicKey.rawRepresentation.base64EncodedString()]
        let input = Pipe(), output = Pipe()
        bridge.standardInput = input
        bridge.standardOutput = output
        try bridge.run()
        defer {
            input.fileHandleForWriting.closeFile()
            bridge.waitUntilExit()
        }
        struct Response: Decodable { let status: Int; let body: [String:String] }
        func request(_ fields: [String:String]) throws -> Response {
            var data = try JSONEncoder().encode(fields)
            data.append(10)
            try input.fileHandleForWriting.write(contentsOf: data)
            var response = Data()
            while let next = try output.fileHandleForReading.read(upToCount: 1), next.first != 10 {
                response.append(next)
            }
            return try JSONDecoder().decode(Response.self, from: response)
        }

        let code = "SN2-0123-4567-89AB-CDEF-0123-4567-89AB-CDEF"
        let proof = try OnlineActivation.proof(for: code)
        let digest = OnlineActivation.hash(proof)
        let key = try request(["path":"key"]).body["publicKey"]!
        let message = OnlineActivation.issueMessage(digest: digest, publicKey: key)
        let auth = try issuer.signature(for: message).base64EncodedString()
        let issued = try request(["path":"issue", "digest":digest, "authorization":auth])
        precondition(issued.status == 201 && issued.body["digest"] == digest)
        var firstToken: String?
        func claim(_ sent: String, _ token: String) throws -> OnlineActivation.Receipt {
            precondition(sent == proof && token.count == 64 && !token.contains(store.deviceID.value))
            let result = try request(["path":"redeem", "version":"3", "proof":sent, "token":token])
            if result.status == 409 { throw OnlineActivation.Failure.used }
            precondition(result.status == 200)
            return try JSONDecoder().decode(OnlineActivation.Receipt.self, from: JSONEncoder().encode(result.body))
        }
        // A dropped response must not consume another activation on retry.
        do {
            try await store.activate(code) { sent, token in
                firstToken = token
                _ = try claim(sent, token)
                throw OnlineActivation.Failure.unavailable
            }
            fatalError("Accepted missing response")
        } catch OnlineActivation.Failure.unavailable {}
        precondition(!store.isActivated)
        do {
            try await store.activate(code) { sent, token in
                let good = try claim(sent, token)
                return .init(digest: good.digest, authorization: good.authorization, publicKey: key, signature: auth)
            }
            fatalError("Accepted forged receipt")
        } catch OnlineActivation.Failure.unverified {}
        precondition(!store.isActivated)
        try await store.activate(code.lowercased()) { sent, token in
            precondition(firstToken == token)
            return try claim(sent, token)
        }
        precondition(ProAccess(license: store).isPro && !other.isActivated)
        let different = ActivationLicense(deviceID: other.deviceID,
            file: store.file.appendingPathExtension("second"), publicKey: issuer.publicKey)
        do {
            try await different.activate(code, claim: claim)
            fatalError("Accepted a voucher on another Mac")
        } catch OnlineActivation.Failure.used {}
        let receipt = store.file.appendingPathExtension("online")
        let contents = try String(contentsOf: receipt, encoding: .utf8)
        precondition(!contents.contains(proof) && !contents.contains(code) && !contents.contains(firstToken!))
        let valid = store.onlineReceipt!
        precondition(valid.state(at: valid.deadline) == "due")
        var forged = valid
        forged.expires = String(Int(valid.deadline.timeIntervalSince1970)-1)
        try JSONEncoder().encode(forged).write(to: receipt)
        precondition(!store.isActivated)
        let oldSigner = Curve25519.Signing.PrivateKey()
        let pub = oldSigner.publicKey.rawRepresentation.base64EncodedString()
        let ownership = try issuer.signature(for: OnlineActivation.issueMessage(digest:digest,publicKey:pub))
        let oldMessage = Data((OnlineActivation.domain + "activate/" + digest + "/" + firstToken!).utf8)
        let old = OnlineActivation.Receipt(digest:digest,authorization:ownership.base64EncodedString(),
            publicKey:pub,signature:try oldSigner.signature(for:oldMessage).base64EncodedString())
        try JSONEncoder().encode(old).write(to:receipt)
        precondition(store.onlineReceipt?.state() == "due" && !store.isActivated)
        print("Signed deadlines, tampered expiration and previous receipt migration passed.")
        try Data("tampered".utf8).write(to: receipt)
        precondition(!store.isActivated)
        print("Swift and Worker activation, retry, offline launch, tamper and second Mac tests passed.")

    }
}
