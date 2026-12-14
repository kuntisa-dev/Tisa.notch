import Foundation

enum HUDChannel {
    case volume, display, keyboard

    init(option: Bool, control: Bool) {
        self = control ? .keyboard : option ? .display : .volume
    }
}

struct HUDScrollSteps {
    private var remainder = 0.0
    private var lastTime = -Double.infinity
    private var channel: HUDChannel?

    mutating func consume(_ delta: Double, precise: Bool, time: Double, channel: HUDChannel) -> Int {
        guard delta.isFinite, delta != 0 else { return 0 }
        if !precise || time - lastTime > 0.3 || self.channel != channel || remainder.sign != delta.sign {
            remainder = 0
        }
        self.channel = channel
        lastTime = time
        if !precise { return delta > 0 ? 1 : -1 }
        // Ignore momentum at the source. Limit a single unusually large trackpad event.
        remainder += min(48, max(-48, delta))
        let steps = Int(remainder / 24)
        remainder -= Double(steps * 24)
        return steps
    }
}

enum HUDImpulse {
    static let duration = 0.32
    static func end(old: Float, new: Float, direction: Float) -> Int {
        if direction > 0 && old >= 1 && new >= 1 { return 1 }
        if direction < 0 && old <= 0 && new <= 0 { return -1 }
        return 0
    }
    static func bump(_ elapsed: Double) -> Double {
        guard elapsed > 0 && elapsed < duration else { return 0 }
        let t = elapsed / duration
        return sin(t * .pi) * (1 - t) * 1.7
    }
}

enum HUDLookChoice: String, Codable, CaseIterable {
    case plain, theme
    enum Surface { case plain, glass, armor }
    func surface(avengers: Bool) -> Surface {
        self == .plain ? .plain : avengers ? .armor : .glass
    }
}

struct HUDSunLevel {
    let warmth: Double
    var rayReach: Double { 0.34 + 0.12 * warmth }
    init(_ value: Double) { warmth = min(1, max(0, value)) }
}

enum HUDWave {
    static func height(_ bands: [Float], fraction x: Double, time: Double) -> Double {
        guard !bands.isEmpty else { return 0 }
        let phase = x * Double(bands.count) - time * 1.8
        let index = (Int(floor(phase)) % bands.count + bands.count) % bands.count
        let amplitude = min(1, max(0, Double(bands[index])))
        return amplitude * (0.4 + 0.6 * abs(sin(phase * .pi))) * sin(.pi * x)
    }
}

enum HUDEventRules {
    static func charge(minutes: Int, percent: Int) -> String {
        if percent >= 100 { return "Fully charged" }
        guard minutes > 0 && minutes != 65535 else { return "Plugged in" }
        let (h, m) = (minutes / 60, minutes % 60)
        let time = h == 0 ? "\(m)m" : m == 0 ? "\(h)h" : "\(h)h \(m)m"
        return "\(time) to full"
    }

    static func newlyConnected(previous: Set<UInt32>?, current: [UInt32]) -> UInt32? {
        guard let previous else { return nil }
        return current.first { !previous.contains($0) }
    }
}

enum HUDInputLevel {
    static func normalized(_ rms: Float) -> Double {
        guard rms.isFinite, rms > 0 else { return 0 }
        return min(1, max(0, (20 * log10(Double(rms)) + 60) / 60))
    }
}

enum HUDBluetoothBattery {
    static func summary(_ data: Data, named name: String) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let controllers = json["SPBluetoothDataType"] as? [[String: Any]] else { return nil }
        let devices = controllers.flatMap { $0["device_connected"] as? [[String: Any]] ?? [] }
        let matches = devices.compactMap { item -> [String: Any]? in
            if item["device_name"] as? String == name { return item }
            return item[name] as? [String: Any]
        }
        guard matches.count == 1, let info = matches.first else { return nil }
        func level(_ component: String) -> Int? {
            guard let raw = info["device_batteryLevel" + component] else { return nil }
            let text = String(describing: raw).trimmingCharacters(in: .whitespaces)
            let digits = text.hasSuffix("%") ? String(text.dropLast()) : text
            guard let value = Int(digits.trimmingCharacters(in: .whitespaces)), (0...100).contains(value) else { return nil }
            return value
        }
        let parts = [("Left", "L"), ("Right", "R"), ("Case", "Case")].compactMap { key, label in
            level(key).map { "\(label) \($0)%" }
        }
        return parts.isEmpty ? level("Main").map { "\($0)%" } : parts.joined(separator: " · ")
    }
}

enum HUDVolume {
    static func limit(personal: Bool, headphones: Double, speakers: Double) -> Float {
        Float(max(0, min(1, personal ? headphones : speakers)))
    }
    static func clamp(_ value: Float, to limit: Float) -> Float { min(limit, max(0, value)) }
    /// On devices without a master control, keep the channel balance as the peak moves.
    static func scaled(_ levels: [UInt32: Float], to target: Float) -> [UInt32: Float] {
        guard let peak = levels.values.max(), peak > 0 else { return levels.mapValues { _ in target } }
        return levels.mapValues { ($0 / peak) * target }
    }

    static func exceeds(_ value: Float, limit: Float) -> Bool { value > limit + 0.0001 }
}

enum HUDTiming {
    static let choices = [16, 32, 64]
    static func step(_ count: Int, fine: Bool = false) -> Float {
        1 / Float((choices.contains(count) ? count : 16) * (fine ? 4 : 1))
    }
    static func seconds(_ requested: Double) -> Double {
        requested.isFinite ? min(4, max(1, requested)) : 1.5
    }
}

struct HUDPreset: Codable, Identifiable, Equatable {
    static let maximum = 3
    var id = UUID()
    var name: String
    var volume = 0.5
    var brightness = 0.5

    var title: String {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? "Preset" : clean
    }

    static func add(to presets: [Self]) -> [Self] {
        guard presets.count < maximum else { return Array(presets.prefix(maximum)) }
        let used = Set(presets.map(\.title))
        let number = (1...maximum).first { !used.contains("Preset \($0)") } ?? 1
        return presets + [Self(name: "Preset \(number)")]
    }

    func levels(limit: Float) -> (volume: Float, brightness: Float) {
        (HUDVolume.clamp(Float(volume), to: limit), min(1, max(0, Float(brightness))))
    }
}

/// A quantized output can round the request up and notify on every write.
/// Wait for a different reading before trying to correct it again.
struct HUDLimitCorrection {
    private var rejected: [UInt32: Float]?
    mutating func shouldWrite(_ value: [UInt32: Float], limit: Float) -> Bool {
        guard value != rejected else { return false }
        rejected = nil
        return HUDVolume.exceeds(value.values.max() ?? 0, limit: limit)
    }
    mutating func didWrite(_ actual: [UInt32: Float], limit: Float) {
        rejected = HUDVolume.exceeds(actual.values.max() ?? 0, limit: limit) ? actual : nil
    }
}
