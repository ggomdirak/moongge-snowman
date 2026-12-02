import CoreGraphics

// Everything you may want to swap (colors, lines, sizes) lives in this file.

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

/// Brand colors. Snow white is the one winter point color.
enum Palette {
    static let lightSky = rgb(0xCFE3F7)
    static let navy = rgb(0x2B3A4A)
    static let pink = rgb(0xF4B6C2)
    static let sky = rgb(0xA9C8EA)
    static let cream = rgb(0xFBF6EC)
    static let snow = rgb(0xFFFFFF)
}

struct MoonggeColors {
    var body = Palette.lightSky
    var leg = Palette.sky
    var eye = Palette.navy
    var cheek = Palette.pink
    var outline: CGColor? = Palette.sky
}

/// Words on screen and in the menu. Moongge talks in 반말, the menu in 해요체.
/// Lines Moongge says are drawn with the hand-made pixel letters in
/// PixelFont.swift; a new line needs its syllables there (or it falls back
/// to the system font drawn without smoothing).
enum Texts {
    static let hello = "안녕 같이 있자"
    static let greeting = "오늘도 수고했어"
    static let goHome = "집에 가"
    /// Overtime gets crosser every half hour (level 1, 2, 3).
    static let goHomeLevels = ["집에 가", "이제 진짜 집에 가", "집에 가라고!!"]
    /// Said on a day off (instead of the countdown) and the menu's first line.
    static let holiday = "오늘은 쉬는 날"
    static let holidayMenu = "오늘은 쉬는 날이에요"
    static let workStartMenu = "출근 시각"
    static let workDaysMenu = "근무 요일"
    /// Calendar weekday order: 1 = Sunday ... 7 = Saturday. Shown Monday first.
    static let weekdayNames = [1: "일요일", 2: "월요일", 3: "화요일", 4: "수요일", 5: "목요일", 6: "금요일", 7: "토요일"]
    static let sizeMenu = "크기"
    static let countdownBigMenu = "퇴근 카운트다운 크게 보기(1시간 반 전부터 분으로)"
    /// "퇴근까지 89분" (the big countdown).
    static func countdownMinutes(_ secondsLeft: Int) -> String { "퇴근까지 \(max(1, (secondsLeft + 59) / 60))분" }
    /// Said after a friend's nickname ("눈송이 퇴근했대"). The nickname is
    /// drawn with the system font, this part with the pixel letters.
    static let friendLeft = "퇴근했대"
    static let cardTitle = "오늘의 눈사람"
    static let cardBrand = "꼼디락 #1"
    static let cardTag = "PLAY"
    static func cardTime(_ seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60
        return h > 0 ? "함께한 시간 \(h)시간 \(m)분" : "함께한 시간 \(m)분"
    }

