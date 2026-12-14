//
//  SeasonalLogic.swift
//  TisaDynamicIsland
//
//  The rules every season's decorations share, kept free of SwiftUI so
//  Scripts/test-decorations.sh can check them: which season shows, where the scene stands on
//  the cards, a visitor's walk, a flight across the sky, the cooldowns, the treats left behind
//  and the pixel-art format. Christmas and Halloween add their own rules in their logic files.
//

import CoreGraphics
import Foundation

enum Season: CaseIterable {
    // In order of precedence, should several be set to On.
    case christmas, halloween, khmerNewYear, avengers

    var title: String {
        switch self {
        case .christmas: return "Christmas"
        case .halloween: return "Halloween"
        case .khmerNewYear: return "Khmer New Year"
        case .avengers: return "Avengers"
        }
    }

    /// Whether `date` falls in the season's Automatic dates: 1 December to 6 January for
    /// Christmas, 24 October to 1 November for Halloween, 12 to 17 April for Khmer New Year
    /// (which starts on the 13th or the 14th). Gregorian dates, whatever calendar the Mac is
    /// set to (Persian, Hebrew…).
    func contains(_ date: Date) -> Bool {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = .current
        let parts = gregorian.dateComponents([.month, .day], from: date)
        let month = parts.month ?? 0, day = parts.day ?? 0
        switch self {
        case .christmas: return month == 12 || (month == 1 && day <= 6)
        case .halloween: return (month == 10 && day >= 24) || (month == 11 && day == 1)
        case .khmerNewYear: return month == 4 && day >= 12 && day <= 17
        case .avengers: return false // Available year-round, by switch only.
        }
    }
}

/// A season's own Automatic / On / Off setting.
enum DecorationMode: String, CaseIterable, Identifiable, Codable {
    case automatic, on, off

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return "Automatic"
        case .on: return "On"
        case .off: return "Off"
        }
    }

    /// Whether `season` would show on `date` by this setting alone.
    func isShowing(_ season: Season, on date: Date = Date()) -> Bool {
        switch self {
        case .on: return true
        case .off: return false
        case .automatic: return season.contains(date)
        }
    }
}

/// Every season's Automatic / On / Off setting, and which season shows: never more than one.
/// A season set to On hides the others' Automatic; if several are On anyway, the first in
/// `Season`'s order wins.
struct SeasonModes: Equatable {
    var christmas: DecorationMode
    var halloween: DecorationMode
    var khmerNewYear: DecorationMode
    var avengers: DecorationMode = .off

    subscript(season: Season) -> DecorationMode {
        get {
            switch season {
            case .christmas: return christmas
            case .halloween: return halloween
            case .khmerNewYear: return khmerNewYear
            case .avengers: return avengers
            }
        }
        set {
            switch season {
            case .christmas: christmas = newValue
            case .halloween: halloween = newValue
            case .khmerNewYear: khmerNewYear = newValue
            case .avengers: avengers = newValue
            }
        }
    }

    func current(on date: Date = Date()) -> Season? {
        if let on = Season.allCases.first(where: { self[$0] == .on }) { return on }
        return Season.allCases.first { self[$0] == .automatic && $0.contains(date) }
    }

    /// The other season whose On keeps `season` hidden, so Settings can say so.
    func hider(of season: Season) -> Season? {
        guard self[season] != .off, let shown = current(), shown != season, self[shown] == .on else { return nil }
        return shown
    }

    /// Selecting one returns other holidays to Automatic and manual-only effects to Off.
    func setting(_ season: Season, to mode: DecorationMode) -> SeasonModes {
        var modes = self
        modes[season] = mode
        if mode == .on {
            for other in Season.allCases where other != season && modes[other] == .on {
                modes[other] = other == .avengers ? .off : .automatic
            }
        }
        return modes
    }
}

// MARK: - Where the scene stands

/// Left edges in card coordinates; both stand on the top edge of the cards (y = 0). The
/// anchor is the tree or the pumpkin, the companion the snowman or the cat.
struct DecorationScenePlacement: Equatable {
    var anchorX: CGFloat
    var companionX: CGFloat?
    /// The card the anchor stands on, so the treats beside it stay on it.
    var anchorTile: CGRect
    /// Where tall sprites can stand: clear of the camera and of the header's buttons.
    var span: ClosedRange<CGFloat>
}

enum DecorationPlacement {
    /// The cards a tab shows, without those sitting inside another card, so decorations only
    /// land on the outside ones.
    static func outerCards(_ cards: [CGRect]) -> [CGRect] {
        cards.filter { card in !cards.contains { $0 != card && $0.insetBy(dx: -1, dy: -1).contains(card) } }
    }

