import CoreGraphics
import Foundation
import ImageIO

// Snow on top of other apps' windows (v1.1).
//
// Privacy: we only ask the window server where windows are. For each window
// we read four fields by key - number, layer, bounds, owner pid (and alpha) -
// and never touch the title or the owner app's name. No screen pictures, no
// ScreenCaptureKit, no permission requests, no accessibility API.
//
// Units in TopPiles: art pixels, y-up, origin at the bottom-left of one
// screen (same as SnowScene).

/// 창 하나의 위치. frame은 Cocoa 전역 좌표(y-up, 주 화면 왼쪽 아래 원점, 포인트).
struct WinRect: Equatable { let id: Int; let frame: CGRect }

enum WindowList {
    static let minWidth: CGFloat = 120
    static let minHeight: CGFloat = 60

    /// Visible normal windows (layer 0, alpha > 0, at least 120 x 60 pt, not
    /// ours), front to back, in Cocoa coordinates. Title fields are not read.
    static func read(ownPID: pid_t) -> [WinRect] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        else { return [] }
        let mainH = CGDisplayBounds(CGMainDisplayID()).height
        var out: [WinRect] = []
        for i in 0..<CFArrayGetCount(list) {
            guard let raw = CFArrayGetValueAtIndex(list, i) else { continue }
            let d = unsafeBitCast(raw, to: CFDictionary.self)
            guard let layer = int(d, kCGWindowLayer), layer == 0,
                  let num = int(d, kCGWindowNumber),
                  let pid = int(d, kCGWindowOwnerPID), pid != Int(ownPID),
                  let b = value(d, kCGWindowBounds),
                  CFGetTypeID(b) == CFDictionaryGetTypeID(),
                  let cg = CGRect(dictionaryRepresentation: unsafeBitCast(b, to: CFDictionary.self))
            else { continue }
            if let a = double(d, kCGWindowAlpha), a <= 0 { continue }
            guard cg.width >= minWidth, cg.height >= minHeight else { continue }
            out.append(WinRect(id: num, frame: cocoa(fromCG: cg, mainHeight: mainH)))
        }
        return out
    }

    /// CG global (y-down, top-left of the main screen) to Cocoa global
    /// (y-up, bottom-left of the main screen).
    static func cocoa(fromCG r: CGRect, mainHeight: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height)
    }

    private static func value(_ d: CFDictionary, _ key: CFString) -> CFTypeRef? {
        guard let v = CFDictionaryGetValue(d, Unmanaged.passUnretained(key).toOpaque()) else { return nil }
        return Unmanaged<CFTypeRef>.fromOpaque(v).takeUnretainedValue()
    }

    private static func int(_ d: CFDictionary, _ key: CFString) -> Int? {
        guard let v = value(d, key), CFGetTypeID(v) == CFNumberGetTypeID() else { return nil }
        var n: Int64 = 0
        return CFNumberGetValue(unsafeBitCast(v, to: CFNumber.self), .sInt64Type, &n) ? Int(n) : nil
    }

    private static func double(_ d: CFDictionary, _ key: CFString) -> Double? {
        guard let v = value(d, key), CFGetTypeID(v) == CFNumberGetTypeID() else { return nil }
        var n = 0.0
        return CFNumberGetValue(unsafeBitCast(v, to: CFNumber.self), .float64Type, &n) ? n : nil
    }
}

/// 한 화면의 창 윗면 쌓인 눈.
final class TopPiles {
    /// Shake: direction turns within this many seconds.
    static let shakeWindow = 1.2
    /// Shake: total movement (pt) needed along with the turns.
    static let shakePath: CGFloat = 80
    /// Each melt step takes one pixel off a cell about this often (per second).
    static let meltRate = 0.08

    private struct Sample { let t: Double; let x: CGFloat; let y: CGFloat }

    private struct Pile {
        let id: Int
        /// Art geometry: first column, number of cells, top row (snow starts here), bottom row.
        var c0: Int
        var n: Int
        var top: Int
        var bottom: Int
        var frame: CGRect
        var h: [Int]
        /// Standing room per cell this update: 0 = hidden (covered, off screen).
        var lim: [Int]
        /// Visible runs of absolute columns [a, b).
        var runs: [(Int, Int)] = []
        var hist: [Sample] = []
        var c1: Int { c0 + n }
    }

