import CoreGraphics
import Foundation
import ImageIO

// Art for snowmen *you made* (v1.1 "놀기"): balls stacked in any order,
// dressed with MadeDecor and posed with MadePose. Same outline and shade as
// the off-work snowman (Painter.ball), our five colors and white only.
// Units: art pixels, y-up. A ball of radius r covers columns cx-r ..< cx+r.

extension Painter {
    /// 놀이 눈사람. radii는 아래→위 공 반지름(2개 또는 3개; 1개면 눈덩이 하나).
    /// 위 공의 바닥은 아래 공 꼭대기에서 2px 겹침. 아래 공이 위 공보다 작아도 됨.
    func madeSnowman(cx: Int, bottom: Int, radii: [Int], decor: MadeDecor, pose: MadePose) {
        let rs = radii.map { max(1, $0) }
        guard let last = rs.last else { return }
        if rs.count == 1 {
            ball(cx: cx, bottom: bottom, r: last)
            return
        }
        // where each ball sits; the balls above the bottom one move with
        // breathing (down 1) and swaying (sideways)
        var bottoms: [Int] = []
        var xs: [Int] = []
        var b = bottom
        for (i, r) in rs.enumerated() {
            if i == 0 {
                bottoms.append(b); xs.append(cx)
            } else {
                bottoms.append(b - pose.breath); xs.append(cx + pose.sway)
            }
            b += 2 * r - 2
        }
        let n = rs.count
        let head = n - 1, torso = n - 2
        let rh = rs[head], rt = rs[torso]
        let hx = xs[head], headBottom = bottoms[head]
        let headCy = headBottom + rh
        let headTop = headCy + rh

        // body: balls up to the torso, then arms (behind the head), then head
        for i in 0..<head { ball(cx: xs[i], bottom: bottoms[i], r: rs[i]) }
        madeButtons(decor.buttons, cx: xs[torso], cy: bottoms[torso] + rt, r: rt)
        if decor.arms == .twig {
            madeArms(cx: xs[torso], cy: bottoms[torso] + rt, r: rt, gloves: decor.gloves, pose: pose)
        }
        ball(cx: hx, bottom: headBottom, r: rh)
        madeScarf(decor.scarf, cx: hx, neckY: headBottom, rh: rh, rBelow: rt, floor: bottom)
        madeFace(decor.face, cx: hx, headCy: headCy, rh: rh, pose: pose)
        madeHat(decor.hat, cx: hx, headCy: headCy, headTop: headTop, rh: rh)
    }

    /// 맨 위(모자 포함) 높이, 말풍선 꼬리 위치용. `bottom`에서 위로 몇 px인지.
    static func madeHeight(radii: [Int], decor: MadeDecor) -> Int {
        let rs = radii.map { max(1, $0) }
        guard let rh = rs.last else { return 0 }
        var headBottom = 0
        for r in rs.dropLast() { headBottom += 2 * r - 2 }
        let headTop = headBottom + 2 * rh
        let extra = rs.count >= 2 ? hatExtra(decor.hat, rh: rh) : 0
        return headTop + max(1, extra)
    }

    // MARK: - Sizes shared by drawing and madeHeight

    /// How deep a hat sits into the head.
    fileprivate static func hatInset(_ rh: Int) -> Int { rh >= 6 ? 3 : (rh >= 4 ? 2 : 1) }

    /// Pixels a hat reaches above `headTop` (top edge, exclusive).
    fileprivate static func hatExtra(_ h: MadeDecor.Hat, rh: Int) -> Int {
        switch h {
        case .none: return 1
        case .beanie:
            let r = rh + 1, d = hatInset(rh)
            return r - d + (rh <= 3 ? 2 : 3)
        case .bucket:
            return bucketHeight(rh) - 1
        case .ribbon:
            return 1
        case .santa:
            let s = santa(rh)
            return max(s.coneTop, s.pomTop)
        case .earmuffs:
            return 2
        case .topHat:
            let t = topHat(rh)
            return -t.inset + t.brimH + t.crownH
        }
    }

    fileprivate static func bucketHeight(_ rh: Int) -> Int { max(4, rh / 2 + 3) }

