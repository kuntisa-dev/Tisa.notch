//
//  ChristmasHomeLayer.swift
//  TisaDynamicIsland
//
//  Christmas over a tab's cards: snow resting on top of each card, a pixel tree with gifts and
//  a snowman where they can be seen (clear of the camera and the header's buttons), and
//  Santa's visit. Everything follows the real card frames, so it fits any layout and the Large
//  notch. SeasonalCardsOverlay.swift decides when it shows.
//
//  Power: it only exists while a tab shows in the open notch. The snow caps stop redrawing
//  once they've settled; with Reduce Motion or Low Power Mode everything stays still and Santa
//  leaves.
//

import Defaults
import SwiftUI

/// One tile's snow cap, worked out once per layout.
private struct ChristmasCap {
    let tile: CGRect
    let points: [SnowCapPoint]
    let glints: [(index: Int, phase: Double, speed: Double)]
}

/// Room above the grid for the tree and Santa, and past its right edge for Santa walking in.
private let headroom: CGFloat = 44
private let sideroom: CGFloat = 44
/// Sprites stand just into the snow.
private let ground: CGFloat = -0.5

struct ChristmasHomeLayer: View {
    let tiles: [CGRect]
    let gridSize: CGSize
    let cameraWidth: CGFloat
    /// How much of the grid's right end sits under the header's buttons.
    let trailingReserve: CGFloat

    @Default(.christmasLevel) private var level
    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale
    /// When Home appeared; the snow settles onto the tiles from then.
    @State private var appeared = Date()
    /// This notch's visit: when it started and Santa's route.
    @State private var visit: (start: Date, plan: VisitPlan)?
    /// Bumped by a click on the tree, to start a visit at once.
    @State private var visitRequest = 0
    @State private var jumpAt: Date?
    @State private var hoHoAt: Date?

    private struct Layout {
        let caps: [ChristmasCap]
        let pixel: CGFloat
        let placement: DecorationScenePlacement?
        let plan: VisitPlan?
    }

    private func layout() -> Layout {
        let caps = tiles.map { tile in
            let points = SnowCap.points(for: tile, cornerRadius: HomeMetrics.cornerRadius)
            return ChristmasCap(tile: tile, points: points, glints: SnowCap.glints(for: tile, pointCount: points.count))
        }
        let p = PixelArt.snapped(ChristmasSprites.pixel, displayScale: displayScale)
        let treeWidth = CGFloat(ChristmasSprites.tree.width) * p
        let placement = DecorationPlacement.scene(
            tiles: tiles, gridWidth: gridSize.width, cameraWidth: cameraWidth, trailingReserve: trailingReserve,
            anchorWidth: treeWidth, companionWidth: CGFloat(ChristmasSprites.snowman.width) * p)
        let plan = placement.flatMap { placement in
            level.includes(.santaVisit)
                ? VisitPlan.santa(tiles: tiles, gridWidth: gridSize.width, placement: placement, anchorWidth: treeWidth,
                                  spriteWidth: CGFloat(ChristmasSprites.walkA.width) * p)
                : nil
        }
        return Layout(caps: caps, pixel: p, placement: placement, plan: plan)
    }