    private struct Seg { let pile: Int; let cell: Int }

    let cap: Int
    private var piles: [Pile] = []
    private var cols: [[Seg]] = []
    private var width = 0
    private var spill: [CGPoint] = []
    private var rng = TopRNG(state: 0x5EED_70B5)
    private var time = 0.0

    init(cap: Int = 6) {
        self.cap = max(1, cap)
    }

    /// Lower caps at the round window corners.
    private func cornerCap(_ i: Int, _ n: Int) -> Int {
        let k = min(i, n - 1 - i)
        switch k {
        case 0: return min(cap, 1)
        case 1: return min(cap, 2)
        case 2: return min(cap, max(1, cap - 2))
        default: return cap
        }
    }

    private struct Geo { let c0: Int; let c1: Int; let top: Int; let bottom: Int }

    private static func geo(_ f: CGRect, _ s: CGRect, _ art: Double) -> Geo {
        let a = CGFloat(art)
        return Geo(c0: Int(((f.minX - s.minX) / a).rounded()), c1: Int(((f.maxX - s.minX) / a).rounded()),
                   top: Int(((f.maxY - s.minY) / a).rounded()), bottom: Int(((f.minY - s.minY) / a).rounded()))
    }

    private func spillAll(_ p: Pile) {
        for i in 0..<min(p.n, p.h.count) where p.h[i] > 0 {
            let x = Double(p.c0 + i)
            guard x >= 0, Int(x) < width else { continue }
            for k in 0..<p.h[i] { spill.append(CGPoint(x: x + 0.5, y: Double(p.top + k) + 0.5)) }
        }
    }

    private func isShake(_ hist: [Sample], height: CGFloat) -> Bool {
        guard hist.count >= 2 else { return false }
        let a = hist[hist.count - 2], b = hist[hist.count - 1]
        // one big jump in a single update
        if hypot(b.x - a.x, b.y - a.y) >= max(height, WindowList.minHeight) { return true }
        // back and forth within the last moment
        var turns = 0, path: CGFloat = 0
        var lastSign = 0
        var legs: [CGFloat] = []
        var leg: CGFloat = 0
        for j in 1..<hist.count {
            let dx = hist[j].x - hist[j - 1].x
            path += abs(dx)
            guard abs(dx) >= 4 else { continue }
            let s = dx > 0 ? 1 : -1
            if lastSign != 0 && s != lastSign { turns += 1; legs.append(leg); leg = 0 }
            leg += abs(dx)
            lastSign = s
        }
        legs.append(leg)
        if turns >= 2 && path >= Self.shakePath { return true }
        // a single quick there-and-back with long legs
        if turns >= 1, legs.count >= 2, legs[legs.count - 1] >= 60, legs[legs.count - 2] >= 60 { return true }
        return false
    }

