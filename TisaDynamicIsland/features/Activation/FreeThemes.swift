import Defaults
import SwiftUI

extension Defaults.Keys {
    static let starterDecoration = Key<String>("starterDecoration", default: "Khmer New Year")
    static let starterAccent = Key<String>("starterAccent", default: "Rose")
}

enum StarterPalette {
    static let colors: [(name: String, color: Color)] = [
        ("Rose", TisaPalette.rose), ("Indigo", Color.indigo), ("Mint", Color.mint)
    ]
    static var current: Color {
        colors.first { $0.name == Defaults[.starterAccent] }?.color ?? TisaPalette.rose
    }
}

struct FreeAppearance: View {
    @Default(.starterAccent) private var selected
    var body: some View {
        Form {
            Section("Accent color") {
                ForEach(StarterPalette.colors, id: \.name) { item in
                    Button {
                        selected = item.name
                        NotificationCenter.default.post(name: Notification.Name("AccentColorChanged"), object: nil)
                    } label: {
                        HStack {
                            Circle().fill(item.color).frame(width: 22, height: 22)
                            Text(item.name)
                            Spacer()
                            if selected == item.name { Image(systemName: "checkmark").foregroundStyle(item.color) }
                        }
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            Section {
                ProRow(title: "Custom colors, glass styles and music visualizers")
                Button("Choose a decoration") { SettingsWindowController.shared.showPage(.themes) }
            }
        }
    }
}

extension Season {
    var includedInFree: Bool { self == .christmas || self == .khmerNewYear }
}

/// Preview overrides never reach the saved season switches. The delayed task
/// belongs to the preview, so leaving Settings cannot extend the trial.
@Observable
final class DecorationPreview {
    static let shared = DecorationPreview()
    private(set) var active: Season?
    private(set) var tried = Set<Season>()
    private var expiry: Task<Void, Never>?

    @MainActor
    func start(_ season: Season) {
        guard !ProAccess.shared.isPro, !season.includedInFree, tried.insert(season).inserted else { return }
        stop()
        active = season
        expiry = Task {
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            active = nil
        }
    }

    @MainActor
    func stop() {
        expiry?.cancel()
        expiry = nil
        active = nil
    }

    @MainActor
    func select(_ season: Season?) {
        guard season?.includedInFree != false else { return }
        stop()
        Defaults[.starterDecoration] = season?.title ?? "Off"
    }

    func modes(selection: String) -> SeasonModes {
        let chosen = active ?? Season.allCases.first { $0.includedInFree && $0.title == selection }
        var modes = SeasonModes(christmas: .off, halloween: .off, khmerNewYear: .off)
        if let chosen { modes[chosen] = .on }
        return modes
    }
}

struct FreeThemes: View {
    private let preview = DecorationPreview.shared
    @Default(.starterDecoration) private var selection

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SettingsHeading("Decorations", "sparkles")
                ForEach(Season.allCases.sorted { $0.includedInFree && !$1.includedInFree }, id: \.self) { season in
                    HStack(spacing: 12) {
                        SeasonLogo(season: season)
                        Text(season.title).font(.headline)
                        Spacer()
                        if season.includedInFree {
                            let chosen = selection == season.title
                            Button(chosen ? "Turn off" : "Use") { preview.select(chosen ? nil : season) }
                                .disabled(preview.active != nil)
                        } else {
                            if preview.active == season {
                                Button("End preview") { preview.stop() }
                            } else if !preview.tried.contains(season) {
                                Button("Preview 15s") { preview.start(season) }
                            }
                            Button { SettingsWindowController.shared.showPro() } label: { ProBadge() }
                                .buttonStyle(.plain).help("Unlock all decorations")
                        }
                    }
                    .padding(12)
                    .background(TisaPalette.card, in: RoundedRectangle(cornerRadius: 12))
                }
                Text("Try each Pro decoration for 15 seconds per launch. Look at the top of your screen to see the preview.")
                    .font(.callout).foregroundStyle(.secondary)
                ProRow(title: "All backgrounds, custom pictures and decoration controls")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 14)], spacing: 14) {
                    ForEach(NotchTheme.Family.drawn.themes) { theme in
                        ThemeCard(theme: theme, selected: false) { SettingsWindowController.shared.showPro() }
                            .overlay(alignment: .topTrailing) { ProBadge().padding(12).allowsHitTesting(false) }
                    }
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 18)
        }
    }
}
