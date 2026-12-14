//
//  ChristmasSleigh.swift
//  TisaDynamicIsland
//
//  Santa's sleigh and two reindeer (the lead one with a glowing red nose) crossing the band
//  above the tiles, behind the tab bar, with a short sparkle trail. Lives in the notch's
//  backdrop, so the camera hides it in the middle on its own. Full only; about 3 s after the
//  notch opens, at most once every five minutes.
//

import SwiftUI

struct ChristmasSleigh: View {
    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale
    /// This notch's flight; nil while waiting or after it's gone.
    @State private var flightStart: Date?

    var body: some View {
        Color.clear
            .overlay {
                // A timeline runs only during the flight itself.
                if let start = flightStart, scene.motionAllowed {
                    TimelineView(.decorationBeat()) { context in
                        Canvas { canvas, size in
                            draw(in: canvas, size: size, t: context.date.timeIntervalSince(start),
                                 clock: context.date.timeIntervalSinceReferenceDate)
                        }
                    }
                }
            }
            .allowsHitTesting(false)
            .task {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled, scene.claimFlight() else { return }
                let start = Date()
                flightStart = start
                try? await Task.sleep(for: .seconds(SkyFlight.duration))
                if flightStart == start { flightStart = nil }
            }
            .onChange(of: scene.motionAllowed) { _, allowed in
                if !allowed { flightStart = nil }
            }
    }

    private func draw(in context: GraphicsContext, size: CGSize, t: TimeInterval, clock: TimeInterval) {
        guard let origin = SkyFlight.sleigh.origin(at: t, across: size.width) else { return }
        let px = PixelArt.snapped(ChristmasSprites.sleighPixel, displayScale: displayScale)

        // A sparkle shed every 0.03 s over the last 0.9 s, each drifting back and down as it
        // fades. Emission times are fixed steps, so each sparkle keeps its own little offset.
        let latest = (t / 0.03).rounded(.down)
        for step in 0..<30 {
            let emitted = (latest - Double(step)) * 0.03
            let age = t - emitted
            guard age <= 0.9, let then = SkyFlight.sleigh.origin(at: emitted, across: size.width) else { break }
            let jitter = sin(emitted * 977) * 2
            let color: Color = Int(latest - Double(step)) % 3 == 0 ? .white : PixelArt.rgb(0xFFD65A)
            let dot = CGRect(x: then.x + 1 - age * 6, y: then.y + 13.5 * px + jitter + age * 5, width: 1.2, height: 1.2)
            context.fill(Path(dot), with: .color(color.opacity(1 - age / 0.9)))
        }

        let legs = Int(clock / 0.12) % 2 == 0
        let near = CGPoint(x: origin.x + 26 * px, y: origin.y + 2 * px)
        let lead = CGPoint(x: near.x + 17 * px, y: near.y)
        var reins = Path()
        reins.move(to: CGPoint(x: origin.x + 17.5 * px, y: origin.y + 9.5 * px))
        reins.addLine(to: CGPoint(x: near.x + 11 * px, y: near.y + 6 * px))
        reins.addLine(to: CGPoint(x: lead.x + 11 * px, y: lead.y + 6 * px))
        context.stroke(reins, with: .color(PixelArt.rgb(0xFFD65A).opacity(0.9)), lineWidth: 0.6)

        context.draw(ChristmasSprites.sleigh, at: origin, pixel: ChristmasSprites.sleighPixel, displayScale: displayScale, palette: ChristmasSprites.palette)
        context.draw(legs ? ChristmasSprites.deerB : ChristmasSprites.deerA, at: CGPoint(x: near.x, y: near.y + (legs ? 0 : 0.6)),
                     pixel: ChristmasSprites.sleighPixel, displayScale: displayScale, palette: ChristmasSprites.palette, colors: ["X": PixelArt.rgb(0x2A1A12)])
        let leadY = lead.y + (legs ? 0.6 : 0)
        let nose = CGPoint(x: lead.x + 14.5 * px, y: leadY + 4.5 * px)
        context.fill(Path(ellipseIn: CGRect(x: nose.x - 5, y: nose.y - 5, width: 10, height: 10)),
                     with: .radialGradient(Gradient(colors: [PixelArt.rgb(0xFF3C3C).opacity(0.8), .clear]),
                                           center: nose, startRadius: 0, endRadius: 5))
        context.draw(legs ? ChristmasSprites.deerA : ChristmasSprites.deerB, at: CGPoint(x: lead.x, y: leadY),
                     pixel: ChristmasSprites.sleighPixel, displayScale: displayScale, palette: ChristmasSprites.palette)
    }
}
