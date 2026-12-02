import CoreGraphics
import Foundation

/// Small fast random numbers (seeded so the demo renders the same every time).
struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// One screen's worth of snow: Moongge, falling flakes, the bank on the
/// floor (with doodles), broom puffs and the off-work snowman. All units are
/// art pixels, y-up, origin at the bottom-left of the screen.
final class SnowScene {
    struct Flake {
        var x: Double, y: Double, vy: Double, phase: Double, amp: Double
        var big: Bool
        /// Fell off a window top: goes past window tops to the floor.
        var free = false
    }

    struct Puff { var x: Double, y: Double, vx: Double, vy: Double, life: Double }

    /// The off-work snowman. It is built by rolling: the body ball (the day
    /// snowball) rolls in from one side gathering the snow, the head rolls in
    /// from the other side and hops on top. Its size comes only from how long
    /// the app was on today (Tuning.snowmanLevel).
    struct Snowman {
        var x: Int
        var rb: Int
        var startX: Int
        var headStartX: Int
        var age: Double = 0
        var yawn: Double = 0
        /// Radius of the body ball when it starts rolling (the day snowball's
        /// size, or 2 when there was none).
        var startR = 2
        var rh: Int { Painter.headRadius(rb) }
        static let bodyEnd = 2.2, headEnd = 3.2, hopEnd = 3.6
        var done: Bool { age >= Self.hopEnd }
    }

    /// The small snowball on the floor before off-work. When it grows a
    /// pixel it rolls a little way into its place.
    struct DayBall {
        var x: Int
        var r: Int
        var fromX: Double
        var rollAge = Tuning.dayBallRollSeconds
        var rolling: Bool { rollAge < Tuning.dayBallRollSeconds }
    }

    enum Mode {
        case arriving
        case wander
        case waitSnowman
        case descending
        case talking(Double)
        case dragged
        case blowing(Double)
    }

    private(set) var width: Int
    private(set) var height: Int
    /// Floor line (top of the dock or bottom of the screen).
    private(set) var ground: Int
    /// Highest line Moongge may use (just under the menu bar).
    private(set) var top: Int
    /// Floor columns the snowman and day snowball may use (art px, [left, right)).
    /// Leaves out a dock on the left or right, so they never cover its icons.
    private(set) var left = 0
    private(set) var right: Int
    var heights: [Int]
    private var carved: [Bool]
    var flakes: [Flake] = []
    var puffs: [Puff] = []

    // v1.1 play (see Play.swift)
    /// Snowballs and snowmen you made. Not the off-work snowman.
    var pieces: [Piece] = []
    /// Small snowballs flying in a snowball fight.
    var shots: [Shot] = []
    /// Friends' snowmen visiting.
    var visitors: [Visitor] = []
    var nextPieceID = 1
    /// Things that happened this step (the app saves, Moongge reacts).
    var playEvents: [PlayEvent] = []
    var moonggeReactAt = 0.0
    var meltAcc = 0.0
    var chatAt = 8.0
    var fightAt = 40.0
    /// Snow on window tops (nil: off).
    var tops: TopPiles?
    /// Wind from Moongge blowing things away (0...1 progress), see blow().
    var wind: Wind?
    private(set) var snowman: Snowman?
    private(set) var dayBall: DayBall?
    /// Where the snowman stands, as a share of the screen width (nil: the
    /// default spot). The app saves it when you drag the snowman.
    var snowmanSpot: Double?
    private(set) var draggingSnowman = false
    /// "퇴근까지 …" (set by the app before off-work, nil otherwise).
    var countdownText: String?
    /// Last hour before off-work: the countdown stays up.
    var countdownPinned = false
    /// The cursor is on Moongge (set by the screen every frame).
    var hovering = false
    var mode: Mode = .wander
    private(set) var talkText = ""
    /// A friend's nickname said before `talkText` (drawn with the system font).
    private(set) var talkName: String?
    var decor = Decor()
    /// How the day feels now (set by the app every second).
    var mood: DayMood = .working
    /// The countdown is in its big form (drawn with bigger bubble pixels).
    var countdownBig = false

