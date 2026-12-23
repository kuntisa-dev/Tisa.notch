//
//  AvengersWalkers.swift
//  TisaDynamicIsland
//
//  The built-in heroes who walk out along the bottom of the open notch and use their powers,
//  and how the header portraits blink, glow and answer a click. Pixel art and timing only, so
//  the decoration tests can check it without SwiftUI.
//

import Foundation

extension AvengersHero {
    /// The colours the portraits and the walkers share, by letter.
    static let palette: [Character: UInt32] = [
        "k": 0x090A19, "h": 0x242031, "b": 0x264464, "B": 0x4679AE,
        "s": 0x617998, "m": 0xADCBE2, "w": 0xF7FFFF, "C": 0x59E6FF,
        "f": 0xFFD3A1, "e": 0xDF9068, "t": 0xB36042, "g": 0xDC8527,
        "y": 0xFFC547, "l": 0xFFF099, "E": 0x39FF9A,
        "a": 0x8D1532, "r": 0xE82B3D, "R": 0xFF7864
    ]

    var power: RimPower {
        switch self {
        case .doctorStrange: return .portal
        case .ironMan: return .pulse
        case .thor: return .lightning
        }
    }

    /// Idle, two steps, two frames using the power, and a jump, the order `HeroAnimationView`
    /// plays them in. 18 × 20 with the outline, so a 30 pt walker draws 1.5 pt per pixel
    /// (3 device pixels on a 2× display).
    var walkFrames: [PixelSprite] { Array(exitFrames.prefix(6)) }

    /// The frames `HeroExit` picks from when the notch closes: the six walking frames, and for
    /// Thor a seventh with his hand out and no hammer, while it's thrown.
    var exitFrames: [PixelSprite] {
        switch self {
        case .doctorStrange: return Self.strangeWalk
        case .ironMan: return Self.ironWalk
        case .thor: return Self.thorWalk
        }
    }

    /// The hero after this one, round the three in order.
    var next: AvengersHero {
        let all = Self.allCases
        return all[((all.firstIndex(of: self) ?? 0) + 1) % all.count]
    }

    /// The portrait with its eyes shut. Iron Man's faceplate doesn't blink.
    var blinkPortrait: PixelSprite? {
        switch self {
        case .doctorStrange: return Self.strangeBlink
        case .ironMan: return nil
        case .thor: return Self.thorBlink
        }
    }

    private typealias Edit = (row: Int, column: Int, character: Character)

    private static func shut(_ eyes: [Int], row: Int) -> [Edit] {
        eyes.map { (row: row, column: $0, character: Character("e")) }
    }

    private static let strangeBlink = doctorStrange.portrait.patched(shut([6, 7, 10, 11], row: 8))
    private static let thorBlink = thor.portrait.patched(shut([6, 7, 10, 11], row: 10))

    /// The six frames from a head, a body standing and two bodies using the power, and four
    /// pairs of legs (standing, two steps, tucked for the jump). `power` edits the cast and
    /// jump frames, for a pose that reaches up past the body; `extra` adds frames of the
    /// standing hero with edits of their own.
    private static func walk(head: [String], body: [String], cast: ([String], [String]),
                             legs: (stand: [String], stepA: [String], stepB: [String], jump: [String]),
                             power: (up: [Edit], a: [Edit], b: [Edit]) = ([], [], []),
                             extra: [[Edit]] = []) -> [PixelSprite] {
        ([
            PixelSprite(head + body + legs.stand),
            PixelSprite(head + body + legs.stepA),
            PixelSprite(head + body + legs.stepB),
            PixelSprite(head + cast.0 + legs.stand).patched(power.up + power.a),
            PixelSprite(head + cast.1 + legs.stand).patched(power.up + power.b),
            PixelSprite(head + cast.0 + legs.jump).patched(power.up),
        ] + extra.map { PixelSprite(head + body + legs.stand).patched($0) }).map { $0.outlined(with: "k") }
    }

    // MARK: Doctor Strange

