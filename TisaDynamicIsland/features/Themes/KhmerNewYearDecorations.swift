//
//  KhmerNewYearDecorations.swift
//  TisaDynamicIsland
//
//  Khmer New Year laid over whatever theme is chosen, in 16-bit pixel art: festival lights down
//  the sides and along the bottom of the open notch and under the closed one, flags hanging
//  under the closed notch, rumdul flowers drifting behind the open notch's cards and the
//  village along its bottom edge. Automatic shows them from 12 to 17 April.
//
//  Power: they move only while the notch is open. On the closed notch, which is on screen all
//  day, the bulbs change every 1.5 s and the flags never move. With Reduce Motion or Low Power
//  Mode on, everything stays still.
//

import Defaults
import SwiftUI

// KhmerNewYearLevel, KhmerNewYearLightColors and the timing rules live in KhmerNewYearLogic.swift.
extension KhmerNewYearLevel: Defaults.Serializable {}
extension KhmerNewYearLightColors: Defaults.Serializable {}

extension Defaults.Keys {
    static let khmerNewYearMode = Key<DecorationMode>("khmerNewYearMode", default: .automatic)
    static let khmerNewYearLightColors = Key<KhmerNewYearLightColors>("khmerNewYearLightColors", default: .festival)
    static let khmerNewYearLevel = Key<KhmerNewYearLevel>("khmerNewYearLevel", default: .full)
}

extension GraphicsContext {
    /// A string of little triangle flags (see `Bunting`), each `flagHeight` tall times `grow`,
    /// fluttering a touch with `t`.
    func drawBunting(left: CGFloat, right: CGFloat, y: CGFloat, sag: CGFloat, span: CGFloat, flagWidth: CGFloat,
                     flagHeight: CGFloat, grow: CGFloat = 1, t: Double = 0, colorOffset: Int = 0) {
        let layout = Bunting.layout(left: left, right: right, y: y, sag: sag, span: span, flagWidth: flagWidth, colorOffset: colorOffset)
        var string = Path()
        for scallop in layout.scallops {
            string.move(to: scallop.start)
            string.addQuadCurve(to: scallop.end, control: scallop.control)
        }
        stroke(string, with: .color(Color(red: 1, green: 240 / 255, blue: 205 / 255).opacity(0.65)), lineWidth: 0.5)
        for (index, flag) in layout.flags.enumerated() {
            let flutter = CGFloat(sin(t * 3 + Double(index + colorOffset) * 1.7)) * 0.5
            var triangle = Path()
            triangle.move(to: CGPoint(x: flag.point.x - flagWidth / 2, y: flag.point.y))
            triangle.addLine(to: CGPoint(x: flag.point.x + flagWidth / 2, y: flag.point.y))
            triangle.addLine(to: CGPoint(x: flag.point.x + flutter, y: flag.point.y + flagHeight * grow))
            triangle.closeSubpath()
            fill(triangle, with: .color(KhmerNewYearSprites.festival[flag.color]))
        }
    }
}

// MARK: - Lights

/// The string of festival bulbs on a warm brown wire, drawn just inside the notch's edge, with
/// little flags hanging under the closed notch (Festive and Full). Lies over the notch without
/// taking clicks.
struct KhmerNewYearLights: View {
    let isOpen: Bool
    let topCornerRadius: CGFloat
    let bottomCornerRadius: CGFloat
    /// The still flags under the closed notch.
    var hangingFlags = false

    @Default(.khmerNewYearLightColors) private var colors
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

            if !isOpen && hangingFlags {
                let inset = topCornerRadius + bottomCornerRadius * 0.6
                context.drawBunting(left: rect.minX + inset, right: rect.maxX - inset, y: rect.maxY - 0.5, sag: 2.2, span: 32,
                                    flagWidth: 3.6, flagHeight: 4.2)
            }
            context.stroke(wire, with: .color(Color(red: 110 / 255, green: 74 / 255, blue: 26 / 255).opacity(isOpen ? 0.9 : 0.75)),
                           lineWidth: isOpen ? 1.1 : 0.8)

            let tints = bulbs.indices.map { colors.rgba(index: $0, count: bulbs.count, t: t) }
            func color(_ tint: (r: Double, g: Double, b: Double, a: Double)) -> Color {
                Color(red: tint.r / 255, green: tint.g / 255, blue: tint.b / 255)
            }
            for (index, point) in bulbs.enumerated() {
                let glow = r * 3.4
                context.fill(Path(ellipseIn: CGRect(x: point.x - glow, y: point.y - glow, width: glow * 2, height: glow * 2)),
                             with: .radialGradient(Gradient(colors: [color(tints[index]).opacity(0.7 * tints[index].a),
                                                                     color(tints[index]).opacity(0)]),
                                                   center: point, startRadius: 0, endRadius: glow))
            }
            for (index, point) in bulbs.enumerated() {
                let tall = isOpen ? 1.2 : 1
                context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r * tall, width: r * 2, height: r * 2 * tall)),
                             with: .color(color(tints[index]).opacity(max(0.55, tints[index].a))))
                context.fill(Path(ellipseIn: CGRect(x: point.x - r * 0.65, y: point.y - r * 0.7, width: r * 0.6, height: r * 0.6)),
                             with: .color(.white.opacity(0.7)))
            }
        }
    }
}

