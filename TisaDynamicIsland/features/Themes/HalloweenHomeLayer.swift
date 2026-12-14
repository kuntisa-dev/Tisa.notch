//
//  HalloweenHomeLayer.swift
//  TisaDynamicIsland
//
//  Halloween over a tab's cards: a cobweb in a top corner of each card, a jack-o'-lantern with
//  candy and a black cat where they can be seen (clear of the camera and the header's
//  buttons), and the ghost's visit. Everything follows the real card frames, so it fits any
//  layout and the Large notch. SeasonalCardsOverlay.swift decides when it shows.
//
//  Power: it only exists while a tab shows in the open notch. The cobwebs stop redrawing once
//  they've grown in; with Reduce Motion or Low Power Mode everything stays still and the ghost
//  leaves.
//

import Defaults
import SwiftUI

/// Room above the cards for the pumpkin and ghost, and past their right edge for the ghost
/// floating in.
private let headroom: CGFloat = 44
private let sideroom: CGFloat = 44
/// Sprites stand just on the cards' top edge.
private let ground: CGFloat = -0.5

struct HalloweenHomeLayer: View {
    let tiles: [CGRect]
    let gridSize: CGSize
    let cameraWidth: CGFloat
    /// How much of the cards' right end sits under the header's buttons.
    let trailingReserve: CGFloat

    @Default(.halloweenLevel) private var level
    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale
    /// When the tab appeared; the cobwebs grow in from then.
    @State private var appeared = Date()
    /// This notch's visit: when it started and the ghost's route.
    @State private var visit: (start: Date, plan: VisitPlan)?
    /// Bumped by a click on the pumpkin, to start a visit at once.
    @State private var visitRequest = 0
    @State private var shiverAt: Date?

    private struct Layout {
        let pixel: CGFloat
        let placement: DecorationScenePlacement?
        let plan: VisitPlan?
    }

    private func layout() -> Layout {
        let p = PixelArt.snapped(HalloweenSprites.pixel, displayScale: displayScale)
        let pumpkinWidth = CGFloat(HalloweenSprites.pumpkin.width) * p
        let placement = DecorationPlacement.scene(
            tiles: tiles, gridWidth: gridSize.width, cameraWidth: cameraWidth, trailingReserve: trailingReserve,
            anchorWidth: pumpkinWidth, companionWidth: CGFloat(HalloweenSprites.catA.width) * p)
        let plan = placement.flatMap { placement in
            level.includes(.ghostVisit)
                ? VisitPlan.ghost(tiles: tiles, gridWidth: gridSize.width, placement: placement, anchorWidth: pumpkinWidth,
                                  spriteWidth: CGFloat(HalloweenSprites.ghostA.width) * p)
                : nil
        }
        return Layout(pixel: p, placement: placement, plan: plan)
    }

    var body: some View {
        let layout = layout()
        ZStack(alignment: .topLeading) {
            HalloweenCobwebs(tiles: tiles, appeared: appeared, animates: scene.motionAllowed)
                .allowsHitTesting(false)
            TimelineView(.decorationBeat(paused: !scene.motionAllowed, ambient: visit == nil)) { context in
                ZStack(alignment: .topLeading) {
                    canvas(layout, now: context.date)
                        .allowsHitTesting(false)
                    tapAreas(layout, now: context.date)
                }
            }
        }
        .frame(width: gridSize.width + sideroom, height: gridSize.height + headroom, alignment: .topLeading)
        .offset(y: -headroom)
        .task(id: visitRequest) { await runVisit(layout.plan, immediate: visitRequest > 0) }
        .onChange(of: scene.motionAllowed) { _, allowed in
            if !allowed { visit = nil }
        }
    }

    /// The ghost arrives a moment after the tab appears (or at once when the pumpkin is
    /// clicked), leaves a candy, and goes. Cancelled with the view.
    private func runVisit(_ plan: VisitPlan?, immediate: Bool) async {
        guard let plan else { return }
        if !immediate { try? await Task.sleep(for: .seconds(0.9)) }
        guard !Task.isCancelled, scene.claimVisit(ignoringCooldown: immediate) else { return }
        let start = Date()
        visit = (start, plan)
        try? await Task.sleep(for: .seconds(plan.treatTime))
        guard !Task.isCancelled, visit?.start == start else { return }
        scene.addTreat(for: .halloween)
        try? await Task.sleep(for: .seconds(plan.duration - plan.treatTime))
        if visit?.start == start { visit = nil }
    }

