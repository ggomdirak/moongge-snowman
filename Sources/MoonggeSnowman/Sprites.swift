import AppKit
import CoreGraphics
import CoreText
import Foundation

/// Art-pixel bitmap helpers.
enum Bitmap {
    static func context(width: Int, height: Int) -> CGContext? {
        let ctx = CGContext(
            data: nil, width: max(1, width), height: max(1, height),
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        ctx?.setAllowsAntialiasing(false)
        ctx?.setShouldAntialias(false)
        ctx?.interpolationQuality = .none
        return ctx
    }

    /// Like `context`, but with no alpha channel: every pixel is opaque
    /// (for desktop pictures, where a transparent pixel shows as black).
    static func opaqueContext(width: Int, height: Int) -> CGContext? {
        let ctx = CGContext(
            data: nil, width: max(1, width), height: max(1, height),
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
        ctx?.setAllowsAntialiasing(false)
        ctx?.setShouldAntialias(false)
        ctx?.interpolationQuality = .none
        return ctx
    }
}

/// How the snowman is dressed. Raw values are what we store in settings.
struct Decor: Equatable {
    enum Hat: String, CaseIterable { case none, beanie, bucket, ribbon }
    enum Scarf: String, CaseIterable { case none, pink, sky, navy }
    enum Face: String, CaseIterable { case basic, smile, sleepy, surprised }
    var hat: Hat = .none
    var scarf: Scarf = .none
    var face: Face = .basic

    static func name(_ h: Hat) -> String {
        switch h { case .none: "없음"; case .beanie: "털모자"; case .bucket: "양동이"; case .ribbon: "리본" }
    }
    static func name(_ s: Scarf) -> String {
        switch s { case .none: "없음"; case .pink: "분홍"; case .sky: "하늘"; case .navy: "남색" }
    }
    static func name(_ f: Face) -> String {
        switch f { case .basic: "방긋"; case .smile: "웃음"; case .sleepy: "졸림"; case .surprised: "놀람" }
    }
}

extension Painter {
    static func headRadius(_ rb: Int) -> Int { max(3, Int((Double(rb) * 0.66).rounded())) }

    static func snowmanHeight(radius rb: Int) -> Int {
        2 * rb - 2 + 2 * headRadius(rb)
    }

    /// A snow ball with outline and shade. While rolling, two sky marks turn
    /// with it so you can see it roll.
    func ball(cx: Int, bottom: Int, r: Int, roll: Double? = nil) {
        guard r > 0 else { return }
        let cy = bottom + r
        disc(cx: cx, cy: cy, r: r + 1, Palette.sky)
        disc(cx: cx, cy: cy, r: r, Palette.snow)
        shade(cx: cx, cy: cy, r: r)
        if let a = roll, r >= 3 {
            for k in [0.0, Double.pi] {
                let x = Double(cx) + cos(a + k) * Double(r) * 0.55
                let y = Double(cy) + sin(a + k) * Double(r) * 0.55
                dot(Int(x.rounded()), Int(y.rounded()), Palette.lightSky)
                dot(Int(x.rounded()) + 1, Int(y.rounded()), Palette.lightSky)
            }
        }
    }

    /// The finished snowman standing on `bottom`, centered at `cx`.
    func snowman(cx: Int, bottom: Int, radius rb: Int, decor: Decor = Decor(), yawn: Bool = false) {
        let rh = Self.headRadius(rb)
        let bodyCy = bottom + rb
        let headBottom = bottom + 2 * rb - 2
        let headCy = headBottom + rh
        ball(cx: cx, bottom: bottom, r: rb)
        ball(cx: cx, bottom: headBottom, r: rh)
        face(cx: cx, headCy: headCy, rh: rh, face: yawn ? .sleepy : decor.face, yawn: yawn)
        // buttons
        let b = rb >= 10 ? 2 : 1
        let n = rb >= 7 ? 3 : 2
        let step = max(b + 1, rb / 3)
        for i in 0..<n { rect(cx - b / 2, bodyCy + rb / 2 - i * step, b, b, Palette.navy) }
        scarf(decor.scarf, cx: cx, neckY: headBottom, rh: rh)
        hat(decor.hat, cx: cx, headTop: headCy + rh, rh: rh)
    }

    private func face(cx: Int, headCy: Int, rh: Int, face: Decor.Face, yawn: Bool) {
        let e = rh >= 7 ? 2 : 1
        let gap = max(1, rh / 3)
        let eyeY = headCy + max(0, rh / 5)
        let lx = cx - gap - e, rx = cx + gap
        switch face {
        case .basic, .surprised:
            rect(lx, eyeY, e, e, Palette.navy)
            rect(rx, eyeY, e, e, Palette.navy)
        case .smile:
            for x in [lx, rx] {
                dot(x - 1, eyeY, Palette.navy)
                rect(x, eyeY + 1, e, 1, Palette.navy)
                dot(x + e, eyeY, Palette.navy)
            }
        case .sleepy:
            rect(lx - (e - 1), eyeY, e + 1, 1, Palette.navy)
            rect(rx, eyeY, e + 1, 1, Palette.navy)
        }
        let cheekY = eyeY - e - (rh >= 6 ? 1 : 0)
        if rh >= 4 {
            rect(lx - e, cheekY, e, 1, Palette.pink)
            rect(rx + e, cheekY, e, 1, Palette.pink)
        }
        if yawn {
            let w = max(2, e + 1), h = max(2, e + 2)
            rect(cx - w / 2 - 1, cheekY - h, w + 2, h + 1, Palette.navy)
            rect(cx - w / 2, cheekY - h + 1, w, h - 1, Palette.pink)
        } else if face == .surprised {
            rect(cx - 1, cheekY - 2, 2, 2, Palette.navy)
        }
    }

    private func scarf(_ s: Decor.Scarf, cx: Int, neckY: Int, rh: Int) {
        let c: CGColor
        switch s {
        case .none: return
        case .pink: c = Palette.pink
        case .sky: c = Palette.sky
        case .navy: c = Palette.navy
        }
        let w = 2 * rh + 1
        rect(cx - w / 2, neckY - 1, w, 3, c)
        rect(cx - w / 2 - 1, neckY, 1, 1, c)
        rect(cx + w / 2 + 1, neckY, 1, 1, c)
        // the tail hangs down on the right
        let tl = max(3, rh / 2 + 2)
        rect(cx + rh / 3, neckY - 1 - tl, 3, tl, c)
        dot(cx + rh / 3 + 1, neckY - 1 - tl, Palette.snow)
    }

    private func hat(_ h: Decor.Hat, cx: Int, headTop: Int, rh: Int) {
        switch h {
        case .none:
            return
        case .beanie:
            // pink knit cap over the top of the head, sky rim, white pompom
            let r = rh + 1
            ctx.saveGState()
            ctx.clip(to: CGRect(x: cx - r - 2, y: headTop - 3, width: 2 * r + 4, height: r + 6))
            disc(cx: cx, cy: headTop - 3, r: r, Palette.pink)
            ctx.restoreGState()
            rect(cx - r, headTop - 4, 2 * r, 2, Palette.sky)
            rect(cx - 1, headTop + r - 3, 3, 3, Palette.sky)
            rect(cx, headTop + r - 2, 1, 1, Palette.snow)
        case .bucket:
            let bw = max(5, rh + 3), tw = max(3, rh)
            let hh = max(4, rh / 2 + 3)
            for i in 0..<hh {
                let w = bw - (bw - tw) * i / max(1, hh - 1)
                rect(cx - w / 2, headTop - 2 + i, w, 1, Palette.sky)
            }
            rect(cx - bw / 2 - 1, headTop - 2, bw + 2, 1, Palette.navy)
            rect(cx - tw / 2, headTop - 2 + hh, tw, 1, Palette.lightSky)
        case .ribbon:
            let x = cx + rh / 2, y = headTop - 1
            rect(x - 3, y - 1, 3, 3, Palette.pink)
            rect(x + 1, y - 1, 3, 3, Palette.pink)
            rect(x, y, 1, 1, Palette.navy)
            dot(x - 3, y + 1, Palette.snow)
        }
    }

    /// Filled pixel circle covering cy-r ..< cy+r.
    func disc(cx: Int, cy: Int, r: Int, _ c: CGColor) {
        guard r > 0 else { return }
        ctx.setFillColor(c)
        for dy in -r..<r {
            let fy = Double(dy) + 0.5
            let half = (Double(r * r) - fy * fy).squareRoot()
            let x0 = Int((Double(cx) - half).rounded())
            let x1 = Int((Double(cx) + half).rounded())
            if x1 > x0 { ctx.fill(CGRect(x: x0, y: cy + dy, width: x1 - x0, height: 1)) }
        }
    }

    /// Light-sky rim on the lower right: inside the disc but outside the
    /// same disc moved one pixel up and left.
    func shade(cx: Int, cy: Int, r: Int) {
        guard r >= 4 else { return }
        ctx.setFillColor(Palette.lightSky)
        func inside(_ x: Int, _ y: Int, _ ox: Int, _ oy: Int) -> Bool {
            let dx = Double(x - ox) + 0.5, dy = Double(y - oy) + 0.5
            return dx * dx + dy * dy <= Double(r * r)
        }
        for y in (cy - r)..<(cy + r) {
            for x in (cx - r)..<(cx + r) where inside(x, y, cx, cy) && !inside(x, y, cx - 1, cy + 1) {
                ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
    }

    /// A snowflake: white with one sky pixel so it shows on light windows.
    func flake(_ x: Int, _ y: Int, big: Bool) {
        if big {
            rect(x + 1, y - 1, 2, 2, Palette.sky)
            rect(x, y, 2, 2, Palette.snow)
        } else {
            dot(x + 1, y - 1, Palette.sky)
            dot(x, y, Palette.snow)
        }
    }

    /// Pixel arrow for the demo's pretend mouse. Tip at (x, y).
    func cursor(tipX x: Int, tipY y: Int) {
        let rows = [
            "o.........",
            "oo........",
            "owo.......",
            "owwo......",
            "owwwo.....",
            "owwwwo....",
            "owwwwwo...",
            "owwwwwwo..",
            "owwwwwwwo.",
            "owwwwoooo.",
            "owwowo....",
            "owo.owo...",
            "oo..owo...",
            "o....owo..",
            ".....oo...",
        ]
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() {
                switch ch {
                case "o": dot(x + c, y - r, Palette.navy)
                case "w": dot(x + c, y - r, Palette.snow)
                default: break
                }
            }
        }
    }
}

/// Speech bubble with pixel text. The tail tip is at (tipX, 0).
/// `name` (a friend's nickname) is drawn before the text with the system
/// font, so any letters people pick (latin, 漢字, emoji) show; our pixel
/// letters only cover Hangul and a few marks. `scale` is image pixels per
/// bubble pixel (sizes below stay in bubble pixels).
struct Bubble {
    let image: CGImage
    let width: Int
    let height: Int
    let tipX: Int

    static let nameFontSize: CGFloat = 12

    static func nameLine(_ name: String) -> CTLine {
        let font = NSFont.systemFont(ofSize: nameFontSize, weight: .semibold)
        let attr = NSAttributedString(string: name, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): Palette.navy,
        ])
        return CTLineCreateWithAttributedString(attr)
    }

    static func make(_ text: String, name: String? = nil, tail hasTail: Bool = true, scale: Int = 1) -> Bubble? {
        let line = name.flatMap { $0.isEmpty ? nil : nameLine($0) }
        let nameW = line.map { Int(ceil(CTLineGetTypographicBounds($0, nil, nil, nil))) } ?? 0
        let gap = line == nil || text.isEmpty ? 0 : PixelFont.spaceAdvance
        let tw = PixelFont.width(text)
        let w = nameW + gap + tw + 12
        let tail = 3
        let bodyH = PixelFont.size + 8
        let h = bodyH + tail
        let k = max(1, scale)
        guard let ctx = Bitmap.context(width: w * k, height: h * k) else { return nil }
        ctx.scaleBy(x: CGFloat(k), y: CGFloat(k))
        let p = Painter(ctx: ctx)
        let y0 = tail
        // navy frame with cut corners, cream inside
        p.rect(1, y0, w - 2, bodyH, Palette.navy)
        p.rect(0, y0 + 1, w, bodyH - 2, Palette.navy)
        p.rect(1, y0 + 1, w - 2, bodyH - 2, Palette.cream)
        let c = w / 2
        if hasTail {
            p.rect(c - 1, y0, 3, 1, Palette.cream)
            p.rect(c - 1, y0 - 1, 3, 1, Palette.navy)
            p.dot(c, y0 - 1, Palette.cream)
            p.dot(c, y0 - 2, Palette.navy)
            p.dot(c, y0 - 3, Palette.navy)
        }
        if let line {
            ctx.saveGState()
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.textPosition = CGPoint(x: 6, y: y0 + 6)
            CTLineDraw(line, ctx)
            ctx.restoreGState()
        }
        PixelFont.draw(text, x: 6 + nameW + gap, y: y0 + 4, color: Palette.navy, in: p)
        guard let img = ctx.makeImage() else { return nil }
        return Bubble(image: img, width: w, height: h, tipX: c)
    }
}

extension Bubble {
    /// Where a bubble goes for a speaker whose head top is at `tip` (art px).
    /// Above the head if there is room under `topLimit`, else beside the head
    /// (then it is drawn without a tail). Units of the result: output pixels
    /// (`art` per art px, `px` per bubble pixel).
    static func frame(tip: (x: Double, y: Double), width w: Int, height h: Int, tipX: Int,
                      art: Double, px: Double, canvasWidth: Double, topLimit: Double) -> (CGRect, Bool) {
        let bw = Double(w) * px, bh = Double(h) * px
        var x = tip.x * art - Double(tipX) * px
        x = min(max(art, x), canvasWidth - bw - art)
        let y = tip.y * art
        if y + bh <= topLimit { return (CGRect(x: x, y: y, width: bw, height: bh), true) }
        let midY = (tip.y - 11) * art - bh / 2
        let right = (tip.x + 11) * art, left = (tip.x - 11) * art - bw
        if right + bw <= canvasWidth - art { return (CGRect(x: right, y: midY, width: bw, height: bh), false) }
        if left >= art { return (CGRect(x: left, y: midY, width: bw, height: bh), false) }
        // no room on either side: under the feet
        let under = (tip.y - 2 - 18 - 3) * art - bh
        return (CGRect(x: x, y: under, width: bw, height: bh), false)
    }
}
