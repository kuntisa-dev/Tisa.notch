//
//  KhmerNewYearLogic.swift
//  TisaDynamicIsland
//
//  The rules behind the Khmer New Year decorations, kept free of SwiftUI so
//  Scripts/test-decorations.sh can check them: what each level adds, the children's visit and
//  their game of Chol Chhoung (ចោលឈូង), the kite's path, the rumdul flowers, the village along the
//  bottom, the flags on the cards and the light colours. What every season shares (the dates,
//  placement, visits, flights) lives in SeasonalLogic.swift.
//

import CoreGraphics
import Foundation

/// How festive the notch gets. Each level adds to the one before.
enum KhmerNewYearLevel: String, CaseIterable, Identifiable, Codable {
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
        case .cozy: return "Festival lights and falling rumdul flowers."
        case .festive: return "Adds flags on the cards, a pagoda with sand stupas, a krama bow on the tab and flags under the closed notch."
        case .full:
            return "Adds the children playing Chol Chhoung, a Khmer kite, a sugar palm, the village along the bottom and a goodbye as the notch closes."
        }
    }

    func includes(_ piece: KhmerNewYearPiece) -> Bool {
        piece.level.rank <= rank
    }

    /// Whether `piece` shows while `season` is the one showing.
    func shows(_ piece: KhmerNewYearPiece, in season: Season?) -> Bool {
        season == .khmerNewYear && includes(piece)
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
enum KhmerNewYearPiece: CaseIterable {
    case lights, closedLights, petals
    case flags, pagoda, tabBow, hangingFlags
    case childrenVisit, kite, palm, village, goodbye

    var level: KhmerNewYearLevel {
        switch self {
        case .lights, .closedLights, .petals: return .cozy
        case .flags, .pagoda, .tabBow, .hangingFlags: return .festive
        case .childrenVisit, .kite, .palm, .village, .goodbye: return .full
        }
    }
}

// MARK: - The children's visit

/// A boy and a girl in traditional clothes: they walk in together, the girl in front, stop by the
/// pagoda, play Chol Chhoung, wish everyone a happy new year and walk back out.
enum ChildrenVisit {
    /// Points between the two children.
    static let spacing: CGFloat = 24
    /// Seconds at the stop: 0.8 to add a sand stupa, 2.8 of Chol Chhoung, 1.8 of waving.
    static let stay: TimeInterval = 5.4
    /// When, after they stop, they start waving and saying "សួស្តីឆ្នាំថ្មី!".
    static let greetingStart: TimeInterval = 3.6
    static let greeting = "សួស្តីឆ្នាំថ្មី!"
    /// What a child says when clicked.
    static let cheer = "ជយោ!"
    /// How far in from each side of a child's sprite their feet are.
    static let footInset: CGFloat = 2.5
    /// The least room between the children when they squeeze up to stand on a card.
    static let closest: CGFloat = 6

    /// Where the pair goes, and how far right of the girl the boy walks. They stop where any
    /// visitor would, then each moves the least it can so their feet are on a card rather
    /// than over the gap between two: the girl staying clear of the pagoda, the boy of the palm
    /// and the header's buttons.
    static func route(tiles: [CGRect], gridWidth: CGFloat, placement: DecorationScenePlacement, anchorWidth: CGFloat,
                      kidWidth: CGFloat) -> (plan: VisitPlan, boyOffset: CGFloat) {
        let base = VisitPlan.children(tiles: tiles, gridWidth: gridWidth, placement: placement, anchorWidth: anchorWidth,
                                      kidWidth: kidWidth)
        let anchorRight = placement.anchorX + anchorWidth
        var limit = placement.span.upperBound
        if let companion = placement.companionX, companion > anchorRight { limit = min(limit, companion - 2) }
        let girlLow = anchorRight + 2
        // When they can't fit right of the pagoda even squeezed up, they stand where any visitor would.
        guard limit - girlLow >= 2 * kidWidth + closest else { return (base, kidWidth + spacing) }
        let topRow = tiles.filter { $0.minY < 1 }
        func onCard(_ x: CGFloat) -> Bool {
            topRow.contains { x + footInset >= $0.minX && x + kidWidth - footInset <= $0.maxX }
        }
        /// The place nearest `x` inside `range` where a child stands on a card; nil if there's none.
        func settle(_ x: CGFloat, in range: ClosedRange<CGFloat>) -> CGFloat? {
            let edges = topRow.flatMap { [$0.minX - footInset, $0.maxX - kidWidth + footInset] }
            return ([x] + edges).map { min(max($0, range.lowerBound), range.upperBound) }
                .filter(onCard)
                .min { abs($0 - x) < abs($1 - x) }
        }
        let girl = settle(max(base.stopX, girlLow), in: girlLow...(limit - 2 * kidWidth - closest)) ?? max(base.stopX, girlLow)
        let boyLow = girl + kidWidth + closest
        let boy = settle(girl + kidWidth + spacing, in: boyLow...max(boyLow, limit - kidWidth)) ?? girl + kidWidth + spacing
        let plan = VisitPlan(enterX: max(base.enterX, girl), stopX: girl, gaps: base.gaps, spriteWidth: boy + kidWidth - girl,
                             fades: base.fades, speed: base.speed, stepPeriod: base.stepPeriod, stay: base.stay)
        return (plan, boy - girl)
    }
}

extension VisitPlan {
    /// The pair walks at 30 pt/s, a step every 0.16 s, hopping the gaps between cards.
    static func children(tiles: [CGRect], gridWidth: CGFloat, placement: DecorationScenePlacement, anchorWidth: CGFloat,
                         kidWidth: CGFloat) -> VisitPlan {
        home(tiles: tiles, gridWidth: gridWidth, placement: placement, anchorWidth: anchorWidth,
             spriteWidth: 2 * kidWidth + ChildrenVisit.spacing, speed: 30, hops: true, stepPeriod: 0.16, stay: ChildrenVisit.stay)
    }
}

/// The game: four throws of the chhoung, 0.7 s each, girl first. `since` is seconds since the
/// children stopped.
enum ChholChhoung {
    static let start: TimeInterval = 0.8
    static let throwTime: TimeInterval = 0.7

    /// Who's throwing and how far along the throw is (0…1); nil outside the game.
    static func toss(at since: TimeInterval) -> (fromGirl: Bool, progress: Double)? {
        guard since >= start, since < ChildrenVisit.greetingStart else { return nil }
        let thrown = (since - start) / throwTime
        let index = Int(thrown.rounded(.down))
        return (index % 2 == 0, thrown - Double(index))
    }

    /// How high the chhoung is above the line between the children's hands.
    static func height(progress: Double) -> Double { sin(.pi * progress) * 16 }

    /// Whether a child has their arms up: throwing at the start of a throw, catching at its end,
    /// and taking turns to wave once the game is over.
    static func armsUp(girl: Bool, at since: TimeInterval) -> Bool {
        if let toss = toss(at: since) {
            let throwing = toss.fromGirl == girl
            return throwing ? toss.progress < 0.25 : toss.progress > 0.75
        }
        guard since >= ChildrenVisit.greetingStart, since < ChildrenVisit.stay else { return false }
        let beat = Int(since / 0.25) % 2
        return girl ? beat == 1 : beat == 0
    }
}

extension SkyFlight {
    /// The khleng ek kite, its tails trailing behind it.
    static let kite = SkyFlight(spriteWidth: 17, lead: 50, tail: 30, top: 6)
}

// MARK: - Petals, village and flags

/// Small six-petal rumdul flowers drifting down behind the open notch's cards, the same every time.
enum FallingPetals {
    struct Petal {
        let x: Double, y: Double, size: Double, speed: Double, sway: Double, phase: Double
        let rotation: Double, spin: Double
        /// Index into the season's four petal colours.
        let color: Int
        let opacity: Double
    }

    static let layout: [Petal] = {
        var random = DecorationRandom(seed: 0x83D)
        return (0..<26).map { _ in
            Petal(x: random.next(), y: random.next(), size: 1.4 + random.next() * 1.1, speed: 7 + random.next() * 7,
                  sway: 4 + random.next() * 6, phase: random.next() * 6.28, rotation: random.next() * 6.28,
                  spin: (random.next() - 0.5) * 1.6, color: min(3, Int(random.next() * 4)), opacity: 0.6 + random.next() * 0.35)
        }
    }()
}

/// The village along the open notch's bottom edge: sugar palms, stilt houses and the odd pagoda
/// spire, left to right.
enum VillageSkyline {
    enum Kind { case palm, house, spire }

    struct Item {
        /// Across the bottom edge, 0 at the left and 1 at the right.
        let u: Double
        let kind: Kind
        /// Height and width, as a share of the usual size.
        let height: Double, width: Double
    }

    static let layout: [Item] = {
        var random = DecorationRandom(seed: 77)
        var items: [Item] = []
        var u = 0.02
        while u < 0.98 {
            let pick = random.next()
            items.append(Item(u: u, kind: pick < 0.45 ? .palm : pick < 0.85 ? .house : .spire,
                              height: 0.7 + random.next() * 0.3, width: 0.8 + random.next() * 0.4))
            u += 0.035 + random.next() * 0.045
        }
        return items
    }()
}

/// A string of little triangle flags: gently sagging scallops from `left` to `right`, with the
/// flags hanging from it in turn through the five festival colours.
enum Bunting {
    struct Flag {
        /// Where the flag hangs from the string.
        let point: CGPoint
        /// Index into the five festival colours.
        let color: Int
    }

    static func layout(left: CGFloat, right: CGFloat, y: CGFloat, sag: CGFloat, span: CGFloat, flagWidth: CGFloat,
                       colorOffset: Int) -> (scallops: [(start: CGPoint, control: CGPoint, end: CGPoint)], flags: [Flag]) {
        guard right > left else { return ([], []) }
        let count = max(1, Int(((right - left) / span).rounded()))
        let step = (right - left) / CGFloat(count)
        var scallops: [(start: CGPoint, control: CGPoint, end: CGPoint)] = []
        var flags: [Flag] = []
        var color = colorOffset
        for index in 0..<count {
            let start = CGPoint(x: left + CGFloat(index) * step, y: y), end = CGPoint(x: start.x + step, y: y)
            let control = CGPoint(x: (start.x + end.x) / 2, y: y + sag * 2)
            scallops.append((start, control, end))
            let perScallop = max(1, Int(step / (flagWidth + 2.2)))
            for flag in 0..<perScallop {
                let u = (CGFloat(flag) + 0.5) / CGFloat(perScallop)
                let a = (1 - u) * (1 - u), b = 2 * (1 - u) * u, c = u * u
                flags.append(Flag(point: CGPoint(x: a * start.x + b * control.x + c * end.x, y: a * start.y + b * control.y + c * end.y),
                                  color: color % 5))
                color += 1
            }
        }
        return (scallops, flags)
    }
}

// MARK: - Light colours

enum KhmerNewYearLightColors: String, CaseIterable, Identifiable, Codable {
    case festival, gold, lotus

    var id: String { rawValue }

    var title: String {
        switch self {
        case .festival: return "Festival"
        case .gold: return "Gold"
        case .lotus: return "Lotus"
        }
    }

    /// Colour (0–255) and opacity of bulb `index` of `count` at time `t` (seconds): the five
    /// festival colours cycling, twinkling gold, or lotus pink and white.
    func rgba(index: Int, count: Int, t: Double) -> (r: Double, g: Double, b: Double, a: Double) {
        let i = Double(index)
        switch self {
        case .festival:
            let palette: [(Double, Double, Double)] = [(242, 193, 78), (214, 52, 92), (150, 100, 230), (70, 200, 120), (92, 192, 240)]
            let colour = palette[(index + Int((t * 1.25).rounded(.down))) % 5]
            return (colour.0, colour.1, colour.2, 0.78 + 0.22 * sin(t * 3 + i))
        case .gold:
            return (255, 200, 80, 0.6 + 0.4 * (0.5 + 0.5 * sin(t * 2.2 + i * 2.399)))
        case .lotus:
            let a = 0.7 + 0.3 * (0.5 + 0.5 * sin(t * 1.6 + i * 1.3))
            return index % 2 == 1 ? (255, 246, 236, a) : (255, 150, 190, a)
        }
    }
}