    private func canvas(_ layout: Layout, now: Date) -> some View {
        // The level setting is read once per frame here, not inside the drawing.
        let level = self.level
        let t = now.timeIntervalSinceReferenceDate
        return Canvas { context, _ in
            context.translateBy(x: 0, y: headroom)
            guard let placement = layout.placement else { return }
            if level.includes(.pumpkin) { drawPumpkin(placement, pixel: layout.pixel, now: now, t: t, in: context) }
            if level.includes(.cat), let x = placement.companionX { drawCat(at: x, pixel: layout.pixel, t: t, in: context) }
            if let visit, let ghost = ghost(in: visit, pixel: layout.pixel, now: now) {
                var ghostContext = context
                ghostContext.opacity = ghost.opacity
                ghostContext.fill(Path(ellipseIn: CGRect(x: ghost.rect.midX - ghost.rect.width * 0.3, y: -2.2,
                                                         width: ghost.rect.width * 0.6, height: 2.4)),
                                  with: .color(Color(red: 30 / 255, green: 20 / 255, blue: 60 / 255).opacity(0.22)))
                var ghostBody = ghostContext
                ghostBody.opacity *= 0.95
                ghostBody.draw(ghost.sprite, at: ghost.rect.origin, pixel: HalloweenSprites.pixel, displayScale: displayScale,
                          palette: HalloweenSprites.palette)
                if let bubble = bubble(for: visit, now: now) {
                    ghostContext.drawSpeechBubble("Boo!", beside: ghost.rect, onLeft: true, opacity: bubble, within: placement.span)
                }
            }
        }
    }

    /// "Boo!" while it greets, or for a moment after it's clicked; nil otherwise.
    private func bubble(for visit: (start: Date, plan: VisitPlan), now: Date) -> Double? {
        func fade(_ since: TimeInterval, _ duration: TimeInterval) -> Double? {
            since >= 0 && since <= duration ? min(1, since / 0.15, (duration - since) / 0.25) : nil
        }
        if let shiverAt, let opacity = fade(now.timeIntervalSince(shiverAt), 1.3) { return opacity }
        return fade(now.timeIntervalSince(visit.start) - visit.plan.greetTime, 2.1)
    }

    /// Clicking the ghost makes it shiver; clicking the pumpkin calls it (Full only). Nothing
    /// else takes clicks, so the cards work as usual.
    @ViewBuilder
    private func tapAreas(_ layout: Layout, now: Date) -> some View {
        if let visit {
            if let ghost = ghost(in: visit, pixel: layout.pixel, now: now) {
                Color.clear
                    .contentShape(Rectangle())
                    .frame(width: ghost.rect.width, height: ghost.rect.height)
                    .offset(x: ghost.rect.minX, y: ghost.rect.minY + headroom)
                    .onTapGesture { shiverAt = Date() }
            }
        } else if let placement = layout.placement, layout.plan != nil, level.includes(.pumpkin), scene.motionAllowed {
            let size = CGSize(width: CGFloat(HalloweenSprites.pumpkin.width) * layout.pixel + 8,
                              height: CGFloat(HalloweenSprites.pumpkin.height) * layout.pixel + 4)
            Color.clear
                .contentShape(Rectangle())
                .frame(width: size.width, height: size.height)
                .offset(x: placement.anchorX - 4, y: ground - size.height + 2 + headroom)
                .onTapGesture { visitRequest += 1 }
        }
    }

    /// The ghost's frame, sprite and opacity at `now`, or nil when it isn't on screen.
    private func ghost(in visit: (start: Date, plan: VisitPlan), pixel p: CGFloat,
                       now: Date) -> (rect: CGRect, sprite: PixelSprite, opacity: Double)? {
        let elapsed = now.timeIntervalSince(visit.start)
        guard let pose = visit.plan.pose(at: elapsed) else { return nil }
        let flutter = Int(elapsed / 0.2) % 2 == 0 ? HalloweenSprites.ghostB : HalloweenSprites.ghostA
        let sprite: PixelSprite
        switch pose.action {
        case .moving, .pausing: sprite = flutter
        case .greeting: sprite = HalloweenSprites.ghostBoo
        }
        var x = pose.x
        if let shiverAt {
            let since = now.timeIntervalSince(shiverAt)
            if since >= 0 && since < 0.45 { x += CGFloat(sin(since * 70)) * 1.2 }
        }
        let height = CGFloat(sprite.height) * p
        let y = -1.5 - 4 - height + GhostFloat.offset(at: elapsed, plan: visit.plan)
        return (CGRect(x: x, y: y, width: CGFloat(sprite.width) * p, height: height), sprite, pose.opacity)
    }

    // MARK: Pumpkin, candy and cat

    /// Candy around the pumpkin, as offsets from its left edge in 1.25 pt sprite pixels (the
    /// fifth sits on top of the first), with wrapper and sweet colours.
    private static let candySlots: [(x: CGFloat, up: CGFloat, wrapper: UInt32, sweet: UInt32)] = [
        (-15, 0, 0xFF7AD9, 0xFFD1F0), (17, 0, 0x7BDCFF, 0xE0F7FF), (-24, 0, 0xFFD24A, 0xFFF2B8),
        (26, 0, 0xA77BFF, 0xE6D9FF), (-14, 3.75, 0x7DE38A, 0xDCFFE0),
    ]

