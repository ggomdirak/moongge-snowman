import CoreGraphics
import Foundation

// v1.1 "놀기": snowballs and snowmen you make yourself. They are a separate
// thing from the off-work snowman (whose size is only "time on today") and
// the rules never mix: a ball dropped on the off-work snowman bounces off,
// and nothing here is saved on a card or sent to friends.
//
//   - Hold Moongge for half a second: Moongge drops a small snowball.
//   - Drag a ball over the snow bank: it rolls, eats the snow it passes
//     and grows.
//   - Drop a ball on another ball (or a 2-ball snowman): they join into a
//     snowman of two or three balls, and it gets one decoration.
//   - Fling it: it flies. Hit a screen edge hard, or fall from high up,
//     and it breaks; the snow falls back down and piles up again.
//   - Made snowmen breathe, blink, now and then wave, hop or look around,
//     chat with a snowman nearby and start snowball fights.

/// A ball or a stack of balls (a snowman you made). Art px, y-up.
struct Piece {
    enum Action: Equatable {
        case wave, hop, look, dance, yawn
        case fight(target: Int, left: Int)
    }

    var id: Int
    /// Bottom middle.
    var x: Double
    var y: Double
    var vx = 0.0
    var vy = 0.0
    /// Ball radii from the bottom up (1: a snowball, 2-3: a snowman).
    var radii: [Double]
    var decor = MadeDecor()
    var held = false
    var flying = false
    /// Highest point of the current fall (for "fell from high: breaks").
    var apexY = 0.0
    var roll = 0.0
    /// Blown away by Moongge: leaves the screen, never breaks.
    var blown = false
    /// Bounced off the off-work snowman: this landing never breaks it.
    var gentle = false

    // life
    var age = 0.0
    var blinkAt = 3.0
    var actionAt = 8.0
    var action: Action?
    var actionAge = 0.0
    var facingLeft = false
    var talk: String?
    var talkLeft = 0.0
    var reply: (text: String, at: Double)?

    var isSnowman: Bool { radii.count >= 2 }
    var r: [Int] { radii.map { max(1, Int($0.rounded())) } }
    var width: Double { (radii.max() ?? 1) }
    /// Total height of the stack (balls overlap by 2 px).
    var height: Double {
        r.reduce(0) { $0 + 2 * Double($1) } - 2 * Double(max(0, radii.count - 1))
    }
    /// Center of ball `i` (from the bottom).
    func center(_ i: Int) -> (x: Double, y: Double) {
        var b = y
        for k in 0..<i { b += 2 * Double(r[k]) - 2 }
        return (x, b + Double(r[i]))
    }
    var topRadius: Double { Double(r.last ?? 1) }
    var resting: Bool { !held && !flying && !blown }
}

/// A small snowball thrown in a snowball fight.
struct Shot {
    var x: Double, y: Double, vx: Double, vy: Double
    /// Piece ids; `to` can also be a `Shot.Target` (negative numbers).
    var from: Int, to: Int
    var age = 0.0
    /// Moongge says this (after `sayName`) when it is hit.
    var say: String? = nil
    var sayName: String? = nil
    enum Target {
        static let moongge = -1
        static let offWorkSnowman = -2
        /// Thrown off the screen (to a real friend): hits nothing here.
        static let away = -3
    }
}

/// A friend's small snowman that walks in when the friend leaves work,
/// waves with the friend's nickname over it, and walks back out.
struct Visitor {
    var name: String
    var x: Double
    /// +1 walks right, -1 walks left (on the way in).
    var dir: Double
    var stopX: Double
    var age = 0.0
    /// 0 walking in, 1 waving, 2 walking out, 3 snowball fight (hit by you)
    var phase = 0
    var phaseAge = 0.0
    /// Snowball fight: your hits so far, its next throw back, what it says.
    var hits = 0
    var throwAt: Double?
    var talk: String?
    var talkLeft = 0.0
    static let speed = 22.0
    static let waveSeconds = 4.0
    static let radii = [6, 4]
}

enum PlayEvent {
    case dropped, made(Int), joined(Int), broke, bounced, full, changed
}

/// Moongge blowing: the wind front moves across the screen.
struct Wind {
    var snow: Bool
    var pieces: Bool
    var fromLeft: Bool
    var age = 0.0
    static let seconds = 2.4
    static let lead = 0.6   // Moongge takes a breath first
    var front: Double { max(0, min(1, (age - Self.lead) / Self.seconds)) }
}

extension SnowScene {
    var playBusy: Bool {
        if wind != nil || !shots.isEmpty || !visitors.isEmpty { return true }
        if case .blowing = mode { return true }
        return pieces.contains { !$0.resting || $0.action != nil || $0.talk != nil || $0.vx != 0 }
    }

    var playCount: Int { pieces.count }

    // MARK: - Making

    /// Moongge drops a small snowball (long press, or the menu).
    @discardableResult
    func dropBallFromMoongge() -> Bool {
        guard pieces.count < Tuning.playMax else {
            playEvents.append(.full)
            if case .dragged = mode {} else { say(Texts.playFull, seconds: 3) }
            return false
        }
        let id = nextPieceID
        nextPieceID += 1
        var b = Piece(id: id, x: mx, y: my - 1, radii: [Tuning.playBallStart])
        b.flying = true
        b.gentle = true
        b.apexY = b.y
        b.x = min(max(b.width + 1, b.x), Double(width) - b.width - 1)
        pieces.append(b)
        blush = max(blush, 1)
        playEvents.append(.dropped)
        return true
    }

    // MARK: - Where things stand