    /// Cards moved up so the highest ones sit at y = 0, as the Home grid's do, and how far
    /// they moved.
    static func alignedToTop(_ cards: [CGRect]) -> (top: CGFloat, cards: [CGRect]) {
        let top = cards.map(\.minY).min() ?? 0
        return (top, cards.map { $0.offsetBy(dx: 0, dy: -top) })
    }

    /// Tall sprites stand only where they can be seen: right of the camera and left of the
    /// header's buttons (`trailingReserve`, measured from the grid's right edge), or, when no
    /// tile reaches there, left of the camera. The anchor takes the spot nearest the camera and
    /// the companion the farthest; when they'd share a spot too narrow for both, the companion
    /// is left out. Nil when no top-row tile has room for the anchor.
    static func scene(tiles: [CGRect], gridWidth: CGFloat, cameraWidth: CGFloat, trailingReserve: CGFloat = 0,
                      anchorWidth: CGFloat, companionWidth: CGFloat) -> DecorationScenePlacement? {
        let topRow = tiles.filter { $0.minY < 1 }.sorted { $0.minX < $1.minX }
        let cameraLeft = gridWidth / 2 - cameraWidth / 2, cameraRight = gridWidth / 2 + cameraWidth / 2
        let rightSpan = (cameraRight + 4)...max(cameraRight + 4, gridWidth - trailingReserve - 4)
        let leftSpan = CGFloat(4)...max(4, cameraLeft - 4)

        /// The part of each top-row tile inside `span` that's wide enough for the anchor.
        func spots(in span: ClosedRange<CGFloat>) -> [(tile: CGRect, range: ClosedRange<CGFloat>)] {
            topRow.compactMap { tile in
                let low = max(tile.minX + 4, span.lowerBound), high = min(tile.maxX - 4, span.upperBound)
                return high - low >= anchorWidth ? (tile, low...high) : nil
            }
        }
        // Nearest the camera first.
        var onRight = true
        var candidates = spots(in: rightSpan)
        if candidates.isEmpty {
            onRight = false
            candidates = spots(in: leftSpan).reversed()
        }
        guard let near = candidates.first, let far = candidates.last else { return nil }
        let span = onRight ? rightSpan : leftSpan

        /// The anchor centred `fraction` of the way across `range`, measured from the camera's side.
        func anchorX(_ fraction: CGFloat, in range: ClosedRange<CGFloat>) -> CGFloat {
            let width = range.upperBound - range.lowerBound
            let centre = onRight ? range.lowerBound + width * fraction : range.upperBound - width * fraction
            return min(max(centre - anchorWidth / 2, range.lowerBound), range.upperBound - anchorWidth)
        }
        /// The companion at the end of `range` away from the camera.
        func companionX(in range: ClosedRange<CGFloat>, sharing: Bool) -> CGFloat {
            onRight ? (sharing ? range.upperBound - companionWidth - 2 : range.lowerBound + 2)
                : (sharing ? range.lowerBound + 2 : range.upperBound - companionWidth - 2)
        }

        if candidates.count > 1 {
            return DecorationScenePlacement(anchorX: anchorX(0.35, in: near.range), companionX: companionX(in: far.range, sharing: false),
                                            anchorTile: near.tile, span: span)
        }
        if near.range.upperBound - near.range.lowerBound >= anchorWidth + companionWidth + 60 {
            return DecorationScenePlacement(anchorX: anchorX(0.3, in: near.range), companionX: companionX(in: near.range, sharing: true),
                                            anchorTile: near.tile, span: span)
        }
        return DecorationScenePlacement(anchorX: anchorX(0.35, in: near.range), companionX: nil, anchorTile: near.tile, span: span)
    }
}

// MARK: - A visit

enum VisitAction: Equatable {
    case moving(step: Int)
    /// Crouching or dipping to leave a treat.
    case pausing
    /// Waving or saying Boo.
    case greeting(frame: Int)
}

/// Where the visitor is: its left edge, how far it's hopped up, what it's doing, and how much
/// of it shows (it fades in and out when it can't come from behind the notch's side).
struct VisitPose: Equatable {
    var x: CGFloat
    var lift: CGFloat
    var action: VisitAction
    var opacity: Double = 1
}

