//
//  KhmerNewYearHomeLayer.swift
//  TisaDynamicIsland
//
//  Khmer New Year over a tab's cards: colourful flags along the top of each card, a little
//  pagoda with sand stupas and a sugar palm where they can be seen (clear of the camera and the
//  header's buttons), and the children's visit: a boy and a girl walk in, add a sand stupa, play
//  Chol Chhoung, wish everyone "សួស្តីឆ្នាំថ្មី!" and walk out. Everything follows the real card
//  frames, so it fits any layout and the Large notch. SeasonalCardsOverlay.swift decides when it
//  shows.
//
//  Power: it only exists while a tab shows in the open notch. The flags stop redrawing once
//  they've dropped in; with Reduce Motion or Low Power Mode everything stays still and the
//  children leave.
//

import Defaults
import SwiftUI

/// Room above the cards for the pagoda, the children (jumping, with a bubble) and the kite, and past their
/// right edge for the children walking in.
private let headroom: CGFloat = 56
private let sideroom: CGFloat = 70
/// Sprites stand just on the cards' top edge.
private let ground: CGFloat = -0.5

struct KhmerNewYearHomeLayer: View {
    let tiles: [CGRect]
    let gridSize: CGSize
    let cameraWidth: CGFloat
    /// How much of the cards' right end sits under the header's buttons.
    let trailingReserve: CGFloat

    @Default(.khmerNewYearLevel) private var level
    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var displayScale
    /// When the tab appeared; the flags drop in from then.
    @State private var appeared = Date()
    /// This notch's visit: when it started, the children's route and how far right of the girl
    /// the boy walks.
    @State private var visit: Visit?
    /// Bumped by a click on the pagoda, to start a visit at once.
    @State private var visitRequest = 0
    /// A click on a child: when, and which one (true for the girl).
    @State private var cheer: (at: Date, girl: Bool)?

    private struct Visit {
        let start: Date
        let plan: VisitPlan
        let boyOffset: CGFloat
    }

    private struct Layout {
        let pixel: CGFloat
        let kidWidth: CGFloat
        let placement: DecorationScenePlacement?
        let route: (plan: VisitPlan, boyOffset: CGFloat)?
    }

    private func layout() -> Layout {
        let p = PixelArt.snapped(KhmerNewYearSprites.pixel, displayScale: displayScale)
        let pagodaWidth = CGFloat(KhmerNewYearSprites.pagoda.width) * p
        let kidWidth = CGFloat(KhmerNewYearSprites.girlA.width) * p
        let placement = DecorationPlacement.scene(
            tiles: tiles, gridWidth: gridSize.width, cameraWidth: cameraWidth, trailingReserve: trailingReserve,
            anchorWidth: pagodaWidth, companionWidth: CGFloat(KhmerNewYearSprites.palmA.width) * p)
        let route = placement.flatMap { placement in
            level.includes(.childrenVisit)
                ? ChildrenVisit.route(tiles: tiles, gridWidth: gridSize.width, placement: placement, anchorWidth: pagodaWidth,
                                      kidWidth: kidWidth)
                : nil
        }
        return Layout(pixel: p, kidWidth: kidWidth, placement: placement, route: route)
    }