    /// Height a piece stands on at `x`, under `y`: the snow bank (or the
    /// floor), or a window top when one is under it.
    func standY(at x: Double, below y: Double) -> Double {
        let c = min(max(0, Int(x)), width - 1)
        var s = Double(ground + max(0, heights[c] - 1))
        if let t = tops, let top = t.surface(below: x, y: y + 0.5), top.y > s { s = top.y }
        return s
    }

    func index(of id: Int) -> Int? { pieces.firstIndex { $0.id == id } }

    /// The piece under the point (top-most drawn first), if any.
    func hitPiece(_ p: CGPoint) -> Int? {
        for pc in pieces.reversed() where !pc.blown {
            for i in 0..<pc.radii.count {
                let c = pc.center(i)
                let rr = Double(pc.r[i]) + 1.5
                if (p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y) <= rr * rr { return pc.id }
            }
        }
        return nil
    }

    // MARK: - Holding

    func grabPiece(_ id: Int) {
        guard let i = index(of: id) else { return }
        pieces[i].held = true
        pieces[i].flying = false
        pieces[i].action = nil
        pieces[i].vx = 0
        pieces[i].vy = 0
        // the held one is drawn on top
        let p = pieces.remove(at: i)
        pieces.append(p)
    }

    /// Move a held piece so its bottom middle goes to (x, y). Near the
    /// ground it rolls along it and eats the snow it passes.
    func moveHeld(_ id: Int, toX x: Double, y: Double) {
        guard let i = index(of: id) else { return }
        var p = pieces[i]
        let half = p.width + 1
        let nx = min(max(half, x), Double(width) - half)
        let ny = min(max(Double(ground), y), Double(top) - p.height)
        let stand = standY(at: nx, below: max(ny, p.y) + 2)
        let dx = nx - p.x
        if ny <= stand + max(2, p.topRadius * 0.6) {
            // rolling on the ground
            p.y = stand
            if !p.isSnowman {
                p.roll -= dx / max(2, p.radii[0])
                if abs(dx) >= 0.3 { p.radii[0] = eat(from: p.x, to: nx, at: stand, radius: p.radii[0]) }
            }
        } else {
            p.y = ny
        }
        if abs(dx) > 0.3 { p.facingLeft = dx < 0 }
        p.x = nx
        pieces[i] = p
    }

    /// The ball rolled over the bank from `a` to `b`: take the snow under
    /// it and grow (area grows by what it took).
    /// On a window top it takes that window's snow instead.
    private func eat(from a: Double, to b: Double, at y: Double, radius r: Double) -> Double {
        guard r < Tuning.playBallMax else { return r }
        let lo = max(0, Int(min(a, b) - r * 0.6)), hi = min(width - 1, Int(max(a, b) + r * 0.6))
        guard lo <= hi else { return r }
        var took = 0
        let floorY = Double(ground + max(0, heights[min(max(0, Int(b)), width - 1)] - 1))
        if let t = tops, let s = t.surface(below: b, y: y + 0.5), s.y > floorY {
            took = t.take(id: s.id, from: lo, to: hi, per: abs(b - a) > 2 ? 2 : 1)
            guard took > 0 else { return r }
            let area = r * r + Double(took) * Tuning.playGrowth
            return min(Tuning.playBallMax, area.squareRoot())
        }
        for c in lo...hi where heights[c] > 0 {
            let t = min(heights[c], abs(b - a) > 2 ? 2 : 1)
            lower(c, to: heights[c] - t)
            took += t
        }
        guard took > 0 else { return r }
        let area = r * r + Double(took) * Tuning.playGrowth
        return min(Tuning.playBallMax, area.squareRoot())
    }

    /// Let go with this speed (art px per second).
    func releasePiece(_ id: Int, vx: Double, vy: Double) {
        guard let i = index(of: id) else { return }
        var p = pieces[i]
        p.held = false
        let speed = (vx * vx + vy * vy).squareRoot()
        if speed > Tuning.playThrowSpeed {
            let k = min(1, Tuning.playMaxThrow / speed)
            p.vx = vx * k
            p.vy = vy * k
        } else {
            p.vx = 0
            p.vy = 0
        }
        p.flying = true
        p.apexY = p.y
        pieces[i] = p
        playEvents.append(.changed)
    }

    // MARK: - Step

    func stepPlay(_ dt: Double) {
        stepWind(dt)
        if let t = tops {
            t.step(dt: dt)
            // snow falling off a window (shaken, closed, moved away): thin it out
            let spill = t.drainSpill()
            let keep = max(1, spill.count / 220)
            for (k, q) in spill.enumerated() where k % keep == 0 && flakes.count < maxFlakes + 300 {
                flakes.append(Flake(x: q.x, y: q.y, vy: Double.random(in: 12...26, using: &rng), phase: 0, amp: 0,
                                    big: Double.random(in: 0...1, using: &rng) < 0.4, free: true))
            }
        }
        var i = 0
        while i < pieces.count {
            if stepPiece(i, dt) { i += 1 } else { pieces.remove(at: i) }
        }
        stepShots(dt)
        stepLife(dt)
        stepVisitors(dt)
    }

    // MARK: - Friends visiting

    /// A friend left work: their small snowman walks in from the nearer edge
    /// toward Moongge, waves, and goes back.
    func visit(name: String) {
        guard visitors.count < 3 else { return }
        let fromLeft = mx > Double(width) / 2
        let start = fromLeft ? -8.0 : Double(width) + 8
        let stop = min(max(20, mx + (fromLeft ? -26 : 26)), Double(width) - 20)
        visitors.append(Visitor(name: name, x: start, dir: fromLeft ? 1 : -1, stopX: stop))
    }

