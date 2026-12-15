import AppKit

enum PetExpression: String, CaseIterable {
    case neutral = "自然", happy = "开心", content = "享受", surprised = "惊讶"
    case nervous = "紧张", effort = "用力", focused = "专注", sad = "委屈"
    case angry = "生气", dizzy = "晕眩", sleepy = "困倦", sleeping = "熟睡"

    var tracksGaze: Bool {
        switch self {
        case .neutral, .surprised, .focused, .nervous: return true
        default: return false
        }
    }

    // Patterns run top to bottom. The right eye mirrors the left.
    var features: (eye: [String], mouth: [String]) {
        switch self {
        case .neutral: return ([], [])
        case .happy: return ([".##.", "#..#"], ["#####", "#...#", ".###."])
        case .content: return (["#..#", ".##."], ["#.#.#", ".#.#."])
        case .surprised: return ([".##.", "#..#", "#..#", ".##."], [".##.", "#..#", ".##."])
        case .nervous: return ([".##", ".##", "#.."], [".#.#.", "#.#.#"])
        case .effort: return (["##..", "..##", "##.."], [".###.", "#...#"])
        case .focused: return (["##..", "..##", "..##"], ["####"])
        case .sad: return (["..##", "##..", ".#.."], [".##.", "#..#"])
        case .angry: return (["##..", "..##", ".###"], [".###.", "#####"])
        case .dizzy: return (["#..#", ".##.", "#..#"], ["####", "#..#", "####"])
        case .sleepy: return (["####", ".##."], [".##.", "#..#", ".##."])
        case .sleeping: return (["####"], ["#..#", ".##."])
        }
    }
}

/// Locate features on the final pixel grid so each body size uses its own anchors.
struct FaceRig {
    private struct Point: Equatable {
        let x: Int
        let y: Int
    }

    private let eyePixels: [(Point, Character)]
    private let original: [String]
    private let base: [[Character]]
    private let blinkBase: [[Character]]
    private let left: Point
    private let right: Point
    private let mouth: Point
    private let eyeInk: Character
    private let mouthInk: Character
    private let wideSmile: Bool

