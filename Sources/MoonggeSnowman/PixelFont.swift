import CoreGraphics
import Foundation

/// Pixel letters, all ours (no outside font): Hangul syllables are built
/// from their letters by HangulComposer (11x14); digits, a few capitals and
/// marks are hand-drawn (`inline` 5x9 in a line, `digits` 3x5 for clocks).
enum PixelFont {
    /// Line height in pixels.
    static let size = 14
    static let advance = 12
    static let spaceAdvance = 4

    /// Digits, a few capitals and marks for use inside a line of Hangul (1px strokes, 9 rows).
    static let inline: [Character: [String]] = [
        "0": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
        "3": [".###.", "#...#", "....#", "....#", "..##.", "....#", "....#", "#...#", ".###."],
        "4": ["...#.", "..##.", ".#.#.", "#..#.", "#..#.", "#####", "...#.", "...#.", "...#."],
        "5": ["#####", "#....", "#....", "####.", "....#", "....#", "....#", "#...#", ".###."],
        "6": [".###.", "#....", "#....", "####.", "#...#", "#...#", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "....#", "...#.", "...#.", "..#..", "..#..", "..#..", "..#.."],
        "8": [".###.", "#...#", "#...#", "#...#", ".###.", "#...#", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", "#...#", ".####", "....#", "....#", "....#", ".###."],
        "#": [".....", ".#.#.", ".#.#.", "#####", ".#.#.", "#####", ".#.#.", ".#.#.", "....."],
        "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#....", "#....", "#...."],
        "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#....", "#....", "#####"],
        "A": [".###.", "#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#", "#...#"],
        "Y": ["#...#", "#...#", ".#.#.", ".#.#.", "..#..", "..#..", "..#..", "..#..", "..#.."],
        "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "#...#", "#...#", "####."],
        "!": ["#", "#", "#", "#", "#", "#", ".", ".", "#"],
        "?": [".###.", "#...#", "....#", "...#.", "..#..", "..#..", ".....", ".....", "..#.."],
        ".": [".", ".", ".", ".", ".", ".", ".", ".", "#"],
        ",": ["..", "..", "..", "..", "..", "..", "..", ".#", "#."],
        "·": [".", ".", ".", ".", "#", ".", ".", ".", "."],
        "~": [".....", ".....", ".....", ".#...", "#.#.#", "...#.", ".....", ".....", "....."],
        ":": [".", ".", "#", ".", ".", ".", "#", ".", "."],
        "(": ["..#", ".#.", "#..", "#..", "#..", "#..", "#..", ".#.", "..#"],
        ")": ["#..", ".#.", "..#", "..#", "..#", "..#", "..#", ".#.", "#.."],
        "…": [".....", ".....", ".....", ".....", ".....", ".....", ".....", ".....", "#.#.#"],
        "›": ["...", "...", "#..", ".#.", "..#", ".#.", "#..", "...", "..."],
        "o": [".....", ".....", ".....", ".###.", "#...#", "#...#", "#...#", "#...#", ".###."],
        "p": [".....", ".....", ".....", "####.", "#...#", "#...#", "####.", "#....", "#...."],
        "t": [".....", ".#...", ".#...", "####.", ".#...", ".#...", ".#...", ".#..#", "..##."],
        "i": [".", "#", ".", "#", "#", "#", "#", "#", "#"],
        "n": [".....", ".....", ".....", "####.", "#...#", "#...#", "#...#", "#...#", "#...#"],
        "⌃": [".....", ".....", "..#..", ".#.#.", "#...#", ".....", ".....", ".....", "....."],
        "⌥": [".....", ".....", "##.##", "..#..", "..#..", "...#.", "...##", ".....", "....."],
        "⌘": [".......", "##...##", "#.#.#.#", ".#####.", "..#.#..", ".#####.", "#.#.#.#", "##...##", "......."],
    ]

    static let digits: [Character: [String]] = [
        "P": ["##.", "#.#", "##.", "#..", "#.."],
        "L": ["#..", "#..", "#..", "#..", "###"],
        "A": [".#.", "#.#", "###", "#.#", "#.#"],
        "Y": ["#.#", "#.#", ".#.", ".#.", ".#."],
        "#": [".#.#.", "#####", ".#.#.", "#####", ".#.#."],
        ".": [".", ".", ".", ".", "#"],
        "B": ["##.", "#.#", "##.", "#.#", "##."],
        "!": ["#", "#", "#", ".", "#"],
        "?": ["##.", "..#", ".#.", "...", ".#."],
        ",": [".", ".", ".", "#", "#"],
        "·": [".", ".", "#", ".", "."],
        "~": ["....", "....", ".#.#", "#.#.", "...."],
        "0": ["###", "#.#", "#.#", "#.#", "###"],
        "1": [".#.", "##.", ".#.", ".#.", "###"],
        "2": ["###", "..#", "###", "#..", "###"],
        "3": ["###", "..#", "###", "..#", "###"],
        "4": ["#.#", "#.#", "###", "..#", "..#"],
        "5": ["###", "#..", "###", "..#", "###"],
        "6": ["###", "#..", "###", "#.#", "###"],
        "7": ["###", "..#", "..#", ".#.", ".#."],
        "8": ["###", "#.#", "###", "#.#", "###"],
        "9": ["###", "#.#", "###", "..#", "###"],
        ":": [".", "#", ".", "#", "."],
    ]

    private static var fallbackCache: [Character: [String]] = [:]

    static func glyph(_ ch: Character) -> [String] {
        if let g = fallbackCache[ch] { return g }
        let g = renderFallback(ch)
        fallbackCache[ch] = g
        return g
    }

    /// Width in pixels of a line drawn with `draw`.
    static func width(_ text: String) -> Int {
        var w = 0
        for ch in text { w += charAdvance(ch) }
        return max(0, w - 1)
    }

    /// Digits, latin capitals and marks inside a Hangul line use `inline`.
    private static func isTiny(_ ch: Character) -> Bool { inline[ch] != nil }

    private static func charAdvance(_ ch: Character) -> Int {
        if ch == " " { return spaceAdvance }
        if isTiny(ch), let g = inline[ch] { return g[0].count + 1 }
        return advance
    }

    /// Draw `text` with its bottom-left corner at (x, y), y-up.
    static func draw(_ text: String, x: Int, y: Int, color: CGColor, in p: Painter) {
        var cx = x
        for ch in text {
            if ch == " " { cx += spaceAdvance; continue }
            if isTiny(ch), let g = inline[ch] {
                plot(g, x: cx, y: y + 2, scale: 1, color: color, in: p)
            } else {
                plot(glyph(ch), x: cx, y: y, scale: 1, color: color, in: p)
            }
            cx += charAdvance(ch)
        }
    }

    static func drawDigits(_ text: String, x: Int, y: Int, scale: Int, color: CGColor, in p: Painter) {
        var cx = x
        for ch in text {
            guard let g = digits[ch] else { continue }
            plot(g, x: cx, y: y, scale: scale, color: color, in: p)
            cx += (g[0].count + 1) * scale
        }
    }

    static func digitsWidth(_ text: String, scale: Int) -> Int {
        var w = 0
        for ch in text { w += ((digits[ch]?[0].count ?? 0) + 1) * scale }
        return max(0, w - scale)
    }

    private static func plot(_ g: [String], x: Int, y: Int, scale: Int, color: CGColor, in p: Painter) {
        let h = g.count
        for (r, row) in g.enumerated() {
            for (c, ch) in row.enumerated() where ch == "#" {
                p.rect(x + c * scale, y + (h - 1 - r) * scale, scale, scale, color)
            }
        }
    }

    private static func renderFallback(_ ch: Character) -> [String] {
        HangulComposer.glyph(ch) ?? Array(repeating: String(repeating: ".", count: size), count: size)
    }
}
