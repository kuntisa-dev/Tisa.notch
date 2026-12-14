    //
    //  SystemEventIndicatorModifier.swift
    //  TisaDynamicIsland
    //
    //

import SwiftUI
import Defaults

/// The HUD below the closed notch: the icon, the level and, if chosen (or with Glow), the number.
struct SystemEventIndicatorModifier: View {
    @Binding var eventType: SneakContentType
    @Binding var value: CGFloat
    @Binding var icon: String
    var sendEventBack: (CGFloat) -> Void
    @Default(.hudStyle) private var style
    @Default(.showClosedNotchHUDPercentage) private var showsPercentage

    var body: some View {
        if style == .hero {
            HUDHeroCard(type: eventType, value: $value, icon: icon, onChange: sendEventBack)
                .transition(.move(edge: .top).combined(with: .opacity))
        } else {
            compact.frame(width: eventType == .mic ? 184 : 268)
        }
    }

    private var compact: some View {
        HStack(spacing: 14) {
            HUDIcon(type: eventType, value: value, icon: icon)
                .frame(width: 20, height: 15)
            if eventType != .mic {
                let limited = eventType == .volume && TisaViewCoordinator.shared.sneakPeek.limited
                if limited { HUDLimitNote() }
                DraggableProgressBar(value: $value, type: eventType, onChange: sendEventBack)
                    .background { if eventType == .volume { HUDWaveform() } }
                if !limited && (showsPercentage || style.showsNumber) {
                    HUDNumber(type: eventType, value: value, color: .white)
                        .frame(width: 42, alignment: .trailing)
                }
            } else {
                if value > 0 { HUDMicMeter() }
                Text("Mic \(value > 0 ? "unmuted" : "muted")")
                    .foregroundStyle(NotchInk.secondary)
                    .lineLimit(1)
                    .allowsTightening(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .imageScale(.large)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .modifier(HUDSurface())
    }
}

/// The level in the chosen style; drag along it to set the level.
struct DraggableProgressBar: View {
    @Binding var value: CGFloat
    var type: SneakContentType = .volume
    var dragThreshold: CGFloat = 0
    var onChange: ((CGFloat) -> Void)? = nil

    @ObservedObject private var volume = VolumeManager.shared
    @State private var isDragging = false
    @State private var width: CGFloat = 1

    var body: some View {
        HUDLevelView(value: value, type: type, isDragging: isDragging)
            .overlay {
                if type == .volume && volume.limit < 1 {
                    GeometryReader { geo in
                        Capsule().fill(.white).frame(width: 2, height: geo.size.height + 4)
                            .shadow(color: .black, radius: 1)
                            .offset(x: max(0, (geo.size.width - 2) * CGFloat(volume.limit)), y: -2)
                    }.allowsHitTesting(false)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = max(1, $0) }
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(type == .volume ? "Volume" : type == .brightness ? "Display brightness" : "Keyboard light")
            .accessibilityValue("\(HUDLevel.percent(value)) percent")
            .help("Drag to change the level")
            .accessibilityAdjustableAction { direction in
                let step = CGFloat(HUDTiming.step(Defaults[.hudSteps]))
                let delta: CGFloat
                switch direction {
                case .increment: delta = step
                case .decrement: delta = -step
                @unknown default: return
                }
                value = max(0, min(value + delta, type == .volume ? CGFloat(volume.limit) : 1))
                onChange?(value)
            }
            .gesture(
                DragGesture(minimumDistance: dragThreshold)
                    .onChanged { gesture in
                        withAnimation(.smooth(duration: 0.3)) {
                            isDragging = true
                            value = max(0, min(gesture.location.x / width, type == .volume ? CGFloat(volume.limit) : 1))
                            onChange?(value)
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.smooth(duration: 0.3)) { isDragging = false }
                    }
            )
    }
}
