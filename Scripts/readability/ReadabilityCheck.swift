//
//  ReadabilityCheck.swift
//  Tisa Dynamic Island
//
//  Checks that the notch's letters are easy to read on its glass: for each Text on glass choice
//  (and Dark glow cards), every text style and every theme's label colour is drawn over bright
//  pictures the way the notch draws its glass, then the contrast between each piece of text and
//  the pixels right around it (shadows and pills included) is measured against WCAG AA:
//  4.5:1, or 3:1 for large text. Uses the same numbers as the app (GlassSpec in
//  Readability.swift). Run with Scripts/check-readability.sh.
//

import AppKit
import SwiftUI

// MARK: - What is checked

enum Surface: CaseIterable {
    case frosted, strongLetters, darkPills, darkGlow

    var mode: TextOnGlass? {
        switch self {
        case .frosted: return .frosted
        case .strongLetters: return .strongLetters
        case .darkPills: return .darkPills
        case .darkGlow: return nil
        }
    }

    var name: String {
        switch self {
        case .frosted: return "Frosted"
        case .strongLetters: return "Strong letters"
        case .darkPills: return "Dark pills"
        case .darkGlow: return "Dark glow"
        }
    }
}

enum Picture: CaseIterable {
    /// Bright blobs, white web strands, pure white patches.
    case busy
    /// A soft, nearly white sky: blurring doesn't help here.
    case sky

    var name: String { self == .busy ? "busy picture" : "bright sky" }
}

/// One thing to read: its words, size, weight and colour, and the contrast it needs.
struct Sample {
    let name: String
    let text: String
    let size: CGFloat
    let weight: Font.Weight
    let color: RGB
    var symbol = false

    /// WCAG large text: 18 pt and up, or 14 pt bold and up.
    var target: Double {
        size >= 18 || (size >= 14 && (weight == .bold || weight == .heavy || weight == .black))
            ? Readability.largeText : Readability.normalText
    }
}

let themeAccents: [(String, RGB)] = [
    ("Classic", RGB(0.0, 0.48, 1.0)), ("Web Hero", RGB(0.93, 0.18, 0.22)), ("Football Legend", RGB(0.98, 0.78, 0.24)),
    ("Animal City", RGB(1.0, 0.55, 0.22)), ("Khmer Dusk", RGB(0.96, 0.36, 0.48)), ("Neon Night", RGB(1.0, 0.26, 0.80)),
    ("Candy Pop", RGB(1.0, 0.40, 0.66)), ("Galaxy", RGB(0.56, 0.44, 1.0)), ("Bianconeri", RGB(0.96, 0.96, 0.96)),
    ("Blue Crystal", RGB(0.23, 0.61, 1.0)), ("Red Night", RGB(1.0, 0.18, 0.24)), ("My Picture", RGB(0.2, 0.75, 0.45)),
]

func samples(for surface: Surface) -> [Sample] {
    var list = [
        Sample(name: "title", text: "Wednesday 9 Dec", size: 15, weight: .bold, color: GlassSpec.primary),
        Sample(name: "headline", text: "Team meeting", size: 12.5, weight: .semibold, color: GlassSpec.primary),
        Sample(name: "body", text: "Dinner with family", size: 12.5, weight: .medium, color: GlassSpec.primary),
        Sample(name: "caption", text: "Resets in 2h 10m", size: 11, weight: .medium, color: GlassSpec.secondary),
        Sample(name: "faint caption", text: "15 រោច · Auto", size: 11, weight: .medium, color: GlassSpec.tertiary),
        Sample(name: "tab icon", text: "fan.fill", size: 13, weight: .semibold, color: GlassSpec.secondary, symbol: true),
    ]
    for (theme, accent) in themeAccents {
        let label = Readability.lifted(accent, over: GlassSpec.worstSurface(surface.mode), target: Readability.normalText)
        list.append(Sample(name: "\(theme) label", text: "Notes", size: 11, weight: .bold, color: label))
    }
    return list
}

// MARK: - Drawing

nonisolated(unsafe) var maskOnly = false

struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

struct PictureView: View {
    let picture: Picture

