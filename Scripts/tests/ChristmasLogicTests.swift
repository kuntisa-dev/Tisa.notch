//
//  ChristmasLogicTests.swift
//  Tisa Dynamic Island
//
//  Checks the Christmas decorations' rules: the season dates, what each level includes,
//  where the tree and snowman stand, Santa's walk, the goodbye wave, the sleigh's path and
//  the cooldowns. Run with Scripts/test-decorations.sh.
//

import CoreGraphics
import Foundation

enum ChristmasLogicTests {
    static func run() {
        automaticSeasonBoundaries()
        levelsAddUp()
        placement()
        visitTimeline()
        goodbyeWave()
        sleigh()
        visitCooldown()
        pixelSprites()
        cardsOnOtherTabs()
        snowCaps()
        iciclesAndDrift()
    }

    static func automaticSeasonBoundaries() {
        check(DecorationMode.automatic.isShowing(.christmas, on: day(2026, 12, 1)), "1 Dec shows")
        check(DecorationMode.automatic.isShowing(.christmas, on: day(2027, 1, 6)), "6 Jan shows")
        check(!DecorationMode.automatic.isShowing(.christmas, on: day(2026, 11, 30)), "30 Nov hidden")
        check(!DecorationMode.automatic.isShowing(.christmas, on: day(2027, 1, 7)), "7 Jan hidden")
    }

    static func levelsAddUp() {
        check(ChristmasLevel.cozy.includes(.fallingSnow) && !ChristmasLevel.cozy.includes(.tileSnow), "cozy")
        check(ChristmasLevel.festive.includes(.icicles) && !ChristmasLevel.festive.includes(.santaVisit), "festive")
        check(ChristmasPiece.allCases.allSatisfy { ChristmasLevel.full.includes($0) }, "full has everything")
        check(ChristmasLevel.full.shows(.sleigh, in: .christmas) && !ChristmasLevel.festive.shows(.sleigh, in: .christmas), "level gates pieces")
        check(!ChristmasLevel.full.shows(.lights, in: SeasonModes(christmas: .off, halloween: .automatic, khmerNewYear: .automatic).current(on: day(2026, 12, 10))),
              "off shows nothing")
        check(!ChristmasLevel.full.shows(.lights, in: .halloween), "nothing while Halloween shows")
        check(!ChristmasLevel.full.shows(.tabHat, in: SeasonModes(christmas: .automatic, halloween: .automatic, khmerNewYear: .automatic).current(on: day(2027, 1, 7))),
              "automatic hides the hat after 6 Jan")
    }