    func update(windows: [WinRect], screenFrame: CGRect, art: Double, topLimit: Int, floorY: Int, now: Double) {
        let W = max(1, Int((screenFrame.width / CGFloat(art)).rounded(.up)))
        width = W
        let geos = windows.map { Self.geo($0.frame, screenFrame, art) }
        var old: [Int: Pile] = [:]
        for p in piles { old[p.id] = p }
        var next: [Pile] = []
        for (k, w) in windows.enumerated() {
            let g = geos[k]
            let onHere = g.top > floorY && g.top < topLimit && g.c1 > 0 && g.c0 < W && g.c1 - g.c0 >= 2
            guard onHere else {
                if let p = old.removeValue(forKey: w.id) { spillAll(p) }
                continue
            }
            let n = g.c1 - g.c0
            var p: Pile
            if var o = old.removeValue(forKey: w.id) {
                o.hist.append(Sample(t: now, x: w.frame.minX, y: w.frame.maxY))
                o.hist.removeAll { now - $0.t > Self.shakeWindow }
                if isShake(o.hist, height: w.frame.height) {
                    // drop it all from where the window is now
                    o.c0 = g.c0; o.top = g.top
                    spillAll(o)
                    o.h = Array(repeating: 0, count: n)
                    o.hist = [Sample(t: now, x: w.frame.minX, y: w.frame.maxY)]
                } else if n < o.n {
                    // narrower: the cells that no longer fit fall off
                    var cut = o
                    cut.h = Array(repeating: 0, count: o.n)
                    for i in n..<o.n { cut.h[i] = o.h[i] }
                    spillAll(cut)
                    o.h = Array(o.h.prefix(n))
                } else if n > o.n {
                    o.h += Array(repeating: 0, count: n - o.n)
                }
                o.c0 = g.c0; o.n = n; o.top = g.top; o.bottom = g.bottom; o.frame = w.frame
                p = o
            } else {
                p = Pile(id: w.id, c0: g.c0, n: n, top: g.top, bottom: g.bottom, frame: w.frame,
                         h: Array(repeating: 0, count: n), lim: [],
                         hist: [Sample(t: now, x: w.frame.minX, y: w.frame.maxY)])
            }
            // standing room per cell: corners, menu bar, screen edges, windows in front
            var lim = (0..<n).map { min(cornerCap($0, n), topLimit - g.top) }
            for i in 0..<n where p.c0 + i < 0 || p.c0 + i >= W { lim[i] = 0 }
            for j in 0..<k {
                let f = geos[j]
                guard f.top > g.top else { continue }        // lower than our top line: no effect
                let lo = max(f.c0, g.c0), hi = min(f.c1, g.c1)
                guard lo < hi else { continue }
                let room = f.bottom <= g.top ? 0 : f.bottom - g.top
                for c in lo..<hi { lim[c - g.c0] = min(lim[c - g.c0], room) }
            }
            for i in 0..<n where lim[i] < 0 { lim[i] = 0 }
            // a window above came down on the snow: the extra falls off
            for i in 0..<n where lim[i] > 0 && p.h[i] > lim[i] {
                let x = Double(p.c0 + i) + 0.5
                for r in lim[i]..<p.h[i] { spill.append(CGPoint(x: x, y: Double(p.top + r) + 0.5)) }
                p.h[i] = lim[i]
            }
            p.lim = lim
            var runs: [(Int, Int)] = []
            var start: Int?
            for i in 0...n {
                let vis = i < n && lim[i] > 0
                if vis, start == nil { start = i }
                if !vis, let s = start { runs.append((p.c0 + s, p.c0 + i)); start = nil }
            }
            p.runs = runs
            next.append(p)
        }
        for p in old.values { spillAll(p) }    // closed, minimized, another space
        piles = next
        // column -> window tops table for catchFlake
        cols = Array(repeating: [], count: W)
        for (pi, p) in piles.enumerated() {
            for (a, b) in p.runs { for c in a..<b { cols[c].append(Seg(pile: pi, cell: c - p.c0)) } }
        }
    }

    func step(dt: Double) { time += dt }

    private func height(_ s: Seg) -> Int { min(piles[s.pile].h[s.cell], piles[s.pile].lim[s.cell]) }

    func catchFlake(x: Double, prevY: Double, y: Double) -> Bool {
        let col = Int(x.rounded(.down))
        guard col >= 0, col < cols.count else { return false }
        var best: Seg?
        var bestY = -Double.infinity
        for s in cols[col] {
            let top = Double(piles[s.pile].top + height(s))
            if prevY > top && y <= top && top > bestY { best = s; bestY = top }
        }
        guard let s = best else { return false }
        deposit(s.pile, s.cell)
        return true
    }

    /// One pixel of snow, rolling down a step like sand (within the visible cells).
    private func deposit(_ pi: Int, _ cell: Int) {
        var c = cell
        let p = piles[pi]
        func eff(_ i: Int) -> Int { i < 0 || i >= p.n || p.lim[i] == 0 ? Int.max : min(p.h[i], p.lim[i]) }
        for _ in 0..<3 {
            let h = eff(c), l = eff(c - 1), r = eff(c + 1)
            if min(l, r) < h - 1 || (min(l, r) < h && Int.random(in: 0..<3, using: &rng) == 0) {
                if l < r { c -= 1 } else if r < l { c += 1 } else { c += Bool.random(using: &rng) ? 1 : -1 }
            } else { break }
        }
        if piles[pi].h[c] < piles[pi].lim[c] { piles[pi].h[c] += 1 }
    }

