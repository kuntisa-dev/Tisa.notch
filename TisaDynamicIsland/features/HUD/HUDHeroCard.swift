import Defaults
import SwiftUI

/// Both the closed notch and the Settings mock use this card. The caller
/// handles level changes, so a preview drag never reaches the hardware.
struct HUDHeroCard: View {
    let type: SneakContentType
    @Binding var value: CGFloat
    var icon = ""
    var preview = false
    let onChange: (CGFloat) -> Void

    @Default(.hudShowsOutput) private var showOutput
    @ObservedObject private var outputs = AudioOutputs.shared

    private var title: String {
        switch type {
        case .volume: return showOutput ? outputs.current?.name ?? "Volume" : "Volume"
        case .brightness: return "Display brightness"
        case .backlight: return "Keyboard light"
        case .mic: return "Microphone"
        default: return ""
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            HUDIcon(type: type, value: value, icon: icon)
                .font(.notch(.title, size: 29).weight(.semibold))
                .frame(width: 40, height: 38)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    if type == .volume && !preview && TisaViewCoordinator.shared.sneakPeek.limited {
                        HUDLimitNote()
                    } else {
                        Text(title)
                            .font(.notch(.headline, size: 14).weight(.semibold))
                            .foregroundStyle(NotchInk.primary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer(minLength: 0)
                    if type != .mic {
                        HUDNumber(type: type, value: value, size: 19, color: NotchInk.primary)
                    }
                }
                if type == .mic {
                    HStack(spacing: 8) {
                        if value > 0 && !preview { HUDMicMeter() }
                        Text(value > 0 ? "Unmuted" : "Muted")
                            .font(.notch(.caption).weight(.medium))
                            .foregroundStyle(NotchInk.secondary)
                    }
                } else {
                    DraggableProgressBar(value: $value, type: type, onChange: onChange)
                        .background { if type == .volume && !preview { HUDWaveform() } }
                        .frame(height: 16)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 15).padding(.vertical, 11)
        .frame(width: 288)
        .modifier(HUDSurface())
        .accessibilityElement(children: .contain)
    }
}
