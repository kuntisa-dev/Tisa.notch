//
//  Readability.swift
//  TisaDynamicIsland
//
//  The maths behind "easy to read" on the notch's glass: WCAG luminance and contrast, lifting a
//  theme colour toward white until it reads on a surface, and blending a tint over a colour.
//  Also the Text on glass choice and the glass numbers it uses. Plain Swift with no SwiftUI, so
//  Scripts/test-readability.sh and Scripts/check-readability.sh can build it on their own.
//

import Foundation

/// A colour as sRGB components from 0 to 1.
struct RGB: Equatable, CustomStringConvertible {
    var r: Double
    var g: Double
    var b: Double

    init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    var description: String { String(format: "RGB(%.2f, %.2f, %.2f)", r, g, b) }
}

enum Readability {
    /// WCAG 2 contrast for text under 18 pt (or under 14 pt bold).
    static let normalText = 4.5
    /// WCAG 2 contrast for text from 18 pt (or from 14 pt bold).
    static let largeText = 3.0

    /// WCAG relative luminance, 0 for black to 1 for white.
    static func luminance(_ c: RGB) -> Double {
        func linear(_ v: Double) -> Double {
            v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    /// WCAG contrast ratio, from 1 (none) to 21 (white on black), in either order.
    static func contrast(_ a: RGB, _ b: RGB) -> Double {
        let la = luminance(a)
        let lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// `c` mixed toward white in 1 % steps until it reaches `target` contrast on `surface`.
    /// A colour that already passes is returned as it is; one that never passes ends at white.
    static func lifted(_ c: RGB, over surface: RGB, target: Double) -> RGB {
        if contrast(c, surface) >= target { return c }
        for step in 1...100 {
            let t = Double(step) / 100
            let mixed = RGB(c.r + (1 - c.r) * t, c.g + (1 - c.g) * t, c.b + (1 - c.b) * t)
            if contrast(mixed, surface) >= target { return mixed }
        }
        return RGB(1, 1, 1)
    }

    /// `top` at `alpha` laid over `below`.
    static func composite(_ top: RGB, alpha: Double, over below: RGB) -> RGB {
        RGB(below.r + (top.r - below.r) * alpha,
            below.g + (top.g - below.g) * alpha,
            below.b + (top.b - below.b) * alpha)
    }
}

/// The numbers behind the notch's glass and text greys, shared by the app and the readability
/// check so both judge the same thing.
enum GlassSpec {
    /// Text greys: main, secondary and faint. Opaque, so a bright picture can't wash them out.
    static let primary = RGB(1, 1, 1)
    static let secondary = RGB(0.85, 0.85, 0.85)
    static let tertiary = RGB(0.75, 0.75, 0.75)

    /// The brightest a picture gets behind a card: pure white (a sky, a white shirt).
    static let worstBackdrop = RGB(1, 1, 1)

    /// How much macOS's HUD blur darkens what's behind it on its own: white comes out at 72 %
    /// (measured from an NSVisualEffectView snapshot, 2026-12-09).
    static let hudDarkening = 0.28
    /// Black over the HUD blur behind Frosted cards, the tab bar and the round buttons, and the
    /// white sheen across their top.
    static let frostedTint = 0.7
    static let frostedShine = 0.1
    /// Black behind each pill and list row with Dark pills, and the room around the letters.
    static let pillTint = 0.7
    static let pillPadding = (horizontal: 5.0, vertical: 2.5)
    /// The least black behind a Dark glow card, whatever the theme asks for, and its glossy top.
    static let darkGlowTint = 0.77
    static let glowSheen = 0.08
    /// The clear glass under Dark pills at its lightest: Crystal's light tint and Liquid's shine.
    static let clearTint = 0.1
    static let clearShine = 0.24
    /// Strong letters: black over the clear picture behind cards and the header, and the soft
    /// dark glow drawn around each letter: a close shadow, then two wider ones.
    static let strongTint = 0.55
    static let strongShadow = 0.95
    static let strongHalo = 0.9
    static let strongGlow = 0.8
    /// The brightest the glass stays right around a letter under that glow, as measured by
    /// Scripts/check-readability.sh over a white sky.
    static let strongUnderGlow = RGB(0.36, 0.36, 0.36)

    /// The black behind a card that isn't see-through glass. Over a theme's art or a picture it
    /// is never lighter than Dark glow, even when the theme's own shade is 0; Classic's black
    /// backdrop needs none.
    static func darkCardTint(themeShade: Double, overArt: Bool) -> Double {
        overArt ? max(themeShade, darkGlowTint) : themeShade
    }

    /// What text sits on at worst with each choice; nil is a card that isn't see-through.
    static func worstSurface(_ mode: TextOnGlass?) -> RGB {
        let black = RGB(0, 0, 0)
        let white = RGB(1, 1, 1)
        switch mode {
        case .frosted:
            let blurred = Readability.composite(black, alpha: hudDarkening, over: worstBackdrop)
            let tinted = Readability.composite(black, alpha: frostedTint, over: blurred)
            return Readability.composite(white, alpha: frostedShine, over: tinted)
        case .strongLetters:
            return strongUnderGlow
        case .darkPills:
            // A pill over the brightest the clear glass gets: white.
            return Readability.composite(black, alpha: pillTint, over: white)
        case nil:
            let tinted = Readability.composite(black, alpha: darkGlowTint, over: worstBackdrop)
            return Readability.composite(white, alpha: glowSheen, over: tinted)
        }
    }
}

/// How letters stay readable on see-through glass (Settings › Themes › Text on glass).
enum TextOnGlass: String, CaseIterable, Identifiable, Codable {
    /// The picture is blurred and darkened behind cards, the tab bar and the round buttons.
    case frosted
    /// Clear glass with a darker tint, brighter letters and a stronger shadow under them.
    case strongLetters
    /// Clear glass with a small dark pill behind labels and grey lines.
    case darkPills

    var id: String { rawValue }

    /// Only see-through cards need it; Dark glow and Classic cards are already dark.
    static func applies(glassIsSeeThrough: Bool) -> Bool {
        glassIsSeeThrough
    }
}
