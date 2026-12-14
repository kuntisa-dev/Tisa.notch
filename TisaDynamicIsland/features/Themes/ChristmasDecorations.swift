//
//  ChristmasDecorations.swift
//  TisaDynamicIsland
//
//  Christmas lights and snow laid over whatever theme is chosen. A string of bulbs runs
//  down the sides and along the bottom of the open notch, and along the bottom of the
//  closed one; snow drifts behind the open notch's tiles. Automatic shows them from
//  1 December to 6 January.
//
//  Power: they move only while the notch is open. On the closed notch, which is on screen
//  all day, the bulbs change colour every couple of seconds. With Reduce Motion or Low
//  Power Mode on, everything stays still.
//

import Defaults
import SwiftUI

// ChristmasLevel and the timing rules live in ChristmasLogic.swift; DecorationMode in
// SeasonalLogic.swift.
extension ChristmasLevel: Defaults.Serializable {}

enum ChristmasLightColors: String, CaseIterable, Identifiable, Codable, Defaults.Serializable {
    case rgb, classic, warmWhite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rgb: return "RGB"
        case .classic: return "Classic"
        case .warmWhite: return "Warm white"
        }
    }

    /// Colour of bulb `index` of `count` at time `t` (seconds).
    func color(index: Int, count: Int, t: Double) -> Color {
        let phase = Double(index) * 2.399 // spreads the twinkle out between neighbours
        let twinkle = 0.62 + 0.38 * (0.5 + 0.5 * sin(t * 2.4 + phase))
        switch self {
        case .rgb:
            let hue = (Double(index) / Double(max(count, 1)) * 2 + t * 0.18).truncatingRemainder(dividingBy: 1)
            return Color(hue: hue, saturation: 0.85, brightness: 1)
        case .classic:
            let palette = [Color(red: 1, green: 0.16, blue: 0.2), Color(red: 0.16, green: 0.9, blue: 0.38), Color(red: 1, green: 0.8, blue: 0.25)]
            return palette[index % palette.count].opacity(twinkle)
        case .warmWhite:
            return Color(red: 1, green: 0.86, blue: 0.62).opacity(twinkle)
        }
    }
}

extension Defaults.Keys {
    static let christmasMode = Key<DecorationMode>("christmasMode", default: .automatic)
    static let christmasLightColors = Key<ChristmasLightColors>("christmasLightColors", default: .rgb)
    static let christmasLevel = Key<ChristmasLevel>("christmasLevel", default: .full)
}

// MARK: - Lights

/// The string of bulbs, drawn just inside the notch's edge. Lies over the notch without
/// taking clicks; the bulbs sit in the margin around the tiles.
struct ChristmasLights: View {
    let isOpen: Bool
    let topCornerRadius: CGFloat
    let bottomCornerRadius: CGFloat
    /// Still icicles under the closed notch (Festive and Full).
    var icicles = false