    static func placement() {
        // The prototype's layout: a 572-wide grid under a 185-wide camera.
        let tiles = [CGRect(x: 0, y: 0, width: 180, height: 138), CGRect(x: 188, y: 0, width: 186, height: 66),
                     CGRect(x: 188, y: 74, width: 186, height: 64), CGRect(x: 382, y: 0, width: 90, height: 138),
                     CGRect(x: 480, y: 0, width: 92, height: 138)]
        let p = DecorationPlacement.scene(tiles: tiles, gridWidth: 572, cameraWidth: 185, anchorWidth: 16.25, companionWidth: 13.75)!
        check(abs(p.anchorX - (386 + 82 * 0.35 - 8.125)) < 0.01, "tree on first tile right of camera")
        check(p.companionX == 486, "snowman on rightmost tile")
        check(p.anchorTile == tiles[3], "tree remembers its tile, for the gifts")

        let wide = [CGRect(x: 0, y: 0, width: 572, height: 138)]
        let w = DecorationPlacement.scene(tiles: wide, gridWidth: 572, cameraWidth: 185, anchorWidth: 16.25, companionWidth: 13.75)!
        check(w.anchorX >= 286 + 92.5 && w.companionX != nil, "one wide tile holds tree and snowman, right of the camera")

        let narrow = [CGRect(x: 0, y: 0, width: 200, height: 138), CGRect(x: 208, y: 0, width: 70, height: 138)]
        let n = DecorationPlacement.scene(tiles: narrow, gridWidth: 278, cameraWidth: 100, anchorWidth: 16.25, companionWidth: 13.75)!
        check(n.companionX == nil, "too narrow for both")

        // Real Home grids (8 pt gaps): Standard is 578 wide in 5 columns, Large 658 in 6; the
        // camera is 189 wide; sprites are 1.5 pt per pixel on a 2× screen.
        let cell5 = (578.0 - 32) / 5, cell6 = (658.0 - 40) / 6
        let camera5: ClosedRange<CGFloat> = (289 - 94.5)...(289 + 94.5), camera6: ClosedRange<CGFloat> = (329 - 94.5)...(329 + 94.5)
        let leftOnly = (0..<3).map { CGRect(x: CGFloat($0) * (cell5 + 8), y: 0, width: cell5, height: 138) }
        let lp = DecorationPlacement.scene(tiles: leftOnly, gridWidth: 578, cameraWidth: 189, anchorWidth: 19.5, companionWidth: 16.5)!
        check(!overlaps(lp.anchorX, 19.5, camera5), "everything on the left: tree clear of the camera")
        check(lp.companionX.map { !overlaps($0, 16.5, camera5) } ?? true, "everything on the left: snowman clear of the camera")

        let xl = [CGRect(x: 0, y: 0, width: 4 * cell6 + 24, height: 138)]
        let xp = DecorationPlacement.scene(tiles: xl, gridWidth: 658, cameraWidth: 189, anchorWidth: 19.5, companionWidth: 16.5)!
        check(!overlaps(xp.anchorX, 19.5, camera6), "Large, one Extra Large tile: tree clear of the camera")
        check(xp.companionX.map { !overlaps($0, 16.5, camera6) } ?? true, "Large, one Extra Large tile: snowman clear of the camera")

        // The owner's layout on Standard, with the pencil and gear taking the last 49 pt.
        let mine = [CGRect(x: 0, y: 0, width: 2 * cell5 + 8, height: 138), CGRect(x: 2 * (cell5 + 8), y: 0, width: 2 * cell5 + 8, height: 66),
                    CGRect(x: 2 * (cell5 + 8), y: 74, width: 2 * cell5 + 8, height: 64), CGRect(x: 4 * (cell5 + 8), y: 0, width: cell5, height: 138)]
        let mp = DecorationPlacement.scene(tiles: mine, gridWidth: 578, cameraWidth: 189, trailingReserve: 49, anchorWidth: 19.5, companionWidth: 16.5)!
        check(!overlaps(mp.anchorX, 19.5, camera5), "owner's layout: tree clear of the camera")
        check(mp.companionX != nil && mp.companionX! + 16.5 <= 578 - 49, "owner's layout: snowman clear of the header buttons")
        let mplan = VisitPlan.santa(tiles: mine, gridWidth: 578, placement: mp, anchorWidth: 19.5, spriteWidth: 24)
        let santaRight: CGFloat = mplan.stopX + 24
        let buttonsLeft: CGFloat = 578 - 49
        check(!overlaps(mplan.stopX, 24, camera5) && santaRight <= buttonsLeft, "owner's layout: Santa waves clear of camera and buttons")
        let snowmanLeft: CGFloat = mp.companionX ?? .infinity
        check(santaRight <= snowmanLeft - 2 + 0.01, "owner's layout: Santa doesn't stand on the snowman")

        let lplan = VisitPlan.santa(tiles: leftOnly, gridWidth: 578, placement: lp, anchorWidth: 19.5, spriteWidth: 24)
        check(!overlaps(lplan.stopX, 24, camera5), "everything on the left: Santa waves clear of the camera")
        check(lplan.enterX + 24 <= leftOnly[2].maxX + 0.01, "no tile at the right edge: Santa starts on the rightmost tile, not in the air")
        check(lplan.pose(at: 0)!.opacity == 0 && lplan.pose(at: 0.3)!.opacity == 1, "...and fades in there")

        let s: CGFloat = 652.0 / 572.0
        let big = tiles.map { CGRect(x: $0.minX * s, y: $0.minY * s, width: $0.width * s, height: $0.height * s) }
        let l = DecorationPlacement.scene(tiles: big, gridWidth: 652, cameraWidth: 185, anchorWidth: 16.25, companionWidth: 13.75)!
        check(l.anchorX > big[3].minX && l.anchorX < big[3].maxX, "large grid: tree on the fourth tile")

        check(DecorationPlacement.scene(tiles: [], gridWidth: 572, cameraWidth: 185, anchorWidth: 16.25, companionWidth: 13.75) == nil,
              "no tiles, no scene")
    }

    static func visitTimeline() {
        let plan = VisitPlan(enterX: 586, stopX: 450, gaps: [374...382, 472...480], spriteWidth: 20, speed: 34, stepPeriod: 0.16)
        check(plan.pose(at: -0.1) == nil && plan.pose(at: plan.duration + 0.1) == nil, "only during the visit")
        check(plan.pose(at: 0)!.x == 586, "enters at enterX")
        check(plan.pose(at: plan.walkDuration + 0.4)!.action == .pausing, "crouches")
        check(abs(plan.treatTime - (plan.walkDuration + 0.45)) < 1e-9, "gift time")
        if case .greeting = plan.pose(at: plan.walkDuration + 1.5)!.action {} else { check(false, "waves") }
        check(plan.pose(at: (586 - 466) / 34)!.lift > 6, "hops the gap at 472…480 (centre over 476)")

        let tiles = [CGRect(x: 0, y: 0, width: 180, height: 138), CGRect(x: 188, y: 0, width: 186, height: 66),
                     CGRect(x: 188, y: 74, width: 186, height: 64), CGRect(x: 382, y: 0, width: 90, height: 138),
                     CGRect(x: 480, y: 0, width: 92, height: 138)]
        let placement = DecorationPlacement.scene(tiles: tiles, gridWidth: 572, cameraWidth: 185, anchorWidth: 19.5, companionWidth: 16.5)!
        let home = VisitPlan.santa(tiles: tiles, gridWidth: 572, placement: placement, anchorWidth: 19.5, spriteWidth: 24)
        check(home.enterX == 586 && abs(home.stopX - (placement.anchorX + 19.5 + 22)) < 0.01, "enters past the right edge, stops right of the tree")
        check(home.pose(at: 0)!.opacity == 1, "no fade when he comes in from behind the notch's side")
        check(home.gaps == [180...188, 374...382, 472...480], "gaps between top-row tiles only")
    }

