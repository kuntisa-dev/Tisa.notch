//
//  InlineHUDs.swift
//  TisaDynamicIsland
//
//

import SwiftUI
import Defaults

/// The HUD beside the camera: icon and name on the left, the level on the right. For volume,
/// the name is where the sound is going when it isn't the built-in speakers.
struct InlineHUD: View {
    @EnvironmentObject var vm: TisaViewModel
    @Binding var type: SneakContentType
    @Binding var value: CGFloat
    @Binding var icon: String
    @Binding var hoverAnimation: Bool
    @Binding var gestureProgress: CGFloat
    @Default(.hudStyle) private var style
    @Default(.showClosedNotchHUDPercentage) private var showsPercentage
    @Default(.hudShowsOutput) private var showsOutput
    @ObservedObject private var outputs = AudioOutputs.shared

    var body: some View {
        HStack {
            HStack(spacing: 5) {
                HUDIcon(type: type, value: value, icon: icon)
                    .frame(width: 20, height: 15, alignment: .leading)
                if type == .volume && TisaViewCoordinator.shared.sneakPeek.limited {
                    HUDLimitNote()
                } else {
                    Text(name)
                    .font(.notch(.caption).weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .allowsTightening(true)
                    .contentTransition(.numericText())
                }
            }
            .padding(.horizontal, 5).padding(.vertical, 3).modifier(HUDSurface())
            .frame(width: 100 - (hoverAnimation ? 0 : 12) + gestureProgress / 2, height: vm.notchSize.height - (hoverAnimation ? 0 : 12), alignment: .leading)

            Rectangle()
                .fill(.black)
                .frame(width: vm.closedNotchSize.width - 20)

            HStack {
                if type == .mic {
                    if value > 0 { HUDMicMeter() }
                    Text(value.isZero ? "muted" : "unmuted")
                        .foregroundStyle(NotchInk.secondary)
                        .lineLimit(1)
                        .allowsTightening(true)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .contentTransition(.interpolate)
                } else {
                    HStack {
                        DraggableProgressBar(value: $value, type: type, onChange: { v in
                            if type == .volume {
                                value = CGFloat(VolumeManager.shared.setAbsolute(Float32(v)))
                            } else if type == .backlight {
                                KeyboardBacklightManager.shared.setAbsolute(value: Float(v))
                            } else if type == .brightness {
                                BrightnessManager.shared.setAbsolute(value: Float32(v))
                            }
                        })
                        if type == .volume && value.isZero {
                            Text("muted")
                                .font(.notch(.caption))
                                .fontWeight(.medium)
                                .foregroundStyle(NotchInk.secondary)
                                .lineLimit(1)
                                .allowsTightening(true)
                        } else if showsPercentage || style.showsNumber {
                            HUDNumber(type: type, value: value)
                        }
                    }
                }
            }
            .padding(.trailing, 4)
            .padding(.horizontal, 5).padding(.vertical, 3).modifier(HUDSurface())
            .frame(width: 100 - (hoverAnimation ? 0 : 12) + gestureProgress / 2, height: vm.closedNotchSize.height - (hoverAnimation ? 0 : 12), alignment: .center)
        }
        .frame(height: vm.closedNotchSize.height + (hoverAnimation ? 8 : 0), alignment: .center)
    }

    private var name: String {
        switch type {
        case .volume:
            if showsOutput, let kind = outputs.current?.kind, kind.replacesSpeakerIcon { return kind.title }
            return "Volume"
        case .brightness: return "Brightness"
        case .backlight: return "Backlight"
        case .mic: return "Mic"
        default: return ""
        }
    }
}

#Preview {
    InlineHUD(type: .constant(.brightness), value: .constant(0.4), icon: .constant(""), hoverAnimation: .constant(false), gestureProgress: .constant(0))
        .padding(.horizontal, 8)
        .background(Color.black)
        .padding()
        .environmentObject(TisaViewModel())
}