    var spawnPerSecond = Tuning.snowLevels[Tuning.defaultSnowLevel].rate
    private(set) var pileCap = Tuning.pileCap
    var maxFlakes = Tuning.maxFlakes
    /// Demo only: faster fall so a day fits in seconds.
    var fallSpeed = 1.0
    var helloSeconds = 4.0
    /// Paused: no new snow, Moongge dozes.
    var resting = false
    let shape = MoonggeShape.square

    var rng: SplitMix
    private(set) var time = 0.0
    private var spawnAcc = 0.0
    private var lastCursor: CGPoint?
    private var descentSpeed = 24.0
    var blush = 0.0
    /// v1.2 touch reactions (Touch.swift).
    var touch = TouchState()
    /// Said when the current line is done (오늘의 한마디 -> time on today).
    var queuedTalk: (text: String, seconds: Double)?

    // Moongge
    var mx: Double
    var my: Double
    private var homeY: Double?
    var targetX: Double
    var rest = 0.0
    var flip = false
    private var blinkAt = 3.0

    init(width: Int, height: Int, ground: Int, top: Int, left: Int = 0, right: Int? = nil, arrive: Bool = false,
         pileCap: Int = Tuning.pileCap, seed: UInt64 = UInt64.random(in: 1...UInt64.max)) {
        self.width = max(40, width)
        self.right = self.width
        self.height = max(40, height)
        self.ground = ground
        self.top = top
        self.pileCap = pileCap
        self.heights = Array(repeating: 0, count: self.width)
        self.carved = Array(repeating: false, count: self.width * pileCap)
        self.rng = SplitMix(state: seed)
        self.mx = Double(self.width) * 0.3
        self.my = 0
        self.targetX = mx
        self.my = floatY
        setFloor(left: left, right: right)
        if arrive {
            mx = Double(self.width) * 0.5
            targetX = mx
            my = Double(self.height) + 2
            mode = .arriving
        }
    }

    /// Screen size or dock changed: keep the bank where it can stay.
    func resize(width w: Int, height h: Int, ground g: Int, top t: Int, left l: Int = 0, right r: Int? = nil) {
        let w = max(40, w)
        let oldW = width, oldH = height
        // a new size (screen or 크기 setting): stretch the bank and move
        // everything to the same place on the screen
        let kx = Double(w) / Double(oldW), ky = Double(max(40, h)) / Double(oldH)
        var nh = Array(repeating: 0, count: w)
        var nc = Array(repeating: false, count: w * pileCap)
        for i in 0..<w {
            let o = min(oldW - 1, Int(Double(i) / kx))
            nh[i] = heights[o]
            for r in 0..<pileCap { nc[i * pileCap + r] = carved[o * pileCap + r] }
        }
        heights = nh
        carved = nc
        width = w
        height = max(40, h)
        if kx != 1 || ky != 1 {
            mx *= kx; targetX *= kx; my *= ky
            homeY = homeY.map { $0 * ky }
            if let s = snowman { snowman?.x = Int((Double(s.x) * kx).rounded()) }
            for i in pieces.indices { pieces[i].x *= kx; pieces[i].vx = 0; pieces[i].vy = 0 }
            flakes.removeAll()
            puffs.removeAll()
            shots.removeAll()
            visitors.removeAll()
        }
        ground = g
        top = t
        setFloor(left: l, right: r)
        mx = min(mx, Double(w) - 10)
        targetX = min(targetX, Double(w) - 10)
        homeY = homeY.map { min($0, floatY) }
        if case .wander = mode { my = wanderY }
        if let s = snowman { snowman?.x = clampSnowmanX(s.x, radius: s.rb) }
        if let b = dayBall {
            let r = b.r
            dayBall = nil
            setDayBall(radius: r)
        }
        for i in pieces.indices where !pieces[i].held {
            let half = pieces[i].width + 1
            pieces[i].x = min(max(half, pieces[i].x), Double(w) - half)
            pieces[i].y = standY(at: pieces[i].x, below: Double(top))
            pieces[i].flying = false
        }
    }

    /// Keep the usable floor sane: inside the screen and wide enough for a snowman.
    private func setFloor(left l: Int, right r: Int?) {
        let lo = min(max(0, l), width), hi = min(max(lo, r ?? width), width)
        if hi - lo < 40 { left = 0; right = width } else { left = lo; right = hi }
    }

