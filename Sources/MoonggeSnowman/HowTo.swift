import CoreGraphics

/// The one-page how-to (메뉴 › 사용법): Moongge holding a card of lines,
/// drawn with the pixel letters. Words live in Config.swift (Texts.howTo*).
enum HowTo {
    static func image(scale: Int) -> CGImage? {
        let lines = Texts.howToLines
        let lineH = PixelFont.size + 6
        let textW = max(PixelFont.width(Texts.howToTitle), lines.map { PixelFont.width($0) }.max() ?? 0)
        let w = textW + 24 + 34
        let h = 16 + lineH + 6 + lines.count * lineH + 12
        guard let c = Bitmap.context(width: w * scale, height: h * scale) else { return nil }
        c.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        let p = Painter(ctx: c)
        p.rect(0, 0, w, h, Palette.lightSky)
        // card
        let cx = 30, cw = w - cx - 6
        p.rect(cx - 1, 5, cw + 2, h - 10, Palette.navy)
        p.rect(cx, 6, cw, h - 12, Palette.cream)
        var y = h - 12 - PixelFont.size
        PixelFont.draw(Texts.howToTitle, x: cx + 8, y: y, color: Palette.navy, in: p)
        y -= 4
        p.rect(cx + 8, y, cw - 16, 1, Palette.sky)
        for (i, l) in lines.enumerated() {
            y -= lineH
            p.rect(cx + 8, y + 5, 3, 3, i % 2 == 0 ? Palette.pink : Palette.sky)
            PixelFont.draw(l, x: cx + 15, y: y, color: Palette.navy, in: p)
        }
        // Moongge beside the card, with a little snow
        p.rect(0, 0, w, 4, Palette.snow)
        p.moongge(left: 6, bottom: 4)
        for (x, yy) in [(4, h - 12), (20, h - 30), (10, h - 50), (22, 40)] { p.flake(x, yy, big: false) }
        return c.makeImage()
    }
}
