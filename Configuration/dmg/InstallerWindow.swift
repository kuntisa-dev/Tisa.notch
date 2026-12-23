// Regenerate from Configuration/dmg with
//   xcrun swift -swift-version 6 InstallerWindow.swift
// The fixed layer of the Finder window. Finder draws the two interactive icons
// and their localized labels above this. Coordinates match dmgbuild_settings.py.
import SwiftUI
import AppKit

private let plum = Color(red: 0.23, green: 0.09, blue: 0.23)
private let rose = Color(red: 0.85, green: 0.15, blue: 0.35)

private struct Notch: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addCurve(to: CGPoint(x: 19, y: 20),
                   control1: CGPoint(x: 11, y: 0), control2: CGPoint(x: 4, y: 20))
        p.addLine(to: CGPoint(x: rect.width - 19, y: 20))
        p.addCurve(to: CGPoint(x: rect.width, y: 0),
                   control1: CGPoint(x: rect.width - 4, y: 20),
                   control2: CGPoint(x: rect.width - 11, y: 0))
        p.closeSubpath()
        return p
    }
}

private struct Sunset: View {
    var body: some View {
        Canvas { context, size in
            let sun = CGPoint(x: size.width / 2, y: 61)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                Gradient(colors: [Color.orange.opacity(0.55), .clear]),
                center: sun, startRadius: 18, endRadius: 60))
            context.fill(Path(ellipseIn: CGRect(x: sun.x - 34, y: sun.y - 34, width: 68, height: 68)),
                         with: .color(Color(red: 1, green: 0.96, blue: 0.80)))

            func ridge(_ points: [CGPoint], _ color: Color) {
                var p = Path()
                p.move(to: points[0])
                for i in stride(from: 1, to: points.count, by: 3) {
                    p.addCurve(to: points[i + 2], control1: points[i], control2: points[i + 1])
                }
                p.addLine(to: CGPoint(x: size.width, y: size.height))
                p.addLine(to: CGPoint(x: 0, y: size.height))
                p.closeSubpath()
                context.fill(p, with: .color(color))
            }
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            ridge([pt(0, 24), pt(90, 6), pt(148, 76), pt(230, 57),
                   pt(320, 36), pt(336, 92), pt(469, 48),
                   pt(550, 20), pt(596, 52), pt(680, 12)], rose.opacity(0.18))
            ridge([pt(0, 37), pt(84, 76), pt(123, 22), pt(218, 65),
                   pt(273, 91), pt(437, 78), pt(539, 52),
                   pt(587, 40), pt(621, 70), pt(680, 35)], rose.opacity(0.33))
            ridge([pt(0, 65), pt(134, 29), pt(194, 85), pt(335, 80),
                   pt(467, 80), pt(548, 21), pt(680, 67)], plum.opacity(0.34))
            ridge([pt(0, 48), pt(94, 59), pt(151, 98), pt(341, 86),
                   pt(505, 82), pt(552, 79), pt(680, 46)], plum.opacity(0.67))

            func tower(_ x: CGFloat, _ width: CGFloat, _ tiers: Int) {
                let base: CGFloat = 84
                var p = Path()
                p.addRect(CGRect(x: x - width/2, y: base - width*0.44, width: width, height: width*0.44))
                for i in 0..<tiers {
                    let w = width * (1 - 0.72 * CGFloat(i) / CGFloat(tiers-1))
                    p.addRoundedRect(in: CGRect(x: x - w/2, y: base - width*(0.58 + 0.16*CGFloat(i)),
                                                width: w, height: width*0.23),
                                     cornerSize: CGSize(width: 3, height: 3))
                }
                p.addRoundedRect(in: CGRect(x: x - width*0.055, y: base - width*(0.68 + 0.16*CGFloat(tiers)),
                                             width: width*0.11, height: width*0.35),
                                 cornerSize: CGSize(width: 2, height: 2))
                context.fill(p, with: .color(plum))
            }
            tower(308, 21, 5)
            tower(340, 29, 6)
            tower(372, 21, 5)
            ridge([pt(0, 77), pt(120, 80), pt(135, 110), pt(289, 83),
                   pt(310, 80), pt(370, 80), pt(391, 83),
                   pt(553, 107), pt(589, 76), pt(680, 72)], plum)
            for (x, y, w) in [(247.0, 39.0, 6.0), (264, 31, 4), (443, 28, 5)] {
                var bird = Path()
                bird.move(to: pt(x-w, y))
                bird.addQuadCurve(to: pt(x, y+3), control: pt(x-2, y))
                bird.addQuadCurve(to: pt(x+w, y-2), control: pt(x+1, y-1))
                context.stroke(bird, with: .color(plum.opacity(0.55)), lineWidth: 1.25)
            }
        }
    }
}

private struct InstallerWindow: View {
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(stops: [
                .init(color: Color(red: 0.98, green: 0.92, blue: 0.96), location: 0),
                .init(color: Color(red: 1, green: 0.99, blue: 0.98), location: 0.37),
                .init(color: Color(red: 1, green: 0.96, blue: 0.93), location: 0.69),
                .init(color: Color(red: 1, green: 0.76, blue: 0.56), location: 1)
            ], startPoint: .top, endPoint: .bottom)

            Notch().fill(Color(white: 0.065))
                .frame(width: 120, height: 20)
                .overlay(Circle().fill(Color(white: 0.17)).frame(width: 6, height: 6))
                .shadow(color: rose.opacity(0.24), radius: 10, y: 4)

            VStack(spacing: 9) {
                Text("Install Super Notch")
                    .font(.system(size: 33, weight: .bold, design: .rounded))
                    .tracking(-0.65)
                Text("Drag Super Notch into the Applications folder.")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(plum.opacity(0.86))
            }.padding(.top, 43)

            Image(systemName: "arrow.right")
                .resizable().scaledToFit()
                .symbolRenderingMode(.monochrome)
                .fontWeight(.bold)
                .foregroundStyle(LinearGradient(colors: [Color(red: 1, green: 0.50, blue: 0.35), rose],
                                                startPoint: .leading, endPoint: .trailing))
                .frame(width: 62, height: 50)
                .position(x: 340, y: 199)

            Text("Then open Super Notch from Applications.")
                .font(.system(size: 15, weight: .medium))
                .position(x: 340, y: 326)
            Sunset().frame(height: 100).padding(.top, 348)
        }
        .foregroundStyle(plum)
        .environment(\.colorScheme, .light)
        .frame(width: 680, height: 448)
    }
}

@MainActor
private func render() throws {
    let background = NSImage(size: NSSize(width: 680, height: 448))
    for scale in [2, 1] {
        let renderer = ImageRenderer(content: InstallerWindow())
        renderer.scale = CGFloat(scale)
        guard let image = renderer.cgImage else { throw CocoaError(.fileWriteUnknown) }
        let rep = NSBitmapImageRep(cgImage: image)
        rep.size = background.size
        background.addRepresentation(rep)
    }
    guard let data = background.tiffRepresentation(using: .lzw, factor: 1)
    else { throw CocoaError(.fileWriteUnknown) }
    let destination = URL(fileURLWithPath: ".background/background.tiff")
    try data.write(to: destination, options: .atomic)
}
try render()