/// The visitor comes in from `enterX` along the tops of the top-row tiles, hopping any
/// `gaps`, pauses to leave a treat at `stopX`, greets, and goes back out the way it came.
struct VisitPlan {
    let enterX: CGFloat
    let stopX: CGFloat
    let gaps: [ClosedRange<CGFloat>]
    let spriteWidth: CGFloat
    /// Fade in at the start and out at the end.
    let fades: Bool
    /// Points per second.
    let speed: CGFloat
    /// Seconds per walking (or fluttering) frame.
    let stepPeriod: TimeInterval
    /// Seconds at the stop: leaving the treat, then greeting.
    let stay: TimeInterval

    init(enterX: CGFloat, stopX: CGFloat, gaps: [ClosedRange<CGFloat>], spriteWidth: CGFloat, fades: Bool = false,
         speed: CGFloat, stepPeriod: TimeInterval, stay: TimeInterval = 3.0) {
        self.enterX = enterX
        self.stopX = stopX
        self.gaps = gaps
        self.spriteWidth = spriteWidth
        self.fades = fades
        self.speed = speed
        self.stepPeriod = stepPeriod
        self.stay = stay
    }

    /// A visit over the cards, hopping the gaps between top-row tiles when `hops`. The visitor
    /// comes in from just past the right edge (behind the notch's side), or, when no tile
    /// reaches that edge, fades in on the rightmost tile rather than walking on air. It stops
    /// 22 pt right of the anchor, short of the companion and the edge of `placement.span`;
    /// with no room there, left of it.
    static func home(tiles: [CGRect], gridWidth: CGFloat, placement: DecorationScenePlacement, anchorWidth: CGFloat,
                     spriteWidth: CGFloat, speed: CGFloat, hops: Bool, stepPeriod: TimeInterval,
                     stay: TimeInterval = 3.0) -> VisitPlan {
        let topRow = tiles.filter { $0.minY < 1 }.sorted { $0.minX < $1.minX }
        let gaps = hops ? zip(topRow, topRow.dropFirst()).compactMap { left, right in
            right.minX > left.maxX ? left.maxX...right.minX : nil
        } : []
        let anchorRight = placement.anchorX + anchorWidth
        var limit = placement.span.upperBound
        if let companion = placement.companionX, companion > anchorRight { limit = min(limit, companion - 2) }
        var stop = min(anchorRight + 22, limit - spriteWidth)
        if stop < anchorRight + 2 {
            let leftOfAnchor = placement.anchorX - 8 - spriteWidth
            stop = leftOfAnchor >= placement.span.lowerBound ? leftOfAnchor : max(placement.span.lowerBound, limit - spriteWidth)
        }
        let rightEdge = topRow.last?.maxX ?? gridWidth
        let reachesEdge = rightEdge >= gridWidth - 1
        let enter = reachesEdge ? gridWidth + 14 : rightEdge - spriteWidth
        return VisitPlan(enterX: max(enter, stop), stopX: stop, gaps: gaps, spriteWidth: spriteWidth, fades: !reachesEdge,
                         speed: speed, stepPeriod: stepPeriod, stay: stay)
    }

    var walkDuration: TimeInterval { TimeInterval(max(0, enterX - stopX) / speed) }
    /// When the treat lands.
    var treatTime: TimeInterval { walkDuration + 0.45 }
    /// When the greeting starts.
    var greetTime: TimeInterval { walkDuration + 0.8 }
    var duration: TimeInterval { 2 * walkDuration + stay }

    /// Nil before the visit starts and after the visitor has gone.
    func pose(at t: TimeInterval) -> VisitPose? {
        guard t >= 0, t <= duration else { return nil }
        let step = Int(t / stepPeriod) % 2
        let x: CGFloat
        let action: VisitAction
        if t < walkDuration {
            x = enterX - CGFloat(t) * speed
            action = .moving(step: step)
        } else if t < greetTime {
            x = stopX
            action = .pausing
        } else if t < walkDuration + stay {
            x = stopX
            action = .greeting(frame: Int((t - walkDuration) / 0.22) % 2)
        } else {
            x = stopX + CGFloat(t - walkDuration - stay) * speed
            action = .moving(step: step)
        }
        let opacity = fades ? min(1, t / 0.3, (duration - t) / 0.3) : 1
        return VisitPose(x: x, lift: lift(atCentre: x + spriteWidth / 2), action: action, opacity: opacity)
    }

    /// How high a walker centred at `centre` hops: a 7 pt arc over each gap, starting 9 pt
    /// before it and landing 9 pt after. Public so two walkers can each hop on their own.
    func lift(atCentre centre: CGFloat) -> CGFloat {
        for gap in gaps {
            let from = gap.lowerBound - 9, to = gap.upperBound + 9
            if centre > from && centre < to {
                return sin(.pi * (centre - from) / (to - from)) * 7
            }
        }
        return 0
    }
}

