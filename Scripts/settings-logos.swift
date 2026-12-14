// Regenerate the Settings page art from the repository root with
// swift Scripts/settings-logos.swift
// All drawing is offline. The app only loads 44pt PNGs at 1x and 2x.
import AppKit
import SwiftUI

typealias Ink = Int
let pearl = [0xffffff, 0xf5f8ff, 0xc4d5f1]
let silver = [0xffffff, 0xc4d2e4, 0x8394b3, 0xe1eaf9]
let gold = [0xfffadb, 0xffde70, 0xff9427]
let navy = [0x384461, 0x151c36, 0x090c1b]
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func rgb(_ hex: Ink, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> CGPath {
  CGPath(
    roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: radius, cornerHeight: radius,
    transform: nil)
}
func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> CGPath {
  CGPath(
    ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2),
    transform: nil)
}
func polygon(_ points: [CGPoint]) -> CGPath {
  let path = CGMutablePath()
  path.addLines(between: points)
  path.closeSubpath()
  return path
}
func sparkle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
  let path = CGMutablePath()
  path.move(to: p(x, y - r))
  for point in [p(x + r, y), p(x, y + r), p(x - r, y), p(x, y - r)] {
    path.addQuadCurve(to: point, control: p(x, y))
  }
  return path
}
func stroke(_ path: CGPath, _ width: CGFloat) -> CGPath {
  path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
}
func line(_ points: [CGPoint], _ width: CGFloat) -> CGPath {
  let path = CGMutablePath()
  path.addLines(between: points)
  return stroke(path, width)
}
func rotated(_ path: CGPath, _ angle: CGFloat, x: CGFloat = 50, y: CGFloat = 50) -> CGPath {
  var t = CGAffineTransform(translationX: x, y: y).rotated(by: angle * .pi / 180).translatedBy(
    x: -x, y: -y)
  return path.copy(using: &t)!
}

struct Artwork {
  let c: CGContext

  func clipped(_ shape: CGPath, _ draw: () -> Void) {
    c.saveGState()
    c.addPath(shape)
    c.clip()
    draw()
    c.restoreGState()
  }

  func fill(_ shape: CGPath, _ color: Ink, _ opacity: CGFloat = 1) {
    c.setFillColor(rgb(color, opacity))
    c.addPath(shape)
    c.fillPath()
  }