    fileprivate struct SantaSize {
        var bandW: Int, bandH: Int, y0: Int, coneH: Int, lean: Int, pom: Int
        /// relative to headTop
        var coneTop: Int { y0 + 1 + bandH + coneH }
        var pomX: Int { lean + 1 }
        var pomY: Int { coneTop - pom }
        var pomTop: Int { pomY + pom + 1 }
    }

    fileprivate static func santa(_ rh: Int) -> SantaSize {
        let d = hatInset(rh)
        return SantaSize(bandW: 2 * rh + 2, bandH: rh >= 6 ? 2 : 1, y0: -d - 1,
                         coneH: max(3, rh + 1), lean: max(1, rh * 2 / 3), pom: rh >= 6 ? 3 : 2)
    }

    fileprivate struct TopHatSize { var inset: Int, brimW: Int, brimH: Int, crownW: Int, crownH: Int, band: Int }

    fileprivate static func topHat(_ rh: Int) -> TopHatSize {
        let cw = max(4, ((rh + 3) / 2) * 2)
        return TopHatSize(inset: rh >= 4 ? 2 : 1, brimW: cw + (rh >= 6 ? 6 : 4), brimH: rh >= 8 ? 2 : 1,
                          crownW: cw, crownH: max(3, rh * 3 / 4 + 2), band: rh >= 5 ? 2 : 1)
    }

    // MARK: - Parts

    private func madeButtons(_ k: MadeDecor.Buttons, cx: Int, cy: Int, r: Int) {
        let c: CGColor
        switch k {
        case .none: return
        case .navy: c = Palette.navy
        case .pink: c = Palette.pink
        case .sky: c = Palette.sky
        }
        let s = r >= 10 ? 2 : 1
        let count = r >= 7 ? 3 : (r >= 4 ? 2 : 1)
        let step = max(s + 1, r / 3)
        let top = r >= 4 ? cy + r / 2 - (r < 6 ? 1 : 0) : cy - 1
        for i in 0..<count {
            let x = s == 2 ? cx - 1 : cx
            rect(x, top - i * step, s, s, c)
            // a light rim on pastel buttons so they read on white snow
            if k != .navy && s == 2 { dot(x + 1, top - i * step, Palette.navy) }
        }
    }

    /// Twig arms out of the torso. Navy sticks with a small fork, or a mitten
    /// at the end. The posed arm (wave / throw) is the right one, the left
    /// one when facing left.
    private func madeArms(cx: Int, cy: Int, r: Int, gloves: MadeDecor.Gloves, pose: MadePose) {
        let rest = 25.0
        var posed = rest
        if let t = pose.throwArm {
            posed = 100 - 130 * min(1, max(0, t))
        } else if let w = pose.wave {
            posed = 50 + 18 * sin(2 * Double.pi * w)
        }
        drawArm(cx: cx, cy: cy, r: r, angle: posed, mirror: pose.facingLeft, gloves: gloves)
        drawArm(cx: cx, cy: cy, r: r, angle: rest, mirror: !pose.facingLeft, gloves: gloves)
    }