    var body: some View {
        let layout = layout()
        ZStack(alignment: .topLeading) {
            KhmerFlags(tiles: tiles, appeared: appeared, animates: scene.motionAllowed)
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
        .task(id: visitRequest) { await runVisit(layout.route, immediate: visitRequest > 0) }
        .onChange(of: scene.motionAllowed) { _, allowed in
            if !allowed { visit = nil }
        }
    }

    /// The children arrive a moment after the tab appears (or at once when the pagoda is
    /// clicked), add a sand stupa, play, and go. Cancelled with the view.
    private func runVisit(_ route: (plan: VisitPlan, boyOffset: CGFloat)?, immediate: Bool) async {
        guard let route else { return }
        let plan = route.plan
        if !immediate { try? await Task.sleep(for: .seconds(0.9)) }
        guard !Task.isCancelled, scene.claimVisit(ignoringCooldown: immediate) else { return }
        let start = Date()
        visit = Visit(start: start, plan: plan, boyOffset: route.boyOffset)
        try? await Task.sleep(for: .seconds(plan.treatTime))
        guard !Task.isCancelled, visit?.start == start else { return }
        scene.addTreat(for: .khmerNewYear)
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
            if level.includes(.pagoda) { drawPagoda(placement, pixel: layout.pixel, now: now, t: t, in: context) }
            if level.includes(.palm), let x = placement.companionX { drawPalm(at: x, pixel: layout.pixel, t: t, in: context) }
            if let visit, let kids = children(in: visit, layout: layout, now: now) {
                var kidsContext = context
                kidsContext.opacity = kids.opacity
                for kid in [kids.girl, kids.boy] {
                    kidsContext.fill(Path(ellipseIn: CGRect(x: kid.rect.midX - kid.rect.width * 0.34, y: -2.2,
                                                            width: kid.rect.width * 0.68, height: 2.4)),
                                     with: .color(Color(red: 40 / 255, green: 20 / 255, blue: 10 / 255)
                                        .opacity(0.24 * max(0, 1 - kid.lift / 14))))
                    kidsContext.draw(kid.sprite, at: kid.rect.origin, pixel: KhmerNewYearSprites.pixel, displayScale: displayScale,
                                     palette: KhmerNewYearSprites.palette)
                }
                if let ball = kids.ball { drawChhoung(at: ball.point, flyingRight: ball.flyingRight, in: kidsContext) }
                // Level with their heads, like Santa's, so it stays well below the top of the screen:
                // the greeting beside the pair, a cheer on the clicked child's outer side.
                if let bubble = bubble(for: visit, now: now) {
                    let speakers = bubble.girl.map { $0 ? kids.girl.rect : kids.boy.rect } ?? kids.girl.rect.union(kids.boy.rect)
                    kidsContext.drawSpeechBubble(bubble.text, beside: speakers, onLeft: bubble.girl ?? true, opacity: bubble.opacity,
                                                 within: placement.span)
                }
            }
        }
    }

    /// "ជយោ!" over a clicked child for a moment, or "សួស្តីឆ្នាំថ្មី!" over both while they wave;
    /// `girl` is nil for both.
    private func bubble(for visit: Visit, now: Date) -> (text: String, opacity: Double, girl: Bool?)? {
        func fade(_ since: TimeInterval, _ duration: TimeInterval) -> Double? {
            since >= 0 && since <= duration ? min(1, since / 0.15, (duration - since) / 0.25) : nil
        }
        if let cheer, let opacity = fade(now.timeIntervalSince(cheer.at), 1.3) { return (ChildrenVisit.cheer, opacity, cheer.girl) }
        let since = now.timeIntervalSince(visit.start) - visit.plan.walkDuration - ChildrenVisit.greetingStart
        return fade(since, ChildrenVisit.stay - ChildrenVisit.greetingStart).map { (ChildrenVisit.greeting, $0, nil) }
    }

