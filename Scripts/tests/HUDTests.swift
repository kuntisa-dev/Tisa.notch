//
//  HUDTests.swift
//  Tisa Dynamic Island
//
//  The HUDs' logic: the Segments blocks, the level symbols and percentages, and what kind of
//  output a device is. Run with Scripts/test-huds.sh.
//

import CoreAudio
import Foundation

nonisolated(unsafe) var failures = 0

func check(_ condition: Bool, _ name: String) {
    if !condition {
        failures += 1
        print("FAIL: \(name)")
    }
}

@main
struct HUDTests {
    @MainActor static func main() async {
        await brightnessQueue()
        segments()
        levels()
        outputs()
        scrollSteps()
        impulse()
        surface()
        sun()
        wave()
        notices()
        micMeter()
        headphoneBattery()
        limits()
        timing()
        quickPresets()
        limitFeedback()
        heroStyle()
        processPrototype()
        if failures > 0 {
            print("\(failures) HUD test(s) failed.")
            exit(1)
        }
        print("All HUD tests passed.")
    }

    @MainActor static func brightnessQueue() async {
        let queue = HUDBrightnessQueue()
        var events: [Int] = []
        await withCheckedContinuation { done in
            queue.enqueue { events.append(1); await Task.yield(); events.append(2) }
            queue.enqueue { events.append(3); done.resume() }
        }
        check(events == [1,2,3], "serialize brightness steps even across suspension")
        await withCheckedContinuation { done in
            queue.enqueue { events.append(4) }
            queue.enqueue(replace: true) { events.append(5) }
            queue.enqueue { events.append(6); done.resume() }
        }
        check(events == [1,2,3,5,6], "a drag supersedes queued work and preserves later steps")
    }

    static func scrollSteps() {
        var s = HUDScrollSteps()
        func take(_ d: Double, _ t: Double, _ c: HUDChannel = .volume) -> Int {
            s.consume(d, precise: true, time: t, channel: c)
        }
        check(take(12, 1) == 0 && take(15, 1.1) == 1 && take(21, 1.2) == 1, "trackpad remainder")
        check(take(20, 2) == 0 && take(-10, 2.1) == 0 && take(-14, 2.2) == -1, "reverse")
        check(take(20, 3) == 0 && take(8, 3.4) == 0 && take(19, 3.5, .display) == 0, "reset stale and modifier")
        check(take(500, 4) == 2 && s.consume(-5, precise: false, time: 5, channel: .volume) == -1, "wheel and fast trackpad")
        check(HUDChannel(option: true, control: true) == .keyboard && HUDChannel(option: true, control: false) == .display, "modifier priority")
    }

    static func impulse() {
        check(HUDImpulse.end(old: 1, new: 1, direction: 1) == 1 && HUDImpulse.end(old: 0, new: 0, direction: -1) == -1, "bump outward only")
        check(HUDImpulse.end(old: 0.95, new: 1, direction: 1) == 0 && HUDImpulse.end(old: 1, new: 1, direction: -1) == 0, "arrival and reversal")
        check(HUDImpulse.bump(0) == 0 && HUDImpulse.bump(0.1) > 0.8 && HUDImpulse.bump(0.32) == 0, "bump settles")
    }

    static func surface() {
        check(HUDLookChoice.plain.surface(avengers: true) == .plain, "plain overrides armor")
        check(HUDLookChoice.theme.surface(avengers: false) == .glass && HUDLookChoice.theme.surface(avengers: true) == .armor, "themed surfaces")
    }

    static func sun() {
        check(HUDSunLevel(-1).warmth == 0 && HUDSunLevel(2).warmth == 1, "sun clamps tint")
        check(HUDSunLevel(0).rayReach < HUDSunLevel(0.5).rayReach && HUDSunLevel(1).rayReach > 0.45, "rays grow")
    }

