import Foundation

/// How Moongge and the snowmen feel through the day (drawn in SnowScene).
enum DayMood: Equatable {
    /// Before work and the first minutes after the start time: dozing.
    case sleepy
    /// During work: pretends to work hard on a tiny laptop.
    case working
    /// Off-work just came: V sign and hops.
    case cheer
    /// Off-work, calm (after the cheer, before overtime starts).
    case calm
    /// Still on after off-work: gets crosser, 1...3.
    case angry(Int)
    /// Not a work day: no countdown, no off-work snowman, light snow.
    case holiday
}

/// The day's rules in one place, without any window (so they can be checked).
enum DayRules {
    /// Calendar weekday numbers: 1 = Sunday ... 7 = Saturday.
    static func isWorkDay(_ date: Date, workDays: Set<Int>) -> Bool {
        workDays.contains(Calendar.current.component(.weekday, from: date))
    }

    static func mood(now: Date, workStart: Date, offWork: Date, offWorkAt: Date?, workDay: Bool,
                     overtimeEvery: Double) -> DayMood {
        guard workDay else { return .holiday }
        if let o = offWorkAt ?? (now >= offWork ? offWork : nil) {
            let since = now.timeIntervalSince(o)
            if since < Tuning.cheerSeconds { return .cheer }
            let level = Int(since / max(1, overtimeEvery))
            return level > 0 ? .angry(min(3, level)) : .calm
        }
        if now < workStart.addingTimeInterval(Tuning.sleepyAfterStart) { return .sleepy }
        return .working
    }

    /// The countdown line: "퇴근까지 3시간 18분", or in the big countdown's
    /// window only minutes ("퇴근까지 89분").
    static func countdownText(left: Int, big: Bool) -> String {
        big && left <= Tuning.bigCountdownSeconds ? Texts.countdownMinutes(left) : Texts.countdown(left)
    }

    /// The countdown stays up (not only on hover) from this many seconds before off-work.
    static func pinnedFrom(big: Bool) -> Int { big ? Tuning.bigCountdownSeconds : Tuning.countdownPinnedSeconds }
}