    // Grey temples, goatee and the high red collar; gold sparks at the hands for a spell.
    private static let strangeWalk: [PixelSprite] = {
        let head = [
            "......hhhh......",
            ".....hhhhhh.....",
            "....mhffffhm....",
            "..r.hfkffkfh.r..",
            "..rRhffeeffhRr..",
            "..rRrffhhffrRr..",
            "...rrrfhhfrrr...",
        ]
        let body = [
            "..rabBgEEgBbar..",
            "..rabBBggBBbar..",
            ".rrabBBBBBBbarr.",
            ".rrfyyyyyyyyfrr.",
            ".rrabBBbbBBbarr.",
            "rraabBBbbBBbaarr",
        ]
        let castA = [
            "..rabBgEEgBbar..",
            "lyfabBBggBBbafyl",
            "yl.abBBBBBBba.ly",
            "...ryyyyyyyyr...",
            "..rabBBbbBBbar..",
            ".rraabBbbBbaarr.",
        ]
        var castB = castA
        castB[1] = "ylfabBBggBBbafly"
        castB[2] = "ly.abBBBBBBba.yl"
        let hem = ["raa.bbB..Bbb.aar"]
        let stride = hem + ["ra..bb....bb..ar"]
        return walk(head: head, body: body, cast: (castA, castB), legs: (
            stand: hem + ["ra...bb..bb...ar", "a....bb..bb....a", ".....hh..hh.....", "....hhh..hhh...."],
            stepA: stride + ["a...hh.....bb..a", "...hhh.....hh...", "..........hhh..."],
            stepB: stride + ["a..bb.....hh...a", "...hh.....hhh...", "...hhh.........."],
            jump: hem + ["raa.bbb..bbb.aar", "rr..hhh..hhh..rr", "", ""]
        ))
    }()

    // MARK: Iron Man

    // Gold faceplate and knees, the arc reactor; palms out and glowing for the repulsors.
    private static let ironWalk: [PixelSprite] = {
        let head = [
            ".....rrrrrr.....",
            "....rrrrrrrr....",
            "....ryyyyyyr....",
            "....rwwyywwr....",
            "....ryyyyyyr....",
            "....aryggyra....",
            ".....arrrra.....",
        ]
        let body = [
            "..rrraaaaaarrr..",
            ".rrrrrrCCrrrrrr.",
            ".rr.yrCwwCry.rr.",
            ".rr.yrrCCrry.rr.",
            ".aa.ryyyyyyr.aa.",
            "....rrraarrr....",
        ]
        let castA = [
            "..rrraaaaaarrr..",
            "wCrrrrrCCrrrrrCw",
            "C...yrCwwCry...C",
            "....yrrCCrry....",
            "....ryyyyyyr....",
            "....rrraarrr....",
        ]
        var castB = castA
        castB[1] = "CwrrrrrCCrrrrrwC"
        castB[2] = "w...yrCwwCry...w"
        let hips = ["....rrr..rrr....", "....yyr..ryy...."]
        return walk(head: head, body: body, cast: (castA, castB), legs: (
            stand: hips + ["....rrr..rrr....", "....rrr..rrr....", "...aaaa..aaaa..."],
            stepA: hips + ["...aaaa..rrr....", ".........rrr....", ".........aaaa..."],
            stepB: hips + ["....rrr..aaaa...", "....rrr.........", "...aaaa........."],
            // Boot jets.
            jump: ["....rrr..rrr....", "...yyr....ryy...", "..aaaa....aaaa..", "...CC......CC...", ""]
        ))
    }()

    // MARK: Thor

