//
//  HalloweenWitch.swift
//  TisaDynamicIsland
//
//  A friendly witch on her broom crossing the band above the tiles, behind the tab bar, with
//  three bats flapping behind her and a purple and green sparkle trail. Lives in the notch's
//  backdrop, so the camera hides her in the middle on its own. Full only; about 3 s after the
//  notch opens, at most once every five minutes.
//

import SwiftUI

struct HalloweenWitch: View {
    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale
    /// This notch's flight; nil while waiting or after it's gone.
    @State private var flightStart: Date?

    /// Where each bat flies behind her, and how far out of step its wings are.
    private static let bats: [(x: CGFloat, y: CGFloat, phase: Double)] = [(-14, 3, 0), (-26, -3, 0.13), (-36, 6, 0.27)]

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
        guard let origin = SkyFlight.witch.origin(at: t, across: size.width) else { return }

        // A sparkle shed every 0.035 s over the last 0.84 s, each drifting back and down as it
        // fades, purple and green in turn. Emission times are fixed steps, so each sparkle keeps
        // its own little offset.
        let latest = (t / 0.035).rounded(.down)
        for step in 1...24 {
            let index = latest - Double(step)
            let emitted = index * 0.035
            let age = t - emitted
            guard age <= 0.84, let then = SkyFlight.witch.origin(at: emitted, across: size.width) else { break }
            let color = Int(index) % 2 == 0 ? Color(red: 190 / 255, green: 140 / 255, blue: 1)
                : Color(red: 140 / 255, green: 240 / 255, blue: 150 / 255)
            let dot = CGRect(x: then.x + 2 - age * 6, y: then.y + 11 + sin(index * 2.3) * 1.5 + age * 5, width: 1.2, height: 1.2)
            context.fill(Path(dot), with: .color(color.opacity(1 - age / 0.84)))
        }

        context.draw(HalloweenSprites.witch, at: origin, pixel: HalloweenSprites.witchPixel, displayScale: displayScale,
                     palette: HalloweenSprites.palette)
        for bat in Self.bats {
            let wings = Int((clock + bat.phase) / 0.15) % 2 == 0 ? HalloweenSprites.batB : HalloweenSprites.batA
            let y = origin.y + bat.y + CGFloat(sin((clock + bat.phase) * 6)) * 1.2
            context.draw(wings, at: CGPoint(x: origin.x + bat.x, y: y), pixel: HalloweenSprites.witchPixel,
                         displayScale: displayScale, palette: HalloweenSprites.palette)
        }
    }
}
