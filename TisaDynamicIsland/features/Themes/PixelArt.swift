//
//  PixelArt.swift
//  TisaDynamicIsland
//
//  Drawing that every season's decorations share: pixel sprites snapped to whole device
//  pixels, the little speech bubble, smooth curves, and the string of lights around the notch.
//

import SwiftUI

enum PixelArt {
    /// `pixel` rounded to whole device pixels (1.25 pt draws as 3 px on a 2× display).
    static func snapped(_ pixel: CGFloat, displayScale: CGFloat) -> CGFloat {
        let scale = max(displayScale, 1)
        return max(1, (pixel * scale).rounded()) / scale
    }

    static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension GraphicsContext {
    /// Draws `sprite` with its top-left corner at `origin`, each sprite pixel `pixel` points wide,
    /// snapped to whole device pixels, coloured from `palette`. `colors` replaces palette
    /// colours; `dynamic` is asked about each pixel of a letter it returns a colour for, with
    /// a running count, so ornaments can twinkle one by one.
    func draw(_ sprite: PixelSprite, at origin: CGPoint, pixel: CGFloat, displayScale: CGFloat,
              palette: [Character: Color], colors: [Character: Color] = [:], dynamic: ((Character, Int) -> Color?)? = nil) {
        let scale = max(displayScale, 1)
        let p = PixelArt.snapped(pixel, displayScale: scale)
        let x0 = (origin.x * scale).rounded() / scale
        let y0 = (origin.y * scale).rounded() / scale
        var count = 0
        for row in 0..<sprite.height {
            let y = y0 + CGFloat(row) * p
            for run in sprite.runs(in: row) {
                if let dynamic, dynamic(run.character, count) != nil {
                    for column in run.start..<(run.start + run.length) {
                        let color = dynamic(run.character, count) ?? .clear
                        count += 1
                        fill(Path(CGRect(x: x0 + CGFloat(column) * p, y: y, width: p, height: p)), with: .color(color))
                    }
                    continue
                }
                let color = colors[run.character] ?? palette[run.character] ?? .clear
                fill(Path(CGRect(x: x0 + CGFloat(run.start) * p, y: y, width: CGFloat(run.length) * p, height: p)),
                     with: .color(color))
            }
        }
    }
}

extension GraphicsContext {
    /// A small white speech bubble with a dark pixel border, level with `speaker`'s head: on
    /// its left when `onLeft`, otherwise on its right, with a tail pointing at the speaker. With
    /// `within`, it takes the other side when its own would leave that span (the camera, the
    /// header's buttons), and squeezes inside when neither fits.
    func drawSpeechBubble(_ text: String, beside speaker: CGRect, onLeft preferLeft: Bool, opacity: Double,
                          within span: ClosedRange<CGFloat>? = nil) {
        var context = self
        context.opacity = max(0, min(1, opacity)) * self.opacity
        let (label, width, height) = context.bubbleLabel(text)
        let leftX = speaker.minX - width - 2, rightX = speaker.maxX + 3
        var onLeft = preferLeft
        var x = onLeft ? leftX : rightX
        if let span {
            let fits = { (x: CGFloat) in x >= span.lowerBound && x + width <= span.upperBound }
            if !fits(x) && fits(onLeft ? rightX : leftX) {
                onLeft.toggle()
                x = onLeft ? leftX : rightX
            } else if !fits(x) {
                x = min(max(x, span.lowerBound), span.upperBound - width)
            }
        }
        let y = speaker.minY - 3
        var tail = Path()
        let edge = onLeft ? x + width - 1 : x + 1
        tail.move(to: CGPoint(x: edge, y: y + height - 5))
        tail.addLine(to: CGPoint(x: onLeft ? edge + 4 : edge - 4, y: y + height + 1))
        tail.addLine(to: CGPoint(x: edge, y: y + height - 1))
        context.fillBubble(CGRect(x: x, y: y, width: width, height: height), tail: tail, label: label)
    }

    /// The bubble's text and size. Khmer and other non-Latin text gets a taller bubble and the
    /// system face, which has the script; Latin text keeps the 12 pt monospaced bubble.
    private func bubbleLabel(_ text: String) -> (ResolvedText, CGFloat, CGFloat) {
        let ink = PixelArt.rgb(0x1E1B24)
        let latin = text.unicodeScalars.allSatisfy(\.isASCII)
        let font: Font = latin ? .system(size: 8.5, weight: .bold, design: .monospaced) : .system(size: 9, weight: .semibold)
        let label = resolve(Text(text).font(font).foregroundColor(ink))
        return (label, ceil(label.measure(in: CGSize(width: 300, height: 40)).width + (latin ? 9 : 10)), latin ? 12 : 16)
    }

