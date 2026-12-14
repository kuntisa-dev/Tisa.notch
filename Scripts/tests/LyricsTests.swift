import Foundation

@main struct LyricsTests {
    static func main() throws {
        let track = LyricTrack(title: "Test Artist - A + B & C (Official Video)", artist: "Test Artist - Topic",
                               album: "", source: "com.brave.Browser", duration: 100)
        let query = track.searchURL!.absoluteString
        precondition(query.contains("A%20%2B%20B%20%26%20C") && !query.contains("Topic") && !query.contains("Video"))
        let candidates = Data(#"""
        [
          {"trackName":"A + B & C","artistName":"Test Artist","duration":100,"plainLyrics":"Untimed"},
          {"trackName":"A + B & C","artistName":"Another Artist","duration":100,"syncedLyrics":"[00:02]Cover"},
          {"trackName":"A + B & C","artistName":"Test Artist","duration":120,"syncedLyrics":"[00:02]Other cut"},
          {"trackName":"A + B & C","artistName":"Test Artist","duration":99,"syncedLyrics":"[00:02.5][00:15.123]First\n[00:05]\n[offset:+100]"}
        ]
        """#.utf8)
        let sheet = try track.bestMatch(in: candidates)
        precondition(sheet.lines.count == 3 && sheet.lines[0].text == "First")
        precondition(sheet.lines[1].text.isEmpty && sheet.lines[2].text == sheet.lines[0].text)
        precondition(abs(sheet.lines[2].time - 15.023) < 1e-6)
        precondition(sheet.nextIndex(at: 0) == 0 && sheet.nextIndex(at: 2.4) == 1)
        precondition(sheet.nextIndex(at: 70) == 3 && sheet.nextIndex(at: 6) == 2)
        let plain = try track.bestMatch(in: Data(#"[{"trackName":"A + B & C","artistName":"Test Artist","plainLyrics":"Untimed"}]"#.utf8))
        precondition(plain.isEmpty && LyricSheet.parse("untimed words").isEmpty)

        let anchor = Date(timeIntervalSince1970: 100)
        func timing(_ lead: Int, _ speed: Double, at seconds: Double) -> (index: Int?, delay: TimeInterval?) {
            LyricClock(anchor: anchor, elapsed: 2, rate: speed, sheet: sheet, leadMilliseconds: lead)
                .cue(at: anchor.addingTimeInterval(seconds))
        }
        precondition(abs(timing(150, 1, at: 0).delay! - 0.25) < 1e-6)
        precondition(timing(150, 1, at: 0.26).index == 0 && timing(0, 1, at: 0.26).index == nil)
        precondition(abs(timing(150, 2, at: 0).delay! - 0.125) < 1e-6)
        precondition(timing(-150, 1, at: 0.5).index == nil && timing(-150, 1, at: 0.6).index == 0)
        precondition(timing(150, 0, at: 60).index == nil && timing(150, 0, at: 60).delay == nil)
        precondition(timing(150, 1, at: 60).delay == nil)

        // Spotify uses transient class names and empty padding rows at the ends.
        let past = ["row", "past"]
        let current = ["row", "active"]
        let future = ["row", "future"]
        let leading = past + ["spacer"]
        let trailing = future + ["spacer"]
        precondition(SpotifyLyrics.highlightedIndex([leading, leading, current, future, trailing]) == 2)
        precondition(SpotifyLyrics.highlightedIndex([leading, past, past, current, trailing]) == 3)
        precondition(SpotifyLyrics.highlightedIndex([leading, current, current, trailing]) == nil)
        precondition(SpotifyLyrics.highlightedIndex([leading, past, future, trailing]) == nil)
        precondition(SpotifyLyrics.highlightedIndex([]) == nil)

        var state = PlaybackState(bundleIdentifier: "")
        func update(_ json: String, at seconds: Double) throws {
            let message = try JSONDecoder().decode(NowPlayingUpdate.self, from: Data(json.utf8))
            state = message.applyingTimingAndMetadata(to: state, now: Date(timeIntervalSince1970: seconds))
        }
        try update(#"{"payload":{"bundleIdentifier":"com.spotify.client","title":"Hello","artist":"Artist","durationMicros":212400000,"elapsedTimeMicros":12500000,"timestampEpochMicros":100125000,"playing":true}}"#, at: 101)
        precondition(state.currentTime == 12.5 && state.duration == 212.4)
        try update(#"{"diff":true,"payload":{"volume":0.4}}"#, at: 102)
        precondition(state.lastUpdated.timeIntervalSince1970 == 100.125)
        try update(#"{"diff":true,"payload":{"playing":false,"playbackRate":0}}"#, at: 103.125)
        precondition(state.currentTime == 15.5 && !state.isPlaying)
        try update(#"{"diff":true,"payload":{"playing":true}}"#, at: 120)
        precondition(state.currentTime == 15.5 && state.lastUpdated.timeIntervalSince1970 == 120 && state.playbackRate == 1)
        try update(#"{"diff":true,"payload":{"playbackRate":2}}"#, at: 121)
        precondition(state.currentTime == 16.5 && state.playbackRate == 2)
        try update(#"{"diff":true,"payload":{"elapsedTimeMicros":2500000}}"#, at: 122)
        precondition(state.currentTime == 2.5 && state.lastUpdated.timeIntervalSince1970 == 122)
        try update(#"{"diff":true,"payload":{"parentApplicationBundleIdentifier":"com.brave.Browser","title":"New song"}}"#, at: 123)
        precondition(state.currentTime == 0 && state.artist.isEmpty && state.playbackRate == 1 && state.duration == 0)
        try update(#"{"payload":{"bundleIdentifier":"com.apple.Music","title":"Other","elapsedTimeMicros":30100000,"playing":false}}"#, at: 124)
        precondition(state.currentTime == 30.1 && state.bundleIdentifier == "com.apple.Music" && !state.isPlaying)
        print("Passed timing offsets, Spotify highlight detection, synced-only matching, browser metadata, pause, resume, rate, seek and source switch tests.")
    }
}
