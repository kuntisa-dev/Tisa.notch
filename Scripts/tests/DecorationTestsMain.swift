//
//  DecorationTestsMain.swift
//  Super Notch
//
//  Runs the seasonal decorations' logic tests: what the seasons share (which one shows, the
//  treats), then Christmas and Halloween. Run with Scripts/test-decorations.sh.
//

import CoreGraphics
import Foundation

nonisolated(unsafe) var failures = 0

func check(_ condition: Bool, _ name: String) {
    if !condition {
        failures += 1
        print("FAIL: \(name)")
    }
}

/// Noon on a Gregorian day, whatever calendar the Mac uses (the script also runs these tests
/// with a Persian calendar).
func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = .current
    return gregorian.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
}

/// Whether a sprite at `x` that's `width` wide overlaps `span`.
func overlaps(_ x: CGFloat, _ width: CGFloat, _ span: ClosedRange<CGFloat>) -> Bool {
    x < span.upperBound && x + width > span.lowerBound
}

@main
struct DecorationTests {
    static func main() {
        seasonsNeverOverlap()
        threeSeasons()
        avengers()
        pixelHeroes()
        rimPowers()
        heroArtworkRoutes()
        builtInWalkers()
        heroExits()
        livePortraits()
        stayIsConfigurable()
        treatPile()
        ChristmasLogicTests.run()
        HalloweenLogicTests.run()
        KhmerNewYearLogicTests.run()
        if failures > 0 {
            print("\(failures) decoration logic test(s) failed.")
            exit(1)
        }
        print("All decoration logic tests passed.")
    }

    static func modes(_ christmas: DecorationMode, _ halloween: DecorationMode, _ khmer: DecorationMode = .off) -> SeasonModes {
        SeasonModes(christmas: christmas, halloween: halloween, khmerNewYear: khmer)
    }

    static func seasonsNeverOverlap() {
        check(modes(.on, .on).current(on: day(2026, 6, 1)) == .christmas, "both On: Christmas wins")
        check(modes(.automatic, .on).current(on: day(2026, 12, 10)) == .halloween, "Halloween On hides Christmas's Automatic")
        check(modes(.on, .automatic).current(on: day(2026, 10, 28)) == .christmas, "Christmas On hides Halloween's Automatic")
        check(modes(.automatic, .automatic).current(on: day(2026, 12, 10)) == .christmas, "December is Christmas")
        check(modes(.automatic, .automatic).current(on: day(2026, 10, 28)) == .halloween, "late October is Halloween")
        check(modes(.automatic, .automatic).current(on: day(2026, 11, 15)) == nil, "mid November is neither")
        check(modes(.off, .off).current(on: day(2026, 12, 10)) == nil, "both Off")
        let halloweenOn = modes(.on, .on).setting(.christmas, to: .on)
        check(halloweenOn.halloween == .automatic, "On for one sets the other's On back to Automatic")
        check(modes(.off, .off).setting(.christmas, to: .on).halloween == .off, "...and leaves its Off alone")
        check(modes(.on, .on).setting(.christmas, to: .off).halloween == .on, "Off for one leaves the other alone")
        check(modes(.automatic, .on).hider(of: .christmas) == .halloween, "Settings can say Christmas is hidden while Halloween is On")
        check(modes(.on, .automatic).hider(of: .halloween) == .christmas, "Settings can say Halloween is hidden while Christmas is On")
        check(modes(.automatic, .automatic).hider(of: .christmas) == nil && modes(.on, .on).hider(of: .christmas) == nil
              && modes(.off, .on).hider(of: .halloween) == nil, "nothing hidden otherwise")
    }

    static func threeSeasons() {
        check(modes(.automatic, .automatic, .on).current(on: day(2026, 12, 10)) == .khmerNewYear, "Khmer New Year On in December")
        check(modes(.on, .on, .on).current(on: day(2026, 4, 14)) == .christmas, "all On: Christmas wins")
        check(modes(.automatic, .on, .on).current(on: day(2026, 4, 14)) == .halloween, "Halloween before Khmer New Year when both On")
        check(modes(.automatic, .automatic, .automatic).current(on: day(2026, 4, 14)) == .khmerNewYear, "mid April is Khmer New Year")
        let khmerOn = modes(.on, .on, .on).setting(.khmerNewYear, to: .on)
        check(khmerOn.christmas == .automatic && khmerOn.halloween == .automatic && khmerOn.khmerNewYear == .on,
              "On for Khmer New Year sets the others' On back to Automatic")
        check(khmerOn.current(on: day(2026, 12, 10)) == .khmerNewYear, "...so it shows")
        check(modes(.automatic, .automatic, .on).hider(of: .christmas) == .khmerNewYear, "Settings can say Khmer New Year's On hides Christmas")
        check(modes(.on, .automatic, .automatic).hider(of: .khmerNewYear) == .christmas, "...and the other way round")
        check(modes(.on, .off, .on)[.khmerNewYear] == .on && modes(.on, .off, .on)[.halloween] == .off, "subscript")
    }