    private func fillBubble(_ box: CGRect, tail: Path, label: ResolvedText) {
        let ink = PixelArt.rgb(0x1E1B24)
        fill(Path(box.insetBy(dx: 1, dy: 0)), with: .color(ink))
        fill(Path(box.insetBy(dx: 0, dy: 1)), with: .color(ink))
        fill(tail, with: .color(ink))
        fill(Path(box.insetBy(dx: 1, dy: 1)), with: .color(.white))
        draw(label, at: CGPoint(x: box.minX + (box.height > 12 ? 5 : 4.5), y: box.midY + 0.5), anchor: .leading)
    }
}

extension Path {
    /// A smooth line through `points`, curving through the midpoints between them.
    mutating func addSmoothCurve(through points: [CGPoint], startingNewSubpath: Bool) {
        guard let first = points.first else { return }
        if startingNewSubpath { move(to: first) } else { addLine(to: first) }
        for i in 1..<max(1, points.count - 1) {
            let mid = CGPoint(x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2)
            addQuadCurve(to: mid, control: points[i])
        }
        if let last = points.last { addLine(to: last) }
    }
}

/// The wire a string of lights hangs on, and where its bulbs go.
enum NotchString {
    /// Down the sides and along the bottom of the open notch, a few points inside its edge
    /// (the camera end stays clear); on the closed notch, sagging just below its bottom edge.
    static func wirePath(in rect: CGRect, isOpen: Bool, top: CGFloat, bottom: CGFloat) -> Path {
        let inset: CGFloat = isOpen ? 6 : 3.5
        let left = rect.minX + top + inset
        let right = rect.maxX - top - inset
        let floor = rect.maxY - inset
        let corner = max(bottom - inset, 2)
        var path = Path()
        if isOpen {
            let start = rect.minY + top + 26
            path.move(to: CGPoint(x: left, y: start))
            path.addLine(to: CGPoint(x: left, y: floor - corner))
            path.addQuadCurve(to: CGPoint(x: left + corner, y: floor), control: CGPoint(x: left, y: floor))
            path.addLine(to: CGPoint(x: right - corner, y: floor))
            path.addQuadCurve(to: CGPoint(x: right, y: floor - corner), control: CGPoint(x: right, y: floor))
            path.addLine(to: CGPoint(x: right, y: start))
        } else {
            let edge = rect.maxY + 1.5
            path.move(to: CGPoint(x: left + corner, y: edge))
            path.addQuadCurve(to: CGPoint(x: right - corner, y: edge), control: CGPoint(x: rect.midX, y: edge + 8))
        }
        return path
    }

    /// Points spaced evenly along `path` (straight lines and quadratic curves), centred so the
    /// string starts and ends the same distance from its ends.
    static func points(along path: Path, spacing: CGFloat) -> [CGPoint] {
        var segments: [(CGPoint, CGPoint)] = []
        var current = CGPoint.zero
        path.forEach { element in
            switch element {
            case .move(let to):
                current = to
            case .line(let to):
                segments.append((current, to))
                current = to
            case .quadCurve(let to, let control):
                let steps = 12
                var previous = current
                for step in 1...steps {
                    let s = CGFloat(step) / CGFloat(steps)
                    let a = (1 - s) * (1 - s), b = 2 * (1 - s) * s, c = s * s
                    let point = CGPoint(x: a * current.x + b * control.x + c * to.x,
                                        y: a * current.y + b * control.y + c * to.y)
                    segments.append((previous, point))
                    previous = point
                }
                current = to
            default:
                break
            }
        }
        let lengths = segments.map { hypot($0.1.x - $0.0.x, $0.1.y - $0.0.y) }
        let total = lengths.reduce(0, +)
        guard total > 0, spacing > 0 else { return [] }
        let count = Int(total / spacing)
        guard count > 0 else { return [] }
        let gap = total / CGFloat(count)
        var result: [CGPoint] = []
        var target = gap / 2
        var walked: CGFloat = 0
        for (segment, length) in zip(segments, lengths) where length > 0 {
            while target <= walked + length, result.count < count {
                let s = (target - walked) / length
                result.append(CGPoint(x: segment.0.x + (segment.1.x - segment.0.x) * s,
                                      y: segment.0.y + (segment.1.y - segment.0.y) * s))
                target += gap
            }
            walked += length
        }
        return result
    }
}