    static func wave() {
        check(HUDWave.height([], fraction: 0.5, time: 1) == 0 && HUDWave.height([0], fraction: 0.2, time: 0) == 0, "silent waveform")
        check(HUDWave.height([2], fraction: 0.5, time: 0) == 1 && HUDWave.height([1], fraction: 0, time: 999) == 0, "bounded waveform and tapered edges")
        check(HUDWave.height([0,1], fraction: 0.5, time: 1.5) == 0, "negative phase wraps")
    }

    static func notices() {
        check(HUDEventRules.charge(minutes: 75, percent: 43) == "1h 15m to full" && HUDEventRules.charge(minutes: 60, percent: 50) == "1h to full", "charger duration")
        check(HUDEventRules.charge(minutes: -1, percent: 80) == "Plugged in" && HUDEventRules.charge(minutes: 0, percent: 100) == "Fully charged", "no invented estimate")
        check(HUDEventRules.newlyConnected(previous: nil, current: [1]) == nil && HUDEventRules.newlyConnected(previous: [1], current: [1,2]) == 2, "silent launch, then connection")
        check(HUDEventRules.newlyConnected(previous: [1,2], current: [1]) == nil, "no disconnect alert")
    }

    static func micMeter() {
        check(HUDInputLevel.normalized(0) == 0 && HUDInputLevel.normalized(.nan) == 0, "silence and invalid input")
        check(abs(HUDInputLevel.normalized(0.01) - 1.0/3.0) < 0.001 && HUDInputLevel.normalized(2) == 1, "dB range and saturation")
    }

    static func headphoneBattery() {
        func parse(_ items: [[String:Any]]) -> String? {
            let data = try! JSONSerialization.data(withJSONObject: ["SPBluetoothDataType": [["device_connected": items]]])
            return HUDBluetoothBattery.summary(data, named: "Buds")
        }
        let pair = ["Buds": ["device_batteryLevelLeft": "40%", "device_batteryLevelRight": " 65 %", "device_batteryLevelCase": "101%"]]
        check(parse([pair]) == "L 40% · R 65%", "missing or invalid component omitted")
        check(parse([["Buds": ["device_batteryLevelCase": " 92% "]]]) == "Case 92%", "case alone")
        check(parse([pair,pair]) == nil && parse([["Other": ["device_batteryLevelMain": "70%"]]]) == nil, "ambiguous or incorrect device")
        check(parse([["device_name": "Buds", "device_batteryLevelMain": 0]]) == "0%", "reported zero is valid")
        check(HUDBluetoothBattery.summary(Data(), named: "Buds") == nil, "malformed report")
    }

    static func limits() {
        check(AudioOutputKind.airPodsMax.personal && AudioOutputKind.beats.personal && !AudioOutputKind.homePod.personal, "choose output group")
        let limit = HUDVolume.limit(personal: true, headphones: 0.7, speakers: 1)
        check(HUDVolume.clamp(0.9, to: limit) == 0.7 && HUDVolume.clamp(-1, to: limit) == 0, "clamp absolute and relative")
        check(HUDVolume.limit(personal: false, headphones: 0.6, speakers: 2) == 1, "speaker setting bounded")
        check(!HUDVolume.exceeds(0.70001, limit: limit) && HUDVolume.exceeds(0.75, limit: limit), "ignore floating point noise")
    }

    static func timing() {
        check(HUDTiming.seconds(0) == 1 && HUDTiming.seconds(5) == 4 && HUDTiming.seconds(.nan) == 1.5, "HUD timeout")
        check(HUDTiming.step(12) == 1.0/16, "invalid step fallback")
        for n in HUDTiming.choices {
            check(HUDTiming.step(n) * Float(n) == 1, "step count")
            check(HUDLevel.blocks(for: Double(HUDTiming.step(n, fine: true))).partial == 4.0 / Double(n), "fine segment fill")
        }
    }

