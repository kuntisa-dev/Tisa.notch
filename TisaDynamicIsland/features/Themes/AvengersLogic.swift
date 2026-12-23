// The Avengers overlay is manual. Its effect and palette choices survive switching holidays.
import Foundation

enum AvengersLevel: String, Codable, CaseIterable {
    case core, heroic, full

    var title: String { rawValue.capitalized }
    var showsCards: Bool { self != .core }
    var showsFlight: Bool { self == .full }

    var note: String {
        switch self {
        case .core: return "An Iron Man HUD along the notch's edge: lit corner brackets, tick marks, a running scan light and an arc reactor at the bottom. Under the closed notch, a smaller HUD hangs with the arc reactor between Doctor Strange's sigil and Thor's hammer, and a band of ticks lights up outward every 1.5 s."
        case .heroic: return "Adds a tower and a shield on the selected tab."
        case .full: return "Adds a jet flyby and three heroes who walk out along the bottom and use their powers on their own, all three when the notch opens and then one at a time. When the notch closes, one of them leaves with its power: Doctor Strange steps out of a portal, Iron Man fires a repulsor and blasts off, Thor throws his hammer and catches it in a lightning bolt. Click the gold sigil, the arc reactor or Thor's hammer, or a portrait, to call one sooner. Click the tower for the Assemble signal. Motion pauses in Low Power Mode or with Reduce Motion."
        }
    }
}

/// `theme` follows the notch theme's colour, so the frame matches the tiles' glow.
enum AvengersColors: String, Codable, CaseIterable {
    case theme, arc, armor, infinity

    var title: String {
        switch self {
        case .theme: return "Theme"
        case .arc: return "Arc blue"
        case .armor: return "Red & gold"
        case .infinity: return "Infinity"
        }
    }
}

extension SkyFlight {
    static let jet = SkyFlight(spriteWidth: 44, lead: 8, tail: 62, top: 9)
}

/// Still portraits for the header and Settings. Keep a stable order when one is reselected.
enum AvengersHero: String, Codable, CaseIterable {
    case doctorStrange, ironMan, thor

    var title: String {
        switch self {
        case .doctorStrange: return "Doctor Strange"
        case .ironMan: return "Iron Man"
        case .thor: return "Thor"
        }
    }

    func toggled(in selection: [Self]) -> [Self] {
        Self.allCases.filter { selection.contains($0) != ($0 == self) }
    }

    var portrait: PixelSprite {
        switch self {
        case .doctorStrange: return Self.strange
        case .ironMan: return Self.iron
        case .thor: return Self.thunder
        }
    }

    // Grey temples, high cloak collar and a green stone.
    private static let strange = PixelSprite([
        ".....hbhh.......",
        "....hbbbbhhh....",
        "...hbbbhhhhhh...",
        "...hhhhffehhh...",
        "...mhfffffehm...",
        "...wmhffffhme...",
        "...meehfeheee...",
        "rr.efwkffkwe..rr",
        "rR.efffttfee.RRr",
        ".rR.efhhhfe.RRr.",
        ".rra.hftfh.arr..",
        "..rRaehhhearrR..",
        ".RrrrabbbarrrrR.",
        ".rrarbgbgbrarrR.",
        "RrabbblglbbbarrR",
        "raaBbbgEgbbbBaRr",
        "raBBbbblbbbBBBar",
        "a.bBbbbbbbbbBb.a"
    ]).outlined(with: "k")

    // Faceplate, cyan eye slits and chest light.
    private static let iron = PixelSprite([
        ".....RRrrrr.....",
        "...RRrrrrrrra...",
        "..RRgrrrrrrgrr..",
        "..Rlygrrrrgygr..",
        "..Rlyyggggyygr..",
        ".arwlyyyyyyygra.",
        ".aryllggggyygra.",
        ".arhkkggggkkhra.",
        ".arCwwkkkkwwCra.",
        "..rrggyyyyggrr..",
        "...rgyggggggr...",
        "...arghhhhgra...",
        "....arllllra....",
        ".RrrrahhhharrrR.",
        "RgryrrrrrrrrygrR",
        "rrarrbCwwCbrraar",
        "agaarrCwwCrraaga",
        "aa.arrrCCrrra.aa"
    ]).outlined(with: "k")

