import CoreGraphics
import Foundation

/// The PLAY reel (BRAND 4-1 "릴스 형식", office storyboard conti.md):
/// cover 2.5 s, seven scenes of 3.5 s, last scene 2.5 s = 29.5 s, 9:16.
/// Each scene zooms into the part that shows the feature, with a big pixel
/// cursor and three lines on top: number, bold title, small line (해요체).
/// Everything is drawn by the app itself: no screen recording, no real
/// desktop, files, apps or company. Words are our own pixel letters.
enum Reel {
    struct Scene { let title: String; let line: String }

    // Words from the storyboard. Change them here.
    static let coverHighlight = "퇴근하면"
    static let coverRest = " 눈사람이 생기는 맥"
    static let cover2 = "무료로 드려요"
    static let end1 = "댓글 남기면"
    static let end2 = "링크 드려요"
    static let scenes: [Scene] = [
        Scene(title: "뭉게가 눈을 내려요", line: "앱을 켜면 메뉴 막대 아래로 내려와 인사해요"),
        Scene(title: "콕 누르면 펑펑", line: "뭉게를 누르면 볼이 빨개지며 눈을 쏟아요"),
        Scene(title: "눈 위에 낙서", line: "option 키를 누른 채 쌓인 눈 위를 끌어요"),
        Scene(title: "부장님 온다", line: "⌃⌥⌘B 한 번이면 숨고, 한 번 더 누르면 돌아와요"),
        Scene(title: "친구는 지금 야근 중", line: "친구와 이으면 서로 퇴근했는지 보여요"),
        Scene(title: "퇴근하면 눈사람", line: "켜 둔 시간만큼 커진 눈덩이가 퇴근 때 눈사람이 돼요"),
        Scene(title: "꾸미고 카드 저장", line: "모자·목도리를 씌우고 오늘의 눈사람 카드로 남겨요"),
    ]
    static let friendName = "눈송이"     // made-up nickname
    static let doodle = "퇴근하고 싶다"
    /// The day the reel goes out, shown on the card (scene 07).
    static let cardDate = DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: 12, day: 4, hour: 12).date ?? Date()

    static let coverSeconds = 2.5, sceneSeconds = 3.5, endSeconds = 2.5
    static var baseSeconds: Double { coverSeconds + Double(scenes.count) * sceneSeconds + endSeconds }

    // MARK: - Drawing helpers (output pixels, y-up)

    final class Canvas {
        let ctx: CGContext
        let W: Int, H: Int
        init?(_ w: Int, _ h: Int) {
            guard let c = Bitmap.context(width: w, height: h) else { return nil }
            ctx = c; W = w; H = h
            c.interpolationQuality = .none
        }

        func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: CGColor) {
            ctx.setFillColor(c)
            ctx.fill(CGRect(x: x, y: y, width: w, height: h))
        }

        func blit(_ img: CGImage, x: Int, y: Int, scale s: Int) {
            ctx.draw(img, in: CGRect(x: x, y: y, width: img.width * s, height: img.height * s))
        }

        /// Text at `scale`, top edge at `top` (from the top of the picture).
        /// Returns its width in output pixels.
        @discardableResult
        func text(_ t: String, centerX: Int? = nil, x: Int = 0, top: Int, scale s: Int, color: CGColor,
                  bold: Bool = false, outline: CGColor? = nil) -> Int {
            guard let img = Reel.textImage(t, color: color, outline: outline) else { return 0 }
            let w = img.width * s
            let left = centerX.map { $0 - w / 2 } ?? x
            let y = H - top - img.height * s
            blit(img, x: left, y: y, scale: s)
            if bold { blit(img, x: left + max(1, s / 2), y: y, scale: s) }
            return w
        }
    }

    static func textImage(_ t: String, color: CGColor, outline: CGColor? = nil) -> CGImage? {
        let pad = outline == nil ? 0 : 1
        let w = PixelFont.width(t) + 2 * pad + 1, h = PixelFont.size + 2 * pad
        guard let ctx = Bitmap.context(width: max(1, w), height: h) else { return nil }
        let p = Painter(ctx: ctx)
        if let o = outline {
            for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)] {
                PixelFont.draw(t, x: pad + dx, y: pad + dy, color: o, in: p)
            }
        }
        PixelFont.draw(t, x: pad, y: pad, color: color, in: p)
        return ctx.makeImage()
    }

    static func sprite(_ w: Int, _ h: Int, _ draw: (Painter) -> Void) -> CGImage? {
        guard let c = Bitmap.context(width: w, height: h) else { return nil }
        draw(Painter(ctx: c))
        return c.makeImage()
    }

    static let cursorImage = sprite(10, 15) { $0.cursor(tipX: 0, tipY: 14) }
    static let heart = sprite(5, 5) { Painter.heart($0, x: 0, y: 0) }
    static let menuIcon = sprite(18, 18) { p in
        var c = MoonggeColors()
        c.body = Palette.navy; c.leg = Palette.navy; c.eye = Palette.snow; c.cheek = Palette.pink; c.outline = nil
        p.moongge(left: 0, bottom: 0, colors: c)
    }

    /// A menu panel like the menu bar's: rows of text, one may be highlighted.
    static func menuPanel(_ rows: [String], highlight: Int?, icons: Set<Int> = []) -> CGImage? {
        let rowH = 20
        let textW = rows.map { PixelFont.width($0) }.max() ?? 0
        let iconW = icons.isEmpty ? 0 : 22
        let w = textW + iconW + 20, h = rows.count * rowH + 8
        return sprite(w, h) { p in
            p.rect(1, 0, w - 2, h, Palette.navy)
            p.rect(0, 1, w, h - 2, Palette.navy)
            p.rect(1, 1, w - 2, h - 2, Palette.snow)
            for (i, r) in rows.enumerated() {
                let top = h - 4 - (i + 1) * rowH
                if i == highlight { p.rect(3, top, w - 6, rowH, Palette.lightSky) }
                var x = 10
                if icons.contains(i) {
                    var c = MoonggeColors(); c.outline = Palette.sky
                    p.moongge(left: x, bottom: top + 1, colors: c)
                    x += iconW
                }
                PixelFont.draw(r, x: x, y: top + 3, color: Palette.navy, in: p)
            }
        }
    }

    static func keycap(_ ch: Character, down: Bool) -> CGImage? {
        sprite(16, 16) { p in
            let y = down ? 0 : 1
            p.rect(0, 0, 16, 15, Palette.sky)
            p.rect(1, y + 1, 14, 14 - y, down ? Palette.lightSky : Palette.snow)
            p.rect(0, y, 1, 15, Palette.navy); p.rect(15, y, 1, 15, Palette.navy)
            p.rect(1, y + 14, 14, 1, Palette.navy); p.rect(1, 0, 14, 1, Palette.navy)
            PixelFont.draw(String(ch), x: ch == "⌘" ? 4 : 5, y: y + 1, color: Palette.navy, in: p)
        }
    }

    // MARK: - Render

    static func render(outDir: String, seconds: Double, width W: Int, height H: Int) -> Int32 {
        let dir = URL(fileURLWithPath: outDir, isDirectory: true)
        do { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) } catch {
            FileHandle.standardError.write("cannot create \(outDir)\n".data(using: .utf8)!)
            return 1
        }
        guard let cv = Canvas(W, H) else { return 1 }
        let k = seconds / baseSeconds
        let fps = 30.0, dt = 1 / fps
        let frames = Int((seconds * fps).rounded())
        let u = Double(W) / 1080          // layout unit (1 at 1080 wide)
        func px(_ v: Double) -> Int { Int(v * u) }
        let headerH = px(420)
        let viewH = H - headerH
        let cursorScale = max(2, px(7))

        // segment bookkeeping
        let starts: [Double] = [0, coverSeconds] + (0..<scenes.count).map { coverSeconds + Double($0 + 1) * sceneSeconds }
        func segment(_ t: Double) -> (Int, Double) {
            let base = t / k
            var i = 0
            for (n, s) in starts.enumerated() where base >= s { i = n }
            return (i, (base - starts[i]))
        }

        var world: World?
        var worldFor = -1

        for f in 0..<frames {
            let t = Double(f) / fps
            let (seg, local) = segment(t)
            if worldFor != seg {
                world = makeWorld(seg, W: W, viewH: viewH, H: H, u: u)
                worldFor = seg
            }
            cv.fill(0, 0, W, H, Palette.cream)
            guard let w = world else { continue }
            let step = dt / k * w.speed
            w.onUpdate(local, step)
            w.draw(cv, local)

            // header for scenes 01-07
            if seg >= 1 && seg <= scenes.count {
                let sc = scenes[seg - 1]
                cv.fill(0, viewH, W, headerH, Palette.cream)
                cv.fill(0, viewH, W, max(2, px(4)), Palette.sky)
                let ns = max(1, px(4))
                let num = String(format: "%02d", seg)
                let nw = PixelFont.width(num) * ns + px(40), nh = px(76)
                cv.fill((W - nw) / 2, H - px(50) - nh, nw, nh, Palette.lightSky)
                cv.text(num, centerX: W / 2, top: px(50) + (nh - PixelFont.size * ns) / 2 + ns, scale: ns, color: Palette.navy, bold: true)
                cv.text(sc.title, centerX: W / 2, top: px(150), scale: max(1, px(6)), color: Palette.navy, bold: true)
                cv.text(sc.line, centerX: W / 2, top: px(285), scale: max(1, px(3)), color: Palette.navy)
            }
            // cursor
            if let c = w.cursor(local), let img = cursorImage {
                let tipY = c.y
                cv.blit(img, x: Int(c.x), y: Int(tipY) - img.height * cursorScale + cursorScale, scale: cursorScale)
                if let clickAge = w.clickAge(local), clickAge < 0.4 {
                    let r = CGFloat(px(14) + Int(clickAge / 0.4 * Double(px(70))))
                    cv.ctx.setStrokeColor(Palette.sky)
                    cv.ctx.setLineWidth(CGFloat(max(2, px(8))))
                    cv.ctx.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
                }
            }
            guard let img = cv.ctx.makeImage() else { return 1 }
            if !Offscreen.writePNG(img, to: dir.appendingPathComponent(String(format: "frame_%04d.png", f + 1))) { return 1 }
        }
        print("wrote \(frames) frames (\(W)x\(H)) to \(outDir)")
        return 0
    }

    // MARK: - Worlds (one per segment)

    /// A snow world drawn into the lower part of the picture at a whole
    /// number zoom, plus the scripted things that happen in it.
    final class World {
        let scene: SnowScene?
        let S: Int
        let viewH: Int
        let W: Int, H: Int
        let u: Double
        var speed = 1.0
        var onUpdate: (Double, Double) -> Void = { _, _ in }
        var overlay: (Canvas, Double) -> Void = { _, _ in }
        var cursorAt: (Double) -> CGPoint? = { _ in nil }
        var clicks: [Double] = []
        var hidden: (Double) -> Bool = { _ in false }
        var menuBar = false
        var clock: (Double) -> String? = { _ in nil }
        let art: CGContext?

        init(S: Int, W: Int, H: Int, viewH: Int, u: Double, withScene: Bool = true, top: Int? = nil,
             arrive: Bool = false, pileCap: Int = Tuning.pileCap, seed: UInt64) {
            self.S = S; self.W = W; self.H = H; self.viewH = viewH; self.u = u
            let aw = (W + S - 1) / S, ah = (viewH + S - 1) / S
            art = Bitmap.context(width: aw, height: ah)
            if withScene {
                let s = SnowScene(width: aw, height: ah, ground: 3, top: top ?? (ah - 2), arrive: arrive,
                                  pileCap: pileCap, seed: seed)
                s.maxFlakes = 400
                s.helloSeconds = 2.6
                scene = s
            } else {
                scene = nil
            }
        }

        var aw: Int { art?.width ?? 1 }
        var ah: Int { art?.height ?? 1 }

        func cursor(_ t: Double) -> CGPoint? { cursorAt(t) }

        func clickAge(_ t: Double) -> Double? {
            clicks.filter { $0 <= t }.max().map { t - $0 }
        }

        /// World art px -> output px (y-up).
        func out(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * Double(S), y: y * Double(S)) }

        func draw(_ cv: Canvas, _ t: Double) {
            if let a = art {
                let p = Painter(ctx: a)
                p.rect(0, 0, aw, ah, Palette.cream)
                if S < Int(20 * u) {
                    Offscreen.drawDesk(p, aw, ah, scene?.ground ?? 3)
                } else {
                    p.rect(0, 0, aw, scene?.ground ?? 3, Palette.lightSky)
                }
                if let s = scene, !hidden(t) { s.render(p) }
                if let img = a.makeImage() { cv.blit(img, x: 0, y: 0, scale: S) }
            }
            let bp = max(1, S * 2 / 5)
            if let s = scene, !hidden(t), let tip = s.bubbleTip, let b0 = Bubble.make(s.talkText, name: s.talkName, scale: bp) {
                let (rect, tail) = Bubble.frame(tip: tip, width: b0.width, height: b0.height, tipX: b0.tipX,
                                                art: Double(S), px: Double(bp), canvasWidth: Double(W),
                                                topLimit: Double(s.top * S))
                let b = tail ? b0 : (Bubble.make(s.talkText, name: s.talkName, tail: false, scale: bp) ?? b0)
                cv.ctx.draw(b.image, in: rect)
            }
            if menuBar { drawMenuBar(cv, t) }
            overlay(cv, t)
        }

        var barH: Int { Int((84 * u).rounded()) }

        private func drawMenuBar(_ cv: Canvas, _ t: Double) {
            let y = viewH - barH
            cv.fill(0, y, W, barH, Palette.snow)
            cv.fill(0, y, W, max(1, Int(3 * u)), Palette.sky)
            let s = max(1, Int(3 * u))
            var x = W - Int(30 * u)
            if let c = clock(t) {
                let w = PixelFont.width(c) * s
                x -= w
                cv.text(c, x: x, top: H - viewH + (barH - PixelFont.size * s) / 2, scale: s, color: Palette.navy)
                x -= Int(36 * u)
            }
            if let icon = menuIcon {
                x -= 18 * s
                cv.blit(icon, x: x, y: y + (barH - 18 * s) / 2, scale: s)
                iconCenter = CGPoint(x: x + 9 * s, y: y + barH / 2)
            }
        }

        var iconCenter = CGPoint.zero
    }

    private static func makeWorld(_ seg: Int, W: Int, viewH: Int, H: Int, u: Double) -> World? {
        func S(_ v: Double) -> Int { max(1, Int(v * u)) }
        switch seg {
        case 0: return cover(W: W, H: H, u: u)
        case 1: return scene01(S: S(15), W: W, H: H, viewH: viewH, u: u)
        case 2: return scene02(S: S(24), W: W, H: H, viewH: viewH, u: u)
        case 3: return scene03(S: S(12), W: W, H: H, viewH: viewH, u: u)
        case 4: return scene04(S: S(8), W: W, H: H, viewH: viewH, u: u)
        case 5: return scene05(S: S(8), W: W, H: H, viewH: viewH, u: u)
        case 6: return scene06(S: S(12), W: W, H: H, viewH: viewH, u: u)
        case 7: return scene07(S: S(12), W: W, H: H, viewH: viewH, u: u)
        default: return ending(W: W, H: H, u: u)
        }
    }

    private static func lerp(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
        let e = max(0, min(1, t))
        let s = e * e * (3 - 2 * e)
        return CGPoint(x: a.x + (b.x - a.x) * s, y: a.y + (b.y - a.y) * s)
    }

    // 01: Moongge comes down under the menu bar and says hello
    private static func scene01(S: Int, W: Int, H: Int, viewH: Int, u: Double) -> World {
        let barArt = Int((84 * u / Double(S)).rounded(.up)) + 1
        let ah = (viewH + S - 1) / S
        let w = World(S: S, W: W, H: H, viewH: viewH, u: u, top: ah - barArt, arrive: true, seed: 101)
        w.menuBar = true
        w.clock = { _ in "09:00" }
        w.scene?.spawnPerSecond = 6
        w.onUpdate = { _, dt in w.scene?.step(dt: dt, cursor: nil) }
        let still = CGPoint(x: Double(W) * 0.62, y: Double(viewH) * 0.38)
        w.cursorAt = { _ in still }
        return w
    }

    // 02: poke Moongge, it pours
    private static func scene02(S: Int, W: Int, H: Int, viewH: Int, u: Double) -> World {
        let w = World(S: S, W: W, H: H, viewH: viewH, u: u, seed: 202)
        guard let s = w.scene else { return w }
        s.drag(toX: Double(w.aw) / 2, bottom: Double(w.ah) * 0.45)
        s.endDrag()
        s.spawnPerSecond = 3
        s.settle(w.aw * 3)
        for _ in 0..<40 { s.step(dt: 1 / 30, cursor: nil) }
        let press = 1.15
        w.clicks = [press]
        var pressed = false, poked = false
        w.onUpdate = { t, dt in
            if t >= press && !pressed { pressed = true; s.press() }
            if t >= press + 0.15 && !poked { poked = true; s.poke(); s.spawnPerSecond = 30 }
            s.step(dt: dt, cursor: nil)
        }
        let from = CGPoint(x: Double(W) * 0.85, y: Double(viewH) * 0.12)
        w.cursorAt = { t in
            let to = w.out(s.mx + 3, s.my + 8)
            return lerp(from, to, t / 1.0)
        }
        return w
    }

    // 03: write in the snow with option held
    private static func scene03(S: Int, W: Int, H: Int, viewH: Int, u: Double) -> World {
        let w = World(S: S, W: W, H: H, viewH: viewH, u: u, pileCap: 18, seed: 303)
        guard let s = w.scene else { return w }
        s.drag(toX: Double(w.aw) * 0.75, bottom: Double(w.ah) - 24)
        s.endDrag()
        s.spawnPerSecond = 2
        s.settle(w.aw * 19)
        var strokes: [(Int, Int)] = []
        var cx = 0
        for ch in doodle {
            if ch == " " { cx += PixelFont.spaceAdvance; continue }
            let g = PixelFont.glyph(ch)
            for c in 0..<g[0].count {
                for r in 0..<g.count where Array(g[r])[c] == "#" { strokes.append((cx + c, g.count - 1 - r)) }
            }
            cx += PixelFont.advance
        }
        let x0 = (w.aw - PixelFont.width(doodle)) / 2, row0 = 2
        var done = 0
        let from = 0.3, to = 3.1
        w.onUpdate = { t, dt in
            let n = min(strokes.count, Int(Double(strokes.count) * max(0, (t - from) / (to - from))))
            while done < n { let (c, r) = strokes[done]; s.carve(x0 + c, row0 + r); done += 1 }
            s.step(dt: dt, cursor: nil)
        }
        w.cursorAt = { t in
            let n = min(strokes.count, Int(Double(strokes.count) * max(0, (t - from) / (to - from))))
            let (c, r) = n > 0 ? strokes[n - 1] : strokes[0]
            return w.out(Double(x0 + c), Double(s.ground + row0 + r))
        }
        // small option key on top of the scene
        w.overlay = { cv, t in
            guard let k = keycap("⌥", down: t > from && t < to) else { return }
            let sc = max(1, Int(6 * u))
            cv.blit(k, x: (W - 16 * sc) / 2, y: viewH - Int(60 * u) - 16 * sc, scale: sc)
        }
        return w
    }

    // 04: the boss key hides everything, then brings it back
    private static func scene04(S: Int, W: Int, H: Int, viewH: Int, u: Double) -> World {
        let w = World(S: S, W: W, H: H, viewH: viewH, u: u, seed: 404)
        guard let s = w.scene else { return w }
        s.spawnPerSecond = 8
        s.settle(w.aw * 8)
        for _ in 0..<150 { s.step(dt: 1 / 30, cursor: nil) }
        let press1 = 0.8, press2 = 2.2
        w.hidden = { t in t >= press1 + 0.1 && t < press2 + 0.1 }
        w.onUpdate = { t, dt in if !w.hidden(t) { s.step(dt: dt, cursor: nil) } }
        let still = CGPoint(x: Double(W) * 0.3, y: Double(viewH) * 0.3)
        w.cursorAt = { _ in still }
        w.overlay = { cv, t in
            let down = (t >= press1 && t < press1 + 0.25) || (t >= press2 && t < press2 + 0.25)
            let sc = max(1, Int(8 * u))
            let keys: [Character] = ["⌃", "⌥", "⌘", "B"]
            let gap = Int(16 * u)
            let total = keys.count * 16 * sc + (keys.count - 1) * gap
            var x = (W - total) / 2
            for ch in keys {
                if let k = keycap(ch, down: down) { cv.blit(k, x: x, y: viewH / 2, scale: sc) }
                x += 16 * sc + gap
            }
        }
        return w
    }

    // 05: friends list from the menu bar, a heart to the friend on overtime
    private static func scene05(S: Int, W: Int, H: Int, viewH: Int, u: Double) -> World {
        let barArt = Int((84 * u / Double(S)).rounded(.up)) + 1
        let ah = (viewH + S - 1) / S
        let w = World(S: S, W: W, H: H, viewH: viewH, u: u, top: ah - barArt, seed: 505)
        guard let s = w.scene else { return w }
        w.menuBar = true
        w.clock = { _ in "17:40" }   // before scene 06's 18:00, so time runs forward
        s.spawnPerSecond = 4
        s.settle(w.aw * 6)
        for _ in 0..<120 { s.step(dt: 1 / 30, cursor: nil) }
        w.onUpdate = { _, dt in s.step(dt: dt, cursor: nil) }
        let ms = max(1, Int(3 * u))
        let main = [Texts.together(8 * 3600 + 10 * 60), Texts.pause, Texts.hide, "친구"]
        let friendRow = "\(friendName) · 야근 중 · 눈사람 2단계"
        let tClick = 0.5, tFriends = 1.1, tRow = 1.7, tHeart = 2.3
        w.clicks = [tClick, tHeart]
        var mainRect = CGRect.zero, subRect = CGRect.zero, actRect = CGRect.zero
        w.overlay = { cv, t in
            guard t >= tClick else { return }
            let top = viewH - w.barH
            if let m = menuPanel(main, highlight: t >= tFriends ? 3 : nil) {
                let x = W - m.width * ms - Int(20 * u)
                cv.blit(m, x: x, y: top - m.height * ms, scale: ms)
                mainRect = CGRect(x: x, y: top - m.height * ms, width: m.width * ms, height: m.height * ms)
            }
            if t >= tFriends, let sub = menuPanel([friendRow, "공유 끄기 (내 데이터 지우기)…"], highlight: t >= tRow ? 0 : nil, icons: [0]) {
                let x = max(Int(10 * u), Int(mainRect.minX) - sub.width * ms + Int(30 * u))
                let y = Int(mainRect.minY) - sub.height * ms + Int(20 * u)
                cv.blit(sub, x: x, y: y, scale: ms)
                subRect = CGRect(x: x, y: y, width: sub.width * ms, height: sub.height * ms)
            }
            if t >= tRow, let act = menuPanel(["뭉게 하트 보내기 (응원)", "친구 끊기…"], highlight: 0) {
                let x = Int(subRect.minX) + Int(60 * u)
                let y = Int(subRect.minY) - act.height * ms + Int(10 * u)
                cv.blit(act, x: x, y: y, scale: ms)
                actRect = CGRect(x: x, y: y, width: act.width * ms, height: act.height * ms)
            }
            if t >= tHeart, let h = heart {
                let hs = max(1, Int(10 * u))
                for i in 0..<4 {
                    let a = t - tHeart - Double(i) * 0.2
                    guard a > 0 else { continue }
                    let x = Int(subRect.minX) + Int(40 * u) + i * Int(50 * u)
                    let y = Int(subRect.maxY) - Int(60 * u) + Int(a * 420 * u)
                    cv.blit(h, x: x, y: y, scale: hs)
                }
            }
        }
        w.cursorAt = { t in
            let start = CGPoint(x: Double(W) * 0.5, y: Double(viewH) * 0.55)
            let icon = CGPoint(x: Double(W) - 120 * u, y: Double(viewH) - 42 * u)
            if t < tClick { return lerp(start, icon, t / tClick) }
            let fr = CGPoint(x: mainRect.minX + 60 * u, y: mainRect.minY + 30 * u)
            if t < tFriends { return lerp(icon, fr, (t - tClick) / (tFriends - tClick - 0.1)) }
            let row = CGPoint(x: subRect.minX + 260 * u, y: subRect.maxY - 50 * u)
            if t < tRow { return lerp(fr, row, (t - tFriends) / (tRow - tFriends - 0.1)) }
            let act = CGPoint(x: actRect.minX + 200 * u, y: actRect.maxY - 40 * u)
            return lerp(row, act, (t - tRow) / (tHeart - tRow - 0.1))
        }
        return w
    }

    // 06: 18:00, the day's snow rolls into a snowman, Moongge thanks you
    private static func scene06(S: Int, W: Int, H: Int, viewH: Int, u: Double) -> World {
        let barArt = Int((84 * u / Double(S)).rounded(.up)) + 1
        let ah = (viewH + S - 1) / S
        let w = World(S: S, W: W, H: H, viewH: viewH, u: u, top: ah - barArt, seed: 606)
        guard let s = w.scene else { return w }
        w.menuBar = true
        let at = 0.35
        w.clock = { t in t < at ? "17:59" : "18:00" }
        s.spawnPerSecond = 3
        s.settle(w.aw * 12)
        for _ in 0..<90 { s.step(dt: 1 / 30, cursor: nil) }
        let r = Tuning.snowmanRadius(level: 3, maxRadius: s.maxSnowmanRadius)
        let sx = min(Int(Double(w.aw) * 0.7), w.aw - r - 3)
        s.drag(toX: Double(sx), bottom: Double(s.ground + Painter.snowmanHeight(radius: r) + 10 + Painter.headRadius(r) / 2))
        s.endDrag()
        var built = false
        w.speed = 1.7
        w.onUpdate = { t, dt in
            if t >= at && !built {
                built = true
                s.buildSnowman(radius: r, greet: true)
            }
            s.step(dt: dt, cursor: nil)
        }
        return w
    }

    // 07: dress the snowman, save the card
    private static func scene07(S: Int, W: Int, H: Int, viewH: Int, u: Double) -> World {
        let w = World(S: S, W: W, H: H, viewH: viewH, u: u, seed: 707)
        guard let s = w.scene else { return w }
        s.spawnPerSecond = 2
        s.settle(w.aw * 6)
        let r = Tuning.snowmanRadius(level: 3, maxRadius: s.maxSnowmanRadius)
        s.buildSnowman(radius: r, greet: false, animate: false)
        s.drag(toX: Double(w.aw) * 0.25, bottom: Double(w.ah) * 0.62)
        s.endDrag()
        for _ in 0..<60 { s.step(dt: 1 / 30, cursor: nil) }
        let sm = s.snowman!
        let ms = max(1, Int(3 * u))
        let snowmanPt = w.out(Double(sm.x) + 1, Double(s.ground + sm.rb))
        // timeline
        let c1 = 0.45, hatPick = 1.05, c2 = 1.35, scarfPick = 1.9, c3 = 2.15, cardPick = 2.55, cardShow = 2.7
        w.clicks = [c1, hatPick, c2, scarfPick, c3, cardPick]
        let menu = [Texts.hat + " ›", Texts.scarf + " ›", Texts.face + " ›", Texts.saveCard]
        var menuRect = CGRect.zero, subRect = CGRect.zero
        w.onUpdate = { t, dt in
            var d = Decor(face: .smile)
            if t >= hatPick { d.hat = .beanie }
            if t >= scarfPick { d.scarf = .pink }
            s.decor = t >= hatPick ? d : Decor()
            s.step(dt: dt, cursor: nil)
        }
        let card = Card.make(unit: max(1, (W * 3 / 4) / Card.grid), decor: Decor(hat: .beanie, scarf: .pink, face: .smile),
                             level: 3, seconds: 8 * 3600 + 10 * 60, date: cardDate)
        w.overlay = { cv, t in
            var open: Int? = nil       // which round of the menu is open
            if t >= c1 && t < hatPick + 0.1 { open = 0 }
            if t >= c2 && t < scarfPick + 0.1 { open = 1 }
            if t >= c3 && t < cardPick + 0.1 { open = 2 }
            if let o = open {
                let hl: Int? = o == 2 ? (t > c3 + 0.2 ? 3 : nil) : (t > (o == 0 ? c1 : c2) + 0.2 ? o : nil)
                if let m = menuPanel(menu, highlight: hl) {
                    let x = Int(snowmanPt.x) - Int(140 * u) - m.width * ms
                    let y = Int(snowmanPt.y) + Int(60 * u)
                    cv.blit(m, x: max(Int(10 * u), x), y: y, scale: ms)
                    menuRect = CGRect(x: max(Int(10 * u), x), y: y, width: m.width * ms, height: m.height * ms)
                }
                if o < 2 && t > (o == 0 ? c1 : c2) + 0.2 {
                    let items = o == 0 ? Decor.Hat.allCases.map { Decor.name($0) } : Decor.Scarf.allCases.map { Decor.name($0) }
                    if let sub = menuPanel(items, highlight: t > (o == 0 ? c1 : c2) + 0.4 ? 1 : nil) {
                        let x = Int(menuRect.minX) + Int(40 * u)
                        let y = Int(menuRect.minY) - sub.height * ms + Int(30 * u)
                        cv.blit(sub, x: x, y: y, scale: ms)
                        subRect = CGRect(x: x, y: y, width: sub.width * ms, height: sub.height * ms)
                    }
                }
            }
            if t >= cardShow, let c = card {
                cv.fill(0, 0, W, viewH, rgb(0x2B3A4A, 0.25))
                let grow = min(1, (t - cardShow) / 0.2)
                let sc = grow < 1 ? 0.85 : 1.0
                let cw = Double(c.width) * sc, ch = Double(c.height) * sc
                let x = (Double(W) - cw) / 2, y = (Double(viewH) - ch) / 2
                let pad = 6 * u
                cv.ctx.setFillColor(Palette.sky)
                cv.ctx.fill(CGRect(x: x - pad, y: y - pad, width: cw + 2 * pad, height: ch + 2 * pad))
                cv.ctx.draw(c, in: CGRect(x: x, y: y, width: cw, height: ch))
            }
        }
        w.cursorAt = { t in
            let start = CGPoint(x: Double(W) * 0.2, y: Double(viewH) * 0.3)
            if t < c1 { return lerp(start, snowmanPt, t / c1) }
            func subItem(_ i: Int) -> CGPoint { CGPoint(x: subRect.minX + 90 * u, y: subRect.maxY - (24 + 60 * Double(i)) * u - 30 * u) }
            func menuItem(_ i: Int) -> CGPoint { CGPoint(x: menuRect.minX + 80 * u, y: menuRect.maxY - (24 + 60 * Double(i)) * u - 30 * u) }
            if t < hatPick { return lerp(snowmanPt, t < c1 + 0.3 ? menuItem(0) : subItem(1), (t - c1) / 0.3) }
            if t < c2 { return lerp(subItem(1), snowmanPt, (t - hatPick) / (c2 - hatPick)) }
            if t < scarfPick { return lerp(snowmanPt, t < c2 + 0.3 ? menuItem(1) : subItem(1), (t - c2) / 0.3) }
            if t < c3 { return lerp(subItem(1), snowmanPt, (t - scarfPick) / (c3 - scarfPick)) }
            return lerp(snowmanPt, menuItem(3), (t - c3) / 0.3)
        }
        return w
    }

    // cover: icon, PLAY, two-line title (only "퇴근하면" in brand color), the finished scene below
    private static func cover(W: Int, H: Int, u: Double) -> World {
        let viewH = H / 2
        let S = max(1, Int(10 * u))
        let w = World(S: S, W: W, H: H, viewH: viewH, u: u, seed: 808)
        guard let s = w.scene else { return w }
        s.spawnPerSecond = 3
        s.settle(w.aw * 8)
        let r = Tuning.snowmanRadius(level: 3, maxRadius: s.maxSnowmanRadius)
        s.buildSnowman(radius: r, greet: false, animate: false)
        s.decor = Decor(hat: .beanie, scarf: .pink, face: .smile)
        let sm = s.snowman!
        s.drag(toX: Double(sm.x), bottom: Double(s.ground + Painter.snowmanHeight(radius: r) + 9 + Painter.headRadius(r) / 2))
        s.endDrag()
        s.say(Texts.greeting, seconds: 99)
        for _ in 0..<60 { s.step(dt: 1 / 30, cursor: nil) }
        w.onUpdate = { _, dt in s.step(dt: dt, cursor: nil) }
        w.overlay = { cv, _ in
            func P(_ v: Double) -> Int { Int(v * u) }
            cv.fill(0, viewH, W, H - viewH, Palette.cream)
            cv.fill(0, viewH, W, max(2, P(4)), Palette.sky)
            if let icon = sprite(18, 18, { p in p.moongge(left: 0, bottom: 0) }) {
                let sc = max(1, P(8))
                cv.blit(icon, x: (W - 18 * sc) / 2, y: H - P(120) - 18 * sc, scale: sc)
            }
            // PLAY pill
            let ts = max(1, P(5))
            let tw = PixelFont.width(Texts.cardTag) * ts
            let pillW = tw + P(60), pillH = P(80)
            let pillTop = P(320)
            cv.fill((W - pillW) / 2, H - pillTop - pillH, pillW, pillH, Palette.navy)
            cv.text(Texts.cardTag, centerX: W / 2, top: pillTop + (pillH - PixelFont.size * ts) / 2 + ts, scale: ts, color: Palette.cream)
            // title
            let s7 = max(1, P(6))
            let hlW = PixelFont.width(coverHighlight) * s7, restW = PixelFont.width(coverRest) * s7
            let x0 = (W - hlW - restW) / 2
            let top1 = P(470)
            cv.text(coverHighlight, x: x0 - s7, top: top1 - s7, scale: s7, color: Palette.pink, outline: Palette.navy)
            cv.text(coverRest, x: x0 + hlW, top: top1, scale: s7, color: Palette.navy, bold: true)
            cv.text(cover2, centerX: W / 2, top: top1 + P(120), scale: P(7), color: Palette.navy, bold: true)
            // series number, small, bottom left
            cv.text(Texts.cardBrand, x: P(40), top: H - P(90), scale: max(1, P(3)), color: Palette.navy, bold: true)
        }
        return w
    }

    // last: "댓글 남기면 / 링크 드려요", Moongge in the middle, a little snow
    private static func ending(W: Int, H: Int, u: Double) -> World {
        let S = max(1, Int(10 * u))
        let w = World(S: S, W: W, H: H, viewH: H, u: u, seed: 909)
        guard let s = w.scene else { return w }
        s.spawnPerSecond = 5
        s.settle(w.aw * 5)
        s.drag(toX: Double(w.aw) / 2, bottom: Double(w.ah) * 0.38)
        s.endDrag()
        for _ in 0..<150 { s.step(dt: 1 / 30, cursor: nil) }
        w.onUpdate = { _, dt in s.step(dt: dt, cursor: nil) }
        w.overlay = { cv, _ in
            let s8 = max(1, Int(8 * u))
            cv.text(end1, centerX: W / 2, top: Int(300 * u), scale: s8, color: Palette.navy, bold: true)
            cv.text(end2, centerX: W / 2, top: Int(440 * u), scale: s8, color: Palette.navy, bold: true)
        }
        return w
    }
}
