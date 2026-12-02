import AppKit

let args = CommandLine.arguments

func value(after flag: String) -> String? {
    guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
    return args[i + 1]
}

// Developer options exist only in a build made with -D DEVTOOLS
// (scripts/build.sh --dev or --devtools). A release build ignores them,
// except --render-icon, which the build itself uses.
#if DEVTOOLS
for dev in [PlayDev.run, WindowTopsDev.run, MadeArtDev.run, WallpaperDev.run, SoundDev.run] {
    if let code = dev(args) { exit(code) }
}

if args.contains("--render-demo") {
    guard let dir = value(after: "--render-demo") else {
        print("usage: MoonggeSnowman --render-demo <dir> [--seconds N] [--size 1080x1920]")
        exit(2)
    }
    let seconds = value(after: "--seconds").flatMap(Double.init) ?? Reel.baseSeconds
    var w = 1080, h = 1920
    if let s = value(after: "--size") {
        let parts = s.lowercased().split(separator: "x").compactMap { Int($0) }
        if parts.count == 2, parts[0] > 0, parts[1] > 0 { w = parts[0]; h = parts[1] }
    }
    exit(Reel.render(outDir: dir, seconds: max(3, seconds), width: w, height: h))
}

/// Same rule as the app: https, or http://127.0.0.1 in a developer build only.
func devServer(_ raw: String) -> URL {
    guard let u = FriendsConfig.serverURL(raw) else {
        print("이 빌드에서 쓸 수 없는 서버 주소예요(출시 빌드는 https만): \(raw)")
        exit(2)
    }
    return u
}

if let server = value(after: "--friends-selftest") {
    // Developer check: walk every route once against a server and print what
    // came back. Use with a local server to see exactly what is sent.
    let api: FriendsAPI = server == "fake" ? FakeFriendsAPI() : HTTPFriendsAPI(base: devServer(server))
    let done = DispatchSemaphore(value: 0)
    Task {
        func step(_ name: String, _ f: () async throws -> String) async {
            do { print("ok   \(name): \(try await f())") } catch { print("fail \(name): \(error)") }
        }
        await step("register") { let r = try await api.register(); api.token = r.token; return "device \(r.deviceId.prefix(6))…" }
        await step("nickname") { try await api.setNickname("눈송이"); return "눈송이" }
        await step("status") { try await api.putStatus(.working, snowman: 0); return "working/0" }
        await step("invite") { let i = try await api.createInvite(); return "\(i.code) \(i.minutes)min" }
        await step("accept(bad)") { _ = try await api.accept("MOON-0000-0000-0000"); return "accepted?" }
        await step("friends") { let f = try await api.friends(); return "\(f.list.count) friends, \(f.cheers) cheers, \(f.snowballs.count) snowballs" }
        await step("snowball(not friend)") { try await api.throwSnowball("nobody"); return "accepted?!" }
        await step("delete me") { try await api.deleteMe(); return "deleted" }
        done.signal()
    }
    done.wait()
    exit(0)
}