    static func goodbyeWave() {
        check(GoodbyeWave.pose(at: 1.5)!.reveal == 1 && GoodbyeWave.pose(at: 3.3) == nil, "wave holds then ends")
    }

    static func sleigh() {
        check(SkyFlight.sleigh.origin(at: 0, across: 640)!.x == -70 && SkyFlight.sleigh.origin(at: 7.1, across: 640) == nil, "sleigh path")
    }

    static func pixelSprites() {
        let s = PixelSprite(["ab", "a"])
        check(s.width == 2 && s.height == 2 && s.rows[1] == "a.", "pads short rows with dots")
        let r = PixelSprite(["RR.WW"]).runs(in: 0)
        check(r.count == 2 && r[0].start == 0 && r[0].length == 2 && r[1].character == "W" && r[1].start == 3,
              "runs group colours and skip dots")
        check(PixelSprite(["...."]).patched([(row: 0, column: 1, character: "M")]).rows[0] == ".M..", "patch one pixel")
        check(PixelSprite(["R"]).outlined(with: "K").rows == ["KKK", "KRK", "KKK"], "outline wraps every pixel")
        check(PixelSprite([".R", "R."]).outlined(with: "K").rows == [".KKK", "KKRK", "KRKK", "KKK."], "outline follows the shape")
    }

    static func cardsOnOtherTabs() {
        let outer = CGRect(x: 0, y: 6, width: 300, height: 140), inner = CGRect(x: 20, y: 40, width: 100, height: 60)
        let beside = CGRect(x: 308, y: 6, width: 120, height: 140)
        check(DecorationPlacement.outerCards([outer, inner, beside]) == [outer, beside], "cards inside other cards are skipped")
        let shifted = DecorationPlacement.alignedToTop([outer, beside])
        check(shifted.top == 6 && shifted.cards.allSatisfy { $0.minY == 0 }, "cards are measured from the top row's edge")
    }

    static func snowCaps() {
        let tile = CGRect(x: 100, y: 0, width: 180, height: 138)
        let cap = SnowCap.points(for: tile, cornerRadius: 16)
        check(cap.count >= 12, "enough points for a bumpy edge")
        check(cap.map(\.x) == SnowCap.points(for: tile, cornerRadius: 16).map(\.x)
              && cap.map(\.up) == SnowCap.points(for: tile, cornerRadius: 16).map(\.up), "same tile, same cap")
        check(cap.allSatisfy { $0.x >= tile.minX - 1 && $0.x <= tile.maxX + 1 }, "cap stays over its tile")
        check(cap.allSatisfy { $0.up >= 0 && $0.up <= 4.4 && $0.down >= 0.5 }, "cap heights")
        check(cap.allSatisfy { $0.base >= tile.minY && $0.base <= tile.minY + 16 * 0.55 + 0.001 }, "cap dips over the corners")
        check(cap.first!.up < 0.01 && cap.last!.up < 0.01, "cap tapers to nothing at the ends")
        let small = SnowCap.points(for: CGRect(x: 0, y: 0, width: 92, height: 30), cornerRadius: 10)
        check(small.allSatisfy { $0.up <= 4.4 * 0.75 + 0.001 }, "thinner cap on short tiles")
        check(SnowCap.glints(for: tile, pointCount: cap.count).allSatisfy { $0.index > 0 && $0.index < cap.count - 1 },
              "glints sit on the cap")
        let upper = CGRect(x: 0, y: 0, width: 186, height: 66), lower = CGRect(x: 0, y: 74, width: 186, height: 64)
        check(SnowCap.points(for: upper, cornerRadius: 16).map(\.up) != SnowCap.points(for: lower, cornerRadius: 16).map(\.up),
              "stacked tiles of the same width get different snow")
    }

    static func iciclesAndDrift() {
        let icicles = Icicles.layout
        check(icicles.count == 15, "15 icicles")
        check(icicles.allSatisfy { $0.u > 0 && $0.u < 1 && $0.length >= 2.5 && $0.length <= 8.5 * 1.3
                && $0.width >= 1.4 && $0.width <= 2.6 }, "icicle sizes")
        check(SnowDrift.height(at: 0.06) > SnowDrift.height(at: 0.5) + 2, "drift piles up near the corners")
        check((0...100).allSatisfy { SnowDrift.height(at: Double($0) / 100) >= 3 }, "drift never thinner than 3 pt")
    }

    static func visitCooldown() {
        let now = Date()
        check(DecorationTiming.isDue(last: nil, now: now, cooldown: 120), "first visit due")
        check(!DecorationTiming.isDue(last: now.addingTimeInterval(-119), now: now, cooldown: 120), "too soon")
        check(DecorationTiming.isDue(last: now.addingTimeInterval(-120), now: now, cooldown: 120), "due at 2 min")
    }
}
