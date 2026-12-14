//
//  HUDLook.swift
//  TisaDynamicIsland
//
//  The pieces every HUD shares, below the notch, beside the camera and in the open notch: the
//  icon, the level in the chosen style (Bar, Segments, Glow or Hero), the number, and the sound
//  output menu. Settings › HUDs shows them in its preview.
//

import AppKit
import Defaults
import SwiftUI

extension HUDStyle: Defaults.Serializable {}
extension HUDColors: Defaults.Serializable {}

extension HUDColors {
    func color(for type: SneakContentType) -> Color {
        switch self {
        case .white:
            return .white
        case .accent:
            return .effectiveAccent
        case .byType:
            switch type {
            case .brightness: return PixelArt.rgb(0xFFC83D)
            case .backlight: return PixelArt.rgb(0x8FD8FF)
            case .mic: return PixelArt.rgb(0x5BE37D)
            default: return .effectiveAccent
            }
        }
    }
}

/// The HUD's symbol: the level's speaker, sun or key light, or, for volume, where the sound is
/// going (AirPods, headphones, a display). `icon` is a symbol a caller chose instead.
struct HUDIcon: View {
    let type: SneakContentType
    let value: CGFloat
    var icon: String = ""
    @Default(.hudColors) private var colors
    @Default(.hudShowsOutput) private var showsOutput
    @ObservedObject private var outputs = AudioOutputs.shared

    var body: some View {
        Group {
            if type == .brightness {
                HUDSun(value: value)
            } else {
                Image(systemName: symbol)
            }
        }
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(colors == .byType ? colors.color(for: type) : .white)
            .contentTransition(.symbolEffect(.replace))
            .opacity(type == .volume && value.isZero ? 0.7 : 1)
            .modifier(HUDResponse(type: type, value: value))
    }

    private var symbol: String {
        switch type {
        case .volume:
            if !icon.isEmpty { return icon }
            if value > 0, showsOutput, let kind = outputs.current?.kind, kind.replacesSpeakerIcon { return kind.symbol }
            return HUDLevel.volumeSymbol(value)
        case .brightness: return HUDLevel.brightnessSymbol(value)
        case .backlight: return HUDLevel.backlightSymbol(value)
        case .mic: return value > 0 ? "mic.fill" : "mic.slash.fill"
        default: return "circle.fill"
        }
    }
}

/// The level as a percentage. Glow shows it larger, in the HUD's colour.
struct HUDNumber: View {
    let type: SneakContentType
    let value: CGFloat
    var size: CGFloat = 12
    var color: Color = NotchInk.secondary
    var style: HUDStyle?
    @Default(.hudStyle) private var savedStyle
    @Default(.hudColors) private var colors

    var body: some View {
        let glow = (style ?? savedStyle) == .glow
        let tint = type == .brightness ? HUDSunLevel(value).color : colors.color(for: type)
        Text("\(HUDLevel.percent(value))%")
            .font(.notchNumber(glow ? size + 3 : size, weight: glow ? .heavy : .medium))
            .foregroundStyle(glow ? tint : color)
            .shadow(color: glow ? tint.opacity(0.6) : .clear, radius: 4)
            .lineLimit(1)
            .fixedSize()
            .contentTransition(.numericText(value: Double(value)))
    }
}

/// Where the sound is going; click it for the list of outputs, as in Control Centre.
struct AudioOutputMenu: View {
    var showsName = true
    @ObservedObject private var outputs = AudioOutputs.shared