if let server = value(after: "--friends-pairtest") {
    // Developer check: two pretend Macs (A and B) become friends through the
    // server, cheer, and then both turn sharing off.
    let url = server == "fake" ? nil : devServer(server)
    func make() -> FriendsAPI { url.map { HTTPFriendsAPI(base: $0) } ?? FakeFriendsAPI() }
    let a = make(), b = make()
    let done = DispatchSemaphore(value: 0)
    Task {
        do {
            a.token = try await a.register().token
            b.token = try await b.register().token
            try await a.setNickname("눈송이")
            try await b.setNickname("콩떡")
            let inv = try await a.createInvite()
            print("A invite \(inv.code)")
            do { _ = try await a.accept(inv.code); print("A own code accepted?!") } catch { print("A own code -> \(error)") }
            let fb = try await b.accept(inv.code.lowercased().replacingOccurrences(of: "-", with: ""))
            print("B accepted (lowercase, no dashes) -> friend \(fb?.shownName ?? "?")")
            do { _ = try await b.accept(inv.code); print("reuse accepted?!") } catch { print("B reuse -> \(error)") }
            try await a.putStatus(.overtime, snowman: 3)
            let lb = try await b.friends()
            print("B sees: " + lb.list.map { "\($0.shownName) \($0.state?.rawValue ?? "null") \($0.snowman)" }.joined(separator: ", "))
            if let fid = lb.list.first?.friendId {
                try await b.cheer(fid)
                do { try await b.cheer(fid); print("2nd cheer accepted?!") } catch { print("B 2nd cheer -> \(error)") }
            }
            // snowballs: B throws at A once; a second one within a minute is refused
            if let fid = lb.list.first?.friendId {
                try await b.throwSnowball(fid)
                print("B threw a snowball")
                do { try await b.throwSnowball(fid); print("2nd snowball accepted?!") } catch { print("B 2nd snowball -> \(error)") }
            }
            let la = try await a.friends()
            print("A sees: " + la.list.map { "\($0.shownName) \($0.state?.rawValue ?? "null")" }.joined(separator: ", ") + ", cheers \(la.cheers)")
            // (the fake server echoes the throw back to B and adds a stranger; a real one delivers to A)
            let landed = url == nil ? try await b.friends() : la
            let shown = Friends.knownSnowballs(landed.snowballs, in: landed.list).map(\.shownName)
            print("snowballs \(landed.snowballs) -> shown from: \(shown) (unknown ids ignored: \(landed.snowballs.count - shown.count))")
            let again = url == nil ? try await b.friends() : try await a.friends()
            print("read again: \(again.snowballs.count) snowballs (emptied once read)")
            if let fid = la.list.first?.friendId { try await a.unfriend(fid) }
            print("after unfriend B sees \(try await b.friends().list.count)")
            try await a.deleteMe()
            try await b.deleteMe()
            do { _ = try await a.friends(); print("A still works?!") } catch { print("A after delete -> \(error)") }
        } catch { print("fail: \(error)") }
        done.signal()
    }
    done.wait()
    exit(0)
}

if let text = value(after: "--render-text"), let file = value(after: "--out") {
    // Developer check: draw a line with the pixel letters, 6x.
    let lines = text.components(separatedBy: "/")
    let w = (lines.map { PixelFont.width($0) }.max() ?? 1) + 4, h = lines.count * 18 + 2
    if let c = Bitmap.context(width: w, height: h) {
        let p = Painter(ctx: c)
        p.rect(0, 0, w, h, Palette.cream)
        for (i, l) in lines.enumerated() { PixelFont.draw(l, x: 2, y: h - 16 - i * 18, color: Palette.navy, in: p) }
        if let img = c.makeImage(), let o = Bitmap.context(width: w * 6, height: h * 6) {
            o.interpolationQuality = .none
            o.draw(img, in: CGRect(x: 0, y: 0, width: w * 6, height: h * 6))
            _ = o.makeImage().map { Offscreen.writePNG($0, to: URL(fileURLWithPath: file)) }
        }
    }
    exit(0)
}

if let names = value(after: "--render-bubble"), let file = value(after: "--out") {
    // Developer check: friends' "○○ 퇴근했대" bubbles, one per name ("/" between), 3x.
    let k = 3
    let bubbles = names.components(separatedBy: "/").compactMap { Bubble.make(Texts.friendLeft, name: $0, scale: k) }
    let w = (bubbles.map(\.width).max() ?? 1) + 4, h = bubbles.reduce(2) { $0 + $1.height + 2 }
    if let c = Bitmap.context(width: w * k, height: h * k) {
        c.setFillColor(Palette.lightSky)
        c.fill(CGRect(x: 0, y: 0, width: w * k, height: h * k))
        var y = h - 2
        for b in bubbles {
            y -= b.height
            c.draw(b.image, in: CGRect(x: 2 * k, y: y * k, width: b.width * k, height: b.height * k))
            y -= 2
        }
        _ = c.makeImage().map { Offscreen.writePNG($0, to: URL(fileURLWithPath: file)) }
    }
    exit(0)
}

if args.contains("--nickname-check") {
    // Developer check: the server's test/nickname-cases.json on stdin
    // ({"pass": [...], "fail": [[name, reason], ...]}). Prints what differs.
    let data = FileHandle.standardInput.readDataToEndOfFile()
    guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { print("not json"); exit(2) }
    var cases: [(String, String?)] = (j["pass"] as? [String] ?? []).map { ($0, nil) }
    cases += (j["fail"] as? [[String]] ?? []).compactMap { $0.count == 2 ? ($0[0], "bad_nickname:" + $0[1]) : nil }
    var bad = 0
    for (name, want) in cases where NicknameFilter.code(name) != want {
        bad += 1
        print("DIFF \(name.debugDescription): app \(NicknameFilter.code(name) ?? "ok"), server \(want ?? "ok")")
    }
    print("\(cases.count - bad)/\(cases.count) same as the server")
    exit(bad == 0 ? 0 : 1)
}

