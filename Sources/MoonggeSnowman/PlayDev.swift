#if DEVTOOLS
import CoreGraphics
import Foundation

/// Developer checks for the v1.1 play features (no window):
///   --play-check                      walk through making, rolling, stacking,
///                                     throwing, breaking, blowing, melting,
///                                     chatting and saving; prints ok/BAD
///   --render-shot <play|play-break|play-clear|howto> --out <file.png>
enum PlayDev {
    static func run(_ args: [String]) -> Int32? {
        if args.contains("--play-check") { return check() }
        if let i = args.firstIndex(of: "--render-shot"), i + 1 < args.count {
            let kind = args[i + 1]
            guard ["play", "play-break", "play-clear", "play-visit", "howto"].contains(kind) else { return nil }
            guard let j = args.firstIndex(of: "--out"), j + 1 < args.count else { print("usage: --render-shot \(kind) --out <file.png>"); return 2 }
            return shot(kind, to: args[j + 1])
        }
        return nil
    }

    static func scene(_ w: Int = 220, _ h: Int = 124, seed: UInt64 = 5) -> SnowScene {
        let s = SnowScene(width: w, height: h, ground: 6, top: h - 6, seed: seed)
        s.spawnPerSecond = 0
        return s
    }

    static func run(_ s: SnowScene, _ seconds: Double) {
        var t = 0.0
        while t < seconds { s.step(dt: 1 / 30, cursor: nil); t += 1 / 30 }
    }

    static func placeMoongge(_ s: SnowScene, _ x: Double, _ y: Double) {
        s.beginDrag(); s.drag(toX: x, bottom: y); s.endDrag()
    }

    /// A ball dropped from Moongge at x, let to settle.
    @discardableResult
    static func ball(_ s: SnowScene, at x: Double, r: Double = 4) -> Int? {
        placeMoongge(s, x, 40)
        guard s.dropBallFromMoongge(), let id = s.pieces.last?.id, let i = s.index(of: id) else { return nil }
        s.pieces[i].radii = [r]
        run(s, 1.5)
        return id
    }

