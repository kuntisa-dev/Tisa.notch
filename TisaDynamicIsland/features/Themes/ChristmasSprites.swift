//
//  ChristmasSprites.swift
//  TisaDynamicIsland
//
//  The pixel art for the Christmas decorations: Santa walking, waving and crouching, the
//  sleigh and reindeer, the tree, the snowman, a gift and the tab hat, with the colour each
//  letter stands for. Drawn with PixelArt.swift, snapped to whole device pixels so the edges
//  stay crisp.
//

import SwiftUI

enum ChristmasSprites {
    /// Points per sprite pixel for Santa, the tree, the snowman, gifts and the hat.
    static let pixel: CGFloat = 1.25
    /// Points per sprite pixel for the sleigh and reindeer, which fly further away.
    static let sleighPixel: CGFloat = 1

    // MARK: Santa

    private static let head = [
        "..........WW....",
        "......RRRRWW....",
        ".....RRRRRR.....",
        "....RRRRRRRR....",
        "...WWWWWWWWWW...",
        "...SSSSSSSSSS...",
        "...SSKSSSSKSS...",
        "...SSKSSSSKSS...",
        "...SsSSNNSSsS...",
        "..WWWWWSSWWWWW..",
        "..WWWWWWWWWWWW..",
    ]
    private static let body = [
        ".RRWWWWWWWWWWRR.",
        "MRRRWWWWWWWWRRRM",
        "MRRRRWWWWWWRRRRM",
        "..KKKKKYYKKKKK..",
        "..RRRRRRRRRRRR..",
    ]
    static let walkA = PixelSprite(head + body + ["..RRRR....RRRR..", ".KKKKK....KKKKK."])
    static let walkB = PixelSprite(head + body + ["...RRRR..RRRR...", "...KKKK..KKKK..."])
    /// Right arm up beside his head; the two frames move the mitten up and down.
    static let waveA = walkB.patched(armUp(mittenRows: [4, 5], armRows: [6, 7, 8, 9, 10]))
    static let waveB = walkB.patched(armUp(mittenRows: [5, 6], armRows: [7, 8, 9, 10]))
    static let crouch = PixelSprite(head + [
        ".RRWWWWWWWWWWRR.",
        ".RRRWWWWWWWWRRR.",
        "MMRRRWWWWWWRRRMM",
        "..KKKKKYYKKKKK..",
        ".KKKKK....KKKKK.",
    ])

    private static func armUp(mittenRows: [Int], armRows: [Int]) -> [(row: Int, column: Int, character: Character)] {
        mittenRows.flatMap { [(row: $0, column: 14, character: Character("M")), (row: $0, column: 15, character: Character("M"))] }
            + armRows.flatMap { [(row: $0, column: 14, character: Character("R")), (row: $0, column: 15, character: Character("R"))] }
            + [(row: 12, column: 15, character: "."), (row: 13, column: 15, character: ".")]
    }

    // MARK: Sleigh and reindeer

    static let sleigh = PixelSprite([
        ".......WW",
        ".......WWRRRR",
        "........RRRRRR",
        ".......WWWWWWWW",
        ".PPP...SSSSSSSS",
        "PPPPP..SKSSSKSS",
        "PPPPP..SsSNNSsS",
        ".PPP..WWWWSSWWWW",
        "......WWWWWWWWWW",
        "YY..RRRWWWWWWWRRRM..YY",
        "YRRRRRRRRRRRRRRRRRRRRY",
        ".YRRRRRRRRRRRRRRRRRRY",
        "..YrrrrrrrrrrrrrrrrY.Y",
        "...Y......Y......Y..Y",
        "YYYYYYYYYYYYYYYYYYYYY",
    ])
    private static let deerTop = [
        "..........B.B...",
        "..........BBB.B.",
        "...........BBBB.",
        "..........bbb...",
        "..........bKbbX.",
        "..........bbbb..",
        ".b..bbbbbbbbb...",
        "..bbbbbbbbbbb...",
        "..bbvvvvbbbb....",
    ]
    static let deerA = PixelSprite(deerTop + ["..b.b.....b.b...", ".b...b...b...b.."])
    static let deerB = PixelSprite(deerTop + ["...bb.....bb....", "...b.b....b.b..."])

