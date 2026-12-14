//
//  AudioOutputs.swift
//  TisaDynamicIsland
//
//  The Mac's sound outputs and which one is in use, kept up to date by Core Audio, and a way
//  to switch, like the Sound menu in Control Centre. The volume HUD shows the current one.
//

import Combine
import CoreAudio
import Foundation

struct AudioOutput: Identifiable, Equatable {
    let id: AudioObjectID
    let name: String
    let kind: AudioOutputKind
    let bluetooth: Bool
}

@MainActor
final class AudioOutputs: ObservableObject {
    static let shared = AudioOutputs()

    @Published private(set) var all: [AudioOutput] = []
    @Published private(set) var current: AudioOutput?

    private static let system = AudioObjectID(kAudioObjectSystemObject)

    private init() {
        refresh()
        // Devices come and go (AirPods connecting), and the default changes from anywhere.
        for selector in [kAudioHardwarePropertyDefaultOutputDevice, kAudioHardwarePropertyDevices] {
            var address = Self.address(selector)
            AudioObjectAddPropertyListenerBlock(Self.system, &address, .main) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
    }

    /// Makes `output` the Mac's sound output, then shows its volume.
    func select(_ output: AudioOutput) {
        var id = output.id
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
        let status = AudioObjectSetPropertyData(Self.system, &address, 0, nil, UInt32(MemoryLayout<AudioObjectID>.size), &id)
        guard status == noErr else { return }
        refresh()
        // The volume manager reads the new device's level when Core Audio reports the change.
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            TisaViewCoordinator.shared.toggleSneakPeek(status: true, type: .volume, value: CGFloat(VolumeManager.shared.displayVolume))
        }
    }

    func refresh() {
        let outputs = Self.deviceIDs().compactMap(Self.output)
        if outputs != all { all = outputs }
        let id = Self.defaultOutputID()
        let now = outputs.first { $0.id == id }
        if now != current { current = now }
    }

    // MARK: - Core Audio

    private static func address(_ selector: AudioObjectPropertySelector,
                                scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func deviceIDs() -> [AudioObjectID] {
        var address = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }

    private static func defaultOutputID() -> AudioObjectID? {
        var address = address(kAudioHardwarePropertyDefaultOutputDevice)
        var id = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &id) == noErr, id != kAudioObjectUnknown else { return nil }
        return id
    }

    /// Only devices that play sound and can be chosen as the output, as in Control Centre.
    private static func output(_ id: AudioObjectID) -> AudioOutput? {
        var streams = address(kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeOutput)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &size) == noErr, size > 0,
              number(kAudioDevicePropertyDeviceCanBeDefaultDevice, of: id, scope: kAudioDevicePropertyScopeOutput) == 1,
              number(kAudioDevicePropertyIsHidden, of: id) != 1,
              let name = name(of: id)
        else { return nil }
        let transport = number(kAudioDevicePropertyTransportType, of: id) ?? 0
        let dataSource = number(kAudioDevicePropertyDataSource, of: id, scope: kAudioDevicePropertyScopeOutput)
        return AudioOutput(id: id, name: name, kind: AudioOutputKind(transport: transport, name: name, dataSource: dataSource),
                           bluetooth: transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE)
    }

    private static func number(_ selector: AudioObjectPropertySelector, of id: AudioObjectID,
                               scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> UInt32? {
        var address = address(selector, scope: scope)
        guard AudioObjectHasProperty(id, &address) else { return nil }
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func name(of id: AudioObjectID) -> String? {
        var address = address(kAudioObjectPropertyName)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &name) {
            AudioObjectGetPropertyData(id, &address, 0, nil, &size, $0)
        }
        guard status == noErr, let name else { return nil }
        return name.takeRetainedValue() as String
    }
}
