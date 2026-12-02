import Foundation

/// Builds any Hangul syllable as an 11x14 pixel glyph from its letters
/// (initial, vowel, final), each drawn as a few straight strokes in a box.
/// Ours entirely: no outside font. Hand-drawn glyphs in PixelFont win when
/// they exist; this covers everything else (titles, nicknames, new lines).
enum HangulComposer {
    private typealias Box = (x: Int, y: Int, w: Int, h: Int)
    private typealias Seg = (Double, Double, Double, Double)

    private static var cache: [Character: [String]] = [:]

    private static let initials: [Character] = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
    private static let vowels: [Character] = Array("ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ")
    private static let finals: [String] = ["", "ㄱ", "ㄲ", "ㄱㅅ", "ㄴ", "ㄴㅈ", "ㄴㅎ", "ㄷ", "ㄹ", "ㄹㄱ", "ㄹㅁ", "ㄹㅂ",
                                           "ㄹㅅ", "ㄹㅌ", "ㄹㅍ", "ㄹㅎ", "ㅁ", "ㅂ", "ㅂㅅ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅊ",
                                           "ㅋ", "ㅌ", "ㅍ", "ㅎ"]
    private static let doubles: [Character: Character] = ["ㄲ": "ㄱ", "ㄸ": "ㄷ", "ㅃ": "ㅂ", "ㅆ": "ㅅ", "ㅉ": "ㅈ"]

    static func glyph(_ ch: Character) -> [String]? {
        if let g = cache[ch] { return g }
        guard let v = ch.unicodeScalars.first?.value, v >= 0xAC00, v <= 0xD7A3 else { return nil }
        let code = Int(v - 0xAC00)
        let cho = initials[code / 588]
        let jung = vowels[(code % 588) / 28]
        let jong = finals[code % 28]
        var grid = Array(repeating: Array(repeating: false, count: 11), count: 14)

        let vertical: Set<Character> = ["ㅏ", "ㅐ", "ㅑ", "ㅒ", "ㅓ", "ㅔ", "ㅕ", "ㅖ", "ㅣ"]
        let horizontal: Set<Character> = ["ㅗ", "ㅛ", "ㅜ", "ㅠ", "ㅡ"]
        let compound: [Character: (Character, Character)] = [
            "ㅘ": ("ㅗ", "ㅏ"), "ㅙ": ("ㅗ", "ㅐ"), "ㅚ": ("ㅗ", "ㅣ"),
            "ㅝ": ("ㅜ", "ㅓ"), "ㅞ": ("ㅜ", "ㅔ"), "ㅟ": ("ㅜ", "ㅣ"), "ㅢ": ("ㅡ", "ㅣ"),
        ]
        let hasFinal = !jong.isEmpty
        let fBox: Box = (1, 9, 9, 5)

        if vertical.contains(jung) {
            consonant(cho, hasFinal ? (0, 0, 6, 7) : (0, 3, 6, 8), &grid)
            vowel(jung, hasFinal ? (7, 0, 4, 8) : (7, 0, 4, 14), &grid)
        } else if horizontal.contains(jung) {
            consonant(cho, hasFinal ? (1, 0, 9, 5) : (1, 1, 9, 7), &grid)
            vowel(jung, hasFinal ? (0, 6, 11, 2) : (0, 9, 11, 4), &grid)
        } else if let (h, vv) = compound[jung] {
            consonant(cho, hasFinal ? (0, 0, 6, 5) : (0, 0, 6, 6), &grid)
            vowel(h, hasFinal ? (0, 6, 8, 2) : (0, 7, 8, 3), &grid)
            vowel(vv, hasFinal ? (8, 0, 3, 8) : (8, 0, 3, 12), &grid)
        }
        if hasFinal {
            let parts = Array(jong)
            if parts.count == 2 {
                consonant(parts[0], (fBox.x, fBox.y, 4, fBox.h), &grid)
                consonant(parts[1], (fBox.x + 5, fBox.y, 4, fBox.h), &grid)
            } else {
                consonant(parts[0], fBox, &grid)
            }
        }
        let rows = grid.map { String($0.map { $0 ? "#" : "." }) }
        cache[ch] = rows
        return rows
    }

