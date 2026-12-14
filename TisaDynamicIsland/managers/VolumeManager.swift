//
//  VolumeManager.swift
//  TisaDynamicIsland
//
//

import AppKit
import Combine
import CoreAudio
import Defaults
import Foundation

@MainActor final class VolumeManager: NSObject, ObservableObject {
    static let shared = VolumeManager()

    @Published private(set) var rawVolume: Float = 0
    @Published private(set) var isMuted: Bool = false
    @Published private(set) var lastChangeAt: Date = .distantPast

    let visibleDuration: TimeInterval = 1.2

    @Published private(set) var limit: Float = 1
    private var watches = Set<AnyCancellable>()
    private var watchedID = kAudioObjectUnknown
    private var listeners: [(AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []

    private var correction = HUDLimitCorrection()
    private var didInitialFetch = false
    private var channels: [UInt32] = []
    private var useChannelControls = false
    private var beforeSoftwareMute: [UInt32: Float]?
    var displayVolume: Float { isMuted ? 0 : rawVolume }

    private override init() {
        super.init()
        setupAudioListener()
    }

    var shouldShowOverlay: Bool { Date().timeIntervalSince(lastChangeAt) < visibleDuration }

    // MARK: - Public Control API
    func change(by delta: Float, explicit: Bool = false) {
        guard let current = readLevels().values.max() else { return }
        let actual = setAbsolute(current + delta)
        HUDMotion.shared.press(.volume, old: current, new: actual, delta: delta)
        TisaViewCoordinator.shared.toggleSneakPeek(status: true, type: .volume, value: CGFloat(actual), explicit: explicit)
    }

    func toggleMuteAction() {
        guard watchedID != kAudioObjectUnknown, watchedID == systemOutputDeviceID() else { return }
        let levels = readLevels()
        let hardwareMuted = hardwareMute()
        if hardwareMuted == true {
            setHardwareMute(false)
        } else if let saved = beforeSoftwareMute, levels.values.max() == 0 {
            writeLevels(HUDVolume.scaled(saved, to: min(saved.values.max() ?? 0, limit)))
        } else if hardwareMuted == nil || !setHardwareMute(true) {
            if let peak = levels.values.max(), peak > 0, writeLevels(levels.mapValues { _ in 0 }) {
                beforeSoftwareMute = levels
            }
        }
        fetchCurrentVolume()
        guard !levels.isEmpty || isMuted else { return }
        TisaViewCoordinator.shared.toggleSneakPeek(status: true, type: .volume, value: CGFloat(displayVolume))
    }

    func refresh() { fetchCurrentVolume() }

    @discardableResult
    func setAbsolute(_ value: Float) -> Float {
        let levels = readLevels()
        guard let peak = levels.values.max() else { return displayVolume }
        let target = HUDVolume.clamp(value, to: limit)
        let reference = peak == 0 ? beforeSoftwareMute ?? levels : levels
        if writeLevels(HUDVolume.scaled(reference, to: target)) {
            if target == 0, peak > 0 { beforeSoftwareMute = levels }
            if target > 0, hardwareMute() == true { setHardwareMute(false) }
        }
        fetchCurrentVolume()
        lastChangeAt = Date()
        return displayVolume
    }

    // MARK: - CoreAudio Helpers
    private func systemOutputDeviceID() -> AudioObjectID {
        var defaultDeviceID = kAudioObjectUnknown
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &defaultDeviceID
        )
        if status != noErr { return kAudioObjectUnknown }
        return defaultDeviceID
    }

    private func fetchCurrentVolume() {
        let deviceID = systemOutputDeviceID()
        guard deviceID != kAudioObjectUnknown else { return }
        if deviceID != watchedID { AudioOutputs.shared.refresh(); return }
        var levels = readLevels()
        let correcting = correction.shouldWrite(levels, limit: limit)
        if correcting {
            writeLevels(HUDVolume.scaled(levels, to: limit))
            levels = readLevels()
            correction.didWrite(levels, limit: limit)
        }
        let level = levels.values.max() ?? 0
        if level > 0 { beforeSoftwareMute = nil }
        if rawVolume != level && didInitialFetch { lastChangeAt = Date() }
        rawVolume = level
        didInitialFetch = true
        let muted = hardwareMute() == true || (beforeSoftwareMute != nil && level == 0)
        if correcting, !levels.isEmpty, !muted, !HUDVolume.exceeds(level, limit: limit) {
            TisaViewCoordinator.shared.toggleSneakPeek(status: true, type: .volume,
                value: CGFloat(level), explicit: true, limited: true)
        }
        if isMuted != muted { lastChangeAt = Date(); isMuted = muted }
    }

    private func setupAudioListener() {
        AudioOutputs.shared.$current.sink { [weak self] output in
            guard let self else { return }
            self.watch(output?.id ?? kAudioObjectUnknown)
            self.updateLimit(output)
        }.store(in: &watches)
        for key in [Defaults.Keys.hudPersonalLimit, .hudSpeakerLimit] {
            Defaults.publisher(key, options: [])
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.updateLimit(AudioOutputs.shared.current) }
                .store(in: &watches)
        }
    }

