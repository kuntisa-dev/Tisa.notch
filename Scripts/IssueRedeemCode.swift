import CryptoKit
import Foundation

@main
enum IssueRedeemCode {
    private static func fail(_ reason: String) -> Never {
        FileHandle.standardError.write(Data("Could not issue code. \(reason)\n".utf8))
        exit(1)
    }

    static func main() async {
        let file = URL.applicationSupportDirectory.appending(path: "Super Notch Licensing/issuer.key")
        guard let bytes = try? Data(contentsOf: file),
              let issuer = try? Curve25519.Signing.PrivateKey(rawRepresentation: bytes) else {
            fail("Restore the private key from your backup to \(file.path).")
        }
        guard issuer.publicKey.rawRepresentation.base64EncodedString() == ActivationLicense.publicKeyBase64 else {
            fail("The private key does not match this version of Super Notch.")
        }
        if CommandLine.arguments.dropFirst().first == "--check" {
            print("Owner key matches the app. No code issued.")
            return
        }
        let plan = CommandLine.arguments.dropFirst().drop(while: { $0 == "--print" }).first ?? "lifetime"
        guard ["week","month","lifetime"].contains(plan) else { fail("Choose week, month or lifetime.") }
        do {
            let (status, data) = try await OnlineActivation.request("key")
            guard status == 200,
                  let key = try JSONDecoder().decode([String: String].self, from: data)["publicKey"],
                  let raw = Data(base64Encoded: key), raw.count == 32 else {
                fail("The service is not ready. Check the deployment and try again.")
            }
            let random = Array(OnlineActivation.randomHex(bytes: 16).uppercased())
            let code = "SN2-" + stride(from: 0, to: random.count, by: 4)
                .map { String(random[$0..<$0+4]) }.joined(separator: "-")
            let digest = try OnlineActivation.hash(OnlineActivation.proof(for: code))
            let message = OnlineActivation.issueMessage(digest: digest, publicKey: key, plan: plan)
            let authorization = try issuer.signature(for: message).base64EncodedString()
            let (result, response) = try await OnlineActivation.request("issue", body: [
                "digest": digest, "authorization": authorization, "plan": plan
            ])
            guard result == 201,
                  try JSONDecoder().decode([String: String].self, from: response)["digest"] == digest else {
                fail("Registration failed. No code was delivered.")
            }
            print(code)
        } catch {
            fail("Can’t reach the activation service. Check the deployment and your connection.")
        }
    }
}