    static func quickPresets() {
        var presets: [HUDPreset] = []
        for _ in 0..<5 { presets = HUDPreset.add(to: presets) }
        check(presets.count == 3 && Set(presets.map(\.id)).count == 3, "three unique slots")
        presets.remove(at: 1)
        presets = HUDPreset.add(to: presets)
        check(presets.last?.title == "Preset 2", "reuse free name")
        let blank = HUDPreset(name: "  ", volume: 0.9, brightness: 2)
        check(blank.title == "Preset" && blank.levels(limit: 0.4) == (0.4,1), "blank name and protected levels")
        check((try? JSONDecoder().decode([HUDPreset].self, from: JSONEncoder().encode(presets))) == presets, "preset round trip")
    }

    static func limitFeedback() {
        let stereo = HUDVolume.scaled([1: 0.95, 2: 0.35], to: 0.7)
        check(stereo[1] == 0.7 && abs((stereo[2] ?? 0) - 0.257895) < 0.00001, "cap the peak and preserve balance")
        check(HUDVolume.scaled([1: 0, 2: 0], to: 0.5) == [1: 0.5, 2: 0.5], "raise silent output")
        var correction = HUDLimitCorrection()
        correction.didWrite([1: 0.95, 2: 0.35], limit: 0.7)
        check(!correction.shouldWrite([1: 0.95, 2: 0.35], limit: 0.7), "ignore unchanged failed write")
        check(correction.shouldWrite([1: 0.95, 2: 0.9], limit: 0.7), "retry when another channel changes")
        check(correction.shouldWrite([0: 0.9], limit: 0.7), "enforce cap")
        correction.didWrite([0: 0.71], limit: 0.7)
        check(!correction.shouldWrite([0: 0.71], limit: 0.7), "avoid a hardware feedback loop")
        check(!correction.shouldWrite([0: 0.5], limit: 0.7), "safe reading clears rejection")
        check(correction.shouldWrite([0: 0.71], limit: 0.7), "correct new external change")
    }

    static func heroStyle() {
        check(HUDStyle.allCases.count == 4 && HUDStyle.hero.showsNumber, "Hero includes a percentage")
        check(!HUDStyle.hero.usesInline(true) && !HUDStyle.hero.usesInline(false), "Hero always drops below")
        check(HUDStyle.bar.usesInline(true) && !HUDStyle.segments.usesInline(false), "other styles keep position")
        check(HUDStyle(rawValue: "hero") == .hero, "saved Hero style")
    }

    static func processPrototype() {
        let rows: [HUDOutputProcess] = [
            .init(pid: 1, bundle: "own", active: true),
            .init(pid: 2, bundle: "music", active: true),
            .init(pid: 3, bundle: "music", active: true),
            .init(pid: 3, bundle: "music", active: true),
            .init(pid: 4, bundle: "inactive", active: false),
            .init(pid: 5, bundle: nil, active: true),
            .init(pid: 6, bundle: " ", active: true),
            .init(pid: -1, bundle: nil, active: true)
        ]
        let groups = HUDOutputProcess.groups(rows, excluding: 1)
        check(groups == [.app("music"): [2, 3], .process(5): [5], .process(6): [6]], "group activity, exclude self and silence, separate unknown apps")
        let stereo: [Float] = [-1, 1, -0.25, 0.5, 0, 0]
        check(HUDSyntheticGain.scale(stereo, gain: 0.5) == [-0.5, 0.5, -0.125, 0.25, 0, 0], "attenuate both channels equally")
        check(HUDSyntheticGain.scale(stereo, gain: 2) == stereo, "never amplify")
        check(HUDSyntheticGain.scale([1, -1], gain: -1) == [0, 0], "mute")
        check(HUDSyntheticGain.scale([.nan, .infinity], gain: 1) == [0, 0] && HUDSyntheticGain.scale([1], gain: .nan) == [0], "invalid samples and gain")
        if CommandLine.arguments.contains("--probe") {
            guard let rows = HUDProcessProbe.snapshot() else {
                check(false, "Core Audio process metadata unavailable")
                return
            }
            let active = HUDOutputProcess.groups(rows, excluding: ProcessInfo.processInfo.processIdentifier)
            print("Read-only probe: \(rows.count) processes, \(active.count) active output groups. No audio captured.")
        }
    }