    /// One arm drawn as the right arm, flipped about `cx` when `mirror`.
    private func drawArm(cx: Int, cy: Int, r: Int, angle deg: Double, mirror: Bool, gloves: MadeDecor.Gloves) {
        func put(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: CGColor) {
            rect(mirror ? 2 * cx - x - w : x, y, w, h, c)
        }
        let a = deg * Double.pi / 180
        let sa = 30.0 * Double.pi / 180
        // shoulder just inside the ball's edge
        let sx = Double(cx) + Double(r) * cos(sa) - 0.5
        let sy = Double(cy) + Double(r) * sin(sa) * 0.6
        let len = Double(max(3, Int((Double(r) * 0.8).rounded()) + 2))
        let tx = sx + cos(a) * len, ty = sy + sin(a) * len
        let thick = r >= 11
        func stick(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) {
            let steps = max(1, Int(max(abs(x1 - x0), abs(y1 - y0)).rounded(.up)))
            for i in 0...steps {
                let t = Double(i) / Double(steps)
                let x = Int((x0 + (x1 - x0) * t).rounded(.down))
                let y = Int((y0 + (y1 - y0) * t).rounded(.down))
                put(x, y, 1, thick ? 2 : 1, Palette.navy)
            }
        }
        stick(sx, sy, tx, ty)
        // a small fork two thirds out
        let fl = max(1.0, len * 0.35)
        let fx = sx + cos(a) * len * 0.6, fy = sy + sin(a) * len * 0.6
        let fa = a + 0.8
        if len >= 4 { stick(fx, fy, fx + cos(fa) * fl, fy + sin(fa) * fl) }

        let gx = Int(tx.rounded(.down)), gy = Int(ty.rounded(.down))
        let gc: CGColor
        switch gloves {
        case .none:
            // two twig fingers at the end
            if len >= 5 {
                let f1 = a + 0.6, f2 = a - 0.6
                put(Int((tx + cos(f1)).rounded(.down)), Int((ty + sin(f1)).rounded(.down)), 1, 1, Palette.navy)
                put(Int((tx + cos(f2)).rounded(.down)), Int((ty + sin(f2)).rounded(.down)), 1, 1, Palette.navy)
            }
            return
        case .pink: gc = Palette.pink
        case .sky: gc = Palette.sky
        case .navy: gc = Palette.navy
        }
        // mitten: rounded block with a thumb on the upper inner side
        let s = r >= 10 ? 4 : (r >= 4 ? 3 : 2)
        let x0 = gx - s / 2, y0 = gy - s / 2
        if s >= 3 {
            put(x0, y0 + 1, s, s - 1, gc)
            put(x0 + 1, y0, s - 2, 1, gc)
            put(x0 + 1, y0 + s, s - 2, 1, gc)
            put(x0 - 1, y0 + s - 2, 1, 2, gc)            // thumb
            // cuff toward the wrist (bottom row) in white, edged so it shows
            put(x0 + 1, y0, s - 2, 1, Palette.snow)
            if gloves != .navy { put(x0 + s - 1, y0 + 1, 1, 1, Palette.navy) }
        } else {
            put(x0, y0, 2, 2, gc)
            put(x0 - 1, y0 + 1, 1, 1, gc)
        }
    }

    private func madeScarf(_ s: MadeDecor.Scarf, cx: Int, neckY: Int, rh: Int, rBelow: Int, floor: Int) {
        let c: CGColor
        switch s {
        case .none: return
        case .pink, .stripe: c = Palette.pink
        case .sky: c = Palette.sky
        case .navy: c = Palette.navy
        }
        let striped = s == .stripe
        // as wide as the narrower of the two balls at the neck (a big head on
        // a small ball gets a short scarf, not a collar in the air)
        let rn = max(2, min(rh, max(3, rBelow)))
        let h = rh >= 5 ? 3 : 2
        let x0 = cx - rn
        let w = 2 * rn
        let y0 = neckY - 1
        rect(x0, y0, w, h, c)
        rect(x0 - 1, y0 + 1, 1, 1, c)
        rect(x0 + w, y0 + 1, 1, 1, c)
        if striped {
            for x in stride(from: x0 + 2, to: x0 + w, by: 3) { rect(x, y0, 1, h, Palette.navy) }
        }
        // the tail hangs down on the right
        let tw = rh >= 5 ? 3 : 2
        var tl = max(2, rh / 2 + 2)
        tl = max(1, min(tl, y0 - floor - 1))
        let tx = cx + max(1, rn / 3)
        rect(tx, y0 - tl, tw, tl, c)
        if striped {
            for y in stride(from: y0 - 2, to: y0 - tl, by: -3) { rect(tx, y, tw, 1, Palette.navy) }
        }
        if tl >= 3 { dot(tx + tw / 2, y0 - tl, Palette.snow) }
    }

