//
//  KhmerNewYearGoodbye.swift
//  TisaDynamicIsland
//
//  When the notch closes, the girl slides out from behind its right side, waves with a
//  "សួស្តីឆ្នាំថ្មី!" bubble, and slides back (Full only, 3.2 s). Drawn behind the notch, so the part
//  of her still behind it is hidden by the notch itself. Each notch window runs its own.
//

import SwiftUI

struct KhmerNewYearGoodbye: View {
    let start: Date
    /// The closed notch's top corner radius: how far its side sits inside its frame.
    let topCornerRadius: CGFloat

    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale

    /// Room right of her for the bubble.
    private static let bubbleRoom: CGFloat = 96

    var body: some View {
        let p = PixelArt.snapped(KhmerNewYearSprites.pixel, displayScale: displayScale)
        let girl = CGSize(width: CGFloat(KhmerNewYearSprites.girlUp.width) * p, height: CGFloat(KhmerNewYearSprites.girlUp.height) * p)
        // The left `girl.width` of the canvas sits behind the notch, its side at x = girl.width.
        let size = CGSize(width: girl.width * 2 + Self.bubbleRoom, height: girl.height + 8)
        Group {
            // Reduce Motion or Low Power Mode switched on: she's gone.
            if scene.motionAllowed {
                TimelineView(.decorationBeat()) { context in
                    Canvas { canvas, canvasSize in
                        let t = context.date.timeIntervalSince(start)
                        guard let pose = GoodbyeWave.pose(at: t) else { return }
                        let rect = CGRect(x: pose.reveal * 0.7 * girl.width, y: canvasSize.height - 1 - girl.height,
                                          width: girl.width, height: girl.height)
                        canvas.draw(pose.frame == 0 ? KhmerNewYearSprites.girlUp : KhmerNewYearSprites.girlStand, at: rect.origin,
                                    pixel: KhmerNewYearSprites.pixel, displayScale: displayScale, palette: KhmerNewYearSprites.palette)
                        // The greeting once she's out, until just before she slides back.
                        let since = t - 0.35, shown = 2.3
                        if since >= 0 && since <= shown {
                            canvas.drawSpeechBubble(ChildrenVisit.greeting, beside: rect, onLeft: false,
                                                    opacity: min(1, since / 0.15, (shown - since) / 0.25))
                        }
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        // Lined up from the notch's bottom-right corner: her hiding place is under its side.
        .offset(x: size.width - girl.width - topCornerRadius)
        .allowsHitTesting(false)
    }
}
