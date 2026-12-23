import Defaults
import SwiftUI

extension AvengersLevel: Defaults.Serializable {}
extension AvengersColors: Defaults.Serializable {}

extension Defaults.Keys {
    static let avengersMode = Key<DecorationMode>("avengersMode", default: .off)
    static let avengersLevel = Key<AvengersLevel>("avengersLevel", default: .full)
    static let avengersColors = Key<AvengersColors>("avengersColors", default: .theme)
}

/// Iron Man's helmet display along the notch's edge: a thin line with chamfered corners, lit
/// brackets round them, a scale of tick marks and an arc reactor at the bottom. While open, a
/// scan light runs round it and the reactor breathes; under the closed notch hangs a smaller
/// HUD (`AvengersClosedHUD`) whose lit ticks step outward every 1.5 s, with no animation loop.
struct AvengersRim: View {
    let isOpen: Bool
    let top: CGFloat
    let bottom: CGFloat
    @Default(.avengersColors) private var colors
    @Default(.avengersLevel) private var level
    @ObservedObject private var scene = DecorationScene.shared

    /// Points per second for the scan light, and the length of one lap of its pattern.
    private static let speed: CGFloat = 120
    private static let lap: CGFloat = 480

    var body: some View {
        let lights = colors.lights
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size)
            let hud = isOpen ? HUDFrame(in: rect, top: top, bottom: bottom) : nil
            let closed = isOpen ? nil : AvengersClosedHUD(in: rect, top: top, bottom: bottom)
            let wire = hud?.line ?? closed?.wire ?? Path()
            let center = closed?.reactor ?? CGPoint(x: rect.midX, y: rect.maxY - 7)
            ZStack {
                Canvas { context, _ in
                    var ctx = context
                    fade(&ctx, in: rect)
                    var halo = ctx
                    halo.opacity = 0.2
                    halo.stroke(wire, with: .color(lights[0]), style: StrokeStyle(lineWidth: isOpen ? 5 : 4, lineCap: .round))
                    ctx.stroke(wire, with: .color(lights[0].opacity(0.9)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
                    if let hud {
                        ctx.stroke(hud.ticks, with: .color(lights[0].opacity(0.6)), lineWidth: 0.8)
                        var glow = ctx
                        glow.opacity = 0.35
                        glow.stroke(hud.brackets, with: .color(lights[0]), style: StrokeStyle(lineWidth: 6, lineCap: .square))
                        ctx.stroke(hud.brackets, with: .color(lights[2]), style: StrokeStyle(lineWidth: 1.8, lineCap: .square))
                        ctx.stroke(hud.inner, with: .color(lights[0]), style: StrokeStyle(lineWidth: 1, lineCap: .square))
                    }
                    AvengersArt.reactor(in: context, center: center, size: isOpen ? 1 : 0.72, lights: lights)
                }
                if let closed {
                    if scene.motionAllowed {
                        // The closed notch is on screen all day: one step every 1.5 s, no animation loop.
                        TimelineView(.periodic(from: .now, by: 1.5)) { frame in
                            let beat = Int(frame.date.timeIntervalSinceReferenceDate / 1.5)
                            Canvas { context, _ in
                                closed.draw(in: context, lights: lights, step: beat % AvengersClosedHUD.steps)
                            }
                        }
                    } else {
                        Canvas { context, _ in
                            closed.draw(in: context, lights: lights, step: nil)
                        }
                    }
                }
                if isOpen && scene.motionAllowed {
                    TimelineView(.decorationBeat(ambient: true)) { frame in
                        let t = frame.date.timeIntervalSinceReferenceDate
                        let phase = -CGFloat(t).truncatingRemainder(dividingBy: Double(Self.lap / Self.speed)) * Self.speed
                        Canvas { context, _ in
                            var ctx = context
                            fade(&ctx, in: rect)
                            // The scan: a soft tail with a bright head at its front end.
                            var tail = ctx
                            tail.opacity = 0.5
                            tail.stroke(wire, with: .color(lights[2]),
                                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round, dash: [44, Self.lap - 44], dashPhase: phase))
                            ctx.stroke(wire, with: .color(.white),
                                       style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [12, Self.lap - 12], dashPhase: phase - 32))
                            var core = context
                            core.blendMode = .plusLighter
                            let breath = 0.5 + 0.5 * sin(t * 2 * .pi / 2.8)
                            AvengersArt.glow(in: core, at: center, radius: 9 + 5 * breath, color: lights[0].opacity(0.2 + 0.35 * breath))
                        }
                    }
                }
            }
            .padding(.bottom, isOpen ? 0 : -ChristmasLights.closedHang)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .overlay(alignment: .bottom) {
            if isOpen && level == .full && scene.motionAllowed {
                RimPowers(edge: top + 6)
                    .transition(.identity)
            }
        }
    }

    /// The open frame's sides fade in below the header, so it seems to come out from behind it.
    private func fade(_ ctx: inout GraphicsContext, in rect: CGRect) {
        guard isOpen else { return }
        let start = rect.minY + top + 22
        ctx.clipToLayer { mask in
            mask.fill(Path(rect), with: .linearGradient(Gradient(colors: [.clear, .black]),
                startPoint: CGPoint(x: 0, y: start), endPoint: CGPoint(x: 0, y: start + 40)))
        }
    }
}

