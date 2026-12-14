import SwiftUI

extension HUDSunLevel {
    var color: Color { Color(red: 1, green: 0.53 + 0.47 * warmth, blue: 0.13 + 0.87 * warmth) }
}

struct HUDSun: View {
    let value: CGFloat
    var body: some View {
        let level = HUDSunLevel(value)
        Canvas { ctx, size in
            let d = min(size.width, size.height)
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            let r = d * 0.215
            ctx.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: 2*r, height: 2*r)), with: .color(level.color))
            var rays = Path()
            for i in 0..<10 {
                let angle = Double(i) * .pi / 5
                func point(_ radius: Double) -> CGPoint { CGPoint(x: d * radius * cos(angle), y: d * radius * sin(angle)) }
                rays.move(to: point(0.31))
                rays.addLine(to: point(level.rayReach))
            }
            ctx.stroke(rays, with: .color(level.color), style: StrokeStyle(lineWidth: d * 0.075, lineCap: .round))
        }
        .aspectRatio(1, contentMode: .fit)
        .shadow(color: level.color.opacity(0.45 * value), radius: 4)
        .accessibilityLabel("Brightness")
    }
}