    static func avengers() {
        let christmasDay = day(2026, 12, 25)
        let start = modes(.automatic, .on, .off)
        check(start.avengers == .off, "existing installs keep their choice")
        let on = start.setting(.avengers, to: .on)
        check(on.current(on: christmasDay) == .avengers && on.hider(of: .christmas) == .avengers,
              "Avengers overrides automatic Christmas")
        check(on.halloween == .automatic && on.khmerNewYear == .off, "only a forced holiday changes")
        check(on.setting(.avengers, to: .off).current(on: christmasDay) == .christmas,
              "automatic decorations return")
        for holiday in [Season.christmas, .halloween, .khmerNewYear] {
            let switched = on.setting(holiday, to: .on)
            check(switched.avengers == .off && switched.current(on: christmasDay) == holiday,
                  "a forced holiday switches the overlay off")
        }
        check(!DecorationMode.automatic.isShowing(.avengers, on: christmasDay), "Avengers is never scheduled")
        check(!AvengersLevel.core.showsCards && !AvengersLevel.core.showsFlight, "core leaves cards clear")
        check(AvengersLevel.heroic.showsCards && !AvengersLevel.heroic.showsFlight, "heroic has no flyby")
        check(AvengersLevel.full.showsCards && AvengersLevel.full.showsFlight, "full includes both")
        for width: CGFloat in [640, 720] {
            let jet = SkyFlight.jet
            check(jet.origin(at: 0, across: width)!.x + jet.spriteWidth < 0, "jet starts off screen")
            check(jet.origin(at: SkyFlight.duration, across: width)!.x - 47 > width, "trail clears right edge")
            check(jet.origin(at: SkyFlight.duration + 1, across: width) == nil, "flight finishes")
        }
    }