    var body: some View {
        let current = outputs.current
        Menu {
            ForEach(outputs.all) { output in
                Toggle(isOn: Binding(get: { output.id == current?.id }, set: { if $0 { outputs.select(output) } })) {
                    Label(output.name, systemImage: output.kind.symbol)
                }
            }
            Divider()
            Button("Sound Settings…") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.sound") {
                    NSWorkspace.shared.open(url)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: current?.kind.symbol ?? "speaker.wave.2.fill")
                    .symbolRenderingMode(.hierarchical)
                if showsName {
                    Text(current?.kind.title ?? "Output")
                        .lineLimit(1)
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .opacity(0.6)
            }
            .font(.notch(.caption).weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(.white.opacity(0.12), in: Capsule())
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Sound output: \(current?.name ?? "unknown"). Click to switch.")
        .accessibilityLabel("Sound output, \(current?.name ?? "unknown")")
    }
}

/// The level in the chosen style. Drag it to set the level; Settings shows each style with a
/// fixed `style`.
struct HUDLevelView: View {
    let value: CGFloat
    let type: SneakContentType
    var style: HUDStyle?
    var isDragging = false
    @Default(.hudStyle) private var savedStyle
    @Default(.hudColors) private var colors
    @Default(.enableGradient) private var gradient
    @Default(.systemEventIndicatorShadow) private var glows
    @Default(.inlineHUD) private var inline

    var body: some View {
        let style = self.style ?? savedStyle
        let tint = type == .brightness ? HUDSunLevel(value).color : colors.color(for: type)
        let value = max(0, min(1, value))
        GeometryReader { geo in
            switch style {
            case .bar:
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.18))
                    Capsule()
                        .fill(gradient ? AnyShapeStyle(LinearGradient(colors: [tint, tint.ensureMinimumBrightness(factor: 0.2)],
                                                                      startPoint: .trailing, endPoint: .leading))
                                       : AnyShapeStyle(tint))
                        .frame(width: geo.size.width * value)
                        .shadow(color: glows ? tint.ensureMinimumBrightness(factor: 0.7) : .clear, radius: 8, x: 3)
                        .opacity(value.isZero ? 0 : 1)
                }
            case .segments:
                let lit = HUDLevel.blocks(for: Double(value))
                HStack(spacing: geo.size.width > 120 ? 2 : 1.5) {
                    ForEach(0..<HUDLevel.blocks, id: \.self) { i in
                        let fill = i < lit.full ? 1 : i == lit.full ? lit.partial : 0
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(.white.opacity(0.16))
                            .overlay(alignment: .leading) {
                                GeometryReader { block in
                                    RoundedRectangle(cornerRadius: 1.5)
                                        .fill(tint)
                                        .frame(width: block.size.width * fill)
                                }
                            }
                            .shadow(color: glows && fill > 0 ? tint.opacity(0.8) : .clear, radius: 3)
                    }
                }
            case .hero:
                Capsule().fill(.white.opacity(0.17))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(.linearGradient(colors: [tint, tint.mix(with: .white, by: 0.25)],
                                                  startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * value)
                    }
                    .clipShape(Capsule())
            case .glow:
                let h = geo.size.height
                ZStack(alignment: .leading) {
                    Capsule().fill(tint.opacity(0.2))
                    Capsule()
                        .fill(LinearGradient(colors: [tint.opacity(0.55), tint], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(h, geo.size.width * value))
                        .shadow(color: tint.opacity(0.9), radius: 5)
                        .shadow(color: tint.opacity(0.5), radius: 12)
                        .opacity(value.isZero ? 0 : 1)
                    Circle()
                        .fill(.white)
                        .frame(width: h - 2, height: h - 2)
                        .shadow(color: .white.opacity(0.9), radius: 4)
                        .offset(x: max(1, geo.size.width * value - h + 1))
                        .opacity(value.isZero ? 0 : 1)
                }
            }
        }
        .frame(height: height(style))
        .modifier(HUDResponse(type: type, value: value, bar: true))
    }

    private func height(_ style: HUDStyle) -> CGFloat {
        let base: CGFloat = inline ? 5 : 6
        switch style {
        case .bar: return base + (isDragging ? 3 : 0)
        case .segments: return base + (isDragging ? 5 : 3)
        case .hero: return isDragging ? 14 : 11
        case .glow: return base + (isDragging ? 6 : 4)
        }
    }
}
