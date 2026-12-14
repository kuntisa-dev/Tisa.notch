import Defaults
import SwiftUI

extension AvengersHero: Defaults.Serializable {}

extension Defaults.Keys {
    static let avengersHeroes = Key<[AvengersHero]>("avengersHeroes", default: AvengersHero.allCases)
}

/// A pixel-aligned portrait, the same artwork at header and picker sizes. With `live`, it
/// blinks and glows on the decorations' beat, and `castAt` plays the hero's power over it for
/// a moment. Glows and sparks may spill a few pixels past its frame.
struct AvengersPortrait: View {
    let hero: AvengersHero
    let pixel: CGFloat
    var live = false
    var castAt: Date?
    @Environment(\.displayScale) private var scale
    @ObservedObject private var scene = DecorationScene.shared

    static let palette = AvengersHero.palette.mapValues(PixelArt.rgb)
    private static let green = PixelArt.rgb(0x39FF9A)
    private static let cyan = PixelArt.rgb(0x49E7FF)

    var body: some View {
        let sprite = hero.portrait
        let p = PixelArt.snapped(pixel, displayScale: scale)
        let spill = 4 * p
        Group {
            if live && scene.motionAllowed {
                TimelineView(.decorationBeat(ambient: true)) { clock in
                    let sinceCast = castAt.map { clock.date.timeIntervalSince($0) }
                    canvas(look: hero.look(at: clock.date.timeIntervalSinceReferenceDate, sinceCast: sinceCast), p: p, spill: spill)
                }
            } else {
                canvas(look: .still, p: p, spill: spill)
            }
        }
        .frame(width: p * CGFloat(sprite.width) + 2 * spill, height: p * CGFloat(sprite.height) + 2 * spill)
        .frame(width: p * CGFloat(sprite.width), height: p * CGFloat(sprite.height))
        .accessibilityLabel(hero.title)
    }

    private func canvas(look: PortraitLook, p: CGFloat, spill: CGFloat) -> some View {
        Canvas { ctx, _ in
            draw(look, in: ctx, origin: CGPoint(x: spill, y: spill), p: p)
        }
    }

