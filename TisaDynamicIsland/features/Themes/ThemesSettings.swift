//
//  ThemesSettings.swift
//  TisaDynamicIsland
//
//  Settings › Themes: a gallery of little notches dressed in each theme, in three rows
//  (Classic, Drawn art, Your picture), and the options in four boxes: Colour, Glass & text,
//  Picture and Holidays. Each option has an icon; the holidays show their own pixel art.
//  The tab bar's right-click menu has the same list (ThemeMenu).
//

import Defaults
import PhotosUI
import SwiftUI

enum ThemeSwitcher {
    /// Picks a theme. A picture theme asks for its picture the first time.
    @MainActor
    static func select(_ theme: NotchTheme) {
        guard ProAccess.shared.isPro else { return SettingsWindowController.shared.showPro() }
        if theme.usesPicture && ThemePicture.image(for: theme) == nil {
            ThemePicture.choose(for: theme)
            return
        }
        Defaults[.notchTheme] = theme
        NotificationCenter.default.post(name: .notchThemeChanged, object: nil)
        NotificationCenter.default.post(name: NSNotification.Name("AccentColorChanged"), object: nil)
    }
}

/// Theme submenu for right-click menus in the notch.
struct ThemeMenu: View {
    @Default(.notchTheme) private var current
    @DecorationModes private var seasonModes

    var body: some View {
        let modes = seasonModes
        let season = modes.current()
        Menu("Theme") {
            if !ProAccess.shared.isPro {
                ForEach(Season.allCases.filter(\.includedInFree), id: \.self) { item in
                    Toggle(item.title, isOn: Binding(get: { season == item }, set: {
                        DecorationPreview.shared.select($0 ? item : nil)
                    }))
                }
                Button("Preview Pro decorations…") { SettingsWindowController.shared.showPage(.themes) }
            } else {
                // Classic alone needs no heading of its own.
                ForEach(NotchTheme.Family.allCases, id: \.self) { family in
                    if family == .classic {
                        themeButtons(family.themes)
                    } else {
                        Section(family.title) { themeButtons(family.themes) }
                    }
                }
                Divider()
                // On for one season sets the others' On back to Automatic, so only one shows.
                ForEach(Season.allCases, id: \.self) { item in
                    Toggle("\(item.title) Decorations", isOn: Binding(
                        get: { season == item },
                        set: { modes.setting(item, to: $0 ? .on : .off).store() }
                    ))
                }
                Divider()
                Button("Choose Picture or Video…") { ThemePicture.choose(for: current.usesPicture ? current : .myPicture) }
            }
        }
    }

    private func themeButtons(_ themes: [NotchTheme]) -> some View {
        ForEach(themes) { theme in
            Button {
                ThemeSwitcher.select(theme)
            } label: {
                if theme == current {
                    Label(theme.title, systemImage: "checkmark")
                } else {
                    Text(theme.title)
                }
            }
        }
    }
}

