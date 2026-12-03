import CoreGraphics
import Foundation
import ImageIO

// Ten winter desktop pictures drawn in code (three here, seven in WallpaperMore.swift) (pixel art, our five colors +
// snow white, one warm window light as the season point color).
// Desktop icons and windows sit on top, so the top quarter and the middle stay
// calm; the things to look at live in the bottom part. Moongge is small, a
// signature only. Same input -> same picture (fixed seeds).

/// Every Korean word in this file. (To be moved into Config.swift later.)

enum WinterWallpaper: String, CaseIterable {
    case dayVillage = "day-village"
    case nightTown = "night-town"
    case duskField = "dusk-field"
    case busStop = "bus-stop"
    case officeWindow = "office-window"
    case foodCart = "food-cart"
    case hanokAlley = "hanok-alley"
    case winterSea = "winter-sea"
    case skiLift = "ski-lift"
    case cocoaWindow = "cocoa-window"

    /// Menu name (a noun, not 해요체).
    var title: String {
        switch self {
        case .dayVillage: WallpaperTexts.dayVillage
        case .nightTown: WallpaperTexts.nightTown
        case .duskField: WallpaperTexts.duskField
        case .busStop: WallpaperTexts.busStop
        case .officeWindow: WallpaperTexts.officeWindow
        case .foodCart: WallpaperTexts.foodCart
        case .hanokAlley: WallpaperTexts.hanokAlley
        case .winterSea: WallpaperTexts.winterSea
        case .skiLift: WallpaperTexts.skiLift
        case .cocoaWindow: WallpaperTexts.cocoaWindow
        }
    }

    private var seed: UInt64 {
        switch self {
        case .dayVillage: 0x5EED_0001
        case .nightTown: 0x5EED_0002
        case .duskField: 0x5EED_0003
        case .busStop: 0x5EED_0004
        case .officeWindow: 0x5EED_0005
        case .foodCart: 0x5EED_0006
        case .hanokAlley: 0x5EED_0007
        case .winterSea: 0x5EED_0008
        case .skiLift: 0x5EED_0009
        case .cocoaWindow: 0x5EED_000A
        }
    }

    /// Art pixels are about 1/270 of the screen height, a whole number of real
    /// pixels each (nearest scaling keeps them sharp). The art canvas takes the
    /// screen's shape, so 16:10, 16:9 and tall screens all fill without
    /// stretching; the picture is laid out by fractions of the canvas.
    func render(pixelWidth: Int, pixelHeight: Int) -> CGImage? {
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }
        let s = max(1, Int((Double(pixelHeight) / WPLayout.artHeight).rounded()))
        let aw = (pixelWidth + s - 1) / s, ah = (pixelHeight + s - 1) / s
        guard let img = renderArt(aw: aw, ah: ah), let out = Bitmap.opaqueContext(width: pixelWidth, height: pixelHeight) else { return nil }
        out.interpolationQuality = .none
        // Safety net: the picture goes on an opaque ground, and the result has
        // no alpha at all, so a hole in the art can never show as black on
        // the desktop (macOS shows transparent pixels as black).
        out.setFillColor(wcol(groundColor))
        out.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
        // y-up: anchored at the bottom-left, any extra pixel is cut off the calm top/right
        out.draw(img, in: CGRect(x: 0, y: 0, width: aw * s, height: ah * s))
        return out.makeImage()
    }

    /// The art canvas itself (aw x ah art px, with alpha). Every pixel of it
    /// should be painted; WallpaperDev.check counts any that are not.
    func renderArt(aw: Int, ah: Int) -> CGImage? {
        guard let ctx = Bitmap.context(width: aw, height: ah) else { return nil }
        var art = WPArt(p: Painter(ctx: ctx), aw: aw, ah: ah, rng: WPRandom(seed: seed))
        switch self {
        case .dayVillage: art.dayVillage()
        case .nightTown: art.nightTown()
        case .duskField: art.duskField()
        case .busStop: art.busStop()
        case .officeWindow: art.officeWindow()
        case .foodCart: art.foodCart()
        case .hanokAlley: art.hanokAlley()
        case .winterSea: art.winterSea()
        case .skiLift: art.skiLift()
        case .cocoaWindow: art.cocoaWindow()
        }
        return ctx.makeImage()
    }

    /// What shows through if the art ever misses a pixel: a calm color of
    /// that picture (light for the day ones, navy for the night ones).
    var groundColor: UInt32 {
        switch self {
        case .nightTown, .foodCart, .skiLift: WPC.navy
        default: WPC.lightSky
        }
    }
}

