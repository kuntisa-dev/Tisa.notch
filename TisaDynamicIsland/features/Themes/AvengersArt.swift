import SwiftUI

extension AvengersColors {
    var lights: [Color] {
        switch self {
        case .theme:
            let accent = Color.effectiveAccent
            let deep = accent.mix(with: .black, by: 0.35)
            return [accent, deep, accent.mix(with: .white, by: 0.55), deep]
        case .arc: return [0x53E8FF, 0x458BFF, 0xA0FBFF, 0x458BFF].map(PixelArt.rgb)
        case .armor: return [0xFF354E, 0xFF883D, 0xFFE789, 0xFF883D].map(PixelArt.rgb)
        case .infinity: return [0xFF475C, 0xFFA131, 0xFFE55A, 0x47F491, 0x3CC4FF, 0xBE6CFF].map(PixelArt.rgb)
        }
    }
}

enum AvengersArt {
    static func palette(_ colors: AvengersColors) -> [Character: Color] {
        let lights = colors.lights
        return [
            "k": PixelArt.rgb(0x070D22), "b": PixelArt.rgb(0x172D4B), "s": PixelArt.rgb(0x43688F),
            "m": PixelArt.rgb(0x8DAFD0), "w": PixelArt.rgb(0xE8FBFF), "r": PixelArt.rgb(0xF32B48),
            "g": PixelArt.rgb(0xFFCA59), "a": lights[0], "c": lights[1], "l": lights[2]
        ]
    }

    static let badge = PixelSprite([
        "............wwww..",
        "......aaaalwwwww..",
        "....aacccclww.ww..",
        "...ac....lww..ww..",
        "..ac....lww...wwa.",
        ".ac....lww....wwca",
        ".a....lww.....ww.a",
        "ac...lww.....w...a",
        "ac..lwwwwwwwwww..a",
        "ac..ammmmmmmwww..a",
        ".a.amw.......w..ca",
        ".camm........mm.a.",
        "..mm.........mmac.",
        ".mm.cc.......mac..",
        "mm...caaaaaaac...."
    ])

    // A cantilevered glass tower with stepped landing decks and a red beacon.
    static let tower = PixelSprite([
        "...........r.....",
        "...........m.....",
        "..........ws.....",
        ".........wms.....",
        "........wams.....",
        ".......waabs.....",
        "......wacwbs.....",
        ".....wacwwbsm....",
        "....wacwbwbsmm...",
        "...wacwwwwbsaawww",
        "..wacwbbbwssmmaa.",
        ".wwwwwwmmmmssbb..",
        "..llllllaaaac....",
        "....mabccsbs.....",
        "....wabbcbbs.....",
        "...mwacbsacs.....",
        "...swabbsabs.....",
        "...swabbscbs.....",
        "..mswacbsacs.....",
        "..bswabbscbsm....",
        ".mbswacbsacss....",
        ".ssswabbscbssm...",
        "maaaaaaaaccccss.."
    ]).outlined(with: "k")

    static let jet = PixelSprite([
        "...ssm.........",
        "....wmsb.......",
        ".....wamsb.....",
        "..sm..wammsbb.....",
        "...msbbwwwwwwwwm.....",
        "....mwmmmmmmmaacbbs...",
        "...bssbbbbbbsssssssmwmm..",
        ".lawwwwwwwmmmmmmmmssssssmm",
        "..acsbbbrrrssssssbbbbbkk.",
        "...bmmmmmssbbbbkkk....",
        "..lammmssbbkkk...",
        "...bswwmskk....",
        "....wmskk......",
        "...mskk........"
    ]).outlined(with: "k")