    static func check() -> Int32 {
        setvbuf(stdout, nil, _IOLBF, 0)
        var bad = 0, n = 0
        func ok(_ c: Bool, _ what: String) { n += 1; if !c { bad += 1; print("BAD \(what)") } else { print("ok   \(what)") } }

        // 1. Moongge drops a ball; it lands on the floor
        var s = scene()
        placeMoongge(s, 60, 60)
        ok(s.dropBallFromMoongge(), "Moongge drops a snowball")
        run(s, 2)
        ok(s.pieces.count == 1 && s.pieces[0].resting && abs(s.pieces[0].y - Double(s.ground)) < 1.5, "the ball lands on the floor")

        // 2. rolling over the bank eats the snow and grows the ball
        s = scene()
        s.settle(220 * 6)
        let before = s.heights.reduce(0, +)
        let id = ball(s, at: 30, r: 2)!
        s.grabPiece(id)
        for k in 0...140 { s.moveHeld(id, toX: 30 + Double(k), y: Double(s.ground)) }
        let r1 = s.pieces[s.index(of: id)!].radii[0]
        let after = s.heights.reduce(0, +)
        ok(r1 > 6, "rolling grows the ball (2 -> \(String(format: "%.1f", r1)))")
        ok(after < before, "rolling takes snow from the bank (\(before) -> \(after))")
        s.releasePiece(id, vx: 0, vy: 0)
        run(s, 1)
        ok(s.pieces[0].resting, "let go slowly: it stays")
        // no snow: no growth
        s = scene()
        let id2 = ball(s, at: 30, r: 3)!
        s.grabPiece(id2)
        for k in 0...100 { s.moveHeld(id2, toX: 30 + Double(k), y: Double(s.ground)) }
        ok(s.pieces[0].radii[0] == 3, "no snow on the floor: it does not grow")

        // 3. stacking: 2 balls, then 3; a 4th does not join
        s = scene()
        let a = ball(s, at: 100, r: 9)!
        let b = ball(s, at: 160, r: 6)!
        func dropOn(_ id: Int, _ target: Int) {
            guard let i = s.index(of: id), let t = s.index(of: target) else { return }
            s.grabPiece(id)
            let tp = s.pieces[s.index(of: target)!]
            _ = t
            s.moveHeld(id, toX: tp.x, y: tp.y + tp.height + 6)
            _ = i
            s.releasePiece(id, vx: 0, vy: 0)
            run(s, 1.5)
        }
        dropOn(b, a)
        ok(s.pieces.count == 1 && s.pieces[0].radii.count == 2, "a ball on a ball: a 2-ball snowman")
        ok(s.pieces.first.map { $0.radii == $0.radii.sorted(by: >) } ?? false, "the bigger ball goes to the bottom")
        let worn1 = s.pieces.first.map { d in MadeDecor.Kind.allCases.filter { d.decor.index($0) != 0 }.count } ?? 0
        ok(worn1 == 1, "joining adds one decoration (\(worn1))")
        let c = ball(s, at: 30, r: 4)!
        dropOn(c, a)
        ok(s.pieces.count == 1 && s.pieces[0].radii.count == 3, "a third ball: a 3-ball snowman")
        let worn2 = s.pieces.first.map { d in MadeDecor.Kind.allCases.filter { d.decor.index($0) != 0 }.count } ?? 0
        ok(worn2 == 2, "and one more decoration (\(worn2))")
        let d4 = ball(s, at: 30, r: 3)!
        dropOn(d4, a)
        ok(s.pieces.count == 2 && s.pieces.contains { $0.radii.count == 3 }, "a 4th ball does not join a 3-ball snowman")

        // 4. the off-work snowman: a ball bounces off, never joins
        s = scene()
        s.buildSnowman(radius: 10, greet: false, animate: false)
        let sx = Double(s.snowman!.x)
        let e = ball(s, at: 30, r: 4)!
        s.grabPiece(e)
        s.moveHeld(e, toX: sx, y: Double(s.ground + Painter.snowmanHeight(radius: 10) + 4))
        s.releasePiece(e, vx: 0, vy: 0)
        run(s, 3)
        ok(s.pieces.count == 1 && s.pieces[0].radii.count == 1 && s.snowman?.rb == 10, "a ball on the off-work snowman bounces off")
        if let p0 = s.pieces.first { ok(abs(p0.x - sx) > 6, "and lands beside it (x \(Int(p0.x)) vs \(Int(sx)))") }

        // 5. throwing at the edge breaks it, the snow comes back down
        s = scene()
        let f = ball(s, at: 100, r: 6)!
        let bank0 = s.heights.reduce(0, +)
        s.grabPiece(f)
        s.moveHeld(f, toX: 150, y: 50)
        s.releasePiece(f, vx: 400, vy: 40)
        run(s, 0.6)
        ok(s.index(of: f) == nil, "thrown hard at the edge: it breaks")
        run(s, 4)
        ok(s.heights.reduce(0, +) > bank0 + 10, "the broken snow piles up again (\(bank0) -> \(s.heights.reduce(0, +)))")
        // a soft throw bounces
        s = scene()
        let g = ball(s, at: 100, r: 5)!
        s.grabPiece(g); s.moveHeld(g, toX: 150, y: 20); s.releasePiece(g, vx: 90, vy: 0)
        run(s, 3)
        ok(s.index(of: g) != nil, "a soft throw bounces off the edge")

        // 6. dropped from high up breaks; from low does not
        s = scene()
        let hgh = ball(s, at: 100, r: 5)!
        s.grabPiece(hgh); s.moveHeld(hgh, toX: 100, y: Double(s.top) - 20); s.releasePiece(hgh, vx: 0, vy: 0)
        run(s, 3)
        ok(s.index(of: hgh) == nil, "dropped from high up: it breaks")
        let low = ball(s, at: 100, r: 5)!
        s.grabPiece(low); s.moveHeld(low, toX: 100, y: Double(s.ground) + s.breakHeight * 0.5); s.releasePiece(low, vx: 0, vy: 0)
        run(s, 3)
        ok(s.index(of: low) != nil, "dropped from low: it stays")

        // 7. at most Tuning.playMax
        s = scene()
        for k in 0..<(Tuning.playMax + 3) { placeMoongge(s, 15 + Double(k) * 18, 30); s.dropBallFromMoongge(); run(s, 0.1) }
        ok(s.pieces.count == Tuning.playMax, "at most \(Tuning.playMax) things you made")

        // 8. blowing: snow and pieces go away
        s = scene()
        s.settle(220 * 8)
        _ = ball(s, at: 60); _ = ball(s, at: 150)
        s.blow(snow: true, pieces: false)
        run(s, Wind.lead + Wind.seconds + 1)
        ok(s.heights.reduce(0, +) == 0, "쌓인 눈 치우기: the bank is gone")
        ok(s.pieces.count == 2, "and the things you made stay")
        ok({ switch s.mode { case .wander, .talking: return true; default: return false } }(), "Moongge is done blowing")
        s.blow(snow: false, pieces: true)
        run(s, Wind.lead + Wind.seconds + 3)
        ok(s.pieces.isEmpty, "놀이 눈사람 치우기: all blown away")
        // the off-work snowman stays
        s = scene()
        s.buildSnowman(radius: 8, greet: false, animate: false)
        s.blow(snow: true, pieces: true)
        run(s, Wind.lead + Wind.seconds + 1)
        ok(s.snowman != nil, "the off-work snowman is never blown away")

        // 9. paused: the bank melts slowly
        s = scene()
        s.settle(220 * 8)
        let m0 = s.heights.reduce(0, +)
        s.resting = true
        run(s, 20)
        let m1 = s.heights.reduce(0, +)
        ok(m1 < m0 && m1 > m0 / 4, "paused: the bank melts slowly (\(m0) -> \(m1) in 20 s)")

        // 10. life: snowmen close together chat and throw snowballs
        s = scene()
        let p1 = ball(s, at: 80, r: 7)!, q1 = ball(s, at: 30, r: 5)!
        dropOn(q1, p1)
        let p2 = ball(s, at: 130, r: 7)!, q2 = ball(s, at: 200, r: 5)!
        dropOn(q2, p2)
        var talked = false, shot = false, waved = false
        for _ in 0..<(30 * 60) {
            s.step(dt: 1 / 30, cursor: nil)
            if !s.playBubbles.isEmpty { talked = true }
            if !s.shots.isEmpty { shot = true }
            if s.pieces.contains(where: { $0.action == .wave }) { waved = true }
        }
        ok(talked, "two snowmen close by chat")
        ok(waved, "snowmen wave now and then")
        if let id = s.pieces.first?.id { s.order(id, .fight(target: 0, left: 0)) }
        for _ in 0..<(30 * 4) { s.step(dt: 1 / 30, cursor: nil); if !s.shots.isEmpty { shot = true } }
        ok(shot, "눈싸움 하기: snowballs fly")
        ok(s.pieces.count == 2, "a snowball fight breaks nobody")

        // 11. everything stays on the screen
        var inside = true
        for pc in s.pieces where pc.x - pc.width < -0.5 || pc.x + pc.width > Double(s.width) + 0.5 { inside = false }
        ok(inside, "things you made stay on the screen")

        // 12. saving and loading
        let saved = s.savedPieces()
        let data = try? JSONSerialization.data(withJSONObject: saved)
        let back = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [[String: Any]] } ?? []
        let s2 = scene(440, 200)
        s2.loadPieces(back)
        ok(s2.pieces.count == s.pieces.count && zip(s2.pieces, s.pieces).allSatisfy { $0.decor == $1.decor && $0.radii == $1.radii },
           "saved and loaded (other screen size too)")