    func surface(below x: Double, y: Double) -> Surface? {
        let col = Int(x.rounded(.down))
        guard col >= 0, col < cols.count else { return nil }
        var best: Surface?
        for s in cols[col] {
            let p = piles[s.pile]
            let sy = Double(p.top + height(s))
            guard sy <= y + 0.5, sy > (best?.y ?? -Double.infinity) else { continue }
            guard let run = p.runs.first(where: { $0.0 <= col && col < $0.1 }) else { continue }
            best = Surface(id: p.id, x0: Double(run.0), x1: Double(run.1), y: sy)
        }
        return best
    }

    /// A ball rolled along window top `id` over columns lo...hi: take up to
    /// `per` pixels from each visible cell. Returns how many it took.
    func take(id: Int, from lo: Int, to hi: Int, per: Int) -> Int {
        guard lo <= hi, let pi = piles.firstIndex(where: { $0.id == id }) else { return 0 }
        var took = 0
        for c in lo...hi {
            let i = c - piles[pi].c0
            guard i >= 0, i < piles[pi].n, i < piles[pi].lim.count, piles[pi].lim[i] > 0 else { continue }
            let h = min(piles[pi].h[i], piles[pi].lim[i])
            guard h > 0 else { continue }
            let t = min(h, per)
            piles[pi].h[i] = h - t
            took += t
        }
        return took
    }

    func drainSpill() -> [CGPoint] {
        defer { spill.removeAll() }
        return spill
    }

    func clearAll() -> [CGPoint] {
        var out: [CGPoint] = []
        for pi in piles.indices {
            let p = piles[pi]
            for (a, b) in p.runs {
                for c in a..<b {
                    let hh = min(p.h[c - p.c0], p.lim[c - p.c0])
                    if hh > 0 { out.append(CGPoint(x: Double(c) + 0.5, y: Double(p.top + hh) - 0.5)) }
                }
            }
            piles[pi].h = Array(repeating: 0, count: p.n)
        }
        return out
    }

    func melt(dt: Double) {
        let chance = dt * Self.meltRate
        for pi in piles.indices {
            for i in 0..<piles[pi].n where piles[pi].h[i] > 0 {
                if Double.random(in: 0..<1, using: &rng) < chance { piles[pi].h[i] -= 1 }
            }
        }
    }

    /// Same look as the floor bank: white snow, sky top line and sides.
    func render(_ p: Painter) {
        for pile in piles {
            for (a, b) in pile.runs {
                func hAt(_ c: Int) -> Int {
                    guard c >= a, c < b else { return 0 }
                    return min(pile.h[c - pile.c0], pile.lim[c - pile.c0])
                }
                for col in a..<b {
                    let h = hAt(col)
                    guard h > 0 else { continue }
                    let g = pile.top, cell = col - pile.c0
                    p.rect(col, g, 1, h, Palette.snow)
                    p.dot(col, g + h, Palette.sky)
                    // side lines; past the run's end only at the window's own ends
                    let lh = hAt(col - 1)
                    if lh < h && (col - 1 >= a || cell == 0) {
                        p.rect(col - 1, lh == 0 ? g : g + lh + 1, 1, lh == 0 ? h + 1 : h - lh, Palette.sky)
                    }
                    let rh = hAt(col + 1)
                    if rh < h && (col + 1 < b || cell == pile.n - 1) {
                        p.rect(col + 1, rh == 0 ? g : g + rh + 1, 1, rh == 0 ? h + 1 : h - rh, Palette.sky)
                    }
                    if h > 3 && (col * 7 + h) % 13 == 0 { p.dot(col, g + h - 2, Palette.lightSky) }
                }
            }
        }
    }

    var visibleTops: [Surface] {
        piles.flatMap { p in p.runs.map { Surface(id: p.id, x0: Double($0.0), x1: Double($0.1), y: Double(p.top)) } }
    }

    // MARK: - For checks

    /// All snow pixels kept (also hidden ones).
    var totalSnow: Int { piles.reduce(0) { $0 + $1.h.reduce(0, +) } }
    func snow(of id: Int) -> [Int]? { piles.first { $0.id == id }?.h }
    func maxVisibleHeight(of id: Int) -> Int {
        guard let p = piles.first(where: { $0.id == id }) else { return 0 }
        return (0..<p.n).map { min(p.h[$0], p.lim[$0]) }.max() ?? 0
    }
}

/// Small seeded random numbers for this file (SnowScene's SplitMix is not
/// reused so this file builds on its own in checks).
private struct TopRNG: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

// MARK: - Developer options

