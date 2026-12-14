//
//  KhmerNewYearLogicTests.swift
//  Tisa Dynamic Island
//
//  Checks the Khmer New Year decorations' rules: the season dates, what each level includes,
//  the children's visit and their game of Chol Chhoung, the kite's path, the petals, village
//  and flags, and the light colours. Run with Scripts/test-decorations.sh.
//

import CoreGraphics
import Foundation

enum KhmerNewYearLogicTests {
    static func run() {
        khmerSeason()
        khmerLevels()
        childrenVisit()
        chholChhoung()
        kitePath()
        petalsVillageFlags()
        khmerLightColours()
    }

    static func khmerSeason() {
        check(DecorationMode.automatic.isShowing(.khmerNewYear, on: day(2027, 4, 12)), "12 Apr shows")
        check(DecorationMode.automatic.isShowing(.khmerNewYear, on: day(2027, 4, 17)), "17 Apr shows")
        check(!DecorationMode.automatic.isShowing(.khmerNewYear, on: day(2027, 4, 11)), "11 Apr hidden")
        check(!DecorationMode.automatic.isShowing(.khmerNewYear, on: day(2027, 4, 18)), "18 Apr hidden")
    }

    static func khmerLevels() {
        check(KhmerNewYearLevel.cozy.includes(.petals) && !KhmerNewYearLevel.cozy.includes(.flags), "cozy")
        check(KhmerNewYearLevel.festive.includes(.hangingFlags) && !KhmerNewYearLevel.festive.includes(.childrenVisit), "festive")
        check(KhmerNewYearPiece.allCases.allSatisfy { KhmerNewYearLevel.full.includes($0) }, "full has everything")
        check(KhmerNewYearLevel.full.shows(.kite, in: .khmerNewYear) && !KhmerNewYearLevel.full.shows(.kite, in: .halloween),
              "nothing while another season shows")
    }

    static func childrenVisit() {
        let tiles = [CGRect(x: 0, y: 0, width: 180, height: 138), CGRect(x: 188, y: 0, width: 186, height: 66),
                     CGRect(x: 188, y: 74, width: 186, height: 64), CGRect(x: 382, y: 0, width: 90, height: 138),
                     CGRect(x: 480, y: 0, width: 92, height: 138)]
        let pagoda: CGFloat = 21.25, palm: CGFloat = 16.25, kid: CGFloat = 15
        let placement = DecorationPlacement.scene(tiles: tiles, gridWidth: 572, cameraWidth: 185, anchorWidth: pagoda, companionWidth: palm)!
        let route = ChildrenVisit.route(tiles: tiles, gridWidth: 572, placement: placement, anchorWidth: pagoda, kidWidth: kid)
        let plan = route.plan
        let pairRight = plan.stopX + plan.spriteWidth
        check(abs(plan.spriteWidth - (route.boyOffset + kid)) < 0.01 && route.boyOffset >= kid + 6, "the pair is two children a little apart")
        check(plan.stopX >= placement.anchorX + pagoda + 2, "they stop right of the pagoda")
        check(pairRight <= placement.span.upperBound + 0.01, "both inside the span")
        check(pairRight <= (placement.companionX ?? .infinity) - 2 + 0.01, "clear of the palm")
        check(plan.speed == 30 && !plan.gaps.isEmpty && plan.stay == ChildrenVisit.stay && ChildrenVisit.stay == 5.4,
              "walk at 30 pt/s, hop the gaps, stay 5.4 s")
        check(abs(plan.treatTime - (plan.walkDuration + 0.45)) < 1e-9, "a sand stupa 0.45 s after they stop")

        // Real Home grids, as in the Christmas tests: both children stand on a card, never over a gap.
        let cell5 = (578.0 - 32) / 5, cell6 = (658.0 - 40) / 6
        let mine = [CGRect(x: 0, y: 0, width: 2 * cell5 + 8, height: 138), CGRect(x: 2 * (cell5 + 8), y: 0, width: 2 * cell5 + 8, height: 66),
                    CGRect(x: 2 * (cell5 + 8), y: 74, width: 2 * cell5 + 8, height: 64), CGRect(x: 4 * (cell5 + 8), y: 0, width: cell5, height: 138)]
        let small = (0..<5).map { CGRect(x: CGFloat($0) * (cell5 + 8), y: 0, width: cell5, height: 138) }
        let large = (0..<6).map { CGRect(x: CGFloat($0) * (cell6 + 8), y: 0, width: cell6, height: 138) }
        for (name, grid, width, reserve) in [("prototype", tiles, CGFloat(572), CGFloat(0)), ("owner's", mine, 578, 49),
                                             ("five small", small, 578, 49), ("Large", large, 658, 49)] {
            guard let place = DecorationPlacement.scene(tiles: grid, gridWidth: width, cameraWidth: 189, trailingReserve: reserve,
                                                        anchorWidth: pagoda, companionWidth: palm) else {
                check(false, "\(name) layout: a scene"); continue
            }
            let r = ChildrenVisit.route(tiles: grid, gridWidth: width, placement: place, anchorWidth: pagoda, kidWidth: kid)
            let girlX = r.plan.stopX, boyX = r.plan.stopX + r.boyOffset
            func onACard(_ x: CGFloat) -> Bool {
                grid.contains { $0.minY < 1 && x + ChildrenVisit.footInset >= $0.minX && x + kid - ChildrenVisit.footInset <= $0.maxX }
            }
            check(onACard(girlX), "\(name) layout: the girl stands on a card")
            check(onACard(boyX), "\(name) layout: the boy stands on a card")
            check(girlX >= place.anchorX + pagoda + 2 - 0.01, "\(name) layout: clear of the pagoda")
            check(boyX + kid <= min(place.span.upperBound, (place.companionX ?? .infinity) - 2) + 0.01,
                  "\(name) layout: clear of the palm and the header's buttons")
        }
    }

