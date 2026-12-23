//
//  AvengersClosedHUD.swift
//  TisaDynamicIsland
//
//  The Iron Man HUD under the closed notch, in the same style as the open frame: the hanging
//  line with lit brackets at its ends, a scale of tick marks, the arc reactor in the middle with
//  Doctor Strange's sigil and Thor's hammer beside it (the three power buttons of the open
//  notch). The closed notch is on screen all day, so nothing runs: `step` moves a lit band of
//  ticks out from the reactor once every 1.5 s, and nil leaves them all plain.
//

import SwiftUI

struct AvengersClosedHUD {
    /// How many bands of ticks the lit one steps through, out from the reactor.
    static let steps = 5
    /// How far the sigil and the hammer sit either side of the reactor.
    private static let emblemSpacing: CGFloat = 25
    /// No ticks this close to the middle (reactor and emblems) or to the line's ends.
    private static let clearMiddle: CGFloat = 36
    private static let clearEnds: CGFloat = 7

    let wire: Path
    let reactor: CGPoint
    private let ends: [(point: CGPoint, side: CGFloat)]
    private let ticks: [(point: CGPoint, long: Bool, band: Int)]
    private let sigil: CGPoint
    private let hammer: CGPoint

    /// `rect` is the rim's frame, as `NotchString.wirePath` takes it for the closed notch.
    init(in rect: CGRect, top: CGFloat, bottom: CGFloat) {
        wire = NotchString.wirePath(in: rect, isOpen: false, top: top, bottom: bottom)
        // The line's ends and sag, as `wirePath` draws them: a quadratic curve 8 pt deep at its control point.
        let left = rect.minX + top + 3.5 + max(bottom - 3.5, 2)
        let right = rect.maxX - top - 3.5 - max(bottom - 3.5, 2)
        let edge = rect.maxY + 1.5
        func y(at x: CGFloat) -> CGFloat {
            let u = right > left ? (x - left) / (right - left) : 0.5
            return edge + 16 * u * (1 - u)
        }
        reactor = CGPoint(x: rect.midX, y: rect.maxY + 5)
        ends = [(CGPoint(x: left, y: edge), -1), (CGPoint(x: right, y: edge), 1)]
        sigil = CGPoint(x: rect.midX - Self.emblemSpacing, y: y(at: rect.midX - Self.emblemSpacing) + 1.5)
        hammer = CGPoint(x: rect.midX + Self.emblemSpacing, y: y(at: rect.midX + Self.emblemSpacing) + 1.5)

        let reach = max(1, (right - left) / 2 - Self.clearMiddle - Self.clearEnds)
        var ticks: [(point: CGPoint, long: Bool, band: Int)] = []
        for side: CGFloat in [-1, 1] {
            for (i, d) in stride(from: Self.clearMiddle, through: (right - left) / 2 - Self.clearEnds, by: 6).enumerated() {
                let x = rect.midX + side * d
                let band = min(Self.steps - 1, Int((d - Self.clearMiddle) / reach * CGFloat(Self.steps)))
                ticks.append((CGPoint(x: x, y: y(at: x)), i.isMultiple(of: 5), band))
            }
        }
        self.ticks = ticks
    }

    /// The brackets, ticks, connectors and emblems; the line and the reactor are drawn by the rim.
    func draw(in context: GraphicsContext, lights: [Color], step: Int?) {
        var ctx = context
        // Ticks hang below the line; the lit band is brighter and a touch longer.
        var plain = Path(), lit = Path()
        for tick in ticks {
            let on = tick.band == step
            let length: CGFloat = (tick.long ? 3.4 : 2) + (on ? 0.8 : 0)
            var mark = Path()
            mark.move(to: CGPoint(x: tick.point.x, y: tick.point.y + 0.6))
            mark.addLine(to: CGPoint(x: tick.point.x, y: tick.point.y + 0.6 + length))
            if on { lit.addPath(mark) } else { plain.addPath(mark) }
        }
        ctx.stroke(plain, with: .color(lights[0].opacity(0.55)), lineWidth: 0.8)
        var glow = ctx
        glow.opacity = 0.4
        glow.stroke(lit, with: .color(lights[0]), lineWidth: 3)
        ctx.stroke(lit, with: .color(lights[2]), lineWidth: 1)

        // Lit brackets turning up into the notch at each end, with a bright tip.
        for end in ends {
            var bracket = Path()
            bracket.move(to: CGPoint(x: end.point.x - end.side * 9, y: end.point.y))
            bracket.addLine(to: end.point)
            bracket.addLine(to: CGPoint(x: end.point.x + end.side * 2.5, y: end.point.y - 4))
            var halo = ctx
            halo.opacity = 0.35
            halo.stroke(bracket, with: .color(lights[0]), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            ctx.stroke(bracket, with: .color(lights[2]), style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
            AvengersArt.glow(in: ctx, at: end.point, radius: 4, color: .white.opacity(0.8))
        }

        // Connectors from the reactor out to the sigil and the hammer.
        for side: CGFloat in [-1, 1] {
            var connector = Path()
            connector.move(to: CGPoint(x: reactor.x + side * 7, y: reactor.y - 0.5))
            connector.addLine(to: CGPoint(x: reactor.x + side * 16, y: reactor.y - 1.5))
            ctx.stroke(connector, with: .color(lights[2]), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }

        var emblem = ctx
        emblem.translateBy(x: sigil.x, y: sigil.y)
        emblem.scaleBy(x: 0.56, y: 0.56)
        AvengersArt.sigil(in: emblem, center: .zero)
        emblem = ctx
        emblem.translateBy(x: hammer.x, y: hammer.y)
        emblem.scaleBy(x: 0.56, y: 0.56)
        AvengersArt.hammer(in: emblem, center: CGPoint(x: 0, y: 2))
    }
}
