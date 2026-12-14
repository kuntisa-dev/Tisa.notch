//
//  NotchType.swift
//  TisaDynamicIsland
//
//  The notch's letters and icons: a few text styles in SF Pro Rounded, three text greys, the
//  theme's colour made readable, and icon sizes. Every screen in the notch uses these instead of
//  its own sizes and greys, so the whole notch reads the same and stays readable on the glass.
//  The numbers come from GlassSpec (Readability.swift), which the readability check also uses.
//

import AppKit
import Defaults
import SwiftUI

/// What a piece of text is, which decides its size and weight.
enum NotchTextRole {
    /// Hero numbers: a temperature, a big percentage, the clock.
    case display
    /// Card titles, the picked date, the feature name beside the camera.
    case title
    /// Names in rows: a note's title, an app, a provider.
    case headline
    /// Ordinary text in rows.
    case body
    /// Section labels ("Notes", "Fans"), in the theme's colour.
    case label
    /// Secondary lines, times, "Resets in…".
    case caption

    var size: CGFloat {
        switch self {
        case .display: return 30
        case .title: return 15
        case .headline, .body: return 12.5
        case .label, .caption: return 11
        }
    }

    var weight: Font.Weight {
        switch self {
        case .display, .title, .label: return .bold
        case .headline: return .semibold
        case .body, .caption: return .medium
        }
    }
}

extension Font {
    /// A notch text style. `size` moves it by a point or so where a screen needs it to fit;
    /// nothing to be read goes below 11 pt.
    static func notch(_ role: NotchTextRole, size: CGFloat? = nil) -> Font {
        .system(size: size ?? role.size, weight: role.weight, design: .rounded)
    }

    /// Numbers that change (times, counts, percentages, temperatures): rounded, with digits that
    /// keep their width so the text doesn't jiggle.
    static func notchNumber(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }
}

/// The notch's text colours.
enum NotchInk {
    static let primary = Color(GlassSpec.primary)
    static let secondary = Color(GlassSpec.secondary)
    static let tertiary = Color(GlassSpec.tertiary)

    /// The theme's colour, lightened just enough to read on the glass it sits on.
    static var label: Color { readable(Color.effectiveAccent) }

    /// `color` lightened toward white until it passes 4.5:1 on the worst surface of the glass in
    /// use. Bright colours pass as they are. Remembered per colour and glass, since labels ask on
    /// every redraw.
    static func readable(_ color: Color) -> Color {
        guard let rgb = RGB(color) else { return color }
        let mode = Ink.glassMode
        let key = "\(rgb)-\(mode?.rawValue ?? "dark")"
        if let known = readableCache[key] { return known }
        let lifted = Color(Readability.lifted(rgb, over: GlassSpec.worstSurface(mode), target: Readability.normalText))
        readableCache[key] = lifted
        return lifted
    }

    nonisolated(unsafe) private static var readableCache: [String: Color] = [:]
}

/// Icon sizes, matched to the text beside them. Icons are the solid (`.fill`) symbols.
enum NotchIcon {
    static let tab: CGFloat = 13
    static let header: CGFloat = 12
    static let row: CGFloat = 10.5
}

extension RGB {
    /// Nil for colours with no sRGB form (patterns, catalogue colours that don't resolve).
    init?(_ color: Color) {
        guard let srgb = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        self.init(Double(srgb.redComponent), Double(srgb.greenComponent), Double(srgb.blueComponent))
    }
}

extension Color {
    init(_ rgb: RGB) {
        self.init(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b)
    }
}

// MARK: - Text on glass setting

extension TextOnGlass: Defaults.Serializable {
    var title: String {
        switch self {
        case .frosted: return "Frosted"
        case .strongLetters: return "Strong letters"
        case .darkPills: return "Dark pills"
        }
    }

    var detail: String {
        switch self {
        case .frosted: return "The picture is softly blurred and darkened behind the cards, the tab bar and the buttons."
        case .strongLetters: return "Clear glass, with brighter letters and a stronger shadow under them."
        case .darkPills: return "Clear glass, with a small dark pill behind labels and grey lines."
        }
    }
}
