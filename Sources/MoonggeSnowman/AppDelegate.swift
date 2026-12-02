import AppKit
import UniformTypeIdentifiers
import ServiceManagement

/// What we keep between launches, in this Mac's app settings (UserDefaults):
/// off-work time, snow amount, the snowman's dress and spot, the countdown
/// switch, and how long the app was on today. The friends feature keeps its own few keys (see Friends.swift).
struct Store {
    private let d: UserDefaults
    init(defaults: UserDefaults = .standard) { d = defaults }
    private enum Key {
        static let offWork = "offWorkMinutes"
        static let snow = "snowLevel"
        static let day = "todayDate"
        static let seconds = "todaySeconds"
        static let hat = "decorHat"
        static let scarf = "decorScarf"
        static let face = "decorFace"
        static let hideFromCapture = "hideFromCapture"
        static let snowmanSpot = "snowmanSpot"
        static let countdown = "countdownBubble"
        static let play = "playPieces"
        static let workMode = "workMode"
        static let windowTops = "windowTops"
        static let workStart = "workStartMinutes"
        static let workDays = "workDays"
        static let size = "sizeLevel"
        static let countdownBig = "countdownBig"
        static let bubbleSize = "bubbleSize"
        static let sound = "soundOn"
        static let soundAsked = "soundAsked"
        static let offLevel = "offWorkLevel"
        static let offLevelDay = "offWorkLevelDate"
    }

    /// Start of work, minutes after midnight (dozing before it).
    var workStartMinutes: Int {
        get { (d.object(forKey: Key.workStart) as? Int) ?? Tuning.defaultWorkStart }
        nonmutating set { d.set(newValue, forKey: Key.workStart) }
    }

    /// Work days as Calendar weekdays (1 = Sunday). Default Monday to Friday.
    var workDays: Set<Int> {
        get { (d.array(forKey: Key.workDays) as? [Int]).map { Set($0.filter { (1...7).contains($0) }) } ?? Tuning.defaultWorkDays }
        nonmutating set { d.set(newValue.sorted(), forKey: Key.workDays) }
    }

    /// 말풍선 크기: 0 작게, 1 보통, 2 크게, 3 끄기 (Tuning.bubbleSizes).
    var bubbleSize: Int {
        get { min(Tuning.bubbleOff, max(0, (d.object(forKey: Key.bubbleSize) as? Int) ?? Tuning.defaultBubbleSize)) }
        nonmutating set { d.set(newValue, forKey: Key.bubbleSize) }
    }

    /// Sound on (off by default) and whether the one-time note was shown.
    var soundOn: Bool {
        get { d.bool(forKey: Key.sound) }
        nonmutating set { d.set(newValue, forKey: Key.sound) }
    }
    var soundAsked: Bool {
        get { d.bool(forKey: Key.soundAsked) }
        nonmutating set { d.set(newValue, forKey: Key.soundAsked) }
    }

    /// 작게 · 보통 · 크게 (Tuning.sizes).
    var sizeLevel: Int {
        get { min(Tuning.sizes.count - 1, max(0, (d.object(forKey: Key.size) as? Int) ?? Tuning.defaultSize)) }
        nonmutating set { d.set(newValue, forKey: Key.size) }
    }

    /// Big countdown in minutes from 90 minutes before off-work (off at first).
    var countdownBig: Bool {
        get { d.bool(forKey: Key.countdownBig) }
        nonmutating set { d.set(newValue, forKey: Key.countdownBig) }
    }

    /// Snowballs and snowmen you made, per screen (display number -> list).
    var playPieces: [String: [[String: Any]]] {
        get {
            guard let data = d.data(forKey: Key.play),
                  let j = try? JSONSerialization.jsonObject(with: data) as? [String: [[String: Any]]] else { return [:] }
            return j
        }
        nonmutating set {
            if let data = try? JSONSerialization.data(withJSONObject: newValue) { d.set(data, forKey: Key.play) }
        }
    }

    /// 일할 때 모드 (off at first).
    var workMode: Bool {
        get { d.bool(forKey: Key.workMode) }
        nonmutating set { d.set(newValue, forKey: Key.workMode) }
    }

    /// Snow piles on window tops too (on at first). Reads window positions
    /// only, never their titles or contents.
    var windowTops: Bool {
        get { (d.object(forKey: Key.windowTops) as? Bool) ?? true }
        nonmutating set { d.set(newValue, forKey: Key.windowTops) }
    }

    /// Where the snowman stands, as a share of the main screen's width
    /// (nil: never moved). Clamped to the screen when used.
    var snowmanSpot: Double? {
        get {
            guard let v = d.object(forKey: Key.snowmanSpot) as? Double, v.isFinite else { return nil }
            return min(1, max(0, v))
        }
        nonmutating set { d.set(newValue, forKey: Key.snowmanSpot) }
    }

    /// Show "퇴근까지 …" over Moongge (on by default; the menu line always shows).
    var countdownOn: Bool {
        get { (d.object(forKey: Key.countdown) as? Bool) ?? true }
        nonmutating set { d.set(newValue, forKey: Key.countdown) }
    }

    /// Leave the overlay out of screen sharing and recording (off by default,
    /// so a screenshot of today's snowman still works).
    var hideFromCapture: Bool {
        get { d.bool(forKey: Key.hideFromCapture) }
        nonmutating set { d.set(newValue, forKey: Key.hideFromCapture) }
    }

    var offWorkMinutes: Int {
        get { (d.object(forKey: Key.offWork) as? Int) ?? Tuning.defaultOffWork }
        nonmutating set { d.set(newValue, forKey: Key.offWork) }
    }

    var snowLevel: Int {
        get { min(Tuning.snowLevels.count - 1, max(0, (d.object(forKey: Key.snow) as? Int) ?? Tuning.defaultSnowLevel)) }
        nonmutating set { d.set(newValue, forKey: Key.snow) }
    }

    var decor: Decor {
        get {
            Decor(hat: Decor.Hat(rawValue: d.string(forKey: Key.hat) ?? "") ?? .none,
                  scarf: Decor.Scarf(rawValue: d.string(forKey: Key.scarf) ?? "") ?? .none,
                  face: Decor.Face(rawValue: d.string(forKey: Key.face) ?? "") ?? .basic)
        }
        nonmutating set {
            d.set(newValue.hat.rawValue, forKey: Key.hat)
            d.set(newValue.scarf.rawValue, forKey: Key.scarf)
            d.set(newValue.face.rawValue, forKey: Key.face)
        }
    }

    func seconds(for day: String) -> Int {
        d.string(forKey: Key.day) == day ? d.integer(forKey: Key.seconds) : 0
    }

    func save(seconds: Int, day: String) {
        d.set(day, forKey: Key.day)
        d.set(seconds, forKey: Key.seconds)
    }

    /// Today's off-work snowman size step, kept once off-work came, so a
    /// relaunch or coming back from hiding does not grow it.
    func offWorkLevel(for day: String) -> Int? {
        guard d.string(forKey: Key.offLevelDay) == day, let v = d.object(forKey: Key.offLevel) as? Int else { return nil }
        return min(3, max(1, v))
    }

