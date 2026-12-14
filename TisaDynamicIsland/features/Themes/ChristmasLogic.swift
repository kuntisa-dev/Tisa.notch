//
//  ChristmasLogic.swift
//  TisaDynamicIsland
//
//  The rules behind the Christmas decorations, kept free of SwiftUI so
//  Scripts/test-decorations.sh can check them: what each level adds, Santa's walk, the goodbye
//  wave, the snow on the tiles, the icicles and the drift. What every season shares (the dates,
//  placement, visits, flights) lives in SeasonalLogic.swift.
//

import CoreGraphics
import Foundation

/// How festive the notch gets. Each level adds to the one before.
enum ChristmasLevel: String, CaseIterable, Identifiable, Codable {
    case cozy, festive, full

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cozy: return "Cozy"
        case .festive: return "Festive"
        case .full: return "Full"
        }
    }

    /// One line under the picker in Settings.
    var note: String {
        switch self {
        case .cozy: return "Lights and falling snow."
        case .festive: return "Adds snow on the tiles, a tree with gifts, a hat on the tab and icicles."
        case .full: return "Adds Santa’s visits, the sleigh, a snowman, a snow drift and a goodbye wave."
        }
    }

    func includes(_ piece: ChristmasPiece) -> Bool {
        piece.level.rank <= rank
    }

    /// Whether `piece` shows while `season` is the one showing.
    func shows(_ piece: ChristmasPiece, in season: Season?) -> Bool {
        season == .christmas && includes(piece)
    }

    fileprivate var rank: Int {
        switch self {
        case .cozy: return 0
        case .festive: return 1
        case .full: return 2
        }
    }
}

/// Each decoration, and the lowest level that shows it.
enum ChristmasPiece: CaseIterable {
    case lights, closedLights, fallingSnow
    case tileSnow, tree, tabHat, icicles
    case santaVisit, sleigh, snowman, drift, goodbyeWave

    var level: ChristmasLevel {
        switch self {
        case .lights, .closedLights, .fallingSnow: return .cozy
        case .tileSnow, .tree, .tabHat, .icicles: return .festive
        case .santaVisit, .sleigh, .snowman, .drift, .goodbyeWave: return .full
        }
    }
}

// MARK: - Santa's visit

extension VisitPlan {
    /// Santa walks at 34 pt/s, a step every 0.16 s, hopping the gaps between tiles.
    static func santa(tiles: [CGRect], gridWidth: CGFloat, placement: DecorationScenePlacement, anchorWidth: CGFloat,
                      spriteWidth: CGFloat) -> VisitPlan {
        home(tiles: tiles, gridWidth: gridWidth, placement: placement, anchorWidth: anchorWidth, spriteWidth: spriteWidth,
             speed: 34, hops: true, stepPeriod: 0.16)
    }
}

// MARK: - Goodbye wave

/// Santa slides out from behind the closed notch, waves, and slides back.
enum GoodbyeWave {
    static let duration: TimeInterval = 3.2

    /// How much of him shows (0…1) and which wave frame; nil outside the wave.
    static func pose(at t: TimeInterval) -> (reveal: CGFloat, frame: Int)? {
        guard t >= 0, t <= duration else { return nil }
        let reveal: Double
        if t < 0.35 {
            reveal = easeOut(t / 0.35)
        } else if t > duration - 0.45 {
            reveal = 1 - easeOut((t - (duration - 0.45)) / 0.45)
        } else {
            reveal = 1
        }
        return (CGFloat(reveal), Int(t / 0.22) % 2)
    }

    private static func easeOut(_ u: Double) -> Double { 1 - pow(1 - u, 3) }
}

// MARK: - Snow on the tiles

/// One step along a snow cap: how far the snow rises above the tile's edge (`up`) and hangs
/// over it (`down`) at `x`, where the edge itself is at `base` (lower over the rounded corners).
struct SnowCapPoint {
    var x: CGFloat
    var base: CGFloat
    var up: CGFloat
    var down: CGFloat
}

