import CoreGraphics

/// Moongge (the ggomdirak mascot) as a pixel grid. Ratio 2: almost square,
/// 18 cells wide, 15 body rows and 3 leg rows. High bump on the right, low
/// step on the left, square eyes, pink cheeks, two short legs. No arms.
struct MoonggeShape {
    enum Cell { case empty, body, eye, cheek }

    let w: Int
    let bodyH: Int
    let legH: Int
    /// Rows from top to bottom.
    let body: [[Cell]]
    let legCols: [(Int, Int)]
    let eyeRow: Int
    let cheekRow: Int
    let cheekCols: (Int, Int)

    var height: Int { bodyH + legH }

    /// bands: (fromRow, toRow, fromCol, toCol), top to bottom.
    static func make(
        w: Int, bodyH: Int, legH: Int,
        bands: [(Int, Int, Int, Int)],
        eyes: (lx: Int, rx: Int, y: Int),
        cheek: (lx: Int, rx: Int, y: Int),
        legs: [(Int, Int)]
    ) -> MoonggeShape {
        var rows = Array(repeating: Array(repeating: Cell.empty, count: w), count: bodyH)
        for (y0, y1, x0, x1) in bands {
            for y in y0...y1 { for x in x0...x1 { rows[y][x] = .body } }
        }
        for y in [eyes.y, eyes.y + 1] {
            for x in [eyes.lx, eyes.lx + 1, eyes.rx, eyes.rx + 1] { rows[y][x] = .eye }
        }
        for x in [cheek.lx, cheek.lx + 1, cheek.rx, cheek.rx + 1] { rows[cheek.y][x] = .cheek }
        return MoonggeShape(w: w, bodyH: bodyH, legH: legH, body: rows, legCols: legs, eyeRow: eyes.y,
                            cheekRow: cheek.y, cheekCols: (cheek.lx, cheek.rx))
    }

    /// Ratio 2 ("square"), the one the owner picked.
    static let square = make(
        w: 18, bodyH: 15, legH: 3,
        bands: [
            (0, 1, 9, 14),
            (2, 4, 3, 14),
            (5, 6, 1, 16),
            (7, 12, 0, 17),
            (13, 14, 1, 16),
        ],
        eyes: (5, 11, 8),
        cheek: (3, 13, 11),
        legs: [(5, 6), (11, 12)]
    )
}

/// Fills art-pixel rectangles. Coordinates are y-up (CoreGraphics default).
struct Painter {
    let ctx: CGContext

    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: CGColor) {
        guard w > 0, h > 0 else { return }
        ctx.setFillColor(c)
        ctx.fill(CGRect(x: x, y: y, width: w, height: h))
    }

    func dot(_ x: Int, _ y: Int, _ c: CGColor) { rect(x, y, 1, 1, c) }

    /// Draw Moongge with its feet on `bottom` and its left edge at `left`.
    func moongge(
        left: Int, bottom: Int,
        shape: MoonggeShape = .square,
        flip: Bool = false,
        blink: Bool = false,
        sleeping: Bool = false,
        blush: Bool = false,
        colors: MoonggeColors = MoonggeColors()
    ) {
        let W = shape.w
        let bodyBottom = bottom + shape.legH
        func col(_ x: Int) -> Int { flip ? W - 1 - x : x }
        func rowY(_ r: Int) -> Int { bodyBottom + (shape.bodyH - 1 - r) }

        if let o = colors.outline {
            for (a, b) in shape.legCols {
                let x0 = flip ? W - 1 - b : a
                rect(left + x0 - 1, bottom - 1, b - a + 3, shape.legH + 2, o)
            }
            for r in 0..<shape.bodyH {
                for x in 0..<W where shape.body[r][x] != .empty {
                    rect(left + col(x) - 1, rowY(r) - 1, 3, 3, o)
                }
            }
        }
        for (a, b) in shape.legCols {
            let x0 = flip ? W - 1 - b : a
            rect(left + x0, bottom, b - a + 1, shape.legH, colors.leg)
        }
        for r in 0..<shape.bodyH {
            for x in 0..<W {
                var cell = shape.body[r][x]
                if cell == .empty { continue }
                if cell == .eye && (blink || sleeping) && r == shape.eyeRow { cell = .body }
                let c: CGColor
                switch cell {
                case .eye: c = colors.eye
                case .cheek: c = colors.cheek
                default: c = colors.body
                }
                dot(left + col(x), rowY(r), c)
            }
        }
        if blush {
            // cheeks spread wide when Moongge is poked
            for cx in [shape.cheekCols.0, shape.cheekCols.1] {
                for x in (cx - 1)...(cx + 2) {
                    for r in (shape.cheekRow - 1)...shape.cheekRow where shape.body[r][x] != .empty && shape.body[r][x] != .eye {
                        dot(left + col(x), rowY(r), colors.cheek)
                    }
                }
            }
        }
    }
}
