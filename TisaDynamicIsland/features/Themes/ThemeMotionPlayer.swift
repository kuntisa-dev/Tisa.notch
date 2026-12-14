//
//  ThemeMotionPlayer.swift
//  TisaDynamicIsland
//
//  The moving part of a picture theme, laid over its still: a Live Photo's clip plays once
//  and fades back to the still, a video loops. Silent, and it never keeps the display awake.
//  It exists only while the open notch shows the backdrop (the backdrop leaves the view tree
//  when the notch closes), so a Live Photo plays each time the notch opens and nothing plays
//  while it is closed.
//

import AVFoundation
import SwiftUI

struct ThemeMotionPlayer: NSViewRepresentable {
    let url: URL
    let loops: Bool

    func makeNSView(context: Context) -> ThemeMotionView {
        ThemeMotionView(url: url, loops: loops)
    }

    func updateNSView(_ nsView: ThemeMotionView, context: Context) {}

    static func dismantleNSView(_ nsView: ThemeMotionView, coordinator: ()) {
        nsView.stop()
    }
}

final class ThemeMotionView: NSView {
    private let player = AVQueuePlayer()
    private let playerLayer = AVPlayerLayer()
    private var looper: AVPlayerLooper?
    private var readyObservation: NSKeyValueObservation?
    private var endObserver: NSObjectProtocol?
    /// A Live Photo's clip has played; it must not fade back in.
    private var finished = false

    init(url: URL, loops: Bool) {
        super.init(frame: .zero)
        wantsLayer = true
        playerLayer.videoGravity = .resizeAspectFill
        // Hidden until the first frame is ready, so the still underneath shows instead of black.
        playerLayer.opacity = 0
        playerLayer.player = player
        layer?.addSublayer(playerLayer)

        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        let item = AVPlayerItem(url: url)
        if loops {
            looper = AVPlayerLooper(player: player, templateItem: item)
        } else {
            player.actionAtItemEnd = .pause
            player.insert(item, after: nil)
            endObserver = NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.finished = true
                    self?.fade(to: 0, duration: 0.45)
                }
            }
        }
        readyObservation = playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] layer, _ in
            guard layer.isReadyForDisplay else { return }
            DispatchQueue.main.async {
                guard let self, !self.finished else { return }
                self.fade(to: 1, duration: 0.2)
            }
        }
        player.play()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// The backdrop never takes clicks.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }

    func stop() {
        readyObservation = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        looper?.disableLooping()
        looper = nil
        player.pause()
        player.removeAllItems()
        playerLayer.player = nil
    }

    private func fade(to opacity: Float, duration: CFTimeInterval) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(duration)
        playerLayer.opacity = opacity
        CATransaction.commit()
    }
}