struct ThemesSettings: View {
    @Default(.notchTheme) private var current
    @Default(.themeSetsAccent) private var setsAccent
    @Default(.themePictureDim) private var dim
    @Default(.themePictureBlur) private var blur
    @Default(.themePictureFile) private var pictureFile
    @Default(.themePictures) private var pictures
    @Default(.themePictureDims) private var pictureDims
    @Default(.themePictureOffsets) private var pictureOffsets
    @Default(.themePictureMotions) private var pictureMotions
    @Default(.themeGlowTiles) private var glowTiles
    @Default(.cardGlassChoice) private var glassChoice
    @Default(.textOnGlass) private var textOnGlass
    @Default(.themeColorIcons) private var colorIcons
    @DecorationModes private var seasonModes
    @Default(.christmasLightColors) private var christmasColors
    @Default(.christmasLevel) private var christmasLevel
    @Default(.khmerNewYearLightColors) private var khmerNewYearColors
    @Default(.khmerNewYearLevel) private var khmerNewYearLevel
    @Default(.halloweenLightColors) private var halloweenColors
    @Default(.halloweenLevel) private var halloweenLevel
    @Default(.avengersLevel) private var avengersLevel
    @Default(.avengersColors) private var avengersColors
    @ObservedObject private var importer = ThemeMediaImporter.shared
    @State private var photosItem: PhotosPickerItem?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let columns = [GridItem(.adaptive(minimum: 196), spacing: 14)]
    /// A row's icon square and the gap after it; sub-options and dividers start past it.
    private let iconColumn: CGFloat = 24 + 12

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(NotchTheme.Family.allCases, id: \.self) { family in
                    VStack(alignment: .leading, spacing: 8) {
                        heading(family.title, symbol: family.symbol)
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(family.themes) { theme in
                                ThemeCard(theme: theme, selected: theme == current) {
                                    withAnimation(.smooth(duration: 0.25)) { ThemeSwitcher.select(theme) }
                                }
                            }
                        }
                    }
                }

                box("Colour", symbol: "paintpalette.fill") { colour }
                box("Glass & text", symbol: "rectangle.on.rectangle") { glass }
                if current.usesPicture {
                    box("Picture", symbol: "photo") { picture }
                }
                box("Heroes", symbol: "star.circle.fill") { avengers }
                box("Holidays", symbol: "party.popper.fill") { holidays }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 18)
        }
    }

    // MARK: Boxes

    @ViewBuilder
    private var colour: some View {
        row("swatchpalette.fill", [TisaPalette.violet, TisaPalette.rose]) {
            toggle("Use the theme's colors",
                   "Buttons, bars and highlights take the theme's color. Off keeps the accent from Appearance.",
                   isOn: Binding(get: { setsAccent }, set: { on in
                       setsAccent = on
                       NotificationCenter.default.post(name: NSNotification.Name("AccentColorChanged"), object: nil)
                   }))
        }
        if current.usesPicture || current.effectiveGlass != nil {
            divider
            row("paintbrush.fill", [TisaPalette.coral, TisaPalette.rose]) {
                toggle("Colour icons",
                       "The play button, music buttons, tab icons and the buttons at the top right in color, so they show over a bright picture.",
                       isOn: $colorIcons)
            }
        }
    }

    @ViewBuilder
    private var glass: some View {
        if current != .classic {
            row("cube.transparent.fill", SettingsTint.sky) {
                VStack(alignment: .leading, spacing: 8) {
                    picker("Card glass", $glassChoice, CardGlassChoice.allCases, label: \.title, width: 380)
                    note(glassChoice.detail)
                }
            }
            divider
        }
        // Only see-through cards need it: with Dark glow or Classic they're already dark.
        if TextOnGlass.applies(glassIsSeeThrough: current.effectiveGlass != nil) {
            row("textformat", SettingsTint.teal) {
                VStack(alignment: .leading, spacing: 8) {
                    picker("Text on glass", $textOnGlass, TextOnGlass.allCases, label: \.title, width: 380)
                    note(textOnGlass.detail)
                }
            }
            divider
        }
        row("sparkles", SettingsTint.gold) {
            toggle("Glowing tiles",
                   "Home's tiles get glossy tops and edges that glow in the theme's color, and the music controls get a glass bar.",
                   isOn: $glowTiles)
        }
    }

    @ViewBuilder
    private var picture: some View {
        let darken = Binding(get: { ThemePicture.dim(for: current) }, set: { ThemePicture.setDim($0, for: current) })
        let down = Binding(get: { ThemePicture.offset(for: current) }, set: { ThemePicture.setOffset($0, for: current) })
        let _ = (pictureFile, pictures, pictureDims, pictureOffsets, pictureMotions, dim)
        row("photo.fill", SettingsTint.green) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(current.title) picture")
                    note(pictureDetail)
                }
                Spacer()
                if importer.busyTheme == current {
                    ProgressView().controlSize(.small)
                    Text("Preparing…")
                        .foregroundStyle(TisaPalette.secondary)
                } else {
                    PhotosPicker(selection: $photosItem, matching: .any(of: [.images, .livePhotos, .videos]), photoLibrary: .shared()) {
                        Text("From Photos…")
                    }
                    Button("From Files…") { ThemePicture.choose(for: current) }
                }
            }
            .disabled(importer.busyTheme != nil && importer.busyTheme != current)
            .onChange(of: photosItem) { _, item in
                guard let item else { return }
                // Cleared so the same item can be picked again later.
                photosItem = nil
                if let identifier = item.itemIdentifier {
                    importer.importFromPhotos(identifier: identifier, for: current)
                }
            }
        }
        divider
        subRow("sun.min.fill") {
            slider("Darken", value: darken, range: 0...0.8, text: "\(Int(darken.wrappedValue * 100))%")
        }
        divider
        subRow("arrow.down.to.line") {
            slider("Move down", value: down, range: 0...60, text: down.wrappedValue < 0.5 ? "Off" : "\(Int(down.wrappedValue))")
        }
        if current == .myPicture {
            divider
            subRow("drop.fill") {
                slider("Blur", value: $blur, range: 0...30, text: blur < 0.5 ? "Off" : "\(Int(blur))")
            }
        }
    }

    @ViewBuilder
    private var avengers: some View {
        row(icon: { SeasonLogo(season: .avengers) }) {
            toggle("Avengers decorations", "Over any theme. Turning this on pauses holiday decorations.",
                   isOn: Binding(get: { seasonModes.avengers == .on },
                                 set: { seasonModes.setting(.avengers, to: $0 ? .on : .off).store() }))
        }
        if seasonModes.avengers == .on {
            divider
            subRow("person.3.fill") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Pixel heroes")
                    note("Choose portraits to show beside the camera in place of the tab name. They blink, glow and use their powers on their own. Deselect all to restore the name.")
                    AvengersHeroPicker()
                }
            }
            divider
            subRow("bolt.fill") {
                VStack(alignment: .leading, spacing: 8) {
                    picker("Effects", $avengersLevel, AvengersLevel.allCases, label: \.title)
                    note(avengersLevel.note)
                }
            }
            divider
            subRow("lightbulb.fill") {
                picker("Light colours", $avengersColors, AvengersColors.allCases, label: \.title)
            }
        }
    }

    @ViewBuilder
    private var holidays: some View {
        christmas
        divider
        halloween
        divider
        khmerNewYear
    }

    /// A season's Automatic / On / Off picker; On for one sets the others' On back to Automatic.
    private func modeBinding(_ season: Season) -> Binding<DecorationMode> {
        Binding(get: { seasonModes[season] }, set: { seasonModes.setting(season, to: $0).store() })
    }

    /// "Hidden while Halloween is On. " when another season's On keeps `season` from showing.
    private func hiddenNote(_ season: Season) -> String? {
        seasonModes.hider(of: season).map { "Hidden while \($0.title) is On. " }
    }

    /// A season's row: its pixel-art logo, its Automatic / On / Off picker and `note`.
    private func seasonRow(_ season: Season, note text: String) -> some View {
        row(icon: { SeasonLogo(season: season) }) {
            VStack(alignment: .leading, spacing: 8) {
                picker("\(season.title) decorations", modeBinding(season), DecorationMode.allCases, label: \.title)
                note(text)
            }
        }
    }

    /// Lights, snow and Santa over any theme.
    @ViewBuilder
    private var christmas: some View {
        seasonRow(.christmas, note: (hiddenNote(.christmas) ?? (seasonModes.christmas == .automatic ? "Over any theme, from 1 December to 6 January. " : "Over any theme. "))
                  + "They only move while the notch is open, apart from Santa's goodbye wave on Full as it closes, and stay still with Reduce Motion or Low Power Mode.")
        if seasonModes.christmas != .off {
            divider
            subRow("wand.and.stars") {
                VStack(alignment: .leading, spacing: 8) {
                    picker("How festive", $christmasLevel, ChristmasLevel.allCases, label: \.title)
                    note(christmasLevel.note)
                }
            }
            divider
            subRow("lightbulb.fill") {
                picker("Light colours", $christmasColors, ChristmasLightColors.allCases, label: \.title)
            }
        }
    }

    /// Pumpkin lights, cobwebs and a friendly ghost over any theme.
    @ViewBuilder
    private var halloween: some View {
        seasonRow(.halloween, note: (hiddenNote(.halloween) ?? (seasonModes.halloween == .automatic ? "Over any theme, from 24 October to 1 November. " : "Over any theme. "))
                  + "They only move while the notch is open, apart from the spider on Full as it closes, and stay still with Reduce Motion or Low Power Mode. Only one season shows at a time.")
        if seasonModes.halloween != .off {
            divider
            subRow("wand.and.stars") {
                VStack(alignment: .leading, spacing: 8) {
                    picker("How spooky", $halloweenLevel, HalloweenLevel.allCases, label: \.title)
                    note(halloweenLevel.note)
                }
            }
            divider
            subRow("lightbulb.fill") {
                picker("Light colours", $halloweenColors, HalloweenLightColors.allCases, label: \.title)
            }
        }
    }

    /// Festival lights, flags and children playing Chol Chhoung over any theme.
    @ViewBuilder
    private var khmerNewYear: some View {
        seasonRow(.khmerNewYear, note: (hiddenNote(.khmerNewYear) ?? (seasonModes.khmerNewYear == .automatic ? "Over any theme, from 12 to 17 April. " : "Over any theme. "))
                  + "They only move while the notch is open, apart from the goodbye on Full as it closes, and stay still with Reduce Motion or Low Power Mode. Only one season shows at a time.")
        if seasonModes.khmerNewYear != .off {
            divider
            subRow("wand.and.stars") {
                VStack(alignment: .leading, spacing: 8) {
                    picker("How festive", $khmerNewYearLevel, KhmerNewYearLevel.allCases, label: \.title)
                    note(khmerNewYearLevel.note)
                }
            }
            divider
            subRow("lightbulb.fill") {
                picker("Light colours", $khmerNewYearColors, KhmerNewYearLightColors.allCases, label: \.title)
            }
        }
    }

    private var pictureDetail: String {
        guard ThemePicture.file(for: current) != nil else { return "None chosen yet: a picture, a Live Photo or a video" }
        guard let motion = ThemePicture.motion(for: current) else {
            return "A copy is kept in Application Support › Super Notch › Themes"
        }
        let what = motion.loops
            ? "Video: loops silently while the notch is open"
            : "Live Photo: plays once each time the notch opens"
        return reduceMotion ? "\(what). Reduce Motion is on, so it stays still." : what
    }

    // MARK: Building blocks

    /// A small heading over a row of themes or a box, as on every settings page.
    private func heading(_ title: String, symbol: String) -> some View {
        SettingsHeading(title, symbol)
            .padding(.leading, 2)
    }

    /// A heading and a rounded box holding `content`'s rows.
    private func box<Content: View>(_ title: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(title, symbol: symbol)
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(TisaPalette.card))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(TisaPalette.cardBorder))
        }
    }

    /// An option: its icon, level with the first line of text, then the option itself.
    private func row<Icon: View, Content: View>(@ViewBuilder icon: () -> Icon, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: iconColumn - 24) {
            icon()
                // The icon's middle sits at the middle of the capital letters beside it.
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4.5 }
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
    }

    private func row<Content: View>(_ symbol: String, _ colors: [Color], @ViewBuilder content: () -> Content) -> some View {
        row(icon: { SettingsIcon(symbol: symbol, colors: colors, size: 24) }, content: content)
    }

    /// An option that belongs to the row above: indented to that row's text, with a grey symbol.
    private func subRow<Content: View>(_ symbol: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(TisaPalette.secondary)
                .frame(width: 16)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4.5 }
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, iconColumn)
        .padding(14)
    }

    /// A line between rows, starting where the text does.
    private var divider: some View {
        Divider()
            .overlay(TisaPalette.cardBorder)
            .padding(.leading, 14 + iconColumn)
    }

    /// A title and its note, with the switch flush at the right like the pickers.
    private func toggle(_ title: String, _ detail: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                note(detail)
            }
            Spacer(minLength: 0)
            Toggle(title, isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }

    /// A title with a segmented picker at the right, flush with the pickers above and below.
    private func picker<Choice: Hashable>(_ title: String, _ selection: Binding<Choice>, _ choices: [Choice],
                                          label: @escaping (Choice) -> String, width: CGFloat = 260) -> some View {
        HStack {
            Text(title)
            Spacer()
            Picker(title, selection: selection) {
                ForEach(choices, id: \.self) { choice in
                    Text(label(choice)).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: width, alignment: .trailing)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(TisaPalette.secondary)
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, text: String) -> some View {
        HStack(spacing: 12) {
            Text(title).frame(width: 74, alignment: .leading)
            Slider(value: value, in: range)
            Text(text)
                .monospacedDigit()
                .foregroundStyle(TisaPalette.secondary)
                .frame(width: 40, alignment: .trailing)
        }
    }
}

/// A season's logo: a piece of its own pixel art on a dark square in the season's colours.
struct SeasonLogo: View {
    let season: Season
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let art = self.art
        let p = PixelArt.snapped(art.pixel, displayScale: displayScale)
        Canvas { context, _ in
            context.draw(art.sprite, at: .zero, pixel: art.pixel, displayScale: displayScale,
                         palette: art.palette, colors: art.colors)
        }
        .frame(width: CGFloat(art.sprite.width) * p, height: CGFloat(art.sprite.height) * p)
        .settingsTile(art.tile, size: 24)
        .accessibilityHidden(true)
    }

    /// Pixel sizes snap to whole device pixels: 1 pt stays 1 pt, and 1.25 pt is 1.5 pt on a
    /// Retina screen and 1 pt on another, so every logo fits the 24 pt square.
    private var art: (sprite: PixelSprite, palette: [Character: Color], colors: [Character: Color], pixel: CGFloat, tile: [Color]) {
        switch season {
        case .avengers:
            return (AvengersArt.badge, AvengersArt.palette(.arc), [:], 1,
                    [PixelArt.rgb(0x21579A), PixelArt.rgb(0x090D25)])
        case .christmas:
            // The baubles twinkle in the decorations; here they are red.
            return (ChristmasSprites.tree, ChristmasSprites.palette, ["O": PixelArt.rgb(0xE23A44)], 1,
                    [PixelArt.rgb(0x9E2B3A), PixelArt.rgb(0x5A1424)])
        case .halloween:
            return (HalloweenSprites.pumpkin, HalloweenSprites.palette, [:], 1.25,
                    [PixelArt.rgb(0x4E2A78), PixelArt.rgb(0x241238)])
        case .khmerNewYear:
            return (KhmerNewYearSprites.kite, KhmerNewYearSprites.palette, [:], 1,
                    [PixelArt.rgb(0x3A7BD5), PixelArt.rgb(0x1F4C96)])
        }
    }
}