    // MARK: - Strokes

    private static func consonant(_ c: Character, _ b: Box, _ g: inout [[Bool]]) {
        if let single = doubles[c] {
            // Each half needs 3 columns or ㅂ and ㅅ turn into blobs (ㅃ, ㅆ in
            // a 6-wide box). Then the halves touch instead of keeping a gap.
            var half = (b.w - 1) / 2
            if half < 3 && b.w >= 6 { half = 3 }
            consonant(single, (b.x, b.y, half, b.h), &g)
            consonant(single, (b.x + b.w - half, b.y, half, b.h), &g)
            return
        }
        let segs: [Seg]
        switch c {
        case "ㄱ": segs = [(0, 0, 1, 0), (1, 0, 1, 1)]
        case "ㄴ": segs = [(0, 0, 0, 1), (0, 1, 1, 1)]
        case "ㄷ": segs = [(1, 0, 0, 0), (0, 0, 0, 1), (0, 1, 1, 1)]
        case "ㄹ": segs = [(0, 0, 1, 0), (1, 0, 1, 0.5), (1, 0.5, 0, 0.5), (0, 0.5, 0, 1), (0, 1, 1, 1)]
        case "ㅁ": segs = [(0, 0, 1, 0), (1, 0, 1, 1), (1, 1, 0, 1), (0, 1, 0, 0)]
        case "ㅂ": segs = [(0, 0, 0, 1), (1, 0, 1, 1), (0, 0.5, 1, 0.5), (0, 1, 1, 1)]
        case "ㅅ": segs = [(0.5, 0, 0, 1), (0.5, 0, 1, 1)]
        case "ㅈ": segs = [(0, 0, 1, 0), (0.5, 0, 0, 1), (0.5, 0, 1, 1)]
        case "ㅊ": segs = [(0.5, 0, 0.5, 0), (0, 0.3, 1, 0.3), (0.5, 0.3, 0, 1), (0.5, 0.3, 1, 1)]
        case "ㅋ": segs = [(0, 0, 1, 0), (1, 0, 1, 1), (0, 0.5, 1, 0.5)]
        case "ㅌ": segs = [(1, 0, 0, 0), (0, 0, 0, 1), (0, 1, 1, 1), (0, 0.5, 1, 0.5)]
        case "ㅍ": segs = [(0, 0, 1, 0), (0, 1, 1, 1), (0.3, 0, 0.3, 1), (0.7, 0, 0.7, 1)]
        case "ㅇ":
            ring(b, &g)
            return
        case "ㅎ" where b.h <= 5 && b.w >= 7:
            // a final ㅎ has only 5 rows: small cap, wide bar, small ring, so
            // it reads as ㅎ and not a blob (쌓, 놓, 좋)
            let cx = b.x + b.w / 2
            put(cx, b.y, &g)
            for x in (b.x + 1)...(b.x + b.w - 2) { put(x, b.y + 1, &g) }
            ring((cx - 2, b.y + 2, 5, 3), &g)
            return
        case "ㅎ":
            line((0.3, 0, 0.7, 0), b, &g)
            line((0, 0.3, 1, 0.3), b, &g)
            let top = b.y + Int((Double(b.h - 1) * 0.5).rounded(.up))
            ring((b.x + 1, top, max(3, b.w - 2), max(2, b.y + b.h - top)), &g)
            return
        default:
            segs = []
        }
        for s in segs { line(s, b, &g) }
    }