enum WindowTopsDev {
    static func run(_ args: [String]) -> Int32? {
        if args.contains("--windowtops-check") { return check() }
        if args.contains("--windowtops-probe") { return probe() }
        if let i = args.firstIndex(of: "--render-shot"), i + 1 < args.count, args[i + 1] == "windowtops" {
            guard let o = args.firstIndex(of: "--out"), o + 1 < args.count else {
                print("usage: --render-shot windowtops --out <file.png>")
                return 2
            }
            return renderShot(to: args[o + 1])
        }
        return nil
    }

    /// Reads the real list once. Prints only how many and their sizes.
    static func probe() -> Int32 {
        let list = WindowList.read(ownPID: ProcessInfo.processInfo.processIdentifier)
        print("windows: \(list.count)")
        for w in list { print("  \(Int(w.frame.width))x\(Int(w.frame.height))") }
        return 0
    }

    // A made-up 1440 x 900 pt main screen, 3 pt per art px: 480 x 300 art.
    // Menu bar 25 pt, dock 75 pt.
    private static let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private static let art = 3.0
    private static let topLimit = 291    // (900 - 25) / 3
    private static let floorY = 25       // 75 / 3

    private static func rain(_ t: TopPiles, _ x0: Double, _ x1: Double, _ n: Int, from: Double = 300) -> Int {
        var caught = 0
        var r = TopRNG(state: 42)
        for _ in 0..<n {
            let x = Double.random(in: x0..<x1, using: &r)
            if t.catchFlake(x: x, prevY: from, y: 0) { caught += 1 }
        }
        return caught
    }

