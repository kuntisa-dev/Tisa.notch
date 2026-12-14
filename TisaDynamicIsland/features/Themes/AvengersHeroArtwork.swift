import CoreGraphics

/// A walker's six frames, in the order `HeroAnimationView` plays them.
struct HeroSprite {
    let frames: [CGImage]

    /// One image pixel per sprite pixel. `HeroAnimationView` scales it up without smoothing.
    init?(hero: AvengersHero) {
        let frames = hero.walkFrames.compactMap(Self.render)
        guard frames.count == 6 else { return nil }
        self.frames = frames
    }

    private static func render(_ sprite: PixelSprite) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: sprite.width, height: sprite.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        for row in 0..<sprite.height {
            for run in sprite.runs(in: row) {
                guard let hex = AvengersHero.palette[run.character] else { continue }
                ctx.setFillColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                                 blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
                // Core Graphics counts rows up from the bottom.
                ctx.fill(CGRect(x: run.start, y: sprite.height - 1 - row, width: run.length, height: 1))
            }
        }
        return ctx.makeImage()
    }
}

@MainActor
enum HeroArtwork {
    /// The pixel hero who walks out for each power, drawn once.
    static let walkers: [RimPower: HeroSprite] = {
        var walkers: [RimPower: HeroSprite] = [:]
        for power in RimPower.allCases {
            walkers[power] = HeroSprite(hero: power.hero)
        }
        return walkers
    }()
}