    private func draw(_ look: PortraitLook, in context: GraphicsContext, origin: CGPoint, p: CGFloat) {
        var ctx = context
        let sprite = look.blinking ? hero.blinkPortrait ?? hero.portrait : hero.portrait
        // A point on the sprite, in its pixels from the top-left corner.
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * p, y: origin.y + y * p) }
        let fade = look.cast.map { min(1, $0 * 8, (1 - $0) * 5) } ?? 0
        var colors: [Character: Color] = [:]
        switch hero {
        case .doctorStrange:
            if let u = look.cast {
                // The sigil turns behind him.
                var sigil = ctx
                sigil.opacity = fade
                let middle = at(CGFloat(sprite.width) / 2, CGFloat(sprite.height) / 2)
                sigil.translateBy(x: middle.x, y: middle.y)
                let ring = Path(ellipseIn: CGRect(x: -10 * p, y: -10 * p, width: 20 * p, height: 20 * p))
                for (turn, size) in [(320.0, 1.0), (-240.0, 0.68)] {
                    var disk = sigil
                    disk.rotate(by: .degrees(u * turn))
                    disk.scaleBy(x: size, y: size)
                    disk.stroke(ring, with: .color(PowerArt.gold), style: StrokeStyle(lineWidth: p, dash: [3 * p, 1.5 * p, p, 1.5 * p]))
                }
            }
            if look.glow > 0.75 || look.cast != nil { colors["E"] = PixelArt.rgb(0xC4FFE0) }
        case .ironMan:
            if look.glow > 0.8 || look.cast != nil { colors["C"] = PixelArt.rgb(0xD6FBFF) }
        case .thor:
            if look.cast != nil { colors["C"] = .white }
        }
        ctx.draw(sprite, at: origin, pixel: p, displayScale: scale, palette: Self.palette, colors: colors)

        ctx.blendMode = .plusLighter
        switch hero {
        case .doctorStrange:
            let eye = at(8.5, 16.5)
            AvengersArt.glow(in: ctx, at: eye, radius: (2.5 + 1.5 * look.glow) * p, color: Self.green.opacity(0.3 + 0.4 * look.glow))
            if look.cast != nil {
                AvengersArt.glow(in: ctx, at: eye, radius: 7 * p, color: Self.green.opacity(0.7 * fade))
            }
        case .ironMan:
            let chest = at(9, 17)
            AvengersArt.glow(in: ctx, at: chest, radius: (3 + 2 * look.glow) * p, color: Self.cyan.opacity(0.3 + 0.4 * look.glow))
            if let u = look.cast {
                AvengersArt.glow(in: ctx, at: chest, radius: 9 * p, color: Self.cyan.opacity(0.8 * (1 - u)))
                for eye in [at(5.5, 9.5), at(12.5, 9.5)] {
                    AvengersArt.glow(in: ctx, at: eye, radius: 3 * p, color: .white.opacity(fade))
                }
                let r = (2 + 12 * u) * p
                ctx.stroke(Path(ellipseIn: CGRect(x: chest.x - r, y: chest.y - r, width: 2 * r, height: 2 * r)),
                           with: .color(.white.opacity(1 - u)), lineWidth: p)
            }
        case .thor:
            for eye in [at(7, 10.5), at(11, 10.5)] {
                let strength = look.cast == nil ? 0.2 + 0.3 * look.glow : fade
                AvengersArt.glow(in: ctx, at: eye, radius: 2 * p, color: Self.cyan.opacity(strength))
            }
            if let side = look.spark {
                // Up and out from a wing tip.
                let x: (CGFloat) -> CGFloat = { side == 0 ? $0 : CGFloat(sprite.width) - $0 }
                crackle([at(x(1.5), 1.5), at(x(0), 0), at(x(1.2), -1.5), at(x(-1), -3)], in: ctx, p: p)
            }
            if let u = look.cast, sin(u * 47) > -0.35 {
                // Strikes the helm from above, flickering.
                let helm = at(9, 1)
                var rng = DecorationRandom(seed: 271)
                let points = (0...4).map { i -> CGPoint in
                    let sway = i == 4 ? 0 : sin(u * 31 + rng.next() * 6.28) * 1.5 * p
                    return CGPoint(x: helm.x + sway, y: helm.y * CGFloat(i) / 4)
                }
                crackle(points, in: ctx, p: p)
                AvengersArt.glow(in: ctx, at: helm, radius: 8 * p, color: PowerArt.violet.opacity(0.8 * fade))
            }
        }
    }

    private func crackle(_ points: [CGPoint], in ctx: GraphicsContext, p: CGFloat) {
        var line = Path()
        line.addLines(points)
        ctx.stroke(line, with: .color(PowerArt.violet.opacity(0.6)), lineWidth: 2 * p)
        ctx.stroke(line, with: .color(.white), lineWidth: 0.6 * p)
    }
}

/// The controls have first claim on space. Use smaller portraits before hiding the row. A
/// click plays the hero's power on its portrait and calls the hero down to the rim.
struct AvengersHeaderIcons: View {
    let heroes: [AvengersHero]
    @State private var casts: [AvengersHero: Date] = [:]
    @ObservedObject private var scene = DecorationScene.shared

    var body: some View {
        ViewThatFits(in: .horizontal) {
            icons(spacing: 4, pixel: 1)
            icons(spacing: 1, pixel: 1)
            icons(spacing: 2, pixel: 0.5)
            Color.clear.frame(width: 0, height: 0)
        }
        .transaction { $0.animation = nil }
    }

    private func icons(spacing: CGFloat, pixel: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(heroes, id: \.self) { hero in
                Button {
                    guard scene.motionAllowed else { return }
                    casts[hero] = Date()
                    scene.heroCalls.send(hero.power)
                } label: {
                    AvengersPortrait(hero: hero, pixel: pixel, live: true, castAt: casts[hero])
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("\(hero.title) • \(hero.power.title)")
            }
        }
        .fixedSize()
    }
}

struct AvengersHeroPicker: View {
    @Default(.avengersHeroes) private var heroes

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AvengersHero.allCases, id: \.self) { hero in
                let selected = heroes.contains(hero)
                Button {
                    heroes = hero.toggled(in: heroes)
                } label: {
                    VStack(spacing: 5) {
                        AvengersPortrait(hero: hero, pixel: 2, live: true)
                            .accessibilityHidden(true)
                        Text(hero.title)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity)
                    .background(.white.opacity(selected ? 0.09 : 0.025), in: RoundedRectangle(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(selected ? Color.accentColor : .white.opacity(0.1), lineWidth: selected ? 1.5 : 1)
                    }
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(selected ? Color.accentColor : .secondary)
                            .padding(6)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(hero.title)
                .accessibilityValue(selected ? "Shown" : "Hidden")
                .help(selected ? "Hide \(hero.title)" : "Show \(hero.title)")
            }
        }
    }
}