    // Winged helm, blond hair and beard, the hammer at his side; raised, it calls the lightning.
    private static let thorWalk: [PixelSprite] = {
        let head = [
            "w....mmmmmm....w",
            "wm..mwwwwwwm..mw",
            ".wmmmmmmmmmmmmw.",
            "...yyffffffyy...",
            "...yfCffffCfy...",
            "...yyyfttfyyy...",
            "....yyyyyyyy....",
        ]
        let body = [
            "..rhhmhhhhmhhr..",
            ".rrhmwmhhmwmhrr.",
            ".rrhhmhhhhmhhrr.",
            ".rfrbbbbbbbbrfr.",
            ".rr.bsyyyysb.tr.",
            "rra.bbbbbbbbsmmm",
        ]
        let cast = [
            "..rhhmhhhhmhhrf.",
            ".rrhmwmhhmwmhrr.",
            ".rrhhmhhhhmhhrr.",
            ".rfrbbbbbbbbrrr.",
            ".rr.bsyyyysb.rr.",
            "rra.bbbbbbbb.arr",
        ]
        let hammerUp: [Edit] = [
            (3, 13, "m"), (3, 14, "m"), (3, 15, "m"),
            (4, 13, "s"), (4, 14, "s"), (4, 15, "s"),
            (5, 14, "t"), (6, 14, "f"),
        ]
        let hips = ["ra..bbb..bbb..ar", "a...bbb..bbb...a"]
        return walk(head: head, body: body, cast: (cast, cast), legs: (
            stand: hips + ["....sss..sss....", "....hhh..hhh....", "...hhhh..hhhh..."],
            stepA: hips + ["...hhhh..sss....", ".........hhh....", ".........hhhh..."],
            stepB: hips + ["....sss..hhhh...", "....hhh.........", "...hhhh........."],
            jump: ["ra..bbb..bbb..ar", "a..bbb....bbb..a", "..hhhh....hhhh..", "", ""]
        ), power: (up: hammerUp,
                   a: [(2, 15, "C"), (5, 13, "w"), (5, 15, "C")],
                   b: [(2, 15, "w"), (1, 12, "C"), (5, 13, "C"), (5, 15, "w")]),
           // Just thrown: the hand reaches out to the right and the hammer has gone from his hip.
           extra: [[(9, 15, "f"), (10, 13, "r"), (11, 13, "."),
                    (12, 12, "."), (12, 13, "a"), (12, 14, "r"), (12, 15, "r")]])
    }()
}

// MARK: - The header portraits

/// How a header portrait looks: eyes shut for a moment, a glow that breathes, how far a
/// clicked power has played, and which of Thor's wings crackles.
struct PortraitLook: Equatable {
    var blinking = false
    /// 0 to 1.
    var glow = 0.5
    /// 0 up to 1 while the power plays after a click; nil otherwise.
    var cast: Double?
    /// 0 for the left wing, 1 for the right.
    var spark: Int?

    static let still = PortraitLook()
}

extension AvengersHero {
    /// How long a click's power plays on the portrait, before the hero reaches the rim.
    static let castLength: TimeInterval = 1.1
    /// Each portrait uses its power on its own this often, the three taking turns.
    static let castEvery: TimeInterval = 9

    /// `t` is any steady clock in seconds; each hero keeps its own rhythm, so the three never
    /// blink or glow in step. `sinceCast` is the time since the portrait was clicked.
    func look(at t: TimeInterval, sinceCast: TimeInterval?) -> PortraitLook {
        let index = Double(Self.allCases.firstIndex(of: self) ?? 0)
        let turn = (t + index * Self.castEvery / 3).truncatingRemainder(dividingBy: Self.castEvery)
        let t = t + index * 1.7
        var look = PortraitLook()
        look.glow = 0.5 + 0.5 * sin(t * 2 * .pi / 2.6)
        if let sinceCast, sinceCast >= 0, sinceCast < Self.castLength {
            look.cast = sinceCast / Self.castLength
            return look
        }
        if turn < Self.castLength {
            look.cast = turn / Self.castLength
            return look
        }
        look.blinking = blinkPortrait != nil && t.truncatingRemainder(dividingBy: 4.7 + index * 0.6) < 0.13
        if self == .thor {
            let beat = t / 3.1
            if beat - beat.rounded(.down) < 0.06 { look.spark = Int(beat.rounded(.down)) % 2 }
        }
        return look
    }
}