/// A little open notch dressed in the theme, with pretend tabs and tiles.
struct ThemeCard: View {
    let theme: NotchTheme
    let selected: Bool
    let choose: () -> Void
    @State private var hovering = false
    @Default(.themePictureMotions) private var pictureMotions

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            preview
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(theme.title)
                        .font(.system(size: 12.5, weight: .semibold, design: theme.fontDesign))
                    Text(theme.subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(TisaPalette.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(theme.accent ?? Color.effectiveAccent)
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(hovering ? Color.white.opacity(0.08) : TisaPalette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(selected ? (theme.accent ?? Color.effectiveAccent) : TisaPalette.cardBorder, lineWidth: selected ? 2 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture(perform: choose)
        .onHover { inside in withAnimation(.smooth(duration: 0.15)) { hovering = inside } }
        .help(ProAccess.shared.isPro ? "Use \(theme.title)" : "Unlock \(theme.title) with Pro")
    }

    private var preview: some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 16, bottomTrailingRadius: 16, style: .continuous)
        let accent = theme.accent ?? Color.effectiveAccent
        return ZStack(alignment: .top) {
            Color.black
            ThemeBackdrop(theme: theme)
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    Capsule().fill(accent).frame(width: 16, height: 8)
                    ForEach(0..<4) { _ in Circle().fill(.white.opacity(0.5)).frame(width: 5, height: 5) }
                    Spacer()
                    Circle().fill(.white.opacity(0.35)).frame(width: 7, height: 7)
                }
                HStack(spacing: 5) {
                    tile.frame(width: 50)
                        .overlay(Capsule().fill(accent).frame(width: 26, height: 4).padding(.bottom, 8), alignment: .bottom)
                    VStack(spacing: 5) { tile; tile }
                    tile
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 6)
            .padding(.bottom, 9)
            // The camera in the middle of the top edge.
            Capsule().fill(.black).frame(width: 46, height: 10).padding(.top, 2)
        }
        .overlay(alignment: .bottomTrailing) {
            if let motion = pictureMotions[theme.rawValue] {
                Image(systemName: motion.loops ? "video.fill" : "livephoto")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(5)
                    .background(Circle().fill(.black.opacity(0.55)))
                    .padding(6)
                    .help(motion.loops ? "Video" : "Live Photo")
            }
        }
        .frame(height: 92)
        .clipShape(shape)
    }

    private var tile: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color.black.opacity(max(theme.cardShade, 0.0)))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Color.white.opacity(0.12)))
    }
}
