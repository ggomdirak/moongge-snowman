import AppKit
import QuartzCore

/// Borderless, see-through window covering one screen, on every Space and
/// over full-screen apps. It lets clicks through except where Moongge, the
/// finished snowman or (with option held) the snow bank is under the cursor.
/// It is a non-activating panel, so touching Moongge does not take focus
/// away from the app you are working in.
final class OverlayPanel: NSPanel {
    init(frame: NSRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class OverlayView: NSView {
    var onDown: ((NSEvent) -> Void)?
    var onDrag: ((NSEvent) -> Void)?
    var onUp: ((NSEvent) -> Void)?
    var onRight: ((NSEvent) -> Void)?
    override func rightMouseDown(with event: NSEvent) { onRight?(event) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onDown?(event) }
    override func mouseDragged(with event: NSEvent) { onDrag?(event) }
    override func mouseUp(with event: NSEvent) { onUp?(event) }
}

/// One screen: its window, its scene and the small bitmap the scene is drawn
/// into. The bitmap is shown with nearest-neighbor scaling, so each art pixel
/// is exactly `Tuning.artPoint` points and nothing is blurred.
final class ScreenStage {
    let displayID: CGDirectDisplayID
    let window: OverlayPanel
    let scene: SnowScene
    private let view: OverlayView
    private var frame: NSRect
    private var backing: CGFloat
    private var ctx: CGContext
    private let artLayer = CALayer()
    private let bubbleLayer = CALayer()
    /// What made snowmen say (a few small layers, reused).
    private var playBubbleLayers: [CALayer] = []
    private var bubbles: [String: Bubble] = [:]
    private var pending = 0.0
    private var drawnOnce = false

    /// Asks the app to show the snowman menu at this click.
    var onSnowmanClick: ((NSEvent, NSView) -> Void)?
    /// The snowman was dragged to a new spot (share of the screen width).
    var onSnowmanMoved: ((Double) -> Void)?
    /// A made snowman or ball was clicked (right: right click) — the app shows its menu.
    var onPieceMenu: ((NSEvent, NSView, Int, Bool) -> Void)?
    /// The off-work snowman was right-clicked.
    var onSnowmanRightClick: ((NSEvent, NSView) -> Void)?
    /// Moongge was right-clicked (or control-clicked): the app shows its menu.
    var onMoonggeRightClick: ((NSEvent, NSView) -> Void)?
    /// Moongge was double-clicked (no third click came): today's line.
    var onQuote: (() -> Void)?
    /// Something you made changed (to save).
    var onPlayChanged: (() -> Void)?
    /// Extra hearts to float over Moongge (friends' cheers).
    var hearts = 0

    // touch state
    private var pressing = false
    private var dragging = false
    private var pressStart = CGPoint.zero
    private var grabOffset = CGPoint.zero
    private var doodling = false
    private var pressingSnowman = false
    private var draggingSnowman = false
    private var snowmanGrab = 0.0
    private var lastBubbleKey = ""
    private var lastDoodle = CGPoint.zero
    private var heartAge = 0.0
    private var pressTime = 0.0
    private var droppedBall = false
    private var pressingPiece: Int?
    private var holdingPiece: Int?
    private var pieceGrab = CGPoint.zero
    private var samples: [(t: Double, p: CGPoint)] = []
    private var pet = PetDetector()
    private var taps = TapCounter()

    static func displayID(of screen: NSScreen) -> CGDirectDisplayID {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    private static func geometry(_ screen: NSScreen) -> (w: Int, h: Int, ground: Int, top: Int, left: Int, right: Int) {
        let a = Double(Tuning.artPoint)
        let f = screen.frame, v = screen.visibleFrame
        let w = Int((f.width / a).rounded(.up))
        let h = Int((f.height / a).rounded(.up))
        let ground = Int(((v.minY - f.minY) / a).rounded(.up))
        let top = Int(((v.maxY - f.minY) / a).rounded(.down))
        // a dock on the left or right: keep the snowman and snowball off it
        let left = Int(((v.minX - f.minX) / a).rounded(.up))
        let right = Int(((v.maxX - f.minX) / a).rounded(.down))
        return (w, h, ground, top, left, right)
    }

    init?(screen: NSScreen, arrive: Bool) {
        displayID = Self.displayID(of: screen)
        frame = screen.frame
        backing = screen.backingScaleFactor
        let g = Self.geometry(screen)
        guard let c = Bitmap.context(width: g.w, height: g.h) else { return nil }
        ctx = c
        scene = SnowScene(width: g.w, height: g.h, ground: g.ground, top: g.top, left: g.left, right: g.right, arrive: arrive)
        window = OverlayPanel(frame: screen.frame)
        view = OverlayView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.wantsLayer = true
        view.layer = CALayer()
        for l in [artLayer, bubbleLayer] {
            l.magnificationFilter = .nearest
            l.minificationFilter = .nearest
            l.contentsGravity = .resize
            l.actions = ["contents": NSNull(), "position": NSNull(), "bounds": NSNull(), "hidden": NSNull(), "frame": NSNull()]
            view.layer?.addSublayer(l)
        }
        bubbleLayer.isHidden = true
        window.contentView = view
        layoutArt(g.w, g.h)
        window.setFrame(screen.frame, display: false)
        view.onDown = { [weak self] e in self?.mouseDown(e) }
        view.onDrag = { [weak self] e in self?.mouseDragged(e) }
        view.onUp = { [weak self] e in self?.mouseUp(e) }
        view.onRight = { [weak self] e in self?.rightMouseDown(e) }
    }

    private func layoutArt(_ w: Int, _ h: Int) {
        let a = CGFloat(Tuning.artPoint)
        artLayer.frame = CGRect(x: 0, y: 0, width: CGFloat(w) * a, height: CGFloat(h) * a)
    }

    func update(screen: NSScreen, rescale: Bool = false) {
        let g = Self.geometry(screen)
        if screen.frame.size != frame.size || rescale, let c = Bitmap.context(width: g.w, height: g.h) { ctx = c }
        frame = screen.frame
        if screen.backingScaleFactor != backing || rescale { backing = screen.backingScaleFactor; bubbles.removeAll() }
        scene.resize(width: g.w, height: g.h, ground: g.ground, top: g.top, left: g.left, right: g.right)
        window.setFrame(screen.frame, display: false)
        view.frame = NSRect(origin: .zero, size: screen.frame.size)
        layoutArt(g.w, g.h)
        drawnOnce = false
    }

    // MARK: - Mouse

    private func art(_ global: NSPoint) -> CGPoint {
        let a = Double(Tuning.artPoint)
        return CGPoint(x: (global.x - frame.minX) / a, y: (global.y - frame.minY) / a)
    }

    private func art(of event: NSEvent) -> CGPoint {
        let p = view.convert(event.locationInWindow, from: nil)
        let a = Double(Tuning.artPoint)
        return CGPoint(x: p.x / a, y: p.y / a)
    }

    private func mouseDown(_ e: NSEvent) {
        let p = art(of: e)
        if e.modifierFlags.contains(.control), scene.hitPiece(p) == nil, scene.hitMoongge(p) {
            onMoonggeRightClick?(e, view)
            return
        }
        if let id = scene.hitPiece(p) {
            pressingPiece = id
            pressStart = p
            samples = [(e.timestamp, p)]
            if let i = scene.index(of: id) {
                pieceGrab = CGPoint(x: scene.pieces[i].x - p.x, y: scene.pieces[i].y - p.y)
                // a snowball is picked up at once; a snowman waits (a click opens its menu)
                if !scene.pieces[i].isSnowman { holdingPiece = id; scene.grabPiece(id) }
            }
        } else if scene.hitMoongge(p) {
            pressing = true
            dragging = false
            pressTime = CACurrentMediaTime()
            droppedBall = false
            pressStart = p
            grabOffset = CGPoint(x: scene.mx - p.x, y: scene.my - p.y)
            scene.press()
        } else if scene.hitSnowman(p) {
            // a short press opens the decor menu (on mouse up), a move drags
            pressingSnowman = true
            draggingSnowman = false
            pressStart = p
            snowmanGrab = Double(scene.snowman?.x ?? Int(p.x)) - p.x
        } else if e.modifierFlags.contains(.option) && scene.inBank(p) {
            doodling = true
            lastDoodle = p
            scene.doodle(from: p, to: p)
        }
    }

    private func mouseDragged(_ e: NSEvent) {
        let p = art(of: e)
        if let id = pressingPiece {
            samples.append((e.timestamp, p))
            samples.removeAll { e.timestamp - $0.t > 0.12 }
            if holdingPiece == nil && hypot(p.x - pressStart.x, p.y - pressStart.y) > Tuning.dragThreshold {
                holdingPiece = id
                scene.grabPiece(id)
            }
            if holdingPiece != nil { scene.moveHeld(id, toX: p.x + pieceGrab.x, y: p.y + pieceGrab.y) }
        } else if pressing {
            if !droppedBall && !dragging && hypot(p.x - pressStart.x, p.y - pressStart.y) > 1.5 {
                dragging = true
                scene.beginDrag()
            }
            if dragging { scene.drag(toX: p.x + grabOffset.x, bottom: p.y + grabOffset.y) }
        } else if pressingSnowman {
            if !draggingSnowman && hypot(p.x - pressStart.x, p.y - pressStart.y) > Tuning.dragThreshold {
                draggingSnowman = true
                scene.beginSnowmanDrag()
            }
            if draggingSnowman { scene.dragSnowman(toX: p.x + snowmanGrab) }
        } else if doodling {
            scene.doodle(from: lastDoodle, to: p)
            lastDoodle = p
        }
    }

    private func mouseUp(_ e: NSEvent) {
        if let id = pressingPiece {
            if let held = holdingPiece {
                let v = releaseVelocity(e)
                scene.releasePiece(held, vx: v.x, vy: v.y)
                // a snowman clicked without moving: its menu
                if let i = scene.index(of: id), scene.pieces[i].isSnowman,
                   hypot(art(of: e).x - pressStart.x, art(of: e).y - pressStart.y) <= Tuning.dragThreshold {
                    onPieceMenu?(e, view, id, false)
                }
            } else {
                onPieceMenu?(e, view, id, false)
            }
            onPlayChanged?()
        }
        pressingPiece = nil
        holdingPiece = nil
        samples.removeAll()
        if pressing {
            if dragging { scene.endDrag() } else if !droppedBall { tapMoongge() }
        }
        if pressingSnowman {
            if draggingSnowman {
                if let spot = scene.endSnowmanDrag() { onSnowmanMoved?(spot) }
            } else if scene.snowman != nil {
                onSnowmanClick?(e, view)
            }
        }
        pressing = false
        dragging = false
        doodling = false
        pressingSnowman = false
        draggingSnowman = false
    }

    /// A short click on Moongge: snow as before (펑펑), and quick clicks count.
    private func tapMoongge() {
        scene.poke()
        let gap = Tuning.tapGap ?? min(0.6, max(0.25, NSEvent.doubleClickInterval))
        switch taps.tap(now: CACurrentMediaTime(), gap: gap) {
        case .tickle?: scene.tickle()
        case .sulk?: scene.sulk()
        case .blizzard?: scene.startBlizzard()
        default: break
        }
    }

    private func releaseVelocity(_ e: NSEvent) -> CGPoint {
        let p = art(of: e)
        samples.append((e.timestamp, p))
        samples.removeAll { e.timestamp - $0.t > 0.12 }
        guard let first = samples.first, e.timestamp - first.t > 0.01 else { return .zero }
        let dt = e.timestamp - first.t
        return CGPoint(x: (p.x - first.p.x) / dt, y: (p.y - first.p.y) / dt)
    }

    private func rightMouseDown(_ e: NSEvent) {
        let p = art(of: e)
        if let id = scene.hitPiece(p) {
            onPieceMenu?(e, view, id, true)
        } else if scene.hitMoongge(p) {
            onMoonggeRightClick?(e, view)
        } else if scene.hitSnowman(p) {
            onSnowmanRightClick?(e, view)
        }
    }

    // MARK: - Frame

    func tick(dt: Double) {
        let m = NSEvent.mouseLocation
        let here = frame.contains(m)
        let c = here ? art(m) : nil
        let option = NSEvent.modifierFlags.contains(.option)

        // take the mouse only where there is something to touch
        var interactive = pressing || doodling || pressingSnowman || pressingPiece != nil
        let onMoongge = c.map { scene.hitMoongge($0) } ?? false
        if let c, !interactive {
            interactive = onMoongge || scene.hitSnowman(c) || scene.hitPiece(c) != nil || (option && scene.inBank(c))
        }
        // hold Moongge still for a moment: it drops a snowball
        if pressing && !dragging && !droppedBall && CACurrentMediaTime() - pressTime >= Tuning.holdForBall {
            droppedBall = true
            if scene.dropBallFromMoongge() { onPlayChanged?() }
        }
        scene.hovering = onMoongge && !pressing
        // petting: the cursor rubbing over Moongge without pressing
        if let c, onMoongge, !interactiveBusy {
            if pet.feed(x: c.x - scene.mx, now: CACurrentMediaTime()) { scene.pet() }
        } else {
            pet.reset()
        }
        if taps.poll(now: CACurrentMediaTime()) == .quote { onQuote?() }
        if window.ignoresMouseEvents == interactive { window.ignoresMouseEvents = !interactive }

        // the cursor sweeps snow unless you are writing (option) or holding Moongge
        let sweepCursor = (option || pressing || doodling || pressingSnowman || pressingPiece != nil) ? nil : c

        pending += dt
        if heartAge > 0 || hearts > 0 { heartAge += dt }
        let fast = scene.needsFullRate(cursor: sweepCursor) || hearts > 0 || doodling
        // the countdown bubble came or went (hover, or a new minute): draw now
        let bubbleKey = scene.countdownTip == nil ? "" : (scene.countdownText ?? "")
        let force = bubbleKey != lastBubbleKey
        lastBubbleKey = bubbleKey
        if scene.isStill && drawnOnce && !fast && !force { pending = 0; return }
        if !fast && !force && pending < 1 / Tuning.idleFps { return }
        scene.step(dt: pending, cursor: sweepCursor)
        pending = 0
        if !scene.playEvents.isEmpty {
            let changed = scene.playEvents.contains { if case .dropped = $0 { return false }; return true }
            scene.playEvents.removeAll()
            if changed { onPlayChanged?() }
        }
        draw()
    }

    private var interactiveBusy: Bool { pressing || doodling || pressingSnowman || pressingPiece != nil }

    private func draw() {
        drawnOnce = true
        ctx.clear(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
        let p = Painter(ctx: ctx)
        scene.render(p)
        if hearts > 0 { drawHearts(p) }
        artLayer.contents = ctx.makeImage()

        // what Moongge says wins over the small countdown bubble
        // (말풍선 끄기: only the off-work greeting and the big countdown stay)
        var said: (tip: (x: Double, y: Double), text: String, name: String?, px: Double)?
        if let tip = scene.bubbleTip, Tuning.showsTalk(scene.talkText) {
            said = (tip, scene.talkText, scene.talkName, Tuning.talkPx)
        } else if let tip = scene.countdownTip, let text = scene.countdownText {
            if scene.countdownBig { said = (tip, text, nil, Double(Tuning.bigCountdownBubblePoint)) }
            else if !Tuning.bubblesOff { said = (tip, text, nil, Tuning.countdownPx) }
        }
        if let said {
            let a = Double(Tuning.artPoint), s = devicePx(said.px)
            guard let b0 = bubble(said.text, name: said.name, tail: true, px: said.px) else { return }
            let (rect, tail) = Bubble.frame(tip: said.tip, width: b0.width, height: b0.height, tipX: b0.tipX,
                                            art: a, px: s, canvasWidth: frame.width,
                                            topLimit: Double(scene.top) * a)
            let b = tail ? b0 : (bubble(said.text, name: said.name, tail: false, px: said.px) ?? b0)
            bubbleLayer.contents = b.image
            bubbleLayer.frame = rect
            bubbleLayer.isHidden = false
        } else if !bubbleLayer.isHidden {
            bubbleLayer.isHidden = true
        }
        drawPlayBubbles()
    }

    private func drawPlayBubbles() {
        let list = Tuning.bubblesOff ? [] : scene.playBubbles.prefix(4)
        let a = Double(Tuning.artPoint), s = devicePx(Tuning.playPx)
        for (k, said) in list.enumerated() {
            if k >= playBubbleLayers.count {
                let l = CALayer()
                l.magnificationFilter = .nearest
                l.minificationFilter = .nearest
                l.contentsGravity = .resize
                l.actions = ["contents": NSNull(), "position": NSNull(), "bounds": NSNull(), "hidden": NSNull(), "frame": NSNull()]
                view.layer?.insertSublayer(l, below: bubbleLayer)
                playBubbleLayers.append(l)
            }
            let l = playBubbleLayers[k]
            guard let b0 = bubble(said.text, name: said.name, tail: true, px: Tuning.playPx) else { continue }
            let (rect, tail) = Bubble.frame(tip: said.tip, width: b0.width, height: b0.height, tipX: b0.tipX,
                                            art: a, px: s, canvasWidth: frame.width, topLimit: Double(scene.top) * a)
            let b = tail ? b0 : (bubble(said.text, name: said.name, tail: false, px: Tuning.playPx) ?? b0)
            l.contents = b.image
            l.frame = rect
            l.isHidden = false
        }
        for k in list.count..<playBubbleLayers.count where !playBubbleLayers[k].isHidden { playBubbleLayers[k].isHidden = true }
    }

    /// Real screen pixels per bubble pixel: a whole number, so 1.5 points
    /// is 3 pixels on a Retina screen (and 2 on a plain one).
    private func deviceScale(_ px: Double) -> Int { max(1, Int((max(1, px) * max(1, backing)).rounded())) }
    /// The points one bubble pixel really takes after rounding.
    private func devicePx(_ px: Double) -> Double { Double(deviceScale(px)) / max(1, backing) }

    private func bubble(_ text: String, name: String?, tail: Bool, px: Double) -> Bubble? {
        // drawn at the screen's real pixels so the nickname is sharp
        let scale = deviceScale(px)
        let key = "\(tail ? "t" : "n")\(scale):\(name ?? "")\u{1}\(text)"
        if let b = bubbles[key] { return b }
        if bubbles.count > 40 { bubbles.removeAll() }
        let b = Bubble.make(text, name: name, tail: tail, scale: scale)
        bubbles[key] = b
        return b
    }

    /// Pink pixel hearts rising over Moongge (cheers from friends).
    private func drawHearts(_ p: Painter) {
        let n = min(hearts, 5)
        for i in 0..<n {
            let t = heartAge - Double(i) * 0.5
            guard t > 0 else { continue }
            let y = scene.moonggeBottom + scene.shape.height + 2 + Int(t * 6) % 24
            let x = scene.moonggeLeft + 4 + (i * 5) % 12
            Painter.heart(p, x: x, y: y)
        }
        if heartAge > 6 { hearts = 0; heartAge = 0 }
    }

    /// This screen's frame (Cocoa, points).
    var screenFrame: NSRect { frame }

    /// 일할 때 모드: the snow window goes behind every app window (just
    /// above the desktop icons), so work windows stay clear.
    func setWorkMode(_ on: Bool) {
        let desk = Int(CGWindowLevelForKey(.desktopIconWindow)) + 1
        window.level = on ? NSWindow.Level(rawValue: desk) : .statusBar
        drawnOnce = false
    }

    /// New window positions (window tops). Off: nil.
    func updateTops(_ wins: [WinRect]?, now: Double) {
        guard let wins else { scene.tops = nil; return }
        if scene.tops == nil { scene.tops = TopPiles() }
        scene.tops?.update(windows: wins, screenFrame: frame, art: Double(Tuning.artPoint),
                           topLimit: scene.top, floorY: scene.ground, now: now)
    }

    func show() { window.orderFrontRegardless(); drawnOnce = false }
    func hide() {
        window.orderOut(nil)
        pressing = false
        dragging = false
        doodling = false
        pressingSnowman = false
        if let h = holdingPiece { scene.releasePiece(h, vx: 0, vy: 0) }
        pressingPiece = nil
        holdingPiece = nil
        if draggingSnowman, let spot = scene.endSnowmanDrag() { onSnowmanMoved?(spot) }
        draggingSnowman = false
    }
}

extension Painter {
    static func heart(_ p: Painter, x: Int, y: Int) {
        let rows = [".#.#.", "#####", "#####", ".###.", "..#.."]
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() where ch == "#" { p.dot(x + c, y + 4 - r, Palette.pink) }
        }
    }
}