    private func stepVisitors(_ dt: Double) {
        var i = 0
        while i < visitors.count {
            var v = visitors[i]
            v.age += dt
            v.phaseAge += dt
            switch v.phase {
            case 0:
                v.x += v.dir * Visitor.speed * dt
                if (v.dir > 0 && v.x >= v.stopX) || (v.dir < 0 && v.x <= v.stopX) { v.x = v.stopX; v.phase = 1; v.phaseAge = 0 }
            case 1:
                if v.phaseAge >= Visitor.waveSeconds { v.phase = 2; v.phaseAge = 0 }
            case 3:
                // fighting: throw back once after each hit; leave after the last
                // round or when you stop throwing for a while
                if let t = v.throwAt, v.phaseAge >= t {
                    v.throwAt = nil
                    throwFromVisitor(v)
                    if v.hits >= Tuning.visitorFightRounds { v.talk = Texts.visitorBye; v.talkLeft = 2.2; v.phaseAge = Tuning.visitorFightIdle - 2.2 }
                }
                if v.throwAt == nil && v.phaseAge >= Tuning.visitorFightIdle {
                    if v.talk != Texts.visitorBye { v.talk = Texts.visitorBye; v.talkLeft = 2.2 }
                    v.phase = 2; v.phaseAge = 0
                }
            default:
                v.x -= v.dir * Visitor.speed * dt
            }
            if v.talk != nil { v.talkLeft -= dt; if v.talkLeft <= 0 { v.talk = nil } }
            // a snowball you threw hits it: the fight starts (or goes on)
            if v.phase != 2, let hit = flyingBallHitting(v) {
                let b = pieces.remove(at: hit)
                for _ in 0..<12 where puffs.count < Tuning.maxPuffs {
                    puffs.append(Puff(x: b.x, y: b.y + b.topRadius, vx: Double.random(in: -30...30, using: &rng),
                                      vy: Double.random(in: 5...35, using: &rng), life: 0.5))
                }
                playEvents.append(.changed)
                v.phase = 3
                v.phaseAge = 0
                v.hits += 1
                v.talk = Texts.fightHit.randomElement(using: &rng)
                v.talkLeft = 1.2
                v.throwAt = Tuning.visitorThrowBack
            }
            if v.phase == 2 && (v.x < -12 || v.x > Double(width) + 12) {
                visitors.remove(at: i)
                continue
            }
            visitors[i] = v
            i += 1
        }
    }

    /// A flying snowball (not a snowman) inside a visitor's body, if any.
    private func flyingBallHitting(_ v: Visitor) -> Int? {
        let vy = standY(at: min(max(0, v.x), Double(width - 1)), below: Double(top))
        let cy = vy + Double(Visitor.radii[0])
        let reach = Double(Visitor.radii[0]) + 4
        return pieces.firstIndex { p in
            p.flying && !p.held && !p.blown && !p.isSnowman && !p.gentle &&
                hypot(p.x - v.x, p.y + p.topRadius - cy) <= reach + p.topRadius
        }
    }

    /// The visitor throws a snowball back at Moongge.
    private func throwFromVisitor(_ v: Visitor) {
        let fy = standY(at: min(max(0, v.x), Double(width - 1)), below: Double(top)) + Double(Visitor.radii[0] * 2 + 4)
        shots.append(aimedShot(fromX: v.x, fromY: fy, toX: mx, toY: my + Double(shape.height) / 2,
                               to: Shot.Target.moongge, say: Texts.fightHit.randomElement(using: &rng)))
    }

    /// A shot from a point to a point in a soft arc.
    func aimedShot(fromX: Double, fromY: Double, toX: Double, toY: Double, to: Int, say: String? = nil, name: String? = nil) -> Shot {
        let t = max(0.6, min(1.4, abs(toX - fromX) / 90))
        let vx = (toX - fromX) / t
        let vy = (toY - fromY) / t + 0.5 * Tuning.gravity * 0.5 * t
        return Shot(x: fromX, y: fromY, vx: vx, vy: vy, from: 0, to: to, say: say, sayName: name)
    }

    /// A real friend's snowball arrives (Friends): it flies in from the top
    /// corner to Moongge, or to the off-work snowman when it stands.
    func incomingSnowball(from name: String) {
        let fromLeft = mx > Double(width) / 2
        let sx = fromLeft ? 2.0 : Double(width) - 2
        let sy = Double(top) - 4
        if let s = snowman, s.done {
            let ty = Double(ground + Painter.snowmanHeight(radius: s.rb) - s.rh)
            shots.append(aimedShot(fromX: sx, fromY: sy, toX: Double(s.x), toY: ty, to: Shot.Target.offWorkSnowman,
                                   say: Texts.snowballFrom, name: name))
        } else {
            shots.append(aimedShot(fromX: sx, fromY: sy, toX: mx, toY: my + Double(shape.height) / 2, to: Shot.Target.moongge,
                                   say: Texts.snowballFrom, name: name))
        }
    }

    /// Moongge throws a snowball off the screen (to a real friend).
    func throwAway() {
        let right = mx < Double(width) / 2
        var s = Shot(x: mx, y: my + Double(shape.height) - 4, vx: right ? 160 : -160, vy: 110, from: 0, to: Shot.Target.away)
        s.age = 0
        shots.append(s)
        blush = max(blush, 0.8)
        flip = !right
    }