    private static func vowel(_ v: Character, _ b: Box, _ g: inout [[Bool]]) {
        // vertical boxes are 3-4 wide: pick columns, not fractions
        let narrow = b.w <= 4
        let a = narrow ? (b.w == 4 ? 1.0 / 3 : 0.0) : 0.5   // main stem
        let segs: [Seg]
        switch v {
        case "ㅏ": segs = [(a, 0, a, 1), (a, 0.45, 1, 0.45)]
        case "ㅑ": segs = [(a, 0, a, 1), (a, 0.3, 1, 0.3), (a, 0.6, 1, 0.6)]
        case "ㅐ": segs = [(0, 0, 0, 1), (0, 0.45, 0.34, 0.45), (1, 0, 1, 1)]
        case "ㅒ": segs = [(0, 0, 0, 1), (0, 0.3, 0.34, 0.3), (0, 0.6, 0.34, 0.6), (1, 0, 1, 1)]
        case "ㅓ": segs = [(b.w == 4 ? 2.0 / 3 : 1, 0, b.w == 4 ? 2.0 / 3 : 1, 1), (0, 0.45, b.w == 4 ? 2.0 / 3 : 1, 0.45)]
        case "ㅕ": segs = [(2.0 / 3, 0, 2.0 / 3, 1), (0, 0.3, 2.0 / 3, 0.3), (0, 0.6, 2.0 / 3, 0.6)]
        case "ㅔ": segs = [(0, 0.45, 0.34, 0.45), (0.34, 0, 0.34, 1), (1, 0, 1, 1)]
        case "ㅖ": segs = [(0, 0.3, 0.34, 0.3), (0, 0.6, 0.34, 0.6), (0.34, 0, 0.34, 1), (1, 0, 1, 1)]
        case "ㅣ": segs = [(narrow ? 0.5 : 0.5, 0, narrow ? 0.5 : 0.5, 1)]
        case "ㅗ": segs = [(0.5, 0, 0.5, 1), (0, 1, 1, 1)]
        case "ㅛ": segs = [(0.3, 0, 0.3, 1), (0.7, 0, 0.7, 1), (0, 1, 1, 1)]
        case "ㅜ": segs = [(0, 0, 1, 0), (0.5, 0, 0.5, 1)]
        case "ㅠ": segs = [(0, 0, 1, 0), (0.3, 0, 0.3, 1), (0.7, 0, 0.7, 1)]
        case "ㅡ": segs = [(0, 0.5, 1, 0.5)]
        default: segs = []
        }
        for s in segs { line(s, b, &g) }
    }

    private static func put(_ x: Int, _ y: Int, _ g: inout [[Bool]]) {
        guard y >= 0, y < g.count, x >= 0, x < g[0].count else { return }
        g[y][x] = true
    }

    private static func line(_ s: Seg, _ b: Box, _ g: inout [[Bool]]) {
        var x0 = b.x + Int((s.0 * Double(b.w - 1)).rounded())
        var y0 = b.y + Int((s.1 * Double(b.h - 1)).rounded())
        let x1 = b.x + Int((s.2 * Double(b.w - 1)).rounded())
        let y1 = b.y + Int((s.3 * Double(b.h - 1)).rounded())
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var err = dx + dy
        while true {
            put(x0, y0, &g)
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x0 += sx }
            if e2 <= dx { err += dx; y0 += sy }
        }
    }

    /// A rounded ring filling the box (ㅇ): straight sides, cut corners.
    private static func ring(_ b: Box, _ g: inout [[Bool]]) {
        let x0 = b.x, x1 = b.x + b.w - 1, y0 = b.y, y1 = b.y + b.h - 1
        if b.w < 3 || b.h < 3 {
            for y in y0...y1 { for x in x0...x1 { put(x, y, &g) } }
            return
        }
        for x in (x0 + 1)...(x1 - 1) { put(x, y0, &g); put(x, y1, &g) }
        for y in (y0 + 1)...(y1 - 1) { put(x0, y, &g); put(x1, y, &g) }
    }
}
