import AppKit
import ApplicationServices

/// Read only the highlighted line from Spotify's open desktop Lyrics view.
/// No Spotify credentials, entire song text or timing estimates are needed.
actor SpotifyLyrics {
    enum State: Equatable {
        case needsAccess, openLyrics, unavailable
        case line(String)
    }

    private struct Panel {
        let song: AXUIElement
        let rows: [AXUIElement]
        let highlight: Set<String>
        var current: Int
        var text: String
    }

    private var panel: Panel?

    private func value<T>(_ node: AXUIElement, _ key: String) -> T? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(node, key as CFString, &result) == .success else { return nil }
        return result as? T
    }

    private func children(_ node: AXUIElement) -> [AXUIElement] {
        value(node, "AXChildren") ?? []
    }

    private func title(_ node: AXUIElement) -> String {
        value(node, "AXTitle") ?? ""
    }

    private func classes(_ node: AXUIElement) -> [String] {
        value(node, "AXDOMClassList") ?? []
    }

    private func find(_ root: AXUIElement, limit: Int, matching: (AXUIElement) -> Bool) -> AXUIElement? {
        var queue = [root]
        for index in 0..<limit {
            guard index < queue.count, !Task.isCancelled else { break }
            let node = queue[index]
            if matching(node) { return node }
            if queue.count < limit { queue.append(contentsOf: children(node).prefix(limit - queue.count)) }
        }
        return nil
    }

    private func matches(_ song: AXUIElement, _ track: LyricTrack) -> Bool {
        let text = title(song)
        return text.localizedCaseInsensitiveContains(track.title)
            && (track.artist.isEmpty || text.localizedCaseInsensitiveContains(track.artist))
    }

    // Spotify uses different styles for past, current and future lines. Learn the
    // styles from the ends of the list instead of hard-coding generated CSS names.
    static func highlightedIndex(_ styles: [[String]]) -> Int? {
        guard styles.count >= 3, let first = styles.first, let last = styles.last,
              let family = first.first, family == last.first else { return nil }
        let common = Set(first + last)
        let candidates = styles.indices.filter { i in
            styles[i].first == family && styles[i].contains { !common.contains($0) }
        }
        return candidates.count == 1 ? candidates.first : nil
    }

    private func lineText(_ row: AXUIElement) -> String? {
        if children(row).isEmpty { return "♫" }
        guard let label = find(row, limit: 6, matching: { value($0, "AXRole") == "AXStaticText" }),
              let text: String = value(label, "AXValue"), !text.isEmpty else { return nil }
        return text
    }

    private func refresh(_ cached: inout Panel) -> Bool {
        func active(_ row: AXUIElement) -> Bool {
            !cached.highlight.isDisjoint(with: classes(row))
        }
        // Only read text on a line change. Check the next row before scanning for a seek.
        if active(cached.rows[cached.current]) { return true }
        let next = cached.current + 1
        let index = next < cached.rows.count && active(cached.rows[next])
            ? next : cached.rows.firstIndex(where: active)
        guard let index, let text = lineText(cached.rows[index]) else { return false }
        cached.current = index
        cached.text = text
        return true
    }

    func read(_ track: LyricTrack, open: Bool = false) -> State {
        guard track.source == "com.spotify.client" else { return .unavailable }
        guard AXIsProcessTrusted() else { panel = nil; return .needsAccess }
        if var cached = panel, matches(cached.song, track), refresh(&cached) {
            panel = cached
            return .line(cached.text)
        }
        panel = nil
        guard let spotify = NSRunningApplication.runningApplications(withBundleIdentifier: track.source).first else { return .unavailable }
        let app = AXUIElementCreateApplication(spotify.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 0.2)
        guard let windows: [AXUIElement] = value(app, "AXWindows"), let window = windows.first,
              let web = find(window, limit: 50, matching: { value($0, "AXRole") == "AXWebArea" }),
              let main = children(web).first(where: { value($0, "AXDOMIdentifier") == "main" }),
              let layout = find(main, limit: 10, matching: { children($0).contains { value($0, "AXDOMIdentifier") == "global-nav-bar" } })
        else { return .openLyrics }

        let sections = children(layout)
        guard let bar = sections.first(where: { title($0) == "Now playing bar" }),
              let song = children(bar).first, matches(song, track) else { return .openLyrics }
        guard let button = children(bar).first(where: { title($0) == "Lyrics" && value($0, "AXRole") == "AXCheckBox" }),
              value(button, "AXEnabled") == true else { return .unavailable }
        if value(button, "AXValue") != 1 {
            // Only change Spotify's visible page in response to a user click.
            if open { AXUIElementPerformAction(button, "AXPress" as CFString) }
            return .openLyrics
        }
        for section in sections {
            guard let controls = children(section).first,
                  let selector = children(controls).first(where: { value($0, "AXRole") == "AXRadioGroup" }),
                  children(selector).contains(where: { title($0) == "Show lyrics" && value($0, "AXValue") == 1 })
            else { continue }
            guard let pane = children(section).dropFirst().first,
                  let list = find(pane, limit: 40, matching: {
                      let items = children($0)
                      guard items.count >= 4, let family = classes(items[0]).first else { return false }
                      return classes(items[1]).first == family && classes(items[items.count - 2]).first == family
                  }) else { continue }
            // The attribution below the lyrics has a different element style.
            let items = children(list)
            guard let first = items.first, let family = classes(first).first else { continue }
            let styles = Array(items.map(classes).prefix { $0.first == family })
            if let index = Self.highlightedIndex(styles), let line = lineText(items[index]) {
                let highlight = Set(styles[index]).subtracting(styles[0] + styles[styles.count - 1])
                panel = Panel(song: song, rows: Array(items.prefix(styles.count)), highlight: highlight,
                              current: index, text: line)
                return .line(line)
            }
            return .unavailable
        }
        return .openLyrics
    }
}
