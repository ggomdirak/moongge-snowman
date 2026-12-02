#if DEVTOOLS
import AppKit
import CoreText

/// Developer checks for v1.2 (no window):
///   part of --play-check: petting, quick clicks, double click, today's
///                         lines, 눈사람 바로 세우기, Moongge's menu
///   --font-check          every letter in our pixel-drawn lines has a drawing
enum TouchDev {
    // MARK: - Checks (run from --play-check)

    static func check(_ ok: (Bool, String) -> Void) {
        // petting: rubbing left and right over Moongge, no press
        var pd = PetDetector()
        var petted = false, t = 0.0
        for k in 0..<60 {
            t += 1 / 30
            let x = sin(Double(k) / 30 * 2 * .pi * 2.2) * 5     // 2.2 rubs a second, 5 px each way
            if pd.feed(x: x, now: t) { petted = true }
        }
        ok(petted, "rubbing left and right over Moongge: petting")
        pd = PetDetector(); petted = false; t = 0
        for k in 0..<90 { t += 1 / 30; if pd.feed(x: -9 + Double(k) * 0.2, now: t) { petted = true } }
        ok(!petted, "passing over once: not petting")
        pd = PetDetector(); petted = false; t = 0
        for k in 0..<120 { t += 1 / 30; if pd.feed(x: k % 2 == 0 ? 0.4 : -0.4, now: t) { petted = true } }
        ok(!petted, "a shaking hand (tiny moves): not petting")
        pd = PetDetector(); petted = false; t = 0
        for k in 0..<240 { t += 1 / 30; if pd.feed(x: sin(Double(k) / 30 * 2 * .pi * 0.25) * 6, now: t) { petted = true } }
        ok(!petted, "slow back and forth (one turn in 2 s): not petting")

        let s = PlayDev.scene()
        PlayDev.placeMoongge(s, 80, 60)
        PlayDev.run(s, 0.2)
        s.pet()
        ok(s.touch.pet > 0 && s.blush > 0, "petted: happy eyes and hearts")
        let px = s.mx
        PlayDev.run(s, 1)
        ok(abs(s.mx - px) < 0.01, "and Moongge holds still while petted")
        PlayDev.run(s, Tuning.petSeconds + 3)
        ok(s.touch.pet == 0, "petting wears off")

        // quick clicks
        var tc = TapCounter()
        let gap = 0.4
        var events: [TapCounter.Event] = []
        for k in 0..<10 { if let e = tc.tap(now: Double(k) * 0.2, gap: gap) { events.append(e) } }
        ok(events == [.tickle, .sulk, .blizzard], "10 quick clicks: 간지러워 at 3, back turned at 5, snowstorm at 10 (\(events))")
        ok(tc.poll(now: 10) == nil, "and no double-click line after them")
        tc = TapCounter()
        _ = tc.tap(now: 0, gap: gap); _ = tc.tap(now: 0.2, gap: gap)
        ok(tc.poll(now: 0.3) == nil && tc.poll(now: 0.7) == .quote, "double click: today's line once the click gap passes")
        ok(tc.poll(now: 0.8) == nil, "only once")
        tc = TapCounter()
        _ = tc.tap(now: 0, gap: gap); _ = tc.tap(now: 1, gap: gap); _ = tc.tap(now: 2, gap: gap)
        ok(tc.count == 1 && tc.poll(now: 3) == nil, "slow clicks are not counted together")

        let s2 = PlayDev.scene()
        PlayDev.placeMoongge(s2, 100, 60)
        PlayDev.run(s2, 0.2)
        s2.tickle()
        ok(s2.talkText == Texts.tickled && s2.tickleShake != 0, "3 clicks: 간지러워 and a wiggle")
        PlayDev.run(s2, 3)
        s2.sulk()
        ok(s2.backColors != nil, "5 clicks: Moongge turns its back")
        PlayDev.run(s2, Tuning.sulkSeconds + 0.1)
        ok(s2.backColors == nil, "and turns around again after \(Tuning.sulkSeconds) s")
        let f0 = s2.flakes.count
        s2.startBlizzard()
        PlayDev.run(s2, 1)
        ok(s2.flakes.count > f0 + 100, "10 clicks: a snowstorm (\(f0) -> \(s2.flakes.count) flakes)")
        PlayDev.run(s2, 12)
        ok(s2.touch.blizzard == 0 && s2.flakes.count < 50, "the snowstorm ends and settles (\(s2.flakes.count) left)")
        s2.say("하나", seconds: 1, then: "둘", nextSeconds: 1)
        PlayDev.run(s2, 1.2)
        ok(s2.talkText == "둘", "today's line, then the time-on line")

        // today's lines
        let all = Quotes.lines.values.flatMap { $0 }
        ok(all.count == 30 && Set(all).count == 30, "30 different lines (\(all.count))")
        ok(Quotes.Slot.allCases.allSatisfy { (Quotes.lines[$0]?.count ?? 0) >= 4 }, "every part of the day has lines")
        let emoji = all.filter { $0.unicodeScalars.contains { $0.properties.isEmojiPresentation } }
        ok(emoji.isEmpty, "no emoji")
        ok(all.allSatisfy { $0.allSatisfy(PixelFont.canDraw) }, "every letter has a pixel drawing")
        ok(all.allSatisfy { PixelFont.width($0) <= 200 }, "every line fits one bubble")
        ok(Quotes.slot(minute: 9 * 60 + 30, workStart: 540, offWork: 1080) == .morning
           && Quotes.slot(minute: 12 * 60, workStart: 540, offWork: 1080) == .lunch
           && Quotes.slot(minute: 15 * 60, workStart: 540, offWork: 1080) == .afternoon
           && Quotes.slot(minute: 17 * 60 + 10, workStart: 540, offWork: 1080) == .evening
           && Quotes.slot(minute: 22 * 60, workStart: 540, offWork: 1080) == .evening, "parts of the day: 9:30 morning, 12 lunch, 15 afternoon, 17:10 evening")
        var qp = QuotePicker()
        var rng = SplitMix(state: 3)
        var prev = "", repeats = 0
        var seen = Set<String>()
        for k in 0..<400 {
            let slot = Quotes.Slot.allCases[k / 80]
            let q = qp.pick(slot, using: &rng)
            if q == prev { repeats += 1 }
            prev = q
            seen.insert(q)
        }
        ok(repeats == 0, "never the same line twice in a row (400 picks)")
        ok(seen.count == 30, "all 30 lines come up (\(seen.count))")
        ok(Texts.onToday(3 * 3600 + 12 * 60) == "오늘 3시간 12분 같이 있었어" && Texts.onToday(5 * 60) == "오늘 5분 같이 있었어", "time on today: 오늘 3시간 12분 같이 있었어")

        // 눈사람 바로 세우기
        let s3 = PlayDev.scene()
        s3.buildSnowman(radius: 10, greet: false, animate: false)
        ok(s3.buildInstantSnowman(balls: 2) && s3.pieces.last?.radii.count == 2, "바로 세우기 두 칸: a 2-ball snowman")
        ok(s3.buildInstantSnowman(balls: 3) && s3.pieces.last?.radii.count == 3, "바로 세우기 세 칸: a 3-ball snowman")
        ok(s3.pieces.allSatisfy { p in MadeDecor.Kind.allCases.contains { p.decor.index($0) != 0 } }, "dressed at random (something on)")
        while s3.pieces.count < Tuning.playMax { s3.buildInstantSnowman(balls: 3) }
        ok(!s3.buildInstantSnowman(balls: 2) && s3.pieces.count == Tuning.playMax, "keeps the limit of \(Tuning.playMax)")
        PlayDev.run(s3, 2)
        ok(s3.pieces.allSatisfy { $0.resting && $0.x - $0.width >= 0 && $0.x + $0.width <= Double(s3.width) },
           "all standing, on the screen")
        let sx = Double(s3.snowman!.x)
        ok(s3.pieces.prefix(2).allSatisfy { abs($0.x - sx) > Double(s3.snowman!.rb) }, "not on top of the off-work snowman")
        let saved = s3.savedPieces()
        ok(saved.count == Tuning.playMax, "saved like the others")
    }