    /// Returns false when the piece is gone (broke, blown off the screen).
    private func stepPiece(_ i: Int, _ dt: Double) -> Bool {
        var p = pieces[i]
        p.age += dt
        if p.held { pieces[i] = p; return true }
        if p.blown {
            p.vy -= Tuning.gravity * 0.15 * dt
            p.x += p.vx * dt
            p.y += p.vy * dt
            p.roll -= p.vx * dt / max(2, p.radii[0])
            pieces[i] = p
            return p.x - p.width < Double(width) + 4 && p.x + p.width > -4 && p.y + p.height > -4
        }
        if !p.flying {
            // resting: follow the snow under it, slide to a stop
            let stand = standY(at: p.x, below: p.y + 2)
            if stand < p.y - 0.5 {
                p.flying = true
                p.apexY = p.y
            } else {
                p.y = stand
                if p.vx != 0 {
                    let f = Tuning.playFriction * dt
                    p.vx = abs(p.vx) <= f ? 0 : p.vx - (p.vx > 0 ? f : -f)
                    p.x += p.vx * dt
                    p.roll -= p.vx * dt / max(2, p.radii[0])
                    let half = p.width + 1
                    if p.x < half || p.x > Double(width) - half {
                        p.x = min(max(half, p.x), Double(width) - half)
                        p.vx = -p.vx * 0.3
                    }
                }
            }
            pieces[i] = p
            return true
        }
        // flying
        p.vy -= Tuning.gravity * dt
        p.x += p.vx * dt
        p.y += p.vy * dt
        p.apexY = max(p.apexY, p.y)
        if !p.isSnowman { p.roll -= p.vx * dt / max(2, p.radii[0]) }
        let half = p.width + 1
        // screen edges
        if p.x < half || p.x > Double(width) - half {
            if abs(p.vx) > Tuning.playWallBreak {
                p.x = min(max(half, p.x), Double(width) - half)
                breakPiece(p)
                return false
            }
            p.x = min(max(half, p.x), Double(width) - half)
            p.vx = -p.vx * 0.4
            playEvents.append(.bounced)
        }
        let ceiling = Double(top) - p.height
        if p.y > ceiling { p.y = ceiling; if p.vy > 0 { p.vy = -p.vy * 0.3 } }
        // off-work snowman: bounce off (the rules never mix)
        if let s = snowman, s.done, p.vy < 0 {
            let sh = Double(Painter.snowmanHeight(radius: s.rb))
            let sx = Double(s.x)
            if abs(p.x - sx) < Double(s.rb) + p.width && p.y < Double(ground) + sh && p.y > Double(ground) + sh * 0.3 {
                p.vy = 70
                p.vx = (p.x < sx ? -1 : 1) * 55
                p.apexY = p.y
                p.gentle = true
                pieces[i] = p
                playEvents.append(.bounced)
                return true
            }
        }
        // landing on another piece: join into a snowman
        if p.vy <= 0, let j = joinTarget(for: p) {
            pieces[i] = p
            join(i, onto: j)
            return false
        }
        // landing on a piece it cannot join (too tall): bounce off to the side
        if p.vy < 0, let q = pieces.first(where: { q in
            q.id != p.id && q.resting && p.y <= q.y + q.height + 1 && p.y >= q.y + q.height * 0.4 && abs(p.x - q.x) <= q.width + p.width * 0.5
        }) {
            p.vy = 60
            p.vx = (p.x < q.x ? -1 : 1) * 50
            p.apexY = p.y
            p.gentle = true
            pieces[i] = p
            playEvents.append(.bounced)
            return true
        }
        let stand = standY(at: p.x, below: p.y - p.vy * dt + 1)
        if p.y <= stand && p.vy <= 0 {
            let fall = p.apexY - stand
            if !p.gentle && (fall > breakHeight || p.vy < -Tuning.playLandBreak) {
                p.y = stand
                breakPiece(p)
                return false
            }
            p.y = stand
            p.vy = 0
            p.vx *= 0.5
            p.flying = false
            p.gentle = false
            playEvents.append(.changed)
        }
        pieces[i] = p
        return true
    }

    /// Fall from a third of the screen height or more: it breaks.
    var breakHeight: Double { Double(top - ground) / 3 }

    private func joinTarget(for p: Piece) -> Int? {
        for (j, q) in pieces.enumerated() where q.id != p.id && q.resting {
            guard q.radii.count + p.radii.count <= 3 else { continue }
            let qTop = q.y + q.height
            if p.y <= qTop + 1 && p.y >= qTop - max(3, p.radii[0]) && abs(p.x - q.x) <= q.topRadius + 2 {
                return j
            }
        }
        return nil
    }

    /// Piece `i` landed on piece `j`: one snowman, biggest ball at the
    /// bottom, and one new decoration.
    private func join(_ i: Int, onto j: Int) {
        let p = pieces[i]
        var q = pieces[j]
        let wasSnowman = q.isSnowman
        q.radii = (q.radii + p.radii).sorted(by: >)
        // keep what either had on, then add one thing
        if p.isSnowman && !wasSnowman { q.decor = p.decor }
        q.decor.addOne(using: &rng)
        q.action = .hop
        q.actionAge = 0
        q.actionAt = q.age + Double.random(in: 6...12, using: &rng)
        pieces[j] = q
        let id = q.id
        // a puff of snow where they joined
        let c = q.center(q.radii.count - 1)
        for _ in 0..<14 where puffs.count < Tuning.maxPuffs {
            puffs.append(Puff(x: c.x + Double.random(in: -4...4, using: &rng), y: c.y,
                              vx: Double.random(in: -30...30, using: &rng), vy: Double.random(in: 10...40, using: &rng),
                              life: Double.random(in: 0.3...0.7, using: &rng)))
        }
        playEvents.append(wasSnowman ? .joined(id) : .made(id))
        moonggeReact(wasSnowman ? Texts.playJoined : Texts.playMade)
    }

