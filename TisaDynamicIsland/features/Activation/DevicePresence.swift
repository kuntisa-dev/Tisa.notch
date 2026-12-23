import AppKit
import IOKit
import Observation

/// Optional, per-license sharing. Only clicks and scrolling delivered to this app count.
/// Never send input events, window titles, account names or a hardware identifier.
@MainActor @Observable
final class DevicePresence {
    static let shared = DevicePresence()
    private static let preference = OnlineActivation.domain + "presence"
    private(set) var sharedDigest = UserDefaults.standard.string(forKey: preference)
    private(set) var message: String?
    @ObservationIgnored private var lastUse: Date?
    @ObservationIgnored private var eventMonitor: Any?
    @ObservationIgnored private var loop: Task<Void,Never>?
    @ObservationIgnored private var busy = false
    @ObservationIgnored private var again = false

    static let family: String = {
        let service = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/product")
        guard service != IO_OBJECT_NULL else { return "Mac" }
        defer { IOObjectRelease(service) }
        guard let data = IORegistryEntryCreateCFProperty(service, "product-name" as CFString,
                    kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data else { return "Mac" }
        let name = String(decoding: data.prefix { $0 != 0 }, as: UTF8.self)
        return ["MacBook Pro","MacBook Air","MacBook","iMac Pro","iMac","Mac mini","Mac Studio","Mac Pro"]
            .first(where: { name.hasPrefix($0) }) ?? "Mac"
    }()

    static func snapshot(lastUse: Date?, now: Date = Date()) -> [String:String] {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let age = lastUse.map { now.timeIntervalSince($0) } ?? 120
        return ["mode":"share", "family":family, "os":"\(os.majorVersion).\(os.minorVersion)",
                "app":Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "0.0",
                "age":age >= 0 && age < 120 ? String(Int(age)) : "idle"]
    }

    private var activeDigest: String? {
        guard let receipt = ProAccess.shared.receipt, receipt.state() == "active",
              receipt.digest == sharedDigest else { return nil }
        return receipt.digest
    }

    func setSharing(_ enabled: Bool) {
        let previous = sharedDigest
        sharedDigest = enabled ? ProAccess.shared.receipt?.digest : nil
        let defaults = UserDefaults.standard
        defaults.set(sharedDigest, forKey: Self.preference)
        if let previous, previous != sharedDigest {
            defaults.set(previous, forKey: Self.preference + ".clear")
        }
        lastUse = nil
        message = nil
        start()
    }

    func start() {
        loop?.cancel()
        loop = nil
        if activeDigest == nil, let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
            lastUse = nil
        }
        guard sharedDigest != nil || UserDefaults.standard.string(forKey: Self.preference + ".clear") != nil
        else { return }
        if activeDigest != nil && eventMonitor == nil {
            eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown,.rightMouseDown,.scrollWheel]) {
                [weak self] event in
                MainActor.assumeIsolated { self?.lastUse = Date() }
                return event
            }
        }
        loop = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                await self?.sync()
                guard let self, self.activeDigest != nil ||
                    UserDefaults.standard.string(forKey: Self.preference + ".clear") != nil else { return }
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    private func sync() async {
        guard !busy else { again = true; return }
        guard let license = ActivationLicense.current() else { return }
        busy = true
        defer {
            busy = false
            if again { again = false; start() }
        }
        let clearKey = Self.preference + ".clear"
        do {
            if let digest = UserDefaults.standard.string(forKey: clearKey) {
                try await license.reportPresence(digest: digest, fields: ["mode":"clear"])
                if UserDefaults.standard.string(forKey: clearKey) == digest {
                    UserDefaults.standard.removeObject(forKey: clearKey)
                }
            }
            if let digest = activeDigest, !Task.isCancelled {
                try await license.reportPresence(digest: digest, fields: Self.snapshot(lastUse: lastUse))
            }
            message = nil
        } catch {
            if !Task.isCancelled {
                message = sharedDigest == nil ? "Sharing is off. Saved status will clear when connected." :
                    "Status unavailable. Retrying automatically."
            }
        }
    }
}
