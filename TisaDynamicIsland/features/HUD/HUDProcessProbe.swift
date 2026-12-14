#if HUD_PROCESS_PROTOTYPE
import CoreAudio
import Foundation

/// One read-only snapshot for the command-line prototype. An active output
/// stream is not proof of audible playback. No tap, audio buffer or listener.
enum HUDProcessProbe {
    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        .init(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    static func snapshot() -> [HUDOutputProcess]? {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var list = address(kAudioHardwarePropertyProcessObjectList)
        let stride = UInt32(MemoryLayout<AudioObjectID>.stride)
        var bytes: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &bytes) == noErr,
              bytes.isMultiple(of: stride) else { return nil }
        guard bytes > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(bytes / stride))
        let status = ids.withUnsafeMutableBytes { storage in
            AudioObjectGetPropertyData(system, &list, 0, nil, &bytes, storage.baseAddress!)
        }
        guard status == noErr else { return nil }
        return ids.prefix(Int(bytes / stride)).compactMap { id in
            guard let pid = number(kAudioProcessPropertyPID, id),
                  let active = number(kAudioProcessPropertyIsRunningOutput, id) else { return nil }
            return HUDOutputProcess(pid: Int32(bitPattern: pid), bundle: active == 1 ? bundle(id) : nil, active: active == 1)
        }
    }

    private static func number(_ selector: AudioObjectPropertySelector, _ id: AudioObjectID) -> UInt32? {
        var key = address(selector)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(id, &key, 0, nil, &size, &value) == noErr,
              size == MemoryLayout<UInt32>.size else { return nil }
        return value
    }

    private static func bundle(_ id: AudioObjectID) -> String? {
        var key = address(kAudioProcessPropertyBundleID)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: value))
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(id, &key, 0, nil, &size, $0)
        }
        guard status == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }
}
#endif