    /// Break into snow: a burst of puffs, and flakes that fall and pile up again.
    func breakPiece(_ p: Piece) {
        var area = 0.0
        for k in 0..<p.radii.count {
            let c = p.center(k)
            let r = Double(p.r[k])
            area += r * r
            for _ in 0..<Int(min(30, 6 + r * 2)) where puffs.count < Tuning.maxPuffs {
                let a = Double.random(in: 0...(2 * .pi), using: &rng)
                let s = Double.random(in: 20...70, using: &rng)
                puffs.append(Puff(x: c.x + cos(a) * r * 0.5, y: c.y + sin(a) * r * 0.5,
                                  vx: cos(a) * s, vy: abs(sin(a)) * s + 10,
                                  life: Double.random(in: 0.4...0.9, using: &rng)))
            }
        }
        // the snow comes back down where it broke
        let n = min(Tuning.playBreakFlakes, Int(area * Tuning.playBreakSnow))
        let spread = max(4, p.width * 1.6)
        for _ in 0..<n {
            let x = min(max(0, p.x + Double.random(in: -spread...spread, using: &rng)), Double(width) - 1)
            flakes.append(Flake(x: x, y: p.y + Double.random(in: 0...max(1, p.height), using: &rng),
                                vy: Double.random(in: 14...30, using: &rng), phase: 0, amp: 0,
                                big: Double.random(in: 0...1, using: &rng) < 0.3))
        }
        playEvents.append(.broke)
        moonggeReact(Texts.playBroke)
    }

    /// Take a piece away without breaking (menu "치우기").
    func removePiece(_ id: Int) {
        guard let i = index(of: id) else { return }
        pieces.remove(at: i)
        playEvents.append(.changed)
    }

    /// Melt a piece where it stands: it shrinks into the bank.
    func meltPiece(_ id: Int) {
        guard let i = index(of: id) else { return }
        let p = pieces.remove(at: i)
        for k in 0..<p.radii.count {
            let c = p.center(k)
            let r = Int(p.r[k])
            for dx in -r...r { deposit(Int(c.x) + dx) }
        }
        playEvents.append(.changed)
    }

    func decorate(_ id: Int, _ change: (inout MadeDecor) -> Void) {
        guard let i = index(of: id) else { return }
        change(&pieces[i].decor)
        playEvents.append(.changed)
    }

    func randomDecor(_ id: Int) {
        guard let i = index(of: id) else { return }
        pieces[i].decor = MadeDecor.random(using: &rng)
        pieces[i].action = .hop
        pieces[i].actionAge = 0
        playEvents.append(.changed)
    }

    // MARK: - Moongge reacts

    func moonggeReact(_ line: String) {
        guard time >= moonggeReactAt else { return }
        guard case .wander = mode, !resting else { return }
        moonggeReactAt = time + Tuning.moonggeReactGap
        say(line, seconds: 3)
    }

    // MARK: - Life

    func order(_ id: Int, _ a: Piece.Action) {
        guard let i = index(of: id), pieces[i].resting else { return }
        if case .fight = a {
            guard let t = nearestSnowman(to: i, within: Double(width)) else {
                pieces[i].talk = Texts.fightAlone
                pieces[i].talkLeft = 2.5
                return
            }
            startFight(i, t)
            return
        }
        pieces[i].action = a
        pieces[i].actionAge = 0
    }

    private func nearestSnowman(to i: Int, within d: Double) -> Int? {
        var best: (Int, Double)?
        for (j, q) in pieces.enumerated() where j != i && q.isSnowman && q.resting {
            let dd = abs(q.x - pieces[i].x)
            if dd <= d && (best == nil || dd < best!.1) { best = (j, dd) }
        }
        return best?.0
    }

    private func startFight(_ i: Int, _ j: Int) {
        let rounds = 3
        pieces[i].action = .fight(target: pieces[j].id, left: rounds)
        pieces[i].actionAge = 0
        pieces[j].action = .fight(target: pieces[i].id, left: rounds)
        pieces[j].actionAge = -0.8
        moonggeReact(Texts.fightCheer)
    }

    /// Off-work: every snowman you made turns to the off-work snowman and waves.
    func farewellWave() {
        let sx = Double(snowman?.x ?? width / 2)
        for i in pieces.indices where pieces[i].isSnowman && pieces[i].resting {
            pieces[i].facingLeft = sx < pieces[i].x
            pieces[i].action = .wave
            pieces[i].actionAge = -Double(i) * 0.2
        }
    }

    /// Working late: the snowmen you made yawn.
    func playYawn() {
        for i in pieces.indices where pieces[i].isSnowman && pieces[i].resting {
            pieces[i].action = .yawn
            pieces[i].actionAge = 0
        }
    }