    // Silver winged helm, blond hair, beard and circular armour plates.
    private static let thunder = PixelSprite([
        "w......mm......w",
        "wm...mwwwsm...mw",
        "wwm.mwwmmssm.mww",
        ".wmwmwmmmssmwmm.",
        ".wwswwmmmssmsmw.",
        "..msmmwwwwmmsm..",
        "..gshhhmmhhssg..",
        "..ygfffeeffegy..",
        "..ylegwffwgele..",
        "..ygfCCffCCegy..",
        "..ygfffttffegy..",
        ".gyggetggteggyg.",
        ".gygetgffgtegyg.",
        ".ryggggtgggggyr.",
        "rrrmsbgtggbsmrrr",
        "RrmwwmbggbmwwmrR",
        "rabmsbbbbbbsmbar",
        "a.bsmbbhhhbmsb.a"
    ]).outlined(with: "k")
}

/// Each rim button can interrupt the opening sequence and play just its own effect.
enum RimPower: CaseIterable {
    case portal, pulse, lightning

    var title: String {
        switch self {
        case .portal: return "Golden portal"
        case .pulse: return "Energy pulse"
        case .lightning: return "Lightning"
        }
    }

    var duration: TimeInterval {
        switch self {
        case .portal: return 2.4
        case .pulse: return 1.9
        case .lightning: return 1.8
        }
    }
}

struct RimPlayback: Equatable {
    let start: Date
    let effects: [RimPower]

    var duration: TimeInterval { effects.reduce(0) { $0 + $1.duration } }

    func frame(at date: Date) -> (power: RimPower, progress: Double)? {
        var t = date.timeIntervalSince(start)
        guard t >= 0, t < duration else { return nil }
        for power in effects {
            if t < power.duration { return (power, t / power.duration) }
            t -= power.duration
        }
        return nil
    }
}

/// Only a power with a walker takes a walking route. Without one, its effect plays immediately.
struct RimVisit: Equatable {
    let start: Date
    let powers: [RimPower]
    let artwork: Set<RimPower>

    private var hasArtwork: Bool { !artwork.isDisjoint(with: powers) }

    var walk: TimeInterval {
        guard hasArtwork else { return 0 }
        return powers.count == 1 ? 1.25 : 2.35
    }

    var playback: RimPlayback {
        RimPlayback(start: start.addingTimeInterval(hasArtwork ? walk + 0.35 : 0), effects: powers)
    }

    var duration: TimeInterval { playback.duration + (hasArtwork ? 2 * walk + 0.9 : 0) }

    /// Centre each sprite above its power button. Equal travel distances keep
    /// everyone in step even if the width of the open notch changes during a visit.
    func route(for power: RimPower, width: CGFloat, spriteWidth: CGFloat) -> VisitPlan? {
        guard artwork.contains(power), powers.contains(power), width >= 160 else { return nil }
        let stop = width / 2 + power.buttonOffset - spriteWidth / 2
        let distance = width / 2 + 44 + spriteWidth / 2
        let hurdle = width / 2 + 115
        return VisitPlan(enterX: stop + distance, stopX: stop, gaps: [(hurdle - 14)...(hurdle + 14)],
                         spriteWidth: spriteWidth, speed: distance / walk,
                         stepPeriod: powers.count == 1 ? 0.095 : 0.14, stay: playback.duration + 0.9)
    }
}

extension RimPower {
    var buttonOffset: CGFloat {
        switch self {
        case .portal: return -40
        case .pulse: return 0
        case .lightning: return 40
        }
    }

    var hero: AvengersHero {
        switch self {
        case .portal: return .doctorStrange
        case .pulse: return .ironMan
        case .lightning: return .thor
        }
    }
}

// MARK: - The power on the way out

/// One moment of a hero leaving as the notch closes. The view draws the frame and the power's
/// effects from it.
struct HeroExitPose: Equatable {
    /// Index into `AvengersHero.exitFrames`.
    var frame = 0
    /// Where the sprite's left edge sits, in sprite widths right of the notch's side; below 0
    /// it is partly behind the notch.
    var offset = -1.0
    /// Points above the floor.
    var lift = 0.0
    var opacity = 1.0
    /// Doctor Strange's portal, 0 (shut) to 1 (open).
    var portal = 0.0
    /// How far the power at the hero has played (0 to 1), while it plays: the sigil at
    /// Strange's hands, the repulsor in Iron Man's palm, the bolt on Thor's hammer.
    var cast: Double?
    /// Iron Man's repulsor beam (0 to 1), while it fires.
    var beam: Double?
    /// Iron Man's boot jets are lit.
    var jets = false
    /// Thor's thrown hammer: 0 in his hand to 1 at the far end of the throw.
    var hammer: Double?
    /// The hammer's turn in degrees while it flies.
    var hammerSpin = 0.0
}