/// The bumpy cap of snow resting on top of a Home tile, with a few drips and glints.
enum SnowCap {
    static func points(for tile: CGRect, cornerRadius radius: CGFloat) -> [SnowCapPoint] {
        var random = DecorationRandom(seed: seed(for: tile))
        let count = max(12, Int((tile.width / 2.5).rounded()))
        let phase = (0..<3).map { _ in random.next() * 6.28 }
        let drips = (0..<max(1, Int((tile.width / 50).rounded()))).map { _ in
            (u: 0.15 + random.next() * 0.7, length: 1.8 + random.next() * 3.2, width: 1 + random.next() * 1.1)
        }
        return (0...count).map { step in
            let u = Double(step) / Double(count)
            let x = tile.minX - 1 + CGFloat(u) * (tile.width + 2)
            let fromLeft = max(0, x - tile.minX), fromRight = max(0, tile.maxX - x)
            func corner(_ inset: CGFloat) -> CGFloat {
                radius - sqrt(max(0, radius * radius - (radius - inset) * (radius - inset)))
            }
            let dip = min(fromLeft < radius ? corner(fromLeft) : fromRight < radius ? corner(fromRight) : 0, radius * 0.55)
            let taper = sin(min(1, min(u, 1 - u) / 0.14) * .pi / 2)
            let noise = 0.5 + 0.5 * (0.5 * sin(u * 9 + phase[0]) + 0.3 * sin(u * 23 + phase[1]) + 0.2 * sin(u * 41 + phase[2]))
            let up = taper * (1.4 + 3.0 * noise) * (tile.height < 40 ? 0.75 : 1)
            var down = 0.5 + taper * 1.3
            for drip in drips {
                let distance = (u - drip.u) * Double(tile.width)
                down += taper * drip.length * exp(-(distance * distance) / (2 * drip.width * drip.width))
            }
            return SnowCapPoint(x: x, base: tile.minY + dip, up: CGFloat(up), down: CGFloat(down))
        }
    }

    /// Where the occasional blue glints sparkle: an index into the cap's points, and their timing.
    static func glints(for tile: CGRect, pointCount: Int) -> [(index: Int, phase: Double, speed: Double)] {
        var random = DecorationRandom(seed: seed(for: tile) &+ 1)
        return (0..<(2 + Int((tile.width / 70).rounded()))).map { _ in
            (index: Int((0.12 + random.next() * 0.76) * Double(pointCount - 1)), phase: random.next() * 6.28,
             speed: 0.5 + random.next() * 0.7)
        }
    }

    private static func seed(for tile: CGRect) -> UInt64 {
        UInt64(truncatingIfNeeded: (Int(tile.minX) &* 31 &+ Int(tile.width)) &* 131 &+ Int(tile.minY))
    }
}

/// Icicles under the closed notch: where each hangs along the bottom edge (0…1), how long and
/// how wide it is. The same every time; they never move.
enum Icicles {
    static let layout: [(u: Double, length: Double, width: Double)] = {
        var random = DecorationRandom(seed: 9)
        return (0..<15).map { index in
            let u = (Double(index) + 0.5 + (random.next() - 0.5) * 0.5) / 15
            let length = (2.5 + random.next() * 6) * (index % 3 == 1 ? 1.3 : 1)
            return (u, length, 1.4 + random.next() * 1.2)
        }
    }()
}

/// The low snow drift along the open notch's bottom edge, piled higher near each corner.
enum SnowDrift {
    private static let phase: (Double, Double) = {
        var random = DecorationRandom(seed: 77)
        return (random.next() * 6.28, random.next() * 6.28)
    }()

    /// Height in points at `u` (0 at the left side, 1 at the right).
    static func height(at u: Double) -> Double {
        let ripple = 0.5 + 0.5 * (0.6 * sin(u * 13 + phase.0) + 0.4 * sin(u * 31 + phase.1))
        func pile(_ centre: Double) -> Double { 5 * exp(-pow((u - centre) / 0.04, 2)) }
        return 3 + 2.2 * ripple + pile(0.06) + pile(0.94)
    }
}
