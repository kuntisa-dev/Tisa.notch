//
//  HalloweenSprites.swift
//  TisaDynamicIsland
//
//  The pixel art for the Halloween decorations, cute rather than creepy: the chubby ghost, the
//  smiling jack-o'-lantern, candy, the black cat, the witch and her bats, the spider and the
//  tab's witch hat, with the colour each letter stands for. Drawn with PixelArt.swift, snapped
//  to whole device pixels so the edges stay crisp.
//

import SwiftUI

enum HalloweenSprites {
    /// Points per sprite pixel for the ghost, pumpkin, candy, cat, spider and hat.
    static let pixel: CGFloat = 1.25
    /// Points per sprite pixel for the witch and bats, which fly further away.
    static let witchPixel: CGFloat = 1

    // MARK: Ghost

    private static let ghostTop = [
        "....WWWWWW....",
        "..WWWWWWWWWW..",
        ".WWWWWWWWWWWW.",
        ".WWWKKWWKKWWW.",
        "WWWWKKWWKKWWWW",
        "WWWWWWWWWWWWWW",
        "WWWsWWWWWWsWWW",
    ]
    static let ghostA = PixelSprite(ghostTop + ["WWWWWWKKWWWWWW", "WWWWWWWWWWWWWW", "WWWWWWWWWWWWWW", "WWWWWWWWWWWWWW",
                                                "WW.WWWW.WWWW.W", "W...WW...WW..."])
    static let ghostB = PixelSprite(ghostTop + ["WWWWWWKKWWWWWW", "WWWWWWWWWWWWWW", "WWWWWWWWWWWWWW", "WWWWWWWWWWWWWW",
                                                "W.WWWW.WWWW.WW", "...WW...WW...W"])
    /// Mouth open for "Boo!".
    static let ghostBoo = PixelSprite(ghostTop + ["WWWWWKKKKWWWWW", "WWWWWKKKKWWWWW", "WWWWWWKKWWWWWW", "WWWWWWWWWWWWWW",
                                                  "WW.WWWW.WWWW.W", "W...WW...WW..."])

    // MARK: Scene

    /// "F" marks the carved face, which flickers with the candle.
    static let pumpkin = PixelSprite([
        "......gG.....",
        ".....gG......",
        "..OOOOOOOOO..",
        ".OOOoOOOoOOO.",
        "OOOFFOOOFFOOO",
        "OOOFFOOOFFOOO",
        "OOoOOOFOOOoOO",
        "OOOFOFOFOFOOO",
        "OOOOFFFFFOOOO",
        ".OOOOOOOOOOO.",
        "..ooooooooo..",
    ])
    /// "Q" is the wrapper's twists and "C" the sweet; each candy recolours both.
    static let candy = PixelSprite(["Q.CCC.Q", "QQCCCQQ", "Q.CCC.Q"])
    private static let catTop = [
        ".c.....c...",
        ".cc...cc...",
        ".ccccccc...",
        ".cEcccEc...",
        ".cccpccc...",
        "..ccccc....",
        "..cccccc...",
        ".cccccccc..",
    ]
    /// "E" marks the eyes, which blink; the two frames flick the tail.
    static let catA = PixelSprite(catTop + [".cccccccc.c", ".cccccccc.c", ".ccccccccc.", "..cc..cc..."])
    static let catB = PixelSprite(catTop + [".cccccccc..", ".ccccccccc.", ".cccccccccc", "..cc..cc..."])

    // MARK: Witch, bats and spider

    static let witch = PixelSprite([
        "........K",
        ".......KKK",
        "......KKKKK",
        "......KKPKK",
        "....KKKKKKKKK",
        "......hSSSS",
        ".....hhSSKS",
        ".....hhSSsS",
        "......PPPPP",
        "......PPPPPPS",
        "TTTTTBBBBBBBBBBBBBBBBB",
        "TTTTTT.PPPP",
        ".TTTTT..KK",
    ])
    static let batA = PixelSprite(["V.....V", "VV.V.VV", ".VVVVV.", "..V.V.."])
    static let batB = PixelSprite(["...V...", ".VVVVV.", "VV.V.VV", "V.....V"])
    static let spiderA = PixelSprite(["V.V...V.V", ".V.VVV.V.", "..VVVVV..", "VVVWVWVVV", ".V.VVV.V.", "V.V...V.V"])
    static let spiderB = PixelSprite([".V.....V.", "V.VVVVV.V", "..VVVVV..", "VVVWVWVVV", "V.VVVVV.V", ".V.....V."])

    /// Outlined in lilac so the dark hat shows on any tab highlight.
    static let hat = PixelSprite(["....k....", "...kk....", "...kkk...", "..kkOkk..", "..kkkkk..", "kkkkkkkkk"])
        .outlined(with: "V")

    // MARK: Colours

    static let palette: [Character: Color] = [
        "K": PixelArt.rgb(0x1E1B24), "k": PixelArt.rgb(0x2D2440), "W": .white, "w": PixelArt.rgb(0xDFE6FF),
        "s": PixelArt.rgb(0xFFB3C7), "O": PixelArt.rgb(0xFF8A1F), "o": PixelArt.rgb(0xD9640F), "g": PixelArt.rgb(0x2F7A3A),
        "G": PixelArt.rgb(0x4CAF50), "F": PixelArt.rgb(0xFFD24A), "Y": PixelArt.rgb(0xFFD24A), "c": PixelArt.rgb(0x4A3F66),
        "E": PixelArt.rgb(0xC8F05A), "p": PixelArt.rgb(0xFF8FB1), "P": PixelArt.rgb(0x7B4BC4), "h": PixelArt.rgb(0xFF8A1F),
        "S": PixelArt.rgb(0xFFD9BD), "B": PixelArt.rgb(0x8A5A3B), "T": PixelArt.rgb(0xE8C26A), "V": PixelArt.rgb(0x7A5BB5),
        "Q": PixelArt.rgb(0xFF7AD9), "C": PixelArt.rgb(0xFFD1F0),
    ]
}

/// The tiny pixel witch hat on the selected tab (Spooky and Full).
struct HalloweenTabHat: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let sprite = HalloweenSprites.hat
        let p = PixelArt.snapped(HalloweenSprites.pixel, displayScale: displayScale)
        Canvas { context, _ in
            context.draw(sprite, at: .zero, pixel: HalloweenSprites.pixel, displayScale: displayScale,
                         palette: HalloweenSprites.palette)
        }
        .frame(width: CGFloat(sprite.width) * p, height: CGFloat(sprite.height) * p)
        .allowsHitTesting(false)
    }
}
