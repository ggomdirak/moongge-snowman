import CoreGraphics
import Foundation
import ImageIO

/// Developer options that draw without any window (see Reel.swift for
/// --render-demo):
///   --render-card <file.png>       a sample card
///   --render-icon <dir.iconset>    app icon pictures
///   --render-shot <countdown|ball|moved> --out <file.png>
///                                  a still of the off-work countdown, the day
///                                  snowball rolling bigger, or the snowman
///                                  after it was dragged (made-up desk, 2x)
enum Offscreen {
    static func writePNG(_ image: CGImage, to url: URL) -> Bool {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest)
    }

    static func renderCard(to path: String) -> Int32 {
        guard let img = Card.make(unit: 4, decor: Decor(hat: .beanie, scarf: .sky, face: .smile), level: 2,
                                  seconds: 4 * 3600 + 30 * 60) else { return 1 }
        return writePNG(img, to: URL(fileURLWithPath: path)) ? 0 : 1
    }

    /// A plain cream desk with two empty windows, so you can see the snow
    /// piles on the floor only, never on windows.
    static func drawDesk(_ p: Painter, _ aw: Int, _ ah: Int, _ ground: Int) {
        p.rect(0, 0, aw, ground, Palette.lightSky)
        p.rect(0, ground - 1, aw, 1, Palette.sky)
        func window(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
            p.rect(x - 1, y - 1, w + 2, h + 2, Palette.sky)
            p.rect(x, y, w, h, Palette.snow)
            p.rect(x, y + h - 6, w, 6, Palette.lightSky)
            p.rect(x + 3, y + h - 4, 2, 2, Palette.pink)
            p.rect(x + 7, y + h - 4, 2, 2, Palette.sky)
            for i in 0..<4 { p.rect(x + 5, y + h - 14 - i * 6, w - 10 - (i % 2) * 14, 2, Palette.lightSky) }
        }
        window(Int(Double(aw) * 0.08), Int(Double(ah) * 0.42), Int(Double(aw) * 0.55), Int(Double(ah) * 0.22))
        window(Int(Double(aw) * 0.38), Int(Double(ah) * 0.2), Int(Double(aw) * 0.5), Int(Double(ah) * 0.18))
    }

    // MARK: - Shots of the new features

    static func renderShot(_ kind: String, to path: String) -> Int32 {
        let aw = 220, ah = 124, ground = 6, top = ah - 6
        let S = 2 * Tuning.artPoint                 // a Retina screen: 2 pixels per point
        let bp = Int((2 * Tuning.countdownPx).rounded())
        let scene = SnowScene(width: aw, height: ah, ground: ground, top: top, seed: 11)
        scene.settle(aw * 5)
        for _ in 0..<240 { scene.step(dt: 1 / 30, cursor: nil) }
        // Moongge put down in the middle, so its bubble has room above
        func placeMoongge(_ x: Double, _ y: Double) {
            scene.beginDrag()
            scene.drag(toX: x, bottom: y)
            scene.endDrag()
        }
        var cursor: (Int, Int)?
        var trail: (from: Int, to: Int)?
        let full = Tuning.snowmanRadius(level: 3, maxRadius: scene.maxSnowmanRadius)
        switch kind {
        case "countdown":
            // 3 h on, 3 h 18 min left, cursor on Moongge
            let left = 3 * 3600 + 18 * 60, on = 3 * 3600
            placeMoongge(Double(aw) * 0.36, Double(ah) * 0.5)
            scene.countdownText = Texts.countdown(left)
            scene.hovering = true
            scene.setDayBall(radius: Tuning.dayBallRadius(secondsOn: on, secondsLeft: left, maxRadius: scene.maxSnowmanRadius))
            cursor = (Int(scene.mx) + 3, scene.moonggeBottom + 6)
        case "ball":
            // 5 h 40 min on, 40 min left (last hour: the bubble stays up), the
            // ball has just grown a pixel and is rolling into place
            let left = 40 * 60, on = 5 * 3600 + 40 * 60
            placeMoongge(Double(aw) * 0.3, Double(ah) * 0.55)
            scene.countdownText = Texts.countdown(left)
            scene.countdownPinned = true
            let r = Tuning.dayBallRadius(secondsOn: on, secondsLeft: left, maxRadius: scene.maxSnowmanRadius)
            scene.setDayBall(radius: r - 1)
            scene.setDayBall(radius: r)
            for _ in 0..<18 { scene.step(dt: 1 / 30, cursor: nil) }
        case "moved":
            // after off-work: the snowman dragged from its spot to the left
            scene.decor = Decor(hat: .beanie, scarf: .pink, face: .smile)
            scene.buildSnowman(radius: full, greet: false, animate: false)
            let from = scene.snowman?.x ?? aw * 7 / 10
            scene.beginSnowmanDrag()
            scene.dragSnowman(toX: Double(aw) * 0.28)
            scene.endSnowmanDrag()
            let to = scene.snowman?.x ?? from
            trail = (from, to)
            placeMoongge(Double(aw) * 0.62, Double(ah) * 0.62)
            cursor = (to + 2, ground + full + 2)
        default:
            print("usage: --render-shot <countdown|ball|moved> --out <file.png>")
            return 2
        }
        guard let art = Bitmap.context(width: aw, height: ah) else { return 1 }
        let p = Painter(ctx: art)
        p.rect(0, 0, aw, ah, Palette.cream)
        drawDesk(p, aw, ah, ground)
        scene.render(p)
        if let t = trail {
            // dotted arrow over the snow: from the old spot to the new one
            let y = ground + 10
            let lo = min(t.from, t.to + full + 4), hi = max(t.from, t.to + full + 4)
            for x in stride(from: lo, through: hi, by: 4) { p.rect(x, y, 2, 1, Palette.navy) }
            p.rect(lo, y - 1, 1, 3, Palette.navy)
            p.rect(lo + 1, y - 2, 1, 5, Palette.navy)
            p.rect(t.from, y - 2, 1, 5, Palette.navy)
        }
        if let c = cursor { p.cursor(tipX: c.0, tipY: c.1) }
        guard let img = art.makeImage(), let out = Bitmap.context(width: aw * S, height: ah * S) else { return 1 }
        out.interpolationQuality = .none
        out.draw(img, in: CGRect(x: 0, y: 0, width: aw * S, height: ah * S))
        var said: (tip: (x: Double, y: Double), text: String, px: Int)?
        if let tip = scene.bubbleTip { said = (tip, scene.talkText, Int((2 * Tuning.talkPx).rounded())) }
        else if let tip = scene.countdownTip, let t = scene.countdownText { said = (tip, t, bp) }
        if let said, let b0 = Bubble.make(said.text, scale: said.px) {
            let (rect, tail) = Bubble.frame(tip: said.tip, width: b0.width, height: b0.height, tipX: b0.tipX,
                                            art: Double(S), px: Double(said.px), canvasWidth: Double(aw * S),
                                            topLimit: Double(top * S))
            let b = tail ? b0 : (Bubble.make(said.text, tail: false, scale: said.px) ?? b0)
            out.draw(b.image, in: rect)
        }
        guard let final = out.makeImage() else { return 1 }
        return writePNG(final, to: URL(fileURLWithPath: path)) ? 0 : 1
    }

    // MARK: - Icon

    static func renderIcon(outDir: String) -> Int32 {
        let dir = URL(fileURLWithPath: outDir, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let n = 32
        guard let art = Bitmap.context(width: n, height: n) else { return 1 }
        let p = Painter(ctx: art)
        // rounded cream tile with a sky rim
        p.rect(3, 1, n - 6, n - 2, Palette.sky)
        p.rect(1, 3, n - 2, n - 6, Palette.sky)
        p.rect(2, 2, n - 4, n - 4, Palette.sky)
        p.rect(3, 2, n - 6, n - 4, Palette.cream)
        p.rect(2, 3, n - 4, n - 6, Palette.cream)
        // snow bank on the bottom
        p.rect(3, 2, n - 6, 5, Palette.snow)
        p.rect(2, 3, n - 4, 4, Palette.snow)
        p.rect(2, 7, n - 4, 1, Palette.sky)
        // flakes
        for (x, y) in [(5, 25), (25, 23), (6, 14), (26, 13), (17, 28)] { p.flake(x, y, big: false) }
        p.moongge(left: 7, bottom: 8)
        guard let img = art.makeImage() else { return 1 }
        let sizes: [(String, Int)] = [
            ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
            ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
            ("icon_512x512", 512), ("icon_512x512@2x", 1024),
        ]
        for (name, s) in sizes {
            guard let c = Bitmap.context(width: s, height: s) else { return 1 }
            c.interpolationQuality = s < n ? .medium : .none
            c.draw(img, in: CGRect(x: 0, y: 0, width: s, height: s))
            guard let out = c.makeImage(), writePNG(out, to: dir.appendingPathComponent(name + ".png")) else { return 1 }
        }
        return 0
    }
}