    private func stepLife(_ dt: Double) {
        for i in pieces.indices where pieces[i].isSnowman {
            var p = pieces[i]
            if p.talk != nil {
                p.talkLeft -= dt
                if p.talkLeft <= 0 { p.talk = nil }
            }
            if let r = p.reply, p.age >= r.at {
                p.talk = r.text
                p.talkLeft = Tuning.chatSeconds
                p.reply = nil
            }
            if p.age >= p.blinkAt + 0.15 { p.blinkAt = p.age + Double.random(in: 2.5...6, using: &rng) }
            guard p.resting else { pieces[i] = p; continue }
            if let a = p.action {
                p.actionAge += dt
                switch a {
                case .fight(let target, let left):
                    if p.actionAge >= 1.6 {
                        if left <= 0 || index(of: target) == nil {
                            p.action = nil
                        } else {
                            throwShot(from: p, to: target)
                            p.action = .fight(target: target, left: left - 1)
                            p.actionAge = 0
                        }
                    }
                default:
                    if p.actionAge >= actionLength(a) { p.action = nil }
                }
            } else if mood == .cheer && Double.random(in: 0...1, using: &rng) < dt * 1.5 {
                // off-work: everyone hops
                p.action = .hop
                p.actionAge = 0
            } else if mood == .sleepy {
                // dozing: no tricks
            } else if p.age >= p.actionAt {
                let roll = Int.random(in: 0..<10, using: &rng)
                p.action = roll < 4 ? .look : roll < 7 ? .wave : roll < 9 ? .hop : .dance
                p.actionAge = 0
                p.actionAt = p.age + Double.random(in: 7...18, using: &rng)
            }
            pieces[i] = p
        }
        // chats and fights between snowmen standing close
        if time >= chatAt && mood != .sleepy {
            chatAt = time + Double.random(in: 14...26, using: &rng)
            startChat()
        }
        if Tuning.autoFight && time >= fightAt {
            fightAt = time + Double.random(in: 45...90, using: &rng)
            if let (i, j) = closePair(), pieces[i].action == nil, pieces[j].action == nil { startFight(i, j) }
        }
    }

    private func actionLength(_ a: Piece.Action) -> Double {
        switch a {
        case .wave: 2.2
        case .hop: 0.7
        case .look: 2.4
        case .dance: 3.2
        case .yawn: 2.5
        case .fight: 99
        }
    }

    private func closePair() -> (Int, Int)? {
        let s = pieces.indices.filter { pieces[$0].isSnowman && pieces[$0].resting && pieces[$0].talk == nil }
        var pairs: [(Int, Int)] = []
        for a in s { for b in s where b > a && abs(pieces[a].x - pieces[b].x) <= Tuning.chatDistance { pairs.append((a, b)) } }
        return pairs.randomElement(using: &rng)
    }

    private func startChat() {
        guard let (a, b) = closePair(), !Texts.chats.isEmpty else { return }
        let line = Texts.chats.randomElement(using: &rng)!
        pieces[a].facingLeft = pieces[b].x < pieces[a].x
        pieces[b].facingLeft = pieces[a].x < pieces[b].x
        pieces[a].talk = line.0
        pieces[a].talkLeft = Tuning.chatSeconds
        pieces[b].reply = (line.1, pieces[b].age + Tuning.chatSeconds * 0.8)
        if Double.random(in: 0...1, using: &rng) < 0.3 { moonggeReact(Texts.moonggeChats.randomElement(using: &rng) ?? "") }
    }

    private func throwShot(from p: Piece, to target: Int) {
        guard let j = index(of: target) else { return }
        let q = pieces[j]
        let from = p.center(p.radii.count - 1)
        let to = q.center(q.radii.count - 1)
        let t = max(0.6, min(1.4, abs(to.x - from.x) / 90))
        let vx = (to.x - from.x) / t
        let vy = (to.y - from.y) / t + 0.5 * Tuning.gravity * 0.5 * t
        if let k = index(of: p.id) { pieces[k].facingLeft = to.x < from.x }
        shots.append(Shot(x: from.x, y: from.y + 2, vx: vx, vy: vy, from: p.id, to: target))
    }

    private func stepShots(_ dt: Double) {
        var i = 0
        while i < shots.count {
            var s = shots[i]
            s.age += dt
            s.vy -= Tuning.gravity * 0.5 * dt
            s.x += s.vx * dt
            s.y += s.vy * dt
            var hit = false
            if s.to == Shot.Target.moongge, s.age > 0.2, hitMoongge(CGPoint(x: s.x, y: s.y)) {
                hit = true
                blush = max(blush, 1.4)
                if let line = s.say { say(line, name: s.sayName, seconds: s.sayName == nil ? 1.6 : 4) }
            } else if s.to == Shot.Target.offWorkSnowman, s.age > 0.2, hitSnowman(CGPoint(x: s.x, y: s.y)) {
                hit = true
                if let line = s.say, canReact { say(line, name: s.sayName, seconds: 4) }
            } else if let j = index(of: s.to), s.age > 0.2 {
                let q = pieces[j]
                for k in 0..<q.radii.count {
                    let c = q.center(k)
                    let rr = Double(q.r[k]) + 1
                    if (s.x - c.x) * (s.x - c.x) + (s.y - c.y) * (s.y - c.y) <= rr * rr { hit = true }
                }
                if hit {
                    pieces[j].talk = Texts.fightHit.randomElement(using: &rng)
                    pieces[j].talkLeft = 1.4
                }
            }
            let ground = standY(at: s.x, below: s.y)
            let gone = s.to == Shot.Target.away && (s.y > Double(height) + 4 || s.x < -4 || s.x > Double(width) + 4)
            if gone { shots.swapAt(i, shots.count - 1); shots.removeLast(); continue }
            if hit || s.y <= ground || s.x < 0 || s.x >= Double(width) || s.age > 4 {
                for _ in 0..<6 where puffs.count < Tuning.maxPuffs {
                    puffs.append(Puff(x: s.x, y: s.y, vx: Double.random(in: -25...25, using: &rng),
                                      vy: Double.random(in: 5...30, using: &rng), life: 0.4))
                }
                if !hit, s.x >= 0, s.x < Double(width) { deposit(Int(s.x)) }
                // a real friend's snowball that missed: still say who threw it
                if !hit, let name = s.sayName, let line = s.say { say(line, name: name, seconds: 4) }
                shots.swapAt(i, shots.count - 1)
                shots.removeLast()
                continue
            }
            shots[i] = s
            i += 1
        }
    }

