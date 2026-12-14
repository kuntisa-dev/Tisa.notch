//
//  ThemeVideoTranscoder.swift
//  TisaDynamicIsland
//
//  Prepares a video or a Live Photo's clip for a picture theme, once, when it is chosen:
//  picture only (no sound), turned upright, scaled down to what the open notch can show and
//  up to 120 frames a second at the source cadence. Also takes the first
//  frame, which is shown until the video plays so the start is seamless.
//

import AppKit
import AVFoundation

enum ThemeVideoTranscoder {
    enum Failure: LocalizedError {
        case noVideo
        case conversionUnavailable

        var errorDescription: String? {
            switch self {
            case .noVideo: return "That file has no video in it."
            case .conversionUnavailable: return "macOS could not convert that video."
            }
        }
    }

    /// Pixels the open notch needs to look sharp on a Retina screen (720 × 220 points, with
    /// room for Move down). Bigger videos are scaled down until they just cover this.
    static let coverSize = CGSize(width: 1600, height: 600)
    /// Longer videos keep their first minute.
    static let maximumDuration = CMTime(seconds: 60, preferredTimescale: 600)
    static let maximumFrameRate: Float = 120

    /// Writes the picture of `source`, without sound, to `destination` as a QuickTime movie.
    static func prepare(_ source: URL, to destination: URL) async throws {
        let asset = AVURLAsset(url: source)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw Failure.noVideo }
        let (naturalSize, transform, frameRate, timeRange) = try await track.load(
            .naturalSize, .preferredTransform, .nominalFrameRate, .timeRange
        )

        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(
            withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid
        ) else { throw Failure.conversionUnavailable }
        let duration = CMTimeMinimum(timeRange.duration, maximumDuration)
        try videoTrack.insertTimeRange(CMTimeRange(start: timeRange.start, duration: duration), of: track, at: .zero)

        // Phone videos are stored sideways with a transform that turns them upright; that
        // transform can also move the picture off the origin, so it is moved back before scaling.
        let upright = CGRect(origin: .zero, size: naturalSize).applying(transform)
        let scale = min(1, max(coverSize.width / upright.width, coverSize.height / upright.height))
        let renderSize = CGSize(width: evenPixels(upright.width * scale), height: evenPixels(upright.height * scale))
        let placement = transform
            .concatenating(CGAffineTransform(translationX: -upright.minX, y: -upright.minY))
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))

        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
        layerInstruction.setTransform(placement, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        instruction.layerInstructions = [layerInstruction]

        let rate = frameRate.isFinite && frameRate > 0 ? min(frameRate, maximumFrameRate) : 30
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(seconds: 1 / Double(rate), preferredTimescale: 720_000)
        videoComposition.instructions = [instruction]

        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw Failure.conversionUnavailable
        }
        export.videoComposition = videoComposition
        try? FileManager.default.removeItem(at: destination)
        try await export.export(to: destination, as: .mov)
    }

    /// The first frame of a prepared video, as JPEG data.
    static func firstFrameJPEG(of video: URL) async throws -> Data {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: video))
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let frame = try await generator.image(at: .zero).image
        guard let data = NSBitmapImageRep(cgImage: frame).representation(using: .jpeg, properties: [.compressionFactor: 0.9]) else {
            throw Failure.conversionUnavailable
        }
        return data
    }

    /// Video encoders want even dimensions.
    private static func evenPixels(_ value: CGFloat) -> CGFloat {
        max(2, (value / 2).rounded(.down) * 2)
    }
}