    static let appTitle = "퇴근 눈사람"
    static let pause = "잠깐 멈추기"
    static let resume = "다시 켜기"
    static let hide = "부장님 온다"
    static let unhide = "다시 나오기"
    static let snowMenu = "눈 양"
    static let offWorkMenu = "퇴근 시각"
    static let decorMenu = "눈사람 꾸미기"
    static let hat = "모자"
    static let scarf = "목도리"
    static let face = "표정"
    static let saveCard = "오늘의 눈사람 카드 저장…"
    static let quit = "끝내기"
    static let hideFromCapture = "화면 공유·녹화에서 빼기"
    static let howTo = "뭉게를 길게 누르면 눈덩이 · 눈 위로 굴리면 커지고 · 위에 올리면 눈사람"
    // v1.1 menu
    static let workMode = "일할 때 모드 (눈은 창 뒤에만)"
    static let giveBall = "눈덩이 하나 줘"
    static let clearSnow = "쌓인 눈 치우기"
    static let clearPlay = "놀이 눈사람 치우기"
    static let windowTops = "창 위에도 쌓기"
    static let wallpaperMenu = "겨울 배경화면"
    static let wallpaperRestore = "원래 배경화면으로"
    static let wallpaperFailed = "배경화면을 바꾸지 못했어요"
    static let loginItem = "로그인할 때 켜기"
    static let loginItemFailed = "로그인 항목에 넣지 못했어요. 시스템 설정 › 일반 › 로그인 항목에서 켤 수 있어요"
    static let howToMenu = "사용법"
    static let newVersion = "새 버전 보러 가기"
    static let instagram = "꼼디락 인스타"
    static let randomDecor = "아무거나 꾸며 줘"
    static let orderMenu = "시키기"
    static let orders: [(String, Piece.Action)] = [("손 흔들기", .wave), ("깡충", .hop), ("두리번", .look), ("춤추기", .dance)]
    static let fight = "눈싸움 하기"
    static let removeSnowman = "이 눈사람 치우기"
    static let meltBall = "이 눈덩이 녹이기"
    /// The how-to card (사용법), one line each. Drawn with the pixel letters.
    static let howToTitle = "퇴근 눈사람 노는 법"
    static let howToLines = [
        "뭉게를 길게 누르면 눈덩이를 줘요",
        "눈덩이를 쌓인 눈 위로 굴리면 커져요",
        "눈덩이 위에 눈덩이를 올리면 눈사람",
        "휙 던지거나 높이서 떨어뜨리면 부서져요",
        "눈사람을 누르면 꾸미기·시키기",
        "빨리 지나가면 쌓인 눈이 쓸려요",
        "퇴근 시각엔 오늘의 눈사람이 서요",
        "⌃⌥⌘W 일할 때 모드 · ⌃⌥⌘B 숨기기",
    ]
    /// Menu switch for the countdown bubble over Moongge.
    static let countdownMenu = "퇴근 카운트다운 말풍선"
    /// "퇴근까지 3시간 18분" (bubble over Moongge and the menu's first line).
    /// Minutes are rounded up, so the last minute reads "퇴근까지 1분".
    static func countdown(_ secondsLeft: Int) -> String {
        let total = max(1, (secondsLeft + 59) / 60)
        let h = total / 60, m = total % 60
        if h == 0 { return "퇴근까지 \(m)분" }
        return m == 0 ? "퇴근까지 \(h)시간" : "퇴근까지 \(h)시간 \(m)분"
    }
    // v1.1 play (snowballs and snowmen you make)
    static let playFull = "더는 못 들어"
    static let playMade = "우와 눈사람이다"
    static let playJoined = "한 칸 더!"
    static let playBroke = "앗 부서졌다"
    static let fightAlone = "같이 할 친구가 없어"
    static let fightCheer = "눈싸움이다!"
    static let fightHit = ["앗 차가워", "으악", "맞았다!"]
    static let blownSnow = "후~ 다 치웠어"
    /// A friend's snowman visiting says this after the nickname.
    static let visitorHello = "퇴근했어 안녕!"
    static let blownPieces = "후~ 잘 가"
    /// Two snowmen standing close: one says the first line, the other answers.
    static let chats: [(String, String)] = [
        ("오늘 점심 뭐 먹지", "눈 먹자"),
        ("퇴근 언제야", "아직 멀었어"),
        ("춥지 않아?", "우리 눈사람이야"),
        ("월요일 싫어", "나도"),
        ("커피 한 잔 할래?", "녹아 안 돼"),
        ("너 모자 예쁘다", "고마워!"),
        ("오늘은 칼퇴다", "나도 칼퇴"),
        ("심심해", "눈싸움 할래?"),
        ("회의 또 있대", "녹고 싶다"),
        ("주말 언제 와", "곧 와 힘내"),
    ]
    /// Moongge sometimes joins a chat.
    static let moonggeChats = ["나도 끼워 줘", "둘이 친하네", "히히"]

    static func together(_ seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60
        return "오늘 함께한 시간: \(h)시간 \(m)분"
    }
}

