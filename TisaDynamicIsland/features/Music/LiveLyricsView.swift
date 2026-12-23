import SwiftUI
import Defaults

/// Resolve the same accent and contrast as the rest of Now Playing once per redraw.
private struct LyricStyle {
    let accent = NotchInk.label
    let glow: Bool

    func line(_ text: String, active: Bool = true, size: CGFloat) -> some View {
        Text(verbatim: text.isEmpty ? "♫" : text)
            .font(.notch(.headline, size: size).weight(active ? .bold : .medium))
            .multilineTextAlignment(.center)
            .foregroundStyle(active ? accent : NotchInk.tertiary)
            .shadow(color: active && glow ? accent.opacity(0.24) : .clear, radius: 4)
    }
}

struct LiveLyricsView: View {
    @EnvironmentObject private var vm: TisaViewModel
    @ObservedObject var music: MusicManager
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activeIndex: Int?
    @Default(.lyricLeadMilliseconds) private var lyricLead
    @Default(.notchTheme) private var theme
    @Default(.themeGlowTiles) private var glowTiles

    var body: some View {
        let style = LyricStyle(glow: glowTiles && theme != .classic && theme.effectiveGlass == nil)
        let clock = LyricClock(anchor: music.timestampDate, elapsed: music.elapsedTime,
                               rate: music.isPlaying ? music.playbackRate : 0,
                               sheet: music.lyrics, leadMilliseconds: lyricLead)
        Group {
            if !clock.sheet.lines.isEmpty {
                if compact {
                    let index = activeIndex ?? -1
                    let text = clock.sheet.lines.indices.contains(index) ? clock.sheet.lines[index].text : ""
                    style.line(text, size: NotchTextRole.caption.size)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .help(text)
                } else {
                    timedLines(clock.sheet.lines, style: style)
                }
            } else if let track = music.spotifyLyricsTrack {
                SpotifyLyricsView(track: track, compact: compact, clock: clock, style: style)
                    .id(track)
                    .contextMenu {
                        Button("Retry synced lyrics") { music.refreshLyrics() }
                    }
            } else if music.lyricsLookupFailed {
                Button("Retry lyrics") { music.refreshLyrics() }
                    .buttonStyle(.plain)
                    .font(.notch(.caption).weight(.semibold))
            } else {
                Text("No synced lyrics")
                    .font(.notch(.caption))
                    .foregroundStyle(NotchInk.secondary)
            }
        }
        .foregroundStyle(style.accent)
        .padding(.horizontal, Ink.active ? GlassSpec.pillPadding.horizontal : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            // A single plate stays still while lines scroll on clear picture themes.
            if Ink.active {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Ink.rowFill)
            }
        }
        .onHover { vm.isHoveringLyrics = $0 }
        .onDisappear { vm.isHoveringLyrics = false }
        .task(id: clock) {
            while !Task.isCancelled {
                let cue = clock.cue(at: .now)
                activeIndex = cue.index
                guard let delay = cue.delay else { return }
                try? await Task.sleep(for: .seconds(delay), tolerance: .milliseconds(3))
            }
        }
    }

    private func timedLines(_ lines: [LyricSheet.Line], style: LyricStyle) -> some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(lines.indices, id: \.self) { index in
                            let line = lines[index]
                            let selected = index == activeIndex
                            Button {
                                music.seek(to: line.time)
                            } label: {
                                style.line(line.text, active: selected, size: 13)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, minHeight: 17)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id(index)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .help("Play from this line")
                        }
                    }
                    .padding(.vertical, max(0, (geometry.size.height - 17) / 2))
                }
                .onChange(of: activeIndex, initial: true) { previous, current in
                    withAnimation(reduceMotion || previous == current ? nil : .easeOut(duration: 0.12)) {
                        proxy.scrollTo(current ?? 0, anchor: .center)
                    }
                }
                .mask(LinearGradient(stops: [
                    .init(color: .clear, location: 0), .init(color: .black, location: 0.15),
                    .init(color: .black, location: 0.85), .init(color: .clear, location: 1)
                ], startPoint: .top, endPoint: .bottom))
            }
        }
    }
}

private struct SpotifyLyricsView: View {
    let track: LyricTrack
    let compact: Bool
    let clock: LyricClock
    let style: LyricStyle
    @State private var reader = SpotifyLyrics()
    @State private var status: SpotifyLyrics.State?

    var body: some View {
        Group {
            switch status {
            case .line(let line):
                style.line(line, size: compact ? NotchTextRole.caption.size : 14)
                    .lineLimit(compact ? 2 : 3)
                    .minimumScaleFactor(0.78)
                    .help(line)
                    .transaction { $0.animation = nil }
            case .needsAccess:
                Button("Connect Spotify") {
                    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
                    if !AXIsProcessTrustedWithOptions(options as CFDictionary) {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                    }
                }
                .help("Allow Super Notch in Accessibility to read the highlighted line in Spotify’s Lyrics view.")
            case .openLyrics:
                Button("Open Spotify lyrics") { openSpotifyLyrics() }
                    .help("Keep Spotify’s Lyrics view open to follow the highlighted line.")
            case .unavailable:
                Text("No synced Spotify lyrics").foregroundStyle(NotchInk.secondary)
            case nil:
                Text("Checking Spotify…").foregroundStyle(NotchInk.secondary)
            }
        }
        .buttonStyle(.plain)
        .font(.notch(.caption).weight(.semibold))
        // A seek, resume or pause must interrupt the previous poll immediately.
        .task(id: clock) {
            while !Task.isCancelled {
                let start = ContinuousClock.now
                let next = await reader.read(track)
                guard !Task.isCancelled else { return }
                if status != next { status = next }
                if case .line = next, clock.rate > 0 {
                    try? await Task.sleep(until: start + .milliseconds(50), tolerance: .milliseconds(4))
                } else {
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
    }

    private func openSpotifyLyrics() {
        Task {
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: track.source) else { return }
            _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: .init())
            try? await Task.sleep(for: .milliseconds(600))
            _ = await reader.read(track, open: true)
        }
    }
}