    /// Clicking a child makes them jump and cheer; clicking the pagoda calls them (Full only).
    /// Nothing else takes clicks, so the cards work as usual.
    @ViewBuilder
    private func tapAreas(_ layout: Layout, now: Date) -> some View {
        if let visit {
            if let kids = children(in: visit, layout: layout, now: now) {
                ForEach([true, false], id: \.self) { girl in
                    let rect = girl ? kids.girl.rect : kids.boy.rect
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY + headroom)
                        .onTapGesture { cheer = (Date(), girl) }
                }
            }
        } else if let placement = layout.placement, layout.route != nil, level.includes(.pagoda), scene.motionAllowed {
            let size = CGSize(width: CGFloat(KhmerNewYearSprites.pagoda.width) * layout.pixel + 8,
                              height: CGFloat(KhmerNewYearSprites.pagoda.height) * layout.pixel + 4)
            Color.clear
                .contentShape(Rectangle())
                .frame(width: size.width, height: size.height)
                .offset(x: placement.anchorX - 4, y: ground - size.height + 2 + headroom)
                .onTapGesture { visitRequest += 1 }
        }
    }

    private struct Child {
        let rect: CGRect
        let sprite: PixelSprite
        let lift: CGFloat
    }

    /// Both children and the chhoung at `now`, or nil when they aren't on screen.
    private func children(in visit: Visit, layout: Layout,
                          now: Date) -> (girl: Child, boy: Child, ball: (point: CGPoint, flyingRight: Bool)?, opacity: Double)? {
        let elapsed = now.timeIntervalSince(visit.start)
        let plan = visit.plan
        guard let pose = plan.pose(at: elapsed) else { return nil }
        let since = elapsed - plan.walkDuration
        let girlSprite: PixelSprite, boySprite: PixelSprite
        var moving = false
        switch pose.action {
        case .moving(let step):
            moving = true
            girlSprite = step == 0 ? KhmerNewYearSprites.girlA : KhmerNewYearSprites.girlB
            boySprite = step == 0 ? KhmerNewYearSprites.boyB : KhmerNewYearSprites.boyA
        case .pausing:
            girlSprite = KhmerNewYearSprites.girlCrouch
            boySprite = KhmerNewYearSprites.boyStand
        case .greeting:
            girlSprite = ChholChhoung.armsUp(girl: true, at: since) ? KhmerNewYearSprites.girlUp : KhmerNewYearSprites.girlStand
            boySprite = ChholChhoung.armsUp(girl: false, at: since) ? KhmerNewYearSprites.boyUp : KhmerNewYearSprites.boyStand
        }
        func child(_ sprite: PixelSprite, x: CGFloat, girl: Bool) -> Child {
            var lift = moving ? plan.lift(atCentre: x + layout.kidWidth / 2) : 0
            if let cheer, cheer.girl == girl {
                let since = now.timeIntervalSince(cheer.at)
                if since >= 0 && since < 0.42 { lift += CGFloat(sin(.pi * since / 0.42)) * 9 }
            }
            let height = CGFloat(sprite.height) * layout.pixel
            return Child(rect: CGRect(x: x, y: -1.5 - lift - height, width: CGFloat(sprite.width) * layout.pixel, height: height),
                         sprite: sprite, lift: lift)
        }
        let girl = child(girlSprite, x: pose.x, girl: true)
        let boy = child(boySprite, x: pose.x + visit.boyOffset, girl: false)
        var ball: (point: CGPoint, flyingRight: Bool)?
        if let toss = ChholChhoung.toss(at: since) {
            let p = layout.pixel
            let girlHand = CGPoint(x: girl.rect.minX + 10.5 * p, y: girl.rect.minY + 4 * p)
            let boyHand = CGPoint(x: boy.rect.minX + 1.5 * p, y: boy.rect.minY + 4 * p)
            let (from, to) = toss.fromGirl ? (girlHand, boyHand) : (boyHand, girlHand)
            let u = CGFloat(toss.progress)
            ball = (CGPoint(x: from.x + (to.x - from.x) * u,
                            y: from.y + (to.y - from.y) * u - CGFloat(ChholChhoung.height(progress: toss.progress))), toss.fromGirl)
        }
        return (girl, boy, ball, pose.opacity)
    }

    /// The chhoung: a red knotted ball with gold and green tails streaming behind it.
    private func drawChhoung(at point: CGPoint, flyingRight: Bool, in context: GraphicsContext) {
        let back: CGFloat = flyingRight ? -1 : 1
        for (color, end) in [(PixelArt.rgb(0xF2C14E), CGPoint(x: back * 4, y: 1.5)), (PixelArt.rgb(0x3FAE6A), CGPoint(x: back * 3.5, y: -1.2))] {
            var tail = Path()
            tail.move(to: point)
            tail.addLine(to: CGPoint(x: point.x + end.x, y: point.y + end.y))
            context.stroke(tail, with: .color(color), lineWidth: 0.8)
        }
        context.fill(Path(ellipseIn: CGRect(x: point.x - 2.2, y: point.y - 2.2, width: 4.4, height: 4.4)), with: .color(PixelArt.rgb(0xD8323C)))
        context.fill(Path(CGRect(x: point.x - 1, y: point.y - 1.2, width: 0.9, height: 0.9)), with: .color(.white.opacity(0.85)))
    }

    // MARK: Pagoda, stupas and palm

    /// Sand stupas around the pagoda, as offsets from its left edge in 1.25 pt sprite pixels,
    /// with each one's little flag.
    private static let stupaSlots: [(x: CGFloat, flag: UInt32)] = [
        (-8, 0x8C1C3A), (23, 0x6B3FA0), (-15, 0x3FAE6A), (30, 0x5CC0F0), (-22, 0xF2C14E),
    ]

    private func drawPagoda(_ placement: DecorationScenePlacement, pixel p: CGFloat, now: Date, t: Double,
                            in context: GraphicsContext) {
        let pagoda = KhmerNewYearSprites.pagoda, x = placement.anchorX
        let y = ground - CGFloat(pagoda.height) * p
        let spire = CGPoint(x: x + 8.5 * p, y: y + 2)
        let gold = Color(red: 1, green: 214 / 255, blue: 110 / 255)
        context.fill(Path(ellipseIn: CGRect(x: spire.x - 10, y: spire.y - 10, width: 20, height: 20)),
                     with: .radialGradient(Gradient(colors: [gold.opacity(0.4 + 0.2 * sin(t * 2)), gold.opacity(0)]),
                                           center: spire, startRadius: 0, endRadius: 10))
        context.draw(pagoda, at: CGPoint(x: x, y: y), pixel: KhmerNewYearSprites.pixel, displayScale: displayScale,
                     palette: KhmerNewYearSprites.palette) { character, k in
            guard character == "Y" else { return nil }
            return Color(red: 1, green: (200 + 30 * sin(t * 2.5 + Double(k) * 1.3)) / 255, blue: 80 / 255)
        }

        // Stupas stay on the pagoda's card, even a narrow one.
        let stupas = scene.treats(for: .khmerNewYear)
        let stupa = KhmerNewYearSprites.stupa
        let stupaWidth = CGFloat(stupa.width) * p
        let scale = p / KhmerNewYearSprites.pixel
        for index in 0..<min(stupas.count, Self.stupaSlots.count) {
            let slot = Self.stupaSlots[index]
            var drop: CGFloat = 0
            if index == stupas.count - 1, let added = stupas.addedAt, now.timeIntervalSince(added) < 0.5 {
                let u = now.timeIntervalSince(added) / 0.5
                drop = -CGFloat((1 - u) * 8 * abs(cos(u * .pi * 1.5)))
            }
            let stupaX = min(max(x + slot.x * scale, placement.anchorTile.minX + 1), placement.anchorTile.maxX - 1 - stupaWidth)
            context.draw(stupa, at: CGPoint(x: stupaX, y: ground - CGFloat(stupa.height) * p + drop), pixel: KhmerNewYearSprites.pixel,
                         displayScale: displayScale, palette: KhmerNewYearSprites.palette, colors: ["F": PixelArt.rgb(slot.flag)])
        }
    }

    private func drawPalm(at x: CGFloat, pixel p: CGFloat, t: Double, in context: GraphicsContext) {
        let palm = Int(t / 1.4) % 2 == 0 ? KhmerNewYearSprites.palmA : KhmerNewYearSprites.palmB
        context.draw(palm, at: CGPoint(x: x, y: ground - CGFloat(palm.height) * p), pixel: KhmerNewYearSprites.pixel,
                     displayScale: displayScale, palette: KhmerNewYearSprites.palette)
    }
}

/// The flags, in their own canvas: a string along the top of each card, the flags dropping in
/// over about a second as the tab appears, then no more redrawing.
private struct KhmerFlags: View {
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
                    canvas.drawBunting(left: tile.minX + 7, right: tile.maxX - 7, y: tile.minY + 1.2, sag: 1.3, span: 30,
                                       flagWidth: 4.6, flagHeight: 5.2, grow: grow, colorOffset: index * 2)
                }
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1.3))
            settled = true
        }
    }
}