/// Names of the things a made snowman can wear (menus).
enum MadeNames {
    static func kind(_ k: MadeDecor.Kind) -> String {
        switch k { case .hat: "모자"; case .scarf: "목도리"; case .face: "표정"; case .arms: "팔"; case .gloves: "장갑"; case .buttons: "단추" }
    }
    static func items(_ k: MadeDecor.Kind) -> [String] {
        switch k {
        case .hat: ["없음", "꼼디락 털모자", "양동이", "리본", "산타 모자", "뭉게 귀마개", "높은 모자"]
        case .scarf: ["없음", "분홍", "하늘", "남색", "줄무늬"]
        case .face: ["방긋", "웃음", "졸림", "놀람", "윙크", "활짝"]
        case .arms: ["없음", "나뭇가지"]
        case .gloves: ["없음", "분홍", "하늘", "남색"]
        case .buttons: ["없음", "남색", "분홍", "하늘"]
        }
    }
}

/// Names of our winter wallpapers (menu).
enum WallpaperTexts {
    static let dayVillage = "낮 눈 언덕 마을"
    static let nightTown = "눈 내리는 밤 동네"
    static let duskField = "노을 들판 눈사람"
}

/// Pages the menu opens in the browser (the app itself makes no connection).
enum Links {
    static let releases = "https://github.com/ggomdirak/moongge-snowman/releases"
    static let instagram = "https://instagram.com/ggomdirak"
}

enum Tuning {
    /// Points per art pixel on screen (integer so pixels stay sharp).
    static var artPoint = 3
    /// Points per pixel of the speech bubble.
    static var bubblePoint = 2
    static let fps: Double = 30
    /// Frame rate when only slow snow is moving.
    static let idleFps: Double = 15
    static let maxFlakes = 220
    /// 조금 · 보통 · 펑펑 (flakes per second per screen).
    static let snowLevels: [(name: String, rate: Double)] = [("조금", 1.2), ("보통", 3), ("펑펑", 7)]
    static let defaultSnowLevel = 1
    /// Share of flakes that fall from under Moongge (the rest from the top edge).
    static let fromMoongge = 0.6
    /// Highest snow bank in art px (tall enough to write in).
    static let pileCap = 20
    /// Radius of the invisible broom around the cursor, in art px.
    static let brushRadius = 5.0
    static let maxPuffs = 120
    /// Flakes Moongge drops at once when poked.
    static let pokeBurst = 70
    /// Default off-work time, minutes after midnight.
    static let defaultOffWork = 18 * 60
    /// Off-work choices in the menu.
    static let offWorkChoices = Array(stride(from: 16 * 60, through: 21 * 60, by: 30))
    /// How long Moongge talks.
    static let talkSeconds = 6.0
    /// After off-work, the snowman yawns and Moongge says "집에 가" this often.
    static let overtimeEvery: Double = 30 * 60