enum WallpaperDev {
    /// Developer options:
    /// "--render-wallpaper <id|all> --out <folder>" writes
    /// wallpaper-<id>-2880x1800.png and wallpaper-<id>-1920x1080.png, reads
    /// each file back and fails if any pixel is not fully opaque.
    /// "--wallpaper-check [--out <folder>]" does the same for all ten (into
    /// a temporary folder if no --out), and also checks the art canvas of
    /// every picture at many screen shapes for pixels left unpainted.
    /// Returns an exit code. Without the options: nil.
    static func run(_ args: [String]) -> Int32? {
        if args.contains("--wallpaper-check") {
            let o = args.firstIndex(of: "--out")
            let dir = o.flatMap { $0 + 1 < args.count ? URL(fileURLWithPath: args[$0 + 1], isDirectory: true) : nil }
                ?? FileManager.default.temporaryDirectory.appendingPathComponent("wallpaper-check-\(ProcessInfo.processInfo.processIdentifier)", isDirectory: true)
            return check(dir: dir)
        }
        guard let i = args.firstIndex(of: "--render-wallpaper") else { return nil }
        let usage = "usage: --render-wallpaper <\(WinterWallpaper.allCases.map(\.rawValue).joined(separator: "|"))|all> --out <folder>"
        guard i + 1 < args.count, let o = args.firstIndex(of: "--out"), o + 1 < args.count else {
            print(usage)
            return 2
        }
        let id = args[i + 1]
        let picks: [WinterWallpaper]
        if id == "all" { picks = WinterWallpaper.allCases }
        else if let w = WinterWallpaper(rawValue: id) { picks = [w] }
        else { print(usage); return 2 }
        let dir = URL(fileURLWithPath: args[o + 1], isDirectory: true)
        return renderAll(picks, to: dir) == 0 ? 0 : 1
    }

    static let shotSizes = [(2880, 1800), (1920, 1080)]

    /// Writes the pictures and reads each back. Returns how many files had
    /// a pixel that is not fully opaque (or could not be written / read).
    @discardableResult
    static func renderAll(_ picks: [WinterWallpaper], to dir: URL) -> Int {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var bad = 0
        for w in picks {
            for (pw, ph) in shotSizes {
                let t0 = Date()
                let url = dir.appendingPathComponent("wallpaper-\(w.rawValue)-\(pw)x\(ph).png")
                guard let img = w.render(pixelWidth: pw, pixelHeight: ph), savePNG(img, to: url) else {
                    print("BAD  \(url.lastPathComponent)  could not render or write")
                    bad += 1
                    continue
                }
                let ms = Int(Date().timeIntervalSince(t0) * 1000)
                guard let back = readPNG(url), back.width == pw, back.height == ph else {
                    print("BAD  \(url.lastPathComponent)  could not read back")
                    bad += 1
                    continue
                }
                let a = alphaCount(back)
                let ok = a.clear == 0 && a.partial == 0
                if !ok { bad += 1 }
                print((ok ? "ok   " : "BAD  ") + "\(url.lastPathComponent)  \(ms) ms  alpha 0: \(a.clear)  alpha 1-254: \(a.partial)")
            }
        }
        return bad
    }

    /// Screen shapes people have (pixel sizes), including odd ones, so the
    /// layout by fractions is tried at many canvas sizes.
    static let checkSizes = [(1440, 900), (1920, 1080), (2560, 1440), (2560, 1600), (2880, 1800), (3024, 1964),
                             (3456, 2234), (3840, 2160), (5120, 2880), (6016, 3384), (3440, 1440), (1080, 1920),
                             (1366, 768), (1280, 800), (2048, 1536)]