    func resetDay() {
        heights = Array(repeating: 0, count: width)
        carved = Array(repeating: false, count: width * pileCap)
        snowman = nil
        dayBall = nil
        draggingSnowman = false
        puffs.removeAll()
        if case .dragged = mode {} else { mode = .wander }
    }

    var maxSnowmanRadius: Int { max(5, min(18, width / 8)) }

    // MARK: - Moongge

    var floatY: Double { Double(top - 2 - shape.height) }
    var wanderY: Double { homeY ?? floatY }

    private var perchY: Double {
        guard let s = snowman else { return wanderY }
        // leave room for any hat
        return Double(ground + Painter.snowmanHeight(radius: s.rb) + 4 + s.rh / 2 + 5)
    }

    private var perchX: Double { Double(snowman?.x ?? Int(mx)) }

    var moonggeLeft: Int { Int(mx.rounded()) - shape.w / 2 }
    var moonggeBottom: Int { Int(my.rounded()) }

    /// Where the speech bubble's tail points (above Moongge's head), if talking.
    var bubbleTip: (x: Double, y: Double)? {
        if case .talking = mode { return (mx, my + Double(shape.height) + 2) }
        return nil
    }

    /// Where the small countdown bubble points, when it should show: before
    /// off-work, while the cursor is on Moongge or in the last hour, and only
    /// when Moongge is not saying something else or being carried.
    var countdownTip: (x: Double, y: Double)? {
        guard countdownText != nil, hovering || countdownPinned else { return nil }
        guard case .wander = mode else { return nil }
        return (mx, my + Double(shape.height) + 2)
    }

    func say(_ text: String, name: String? = nil, seconds: Double = Tuning.talkSeconds) {
        talkText = text
        talkName = name
        queuedTalk = nil
        mode = .talking(seconds)
    }

    func moveToward(_ tx: Double, _ ty: Double, speed: Double, dt: Double) -> Bool {
        let dx = tx - mx, dy = ty - my
        let d = (dx * dx + dy * dy).squareRoot()
        if d < 0.5 { mx = tx; my = ty; return true }
        let s = min(d, speed * dt)
        mx += dx / d * s
        my += dy / d * s
        if abs(dx) > 0.5 { flip = dx < 0 }
        return false
    }

    private func updateMoongge(_ dt: Double) {
        switch mode {
        case .arriving:
            if moveToward(mx, wanderY, speed: 26, dt: dt) { say(Texts.hello, seconds: helloSeconds) }
        case .wander:
            if resting || mood == .sleepy || touch.holdsStill { return }
            if rest > 0 {
                rest -= dt
            } else if moveToward(targetX, wanderY, speed: 5, dt: dt) {
                rest = Double.random(in: 1...3, using: &rng)
                let half = Double(shape.w) / 2 + 2
                targetX = Double.random(in: half...(Double(width) - half), using: &rng)
            }
        case .waitSnowman:
            if snowman?.done ?? true {
                let dx = perchX - mx, dy = perchY - my
                descentSpeed = max(20, (dx * dx + dy * dy).squareRoot() / 1.3)
                mode = .descending
            }
        case .descending:
            if moveToward(perchX, perchY, speed: descentSpeed, dt: dt) { say(Texts.greeting) }
        case .talking(let t):
            if t - dt <= 0, let next = queuedTalk {
                queuedTalk = nil
                say(next.text, seconds: next.seconds)
            } else if t - dt <= 0 {
                mode = .wander
                targetX = mx
                rest = 0.5
            } else {
                mode = .talking(t - dt)
            }
        case .dragged:
            break
        case .blowing:
            updateBlowing(dt)
        }
    }

    // MARK: - Touching Moongge

    func hitMoongge(_ p: CGPoint) -> Bool {
        let l = Double(moonggeLeft) - 1, b = Double(moonggeBottom) - 1
        return p.x >= l && p.x <= l + Double(shape.w) + 2 && p.y >= b && p.y <= b + Double(shape.height) + 2
    }