    init?(rows: [String], palette: [Character: NSColor]) {
        let grid = rows.map(Array.init)
        guard let width = grid.first?.count, width > 0, grid.allSatisfy({ $0.count == width }) else { return nil }
        var markers: [Character: [Point]] = [:]
        for (y, row) in grid.enumerated() {
            for (x, pixel) in row.enumerated() {
                switch pixel {
                case "E", "e", "m", "_":
                    markers[pixel, default: []].append(Point(x: x, y: y))
                default: break
                }
            }
        }
        func center(_ pixels: [Point]) -> Point {
            let xs = pixels.map(\.x), ys = pixels.map(\.y)
            return Point(x: (xs.min()! + xs.max()!) / 2, y: (ys.min()! + ys.max()!) / 2)
        }
        guard let eyes = markers["E"] ?? markers["e"] else { return nil }
        let split = SpritePose.eyeSplitColumn(eyes.map(\.x), width: width)
        var lhs = eyes.filter { $0.x < split }
        var rhs = eyes.filter { $0.x >= split }
        let cursor = markers["_"] ?? []
        // Terminal faces use a prompt glyph opposite a single block eye.
        if rhs.isEmpty, !cursor.isEmpty, !lhs.isEmpty {
            rhs = lhs
            let block = center(rhs)
            let middle = center(cursor).x
            lhs = []
            for y in max(0, block.y - 2)...min(grid.count - 1, block.y + 3) {
                for x in max(0, middle - 10)..<middle where grid[y][x] == "W" {
                    lhs.append(Point(x: x, y: y))
                }
            }
        }
        guard !lhs.isEmpty, !rhs.isEmpty else { return nil }
        let l = center(lhs), r = center(rhs)
        guard r.x - l.x >= 6, abs(l.y - r.y) <= 2 else { return nil }
        var lips = cursor.isEmpty ? markers["m"] ?? [] : cursor
        // Some masks use a small, low-contrast dash on a lighter muzzle.
        if lips.isEmpty, l.y + 3 < grid.count - 1 {
            let mid = (l.x + r.x) / 2
            for y in (l.y + 3)..<min(grid.count - 1, l.y + 9) where mid > 4 && mid + 5 < width {
                let field = grid[y - 1][mid]
                guard field != ".", let first = (mid - 4...mid + 4).first(where: { grid[y][$0] != field }) else { continue }
                let color = grid[y][first]
                guard color != ".", color != "K", grid[y + 1][first] == field else { continue }
                let dash = (mid - 4...mid + 4).filter { grid[y][$0] == color }
                if (2...3).contains(dash.count), dash.last! - dash.first! + 1 == dash.count,
                   grid[y][dash.first! - 1] == field, grid[y][dash.last! + 1] == field {
                    lips = dash.map { Point(x: $0, y: y) }
                    break
                }
            }
        }
        guard !lips.isEmpty else { return nil }
        let lip = center(lips)
        var clean = grid
        let pupil = grid[rhs[0].y][rhs[0].x]
        var pixels: [(Point, Character)] = []
        var ink = pupil
        for group in [lhs, rhs] {
            let xs = group.map(\.x), ys = group.map(\.y)
            let top = ys.min()!, bottom = ys.max()!
            let start = xs.min()!, end = xs.max()!
            guard top > 0, end - start <= 5, bottom - top <= 5 else { return nil }
            let background = grid[top - 1][(start + end) / 2]
            guard background != "." else { return nil }
            for y in top...bottom {
                for x in max(0, start - 1)...min(width - 1, end + 1) {
                    let pixel = grid[y][x]
                    if group.contains(Point(x: x, y: y)) || pixel == "W" || (pixel == "R" && (start...end).contains(x)) {
                        pixels.append((Point(x: x, y: y), pixel))
                        clean[y][x] = background
                    }
                }
            }
            // Retain the bright glint as ink when the original pupil blends into dark fur.
            if let color = palette[background], color.brightnessComponent < 0.4,
               let light = palette["R"], light.brightnessComponent > 0.9,
               grid[top][start...end].contains("R") { ink = "R" }
        }
        eyePixels = pixels
        blinkBase = clean
        for point in lips where point.y > 0 {
            clean[point.y][point.x] = clean[point.y - 1][point.x]
        }
        original = rows
        left = l
        right = r
        mouth = lip
        base = clean
        eyeInk = ink
        mouthInk = cursor.isEmpty && markers["m"] == nil ? pupil : "m"
        wideSmile = lips.count >= 8
    }

    func rows(_ expression: PetExpression, blinking: Bool = false, mouthPose: PetExpression? = nil,
              gaze: EyeOffset = EyeOffset()) -> [String] {
        if expression == .neutral && !blinking {
            guard gaze != EyeOffset() else { return original }
            var shifted = blinkBase
            for (point, pixel) in eyePixels {
                let x = point.x + gaze.x, y = point.y + gaze.y
                guard shifted.indices.contains(y), shifted[y].indices.contains(x),
                      shifted[y][x] != ".", shifted[y][x] != "K", shifted[y][x] != "m" else {
                    return original
                }
                shifted[y][x] = pixel
            }
            return shifted.map { String($0) }
        }
        var grid = expression == .neutral ? blinkBase : base
        func stamp(_ pattern: [String], at anchor: Point, ink: Character, mirrored: Bool = false) {
            for (dy, row) in pattern.enumerated() {
                let y = anchor.y + dy - (pattern.count - 1) / 2
                guard grid.indices.contains(y) else { continue }
                for (dx, pixel) in row.enumerated() where pixel == "#" {
                    let x = anchor.x + (mirrored ? row.count - 1 - dx : dx) - (row.count - 1) / 2
                    guard grid[y].indices.contains(x), grid[y][x] != ".", grid[y][x] != "K" else { continue }
                    grid[y][x] = ink
                }
            }
        }
        let features = expression.features
        let eye = blinking ? ["####"] : features.eye
        func looking(_ anchor: Point) -> Point {
            Point(x: anchor.x + gaze.x, y: anchor.y + gaze.y)
        }
        stamp(eye, at: looking(left), ink: eyeInk)
        stamp(eye, at: looking(right), ink: eyeInk, mirrored: true)
        if expression != .neutral {
            let lips = (mouthPose ?? expression).features.mouth
            let pattern = wideSmile ? lips.map { row in
                row.map { String(repeating: $0, count: 2) }.joined()
            } : lips
            stamp(pattern, at: mouth, ink: mouthInk)
        }
        return grid.map { String($0) }
    }
}