    static func check(dir: URL) -> Int32 {
        var bad = 0
        // 1. the art itself: every art pixel painted (the real cause of holes)
        for w in WinterWallpaper.allCases {
            var worst = 0, at = ""
            for (pw, ph) in checkSizes {
                let s = max(1, Int((Double(ph) / WPLayout.artHeight).rounded()))
                guard let art = w.renderArt(aw: (pw + s - 1) / s, ah: (ph + s - 1) / s) else { worst = -1; at = "\(pw)x\(ph)"; break }
                let c = alphaCount(art).clear
                if c > worst { worst = c; at = "\(pw)x\(ph)" }
            }
            let ok = worst == 0
            if !ok { bad += 1 }
            print((ok ? "ok   " : "BAD  ") + "art \(w.rawValue): unpainted art px \(worst < 0 ? "render failed" : String(worst))\(ok ? " (\(checkSizes.count) sizes)" : " at \(at)")")
        }
        // 2. the files, as --render-wallpaper all writes them
        bad += renderAll(WinterWallpaper.allCases, to: dir)
        // 3. what the desktop gets: the same render at the sizes above
        for w in WinterWallpaper.allCases {
            var off = 0
            for (pw, ph) in checkSizes {
                guard let img = w.render(pixelWidth: pw, pixelHeight: ph), img.width == pw, img.height == ph else { off += 1; continue }
                let a = alphaCount(img)
                if a.clear + a.partial > 0 { off += 1 }
            }
            if off > 0 { bad += 1 }
            print((off == 0 ? "ok   " : "BAD  ") + "desktop \(w.rawValue): opaque at all \(checkSizes.count) sizes" + (off == 0 ? "" : " (\(off) not)"))
        }
        print(bad == 0 ? "wallpaper check: all ok (files in \(dir.path))" : "wallpaper check: \(bad) BAD")
        return bad == 0 ? 0 : 1
    }

    /// Pixels with alpha 0, and with alpha between 1 and 254.
    static func alphaCount(_ image: CGImage) -> (clear: Int, partial: Int) {
        let w = image.width, h = image.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ok: Bool = buf.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.setBlendMode(.copy)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return (w * h, 0) }
        var clear = 0, partial = 0
        for k in stride(from: 3, to: buf.count, by: 4) {
            let a = buf[k]
            if a == 0 { clear += 1 } else if a < 255 { partial += 1 }
        }
        return (clear, partial)
    }

    private static func readPNG(_ url: URL) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    private static func savePNG(_ image: CGImage, to url: URL) -> Bool {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest)
    }
}

// MARK: - Drawing

enum WPLayout {
    /// Target art height in art px (about 4 real px per art px on 1080p).
    static let artHeight = 270.0
}

/// Our colors as numbers so they can be mixed for shading.
enum WPC {
    static let lightSky: UInt32 = 0xCFE3F7
    static let navy: UInt32 = 0x2B3A4A
    static let pink: UInt32 = 0xF4B6C2
    static let sky: UInt32 = 0xA9C8EA
    static let cream: UInt32 = 0xFBF6EC
    static let snow: UInt32 = 0xFFFFFF
    /// The one season point color: warm window light at night.
    static let lamp: UInt32 = 0xFFD98A

    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        let t = min(1, max(0, t))
        func ch(_ v: UInt32, _ sh: UInt32) -> Double { Double((v >> sh) & 0xFF) }
        func m(_ sh: UInt32) -> UInt32 { UInt32((ch(a, sh) * (1 - t) + ch(b, sh) * t).rounded()) << sh }
        return m(16) | m(8) | m(0)
    }
}

func wcol(_ hex: UInt32) -> CGColor { rgb(hex) }

/// Small private SplitMix64 (SnowScene has its own; this file stands alone).
struct WPRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func range(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * unit() }
    mutating func int(_ lo: Int, _ hi: Int) -> Int { lo + Int(next() % UInt64(max(1, hi - lo + 1))) }
}

struct WPArt {
    let p: Painter
    let aw: Int
    let ah: Int
    var rng: WPRandom

    func fx(_ f: Double) -> Int { Int((Double(aw) * f).rounded()) }
    func fy(_ f: Double) -> Int { Int((Double(ah) * f).rounded()) }

    // MARK: pieces

