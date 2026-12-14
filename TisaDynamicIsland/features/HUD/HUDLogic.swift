//
//  HUDLogic.swift
//  TisaDynamicIsland
//
//  What the volume, brightness and keyboard-light HUDs show, without SwiftUI: the level's
//  styles and colours, how many blocks the Segments style lights, which symbol matches a
//  level, and what kind of output the sound is going to. Checked by Scripts/test-huds.sh.
//

import CoreAudio
import Foundation

enum HUDStyle: String, CaseIterable, Codable {
    case bar, segments, glow, hero

    var title: String {
        switch self {
        case .bar: return "Bar"
        case .segments: return "Segments"
        case .glow: return "Glow"
        case .hero: return "Hero"
        }
    }

    var note: String {
        switch self {
        case .bar: return "A slim bar, solid or fading."
        case .segments: return "Sixteen blocks with partial steps."
        case .glow: return "A thick glowing bar with the level in large numbers."
        case .hero: return "A larger card below the notch with the device name and level."
        }
    }

    var showsNumber: Bool { self == .glow || self == .hero }
    func usesInline(_ requested: Bool) -> Bool { requested && self != .hero }
}

enum HUDColors: String, CaseIterable, Codable {
    case accent, byType, white

    var title: String {
        switch self {
        case .accent: return "Accent"
        case .byType: return "By type"
        case .white: return "White"
        }
    }
}

enum HUDLevel {
    static let blocks = 16

    /// For Segments: how many blocks are fully lit, and how much of the next one (⌥⇧ steps
    /// light a quarter of a block at a time).
    static func blocks(for value: Double) -> (full: Int, partial: Double) {
        let lit = (max(0, min(1, value)) * Double(blocks) * 16).rounded() / 16
        let full = Int(lit)
        return (full, lit - Double(full))
    }

    static func percent(_ value: Double) -> Int {
        Int((max(0, min(1, value)) * 100).rounded())
    }

    static func volumeSymbol(_ value: Double) -> String {
        if value <= 0 { return "speaker.slash.fill" }
        if value < 0.34 { return "speaker.wave.1.fill" }
        return value < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }

    static func brightnessSymbol(_ value: Double) -> String {
        value < 0.5 ? "sun.min.fill" : "sun.max.fill"
    }

    static func backlightSymbol(_ value: Double) -> String {
        value < 0.5 ? "light.min" : "light.max"
    }
}

/// What an output is, from Core Audio's transport type, its name and, for the built-in output,
/// its data source (the speakers or the headphone jack).
enum AudioOutputKind: Equatable {
    case speakers, headphones, airPods, airPodsPro, airPodsMax, beats, homePod, airPlay, display, usb, virtual, other

    init(transport: UInt32, name: String, dataSource: UInt32? = nil) {
        let name = name.lowercased()
        if name.contains("airpods max") { self = .airPodsMax; return }
        if name.contains("airpods pro") { self = .airPodsPro; return }
        if name.contains("airpods") { self = .airPods; return }
        if name.contains("beats") { self = .beats; return }
        if name.contains("homepod") { self = .homePod; return }
        switch transport {
        case kAudioDeviceTransportTypeBuiltIn:
            self = dataSource == Self.code("hdpn") ? .headphones : .speakers
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE:
            self = .headphones
        case kAudioDeviceTransportTypeAirPlay:
            self = .airPlay
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort:
            self = .display
        case kAudioDeviceTransportTypeUSB, kAudioDeviceTransportTypeThunderbolt, kAudioDeviceTransportTypeFireWire:
            self = .usb
        case kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate, kAudioDeviceTransportTypeAutoAggregate:
            self = .virtual
        default:
            self = .other
        }
    }

    /// A four-letter Core Audio code, such as a data source's.
    static func code(_ text: String) -> UInt32 {
        text.utf8.reduce(0) { $0 << 8 | UInt32($1) }
    }

    var symbol: String {
        switch self {
        case .speakers: return "laptopcomputer"
        case .headphones: return "headphones"
        case .airPods: return "airpods"
        case .airPodsPro: return "airpods.pro"
        case .airPodsMax: return "airpods.max"
        case .beats: return "beats.headphones"
        case .homePod: return "homepod.fill"
        case .airPlay: return "airplayaudio"
        case .display: return "display"
        case .usb: return "hifispeaker.fill"
        case .virtual: return "waveform"
        case .other: return "speaker.wave.2.fill"
        }
    }

    /// A short name for the HUD, where the device's own name may not fit.
    var title: String {
        switch self {
        case .speakers: return "Speakers"
        case .headphones: return "Headphones"
        case .airPods: return "AirPods"
        case .airPodsPro: return "AirPods Pro"
        case .airPodsMax: return "AirPods Max"
        case .beats: return "Beats"
        case .homePod: return "HomePod"
        case .airPlay: return "AirPlay"
        case .display: return "Display"
        case .usb: return "USB audio"
        case .virtual: return "Virtual"
        case .other: return "Output"
        }
    }

    /// The built-in speakers keep the level's speaker icon; anything else shows its own.
    var replacesSpeakerIcon: Bool { self != .speakers && self != .other }
}

extension AudioOutputKind {
    var personal: Bool {
        switch self {
        case .headphones, .airPods, .airPodsPro, .airPodsMax, .beats: return true
        default: return false
        }
    }
}