    func saveOffWorkLevel(_ level: Int?, day: String) {
        if let level {
            d.set(day, forKey: Key.offLevelDay)
            d.set(level, forKey: Key.offLevel)
        } else {
            d.removeObject(forKey: Key.offLevelDay)
            d.removeObject(forKey: Key.offLevel)
        }
    }
}

func dayKey(_ date: Date = Date()) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

func clockText(_ minutes: Int) -> String {
    String(format: "%02d:%02d", minutes / 60, minutes % 60)
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    private let store: Store
    private var stages: [ScreenStage] = []
    private var statusItem: NSStatusItem!
    private let toggleItem = NSMenuItem()
    private let hideItem = NSMenuItem()
    private let timeItem = NSMenuItem()
    private let snowItem = NSMenuItem()
    private let offWorkItem = NSMenuItem()
    private let decorItem = NSMenuItem()
    private let cardItem = NSMenuItem()
    private let captureItem = NSMenuItem()
    private let countdownItem = NSMenuItem()
    private let countdownSwitch = NSMenuItem()
    private let workItem = NSMenuItem()
    private let windowTopsItem = NSMenuItem()
    private let loginItem = NSMenuItem()
    private let wallpaperItem = NSMenuItem()
    private let workStartItem = NSMenuItem()
    private let workDaysItem = NSMenuItem()
    private let sizeItem = NSMenuItem()
    private let countdownBigItem = NSMenuItem()
    /// First line of the menu: the countdown, or "오늘은 쉬는 날이에요" (nil: hidden).
    private var countdownLine: String?
    private var hotKey: HotKey?
    private var topsTimer: Timer?
    private var saveSoon: DispatchWorkItem?
    private(set) var friends: Friends?

    private var frameTimer: Timer?
    private var clockTimer: Timer?
    private var lastFrame = CACurrentMediaTime()

    private var running = true      // false: 잠깐 멈추기 (snow stops, Moongge dozes)
    private var hidden = false      // true: 부장님 온다 (everything out of sight)
    private var asleep = false
    private var day = dayKey()
    private var seconds = 0
    private var offWorkAt: Date?
    private var nextOvertime: Date?
    private var snowmanUp = false
    /// The off-work snowman's size step, fixed when it stood up (the screen
    /// and friends both use it; time on after off-work does not grow it).
    private var offWorkLevel: Int?
    private var greetedToday = false
    private var secondsSinceSave = 0
    /// When someone was first at this Mac today (launch, or the first awake
    /// second after midnight). The first 10 minutes from here are "출근".
    private var dayStartedAt: Date? = Date()
    /// The day snowball's radius so far today (it only grows).
    private var dayBallRadius = 0
    /// Seconds left to off-work (nil after off-work), for the menu's first line.
    private var secondsLeft: Int?
    private var lastWorkDayCheck = (day: "", work: true)
    private var quotes = QuotePicker()
    /// The last friend who threw a snowball (for "되던지기", 10 minutes).
    private var lastSnowball: (id: String, name: String, at: Date)?
    let sound = SoundPlayer()
    /// The shortcuts got registered (false: no shortcut shown in any menu).
    private var hideKeyOK = true
    private var workKeyOK = true
    /// Friends' snowballs that came while hidden (부장님 온다), shown on return.
    private var heldSnowballs = HeldSnowballs()
    private let soundItem = NSMenuItem()

    /// Developer options: pretend off-work comes N seconds after launch,
    /// overtime nags every M seconds, and (`--day-speed K`) the day runs K
    /// times faster: each real second counts K seconds of "on" time and the
    /// countdown shows K times the real time left. Nothing is saved then.
    private let testOffWorkAt: Date?
    private let overtimeEvery: Double
    private let daySpeed: Int
    private var persists: Bool { daySpeed == 1 }
    /// The off-work size is kept only for the real off-work time.
    private var keepsOffLevel: Bool { persists && testOffWorkAt == nil }

    init(testOffWorkSeconds: Double?, overtimeEvery: Double?, daySpeed: Int? = nil, friendsServer: String?, store: Store = Store()) {
        self.store = store
        testOffWorkAt = testOffWorkSeconds.map { Date().addingTimeInterval($0) }
        self.overtimeEvery = overtimeEvery ?? Tuning.overtimeEvery
        self.daySpeed = max(1, daySpeed ?? 1)
        super.init()
        friends = Friends(serverOverride: friendsServer)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        Tuning.applySize(store.sizeLevel)
        Tuning.bubbleLevel = store.bubbleSize
        sound.on = store.soundOn
        seconds = store.seconds(for: day)
        buildMenu()
        rebuildStages(arrive: true)
        hotKey = HotKey()
        if hotKey?.add(HotKey.hide, action: { [weak self] in self?.toggleHidden() }) != true {
            hideItem.keyEquivalent = ""
            hideKeyOK = false
        }
        if hotKey?.add(HotKey.work, action: { [weak self] in self?.toggleWorkMode() }) != true {
            workItem.keyEquivalent = ""
            workKeyOK = false
        }
        applyWorkMode()
        applyWindowTops()

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(screensChanged),
                       name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let wc = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            wc.addObserver(self, selector: #selector(goQuiet), name: n, object: nil)
        }
        for n in [NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            wc.addObserver(self, selector: #selector(wakeUp), name: n, object: nil)
        }

        friends?.onEvent = { [weak self] e in self?.friendEvent(e) }
        friends?.onThrow = { [weak self] id in self?.throwSnowball(to: id, from: nil) }
        friends?.start()

        clockTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.clockTick() }
        clockTimer?.tolerance = 0.2
        RunLoop.main.add(clockTimer!, forMode: .common)
        clockTick()
        applyState()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if persists { store.save(seconds: seconds, day: day) }
        savePlay()
    }

    // MARK: - Menu

    private func item(_ title: String, _ action: Selector?, key: String = "", tag: Int = 0) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: key)
        it.target = self
        it.tag = tag
        return it
    }

    private func buildMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = MenuIcon.make()
        statusItem.button?.toolTip = Texts.appTitle

        let menu = NSMenu()
        menu.delegate = self
        // first line: "퇴근까지 3시간 18분" (hidden after off-work)
        countdownItem.isEnabled = false
        menu.addItem(countdownItem)
        let title = NSMenuItem(title: Texts.appTitle, action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        timeItem.isEnabled = false
        menu.addItem(timeItem)
        menu.addItem(.separator())

        workItem.title = Texts.workMode
        workItem.target = self
        workItem.action = #selector(toggleWorkMode)
        workItem.keyEquivalent = HotKey.work.key
        workItem.keyEquivalentModifierMask = [.control, .option, .command]
        menu.addItem(workItem)

        hideItem.target = self
        hideItem.action = #selector(toggleHidden)
        hideItem.keyEquivalent = HotKey.hide.key
        hideItem.keyEquivalentModifierMask = [.control, .option, .command]
        menu.addItem(hideItem)

        toggleItem.target = self
        toggleItem.action = #selector(toggleRunning)
        menu.addItem(toggleItem)
        menu.addItem(.separator())

        menu.addItem(item(Texts.giveBall, #selector(giveBall(_:))))
        menu.addItem(buildNowItem())
        menu.addItem(item(Texts.quoteMenu, #selector(showQuote)))
        menu.addItem(item(Texts.clearSnow, #selector(clearSnow)))
        menu.addItem(item(Texts.clearPlay, #selector(clearPlay)))
        decorItem.title = Texts.decorMenu
        decorItem.submenu = makeDecorMenu()
        menu.addItem(decorItem)
        cardItem.title = Texts.saveCard
        cardItem.target = self
        cardItem.action = #selector(saveCard)
        menu.addItem(cardItem)
        menu.addItem(.separator())

        let wpSub = NSMenu()
        for (i, w) in WinterWallpaper.allCases.enumerated() { wpSub.addItem(item(w.title, #selector(pickWallpaper(_:)), tag: i)) }
        wpSub.addItem(.separator())
        wpSub.addItem(item(Texts.wallpaperRestore, #selector(restoreWallpaper)))
        wallpaperItem.title = Texts.wallpaperMenu
        wallpaperItem.submenu = wpSub
        menu.addItem(wallpaperItem)

        let snowSub = NSMenu()
        for (i, lv) in Tuning.snowLevels.enumerated() { snowSub.addItem(item(lv.name, #selector(pickSnow(_:)), tag: i)) }
        snowItem.submenu = snowSub
        menu.addItem(snowItem)

        let offSub = NSMenu()
        for m in Tuning.offWorkChoices { offSub.addItem(item(clockText(m), #selector(pickOffWork(_:)), tag: m)) }
        offWorkItem.submenu = offSub
        menu.addItem(offWorkItem)
        let startSub = NSMenu()
        for m in Tuning.workStartChoices { startSub.addItem(item(clockText(m), #selector(pickWorkStart(_:)), tag: m)) }
        workStartItem.submenu = startSub
        menu.addItem(workStartItem)
        let daysSub = NSMenu()
        for wd in [2, 3, 4, 5, 6, 7, 1] { daysSub.addItem(item(Texts.weekdayNames[wd] ?? "", #selector(toggleWorkDay(_:)), tag: wd)) }
        workDaysItem.title = Texts.workDaysMenu
        workDaysItem.submenu = daysSub
        menu.addItem(workDaysItem)
        let sizeSub = NSMenu()
        for (i, sz) in Tuning.sizes.enumerated() { sizeSub.addItem(item(sz.name, #selector(pickSize(_:)), tag: i)) }
        addBubbleItems(to: sizeSub)
        sizeItem.submenu = sizeSub
        menu.addItem(sizeItem)
        countdownSwitch.title = Texts.countdownMenu
        countdownSwitch.target = self
        countdownSwitch.action = #selector(toggleCountdown)
        menu.addItem(countdownSwitch)
        countdownBigItem.title = Texts.countdownBigMenu
        countdownBigItem.target = self
        countdownBigItem.action = #selector(toggleCountdownBig)
        menu.addItem(countdownBigItem)
        soundItem.title = SoundConfig.menu
        soundItem.submenu = makeSoundMenu()
        menu.addItem(soundItem)
        windowTopsItem.title = Texts.windowTops
        windowTopsItem.target = self
        windowTopsItem.action = #selector(toggleWindowTops)
        menu.addItem(windowTopsItem)
        captureItem.title = Texts.hideFromCapture
        captureItem.target = self
        captureItem.action = #selector(toggleCapture)
        menu.addItem(captureItem)
        loginItem.title = Texts.loginItem
        loginItem.target = self
        loginItem.action = #selector(toggleLoginItem)
        menu.addItem(loginItem)

        if let f = friends {
            menu.addItem(.separator())
            let fi = NSMenuItem(title: Friends.menuTitle, action: nil, keyEquivalent: "")
            fi.submenu = f.menu
            menu.addItem(fi)
        }
        menu.addItem(.separator())
        let tip = NSMenuItem(title: Texts.howTo, action: nil, keyEquivalent: "")
        tip.isEnabled = false
        menu.addItem(tip)
        menu.addItem(item(Texts.howToMenu, #selector(showHowTo)))
        menu.addItem(item(Texts.newVersion, #selector(openReleases)))
        menu.addItem(item(Texts.instagram, #selector(openInstagram)))
        menu.addItem(item(Texts.quit, #selector(quitApp), key: "q"))
        statusItem.menu = menu
        refreshMenu()
    }

    /// Hat / scarf / face, plus "save card". Used in the menu bar and when
    /// you click the snowman.
    private func makeDecorMenu() -> NSMenu {
        let m = NSMenu()
        m.delegate = self
        func group(_ title: String, _ names: [String], _ sel: Selector) {
            let sub = NSMenu()
            for (i, n) in names.enumerated() { sub.addItem(item(n, sel, tag: i)) }
            let it = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            it.submenu = sub
            m.addItem(it)
        }
        group(Texts.hat, Decor.Hat.allCases.map { Decor.name($0) }, #selector(pickHat(_:)))
        group(Texts.scarf, Decor.Scarf.allCases.map { Decor.name($0) }, #selector(pickScarf(_:)))
        group(Texts.face, Decor.Face.allCases.map { Decor.name($0) }, #selector(pickFace(_:)))
        m.addItem(item(Texts.randomDecor, #selector(randomOffWorkDecor)))
        return m
    }

    /// "눈사람 바로 세우기 ▸ 두 칸 · 세 칸 · 아무거나" (tag = balls, 0 = any).
    private func buildNowItem(stage: ScreenStage? = nil) -> NSMenuItem {
        let sub = NSMenu()
        for (t, n) in [(Texts.buildTwo, 2), (Texts.buildThree, 3), (Texts.buildAny, 0)] {
            let it = item(t, #selector(buildNow(_:)), tag: n)
            it.representedObject = stage
            sub.addItem(it)
        }
        let it = NSMenuItem(title: Texts.buildNowMenu, action: nil, keyEquivalent: "")
        it.submenu = sub
        return it
    }

    /// Moongge's right-click menu: the things used most, in one click.
    /// Built fresh each time (its check marks are read then). `stage` is the
    /// screen whose Moongge was clicked.
    func moonggeMenu(for stage: ScreenStage?, info line: String? = nil) -> NSMenu {
        let m = NSMenu()
        let info = NSMenuItem(title: line ?? countdownLine ?? Texts.offWorkLine(seconds), action: nil, keyEquivalent: "")
        info.isEnabled = false
        m.addItem(info)
        m.addItem(.separator())
        let give = item(Texts.giveBall, #selector(giveBall(_:)))
        give.representedObject = stage
        m.addItem(give)
        m.addItem(buildNowItem(stage: stage))
        m.addItem(.separator())
        let work = item(Texts.workMode, #selector(toggleWorkMode))
        if workKeyOK {
            work.keyEquivalent = HotKey.work.key
            work.keyEquivalentModifierMask = [.control, .option, .command]
        }
        work.state = store.workMode ? .on : .off
        m.addItem(work)
        let hide = item(hidden ? Texts.unhide : Texts.hide, #selector(toggleHidden))
        if hideKeyOK {
            hide.keyEquivalent = HotKey.hide.key
            hide.keyEquivalentModifierMask = [.control, .option, .command]
        }
        m.addItem(hide)
        m.addItem(.separator())
        func sub(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
            let s = NSMenu()
            items.forEach { s.addItem($0) }
            let it = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            it.submenu = s
            return it
        }
        let lv = store.snowLevel
        m.addItem(sub("\(Texts.snowMenu): \(Tuning.snowLevels[lv].name)", Tuning.snowLevels.enumerated().map { i, l in
            let it = item(l.name, #selector(pickSnow(_:)), tag: i); it.state = i == lv ? .on : .off; return it
        }))
        m.addItem(sub(Texts.blowMenu, [item(Texts.blowSnow, #selector(clearSnow)), item(Texts.blowPlay, #selector(clearPlay))]))
        m.addItem(item(running ? Texts.pause : Texts.resume, #selector(toggleRunning)))
        let sz = store.sizeLevel
        let sizeIt = sub("\(Texts.sizeMenu): \(Tuning.sizes[sz].name)", Tuning.sizes.enumerated().map { i, z in
            let it = item(z.name, #selector(pickSize(_:)), tag: i); it.state = i == sz ? .on : .off; return it
        })
        if let sm = sizeIt.submenu {
            addBubbleItems(to: sm)
            for it in sm.items where it.action == #selector(pickBubble(_:)) { it.state = it.tag == store.bubbleSize ? .on : .off }
        }
        m.addItem(sizeIt)
        let cur = WallpaperApply.current
        var wps = WinterWallpaper.allCases.enumerated().map { i, w in
            let it = item(w.title, #selector(pickWallpaper(_:)), tag: i); it.state = w == cur ? .on : .off; return it
        }
        wps.append(.separator())
        wps.append(item(Texts.wallpaperRestore, #selector(restoreWallpaper)))
        m.addItem(sub(Texts.wallpaperMenu, wps))
        if let f = friends, !f.dayOff, f.enabled, !f.list.isEmpty {
            // 되던지기 (the last friend who threw, 10 minutes) and 눈덩이 던지기 ▸ friends
            if let last = lastSnowball, Date().timeIntervalSince(last.at) < 600, let fr = f.friend(id: last.id) {
                let back = item(Texts.throwBack(fr.shownName), #selector(throwFromMoonggeMenu(_:)))
                back.representedObject = ThrowPick(id: fr.friendId, stage: stage)
                back.isEnabled = f.canThrow(fr)
                m.addItem(back)
            }
            m.addItem(sub(Texts.throwMenu, f.list.map { fr in
                let it = item(fr.shownName, #selector(throwFromMoonggeMenu(_:)))
                it.representedObject = ThrowPick(id: fr.friendId, stage: stage)
                it.isEnabled = f.canThrow(fr)
                return it
            }))
        }
        let q = item(Texts.quoteMenu, #selector(showQuoteFromMoongge(_:)))
        q.representedObject = stage
        m.addItem(q)
        m.addItem(.separator())
        m.addItem(item(Texts.fullMenu, #selector(openFullMenu)))
        return m
    }

    /// 소리 ▸ 소리 켜기 / 캐롤 틀기 ▸ (songs, 모두 차례로) / 캐롤 끄기
    private func makeSoundMenu() -> NSMenu {
        let m = NSMenu()
        m.addItem(item(SoundConfig.onTitle, #selector(toggleSound)))
        m.addItem(.separator())
        let songs = NSMenu()
        for (i, c) in SoundConfig.carols.enumerated() { songs.addItem(item(c.title, #selector(playCarol(_:)), tag: i)) }
        songs.addItem(.separator())
        songs.addItem(item(SoundConfig.allTitle, #selector(playCarol(_:)), tag: -1))
        let si = NSMenuItem(title: SoundConfig.carolsTitle, action: nil, keyEquivalent: "")
        si.submenu = songs
        m.addItem(si)
        m.addItem(item(SoundConfig.stopTitle, #selector(stopCarol)))
        return m
    }

    private func refreshSoundMenu() {
        let on = store.soundOn
        for it in soundItem.submenu?.items ?? [] {
            if it.action == #selector(toggleSound) { it.state = on ? .on : .off }
            if let songs = it.submenu {
                for s in songs.items where s.action == #selector(playCarol(_:)) {
                    let id = s.tag < 0 ? SoundConfig.allId : SoundConfig.carols[s.tag].id
                    s.state = sound.playing == id ? .on : .off
                }
            }
        }
        soundItem.title = on ? "\(SoundConfig.menu): 켬" : "\(SoundConfig.menu): 끔"
    }

    /// The first time sound goes on, say what will play (a quiet office).
    private func askSoundOnce() -> Bool {
        if store.soundAsked { return true }
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = SoundConfig.askTitle
        a.informativeText = SoundConfig.askText
        a.addButton(withTitle: SoundConfig.askOK)
        a.addButton(withTitle: SoundConfig.askCancel)
        guard a.runModal() == .alertFirstButtonReturn else { return false }
        store.soundAsked = true
        return true
    }

    @objc private func toggleSound() {
        if store.soundOn {
            store.soundOn = false
        } else {
            guard askSoundOnce() else { return }
            store.soundOn = true
        }
        sound.on = store.soundOn
        refreshMenu()
    }

    @objc private func playCarol(_ s: NSMenuItem) {
        if !store.soundOn {
            guard askSoundOnce() else { return }
            store.soundOn = true
            sound.on = true
        }
        sound.play(s.tag < 0 ? SoundConfig.allId : SoundConfig.carols[s.tag].id)
        refreshMenu()
    }

    @objc private func stopCarol() {
        sound.stopCarol()
        refreshMenu()
    }

    /// Inside 크기 ▸: "말풍선 크기" 작게 · 보통 · 크게, and 말풍선 끄기.
    private func addBubbleItems(to m: NSMenu) {
        m.addItem(.separator())
        let head = NSMenuItem(title: Texts.bubbleSizeMenu, action: nil, keyEquivalent: "")
        head.isEnabled = false
        m.addItem(head)
        for (i, b) in Tuning.bubbleSizes.enumerated() { m.addItem(item(b.name, #selector(pickBubble(_:)), tag: i)) }
        m.addItem(item(Texts.bubbleOffMenu, #selector(pickBubble(_:)), tag: Tuning.bubbleOff))
    }

    @objc private func pickBubble(_ s: NSMenuItem) {
        store.bubbleSize = s.tag
        Tuning.bubbleLevel = s.tag
        refreshMenu()
    }

    final class ThrowPick: NSObject {
        let id: String
        weak var stage: ScreenStage?
        init(id: String, stage: ScreenStage?) { self.id = id; self.stage = stage }
    }

    @objc private func throwFromMoonggeMenu(_ s: NSMenuItem) {
        guard let p = s.representedObject as? ThrowPick else { return }
        throwSnowball(to: p.id, from: p.stage)
    }

    /// Throw to a real friend: Moongge throws a ball off the screen once the
    /// server took it; too soon or resting gets one short line.
    func throwSnowball(to id: String, from stage: ScreenStage?) {
        guard let f = friends, isWorkDay else { return }
        let st = stage ?? mainStage
        f.throwSnowball(to: id) { line in
            if let line { st?.scene.say(line, seconds: 3) } else { st?.scene.throwAway() }
        }
    }

    @objc private func buildNow(_ s: NSMenuItem) {
        guard let m = (s.representedObject as? ScreenStage) ?? mainStage else { return }
        let balls = s.tag == 0 ? Int.random(in: 2...3) : s.tag
        if m.scene.buildInstantSnowman(balls: balls) { schedulePlaySave() }
    }

    @objc private func showQuote() { sayQuote(on: mainStage) }
    @objc private func showQuoteFromMoongge(_ s: NSMenuItem) { sayQuote(on: (s.representedObject as? ScreenStage) ?? mainStage) }

    /// 오늘의 한마디 for this part of the day, then how long the app was on today.
    func sayQuote(on stage: ScreenStage?) {
        guard let st = stage, !hidden else { return }
        let now = Date()
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        let slot = Quotes.slot(minute: (c.hour ?? 12) * 60 + (c.minute ?? 0),
                               workStart: store.workStartMinutes, offWork: store.offWorkMinutes)
        st.scene.say(quotes.pick(slot), seconds: Tuning.quoteSeconds,
                     then: Texts.onToday(seconds), nextSeconds: Tuning.quoteTimeSeconds)
    }

    /// The menu bar menu, opened from Moongge's menu.
    @objc private func openFullMenu() {
        DispatchQueue.main.async { [weak self] in self?.statusItem.button?.performClick(nil) }
    }

    private lazy var snowmanPopup: NSMenu = {
        let m = makeDecorMenu()
        m.addItem(.separator())
        m.addItem(item(Texts.saveCard, #selector(saveCard)))
        return m
    }()

    func menuNeedsUpdate(_ menu: NSMenu) { refreshMenu() }

    private func refreshMenu() {
        toggleItem.title = running ? Texts.pause : Texts.resume
        hideItem.title = hidden ? Texts.unhide : Texts.hide
        timeItem.title = Texts.together(seconds)
        let lv = store.snowLevel
        snowItem.title = "\(Texts.snowMenu): \(Tuning.snowLevels[lv].name)"
        for it in snowItem.submenu?.items ?? [] { it.state = it.tag == lv ? .on : .off }
        let m = store.offWorkMinutes
        offWorkItem.title = "\(Texts.offWorkMenu): \(clockText(m))"
        for it in offWorkItem.submenu?.items ?? [] { it.state = it.tag == m ? .on : .off }
        let d = store.decor
        for menu in [decorItem.submenu, snowmanPopup].compactMap({ $0 }) {
            let groups = menu.items.compactMap { $0.submenu }
            if groups.count >= 3 {
                for it in groups[0].items { it.state = Decor.Hat.allCases[it.tag] == d.hat ? .on : .off }
                for it in groups[1].items { it.state = Decor.Scarf.allCases[it.tag] == d.scarf ? .on : .off }
                for it in groups[2].items { it.state = Decor.Face.allCases[it.tag] == d.face ? .on : .off }
            }
        }
        cardItem.isEnabled = snowmanUp
        captureItem.state = store.hideFromCapture ? .on : .off
        let ws = store.workStartMinutes
        workStartItem.title = "\(Texts.workStartMenu): \(clockText(ws))"
        for it in workStartItem.submenu?.items ?? [] { it.state = it.tag == ws ? .on : .off }
        let wd = store.workDays
        for it in workDaysItem.submenu?.items ?? [] { it.state = wd.contains(it.tag) ? .on : .off }
        let sz = store.sizeLevel
        sizeItem.title = "\(Texts.sizeMenu): \(Tuning.sizes[sz].name)"
        let bs = store.bubbleSize
        for it in sizeItem.submenu?.items ?? [] {
            if it.action == #selector(pickSize(_:)) { it.state = it.tag == sz ? .on : .off }
            if it.action == #selector(pickBubble(_:)) { it.state = it.tag == bs ? .on : .off }
        }
        countdownBigItem.state = store.countdownBig ? .on : .off
        workItem.state = store.workMode ? .on : .off
        windowTopsItem.state = store.windowTops ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        let cur = WallpaperApply.current
        for it in wallpaperItem.submenu?.items ?? [] where it.action == #selector(pickWallpaper(_:)) {
            it.state = WinterWallpaper.allCases[it.tag] == cur ? .on : .off
        }
        countdownSwitch.state = store.countdownOn ? .on : .off
        if let line = countdownLine {
            countdownItem.title = line
            countdownItem.isHidden = false
        } else {
            countdownItem.isHidden = true
        }
        statusItem.button?.appearsDisabled = !running || hidden
        refreshSoundMenu()
        friends?.refreshMenu()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(saveCard) { return snowmanUp }
        if menuItem.action == #selector(restoreWallpaper) { return WallpaperApply.hasOriginal }
        if menuItem.action == #selector(stopCarol) { return sound.playing != nil }
        if menuItem.action == #selector(throwFromMoonggeMenu(_:)) {
            guard let p = menuItem.representedObject as? ThrowPick, let f = friends, let fr = f.friend(id: p.id) else { return false }
            return f.canThrow(fr) && !f.dayOff
        }
        if menuItem.action == #selector(clearPlay) { return stages.contains { !$0.scene.pieces.isEmpty } }
        if menuItem.action == #selector(giveBall(_:)) || menuItem.action == #selector(buildNow(_:)) { return !hidden && !asleep }
        return true
    }

    @objc private func toggleRunning() {
        running.toggle()
        applyState()
    }

    @objc func toggleHidden() {
        hidden.toggle()
        applyState()
        if !hidden { replayHeldSnowballs() }
    }

    /// Snowballs kept while hidden fly in one by one, a little apart.
    private func replayHeldSnowballs() {
        let balls = heldSnowballs.take(day: day)
        for (i, b) in balls.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8 + Double(i) * Tuning.heldSnowballGap) { [weak self] in
                guard let self, !self.hidden, !self.asleep, self.isWorkDay, let m = self.mainStage else { return }
                m.scene.incomingSnowball(from: b.name)
                self.lastSnowball = (b.id, b.name, Date())
            }
        }
    }

    @objc private func pickSnow(_ sender: NSMenuItem) {
        store.snowLevel = sender.tag
        applySnowLevel()
        refreshMenu()
    }

    @objc private func pickOffWork(_ sender: NSMenuItem) {
        store.offWorkMinutes = sender.tag
        clockTick(advance: false)
        refreshMenu()
    }

    @objc private func pickHat(_ s: NSMenuItem) { var d = store.decor; d.hat = Decor.Hat.allCases[s.tag]; setDecor(d) }
    @objc private func pickScarf(_ s: NSMenuItem) { var d = store.decor; d.scarf = Decor.Scarf.allCases[s.tag]; setDecor(d) }
    @objc private func pickFace(_ s: NSMenuItem) { var d = store.decor; d.face = Decor.Face.allCases[s.tag]; setDecor(d) }

    private func setDecor(_ d: Decor) {
        store.decor = d
        stages.forEach { $0.scene.decor = d }
        refreshMenu()
    }

    // MARK: - v1.1 menu actions

    @objc private func giveBall(_ sender: Any?) {
        guard let m = ((sender as? NSMenuItem)?.representedObject as? ScreenStage) ?? mainStage else { return }
        if m.scene.dropBallFromMoongge() { schedulePlaySave() }
    }

    @objc private func clearSnow() { stages.forEach { $0.scene.blow(snow: true, pieces: false) } }

    @objc private func clearPlay() { stages.forEach { $0.scene.blow(snow: false, pieces: true) } }

    @objc func toggleWorkMode() {
        store.workMode.toggle()
        applyWorkMode()
        refreshMenu()
    }

    private func applyWorkMode() {
        let on = store.workMode
        stages.forEach { $0.setWorkMode(on) }
    }

    @objc private func toggleWindowTops() {
        store.windowTops.toggle()
        applyWindowTops()
        refreshMenu()
    }

    /// Window tops: read window positions (never titles) a few times a second.
    private func applyWindowTops() {
        topsTimer?.invalidate()
        topsTimer = nil
        guard store.windowTops else {
            stages.forEach { $0.updateTops(nil, now: 0) }
            return
        }
        let t = Timer(timeInterval: Tuning.windowTopsEvery, repeats: true) { [weak self] _ in self?.topsTick() }
        t.tolerance = 0.05
        RunLoop.main.add(t, forMode: .common)
        topsTimer = t
        topsTick()
    }

    private func topsTick() {
        guard !hidden && !asleep else { return }
        let wins = WindowList.read(ownPID: ProcessInfo.processInfo.processIdentifier)
        let now = CACurrentMediaTime()
        stages.forEach { $0.updateTops(wins, now: now) }
    }

    @objc private func pickWallpaper(_ s: NSMenuItem) {
        let w = WinterWallpaper.allCases[s.tag]
        if !WallpaperApply.apply(w) { mainStage?.scene.say(Texts.wallpaperFailed, seconds: 4) }
        refreshMenu()
    }

    @objc private func restoreWallpaper() {
        let moving = WallpaperApply.hasMovingOriginal
        if !WallpaperApply.restore() { mainStage?.scene.say(Texts.wallpaperFailed, seconds: 4) }
        else if moving { mainStage?.scene.say(Texts.wallpaperMoving, seconds: 6) }
        refreshMenu()
    }

    /// Start with the Mac (SMAppService: macOS shows a "login item added"
    /// note; no permission prompt).
    @objc private func toggleLoginItem() {
        let svc = SMAppService.mainApp
        do {
            if svc.status == .enabled { try svc.unregister() } else { try svc.register() }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = Texts.loginItemFailed
            a.runModal()
        }
        refreshMenu()
    }

    @objc private func openReleases() { if let u = URL(string: Links.releases) { NSWorkspace.shared.open(u) } }
    @objc private func openInstagram() { if let u = URL(string: Links.instagram) { NSWorkspace.shared.open(u) } }

    private var howToWindow: NSWindow?
    @objc private func showHowTo() {
        if howToWindow == nil, let img = HowTo.image(scale: 2) {
            let size = NSSize(width: CGFloat(img.width) / 2, height: CGFloat(img.height) / 2)
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable],
                             backing: .buffered, defer: false)
            w.title = Texts.howToMenu
            w.isReleasedWhenClosed = false
            let v = NSImageView(frame: NSRect(origin: .zero, size: size))
            v.image = NSImage(cgImage: img, size: size)
            v.imageScaling = .scaleAxesIndependently
            w.contentView = v
            w.center()
            howToWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        howToWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func randomOffWorkDecor() {
        var d = Decor()
        d.hat = Decor.Hat.allCases.randomElement() ?? .none
        d.scarf = Decor.Scarf.allCases.randomElement() ?? .none
        d.face = Decor.Face.allCases.randomElement() ?? .basic
        setDecor(d)
    }

    // MARK: - Things you made

    private func schedulePlaySave() {
        saveSoon?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.savePlay() }
        saveSoon = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: w)
    }

    private func savePlay() {
        var all = store.playPieces
        for s in stages { all[String(s.displayID)] = s.scene.savedPieces() }
        store.playPieces = all
    }

    /// Menu for a snowman you made (or a snowball): dress, order, take away.
    private func pieceMenu(_ stage: ScreenStage, _ id: Int, right: Bool) -> NSMenu? {
        guard let i = stage.scene.index(of: id) else { return nil }
        let pc = stage.scene.pieces[i]
        if pc.isSnowman && !right { sound.ding() }
        let m = NSMenu()
        let act: (String, @escaping () -> Void) -> NSMenuItem = { title, f in
            let it = NSMenuItem(title: title, action: #selector(ClosureItem.run(_:)), keyEquivalent: "")
            let c = ClosureItem(f)
            it.target = c
            it.representedObject = c
            return it
        }
        let changed: () -> Void = { [weak self] in self?.schedulePlaySave() }
        if !pc.isSnowman {
            m.addItem(act(Texts.meltBall) { stage.scene.meltPiece(id); changed() })
            return m
        }
        for k in MadeDecor.Kind.allCases {
            let sub = NSMenu()
            for (n, name) in MadeNames.items(k).enumerated() {
                let it = act(name) { stage.scene.decorate(id) { $0.pick(k, n) }; changed() }
                it.state = pc.decor.index(k) == n ? .on : .off
                sub.addItem(it)
            }
            let it = NSMenuItem(title: MadeNames.kind(k), action: nil, keyEquivalent: "")
            it.submenu = sub
            m.addItem(it)
        }
        m.addItem(act(Texts.randomDecor) { stage.scene.randomDecor(id); changed() })
        m.addItem(.separator())
        let orders = NSMenu()
        for (name, a) in Texts.orders { orders.addItem(act(name) { stage.scene.order(id, a) }) }
        let oi = NSMenuItem(title: Texts.orderMenu, action: nil, keyEquivalent: "")
        oi.submenu = orders
        m.addItem(oi)
        m.addItem(act(Texts.fight) { stage.scene.order(id, .fight(target: 0, left: 0)) })
        m.addItem(.separator())
        m.addItem(act(Texts.removeSnowman) { stage.scene.removePiece(id); changed() })
        return m
    }

    @objc private func pickWorkStart(_ s: NSMenuItem) {
        store.workStartMinutes = s.tag
        clockTick(advance: false)
        refreshMenu()
    }

    @objc private func toggleWorkDay(_ s: NSMenuItem) {
        var d = store.workDays
        if d.contains(s.tag) { d.remove(s.tag) } else { d.insert(s.tag) }
        store.workDays = d
        applySnowLevel()
        clockTick(advance: false)
        refreshMenu()
    }

    @objc private func pickSize(_ s: NSMenuItem) {
        store.sizeLevel = s.tag
        Tuning.applySize(s.tag)
        for st in stages {
            if let screen = NSScreen.screens.first(where: { ScreenStage.displayID(of: $0) == st.displayID }) {
                st.update(screen: screen, rescale: true)
            }
        }
        if snowmanUp, let m = mainStage, m.scene.snowman != nil {
            // keep the off-work snowman's size rule: rebuild at this screen's size
            m.scene.buildSnowman(radius: snowmanRadius(m), greet: false, animate: false)
        }
        clockTick(advance: false)
        refreshMenu()
    }

    @objc private func toggleCountdownBig() {
        store.countdownBig.toggle()
        clockTick(advance: false)
        refreshMenu()
    }

    private func workStartTime(on now: Date) -> Date {
        let m = store.workStartMinutes
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: now) ?? now
    }

    private var isWorkDay: Bool { DayRules.isWorkDay(Date(), workDays: store.workDays) }

    @objc private func toggleCountdown() {
        store.countdownOn.toggle()
        clockTick(advance: false)
        refreshMenu()
    }

    @objc private func quitApp() { NSApp.terminate(nil) }

    @objc private func toggleCapture() {
        store.hideFromCapture.toggle()
        applyCapture()
        refreshMenu()
    }

    /// Best effort: macOS leaves .none windows out of sharing, recording and
    /// screenshots, but some capture apps may still show them.
    private func applyCapture() {
        let t: NSWindow.SharingType = store.hideFromCapture ? .none : .readOnly
        stages.forEach { $0.window.sharingType = t }
    }

    // MARK: - Card

    @objc private func saveCard() {
        let level = offWorkLevel ?? Tuning.snowmanLevel(seconds: seconds)
        guard let img = Card.make(unit: 4, decor: store.decor, level: level, seconds: seconds) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "오늘의 눈사람 \(day).png"
        panel.canCreateDirectories = true
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        _ = Offscreen.writePNG(img, to: url)
    }

    // MARK: - Screens

    @objc private func screensChanged() { rebuildStages(arrive: false) }

    private func rebuildStages(arrive: Bool) {
        var keep: [ScreenStage] = []
        for screen in NSScreen.screens {
            let id = ScreenStage.displayID(of: screen)
            if let s = stages.first(where: { $0.displayID == id }) {
                s.update(screen: screen)
                keep.append(s)
            } else if let s = ScreenStage(screen: screen, arrive: arrive) {
                s.scene.decor = store.decor
                s.scene.snowmanSpot = store.snowmanSpot
                s.onSnowmanMoved = { [weak self] spot in
                    guard let self else { return }
                    self.store.snowmanSpot = spot
                    self.stages.forEach { $0.scene.snowmanSpot = spot }
                }
                s.onSnowmanClick = { [weak self] e, v in
                    guard let self else { return }
                    self.refreshMenu()
                    NSMenu.popUpContextMenu(self.snowmanPopup, with: e, for: v)
                }
                s.onSnowmanRightClick = s.onSnowmanClick
                s.onPieceMenu = { [weak self, weak s] e, v, id, right in
                    guard let self, let s, let m = self.pieceMenu(s, id, right: right) else { return }
                    NSMenu.popUpContextMenu(m, with: e, for: v)
                }
                s.onPlayChanged = { [weak self] in self?.schedulePlaySave() }
                s.onMoonggeRightClick = { [weak self, weak s] e, v in
                    guard let self else { return }
                    NSMenu.popUpContextMenu(self.moonggeMenu(for: s), with: e, for: v)
                }
                s.onQuote = { [weak self, weak s] in self?.sayQuote(on: s) }
                if let saved = store.playPieces[String(id)] { s.scene.loadPieces(saved) }
                s.setWorkMode(store.workMode)
                keep.append(s)
            }
        }
        for s in stages where !keep.contains(where: { $0 === s }) { s.hide() }
        stages = keep
        applySnowLevel()
        applyCapture()
        if !hidden && !asleep { stages.forEach { $0.show() } }
        if snowmanUp, let main = mainStage, main.scene.snowman == nil {
            main.scene.buildSnowman(radius: snowmanRadius(main), greet: false, animate: false)
        }
    }

    private func applySnowLevel() {
        var rate = Tuning.snowLevels[store.snowLevel].rate
        if !DayRules.isWorkDay(Date(), workDays: store.workDays) { rate = min(rate, Tuning.snowLevels[0].rate) }
        stages.forEach { $0.scene.spawnPerSecond = rate }
    }

    /// The screen with the menu bar gets the snowman.
    private var mainStage: ScreenStage? {
        guard let first = NSScreen.screens.first else { return stages.first }
        let id = ScreenStage.displayID(of: first)
        return stages.first { $0.displayID == id } ?? stages.first
    }

    // MARK: - Running, pausing, hiding, sleeping

    private func applyState() {
        stages.forEach { $0.scene.resting = !running }
        if !hidden && !asleep {
            stages.forEach { $0.show() }
            if frameTimer == nil {
                lastFrame = CACurrentMediaTime()
                let t = Timer(timeInterval: 1 / Tuning.fps, repeats: true) { [weak self] _ in self?.frameTick() }
                t.tolerance = 0.004
                RunLoop.main.add(t, forMode: .common)
                frameTimer = t
            }
        } else {
            frameTimer?.invalidate()
            frameTimer = nil
            stages.forEach { $0.hide() }
            sound.stopCarol()     // 부장님 온다 / asleep: no music
        }
        refreshMenu()
    }

    @objc private func goQuiet() {
        asleep = true
        applyState()
    }

    @objc private func wakeUp() {
        asleep = false
        clockTick(advance: false)
        applyState()
    }

    private func frameTick() {
        let now = CACurrentMediaTime()
        let dt = min(0.1, max(0, now - lastFrame))
        lastFrame = now
        for s in stages { s.tick(dt: dt) }
    }

    // MARK: - Day, off-work, overtime

    private func snowmanRadius(_ s: ScreenStage) -> Int {
        Tuning.snowmanRadius(level: offWorkLevel ?? Tuning.snowmanLevel(seconds: seconds), maxRadius: s.scene.maxSnowmanRadius)
    }

    private func offWorkTime(on now: Date) -> Date {
        if let t = testOffWorkAt { return t }
        let m = store.offWorkMinutes
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: now) ?? now
    }

    /// The state friends see: arrived (first 10 minutes of the day), working,
    /// left, overtime. nil on a new day until someone is at this Mac.
    var friendState: FriendState? {
        guard let started = dayStartedAt else { return nil }
        guard snowmanUp else { return Date().timeIntervalSince(started) < 600 ? .arrived : .working }
        if let o = offWorkAt, Date().timeIntervalSince(o) >= overtimeEvery { return .overtime }
        return .left
    }

    var snowmanLevelForFriends: Int { snowmanUp ? (offWorkLevel ?? Tuning.snowmanLevel(seconds: seconds)) : 0 }

    /// Once a second. `advance: false` re-checks without counting a second
    /// (menu changes, waking up).
    private func clockTick(advance: Bool = true) {
        let now = Date()
        let today = dayKey(now)
        if today != day {
            day = today
            seconds = 0
            snowmanUp = false
            offWorkLevel = nil
            greetedToday = false
            offWorkAt = nil
            nextOvertime = nil
            stages.forEach { $0.scene.resetDay() }
            store.save(seconds: 0, day: day)
            dayStartedAt = nil
            dayBallRadius = 0
        }
        if !asleep && advance {
            seconds += daySpeed
            if dayStartedAt == nil { dayStartedAt = now }
        }

        let workDay = DayRules.isWorkDay(now, workDays: store.workDays)
        if today != lastWorkDayCheck.day || workDay != lastWorkDayCheck.work {
            lastWorkDayCheck = (today, workDay)
            applySnowLevel()
        }
        if !workDay && snowmanUp {
            // a day off: no off-work snowman, no overtime
            snowmanUp = false
            offWorkLevel = nil
            offWorkAt = nil
            nextOvertime = nil
            stages.forEach { $0.scene.removeSnowman() }
        }
        if workDay && now >= offWorkTime(on: now) {
            // the size is fixed when off-work comes (hidden or not) and kept for the day
            if offWorkLevel == nil {
                let saved = keepsOffLevel ? store.offWorkLevel(for: day) : nil
                let level = saved ?? Tuning.snowmanLevel(seconds: seconds)
                offWorkLevel = level
                if keepsOffLevel && saved == nil { store.saveOffWorkLevel(level, day: day) }
            }
        } else if offWorkLevel != nil {
            offWorkLevel = nil
            if keepsOffLevel { store.saveOffWorkLevel(nil, day: day) }
        }
        if !hidden && !asleep && workDay {
            let off = offWorkTime(on: now)
            if now >= off && !snowmanUp {
                snowmanUp = true
                offWorkAt = off
                nextOvertime = off.addingTimeInterval(overtimeEvery)
                if persists { store.save(seconds: seconds, day: day) }
                if let m = mainStage {
                    // launched long after off-work: just stand there, say it once
                    let late = now.timeIntervalSince(off) > 120
                    m.scene.buildSnowman(radius: snowmanRadius(m), greet: !greetedToday, animate: !late)
                    if !late { stages.forEach { $0.scene.farewellWave() } }
                    greetedToday = true
                }
            } else if now < off && snowmanUp {
                snowmanUp = false
                offWorkLevel = nil
                greetedToday = false
                offWorkAt = nil
                nextOvertime = nil
                stages.forEach { $0.scene.removeSnowman() }
            }
            if snowmanUp, let n = nextOvertime, now >= n {
                nextOvertime = now.addingTimeInterval(overtimeEvery)
                let level = offWorkAt.map { Int(now.timeIntervalSince($0) / max(1, overtimeEvery)) } ?? 1
                mainStage?.scene.overtime(level: max(1, level))
                stages.forEach { $0.scene.playYawn() }
            }
        }
        updateCountdown(now)
        let mood = DayRules.mood(now: now, workStart: workStartTime(on: now), offWork: offWorkTime(on: now),
                                 offWorkAt: snowmanUp ? offWorkAt : nil, workDay: workDay, overtimeEvery: overtimeEvery)
        stages.forEach { $0.scene.mood = mood }
        friends?.dayOff = !workDay
        // a day off: tell friends nothing (no new value is sent)
        friends?.update(state: workDay ? friendState : nil, snowman: snowmanLevelForFriends)

        secondsSinceSave += advance ? 1 : 0
        if secondsSinceSave >= 30 && persists {
            secondsSinceSave = 0
            store.save(seconds: seconds, day: day)
        }
    }

    /// Before off-work: the countdown (bubble and menu line) and the day
    /// snowball on the main screen. The snowball grows toward the snowman
    /// you would get now (Tuning.dayBallRadius), so the size rule stays
    /// "how long the app was on today".
    private func updateCountdown(_ now: Date) {
        let off = offWorkTime(on: now)
        let real = off.timeIntervalSince(now)
        let workDay = DayRules.isWorkDay(now, workDays: store.workDays)
        let left: Int? = !workDay || snowmanUp || real <= 0 ? nil : Int((real * Double(daySpeed)).rounded(.up))
        secondsLeft = left
        let bigOn = store.countdownBig
        var text = left.map { DayRules.countdownText(left: $0, big: bigOn) }
        let big = bigOn && (left ?? Int.max) <= Tuning.bigCountdownSeconds
        let pinned = (left ?? Int.max) <= DayRules.pinnedFrom(big: bigOn)
        if !workDay { text = Texts.holiday }
        countdownLine = workDay ? text : Texts.holidayMenu
        let main = mainStage
        for s in stages {
            // the countdown switch also hides "오늘은 쉬는 날" (말풍선 끄기 too, in Overlay)
            s.scene.countdownText = store.countdownOn ? text : nil
            s.scene.countdownPinned = pinned
            s.scene.countdownBig = big
            if let left, s === main {
                let r = Tuning.dayBallRadius(secondsOn: seconds, secondsLeft: left, maxRadius: s.scene.maxSnowmanRadius)
                dayBallRadius = max(dayBallRadius, r)
                s.scene.setDayBall(radius: dayBallRadius)
            } else if s.scene.dayBall != nil {
                s.scene.setDayBall(radius: nil)
            }
        }
        if countdownItem.menu != nil {
            if let line = countdownLine { countdownItem.title = line }
            countdownItem.isHidden = countdownLine == nil
        }
    }

    // MARK: - Friends

    private func friendEvent(_ e: FriendEvent) {
        if case .snowball(let name, let id) = e, hidden, isWorkDay {
            // 부장님 온다: keep it (up to 10) and show it on return
            heldSnowballs.add(name: name, id: id, day: day)
            return
        }
        guard let m = mainStage else { return }
        switch e {
        case .friendLeft(let name):
            if !hidden {
                m.scene.say(Texts.friendLeft, name: name, seconds: 5)
                m.scene.visit(name: name)
            }
        case .cheers(let n):
            m.hearts += n
        case .snowball(let name, let id):
            guard !hidden, isWorkDay else { return }
            m.scene.incomingSnowball(from: name)
            lastSnowball = (id, name, Date())
        case .menuChanged:
            refreshMenu()
        }
    }
}

/// Menu bar icon: Moongge's outline as a template image (follows light and
/// dark menu bars). One cell is one point, drawn as rectangles so it stays sharp.
enum MenuIcon {
    static func make(template: Bool = true) -> NSImage {
        let shape = MoonggeShape.square
        let img = NSImage(size: NSSize(width: shape.w, height: shape.height), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let p = Painter(ctx: ctx)
            if template {
                let black = CGColor(gray: 0, alpha: 1)
                var colors = MoonggeColors()
                colors.body = black
                colors.leg = black
                colors.eye = CGColor(gray: 0, alpha: 0)
                colors.cheek = CGColor(gray: 0, alpha: 0.45)
                colors.outline = nil
                ctx.setBlendMode(.copy)
                p.moongge(left: 0, bottom: 0, shape: shape, colors: colors)
            } else {
                var colors = MoonggeColors()
                colors.outline = nil
                p.moongge(left: 0, bottom: 0, shape: shape, colors: colors)
            }
            return true
        }
        img.isTemplate = template
        return img
    }
}

/// A menu item that runs a closure (kept alive as the item's representedObject).
final class ClosureItem: NSObject {
    let f: () -> Void
    init(_ f: @escaping () -> Void) { self.f = f }
    @objc func run(_ sender: Any?) { f() }
}

#if DEVTOOLS
/// Developer checks only: drive the day clock without windows.
extension AppDelegate {
    func devSet(seconds: Int? = nil, hidden: Bool? = nil, keysOK: Bool? = nil) {
        if let seconds { self.seconds = seconds }
        if let hidden { self.hidden = hidden }
        if let keysOK { hideKeyOK = keysOK; workKeyOK = keysOK }
    }
    func devTick() { clockTick(advance: false) }
    var devSnowmanUp: Bool { snowmanUp }
    var devDay: String { day }
    func devFriendEvent(_ e: FriendEvent) { friendEvent(e) }
    var devHeld: HeldSnowballs { heldSnowballs }
}
#endif