/// When the notch closes, a hero leaves using its own power: Doctor Strange opens a portal
/// beside the notch, steps out to cast a spell and steps back in; Iron Man flies out on his boot
/// jets, fires a repulsor and blasts off upward; Thor slides out, throws his hammer, catches it
/// as it comes back and lightning strikes it.
enum HeroExit {
    static let duration: TimeInterval = 3.4
    /// Where Strange's portal stands, in sprite widths right of the notch's side, and where he
    /// stands in front of it once he's out.
    static let portalOffset = 0.05
    static let strangeOffset = 0.3

    /// Nil before the exit starts and after it ends.
    static func pose(for hero: AvengersHero, at t: TimeInterval) -> HeroExitPose? {
        guard t >= 0, t <= duration else { return nil }
        switch hero {
        case .doctorStrange: return strange(t)
        case .ironMan: return iron(t)
        case .thor: return thor(t)
        }
    }

    private static func strange(_ t: TimeInterval) -> HeroExitPose {
        var pose = HeroExitPose()
        pose.portal = easeOut(ramp(t, 0, 0.45)) * (1 - easeOut(ramp(t, 2.7, 3.2)))
        let arrive = easeOut(ramp(t, 0.3, 0.7)), leave = easeOut(ramp(t, 2.3, 2.7))
        pose.opacity = arrive * (1 - leave)
        pose.offset = portalOffset + (strangeOffset - portalOffset) * (arrive - leave)
        if t >= 0.75 && t < 2.3 {
            pose.frame = 3 + Int((t - 0.75) / 0.12) % 2
            pose.cast = ramp(t, 0.75, 2.3)
        }
        return pose
    }

    private static func iron(_ t: TimeInterval) -> HeroExitPose {
        var pose = HeroExitPose()
        let reveal = easeOut(ramp(t, 0, 0.4))
        pose.offset = -1 + 0.9 * reveal
        pose.jets = true
        pose.frame = 5
        pose.lift = 4 * reveal + 1.5 * sin(t * 6)
        if t >= 1 && t < 2 {
            pose.frame = 3 + Int((t - 1) / 0.12) % 2
            pose.cast = ramp(t, 1, 2)
            pose.beam = ramp(t, 1.15, 2)
        }
        // Blast off: faster and faster up out of sight.
        let takeoff = ramp(t, 2.3, 2.9)
        pose.lift += 46 * takeoff * takeoff
        pose.opacity = 1 - ramp(t, 2.6, 2.95)
        return pose
    }

    private static func thor(_ t: TimeInterval) -> HeroExitPose {
        var pose = HeroExitPose()
        let reveal = easeOut(ramp(t, 0, 0.35)) * (1 - easeOut(ramp(t, 2.95, 3.4)))
        pose.offset = -1 + 0.85 * reveal
        switch t {
        case 0.35..<0.6:
            // The hammer comes up for the throw.
            pose.frame = 3
        case 0.6..<1.5:
            pose.frame = 6
            pose.hammer = easeOut(ramp(t, 0.6, 1.5))
        case 1.5..<2.35:
            let back = ramp(t, 1.5, 2.35)
            pose.frame = 6
            pose.hammer = 1 - back * back
        case 2.35..<2.95:
            // Caught: raised, and the lightning lands on it.
            pose.frame = 3
            pose.cast = ramp(t, 2.35, 2.95)
        default:
            break
        }
        if pose.hammer != nil { pose.hammerSpin = (t - 0.6) * 900 }
        return pose
    }

    /// 0 at `from` up to 1 at `to`.
    private static func ramp(_ t: TimeInterval, _ from: TimeInterval, _ to: TimeInterval) -> Double {
        min(1, max(0, (t - from) / (to - from)))
    }

    private static func easeOut(_ u: Double) -> Double { 1 - pow(1 - u, 3) }
}
