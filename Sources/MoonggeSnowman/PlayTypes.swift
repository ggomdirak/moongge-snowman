import CoreGraphics
import Foundation

// Shared types for v1.1 "놀기" features. Kept small and stable so the
// pieces (play world, made-snowman art, window tops, wallpapers) can be
// written apart and joined. Units: art pixels, y-up.

/// How a snowman *you made* is dressed. Separate from the off-work
/// snowman's `Decor` (that one is saved in settings and unchanged).
/// Every time two balls join, one item gets added (`addOne`).
struct MadeDecor: Equatable {
    enum Hat: Int, CaseIterable { case none, beanie, bucket, ribbon, santa, earmuffs, topHat }
    enum Scarf: Int, CaseIterable { case none, pink, sky, navy, stripe }
    enum Face: Int, CaseIterable { case basic, smile, sleepy, surprised, wink, grin }
    enum Arms: Int, CaseIterable { case none, twig }
    enum Gloves: Int, CaseIterable { case none, pink, sky, navy }
    enum Buttons: Int, CaseIterable { case none, navy, pink, sky }

    var hat: Hat = .none
    var scarf: Scarf = .none
    var face: Face = .basic
    var arms: Arms = .none
    var gloves: Gloves = .none
    var buttons: Buttons = .none

    /// Which kinds of item there are (for menus and `addOne`).
    enum Kind: Int, CaseIterable { case hat, scarf, face, arms, gloves, buttons }

    /// Add one item of a kind not worn yet (random). Face counts as worn
    /// when it is not `.basic`. Gloves need arms, so arms come first.
    mutating func addOne<R: RandomNumberGenerator>(using rng: inout R) {
        var open: [Kind] = []
        if hat == .none { open.append(.hat) }
        if scarf == .none { open.append(.scarf) }
        if face == .basic { open.append(.face) }
        if arms == .none { open.append(.arms) }
        if arms != .none && gloves == .none { open.append(.gloves) }
        if buttons == .none { open.append(.buttons) }
        guard let k = open.randomElement(using: &rng) else { return }
        set(k, randomNonNone: &rng)
    }

    /// Everything new at random ("아무거나 꾸며 줘").
    static func random<R: RandomNumberGenerator>(using rng: inout R) -> MadeDecor {
        var d = MadeDecor()
        d.hat = Hat.allCases.randomElement(using: &rng) ?? .none
        d.scarf = Scarf.allCases.randomElement(using: &rng) ?? .none
        d.face = Face.allCases.randomElement(using: &rng) ?? .basic
        d.arms = Bool.random(using: &rng) ? .twig : .none
        d.gloves = d.arms == .none ? .none : (Gloves.allCases.randomElement(using: &rng) ?? .none)
        d.buttons = Buttons.allCases.randomElement(using: &rng) ?? .none
        return d
    }

    mutating func set<R: RandomNumberGenerator>(_ k: Kind, randomNonNone rng: inout R) {
        switch k {
        case .hat: hat = Hat.allCases.dropFirst().randomElement(using: &rng) ?? .beanie
        case .scarf: scarf = Scarf.allCases.dropFirst().randomElement(using: &rng) ?? .pink
        case .face: face = Face.allCases.dropFirst().randomElement(using: &rng) ?? .smile
        case .arms: arms = .twig
        case .gloves: gloves = Gloves.allCases.dropFirst().randomElement(using: &rng) ?? .pink
        case .buttons: buttons = Buttons.allCases.dropFirst().randomElement(using: &rng) ?? .navy
        }
    }

    /// Index of the current choice for a kind (menus show a check mark).
    func index(_ k: Kind) -> Int {
        switch k {
        case .hat: hat.rawValue
        case .scarf: scarf.rawValue
        case .face: face.rawValue
        case .arms: arms.rawValue
        case .gloves: gloves.rawValue
        case .buttons: buttons.rawValue
        }
    }

    mutating func pick(_ k: Kind, _ i: Int) {
        switch k {
        case .hat: hat = Hat(rawValue: i) ?? .none
        case .scarf: scarf = Scarf(rawValue: i) ?? .none
        case .face: face = Face(rawValue: i) ?? .basic
        case .arms: arms = Arms(rawValue: i) ?? .none; if arms == .none { gloves = .none }
        case .gloves: gloves = Gloves(rawValue: i) ?? .none; if gloves != .none { arms = .twig }
        case .buttons: buttons = Buttons(rawValue: i) ?? .none
        }
    }
}

/// One frame of a made snowman's body language (filled in by the play
/// world, drawn by `Painter.madeSnowman`).
struct MadePose: Equatable {
    /// 0 or 1: breathing. 1 = the body is one pixel lower and wider (squash).
    var breath = 0
    var blink = false
    /// Eyes look -1 left, 0 ahead, 1 right (looking around).
    var look = 0
    /// Right arm raised for waving: nil = down, 0...1 = wave phase.
    var wave: Double?
    /// Throwing: the right arm swings forward (0...1), nil = not throwing.
    var throwArm: Double?
    /// Talking: mouth open.
    var mouthOpen = false
    /// Dance: head and top balls sway this many pixels (-1, 0, 1).
    var sway = 0
    /// Faces left (mirrors arms that are posed). Eyes still use `look`.
    var facingLeft = false
}

/// A horizontal surface something can stand on (the floor, a window top).
/// Art px, y-up. `x0 ..< x1`, standing height `y`.
struct Surface: Equatable {
    var id: Int
    var x0: Double
    var x1: Double
    var y: Double
}

/// Friends' snowballs that arrived while hidden (부장님 온다): the newest
/// `Tuning.heldSnowballsMax` are kept, only today's are shown on return.
struct HeldSnowballs {
    private(set) var items: [(name: String, id: String, day: String)] = []

    mutating func add(name: String, id: String, day: String) {
        items.append((name, id, day))
        if items.count > Tuning.heldSnowballsMax { items.removeFirst(items.count - Tuning.heldSnowballsMax) }
    }

    /// Today's kept snowballs, oldest first; the list is empty after.
    mutating func take(day: String) -> [(name: String, id: String)] {
        defer { items = [] }
        return items.filter { $0.day == day }.map { ($0.name, $0.id) }
    }
}