    private func updateLimit(_ output: AudioOutput?) {
        correction = HUDLimitCorrection()
        limit = HUDVolume.limit(personal: output?.kind.personal == true,
                                headphones: Defaults[.hudPersonalLimit], speakers: Defaults[.hudSpeakerLimit])
        fetchCurrentVolume()
    }

    private func watch(_ id: AudioObjectID) {
        guard watchedID != id else { return }
        for (var address, listener) in listeners {
            AudioObjectRemovePropertyListenerBlock(watchedID, &address, .main, listener)
        }
        listeners.removeAll()
        watchedID = id
        beforeSoftwareMute = nil
        rawVolume = 0
        isMuted = false
        didInitialFetch = false
        guard id != kAudioObjectUnknown else { return }
        channels = outputChannels(id)
        // Some interfaces publish a read-only aggregate alongside writable channels.
        func canAdjust(_ element: UInt32) -> Bool {
            var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput, mElement: element)
            var writable: DarwinBoolean = false
            return AudioObjectHasProperty(id, &address)
                && AudioObjectIsPropertySettable(id, &address, &writable) == noErr && writable.boolValue
        }
        useChannelControls = !canAdjust(0) && channels.contains(where: canAdjust)
        for selector in [kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyMute, kAudioDevicePropertyDataSource] {
            let elements: [UInt32] = selector == kAudioDevicePropertyVolumeScalar ? [0] + channels : [0]
            for element in elements {
                var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
                guard AudioObjectHasProperty(id, &address) else { continue }
                let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                    Task { @MainActor in
                        guard let self, self.watchedID == id else { return }
                        if selector == kAudioDevicePropertyDataSource { AudioOutputs.shared.refresh() }
                        self.fetchCurrentVolume()
                    }
                }
                if AudioObjectAddPropertyListenerBlock(id, &address, .main, listener) == noErr {
                    listeners.append((address, listener))
                }
            }
        }
    }

    private func outputChannels(_ id: AudioObjectID) -> [UInt32] {
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        let fallback: [UInt32] = [1, 2, 3, 4]
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr,
              size >= MemoryLayout<AudioBufferList>.size else { return fallback }
        let storage = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { storage.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, storage) == noErr else { return fallback }
        let buffers = UnsafeMutableAudioBufferListPointer(storage.assumingMemoryBound(to: AudioBufferList.self))
        let count = buffers.reduce(UInt32(0)) { $0 + $1.mNumberChannels }
        return count > 0 ? Array(1...count) : fallback
    }

    private func readLevels() -> [UInt32: Float] {
        guard watchedID != kAudioObjectUnknown, watchedID == systemOutputDeviceID() else { return [:] }
        if !useChannelControls, let master = readValidatedScalar(deviceID: watchedID, element: 0) {
            return [0: master]
        }
        var levels: [UInt32: Float] = [:]
        for channel in channels {
            levels[channel] = readValidatedScalar(deviceID: watchedID, element: channel)
        }
        return levels
    }

    @discardableResult
    private func writeLevels(_ levels: [UInt32: Float]) -> Bool {
        guard watchedID != kAudioObjectUnknown, watchedID == systemOutputDeviceID() else { return false }
        var written = false
        for (element, value) in levels {
            if writeValidatedScalar(deviceID: watchedID, element: element, value: value) { written = true }
        }
        return written
    }

    private var muteAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private func hardwareMute() -> Bool? {
        var address = muteAddress
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectHasProperty(watchedID, &address),
              AudioObjectGetPropertyData(watchedID, &address, 0, nil, &size, &muted) == noErr else { return nil }
        return muted != 0
    }

    @discardableResult
    private func setHardwareMute(_ enabled: Bool) -> Bool {
        var address = muteAddress
        var muted: UInt32 = enabled ? 1 : 0
        guard watchedID != kAudioObjectUnknown, watchedID == systemOutputDeviceID() else { return false }
        return AudioObjectSetPropertyData(watchedID, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &muted) == noErr
    }

    private func readValidatedScalar(deviceID: AudioObjectID, element: UInt32) -> Float32? {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: element
        )
        guard AudioObjectHasProperty(deviceID, &addr) else { return nil }
        var sizeNeeded: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &addr, 0, nil, &sizeNeeded) == noErr,
            sizeNeeded == UInt32(MemoryLayout<Float32>.size)
        else { return nil }
        var vol = Float32(0)
        var size = sizeNeeded
        let status = AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &vol)
        return status == noErr && vol.isFinite && (0...1).contains(vol) ? vol : nil
    }

    private func writeValidatedScalar(deviceID: AudioObjectID, element: UInt32, value: Float32)
        -> Bool
    {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: element
        )
        guard AudioObjectHasProperty(deviceID, &addr) else { return false }
        var sizeNeeded: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &addr, 0, nil, &sizeNeeded) == noErr,
            sizeNeeded == UInt32(MemoryLayout<Float32>.size)
        else { return false }
        var val = value
        return AudioObjectSetPropertyData(deviceID, &addr, 0, nil, sizeNeeded, &val) == noErr
    }
}