    static func check() -> Int32 {
        var bad = 0
        func expect(_ ok: Bool, _ what: String) {
            print((ok ? "ok   " : "BAD  ") + what)
            if !ok { bad += 1 }
        }
        func upd(_ t: TopPiles, _ w: [WinRect], _ now: Double, screen s: CGRect = screen,
                 top: Int = topLimit, floor: Int = floorY) {
            t.update(windows: w, screenFrame: s, art: art, topLimit: top, floorY: floor, now: now)
        }

        // 1. covering: front F hides part of back B's top line
        do {
            let t = TopPiles()
            let B = WinRect(id: 1, frame: CGRect(x: 90, y: 300, width: 600, height: 300))   // top 600pt = 200 art, cols 30..230
            let F = WinRect(id: 2, frame: CGRect(x: 300, y: 450, width: 300, height: 300))  // cols 100..200, bottom 150, top 250
            upd(t, [F, B], 0)
            let bt = t.visibleTops.filter { $0.id == 1 }
            expect(bt.count == 2 && bt[0].x0 == 30 && bt[0].x1 == 100 && bt[1].x0 == 200 && bt[1].x1 == 230 && bt[0].y == 200,
                   "front window hides the back window's top: \(bt.map { "\(Int($0.x0))..\(Int($0.x1))@\(Int($0.y))" })")
            expect(!t.catchFlake(x: 150, prevY: 210, y: 190), "a flake over the covered part goes through")
            expect(t.catchFlake(x: 150, prevY: 260, y: 240), "the front window's own top catches")
            expect(t.catchFlake(x: 50, prevY: 210, y: 190), "the back window's open part catches")
            expect(t.surface(below: 150, y: 220) == nil && t.surface(below: 50, y: 220)?.id == 1,
                   "standing: nothing on the covered part, window 1 on the open part")
            // F's bottom just above B's top: room limited to the gap
            let F2 = WinRect(id: 3, frame: CGRect(x: 300, y: 609, width: 300, height: 100))  // bottom 203 art = 3 above B
            let t2 = TopPiles()
            upd(t2, [F2, B], 0)
            let got = rain(t2, 110, 190, 3000, from: 202.9)
            expect(got > 0 && t2.maxVisibleHeight(of: 1) == 3, "snow under a window just above stays under it (max \(t2.maxVisibleHeight(of: 1)), caught \(got))")
        }

        // 2. slow move follows; corners are thin; cap holds
        do {
            let t = TopPiles(cap: 6)
            var f = CGRect(x: 300, y: 300, width: 300, height: 300)   // cols 100..200, top 200
            upd(t, [WinRect(id: 7, frame: f)], 0)
            let caught = rain(t, 100, 200, 2000)
            let h0 = t.snow(of: 7) ?? []
            expect(caught > 0 && (h0.max() ?? 0) <= 6, "flakes pile up to the cap (max \(h0.max() ?? 0))")
            expect(h0.first.map { $0 <= 1 } == true && h0.last.map { $0 <= 1 } == true && h0[1] <= 2,
                   "round corners stay thin: \(Array(h0.prefix(4))) ... \(Array(h0.suffix(4)))")
            let total = t.totalSnow
            for i in 1...10 {
                f.origin.x += 6; f.origin.y -= 3
                upd(t, [WinRect(id: 7, frame: f)], Double(i) * 0.4)
            }
            let tops = t.visibleTops
            expect(t.drainSpill().isEmpty && t.totalSnow == total && t.snow(of: 7) == h0,
                   "a slow move keeps the snow (\(t.totalSnow)/\(total))")
            expect(tops.first?.x0 == 120 && tops.first?.y == 190, "and it moved with the window: \(tops.first.map { "\(Int($0.x0))@\(Int($0.y))" } ?? "-")")
        }

        // 3. shaking drops it
        do {
            let t = TopPiles()
            var f = CGRect(x: 300, y: 300, width: 300, height: 300)
            upd(t, [WinRect(id: 7, frame: f)], 0)
            _ = rain(t, 100, 200, 2000)
            let total = t.totalSnow
            var now = 0.0
            for dx in [50.0, -50, 50, -50] {
                now += 0.3
                f.origin.x += dx
                upd(t, [WinRect(id: 7, frame: f)], now)
            }
            let s = t.drainSpill()
            expect(total > 0 && t.totalSnow == 0 && s.count == total, "shaking left-right drops all (\(s.count)/\(total))")
            expect(t.drainSpill().isEmpty, "drainSpill empties")
            // one big jump
            _ = rain(t, 100, 300, 2000)
            let tot2 = t.totalSnow
            f.origin.y -= 310
            upd(t, [WinRect(id: 7, frame: f)], now + 0.4)
            expect(tot2 > 0 && t.totalSnow == 0 && t.drainSpill().count == tot2, "a jump bigger than the window drops all")
        }

        // 4. closing drops it, where it was
        do {
            let t = TopPiles()
            upd(t, [WinRect(id: 7, frame: CGRect(x: 300, y: 300, width: 300, height: 300))], 0)
            _ = rain(t, 100, 200, 500)
            let total = t.totalSnow
            upd(t, [], 0.4)
            let s = t.drainSpill()
            expect(total > 0 && s.count == total && s.allSatisfy { $0.y >= 200 && $0.x >= 100 && $0.x < 200 },
                   "a closed window drops its snow from where it was (\(s.count))")
            expect(t.visibleTops.isEmpty && !t.catchFlake(x: 150, prevY: 300, y: 0), "and catches nothing after")
        }

        // 5. menu bar, floor
        do {
            let t = TopPiles()
            let high = WinRect(id: 1, frame: CGRect(x: 0, y: 400, width: 600, height: 480))    // top 880 -> 293 art >= 291
            let near = WinRect(id: 2, frame: CGRect(x: 700, y: 400, width: 600, height: 460))  // top 860 -> 287 art: 4 rows of room
            let low = WinRect(id: 3, frame: CGRect(x: 300, y: 0, width: 300, height: 60))      // top 60 -> 20 art < floor 25
            upd(t, [high, near, low], 0)
            let ids = Set(t.visibleTops.map(\.id))
            expect(!ids.contains(1), "no snow on a window whose top is under the menu bar")
            expect(!ids.contains(3), "a window top below the floor line is ignored")
            _ = rain(t, 240, 430, 4000)
            expect(t.maxVisibleHeight(of: 2) <= 4, "never piles above the menu bar line (max \(t.maxVisibleHeight(of: 2)))")
        }

        // 6. resize: wider adds empty cells, narrower drops the extra
        do {
            let t = TopPiles()
            upd(t, [WinRect(id: 7, frame: CGRect(x: 300, y: 300, width: 300, height: 300))], 0)
            _ = rain(t, 100, 200, 1500)
            let total = t.totalSnow
            upd(t, [WinRect(id: 7, frame: CGRect(x: 300, y: 300, width: 450, height: 300))], 0.4)
            expect(t.snow(of: 7)?.count == 150 && t.totalSnow == total && t.drainSpill().isEmpty, "wider: same snow, more room")
            upd(t, [WinRect(id: 7, frame: CGRect(x: 300, y: 300, width: 150, height: 300))], 0.8)
            let s = t.drainSpill()
            expect(t.snow(of: 7)?.count == 50 && s.count + t.totalSnow == total && !s.isEmpty, "narrower: the cut part falls (\(s.count))")
        }

        // 7. two screens: the second one left of and above the main one
        do {
            let main = screen
            let mainH = main.height
            let second = CGRect(x: -1280, y: 900, width: 1280, height: 800)
            // a window on the second screen, as CG gives it (y-down from main's top)
            let cg = CGRect(x: -1000, y: -700, width: 400, height: 300)
            let cocoa = WindowList.cocoa(fromCG: cg, mainHeight: mainH)
            expect(cocoa == CGRect(x: -1000, y: 1300, width: 400, height: 300), "CG -> Cocoa: \(cocoa)")
            let w = WinRect(id: 9, frame: cocoa)
            let t2 = TopPiles(), t1 = TopPiles()
            upd(t2, [w], 0, screen: second, top: Int((800 - 25) / 3.0), floor: 0)
            upd(t1, [w], 0)
            let v = t2.visibleTops
            // cols (−1000+1280)/3 = 93.3 -> 93 .. (−600+1280)/3 = 226.7 -> 227, top (1600−900)/3 = 233.3 -> 233
            expect(v.count == 1 && v[0].x0 == 93 && v[0].x1 == 227 && v[0].y == 233,
                   "second screen sees it at \(v.map { "\(Int($0.x0))..\(Int($0.x1))@\(Int($0.y))" })")
            expect(t1.visibleTops.isEmpty, "the main screen does not")
            // half on the main screen, half on the left screen
            let half = WinRect(id: 10, frame: CGRect(x: -150, y: 300, width: 300, height: 300))
            upd(t1, [half], 0)
            expect(t1.visibleTops.first.map { $0.x0 == 0 && $0.x1 == 50 } == true, "a window across two screens: only this screen's part")
            // moving to the other screen drops the snow here
            _ = rain(t1, 0, 50, 300)
            let total = t1.totalSnow
            upd(t1, [WinRect(id: 10, frame: CGRect(x: -900, y: 1000, width: 300, height: 300))], 0.4)
            expect(total > 0 && t1.drainSpill().count == total && t1.totalSnow == 0, "moved to the other screen: drops here")
        }

        // 8. clear and melt
        do {
            let t = TopPiles()
            upd(t, [WinRect(id: 7, frame: CGRect(x: 300, y: 300, width: 300, height: 300))], 0)
            _ = rain(t, 100, 200, 1500)
            let total = t.totalSnow
            for _ in 0..<600 { t.melt(dt: 1) }
            expect(t.totalSnow < total, "melting lowers it (\(t.totalSnow)/\(total))")
            _ = rain(t, 100, 200, 1500)
            let pts = t.clearAll()
            expect(t.totalSnow == 0 && !pts.isEmpty && t.drainSpill().isEmpty, "clearAll removes it without spill (\(pts.count) puffs)")
        }

        // 9. speed: 30 windows, 1000 art px wide screen
        do {
            let wide = CGRect(x: 0, y: 0, width: 3000, height: 1800)
            var r = TopRNG(state: 7)
            var ws: [WinRect] = []
            for i in 0..<30 {
                let w = Double.random(in: 300...1400, using: &r), h = Double.random(in: 200...900, using: &r)
                ws.append(WinRect(id: 100 + i, frame: CGRect(x: Double.random(in: 0...(3000 - w), using: &r),
                                                             y: Double.random(in: 80...(1700 - h), using: &r), width: w, height: h)))
            }
            let t = TopPiles()
            let u0 = Date()
            for k in 0..<20 { t.update(windows: ws, screenFrame: wide, art: art, topLimit: 590, floorY: 25, now: Double(k)) }
            let ut = Date().timeIntervalSince(u0) / 20
            let c0 = Date()
            var hits = 0
            for _ in 0..<200_000 {
                let x = Double.random(in: 0..<1000, using: &r), y = Double.random(in: 30..<590, using: &r)
                if t.catchFlake(x: x, prevY: y + 0.5, y: y) { hits += 1 }
            }
            let ct = Date().timeIntervalSince(c0) / 200_000
            print(String(format: "     update %.2f ms, catchFlake %.2f us (%d hits)", ut * 1000, ct * 1e6, hits))
            expect(ut < 0.02 && ct < 5e-6, "light enough with 30 windows on a 1000 px screen")
        }

        print(bad == 0 ? "windowtops: all ok" : "windowtops: \(bad) BAD")
        return bad == 0 ? 0 : 1
    }

