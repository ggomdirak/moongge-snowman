import AppKit
import Foundation

// Friend snowmen (친구 눈사람).
//
// Nothing here touches the network until you turn friends on yourself
// (invite a friend or enter a code). What is sent: a nickname you type, one
// of four states, and today's snowman size 0-3. Nothing else: no exact time,
// no screen, no window, no place, no device or user name.
// "공유 끄기" deletes everything about this Mac on the server in one go and
// forgets the token here. The contract with the server lives in the office
// plan "snowman-friends-api" (v1).

enum FriendsConfig {
    /// The server comes from the build (BuildConfig.friendsServer, set by
    /// `scripts/build.sh --server https://…`). It can be changed with
    /// `--friends-server <url>` or `defaults write <id> friendsServer <url>`.
    /// "fake" uses a pretend server inside the app (for building the screens).
    /// No server: the friends menu only says "준비 중", no network at all.
    static func serverURL(_ raw: String?) -> URL? {
        guard let raw, !raw.isEmpty, let u = URL(string: raw), let host = u.host, !host.isEmpty else { return nil }
        if u.scheme == "https" { return u }
        // plain http only for a developer build talking to this Mac
        if BuildConfig.dev, u.scheme == "http", host == "127.0.0.1" || host == "localhost" { return u }
        return nil
    }
    static let userAgent = "MoonggeSnowman/1.1"
    static let pollMinutes: [Double] = [10, 30, 60]
    static let maxFriends = 20
}

enum FriendState: String {
    case arrived, working, left, overtime

    var label: String {
        switch self {
        case .arrived: "출근"
        case .working: "일하는 중"
        case .left: "퇴근"
        case .overtime: "야근 중"
        }
    }
}

struct Friend: Equatable {
    var friendId: String
    /// Empty when the friend has not picked one (server sends null).
    var nickname: String
    var shownName: String { nickname.isEmpty ? "이름 없는 뭉게" : nickname }
    var state: FriendState?
    var snowman: Int
}

enum FriendEvent {
    case friendLeft(String)
    case cheers(Int)
    /// A friend threw a snowball (name, friendId). Only friends in the list.
    case snowball(String, String)
    case menuChanged
}

enum FriendsError: Error {
    /// 429, 503, no connection, or a reply we could not read: "잠깐 쉬는 중".
    case busy
    /// 400 with the server's reason code.
    case rejected(String)
    /// 401/403: the server does not know this token any more.
    case unauthorized
    /// 429 rate_limited: this Mac asked too often (not the server's trouble).
    case limited

    /// The server's reason in plain words (해요체).
    static func explain(_ code: String) -> String {
        switch code {
        case "invalid_code": return "코드가 맞지 않거나 시간이 지났어요. 친구에게 새 코드를 받아 주세요."
        case "not_friend": return "이제 친구가 아니에요. 친구 목록을 다시 불러올게요."
        case "cheer_limited": return "응원은 친구마다 한 시간에 한 번만 보낼 수 있어요."
        case "invite_limited": return "초대 코드를 너무 자주 만들었어요. 조금 뒤에 다시 해 주세요."
        case "own_code": return "내가 만든 코드예요. 친구에게 보내 주세요."
        case "already_friends": return "이미 친구예요."
        case "friend_limit": return "친구는 \(FriendsConfig.maxFriends)명까지예요."
        case "not_overtime": return "친구가 지금은 야근 중이 아니에요."
        case "locked": return "코드를 여러 번 틀려서 잠깐 잠겼어요. 한 시간 뒤에 다시 해 주세요."
        case "bad_nickname:too_long", "bad_nickname:empty": return "닉네임은 1~10자로 적어 주세요."
        case "bad_nickname:bad_char": return "줄바꿈이나 보이지 않는 문자는 쓸 수 없어요."
        case "bad_nickname:handle": return "@ 아이디 모양은 쓸 수 없어요."
        case "bad_nickname:link": return "링크 모양은 쓸 수 없어요."
        case "bad_nickname:phone": return "숫자는 6개까지만 쓸 수 있어요."
        case "bad_nickname:profanity": return "쓸 수 없는 말이 들어 있어요."
        default: return code.hasPrefix("bad_nickname") ? "이 닉네임은 쓸 수 없어요." : "다시 한 번 해 주세요."
        }
    }
}

// MARK: - Nickname check
//
// The same steps, in the same order, as the server (snowman-friends
// src/nickname.ts, docs/nickname-rules.md). Check with the server's
// test/nickname-cases.json: `MoonggeSnowman --nickname-check < cases.json`.