    /// Pressed: cheeks go red.
    func press() { blush = 1.6 }

    /// Poked (pressed and let go): drop a heap of snow at once.
    func poke() {
        blush = 1.6
        for _ in 0..<Tuning.pokeBurst where flakes.count < maxFlakes + Tuning.pokeBurst {
            flakes.append(Flake(
                x: min(max(0, mx + Double.random(in: -8...8, using: &rng)), Double(width) - 1),
                y: my + Double.random(in: 0...8, using: &rng),
                vy: Double.random(in: 10...20, using: &rng) * fallSpeed,
                phase: Double.random(in: 0...(2 * .pi), using: &rng),
                amp: Double.random(in: 3...8, using: &rng),
                big: Double.random(in: 0...1, using: &rng) < 0.35
            ))
        }
    }

    func beginDrag() {
        mode = .dragged
        blush = max(blush, 0.6)
    }

    /// Move Moongge so its feet are at `bottom` and its middle at `x`.
    func drag(toX x: Double, bottom: Double) {
        let half = Double(shape.w) / 2 + 1
        mx = min(max(half, x), Double(width) - half)
        my = min(max(Double(ground), bottom), floatY)
        blush = max(blush, 0.3)
    }

    func endDrag() {
        homeY = my
        targetX = mx
        rest = 2
        mode = .wander
    }

    // MARK: - Snowman

    /// Keep the whole snowman (hat and scarf too) on this screen.
    func clampSnowmanX(_ x: Int, radius r: Int) -> Int {
        let lo = left + r + 3, hi = right - r - 3
        return hi < lo ? (left + right) / 2 : min(max(lo, x), hi)
    }

    /// The snowman's middle for a snowman of radius `r` on this screen.
    func snowmanX(radius r: Int) -> Int {
        clampSnowmanX(Int(Double(width) * (snowmanSpot ?? Tuning.defaultSnowmanSpot)), radius: r)
    }

    /// The day snowball waits beside the snowman's spot (to the right when
    /// there is room), so at off-work it rolls over and becomes the body.
    private func dayBallX(radius r: Int, spot: Int) -> Int {
        let gap = max(30, (right - left) / 4)
        let toRight = min(right - r - 2, spot + gap)
        if toRight - spot >= 2 * r + 4 || spot - gap < left + r + 2 { return toRight }
        return spot - gap
    }

    /// Show the day snowball at radius `r` (nil: none). Growing makes it roll.
    func setDayBall(radius r: Int?) {
        guard let r, snowman == nil else { dayBall = nil; return }
        let rr = max(1, min(r, maxSnowmanRadius))
        let spot = snowmanX(radius: max(rr, Tuning.snowmanRadius(level: 1, maxRadius: maxSnowmanRadius)))
        let x = dayBallX(radius: rr, spot: spot)
        if var b = dayBall {
            if b.r == rr && b.x == x { return }
            if rr > b.r {
                // roll in from a little further out, toward the snowman's spot;
                // if that is off the floor (screen edge, dock), from the other side
                let away = x >= spot ? 1.0 : -1.0
                let out = Double(x) + away * Double(rr + 4)
                let ok = out >= Double(left + rr + 2) && out <= Double(right - rr - 2)
                b.fromX = ok ? out : Double(x) - away * Double(rr + 4)
                b.rollAge = 0
            } else {
                b.fromX = Double(x)
            }
            b.x = x
            b.r = rr
            dayBall = b
        } else {
            dayBall = DayBall(x: x, r: rr, fromX: Double(x))
        }
    }

    /// Where the day snowball is drawn now (it may be rolling).
    func dayBallPosition(_ b: DayBall) -> (x: Double, roll: Double?) {
        guard b.rolling else { return (Double(b.x), nil) }
        let u = Self.ease(min(1, b.rollAge / Tuning.dayBallRollSeconds))
        let x = b.fromX + (Double(b.x) - b.fromX) * u
        return (x, (x - b.fromX) / Double(max(2, b.r)) * -1)
    }

    func hitSnowman(_ p: CGPoint) -> Bool {
        guard let s = snowman, s.done else { return false }
        let h = Double(Painter.snowmanHeight(radius: s.rb) + 6)
        return abs(p.x - Double(s.x)) <= Double(s.rb + 2) && p.y >= Double(ground) && p.y <= Double(ground) + h
    }