    var body: some View {
        let layout = layout()
        ZStack(alignment: .topLeading) {
            ChristmasSnowCaps(caps: layout.caps, appeared: appeared, animates: scene.motionAllowed)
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

    /// Santa arrives a moment after Home appears (or at once when the tree is clicked), leaves
    /// a gift, and goes. Cancelled with the view.
    private func runVisit(_ plan: VisitPlan?, immediate: Bool) async {
        guard let plan else { return }
        if !immediate { try? await Task.sleep(for: .seconds(0.9)) }
        guard !Task.isCancelled, scene.claimVisit(ignoringCooldown: immediate) else { return }
        let start = Date()
        visit = (start, plan)
        try? await Task.sleep(for: .seconds(plan.treatTime))
        guard !Task.isCancelled, visit?.start == start else { return }
        scene.addTreat(for: .christmas)
        try? await Task.sleep(for: .seconds(plan.duration - plan.treatTime))
        if visit?.start == start { visit = nil }
    }

    private func canvas(_ layout: Layout, now: Date) -> some View {
        // The level setting is read once per frame here, not inside the drawing.
        let level = self.level
        let t = now.timeIntervalSinceReferenceDate
        return Canvas { context, _ in
            context.translateBy(x: 0, y: headroom)
            if !scene.motionAllowed || now.timeIntervalSince(appeared) > 1.3 {
                for cap in layout.caps { drawGlints(cap, t: t, in: context) }
            }
            guard let placement = layout.placement else { return }
            if level.includes(.tree) { drawTree(placement, pixel: layout.pixel, now: now, t: t, in: context) }
            if level.includes(.snowman), let x = placement.companionX { drawSnowman(at: x, pixel: layout.pixel, t: t, in: context) }
            if let visit, let santa = santa(in: visit, pixel: layout.pixel, now: now) {
                var santaContext = context
                santaContext.opacity = santa.opacity
                let shadow = 0.28 * max(0, 1 - santa.lift / 14)
                santaContext.fill(Path(ellipseIn: CGRect(x: santa.rect.midX - santa.rect.width * 0.36, y: -2.3,
                                                         width: santa.rect.width * 0.72, height: 2.6)),
                                  with: .color(PixelArt.rgb(0x283C5A).opacity(shadow)))
                santaContext.draw(santa.sprite, at: santa.rect.origin, pixel: ChristmasSprites.pixel, displayScale: displayScale, palette: ChristmasSprites.palette)
                if let bubble = bubble(for: visit, now: now) {
                    santaContext.drawSpeechBubble(bubble.text, beside: santa.rect, onLeft: true, opacity: bubble.opacity,
                                                  within: placement.span)
                }
            }
        }
    }

    /// "Merry Christmas!" while he waves, or "Ho ho ho!" for a moment after he's clicked.
    private func bubble(for visit: (start: Date, plan: VisitPlan), now: Date) -> (text: String, opacity: Double)? {
        func fade(_ since: TimeInterval, _ duration: TimeInterval) -> Double? {
            since >= 0 && since <= duration ? min(1, since / 0.15, (duration - since) / 0.25) : nil
        }
        if let hoHoAt, let opacity = fade(now.timeIntervalSince(hoHoAt), 1.3) { return ("Ho ho ho!", opacity) }
        if let opacity = fade(now.timeIntervalSince(visit.start) - visit.plan.greetTime, 2.1) { return ("Merry Christmas!", opacity) }
        return nil
    }

    /// Clicking Santa makes him jump; clicking the tree calls him (Full only). Nothing else
    /// takes clicks, so the tiles work as usual.
    @ViewBuilder
    private func tapAreas(_ layout: Layout, now: Date) -> some View {
        if let visit {
            if let santa = santa(in: visit, pixel: layout.pixel, now: now) {
                Color.clear
                    .contentShape(Rectangle())
                    .frame(width: santa.rect.width, height: santa.rect.height)
                    .offset(x: santa.rect.minX, y: santa.rect.minY + headroom)
                    .onTapGesture {
                        jumpAt = Date()
                        hoHoAt = Date()
                    }
            }
        } else if let placement = layout.placement, layout.plan != nil, level.includes(.tree), scene.motionAllowed {
            let size = CGSize(width: CGFloat(ChristmasSprites.tree.width) * layout.pixel + 8,
                              height: CGFloat(ChristmasSprites.tree.height) * layout.pixel + 4)
            Color.clear
                .contentShape(Rectangle())
                .frame(width: size.width, height: size.height)
                .offset(x: placement.anchorX - 4, y: ground - size.height + 2 + headroom)
                .onTapGesture { visitRequest += 1 }
        }
    }

    /// Santa's frame, sprite, lift and opacity at `now`, or nil when he isn't on screen.
    private func santa(in visit: (start: Date, plan: VisitPlan), pixel p: CGFloat,
                       now: Date) -> (rect: CGRect, sprite: PixelSprite, lift: CGFloat, opacity: Double)? {
        guard let pose = visit.plan.pose(at: now.timeIntervalSince(visit.start)) else { return nil }
        let sprite: PixelSprite
        switch pose.action {
        case .moving(let step): sprite = step == 0 ? ChristmasSprites.walkA : ChristmasSprites.walkB
        case .pausing: sprite = ChristmasSprites.crouch
        case .greeting(let frame): sprite = frame == 0 ? ChristmasSprites.waveA : ChristmasSprites.waveB
        }
        var lift = pose.lift
        if let jumpAt {
            let since = now.timeIntervalSince(jumpAt)
            if since >= 0 && since < 0.42 { lift += CGFloat(sin(.pi * since / 0.42)) * 9 }
        }
        let height = CGFloat(sprite.height) * p
        let rect = CGRect(x: pose.x, y: -1.5 - lift - height, width: CGFloat(sprite.width) * p, height: height)
        return (rect, sprite, lift, pose.opacity)
    }

    // MARK: Glints

    private func drawGlints(_ cap: ChristmasCap, t: Double, in context: GraphicsContext) {
        for glint in cap.glints {
            let a = pow(max(0, sin(t * glint.speed * 2 + glint.phase)), 10)
            guard a >= 0.03 else { continue }
            let point = cap.points[glint.index]
            let x = point.x, y = point.base - point.up * 0.55
            let color = Color(red: 150 / 255, green: 205 / 255, blue: 1).opacity(a)
            context.fill(Path(CGRect(x: x - 1.6, y: y - 0.3, width: 3.2, height: 0.6)), with: .color(color))
            context.fill(Path(CGRect(x: x - 0.3, y: y - 1.6, width: 0.6, height: 3.2)), with: .color(color))
        }
    }

    // MARK: Tree, gifts and snowman

    /// Gifts around the tree, as offsets from its left edge in 1.25 pt sprite pixels (the fifth
    /// sits on top of the first), with box and ribbon colours.
    private static let giftSlots: [(x: CGFloat, up: CGFloat, box: UInt32, ribbon: UInt32)] = [
        (-14, 0, 0xE23A44, 0xFFCC3D), (17, 0, 0x35A862, 0xFFFFFF), (-23, 0, 0x58B8FF, 0xFFFFFF),
        (26, 0, 0xB46BFF, 0xFFCC3D), (-13, 7.5, 0xFFCC3D, 0xE23A44),
    ]
    private static let ornaments: [UInt32] = [0xFF4D5A, 0xFFD24A, 0x5CC0FF, 0xFF8AD8]

    private func drawTree(_ placement: DecorationScenePlacement, pixel p: CGFloat, now: Date, t: Double,
                          in context: GraphicsContext) {
        let tree = ChristmasSprites.tree, x = placement.anchorX
        let y = ground - CGFloat(tree.height) * p
        let star = CGPoint(x: x + 6.5 * p, y: y + 1.5 * p)
        let glow = 0.45 + 0.25 * sin(t * 2.2)
        context.fill(Path(ellipseIn: CGRect(x: star.x - 8, y: star.y - 8, width: 16, height: 16)),
                     with: .radialGradient(Gradient(colors: [PixelArt.rgb(0xFFD250).opacity(glow), .clear]),
                                           center: star, startRadius: 0, endRadius: 8))
        context.draw(tree, at: CGPoint(x: x, y: y), pixel: ChristmasSprites.pixel, displayScale: displayScale, palette: ChristmasSprites.palette) { character, k in
            guard character == "O" else { return nil }
            return PixelArt.rgb(Self.ornaments[k % Self.ornaments.count]).opacity(0.55 + 0.45 * sin(t * 3 + Double(k) * 1.9))
        }

        // Gifts stay on the tree's tile, even a narrow one.
        let gifts = scene.treats(for: .christmas)
        let gift = ChristmasSprites.gift
        let giftWidth = CGFloat(gift.width) * p
        let scale = p / ChristmasSprites.pixel
        for index in 0..<min(gifts.count, Self.giftSlots.count) {
            let slot = Self.giftSlots[index]
            var drop: CGFloat = 0
            if index == gifts.count - 1, let added = gifts.addedAt, now.timeIntervalSince(added) < 0.5 {
                let u = now.timeIntervalSince(added) / 0.5
                drop = -CGFloat((1 - u) * 10 * abs(cos(u * .pi * 1.5)))
            }
            let giftX = min(max(x + slot.x * scale, placement.anchorTile.minX + 1), placement.anchorTile.maxX - 1 - giftWidth)
            let origin = CGPoint(x: giftX, y: ground - slot.up * scale - CGFloat(gift.height) * p + drop)
            context.draw(gift, at: origin, pixel: ChristmasSprites.pixel, displayScale: displayScale, palette: ChristmasSprites.palette,
                         colors: ["Q": PixelArt.rgb(slot.box), "Y": PixelArt.rgb(slot.ribbon)])
        }
    }

    private func drawSnowman(at x: CGFloat, pixel p: CGFloat, t: Double, in context: GraphicsContext) {
        let snowman = ChristmasSprites.snowman
        let blinking = t.truncatingRemainder(dividingBy: 4.2) < 0.14
        context.draw(snowman, at: CGPoint(x: x, y: ground - CGFloat(snowman.height) * p),
                     pixel: ChristmasSprites.pixel, displayScale: displayScale, palette: ChristmasSprites.palette, colors: blinking ? ["E": .white] : [:])
    }
}

/// The snow caps, in their own canvas: they grow in over about a second as Home appears, then
/// stop redrawing.
private struct ChristmasSnowCaps: View {
    let caps: [ChristmasCap]
    let appeared: Date
    let animates: Bool

    @State private var settled = false

    var body: some View {
        TimelineView(.decorationBeat(paused: settled || !animates)) { context in
            Canvas { canvas, _ in
                canvas.translateBy(x: 0, y: headroom)
                let progress = min(1, max(0, (context.date.timeIntervalSince(appeared) - 0.15) / 1.1))
                let grow = settled || !animates ? 1 : CGFloat(1 - pow(1 - progress, 3))
                for cap in caps { draw(cap, grow: grow, in: canvas) }
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1.3))
            settled = true
        }
    }

    private func draw(_ cap: ChristmasCap, grow: CGFloat, in context: GraphicsContext) {
        let top = cap.points.map { CGPoint(x: $0.x, y: $0.base - $0.up * grow) }
        let bottom = cap.points.reversed().map { CGPoint(x: $0.x, y: $0.base + max(0.3, $0.down * grow)) }
        var path = Path()
        path.addSmoothCurve(through: top, startingNewSubpath: true)
        path.addSmoothCurve(through: bottom, startingNewSubpath: false)
        path.closeSubpath()
        let edge = cap.tile.minY
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.35), radius: 2, y: 0.8))
            layer.fill(path, with: .linearGradient(Gradient(colors: [.white, PixelArt.rgb(0xD6E6F4)]),
                                                   startPoint: CGPoint(x: 0, y: edge - 6), endPoint: CGPoint(x: 0, y: edge + 5)))
        }
    }
}