    /// Points per pixel of the small countdown bubble (smaller than a line
    /// Moongge says). Whole numbers stay sharp on every screen.
    static var countdownBubblePoint = 1
    /// Points per pixel of the big countdown bubble.
    static var bigCountdownBubblePoint = 3
    /// 작게 · 보통 · 크게: (name, art point, bubble, countdown bubble, big countdown bubble).
    /// Whole numbers so the pixels stay sharp.
    static let sizes: [(name: String, art: Int, bubble: Int, countdown: Int, big: Int)] = [
        ("작게", 2, 2, 1, 2), ("보통", 3, 2, 1, 3), ("크게", 4, 3, 2, 4),
    ]
    static let defaultSize = 1
    static func applySize(_ i: Int) {
        let s = sizes[min(sizes.count - 1, max(0, i))]
        artPoint = s.art; bubblePoint = s.bubble; countdownBubblePoint = s.countdown; bigCountdownBubblePoint = s.big
    }
    /// Big countdown: from this many seconds before off-work, in minutes and big.
    static let bigCountdownSeconds = 90 * 60
    /// Default start of work (minutes after midnight) and the menu's choices.
    static let defaultWorkStart = 9 * 60
    static let workStartChoices = Array(stride(from: 7 * 60, through: 11 * 60, by: 30))
    /// Monday to Friday (Calendar weekday numbers).
    static let defaultWorkDays: Set<Int> = [2, 3, 4, 5, 6]
    /// Dozing until this long after the start of work.
    static let sleepyAfterStart = 10.0 * 60
    /// V sign and hops for this long after off-work.
    static let cheerSeconds = 10.0 * 60
    /// From this many seconds before off-work the countdown stays up
    /// (earlier it shows only while the cursor is on Moongge).
    static let countdownPinnedSeconds = 3600
    /// The day snowball starts this small (art px radius) and grows toward
    /// today's snowman size (see `dayBallRadius`).
    static let dayBallStartRadius = 2
    /// How long the day snowball rolls when it grows a pixel.
    static let dayBallRollSeconds = 1.4
    /// Where the snowman stands when it was never moved (share of the screen width).
    static let defaultSnowmanSpot = 0.7
    /// Press on the snowman and move this many art px: you are dragging it.
    static let dragThreshold = 1.5

    // v1.1 play: snowballs and snowmen you make (art px, seconds)
    /// Snowballs and made snowmen on screen at most (CPU).
    static let playMax = 8
    /// Hold Moongge this long (without moving) and it drops a snowball.
    static let holdForBall = 0.5
    static let playBallStart = 2.0
    static let playBallMax = 16.0
    /// Area a ball gains per pixel of snow it eats while rolling.
    static let playGrowth = 0.55
    static let gravity = 240.0
    /// Let go faster than this (art px/s): thrown.
    static let playThrowSpeed = 70.0
    static let playMaxThrow = 520.0
    static let playFriction = 140.0
    /// Hit a screen edge faster than this: breaks.
    static let playWallBreak = 150.0
    /// Land faster than this: breaks (also: fall from a third of the screen).
    static let playLandBreak = 300.0
    static let playBreakFlakes = 160
    static let playBreakSnow = 0.6
    /// Moongge comments at most this often.
    static let moonggeReactGap = 20.0
    static let chatSeconds = 3.2
    static let chatDistance = 70.0
    /// Snowmen standing close start a snowball fight now and then.
    static let autoFight = true
    /// Paused (눈 멈추기): one layer of the bank melts in this many seconds.
    static let meltSecondsPerLayer = 30.0
    /// Read window positions (for window tops) this often, seconds.
    static let windowTopsEvery = 0.35

    /// Snowman size by how long the app was on today: three steps.
    static func snowmanLevel(seconds: Int) -> Int {
        if seconds >= 5 * 3600 { return 3 }
        if seconds >= 2 * 3600 { return 2 }
        return 1
    }

    static func snowmanRadius(level: Int, maxRadius: Int) -> Int {
        let r = [6, 10, 14][max(0, min(2, level - 1))]
        return min(r, max(5, maxRadius))
    }

    /// The small snowball on the floor before off-work. It never gets
    /// bigger than the snowman you would get right now (same rule as above),
    /// and reaches exactly that size at off-work:
    ///   radius = start + (snowman radius now - start) x share,
    ///   share = time on so far / (time on so far + time left to off-work).
    static func dayBallRadius(secondsOn: Int, secondsLeft: Int, maxRadius: Int) -> Int {
        let full = snowmanRadius(level: snowmanLevel(seconds: secondsOn), maxRadius: maxRadius)
        let start = min(dayBallStartRadius, full)
        let on = Double(max(0, secondsOn)), left = Double(max(0, secondsLeft))
        let share = on + left > 0 ? on / (on + left) : 1
        return start + Int((Double(full - start) * share).rounded(.down))
    }
}
