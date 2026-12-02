import CoreGraphics
import Foundation

// v1.2 touching Moongge (words in Config.swift, numbers in Tuning):
//   - pet: rub the cursor left and right over Moongge (no press) and it
//     closes its eyes happily, with hearts. A press never counts, so a
//     drag is never mistaken for petting.
//   - quick clicks: 3 "간지러워", 5 turns its back for 3 s, 10 a snowstorm.
//     Every click still drops a heap of snow (펑펑) as before.
//   - double click: today's line (오늘의 한마디), then how long the app was on.
//   - 눈사람 바로 세우기: a 2- or 3-ball snowman you made, dressed at random.

/// Moongge's short reactions (seconds left of each).
struct TouchState {
    var pet = 0.0
    var tickle = 0.0
    var sulk = 0.0
    var blizzard = 0.0
    var blizzardAcc = 0.0
    var heartAge = 0.0
    var active: Bool { pet > 0 || tickle > 0 || sulk > 0 || blizzard > 0 }
    /// Moongge stays where it is (no wandering) while these last.
    var holdsStill: Bool { pet > 0 || sulk > 0 }
}

/// Counts direction turns of the cursor over Moongge. Feed it the cursor's
/// x relative to Moongge each frame while the cursor is over Moongge and
/// nothing is pressed; it says true once when that is petting.
struct PetDetector {
    private var lastX: Double?
    private var dir = 0
    private var strokeStart = 0.0
    private var turns: [Double] = []

    mutating func reset() { lastX = nil; dir = 0; turns.removeAll() }

    /// `x`: cursor x minus Moongge's middle (art px). `now`: seconds.
    mutating func feed(x: Double, now: Double) -> Bool {
        defer { lastX = x }
        guard let last = lastX else { strokeStart = x; return false }
        let dx = x - last
        guard abs(dx) > 0.05 else { return false }
        let d = dx > 0 ? 1 : -1
        if dir == 0 { dir = d; strokeStart = last; return false }
        if d != dir {
            // a turn counts only after a long enough stroke
            if abs(last - strokeStart) >= Tuning.petMinStroke { turns.append(now) }
            dir = d
            strokeStart = last
        }
        turns.removeAll { now - $0 > Tuning.petWindow }
        if turns.count >= Tuning.petTurns {
            turns.removeAll()
            return true
        }
        return false
    }
}

/// Quick clicks on Moongge. `tap` on each click; `poll` every frame (the
/// double-click line waits until no third click came).
struct TapCounter {
    enum Event: Equatable { case quote, tickle, sulk, blizzard }
    private(set) var count = 0
    private var last = -1e9
    private var quoteAt: Double?

    mutating func tap(now: Double, gap: Double) -> Event? {
        if now - last > gap { count = 0 }
        count += 1
        last = now
        quoteAt = count == 2 ? now + gap : nil
        switch count {
        case Tuning.tickleTaps: return .tickle
        case Tuning.sulkTaps: return .sulk
        case Tuning.blizzardTaps: count = 0; return .blizzard
        default: return nil
        }
    }

    mutating func poll(now: Double) -> Event? {
        guard let t = quoteAt, now >= t else { return nil }
        quoteAt = nil
        return .quote
    }
}

/// Picks today's line for this part of the day, never one of the last few.
struct QuotePicker {
    private(set) var recent: [String] = []

    mutating func pick<R: RandomNumberGenerator>(_ slot: Quotes.Slot, using rng: inout R) -> String {
        let pool = (Quotes.lines[slot] ?? []) + (slot == .any ? [] : Quotes.lines[.any] ?? [])
        let keep = min(Tuning.quoteNoRepeat, max(0, pool.count - 1))
        let fresh = pool.filter { !recent.suffix(keep).contains($0) }
        let line = fresh.randomElement(using: &rng) ?? pool.first ?? ""
        recent.append(line)
        if recent.count > 10 { recent.removeFirst(recent.count - 10) }
        return line
    }

    mutating func pick(_ slot: Quotes.Slot) -> String {
        var g = SystemRandomNumberGenerator()
        return pick(slot, using: &g)
    }
}

extension SnowScene {
    /// Moongge can react now (not carried, not blowing, not flying in).
    var canReact: Bool {
        switch mode {
        case .wander, .talking: return !resting
        default: return false
        }
    }

    // MARK: - Reactions

    func pet() {
        guard canReact, touch.sulk <= 0 else { return }
        let fresh = touch.pet <= 0
        touch.pet = Tuning.petSeconds
        blush = max(blush, 1.2)
        if fresh {
            touch.heartAge = 0
            if let line = Texts.petted.randomElement(using: &rng) { say(line, seconds: 2.5) }
        }
    }

    func tickle() {
        guard canReact else { return }
        touch.tickle = 1.0
        blush = max(blush, 1.6)
        say(Texts.tickled, seconds: 2.5)
    }

    func sulk() {
        guard canReact else { return }
        touch.sulk = Tuning.sulkSeconds
        touch.pet = 0
        say(Texts.sulked, seconds: Tuning.sulkSeconds)
    }

    /// A snowstorm across the whole screen for a moment.
    func startBlizzard() {
        touch.blizzard = Tuning.blizzardSeconds
        touch.blizzardAcc = 0
        if canReact && touch.sulk <= 0 { say(Texts.blizzard, seconds: 2.5) }
    }

    /// Say a line, then another one when it is done.
    func say(_ text: String, seconds: Double, then next: String, nextSeconds: Double) {
        say(text, seconds: seconds)
        queuedTalk = (next, nextSeconds)
    }