    var body: some View {
        switch picture {
        case .busy:
            ZStack {
                LinearGradient(colors: [Color(red: 1, green: 0.94, blue: 0.78), Color(red: 0.6, green: 0.82, blue: 1.0),
                                        Color(red: 0.96, green: 0.42, blue: 0.45), Color(red: 0.95, green: 0.95, blue: 0.95)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Canvas { context, size in
                    var rng = SplitMix(state: 7)
                    let colors: [Color] = [.white, .white, .white, Color(red: 1, green: 0.9, blue: 0.4),
                                           Color(red: 0.2, green: 0.35, blue: 0.95), Color(red: 0.92, green: 0.12, blue: 0.2)]
                    for _ in 0..<140 {
                        let r = Double.random(in: 6...42, using: &rng)
                        let x = Double.random(in: 0...size.width, using: &rng)
                        let y = Double.random(in: 0...size.height, using: &rng)
                        let color = colors[Int.random(in: 0..<colors.count, using: &rng)]
                        context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)),
                                     with: .color(color.opacity(Double.random(in: 0.5...0.95, using: &rng))))
                    }
                    for i in 0..<14 {
                        var path = Path()
                        path.move(to: CGPoint(x: Double(i) * 70 - 40, y: 0))
                        path.addLine(to: CGPoint(x: Double(i) * 55 + 60, y: size.height))
                        context.stroke(path, with: .color(.white), lineWidth: 1.5)
                    }
                }
            }
        case .sky:
            LinearGradient(colors: [Color(white: 0.98), Color(red: 0.85, green: 0.92, blue: 1.0), Color(white: 0.95)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

/// The glass under the text, drawn the way the notch draws it.
struct GlassView: View {
    let surface: Surface
    let picture: Picture

    var body: some View {
        let black = Color.black
        ZStack {
            switch surface {
            case .frosted:
                // The window blur, the HUD material's own darkening (measured), then the tint.
                PictureView(picture: picture).blur(radius: 20, opaque: true)
                black.opacity(GlassSpec.hudDarkening)
                black.opacity(GlassSpec.frostedTint)
                LinearGradient(colors: [Color.white.opacity(GlassSpec.frostedShine), .clear], startPoint: .top, endPoint: .center)
            case .strongLetters:
                PictureView(picture: picture)
                black.opacity(GlassSpec.strongTint)
                shine
            case .darkPills:
                // The clearest glass, Crystal.
                PictureView(picture: picture)
                black.opacity(GlassSpec.clearTint)
                shine
            case .darkGlow:
                PictureView(picture: picture)
                black.opacity(GlassSpec.darkGlowTint)
                LinearGradient(colors: [Color.white.opacity(GlassSpec.glowSheen), Color.white.opacity(0.02), .clear], startPoint: .top, endPoint: .center)
            }
        }
    }

    /// The light across see-through glass, as bright as Liquid's.
    private var shine: some View {
        LinearGradient(stops: [.init(color: .white.opacity(GlassSpec.clearShine), location: 0), .init(color: .white.opacity(0.03), location: 0.38),
                               .init(color: .clear, location: 0.6), .init(color: .white.opacity(0.1), location: 1)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct SampleView: View {
    let sample: Sample
    let surface: Surface

    var body: some View {
        let color = maskOnly ? Color.white : Color(.sRGB, red: sample.color.r, green: sample.color.g, blue: sample.color.b)
        Group {
            if sample.symbol {
                Image(systemName: sample.text).font(.system(size: sample.size, weight: sample.weight))
            } else {
                Text(sample.text).font(.system(size: sample.size, weight: sample.weight, design: .rounded))
            }
        }
        .foregroundStyle(color)
        .modifier(Shadows(surface: surface))
        .padding(.horizontal, surface == .darkPills ? GlassSpec.pillPadding.horizontal : 0)
        .padding(.vertical, surface == .darkPills ? GlassSpec.pillPadding.vertical : 0)
        .background {
            if surface == .darkPills && !maskOnly {
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color(red: 0.03, green: 0.04, blue: 0.06).opacity(GlassSpec.pillTint))
            }
        }
    }
}

struct Shadows: ViewModifier {
    let surface: Surface

    func body(content: Content) -> some View {
        if maskOnly {
            content
        } else {
            switch surface {
            case .strongLetters:
                content.shadow(color: .black.opacity(GlassSpec.strongShadow), radius: 1, y: 1)
                    .shadow(color: .black.opacity(GlassSpec.strongHalo), radius: 3)
                    .shadow(color: .black.opacity(GlassSpec.strongGlow), radius: 6)
            case .frosted, .darkPills:
                content.shadow(color: .black.opacity(0.6), radius: 1, y: 1)
            case .darkGlow:
                content
            }
        }
    }
}

let columns = 6
let cellSize = CGSize(width: 120, height: 26)

/// Every sample, repeated across the picture so each lands on bright and dark parts.
struct Scene: View {
    let surface: Surface
    let picture: Picture
    let list: [Sample]

    var body: some View {
        let rows = 3 * list.count / columns + 1
        ZStack(alignment: .topLeading) {
            if maskOnly {
                Color.black
            } else {
                GlassView(surface: surface, picture: picture)
            }
            ForEach(0..<(rows * columns), id: \.self) { index in
                SampleView(sample: list[index % list.count], surface: surface)
                    .frame(width: cellSize.width, height: cellSize.height, alignment: .center)
                    .offset(x: CGFloat(index % columns) * cellSize.width, y: CGFloat(index / columns) * cellSize.height)
            }
        }
        .frame(width: CGFloat(columns) * cellSize.width, height: CGFloat(rows) * cellSize.height, alignment: .topLeading)
        .clipped()
    }
}

// MARK: - Measuring

struct Pixels {
    let width: Int
    let height: Int
    let data: [UInt8]

    @MainActor init(_ view: some View) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let cg = renderer.cgImage!
        width = cg.width
        height = cg.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(data: &buffer, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        data = buffer
    }

    func rgb(_ x: Int, _ y: Int) -> RGB {
        let i = (y * width + x) * 4
        return RGB(Double(data[i]) / 255, Double(data[i + 1]) / 255, Double(data[i + 2]) / 255)
    }
}

/// Grows a set of pixels by `radius` (a square neighbourhood).
func dilate(_ mask: [Bool], width: Int, height: Int, radius: Int) -> [Bool] {
    var out = mask
    for y in 0..<height {
        for x in 0..<width where mask[y * width + x] {
            for dy in -radius...radius {
                for dx in -radius...radius {
                    let nx = x + dx, ny = y + dy
                    if nx >= 0, ny >= 0, nx < width, ny < height { out[ny * width + nx] = true }
                }
            }
        }
    }
    return out
}

struct Failure {
    let sample: String
    let ratio: Double
    let target: Double
}

/// For each cell: the letters' pixels from the mask render, a thin ring around them, and the
/// brightness of the full render in that ring (its 90th percentile, so a few stray pixels don't
/// decide it). Contrast is the text colour against that.
@MainActor func check(_ surface: Surface, _ picture: Picture) -> (checked: Int, failures: [Failure]) {
    let list = samples(for: surface)
    maskOnly = false
    let full = Pixels(Scene(surface: surface, picture: picture, list: list))
    maskOnly = true
    let mask = Pixels(Scene(surface: surface, picture: picture, list: list))
    maskOnly = false

    let cellW = Int(cellSize.width * 2), cellH = Int(cellSize.height * 2)
    var failures: [Failure] = []
    var checked = 0
    for row in 0..<(full.height / cellH) {
        for column in 0..<columns {
            let sample = list[(row * columns + column) % list.count]
            var glyph = [Bool](repeating: false, count: cellW * cellH)
            for y in 0..<cellH {
                for x in 0..<cellW {
                    glyph[y * cellW + x] = mask.rgb(column * cellW + x, row * cellH + y).r > 0.5
                }
            }
            guard glyph.contains(true) else { continue }
            let near = dilate(glyph, width: cellW, height: cellH, radius: 1)
            let around = dilate(glyph, width: cellW, height: cellH, radius: 4)
            var ring: [Double] = []
            for i in 0..<(cellW * cellH) where around[i] && !near[i] {
                ring.append(Readability.luminance(full.rgb(column * cellW + i % cellW, row * cellH + i / cellW)))
            }
            guard !ring.isEmpty else { continue }
            ring.sort()
            let background = ring[min(ring.count - 1, Int(Double(ring.count) * 0.9))]
            let ratio = (Readability.luminance(sample.color) + 0.05) / (background + 0.05)
            checked += 1
            if ratio < sample.target {
                failures.append(Failure(sample: sample.name, ratio: ratio, target: sample.target))
            }
        }
    }
    return (checked, failures)
}

@main
struct ReadabilityCheck {
    @MainActor static func main() {
        var failed = false
        for surface in Surface.allCases {
            for picture in Picture.allCases {
                let result = check(surface, picture)
                if result.failures.isEmpty {
                    print("pass  \(surface.name) on a \(picture.name): \(result.checked) pieces of text")
                } else {
                    failed = true
                    var worst: [String: Failure] = [:]
                    for failure in result.failures where failure.ratio < (worst[failure.sample]?.ratio ?? .infinity) {
                        worst[failure.sample] = failure
                    }
                    print("FAIL  \(surface.name) on a \(picture.name): \(result.failures.count) of \(result.checked) below target")
                    for failure in worst.values.sorted(by: { $0.ratio < $1.ratio }) {
                        print(String(format: "        %@: %.2f:1 (needs %.1f:1)", failure.sample, failure.ratio, failure.target))
                    }
                }
            }
        }
        if failed { exit(1) }
        print("All \(Surface.allCases.count) glass choices pass on \(Picture.allCases.count) bright pictures for every theme")
    }
}
