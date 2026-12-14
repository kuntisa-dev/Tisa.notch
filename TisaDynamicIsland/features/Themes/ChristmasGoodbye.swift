//
//  ChristmasGoodbye.swift
//  TisaDynamicIsland
//
//  When the notch closes, Santa slides out from behind its right side, waves with a "Ho ho!"
//  bubble, and slides back (Full only, 3.2 s). Drawn behind the notch, so the part of him still
//  behind it is hidden by the notch itself. Each notch window runs its own.
//

import SwiftUI

struct ChristmasGoodbye: View {
    let start: Date
    /// The closed notch's top corner radius: how far its side sits inside its frame.
    let topCornerRadius: CGFloat

    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale

    /// Room right of Santa for the bubble.
    private static let bubbleRoom: CGFloat = 80

    var body: some View {
        let p = PixelArt.snapped(ChristmasSprites.pixel, displayScale: displayScale)
        let santa = CGSize(width: CGFloat(ChristmasSprites.waveA.width) * p, height: CGFloat(ChristmasSprites.waveA.height) * p)
        // The left `santa.width` of the canvas sits behind the notch, its side at x = santa.width.
        let size = CGSize(width: santa.width * 2 + Self.bubbleRoom, height: santa.height + 8)
        Group {
            // Reduce Motion or Low Power Mode switched on: he's gone.
            if scene.motionAllowed {
                TimelineView(.decorationBeat()) { context in
                    Canvas { canvas, canvasSize in
                        let t = context.date.timeIntervalSince(start)
                        guard let pose = GoodbyeWave.pose(at: t) else { return }
                        let rect = CGRect(x: pose.reveal * 0.7 * santa.width, y: canvasSize.height - 1 - santa.height,
                                          width: santa.width, height: santa.height)
                        canvas.draw(pose.frame == 0 ? ChristmasSprites.waveA : ChristmasSprites.waveB, at: rect.origin,
                                    pixel: ChristmasSprites.pixel, displayScale: displayScale, palette: ChristmasSprites.palette)
                        // "Ho ho!" once he's out, until just before he slides back.
                        let since = t - 0.35, shown = 2.3
                        if since >= 0 && since <= shown {
                            canvas.drawSpeechBubble("Ho ho!", beside: rect, onLeft: false,
                                                    opacity: min(1, since / 0.15, (shown - since) / 0.25))
                        }
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        // Lined up from the notch's bottom-right corner: Santa's hiding place is under its side.
        .offset(x: size.width - santa.width - topCornerRadius)
        .allowsHitTesting(false)
    }
}