enum NicknameFilter {
    /// Same list as the server (badwords.ts). Compared "contains" after the
    /// same changes as the name (NFKC, lowercase, jamo finals joined).
    static let rawBadWords: [String] = [
        "시발", "씨발", "씨팔", "시팔", "씨빨", "씨바", "쓰발", "ㅅㅂ", "ㅆㅂ", "ㅅㅂㄹㅁ",
        "병신", "븅신", "빙신", "ㅂㅅ", "ㅄ",
        "개새", "개색", "새끼", "색기", "섀끼",
        "좆", "존나", "졸라", "ㅈㄴ", "ㅈ같", "좃",
        "지랄", "ㅈㄹ", "염병", "엠창", "느금", "니미", "니애미", "애미", "애비", "패드립",
        "미친놈", "미친년", "미친새", "또라이", "닥쳐", "꺼져",
        "창녀", "걸레", "보지", "자지", "섹스", "야동", "강간",
        "장애인새", "틀딱", "한남충", "김치녀", "맘충", "급식충",
        "tlqkf", "Tlqkf", "tlqkd", "qudtls", "wlfkf", "rotoRl", "whssk",
        "fuck", "fck", "fuk", "shit", "bitch", "bastard", "asshole", "dick", "pussy",
        "cunt", "slut", "whore", "nigger", "nigga", "faggot", "retard", "porn", "sex",
    ]
    static let badWords = rawBadWords.map { joinJamo($0.precomposedStringWithCompatibilityMapping.lowercased()) }

    static let maxLength = 10
    static let maxMarks = 2

    private static func re(_ p: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: p, options: [.caseInsensitive])
    }
    private static let badChar = re("[\\p{Cc}\\p{Cf}\\p{Co}\\p{Cn}\\p{Cs}\\p{Zl}\\p{Zp}]")
    private static let invisible = re("[\\u3164\\uFFA0\\u115F\\u1160\\u2800\\u17B4\\u17B5]")
    private static let mark = re("\\p{M}")
    private static let markOrSpace = re("[\\p{M}\\s]")
    private static let dotLike = re("[\\u3002\\uFF61\\u00B7\\u2024\\u2027\\u2219\\u22C5\\u30FB\\uFF65\\u318D]")
    // JavaScript's \b (no u flag) only knows ASCII word letters; spelled out with lookarounds
    private static let link = re("(https?|www|://|\\.(com|net|org|kr|co|io|me|ly|gg|xyz|app|dev|link|site|shop|kakao)(?![a-z0-9_])|(닷|점|쩜)(컴|넷|케이알|kr|com|net)|(?<![a-z0-9_])[a-z0-9-]+\\.[a-z]{2,}(?![a-z0-9_]))")
    private static let handle = re("[@＠]")
    private static let contact = re("(카톡|카카오톡|오픈채팅|오픈톡|텔레그램|인스타|insta|telegram|kakaotalk|line\\s?id)")
    private static let digit = re("\\p{Nd}")
    private static let numLike = re("[\\p{Nd}공영일이삼사오육륙칠팔구〇零一二三四五六七八九]")
    private static let skip = re("[\\s\\p{P}\\p{S}_]")
    private static let squeeze = re("[\\s\\p{P}\\p{S}\\p{Nd}_]")
    private static let hanja: [Character: String] = ["發": "발", "八": "팔", "犬": "개", "病": "병", "身": "신"]

    private static func range(_ s: String) -> NSRange { NSRange(location: 0, length: (s as NSString).length) }
    private static func has(_ r: NSRegularExpression, _ s: String) -> Bool { r.firstMatch(in: s, range: range(s)) != nil }
    private static func count(_ r: NSRegularExpression, _ s: String) -> Int { r.numberOfMatches(in: s, range: range(s)) }
    private static func remove(_ r: NSRegularExpression, _ s: String) -> String {
        r.stringByReplacingMatches(in: s, range: range(s), withTemplate: "")
    }

    /// Initial jamo (U+1100…) -> final index. ㄸ ㅃ ㅉ cannot be finals.
    private static let choToJong: [UInt32: UInt32] = [
        0x1100: 1, 0x1101: 2, 0x1102: 4, 0x1103: 7, 0x1105: 8, 0x1106: 16, 0x1107: 17, 0x1109: 19,
        0x110A: 20, 0x110B: 21, 0x110C: 22, 0x110E: 23, 0x110F: 24, 0x1110: 25, 0x1111: 26, 0x1112: 27,
    ]

    /// Spelled-out jamo (ㅅㅣㅂㅏㄹ) back into syllables (시발): a final left
    /// as an initial joins the open syllable before it unless a vowel follows.
    static func joinJamo(_ s: String) -> String {
        let a = Array(s.precomposedStringWithCanonicalMapping.unicodeScalars)
        var out: [UnicodeScalar] = []
        for i in a.indices {
            let c = a[i].value
            let prev = out.last?.value ?? 0
            let next = i + 1 < a.count ? a[i + 1].value : 0
            let prevOpen = prev >= 0xAC00 && prev <= 0xD7A3 && (prev - 0xAC00) % 28 == 0
            let nextIsVowel = next >= 0x1161 && next <= 0x1175
            if let jong = choToJong[c], prevOpen, !nextIsVowel, let joined = UnicodeScalar(prev + jong) {
                out[out.count - 1] = joined
                continue
            }
            out.append(a[i])
        }
        var r = ""
        r.unicodeScalars.append(contentsOf: out)
        return r
    }

    /// Longest run of number-like letters; spaces and marks in between are skipped.
    private static func longestNumberRun(_ s: String) -> Int {
        var best = 0, cur = 0
        for u in s.unicodeScalars {
            let ch = String(u)
            if has(numLike, ch) { cur += 1; best = max(best, cur) } else if !has(skip, ch) { cur = 0 }
        }
        return best
    }

    /// The name as the server keeps it: NFC, trimmed, runs of spaces as one.
    static func clean(_ raw: String) -> String {
        raw.precomposedStringWithCanonicalMapping
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// The server's reason code (e.g. "bad_nickname:link"), nil if fine.
    static func code(_ raw: String) -> String? {
        func no(_ why: String) -> String { "bad_nickname:" + why }
        if raw.utf16.count > 100 { return no("too_long") }
        if has(badChar, raw) { return no("bad_char") }
        if has(invisible, raw) || has(invisible, raw.precomposedStringWithCompatibilityMapping) { return no("bad_char") }
        let value = clean(raw)
        if value.isEmpty { return no("empty") }
        if value.unicodeScalars.count > maxLength { return no("too_long") }   // code points, like Array.from
        if count(mark, value) > maxMarks { return no("bad_char") }
        if remove(markOrSpace, value).isEmpty { return no("empty") }

        let k = dotLike.stringByReplacingMatches(in: value.precomposedStringWithCompatibilityMapping.lowercased(),
                                                 range: range(value.precomposedStringWithCompatibilityMapping.lowercased()),
                                                 withTemplate: ".")
        if has(handle, k) { return no("handle") }
        if has(link, k) { return no("link") }
        if has(contact, k) { return no("handle") }
        if count(digit, k) >= 7 { return no("phone") }
        if longestNumberRun(k) >= 7 { return no("phone") }
        let hanjaFixed = k.map { hanja[$0] ?? String($0) }.joined()
        let squeezed = joinJamo(remove(squeeze, hanjaFixed))
        for w in badWords where squeezed.contains(w) { return no("profanity") }
        return nil
    }

    /// nil if fine, otherwise a reason in 해요체.
    static func problem(_ raw: String) -> String? { code(raw).map(FriendsError.explain) }
}