    /// Roll the day snowball into a snowman (its size comes from how long the
    /// app was on), then Moongge comes down and says the line. `animate: false` stands it at once (e.g. a new screen).
    func buildSnowman(radius: Int, greet: Bool, animate: Bool = true) {
        let r = min(radius, maxSnowmanRadius)
        let x = snowmanX(radius: r)
        // the body rolls in from the day snowball's place (the right side
        // when there is room), the head from the other side
        let startX = dayBall?.x ?? dayBallX(radius: r, spot: x)
        let fromRight = startX >= x
        let headGap = max(24, width / 6), rh = Painter.headRadius(r)
        let headStart = fromRight ? max(left + rh + 2, x - headGap) : min(right - rh - 2, x + headGap)
        var s = Snowman(x: x, rb: r, startX: startX, headStartX: headStart)
        s.startR = min(r, max(2, dayBall?.r ?? 2))
        if !animate { s.age = Snowman.hopEnd + 1 }
        dayBall = nil
        draggingSnowman = false
        snowman = s
        if greet { mode = .waitSnowman }
    }

    func removeSnowman() {
        snowman = nil
        draggingSnowman = false
        if case .dragged = mode {} else { mode = .wander }
    }

    // MARK: - Moving the snowman

    func beginSnowmanDrag() {
        guard snowman?.done == true else { return }
        draggingSnowman = true
    }

    /// Slide the snowman along the floor so its middle is at `x` (art px).
    func dragSnowman(toX x: Double) {
        guard draggingSnowman, let s = snowman else { return }
        snowman?.x = clampSnowmanX(Int(x.rounded()), radius: s.rb)
    }

    /// Let go: returns the new spot as a share of the screen width, to save.
    @discardableResult
    func endSnowmanDrag() -> Double? {
        guard draggingSnowman, let s = snowman else { draggingSnowman = false; return nil }
        draggingSnowman = false
        let spot = Double(s.x) / Double(width)
        snowmanSpot = spot
        return spot
    }

    /// Working late: the snowman yawns and Moongge says "집에 가".
    /// Working late: the snowman yawns and Moongge says "집에 가", a little
    /// crosser each half hour (level 1...3).
    func overtime(level: Int = 1) {
        guard snowman?.done == true else { return }
        snowman?.yawn = 3
        if case .dragged = mode { return }
        let lines = Texts.goHomeLevels
        say(lines[min(lines.count - 1, max(0, level - 1))], seconds: 4)
    }

    // MARK: - Doodles

    func inBank(_ p: CGPoint) -> Bool {
        let c = Int(p.x)
        guard c >= 0, c < width else { return false }
        return p.y >= Double(ground) - 1 && p.y <= Double(ground + heights[c]) + 1
    }

    /// Scratch a line into the snow bank (only where there is snow).
    func doodle(from a: CGPoint, to b: CGPoint) {
        let dx = b.x - a.x, dy = b.y - a.y
        let n = max(1, Int((max(abs(dx), abs(dy)) * 2).rounded(.up)))
        for i in 0...n {
            let t = Double(i) / Double(n)
            carve(Int(a.x + dx * t), Int(a.y + dy * t) - ground)
        }
    }

    /// Mark one pixel of the bank as scratched. `row` counts from the floor.
    func carve(_ col: Int, _ row: Int) {
        guard col >= 0, col < width, row >= 0, row < pileCap, row < heights[col] else { return }
        carved[col * pileCap + row] = true
    }

    func lower(_ col: Int, to h: Int) {
        guard h < heights[col] else { return }
        for r in max(0, h)..<pileCap { carved[col * pileCap + r] = false }
        heights[col] = max(0, h)
    }

    // MARK: - Step

    /// Advance by `dt` seconds. `cursor` is the mouse in art pixels when it
    /// should sweep, or nil.
    func step(dt: Double, cursor: CGPoint?) {
        time += dt
        blush = max(0, blush - dt)
        updateMoongge(dt)
        stepTouch(dt)
        if !resting { spawn(dt) } else { melt(dt) }
        moveFlakes(dt)
        sweep(cursor)
        movePuffs(dt)
        updateSnowman(dt)
        stepPlay(dt)
        if time > blinkAt { blinkAt = time + Double.random(in: 2.5...5, using: &rng) }
    }