    private func madeFace(_ f: MadeDecor.Face, cx: Int, headCy: Int, rh: Int, pose: MadePose) {
        let navy = Palette.navy
        let e = rh >= 7 ? 2 : 1
        let gap = max(1, rh / 3)
        let eyeY = headCy + max(0, rh / 5)
        let lx0 = cx - gap - e, rx0 = cx + gap
        let look = max(-1, min(1, pose.look))
        let lx = lx0 + look, rx = rx0 + look
        let cheekY = eyeY - e - (rh >= 6 ? 1 : 0)
        let mt = cheekY - 1            // top row of the mouth

        func open(_ x: Int) { rect(x, eyeY, e, e, navy) }
        func closed(_ x: Int, left: Bool) {
            rect(left ? x - (e - 1) : x, eyeY, e + 1, 1, navy)
        }
        func happy(_ x: Int, left: Bool) {           // ^ shaped eye
            if rh <= 4 {
                dot(x, eyeY + 1, navy)
                dot(left ? x - 1 : x + 1, eyeY, navy)
            } else {
                dot(x - 1, eyeY, navy)
                rect(x, eyeY + 1, e, 1, navy)
                dot(x + e, eyeY, navy)
            }
        }

        // eyes
        if pose.blink || f == .sleepy {
            closed(lx, left: true); closed(rx, left: false)
        } else {
            switch f {
            case .smile:
                happy(lx, left: true); happy(rx, left: false)
            case .wink:
                open(lx); happy(rx, left: false)
            case .surprised where rh >= 9:
                rect(lx, eyeY, e, e + 1, navy); rect(rx, eyeY, e, e + 1, navy)
            default:
                open(lx); open(rx)
            }
        }
        // cheeks
        if rh >= 4 {
            let cw = f == .grin || f == .smile ? e + 1 : e
            rect(lx0 - cw, cheekY, cw, 1, Palette.pink)
            rect(rx0 + e, cheekY, cw, 1, Palette.pink)
        }
        // mouth
        func smallSmile() {
            if rh >= 11 {
                dot(cx - 3, mt, navy); dot(cx + 2, mt, navy); rect(cx - 2, mt - 1, 4, 1, navy)
            } else if rh >= 6 {
                dot(cx - 2, mt, navy); dot(cx + 1, mt, navy); rect(cx - 1, mt - 1, 2, 1, navy)
            } else {
                rect(cx - 1, mt, 2, 1, navy)
            }
        }
        if pose.mouthOpen {
            if rh >= 8 {
                rect(cx - 2, mt - 2, 4, 3, navy)
                rect(cx - 1, mt - 2, 2, 1, Palette.pink)
            } else if rh >= 4 {
                rect(cx - 1, mt - 1, 2, 2, navy)
            } else {
                rect(cx - 1, mt, 2, 1, navy)
            }
            return
        }
        switch f {
        case .basic, .sleepy:
            break
        case .smile:
            if rh >= 5 { smallSmile() }
        case .wink:
            smallSmile()
        case .surprised:
            if rh >= 8 { rect(cx - 1, mt - 2, 2, 3, navy) }
            else if rh >= 4 { rect(cx - 1, mt - 1, 2, 2, navy) }
            else { rect(cx - 1, mt, 2, 1, navy) }
        case .grin:
            if rh >= 7 {
                let w = rh >= 11 ? 8 : 6
                let x0 = cx - w / 2
                rect(x0, mt, w, 1, navy)
                rect(x0 + 1, mt - 1, w - 2, 1, navy)
                rect(x0 + 2, mt - 1, w - 4, 1, Palette.pink)
                rect(x0 + 2, mt - 2, w - 4, 1, navy)
            } else if rh >= 4 {
                rect(cx - 2, mt, 4, 1, navy)
                rect(cx - 1, mt - 1, 2, 1, navy)
            } else {
                rect(cx - 2, mt, 4, 1, navy)
            }
        }
    }