    /// Banded pixel sky from y0 (bottom) to the top. `stops` go bottom -> top
    /// (0...1). Each band edge gets a two-row checker so it reads as pixel art.
    func sky(from y0: Int, stops: [(Double, UInt32)], bands: Int = 14) {
        let h = ah - y0
        guard h > 0, stops.count >= 2 else { return }
        func colorAt(_ t: Double) -> UInt32 {
            for k in 1..<stops.count where t <= stops[k].0 {
                let (a, ca) = stops[k - 1], (b, cb) = stops[k]
                return WPC.mix(ca, cb, (t - a) / max(0.0001, b - a))
            }
            return stops[stops.count - 1].1
        }
        var edges: [Int] = []
        for b in 0..<bands {
            let lo = y0 + h * b / bands, hi = y0 + h * (b + 1) / bands
            p.rect(0, lo, aw, hi - lo, wcol(colorAt((Double(b) + 0.5) / Double(bands))))
            if b > 0 { edges.append(lo) }
        }
        for (b, e) in edges.enumerated() {
            let below = wcol(colorAt((Double(b) + 0.5) / Double(bands)))
            let above = wcol(colorAt((Double(b) + 1.5) / Double(bands)))
            for x in stride(from: 0, to: aw, by: 2) {
                p.dot(x, e, below)
                p.dot(x + 1, e - 1, above)
            }
        }
    }

    /// Height profile of a rolling hill: two waves.
    func hillHeight(_ x: Int, base: Double, amp: Double, len: Double, phase: Double) -> Int {
        let t = Double(x) / len
        return Int((base + amp * sin(t + phase) + amp * 0.45 * sin(t * 2.3 + phase * 1.7)).rounded())
    }

    /// Fill a hill and give it a 1 px rim. Returns the heights per column.
    @discardableResult
    func hill(base: Double, amp: Double, len: Double, phase: Double, fill: UInt32, rim: UInt32?, shade: UInt32? = nil) -> [Int] {
        var hs = [Int](repeating: 0, count: aw)
        let f = wcol(fill)
        for x in 0..<aw {
            let h = max(0, hillHeight(x, base: base, amp: amp, len: len, phase: phase))
            hs[x] = h
            p.rect(x, 0, 1, h, f)
        }
        if let shade {
            // soft shadow on the slopes that face away from the light (left-down)
            let c = wcol(shade)
            for x in 1..<aw where hs[x] < hs[x - 1] {
                let d = min(6, (hs[x - 1] - hs[x]) * 4)
                p.rect(x, hs[x] - d - 2, 1, d, c)
            }
        }
        if let rim {
            let c = wcol(rim)
            for x in 0..<aw { p.dot(x, hs[x] - 1, c) }
        }
        return hs
    }

    /// Pine tree with three tiers, snow on each tier's top edge.
    func pine(x cx: Int, ground: Int, h: Int, body: UInt32, snow: UInt32) {
        let trunkH = max(1, h / 8)
        p.rect(cx - 1, ground, 2, trunkH + 1, wcol(WPC.mix(body, WPC.navy, 0.4)))
        let tiers = 3
        let tierH = max(3, (h - trunkH) / tiers + 1)
        let b = wcol(body), s = wcol(snow)
        for t in 0..<tiers {
            let bottom = ground + trunkH + t * (tierH - 2)
            let maxHalf = max(2, (h / 3) - t * (h / 9))
            for r in 0..<tierH {
                let half = max(0, maxHalf * (tierH - r) / tierH)
                p.rect(cx - half, bottom + r, 2 * half, 1, b)
            }
            // snow: a line on the top half of the tier's skirt
            let half0 = maxHalf
            p.rect(cx - half0, bottom, max(1, half0 - 1), 1, s)
            p.rect(cx + 1, bottom + tierH / 2, max(1, half0 / 2), 1, s)
        }
        p.rect(cx - 1, ground + trunkH + (tiers - 1) * (tierH - 2) + tierH - 1, 2, 1, s)
    }

