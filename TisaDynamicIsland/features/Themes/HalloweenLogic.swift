//
//  HalloweenLogic.swift
//  TisaDynamicIsland
//
//  The rules behind the Halloween decorations, kept free of SwiftUI so
//  Scripts/test-decorations.sh can check them: what each level adds, the ghost's float, the
//  spider drop, the witch's path, the cobwebs, the leaves and fog, and the light colours. What
//  every season shares (the dates, placement, visits, flights) lives in SeasonalLogic.swift.
//

import CoreGraphics
import Foundation

/// How spooky the notch gets. Each level adds to the one before.
enum HalloweenLevel: String, CaseIterable, Identifiable, Codable {
    case cozy, spooky, full

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cozy: return "Cozy"
        case .spooky: return "Spooky"
        case .full: return "Full"
        }
    }

    /// One line under the picker in Settings.
    var note: String {
        switch self {
        case .cozy: return "Pumpkin lights and falling leaves."
        case .spooky:
            return "Adds cobwebs on the tiles, a jack-o’-lantern with candy, a witch hat on the tab and a web under the closed notch."
        case .full: return "Adds the ghost’s visits, the witch and her bats, a black cat, fog and a spider that says Boo as the notch closes."
        }
    }

    func includes(_ piece: HalloweenPiece) -> Bool {
        piece.level.rank <= rank
    }

    /// Whether `piece` shows while `season` is the one showing.
    func shows(_ piece: HalloweenPiece, in season: Season?) -> Bool {
        season == .halloween && includes(piece)
    }

    fileprivate var rank: Int {
        switch self {
        case .cozy: return 0
        case .spooky: return 1
        case .full: return 2
        }
    }
}

/// Each decoration, and the lowest level that shows it.
enum HalloweenPiece: CaseIterable {
    case lights, closedLights, leaves
    case cobwebs, pumpkin, tabHat, drape
    case ghostVisit, witch, cat, fog, spiderDrop

    var level: HalloweenLevel {
        switch self {
        case .lights, .closedLights, .leaves: return .cozy
        case .cobwebs, .pumpkin, .tabHat, .drape: return .spooky
        case .ghostVisit, .witch, .cat, .fog, .spiderDrop: return .full
        }
    }
}

// MARK: - The ghost

extension VisitPlan {
    /// The ghost floats at 30 pt/s, fluttering every 0.2 s, straight over the gaps.
    static func ghost(tiles: [CGRect], gridWidth: CGFloat, placement: DecorationScenePlacement, anchorWidth: CGFloat,
                      spriteWidth: CGFloat) -> VisitPlan {
        home(tiles: tiles, gridWidth: gridWidth, placement: placement, anchorWidth: anchorWidth, spriteWidth: spriteWidth,
             speed: 30, hops: false, stepPeriod: 0.2)
    }
}

/// How far the ghost sits below its usual height at `t` into `plan` (negative is up): a gentle
/// bob all the way, a 4 pt dip while it leaves the candy, and a little bounce while it says Boo.
enum GhostFloat {
    static func offset(at t: TimeInterval, plan: VisitPlan) -> CGFloat {
        let since = t - plan.walkDuration
        var y = sin(t * 3) * 1.5
        if since >= 0 && since < 0.8 {
            y += sin(.pi * since / 0.8) * 4
        } else if since >= 0.8 && since < 3.0 {
            y -= abs(sin(since * 7)) * 2
        }
        return CGFloat(y)
    }
}

// MARK: - Spider drop and witch

/// The spider that drops on its thread from the closed notch as it closes.
enum SpiderDrop {
    static let duration: TimeInterval = 3.2
    /// How far it drops, in points.
    static let depth: CGFloat = 15
    static let bubbleStart: TimeInterval = 0.6
    static let bubbleDuration: TimeInterval = 2.0

