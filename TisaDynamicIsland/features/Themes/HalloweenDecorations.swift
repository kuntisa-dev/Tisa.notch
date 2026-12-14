//
//  HalloweenDecorations.swift
//  TisaDynamicIsland
//
//  Halloween laid over whatever theme is chosen: a string of tiny pumpkin bulbs down the
//  sides and along the bottom of the open notch and under the closed one, a web draped under
//  the closed notch, autumn leaves drifting behind the open notch's tiles and fog along its
//  bottom edge. Automatic shows them from 24 October to 1 November.
//
//  Power: they move only while the notch is open. On the closed notch, which is on screen all
//  day, the bulbs change every 1.5 s and the web never moves. With Reduce Motion or Low Power
//  Mode on, everything stays still.
//

import Defaults
import SwiftUI

// HalloweenLevel, HalloweenLightColors and the timing rules live in HalloweenLogic.swift.
extension HalloweenLevel: Defaults.Serializable {}
extension HalloweenLightColors: Defaults.Serializable {}

extension Defaults.Keys {
    static let halloweenMode = Key<DecorationMode>("halloweenMode", default: .automatic)
    static let halloweenLightColors = Key<HalloweenLightColors>("halloweenLightColors", default: .pumpkin)
    static let halloweenLevel = Key<HalloweenLevel>("halloweenLevel", default: .full)
}

// MARK: - Lights

/// The string of tiny pumpkin bulbs on a dark purple wire, drawn just inside the notch's edge,
/// with a web draped under the closed notch (Spooky and Full). Lies over the notch without
/// taking clicks.
struct HalloweenLights: View {
    let isOpen: Bool
    let topCornerRadius: CGFloat
    let bottomCornerRadius: CGFloat
    /// The still web under the closed notch.
    var drape = false

    @Default(.halloweenLightColors) private var colors
    @ObservedObject private var scene = DecorationScene.shared

    var body: some View {
        Group {
            if !scene.motionAllowed {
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
        .padding(.bottom, isOpen ? 0 : -ChristmasLights.closedHang)
        .allowsHitTesting(false)
    }

    private func canvas(t: Double) -> some View {
        // The colour setting is read once per frame here, not once per bulb inside the drawing.
        let colors = self.colors
        return Canvas { context, size in
            let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height - (isOpen ? 0 : ChristmasLights.closedHang))
            let wire = NotchString.wirePath(in: rect, isOpen: isOpen, top: topCornerRadius, bottom: bottomCornerRadius)
            let bulbs = NotchString.points(along: wire, spacing: isOpen ? 22 : 13)
            let r: CGFloat = isOpen ? 2.6 : 1.6

            if !isOpen && drape {
                Self.drawDrape(under: rect, top: topCornerRadius, bottom: bottomCornerRadius, in: context)
            }
            context.stroke(wire, with: .color(Color(red: 62 / 255, green: 34 / 255, blue: 82 / 255).opacity(isOpen ? 0.9 : 0.75)),
                           lineWidth: isOpen ? 1.1 : 0.8)

            let tints = bulbs.indices.map { colors.rgba(index: $0, count: bulbs.count, t: t) }
            func color(_ tint: (r: Double, g: Double, b: Double, a: Double)) -> Color {
                Color(red: tint.r / 255, green: tint.g / 255, blue: tint.b / 255)
            }
            // Glow first, then each bulb as a tiny pumpkin: wider than tall, a rib, a green stem.
            for (index, point) in bulbs.enumerated() {
                let glow = r * 3.4
                context.fill(Path(ellipseIn: CGRect(x: point.x - glow, y: point.y - glow, width: glow * 2, height: glow * 2)),
                             with: .radialGradient(Gradient(colors: [color(tints[index]).opacity(0.7 * tints[index].a),
                                                                     color(tints[index]).opacity(0)]),
                                                   center: point, startRadius: 0, endRadius: glow))
            }
            for (index, point) in bulbs.enumerated() {
                context.fill(Path(ellipseIn: CGRect(x: point.x - r * 1.2, y: point.y - r * 0.95, width: r * 2.4, height: r * 1.9)),
                             with: .color(color(tints[index]).opacity(max(0.55, tints[index].a))))
                var rib = Path()
                rib.move(to: CGPoint(x: point.x, y: point.y - r * 0.9))
                rib.addLine(to: CGPoint(x: point.x, y: point.y + r * 0.9))
                context.stroke(rib, with: .color(Color(red: 120 / 255, green: 50 / 255, blue: 0).opacity(0.45)), lineWidth: 0.35)
                context.fill(Path(CGRect(x: point.x - 0.35, y: point.y - r * 0.95 - 1, width: 0.7, height: 1.1)),
                             with: .color(PixelArt.rgb(0x3F8F3A)))
            }
        }
    }

    /// Two rows of web scallops under the closed notch's flat bottom edge, with short strands.
    private static func drawDrape(under rect: CGRect, top: CGFloat, bottom: CGFloat, in context: GraphicsContext) {
        let left = rect.minX + top + bottom * 0.6, right = rect.maxX - top - bottom * 0.6
        let edge = rect.maxY - 0.5, count = 6, step = (right - left) / CGFloat(count)
        let silk = GraphicsContext.Shading.color(Color(red: 236 / 255, green: 232 / 255, blue: 1).opacity(0.6))
        for sag in [CGFloat(4.5), 7.5] {
            var path = Path()
            path.move(to: CGPoint(x: left, y: edge))
            for i in 0..<count {
                let a = left + CGFloat(i) * step
                path.addQuadCurve(to: CGPoint(x: a + step, y: edge), control: CGPoint(x: a + step / 2, y: edge + sag * 2))
            }
            context.stroke(path, with: silk, lineWidth: 0.5)
        }
        for i in 0...count {
            let x = left + CGFloat(i) * step
            var strand = Path()
            strand.move(to: CGPoint(x: x, y: edge))
            strand.addLine(to: CGPoint(x: x + CGFloat(i - count / 2) * 0.4, y: edge + (i % 2 == 1 ? 3 : 5)))
            context.stroke(strand, with: silk, lineWidth: 0.5)
        }
    }
}

// MARK: - Leaves and fog

/// Autumn leaves drifting down behind the open notch's tiles, swaying and turning.
struct HalloweenLeaves: View {
    @ObservedObject private var scene = DecorationScene.shared

