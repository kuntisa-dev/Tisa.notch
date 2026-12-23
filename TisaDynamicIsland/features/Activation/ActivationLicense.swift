import CryptoKit
import Foundation
import IOKit

/// Only the verification key ships with Super Notch. Keep the issuer outside the app target.
struct ActivationLicense {
    static let publicKeyBase64 = "NI2iAMEOWrkfl+0VHr8NpPUdJISLSL3m8E4Z+1VnXNo="
    static let prefix = "SN1-"

    struct DeviceID: Equatable {
        let value: String

        init?(platformUUID: String) {
            guard let uuid = UUID(uuidString: platformUUID),
                  uuid != UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0)) else { return nil }
            let digest = SHA256.hash(data: Data("Super Notch device v1/\(uuid.uuidString)".utf8))
            let groups = digest.prefix(16).map { String(format: "%02X", $0) }
            value = stride(from: 0, to: groups.count, by: 4)
                .map { groups[$0..<$0 + 4].joined() }.joined(separator: "-")
        }

        init?(userInput: String) {
            let input = userInput.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let groups = input.split(separator: "-", omittingEmptySubsequences: false)
            guard groups.count == 4, groups.allSatisfy({ $0.count == 8 && $0.allSatisfy(\.isHexDigit) })
            else { return nil }
            value = input
        }

        var message: Data { Data("com.kuntisa.tisadynamicisland/license/v1/\(value)".utf8) }

        static func current() -> Self? {
            let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
            guard service != IO_OBJECT_NULL else { return nil }
            defer { IOObjectRelease(service) }
            guard let uuid = IORegistryEntryCreateCFProperty(service, kIOPlatformUUIDKey as CFString,
                                                             kCFAllocatorDefault, 0)?.takeRetainedValue() as? String
            else { return nil }
            return Self(platformUUID: uuid)
        }
    }

    let deviceID: DeviceID
    let file: URL
    let publicKey: Curve25519.Signing.PublicKey

    static func current() -> Self? {
        guard let id = DeviceID.current(),
              let bytes = Data(base64Encoded: publicKeyBase64),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: bytes) else { return nil }
        // Keep activation independent of the old app-data folder migration and settings resets.
        #if PRIVATE_ACTIVATION_PREVIEW
        let file = URL.applicationSupportDirectory.appending(path: "com.kuntisa.tisadynamicisland/preview-v2")
        #else
        let file = URL.applicationSupportDirectory.appending(path: "com.kuntisa.tisadynamicisland/activation-v1")
        #endif
        return Self(deviceID: id, file: file, publicKey: key)
    }

    var isActivated: Bool {
        hasLegacyLicense || onlineReceipt?.state() == "active"
    }

    var hasLegacyLicense: Bool {
        guard let code = try? String(contentsOf: file, encoding: .utf8) else { return false }
        return accepts(code)
    }

    func accepts(_ code: String) -> Bool {
        guard code.hasPrefix(Self.prefix), code.utf8.count == Self.prefix.utf8.count + 88 else { return false }
        let encoded = String(code.dropFirst(Self.prefix.count))
        guard let signature = Data(base64Encoded: encoded), signature.count == 64,
              signature.base64EncodedString() == encoded else { return false }
        return publicKey.isValidSignature(signature, for: deviceID.message)
    }

    enum ActivationError: Error { case invalidCode }

    func redeem(_ input: String) throws {
        let code = input.filter { !$0.isWhitespace }
        guard accepts(code) else { throw ActivationError.invalidCode }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(code.utf8).write(to: file, options: .atomic)
    }
}
