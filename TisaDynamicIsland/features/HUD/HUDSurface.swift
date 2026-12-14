import Defaults
import SwiftUI

extension HUDLookChoice: Defaults.Serializable {}

private struct ArmorPlate: Shape {
    func path(in r: CGRect) -> Path {
        let cut = min(7, r.height * 0.32, r.width / 4)
        var path = Path()
        path.addLines([CGPoint(x: r.minX + cut, y: r.minY), CGPoint(x: r.maxX - cut, y: r.minY),
                       CGPoint(x: r.maxX, y: r.minY + cut), CGPoint(x: r.maxX, y: r.maxY - cut),
                       CGPoint(x: r.maxX - cut, y: r.maxY), CGPoint(x: r.minX + cut, y: r.maxY),
                       CGPoint(x: r.minX, y: r.maxY - cut), CGPoint(x: r.minX, y: r.minY + cut)])
        path.closeSubpath()
        return path
    }
}

struct HUDSurface: ViewModifier {
    @DecorationModes private var seasons
    @Default(.hudLook) private var look
    @Default(.themeGlowTiles) private var glow
    @Default(.notchTheme) private var theme
    @Default(.cardGlassChoice) private var glass
    var capsule = false

    @ViewBuilder func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let _ = glass
        switch look.surface(avengers: seasons.current() == .avengers) {
        case .plain:
            if capsule {
                content.background(Capsule().fill(.black).stroke(.white.opacity(0.1)))
            } else { content.background(shape.fill(.black)) }
        case .glass:
            let tint = Color.effectiveAccent
            let lit = glow && theme != .classic
            content
                .background {
                    Color.black.opacity(theme.effectiveGlass == nil ? 0.76 : 0.64)
                        .clipShape(shape)
                        .headerGlass(in: shape, tint: tint.opacity(0.14))
                    shape.fill(.linearGradient(colors: [.white.opacity(GlassSpec.glowSheen), .clear], startPoint: .top, endPoint: .center))
                }
                .overlay(shape.strokeBorder(lit ? tint.opacity(0.74) : .white.opacity(0.16))
                    .shadow(color: lit ? tint.opacity(0.55) : .clear, radius: 5).allowsHitTesting(false))
                .glassTextShadow()
        case .armor:
            let red = AvengersColors.armor.lights[0]
            content.background {
                ArmorPlate().fill(.black.opacity(0.89))
                ArmorPlate().fill(red.opacity(0.12)).stroke(red.opacity(0.55))
                Canvas { ctx, size in
                    let c = min(7, size.height * 0.32)
                    var path = Path()
                    for x: CGFloat in [0, size.width] {
                        for y: CGFloat in [0, size.height] {
                            let sx: CGFloat = x == 0 ? 1 : -1, sy: CGFloat = y == 0 ? 1 : -1
                            path.addLines([CGPoint(x: x, y: y + sy * (c + 2)), CGPoint(x: x, y: y + sy * c),
                                           CGPoint(x: x + sx * c, y: y), CGPoint(x: x + sx * (c + 9), y: y)])
                        }
                    }
                    ctx.stroke(path, with: .color(red), lineWidth: 2.5)
                }.shadow(color: red, radius: 4)
            }
        }
    }
}
