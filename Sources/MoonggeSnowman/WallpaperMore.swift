import CoreGraphics
import Foundation

// Seven more winter pictures (v1.2), same rules as Wallpaper.swift: pixel art,
// our five colors + snow white, one season point color (WPC.lamp, warm light),
// calm top quarter and middle, the things to look at in the bottom part,
// Moongge small and a little hidden. No real brands, no sign letters.

extension WPArt {
    // MARK: small pieces

    /// A 1 px line from a to b.
    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: UInt32, thick: Int = 1) {
        let n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in 0...n {
            let x = x0 + (x1 - x0) * i / n, y = y0 + (y1 - y0) * i / n
            p.rect(x, y, thick, thick, wcol(c))
        }
    }

    /// Rows from `bottom` up, each row from l(row) to r(row).
    func shape(bottom: Int, rows: Int, _ c: UInt32, _ span: (Int) -> (Int, Int)) {
        for r in 0..<rows {
            let (l, rr) = span(r)
            if rr > l { p.rect(l, bottom + r, rr - l, 1, wcol(c)) }
        }
    }

    func flat(_ y: Int, _ h: Int, _ c: UInt32) { p.rect(0, y, aw, h, wcol(c)) }

    /// Window with panes, lit or dark.
    func window(_ x: Int, _ y: Int, _ w: Int, _ h: Int, lit: Bool, frame: UInt32, dark: UInt32) {
        p.rect(x - 1, y - 1, w + 2, h + 2, wcol(frame))
        p.rect(x, y, w, h, wcol(lit ? WPC.lamp : dark))
        p.rect(x + w / 2, y, 1, h, wcol(frame))
        p.rect(x, y + h / 2, w, 1, wcol(frame))
    }

    // MARK: 4. 눈 오는 출근길 정류장

    mutating func busStop() {
        let ground = fy(0.20)
        sky(from: ground, stops: [(0, WPC.mix(WPC.cream, WPC.pink, 0.25)), (0.3, WPC.mix(WPC.cream, WPC.lightSky, 0.6)),
                                  (1, WPC.mix(WPC.lightSky, WPC.sky, 0.6))])
        // far apartment blocks, pale, with snowy roofs
        let far = WPC.mix(WPC.lightSky, WPC.sky, 0.45)
        var x = -rng.int(0, 8)
        while x < aw {
            let w = rng.int(22, 36), h = rng.int(fy(0.14), fy(0.26))
            p.rect(x, ground, w, h, wcol(far))
            p.rect(x, ground + h, w, 2, wcol(WPC.snow))
            for wy in stride(from: ground + 6, to: ground + h - 3, by: 6) {
                for wx in stride(from: x + 3, to: x + w - 3, by: 5) {
                    p.rect(wx, wy, 2, 2, wcol(rng.unit() < 0.12 ? WPC.mix(far, WPC.lamp, 0.6) : WPC.mix(far, WPC.navy, 0.12)))
                }
            }
            x += w + rng.int(2, 8)
        }
        // road and sidewalk
        let road = fy(0.09)
        p.rect(0, 0, aw, road, wcol(WPC.mix(WPC.sky, WPC.navy, 0.18)))
        for k in stride(from: 4, to: aw, by: 22) { p.rect(k, road / 2, 10, 1, wcol(WPC.lightSky)) }     // lane marks
        for k in 0..<aw where (k * 7) % 11 < 3 { p.dot(k, road - 2, wcol(WPC.mix(WPC.sky, WPC.snow, 0.5))) } // tire snow
        p.rect(0, road, aw, ground - road, wcol(WPC.snow))
        p.rect(0, road, aw, 1, wcol(WPC.lightSky))
        // the shelter (right of center)
        let sx = fx(0.58), sw = 64, sh = 34, sb = road + 3
        let post = WPC.mix(WPC.navy, WPC.sky, 0.25)
        p.rect(sx + 2, sb + 4, sw - 4, sh - 6, wcol(WPC.mix(WPC.lightSky, WPC.snow, 0.35)))   // back glass
        for gx in stride(from: sx + 2 + 20, to: sx + sw - 4, by: 20) { p.rect(gx, sb + 4, 1, sh - 6, wcol(post)) }
        p.rect(sx, sb, 2, sh, wcol(post)); p.rect(sx + sw - 2, sb, 2, sh, wcol(post))
        p.rect(sx - 4, sb + sh, sw + 8, 3, wcol(post))
        p.rect(sx - 4, sb + sh + 3, sw + 8, 3, wcol(WPC.snow))                                  // snow on the roof
        p.rect(sx - 2, sb + sh + 6, sw + 4, 1, wcol(WPC.snow))
        p.rect(sx + 8, sb + 9, sw - 16, 2, wcol(WPC.mix(WPC.pink, WPC.navy, 0.2)))               // bench
        p.rect(sx + 10, sb + 3, 2, 6, wcol(post)); p.rect(sx + sw - 12, sb + 3, 2, 6, wcol(post))
        // the stop sign: a pole and a blank round plate (no letters)
        let px = sx + sw + 12
        p.rect(px, sb, 2, 44, wcol(post))
        p.disc(cx: px + 1, cy: sb + 46, r: 6, wcol(WPC.sky))
        p.disc(cx: px + 1, cy: sb + 46, r: 4, wcol(WPC.snow))
        p.rect(px - 4, sb + 52, 10, 1, wcol(WPC.snow))
        // Moongge sits on the bench, waiting
        p.moongge(left: sx + 24, bottom: sb + 11)
        // a bus coming from the left, headlights on (the season light)
        let bx = fx(0.10), bw = 58, bh = 22, bb = road / 2 - 2
        p.rect(bx, bb + 3, bw, bh, wcol(WPC.mix(WPC.sky, WPC.snow, 0.2)))
        p.rect(bx, bb + 3 + bh, bw, 2, wcol(WPC.snow))
        for wx in stride(from: bx + 4, to: bx + bw - 10, by: 10) { p.rect(wx, bb + 14, 7, 7, wcol(WPC.mix(WPC.navy, WPC.sky, 0.35))) }
        p.rect(bx + bw - 8, bb + 10, 6, 11, wcol(WPC.mix(WPC.navy, WPC.sky, 0.35)))
        p.rect(bx, bb + 8, bw, 1, wcol(WPC.pink))
        p.rect(bx + bw - 2, bb + 5, 3, 3, wcol(WPC.lamp))
        p.rect(bx + bw + 1, bb + 4, 10, 5, wcol(WPC.mix(WPC.mix(WPC.sky, WPC.navy, 0.18), WPC.lamp, 0.35)))
        for wx in [bx + 10, bx + bw - 14] { p.disc(cx: wx, cy: bb + 3, r: 3, wcol(WPC.navy)) }
        // footprints to the stop
        for k in 0..<12 { p.rect(sx - 8 - k * 7, road + 4 + (k % 2) * 3, 2, 1, wcol(WPC.lightSky)) }
        snowfall(count: aw * ah / 260, from: 2, colors: (WPC.snow, WPC.snow), bigShare: 0.3)
    }

    // MARK: 5. 사무실 창밖 눈

    mutating func officeWindow() {
        let wall = WPC.mix(WPC.cream, WPC.lightSky, 0.25)
        p.rect(0, 0, aw, ah, wcol(wall))
        // the big window: outside is a snowy evening city
        let wx = fx(0.05), ww = aw - 2 * fx(0.05), wy = fy(0.18), wh = ah - wy - fy(0.05)
        let navy = WPC.navy
        // outside sky
        for r in 0..<wh {
            let t = Double(r) / Double(wh)
            p.rect(wx, wy + r, ww, 1, wcol(WPC.mix(WPC.mix(navy, WPC.sky, 0.45), navy, t)))
        }
        // buildings across the street, with lit windows
        var x = wx - rng.int(0, 6)
        while x < wx + ww {
            let w = rng.int(26, 48), h = rng.int(wh / 4, wh / 2)
            let c = WPC.mix(navy, WPC.sky, Double(rng.int(18, 30)) / 100)
            p.rect(max(wx, x), wy, min(w, wx + ww - max(wx, x)), h, wcol(c))
            p.rect(max(wx, x), wy + h, min(w, wx + ww - max(wx, x)), 1, wcol(WPC.mix(c, WPC.snow, 0.5)))
            for yy in stride(from: wy + 4, to: wy + h - 3, by: 6) {
                for xx in stride(from: x + 3, to: x + w - 3, by: 6) where xx > wx && xx < wx + ww - 3 {
                    p.rect(xx, yy, 3, 3, wcol(rng.unit() < 0.35 ? WPC.mix(c, WPC.lamp, 0.7) : WPC.mix(c, navy, 0.3)))
                }
            }
            x += w + rng.int(3, 10)
        }
        // snow outside (only inside the glass)
        for _ in 0..<(ww * wh / 70) {
            let fxp = rng.int(wx, wx + ww - 2), fyp = rng.int(wy, wy + wh - 2)
            if Double(fyp) > Double(ah) * 0.78 && rng.unit() > 0.2 { continue }
            p.rect(fxp, fyp, rng.unit() < 0.25 ? 2 : 1, rng.unit() < 0.25 ? 2 : 1, wcol(WPC.snow))
        }
        // window frame and mullions
        let frame = WPC.mix(WPC.cream, WPC.sky, 0.35)
        p.rect(wx - 4, wy - 4, ww + 8, 4, wcol(frame))
        p.rect(wx - 4, wy + wh, ww + 8, 4, wcol(frame))
        p.rect(wx - 4, wy, 4, wh, wcol(frame)); p.rect(wx + ww, wy, 4, wh, wcol(frame))
        for k in 1..<3 { p.rect(wx + ww * k / 3 - 1, wy, 3, wh, wcol(frame)) }
        // snow piled in the bottom corners of each pane, outside
        for k in 0..<3 {
            let l = wx + ww * k / 3 + 2, r = wx + ww * (k + 1) / 3 - 2
            shape(bottom: wy, rows: 4, WPC.snow) { row in (l, l + 12 - row * 3) }
            shape(bottom: wy, rows: 4, WPC.snow) { row in (r - 12 + row * 3, r) }
            p.rect(l, wy, r - l, 1, wcol(WPC.snow))
        }
        // sill, and on it a plant, a mug and Moongge
        p.rect(wx - 8, wy - 7, ww + 16, 4, wcol(WPC.mix(WPC.cream, WPC.navy, 0.08)))
        p.rect(wx - 8, wy - 8, ww + 16, 1, wcol(WPC.mix(WPC.cream, WPC.navy, 0.2)))
        let sill = wy - 3
        let plant = fx(0.20)
        p.rect(plant, sill, 12, 9, wcol(WPC.pink))
        p.rect(plant - 1, sill + 9, 14, 2, wcol(WPC.mix(WPC.pink, WPC.navy, 0.15)))
        for (dx, h) in [(2, 10), (5, 15), (8, 12), (10, 8)] { p.rect(plant + dx, sill + 11, 2, h, wcol(WPC.mix(WPC.sky, WPC.navy, 0.45))) }
        let mug = fx(0.72)
        p.rect(mug, sill, 10, 11, wcol(WPC.snow))
        p.rect(mug + 10, sill + 3, 3, 1, wcol(WPC.snow)); p.rect(mug + 12, sill + 3, 1, 5, wcol(WPC.snow)); p.rect(mug + 10, sill + 7, 3, 1, wcol(WPC.snow))
        p.rect(mug + 1, sill + 10, 8, 1, wcol(WPC.mix(WPC.navy, WPC.pink, 0.4)))
        for k in 0..<3 { p.rect(mug + 2 + k * 3, sill + 13 + (k % 2) * 2, 1, 3, wcol(WPC.mix(wall, WPC.navy, 0.15))) }
        p.moongge(left: mug - 26, bottom: sill)
        // the desk under the window, a calm band
        p.rect(0, 0, aw, fy(0.07), wcol(WPC.mix(WPC.sky, WPC.navy, 0.2)))
        p.rect(0, fy(0.07), aw, 1, wcol(WPC.mix(WPC.sky, WPC.navy, 0.35)))
    }

    // MARK: 6. 퇴근길 포장마차 불빛

    mutating func foodCart() {
        let navy = WPC.navy
        let ground = fy(0.16)
        sky(from: ground, stops: [(0, WPC.mix(WPC.pink, navy, 0.35)), (0.25, WPC.mix(navy, WPC.pink, 0.25)), (1, navy)])
        // buildings behind, dark with a few lights
        var x = -rng.int(0, 10)
        while x < aw {
            let w = rng.int(20, 40), h = rng.int(fy(0.14), fy(0.30))
            let c = WPC.mix(navy, WPC.sky, 0.16)
            p.rect(x, ground, w, h, wcol(c))
            p.rect(x, ground + h, w, 2, wcol(WPC.mix(c, WPC.snow, 0.35)))
            for wy in stride(from: ground + 6, to: ground + h - 3, by: 7) {
                for wx in stride(from: x + 3, to: x + w - 3, by: 6) where rng.unit() < 0.15 {
                    p.rect(wx, wy, 3, 3, wcol(WPC.mix(c, WPC.lamp, 0.5)))
                }
            }
            x += w + rng.int(0, 4)
        }
        // snowy street
        p.rect(0, 0, aw, ground, wcol(WPC.mix(WPC.sky, navy, 0.32)))
        p.rect(0, ground - 1, aw, 1, wcol(WPC.mix(WPC.lightSky, navy, 0.2)))
        // the tent: a pink tarp lit from inside
        let tx = fx(0.52), tw = 92, th = 38, tb = fy(0.06)
        let glow = WPC.mix(WPC.pink, WPC.lamp, 0.55)
        // light on the snow in front
        p.rect(tx - 16, tb - 6, tw + 32, 6, wcol(WPC.mix(WPC.mix(WPC.sky, navy, 0.32), WPC.lamp, 0.25)))
        p.rect(tx - 8, tb - 9, tw + 16, 3, wcol(WPC.mix(WPC.mix(WPC.sky, navy, 0.32), WPC.lamp, 0.15)))
        p.rect(tx, tb, tw, th, wcol(glow))
        // clear plastic flaps: a few seams
        for k in stride(from: tx + 14, to: tx + tw - 4, by: 16) { p.rect(k, tb, 1, th, wcol(WPC.mix(glow, WPC.pink, 0.6))) }
        // inside: a counter, a pot with steam, two people-shaped silhouettes? no, just stools and a lamp
        p.rect(tx + 6, tb + 10, tw - 12, 3, wcol(WPC.mix(WPC.pink, navy, 0.45)))
        p.rect(tx + 34, tb + 13, 16, 7, wcol(WPC.mix(navy, WPC.sky, 0.3)))
        for k in 0..<3 { p.rect(tx + 37 + k * 5, tb + 22 + (k % 2) * 3, 2, 4, wcol(WPC.mix(glow, WPC.snow, 0.6))) }
        p.rect(tx + tw / 2, tb + th - 9, 1, 6, wcol(navy))
        p.disc(cx: tx + tw / 2, cy: tb + th - 11, r: 2, wcol(WPC.lamp))
        // roof: tarp with snow
        shape(bottom: tb + th, rows: 8, WPC.pink) { r in (tx - 6 + r, tx + tw + 6 - r) }
        shape(bottom: tb + th + 5, rows: 4, WPC.snow) { r in (tx - 1 + r, tx + tw + 1 - r) }
        p.rect(tx - 6, tb + th, tw + 12, 1, wcol(WPC.mix(WPC.pink, navy, 0.3)))
        // stools outside
        for k in 0..<2 {
            let sx = tx + 10 + k * (tw - 30)
            p.rect(sx, tb + 5, 8, 2, wcol(WPC.mix(WPC.pink, navy, 0.2)))
            p.rect(sx + 1, tb, 1, 5, wcol(navy)); p.rect(sx + 6, tb, 1, 5, wcol(navy))
        }
        // Moongge by the entrance, cheeks warm
        p.moongge(left: tx - 26, bottom: tb - 2,
                  colors: MoonggeColors(body: wcol(WPC.mix(WPC.lightSky, WPC.lamp, 0.15)), leg: wcol(WPC.sky),
                                        eye: wcol(navy), cheek: wcol(WPC.pink), outline: wcol(WPC.mix(WPC.sky, navy, 0.25))))
        // a street lamp far left
        let lx = fx(0.16)
        p.disc(cx: lx, cy: ground + 30, r: 9, wcol(WPC.mix(WPC.mix(navy, WPC.sky, 0.3), WPC.lamp, 0.2)))
        p.rect(lx - 1, ground - 4, 2, 32, wcol(WPC.mix(navy, WPC.sky, 0.1)))
        p.rect(lx - 2, ground + 28, 4, 3, wcol(WPC.lamp))
        snowfall(count: aw * ah / 240, from: 2, colors: (WPC.snow, WPC.lightSky), bigShare: 0.25)
    }

    // MARK: 7. 눈 덮인 한옥 골목

    /// A hanok roof: tiles with upturned ends and snow on top.
    func hanokRoof(x: Int, y: Int, w: Int, tile: UInt32) {
        let h = 8
        for r in 0..<h {
            let inset = r * 2
            p.rect(x + inset, y + r, w - 2 * inset, 1, wcol(r % 2 == 0 ? tile : WPC.mix(tile, WPC.navy, 0.2)))
        }
        // upturned eaves
        p.rect(x - 3, y + 1, 3, 1, wcol(tile)); p.rect(x - 4, y + 2, 2, 1, wcol(tile))
        p.rect(x + w, y + 1, 3, 1, wcol(tile)); p.rect(x + w + 2, y + 2, 2, 1, wcol(tile))
        // snow: thick on top, thin on the slopes
        p.rect(x + 2 * (h - 1) - 2, y + h, w - 4 * (h - 1) + 4, 3, wcol(WPC.snow))
        for r in stride(from: 1, to: h, by: 2) { p.rect(x + r * 2 + 1, y + r + 1, w - 4 * r - 2, 1, wcol(WPC.snow)) }
        p.rect(x - 4, y + 3, 4, 1, wcol(WPC.snow)); p.rect(x + w, y + 3, 4, 1, wcol(WPC.snow))
    }

    mutating func hanokAlley() {
        let ground = fy(0.14)
        sky(from: ground, stops: [(0, WPC.mix(WPC.cream, WPC.lightSky, 0.4)), (0.4, WPC.lightSky), (1, WPC.mix(WPC.lightSky, WPC.sky, 0.6))])
        // far hill with pines
        let far = hill(base: Double(fy(0.30)), amp: Double(fy(0.04)), len: Double(aw) / 6, phase: 1.2,
                       fill: WPC.mix(WPC.lightSky, WPC.sky, 0.4), rim: WPC.snow)
        var px = rng.int(4, 14)
        while px < aw { pine(x: px, ground: far[min(aw - 1, px)] - 3, h: rng.int(8, 13), body: WPC.mix(WPC.sky, WPC.navy, 0.25), snow: WPC.snow); px += rng.int(10, 24) }
        // houses behind the wall
        let tile = WPC.mix(WPC.navy, WPC.sky, 0.25)
        let wallTop = fy(0.14) + 22
        var hx = fx(0.04)
        var i = 0
        while hx < aw - 40 {
            let w = 60 + (i % 2) * 16, h = 20
            let base = wallTop - 6
            p.rect(hx, base, w, h, wcol(WPC.cream))
            for k in stride(from: hx, through: hx + w, by: 12) { p.rect(k, base, 2, h, wcol(WPC.mix(WPC.pink, WPC.navy, 0.45))) }  // posts
            // lattice doors, one lit
            for k in 0..<(w / 12) where k % 2 == 1 {
                let lx = hx + k * 12 + 3, lit = (i + k) % 5 == 1
                p.rect(lx, base + 4, 8, 12, wcol(lit ? WPC.lamp : WPC.mix(WPC.cream, WPC.sky, 0.25)))
                for g in stride(from: lx + 2, to: lx + 8, by: 3) { p.rect(g, base + 4, 1, 12, wcol(WPC.mix(WPC.pink, WPC.navy, 0.45))) }
                for g in stride(from: base + 7, to: base + 16, by: 3) { p.rect(lx, g, 8, 1, wcol(WPC.mix(WPC.pink, WPC.navy, 0.45))) }
            }
            hanokRoof(x: hx - 6, y: base + h, w: w + 12, tile: tile)
            hx += w + 26 + rng.int(0, 16)
            i += 1
        }
        // the stone wall along the alley, with a tiled cap
        let stone = WPC.mix(WPC.cream, WPC.sky, 0.3)
        p.rect(0, ground, aw, wallTop - ground, wcol(stone))
        var sx = 0, row = 0
        for y in stride(from: ground + 1, to: wallTop - 1, by: 5) {
            sx = row % 2 == 0 ? 0 : 6
            while sx < aw { p.rect(sx, y, 10, 4, wcol(WPC.mix(stone, WPC.snow, 0.3))); sx += 12 }
            row += 1
        }
        p.rect(0, wallTop, aw, 3, wcol(tile))
        p.rect(0, wallTop + 3, aw, 3, wcol(WPC.snow))
        for k in stride(from: 0, to: aw, by: 4) { p.dot(k, wallTop, wcol(WPC.mix(tile, WPC.navy, 0.3))) }
        // the alley: snow with footprints
        p.rect(0, 0, aw, ground, wcol(WPC.snow))
        p.rect(0, ground - 1, aw, 1, wcol(WPC.lightSky))
        for k in 0..<30 { p.rect(fx(0.15) + k * 9, ground / 2 + (k % 2) * 4 - 2, 2, 1, wcol(WPC.lightSky)) }
        // Moongge peeking over the wall, only the top half showing
        let mx = fx(0.63)
        p.moongge(left: mx, bottom: wallTop - 2)
        p.rect(mx - 2, wallTop - 4, 24, 10, wcol(tile))
        p.rect(mx - 2, wallTop, 24, 3, wcol(tile))
        p.rect(mx - 2, wallTop + 3, 24, 1, wcol(WPC.snow))
        p.rect(0, ground, aw, wallTop - ground, wcol(stone))   // wall in front of its legs
        row = 0
        for y in stride(from: ground + 1, to: wallTop - 1, by: 5) {
            sx = row % 2 == 0 ? 0 : 6
            while sx < aw { p.rect(sx, y, 10, 4, wcol(WPC.mix(stone, WPC.snow, 0.3))); sx += 12 }
            row += 1
        }
        p.rect(0, wallTop, mx - 2, 3, wcol(tile)); p.rect(mx + 22, wallTop, aw, 3, wcol(tile))
        p.rect(0, wallTop + 3, mx - 2, 3, wcol(WPC.snow)); p.rect(mx + 22, wallTop + 3, aw, 3, wcol(WPC.snow))
        p.rect(mx - 2, wallTop, 24, 2, wcol(tile))
        snowfall(count: aw * ah / 500, from: 2, colors: (WPC.snow, WPC.snow), bigShare: 0.3)
    }

    // MARK: 8. 겨울 바다

    mutating func winterSea() {
        let horizon = fy(0.30)
        sky(from: horizon, stops: [(0, WPC.mix(WPC.cream, WPC.lightSky, 0.5)), (0.4, WPC.lightSky), (1, WPC.mix(WPC.lightSky, WPC.sky, 0.65))])
        // pale sun low on the left
        p.disc(cx: fx(0.24), cy: horizon + 16, r: 12, wcol(WPC.mix(WPC.lightSky, WPC.cream, 0.6)))
        p.disc(cx: fx(0.24), cy: horizon + 16, r: 7, wcol(WPC.cream))
        // the sea: bands getting lighter toward the shore, white wave dashes
        let shore = fy(0.13)
        for y in shore..<horizon {
            let t = Double(y - shore) / Double(max(1, horizon - shore))
            p.rect(0, y, aw, 1, wcol(WPC.mix(WPC.sky, WPC.mix(WPC.navy, WPC.sky, 0.55), t)))
        }
        p.rect(fx(0.24) - 14, horizon - 1, 28, 1, wcol(WPC.cream))
        for y in stride(from: shore + 2, to: horizon - 1, by: 3) {
            var x = rng.int(0, 20)
            let gap = 18 + (y - shore)
            while x < aw { p.rect(x, y, rng.int(3, 7), 1, wcol(WPC.mix(WPC.lightSky, WPC.snow, 0.5))); x += gap + rng.int(0, 20) }
        }
        // foam line and the snowy beach
        for x in 0..<aw { p.rect(x, shore - 1, 1, 2 + (x / 7 % 3 == 0 ? 1 : 0), wcol(WPC.snow)) }
        p.rect(0, 0, aw, shore - 1, wcol(WPC.mix(WPC.snow, WPC.cream, 0.4)))
        for _ in 0..<(aw / 3) { p.dot(rng.int(0, aw - 1), rng.int(1, shore - 3), wcol(WPC.lightSky)) }
        // rocks on the right with snow caps
        for (rx, rr) in [(fx(0.80), 10), (fx(0.86), 7), (fx(0.75), 5)] {
            p.disc(cx: rx, cy: shore - 2, r: rr, wcol(WPC.mix(WPC.navy, WPC.sky, 0.4)))
            p.rect(rx - rr + 2, shore - 2 + rr - 2, 2 * rr - 4, 2, wcol(WPC.snow))
        }
        // a small lighthouse on a far point, its lamp lit
        let lx = fx(0.90), lb = horizon - 2
        p.rect(lx - 18, lb - 1, 34, 4, wcol(WPC.mix(WPC.navy, WPC.sky, 0.45)))
        p.rect(lx - 18, lb + 3, 34, 1, wcol(WPC.snow))
        shape(bottom: lb + 3, rows: 22, WPC.snow) { r in (lx - 4 + r / 8, lx + 4 - r / 8) }
        for k in [6, 14] { p.rect(lx - 3, lb + 3 + k, 7, 3, wcol(WPC.pink)) }
        p.rect(lx - 3, lb + 25, 7, 3, wcol(WPC.lamp))
        p.rect(lx - 4, lb + 28, 9, 2, wcol(WPC.navy))
        p.rect(lx + 4, lb + 26, 10, 1, wcol(WPC.mix(WPC.lightSky, WPC.lamp, 0.5)))
        // two gulls in the middle sky (small)
        for (gx, gy) in [(fx(0.55), fy(0.46)), (fx(0.60), fy(0.50))] {
            p.dot(gx - 2, gy, wcol(WPC.navy)); p.dot(gx - 1, gy + 1, wcol(WPC.navy)); p.dot(gx, gy, wcol(WPC.navy))
            p.dot(gx + 1, gy + 1, wcol(WPC.navy)); p.dot(gx + 2, gy, wcol(WPC.navy))
        }
        // Moongge on the beach looking at the sea, and its footprints
        let mx = fx(0.40)
        p.moongge(left: mx, bottom: fy(0.05))
        for k in 0..<9 { p.rect(mx - 6 - k * 7, fy(0.05) + 2 + (k % 2) * 3, 2, 1, wcol(WPC.lightSky)) }
        snowfall(count: aw * ah / 800, from: 2, colors: (WPC.snow, WPC.snow), bigShare: 0.25)
    }

    // MARK: 9. 밤 스키장 리프트

    mutating func skiLift() {
        let navy = WPC.navy
        sky(from: 0, stops: [(0, WPC.mix(navy, WPC.sky, 0.35)), (0.4, WPC.mix(navy, WPC.sky, 0.12)), (1, navy)])
        // stars in the middle band only
        for _ in 0..<(aw / 4) {
            let y = rng.int(fy(0.40), fy(0.72))
            p.dot(rng.int(0, aw - 1), y, wcol(WPC.mix(navy, WPC.cream, rng.range(0.4, 0.9))))
        }
        // far ridge
        hill(base: Double(fy(0.30)), amp: Double(fy(0.05)), len: Double(aw) / 5, phase: 0.4,
             fill: WPC.mix(navy, WPC.sky, 0.28), rim: WPC.mix(navy, WPC.snow, 0.45))
        // the slope: rising from bottom-left to the right
        let s0 = fy(0.06), rise = Double(fy(0.34)), W = Double(aw)
        let slope: (Int) -> Int = { x in s0 + Int(Double(x) * rise / W) }
        let lit = WPC.mix(WPC.snow, WPC.lightSky, 0.3)
        for x in 0..<aw { p.rect(x, 0, 1, slope(x), wcol(lit)) }
        // light pools on the run, warm
        for k in 0..<6 {
            let x = fx(0.08) + k * aw / 6
            let y = slope(x)
            p.rect(x - 1, y, 2, 16, wcol(WPC.mix(navy, WPC.sky, 0.2)))
            p.rect(x - 2, y + 16, 4, 2, wcol(WPC.lamp))
            p.rect(x - 8, y - 5, 16, 3, wcol(WPC.mix(lit, WPC.lamp, 0.3)))
        }
        // pine trees along the lower edge of the run
        var px = 4
        while px < aw - 4 {
            pine(x: px, ground: max(2, slope(px) - 22), h: rng.int(12, 18), body: WPC.mix(navy, WPC.sky, 0.3), snow: WPC.snow)
            px += rng.int(14, 26)
        }
        // the lift: a cable on towers, and chairs
        let c0 = (x: fx(0.02), y: fy(0.12) + 30), c1 = (x: aw, y: fy(0.46) + 30)
        func cableY(_ x: Int) -> Int { c0.y + (c1.y - c0.y) * (x - c0.x) / max(1, c1.x - c0.x) }
        for tx in [fx(0.18), fx(0.50), fx(0.82)] {
            let top = cableY(tx)
            p.rect(tx - 1, slope(tx) - 2, 3, top - slope(tx) + 4, wcol(WPC.mix(navy, WPC.sky, 0.45)))
            p.rect(tx - 5, top + 1, 11, 2, wcol(WPC.mix(navy, WPC.sky, 0.45)))
            p.rect(tx - 5, top + 3, 11, 1, wcol(WPC.snow))
        }
        line(c0.x, c0.y, c1.x, c1.y, WPC.mix(navy, WPC.sky, 0.55))
        for (i, cx) in stride(from: fx(0.07), to: aw - 6, by: aw / 7).enumerated() {
            let cy = cableY(cx)
            p.rect(cx, cy - 12, 1, 12, wcol(WPC.mix(navy, WPC.sky, 0.55)))
            p.rect(cx - 5, cy - 14, 11, 2, wcol(WPC.pink))
            p.rect(cx + 4, cy - 14, 2, 6, wcol(WPC.pink))
            p.rect(cx - 5, cy - 12, 11, 1, wcol(WPC.snow))
            if i == 2 {
                // Moongge riding one of the chairs (between towers)
                p.moongge(left: cx - 9, bottom: cy - 11)
                p.rect(cx - 5, cy - 14, 11, 2, wcol(WPC.pink))
                p.rect(cx + 4, cy - 14, 2, 8, wcol(WPC.pink))
            }
        }
        snowfall(count: aw * ah / 400, from: 2, colors: (WPC.snow, WPC.lightSky), bigShare: 0.2)
    }

    // MARK: 10. 코코아 창가

    mutating func cocoaWindow() {
        let navy = WPC.navy
        let wall = WPC.mix(WPC.cream, WPC.pink, 0.18)
        p.rect(0, 0, aw, ah, wcol(wall))
        // window onto a snowy night
        let wx = fx(0.22), ww = aw - 2 * fx(0.22), wy = fy(0.24), wh = ah - wy - fy(0.06)
        for r in 0..<wh {
            let t = Double(r) / Double(wh)
            p.rect(wx, wy + r, ww, 1, wcol(WPC.mix(WPC.mix(navy, WPC.sky, 0.4), navy, t)))
        }
        // a snowy hill and one far house with a lit window outside
        for x in wx..<(wx + ww) {
            let h = Int(10 + 6 * sin(Double(x) / 30) + 3 * sin(Double(x) / 11))
            p.rect(x, wy, 1, h, wcol(WPC.mix(WPC.lightSky, navy, 0.2)))
        }
        let hx = wx + ww * 2 / 3
        p.rect(hx, wy + 12, 14, 9, wcol(WPC.mix(navy, WPC.sky, 0.35)))
        shape(bottom: wy + 21, rows: 6, WPC.snow) { r in (hx - 2 + r, hx + 16 - r) }
        p.rect(hx + 3, wy + 14, 3, 3, wcol(WPC.lamp))
        for _ in 0..<(ww * wh / 60) {
            let x = rng.int(wx, wx + ww - 2), y = rng.int(wy, wy + wh - 2)
            p.rect(x, y, rng.unit() < 0.3 ? 2 : 1, rng.unit() < 0.3 ? 2 : 1, wcol(WPC.snow))
        }
        // frame
        let frame = WPC.mix(WPC.cream, WPC.navy, 0.12)
        p.rect(wx - 4, wy - 4, ww + 8, 4, wcol(frame)); p.rect(wx - 4, wy + wh, ww + 8, 4, wcol(frame))
        p.rect(wx - 4, wy, 4, wh, wcol(frame)); p.rect(wx + ww, wy, 4, wh, wcol(frame))
        p.rect(wx + ww / 2 - 1, wy, 3, wh, wcol(frame)); p.rect(wx, wy + wh / 2, ww, 2, wcol(frame))
        // curtains, pink, gathered at the sides
        for side in [0, 1] {
            let cx = side == 0 ? wx - 16 : wx + ww + 4
            p.rect(cx, wy - 6, 14, wh + 12, wcol(WPC.pink))
            for k in stride(from: 3, to: 14, by: 4) { p.rect(cx + k, wy - 6, 1, wh + 12, wcol(WPC.mix(WPC.pink, navy, 0.15))) }
            p.rect(cx - 1, wy + wh / 3, 16, 3, wcol(WPC.mix(WPC.pink, navy, 0.3)))
        }
        // the table in front, a calm band
        let table = fy(0.14)
        p.rect(0, 0, aw, table, wcol(WPC.mix(WPC.sky, navy, 0.25)))
        p.rect(0, table, aw, 2, wcol(WPC.mix(WPC.sky, navy, 0.4)))
        // the cocoa mug, Moongge printed on it, steam, marshmallows
        let mx = fx(0.40), mw = 40, mh = 34, mb = table - 4
        p.rect(mx - 4, mb - 1, mw + 8, 3, wcol(WPC.snow))                     // saucer
        p.rect(mx, mb + 2, mw, mh, wcol(WPC.cream))
        p.rect(mx + mw - 2, mb + 2, 2, mh, wcol(WPC.mix(WPC.cream, navy, 0.1)))
        p.rect(mx, mb + mh - 4, mw, 2, wcol(WPC.pink))
        p.rect(mx + mw, mb + 12, 6, 2, wcol(WPC.cream)); p.rect(mx + mw + 5, mb + 12, 2, 14, wcol(WPC.cream))
        p.rect(mx + mw, mb + 24, 6, 2, wcol(WPC.cream))
        p.rect(mx + 2, mb + mh + 1, mw - 4, 2, wcol(WPC.mix(WPC.pink, navy, 0.55)))   // cocoa
        for k in 0..<3 { p.rect(mx + 6 + k * 11, mb + mh + 2, 5, 3, wcol(WPC.snow)) }   // marshmallows
        p.moongge(left: mx + 11, bottom: mb + 7)                                          // the print
        for k in 0..<3 {
            let sx = mx + 8 + k * 11
            for j in 0..<4 { p.rect(sx + (j % 2), mb + mh + 6 + j * 3, 2, 2, wcol(WPC.mix(wall, WPC.snow, 0.7))) }
        }
        // a small warm candle on the right: the season light
        let cx = fx(0.70)
        p.rect(cx, table, 6, 10, wcol(WPC.snow))
        p.rect(cx + 2, table + 10, 2, 2, wcol(navy))
        p.rect(cx + 2, table + 12, 2, 3, wcol(WPC.lamp))
        p.disc(cx: cx + 3, cy: table + 13, r: 6, wcol(WPC.mix(wall, WPC.lamp, 0.25)))
        p.rect(cx + 2, table + 12, 2, 3, wcol(WPC.lamp))
    }
}