    /// Snowball fights with friends (a visiting snowman here, real friends' snowballs).
    static func friendsCheck(_ ok: (Bool, String) -> Void) {
        // a visiting friend's snowman: hit it, it throws back, then goes home
        let s = PlayDev.scene()
        PlayDev.placeMoongge(s, 150, 50)
        s.visit(name: "눈송이")
        PlayDev.run(s, 6)
        guard let v0 = s.visitors.first, v0.phase == 1 else { ok(false, "the visitor arrived"); return }
        func throwAt() {
            guard let v = s.visitors.first else { return }
            PlayDev.placeMoongge(s, v.x + (v.x > 60 ? -50 : 50), 50)
            guard s.dropBallFromMoongge(), let id = s.pieces.last?.id else { return }
            PlayDev.run(s, 1.2)
            guard let i = s.index(of: id) else { return }
            s.pieces[i].radii = [3]
            s.grabPiece(id)
            let from = s.pieces[s.index(of: id)!]
            s.moveHeld(id, toX: from.x, y: Double(s.ground) + 14)
            s.releasePiece(id, vx: (v.x - from.x) * 2.2, vy: 30)
        }
        var phases: [Int] = [], shotAtMoongge = false, hitLines = 0, maxHits = 0
        for round in 0..<Tuning.visitorFightRounds {
            throwAt()
            for _ in 0..<(30 * 3) {
                s.step(dt: 1 / 30, cursor: nil)
                if let v = s.visitors.first { phases.append(v.phase); maxHits = max(maxHits, v.hits) }
                if s.shots.contains(where: { $0.to == Shot.Target.moongge }) { shotAtMoongge = true }
                if Texts.fightHit.contains(s.talkText), s.bubbleTip != nil { hitLines += 1 }
            }
            if round == 0 { ok(phases.contains(3), "a snowball hits the visiting snowman: the fight starts") }
        }
        ok(shotAtMoongge, "it throws back at Moongge")
        ok(hitLines > 0, "Moongge gets hit and says so")
        var bye = false
        for _ in 0..<(30 * 12) { s.step(dt: 1 / 30, cursor: nil); if s.playBubbles.contains(where: { $0.text == Texts.visitorBye }) { bye = true } }
        ok(maxHits == Tuning.visitorFightRounds, "you hit it \(maxHits) times")
        ok(bye && s.visitors.isEmpty, "after \(Tuning.visitorFightRounds) hits: \"\(Texts.visitorBye)\" and it leaves")
        // hit once, then nothing: it still goes home
        let s1 = PlayDev.scene()
        PlayDev.placeMoongge(s1, 150, 50)
        s1.visit(name: "콩떡")
        PlayDev.run(s1, 6)
        if let i = s1.visitors.indices.first { s1.visitors[i].phase = 3; s1.visitors[i].hits = 1; s1.visitors[i].phaseAge = 0 }
        PlayDev.run(s1, Tuning.visitorFightIdle + 8)
        ok(s1.visitors.isEmpty, "you stop throwing: it goes home anyway")

        // a real friend's snowball flies in and hits Moongge (or the off-work snowman)
        let s2 = PlayDev.scene()
        PlayDev.placeMoongge(s2, 90, 60)
        PlayDev.run(s2, 0.3)
        s2.incomingSnowball(from: "눈송이")
        var said = false
        for _ in 0..<(30 * 3) { s2.step(dt: 1 / 30, cursor: nil); if s2.talkName == "눈송이" && s2.talkText == Texts.snowballFrom { said = true } }
        ok(said && s2.shots.isEmpty, "a friend's snowball hits Moongge: \"눈송이 \(Texts.snowballFrom)\"")
        let s3 = PlayDev.scene()
        s3.buildSnowman(radius: 10, greet: false, animate: false)
        PlayDev.placeMoongge(s3, 40, 70)
        PlayDev.run(s3, 0.3)
        s3.incomingSnowball(from: "호빵")
        var said3 = false
        for _ in 0..<(30 * 3) { s3.step(dt: 1 / 30, cursor: nil); if s3.talkName == "호빵" { said3 = true } }
        ok(said3 && s3.shots.isEmpty && s3.snowman != nil, "after off-work it hits the off-work snowman")
        s3.throwAway()
        PlayDev.run(s3, 3)
        ok(s3.shots.isEmpty, "Moongge's snowball to a friend flies off the screen")
        // a friend's snowball that misses (Moongge walked off): it still says who threw it
        let s4 = PlayDev.scene()
        PlayDev.placeMoongge(s4, 30, 60)
        PlayDev.run(s4, 0.3)
        s4.incomingSnowball(from: "귤")
        PlayDev.placeMoongge(s4, 200, 60)
        var said4 = false, hit4 = false
        for _ in 0..<(30 * 5) {
            s4.step(dt: 1 / 30, cursor: nil)
            if s4.blush > 1.2 { hit4 = true }
            if s4.talkName == "귤" && s4.talkText == Texts.snowballFrom { said4 = true }
        }
        ok(!hit4 && said4 && s4.shots.isEmpty, "a friend's snowball that misses still says \"귤 \(Texts.snowballFrom)\"")

        // snowballs that come while hidden (⌃⌥⌘B) are kept, newest 10, today only
        let d = AppDelegate(testOffWorkSeconds: nil, overtimeEvery: nil, friendsServer: "fake", store: PlayDev.memoryStore())
        d.devSet(hidden: true)
        for i in 0..<12 { d.devFriendEvent(.snowball("친구\(i)", "id\(i)")) }
        var held = d.devHeld
        ok(held.items.count == Tuning.heldSnowballsMax && held.items.first?.name == "친구2" && held.items.last?.name == "친구11",
           "hidden: 12 snowballs come, the newest 10 are kept")
        let back = held.take(day: d.devDay)
        ok(back.count == 10 && back.first?.id == "id2" && held.items.isEmpty, "on return: 10 fly in, oldest first, then the list is empty")
        var old = HeldSnowballs()
        old.add(name: "콩떡", id: "x", day: "2000-01-01")
        ok(old.take(day: d.devDay).isEmpty, "a snowball kept from another day is not shown")
        d.devSet(hidden: false)
        d.devFriendEvent(.snowball("호빵", "y"))
        ok(d.devHeld.items.count == Tuning.heldSnowballsMax && d.devHeld.items.last?.name == "친구11", "not hidden: nothing more is kept (it flies in right away)")

        let list = [Friend(friendId: "a", nickname: "눈송이", state: .working, snowman: 0)]
        let shown = Friends.knownSnowballs(["a", "zzz", "", "a"], in: list).map(\.shownName)
        ok(shown == ["눈송이", "눈송이"], "snowballs from ids not in the friend list are ignored")
    }