    /// True while something moves fast. Otherwise snow moves less than one
    /// art pixel per frame and a lower frame rate looks the same.
    func needsFullRate(cursor: CGPoint?) -> Bool {
        if !puffs.isEmpty || blush > 0 || touch.active { return true }
        if case .wander = mode {} else { return true }
        if let s = snowman, !s.done || s.yawn > 0 { return true }
        if draggingSnowman || dayBall?.rolling == true { return true }
        if playBusy { return true }
        if let c = cursor, c.y < Double(ground + pileCap) + Tuning.brushRadius + 4 { return true }
        return false
    }

    /// Paused and nothing left moving: no need to draw again.
    var isStill: Bool {
        guard resting, flakes.isEmpty, puffs.isEmpty, blush == 0, !touch.active else { return false }
        if case .wander = mode {} else { return false }
        if let s = snowman, !s.done || s.yawn > 0 { return false }
        if draggingSnowman || dayBall?.rolling == true { return false }
        if playBusy || !pieces.isEmpty { return false }
        return true
    }

    private var blinking: Bool { blinkAt - time < 0.15 }

    private func spawn(_ dt: Double) {
        spawnAcc += spawnPerSecond * dt
        while spawnAcc >= 1 {
            spawnAcc -= 1
            guard flakes.count < maxFlakes else { continue }
            var x: Double, y: Double
            var underMoongge = false
            if case .wander = mode { underMoongge = Double.random(in: 0...1, using: &rng) < Tuning.fromMoongge }
            if case .arriving = mode { underMoongge = my < Double(top) }
            if underMoongge {
                x = mx + Double.random(in: -6...6, using: &rng)
                y = my + Double(shape.legH) + 1
            } else {
                x = Double.random(in: 0..<Double(width), using: &rng)
                y = Double(top) + 2
            }
            x = min(max(0, x), Double(width) - 1)
            flakes.append(Flake(
                x: x, y: y,
                vy: Double.random(in: 8...14, using: &rng) * fallSpeed,
                phase: Double.random(in: 0...(2 * .pi), using: &rng),
                amp: Double.random(in: 2...5, using: &rng),
                big: Double.random(in: 0...1, using: &rng) < 0.2
            ))
        }
    }

    private func moveFlakes(_ dt: Double) {
        var i = 0
        while i < flakes.count {
            var f = flakes[i]
            f.y -= f.vy * dt
            f.x += sin(time * 1.3 + f.phase) * f.amp * dt
            let col = Int(f.x)
            if col < 0 || col >= width {
                flakes.swapAt(i, flakes.count - 1); flakes.removeLast(); continue
            }
            if !f.free, let t = tops, t.catchFlake(x: f.x, prevY: f.y + f.vy * dt, y: f.y) {
                flakes.swapAt(i, flakes.count - 1); flakes.removeLast(); continue
            }
            if f.y <= Double(ground + heights[col]) {
                deposit(col)
                flakes.swapAt(i, flakes.count - 1); flakes.removeLast(); continue
            }
            flakes[i] = f
            i += 1
        }
    }

    /// Add one pixel of snow, rolling down a step or two like sand.
    func deposit(_ col: Int) {
        var c = min(max(0, col), width - 1)
        for _ in 0..<4 {
            let h = heights[c]
            let l = c > 0 ? heights[c - 1] : Int.max
            let r = c < width - 1 ? heights[c + 1] : Int.max
            if min(l, r) < h - 1 || (min(l, r) < h && Int.random(in: 0..<3, using: &rng) == 0) {
                if l < r { c -= 1 } else if r < l { c += 1 } else { c += Bool.random(using: &rng) ? 1 : -1 }
            } else { break }
        }
        if heights[c] < pileCap { heights[c] += 1 }
    }

    /// Demo only: let `n` flakes' worth of snow settle at random places.
    func settle(_ n: Int) {
        for _ in 0..<n { deposit(Int.random(in: 0..<width, using: &rng)) }
    }