    /// Little house: wall, snowy roof, one window, a door, a chimney.
    func house(x: Int, ground: Int, w: Int, h: Int, wall: UInt32, roof: UInt32, window: UInt32,
               door: UInt32, snow: UInt32 = WPC.snow, glow: UInt32? = nil, smoke: UInt32? = nil) {
        p.rect(x, ground, w, h, wcol(wall))
        p.rect(x + w - 2, ground, 2, h, wcol(WPC.mix(wall, WPC.navy, 0.12)))   // side shade
        // stepped roof
        let rh = w / 2 + 1
        for r in 0..<rh {
            let inset = r
            p.rect(x - 2 + inset, ground + h + r, w + 4 - 2 * inset, 1, wcol(roof))
        }
        // snow on the roof: the top two thirds, thicker in the middle
        for r in (rh / 3)..<rh {
            let inset = r
            p.rect(x - 2 + inset, ground + h + r, w + 4 - 2 * inset, 1, wcol(snow))
        }
        p.rect(x - 2, ground + h, w + 4, 1, wcol(snow))      // eave line
        // chimney
        let chx = x + w * 3 / 4 - 1
        p.rect(chx, ground + h + rh / 2, 2, rh / 2 + 2, wcol(WPC.mix(roof, WPC.navy, 0.2)))
        p.rect(chx - 1, ground + h + rh / 2 + rh / 2 + 2, 4, 1, wcol(snow))
        if let smoke {
            let c = wcol(smoke)
            let top = ground + h + rh + 4
            p.rect(chx, top, 2, 2, c)
            p.rect(chx + 2, top + 3, 3, 2, c)
            p.rect(chx + 1, top + 6, 3, 3, c)
        }
        // window
        let ww = max(3, w / 4), wh = max(3, h / 3)
        let wx = x + 2, wy = ground + h - wh - 2
        if let glow { p.rect(wx - 1, wy - 1, ww + 2, wh + 2, wcol(glow)) }
        p.rect(wx, wy, ww, wh, wcol(window))
        p.rect(wx + ww / 2, wy, 1, wh, wcol(WPC.mix(window, wall, 0.5)))
        // door
        let dw = max(2, w / 5), dh = max(4, h / 2)
        p.rect(x + w - dw - 3, ground, dw, dh, wcol(door))
    }

    /// Falling flakes. Density is low in the top quarter (icons live there).
    mutating func snowfall(count: Int, from y0: Int, colors: (big: UInt32, small: UInt32), bigShare: Double) {
        let calm = Double(ah) * 0.75
        for _ in 0..<count {
            let x = rng.int(0, aw - 1)
            let y = rng.int(y0, ah - 1)
            if Double(y) > calm && rng.unit() > 0.12 { continue }
            if rng.unit() < bigShare && Double(y) < calm {
                p.rect(x, y, 2, 2, wcol(colors.big))
            } else {
                p.dot(x, y, wcol(colors.small))
            }
        }
    }

    // MARK: 1. 낮 눈 언덕 마을