    /// How far down it hangs (with a little overshoot on the way down) and which leg frame;
    /// nil outside the drop.
    static func pose(at t: TimeInterval) -> (drop: CGFloat, frame: Int)? {
        guard t >= 0, t <= duration else { return nil }
        let amount: Double
        if t < 0.6 {
            amount = easeOutBack(t / 0.6)
        } else if t > duration - 0.6 {
            amount = 1 - easeOut((t - (duration - 0.6)) / 0.6)
        } else {
            amount = 1
        }
        return (CGFloat(amount) * depth, Int(t / 0.18) % 2)
    }

    private static func easeOut(_ u: Double) -> Double { 1 - pow(1 - u, 3) }

    private static func easeOutBack(_ u: Double) -> Double {
        let c = 1.6
        return 1 + (c + 1) * pow(u - 1, 3) + c * pow(u - 1, 2)
    }
}

extension SkyFlight {
    /// The witch, with her three bats trailing up to 43 pt behind.
    static let witch = SkyFlight(spriteWidth: 22, lead: 50, tail: 30, top: 6)
}

// MARK: - Cobwebs, leaves and fog

/// A cobweb in a top corner of each card.
enum Cobweb {
    /// Up to 28 pt, smaller on short or narrow cards.
    static func size(for tile: CGRect) -> CGFloat {
        min(28, tile.height * 0.75, tile.width * 0.32)
    }

    /// Cards take turns: the first in its top-left corner, the next in its top-right.
    static func onLeft(index: Int) -> Bool { index % 2 == 0 }
}

/// Autumn leaves drifting down behind the open notch's tiles, the same every time.
enum FallingLeaves {
    struct Leaf {
        let x: Double, y: Double, size: Double, speed: Double, sway: Double, phase: Double
        let rotation: Double, spin: Double
        /// Index into the season's four leaf colours.
        let color: Int
        let opacity: Double
    }

    static let layout: [Leaf] = {
        var random = DecorationRandom(seed: 0x1EAF)
        return (0..<28).map { _ in
            Leaf(x: random.next(), y: random.next(), size: 2 + random.next() * 2, speed: 6 + random.next() * 9,
                 sway: 4 + random.next() * 8, phase: random.next() * 6.28, rotation: random.next() * 6.28,
                 spin: (random.next() - 0.5) * 2.4, color: min(3, Int(random.next() * 4)), opacity: 0.55 + random.next() * 0.35)
        }
    }()
}

/// Soft wisps of fog drifting along the open notch's bottom edge.
enum FogWisps {
    struct Wisp {
        let x: Double, width: Double, height: Double, speed: Double, phase: Double
    }

    static let layout: [Wisp] = {
        var random = DecorationRandom(seed: 1313)
        return (0..<8).map { _ in
            Wisp(x: random.next(), width: 80 + random.next() * 110, height: 9 + random.next() * 7,
                 speed: 3 + random.next() * 5, phase: random.next() * 6.28)
        }
    }()
}

// MARK: - Light colours

enum HalloweenLightColors: String, CaseIterable, Identifiable, Codable {
    case pumpkin, party, candle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pumpkin: return "Pumpkin"
        case .party: return "Party"
        case .candle: return "Candle"
        }
    }

    /// Colour (0–255) and opacity of bulb `index` of `count` at time `t` (seconds): orange
    /// twinkling, orange / purple / green cycling, or a warm candle flicker.
    func rgba(index: Int, count: Int, t: Double) -> (r: Double, g: Double, b: Double, a: Double) {
        switch self {
        case .pumpkin:
            return (255, 132, 24, 0.62 + 0.38 * (0.5 + 0.5 * sin(t * 2.4 + Double(index) * 2.399)))
        case .party:
            let palette: [(Double, Double, Double)] = [(255, 128, 32), (165, 95, 255), (100, 230, 120)]
            let colour = palette[(index + Int((t * 1.2).rounded(.down))) % 3]
            return (colour.0, colour.1, colour.2, 0.75 + 0.25 * sin(t * 3 + Double(index)))
        case .candle:
            let i = Double(index)
            return (255, 176, 80, 0.5 + 0.5 * abs(sin(t * 7.3 + i * 1.7) * sin(t * 3.1 + i * 0.6)))
        }
    }
}