    static func rimPowers() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let run = RimPlayback(start: start, effects: RimPower.allCases)
        check(run.frame(at: start.addingTimeInterval(-0.01)) == nil, "no effects before opening")
        check(run.frame(at: start)?.power == .portal, "opening starts with the portal")
        check(run.frame(at: start.addingTimeInterval(3))?.power == .pulse, "energy follows the portal")
        check(run.frame(at: start.addingTimeInterval(5))?.power == .lightning, "lightning finishes the sequence")
        check(run.frame(at: start.addingTimeInterval(run.duration)) == nil, "automatic sequence ends")
        for power in RimPower.allCases {
            let manual = RimPlayback(start: start, effects: [power])
            let frame = manual.frame(at: start.addingTimeInterval(power.duration / 2))
            check(frame?.power == power && frame?.progress == 0.5, "each button replays only its own effect")
            check(manual.frame(at: start.addingTimeInterval(power.duration)) == nil, "manual replay ends")
        }
    }

    static func heroArtworkRoutes() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let all = RimVisit(start: start, powers: RimPower.allCases, artwork: Set(RimPower.allCases))
        let off = RimVisit(start: start, powers: RimPower.allCases, artwork: [])
        check(off.playback.start == start && off.duration == off.playback.duration, "effects alone have no delay")
        check(off.route(for: .portal, width: 640, spriteWidth: 30) == nil, "no visitors when disabled")
        let partial = RimVisit(start: start, powers: RimPower.allCases, artwork: [.pulse])
        check(partial.route(for: .pulse, width: 640, spriteWidth: 30) != nil, "supplied artwork joins the show")
        check(partial.route(for: .portal, width: 640, spriteWidth: 30) == nil, "empty slots have no sprite")
        let standalone = RimVisit(start: start, powers: [.lightning], artwork: [.pulse])
        check(standalone.walk == 0 && standalone.duration == RimPower.lightning.duration, "unrelated art never delays a button")
        check(RimPower.allCases.map(\.hero) == AvengersHero.allCases, "power buttons match the hero picker")
        check(all.playback.start > start.addingTimeInterval(all.walk), "powers start after arrival")
        for power in RimPower.allCases {
            let solo = RimVisit(start: start, powers: [power], artwork: Set(RimPower.allCases))
            for other in RimPower.allCases where other != power {
                check(solo.route(for: other, width: 640, spriteWidth: 30) == nil, "only the requested visitor comes")
            }
            for run in [solo, all] {
                for width: CGFloat in [640, 720] {
                    let path = run.route(for: power, width: width, spriteWidth: 30)!
                    check(path.enterX > width, "visitor starts and ends offscreen")
                    check(abs(path.stopX + 15 - width / 2 - power.buttonOffset) < 0.01, "visitor stops by its control")
                    check(abs(path.walkDuration - run.walk) < 0.001, "visitors stay in formation")
                    check(abs(path.duration - run.duration) < 0.001, "animation clock covers the departure")
                    check(path.lift(atCentre: width / 2 + 115) > 6, "hop on the way in and out")
                    if case .greeting = path.pose(at: run.walk + 1)?.action {} else { check(false, "waves at the stop") }
                }
            }
        }
    }

    static func pixelHeroes() {
        let all = AvengersHero.allCases
        check(all == [.doctorStrange, .ironMan, .thor], "default hero order")
        for hero in all {
            let others = hero.toggled(in: all)
            check(!others.contains(hero) && others.count == 2, "hide one portrait")
            check(hero.toggled(in: others) == all, "restore the original order")
            check(hero.toggled(in: []) == [hero], "select just one portrait")
            check(hero.toggled(in: [hero]).isEmpty, "remove all portraits")
            let portrait = hero.portrait
            check(portrait.width == 18 && portrait.height == 20, "header icon fits at one point per pixel")
        }
    }

    static func builtInWalkers() {
        func letters(_ sprite: PixelSprite) -> Set<Character> {
            Set(sprite.rows.joined()).subtracting(["."])
        }
        for hero in AvengersHero.allCases {
            check(hero.power.hero == hero, "each portrait calls its own power")
            let frames = hero.walkFrames
            check(frames.count == 6, "six frames: idle, two steps, two power poses, jump")
            check(frames.allSatisfy { $0.width == 18 && $0.height == 20 }, "frames share one size, 1.5 pt per pixel at 30 pt")
            check(frames.allSatisfy { letters($0).isSubset(of: AvengersHero.palette.keys) }, "every walker colour is in the palette")
            check(letters(hero.portrait).isSubset(of: AvengersHero.palette.keys), "every portrait colour is in the palette")
            check(frames[1].rows != frames[0].rows && frames[2].rows != frames[1].rows, "the steps move the legs")
            check(frames[3].rows != frames[0].rows && frames[4].rows != frames[3].rows, "the power has two frames of its own")
            check(frames[5].rows.suffix(2).allSatisfy { !$0.contains(where: { $0 != "." && $0 != "k" }) },
                  "the jump tucks the legs up")
            let exits = hero.exitFrames
            check(exits.count == (hero == .thor ? 7 : 6), "Thor alone has a throwing frame")
            check(exits.allSatisfy { $0.width == 18 && $0.height == 20 }, "exit frames share the walkers' size")
            check(exits.allSatisfy { letters($0).isSubset(of: AvengersHero.palette.keys) }, "every exit colour is in the palette")
        }
        let thrown = AvengersHero.thor.exitFrames[6]
        check(thrown.rows != AvengersHero.thor.exitFrames[0].rows, "the throwing frame differs from standing")
        check(!thrown.rows[12...13].joined().contains("m"), "the thrown hammer has left his hip")
        let order = AvengersHero.allCases
        check(order.map(\.next) == Array(order.dropFirst()) + [order[0]], "the exits go round all three")
    }

    static func heroExits() {
        func poses(_ hero: AvengersHero) -> [(TimeInterval, HeroExitPose)] {
            stride(from: 0.0, through: HeroExit.duration, by: 0.02).compactMap { t in HeroExit.pose(for: hero, at: t).map { (t, $0) } }
        }
        for hero in AvengersHero.allCases {
            check(HeroExit.pose(for: hero, at: -0.01) == nil && HeroExit.pose(for: hero, at: HeroExit.duration + 0.01) == nil,
                  "nothing outside the exit")
            let all = poses(hero)
            check(all.allSatisfy { $0.1.frame < hero.exitFrames.count }, "every frame exists")
            let first = all.first!.1, last = all.last!.1
            check(first.offset <= -1 || first.opacity == 0, "starts hidden")
            check(last.offset <= -1 || last.opacity == 0, "ends hidden")
            check(all.contains { $0.1.cast != nil }, "uses its power")
            check(all.allSatisfy { $0.1.cast.map { (0...1).contains($0) } ?? true }, "the power plays from 0 to 1")
        }
        let strange = poses(.doctorStrange)
        check(strange.first { $0.1.portal > 0.9 }!.0 < strange.first { $0.1.opacity > 0.9 }!.0, "the portal opens before he steps out")
        check(strange.last { $0.1.portal > 0.9 }!.0 > strange.last { $0.1.opacity > 0.9 }!.0, "it closes after he steps back in")
        check(strange.filter { $0.1.cast != nil }.allSatisfy { $0.1.opacity == 1 && $0.1.frame >= 3 }, "he casts in plain sight")
        let iron = poses(.ironMan)
        check(iron.contains { $0.1.beam != nil } && iron.allSatisfy { $0.1.jets }, "flies on his jets and fires")
        check(iron.filter { $0.1.beam != nil }.allSatisfy { $0.1.cast != nil }, "the beam leaves from the charged palm")
        check(iron.last { $0.1.opacity > 0 }!.1.lift > 30, "blasts off upward")
        let thor = poses(.thor)
        let flying = thor.filter { $0.1.hammer != nil }
        check(flying.allSatisfy { $0.1.frame == 6 }, "empty-handed while the hammer flies")
        check(flying.contains { $0.1.hammer! > 0.95 } && flying.last!.1.hammer! < 0.1, "the hammer goes out and comes back")
        check(thor.filter { $0.1.cast != nil }.allSatisfy { $0.1.frame == 3 && $0.1.hammer == nil },
              "lightning strikes the caught hammer")
        check(thor.first { $0.1.cast != nil }!.0 > flying.last!.0, "the bolt comes after the catch")
    }

    static func livePortraits() {
        for hero in AvengersHero.allCases {
            if let shut = hero.blinkPortrait {
                let open = hero.portrait
                check(shut.width == open.width && shut.height == open.height, "blinking keeps the size")
                let changed = zip(open.rows, shut.rows).enumerated().flatMap { row, pair in
                    zip(pair.0, pair.1).enumerated().compactMap { column, pixels in
                        pixels.0 != pixels.1 ? (row, column, pixels.0) : nil
                    }
                }
                check(changed.count == 4 && changed.allSatisfy { "wkC".contains($0.2) }, "only the eyes close")
            }
            let samples = stride(from: 0.0, to: 30, by: 0.02).map { hero.look(at: 1000 + $0, sinceCast: nil) }
            let blinks = samples.filter(\.blinking).count
            if hero.blinkPortrait == nil {
                check(blinks == 0, "the faceplate never blinks")
            } else {
                check(blinks > 0 && blinks < samples.count / 20, "blinks now and then, briefly")
            }
            check(samples.allSatisfy { (0...1).contains($0.glow) }, "the glow stays in range")
            check(samples.contains { $0.spark != nil } == (hero == .thor), "only Thor's wings crackle")
            let casting = samples.map { $0.cast != nil }
            check(casting.contains(true), "uses its power on its own")
            check(casting.filter { $0 }.count < samples.count / 6, "between turns the power rests")
            // A moment well clear of its own turn.
            let quiet = 1000 + stride(from: 0.0, to: 9, by: 0.1).first { offset in
                (0..<20).allSatisfy { hero.look(at: 1000 + offset + Double($0) * 0.1, sinceCast: nil).cast == nil }
            }!
            let cast = (0..<11).map { hero.look(at: quiet, sinceCast: Double($0) * AvengersHero.castLength / 10) }
            check(cast.first?.cast == 0 && cast.dropLast().allSatisfy { $0.cast != nil && !$0.blinking },
                  "a click plays the power, eyes open")
            check(cast.last?.cast == nil, "the power ends on the portrait")
        }
        let together = AvengersHero.allCases.map { hero in
            stride(from: 0.0, to: 30, by: 0.02).map { hero.look(at: 1000 + $0, sinceCast: nil).blinking }
        }
        check(zip(together[0], together[2]).contains { $0 != $1 }, "Strange and Thor blink on their own")
        let turns = AvengersHero.allCases.map { hero in
            stride(from: 0.0, to: AvengersHero.castEvery, by: 0.05).filter { hero.look(at: 1000 + $0, sinceCast: nil).cast != nil }
        }
        check(zip(turns, turns.dropFirst()).allSatisfy { Set($0).isDisjoint(with: $1) }, "the portraits take turns")
    }

    static func stayIsConfigurable() {
        let plan = VisitPlan(enterX: 300, stopX: 150, gaps: [], spriteWidth: 20, speed: 30, stepPeriod: 0.16, stay: 5.4)
        check(abs(plan.duration - (2 * plan.walkDuration + 5.4)) < 1e-9, "a longer stay")
        if case .greeting = plan.pose(at: plan.walkDuration + 5.0)!.action {} else { check(false, "greets until the stay ends") }
        if case .moving = plan.pose(at: plan.walkDuration + 5.5)!.action {} else { check(false, "then walks out") }
        let hops = VisitPlan(enterX: 300, stopX: 150, gaps: [200...210], spriteWidth: 20, speed: 30, stepPeriod: 0.16)
        check(hops.lift(atCentre: 205) > 6 && hops.lift(atCentre: 250) == 0, "lift for any point, so two walkers hop on their own")
    }

    static func treatPile() {
        var pile = TreatPile()
        check(pile.count == 1 && pile.addedAt == nil, "one treat to start")
        let now = Date()
        for _ in 0..<6 { pile.add(at: now) }
        check(pile.count == 5 && pile.addedAt == now, "up to five")
    }
}
