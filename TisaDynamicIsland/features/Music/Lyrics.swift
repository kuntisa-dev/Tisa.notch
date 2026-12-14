import Foundation

struct LyricSheet: Equatable {
    struct Line: Equatable {
        let time: TimeInterval
        let text: String
    }

    var lines: [Line] = []

    var isEmpty: Bool { lines.isEmpty }

    // Upper bound gives the first future cue, including during the intro.
    func nextIndex(at position: TimeInterval) -> Int {
        var low = 0
        var high = lines.count
        while low < high {
            let middle = (low + high) / 2
            if lines[middle].time <= position { low = middle + 1 }
            else { high = middle }
        }
        return low
    }

    static func parse(_ lrc: String) -> [Line] {
        var offset: Double = 0
        var cues: [Line] = []
        for row in lrc.split(whereSeparator: \.isNewline) {
            var text = row.trimmingCharacters(in: .whitespaces)
            var times: [Double] = []
            while text.hasPrefix("["), let end = text.firstIndex(of: "]") {
                let tag = text[text.index(after: text.startIndex)..<end]
                let parts = tag.split(separator: ":", maxSplits: 1)
                guard parts.count == 2 else { break }
                if parts[0].lowercased() == "offset", let milliseconds = Double(parts[1]), milliseconds.isFinite {
                    offset = milliseconds / 1000
                } else if let minutes = Int(parts[0]), minutes >= 0,
                          let seconds = Double(parts[1]), (0..<60).contains(seconds) {
                    times.append(Double(minutes) * 60 + seconds)
                } else { break }
                text = text[text.index(after: end)...].trimmingCharacters(in: .whitespaces)
            }
            // Empty cues end the sung line during an instrumental break.
            for time in times { cues.append(Line(time: time, text: text)) }
        }
        guard cues.contains(where: { !$0.text.isEmpty }) else { return [] }
        return cues.sorted { $0.time < $1.time }.map { Line(time: max(0, $0.time - offset), text: $0.text) }
    }
}

/// Use the same adjusted position for the highlight and the next wake-up.
struct LyricClock: Equatable {
    let anchor: Date
    let elapsed: TimeInterval
    let rate: Double
    let sheet: LyricSheet
    let leadMilliseconds: Int

    func cue(at date: Date) -> (index: Int?, delay: TimeInterval?) {
        let position = elapsed + date.timeIntervalSince(anchor) * rate + Double(leadMilliseconds) / 1000
        let next = sheet.nextIndex(at: position)
        let current = next == 0 ? nil : next - 1
        guard rate > 0, next < sheet.lines.count else { return (current, nil) }
        return (current, (sheet.lines[next].time - position) / rate)
    }
}

struct LyricTrack: Hashable {
    let title: String
    let artist: String
    let album: String
    let source: String
    let duration: TimeInterval

    // Browser media sessions often use the video title and channel as song metadata.
    private var searchTerms: (title: String, artist: String) {
        var name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var credit = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        if source.hasPrefix("com.brave.Browser") || source.hasPrefix("com.google.Chrome")
            || source == "com.apple.Safari" || source == "org.mozilla.firefox" {
            credit = credit.replacingOccurrences(of: #"(?i)(?:\s*-\s*topic|vevo|\s+official)$"#, with: "", options: .regularExpression)
            name = name.replacingOccurrences(of: #"(?i)\s*[\[(|–-]\s*(?:official\s+)?(?:music video|audio|mv|lyrics?|lyric video|video|visualizer)\s*[\])]?$"#, with: "", options: .regularExpression)
            for separator in [" - ", " – ", " | "] {
                guard let split = name.range(of: separator) else { continue }
                let prefix = String(name[..<split.lowerBound])
                let suffix = String(name[split.upperBound...])
                if !prefix.isEmpty && !suffix.isEmpty && (credit.isEmpty || key(prefix) == key(credit)) {
                    credit = prefix
                    name = suffix
                    break
                }
            }
        }
        return (name, credit)
    }

    private func key(_ text: String) -> String {
        text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    var searchURL: URL? {
        let terms = searchTerms
        guard !terms.title.isEmpty, var url = URLComponents(string: "https://lrclib.net/api/search") else { return nil }
        var items = [URLQueryItem(name: "track_name", value: terms.title)]
        if !terms.artist.isEmpty { items.append(URLQueryItem(name: "artist_name", value: terms.artist)) }
        url.queryItems = items
        url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return url.url
    }

    private struct Match: Decodable {
        let trackName: String
        let artistName: String
        let albumName: String?
        let duration: Double?
        let syncedLyrics: String?
    }

    func bestMatch(in data: Data) throws -> LyricSheet {
        let results = try JSONDecoder().decode([Match].self, from: data)
        let terms = searchTerms
        let song = key(terms.title)
        let credit = key(terms.artist)
        var best = LyricSheet()
        var bestScore = -1.0
        for match in results {
            guard key(match.trackName) == song, let text = match.syncedLyrics else { continue }
            let candidate = key(match.artistName)
            let exactArtist = !credit.isEmpty && candidate == credit
            let hasLength = duration > 0 && (match.duration ?? 0) > 0
            let difference = hasLength ? abs((match.duration ?? 0) - duration) : 0
            // Avoid timing from another edit. Missing artist metadata requires a close duration.
            guard difference <= 5 else { continue }
            if !exactArtist {
                let collaboration = [", ", " & ", " feat. ", " ft. "].contains {
                    candidate.hasPrefix(credit + $0) || credit.hasPrefix(candidate + $0)
                }
                guard hasLength && difference <= 2 && (credit.isEmpty || collaboration) else { continue }
            }
            var score = exactArtist ? 10.0 : 0.0
            if hasLength { score += 6 - difference }
            if !album.isEmpty && match.albumName.map(key) == key(album) { score += 1 }
            guard score > bestScore else { continue }
            let lines = LyricSheet.parse(text)
            guard !lines.isEmpty else { continue }
            best = LyricSheet(lines: lines)
            bestScore = score
        }
        return best
    }

    func lookup() async throws -> LyricSheet {
        guard let url = searchURL else { return LyricSheet() }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("Tisa Dynamic Island", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try bestMatch(in: data)
    }
}