// MARK: - A flight across the sky

/// Something crossing the band above the tiles, left to right, in 7 s.
struct SkyFlight {
    static let duration: TimeInterval = 7

    /// The flyer's width, including anything trailing it.
    let spriteWidth: CGFloat
    /// How far off the left edge it starts, past its own width.
    let lead: CGFloat
    /// How far past the right edge it ends.
    let tail: CGFloat
    /// Its height above the band's top at the end of the flight.
    let top: CGFloat

    /// The sleigh and both reindeer.
    static let sleigh = SkyFlight(spriteWidth: 60, lead: 10, tail: 20, top: 7)

    /// The flyer's top-left corner; nil outside the flight.
    func origin(at t: TimeInterval, across width: CGFloat) -> CGPoint? {
        guard t >= 0, t <= Self.duration else { return nil }
        let u = t / Self.duration
        let x = -spriteWidth - lead + CGFloat(u) * (width + spriteWidth + lead + tail)
        let y = Double(top) + sin(u * 3 * .pi) * 2.5 + (1 - u) * 3
        return CGPoint(x: x, y: CGFloat(y))
    }
}

/// How often visits and flights come back, so a notch that opens on every hover doesn't
/// repeat them constantly.
enum DecorationTiming {
    static let visitCooldown: TimeInterval = 120
    static let flightCooldown: TimeInterval = 300

    static func isDue(last: Date?, now: Date, cooldown: TimeInterval) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= cooldown
    }
}

/// Gifts under the tree or candy by the pumpkin: one to start, one more per visit, up to five.
struct TreatPile {
    static let most = 5

    private(set) var count = 1
    /// When the last one landed, so it can bounce in.
    private(set) var addedAt: Date?

    mutating func add(at date: Date) {
        guard count < Self.most else { return }
        count += 1
        addedAt = date
    }
}

// MARK: - Randomness and pixel art

/// A seeded random source (SplitMix64), so a tile gets the same decoration every time it's drawn.
struct DecorationRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// 0 up to (not including) 1.
    mutating func next() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(UInt64(1) << 53)
    }
}

/// A small pixel-art picture as rows of letters, one letter per pixel; "." is see-through and
/// each other letter names a colour in the season's palette.
struct PixelSprite {
    typealias Run = (start: Int, length: Int, character: Character)
    let rows: [String]
    private let rowRuns: [[Run]]
    let width: Int
    var height: Int { rows.count }

    /// Short rows are padded with "." so every row is as wide as the widest.
    init(_ rows: [String]) {
        let width = rows.map(\.count).max() ?? 0
        self.width = width
        self.rows = rows.map { $0.padding(toLength: width, withPad: ".", startingAt: 0) }
        self.rowRuns = rows.map(Self.makeRuns)
    }

    /// Runs of one colour along `row`, so each run draws as a single rectangle.
    func runs(in row: Int) -> [Run] {
        rowRuns[row]
    }

    private static func makeRuns(_ row: String) -> [Run] {
        var result: [Run] = []
        for (column, character) in row.enumerated() where character != "." {
            if let last = result.last, last.character == character, last.start + last.length == column {
                result[result.count - 1].length += 1
            } else {
                result.append((column, 1, character))
            }
        }
        return result
    }

    /// A copy one pixel bigger all round, with `character` around the shape, so it stands out
    /// on any background (a red hat on a red tab highlight).
    func outlined(with character: Character) -> PixelSprite {
        let grid = rows.map(Array.init)
        func filled(_ row: Int, _ column: Int) -> Bool {
            grid.indices.contains(row) && grid[row].indices.contains(column) && grid[row][column] != "."
        }
        return PixelSprite((0..<(height + 2)).map { row in
            String((0..<(width + 2)).map { column -> Character in
                if filled(row - 1, column - 1) { return grid[row - 1][column - 1] }
                let touches = (-1...1).contains { dy in (-1...1).contains { dx in filled(row - 1 + dy, column - 1 + dx) } }
                return touches ? character : "."
            })
        })
    }

    /// A copy with some pixels changed, for poses that differ from another by a few pixels.
    func patched(_ edits: [(row: Int, column: Int, character: Character)]) -> PixelSprite {
        var grid = rows.map(Array.init)
        for edit in edits { grid[edit.row][edit.column] = edit.character }
        return PixelSprite(grid.map { String($0) })
    }
}