/// The open notch's HUD, 6 pt inside its edge, mirrored left and right. The tick marks stop
/// short of the power buttons in the middle of the bottom.
private struct HUDFrame {
    var line = Path()
    /// Lit brackets round the corners, a dash up each side and the reactor's connectors.
    var brackets = Path()
    /// A thinner bracket just inside each corner.
    var inner = Path()
    var ticks = Path()

    init(in rect: CGRect, top: CGFloat, bottom: CGFloat) {
        let inset: CGFloat = 6
        let left = rect.minX + top + inset, right = rect.maxX - top - inset
        let floor = rect.maxY - inset
        let c = max(bottom - inset, 6)
        let start = rect.minY + top + 26
        line.addLines([CGPoint(x: left, y: start), CGPoint(x: left, y: floor - c), CGPoint(x: left + c, y: floor),
                       CGPoint(x: right - c, y: floor), CGPoint(x: right, y: floor - c), CGPoint(x: right, y: start)])
        for side: CGFloat in [-1, 1] {
            // `d` points in from this side's edge.
            func x(_ d: CGFloat) -> CGFloat { side < 0 ? left + d : right - d }
            brackets.addLines([CGPoint(x: x(0), y: floor - c - 30), CGPoint(x: x(0), y: floor - c),
                               CGPoint(x: x(c), y: floor), CGPoint(x: x(c + 36), y: floor)])
            brackets.move(to: CGPoint(x: x(0), y: floor - c - 52))
            brackets.addLine(to: CGPoint(x: x(0), y: floor - c - 40))
            brackets.move(to: CGPoint(x: rect.midX + side * 11, y: floor))
            brackets.addLine(to: CGPoint(x: rect.midX + side * 21, y: floor))
            inner.addLines([CGPoint(x: x(4), y: floor - c - 12), CGPoint(x: x(4), y: floor - c - 2),
                            CGPoint(x: x(c + 2), y: floor - 4), CGPoint(x: x(c + 12), y: floor - 4)])
            for (i, d) in stride(from: c + 44, through: rect.midX - left - 62, by: 6).enumerated() {
                ticks.move(to: CGPoint(x: x(d), y: floor))
                ticks.addLine(to: CGPoint(x: x(d), y: floor - (i.isMultiple(of: 5) ? 4.5 : 2.5)))
            }
            for (i, y) in stride(from: floor - c - 62, through: start + 30, by: -6).enumerated() {
                ticks.move(to: CGPoint(x: x(0), y: y))
                ticks.addLine(to: CGPoint(x: x(i.isMultiple(of: 5) ? 4.5 : 2.5), y: y))
            }
        }
    }
}

/// A round shield on the selected tab.
struct AvengersTabBadge: View {
    @Default(.avengersLevel) private var level
    @Default(.avengersColors) private var colors

    var body: some View {
        if level.showsCards {
            let lights = colors.lights
            Canvas { ctx, size in
                AvengersArt.shield(in: ctx, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: 5.5, lights: lights)
            }
            .frame(width: 11, height: 11)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Draw the jet behind the header so the tab bar and camera always take precedence.
struct AvengersSky: View {
    @Default(.avengersLevel) private var level
    @Default(.avengersColors) private var colors
    @ObservedObject private var scene = DecorationScene.shared
    @Environment(\.displayScale) private var scale
    @State private var launch: Date?

    var body: some View {
        let lights = colors.lights
        let palette = AvengersArt.palette(colors)
        let canFly = level.showsFlight && scene.motionAllowed
        ZStack(alignment: .top) {
            Canvas { ctx, size in
                // Faint pools of light behind the glass. Seeded sparks stay put on resize.
                for (i, x) in [0.13, 0.87].enumerated() {
                    let point = CGPoint(x: x * size.width, y: size.height)
                    AvengersArt.glow(in: ctx, at: point, radius: size.height, color: lights[i].opacity(0.27))
                }
                var rng = DecorationRandom(seed: 108)
                for index in 0..<42 {
                    let point = CGPoint(x: rng.next() * size.width, y: rng.next() * size.height)
                    let spark = CGRect(origin: point, size: CGSize(width: rng.next() * 3 + 1, height: 1))
                    ctx.fill(Path(spark), with: .color(lights[index % lights.count].opacity(0.55)))
                }
            }
            if canFly, let launch {
                TimelineView(.decorationBeat()) { frame in
                    Canvas { ctx, size in
                        let t = frame.date.timeIntervalSince(launch)
                        guard let p = SkyFlight.jet.origin(at: t, across: size.width) else { return }
                        let pixel = PixelArt.snapped(1.5, displayScale: scale)
                        for row: CGFloat in [8, 11] {
                            let point = CGPoint(x: p.x + 3 * pixel, y: p.y + row * pixel)
                            let length = 42 + 5 * sin(t * 12 + row)
                            let start = CGPoint(x: point.x - length, y: point.y)
                            let trail = CGRect(x: start.x, y: start.y - 1, width: length, height: 2)
                            ctx.fill(Path(trail), with: .linearGradient(Gradient(colors: [.clear, lights[0], .white]),
                                                                        startPoint: start, endPoint: point))
                            AvengersArt.glow(in: ctx, at: point, radius: 8, color: lights[0])
                        }
                        ctx.draw(AvengersArt.jet, at: p, pixel: pixel, displayScale: scale, palette: palette)
                    }
                }
                .frame(height: 52)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: canFly) {
            guard canFly else { launch = nil; return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, scene.claimFlight() else { return }
            let start = Date()
            launch = start
            try? await Task.sleep(for: .seconds(SkyFlight.duration))
            if launch == start { launch = nil }
        }
    }
}