    /// Moongge's menu, read from the same builder the app uses.
    static func menuCheck(_ ok: (Bool, String) -> Void) {
        let d = AppDelegate(testOffWorkSeconds: nil, overtimeEvery: nil, daySpeed: 2, friendsServer: "fake")
        let m = d.moonggeMenu(for: nil, info: Texts.countdown(3 * 3600 + 18 * 60))
        let titles = m.items.filter { !$0.isSeparatorItem }.map(\.title)
        let want = [Texts.countdown(3 * 3600 + 18 * 60), Texts.giveBall, Texts.buildNowMenu, Texts.workMode, Texts.hide,
                    Texts.snowMenu, Texts.blowMenu, Texts.pause, Texts.sizeMenu, Texts.wallpaperMenu, Texts.quoteMenu, Texts.fullMenu]
        let inOrder = zip(titles, want).allSatisfy { $0.hasPrefix($1) } && titles.count == want.count
        ok(inOrder, "Moongge's menu: " + titles.joined(separator: " / "))
        let build = m.items.first { $0.title == Texts.buildNowMenu }?.submenu?.items.map(\.title) ?? []
        ok(build == [Texts.buildTwo, Texts.buildThree, Texts.buildAny], "바로 세우기 ▸ 두 칸 · 세 칸 · 아무거나")
        let blow = m.items.first { $0.title == Texts.blowMenu }?.submenu?.items.map(\.title) ?? []
        ok(blow == [Texts.blowSnow, Texts.blowPlay], "후~ 치우기 ▸ 쌓인 눈 · 놀이 눈사람")
        let work = m.items.first { $0.title == Texts.workMode }
        ok(work?.keyEquivalent == "w" && work?.keyEquivalentModifierMask == [.control, .option, .command], "일할 때 모드 shows ⌃⌥⌘W")
        d.devSet(keysOK: false)
        let m2 = d.moonggeMenu(for: nil, info: "x")
        let noKeys = m2.items.filter { $0.title == Texts.workMode || $0.title == Texts.hide }
        ok(noKeys.count == 2 && noKeys.allSatisfy { $0.keyEquivalent.isEmpty }, "shortcuts not registered: Moongge's menu shows none (like the menu bar)")
        let wp = m.items.first { $0.title == Texts.wallpaperMenu }?.submenu?.items.filter { !$0.isSeparatorItem }.count ?? 0
        ok(wp == WinterWallpaper.allCases.count + 1, "겨울 배경화면 ▸ \(WinterWallpaper.allCases.count) pictures + 원래 배경화면으로")
    }