    static func segments() {
        check(HUDLevel.blocks(for: 0) == (0, 0), "nothing lit at zero")
        check(HUDLevel.blocks(for: 1) == (16, 0), "all sixteen at full")
        for press in 0...16 {
            let value = Double(press) / 16
            check(HUDLevel.blocks(for: value) == (press, 0), "one block per key press (\(press))")
        }
        check(HUDLevel.blocks(for: 10.0 / 16 + 1.0 / 64) == (10, 0.25), "a fine step lights a quarter block")
        check(HUDLevel.blocks(for: 0.62499999) == (10, 0), "rounding noise doesn't light a sliver")
        check(HUDLevel.blocks(for: 1.3) == (16, 0) && HUDLevel.blocks(for: -0.2) == (0, 0), "out of range is clamped")
    }

    static func levels() {
        check(HUDLevel.percent(0.625) == 63 && HUDLevel.percent(1) == 100 && HUDLevel.percent(0) == 0, "percentages")
        check(HUDLevel.volumeSymbol(0) == "speaker.slash.fill", "muted shows the slashed speaker")
        check(HUDLevel.volumeSymbol(0.2) == "speaker.wave.1.fill" && HUDLevel.volumeSymbol(0.5) == "speaker.wave.2.fill"
              && HUDLevel.volumeSymbol(0.9) == "speaker.wave.3.fill", "more waves as it gets louder")
        check(HUDLevel.brightnessSymbol(0.2) == "sun.min.fill" && HUDLevel.brightnessSymbol(0.8) == "sun.max.fill", "a bigger sun when brighter")
        check(HUDStyle.glow.showsNumber && !HUDStyle.bar.showsNumber && !HUDStyle.segments.showsNumber, "Glow always shows the number")
    }

    static func outputs() {
        let builtIn = kAudioDeviceTransportTypeBuiltIn
        check(AudioOutputKind(transport: builtIn, name: "MacBook Pro Speakers", dataSource: AudioOutputKind.code("ispk")) == .speakers,
              "built-in speakers")
        check(AudioOutputKind(transport: builtIn, name: "External Headphones", dataSource: AudioOutputKind.code("hdpn")) == .headphones,
              "the headphone jack")
        let bluetooth = kAudioDeviceTransportTypeBluetooth
        check(AudioOutputKind(transport: bluetooth, name: "Kuntisa’s AirPods Pro") == .airPodsPro, "AirPods Pro by name")
        check(AudioOutputKind(transport: bluetooth, name: "AirPods Max") == .airPodsMax, "AirPods Max by name")
        check(AudioOutputKind(transport: bluetooth, name: "AirPods") == .airPods, "AirPods by name")
        check(AudioOutputKind(transport: bluetooth, name: "Beats Studio Pro") == .beats, "Beats by name")
        check(AudioOutputKind(transport: bluetooth, name: "WH-1000XM5") == .headphones, "other Bluetooth is headphones")
        check(AudioOutputKind(transport: kAudioDeviceTransportTypeAirPlay, name: "Living Room") == .airPlay, "AirPlay")
        check(AudioOutputKind(transport: kAudioDeviceTransportTypeAirPlay, name: "Kitchen HomePod") == .homePod, "a HomePod over AirPlay")
        check(AudioOutputKind(transport: kAudioDeviceTransportTypeHDMI, name: "LG UltraFine") == .display, "HDMI display")
        check(AudioOutputKind(transport: kAudioDeviceTransportTypeDisplayPort, name: "Studio Display") == .display, "DisplayPort display")
        check(AudioOutputKind(transport: kAudioDeviceTransportTypeUSB, name: "Scarlett 2i2") == .usb, "USB interface")
        check(AudioOutputKind(transport: kAudioDeviceTransportTypeVirtual, name: "BlackHole 2ch") == .virtual, "virtual device")
        check(AudioOutputKind.code("hdpn") == 0x6864_706E, "four-letter codes")
        check(!AudioOutputKind.speakers.replacesSpeakerIcon && AudioOutputKind.airPodsPro.replacesSpeakerIcon,
              "only other outputs replace the speaker icon")
    }
}