    // MARK: - Still picture

    private static func writePNG(_ image: CGImage, to path: String) -> Bool {
        let url = URL(fileURLWithPath: path)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest)
    }

    /// A made-up desk: two windows, the front one hiding part of the back
    /// one's top; snow on both tops, Moongge standing on the front one. 2x.
    static func renderShot(to path: String) -> Int32 {
        let aw = 220, ah = 124, ground = 6, top = ah - 6
        let a = 3.0
        let S = 2 * 3
        let screenPt = CGRect(x: 0, y: 0, width: Double(aw) * a, height: Double(ah) * a)
        // art rects: (x, y, w, h)
        let back = (x: 14, y: 40, w: 120, h: 42)
        let front = (x: 96, y: 18, w: 106, h: 70)
        func pt(_ r: (x: Int, y: Int, w: Int, h: Int)) -> CGRect {
            CGRect(x: Double(r.x) * a, y: Double(r.y) * a, width: Double(r.w) * a, height: Double(r.h) * a)
        }
        let t = TopPiles(cap: 6)
        t.update(windows: [WinRect(id: 2, frame: pt(front)), WinRect(id: 1, frame: pt(back))],
                 screenFrame: screenPt, art: a, topLimit: top, floorY: ground, now: 0)
        var r = TopRNG(state: 11)
        for _ in 0..<2600 { _ = t.catchFlake(x: Double.random(in: 0..<Double(aw), using: &r), prevY: Double(ah), y: 0) }

        guard let ctx = Bitmap.context(width: aw, height: ah) else { return 1 }
        let p = Painter(ctx: ctx)
        p.rect(0, 0, aw, ah, Palette.cream)
        p.rect(0, 0, aw, ground, Palette.lightSky)
        p.rect(0, ground - 1, aw, 1, Palette.sky)
        func window(_ w: (x: Int, y: Int, w: Int, h: Int)) {
            let (x, y, ww, h) = (w.x, w.y, w.w, w.h)
            p.rect(x - 1, y - 1, ww + 2, h + 2, Palette.sky)
            p.rect(x, y, ww, h, Palette.snow)
            p.rect(x, y + h - 6, ww, 6, Palette.lightSky)
            p.rect(x + 3, y + h - 4, 2, 2, Palette.pink)
            p.rect(x + 7, y + h - 4, 2, 2, Palette.sky)
            for i in 0..<4 { p.rect(x + 5, y + h - 14 - i * 6, ww - 10 - (i % 2) * 14, 2, Palette.lightSky) }
            // round corners: cut the outer pixel at the top two corners
            p.dot(x - 1, y + h, Palette.cream)
            p.dot(x + ww, y + h, Palette.cream)
        }
        window(back)
        window(front)
        // the floor bank (simple, like the app's)
        for col in 0..<aw {
            let h = 3 + Int((sin(Double(col) * 0.13) + sin(Double(col) * 0.041 + 1)) * 1.2 + 1.5)
            p.rect(col, ground, 1, h, Palette.snow)
            p.dot(col, ground + h, Palette.sky)
        }
        t.render(p)
        // Moongge standing on the front window's snow
        if let s = t.surface(below: 170, y: Double(ah)) {
            p.moongge(left: 170 - MoonggeShape.square.w / 2, bottom: Int(s.y))
        }
        for _ in 0..<26 {
            p.flake(Int.random(in: 2..<(aw - 2), using: &r), Int.random(in: 30..<(ah - 4), using: &r),
                    big: Int.random(in: 0..<5, using: &r) == 0)
        }
        guard let img = ctx.makeImage(), let out = Bitmap.context(width: aw * S, height: ah * S) else { return 1 }
        out.interpolationQuality = .none
        out.draw(img, in: CGRect(x: 0, y: 0, width: aw * S, height: ah * S))
        guard let final = out.makeImage() else { return 1 }
        return writePNG(final, to: path) ? 0 : 1
    }
}
