//
//  ReadabilityTests.swift
//  Tisa Dynamic Island
//
//  The contrast maths behind "easy to read": WCAG luminance and contrast, lifting a theme
//  colour until it reads on a surface, and blending a tint over a colour. Run with
//  Scripts/test-readability.sh.
//

import Foundation

nonisolated(unsafe) var failures = 0

func check(_ condition: Bool, _ name: String) {
    if !condition {
        failures += 1
        print("FAIL: \(name)")
    }
}

func near(_ a: Double, _ b: Double, _ tolerance: Double = 0.01) -> Bool {
    abs(a - b) <= tolerance
}

let white = RGB(1, 1, 1)
let black = RGB(0, 0, 0)
let darkGlass = RGB(0.12, 0.12, 0.12)
let galaxy = RGB(0.56, 0.44, 1.0)

@main
struct ReadabilityTests {
    static func main() {
        contrastEnds()
        liftsDarkAccent()
        keepsWhiteAccent()
        liftNeverDarkens()
        liftGivesUpAtWhite()
        compositeBlends()
        seeThroughOnlyWithGlass()
        greysReadOnWorstGlass()
        labelsReadOnWorstGlass()
        darkCardsNeverClearOverArt()

        if failures == 0 {
            print("All readability tests passed")
        } else {
            print("\(failures) readability test(s) failed")
            exit(1)
        }
    }

    static func contrastEnds() {
        check(near(Readability.contrast(white, black), 21), "white on black is 21:1")
        check(near(Readability.contrast(black, white), 21), "contrast is symmetric")
        check(near(Readability.contrast(galaxy, galaxy), 1), "a colour on itself is 1:1")
        check(near(Readability.luminance(RGB(0.5, 0.5, 0.5)), 0.214, 0.002), "mid grey luminance follows the sRGB curve")
    }

    static func liftsDarkAccent() {
        // Frosted glass over a bright picture is a mid grey; Galaxy violet only reaches ~2.4:1 there.
        let frostedOverBright = RGB(0.3, 0.3, 0.3)
        let lifted = Readability.lifted(galaxy, over: frostedOverBright, target: 4.5)
        check(Readability.contrast(lifted, frostedOverBright) >= 4.5, "Galaxy violet is lifted until it reads on frosted glass")
        check(lifted != galaxy, "a colour that fails is changed")
    }

    static func keepsWhiteAccent() {
        check(Readability.lifted(white, over: darkGlass, target: 4.5) == white, "white (Bianconeri) already reads and stays white")
        let gold = RGB(0.98, 0.78, 0.24)
        check(Readability.lifted(gold, over: darkGlass, target: 4.5) == gold, "a bright accent that passes is left alone")
    }

    static func liftNeverDarkens() {
        for color in [galaxy, RGB(0.93, 0.18, 0.22), RGB(0.23, 0.61, 1.0), RGB(0.2, 0.2, 0.2)] {
            let lifted = Readability.lifted(color, over: darkGlass, target: 4.5)
            check(Readability.luminance(lifted) >= Readability.luminance(color), "lifting never darkens \(color)")
        }
    }

    static func liftGivesUpAtWhite() {
        // Nothing reads at 4.5:1 on a light grey surface; the best it can do is white.
        check(Readability.lifted(galaxy, over: RGB(0.8, 0.8, 0.8), target: 4.5) == white, "an impossible target ends at white")
    }

    static func compositeBlends() {
        let half = Readability.composite(white, alpha: 0.5, over: black)
        check(near(half.r, 0.5) && near(half.g, 0.5) && near(half.b, 0.5), "half white over black is mid grey")
        check(Readability.composite(black, alpha: 0, over: galaxy) == galaxy, "a clear tint changes nothing")
        check(Readability.composite(black, alpha: 1, over: galaxy) == black, "a solid tint covers")
    }

    /// The three text greys pass 4.5:1 on the darkest-it-gets-light surface of Frosted and Dark
    /// pills: the glass tint over the brightest a blurred picture gets.
    static func greysReadOnWorstGlass() {
        for mode in [TextOnGlass.frosted, .darkPills] {
            let surface = GlassSpec.worstSurface(mode)
            for (name, grey) in [("primary", GlassSpec.primary), ("secondary", GlassSpec.secondary), ("tertiary", GlassSpec.tertiary)] {
                let ratio = Readability.contrast(grey, surface)
                check(ratio >= Readability.normalText, "\(name) text reads on \(mode) glass (\(String(format: "%.2f", ratio)):1)")
            }
        }
    }

    /// Every theme's colour, once lifted, reads as a label on every glass.
    static func labelsReadOnWorstGlass() {
        let accents = [RGB(0.93, 0.18, 0.22), RGB(0.98, 0.78, 0.24), RGB(1.0, 0.55, 0.22), RGB(0.96, 0.36, 0.48),
                       RGB(1.0, 0.26, 0.80), RGB(1.0, 0.40, 0.66), galaxy, RGB(0.96, 0.96, 0.96),
                       RGB(0.23, 0.61, 1.0), RGB(1.0, 0.18, 0.24), RGB(0.0, 0.48, 1.0)]
        for mode in [TextOnGlass.frosted, .darkPills, nil] {
            let surface = GlassSpec.worstSurface(mode)
            for accent in accents {
                let label = Readability.lifted(accent, over: surface, target: Readability.normalText)
                check(Readability.contrast(label, surface) >= Readability.normalText, "\(accent) label reads on \(String(describing: mode))")
            }
        }
    }

    /// A card that isn't see-through glass still sits on the theme's art or picture: it is never
    /// lighter than Dark glow, even for a picture theme whose own shade is 0. Classic's backdrop
    /// is black and needs none.
    static func darkCardsNeverClearOverArt() {
        check(GlassSpec.darkCardTint(themeShade: 0, overArt: true) >= GlassSpec.darkGlowTint, "a picture theme with Dark glow gets the dark tint")
        check(GlassSpec.darkCardTint(themeShade: 0.9, overArt: true) == 0.9, "a theme that asks for darker keeps it")
        check(GlassSpec.darkCardTint(themeShade: 0, overArt: false) == 0, "Classic's black backdrop needs no tint")
    }

    static func seeThroughOnlyWithGlass() {
        check(TextOnGlass.applies(glassIsSeeThrough: true), "the Text on glass choice applies to see-through cards")
        check(!TextOnGlass.applies(glassIsSeeThrough: false), "Dark glow and Classic cards ignore it")
    }
}