    @Default(.christmasLightColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        Group {
            if reduceMotion || lowPower {
                canvas(t: 0)
            } else if isOpen {
                TimelineView(.decorationBeat(ambient: true)) { context in
                    canvas(t: context.date.timeIntervalSinceReferenceDate)
                }
            } else {
                // The closed notch is on screen all day: a new colour every 1.5 s, no animation loop.
                TimelineView(.periodic(from: .now, by: 1.5)) { context in
                    canvas(t: context.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        // Room below the closed notch for the hanging string.
        .padding(.bottom, isOpen ? 0 : -Self.closedHang)
        .allowsHitTesting(false)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: DispatchQueue.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    /// How far the closed notch's string hangs below its edge. On a Mac with a camera notch the
    /// closed notch covers the cutout, which has no pixels, so the bulbs hang just under it.
    static let closedHang: CGFloat = 10

    private func canvas(t: Double) -> some View {
        // The colour setting is read once per frame here, not once per bulb inside the drawing.
        let colors = self.colors
        return Canvas { context, size in
            let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height - (isOpen ? 0 : Self.closedHang))
            let wire = NotchString.wirePath(in: rect, isOpen: isOpen, top: topCornerRadius, bottom: bottomCornerRadius)
            let bulbs = NotchString.points(along: wire, spacing: isOpen ? 22 : 13)
            let radius: CGFloat = isOpen ? 2.6 : 1.6

            if !isOpen && icicles {
                Self.drawIcicles(under: rect, top: topCornerRadius, bottom: bottomCornerRadius, in: context)
            }

            context.stroke(wire, with: .color(Color(red: 0.1, green: 0.32, blue: 0.16).opacity(isOpen ? 0.85 : 0.7)),
                           lineWidth: isOpen ? 1.1 : 0.8)

            let tint = bulbs.indices.map { colors.color(index: $0, count: bulbs.count, t: t) }

            // Glow first, blurred, then the bulbs and a little highlight on each.
            context.drawLayer { glow in
                glow.addFilter(.blur(radius: isOpen ? 4 : 2.5))
                for (index, point) in bulbs.enumerated() {
                    let r = radius * 2.4
                    glow.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
                              with: .color(tint[index].opacity(0.75)))
                }
            }
            for (index, point) in bulbs.enumerated() {
                let bulb = CGRect(x: point.x - radius, y: point.y - radius * (isOpen ? 1.25 : 1), width: radius * 2,
                                  height: radius * (isOpen ? 2.5 : 2))
                context.fill(Path(ellipseIn: bulb), with: .color(tint[index]))
                let shine = radius * 0.55
                context.fill(Path(ellipseIn: CGRect(x: point.x - shine * 0.9, y: bulb.minY + shine * 0.5, width: shine, height: shine)),
                             with: .color(.white.opacity(0.7)))
            }
        }
    }

    /// Icicles hanging from the closed notch's flat bottom edge, behind the bulbs.
    private static func drawIcicles(under rect: CGRect, top: CGFloat, bottom: CGFloat, in context: GraphicsContext) {
        let left = rect.minX + top + bottom * 0.7, right = rect.maxX - top - bottom * 0.7
        let edge = rect.maxY - 0.6
        for icicle in Icicles.layout {
            let x = left + CGFloat(icicle.u) * (right - left)
            let length = CGFloat(icicle.length), width = CGFloat(icicle.width)
            var path = Path()
            path.move(to: CGPoint(x: x - width / 2, y: edge))
            path.addQuadCurve(to: CGPoint(x: x, y: edge + length), control: CGPoint(x: x - width * 0.15, y: edge + length * 0.6))
            path.addQuadCurve(to: CGPoint(x: x + width / 2, y: edge), control: CGPoint(x: x + width * 0.15, y: edge + length * 0.6))
            path.closeSubpath()
            context.fill(path, with: .linearGradient(
                Gradient(colors: [Color(red: 0.94, green: 0.98, blue: 1).opacity(0.95), Color(red: 0.63, green: 0.82, blue: 1).opacity(0.35)]),
                startPoint: CGPoint(x: x, y: edge), endPoint: CGPoint(x: x, y: edge + length)))
        }
    }
}

// MARK: - Snow

/// A low drift of snow along the open notch's bottom edge, piled up near the corners (Full).
/// It settles in once as the notch opens and then stays still, so it costs nothing after that.
struct ChristmasDrift: View {
    let topCornerRadius: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false

    var body: some View {
        Canvas { context, size in
            let left = topCornerRadius, right = size.width - topCornerRadius
            let points = (0...90).map { step -> CGPoint in
                let u = Double(step) / 90
                return CGPoint(x: left + CGFloat(u) * (right - left), y: size.height - CGFloat(SnowDrift.height(at: u)))
            }
            var path = Path()
            path.move(to: CGPoint(x: left, y: size.height + 2))
            path.addSmoothCurve(through: points, startingNewSubpath: false)
            path.addLine(to: CGPoint(x: right, y: size.height + 2))
            path.closeSubpath()
            context.fill(path, with: .linearGradient(
                Gradient(colors: [.white, Color(red: 0.81, green: 0.88, blue: 0.94)]),
                startPoint: CGPoint(x: 0, y: size.height - 12), endPoint: CGPoint(x: 0, y: size.height)))
        }
        .scaleEffect(x: 1, y: settled ? 1 : 0, anchor: .bottom)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 1.1).delay(0.15)) { settled = true }
        }
    }
}

/// Soft flakes drifting down behind the open notch's tiles.
struct ChristmasSnow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private struct Flake {
        let x: Double, y: Double, size: Double, speed: Double, sway: Double, phase: Double, opacity: Double
    }

    /// The same flakes every time, so they don't jump when the notch reopens.
    private static let flakes: [Flake] = {
        var seed: UInt64 = 0x5EED_C0DE
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / Double(1 << 53)
        }
        return (0..<46).map { _ in
            Flake(x: next(), y: next(), size: 1.2 + next() * 2.4, speed: 9 + next() * 16,
                  sway: 3 + next() * 7, phase: next() * .pi * 2, opacity: 0.35 + next() * 0.5)
        }
    }()

    var body: some View {
        Group {
            if reduceMotion || lowPower {
                canvas(t: 0)
            } else {
                TimelineView(.decorationBeat(ambient: true)) { context in
                    canvas(t: context.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .allowsHitTesting(false)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: DispatchQueue.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private func canvas(t: Double) -> some View {
        Canvas { context, size in
            let fall = Double(size.height) + 12
            for flake in Self.flakes {
                // Bigger flakes are nearer, so they fall faster.
                let y = (flake.y * fall + t * flake.speed * (0.6 + flake.size / 4)).truncatingRemainder(dividingBy: fall) - 6
                let x = flake.x * Double(size.width) + sin(t * 0.8 + flake.phase) * flake.sway
                let r = flake.size / 2
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .color(.white.opacity(flake.opacity)))
            }
        }
    }
}

