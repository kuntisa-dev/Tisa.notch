import SwiftUI

struct HUDWaveform: View {
    @ObservedObject private var scene = DecorationScene.shared
    @State private var playing = MusicManager.shared.isPlaying
    @State private var authorized = false

    var body: some View {
        Color.clear
            .overlay {
                if scene.motionAllowed && playing && authorized {
                    TimelineView(.decorationBeat(ambient: true)) { frame in
                        Canvas { ctx, size in
                            guard let levels = SystemAudioAnalyzer.shared.currentLevels() else { return }
                            var bars = Path()
                            for x in stride(from: 1.0, to: size.width, by: 3) {
                                let h = 10 * HUDWave.height(levels, fraction: x / size.width, time: frame.date.timeIntervalSinceReferenceDate)
                                guard h > 0.2 else { continue }
                                bars.move(to: CGPoint(x: x, y: size.height / 2 - h))
                                bars.addLine(to: CGPoint(x: x, y: size.height / 2 + h))
                            }
                            ctx.stroke(bars, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        }
                    }
                    .frame(height: 20)
                    .onAppear { SystemAudioAnalyzer.shared.acquire() }
                    .onDisappear { SystemAudioAnalyzer.shared.release() }
                }
            }
            .onReceive(MusicManager.shared.$isPlaying.removeDuplicates()) { value in
                playing = value
                authorized = value && scene.motionAllowed && SystemAudioAnalyzer.hasPermission
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