    static func glow(in context: GraphicsContext, at point: CGPoint, radius: CGFloat, color: Color) {
        let box = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: box), with: .radialGradient(Gradient(colors: [color, color.opacity(0)]),
                                                               center: point, startRadius: 0, endRadius: radius))
    }

    /// Iron Man's arc reactor where the HUD line meets the bottom: a dark casing, a ring of lit
    /// coils and a bright triangle core. Scaled down for the closed notch.
    static func reactor(in context: GraphicsContext, center: CGPoint, size: CGFloat, lights: [Color]) {
        var ctx = context
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: size, y: size)
        glow(in: ctx, at: .zero, radius: 15, color: lights[0].opacity(0.5))
        let casing = Path(ellipseIn: CGRect(x: -7.5, y: -7.5, width: 15, height: 15))
        ctx.fill(casing, with: .color(PixelArt.rgb(0x05070F)))
        ctx.stroke(casing, with: .color(lights[0].opacity(0.7)), lineWidth: 1.2)
        for i in 0..<10 {
            let from = Double(i) * 36 + 5
            var coil = Path()
            coil.addArc(center: .zero, radius: 5.2, startAngle: .degrees(from), endAngle: .degrees(from + 26), clockwise: false)
            ctx.stroke(coil, with: .color(lights[2]), lineWidth: 1.8)
        }
        glow(in: ctx, at: .zero, radius: 5, color: .white.opacity(0.85))
        var core = Path()
        core.addLines([CGPoint(x: 0, y: 3.2), CGPoint(x: -2.8, y: -1.6), CGPoint(x: 2.8, y: -1.6)])
        core.closeSubpath()
        ctx.fill(core, with: .color(lights[2].opacity(0.7)))
        ctx.stroke(core, with: .color(.white), lineWidth: 0.9)
    }

    /// Doctor Strange's sigil: a gold circle around two crossed squares, 14 pt across.
    static func sigil(in context: GraphicsContext, center: CGPoint) {
        var ctx = context
        ctx.translateBy(x: center.x, y: center.y)
        let gold = PixelArt.rgb(0xFFE28A), amber = PixelArt.rgb(0xFF871A)
        glow(in: ctx, at: .zero, radius: 9, color: amber.opacity(0.45))
        let circle = Path(ellipseIn: CGRect(x: -6.3, y: -6.3, width: 12.6, height: 12.6))
        ctx.fill(circle, with: .color(.black))
        ctx.stroke(circle, with: .color(gold), lineWidth: 1.3)
        for turn in [0.0, 45.0] {
            var square = ctx
            square.rotate(by: .degrees(turn))
            square.stroke(Path(CGRect(x: -3.1, y: -3.1, width: 6.2, height: 6.2)), with: .color(amber), lineWidth: 0.9)
        }
        ctx.fill(Path(ellipseIn: CGRect(x: -1.1, y: -1.1, width: 2.2, height: 2.2)), with: .color(gold))
    }

    /// Thor's hammer with a spark off its head, 16 pt wide and 14 pt tall.
    static func hammer(in context: GraphicsContext, center: CGPoint) {
        var ctx = context
        ctx.translateBy(x: center.x, y: center.y)
        let violet = PixelArt.rgb(0xB1A0FF), ink = PixelArt.rgb(0x10131E)
        glow(in: ctx, at: CGPoint(x: 0, y: -3), radius: 9, color: violet.opacity(0.5))
        let handle = Path(roundedRect: CGRect(x: -1.1, y: -0.5, width: 2.2, height: 7.3), cornerRadius: 0.6)
        ctx.fill(handle, with: .color(PixelArt.rgb(0x7A4E36)))
        ctx.stroke(handle, with: .color(ink), lineWidth: 0.7)
        for y in [1.6, 3.4] {
            ctx.fill(Path(CGRect(x: -1.1, y: y, width: 2.2, height: 0.7)), with: .color(PixelArt.rgb(0x3E2A22)))
        }
        let head = Path(roundedRect: CGRect(x: -5.5, y: -6.5, width: 11, height: 6), cornerRadius: 1)
        ctx.fill(head, with: .linearGradient(Gradient(colors: [PixelArt.rgb(0xEEF4FA), PixelArt.rgb(0x7E8FA6)]),
                                             startPoint: CGPoint(x: 0, y: -6.5), endPoint: CGPoint(x: 0, y: -0.5)))
        ctx.stroke(head, with: .color(ink), lineWidth: 0.8)
        for x in [-3.3, 3.3] {
            ctx.stroke(Path(CGRect(x: x - 0.35, y: -6.5, width: 0.7, height: 6)), with: .color(ink.opacity(0.6)), lineWidth: 0.5)
        }
        var spark = Path()
        spark.addLines([CGPoint(x: 5.5, y: -5), CGPoint(x: 7.6, y: -6.4), CGPoint(x: 6.6, y: -3.4), CGPoint(x: 8.2, y: -4.4)])
        ctx.stroke(spark, with: .color(violet), lineWidth: 0.9)
    }

    /// A round shield: rings in the frame's colour and white around a blue centre with a star.
    static func shield(in context: GraphicsContext, center: CGPoint, radius r: CGFloat, lights: [Color]) {
        let rings: [(CGFloat, Color)] = [(1, PixelArt.rgb(0x0A0E1C)), (0.88, lights[0]), (0.68, .white),
                                         (0.5, lights[0]), (0.34, PixelArt.rgb(0x2E5CC8))]
        for (scale, color) in rings {
            let ring = r * scale
            context.fill(Path(ellipseIn: CGRect(x: center.x - ring, y: center.y - ring, width: 2 * ring, height: 2 * ring)),
                         with: .color(color))
        }
        var star = Path()
        let points = (0..<10).map { i -> CGPoint in
            let angle = Double(i) * .pi / 5 - .pi / 2
            let reach = r * (i.isMultiple(of: 2) ? 0.3 : 0.13)
            return CGPoint(x: center.x + cos(angle) * reach, y: center.y + sin(angle) * reach)
        }
        star.addLines(points)
        star.closeSubpath()
        context.fill(star, with: .color(.white))
    }
}