    private func madeHat(_ h: MadeDecor.Hat, cx: Int, headCy: Int, headTop: Int, rh: Int) {
        switch h {
        case .none:
            return

        case .beanie:
            // 꼼디락 털모자: pink knit cap, sky rim, sky pompom with a white heart
            let r = rh + 1, d = Self.hatInset(rh)
            let base = headTop - d
            ctx.saveGState()
            ctx.clip(to: CGRect(x: cx - r - 2, y: base, width: 2 * r + 4, height: r + 6))
            disc(cx: cx, cy: base, r: r, Palette.pink)
            ctx.restoreGState()
            rect(cx - r, base - 1, 2 * r, 2, Palette.sky)
            if rh >= 8 {
                // knit ribs on the rim
                for x in stride(from: cx - r + 1, to: cx + r, by: 3) { dot(x, base, Palette.lightSky) }
            }
            if rh <= 3 {
                rect(cx - 1, base + r, 2, 2, Palette.sky)
            } else {
                rect(cx - 1, base + r, 3, 3, Palette.sky)
                dot(cx, base + r + 1, Palette.snow)
            }

        case .bucket:
            let bw = max(5, rh + 3), tw = max(3, rh)
            let hh = Self.bucketHeight(rh)
            for i in 0..<hh {
                let w = bw - (bw - tw) * i / max(1, hh - 1)
                rect(cx - w / 2, headTop - 2 + i, w, 1, Palette.sky)
            }
            rect(cx - bw / 2 - 1, headTop - 2, bw + 2, 1, Palette.navy)
            rect(cx - tw / 2, headTop - 2 + hh, tw, 1, Palette.lightSky)
            if rh >= 6 { rect(cx - bw / 2 + 1, headTop, 1, max(1, hh - 3), Palette.lightSky) }

        case .ribbon:
            let x = cx + rh / 2, y = headTop - 1
            if rh <= 3 {
                rect(x - 2, y, 2, 2, Palette.pink)
                rect(x + 1, y, 2, 2, Palette.pink)
                dot(x, y, Palette.navy)
            } else {
                rect(x - 3, y - 1, 3, 3, Palette.pink)
                rect(x + 1, y - 1, 3, 3, Palette.pink)
                rect(x, y, 1, 1, Palette.navy)
                dot(x - 3, y + 1, Palette.snow)
            }

        case .santa:
            // our colors: pink cone leaning right, white fur band, white pompom
            let s = Self.santa(rh)
            let y0 = headTop + s.y0
            let bx = cx - s.bandW / 2
            let yb = y0 + 1 + s.bandH
            let w0 = s.bandW - 2
            for i in 0..<s.coneH {
                let t = s.coneH > 1 ? Double(i) / Double(s.coneH - 1) : 1
                let w = max(1, Int((Double(w0) * (1 - t) + 2 * t).rounded()))
                let c = Double(cx) + Double(s.lean) * t * t
                rect(Int((c - Double(w) / 2).rounded()), yb + i, w, 1, Palette.pink)
            }
            // fur band with a sky edge underneath and at the ends
            rect(bx - 1, y0, s.bandW + 2, s.bandH + 1, Palette.sky)
            rect(bx, y0 + 1, s.bandW, s.bandH, Palette.snow)
            rect(bx - 1, y0 + 1, 1, s.bandH, Palette.sky)
            rect(bx + s.bandW, y0 + 1, 1, s.bandH, Palette.sky)
            // pompom flopped on the tip
            let px = cx + s.pomX, py = headTop + s.pomY
            rect(px - 1, py, s.pom + 2, s.pom, Palette.sky)
            rect(px, py - 1, s.pom, s.pom + 2, Palette.sky)
            rect(px, py, s.pom, s.pom, Palette.snow)

        case .earmuffs:
            // 뭉게 귀마개: navy band over the head, a little Moongge cloud on each ear
            ctx.setFillColor(Palette.navy)
            let ro = Double(rh + 2), ri = Double(rh + 1)
            for y in (headCy + rh / 3)..<(headCy + rh + 2) {
                for x in (cx - rh - 2)..<(cx + rh + 2) {
                    let dx = Double(x - cx) + 0.5, dy = Double(y - headCy) + 0.5
                    let d2 = dx * dx + dy * dy
                    if d2 <= ro * ro && d2 > ri * ri { ctx.fill(CGRect(x: x, y: y, width: 1, height: 1)) }
                }
            }
            let shape: [String]
            if rh <= 4 {
                shape = [".#", "##", "##"]
            } else if rh <= 9 {
                shape = ["..##", "####", "####", ".##."]
            } else {
                shape = ["...##.", ".#####", "######", "######", ".####."]
            }
            let sw = shape[0].count, sh = shape.count
            for side in [-1, 1] {
                let mx = side < 0 ? cx - rh - 1 - sw / 2 : cx + rh + 1 - (sw + 1) / 2
                let my = headCy - sh / 2
                for pass in 0..<2 {
                    for (row, line) in shape.enumerated() {
                        for (col, ch) in line.enumerated() where ch == "#" {
                            let x = mx + col, y = my + (sh - 1 - row)
                            if pass == 0 { rect(x - 1, y - 1, 3, 3, Palette.sky) }
                            else { dot(x, y, Palette.lightSky) }
                        }
                    }
                }
                if rh >= 10 {
                    dot(mx + 2, my + 2, Palette.navy)
                    dot(mx + 4, my + 2, Palette.navy)
                    dot(mx + 1, my + 1, Palette.pink)
                }
            }

        case .topHat:
            let t = Self.topHat(rh)
            let by = headTop - t.inset
            rect(cx - t.brimW / 2, by, t.brimW, t.brimH, Palette.navy)
            let cy0 = by + t.brimH
            let x0 = cx - t.crownW / 2
            rect(x0, cy0, t.crownW, t.crownH, Palette.navy)
            rect(x0, cy0, t.crownW, t.band, Palette.pink)
            if rh >= 6 { rect(x0 + 1, cy0 + t.band + 1, 1, max(1, t.crownH - t.band - 2), Palette.sky) }
        }
    }
}