    private func sweep(_ cursor: CGPoint?) {
        defer { lastCursor = cursor }
        guard let c = cursor, let last = lastCursor else { return }
        let dx = c.x - last.x, dy = c.y - last.y
        let dist = (dx * dx + dy * dy).squareRoot()
        guard dist > 0.2 else { return }
        let R = Tuning.brushRadius
        if min(c.y, last.y) > Double(ground + pileCap) + R { return }
        let steps = min(80, max(1, Int(dist / 1.5)))
        let dir = dx >= 0 ? 1.0 : -1.0
        for s in 1...steps {
            let t = Double(s) / Double(steps)
            brush(last.x + dx * t, last.y + dy * t, R, dir)
        }
    }

    private func brush(_ px: Double, _ py: Double, _ R: Double, _ dir: Double) {
        let lo = max(0, Int(px - R)), hi = min(width - 1, Int(px + R))
        guard lo <= hi else { return }
        for col in lo...hi {
            let dx = Double(col) + 0.5 - px
            if abs(dx) > R { continue }
            let reach = (R * R - dx * dx).squareRoot()
            let keep = max(0, Int(py - reach) - ground)
            let h = heights[col]
            guard h > keep else { continue }
            lower(col, to: keep)
            let removed = h - keep
            for _ in 0..<min(2, removed) where puffs.count < Tuning.maxPuffs {
                puffs.append(Puff(
                    x: Double(col), y: Double(ground + keep) + Double.random(in: 0...Double(removed), using: &rng),
                    vx: dir * Double.random(in: 12...34, using: &rng),
                    vy: Double.random(in: 10...26, using: &rng),
                    life: Double.random(in: 0.4...0.8, using: &rng)
                ))
            }
        }
    }

    func movePuffs(_ dt: Double) {
        var i = 0
        while i < puffs.count {
            puffs[i].life -= dt
            if puffs[i].life <= 0 { puffs.swapAt(i, puffs.count - 1); puffs.removeLast(); continue }
            puffs[i].vy -= 70 * dt
            puffs[i].x += puffs[i].vx * dt
            puffs[i].y += puffs[i].vy * dt
            i += 1
        }
    }

    private static func ease(_ u: Double) -> Double { u * u * (3 - 2 * u) }

    private func updateSnowman(_ dt: Double) {
        if var b = dayBall, b.rolling {
            b.rollAge += dt
            dayBall = b
        }
        guard var s = snowman else { return }
        s.age += dt
        s.yawn = max(0, s.yawn - dt)
        // the rolling body ball gathers the snow it passes over
        if s.age < Snowman.bodyEnd {
            let u = Self.ease(s.age / Snowman.bodyEnd)
            let bx = Double(s.startX) + Double(s.x - s.startX) * u
            let r = Double(s.startR) + Double(s.rb - s.startR) * u
            let lo = max(0, Int(bx - r)), hi = min(width - 1, Int(bx + r))
            if lo <= hi { for c in lo...hi { lower(c, to: 0) } }
        }
        snowman = s
    }

    // MARK: - Draw