    mutating func dayVillage() {
        let horizon = fy(0.30)
        let skyLow = WPC.mix(WPC.cream, WPC.lightSky, 0.35)
        // below the sky: the same pale color, so where the far hills dip
        // under the horizon you see sky, not a hole
        p.rect(0, 0, aw, horizon - 4, wcol(skyLow))
        sky(from: horizon - 4, stops: [(0, skyLow), (0.35, WPC.lightSky),
                                       (1, WPC.mix(WPC.lightSky, WPC.sky, 0.7))])
        // a pale low sun, half behind the far hills, on the right
        let sx = fx(0.80), sy = fy(0.34)
        p.disc(cx: sx, cy: sy, r: 15, wcol(WPC.mix(WPC.lightSky, WPC.cream, 0.55)))
        p.disc(cx: sx, cy: sy, r: 10, wcol(WPC.cream))
        // two thin cloud strips, low (under the calm top quarter)
        for (cx, cy, w) in [(fx(0.18), fy(0.56), 34), (fx(0.62), fy(0.48), 26)] {
            let c = wcol(WPC.mix(WPC.lightSky, WPC.snow, 0.6))
            p.rect(cx, cy, w, 2, c)
            p.rect(cx + 5, cy + 2, w - 12, 2, c)
        }
        // far mountains with snowy caps
        let far = hill(base: Double(fy(0.31)), amp: Double(fy(0.045)), len: Double(aw) / 7, phase: 0.6,
                       fill: WPC.mix(WPC.sky, WPC.lightSky, 0.35), rim: WPC.mix(WPC.lightSky, WPC.snow, 0.5))
        _ = far
        // middle hill with the village
        let mid = hill(base: Double(fy(0.22)), amp: Double(fy(0.03)), len: Double(aw) / 5, phase: 2.1,
                       fill: WPC.mix(WPC.lightSky, WPC.snow, 0.55), rim: WPC.snow,
                       shade: WPC.mix(WPC.lightSky, WPC.sky, 0.3))
        // tree line on the middle hill
        var x = rng.int(2, 10)
        while x < aw - 4 {
            let h = rng.int(10, 16)
            pine(x: x, ground: mid[min(aw - 1, x)] - 2, h: h, body: WPC.mix(WPC.sky, WPC.navy, 0.28), snow: WPC.snow)
            x += rng.int(9, 22)
        }
        // village: houses spread across, not under the dock middle only
        let walls = [WPC.cream, WPC.mix(WPC.cream, WPC.pink, 0.35), WPC.mix(WPC.cream, WPC.lightSky, 0.4)]
        let roofs = [WPC.mix(WPC.navy, WPC.sky, 0.35), WPC.pink, WPC.mix(WPC.sky, WPC.navy, 0.15)]
        let spots = [0.30, 0.38, 0.47, 0.66, 0.74, 0.90]
        for (i, f) in spots.enumerated() {
            let hx = fx(f)
            guard hx + 16 < aw else { continue }
            let w = 12 + (i % 3) * 2, h = 9 + (i % 2) * 2
            let g = min(mid[hx], mid[min(aw - 1, hx + w)]) - 2
            p.rect(hx - 1, g - 2, w + 2, 3, wcol(WPC.mix(WPC.lightSky, WPC.snow, 0.55)))
            house(x: hx, ground: g, w: w, h: h, wall: walls[i % 3], roof: roofs[i % 3],
                  window: WPC.mix(WPC.sky, WPC.navy, 0.15), door: WPC.mix(WPC.navy, WPC.sky, 0.3),
                  smoke: i % 2 == 0 ? WPC.mix(WPC.lightSky, WPC.snow, 0.4) : nil)
        }
        // front snow hill
        let front = hill(base: Double(fy(0.10)), amp: Double(fy(0.03)), len: Double(aw) / 4, phase: 4.0,
                         fill: WPC.snow, rim: WPC.snow, shade: WPC.mix(WPC.lightSky, WPC.snow, 0.35))
        // sled track: a sky dotted line down the front hill
        for k in stride(from: 0, to: fx(0.30), by: 3) {
            let tx = fx(0.42) + k
            guard tx < aw else { break }
            let ty = max(2, front[tx] - 4 - k / 6)
            p.rect(tx, ty, 2, 1, wcol(WPC.lightSky))
        }
        // a couple of front pines, big, at the edges
        pine(x: fx(0.05), ground: front[fx(0.05)] - 2, h: 30, body: WPC.mix(WPC.navy, WPC.sky, 0.35), snow: WPC.snow)
        pine(x: fx(0.96), ground: front[min(aw - 1, fx(0.96))] - 2, h: 26, body: WPC.mix(WPC.navy, WPC.sky, 0.35), snow: WPC.snow)
        // Moongge, small, on the front hill
        let mx = fx(0.14)
        p.moongge(left: mx, bottom: front[min(aw - 1, mx + 9)] - 3)
        // a few sparkles on the snow
        for _ in 0..<40 {
            let sx = rng.int(0, aw - 1)
            let sy = rng.int(2, max(3, front[sx] - 3))
            p.dot(sx, sy, wcol(WPC.lightSky))
        }
        snowfall(count: aw * ah / 900, from: 4, colors: (WPC.snow, WPC.snow), bigShare: 0.3)
    }

    // MARK: 2. 눈 내리는 밤 동네