    static func chholChhoung() {
        check(ChholChhoung.toss(at: 0.79) == nil && ChholChhoung.toss(at: 3.6) == nil, "the game runs from 0.8 s to 3.6 s")
        check(ChholChhoung.toss(at: 0.8)!.fromGirl && !ChholChhoung.toss(at: 1.6)!.fromGirl
              && ChholChhoung.toss(at: 2.3)!.fromGirl && !ChholChhoung.toss(at: 3.0)!.fromGirl, "four throws, the girl first")
        check(abs(ChholChhoung.toss(at: 1.15)!.progress - 0.5) < 1e-9, "each throw takes 0.7 s")
        check(abs(ChholChhoung.height(progress: 0.5) - 16) < 1e-9 && ChholChhoung.height(progress: 0) == 0, "arcs 16 pt high")
        check(ChholChhoung.armsUp(girl: true, at: 0.85) && !ChholChhoung.armsUp(girl: false, at: 0.85), "the thrower's arms go up first")
        check(ChholChhoung.armsUp(girl: false, at: 1.45) && !ChholChhoung.armsUp(girl: true, at: 1.45), "the catcher's at the end")
        check(ChholChhoung.armsUp(girl: true, at: 3.85) != ChholChhoung.armsUp(girl: false, at: 3.85), "they wave in turn")
        check(!ChholChhoung.armsUp(girl: true, at: 0.3) && !ChholChhoung.armsUp(girl: true, at: 5.5), "arms down otherwise")
    }

    static func kitePath() {
        check(SkyFlight.kite.origin(at: 0, across: 640)!.x == -67, "starts off the left edge, tails and all")
        check(SkyFlight.kite.origin(at: 7.1, across: 640) == nil, "gone after 7 s")
    }

    static func petalsVillageFlags() {
        let petals = FallingPetals.layout
        check(petals.count == 26 && petals.allSatisfy { $0.size >= 1.4 && $0.size <= 2.5 && $0.color < 4 }, "26 rumdul flowers")
        let village = VillageSkyline.layout
        check(village.count > 10 && village.allSatisfy { $0.u >= 0.02 && $0.u < 0.98 }, "the village spans the bottom edge")
        check(zip(village, village.dropFirst()).allSatisfy { $0.u < $1.u }, "left to right")
        let flags = Bunting.layout(left: 10, right: 170, y: 1, sag: 1.3, span: 30, flagWidth: 4.6, colorOffset: 2)
        check(!flags.scallops.isEmpty && flags.flags.count > 10, "flags along the card")
        check(flags.flags.allSatisfy { $0.point.x > 10 && $0.point.x < 170 && $0.point.y >= 1 && $0.point.y <= 1 + 1.3 + 0.01 },
              "they hang from the string, inside the card")
        check(flags.flags.first!.color == 2 && flags.flags[1].color == 3, "colours take turns, from the card's offset")
    }

    static func khmerLightColours() {
        let first = KhmerNewYearLightColors.festival.rgba(index: 0, count: 10, t: 0)
        let next = KhmerNewYearLightColors.festival.rgba(index: 0, count: 10, t: 0.81)
        check(first.r == 242 && first.g == 193 && next.r == 214, "festival colours cycle gold, maroon, purple, green, sky")
        check(KhmerNewYearLightColors.lotus.rgba(index: 0, count: 10, t: 0).g == 150
              && KhmerNewYearLightColors.lotus.rgba(index: 1, count: 10, t: 0).g == 246, "lotus: pink and white")
        check((0..<50).allSatisfy { KhmerNewYearLightColors.gold.rgba(index: 2, count: 10, t: Double($0) * 0.1).a >= 0.6 }, "gold twinkles")
    }
}