        // 13. a friend's snowman visits and leaves
        s = scene()
        placeMoongge(s, 150, 60)
        s.visit(name: "눈송이")
        var waved2 = false
        for _ in 0..<(30 * 20) { s.step(dt: 1 / 30, cursor: nil); if s.playBubbles.contains(where: { $0.name == "눈송이" }) { waved2 = true } }
        ok(waved2 && s.visitors.isEmpty, "a friend's snowman walks in, waves with the nickname, and leaves")

        print(bad == 0 ? "ok: \(n) checks" : "\(bad) of \(n) problems")
        return bad == 0 ? 0 : 1
    }

    // MARK: - Shots

    static func shot(_ kind: String, to path: String) -> Int32 {
        if kind == "howto" {
            guard let img = HowTo.image(scale: 4) else { return 1 }
            return Offscreen.writePNG(img, to: URL(fileURLWithPath: path)) ? 0 : 1
        }
        let aw = 220, ah = 124, S = 2 * Tuning.artPoint
        let s = scene(aw, ah, seed: 9)
        s.settle(aw * 6)
        switch kind {
        case "play":
            // a 3-ball snowman and a 2-ball one chatting, a ball rolling over the snow
            let a = ball(s, at: 120, r: 9)!
            s.decorate(a) { $0 = MadeDecor(hat: .beanie, scarf: .stripe, face: .smile, arms: .twig, gloves: .pink, buttons: .navy) }
            if let i = s.index(of: a) { s.pieces[i].radii = [9, 7, 5] }
            let b = ball(s, at: 168, r: 7)!
            if let i = s.index(of: b) {
                s.pieces[i].radii = [7, 5]
                s.pieces[i].decor = MadeDecor(hat: .earmuffs, scarf: .pink, face: .basic, arms: .twig, gloves: .none, buttons: .pink)
                s.pieces[i].facingLeft = true
                s.pieces[i].talk = Texts.chats[1].1
                s.pieces[i].talkLeft = 9
            }
            let c = ball(s, at: 30, r: 3)!
            s.grabPiece(c)
            for k in 0...40 { s.moveHeld(c, toX: 30 + Double(k), y: Double(s.ground)) }
            if let i = s.index(of: a) { s.pieces[i].action = .wave; s.pieces[i].actionAge = 0.1 }
            placeMoongge(s, 60, 75)
            run(s, 0.1)
        case "play-break":
            let a = ball(s, at: 150, r: 8)!
            s.grabPiece(a); s.moveHeld(a, toX: 150, y: 100); s.releasePiece(a, vx: 0, vy: 0)
            for _ in 0..<90 { s.step(dt: 1 / 30, cursor: nil); if s.index(of: a) == nil { break } }
            for _ in 0..<4 { s.step(dt: 1 / 30, cursor: nil) }
            placeMoongge(s, 70, 70)
            s.say(Texts.playBroke, seconds: 5)
        case "play-visit":
            placeMoongge(s, 150, 60)
            s.visit(name: "눈송이")
            run(s, 6)
        case "play-clear":
            _ = ball(s, at: 160, r: 6)
            placeMoongge(s, 40, 60)
            s.blow(snow: true, pieces: false)
            run(s, Wind.lead + Wind.seconds * 0.45)
        default:
            return 2
        }
        guard let art = Bitmap.context(width: aw, height: ah) else { return 1 }
        let p = Painter(ctx: art)
        p.rect(0, 0, aw, ah, Palette.cream)
        Offscreen.drawDesk(p, aw, ah, s.ground)
        s.render(p)
        guard let img = art.makeImage(), let out = Bitmap.context(width: aw * S, height: ah * S) else { return 1 }
        out.interpolationQuality = .none
        out.draw(img, in: CGRect(x: 0, y: 0, width: aw * S, height: ah * S))
        var said: [(tip: (x: Double, y: Double), text: String, name: String?, px: Int)] = s.playBubbles.map { ($0.tip, $0.text, $0.name, 2 * Tuning.countdownBubblePoint * 2) }
        if let tip = s.bubbleTip { said.append((tip, s.talkText, s.talkName, 2 * Tuning.bubblePoint)) }
        for b in said {
            guard let b0 = Bubble.make(b.text, name: b.name, scale: b.px) else { continue }
            let (rect, tail) = Bubble.frame(tip: b.tip, width: b0.width, height: b0.height, tipX: b0.tipX,
                                            art: Double(S), px: Double(b.px), canvasWidth: Double(aw * S), topLimit: Double(s.top * S))
            let bb = tail ? b0 : (Bubble.make(b.text, name: b.name, tail: false, scale: b.px) ?? b0)
            out.draw(bb.image, in: rect)
        }
        guard let final = out.makeImage() else { return 1 }
        return Offscreen.writePNG(final, to: URL(fileURLWithPath: path)) ? 0 : 1
    }
}
#endif
