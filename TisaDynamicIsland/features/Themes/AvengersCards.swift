import Defaults
import SwiftUI

/// A tower on the safe side of the camera. The tiles keep the theme's own edges. Only the
/// tower takes clicks.
struct AvengersCards: View {
    let tiles: [CGRect]
    let gridSize: CGSize
    let cameraWidth: CGFloat
    let trailingReserve: CGFloat

    @Default(.avengersLevel) private var level
    @Default(.avengersColors) private var colors
    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var scale
    @State private var signal: Date?

    private let headroom: CGFloat = 46

    var body: some View {
        if level.showsCards {
            let pixel = PixelArt.snapped(1.25, displayScale: scale)
            let width = CGFloat(AvengersArt.tower.width) * pixel
            let height = CGFloat(AvengersArt.tower.height) * pixel
            let badgeWidth = CGFloat(AvengersArt.badge.width)
            let placement = DecorationPlacement.scene(tiles: tiles, gridWidth: gridSize.width,
                cameraWidth: cameraWidth, trailingReserve: trailingReserve, anchorWidth: width,
                companionWidth: badgeWidth)
                // Never move the tower onto the tab buttons when the right side is full.
                .flatMap { $0.anchorX >= gridSize.width / 2 ? $0 : nil }
            let lights = colors.lights
            let palette = AvengersArt.palette(colors)
            let interactive = level == .full && scene.motionAllowed
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    ctx.translateBy(x: 0, y: headroom)
                    guard let placement else { return }
                    ctx.draw(AvengersArt.tower, at: CGPoint(x: placement.anchorX, y: -height),
                             pixel: pixel, displayScale: scale, palette: palette)
                    if let x = placement.companionX {
                        let point = CGPoint(x: x + badgeWidth / 2, y: -10)
                        AvengersArt.glow(in: ctx, at: point, radius: 16, color: lights[1].opacity(0.6))
                        ctx.draw(AvengersArt.badge, at: CGPoint(x: x, y: -18), pixel: 1,
                                 displayScale: scale, palette: palette)
                    }
                }
                .allowsHitTesting(false)
                if let placement, interactive {
                    let tower = CGRect(x: placement.anchorX, y: headroom - height, width: width, height: height)
                    Button { signal = Date() } label: {
                        Color.clear.frame(width: width, height: height).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Send Assemble signal")
                    .help("Assemble!")
                    .offset(x: tower.minX, y: tower.minY)
                    if let signal {
                        TimelineView(.decorationBeat()) { frame in
                            Canvas { ctx, _ in
                                let age = frame.date.timeIntervalSince(signal)
                                guard age >= 0, age < 2 else { return }
                                let point = CGPoint(x: tower.minX + 12.5 * pixel, y: tower.minY + 1.5 * pixel)
                                ctx.clip(to: Path(CGRect(x: placement.span.lowerBound, y: 0,
                                    width: placement.span.upperBound - placement.span.lowerBound, height: headroom)))
                                for i in 0..<3 {
                                    let u = age - Double(i) * 0.32
                                    guard u >= 0, u < 1 else { continue }
                                    let r = 2 + u * 23
                                    let ring = CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r)
                                    ctx.stroke(Path(ellipseIn: ring), with: .color(lights[i].opacity(1 - u)), lineWidth: 1.5)
                                }
                                if max(tower.minX - placement.span.lowerBound, placement.span.upperBound - tower.maxX) >= 70 {
                                    ctx.drawSpeechBubble("Assemble!", beside: tower, onLeft: false,
                                        opacity: min(1, age * 5, (2 - age) * 3), within: placement.span)
                                }
                            }
                        }
                        .frame(height: headroom)
                        .allowsHitTesting(false)
                    }
                }
            }
            .frame(width: gridSize.width, height: gridSize.height + headroom, alignment: .topLeading)
            .offset(y: -headroom)
            .onChange(of: interactive) { _, enabled in if !enabled { signal = nil } }
            .task(id: signal) {
                guard let start = signal else { return }
                try? await Task.sleep(for: .seconds(2))
                if signal == start { signal = nil }
            }
        }
    }
}
