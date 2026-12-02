#if DEVTOOLS
import CoreGraphics
import Foundation

/// Developer checks for the v1.1 play features (no window):
///   --play-check                      walk through making, rolling, stacking,
///                                     throwing, breaking, blowing, melting,
///                                     chatting and saving; prints ok/BAD
///   --render-shot <play|play-break|play-clear|howto> --out <file.png>
/// UserDefaults in memory only, for checks.
final class MemoryDefaults: UserDefaults {
    private var m: [String: Any] = [:]
    override func object(forKey k: String) -> Any? { m[k] }
    override func set(_ v: Any?, forKey k: String) { m[k] = v }
    override func set(_ v: Int, forKey k: String) { m[k] = v }
    override func set(_ v: Bool, forKey k: String) { m[k] = v }
    override func set(_ v: Double, forKey k: String) { m[k] = v }
    override func removeObject(forKey k: String) { m[k] = nil }
    override func string(forKey k: String) -> String? { m[k] as? String }
    override func integer(forKey k: String) -> Int { m[k] as? Int ?? 0 }
    override func bool(forKey k: String) -> Bool { m[k] as? Bool ?? false }
    override func double(forKey k: String) -> Double { m[k] as? Double ?? 0 }
    override func array(forKey k: String) -> [Any]? { m[k] as? [Any] }
    override func data(forKey k: String) -> Data? { m[k] as? Data }
}