    // MARK: - Moongge blows things away (치우기)

    /// "쌓인 눈 치우기" (snow) and/or "놀이 눈사람 치우기" (pieces):
    /// Moongge flies to one side, takes a breath and blows across the screen.
    func blow(snow: Bool, pieces blowPieces: Bool) {
        let fromLeft = mx < Double(width) / 2
        wind = Wind(snow: snow, pieces: blowPieces, fromLeft: fromLeft)
        mode = .blowing(0)
        flip = !fromLeft
    }

    func updateBlowing(_ dt: Double) {
        guard let w = wind else { mode = .wander; return }
        // fly to the side first, at mid height
        let tx = w.fromLeft ? Double(shape.w) / 2 + 3 : Double(width) - Double(shape.w) / 2 - 3
        let ty = Double(ground) + Double(top - ground) * 0.35
        _ = moveToward(tx, ty, speed: 140, dt: dt)
        flip = !w.fromLeft
        blush = max(blush, 0.2)
    }

    private func stepWind(_ dt: Double) {
        guard var w = wind else { return }
        let before = w.front
        w.age += dt
        let after = w.front
        wind = w
        let span = Double(width)
        func col(_ u: Double) -> Int { Int(w.fromLeft ? u * span : (1 - u) * span) }
        let dir = w.fromLeft ? 1.0 : -1.0
        if after > before {
            let a = col(before), b = col(after)
            let lo = max(0, min(a, b)), hi = min(width - 1, max(a, b))
            if w.snow && lo <= hi {
                for c in lo...hi where heights[c] > 0 {
                    let h = heights[c]
                    lower(c, to: 0)
                    for _ in 0..<min(2, h) where puffs.count < Tuning.maxPuffs {
                        puffs.append(Puff(x: Double(c), y: Double(ground) + Double.random(in: 0...Double(h), using: &rng),
                                          vx: dir * Double.random(in: 60...140, using: &rng),
                                          vy: Double.random(in: 10...40, using: &rng),
                                          life: Double.random(in: 0.5...1.1, using: &rng)))
                    }
                }
                // and falling snow in the way
                flakes.removeAll { f in let c = Int(f.x); return c >= lo && c <= hi && Double.random(in: 0...1, using: &rng) < 0.7 }
            }
            if w.pieces {
                let x0 = Double(lo), x1 = Double(hi + 1)
                for i in pieces.indices where !pieces[i].blown && !pieces[i].held && pieces[i].x >= x0 - 2 && pieces[i].x <= x1 + 2 {
                    pieces[i].blown = true
                    pieces[i].action = nil
                    pieces[i].talk = nil
                    pieces[i].vx = dir * Double.random(in: 110...170, using: &rng)
                    pieces[i].vy = Double.random(in: 30...60, using: &rng)
                }
                shots.removeAll()
            }
        }
        if w.snow, before == 0, after > 0, let t = tops {
            for q in t.clearAll() where puffs.count < Tuning.maxPuffs {
                puffs.append(Puff(x: q.x, y: q.y, vx: dir * Double.random(in: 50...120, using: &rng),
                                  vy: Double.random(in: 5...30, using: &rng), life: 0.8))
            }
        }
        if w.age >= Wind.lead + Wind.seconds + 0.3 {
            wind = nil
            mode = .wander
            targetX = mx
            rest = 1
            playEvents.append(.changed)
            say(w.pieces && !w.snow ? Texts.blownPieces : Texts.blownSnow, seconds: 3)
        }
    }

    /// Moongge's breath while blowing: little lines in front of its mouth.
    func drawBreath(_ p: Painter) {
        guard let w = wind, w.age > Wind.lead * 0.5 else { return }
        let dir = w.fromLeft ? 1 : -1
        let mouthX = w.fromLeft ? moonggeLeft + shape.w + 1 : moonggeLeft - 2
        let y = moonggeBottom + shape.legH + 6
        let t = Int(w.age * 20)
        for k in 0..<3 {
            let len = 3 + (t + k * 2) % 4
            let off = ((t + k * 3) % 6) * dir
            p.rect(dir > 0 ? mouthX + off : mouthX + off - len, y + k * 3 - 3, len, 1, Palette.sky)
        }
    }

    // MARK: - Paused: the bank melts slowly

    func melt(_ dt: Double) {
        meltAcc += dt * Double(width) / Tuning.meltSecondsPerLayer
        while meltAcc >= 1 {
            meltAcc -= 1
            let c = Int.random(in: 0..<width, using: &rng)
            if heights[c] > 0 { lower(c, to: heights[c] - 1) }
        }
        tops?.melt(dt: dt)
    }

    // MARK: - Draw

