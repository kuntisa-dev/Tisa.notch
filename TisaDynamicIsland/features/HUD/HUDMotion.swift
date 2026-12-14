import SwiftUI

@MainActor final class HUDMotion: ObservableObject {
    static let shared = HUDMotion()
    @Published private(set) var hit: (type: SneakContentType, end: Int, start: Date)?
    private var reset: Task<Void, Never>?

    func press(_ type: SneakContentType, old: Float, new: Float, delta: Float) {
        let end = HUDImpulse.end(old: old, new: new, direction: delta)
        guard end != 0, DecorationScene.shared.motionAllowed else {
            if hit != nil { reset?.cancel(); hit = nil }
            return
        }
        reset?.cancel()
        hit = (type, end, Date())
        reset = Task {
            try? await Task.sleep(for: .seconds(HUDImpulse.duration))
            if !Task.isCancelled { hit = nil }
        }
    }
}

struct HUDResponse: ViewModifier {
    let type: SneakContentType
    let value: CGFloat
    var bar = false
    @ObservedObject private var motion = HUDMotion.shared
    @ObservedObject private var scene = DecorationScene.shared

    func body(content: Content) -> some View {
        let hit = motion.hit
        let active = scene.motionAllowed && hit?.type == type
        TimelineView(.decorationBeat(paused: !active, ambient: true)) { clock in
            let amount = active ? HUDImpulse.bump(clock.date.timeIntervalSince(hit?.start ?? clock.date)) : 0
            let sign = CGFloat(hit?.end ?? 0)
            content
                .scaleEffect(x: 1 + amount * (bar ? 0.035 : 0.13), y: 1 + amount * 0.15,
                             anchor: bar ? (sign > 0 ? .leading : .trailing) : .center)
                .offset(x: bar ? 0 : amount * sign * 2)
                .animation(scene.motionAllowed ? .spring(duration: 0.28, bounce: 0.24) : nil, value: value)
        }
    }
}