/// Item names for menus (해요체 menu words). Will move into Config.swift.
/// Menu names for the gallery. The words themselves live in Config.swift (MadeNames).
enum MadeArtTexts {
    static let random = Texts.randomDecor
    static func name(_ k: MadeDecor.Kind) -> String { MadeNames.kind(k) }
    static func items(_ k: MadeDecor.Kind) -> [String] { MadeNames.items(k) }
    static func name(_ h: MadeDecor.Hat) -> String { MadeNames.items(.hat)[h.rawValue] }
    static func name(_ s: MadeDecor.Scarf) -> String { MadeNames.items(.scarf)[s.rawValue] }
    static func name(_ f: MadeDecor.Face) -> String { MadeNames.items(.face)[f.rawValue] }
    static func name(_ a: MadeDecor.Arms) -> String { MadeNames.items(.arms)[a.rawValue] }
    static func name(_ g: MadeDecor.Gloves) -> String { MadeNames.items(.gloves)[g.rawValue] }
    static func name(_ b: MadeDecor.Buttons) -> String { MadeNames.items(.buttons)[b.rawValue] }
}

/// Developer option: `--render-made --out <file.png>` draws every item and
/// pose on one sheet (3x) so the art can be checked without the app.
enum MadeArtDev {
    static func run(_ args: [String]) -> Int32? {
        guard args.contains("--render-made") else { return nil }
        guard let i = args.firstIndex(of: "--out"), i + 1 < args.count else {
            print("usage: --render-made --out <file.png>")
            return 2
        }
        guard let img = gallery() else { return 1 }
        let url = URL(fileURLWithPath: args[i + 1])
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return 1 }
        CGImageDestinationAddImage(dest, img, nil)
        return CGImageDestinationFinalize(dest) ? 0 : 1
    }

    private struct Cell {
        var label: String
        var radii: [Int]
        var decor = MadeDecor()
        var pose = MadePose()
    }

    /// Tiny fixed generator so the "아무거나" row looks the same every run.
    private struct Seeded: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 {
            s = s &* 6364136223846793005 &+ 1442695040888963407
            return s
        }
    }

    static func gallery(scale k: Int = 3) -> CGImage? {
        let std = [8, 6, 4]
        func d(_ f: (inout MadeDecor) -> Void) -> MadeDecor { var x = MadeDecor(); f(&x); return x }
        func p(_ f: (inout MadePose) -> Void) -> MadePose { var x = MadePose(); f(&x); return x }
        let dressed = d { $0.scarf = .pink; $0.arms = .twig; $0.buttons = .navy }

        var rows: [(String, [Cell])] = []
        rows.append((MadeArtTexts.name(.hat), MadeDecor.Hat.allCases.map { h in
            Cell(label: MadeArtTexts.name(h), radii: std, decor: d { $0.hat = h })
        }))
        rows.append(("\(MadeArtTexts.name(.scarf))·\(MadeArtTexts.name(.buttons))",
                     MadeDecor.Scarf.allCases.dropFirst().map { s in
                         Cell(label: "목도리 " + MadeArtTexts.name(s), radii: std, decor: d { $0.scarf = s })
                     } + MadeDecor.Buttons.allCases.dropFirst().map { b in
                         Cell(label: "단추 " + MadeArtTexts.name(b), radii: std, decor: d { $0.buttons = b })
                     } + [Cell(label: "단추 2칸", radii: [7, 5], decor: d { $0.buttons = .navy; $0.scarf = .stripe })]))
        rows.append(("\(MadeArtTexts.name(.face)) 큰", MadeDecor.Face.allCases.map { f in
            Cell(label: MadeArtTexts.name(f), radii: [9, 8], decor: d { $0.face = f })
        } + [Cell(label: "말하기", radii: [9, 8], pose: p { $0.mouthOpen = true })]))
        rows.append(("\(MadeArtTexts.name(.face)) 작은", MadeDecor.Face.allCases.map { f in
            Cell(label: MadeArtTexts.name(f), radii: [4, 3], decor: d { $0.face = f })
        } + MadeDecor.Face.allCases.prefix(3).map { f in
            Cell(label: "반지름2 " + MadeArtTexts.name(f), radii: [3, 2], decor: d { $0.face = f })
        }))
        rows.append(("\(MadeArtTexts.name(.arms))·\(MadeArtTexts.name(.gloves))",
                     [Cell(label: "팔 없음", radii: std),
                      Cell(label: "나뭇가지", radii: std, decor: d { $0.arms = .twig })]
                     + MadeDecor.Gloves.allCases.dropFirst().map { g in
                         Cell(label: "장갑 " + MadeArtTexts.name(g), radii: std, decor: d { $0.arms = .twig; $0.gloves = g })
                     } + [Cell(label: "큰 팔 장갑", radii: [14, 9], decor: d { $0.arms = .twig; $0.gloves = .pink }),
                          Cell(label: "작은 팔", radii: [3, 2], decor: d { $0.arms = .twig; $0.gloves = .sky })]))
        rows.append(("흔들기·던지기",
                     ([0.0, 0.25, 0.5, 0.75] as [Double]).map { w in
                         Cell(label: "흔들기 \(w)", radii: std, decor: dressed, pose: p { $0.wave = w })
                     } + ([0.0, 0.5, 1.0] as [Double]).map { t in
                         Cell(label: "던지기 \(t)", radii: std, decor: dressed, pose: p { $0.throwArm = t })
                     } + [Cell(label: "왼쪽 흔들기", radii: std, decor: dressed, pose: p { $0.wave = 0.25; $0.facingLeft = true }),
                          Cell(label: "왼쪽 던지기", radii: std, decor: dressed, pose: p { $0.throwArm = 0.5; $0.facingLeft = true })]))
        rows.append(("움직임",
                     [Cell(label: "숨 0", radii: std, decor: dressed),
                      Cell(label: "숨 1", radii: std, decor: dressed, pose: p { $0.breath = 1 }),
                      Cell(label: "깜빡", radii: std, decor: dressed, pose: p { $0.blink = true }),
                      Cell(label: "왼쪽 보기", radii: std, decor: dressed, pose: p { $0.look = -1 }),
                      Cell(label: "오른쪽 보기", radii: std, decor: dressed, pose: p { $0.look = 1 }),
                      Cell(label: "말하기", radii: std, decor: dressed, pose: p { $0.mouthOpen = true }),
                      Cell(label: "흔들흔들 왼", radii: std, decor: dressed, pose: p { $0.sway = -1 }),
                      Cell(label: "흔들흔들 오", radii: std, decor: dressed, pose: p { $0.sway = 1 })]))
        let full = d { $0.hat = .beanie; $0.scarf = .sky; $0.face = .smile; $0.arms = .twig; $0.gloves = .pink; $0.buttons = .navy }
        rows.append(("크기", [[2], [2, 2], [3, 2], [3, 3], [4, 3, 2], [5, 4, 3], [8, 6], [12, 9, 6], [18, 13, 9]].map { r in
            Cell(label: r.map(String.init).joined(separator: "·"), radii: r, decor: full)
        }))
        rows.append(("큰 공이 위", [[3, 8], [4, 10], [3, 6, 10], [6, 4, 9], [2, 12], [5, 5, 5]].map { r in
            Cell(label: r.map(String.init).joined(separator: "·"), radii: r,
                 decor: d { $0.hat = .topHat; $0.scarf = .stripe; $0.face = .grin; $0.arms = .twig; $0.gloves = .navy; $0.buttons = .pink })
        }))
        var rng = Seeded(s: 7)
        rows.append((MadeArtTexts.random, (0..<9).map { i in
            let r = [[9, 7, 5], [10, 7], [7, 9], [8, 6, 4], [12, 8], [6, 5, 4], [9, 6, 4], [11, 8, 5], [7, 5]][i]
            return Cell(label: "", radii: r, decor: MadeDecor.random(using: &rng),
                        pose: p { $0.look = i % 3 - 1; $0.wave = i == 4 ? 0.3 : nil })
        }))
        let hatRow = (MadeArtTexts.name(.hat) + " 작은", MadeDecor.Hat.allCases.map { h in
            Cell(label: MadeArtTexts.name(h), radii: [4, 3], decor: d { $0.hat = h; $0.face = .smile })
        } + [Cell(label: "반지름2 산타", radii: [3, 2], decor: d { $0.hat = .santa }),
             Cell(label: "반지름2 귀마개", radii: [3, 2], decor: d { $0.hat = .earmuffs })])
        rows.insert(hatRow, at: 1)

        // layout (art px)
        let left = 34, cellW = 46, ground = 8, labelGap = 7
        func cw(_ c: Cell) -> Int { max(cellW, 2 * (c.radii.max() ?? 0) + 18) }
        func ch(_ c: Cell) -> Int { Painter.madeHeight(radii: c.radii, decor: c.decor) + 8 }
        let rowH = rows.map { r in max(44, r.1.map(ch).max() ?? 0) + ground + labelGap }
        let width = left + (rows.map { $0.1.map(cw).reduce(0, +) }.max() ?? 0) + 6
        let top = 14
        let height = rowH.reduce(0, +) + top + 4
        guard let art = Bitmap.context(width: width, height: height) else { return nil }
        let pa = Painter(ctx: art)
        pa.rect(0, 0, width, height, Palette.cream)

        var labels: [(String, Int, Int)] = []       // text, x, y in art px (scaled later)
        var y = height - top
        for (ri, row) in rows.enumerated() {
            y -= rowH[ri]
            let floor = y + labelGap + ground
            pa.rect(left - 2, y + labelGap, width - left - 2, ground, Palette.lightSky)
            pa.rect(left - 2, floor - 1, width - left - 2, 1, Palette.sky)
            labels.append((row.0, 2, floor + 6))
            var x = left
            for c in row.1 {
                let w = cw(c)
                pa.madeSnowman(cx: x + w / 2, bottom: floor, radii: c.radii, decor: c.decor, pose: c.pose)
                // a sky tick where madeHeight says the top is (bubble tail spot)
                let mh = Painter.madeHeight(radii: c.radii, decor: c.decor)
                pa.dot(x + w / 2 + (c.radii.max() ?? 0) + 4, floor + mh, Palette.pink)
                if !c.label.isEmpty { labels.append((c.label, x + 2, y + 1)) }
                x += w
            }
        }
        guard let small = art.makeImage(), let out = Bitmap.context(width: width * k, height: height * k) else { return nil }
        out.interpolationQuality = .none
        out.draw(small, in: CGRect(x: 0, y: 0, width: width * k, height: height * k))
        let po = Painter(ctx: out)
        PixelFont.draw("놀이 눈사람 · 아이템과 포즈 · 오른쪽 분홍 점: 높이", x: 6, y: height * k - 20, color: Palette.navy, in: po)
        for (t, x, yy) in labels { PixelFont.draw(t, x: x * k, y: yy * k, color: Palette.navy, in: po) }
        return out.makeImage()
    }
}
