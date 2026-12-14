import AppKit
import QuartzCore

/// AppKit and SwiftUI drive their own animations. During input, also present pending
/// AppKit drawing on the refresh of the window receiving the interaction.
@MainActor
final class WindowFramePacing: NSObject {
    private let settlingTime: TimeInterval = 0.6
    private weak var window: NSWindow?
    private var link: CADisplayLink?
    private var idleTimer: Timer?
    private var monitor: Any?

    static func preferredRange(for screen: NSScreen?) -> CAFrameRateRange {
        guard let rate = screen?.maximumFramesPerSecond, rate > 0,
              !ProcessInfo.processInfo.isLowPowerModeEnabled else { return .default }
        let peak = Float(min(120, rate))
        return CAFrameRateRange(minimum: min(90, peak), maximum: peak, preferred: peak)
    }

    func start() {
        guard monitor == nil else { return }
        let events: NSEvent.EventTypeMask = [
            .scrollWheel, .magnify, .rotate, .swipe, .leftMouseDown, .leftMouseDragged,
            .leftMouseUp, .mouseEntered, .mouseExited, .keyDown,
        ]
        monitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            if let window = event.window { self?.beginInteraction(in: window) }
            return event
        }
        NotificationCenter.default.addObserver(self, selector: #selector(windowInteracted),
                                               name: NSWindow.didBecomeKeyNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(windowInteracted),
                                               name: NSWindow.didResizeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(windowChangedDisplay),
                                               name: NSWindow.didChangeScreenNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(windowWillClose),
                                               name: NSWindow.willCloseNotification, object: nil)
    }

    func stop() {
        endInteraction()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func windowInteracted(_ notification: Notification) {
        if let window = notification.object as? NSWindow { beginInteraction(in: window) }
    }

    @objc private func windowChangedDisplay(_ notification: Notification) {
        guard let moved = notification.object as? NSWindow, moved === window else { return }
        endInteraction()
        beginInteraction(in: moved)
    }

    @objc private func windowWillClose(_ notification: Notification) {
        if let closing = notification.object as? NSWindow, closing === window { endInteraction() }
    }

    private func beginInteraction(in target: NSWindow) {
        guard target.isVisible, let screen = target.screen else { return }
        if target !== window {
            endInteraction()
            let range = Self.preferredRange(for: screen)
            guard (range.preferred ?? 0) >= 90 else { return }
            window = target
            let link = target.displayLink(target: self, selector: #selector(presentPendingDrawing))
            link.preferredFrameRateRange = range
            self.link = link
            link.add(to: .main, forMode: .common)
            let timer = Timer(timeInterval: settlingTime, target: self, selector: #selector(settlingFinished),
                              userInfo: nil, repeats: false)
            idleTimer = timer
            RunLoop.main.add(timer, forMode: .common)
        }
        // Leave time for momentum scrolling and the settling animation after input ends.
        idleTimer?.fireDate = Date(timeIntervalSinceNow: settlingTime)
    }

    @objc private func presentPendingDrawing(_ link: CADisplayLink) {
        if let window, window.viewsNeedDisplay { window.displayIfNeeded() }
    }

    @objc private func settlingFinished(_ timer: Timer) { endInteraction() }

    private func endInteraction() {
        link?.invalidate()
        link = nil
        idleTimer?.invalidate()
        idleTimer = nil
        window = nil
    }
}