// MARK: - Talking to the server

protocol FriendsAPI: AnyObject {
    var token: String? { get set }
    func register() async throws -> (deviceId: String, token: String)
    func setNickname(_ name: String) async throws
    func deleteMe() async throws
    func putStatus(_ state: FriendState, snowman: Int) async throws
    func createInvite() async throws -> (code: String, minutes: Int)
    func accept(_ code: String) async throws -> Friend?
    /// `snowballs`: friendIds of friends who threw one (the server empties it once read).
    func friends() async throws -> (list: [Friend], cheers: Int, snowballs: [String])
    func cheer(_ friendId: String) async throws
    func throwSnowball(_ friendId: String) async throws
    func unfriend(_ friendId: String) async throws
}

/// The real server, over plain URLSession. No cookies, no cache, and fixed
/// headers so the request says nothing about this Mac.
final class HTTPFriendsAPI: FriendsAPI {
    let base: URL
    var token: String?
    private let session: URLSession

    init(base: URL) {
        self.base = base
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.timeoutIntervalForRequest = 10
        c.timeoutIntervalForResource = 10
        c.waitsForConnectivity = false
        session = URLSession(configuration: c)
    }

    private func call(_ method: String, _ path: String, body: [String: Any]? = nil, auth: Bool = true) async throws -> Any? {
        var req = URLRequest(url: base.appendingPathComponent(path))
        req.httpMethod = method
        req.setValue(FriendsConfig.userAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("ko", forHTTPHeaderField: "Accept-Language")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if auth {
            guard let t = token else { throw FriendsError.unauthorized }
            req.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        let data: Data, resp: URLResponse
        do { (data, resp) = try await session.data(for: req) } catch { throw FriendsError.busy }
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        // Only a 2xx reply that reads as JSON counts. Anything else (429, 5xx,
        // the CDN's HTML error page when the daily limit is gone, timeouts)
        // means "잠깐 쉬는 중".
        let json: Any? = data.isEmpty ? nil : try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        let errorCode = (json as? [String: Any])?["error"] as? String
        switch code {
        case 204:
            return nil
        case 200..<300:
            guard let json else { throw FriendsError.busy }
            return json
        case 401:
            // only the server's own "unknown token" reply forgets the token;
            // any other 401 (a proxy, a captive portal) is just "쉬는 중"
            guard errorCode == "unauthorized" else { throw FriendsError.busy }
            throw FriendsError.unauthorized
        case 429 where errorCode == "locked":
            throw FriendsError.rejected("locked")
        case 429 where errorCode == "rate_limited":
            throw FriendsError.limited
        case 400..<500 where code != 429:
            // the server said no for a reason we can explain (bad code, own code, ...)
            guard let e = errorCode else { throw FriendsError.busy }
            if let r = (json as? [String: Any])?["reason"] as? String { throw FriendsError.rejected("\(e):\(r)") }
            throw FriendsError.rejected(e)
        default:
            throw FriendsError.busy
        }
    }

    private static func friend(_ o: Any?) -> Friend? {
        guard let d = o as? [String: Any], let id = d["friendId"] as? String else { return nil }
        let nick = (d["nickname"] as? String) ?? ""   // null: no name yet
        let st = (d["state"] as? String).flatMap(FriendState.init(rawValue:))
        let sm = (d["snowman"] as? Int) ?? 0
        return Friend(friendId: id, nickname: nick, state: st, snowman: min(3, max(0, sm)))
    }

    func register() async throws -> (deviceId: String, token: String) {
        let j = try await call("POST", "v1/devices", auth: false) as? [String: Any]
        guard let id = j?["deviceId"] as? String, let t = j?["token"] as? String else { throw FriendsError.busy }
        return (id, t)
    }

    func setNickname(_ name: String) async throws { _ = try await call("PUT", "v1/me", body: ["nickname": name]) }
    func deleteMe() async throws { _ = try await call("DELETE", "v1/me") }

    func putStatus(_ state: FriendState, snowman: Int) async throws {
        _ = try await call("PUT", "v1/status", body: ["state": state.rawValue, "snowman": snowman])
    }

    func createInvite() async throws -> (code: String, minutes: Int) {
        let j = try await call("POST", "v1/invites") as? [String: Any]
        guard let c = j?["code"] as? String else { throw FriendsError.busy }
        return (c, (j?["expiresInMinutes"] as? Int) ?? 1440)
    }

    func accept(_ code: String) async throws -> Friend? {
        let j = try await call("POST", "v1/invites/accept", body: ["code": code])
        if let d = j as? [String: Any] { return Self.friend(d["friend"] ?? d) }
        return nil
    }

    func friends() async throws -> (list: [Friend], cheers: Int, snowballs: [String]) {
        // a 200 of the wrong shape is "쉬는 중", never "no friends" (that would
        // empty the list and the saved count)
        let j = try await call("GET", "v1/friends")
        guard let d = j as? [String: Any], let a = d["friends"] as? [Any] else { throw FriendsError.busy }
        // snowballs: [{friendId}] (an older server sends none); odd entries are skipped
        let balls = ((d["snowballs"] as? [Any]) ?? []).prefix(10).compactMap { ($0 as? [String: Any])?["friendId"] as? String }
        return (a.compactMap(Self.friend), (d["cheers"] as? Int) ?? 0, balls)
    }

    func cheer(_ friendId: String) async throws { _ = try await call("POST", "v1/cheers", body: ["friendId": friendId]) }
    func throwSnowball(_ friendId: String) async throws { _ = try await call("POST", "v1/snowballs", body: ["friendId": friendId]) }

    func unfriend(_ friendId: String) async throws {
        let safe = friendId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? friendId
        _ = try await call("DELETE", "v1/friends/\(safe)")
    }
}

/// A pretend server inside the app, following the same contract, so the
/// screens can be built before the real one is ready. Never touches the network.
final class FakeFriendsAPI: FriendsAPI {
    var token: String?
    private var list: [Friend] = []
    private var pendingCheers = 0
    private var calls = 0

    func register() async throws -> (deviceId: String, token: String) { ("fake-device", "fake-token") }
    func setNickname(_ name: String) async throws {
        if NicknameFilter.problem(name) != nil { throw FriendsError.rejected("bad_nickname") }
    }
    func deleteMe() async throws { list = [] }
    func putStatus(_ state: FriendState, snowman: Int) async throws {}
    func createInvite() async throws -> (code: String, minutes: Int) { ("MOON-7K3P-QX9D-M2TA", 1440) }

    func accept(_ code: String) async throws -> Friend? {
        guard code.filter({ $0.isLetter || $0.isNumber }).count >= 16 else { throw FriendsError.rejected("invalid_code") }
        let names = ["눈송이", "콩떡", "호빵", "귤"]
        let f = Friend(friendId: "fake-\(list.count)", nickname: names[list.count % names.count],
                       state: list.isEmpty ? .overtime : .working, snowman: list.isEmpty ? 2 : 0)
        list.append(f)
        return f
    }

    /// Fake snowballs: a friend you throw at throws one back at your next
    /// look, and one look also brings a snowball from someone not in your
    /// list (the app must ignore it). Same limit as the server: 1 a minute.
    private var thrown: [String: Date] = [:]
    private var incoming: [String] = []
    func throwSnowball(_ friendId: String) async throws {
        guard list.contains(where: { $0.friendId == friendId }) else { throw FriendsError.rejected("not_friend") }
        if let at = thrown[friendId], Date().timeIntervalSince(at) < 60 { throw FriendsError.limited }
        thrown[friendId] = Date()
        incoming += [friendId, "fake-stranger"]
    }

    func friends() async throws -> (list: [Friend], cheers: Int, snowballs: [String]) {
        defer { incoming = [] }
        calls += 1
        // every third look, the first working friend goes home and someone cheers you
        if calls % 3 == 0, let i = list.firstIndex(where: { $0.state == .working }) {
            list[i].state = .left
            list[i].snowman = 1
            pendingCheers += 1
        }
        defer { pendingCheers = 0 }
        return (list, pendingCheers, incoming)
    }

    func cheer(_ friendId: String) async throws {}
    func unfriend(_ friendId: String) async throws { list.removeAll { $0.friendId == friendId } }
}

// MARK: - The friends feature

final class Friends: NSObject, NSMenuDelegate {
    static let menuTitle = "친구"

    private let d = UserDefaults.standard
    private enum Key {
        static let server = "friendsServer"
        static let device = "friendsDeviceId"
        static let token = "friendsToken"
        static let nickname = "friendsNickname"
        static let lastSent = "friendsLastSent"
        static let count = "friendsCount"
        static let inviteAt = "friendsInviteAt"     // older builds only; cleared on forget
        static let deletePending = "friendsDeletePending"
    }

    let menu = NSMenu()
    var onEvent: ((FriendEvent) -> Void)?

    /// nil: this build has no server ("준비 중"), nothing here touches the network.
    private let api: FriendsAPI?
    private(set) var list: [Friend] = []
    private var loaded = false              // the list came from the server since launch
    private var resting = false             // server unreachable: "잠깐 쉬는 중"
    private var backoff = 0
    private var nextPoll = Date.distantPast
    private var sending = false
    private var pollTimer: Timer?
    private var cheered: [String: Date] = [:]
    private var thrown: [String: Date] = [:]
    /// A day off: no snowballs either way (AppDelegate sets it).
    var dayOff = false

    var available: Bool { api != nil }
    var enabled: Bool { available && d.string(forKey: Key.token) != nil }
    private var nickname: String { d.string(forKey: Key.nickname) ?? "" }
    /// How many friends the last look found (kept so a fresh launch knows).
    private var savedCount: Int { d.integer(forKey: Key.count) }

    init(serverOverride: String?) {
        let raw = serverOverride ?? UserDefaults.standard.string(forKey: Key.server) ?? BuildConfig.friendsServer
        if raw == "fake" {
            api = FakeFriendsAPI()
        } else if let url = FriendsConfig.serverURL(raw) {
            api = HTTPFriendsAPI(base: url)
        } else {
            api = nil
        }
        super.init()
        api?.token = d.string(forKey: Key.token)
        menu.delegate = self
        menu.autoenablesItems = false
    }

    func start() {
        refreshMenu()
        guard enabled, pollTimer == nil else { return }
        let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.pollIfDue() }
        t.tolerance = 10
        RunLoop.main.add(t, forMode: .common)
        pollTimer = t
        nextPoll = Date()
        pollIfDue()
    }

    private func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    // MARK: Status (sent only when it changes, and once more each new day)

    /// nil: nothing to say yet (a new day before anyone is at this Mac).
    func update(state: FriendState?, snowman: Int) {
        guard let state, let api, enabled, !deletePending, !sending, !resting || Date() >= nextPoll else { return }
        // the day is part of the key, so the first state of a new day is always sent
        let key = "\(dayKey()) \(state.rawValue):\(snowman)"
        guard key != d.string(forKey: Key.lastSent) else { return }
        sending = true
        Task { @MainActor in
            defer { self.sending = false }
            do {
                try await api.putStatus(state, snowman: snowman)
                self.d.set(key, forKey: Key.lastSent)
            } catch { self.handle(error) }
        }
    }

    // MARK: Polling: every 10 minutes while friends are on (more when the server rests)

    private var deletePending: Bool { d.bool(forKey: Key.deletePending) }

    private func pollIfDue(force: Bool = false) {
        guard let api, enabled, force || Date() >= nextPoll else { return }
        nextPoll = Date().addingTimeInterval(FriendsConfig.pollMinutes[backoff] * 60)
        if deletePending {
            Task { @MainActor in
                do {
                    try await api.deleteMe()
                    self.forget()
                } catch FriendsError.unauthorized {
                    self.forget()
                } catch { self.handle(error) }
                self.refreshMenu()
            }
            return
        }
        Task { @MainActor in
            do {
                let (fresh, cheers, balls) = try await api.friends()
                self.succeeded()
                self.merge(fresh)
                if cheers > 0 { self.onEvent?(.cheers(cheers)) }
                if !self.dayOff {
                    for f in Self.knownSnowballs(balls, in: self.list).prefix(Tuning.snowballsShown) {
                        self.onEvent?(.snowball(f.shownName, f.friendId))
                    }
                }
            } catch { self.handle(error) }
        }
    }

    private func merge(_ fresh: [Friend]) {
        let old = Dictionary(list.map { ($0.friendId, $0) }, uniquingKeysWith: { a, _ in a })
        for f in fresh where f.state == .left && old[f.friendId] != nil && old[f.friendId]?.state != .left {
            onEvent?(.friendLeft(f.shownName))
        }
        list = Array(fresh.prefix(FriendsConfig.maxFriends))
        loaded = true
        d.set(list.count, forKey: Key.count)
        refreshMenu()
        onEvent?(.menuChanged)
    }

    private func succeeded() {
        resting = false
        backoff = 0
    }

    private func handle(_ error: Error) {
        switch error as? FriendsError {
        case .unauthorized:
            // the server forgot us (e.g. unused for 30 days): start over quietly
            forget()
        default:
            resting = true
            backoff = min(backoff + 1, FriendsConfig.pollMinutes.count - 1)
            nextPoll = Date().addingTimeInterval(FriendsConfig.pollMinutes[backoff] * 60)
        }
        refreshMenu()
    }

    private func forget() {
        for k in [Key.device, Key.token, Key.nickname, Key.lastSent, Key.count, Key.inviteAt, Key.deletePending] {
            d.removeObject(forKey: k)
        }
        api?.token = nil
        list = []
        loaded = false
        cheered = [:]
        thrown = [:]
        resting = false
        backoff = 0
        stop()
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) { refreshMenu() }

    private func item(_ title: String, _ action: Selector?, enabled: Bool = true) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: "")
        it.target = self
        it.isEnabled = enabled && action != nil
        return it
    }

    func refreshMenu() {
        menu.removeAllItems()
        guard available else {
            menu.addItem(item("친구 기능은 준비 중이에요", nil, enabled: false))
            return
        }
        menu.addItem(item("친구 초대…", #selector(invite)))
        menu.addItem(item("코드 넣기…", #selector(enterCode)))
        if enabled {
            menu.addItem(item("닉네임: \(nickname.isEmpty ? "정하기" : nickname)…", #selector(rename)))
        }
        menu.addItem(.separator())
        if !enabled {
            if resting { menu.addItem(item("친구 칸이 잠깐 쉬는 중이에요. 조금 뒤에 다시 눌러 주세요", nil, enabled: false)) }
            menu.addItem(item("친구 기능을 켜기 전에는 인터넷을 쓰지 않아요", nil, enabled: false))
            return
        }
        if deletePending {
            menu.addItem(item("공유를 끄는 중이에요 (서버가 쉬는 중이라 다시 시도해요)", nil, enabled: false))
            menu.addItem(item("끝내 안 되면 30일 뒤 서버에서 저절로 지워져요", nil, enabled: false))
            return
        }
        if resting { menu.addItem(item("친구 칸이 잠깐 쉬는 중이에요", nil, enabled: false)) }
        if list.isEmpty {
            let waiting = !loaded && savedCount > 0
            menu.addItem(item(waiting ? "친구 목록을 불러오는 중이에요" : "아직 친구가 없어요", nil, enabled: false))
        }
        let icon = MenuIcon.make(template: false)
        for f in list {
            let state = f.state?.label ?? "오늘은 아직"
            let size = f.snowman > 0 ? " · 눈사람 \(f.snowman)단계" : ""
            let it = NSMenuItem(title: "\(f.shownName) · \(state)\(size)", action: nil, keyEquivalent: "")
            it.image = icon
            let sub = NSMenu()
            sub.autoenablesItems = false
            let cheer = item("뭉게 하트 보내기 (응원)", #selector(sendCheer(_:)), enabled: f.state == .overtime && canCheer(f))
            cheer.representedObject = f.friendId
            sub.addItem(cheer)
            let ball = item(Texts.throwMenu, #selector(throwFromMenu(_:)), enabled: canThrow(f) && !dayOff)
            ball.representedObject = f.friendId
            sub.addItem(ball)
            let cut = item("친구 끊기…", #selector(unfriend(_:)))
            cut.representedObject = f.friendId
            sub.addItem(cut)
            it.submenu = sub
            menu.addItem(it)
        }
        menu.addItem(.separator())
        menu.addItem(item("공유 끄기 (내 데이터 지우기)…", #selector(turnOff)))
    }

    /// Snowballs from friends in the list only; anything else is dropped quietly.
    static func knownSnowballs(_ ids: [String], in list: [Friend]) -> [Friend] {
        ids.compactMap { id in list.first { $0.friendId == id } }
    }

    /// Friends you can throw at right now (not within a minute of the last).
    var throwable: [Friend] {
        guard enabled, !deletePending, !dayOff else { return [] }
        return list.filter(canThrow)
    }

    func canThrow(_ f: Friend) -> Bool {
        guard let at = thrown[f.friendId] else { return true }
        return Date().timeIntervalSince(at) >= Tuning.snowballGap
    }

    func friend(id: String) -> Friend? { list.first { $0.friendId == id } }

    /// Throw a snowball to a friend. `done` gets nil when it went, or a line
    /// for Moongge to say (too soon, resting). Never repeats on its own.
    func throwSnowball(to id: String, done: @escaping (String?) -> Void) {
        guard let api, enabled, !dayOff, let f = friend(id: id) else { return }
        guard canThrow(f) else { done(Texts.snowballWait); return }
        thrown[id] = Date()          // the button rests for a minute right away
        refreshMenu()
        Task { @MainActor in
            do {
                try await api.throwSnowball(id)
                self.succeeded()
                done(nil)
            } catch FriendsError.limited {
                done(Texts.snowballWait)
            } catch FriendsError.rejected("not_friend") {
                self.message("잠깐만요", FriendsError.explain("not_friend"))
                self.pollIfDue(force: true)
            } catch FriendsError.unauthorized {
                self.handle(FriendsError.unauthorized)
            } catch {
                self.handle(error)
                done(Texts.snowballResting)
            }
            self.refreshMenu()
        }
    }

    /// Set by the app: what happens when a friend's "눈덩이 던지기" is picked.
    var onThrow: ((String) -> Void)?

    @objc private func throwFromMenu(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        onThrow?(id)
    }

    private func canCheer(_ f: Friend) -> Bool {
        guard let at = cheered[f.friendId] else { return true }
        return Date().timeIntervalSince(at) >= 3600
    }

    // MARK: Dialogs

    private func front() { NSApp.activate(ignoringOtherApps: true) }

    private func message(_ title: String, _ text: String = "") {
        front()
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }

    private func ask(_ title: String, _ text: String, placeholder: String, value: String = "", ok: String) -> String? {
        front()
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.placeholderString = placeholder
        field.stringValue = value
        a.accessoryView = field
        a.addButton(withTitle: ok)
        a.addButton(withTitle: "취소")
        a.window.initialFirstResponder = field
        return a.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
    }

    /// First time only: say what will be sent, get a nickname, then register.
    /// The token is kept as soon as the server gives it, so a refused name
    /// only means asking for another one (never registering this Mac twice).
    private func ensureOn(_ then: @escaping () -> Void) {
        guard let api else { return }
        if enabled { then(); return }
        front()
        let a = NSAlert()
        a.messageText = "친구 기능을 켤까요?"
        a.informativeText = """
        켜면 이것만 꼼디락 서버로 보내요:
        · 직접 정한 닉네임
        · 상태 네 가지(출근 · 일하는 중 · 퇴근 · 야근)
        · 오늘 눈사람 크기(0~3단계)

        정확한 시각, 화면, 창, 위치, 기기 이름, 맥 사용자 이름은 보내지 않아요.
        다만 상태가 바뀔 때 보내서, 친구는 내가 대략 언제 퇴근했는지 알 수 있어요.
        "공유 끄기"를 누르면 서버의 내 데이터가 한 번에 지워져요.
        """
        a.addButton(withTitle: "켜기")
        a.addButton(withTitle: "취소")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        guard var name = askNickname(current: "") else { return }
        Task { @MainActor in
            do {
                let r = try await api.register()
                api.token = r.token
                self.d.set(r.deviceId, forKey: Key.device)
                self.d.set(r.token, forKey: Key.token)
                for k in [Key.lastSent, Key.count, Key.inviteAt] { self.d.removeObject(forKey: k) }
                self.succeeded()
            } catch {
                api.token = self.d.string(forKey: Key.token)
                // 429 here is everyone's sign-up limit, not this Mac: same as resting
                if case .limited? = error as? FriendsError { self.failed(FriendsError.busy) } else { self.failed(error) }
                return
            }
            while true {
                do {
                    try await api.setNickname(name)
                    self.d.set(name, forKey: Key.nickname)
                    break
                } catch FriendsError.rejected(let why) {
                    self.message("이 닉네임은 쓸 수 없어요", FriendsError.explain(why))
                    guard let again = self.askNickname(current: name) else { break }   // no name: "이름 없는 뭉게"
                    name = again
                } catch {
                    self.handle(error)   // server trouble: the name can be set later in the menu
                    break
                }
            }
            self.start()
            then()
        }
    }

    private func askNickname(current: String) -> String? {
        var value = current
        while true {
            guard let raw = ask("닉네임", "친구에게 보일 이름이에요. 1~10자, 숫자 6개까지, 링크·@ 모양은 안 돼요.",
                                placeholder: "예: 눈송이", value: value, ok: "확인") else { return nil }
            if let p = NicknameFilter.problem(raw) {
                message("이 닉네임은 쓸 수 없어요", p)
                value = raw
                continue
            }
            return NicknameFilter.clean(raw)
        }
    }

    private func failed(_ error: Error) {
        switch error as? FriendsError {
        case .busy?:
            // the user pressed something: one short line, and the menu says resting too
            handle(error)
            message("잠깐 쉬는 중이에요, 나중에 다시 해 주세요")
        case .rejected(let why)?:
            message("잠깐만요", FriendsError.explain(why))
        case .limited?:
            message("잠깐만요", "너무 자주 눌렀어요. 조금 뒤에 다시 해 주세요.")
        default:
            handle(error)
        }
    }

    @objc private func invite() {
        ensureOn { [weak self] in
            guard let self, let api = self.api else { return }
            Task { @MainActor in
                do {
                    let (code, minutes) = try await api.createInvite()
                    self.succeeded()
                    self.showCode(code, minutes: minutes)
                } catch FriendsError.limited {
                    self.message("잠깐만요", FriendsError.explain("invite_limited"))
                } catch { self.failed(error) }
            }
        }
    }

    private func showCode(_ code: String, minutes: Int) {
        front()
        let a = NSAlert()
        a.messageText = "초대 코드"
        let hours = max(1, minutes / 60)
        a.informativeText = "친구에게 이 코드를 알려 주세요. 친구가 \"코드 넣기\"에 넣으면 서로 친구가 돼요.\n\(hours)시간 안에 한 번만 쓸 수 있어요."
        let field = NSTextField(labelWithString: code)
        field.font = NSFont.monospacedSystemFont(ofSize: 18, weight: .semibold)
        field.isSelectable = true
        a.accessoryView = field
        a.addButton(withTitle: "복사")
        a.addButton(withTitle: "닫기")
        if a.runModal() == .alertFirstButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(code, forType: .string)
        }
    }

    @objc private func enterCode() {
        ensureOn { [weak self] in
            guard let self, let api = self.api else { return }
            guard let raw = self.ask("코드 넣기", "친구에게 받은 초대 코드를 넣어 주세요.", placeholder: "MOON-XXXX-XXXX-XXXX", ok: "친구 되기") else { return }
            let code = raw.uppercased().filter { $0.isLetter || $0.isNumber || $0 == "-" }
            guard !code.isEmpty else { return }
            if max(self.list.count, self.loaded ? 0 : self.savedCount) >= FriendsConfig.maxFriends {
                self.message("친구는 \(FriendsConfig.maxFriends)명까지예요")
                return
            }
            Task { @MainActor in
                do {
                    let f = try await api.accept(code)
                    self.succeeded()
                    self.message("친구가 됐어요", f.map { "\($0.shownName)의 뭉게가 친구 목록에 보여요." } ?? "")
                    self.pollIfDue(force: true)
                } catch { self.failed(error) }
            }
        }
    }

    @objc private func rename() {
        guard let api, let name = askNickname(current: nickname), name != nickname else { return }
        Task { @MainActor in
            do {
                try await api.setNickname(name)
                self.succeeded()
                self.d.set(name, forKey: Key.nickname)
                self.refreshMenu()
            } catch { self.failed(error) }
        }
    }

    @objc private func sendCheer(_ sender: NSMenuItem) {
        guard let api, let id = sender.representedObject as? String else { return }
        Task { @MainActor in
            do {
                try await api.cheer(id)
                self.succeeded()
                self.cheered[id] = Date()
                self.refreshMenu()
            } catch FriendsError.limited {
                // already cheered this friend within the hour (e.g. before a relaunch)
                self.cheered[id] = Date()
                self.refreshMenu()
                self.message("잠깐만요", FriendsError.explain("cheer_limited"))
            } catch FriendsError.rejected("not_friend") {
                self.message("잠깐만요", FriendsError.explain("not_friend"))
                self.pollIfDue(force: true)
            } catch { self.failed(error) }
        }
    }

    @objc private func unfriend(_ sender: NSMenuItem) {
        guard let api, let id = sender.representedObject as? String, let f = list.first(where: { $0.friendId == id }) else { return }
        front()
        let a = NSAlert()
        a.messageText = "\(f.shownName)와(과) 친구를 끊을까요?"
        a.informativeText = "양쪽 목록에서 모두 사라져요."
        a.addButton(withTitle: "끊기")
        a.addButton(withTitle: "취소")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        Task { @MainActor in
            do {
                try await api.unfriend(id)
                self.succeeded()
            } catch FriendsError.rejected("not_friend") {
                // already gone on the server: just drop it here too
            } catch { self.failed(error); return }
            self.list.removeAll { $0.friendId == id }
            self.d.set(self.list.count, forKey: Key.count)
            self.refreshMenu()
        }
    }

    @objc private func turnOff() {
        guard let api else { return }
        front()
        let a = NSAlert()
        a.messageText = "공유를 끌까요?"
        a.informativeText = "서버에 있는 내 닉네임, 상태, 친구 관계, 받은 응원이 모두 지워지고, 이 맥은 더 이상 인터넷을 쓰지 않아요.\n서버가 쉬는 중이면 다시 시도하고, 끝내 안 되면 30일 뒤 서버에서 저절로 지워져요."
        a.addButton(withTitle: "끄고 지우기")
        a.addButton(withTitle: "취소")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        Task { @MainActor in
            do {
                try await api.deleteMe()
                self.forget()
                self.refreshMenu()
                self.message("공유를 껐어요", "서버의 내 데이터를 지웠어요.")
            } catch FriendsError.unauthorized {
                self.forget()
                self.refreshMenu()
                self.message("공유를 껐어요", "서버에 남은 내 데이터가 없어요.")
            } catch {
                // keep trying quietly at each check until the server takes it
                self.d.set(true, forKey: Key.deletePending)
                self.handle(error)
            }
        }
    }
}
