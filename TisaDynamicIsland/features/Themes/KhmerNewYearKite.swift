//
//  KhmerNewYearKite.swift
//  TisaDynamicIsland
//
//  A khleng ek (ខ្លែងឯក), the Khmer kite with a humming bow, crossing the band above the cards
//  behind the tab bar with its two tails waving. Lives in the notch's backdrop, so the camera
//  hides it in the middle on its own. Full only; about 3 s after the notch opens, at most once
//  every five minutes.
//

import SwiftUI

struct KhmerNewYearKite: View {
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
        guard let origin = SkyFlight.kite.origin(at: t, across: size.width) else { return }

        // Two tails, maroon and gold, waving behind it.
        for (color, offset) in [(PixelArt.rgb(0xC0305A), 0.0), (PixelArt.rgb(0xF2C14E), 1.7)] {
            var tail = Path()
            for k in 0...22 {
                let point = CGPoint(x: origin.x + 8.5 - CGFloat(k) * 1.7 - CGFloat(offset) * 0.3,
                                    y: origin.y + 9 + CGFloat(k) * 0.45 + CGFloat(sin(clock * 6 + Double(k) * 0.55 + offset)) * 1.4)
                if k == 0 { tail.move(to: point) } else { tail.addLine(to: point) }
            }
            context.stroke(tail, with: .color(color), lineWidth: 0.9)
        }
        // The bow across its top.
        var bow = Path()
        bow.move(to: CGPoint(x: origin.x + 1, y: origin.y + 2))
        bow.addQuadCurve(to: CGPoint(x: origin.x + 16, y: origin.y + 2), control: CGPoint(x: origin.x + 8.5, y: origin.y - 5))
        context.stroke(bow, with: .color(PixelArt.rgb(0xF2C14E).opacity(0.95)), lineWidth: 0.8)
        context.draw(KhmerNewYearSprites.kite, at: origin, pixel: KhmerNewYearSprites.kitePixel, displayScale: displayScale,
                     palette: KhmerNewYearSprites.palette)
    }
}
