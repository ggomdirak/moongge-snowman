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
    static let bubbleSizeMenu = "말풍선 크기"
    static let bubbleOffMenu = "말풍선 끄기 (퇴근 인사·큰 카운트다운은 남음)"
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
    /// After 원래 배경화면으로, when the old one was a moving (Aerial) picture.
    static let wallpaperMoving = "움직이는 배경은 시스템 설정에서 다시 골라 줘"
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
        "뭉게를 오른쪽 클릭하면 바로 쓰는 메뉴",
        "뭉게 위를 좌우로 문지르면 좋아해요",
        "뭉게를 두 번 누르면 오늘의 한마디",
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
    /// A visiting friend's snowman after a snowball fight.
    static let visitorBye = "나 집에 간다~"
    /// A real friend's snowball hit (said after the nickname).
    static let snowballFrom = "눈덩이 던졌어!"
    /// Throwing to a friend too often (server 429 or the 1-minute wait).
    static let snowballWait = "조금 있다 다시 던져 줘"
    static let snowballResting = "친구 칸이 잠깐 쉬는 중이야"
    static let throwMenu = "눈덩이 던지기"
    static func throwBack(_ name: String) -> String { "\(name)에게 되던지기" }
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

    // v1.2 Moongge's right-click menu (뭉게 오른쪽 클릭)
    static let buildNowMenu = "눈사람 바로 세우기"
    static let buildTwo = "두 칸"
    static let buildThree = "세 칸"
    static let buildAny = "아무거나"
    static let blowMenu = "후~ 치우기"
    static let blowSnow = "쌓인 눈"
    static let blowPlay = "놀이 눈사람"
    static let quoteMenu = "오늘의 한마디"
    static let fullMenu = "전체 메뉴 열기"
    /// Right-click menu's first line after off-work (no countdown then).
    static func offWorkLine(_ seconds: Int) -> String { together(seconds) }

    // v1.2 touching Moongge
    /// Petted (cursor rubbing left and right over Moongge).
    static let petted = ["히히 좋아", "기분 좋다", "더 해 줘"]
    /// Clicked quickly 3 times.
    static let tickled = "간지러워"
    /// Clicked quickly 5 times: turns its back for a moment.
    static let sulked = "흥 안 놀아"
    /// Clicked quickly 10 times: a snowstorm.
    static let blizzard = "눈보라다!"
    /// Said after today's line: how long the app was on today.
    static func onToday(_ seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60
        return h > 0 ? "오늘 \(h)시간 \(m)분 같이 있었어" : "오늘 \(m)분 같이 있었어"
    }

    /// Lines about sound that Moongge says (pixel letters).
    static let soundLines: [String] = []   // Moongge says nothing about sound (the menu and one note do)

    static func together(_ seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60
        return "오늘 함께한 시간: \(h)시간 \(m)분"
    }
}