    mutating func nightTown() {
        let navy = WPC.navy
        let skyLow = WPC.mix(navy, WPC.sky, 0.38)
        // below the sky: the same color, so gaps between the low roofs show sky
        p.rect(0, 0, aw, fy(0.25), wcol(skyLow))
        sky(from: fy(0.25), stops: [(0, skyLow), (0.5, WPC.mix(navy, WPC.sky, 0.14)), (1, navy)],
            bands: 14)
        // moon, right side, below the calm top
        let mx = fx(0.84), my = fy(0.64)
        p.disc(cx: mx, cy: my, r: 14, wcol(WPC.mix(navy, WPC.sky, 0.3)))
        p.disc(cx: mx, cy: my, r: 9, wcol(WPC.cream))
        p.disc(cx: mx + 4, cy: my + 3, r: 8, wcol(WPC.mix(navy, WPC.sky, 0.3)))
        // back row: flat roofed silhouettes with a few dim windows
        let back = WPC.mix(navy, WPC.sky, 0.22)
        var x = -rng.int(0, 6)
        let baseY = fy(0.12), groundTop = fy(0.10)
        while x < aw {
            let w = rng.int(14, 26), h = rng.int(fy(0.10), fy(0.18))
            // walls reach down to the ground snow (they used to stop at baseY
            // and leave an empty strip between ground and roofs)
            p.rect(x, groundTop, w, baseY + h - groundTop, wcol(back))
            p.rect(x, baseY + h, w, 2, wcol(WPC.mix(back, WPC.snow, 0.3)))   // snow on the flat roof
            for wy in stride(from: baseY + 6, to: baseY + h - 4, by: 7) {
                for wx in stride(from: x + 3, to: x + w - 3, by: 6) where rng.unit() < 0.22 {
                    p.rect(wx, wy, 3, 3, wcol(WPC.mix(back, WPC.lamp, 0.55)))
                }
            }
            x += w - rng.int(0, 2)
        }
        // ground snow (night blue)
        p.rect(0, 0, aw, groundTop, wcol(WPC.mix(WPC.sky, navy, 0.30)))
        p.rect(0, groundTop - 1, aw, 1, wcol(WPC.mix(WPC.lightSky, navy, 0.15)))
        // front row houses with warm windows
        let walls = [WPC.mix(navy, WPC.sky, 0.45), WPC.mix(navy, WPC.pink, 0.40), WPC.mix(navy, WPC.sky, 0.55)]
        let roofSnow = WPC.mix(WPC.snow, WPC.lightSky, 0.25)
        x = fx(0.02)
        var i = 0
        while x < aw - 8 {
            let w = 18 + (i % 3) * 4, h = 14 + (i % 2) * 4
            house(x: x, ground: groundTop - 2, w: w, h: h, wall: walls[i % 3], roof: WPC.mix(navy, WPC.sky, 0.2),
                  window: i % 4 == 3 ? WPC.mix(navy, WPC.sky, 0.25) : WPC.lamp,
                  door: WPC.mix(navy, WPC.sky, 0.1), snow: roofSnow,
                  glow: i % 4 == 3 ? nil : WPC.mix(walls[i % 3], WPC.lamp, 0.35))
            // warm light spilling on the snow under lit windows
            if i % 4 != 3 {
                p.rect(x + 1, groundTop - 4, max(4, w / 4) + 2, 2, wcol(WPC.mix(WPC.mix(WPC.sky, navy, 0.30), WPC.lamp, 0.25)))
            }
            x += w + 6 + rng.int(4, 14)
            i += 1
        }
        // street lamp with a soft halo (left part, away from the dock middle)
        let lx = fx(0.22)
        p.disc(cx: lx, cy: groundTop + 30, r: 11, wcol(WPC.mix(WPC.mix(navy, WPC.sky, 0.4), WPC.lamp, 0.18)))
        p.disc(cx: lx, cy: groundTop + 30, r: 6, wcol(WPC.mix(WPC.mix(navy, WPC.sky, 0.4), WPC.lamp, 0.35)))
        p.rect(lx - 1, groundTop - 3, 2, 31, wcol(navy))
        p.rect(lx - 3, groundTop + 28, 6, 1, wcol(navy))
        p.rect(lx - 2, groundTop + 29, 4, 3, wcol(WPC.lamp))
        p.rect(lx - 3, groundTop + 32, 6, 1, wcol(roofSnow))
        // pool of light on the ground
        p.rect(lx - 10, groundTop - 6, 20, 3, wcol(WPC.mix(WPC.mix(WPC.sky, navy, 0.30), WPC.lamp, 0.22)))
        // Moongge under the lamp, small, lit warm
        p.moongge(left: lx + 5, bottom: groundTop - 6,
                  colors: MoonggeColors(body: wcol(WPC.mix(WPC.lightSky, WPC.lamp, 0.12)),
                                        leg: wcol(WPC.sky), eye: wcol(navy), cheek: wcol(WPC.pink),
                                        outline: wcol(WPC.mix(WPC.sky, navy, 0.25))))
        // footprints across the snow
        for k in 0..<14 {
            let fxp = lx + 30 + k * 7
            guard fxp < aw else { break }
            p.rect(fxp, groundTop / 2 + (k % 2) * 3, 2, 1, wcol(WPC.mix(WPC.sky, navy, 0.45)))
        }
        snowfall(count: aw * ah / 200, from: 2, colors: (WPC.snow, WPC.lightSky), bigShare: 0.25)
    }