    private func drawPumpkin(_ placement: DecorationScenePlacement, pixel p: CGFloat, now: Date, t: Double,
                             in context: GraphicsContext) {
        let pumpkin = HalloweenSprites.pumpkin, x = placement.anchorX
        let y = ground - CGFloat(pumpkin.height) * p
        let flicker = 0.65 + 0.35 * abs(sin(t * 9.1) * sin(t * 3.7 + 1))
        let centre = CGPoint(x: x + 6.5 * p, y: y + 6.5 * p)
        let glow = Color(red: 1, green: 170 / 255, blue: 60 / 255)
        context.fill(Path(ellipseIn: CGRect(x: centre.x - 16, y: centre.y - 16, width: 32, height: 32)),
                     with: .radialGradient(Gradient(colors: [glow.opacity(0.32 * flicker), glow.opacity(0)]),
                                           center: centre, startRadius: 0, endRadius: 16))
        let candle = Color(red: 1, green: (190 + 50 * flicker) / 255, blue: 70 / 255).opacity(0.6 + 0.4 * flicker)
        context.draw(pumpkin, at: CGPoint(x: x, y: y), pixel: HalloweenSprites.pixel, displayScale: displayScale,
                     palette: HalloweenSprites.palette) { character, _ in character == "F" ? candle : nil }

        // Candy stays on the pumpkin's card, even a narrow one.
        let candies = scene.treats(for: .halloween)
        let candy = HalloweenSprites.candy
        let candyWidth = CGFloat(candy.width) * p
        let scale = p / HalloweenSprites.pixel
        for index in 0..<min(candies.count, Self.candySlots.count) {
            let slot = Self.candySlots[index]
            var drop: CGFloat = 0
            if index == candies.count - 1, let added = candies.addedAt, now.timeIntervalSince(added) < 0.5 {
                let u = now.timeIntervalSince(added) / 0.5
                drop = -CGFloat((1 - u) * 10 * abs(cos(u * .pi * 1.5)))
            }
            let candyX = min(max(x + slot.x * scale, placement.anchorTile.minX + 1), placement.anchorTile.maxX - 1 - candyWidth)
            let origin = CGPoint(x: candyX, y: ground - slot.up * scale - CGFloat(candy.height) * p + drop)
            context.draw(candy, at: origin, pixel: HalloweenSprites.pixel, displayScale: displayScale, palette: HalloweenSprites.palette,
                         colors: ["Q": PixelArt.rgb(slot.wrapper), "C": PixelArt.rgb(slot.sweet)])
        }
    }

    private func drawCat(at x: CGFloat, pixel p: CGFloat, t: Double, in context: GraphicsContext) {
        let blinking = t.truncatingRemainder(dividingBy: 4.2) < 0.14
        let cat = Int(t / 0.7) % 2 == 0 ? HalloweenSprites.catB : HalloweenSprites.catA
        context.draw(cat, at: CGPoint(x: x, y: ground - CGFloat(cat.height) * p), pixel: HalloweenSprites.pixel,
                     displayScale: displayScale, palette: HalloweenSprites.palette,
                     colors: blinking ? ["E": HalloweenSprites.palette["c"] ?? .black] : [:])
    }
}

/// The cobwebs, in their own canvas: one in a top corner of each card, taking turns left and
/// right. They grow in over about a second as the tab appears, then stop redrawing.
private struct HalloweenCobwebs: View {
    let tiles: [CGRect]
    let appeared: Date
    let animates: Bool

    @State private var settled = false

    var body: some View {
        TimelineView(.decorationBeat(paused: settled || !animates)) { context in
            Canvas { canvas, _ in
                canvas.translateBy(x: 0, y: headroom)
                let progress = min(1, max(0, (context.date.timeIntervalSince(appeared) - 0.15) / 1.1))
                let grow = settled || !animates ? 1 : CGFloat(1 - pow(1 - progress, 3))
                for (index, tile) in tiles.enumerated() {
                    draw(in: tile, size: Cobweb.size(for: tile) * grow, onLeft: Cobweb.onLeft(index: index), context: canvas)
                }
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1.3))
            settled = true
        }
    }

    /// Five spokes from the corner and three sagging rings between them.
    private func draw(in tile: CGRect, size: CGFloat, onLeft: Bool, context: GraphicsContext) {
        guard size > 0.5 else { return }
        let direction: CGFloat = onLeft ? 1 : -1
        let corner = CGPoint(x: onLeft ? tile.minX + 1.5 : tile.maxX - 1.5, y: tile.minY + 1.5)
        let spokes = (0...4).map { CGFloat($0) / 4 * .pi / 2 }
        func point(_ angle: CGFloat, _ radius: CGFloat) -> CGPoint {
            CGPoint(x: corner.x + direction * cos(angle) * radius, y: corner.y + sin(angle) * radius)
        }
        var path = Path()
        for angle in spokes {
            path.move(to: corner)
            path.addLine(to: point(angle, size))
        }
        for fraction in [CGFloat(0.34), 0.6, 0.86] {
            let radius = fraction * size
            path.move(to: point(spokes[0], radius))
            for k in 0..<(spokes.count - 1) {
                path.addQuadCurve(to: point(spokes[k + 1], radius), control: point((spokes[k] + spokes[k + 1]) / 2, radius * 0.8))
            }
        }
        context.stroke(path, with: .color(Color(red: 236 / 255, green: 232 / 255, blue: 1).opacity(0.5)), lineWidth: 0.55)
    }
}