    private static let colors: [Color] = [PixelArt.rgb(0xE8762C), PixelArt.rgb(0xC2471D), PixelArt.rgb(0xF2B33D), PixelArt.rgb(0x9B4A2C)]

    var body: some View {
        TimelineView(.decorationBeat(paused: !scene.motionAllowed, ambient: true)) { context in
            Canvas { canvas, size in
                let t = scene.motionAllowed ? context.date.timeIntervalSinceReferenceDate : 0
                let fall = Double(size.height) + 12
                for leaf in FallingLeaves.layout {
                    let y = (leaf.y * fall + t * leaf.speed).truncatingRemainder(dividingBy: fall) - 6
                    let x = leaf.x * Double(size.width) + sin(t * 0.9 + leaf.phase) * leaf.sway
                    var leafContext = canvas
                    leafContext.opacity = leaf.opacity
                    leafContext.translateBy(x: x, y: y)
                    leafContext.rotate(by: .radians(leaf.rotation + t * leaf.spin))
                    let s = leaf.size
                    leafContext.fill(Path(ellipseIn: CGRect(x: -s, y: -s * 0.48, width: s * 2, height: s * 0.96)),
                                     with: .color(Self.colors[leaf.color]))
                    var vein = Path()
                    vein.move(to: CGPoint(x: -s, y: 0))
                    vein.addLine(to: CGPoint(x: s, y: 0))
                    leafContext.stroke(vein, with: .color(.black.opacity(0.25)), lineWidth: 0.4)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Soft lilac wisps of fog drifting slowly along the open notch's bottom edge (Full).
struct HalloweenFog: View {
    @ObservedObject private var scene = DecorationScene.shared

    var body: some View {
        TimelineView(.decorationBeat(paused: !scene.motionAllowed, ambient: true)) { context in
            Canvas { canvas, size in
                let t = scene.motionAllowed ? context.date.timeIntervalSinceReferenceDate : 0
                let lilac = Color(red: 196 / 255, green: 178 / 255, blue: 236 / 255)
                for wisp in FogWisps.layout {
                    let span = Double(size.width) + wisp.width
                    let x = -wisp.width / 2 + (wisp.x * span + t * wisp.speed).truncatingRemainder(dividingBy: span)
                    let y = Double(size.height) - 2 + sin(t * 0.5 + wisp.phase) * 1.5
                    let radius = wisp.width / 2
                    var wispContext = canvas
                    wispContext.translateBy(x: x, y: y)
                    wispContext.scaleBy(x: 1, y: wisp.height / radius)
                    wispContext.fill(Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)),
                                     with: .radialGradient(Gradient(colors: [lilac.opacity(0.32), lilac.opacity(0)]),
                                                           center: .zero, startRadius: 0, endRadius: radius))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
