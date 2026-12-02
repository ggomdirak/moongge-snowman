import CoreGraphics

// The day's mood drawn around Moongge (see DayRules.mood). Moongge itself
// keeps its shape (no arms): dozing shows as closed eyes and floating z's,
// working as a tiny laptop in front of it, off-work as a V sign and hops,
// overtime as frowning brows, then pink cheeks and steam, then a shake.
extension SnowScene {
    func isAngry(_ atLeast: Int) -> Bool {
        if case .angry(let n) = mood { return n >= atLeast }
        return false
    }

    func drawMood(_ p: Painter, left: Int, bottom: Int) {
        let W = shape.w, t = time
        func col(_ x: Int) -> Int { left + (flip ? W - 1 - x : x) }
        switch mood {
        case .sleepy:
            // two z's drifting up from the high side of the head
            for k in 0..<2 {
                let u = (t * 0.5 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                let x = col(15) + Int(u * 6) * (flip ? -1 : 1)
                let y = bottom + shape.height + 1 + Int(u * 10)
                let big = k == 0
                let n = big ? 4 : 3
                p.rect(x, y + n - 1, n, 1, Palette.navy)
                for i in 1..<(n - 1) { p.dot(x + n - 1 - i, y + n - 1 - i, Palette.navy) }
                p.rect(x, y, n, 1, Palette.navy)
            }
        case .working:
            // a tiny laptop seen from behind, keys tapping on both sides
            let lx = left + 3, lw = W - 6
            p.rect(lx - 1, bottom + 2, lw + 2, 1, Palette.navy)          // base
            p.rect(lx, bottom + 3, lw, 4, Palette.navy)                  // lid edge
            p.rect(lx + 1, bottom + 3, lw - 2, 3, Palette.sky)           // lid
            p.dot(lx + lw / 2, bottom + 4, Palette.pink)                 // logo
            let tap = Int(t * 7) % 2
            p.dot(tap == 0 ? lx - 2 : lx + lw + 1, bottom + 4, Palette.navy)
            if Int(t * 3) % 4 == 0 { p.dot(lx + lw + 2, bottom + 6, Palette.sky) }
        case .cheer:
            // a V sign beside Moongge, and sparkles
            let vx = flip ? left - 7 : left + W + 2, vy = bottom + 10
            let rows = ["#...#", "#...#", ".#.#.", ".#.#.", "..#.."]
            for (r, row) in rows.enumerated() {
                for (c, ch) in row.enumerated() where ch == "#" { p.dot(vx + c, vy + 4 - r, Palette.navy) }
            }
            p.rect(vx + 1, vy - 2, 3, 2, Palette.pink)
            if Int(t * 4) % 2 == 0 {
                for (dx, dy) in [(-3, 8), (7, 6)] {
                    p.dot(vx + dx, vy + dy, Palette.sky); p.dot(vx + dx - 1, vy + dy - 1, Palette.sky)
                    p.dot(vx + dx + 1, vy + dy - 1, Palette.sky); p.dot(vx + dx, vy + dy - 2, Palette.sky)
                }
            }
        case .angry(let n):
            // frowning brows over the eyes (inner ends down)
            let y = bottom + shape.legH + (shape.bodyH - 1 - shape.eyeRow) + 2
            for (x, dy) in [(4, 1), (5, 0), (6, 0), (7, -1), (10, -1), (11, 0), (12, 0), (13, 1)] {
                p.dot(col(x), y + dy, Palette.navy)
            }
            if n >= 2 {
                // a little steam from the head
                for k in 0..<2 {
                    let u = (t * 1.2 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                    let x = col(k == 0 ? 10 : 15) + (k == 0 ? -1 : 1) * Int(u * 3)
                    let yy = bottom + shape.height + 1 + Int(u * 6)
                    p.rect(x, yy, 2, 2, Palette.snow)
                    p.dot(x + 1, yy - 1, Palette.sky)
                }
            }
        case .calm, .holiday:
            break
        }
    }
}