    func pose(of p: Piece) -> MadePose {
        var m = MadePose()
        m.breath = sin(p.age * 1.7 + Double(p.id)) > 0.55 ? 1 : 0
        m.blink = (p.age >= p.blinkAt && p.age < p.blinkAt + 0.15) || mood == .sleepy
        m.facingLeft = p.facingLeft
        m.mouthOpen = p.talk != nil && Int(p.age * 6) % 2 == 0
        switch p.action {
        case .wave?:
            m.wave = (p.actionAge * 2.5).truncatingRemainder(dividingBy: 1)
        case .look?:
            m.look = p.actionAge < 0.8 ? -1 : p.actionAge < 1.6 ? 1 : 0
        case .dance?:
            m.sway = Int((p.actionAge * 4).rounded()) % 2 == 0 ? -1 : 1
            m.wave = (p.actionAge * 2).truncatingRemainder(dividingBy: 1)
        case .yawn?:
            m.blink = true
            m.mouthOpen = p.actionAge > 0.3 && p.actionAge < 2
        case .fight?:
            if p.actionAge >= 0 && p.actionAge < 0.35 { m.throwArm = p.actionAge / 0.35 }
        default:
            break
        }
        return m
    }

    func hopLift(_ p: Piece) -> Int {
        guard p.action == .hop, p.actionAge >= 0 else { return 0 }
        let u = min(1, p.actionAge / actionLength(.hop))
        return Int((sin(u * .pi) * 4).rounded())
    }

    func renderPlay(_ p: Painter) {
        for pc in pieces {
            let x = Int(pc.x.rounded()), y = Int(pc.y.rounded())
            if pc.isSnowman {
                p.madeSnowman(cx: x, bottom: y + hopLift(pc), radii: pc.r, decor: pc.decor, pose: pose(of: pc))
            } else {
                p.ball(cx: x, bottom: y, r: pc.r[0], roll: (pc.held || pc.flying || pc.vx != 0 || pc.blown) ? pc.roll : nil)
            }
        }
        for v in visitors {
            var m = MadePose()
            m.facingLeft = v.phase == 2 ? v.dir > 0 : v.dir < 0
            let walking = v.phase == 0 || v.phase == 2
            if v.phase == 3 { m.facingLeft = mx < v.x; m.mouthOpen = v.talk != nil }
            if v.phase == 1 { m.wave = (v.phaseAge * 2.5).truncatingRemainder(dividingBy: 1); m.mouthOpen = Int(v.phaseAge * 5) % 2 == 0 }
            let hop = walking ? Int(abs(sin(v.age * 9)) * 2) : 0
            let x = Int(v.x.rounded())
            let y = Int(standY(at: min(max(0, v.x), Double(width - 1)), below: Double(top)).rounded())
            p.madeSnowman(cx: x, bottom: y + hop, radii: Visitor.radii,
                          decor: MadeDecor(hat: .beanie, scarf: .sky, face: .smile, arms: .twig), pose: m)
        }
        for s in shots {
            let x = Int(s.x.rounded()), y = Int(s.y.rounded())
            p.rect(x - 1, y - 1, 3, 3, Palette.sky)
            p.rect(x - 1, y, 2, 2, Palette.snow)
        }
    }

    /// What made snowmen say now: (where the tail points, text).
    var playBubbles: [(tip: (x: Double, y: Double), text: String, name: String?)] {
        var list: [(tip: (x: Double, y: Double), text: String, name: String?)] = pieces.compactMap { pc in
            guard let t = pc.talk, pc.isSnowman else { return nil }
            let h = Double(Painter.madeHeight(radii: pc.r, decor: pc.decor) + hopLift(pc))
            return ((pc.x, pc.y + h + 2), t, nil)
        }
        for v in visitors where v.phase == 1 || v.talk != nil {
            let y = standY(at: min(max(0, v.x), Double(width - 1)), below: Double(top))
            let h = Double(Painter.madeHeight(radii: Visitor.radii, decor: MadeDecor(hat: .beanie)))
            list.append(((v.x, y + h + 2), v.talk ?? Texts.visitorHello, v.name))
        }
        return list
    }

    // MARK: - Saving

    /// Snowmen and balls you made, to keep for the next launch (resting ones,
    /// position as a share of the screen width).
    func savedPieces() -> [[String: Any]] {
        pieces.filter { !$0.blown }.map { p in
            ["x": p.x / Double(width), "r": p.radii, "d": [p.decor.hat.rawValue, p.decor.scarf.rawValue, p.decor.face.rawValue,
                                                         p.decor.arms.rawValue, p.decor.gloves.rawValue, p.decor.buttons.rawValue]]
        }
    }

    func loadPieces(_ list: [[String: Any]]) {
        pieces.removeAll()
        for e in list.prefix(Tuning.playMax) {
            guard let fx = e["x"] as? Double, fx.isFinite, let r = e["r"] as? [Double], (1...3).contains(r.count) else { continue }
            let radii = r.map { min(Tuning.playBallMax, max(1, $0.isFinite ? $0 : 2)) }
            var d = MadeDecor()
            if let a = e["d"] as? [Int], a.count == 6 {
                d.hat = .init(rawValue: a[0]) ?? .none
                d.scarf = .init(rawValue: a[1]) ?? .none
                d.face = .init(rawValue: a[2]) ?? .basic
                d.arms = .init(rawValue: a[3]) ?? .none
                d.gloves = .init(rawValue: a[4]) ?? .none
                d.buttons = .init(rawValue: a[5]) ?? .none
            }
            var p = Piece(id: nextPieceID, x: 0, y: Double(ground), radii: radii)
            nextPieceID += 1
            p.decor = d
            let half = p.width + 1
            p.x = min(max(half, fx * Double(width)), Double(width) - half)
            p.y = standY(at: p.x, below: Double(top))
            p.age = Double.random(in: 0...3, using: &rng)
            p.actionAt = p.age + Double.random(in: 4...12, using: &rng)
            pieces.append(p)
        }
    }
}
