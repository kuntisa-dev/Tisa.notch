//
//  MusicVisualizer.swift
//  TisaDynamicIsland
//
//
import AppKit
import Cocoa
import Defaults
import SwiftUI

class AudioSpectrum: NSView {
    private var barLayers: [CAShapeLayer] = []
    private var barScales: [CGFloat] = []
    private var isPlaying = false
    private var animationTimer: Timer?
    private var holdsAnalyzer = false
    private var realAudioSetting = false
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setupBars()
        resetBars()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        setupBars()
        resetBars()
    }

    private func setupBars() {
        let barWidth: CGFloat = 2
        let barCount = 4
        let spacing: CGFloat = barWidth
        let totalWidth = CGFloat(barCount) * (barWidth + spacing)
        let totalHeight: CGFloat = 14
        frame.size = CGSize(width: totalWidth, height: totalHeight)

        for i in 0 ..< barCount {
            let xPosition = CGFloat(i) * (barWidth + spacing)
            let barLayer = CAShapeLayer()
            barLayer.frame = CGRect(x: xPosition, y: 0, width: barWidth, height: totalHeight)
            barLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            barLayer.position = CGPoint(x: xPosition + barWidth / 2, y: totalHeight / 2)
            barLayer.fillColor = NSColor.white.cgColor
            barLayer.backgroundColor = NSColor.white.cgColor
            barLayer.allowsGroupOpacity = false
            barLayer.masksToBounds = true
            let path = NSBezierPath(roundedRect: CGRect(x: 0, y: 0, width: barWidth, height: totalHeight),
                                    xRadius: barWidth / 2,
                                    yRadius: barWidth / 2)
            barLayer.path = path.cgPath
            barLayers.append(barLayer)
            barScales.append(0.35)
            layer?.addSublayer(barLayer)
        }
    }
    
    private func startAnimating() {
        guard window != nil, animationTimer == nil else { return }
        let usesRealAudio = realAudioSetting && SystemAudioAnalyzer.hasPermission
        // Decorative bars can loop entirely in Core Animation. Only live audio
        // needs a repeating main-thread timer to receive new samples.
        guard usesRealAudio else {
            for bar in barLayers {
                let pulse = CAKeyframeAnimation(keyPath: "transform.scale.y")
                let heights = (0..<48).map { _ in CGFloat.random(in: 0.35...1) }
                pulse.values = heights + [heights[0]]
                pulse.duration = Double(heights.count) * 0.3
                pulse.repeatCount = .infinity
                bar.add(pulse, forKey: "scaleY")
            }
            return
        }
        if !holdsAnalyzer {
            SystemAudioAnalyzer.shared.acquire()
            holdsAnalyzer = true
        }
        let interval: TimeInterval = 1.0 / 30.0
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.updateBars()
        }
        timer.tolerance = interval * 0.1
        animationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopAnimating() {
        animationTimer?.invalidate()
        animationTimer = nil
        if holdsAnalyzer {
            SystemAudioAnalyzer.shared.release()
            holdsAnalyzer = false
        }
        resetBars()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            stopAnimating()
        } else if isPlaying {
            startAnimating()
        }
    }

    private func updateBars() {
        let realLevels = SystemAudioAnalyzer.shared.currentLevels()
        let isReal = realLevels?.count == barLayers.count

        for (i, barLayer) in barLayers.enumerated() {
            let currentScale = barScales[i]
            let targetScale: CGFloat
            if isReal, let levels = realLevels {
                targetScale = 0.35 + 0.65 * CGFloat(levels[i])
            } else {
                targetScale = CGFloat.random(in: 0.35 ... 1.0)
            }
            barScales[i] = targetScale
            let animation = CABasicAnimation(keyPath: "transform.scale.y")
            animation.fromValue = currentScale
            animation.toValue = targetScale
            animation.duration = isReal ? 1.0 / 30.0 : 0.3
            animation.autoreverses = !isReal
            animation.fillMode = .forwards
            animation.isRemovedOnCompletion = false
            barLayer.add(animation, forKey: "scaleY")
        }
    }
    
    private func resetBars() {
        for (i, barLayer) in barLayers.enumerated() {
            barLayer.removeAllAnimations()
            barLayer.transform = CATransform3DMakeScale(1, 0.35, 1)
            barScales[i] = 0.35
        }
    }
    
    func configure(playing: Bool, realAudio: Bool) {
        guard playing != isPlaying || realAudioSetting != realAudio else { return }
        stopAnimating()
        realAudioSetting = realAudio
        isPlaying = playing
        if playing { startAnimating() }
    }
}

struct AudioSpectrumView: NSViewRepresentable {
    @Binding var isPlaying: Bool
    @Default(.realAudioVisualizer) private var realAudio
    
    func makeNSView(context: Context) -> AudioSpectrum {
        let spectrum = AudioSpectrum()
        spectrum.configure(playing: isPlaying, realAudio: realAudio)
        return spectrum
    }
    
    func updateNSView(_ nsView: AudioSpectrum, context: Context) {
        nsView.configure(playing: isPlaying, realAudio: realAudio)
    }
}

#Preview {
    AudioSpectrumView(isPlaying: .constant(true))
        .frame(width: 16, height: 20)
        .padding()
}
