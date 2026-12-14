//
//  OpenNotchHUD.swift
//  TisaDynamicIsland
//
//

import SwiftUI
import Defaults

/// The HUD in the open notch's header. For volume it starts with the sound output, which
/// opens the list of outputs; the HUD stays up while the pointer rests on it.
struct OpenNotchHUD: View {
    @EnvironmentObject var vm: TisaViewModel
    @Binding var type: SneakContentType
    @Binding var value: CGFloat
    @Binding var icon: String
    @Default(.showOpenNotchHUDPercentage) var showPercentage
    @Default(.hudStyle) private var style
    @Default(.hudColors) private var colors
    @Default(.hudShowsOutput) private var showsOutput

    @Default(.hudPresets) private var presets
    @State private var choosing = false
    @State private var applied: HUDPreset?
    @State private var appliedVolume: CGFloat = 0

    var body: some View {
        Group {
            if choosing && !presets.isEmpty {
                HUDPresetChips(presets: presets, apply: apply) { choosing = false }
            } else {
                ViewThatFits(in: .horizontal) {
                    hud(output: true, name: true)
                    hud(output: true, name: false)
                    hud(output: false, name: false)
                }
                .contentShape(Rectangle())
                .simultaneousGesture(TapGesture(count: 2).onEnded { choosing = !presets.isEmpty })
                .accessibilityAction(named: "Choose preset") { choosing = !presets.isEmpty }
                .help(presets.isEmpty ? "Drag to adjust" : "Double-click for quick presets")
            }
        }
        .task(id: applied) {
            guard let preset = applied else { return }
            try? await Task.sleep(for: .milliseconds(550))
            guard !Task.isCancelled else { return }
            defer { applied = nil }
            guard !choosing, type == .volume,
                  value == appliedVolume else { return }
            TisaViewCoordinator.shared.toggleSneakPeek(status: true, type: .brightness,
                value: CGFloat(preset.levels(limit: VolumeManager.shared.limit).brightness), explicit: true)
        }
        .onHover { TisaViewCoordinator.shared.holdSneakPeek($0) }
        .onDisappear { TisaViewCoordinator.shared.holdSneakPeek(false) }
    }

    private func apply(_ preset: HUDPreset) {
        let levels = preset.levels(limit: VolumeManager.shared.limit)
        appliedVolume = CGFloat(VolumeManager.shared.setAbsolute(levels.volume))
        BrightnessManager.shared.setAbsolute(value: levels.brightness)
        choosing = false
        applied = preset
        TisaViewCoordinator.shared.toggleSneakPeek(status: true, type: .volume, value: appliedVolume, explicit: true)
    }

    private func hud(output: Bool, name: Bool) -> some View {
        let limited = type == .volume && TisaViewCoordinator.shared.sneakPeek.limited
        let showsNumber = !limited && type != .mic && (showPercentage || style.showsNumber)
        return HStack(spacing: 8) {
            if limited {
                HUDLimitNote()
            } else if output && type == .volume && showsOutput {
                AudioOutputMenu(showsName: name)
            }
            HUDIcon(type: type, value: value, icon: icon)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 20, height: 16, alignment: .center)
            if type != .mic {
                DraggableProgressBar(value: $value, type: type, dragThreshold: presets.isEmpty ? 0 : 2, onChange: { newVal in
                    updateSystemValue(newVal)
                })
                .frame(width: limited ? 55 : showsNumber ? 80 : 118)
                .background { if type == .volume { HUDWaveform() } }
            } else {
                if value > 0 { HUDMicMeter() }
                Text(value > 0 ? "Unmuted" : "Muted")
                    .font(.notch(.headline, size: 13))
                    .foregroundStyle(.white)
                    .fixedSize()
            }
            if showsNumber {
                HUDNumber(type: type, value: value)
                    .frame(width: 42, alignment: .trailing)
            }
        }
        .padding(.leading, output && type == .volume && showsOutput ? 4 : 10)
        .padding(.trailing, 10)
        .padding(.vertical, 5)
        .modifier(HUDSurface(capsule: true))
        .fixedSize()
    }

    func updateSystemValue(_ newVal: CGFloat) {
        switch type {
        case .volume:
            value = CGFloat(VolumeManager.shared.setAbsolute(Float32(newVal)))
        case .backlight:
            KeyboardBacklightManager.shared.setAbsolute(value: Float(newVal))
        case .brightness:
            BrightnessManager.shared.setAbsolute(value: Float32(newVal))
        default:
            break
        }
    }
}

#Preview {
    OpenNotchHUD(type: .constant(.volume), value: .constant(0.5), icon: .constant(""))
        .environmentObject(TisaViewModel())
        .padding()
        .background(Color.gray)
}