  func gradient(_ shape: CGPath, _ colors: [Ink], slant: CGFloat = 0, opacity: CGFloat = 1) {
    let bounds = shape.boundingBoxOfPath
    let dx = bounds.width * slant / 2
    let blend = CGGradient(
      colorsSpace: space, colors: colors.map { rgb($0, opacity) } as CFArray, locations: nil)!
    clipped(shape) {
      c.drawLinearGradient(
        blend, start: p(bounds.midX - dx, bounds.minY), end: p(bounds.midX + dx, bounds.maxY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
  }

  func light(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Ink, _ alpha: CGFloat) {
    let blend = CGGradient(
      colorsSpace: space, colors: [rgb(color, alpha), rgb(color, 0)] as CFArray, locations: nil)!
    c.drawRadialGradient(
      blend, startCenter: p(x, y), startRadius: 0, endCenter: p(x, y), endRadius: radius,
      options: [])
  }

  /// A colored contact shadow, a short side wall and a highlight on the upper rim.
  func relief(_ shape: CGPath, _ colors: [Ink] = pearl, depth: CGFloat = 2, slant: CGFloat = 0.18) {
    c.saveGState()
    c.translateBy(x: 0, y: depth)
    c.setShadow(
      offset: CGSize(width: 0, height: -depth * 4), blur: depth * 9, color: rgb(0x100828, 0.46))
    fill(shape, colors.last!)
    c.setShadow(offset: .zero, blur: 0, color: nil)
    fill(shape, 0x1b123e, 0.28)
    c.restoreGState()
    gradient(shape, colors, slant: slant)
    clipped(shape) {
      var t = CGAffineTransform(translationX: 0, y: 1.25)
      let rim = shape.subtracting(shape.copy(using: &t)!)
      fill(rim, 0xffffff, 0.56)
    }
  }

  func base(_ colors: [Ink]) {
    let bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    let shape = RoundedRectangle(cornerRadius: 26, style: .continuous).path(in: bounds).cgPath
    gradient(shape, colors, slant: 0.18)
    clipped(shape) {
      light(21, 2, 74, 0xffffff, 0.25)
      light(70, 99, 49, colors[0], 0.36)
      gradient(stroke(shape, 4), [0xffffff, 0xdddfff, 0x242034], opacity: 0.48)
      fill(stroke(shape, 1.4), 0xffffff, 0.36)
    }
  }

  // The four panes frame a miniature of the notch itself.
  func overview() {
    base([0xffb264, 0xf64469, 0x92204f])
    for (i, colors) in [pearl, gold, [0xffbba0, 0xff7041], pearl].enumerated() {
      let x = CGFloat(18 + i % 2 * 35)
      let y = CGFloat(18 + i / 2 * 35)
      relief(box(x, y, 29, 29, 8), colors)
    }
    relief(box(31, 43, 38, 14, 7), navy, depth: 1)
    fill(disc(61, 50, 2.5), 0xffbe67)
  }

  func general() {
    base([0xd8e3f0, 0x929fb2, 0x495268])
    relief(disc(50, 50, 41), [0x2d3346, 0x6a778d, 0x2d3548])
    for i in 0..<36 {
      fill(rotated(box(48.9, 11, 2.2, 6, 1), CGFloat(i) * 10), 0x0d1728, 0.7)
    }
    let cog = CGMutablePath()
    for i in 0..<10 {
      for (offset, radius): (CGFloat, CGFloat) in [
        (-18, 28), (-11, 28), (-7, 36), (7, 36), (11, 28),
      ] {
        let a = (CGFloat(i) * 36 + offset) * .pi / 180
        let point = p(50 + cos(a) * radius, 50 + sin(a) * radius)
        if cog.isEmpty { cog.move(to: point) } else { cog.addLine(to: point) }
      }
    }
    cog.closeSubpath()
    relief(cog.subtracting(disc(50, 50, 18)), silver, depth: 3)
    relief(disc(50, 50, 13), silver)
    gradient(disc(50, 50, 8), navy)
  }

  func appearance() {
    base([0xff99b9, 0xb864f9, 0x5623aa])
    // Interleaving translucent glass swatches.
    for (angle, colors) in [
      (-35, [0xfff2ae, 0xff5c39]), (0, [0xffffff, 0xfbb9e4]), (35, [0xafffff, 0x3591ff]),
    ] {
      let card = rotated(box(37, 13, 26, 68, 12), CGFloat(angle), x: 50, y: 68)
      relief(card, colors)
      clipped(card) {
        fill(rotated(box(37, 33, 26, 24, 0), CGFloat(angle), x: 50, y: 68), colors.last!, 0.48)
        fill(rotated(box(37, 53, 26, 32, 0), CGFloat(angle), x: 50, y: 68), 0x31116a, 0.28)
      }
    }
    relief(disc(50, 68, 7), pearl, depth: 1)
    gradient(disc(50, 68, 3), navy)
  }

  func themes() {
    base([0xffc84d, 0xff7153, 0xb01661])
    relief(rotated(box(19, 15, 60, 62, 9), -13), [0xfffae5, 0xffac52])
    let print = rotated(box(21, 20, 62, 61, 8), 9)
    relief(print)
    let landscape = rotated(box(26, 25, 52, 47, 5), 9)
    gradient(landscape, [0x6223ab, 0xff6fa4, 0xffca72])
    clipped(landscape) {
      light(59, 44, 20, 0xffd17b, 0.7)
      fill(disc(59, 44, 9.5), 0xfff5bd)
      gradient(polygon([p(11, 62), p(40, 40), p(74, 80), p(12, 80)]), [0x864fcb, 0x49208f])
      gradient(polygon([p(15, 75), p(68, 50), p(81, 67), p(77, 86)]), [0x5e237a, 0x251442])
    }
  }

  func home() {
    base([0xff9b6e, 0xf84166, 0xb52054])
    let house = polygon([p(23, 44), p(50, 20), p(77, 44), p(77, 79), p(23, 79)])
    relief(house, [0xfff8df, 0xffce87, 0xff8a48])
    relief(line([p(14, 48), p(50, 17), p(86, 48)], 10))
    relief(box(38, 51, 24, 30, 5), [0xb92951, 0x84164a], depth: 1)
    fill(disc(55, 66, 2.4), 0xffe5a8)
  }

  func hud() {
    base([0x74e4ff, 0x2d88ff, 0x2730ac])
    relief(box(9, 25, 82, 49, 19), [0x25365a, 0x08102e, 0x151735], depth: 2.5)
    for (i, h) in [10, 21, 32, 18, 25, 11].enumerated() {
      let x = CGFloat(23 + i * 10)
      let bar = box(x, 49.5 - CGFloat(h) / 2, 5, CGFloat(h), 2.5)
      light(x, 50, 14, 0x2efaff, 0.22)
      gradient(bar, [0xffffff, 0x58eaff])
    }
  }

  func media() {
    base([0xff997a, 0xff3052, 0x9d103e])
    relief(disc(49, 49, 39), [0x49204a, 0x1d1028, 0x421432])
    for radius in [35, 31, 27, 23] as [CGFloat] {
      fill(stroke(disc(49, 49, radius), 1), 0xffc2cd, 0.24)
    }
    clipped(disc(49, 49, 38)) {
      gradient(
        polygon([p(4, 5), p(39, 3), p(90, 92), p(57, 97)]), [0xffd2b0, 0xff5f85, 0xffefa4],
        opacity: 0.28)
    }
    relief(disc(49, 49, 16), [0xffb561, 0xff3460])
    let note = CGMutablePath()
    note.addLines(between: [p(40, 57), p(40, 32), p(70, 26), p(70, 59)])
    note.addCurve(to: p(55, 58), control1: p(70, 71), control2: p(53, 70))
    note.addQuadCurve(to: p(64, 51), control: p(55, 52))
    note.addLine(to: p(64, 38))
    note.addLine(to: p(46, 42))
    note.addLine(to: p(46, 64))
    note.addCurve(to: p(30, 64), control1: p(46, 76), control2: p(28, 75))
    note.addQuadCurve(to: p(40, 57), control: p(30, 58))
    note.closeSubpath()
    relief(note, pearl, depth: 1)
  }

  func calendar() {
    base([0xff8c72, 0xf64041, 0xbb142e])
    relief(box(15, 22, 70, 60, 10), pearl, depth: 3)
    gradient(box(15, 21, 70, 19, 6), [0xffc4a3, 0xff5345, 0xec213a])
    for x in [31, 69] as [CGFloat] {
      relief(box(x - 4, 13, 8, 19, 4), silver, depth: 1)
    }
    for i in 0..<8 {
      let shape = box(CGFloat(25 + i % 4 * 14), CGFloat(46 + i / 4 * 15), 9, 9, 3)
      fill(shape, i == 5 ? 0xfb3348 : 0x46506b)
    }
  }

  func khmerCalendar() {
    base([0x352068, 0xbe386c, 0xff984a])
    light(52, 49, 49, 0xffb52d, 0.6)
    let moon = disc(48, 42, 29)
    gradient(moon.subtracting(disc(60, 30, 25)), [0xfffdf4, 0xffce54])
    fill(sparkle(62, 32, 12), 0xfff5c1)
    fill(sparkle(80, 21, 5), 0xfff5c1)
    for x in [24, 50, 76] as [CGFloat] {
      let h: CGFloat = x == 50 ? 42 : 54
      fill(box(x - 1.6, h, 3.2, 32, 1.6), 0x301439)
      for i in 0..<5 {
        let w = CGFloat(7 + i * 4)
        fill(box(x - w / 2, h + 7 + CGFloat(i) * 4.5, w, 8, 3), 0x301439)
      }
      fill(box(x - 11, h + 29, 22, 87 - h - 29, 0), 0x301439)
    }
    fill(box(11, 85, 78, 5, 2), 0x301439)
  }

  func shelf() {
    base([0xffe57e, 0xffa52e, 0xdd5216])
    relief(box(13, 25, 74, 51, 9), [0xb45216, 0x662517])
    relief(rotated(box(24, 18, 44, 52, 5), -13), [0xc4eeff, 0x398aff])
    relief(rotated(box(36, 21, 40, 46, 5), 11), pearl)
    let tray = CGMutablePath()
    tray.move(to: p(11, 45))
    tray.addLine(to: p(35, 45))
    tray.addCurve(to: p(65, 45), control1: p(37, 61), control2: p(63, 61))
    tray.addLine(to: p(89, 45))
    tray.addLine(to: p(86, 72))
    tray.addQuadCurve(to: p(77, 80), control: p(86, 80))
    tray.addLine(to: p(23, 80))
    tray.addQuadCurve(to: p(14, 72), control: p(14, 80))
    tray.closeSubpath()
    relief(tray, gold, depth: 3)
    fill(box(39, 64, 22, 6, 3), 0x843014, 0.65)
  }

  func clipboard() {
    base([0x80ffe7, 0x15baa3, 0x046777])
    relief(box(20, 17, 60, 68, 9), [0x127b8a, 0x143a5e])
    relief(box(25, 23, 50, 56, 5))
    relief(box(34, 12, 32, 16, 5), gold)
    fill(box(44, 17, 12, 4, 2), 0x945111)
    for (i, w) in [32, 32, 21].enumerated() {
      fill(box(34, CGFloat(38 + i * 12), CGFloat(w), 5, 2.5), 0x345372)
    }
  }

  func downloads() {
    base([0x63d8ff, 0x3972ff, 0x3425a5])
    relief(disc(50, 49, 38), [0xf8fdff, 0xaadfff, 0x79afff])
    gradient(disc(50, 49, 32), [0x10329f, 0x116ef5, 0x3acbff])
    let arrow = polygon([
      p(44, 26), p(56, 26), p(56, 49), p(72, 49), p(50, 72), p(28, 49), p(44, 49),
    ])
    relief(arrow)
  }

  func photoBooth() {
    base([0xffec8b, 0xff984b, 0xed4058])
    relief(box(29, 19, 38, 21, 6), navy)
    relief(box(11, 27, 78, 50, 10), silver, depth: 3)
    gradient(box(11, 40, 78, 26, 1), [0x414453, 0x181725])
    fill(disc(77, 34, 3), 0xff2c3d)
    relief(disc(49, 52, 26), silver)
    gradient(disc(49, 52, 22), navy)
    gradient(disc(49, 52, 16), [0x2ae2fa, 0x2b55be, 0x712ad5])
    fill(disc(49, 52, 10), 0x090f35)
    light(43, 43, 9, 0x8effff, 0.9)
    fill(disc(43, 44, 4), 0xf2ffff)
    fill(disc(57, 59, 2.5), 0xffc7ff)
  }

  func fans() {
    base([0x97edff, 0x2baef0, 0x234eaa])
    relief(disc(50, 50, 40), silver)
    gradient(disc(50, 50, 36), [0x142545, 0x135fa7, 0x121d4c])
    let blade = CGMutablePath()
    blade.move(to: p(45, 48))
    blade.addCurve(to: p(72, 26), control1: p(31, 18), control2: p(60, 10))
    blade.addCurve(to: p(54, 46), control1: p(77, 37), control2: p(54, 33))
    blade.closeSubpath()
    for i in 0..<5 {
      relief(rotated(blade, CGFloat(i * 72)), [0xf0feff, 0x97ecff, 0x36a2ff], depth: 1.2)
    }
    relief(disc(50, 50, 11), navy)
    relief(disc(50, 50, 7), silver, depth: 1)
  }

  func aiUsage() {
    base([0xca94ff, 0x7c45ed, 0x341490])
    light(43, 53, 50, 0xff55be, 0.9)
    let halo = stroke(
      CGPath(ellipseIn: CGRect(x: 9, y: 31, width: 82, height: 38), transform: nil), 5.5)
    gradient(rotated(halo, -38), [0x95fcff, 0x82bfff, 0xffbfe7])
    gradient(rotated(halo, 38), [0xffc6ec, 0xef76ff, 0x71ffff])
    light(50, 50, 32, 0xba64ff, 1)
    relief(sparkle(50, 50, 32))
    fill(sparkle(76, 20, 9), 0xfff9c4)
  }

  func healthMonitor() {
    base([0x64f6c7, 0x10b784, 0x126048])
    relief(box(10, 19, 80, 62, 12), [0x255656, 0x071e2e])
    for i in 0..<5 {
      fill(box(CGFloat(22 + i * 14), 25, 1, 49, 0), 0xabffec, 0.18)
    }
    for i in 0..<3 {
      fill(box(15, CGFloat(36 + i * 14), 70, 1, 0), 0xabffec, 0.18)
    }
    let pulse = line(
      [p(15, 53), p(30, 53), p(37, 38), p(48, 69), p(59, 30), p(68, 53), p(84, 53)], 5.5)
    light(50, 52, 39, 0x05ffc5, 0.38)
    gradient(pulse, [0xf9ffea, 0x55ffc3, 0x28ffa8])
  }

  func battery() {
    base([0xb7ff83, 0x35d454, 0x047642])
    relief(box(13, 27, 70, 46, 10), pearl)
    fill(box(85, 41, 6, 18, 3), 0xeaffed)
    gradient(box(19, 33, 58, 34, 5), [0x09683e, 0x23b54e, 0x62e942])
    let bolt = polygon([p(56, 17), p(30, 55), p(46, 55), p(40, 82), p(68, 44), p(52, 44)])
    fill(stroke(bolt, 4), 0x067542, 0.68)
    relief(bolt, [0xffffff, 0xfffbb1, 0xffcb40])
  }

  func shortcuts() {
    base([0xc5acff, 0x8550ee, 0x432198])
    relief(box(14, 12, 72, 73, 16), [0xbeb2ff, 0x6b5dc4, 0x362085], depth: 3)
    relief(box(19, 14, 62, 61, 13), [0xffffff, 0xeaeaff, 0xc1b3ff], depth: 3)
    let command = CGMutablePath()
    command.addRect(CGRect(x: 41, y: 36, width: 18, height: 18))
    for x in [34, 66] as [CGFloat] {
      for y in [29, 61] as [CGFloat] {
        command.addEllipse(in: CGRect(x: x - 7, y: y - 7, width: 14, height: 14))
        command.move(to: p(x, y < 45 ? 36 : 54))
        command.addLine(to: p(x < 50 ? 41 : 59, y < 45 ? 36 : 54))
        command.addLine(to: p(x < 50 ? 41 : 59, y))
      }
    }
    c.addPath(command)
    c.setLineWidth(5)
    c.setStrokeColor(rgb(0x422680))
    c.strokePath()
  }

  func advanced() {
    base([0x97a6bd, 0x40516d, 0x172139])
    for (i, x) in [37, 65, 45].enumerated() {
      let y = CGFloat(26 + i * 24)
      relief(box(15, y - 5, 70, 10, 5), navy, depth: 1)
      gradient(box(17, y - 3, CGFloat(x - 17), 6, 3), [0x63efff, 0x3093ff])
      relief(disc(CGFloat(x), y, 10), silver)
      gradient(disc(CGFloat(x), y, 6.5), pearl)
    }
  }

  func about() {
    base([0x5f237f, 0xde396a, 0xffad55])
    light(50, 55, 45, 0xffeb94, 0.9)
    relief(disc(50, 53, 31), [0xfff4c2, 0xffcd79])
    fill(box(30, 10, 40, 10, 5), 0x190e25)
    fill(disc(50, 38, 5.5), 0x491435)
    fill(box(45, 48, 10, 23, 4), 0x491435)
    fill(box(39, 48, 16, 5, 2.5), 0x491435)
    fill(box(39, 67, 22, 5, 2.5), 0x491435)
  }
}

let pages: [(name: String, draw: (Artwork) -> () -> Void)] = [
  ("Overview", Artwork.overview), ("General", Artwork.general),
  ("Appearance", Artwork.appearance), ("Themes", Artwork.themes),
  ("Home", Artwork.home), ("HUD", Artwork.hud), ("Media", Artwork.media),
  ("Calendar", Artwork.calendar), ("KhmerCalendar", Artwork.khmerCalendar),
  ("Shelf", Artwork.shelf), ("Clipboard", Artwork.clipboard),
  ("Downloads", Artwork.downloads), ("PhotoBooth", Artwork.photoBooth),
  ("Fans", Artwork.fans), ("AIUsage", Artwork.aiUsage),
  ("HealthMonitor", Artwork.healthMonitor), ("Battery", Artwork.battery),
  ("Shortcuts", Artwork.shortcuts), ("Advanced", Artwork.advanced), ("About", Artwork.about),
]

func canvas(_ width: Int, _ height: Int) -> CGContext {
  CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func save(_ image: CGImage, _ url: URL) throws {
  let rep = NSBitmapImageRep(cgImage: image)
  try rep.representation(using: .png, properties: [:])!.write(to: url, options: .atomic)
}

let base = URL(fileURLWithPath: "TisaDynamicIsland/Assets.xcassets/Settings")
try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
let info = ["author": "xcode", "version": 1] as [String: Any]
let json: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys]
try JSONSerialization.data(withJSONObject: ["info": info], options: json).write(
  to: base.appendingPathComponent("Contents.json"))

for (name, draw) in pages {
  let folder = base.appendingPathComponent("Settings\(name).imageset")
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let master = canvas(352, 352)
  master.translateBy(x: 0, y: 352)
  master.scaleBy(x: 3.52, y: -3.52)
  draw(Artwork(c: master))()
  let image = master.makeImage()!
  var entries: [[String: String]] = []
  for scale in 1...2 {
    let width = 44 * scale
    let context = canvas(width, width)
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: width))
    let file = "Settings\(name)" + (scale == 1 ? "" : "@2x") + ".png"
    try save(context.makeImage()!, folder.appendingPathComponent(file))
    entries.append(["idiom": "mac", "scale": "\(scale)x", "filename": file])
  }
  let data = try JSONSerialization.data(
    withJSONObject: ["images": entries, "info": info], options: json)
  try data.write(to: folder.appendingPathComponent("Contents.json"))
}
print("Generated \(pages.count) Settings logos at 1x and 2x.")
