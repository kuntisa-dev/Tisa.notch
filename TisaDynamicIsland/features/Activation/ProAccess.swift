import Foundation
import Observation

@Observable
final class ProAccess {
    static let shared = ProAccess(license: ActivationLicense.current())
    static let receiptChanged = Notification.Name("SuperNotchReceiptChanged")
    static let activated = Notification.Name("SuperNotchProActivated")
    static let deactivated = Notification.Name("SuperNotchProDeactivated")
    static let shelfLimit = 3

    private let license: ActivationLicense?
    private(set) var isPro: Bool
    private(set) var isRedeeming = false
    private(set) var receipt: OnlineActivation.Receipt?
    private(set) var checkMessage: String?
    @ObservationIgnored private var nextAttempt = Date.distantPast
    @ObservationIgnored private var monitor: Task<Void,Never>?

    init(license: ActivationLicense?) {
        self.license = license
        receipt = license?.hasLegacyLicense == true ? nil : license?.onlineReceipt
        isPro = license?.isActivated == true
    }

    @MainActor
    private func reload() {
        receipt = license?.hasLegacyLicense == true ? nil : license?.onlineReceipt
        NotificationCenter.default.post(name: Self.receiptChanged, object: self)
        let enabled = license?.hasLegacyLicense == true || receipt?.state() == "active"
        guard isPro != enabled else { return }
        isPro = enabled
        NotificationCenter.default.post(name: enabled ? Self.activated : Self.deactivated, object: self)
    }

    @MainActor
    func redeem(_ code: String) async throws {
        guard (!isPro || receipt?.termEnd != nil), !isRedeeming else { return }
        guard let license else { throw OnlineActivation.Failure.storage }
        isRedeeming = true
        defer { isRedeeming = false }
        try await license.activate(code)
        guard license.isActivated else { throw CocoaError(.fileReadUnknown) }
        checkMessage = nil
        nextAttempt = .distantPast
        reload()
    }

    @MainActor
    func startMonitoring() {
        guard monitor == nil else { return }
        monitor = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                await self?.check()
                let remaining = self?.receipt?.deadline.timeIntervalSinceNow ?? 0
                let seconds = remaining > 0 ? min(remaining, 60) : 60
                try? await Task.sleep(for: .seconds(max(1, seconds)))
            }
        }
    }

    // Only online receipts are checked. Local expiry also applies during a network outage.
    @MainActor
    func check(manual: Bool = false) async {
        guard let license, let receipt, !isRedeeming else { return }
        let state = receipt.state()
        if isPro != (state == "active") { reload() }
        guard state != "expired", state != "revoked" else { return }
        let due = state != "active" || (receipt.termEnd != receipt.deadline && receipt.deadline.timeIntervalSinceNow <= 300)
        guard manual || (due && Date() >= nextAttempt) else { return }
        isRedeeming = true
        defer { isRedeeming = false }
        do {
            try await license.refresh(receipt)
            checkMessage = manual ? "License checked." : nil
        } catch {
            checkMessage = "Couldn’t verify access. Check your connection and try again."
        }
        nextAttempt = Date().addingTimeInterval(900)
        reload()
    }

    func canAddShelfItem(count: Int) -> Bool { isPro || count < Self.shelfLimit }
}
