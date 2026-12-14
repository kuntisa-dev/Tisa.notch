//
//  KhmerNewYearSprites.swift
//  TisaDynamicIsland
//
//  The 16-bit pixel art for Khmer New Year: a boy and a girl in traditional clothes (he in a
//  maroon sampot chang kben with a krama over his shoulder, she in a purple top with a gold sbai
//  and a green sampot), the pagoda, a sand stupa, the sugar palm, the khleng ek kite and the tab's
//  krama bow, with the colour each letter stands for. Drawn with PixelArt.swift, snapped to whole
//  device pixels so the edges stay crisp.
//

import SwiftUI

enum KhmerNewYearSprites {
    /// Points per sprite pixel for the children, pagoda, stupas, palm and bow.
    static let pixel: CGFloat = 1.25
    /// Points per sprite pixel for the kite, which flies further away.
    static let kitePixel: CGFloat = 1

    // MARK: Children

    /// Arms raised to throw, catch or wave; `sleeve` is the top's colour.
    private static func armsUp(sleeve: Character) -> [(row: Int, column: Int, character: Character)] {
        [(8, 1, "."), (9, 1, "."), (10, 1, "."), (8, 10, "."), (9, 10, "."), (10, 10, "."),
         (4, 1, "S"), (5, 1, "S"), (6, 2, "S"), (7, 1, sleeve), (4, 10, "S"), (5, 10, "S"), (6, 9, "S"), (7, 10, sleeve)]
    }

    private static let boyTop = [
        "....HHHH....", "...HHHHHH...", "...HSSSSH...", "...SKSSKS...", "...SSSSSS...", "....SmmS....", ".....SS.....",
        "..WWWWWWWW..", ".SWCWCWWWWS.", ".SWWCWCWWWS.", ".SWWWWWWWWS.", "..MMMMMMMM..", "..MMYMMYMM..", "..MMMMMMMM..",
    ]
    static let boyA = PixelSprite(boyTop + ["..MM....MM..", "..SS....SS.."])
    static let boyB = PixelSprite(boyTop + ["....MMMM....", "....S..S...."])
    static let boyStand = PixelSprite(boyTop + ["...MM..MM...", "...SS..SS..."])
    static let boyUp = boyStand.patched(armsUp(sleeve: "W"))

    private static let girlTop = [
        "....YHHY....", "...HHHHHH...", "...HSSSSH...", "..HSKSSKSH..", "..HSsSSsSH..", "..H.SmmS.H..", ".....SS.....",
        "..YYPPPPPP..", ".SPYYPPPPPS.", ".SPPYYPPPPS.", ".SPPPYYPPPS.", "..GGGGGGGG..", "..GGYGGYGG..", "..GGGGGGGG..",
    ]
    static let girlA = PixelSprite(girlTop + ["...GGGGGG...", "...S....S..."])
    static let girlB = PixelSprite(girlTop + ["...GGGGGG...", "....S..S...."])
    static let girlStand = girlB
    static let girlUp = girlStand.patched(armsUp(sleeve: "P"))
    /// Crouching to pat a sand stupa into shape.
    static let girlCrouch = PixelSprite(Array(girlTop.prefix(11)) + ["..GGGGGGGG..", ".GGGGGGGGGG.", ".SS......SS."])

    // MARK: Scene

    /// "Y" marks the gold, which shimmers.
    static let pagoda = PixelSprite([
        "........Y........", "........Y........", ".......YYY.......", ".......RyR.......", ".....YRRRRRY.....",
        "......RRRRR......", "...Y.RRRRRRR.Y...", "....RRRRRRRRR....", "..YRRrrrrrrrRRY..", "...rrrrrrrrrrr...",
        "...WWWWWWWWWWW...", "...WYWWWMWWWYW...", "...WWWWMMMWWWW...", "...WYWWMMMWWYW...", "...WWWWMMMWWWW...",
        ".yyyyyyyyyyyyyyy.", "TTTTTTTTTTTTTTTTT",
    ])
    /// A sand stupa (ភ្នំខ្សាច់); "F" is its little flag, which each stupa recolours.
    static let stupa = PixelSprite(["..FF.", "..n..", "..T..", ".TTT.", "TTtTT"])
    /// The two frames sway the fronds.
    static let palmA = PixelSprite([
        "..g...g...g..", ".gGg.gGg.gGg.", "gGGGgGGGgGGGg", ".gGGGGGGGGGg.", "gG.gGGGGGg.Gg", "g...gnnng...g",
        "....n.n.n....", "......n......", "......n......", "......n......", "......n......", "......n......",
        "......n......", "......n......", "......n......", "......n......", ".....nnn.....",
    ])
    static let palmB = PixelSprite(palmA.rows.enumerated().map { $0.offset < 5 ? "." + $0.element.dropLast() : $0.element })

    // MARK: Kite and bow

    static let kite = PixelSprite([
        "........Y........", ".YY.....Y.....YY.", "YMMYY...Y...YYMMY", ".YMMMYY.Y.YYMMMY.", "..YMMMMYYYMMMMY..",
        "...YYMMMPMMMYY...", ".....YYMPMYY.....", ".......YPY.......", "........Y........",
    ])
    /// A krama-check bow, outlined so it shows on any tab highlight.
    static let bow = PixelSprite(["CC.....CC", "CWCC.CCWC", "CCWCYCWCC", "CWCYYYCWC", "CCWCYCWCC", "CWCC.CCWC", "CC.C.C.CC"])
        .outlined(with: "K")

    // MARK: Colours

    static let palette: [Character: Color] = [
        "K": PixelArt.rgb(0x1E1B24), "H": PixelArt.rgb(0x2A1A14), "S": PixelArt.rgb(0xC98E62), "s": PixelArt.rgb(0xE58F7A),
        "m": PixelArt.rgb(0xA8463C), "W": .white, "w": PixelArt.rgb(0xEFE6D2), "M": PixelArt.rgb(0x8C1C3A),
        "P": PixelArt.rgb(0x6B3FA0), "G": PixelArt.rgb(0x3FAE6A), "g": PixelArt.rgb(0x23774A), "Y": PixelArt.rgb(0xF2C14E),
        "y": PixelArt.rgb(0xC8962A), "B": PixelArt.rgb(0x5CC0F0), "R": PixelArt.rgb(0xC8452C), "r": PixelArt.rgb(0x8F2D1F),
        "T": PixelArt.rgb(0xE3C48F), "t": PixelArt.rgb(0xC9A66B), "n": PixelArt.rgb(0x6B4A2B), "C": PixelArt.rgb(0xD8323C),
        "F": PixelArt.rgb(0x8C1C3A),
    ]

    /// The five festival colours: gold, maroon, purple, green and sky blue, for the flags.
    static let festival: [Color] = [PixelArt.rgb(0xF2C14E), PixelArt.rgb(0xC0305A), PixelArt.rgb(0x8A5CD0), PixelArt.rgb(0x3FAE6A),
                                    PixelArt.rgb(0x5CC0F0)]
}

/// The tiny krama bow on the selected tab (Festive and Full).
struct KhmerTabBow: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let sprite = KhmerNewYearSprites.bow
        let p = PixelArt.snapped(KhmerNewYearSprites.pixel, displayScale: displayScale)
        Canvas { context, _ in
            context.draw(sprite, at: .zero, pixel: KhmerNewYearSprites.pixel, displayScale: displayScale,
                         palette: KhmerNewYearSprites.palette)
        }
        .frame(width: CGFloat(sprite.width) * p, height: CGFloat(sprite.height) * p)
        .allowsHitTesting(false)
    }
}
