import SwiftUI

extension TimelineSchedule where Self == AnimationTimelineSchedule {
    /// Even on a wide 300-point track, advance by roughly a quarter point per tick.
    /// The drag gesture itself updates the view directly at the display's input rate.
    @MainActor static func playbackProgress(_ music: MusicManager, dragging: Bool = false) -> Self {
        let duration = music.songDuration
        let rate = music.playbackRate
        guard music.isPlaying, !dragging, duration.isFinite, duration > 0,
              rate.isFinite, rate > 0 else { return .animation(paused: true) }
        return .animation(minimumInterval: min(0.25, duration / rate / 1200))
    }
}

/// Keep the waveform moving on the compositor without rerunning the SwiftUI
/// layout, computing sine waves and painting 22 paths on every display frame.
struct MusicWaveform: NSViewRepresentable {
    let playing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> WaveformView { WaveformView() }

    func updateNSView(_ view: WaveformView, context: Context) {
        view.configure(playing: playing, animated: playing && !reduceMotion,
                       color: NSColor(Color.effectiveAccent))
    }

    final class WaveformView: NSView {
        private let bars = (0..<22).map { _ in CALayer() }
        private var animated = false
        private var playing = false
        private var color: NSColor?

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            for bar in bars { layer?.addSublayer(bar) }
        }

        required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func configure(playing: Bool, animated: Bool, color: NSColor) {
            guard self.playing != playing || self.animated != animated || self.color != color else { return }
            self.playing = playing
            self.animated = animated
            self.color = color
            needsLayout = true
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil {
                for bar in bars { bar.removeAllAnimations() }
            } else {
                needsLayout = true
            }
        }

        override func layout() {
            super.layout()
            guard let color, window != nil, bounds.width > 0, bounds.height > 0 else { return }
            let gap: CGFloat = 2
            let width = max(1.5, (bounds.width + gap) / CGFloat(bars.count) - gap)
            let start = (bounds.width - CGFloat(bars.count) * (width + gap) + gap) / 2
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            defer { CATransaction.commit() }
            for (index, bar) in bars.enumerated() {
                let position = Double(index) / Double(bars.count - 1) * 2 - 1
                let peak = bounds.height * (1 - 0.75 * abs(position))
                let tint: NSColor = abs(index - bars.count / 2) <= 2 ? .white : color
                bar.backgroundColor = tint.withAlphaComponent(playing ? 0.95 : 0.4).cgColor
                bar.cornerRadius = width / 2
                bar.position = CGPoint(x: start + CGFloat(index) * (width + gap) + width / 2, y: bounds.midY)
                bar.bounds = CGRect(x: 0, y: 0, width: width, height: max(width, peak * (playing ? 0.75 : 0.3)))
                guard animated, peak > width else {
                    bar.removeAnimation(forKey: "wave")
                    continue
                }
                let pulse = CAKeyframeAnimation(keyPath: "bounds.size.height")
                pulse.values = (0...24).map { step -> CGFloat in
                    let phase = .pi * Double(step) / 24 + Double(index) * 1.7
                    return max(width, peak * (0.35 + 0.65 * abs(sin(phase))))
                }
                pulse.duration = .pi / (3.1 + Double(index % 5) * 0.9)
                pulse.repeatCount = .infinity
                bar.add(pulse, forKey: "wave")
            }
        }
    }
}
