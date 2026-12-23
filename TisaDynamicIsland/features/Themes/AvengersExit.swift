//
//  AvengersExit.swift
//  TisaDynamicIsland
//
//  When the notch closes, a hero leaves beside its right side using its own power (Full only,
//  3.4 s): Doctor Strange steps out of a portal to cast a spell and steps back in, Iron Man
//  flies out, fires a repulsor beam and blasts off, Thor throws his hammer and catches it in a
//  lightning bolt. Drawn behind the notch, so anything still behind it is hidden by the notch
//  itself. Each notch window runs its own, and the hero changes each time. `HeroExit` has the
//  timing.
//

import SwiftUI

struct AvengersExit: View {
    let hero: AvengersHero
    let start: Date
    /// The closed notch's top corner radius: how far its side sits inside its frame.
    let topCornerRadius: CGFloat

    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale

    /// Points per sprite pixel, the same as Santa.
    private static let pixel: CGFloat = 1.25
    /// Room right of the hero for the hammer's throw and the repulsor beam.
    private static let room: CGFloat = 96
    /// How far Thor's hammer flies from his hand, and Iron Man's beam from his palm.
    private static let throwReach: CGFloat = 70
    private static let beamReach: CGFloat = 84
    private static let cyan = PixelArt.rgb(0x49E7FF)
    private static let violet = PixelArt.rgb(0xB1A0FF)

    var body: some View {
        let frames = hero.exitFrames
        let p = PixelArt.snapped(Self.pixel, displayScale: displayScale)
        let sprite = CGSize(width: CGFloat(frames[0].width) * p, height: CGFloat(frames[0].height) * p)
        // The left `sprite.width` of the canvas sits behind the notch, its side at x = sprite.width.
        let size = CGSize(width: sprite.width * 2 + Self.room, height: sprite.height + 8)
        Group {
            // Reduce Motion or Low Power Mode switched on: no one comes out.
            if scene.motionAllowed {
                TimelineView(.decorationBeat()) { context in
                    Canvas { canvas, canvasSize in
                        let t = context.date.timeIntervalSince(start)
                        guard let pose = HeroExit.pose(for: hero, at: t) else { return }
                        draw(pose, at: t, frames: frames, sprite: sprite, pixel: p, in: canvas, size: canvasSize)
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        // Lined up from the notch's bottom-right corner: the hero comes out from under its side.
        .offset(x: size.width - sprite.width - topCornerRadius)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ pose: HeroExitPose, at t: TimeInterval, frames: [PixelSprite], sprite: CGSize, pixel p: CGFloat,
                      in canvas: GraphicsContext, size: CGSize) {
        let side = sprite.width
        let floor = size.height - 1
        let rect = CGRect(x: side + CGFloat(pose.offset) * sprite.width, y: floor - sprite.height - CGFloat(pose.lift),
                          width: sprite.width, height: sprite.height)

        // Behind the hero: the portal, the sigil at Strange's hands, the boot jets.
        if pose.portal > 0 {
            let center = CGPoint(x: side + CGFloat(HeroExit.portalOffset + 0.5) * sprite.width, y: floor - sprite.height / 2)
            PowerArt.portalRing(in: canvas, center: center, radius: 13 * CGFloat(pose.portal), u: t / HeroExit.duration)
        }
        if hero == .doctorStrange, let cast = pose.cast {
            PowerArt.cast(.portal, progress: cast, in: canvas, at: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.48))
        }
        if pose.jets && pose.opacity > 0 {
            var jets = canvas
            jets.opacity = pose.opacity
            jets.blendMode = .plusLighter
            let flicker = 1 + 0.25 * sin(t * 53)
            for column: CGFloat in [5, 13] {
                let nozzle = CGPoint(x: rect.minX + column * p, y: rect.maxY - p)
                let flame = CGRect(x: nozzle.x - 1.5, y: nozzle.y, width: 3, height: 7 * flicker)
                jets.fill(Path(roundedRect: flame, cornerRadius: 1.5),
                          with: .linearGradient(Gradient(colors: [.white, Self.cyan, .clear]),
                                                startPoint: nozzle, endPoint: CGPoint(x: nozzle.x, y: flame.maxY)))
                AvengersArt.glow(in: jets, at: nozzle, radius: 5 * flicker, color: Self.cyan.opacity(0.8))
            }
        }

        var hero = canvas
        hero.opacity = pose.opacity
        hero.draw(frames[pose.frame], at: rect.origin, pixel: Self.pixel, displayScale: displayScale,
                  palette: AvengersPortrait.palette)

        // In front: the repulsor beam, the thrown hammer, the bolt on the caught hammer.
        let hand = CGPoint(x: rect.minX + 16.5 * p, y: rect.minY + 9.5 * p)
        if self.hero == .ironMan, let cast = pose.cast {
            PowerArt.cast(.pulse, progress: cast, in: canvas, at: hand)
        }
        if let beam = pose.beam {
            var ray = canvas
            ray.opacity = min(1, (1 - beam) * 4)
            ray.blendMode = .plusLighter
            let end = CGPoint(x: hand.x + Self.beamReach * CGFloat(min(1, beam * 3)), y: hand.y)
            var line = Path()
            line.move(to: hand)
            line.addLine(to: end)
            ray.stroke(line, with: .color(Self.cyan.opacity(0.35)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            ray.stroke(line, with: .color(Self.cyan), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ray.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            AvengersArt.glow(in: ray, at: end, radius: 8, color: Self.cyan)
        }
        if let out = pose.hammer {
            let d = CGFloat(out)
            let point = CGPoint(x: hand.x + Self.throwReach * d, y: hand.y + p - 6 * sin(.pi * d))
            AvengersArt.glow(in: canvas, at: point, radius: 9, color: Self.violet.opacity(0.45))
            var hammer = canvas
            hammer.translateBy(x: point.x, y: point.y)
            hammer.rotate(by: .degrees(pose.hammerSpin))
            hammer.scaleBy(x: 0.8, y: 0.8)
            AvengersArt.hammer(in: hammer, center: .zero)
        }
        if self.hero == .thor, let cast = pose.cast {
            PowerArt.cast(.lightning, progress: cast, in: canvas,
                          at: CGPoint(x: rect.midX + rect.width * 0.36, y: rect.minY + rect.height * 0.22))
        }
    }
}
