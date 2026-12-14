#if HUD_PROCESS_PROTOTYPE
import Foundation

/// Process identity is a hint. A browser may use a separate bundle for audio.
struct HUDOutputProcess {
    let pid: Int32
    let bundle: String?
    let active: Bool

    enum Identity: Hashable {
        case app(String)
        case process(Int32)
    }

    static func groups(_ processes: [Self], excluding ownPID: Int32) -> [Identity: Set<Int32>] {
        var result: [Identity: Set<Int32>] = [:]
        for item in processes where item.active && item.pid > 0 && item.pid != ownPID {
            let bundle = item.bundle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let key: Identity = bundle.isEmpty ? .process(item.pid) : .app(bundle)
            result[key, default: []].insert(item.pid)
        }
        return result
    }
}

/// Offline attenuation experiment, driven only by generated test samples.
enum HUDSyntheticGain {
    static func scale(_ samples: [Float], gain: Float) -> [Float] {
        let factor = gain.isFinite ? max(0, min(1, gain)) : 0
        return samples.map { $0.isFinite ? $0 * factor : 0 }
    }
}
#endif