    func render(_ p: Painter) {
        for f in flakes { p.flake(Int(f.x), Int(f.y), big: f.big) }
        drawBank(p)
        tops?.render(p)
        for q in puffs { p.flake(Int(q.x), Int(q.y), big: false) }
        if let b = dayBall {
            let (x, roll) = dayBallPosition(b)
            p.ball(cx: Int(x.rounded()), bottom: ground, r: b.r, roll: roll)
        }
        if let s = snowman { drawSnowman(p, s) }
        renderPlay(p)
        var bob = sin(time * 2.2) > 0 ? 1 : 0
        var shake = 0
        let free: Bool = { if case .wander = mode { return true }; if case .talking = mode { return true }; return false }()
        if free {
            switch mood {
            case .sleepy: bob = sin(time * 0.9) > 0.3 ? 1 : 0      // slow nodding
            case .cheer: bob = Int((abs(sin(time * 5)) * 4).rounded())   // hop hop
            case .angry(let n) where n >= 3: shake = Int(time * 14) % 2 == 0 ? 1 : -1
            default: break
            }
        }
        if resting { bob = 0 }
        if case .dragged = mode { bob = 0 }
        let sleepy = resting || (mood == .sleepy && free)
        shake += tickleShake
        if touch.holdsStill { bob = 0 }
        if let back = backColors {
            // sulking: its back to you
            p.moongge(left: moonggeLeft + shake, bottom: moonggeBottom, shape: shape, flip: !flip, colors: back)
        } else {
            p.moongge(left: moonggeLeft + shake, bottom: moonggeBottom + bob, shape: shape, flip: flip,
                      blink: blinking && touch.pet <= 0, sleeping: sleepy && touch.pet <= 0, blush: blush > 0 || isAngry(2))
            if free && !resting && touch.pet <= 0 { drawMood(p, left: moonggeLeft + shake, bottom: moonggeBottom + bob) }
            drawTouch(p, left: moonggeLeft + shake, bottom: moonggeBottom + bob)
        }
        if case .blowing = mode { drawBreath(p) }
    }

    private func drawSnowman(_ p: Painter, _ s: Snowman) {
        let g = ground
        if s.done {
            let hop = s.age < Snowman.hopEnd + 0.25 ? 1 : 0
            p.snowman(cx: s.x, bottom: g + hop, radius: s.rb, decor: decor, yawn: s.yawn > 0)
            return
        }
        // body: rolls in from the day snowball's side, growing
        let ub = Self.ease(min(1, s.age / Snowman.bodyEnd))
        let bx = Double(s.startX) + Double(s.x - s.startX) * ub
        let br = Int((Double(s.startR) + Double(s.rb - s.startR) * ub).rounded())
        let travelled = bx - Double(s.startX)
        p.ball(cx: Int(bx.rounded()), bottom: g, r: br,
               roll: s.age < Snowman.bodyEnd ? -travelled / Double(max(2, br)) : nil)
        // head: rolls in from the other side, then hops on
        guard s.age >= Snowman.bodyEnd else { return }
        let rh = s.rh
        let headBottom = g + 2 * s.rb - 2
        // the head waits beside the body on the side it came from
        let restX = s.headStartX <= s.x ? Double(s.x - s.rb - rh - 2) : Double(s.x + s.rb + rh + 2)
        if s.age < Snowman.headEnd {
            let u = Self.ease((s.age - Snowman.bodyEnd) / (Snowman.headEnd - Snowman.bodyEnd))
            let hx = Double(s.headStartX) + (restX - Double(s.headStartX)) * u
            let hr = Int((1 + Double(rh - 1) * u).rounded())
            p.ball(cx: Int(hx.rounded()), bottom: g, r: hr, roll: -(hx - Double(s.headStartX)) / Double(max(2, hr)))
        } else {
            let u = (s.age - Snowman.headEnd) / (Snowman.hopEnd - Snowman.headEnd)
            let hx = restX + (Double(s.x) - restX) * u
            let lift = Double(headBottom - g) * u + sin(u * .pi) * Double(rh + 4)
            p.ball(cx: Int(hx.rounded()), bottom: g + Int(lift.rounded()), r: rh)
        }
    }

    private func drawBank(_ p: Painter) {
        let g = ground
        for col in 0..<width {
            let h = heights[col]
            guard h > 0 else { continue }
            p.rect(col, g, 1, h, Palette.snow)
            p.dot(col, g + h, Palette.sky)
            let lh = col > 0 ? heights[col - 1] : h
            if lh < h { p.rect(col - 1, lh == 0 ? g : g + lh + 1, 1, lh == 0 ? h + 1 : h - lh, Palette.sky) }
            let rh = col < width - 1 ? heights[col + 1] : h
            if rh < h { p.rect(col + 1, rh == 0 ? g : g + rh + 1, 1, rh == 0 ? h + 1 : h - rh, Palette.sky) }
            if h > 3 && (col * 7 + h) % 13 == 0 { p.dot(col, g + h - 2, Palette.lightSky) }
            for r in 0..<min(h, pileCap) where carved[col * pileCap + r] { p.dot(col, g + r, Palette.sky) }
        }
    }
}