/// 오늘의 한마디 (double-click Moongge): our own lines for office days,
/// in Moongge's 반말. Grouped by part of the day; `any` fits all day.
/// The pixel letters draw any Hangul; marks allowed: ? ! . , ~
enum Quotes {
    enum Slot: CaseIterable { case morning, lunch, afternoon, evening, any }
    static let lines: [Slot: [String]] = [
        .morning: ["좋은 아침 오늘도 해 보자", "아침은 먹었어?", "커피 한 잔 하고 시작하자",
                   "오늘 할 일 세 개만 정해 봐", "급한 것부터 하나씩", "메일은 나중에 한 번에 보자"],
        .lunch: ["점심 메뉴는 정했어?", "밥은 꼭 먹고 와", "점심 먹고 잠깐 걷자",
                 "따뜻한 국물 어때", "배부르면 좀 졸리지", "양치는 했어?"],
        .afternoon: ["어깨 한 번 돌려", "물 한 잔 마시고 와", "눈 좀 감았다 떠",
                     "창밖 한 번 보고 와", "간식 하나 먹을래?", "허리 펴고 앉자"],
        .evening: ["조금만 더 하면 퇴근이야", "내일 할 일은 내일 하자", "오늘도 고생 많았어",
                   "책상 정리하고 가자", "집에 가서 푹 쉬어", "저녁은 맛있는 거 먹자"],
        .any: ["잘하고 있어", "숨 한 번 크게 쉬어", "기지개 쭉 펴 봐",
               "모니터랑 좀 떨어져 앉자", "힘들면 쉬어도 돼", "나는 여기 있을게"],
    ]
    /// Part of the day: morning until 2 h after the start of work (before
    /// 11:00 only; later mornings get afternoon lines), lunch 11:00-13:59, evening from 1 h before off-work.
    static func slot(minute now: Int, workStart: Int, offWork: Int) -> Slot {
        if now >= offWork - 60 || now < 5 * 60 { return .evening }
        if now >= 11 * 60 && now < 14 * 60 { return .lunch }
        if now < 11 * 60 { return now < workStart + 120 ? .morning : .afternoon }
        return .afternoon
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

/// Sound (v1.2): off by default. Music-box carols made in code from old
/// public-domain melodies (no lyrics): Jingle Bells (James Lord Pierpont,
/// 1857), Deck the Halls (Welsh traditional), We Wish You a Merry Christmas
/// (English traditional). Volume 0...1, at most 0.5 by default.
enum SoundConfig {
    static let carolVolume = 0.35
    static let dingVolume = 0.45
    static let gapSeconds = 1.5
    static let allId = "all"
    static let menu = "소리"
    static let onTitle = "소리 켜기"
    static let carolsTitle = "캐롤 틀기"
    static let allTitle = "모두 차례로"
    static let stopTitle = "캐롤 끄기"
    static let askTitle = "소리를 켤까요?"
    static let askText = """
    켜면 다 만든 놀이 눈사람을 누를 때 '띵' 소리가 나요.
    캐롤은 메뉴의 "캐롤 틀기"에서 고를 때만 나와요.
    회사라면 이어폰이나 맥 소리 크기를 먼저 확인해 주세요. 부장님 온다(⌃⌥⌘B)를 누르면 캐롤도 멈춰요.
    """
    static let askOK = "켜기"
    static let askCancel = "취소"

    private static func n(_ list: [(Int, Double)]) -> [Note] { list.map { Note(midi: $0.0, beats: $0.1) } }
    // MIDI: 67 G4, 69 A4, 71 B4, 72 C5, 74 D5, 76 E5, 77 F5, 78 F#5, 79 G5, 81 A5, 83 B5, 84 C6
    static let carols: [Carol] = [
        Carol(id: "jingle", title: "징글벨 (Jingle Bells)", bpm: 132, notes: n([
            (76, 1), (76, 1), (76, 2), (76, 1), (76, 1), (76, 2), (76, 1), (79, 1), (72, 1.5), (74, 0.5), (76, 4),
            (77, 1), (77, 1), (77, 1.5), (77, 0.5), (77, 1), (76, 1), (76, 1), (76, 0.5), (76, 0.5),
            (76, 1), (74, 1), (74, 1), (76, 1), (74, 2), (79, 2),
            (76, 1), (76, 1), (76, 2), (76, 1), (76, 1), (76, 2), (76, 1), (79, 1), (72, 1.5), (74, 0.5), (76, 4),
            (77, 1), (77, 1), (77, 1.5), (77, 0.5), (77, 1), (76, 1), (76, 1), (76, 0.5), (76, 0.5),
            (79, 1), (79, 1), (77, 1), (74, 1), (72, 4),
        ])),
        Carol(id: "deck", title: "Deck the Halls", bpm: 120, notes: n([
            (79, 1.5), (77, 0.5), (76, 1), (74, 1), (72, 1), (74, 1), (76, 1), (72, 1),
            (74, 0.5), (76, 0.5), (77, 0.5), (74, 0.5), (76, 1.5), (74, 0.5), (72, 1), (71, 1), (72, 2),
            (79, 1.5), (77, 0.5), (76, 1), (74, 1), (72, 1), (74, 1), (76, 1), (72, 1),
            (74, 0.5), (76, 0.5), (77, 0.5), (74, 0.5), (76, 1.5), (74, 0.5), (72, 1), (71, 1), (72, 2),
            (74, 1.5), (76, 0.5), (77, 1), (74, 1), (76, 1.5), (77, 0.5), (79, 1), (74, 1),
            (76, 0.5), (78, 0.5), (79, 1), (81, 0.5), (83, 0.5), (84, 1), (83, 1), (81, 1), (79, 2),
            (79, 1.5), (77, 0.5), (76, 1), (74, 1), (72, 1), (74, 1), (76, 1), (72, 1),
            (81, 0.5), (81, 0.5), (81, 0.5), (81, 0.5), (79, 1.5), (77, 0.5), (76, 1), (74, 1), (72, 2),
        ])),
        Carol(id: "wish", title: "We Wish You a Merry Christmas", bpm: 150, notes: n([
            (67, 1),
            (72, 1), (72, 0.5), (74, 0.5), (72, 0.5), (71, 0.5), (69, 1), (69, 1), (69, 1),
            (74, 1), (74, 0.5), (76, 0.5), (74, 0.5), (72, 0.5), (71, 1), (67, 1), (67, 1),
            (76, 1), (76, 0.5), (77, 0.5), (76, 0.5), (74, 0.5), (72, 1), (69, 1), (67, 0.5), (67, 0.5),
            (69, 1), (74, 1), (71, 1), (72, 3),
        ])),
    ]
}

/// Names of our winter wallpapers (menu).
enum WallpaperTexts {
    static let dayVillage = "낮 눈 언덕 마을"
    static let nightTown = "눈 내리는 밤 동네"
    static let duskField = "노을 들판 눈사람"
    static let busStop = "눈 오는 출근길 정류장"
    static let officeWindow = "사무실 창밖 눈"
    static let foodCart = "퇴근길 포장마차 불빛"
    static let hanokAlley = "눈 덮인 한옥 골목"
    static let winterSea = "겨울 바다"
    static let skiLift = "밤 스키장 리프트"
    static let cocoaWindow = "코코아 창가"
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
    /// 말풍선 크기 (separate from 크기): 작게 · 보통 · 크게 · 끄기. Each is a
    /// share of the bubble size above; "크게" is the v1.1 size. Never below
    /// one point per letter pixel (11 px Hangul stays readable on a Mac).
    /// The big countdown keeps its own size.
    static let bubbleSizes: [(name: String, share: Double)] = [("작게", 0.5), ("보통", 0.75), ("크게", 1.0)]
    static let bubbleOff = 3
    static let defaultBubbleSize = 1
    static var bubbleLevel = defaultBubbleSize
    private static var bubbleShare: Double { bubbleSizes[min(bubbleSizes.count - 1, max(0, bubbleLevel))].share }
    /// Points per pixel of what Moongge says.
    static var talkPx: Double { max(1, Double(bubblePoint) * bubbleShare) }
    /// Points per pixel of the small countdown bubble.
    static var countdownPx: Double { max(1, Double(countdownBubblePoint) * bubbleShare) }
    /// Points per pixel of what made snowmen say.
    static var playPx: Double { max(1, Double(countdownBubblePoint * 2) * bubbleShare) }
    static var bubblesOff: Bool { bubbleLevel == bubbleOff }
    /// With bubbles off only the off-work greeting still shows.
    static func showsTalk(_ text: String) -> Bool { !bubblesOff || text == Texts.greeting }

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
    // v1.2 touching Moongge
    /// Petting: the cursor (not pressed) turns back this many times over
    /// Moongge within `petWindow` seconds, each stroke at least
    /// `petMinStroke` art px long. A press never counts (that is a drag).
    static let petTurns = 4
    static let petWindow = 1.6
    static let petMinStroke = 1.5
    /// Happy closed eyes and hearts for this long.
    static let petSeconds = 2.4
    /// Quick clicks: the next click within this many seconds counts on
    /// (nil: the Mac's double-click speed).
    static let tapGap: Double? = nil
    static let tickleTaps = 3
    static let sulkTaps = 5
    static let blizzardTaps = 10
    static let sulkSeconds = 3.0
    static let blizzardSeconds = 2.5
    static let blizzardFlakes = 420
    /// 오늘의 한마디: how long the line stays, then the time-on line.
    static let quoteSeconds = 4.5
    static let quoteTimeSeconds = 3.0
    /// Not the same line again within this many picks.
    static let quoteNoRepeat = 5
    /// 눈사람 바로 세우기: ball radii (bottom first).
    static let instantTwo: [Double] = [8, 6]
    static let instantThree: [Double] = [9, 7, 5]

    /// A visiting friend's snowman: how many of your hits before it goes
    /// home, how soon it throws back, how long it waits for your next throw.
    static let visitorFightRounds = 3
    static let visitorThrowBack = 0.9
    static let visitorFightIdle = 7.0
    /// A real friend: one snowball per friend per minute (same as the server),
    /// at most this many shown from one look at the list.
    static let snowballGap = 60.0
    static let snowballsShown = 3
    /// Snowballs kept while hidden (부장님 온다), and the gap between them on return.
    static let heldSnowballsMax = 10
    static let heldSnowballGap = 1.6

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
