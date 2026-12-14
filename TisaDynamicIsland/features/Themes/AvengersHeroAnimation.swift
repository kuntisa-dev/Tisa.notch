import SwiftUI

struct HeroAnimationView: View {
    let run: RimVisit
    let edge: CGFloat

    let sprites: [RimPower: HeroSprite]
    @State private var acceptingTaps = false
    @State private var jump: (power: RimPower, time: Date)?

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let spriteWidth: CGFloat = 30
            let spriteHeight: CGFloat = 30
            let routes = run.powers.compactMap { power in
                run.route(for: power, width: size.width, spriteWidth: spriteWidth).map { (power, $0) }
            }
            TimelineView(.decorationBeat()) { clock in
                let elapsed = clock.date.timeIntervalSince(run.start)
                let effect = run.playback.frame(at: clock.date)
                Canvas { ctx, _ in
                    if let effect {
                        PowerArt.draw(effect.power, progress: effect.progress, in: ctx, size: size, edge: edge)
                    }
                    for (power, route) in routes {
                        guard let sprite = sprites[power], let pose = route.pose(at: elapsed) else { continue }
                        draw(sprite, power: power, pose: pose, cast: effect?.power == power ? effect?.progress : nil,
                             at: clock.date, route: route, in: ctx, size: size)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            // Only the stationary sprites take taps. Moving sprites cannot steal clicks.
            if acceptingTaps {
                ForEach(run.powers, id: \.self) { power in
                    if let route = routes.first(where: { $0.0 == power })?.1 {
                        Button {
                            jump = (power, Date())
                        } label: {
                            Color.clear.frame(width: spriteWidth, height: spriteHeight).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Make \(power.hero.title) jump")
                        .offset(x: route.stopX, y: size.height - 14 - spriteHeight)
                    }
                }
            }
        }
        .frame(height: 68)
        .task {
            guard run.walk > 0 else { return }
            try? await Task.sleep(for: .seconds(run.walk))
            guard !Task.isCancelled else { return }
            acceptingTaps = true
            try? await Task.sleep(for: .seconds(run.duration - 2 * run.walk))
            acceptingTaps = false
        }
    }

    /// `cast` is how far the hero's own power has played, while it plays.
    private func draw(_ sprite: HeroSprite, power: RimPower, pose: VisitPose, cast: Double?,
                      at date: Date, route: VisitPlan, in ctx: GraphicsContext, size: CGSize) {
        let active = cast != nil
        let elapsed = date.timeIntervalSince(run.start)
        let sinceTap = jump.flatMap { $0.power == power ? date.timeIntervalSince($0.time) : nil }
        let index: Int
        var lift = pose.lift
        if let sinceTap, (0..<0.5).contains(sinceTap) {
            lift += 12 * sin(.pi * sinceTap / 0.5)
            index = 5
        } else {
            switch pose.action {
            case .moving(let step):
                index = lift > 2 ? 5 : 1 + step
                lift += abs(sin(elapsed * .pi / route.stepPeriod)) * 2
            case .pausing:
                index = 0
            case .greeting(let frame):
                index = active ? 3 + frame : 0
                if active && sprite.frames.count == 1 {
                    lift += 3 * abs(sin((elapsed - route.greetTime) * 6))
                }
            }
        }
        let image = sprite.frames[sprite.frames.count == 1 ? 0 : index]
        let unit = route.spriteWidth / CGFloat(max(image.width, image.height))
        let w = CGFloat(image.width) * unit, h = CGFloat(image.height) * unit
        let center = pose.x + route.spriteWidth / 2
        let floor = size.height - 14
        let shadow = CGRect(x: center - w * 0.35, y: floor - 1.5, width: w * 0.7, height: 3)
        ctx.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.5 * max(0, 1 - lift / 14))))
        let top = floor - lift - h
        if let cast {
            let tint = power == .portal ? PowerArt.gold : power == .pulse ? Color.cyan : PowerArt.violet
            AvengersArt.glow(in: ctx, at: CGPoint(x: center, y: floor - lift - h / 2), radius: 24, color: tint.opacity(0.7))
            // The sigil turns behind the hero.
            if power == .portal {
                PowerArt.cast(power, progress: cast, in: ctx, at: CGPoint(x: center, y: top + h * 0.48))
            }
        }
        var layer = ctx
        layer.translateBy(x: center, y: floor - lift)
        if elapsed > route.walkDuration + route.stay { layer.scaleBy(x: -1, y: 1) }
        let frame = Image(decorative: image, scale: 1).interpolation(.none)
        layer.draw(frame, in: CGRect(x: -w / 2, y: -h, width: w, height: h))
        // The repulsor charges on the chest; the bolt lands on the raised hammer.
        if let cast, power != .portal {
            let point = power == .pulse ? CGPoint(x: center, y: top + h * 0.52) : CGPoint(x: center + w * 0.36, y: top + h * 0.22)
            PowerArt.cast(power, progress: cast, in: ctx, at: point)
        }
    }
}