    // MARK: - Fonts

    /// Every line drawn with the pixel letters.
    static var pixelLines: [String] {
        var l: [String] = [Texts.hello, Texts.greeting, Texts.holiday, Texts.friendLeft, Texts.cardTitle, Texts.cardBrand,
                           Texts.howToTitle, Texts.playFull, Texts.playMade, Texts.playJoined, Texts.playBroke,
                           Texts.fightAlone, Texts.fightCheer, Texts.blownSnow, Texts.visitorHello, Texts.blownPieces,
                           Texts.wallpaperFailed, Texts.wallpaperMoving, Texts.tickled, Texts.sulked, Texts.blizzard]
        l += Texts.goHomeLevels + Texts.howToLines + Texts.fightHit + Texts.moonggeChats + Texts.petted
        l += Texts.chats.flatMap { [$0.0, $0.1] }
        l += Quotes.lines.values.flatMap { $0 }
        l += [Texts.cardTime(3725), Texts.cardTime(125), Texts.onToday(3725), Texts.onToday(60)]
        l += [3 * 3600 + 18 * 60, 3600, 59].map(Texts.countdown) + [Texts.countdownMinutes(89 * 60)]
        l += [Reel.coverHighlight, Reel.coverRest, Reel.cover2, Reel.end1, Reel.end2, Reel.doodle]
        l += Reel.scenes.flatMap { [$0.title, $0.line] }
        l += ["놀이 눈사람 · 아이템과 포즈 · 오른쪽 분홍 점: 높이"]
        l += Texts.soundLines
        return l
    }

