import SwiftUI

/// The open notch runs one timed visit at a time: all three heroes when it opens (or the next
/// one alone within the cooldown), then one hero at a time on its own while it stays open,
/// or whoever is called.
struct RimPowers: View {
    let edge: CGFloat
    @State private var playback: RimVisit?

    var body: some View {
        ZStack(alignment: .bottom) {
            if let playback {
                HeroAnimationView(run: playback, edge: edge, sprites: HeroArtwork.walkers)
                    .id(playback.start)
            }
            HStack(spacing: 8) {
                ForEach(RimPower.allCases, id: \.self) { power in
                    Button {
                        call(power)
                    } label: {
                        icon(power)
                            .frame(width: 32, height: 14)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Play \(power.title)")
                    .help("Call \(power.hero.title) • \(power.title)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .bottom)
        .task {
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            if playback == nil {
                if DecorationScene.shared.claimVisit() {
                    playback = RimVisit(start: Date(), powers: RimPower.allCases, artwork: Set(HeroArtwork.walkers.keys))
                } else {
                    call(DecorationScene.shared.nextHero())
                }
            }
            while !Task.isCancelled {
                // Rest after whatever is playing, including a visit someone called meanwhile.
                let left = playback.map { $0.start.addingTimeInterval($0.duration).timeIntervalSinceNow } ?? 0
                try? await Task.sleep(for: .seconds(max(0, left) + Self.rest))
                guard !Task.isCancelled else { return }
                if playback == nil { call(DecorationScene.shared.nextHero()) }
            }
        }
        .onReceive(DecorationScene.shared.heroCalls) { call($0) }
        .task(id: playback) {
            guard let run = playback else { return }
            try? await Task.sleep(for: .seconds(run.duration))
            if !Task.isCancelled && playback == run { playback = nil }
        }
    }

    /// Seconds between one hero leaving and the next coming out on its own.
    private static let rest: TimeInterval = 12

    private func call(_ power: RimPower) {
        playback = RimVisit(start: Date(), powers: [power], artwork: Set(HeroArtwork.walkers.keys))
    }

    @ViewBuilder private func icon(_ power: RimPower) -> some View {
        // Each hero's emblem: Strange's sigil, Iron Man's arc reactor, Thor's hammer.
        switch power {
        case .portal:
            Canvas { ctx, size in
                AvengersArt.sigil(in: ctx, center: CGPoint(x: size.width / 2, y: size.height / 2))
            }
            // Room for the glow, which spills past the button.
            .frame(width: 26, height: 26)
            .frame(width: 16, height: 16)
        case .pulse:
            // The arc reactor at the bottom of the frame, beneath this button.
            Color.clear
        case .lightning:
            Canvas { ctx, size in
                AvengersArt.hammer(in: ctx, center: CGPoint(x: size.width / 2, y: size.height / 2))
            }
            .frame(width: 28, height: 26)
            .frame(width: 18, height: 16)
        }
    }
}

enum PowerArt {
    static let gold = PixelArt.rgb(0xFFE28A)
    static let violet = PixelArt.rgb(0xB1A0FF)
    private static let amber = PixelArt.rgb(0xFF871A)
    private static let cyan = PixelArt.rgb(0x49E7FF)

    static func draw(_ power: RimPower, progress u: Double, in context: GraphicsContext, size: CGSize, edge: CGFloat) {
        let reach = size.width / 2 - edge
        guard reach > 50 else { return }
        var ctx = context
        ctx.translateBy(x: size.width / 2, y: size.height - 7)
        ctx.opacity = min(1, u * 8, (1 - u) * 6)
        // Mirror the animation around the middle, keeping the controls legible.
        for sign: CGFloat in [-1, 1] {
            var half = ctx
            half.scaleBy(x: sign, y: 1)
            switch power {
            case .portal: portal(in: half, reach: reach, u: u)
            case .pulse: pulse(in: half, reach: reach, u: u)
            case .lightning: lightning(in: half, reach: reach, u: u)
            }
        }
    }

    private static func shine(_ line: Path, in ctx: GraphicsContext, tint: Color, width: CGFloat = 1.2) {
        ctx.stroke(line, with: .color(tint.opacity(0.18)), lineWidth: width + 6)
        ctx.stroke(line, with: .color(tint.opacity(0.6)), lineWidth: width + 2)
        ctx.stroke(line, with: .color(.white), lineWidth: width)
    }

    /// Counter-rotating rings with tangential sparks that fall away from the rim.
    private static func portal(in context: GraphicsContext, reach: CGFloat, u: Double) {
        let radius = 17 * sin(min(1, u * 4, (1 - u) * 4) * .pi / 2)
        portalRing(in: context, center: CGPoint(x: reach - 23, y: -17), radius: radius, u: u)
    }

    /// Doctor Strange's portal of `radius` at `center`; `u` turns the rings and moves the sparks.
    static func portalRing(in context: GraphicsContext, center: CGPoint, radius: CGFloat, u: Double) {
        var ctx = context
        ctx.translateBy(x: center.x, y: center.y)
        AvengersArt.glow(in: ctx, at: .zero, radius: radius + 12, color: amber.opacity(0.66))
        let ring = Path(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius))
        ctx.fill(ring, with: .color(PixelArt.rgb(0x250D2B).opacity(0.72)))
        shine(ring, in: ctx, tint: amber, width: 1)
        for i in 0..<2 {
            var disk = ctx
            disk.rotate(by: .degrees(u * (i == 0 ? 270 : -180)))
            disk.scaleBy(x: i == 0 ? 0.77 : 0.52, y: i == 0 ? 0.77 : 0.52)
            disk.stroke(ring, with: .color(gold), style: StrokeStyle(lineWidth: 1.6, dash: [5, 3, 1, 2]))
            var square = Path()
            square.addRect(CGRect(x: -radius * 0.7, y: -radius * 0.7, width: radius * 1.4, height: radius * 1.4))
            disk.stroke(square, with: .color(amber), lineWidth: 1)
        }
        var rng = DecorationRandom(seed: 315)
        for _ in 0..<48 {
            let age = (rng.next() + u * 5).truncatingRemainder(dividingBy: 1)
            let angle = rng.next() * 2 * .pi + u * 7
            let drift = 5 + rng.next() * 17
            let r = radius + age * 5
            let x = cos(angle) * r - sin(angle) * drift * age
            let y = sin(angle) * r + cos(angle) * drift * age + age * age * 11
            let spark = CGRect(x: x, y: y, width: 1.6, height: 1.6)
            ctx.fill(Path(spark), with: .color((age < 0.4 ? gold : amber).opacity(1 - age)))
        }
    }

    /// Charge the centre and send two tapered waves down the rail.
    private static func pulse(in ctx: GraphicsContext, reach: CGFloat, u: Double) {
        let energy = min(1, u * 5, (1 - u) * 2)
        var arc = Path()
        arc.addArc(center: .zero, radius: 8 + energy * 13, startAngle: .degrees(-90), endAngle: .zero, clockwise: false)
        shine(arc, in: ctx, tint: cyan)
        for delay in [0.13, 0.36] {
            let t = (u - delay) / 0.56
            guard t >= 0 && t <= 1 else { continue }
            let x = 10 + (reach - 22) * (1 - pow(1 - t, 2))
            let head = CGPoint(x: x, y: 0)
            let start = CGPoint(x: max(0, x - 102), y: 0)
            var trail = Path()
            trail.addLines([start, CGPoint(x: x, y: -3), CGPoint(x: x, y: 3)])
            trail.closeSubpath()
            ctx.fill(trail, with: .linearGradient(Gradient(colors: [.clear, cyan, .white]), startPoint: start, endPoint: head))
            AvengersArt.glow(in: ctx, at: head, radius: 22, color: cyan)
            let r = 4 + t * 12
            let wave = Path(ellipseIn: CGRect(x: x - r * 0.4, y: -r, width: r * 0.8, height: r * 2))
            ctx.stroke(wave, with: .color(.white.opacity(1 - t)), lineWidth: 1.4)
        }
    }

    /// The power at the hero using it: a spinning sigil behind the hands, a charging repulsor
    /// on the chest, or a bolt from the top of the notch onto the raised hammer. `at` is the
    /// hands, the chest or the hammer.
    static func cast(_ power: RimPower, progress u: Double, in context: GraphicsContext, at point: CGPoint) {
        var ctx = context
        ctx.opacity = min(1, u * 8, (1 - u) * 6)
        switch power {
        case .portal:
            ctx.translateBy(x: point.x, y: point.y)
            AvengersArt.glow(in: ctx, at: .zero, radius: 18, color: amber.opacity(0.5))
            let ring = Path(ellipseIn: CGRect(x: -12, y: -12, width: 24, height: 24))
            for (turn, size) in [(300.0, 1.0), (-220.0, 0.62)] {
                var disk = ctx
                disk.rotate(by: .degrees(u * turn))
                disk.scaleBy(x: size, y: size)
                disk.stroke(ring, with: .color(gold), style: StrokeStyle(lineWidth: 1.3, dash: [4, 2, 1, 2]))
                disk.stroke(Path(CGRect(x: -8.5, y: -8.5, width: 17, height: 17)), with: .color(amber.opacity(0.8)), lineWidth: 0.8)
            }
        case .pulse:
            ctx.blendMode = .plusLighter
            AvengersArt.glow(in: ctx, at: point, radius: 9 + 3 * sin(u * 34), color: cyan.opacity(0.85))
            for delay in [0.0, 0.5] {
                let ripple = (u * 3 + delay).truncatingRemainder(dividingBy: 1)
                let r = 3 + ripple * 13
                ctx.stroke(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r)),
                           with: .color(.white.opacity(0.9 * (1 - ripple))), lineWidth: 1.2)
            }
        case .lightning:
            // Strikes, gaps and strikes again, never a steady glare.
            guard sin(u * 47) > -0.35 else { return }
            var bolt = Path()
            var rng = DecorationRandom(seed: 271)
            bolt.move(to: CGPoint(x: point.x + sin(u * 23) * 5, y: 0))
            for i in 1...6 {
                let y = point.y * CGFloat(i) / 6
                let sway = i == 6 ? 0 : sin(u * 31 + rng.next() * 6.28) * (2 + 3 * rng.next())
                bolt.addLine(to: CGPoint(x: point.x + sway, y: y))
            }
            shine(bolt, in: ctx, tint: PixelArt.rgb(0x7652FF), width: 1)
            AvengersArt.glow(in: ctx, at: point, radius: 10, color: violet)
        }
    }

    /// Stable branches with continuously changing offsets, without flashing the screen.
    private static func lightning(in ctx: GraphicsContext, reach: CGFloat, u: Double) {
        let progress = min(1, u * 3)
        var bolt = Path()
        var rng = DecorationRandom(seed: 628)
        bolt.move(to: CGPoint(x: 8, y: 0))
        for i in 1...38 {
            let t = progress * Double(i) / 38
            let x = 8 + (reach - 17) * min(1, t / 0.88)
            let bend = max(0, t - 0.88) / 0.12
            let y = -6 - bend * 39 + sin(u * 24 + rng.next() * 6.28) * (5 + 6 * rng.next())
            let point = CGPoint(x: x + bend * sin(Double(i) * 4) * 6, y: min(4, y))
            bolt.addLine(to: point)
            if i % 7 == 0 {
                var fork = Path()
                fork.addLines([point, CGPoint(x: x - 6, y: y - 9), CGPoint(x: x + 2, y: y - 10),
                               CGPoint(x: x - 9, y: y - 20 - sin(u * 19 + x) * 4)])
                ctx.stroke(fork, with: .color(violet), lineWidth: 1)
            }
        }
        shine(bolt, in: ctx, tint: PixelArt.rgb(0x7652FF))
        AvengersArt.glow(in: ctx, at: bolt.currentPoint ?? .zero, radius: 14, color: violet)
    }
}
