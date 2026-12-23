import CryptoKit
import Foundation

// Drive the app's real HTTP and receipt path without starting another notch or touching user settings.
@main
enum DashboardClient {
    @MainActor
    static func main() async throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let key = try Curve25519.Signing.PublicKey(rawRepresentation: Data(base64Encoded: CommandLine.arguments[1])!)
        let device = ActivationLicense.DeviceID(platformUUID: UUID().uuidString)!
        let store = ActivationLicense(deviceID: device, file:dir.appending(path:"receipt"), publicKey:key)
        let code = readLine()!
        try await store.activate(code)
        precondition(store.isActivated)
        let receipt = store.onlineReceipt!
        precondition(receipt.state(at: receipt.deadline.addingTimeInterval(-1)) == "active")
        precondition(receipt.state(at: receipt.deadline) == (receipt.termEnd == receipt.deadline ? "expired" : "due"))
        if let end = receipt.termEnd {
            precondition(receipt.state(at:end) == "expired")
            if receipt.plan == "month" {
                precondition(end > receipt.deadline && receipt.planName == "1 month")
            } else {
                precondition(end == receipt.deadline)
            }
        } else { precondition(receipt.plan == "lifetime") }
        if CommandLine.arguments.contains("--managed") {
            let access = ProAccess(license:store)
            precondition(receipt.plan == "week" && access.isPro)
            print("ready")
            fflush(stdout)
            for state in ["suspended","active","revoked"] {
                precondition(readLine() == state)
                await access.check(manual:true)
                precondition(access.receipt?.state() == state)
                precondition(access.isPro == (state == "active"))
                precondition(ProAccess(license:store).isPro == access.isPro)
                precondition(access.receipt?.deadline == receipt.deadline || state != "active")
                print(state)
                fflush(stdout)
            }
            return
        }
        try await store.reportPresence(digest: receipt.digest, fields:[
            "mode":"share","family":"MacBook Pro","os":"15.5","app":"2.7.8","age":"9"
        ])
        try await store.refresh(receipt)
        precondition(store.isActivated && store.onlineReceipt?.termEnd == receipt.termEnd)
        try await store.activate(code)
        let other = ActivationLicense(deviceID:device, file:dir.appending(path:"second"),publicKey:key)
        do {
            try await other.activate(code)
            fatalError("Duplicated voucher")
        } catch OnlineActivation.Failure.used {}
    }
}