    static func fontCheck() -> Int32 {
        var missing: [Character: [String]] = [:]
        for line in pixelLines {
            for ch in line where !PixelFont.canDraw(ch) { missing[ch, default: []].append(line) }
        }
        // the card's small letters (tag and date)
        for line in [Texts.cardTag, "2026.12.04", "#1"] {
            for ch in line where PixelFont.digits[ch] == nil { missing[ch, default: []].append(line) }
        }
        // every capital A-Z draws (keys like ⌃⌥⌘W)
        for v in UInt32(65)...UInt32(90) {
            let ch = Character(UnicodeScalar(v)!)
            if PixelFont.inline[ch] == nil { missing[ch, default: []].append("A-Z") }
        }
        for (ch, lines) in missing.sorted(by: { String($0.key) < String($1.key) }) {
            print("MISSING \(ch.debugDescription) in: \(Set(lines).sorted().prefix(3).joined(separator: " | "))")
        }
        print(missing.isEmpty ? "ok: \(pixelLines.count) lines, A-Z, card letters all drawn" : "\(missing.count) letters without a drawing")
        return missing.isEmpty ? 0 : 1
    }

    // MARK: - Menu shot

    /// A drawing of the macOS menu, rows taken from the app's own menu
    /// builder (so the picture always has the real words). Drawn at 2x.
    static func drawMenu(_ menu: NSMenu, in ctx: CGContext, x: CGFloat, top: CGFloat, scale k: CGFloat) {
        let rowH: CGFloat = 22, sepH: CGFloat = 11, padX: CGFloat = 10, w: CGFloat = 262
        let items = menu.items
        let h = items.reduce(CGFloat(10)) { $0 + ($1.isSeparatorItem ? sepH : rowH) }
        let frame = CGRect(x: x, y: top - h * k, width: w * k, height: h * k)
        ctx.saveGState()
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.setShadow(offset: CGSize(width: 0, height: -4 * k), blur: 14 * k, color: CGColor(gray: 0, alpha: 0.28))
        let path = CGPath(roundedRect: frame, cornerWidth: 9 * k, cornerHeight: 9 * k, transform: nil)
        ctx.addPath(path)
        ctx.setFillColor(CGColor(gray: 0.965, alpha: 0.98))
        ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.addPath(path)
        ctx.setStrokeColor(CGColor(gray: 0.75, alpha: 1))
        ctx.setLineWidth(k * 0.5)
        ctx.strokePath()
        func text(_ s: String, _ px: CGFloat, _ py: CGFloat, gray: CGFloat, size: CGFloat = 13, right: Bool = false) {
            let font = NSFont.systemFont(ofSize: size * k)
            let attr = NSAttributedString(string: s, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: gray, alpha: 1),
            ])
            let line = CTLineCreateWithAttributedString(attr)
            let lw = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
            ctx.textPosition = CGPoint(x: right ? px - lw : px, y: py)
            CTLineDraw(line, ctx)
        }
        var y = frame.maxY - 5 * k
        for it in items {
            if it.isSeparatorItem {
                y -= sepH * k
                ctx.setFillColor(CGColor(gray: 0.82, alpha: 1))
                ctx.fill(CGRect(x: frame.minX + padX * k, y: y + sepH * k / 2, width: (w - 2 * padX) * k, height: k * 0.75))
                continue
            }
            y -= rowH * k
            let base = y + 6 * k
            let gray: CGFloat = it.isEnabled && it.action != nil || it.submenu != nil ? 0.1 : 0.55
            if it.state == .on { text("✓", frame.minX + 8 * k, base, gray: 0.1, size: 12) }
            text(it.title, frame.minX + 24 * k, base, gray: gray)
            if it.submenu != nil { text("›", frame.maxX - 12 * k, base, gray: 0.35, size: 15, right: true) }
            if !it.keyEquivalent.isEmpty {
                let mods = it.keyEquivalentModifierMask
                var label = ""
                if mods.contains(.control) { label += "⌃" }
                if mods.contains(.option) { label += "⌥" }
                if mods.contains(.command) { label += "⌘" }
                text(label + it.keyEquivalent.uppercased(), frame.maxX - 12 * k, base, gray: 0.5, right: true)
            }
        }
        ctx.restoreGState()
    }

    static func appMenu(info: String) -> NSMenu {
        let d = AppDelegate(testOffWorkSeconds: nil, overtimeEvery: nil, daySpeed: 2, friendsServer: "fake")
        return d.moonggeMenu(for: nil, info: info)
    }
}
#endif
