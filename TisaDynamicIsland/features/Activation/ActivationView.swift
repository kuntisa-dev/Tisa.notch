import SwiftUI

/// Reached explicitly from the menu, Settings or a locked feature.
struct ActivationView: View {
    private let access = ProAccess.shared
    private let presence = DevicePresence.shared
    @State private var code = ""
    @State private var confirmReplacement = false
    @State private var error: String?
    @FocusState private var editingCode: Bool

    private var accessTitle: String {
        if !access.isPro { return "Unlock Super Notch Pro" }
        return access.receipt.map { "Super Notch Pro · " + $0.planName } ?? "Pro is active on this Mac"
    }

    private func statusText(_ receipt: OnlineActivation.Receipt) -> String {
        switch receipt.state() {
        case "suspended": return "Access is paused. Contact the owner to resume, then check again."
        case "revoked": return "This license has been revoked. Contact the owner if this was unexpected."
        case "expired": return "Your Pro access has ended. Redeem a new code to continue."
        case "due": return "Connect to verify your license. Free features are still available."
        default:
            let date = receipt.deadline.formatted(date: .abbreviated, time: .shortened)
            guard let end = receipt.termEnd else { return "No expiry · Next online check by \(date)." }
            let expiry = end.formatted(date: .abbreviated, time: .shortened)
            return end == receipt.deadline ? "Access ends \(expiry)." :
                "Access ends \(expiry). Next online check by \(date)."
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                #if PRIVATE_ACTIVATION_PREVIEW
                Label("Local preview · Use a test code from the dashboard on this Mac.", systemImage: "lock.shield")
                    .font(.callout).foregroundStyle(TisaPalette.gold)
                #endif
                HStack(spacing: 14) {
                    Image(systemName: access.isPro ? "checkmark.seal.fill" : "crown.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(TisaPalette.gold)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(accessTitle)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                        Text("All decorations, live lyrics, custom layouts, unlimited shelf items and every Pro tool.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [TisaPalette.gold.opacity(0.16), TisaPalette.rose.opacity(0.08)],
                                           startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 16))

                VStack(alignment: .leading, spacing: 10) {
                    Text(access.isPro ? "Contact kuntisa-dev" : "Get a Pro code").font(.headline)
                    if !access.isPro {
                        Text("Message me on Telegram or Facebook to purchase a code. You don’t need to send any device details.")
                            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 10) {
                        contact("Telegram @kuntisa12", "paperplane.fill", "https://t.me/kuntisa12")
                        contact("Facebook", "message.fill", "https://www.facebook.com/share/1CeSTmVSgA/?mibextid=wwXIfr")
                        contact("GitHub", "chevron.left.forwardslash.chevron.right", "https://github.com/kuntisa-dev")
                    }
                }
                if let receipt = access.receipt {
                    Divider()
                    Text(statusText(receipt)).fixedSize(horizontal: false, vertical: true)
                    if !["revoked", "expired"].contains(receipt.state()) {
                        HStack {
                            Button(access.isRedeeming ? "Checking…" : "Check now") {
                                error = nil
                                Task { await access.check(manual: true) }
                            }.disabled(access.isRedeeming)
                            if let message = access.checkMessage {
                                Text(message).font(.callout).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if let receipt = access.receipt, access.isPro || presence.sharedDigest == receipt.digest {
                    Divider()
                    Toggle("Share device status with the license owner", isOn: Binding(
                        get: { presence.sharedDigest == receipt.digest },
                        set: { presence.setSharing($0) }
                    ))
                    .toggleStyle(.switch)
                    Text("Optional. While Super Notch runs, it shares the Mac family, macOS and app versions, and recent clicks or scrolling in this app every minute. No Mac ID or input content is sent. Turn off to clear the saved status.")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let message = presence.message { Text(message).font(.callout).foregroundStyle(.secondary) }
                }
                if !access.isPro || access.receipt?.termEnd != nil {
                    Divider()
                    Text("Redeem your code").font(.headline)
                    HStack {
                        TextField("Paste your redeem code", text: $code)
                            .focused($editingCode)
                            .autocorrectionDisabled()
                            .onChange(of: code) { error = nil }
                        Button("Paste") {
                            guard let text = NSPasteboard.general.string(forType: .string) else {
                                error = "Copy your redeem code first."
                                return
                            }
                            code = text
                            editingCode = true
                        }
                        Button(access.isRedeeming ? "Activating…" : (access.isPro ? "Replace code" : "Unlock Pro")) {
                            if access.isPro { confirmReplacement = true } else { redeem() }
                        }
                            .keyboardShortcut(.defaultAction)
                            .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .disabled(access.isRedeeming)
                    .controlSize(.large)
                    Text(error ?? "Choose a 1-week, 1-month or lifetime code. Access starts on redemption. Monthly and lifetime plans check online every seven days.")
                        .font(.callout)
                        .foregroundStyle(error == nil ? Color.secondary : Color.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 18)
        }
        .alert("Replace your current Pro access?", isPresented: $confirmReplacement) {
            Button("Cancel", role: .cancel) {}
            Button("Redeem new code", action: redeem)
        } message: {
            Text("The new plan starts immediately. Remaining time won’t be added to it.")
        }
    }

    private func contact(_ name: String, _ icon: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            Label(name, systemImage: icon)
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 12).frame(height: 32)
                .background(Color.white.opacity(0.09), in: Capsule())
        }
        .foregroundStyle(.white)
        .help(url)
    }

    private func redeem() {
        error = nil
        Task { @MainActor in
            do {
                try await access.redeem(code)
                code = ""
            } catch ActivationLicense.ActivationError.invalidCode {
                self.error = "Check your code and try pasting it again."
            } catch OnlineActivation.Failure.used {
                self.error = "This code has already been used. Contact me above if you need help."
            } catch OnlineActivation.Failure.suspended {
                self.error = "This license is paused. Contact the owner to resume it."
            } catch OnlineActivation.Failure.revoked {
                self.error = "This license has been revoked."
            } catch OnlineActivation.Failure.expired {
                self.error = "This code has expired. Enter a new Pro code."
            } catch OnlineActivation.Failure.update {
                self.error = "Update Super Notch to use this code."
            } catch OnlineActivation.Failure.unavailable {
                self.error = "Couldn’t reach the activation service. Check your connection and try again."
            } catch OnlineActivation.Failure.unverified {
                self.error = "Couldn’t verify your activation. Please contact me above."
            } catch {
                self.error = "Couldn’t save activation on this Mac. Check your storage or contact me above."
            }
        }
    }
}
