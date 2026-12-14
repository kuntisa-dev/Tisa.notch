//
//  HalloweenSpider.swift
//  TisaDynamicIsland
//
//  When the notch closes, a little spider drops on its thread from about 70 % along the
//  closed notch, wiggles its legs, says "Boo!" and climbs back up (Full only, 3.2 s). Drawn
//  behind the notch, so the top of its thread is hidden by the notch itself. Each notch window
//  runs its own.
//

import SwiftUI

struct HalloweenSpider: View {
    let start: Date

    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale

    /// Room below the notch for the drop, and right of it for the bubble.
    private static let dropRoom: CGFloat = 40
    private static let bubbleRoom: CGFloat = 60

    var body: some View {
        Group {
            // Reduce Motion or Low Power Mode switched on: it's gone.
            if scene.motionAllowed {
                TimelineView(.decorationBeat()) { context in
                    Canvas { canvas, size in
                        draw(in: canvas, notch: CGSize(width: size.width - Self.bubbleRoom, height: size.height - Self.dropRoom),
                             t: context.date.timeIntervalSince(start))
                    }
                }
            }
        }
        // The canvas reaches past the notch's bottom and right edges.
        .padding(.bottom, -Self.dropRoom)
        .padding(.trailing, -Self.bubbleRoom)
        .allowsHitTesting(false)
    }

    private func draw(in context: GraphicsContext, notch: CGSize, t: TimeInterval) {
        guard let pose = SpiderDrop.pose(at: t) else { return }
        let p = PixelArt.snapped(HalloweenSprites.pixel, displayScale: displayScale)
        let sprite = pose.frame == 0 ? HalloweenSprites.spiderB : HalloweenSprites.spiderA
        let x = notch.width * 0.7, top = notch.height
        let rect = CGRect(x: x - CGFloat(sprite.width) * p / 2, y: top + 2 + pose.drop,
                          width: CGFloat(sprite.width) * p, height: CGFloat(sprite.height) * p)
        var thread = Path()
        thread.move(to: CGPoint(x: x, y: top - 1))
        thread.addLine(to: CGPoint(x: x, y: rect.minY + 1))
        context.stroke(thread, with: .color(Color(red: 236 / 255, green: 232 / 255, blue: 1).opacity(0.75)), lineWidth: 0.5)
        context.draw(sprite, at: rect.origin, pixel: HalloweenSprites.pixel, displayScale: displayScale,
                     palette: HalloweenSprites.palette)
        let since = t - SpiderDrop.bubbleStart, shown = SpiderDrop.bubbleDuration
        if since >= 0 && since <= shown {
            context.drawSpeechBubble("Boo!", beside: rect, onLeft: false, opacity: min(1, since / 0.15, (shown - since) / 0.25))
        }
    }
}