    func stepTouch(_ dt: Double) {
        touch.pet = max(0, touch.pet - dt)
        touch.tickle = max(0, touch.tickle - dt)
        touch.sulk = max(0, touch.sulk - dt)
        if touch.pet > 0 { touch.heartAge += dt }
        if touch.blizzard > 0 {
            let rate = Double(Tuning.blizzardFlakes) / Tuning.blizzardSeconds
            touch.blizzardAcc += rate * min(dt, touch.blizzard)
            touch.blizzard = max(0, touch.blizzard - dt)
            let cap = maxFlakes + Tuning.blizzardFlakes
            while touch.blizzardAcc >= 1 {
                touch.blizzardAcc -= 1
                guard flakes.count < cap else { continue }
                flakes.append(Flake(
                    x: Double.random(in: 0..<Double(width), using: &rng),
                    y: Double(top) + Double.random(in: 0...4, using: &rng),
                    vy: Double.random(in: 22...40, using: &rng) * fallSpeed,
                    phase: Double.random(in: 0...(2 * .pi), using: &rng),
                    amp: Double.random(in: 8...16, using: &rng),
                    big: Double.random(in: 0...1, using: &rng) < 0.35
                ))
            }
        }
    }

    // MARK: - Drawing

    /// Sulking: Moongge seen from behind (no eyes, no cheeks).
    var backColors: MoonggeColors? {
        guard touch.sulk > 0 else { return nil }
        var c = MoonggeColors()
        c.eye = c.body
        c.cheek = c.body
        return c
    }

    /// Small shake while tickled.
    var tickleShake: Int { touch.tickle > 0 ? (Int(time * 20) % 2 == 0 ? 1 : -1) : 0 }

    /// Over the drawn Moongge: happy closed eyes (^ ^) and hearts while petted.
    func drawTouch(_ p: Painter, left: Int, bottom: Int) {
        guard touch.pet > 0 else { return }
        let s = shape, W = s.w
        func col(_ x: Int) -> Int { left + (flip ? W - 1 - x : x) }
        let bodyBottom = bottom + s.legH
        func rowY(_ r: Int) -> Int { bodyBottom + (s.bodyH - 1 - r) }
        let colors = MoonggeColors()
        for ex in [5, 11] {
            for dx in 0...1 { for dr in 0...1 { p.dot(col(ex + dx), rowY(s.eyeRow + dr), colors.body) } }
            // an upside-down U: two ends low, middle high
            p.dot(col(ex - 1), rowY(s.eyeRow + 1), colors.eye)
            p.dot(col(ex), rowY(s.eyeRow), colors.eye)
            p.dot(col(ex + 1), rowY(s.eyeRow), colors.eye)
            p.dot(col(ex + 2), rowY(s.eyeRow + 1), colors.eye)
        }
        // hearts rising from the head
        // hearts rising beside the head (the bubble sits on top)
        for i in 0..<4 {
            let t = touch.heartAge - Double(i) * 0.35
            guard t > 0 else { continue }
            let y = bottom + s.legH + 6 + Int(t * 8) % 16
            let x = i % 2 == 0 ? left - 7 - (Int(t * 2) % 2) : left + W + 2 + (Int(t * 2) % 2)
            Painter.heart(p, x: x, y: y)
        }
    }

    // MARK: - 눈사람 바로 세우기

    /// Put up a snowman you made with `balls` balls (2 or 3), dressed at
    /// random, where there is room. Keeps the limit of Tuning.playMax.
    @discardableResult
    func buildInstantSnowman(balls: Int) -> Bool {
        guard pieces.count < Tuning.playMax else {
            playEvents.append(.full)
            if canReact { say(Texts.playFull, seconds: 3) }
            return false
        }
        let radii = balls >= 3 ? Tuning.instantThree : Tuning.instantTwo
        let half = (radii.max() ?? 8) + 2
        let lo = Double(left) + half, hi = Double(right) - half
        guard hi > lo else { return false }
        // try a few spots, keep the one farthest from everything standing
        var others = pieces.map { ($0.x, $0.width) }
        if let s = snowman { others.append((Double(s.x), Double(s.rb + 3))) }
        var best = (lo + hi) / 2, bestRoom = -Double.infinity
        for _ in 0..<16 {
            let x = Double.random(in: lo...hi, using: &rng)
            let room = others.map { abs($0.0 - x) - $0.1 - half }.min() ?? 1000
            if room > bestRoom { best = x; bestRoom = room }
        }
        let id = nextPieceID
        nextPieceID += 1
        var p = Piece(id: id, x: best, y: 0, radii: radii)
        p.decor = MadeDecor.random(using: &rng)
        if p.decor == MadeDecor() { p.decor.addOne(using: &rng) }
        p.y = standY(at: best, below: Double(top))
        p.action = .hop
        p.actionAge = 0
        p.actionAt = Double.random(in: 6...12, using: &rng)
        pieces.append(p)
        let c = p.center(radii.count - 1)
        for _ in 0..<18 where puffs.count < Tuning.maxPuffs {
            puffs.append(Puff(x: c.x + Double.random(in: -5...5, using: &rng), y: c.y,
                              vx: Double.random(in: -34...34, using: &rng), vy: Double.random(in: 10...44, using: &rng),
                              life: Double.random(in: 0.3...0.7, using: &rng)))
        }
        playEvents.append(.made(id))
        moonggeReact(Texts.playMade)
        return true
    }
}
