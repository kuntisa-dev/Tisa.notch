import Accelerate
import AVFoundation
import SwiftUI

/// The audio thread keeps one scalar only. No PCM crosses this boundary.
private final class InputPower: @unchecked Sendable {
    private let lock = NSLock()
    private var rms: Float = 0
    func reset() { lock.withLock { rms = 0 } }
    func sample(_ buffer: AVAudioPCMBuffer) {
        guard buffer.frameLength > 0, let samples = buffer.floatChannelData else { return }
        var level: Float = 0
        vDSP_rmsqv(samples[0], vDSP_Stride(buffer.stride), &level, vDSP_Length(buffer.frameLength))
        lock.withLock { rms = level }
    }
    var level: Double { lock.withLock { HUDInputLevel.normalized(rms) } }
}

@MainActor private final class HUDInput: ObservableObject {
    static let shared = HUDInput()
    private let power = InputPower()
    private var engine: AVAudioEngine?
    private var clients = 0
    var level: Double { power.level }

    func acquire() -> Bool {
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
              !MicrophoneManager.shared.isMuted else { return false }
        if engine == nil {
            power.reset()
            let candidate = AVAudioEngine()
            let node = candidate.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.channelCount > 0 && format.sampleRate > 0 else { return false }
            node.installTap(onBus: 0, bufferSize: 1024, format: nil) { [power] buffer, _ in
                power.sample(buffer)
            }
            do { try candidate.start() } catch {
                node.removeTap(onBus: 0)
                return false
            }
            engine = candidate
        }
        clients += 1
        return true
    }

    func release() {
        clients = max(0, clients - 1)
        if clients == 0 {
            engine?.stop()
            engine?.inputNode.removeTap(onBus: 0)
            engine = nil
        }
    }
}

struct HUDMicMeter: View {
    @ObservedObject private var scene = DecorationScene.shared
    @State private var active = false

    var body: some View {
        ZStack {
            if active {
                TimelineView(.decorationBeat(ambient: true)) { _ in
                    let level = HUDInput.shared.level
                    HStack(spacing: 1) {
                        ForEach(0..<6, id: \.self) { i in
                            Capsule().fill(level * 6 > Double(i) ? Color.green : .white.opacity(0.2))
                                .frame(width: 2, height: CGFloat(4 + 2 * i))
                        }
                    }
                }
                .accessibilityLabel("Microphone input level")
            }
        }
        .frame(width: active ? 17 : 0, height: 14)
        .onAppear { update(scene.motionAllowed) }
        .onChange(of: scene.motionAllowed) { _, allowed in update(allowed) }
        .onDisappear { update(false) }
    }

    private func update(_ allowed: Bool) {
        if active && !allowed { HUDInput.shared.release(); active = false }
        if !active && allowed { active = HUDInput.shared.acquire() }
    }
}
