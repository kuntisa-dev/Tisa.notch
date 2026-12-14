// The Avengers overlay is manual. Its effect and palette choices survive switching holidays.
import Foundation

enum AvengersLevel: String, Codable, CaseIterable {
    case core, heroic, full

    var title: String { rawValue.capitalized }
    var showsCards: Bool { self != .core }
    var showsFlight: Bool { self == .full }

    var note: String {
        switch self {
        case .core: return "An Iron Man HUD along the notch's edge: lit corner brackets, tick marks, a running scan light and an arc reactor at the bottom."
        case .heroic: return "Adds a tower and a shield on the selected tab."
        case .full: return "Adds a jet flyby and three heroes who walk out along the bottom and use their powers on their own, all three when the notch opens and then one at a time. Click the gold sigil, the arc reactor or Thor's hammer, or a portrait, to call one sooner. Click the tower for the Assemble signal. Motion pauses in Low Power Mode or with Reduce Motion."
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
