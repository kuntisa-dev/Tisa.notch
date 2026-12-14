import SwiftUI
import Defaults

struct HUDScroll: NSViewRepresentable {
    let closed: Bool
    let cancelHover: () -> Void

    func makeCoordinator() -> Monitor { Monitor() }
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.attach(view)
        return view
    }
    func updateNSView(_ view: NSView, context: Context) { context.coordinator.handler = self }
    static func dismantleNSView(_ view: NSView, coordinator: Monitor) {
        if let token = coordinator.token { NSEvent.removeMonitor(token) }
    }

    @MainActor final class Monitor {
        var handler: HUDScroll?
        var token: Any?
        var steps = HUDScrollSteps()

        func attach(_ view: NSView) {
            token = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self, weak view] event in
                guard let self, let view, let window = view.window, window === event.window,
                      let handler, handler.closed, Defaults[.hudScroll],
                      view.bounds.contains(view.convert(event.locationInWindow, from: nil)),
                      abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) else { return event }
                guard event.momentumPhase.isEmpty else { return nil }
                handler.cancelHover()
                if event.phase == .began { steps = HUDScrollSteps() }
                let channel = HUDChannel(option: event.modifierFlags.contains(.option), control: event.modifierFlags.contains(.control))
                let dy = event.scrollingDeltaY * (event.isDirectionInvertedFromDevice ? -1 : 1)
                let count = steps.consume(dy, precise: event.hasPreciseScrollingDeltas, time: event.timestamp, channel: channel)
                guard count != 0 else { return nil }
                let delta = Float(count) * HUDTiming.step(Defaults[.hudSteps])
                switch channel {
                case .volume: VolumeManager.shared.change(by: delta, explicit: true)
                case .display: BrightnessManager.shared.setRelative(delta: delta, explicit: true)
                case .keyboard: KeyboardBacklightManager.shared.setRelative(delta: delta, explicit: true)
                }
                return nil
            }
        }
    }
}