enum PlayDev {
    static func run(_ args: [String]) -> Int32? {
        if args.contains("--play-check") { return check() }
        if args.contains("--play-bench") { return bench() }
        if args.contains("--day-check") { return dayCheck() }
        if args.contains("--font-check") { return TouchDev.fontCheck() }
        if let i = args.firstIndex(of: "--render-shot"), i + 1 < args.count {
            let kind = args[i + 1]
            guard ["play", "play-break", "play-clear", "play-visit", "howto", "mood-sleepy", "mood-working", "mood-cheer",
                   "mood-angry", "holiday", "countdown-big", "size-small", "size-large",
                   "moongge-menu", "pet", "tickle", "quote", "bubble-small", "bubble-normal", "bubble-large", "friend-snowball", "visit-fight"].contains(kind) else { return nil }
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

        // 2b. on a window top: rolling eats that window's snow, and balls join there too
        do {
            let w = scene()
            let t = TopPiles()
            // 660 x 372 pt screen, 3 pt per art px: window cols 50..170, top at art 60
            t.update(windows: [WinRect(id: 1, frame: CGRect(x: 150, y: 90, width: 360, height: 90))],
                     screenFrame: CGRect(x: 0, y: 0, width: 660, height: 372), art: 3, topLimit: 118, floorY: 6, now: 0)
            w.tops = t
            for _ in 0..<12 { for x in 55..<165 { _ = t.catchFlake(x: Double(x) + 0.5, prevY: 100, y: 50) } }
            let snowBefore = t.totalSnow
            let floorBefore = w.heights.reduce(0, +)
            let wb = ball(w, at: 20, r: 2)!
            w.grabPiece(wb)
            w.moveHeld(wb, toX: 60, y: 90)
            for k in 0...90 { w.moveHeld(wb, toX: 60 + Double(k), y: 61) }
            let wr = w.pieces[w.index(of: wb)!].radii[0]
            ok(wr > 5, "rolling on a window top grows the ball (2 -> \(String(format: "%.1f", wr)))")
            ok(t.totalSnow < snowBefore, "it takes the window's snow (\(snowBefore) -> \(t.totalSnow))")
            ok(w.heights.reduce(0, +) == floorBefore, "the floor bank is not touched")
            w.releasePiece(wb, vx: 0, vy: 0)
            run(w, 1.5)
            let rest = w.pieces[w.index(of: wb)!]
            ok(rest.resting && rest.y > 55, "let go on the window: it stays up there (y \(Int(rest.y)))")
            let second = ball(w, at: 20, r: 3)!
            w.grabPiece(second)
            w.moveHeld(second, toX: rest.x, y: rest.y + rest.height + 8)
            w.releasePiece(second, vx: 0, vy: 0)
            run(w, 1.5)
            ok(w.index(of: second) == nil && (w.pieces[w.index(of: wb)!].radii.count == 2),
               "a ball dropped on it up there joins into a snowman")
        }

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

        // 14. v1.2: touching Moongge, today's lines, 바로 세우기, Moongge's menu
        TouchDev.check(ok)
        TouchDev.menuCheck(ok)
        // 15. snowball fights with friends (visiting snowman, real friends' snowballs)
        TouchDev.friendsCheck(ok)

        print(bad == 0 ? "ok: \(n) checks" : "\(bad) of \(n) problems")
        return bad == 0 ? 0 : 1
    }

    /// Time per frame (step + draw) on a 1728x1117-point screen (576x372 art px)
    /// with heavy snow, 8 snowmen and snow on 10 window tops.
    static func bench() -> Int32 {
        let s = SnowScene(width: 576, height: 372, ground: 6, top: 362, seed: 3)
        s.spawnPerSecond = Tuning.snowLevels.last!.rate
        s.settle(576 * 8)
        for k in 0..<8 { _ = ball(s, at: 30 + Double(k) * 68, r: 7); if let i = s.pieces.indices.last { s.pieces[i].radii = [7, 5, 4]; s.pieces[i].decor = MadeDecor(hat: .santa, scarf: .stripe, face: .grin, arms: .twig, gloves: .navy, buttons: .pink) } }
        let tops = TopPiles()
        let wins = (0..<10).map { WinRect(id: $0 + 1, frame: CGRect(x: 40 + $0 * 150, y: 200 + ($0 % 3) * 200, width: 500, height: 300)) }
        tops.update(windows: wins, screenFrame: CGRect(x: 0, y: 0, width: 1728, height: 1117), art: 3, topLimit: 362, floorY: 6, now: 0)
        s.tops = tops
        guard let ctx = Bitmap.context(width: 576, height: 372) else { return 1 }
        run(s, 20)
        let n = 600
        let t0 = CFAbsoluteTimeGetCurrent()
        for _ in 0..<n {
            s.step(dt: 1 / 30, cursor: nil)
            ctx.clear(CGRect(x: 0, y: 0, width: 576, height: 372))
            s.render(Painter(ctx: ctx))
            _ = ctx.makeImage()
        }
        let ms = (CFAbsoluteTimeGetCurrent() - t0) / Double(n) * 1000
        print(String(format: "%.2f ms per frame (step + draw), %d flakes, %d pieces, 30 fps -> %.1f%% of one core", ms, s.flakes.count, s.pieces.count, ms * 30 / 10))
        return 0
    }

    /// The day's rules: mood through a work day, days off, the big countdown, sizes.
    static func dayCheck() -> Int32 {
        setvbuf(stdout, nil, _IOLBF, 0)
        var bad = 0, n = 0
        func ok(_ c: Bool, _ what: String) { n += 1; if !c { bad += 1; print("BAD \(what)") } else { print("ok   \(what)") } }
        let cal = Calendar.current
        // a Wednesday
        let day = cal.date(from: DateComponents(year: 2026, month: 12, day: 2))!
        func at(_ h: Int, _ m: Int) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: day)! }
        let start = at(9, 0), off = at(18, 0), every = Tuning.overtimeEvery
        func mood(_ d: Date, up: Bool = true, work: Bool = true) -> DayMood {
            DayRules.mood(now: d, workStart: start, offWork: off, offWorkAt: up && d >= off ? off : nil, workDay: work, overtimeEvery: every)
        }
        let table: [(Date, DayMood)] = [
            (at(7, 30), .sleepy), (at(9, 5), .sleepy), (at(9, 11), .working), (at(14, 0), .working), (at(17, 59), .working),
            (at(18, 0), .cheer), (at(18, 9), .cheer), (at(18, 15), .calm), (at(18, 30), .angry(1)), (at(19, 0), .angry(2)),
            (at(19, 30), .angry(3)), (at(23, 0), .angry(3)),
        ]
        for (d, want) in table {
            let got = mood(d)
            ok(got == want, "\(cal.component(.hour, from: d)):\(String(format: "%02d", cal.component(.minute, from: d))) -> \(got)")
        }
        ok(mood(at(14, 0), work: false) == .holiday, "a day off: holiday mood all day")
        ok(mood(at(19, 0), work: false) == .holiday, "a day off: no overtime anger")
        ok(DayRules.isWorkDay(day, workDays: Tuning.defaultWorkDays), "Wednesday is a work day by default")
        let sat = cal.date(from: DateComponents(year: 2026, month: 12, day: 5))!
        ok(!DayRules.isWorkDay(sat, workDays: Tuning.defaultWorkDays), "Saturday is a day off by default")
        ok(DayRules.isWorkDay(sat, workDays: [7]), "Saturday counts when picked")
        ok(DayRules.countdownText(left: 89 * 60, big: true) == "퇴근까지 89분", "big countdown: 퇴근까지 89분")
        ok(DayRules.countdownText(left: 89 * 60, big: false) == "퇴근까지 1시간 29분", "normal countdown: 퇴근까지 1시간 29분")
        ok(DayRules.countdownText(left: 3 * 3600, big: true) == "퇴근까지 3시간", "big countdown waits until 90 minutes before")
        ok(DayRules.pinnedFrom(big: true) == 5400 && DayRules.pinnedFrom(big: false) == 3600, "big: stays up from 90 minutes, normal: from 60")
        // sizes: the same screen gets more or fewer art pixels; bank and things you made move with it
        let saved = Tuning.artPoint
        for (i, want) in [(0, 2), (1, 3), (2, 4)] { Tuning.applySize(i); ok(Tuning.artPoint == want, "size \(Tuning.sizes[i].name): \(want) points per pixel") }
        Tuning.applySize(Tuning.defaultSize)
        _ = saved
        let s = scene(300, 180)
        s.settle(300 * 6)
        let b = ball(s, at: 240, r: 5)!
        let fx = s.pieces[s.index(of: b)!].x / 300
        let total = s.heights.reduce(0, +)
        s.resize(width: 450, height: 270, ground: 9, top: 260)
        let nx = s.pieces[s.index(of: b)!].x / 450
        ok(abs(nx - fx) < 0.02, "smaller pixels: a snowball stays at the same place on screen (\(String(format: "%.2f", fx)) -> \(String(format: "%.2f", nx)))")
        ok(abs(Double(s.heights.reduce(0, +)) / 1.5 - Double(total)) < Double(total) * 0.1, "and the bank keeps its shape")
        ok(s.pieces.allSatisfy { abs($0.y - s.standY(at: $0.x, below: Double(s.top))) < 0.01 }, "and things stand on the new floor")
        // 말풍선 크기: separate from 크기, default one step smaller than v1.1
        let oldTalk = Double(Tuning.sizes[Tuning.defaultSize].bubble)
        Tuning.bubbleLevel = Tuning.defaultBubbleSize
        ok(Tuning.talkPx < oldTalk, "default bubble is smaller than v1.1 (\(Tuning.talkPx) < \(oldTalk) points per pixel)")
        Tuning.bubbleLevel = 2
        ok(Tuning.talkPx == oldTalk, "말풍선 크게 = the v1.1 size")
        for size in 0..<Tuning.sizes.count {
            Tuning.applySize(size)
            var row: [String] = []
            var prev = 0.0, grows = true
            for lv in 0..<Tuning.bubbleSizes.count {
                Tuning.bubbleLevel = lv
                if Tuning.talkPx < prev { grows = false }
                prev = Tuning.talkPx
                ok(Tuning.talkPx >= 1 && Tuning.countdownPx >= 1 && Tuning.playPx >= 1, "크기 \(Tuning.sizes[size].name) 말풍선 \(Tuning.bubbleSizes[lv].name): never below 1 point per pixel")
                row.append("\(Tuning.bubbleSizes[lv].name) \(Tuning.talkPx)/\(Tuning.countdownPx)/\(Tuning.playPx)")
            }
            ok(grows, "크기 \(Tuning.sizes[size].name): " + row.joined(separator: ", ") + " (talk/countdown/snowmen)")
            let big = Tuning.bigCountdownBubblePoint
            Tuning.bubbleLevel = 0
            ok(Tuning.bigCountdownBubblePoint == big && big == Tuning.sizes[size].big, "the big countdown keeps its size (\(big))")
        }
        Tuning.applySize(Tuning.defaultSize)
        Tuning.bubbleLevel = Tuning.bubbleOff
        ok(Tuning.bubblesOff && Tuning.showsTalk(Texts.greeting) && !Tuning.showsTalk("물 한 잔 마시고 와") && !Tuning.showsTalk(Texts.goHome),
           "말풍선 끄기: only the off-work greeting stays")
        Tuning.bubbleLevel = Tuning.defaultBubbleSize
        offWorkSizeCheck(ok)