    // MARK: Scene

    /// "O" marks the ornaments, which twinkle.
    static let tree = PixelSprite([
        "......Y......",
        ".....YYY.....",
        "......Y......",
        ".....gGg.....",
        "....gGOGg....",
        "...gGGGGGg...",
        "....WWGWW....",
        "...gGGOGGg...",
        "..gGOGGGGOg..",
        ".gGGGGGGGGGg.",
        "..WWWGGGWWW..",
        "..gGGGOGGGg..",
        ".gGOGGGGGOGg.",
        "gGGGGGOGGGGGg",
        "WWWWWWWWWWWWW",
        ".....TTT.....",
    ])
    /// "E" marks the eyes, which blink.
    static let snowman = PixelSprite([
        "...KKKKK...",
        "...KKKKK...",
        "...RRRRR...",
        "..KKKKKKK..",
        "...WWWWW...",
        "..WWEWEWW..",
        "..WWWCCWW..",
        "...WWWWW...",
        "..RRRRRRR..",
        "T.WWWWWWR.T",
        ".TWWWKWWWT.",
        ".WWWWWWWWW.",
        ".WWWWKWWWW.",
        ".wWWWWWWWw.",
        "..wwwwwww..",
    ])
    /// "Q" is the box and "Y" the ribbon; each gift recolours both.
    static let gift = PixelSprite(["..Y.Y..", "...Y...", "QQQYQQQ", "QQQYQQQ", "QQQYQQQ", "QQQYQQQ"])
    /// Outlined so it shows on any tab highlight, red ones included.
    static let hat = PixelSprite([".......WW", ".....RRWW", "...RRRR..", "..RRRRR..", ".RRRRRR..", "WWWWWWWW."])
        .outlined(with: "K")

    // MARK: Colours

    static let palette: [Character: Color] = [
        "R": PixelArt.rgb(0xE23A44), "r": PixelArt.rgb(0xA2202C), "W": .white, "w": PixelArt.rgb(0xCFE0EE),
        "S": PixelArt.rgb(0xFFD9BD), "s": PixelArt.rgb(0xFF9D9D), "N": PixelArt.rgb(0xF0957C), "K": PixelArt.rgb(0x1E1B24), "E": PixelArt.rgb(0x1E1B24),
        "Y": PixelArt.rgb(0xFFCC3D), "M": PixelArt.rgb(0x1F8A4C), "G": PixelArt.rgb(0x35A862), "g": PixelArt.rgb(0x1E7040), "T": PixelArt.rgb(0x7B4B2B),
        "U": PixelArt.rgb(0x58B8FF), "C": PixelArt.rgb(0xFF8A1F), "b": PixelArt.rgb(0x8A5A3B), "B": PixelArt.rgb(0xCFA478), "v": PixelArt.rgb(0xEEDFC8),
        "X": PixelArt.rgb(0xFF2B2B), "P": PixelArt.rgb(0xA3713F), "Q": PixelArt.rgb(0xE23A44),
    ]
}

/// The tiny pixel Santa hat on the selected tab (Festive and Full).
struct ChristmasTabHat: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let sprite = ChristmasSprites.hat
        let p = PixelArt.snapped(ChristmasSprites.pixel, displayScale: displayScale)
        Canvas { context, _ in
            context.draw(sprite, at: .zero, pixel: ChristmasSprites.pixel, displayScale: displayScale,
                         palette: ChristmasSprites.palette)
        }
        .frame(width: CGFloat(sprite.width) * p, height: CGFloat(sprite.height) * p)
        .allowsHitTesting(false)
    }
}
