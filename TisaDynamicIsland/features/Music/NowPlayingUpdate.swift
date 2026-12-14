import Foundation

struct NowPlayingUpdate: Codable {
    let payload: NowPlayingPayload
    let diff: Bool?
}

struct NowPlayingPayload: Codable {
    let title: String?
    let artist: String?
    let album: String?
    let durationMicros: Double?
    let elapsedTimeMicros: Double?
    let shuffleMode: Int?
    let repeatMode: Int?
    let artworkData: String?
    let timestampEpochMicros: Double?
    let playbackRate: Double?
    let playing: Bool?
    let parentApplicationBundleIdentifier: String?
    let bundleIdentifier: String?
    let volume: Double?
}

extension NowPlayingUpdate {
    /// The adapter sends partial updates. Keep an elapsed time and its matching timestamp
    /// together, including when a pause, resume or rate change arrives without a position.
    func applyingTimingAndMetadata(to previous: PlaybackState, now: Date = Date()) -> PlaybackState {
        let source = payload.parentApplicationBundleIdentifier ?? payload.bundleIdentifier
        let incremental = diff == true && previous.lastUpdated != .distantPast
        var state = PlaybackState(bundleIdentifier: source ?? (incremental ? previous.bundleIdentifier : ""))
        let samePlayer = incremental && state.bundleIdentifier == previous.bundleIdentifier
        state.title = payload.title ?? (samePlayer ? previous.title : "")
        state.artist = payload.artist ?? (samePlayer ? previous.artist : "")
        state.album = payload.album ?? (samePlayer ? previous.album : "")
        state.duration = payload.durationMicros.map { $0 / 1_000_000 } ?? (samePlayer ? previous.duration : 0)
        state.isPlaying = payload.playing ?? (incremental && previous.isPlaying)
        let rate = payload.playbackRate ?? (samePlayer ? previous.playbackRate : 1)
        state.playbackRate = state.isPlaying && rate <= 0 ? 1 : rate

        let timestamp = payload.timestampEpochMicros.map { Date(timeIntervalSince1970: $0 / 1_000_000) }
        let sameTrack = samePlayer && state.title == previous.title && state.artist == previous.artist
        if let elapsed = payload.elapsedTimeMicros {
            state.currentTime = elapsed / 1_000_000
            state.lastUpdated = timestamp ?? now
        } else if !sameTrack {
            state.lastUpdated = timestamp ?? now
        } else if previous.isPlaying != state.isPlaying || previous.playbackRate != state.playbackRate {
            state.lastUpdated = timestamp ?? now
            let delta = max(0, state.lastUpdated.timeIntervalSince(previous.lastUpdated))
            state.currentTime = previous.currentTime + (previous.isPlaying ? delta * previous.playbackRate : 0)
        } else {
            state.currentTime = previous.currentTime
            state.lastUpdated = timestamp ?? previous.lastUpdated
        }
        return state
    }
}
