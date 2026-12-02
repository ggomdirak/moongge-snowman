import CoreGraphics
import Foundation

/// "오늘의 눈사람" card: a 1:1 picture with the tag on top, today's snowman
/// in the middle, and Moongge with "꼼디락 #1" at the bottom left (the brand
/// card frame). Drawn on a 270 x 270 grid, then enlarged by a whole number.
enum Card {
    static let grid = 270

    static func make(unit: Int = 4, decor: Decor, level: Int, seconds: Int, date: Date = Date()) -> CGImage? {
        let n = grid
        guard let ctx = Bitmap.context(width: n, height: n) else { return nil }
        let p = Painter(ctx: ctx)
        p.rect(0, 0, n, n, Palette.cream)
        p.rect(0, 0, n, 2, Palette.sky)
        p.rect(0, n - 2, n, 2, Palette.sky)
        p.rect(0, 0, 2, n, Palette.sky)
        p.rect(n - 2, 0, 2, n, Palette.sky)

        // tag pill, top left
        let tag = Texts.cardTag
        let tw = PixelFont.digitsWidth(tag, scale: 2)
        let ty = n - 14 - 16
        p.rect(15, ty, tw + 10, 16, Palette.navy)
        p.rect(14, ty + 1, tw + 12, 14, Palette.navy)
        PixelFont.drawDigits(tag, x: 20, y: ty + 3, scale: 2, color: Palette.cream, in: p)

        // date, top right
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let ds = String(format: "%04d.%02d.%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        let dw = PixelFont.digitsWidth(ds, scale: 2)
        PixelFont.drawDigits(ds, x: n - 16 - dw, y: ty + 3, scale: 2, color: Palette.navy, in: p)

        // title
        let title = Texts.cardTitle
        PixelFont.draw(title, x: (n - PixelFont.width(title)) / 2, y: 206, color: Palette.navy, in: p)

        // snowman on a snow bank, drawn at 2x so sizes compare between days
        let rb = Tuning.snowmanRadius(level: level, maxRadius: 18)
        let sw = 2 * rb + 24, sh = Painter.snowmanHeight(radius: rb) + 16
        if let sc = Bitmap.context(width: sw, height: sh) {
            Painter(ctx: sc).snowman(cx: sw / 2, bottom: 2, radius: rb, decor: decor)
            if let img = sc.makeImage() {
                p.rect(34, 66, n - 68, 10, Palette.snow)
                p.rect(34, 76, n - 68, 1, Palette.sky)
                p.rect(33, 66, 1, 10, Palette.sky)
                p.rect(n - 34, 66, 1, 10, Palette.sky)
                ctx.draw(img, in: CGRect(x: n / 2 - sw, y: 70, width: sw * 2, height: sh * 2))
            }
        }

        // time together
        let t = Texts.cardTime(seconds)
        PixelFont.draw(t, x: (n - PixelFont.width(t)) / 2, y: 44, color: Palette.navy, in: p)

        // bottom left: Moongge and the series number
        p.moongge(left: 14, bottom: 10)
        PixelFont.draw(Texts.cardBrand, x: 38, y: 13, color: Palette.navy, in: p)

        guard let small = ctx.makeImage(), let out = Bitmap.context(width: n * unit, height: n * unit) else { return nil }
        out.interpolationQuality = .none
        out.draw(small, in: CGRect(x: 0, y: 0, width: n * unit, height: n * unit))
        return out.makeImage()
    }
}
