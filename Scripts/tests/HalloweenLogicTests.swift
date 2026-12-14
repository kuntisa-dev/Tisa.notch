//
//  HalloweenLogicTests.swift
//  Tisa Dynamic Island
//
//  Checks the Halloween decorations' rules: the season dates, what each level includes, the
//  ghost's float, the spider drop, the witch's path, the cobwebs, leaves, fog and the light
//  colours. Run with Scripts/test-decorations.sh.
//

import CoreGraphics
import Foundation

enum HalloweenLogicTests {
    static func run() {
        halloweenSeason()
        halloweenLevels()
        ghostVisit()
        spiderDrop()
        witchPath()
        cobwebs()
        leavesAndFog()
        lightColours()
    }

    static func halloweenSeason() {
        check(DecorationMode.automatic.isShowing(.halloween, on: day(2026, 10, 24)), "24 Oct shows")
        check(DecorationMode.automatic.isShowing(.halloween, on: day(2026, 11, 1)), "1 Nov shows")
        check(!DecorationMode.automatic.isShowing(.halloween, on: day(2026, 10, 23)), "23 Oct hidden")
        check(!DecorationMode.automatic.isShowing(.halloween, on: day(2026, 11, 2)), "2 Nov hidden")
    }

    static func halloweenLevels() {
        check(HalloweenLevel.cozy.includes(.leaves) && !HalloweenLevel.cozy.includes(.cobwebs), "cozy")
        check(HalloweenLevel.spooky.includes(.drape) && !HalloweenLevel.spooky.includes(.ghostVisit), "spooky")
        check(HalloweenPiece.allCases.allSatisfy { HalloweenLevel.full.includes($0) }, "full has everything")
        check(HalloweenLevel.full.shows(.witch, in: .halloween) && !HalloweenLevel.full.shows(.witch, in: .christmas),
              "nothing while Christmas shows")
        check(!HalloweenLevel.full.shows(.lights, in: nil), "nothing out of season")
    }

    static func ghostVisit() {
        let tiles = [CGRect(x: 0, y: 0, width: 180, height: 138), CGRect(x: 188, y: 0, width: 186, height: 66),
                     CGRect(x: 188, y: 74, width: 186, height: 64), CGRect(x: 382, y: 0, width: 90, height: 138),
                     CGRect(x: 480, y: 0, width: 92, height: 138)]
        let placement = DecorationPlacement.scene(tiles: tiles, gridWidth: 572, cameraWidth: 185, anchorWidth: 19.5, companionWidth: 16.5)!
        let plan = VisitPlan.ghost(tiles: tiles, gridWidth: 572, placement: placement, anchorWidth: 19.5, spriteWidth: 21)
        check(plan.speed == 30 && plan.gaps.isEmpty, "floats at 30 pt/s, over the gaps")
        check((0..<100).allSatisfy { plan.pose(at: plan.duration * Double($0) / 100)!.lift == 0 }, "never hops")
        check(abs(plan.stopX - (placement.anchorX + 19.5 + 22)) < 0.01, "stops right of the pumpkin")
        check(plan.pose(at: plan.walkDuration + 0.4)!.action == .pausing, "dips to leave candy")
        if case .greeting = plan.pose(at: plan.walkDuration + 1)!.action {} else { check(false, "says Boo") }
        let dip = GhostFloat.offset(at: plan.walkDuration + 0.4, plan: plan) - GhostFloat.offset(at: 0, plan: plan)
        check(dip > 2.5, "dips down at the pumpkin")
        check((0..<50).allSatisfy { abs(GhostFloat.offset(at: Double($0) * 0.05, plan: plan)) <= 1.5 }, "bobs gently on the way in")
    }

    static func spiderDrop() {
        check(SpiderDrop.pose(at: -0.01) == nil && SpiderDrop.pose(at: 3.21) == nil, "only during the drop")
        check(SpiderDrop.pose(at: 0.45)!.drop > 15, "overshoots on the way down")
        check(SpiderDrop.pose(at: 1.5)!.drop == 15, "hangs 15 pt down")
        check(SpiderDrop.pose(at: 3.0)!.drop < 15 && SpiderDrop.pose(at: 3.2)!.drop < 0.01, "climbs back up")
        check(SpiderDrop.pose(at: 0.1)!.frame != SpiderDrop.pose(at: 0.2)!.frame, "legs wiggle every 0.18 s")
        check(SpiderDrop.bubbleStart == 0.6 && SpiderDrop.bubbleDuration == 2.0, "Boo while it hangs")
    }

    static func witchPath() {
        check(SkyFlight.witch.origin(at: 0, across: 640)!.x == -72, "starts off the left edge, bats and all")
        check(abs(SkyFlight.witch.origin(at: 7, across: 640)!.x - (640 + 30)) < 0.01, "ends past the right edge")
        check(SkyFlight.witch.origin(at: 7.1, across: 640) == nil, "gone after 7 s")
    }

    static func cobwebs() {
        check(Cobweb.size(for: CGRect(x: 0, y: 0, width: 180, height: 138)) == 28, "28 pt at most")
        check(Cobweb.size(for: CGRect(x: 0, y: 0, width: 92, height: 30)) == 22.5, "smaller on short tiles")
        check(Cobweb.size(for: CGRect(x: 0, y: 0, width: 50, height: 138)) == 16, "smaller on narrow tiles")
        check(Cobweb.onLeft(index: 0) && !Cobweb.onLeft(index: 1) && Cobweb.onLeft(index: 2), "corners alternate")
    }

    static func leavesAndFog() {
        let leaves = FallingLeaves.layout
        check(leaves.count == 28, "28 leaves")
        check(leaves.allSatisfy { $0.size >= 2 && $0.size <= 4 && $0.speed >= 6 && $0.speed <= 15 && $0.color < 4 }, "leaf sizes")
        check(FogWisps.layout.count == 8 && FogWisps.layout.allSatisfy { $0.width >= 80 && $0.width <= 190 }, "fog wisps")
    }

    static func lightColours() {
        let orange = HalloweenLightColors.party.rgba(index: 0, count: 10, t: 0)
        let next = HalloweenLightColors.party.rgba(index: 0, count: 10, t: 1 / 1.2 + 0.01)
        check(orange.r == 255 && orange.g == 128 && next.r == 165, "party colours cycle orange, purple, green")
        check((0..<50).allSatisfy { step in
            let a = HalloweenLightColors.candle.rgba(index: 3, count: 10, t: Double(step) * 0.07).a
            return a >= 0.5 && a <= 1
        }, "candle flickers between half and full")
        check(HalloweenLightColors.pumpkin.rgba(index: 2, count: 10, t: 1).r == 255, "pumpkin orange")
    }
}