        print(bad == 0 ? "ok: \(n) checks" : "\(bad) of \(n) problems")
        return bad == 0 ? 0 : 1
    }

    /// A store kept in memory only (the checks write nothing to this Mac's settings).
    static func memoryStore() -> Store {
        let st = Store(defaults: MemoryDefaults())
        st.workDays = Set(1...7)   // every day is a work day here
        st.offWorkMinutes = 0      // off-work came already (00:00)
        return st
    }

    /// The off-work snowman's size is fixed for the day: relaunching or
    /// coming back from hiding does not grow it, friends get the same.
    static func offWorkSizeCheck(_ ok: (Bool, String) -> Void) {
        let st = memoryStore()
        let a = AppDelegate(testOffWorkSeconds: nil, overtimeEvery: nil, friendsServer: "fake", store: st)
        a.devSet(seconds: 5400)
        a.devTick()
        ok(a.devSnowmanUp && a.snowmanLevelForFriends == 1 && st.offWorkLevel(for: a.devDay) == 1,
           "off-work after 1.5 hours on: size 1, kept for today")
        a.devSet(seconds: 3 * 3600)
        a.devTick()
        ok(a.snowmanLevelForFriends == 1, "on after off-work: still size 1")
        st.save(seconds: 6 * 3600, day: a.devDay)
        let b = AppDelegate(testOffWorkSeconds: nil, overtimeEvery: nil, friendsServer: "fake", store: st)
        b.devSet(seconds: st.seconds(for: b.devDay))
        b.devTick()
        ok(b.devSnowmanUp && b.snowmanLevelForFriends == 1, "after a relaunch (6 hours counted): still size 1, friends get 1")

        let st2 = memoryStore()
        let c = AppDelegate(testOffWorkSeconds: nil, overtimeEvery: nil, friendsServer: "fake", store: st2)
        c.devSet(seconds: 5400, hidden: true)
        c.devTick()
        ok(!c.devSnowmanUp && st2.offWorkLevel(for: c.devDay) == 1, "hidden at off-work: no snowman yet, size 1 fixed")
        c.devSet(seconds: 4 * 3600, hidden: false)
        c.devTick()
        ok(c.devSnowmanUp && c.snowmanLevelForFriends == 1, "back from hiding later: size 1, not 2")

        let st3 = memoryStore()
        st3.saveOffWorkLevel(3, day: "2000-01-01")
        let d = AppDelegate(testOffWorkSeconds: nil, overtimeEvery: nil, friendsServer: "fake", store: st3)
        d.devSet(seconds: 2 * 3600 + 60)
        d.devTick()
        ok(d.snowmanLevelForFriends == 2, "an old day's size is not used (2 hours on today: size 2)")
        st3.offWorkMinutes = 24 * 60 - 1
        d.devTick()
        let late = Calendar.current.component(.hour, from: Date()) == 23 && Calendar.current.component(.minute, from: Date()) == 59
        ok(late || (!d.devSnowmanUp && st3.offWorkLevel(for: d.devDay) == nil), "off-work moved later: the kept size is cleared")
    }

    // MARK: - Shots

    static func shot(_ kind: String, to path: String) -> Int32 {
        if kind == "howto" {
            guard let img = HowTo.image(scale: 4) else { return 1 }
            return Offscreen.writePNG(img, to: URL(fileURLWithPath: path)) ? 0 : 1
        }
        var aw = 220, ah = 124
        if kind.hasPrefix("size-") {
            // the same 660x372-point screen at another 크기
            Tuning.applySize(kind == "size-small" ? 0 : 2)
            aw = 660 / Tuning.artPoint; ah = 372 / Tuning.artPoint
        }
        if kind == "moongge-menu" { ah = 190 }
        if kind.hasPrefix("bubble-") { Tuning.bubbleLevel = ["bubble-small": 0, "bubble-normal": 1, "bubble-large": 2][kind] ?? 1 }
        defer { Tuning.applySize(Tuning.defaultSize); Tuning.bubbleLevel = Tuning.defaultBubbleSize }
        let S = 2 * Tuning.artPoint
        let s = scene(aw, ah, seed: 9)
        s.settle(aw * 6)
        var countdownPx: Int?
        var cursor: (Int, Int)?
        var menuAt: (Int, Int)?
        switch kind {
        case "mood-sleepy", "mood-working", "mood-cheer", "mood-angry", "holiday":
            s.mood = ["mood-sleepy": .sleepy, "mood-working": .working, "mood-cheer": .cheer, "mood-angry": .angry(3), "holiday": .holiday][kind]!
            placeMoongge(s, 90, 55)
            if kind == "mood-cheer" || kind == "mood-angry" { s.buildSnowman(radius: 10, greet: false, animate: false) }
            if kind == "mood-cheer" {
                let a = ball(s, at: 40, r: 7)!
                if let i = s.index(of: a) { s.pieces[i].radii = [7, 5]; s.pieces[i].decor = MadeDecor(hat: .ribbon, scarf: .pink, face: .smile, arms: .twig) }
            }
            if kind == "mood-angry" { s.overtime(level: 3) }
            if kind == "holiday" { s.countdownText = Texts.holiday; s.hovering = true; countdownPx = Int((2 * Tuning.countdownPx).rounded()) }
            if kind == "mood-sleepy" { s.resting = false }
            run(s, 0.4)
            if kind == "mood-angry" { s.say(Texts.goHomeLevels[2], seconds: 5) }
        case "countdown-big":
            placeMoongge(s, 70, 55)
            s.countdownText = DayRules.countdownText(left: 89 * 60, big: true)
            s.countdownPinned = true
            s.countdownBig = true
            s.mood = .working
            s.setDayBall(radius: 9)
            run(s, 0.1)
            countdownPx = 2 * Tuning.bigCountdownBubblePoint
        case "size-small", "size-large":
            placeMoongge(s, Double(aw) * 0.3, Double(ah) * 0.45)
            let a = ball(s, at: Double(aw) * 0.7, r: 7)!
            if let i = s.index(of: a) { s.pieces[i].radii = [7, 5, 4]; s.pieces[i].decor = MadeDecor(hat: .beanie, scarf: .sky, face: .smile, arms: .twig, gloves: .pink, buttons: .navy) }
            s.countdownText = Texts.countdown(3 * 3600 + 18 * 60)
            s.hovering = true
            s.mood = .working
            run(s, 0.1)
            countdownPx = Int((2 * Tuning.countdownPx).rounded())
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
        case "pet":
            let a = ball(s, at: 170, r: 7)!
            if let i = s.index(of: a) { s.pieces[i].radii = [7, 5]; s.pieces[i].decor = MadeDecor(hat: .earmuffs, scarf: .pink, face: .grin) }
            placeMoongge(s, 100, 58)
            run(s, 0.3)
            s.pet()
            run(s, 1.1)
            cursor = (Int(s.mx) + 5, s.moonggeBottom + 5)
        case "tickle":
            placeMoongge(s, 100, 58)
            s.mood = .calm
            run(s, 0.3)
            s.poke()
            s.tickle()
            run(s, 0.25)
            cursor = (Int(s.mx) + 5, s.moonggeBottom + 5)
        case "quote":
            placeMoongge(s, 90, 58)
            s.mood = .working
            run(s, 0.3)
            s.say("물 한 잔 마시고 와", seconds: 5, then: Texts.onToday(3 * 3600 + 12 * 60), nextSeconds: 3)
            run(s, 0.1)
        case "bubble-small", "bubble-normal", "bubble-large":
            let a = ball(s, at: 150, r: 7)!
            if let i = s.index(of: a) {
                s.pieces[i].radii = [7, 5]
                s.pieces[i].decor = MadeDecor(hat: .beanie, scarf: .sky, face: .smile)
                s.pieces[i].talk = Texts.chats[0].0
                s.pieces[i].talkLeft = 9
            }
            placeMoongge(s, 60, 60)
            s.mood = .calm
            run(s, 0.1)
            s.say("물 한 잔 마시고 와", seconds: 5)
        case "friend-snowball":
            placeMoongge(s, 120, 58)
            s.mood = .calm
            run(s, 0.3)
            s.incomingSnowball(from: "눈송이")
            for _ in 0..<120 { s.step(dt: 1 / 30, cursor: nil); if s.talkName != nil { break } }
            for _ in 0..<2 { s.step(dt: 1 / 30, cursor: nil) }
        case "visit-fight":
            placeMoongge(s, 60, 78)
            s.mood = .calm
            s.visit(name: "눈송이")
            run(s, 6)
            if let i = s.visitors.indices.first {
                s.visitors[i].phase = 3; s.visitors[i].hits = 1; s.visitors[i].phaseAge = 0
                s.visitors[i].talk = Texts.fightHit[0]; s.visitors[i].talkLeft = 5
                s.shots.append(s.aimedShot(fromX: s.visitors[i].x, fromY: 30, toX: s.mx, toY: s.my + 8, to: Shot.Target.moongge))
            }
            for _ in 0..<12 { s.step(dt: 1 / 30, cursor: nil) }
        case "moongge-menu":
            placeMoongge(s, 40, 150)
            s.mood = .calm
            run(s, 0.2)
            cursor = (Int(s.mx) + 7, s.moonggeBottom + 9)
            menuAt = cursor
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
        if let c = cursor, menuAt == nil { p.cursor(tipX: c.0, tipY: c.1) }
        guard let img = art.makeImage(), let out = Bitmap.context(width: aw * S, height: ah * S) else { return 1 }
        out.interpolationQuality = .none
        out.draw(img, in: CGRect(x: 0, y: 0, width: aw * S, height: ah * S))
        var said: [(tip: (x: Double, y: Double), text: String, name: String?, px: Int)] = s.playBubbles.map { ($0.tip, $0.text, $0.name, Int((2 * Tuning.playPx).rounded())) }
        if let tip = s.bubbleTip { said.append((tip, s.talkText, s.talkName, Int((2 * Tuning.talkPx).rounded()))) }
        else if let px = countdownPx, let tip = s.countdownTip, let t = s.countdownText { said.append((tip, t, nil, px)) }
        for b in said {
            guard let b0 = Bubble.make(b.text, name: b.name, scale: b.px) else { continue }
            let (rect, tail) = Bubble.frame(tip: b.tip, width: b0.width, height: b0.height, tipX: b0.tipX,
                                            art: Double(S), px: Double(b.px), canvasWidth: Double(aw * S), topLimit: Double(s.top * S))
            let bb = tail ? b0 : (Bubble.make(b.text, name: b.name, tail: false, scale: b.px) ?? b0)
            out.draw(bb.image, in: rect)
        }
        if let m = menuAt {
            let menu = TouchDev.appMenu(info: Texts.countdown(3 * 3600 + 18 * 60))
            p.cursor(tipX: m.0, tipY: m.1)
            guard let img2 = art.makeImage() else { return 1 }
            out.draw(img2, in: CGRect(x: 0, y: 0, width: aw * S, height: ah * S))
            TouchDev.drawMenu(menu, in: out, x: CGFloat(m.0 * S + 6), top: CGFloat(m.1 * S - 6), scale: 2)
        }
        guard let final = out.makeImage() else { return 1 }
        return Offscreen.writePNG(final, to: URL(fileURLWithPath: path)) ? 0 : 1
    }
}
#endif