if let file = value(after: "--render-card") {
    exit(Offscreen.renderCard(to: file))
}

if args.contains("--countdown-check") {
    // Developer check: countdown words, and the day snowball through a day.
    // At off-work (0 left) the ball must be exactly the snowman's size, and
    // it must never be bigger than the snowman you would get at that moment.
    var bad = 0
    for left in [3 * 3600 + 18 * 60, 3 * 3600, 3600, 3599, 61, 60, 59, 1] {
        print("\(left)s -> \(Texts.countdown(left))")
    }
    for maxR in [18, 14, 8] {
        for dayHours in [1, 3, 6, 9] {
            let total = dayHours * 3600
            var prev = 0, row: [String] = []
            for on in stride(from: 0, through: total, by: 600) {
                let r = Tuning.dayBallRadius(secondsOn: on, secondsLeft: total - on, maxRadius: maxR)
                let full = Tuning.snowmanRadius(level: Tuning.snowmanLevel(seconds: on), maxRadius: maxR)
                if r > full || r < prev { bad += 1; print("BAD max \(maxR) day \(dayHours)h on \(on): ball \(r), snowman \(full)") }
                if on == total && r != full { bad += 1; print("BAD at off-work: ball \(r), snowman \(full)") }
                if on % 3600 == 0 { row.append("\(on / 3600)h:\(r)") }
                prev = r
            }
            print("max \(maxR) day \(dayHours)h  " + row.joined(separator: " "))
        }
    }
    print(bad == 0 ? "ok: ball never bigger than the snowman, equal at off-work" : "\(bad) problems")
    exit(bad == 0 ? 0 : 1)
}

if args.contains("--floor-check") {
    // Developer check: the day snowball (also while it rolls in) and the
    // snowman stay on the usable floor: on the screen and off a side dock.
    var bad = 0, cases = 0
    for w in [110, 220, 432, 864] {
        for (l, r) in [(0, w), (0, w - 24), (24, w), (24, w - 24)] {
            for spot in [0.0, 0.3, 0.7, 0.95, 1.0] {
                let sc = SnowScene(width: w, height: 120, ground: 6, top: 114, left: l, right: r, seed: 7)
                sc.snowmanSpot = spot
                func inside(_ x: Double, _ rad: Int, _ what: String) {
                    cases += 1
                    if x - Double(rad) < Double(l) || x + Double(rad) > Double(r) {
                        bad += 1; print("BAD w \(w) floor \(l)..<\(r) spot \(spot) \(what): x \(x) r \(rad)")
                    }
                }
                for rad in 1...sc.maxSnowmanRadius {
                    sc.setDayBall(radius: rad)
                    for _ in 0..<50 {
                        if let b = sc.dayBall { inside(sc.dayBallPosition(b).x, b.r, "ball") }
                        sc.step(dt: 1 / 30, cursor: nil)
                    }
                }
                sc.buildSnowman(radius: sc.maxSnowmanRadius, greet: false, animate: false)
                if let s = sc.snowman { inside(Double(s.x), s.rb + 2, "snowman"); inside(Double(s.headStartX), s.rh, "head start") }
                sc.beginSnowmanDrag()
                for x in [-50.0, Double(w) + 50] {
                    sc.dragSnowman(toX: x)
                    if let s = sc.snowman { inside(Double(s.x), s.rb + 2, "dragged") }
                }
                sc.endSnowmanDrag()
            }
        }
    }
    print(bad == 0 ? "ok: \(cases) checks, snowball and snowman stay on the floor" : "\(bad) problems")
    exit(bad == 0 ? 0 : 1)
}

if let kind = value(after: "--render-shot") {
    guard let file = value(after: "--out") else { print("usage: --render-shot <countdown|ball|moved> --out <file.png>"); exit(2) }
    exit(Offscreen.renderShot(kind, to: file))
}

#endif

if let dir = value(after: "--render-icon") {
    exit(Offscreen.renderIcon(outDir: dir))
}

let app = NSApplication.shared
#if DEVTOOLS
let delegate = AppDelegate(
    testOffWorkSeconds: value(after: "--offwork-in").flatMap(Double.init),
    overtimeEvery: value(after: "--overtime-every").flatMap(Double.init),
    daySpeed: value(after: "--day-speed").flatMap(Int.init),
    friendsServer: value(after: "--friends-server")
)
#else
let delegate = AppDelegate(testOffWorkSeconds: nil, overtimeEvery: nil, daySpeed: nil, friendsServer: nil)
#endif
app.delegate = delegate
app.run()