// MARK: - Petals and village

/// Small rumdul flowers drifting down behind the open notch's cards, turning slowly.
struct KhmerPetals: View {
    @ObservedObject private var scene = DecorationScene.shared

    private static let colors: [Color] = [PixelArt.rgb(0xFFF4C9), PixelArt.rgb(0xF2C14E), .white, PixelArt.rgb(0xF7B6C8)]

    var body: some View {
        TimelineView(.decorationBeat(paused: !scene.motionAllowed, ambient: true)) { context in
            Canvas { canvas, size in
                let t = scene.motionAllowed ? context.date.timeIntervalSinceReferenceDate : 0
                let fall = Double(size.height) + 12
                for petal in FallingPetals.layout {
                    let y = (petal.y * fall + t * petal.speed).truncatingRemainder(dividingBy: fall) - 6
                    let x = petal.x * Double(size.width) + sin(t * 0.8 + petal.phase) * petal.sway
                    var flower = canvas
                    flower.opacity = petal.opacity
                    flower.translateBy(x: x, y: y)
                    flower.rotate(by: .radians(petal.rotation + t * petal.spin))
                    let s = petal.size
                    var petals = Path()
                    for k in 0..<6 {
                        let angle = Double(k) * .pi / 3
                        petals.addPath(Path(ellipseIn: CGRect(x: -s * 0.5, y: -s * 0.3, width: s, height: s * 0.6))
                            .applying(CGAffineTransform(rotationAngle: angle)
                                .concatenating(CGAffineTransform(translationX: cos(angle) * s * 0.6, y: sin(angle) * s * 0.6))))
                    }
                    flower.fill(petals, with: .color(Self.colors[petal.color]))
                    flower.fill(Path(CGRect(x: -0.4, y: -0.4, width: 0.8, height: 0.8)), with: .color(PixelArt.rgb(0xD99A2B)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// The village along the open notch's bottom edge (Full): sugar palms, stilt houses and a
/// pagoda spire in lilac silhouette over a soft gold glow. It rises in once as the notch opens
/// and then stays still, so it costs nothing after that.
struct KhmerVillage: View {
    let topCornerRadius: CGFloat

    @ObservedObject private var scene = DecorationScene.shared
    @State private var risen = false

    var body: some View {
        Canvas { context, size in
            let base = size.height, left = topCornerRadius + 6, right = size.width - topCornerRadius - 6
            context.fill(Path(CGRect(x: 0, y: base - 18, width: size.width, height: 18)),
                         with: .linearGradient(Gradient(colors: [PixelArt.rgb(0xF2C14E).opacity(0), PixelArt.rgb(0xF2C14E).opacity(0.3)]),
                                               startPoint: CGPoint(x: 0, y: base - 18), endPoint: CGPoint(x: 0, y: base)))
            var shapes = Path(CGRect(x: left, y: base - 2, width: right - left, height: 2))
            for item in VillageSkyline.layout {
                let x = left + CGFloat(item.u) * (right - left)
                switch item.kind {
                case .palm:
                    let height = 11 * CGFloat(item.height)
                    shapes.addRect(CGRect(x: x - 0.5, y: base - height, width: 1, height: height))
                    for k in 0..<5 {
                        let angle = .pi + Double(k) / 4 * .pi
                        shapes.addPath(Path(ellipseIn: CGRect(x: -2.4, y: -0.8, width: 4.8, height: 1.6))
                            .applying(CGAffineTransform(rotationAngle: angle)
                                .concatenating(CGAffineTransform(translationX: x + cos(angle) * 2.4,
                                                                 y: base - height + sin(angle) * 1.2 + 0.6))))
                    }
                case .house:
                    let width = 11 * CGFloat(item.width), body = base - 7
                    shapes.addRect(CGRect(x: x - width / 2 + 1, y: body + 4, width: 0.8, height: 3))
                    shapes.addRect(CGRect(x: x + width / 2 - 1.8, y: body + 4, width: 0.8, height: 3))
                    shapes.addRect(CGRect(x: x - width / 2, y: body, width: width, height: 4))
                    shapes.move(to: CGPoint(x: x - width / 2 - 1.5, y: body + 0.5))
                    shapes.addLine(to: CGPoint(x: x, y: body - 4.5))
                    shapes.addLine(to: CGPoint(x: x + width / 2 + 1.5, y: body + 0.5))
                    shapes.closeSubpath()
                case .spire:
                    shapes.move(to: CGPoint(x: x - 4, y: base - 2))
                    for point in [(-2.5, 7.0), (-0.6, 8.0), (0, 14.0), (0.6, 8.0), (2.5, 7.0), (4, 2.0)] {
                        shapes.addLine(to: CGPoint(x: x + point.0, y: base - point.1))
                    }
                    shapes.closeSubpath()
                }
            }
            context.fill(shapes, with: .color(Color(red: 122 / 255, green: 84 / 255, blue: 176 / 255).opacity(0.9)))
        }
        .offset(y: risen ? 0 : 16)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(scene.motionAllowed ? .easeOut(duration: 1.1).delay(0.15) : nil) { risen = true }
        }
    }
}