    // MARK: 3. 노을 들판 눈사람

    mutating func duskField() {
        let horizon = fy(0.24)
        sky(from: horizon - 3, stops: [(0, WPC.mix(WPC.pink, WPC.cream, 0.45)), (0.22, WPC.pink),
                                       (0.5, WPC.mix(WPC.pink, WPC.lightSky, 0.6)), (1, WPC.mix(WPC.lightSky, WPC.sky, 0.55))],
            bands: 14)
        // low sun sitting on the horizon, left of center
        let sx = fx(0.30)
        p.disc(cx: sx, cy: horizon + 2, r: 13, wcol(WPC.mix(WPC.pink, WPC.cream, 0.55)))
        p.disc(cx: sx, cy: horizon + 2, r: 8, wcol(WPC.cream))
        // distant tree line
        let line = WPC.mix(WPC.sky, WPC.navy, 0.30)
        var x = 0
        while x < aw {
            let r = rng.int(2, 5)
            if rng.unit() < 0.7 { p.disc(cx: x, cy: horizon + rng.int(0, 2), r: r, wcol(line)) }
            x += rng.int(3, 7)
        }
        p.rect(0, horizon - 3, aw, 4, wcol(line))
        // two tall pines standing out of the tree line
        for f in [0.08, 0.86] {
            pine(x: fx(f), ground: horizon - 2, h: 18, body: line, snow: WPC.mix(WPC.snow, WPC.pink, 0.3))
        }
        // field
        p.rect(0, 0, aw, horizon - 2, wcol(WPC.snow))
        // furrow lines catching the pink light, closer = wider apart
        var y = horizon - 5, gap = 2
        while y > 0 {
            let c = wcol(gap % 2 == 0 ? WPC.mix(WPC.snow, WPC.pink, 0.22) : WPC.mix(WPC.snow, WPC.lightSky, 0.45))
            var fxp = (y * 13) % 17
            while fxp < aw {
                if rng.unit() < 0.45 { p.rect(fxp, y, 2 + gap / 2, 1, c) }
                fxp += 12 + gap * 3 + rng.int(0, 8)
            }
            y -= gap
            gap += 1
        }
        // three snowmen standing together, bottom center-right
        let g = fy(0.06)
        let cx = fx(0.62)
        for (dx, r) in [(-26, 8), (0, 12), (22, 7)] {
            // flat shadow to the right (the sun is low on the left)
            let sc = wcol(WPC.mix(WPC.snow, WPC.lightSky, 0.6))
            p.rect(cx + dx - r + 2, g - 1, 2 * r + 6, 2, sc)
            p.rect(cx + dx - r + 4, g - 2, 2 * r + 2, 1, sc)
        }
        p.snowman(cx: cx - 26, bottom: g, radius: 8, decor: Decor(hat: .beanie, scarf: .sky, face: .smile))
        p.snowman(cx: cx, bottom: g, radius: 12, decor: Decor(hat: .bucket, scarf: .pink, face: .basic))
        p.snowman(cx: cx + 22, bottom: g, radius: 7, decor: Decor(hat: .ribbon, scarf: .navy, face: .sleepy))
        // Moongge, small, a step away from them, looking at them
        let mgx = cx - 58
        p.moongge(left: mgx, bottom: g + 1)
        // Moongge's footprints coming in from the left
        for k in 0..<10 {
            let fxp = mgx - 6 - k * 7
            guard fxp > 0 else { break }
            p.rect(fxp, g + 3 + (k % 2) * 3, 2, 1, wcol(WPC.mix(WPC.lightSky, WPC.sky, 0.5)))
        }
        // a few last flakes
        snowfall(count: aw * ah / 1400, from: horizon, colors: (WPC.snow, WPC.snow), bigShare: 0.2)
    }
}
