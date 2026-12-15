import Foundation

/// Torso silhouette at the rows where the standing artwork has arms. Motion
/// frames replace those arms with a single pair drawn from the shoulders.
struct SpriteBody {
    let standing: [String]
    let withoutArms: [String]
    let armRow: Int
    let footRows: Int
    let limbFill: Character
    let limbShadow: Character

    init(_ standing: [String], armRow: Int, insets: [Int], footRows: Int = 3,
         limbFill: Character = "B", limbShadow: Character = "S") {
        var torso = standing
        for (offset, inset) in insets.enumerated() {
            let index = armRow + offset
            guard standing.indices.contains(index) else { continue }
            var row = Array(standing[index])
            guard inset >= 0, inset * 2 < row.count else { continue }
            for edge in [inset, row.count - inset - 1] {
                if row[edge] != "." { row[edge] = "K" }
            }
            torso[index] = String(repeating: ".", count: inset)
                + String(row.dropFirst(inset).dropLast(inset))
                + String(repeating: ".", count: inset)
        }
        self.init(standing: standing, withoutArms: torso, armRow: armRow, footRows: footRows,
                  limbFill: limbFill, limbShadow: limbShadow)
    }

    init(standing: [String], withoutArms: [String], armRow: Int, footRows: Int,
         limbFill: Character = "B", limbShadow: Character = "S") {
        self.standing = standing
        self.withoutArms = withoutArms
        self.armRow = armRow
        self.footRows = footRows
        self.limbFill = limbFill
        self.limbShadow = limbShadow
    }

    func resized(width: Double, height: Double, eyeBackground: Character = "B") -> SpriteBody {
        func resizedRows(_ rows: [String]) -> [String] {
            var grid = rows.map(Array.init)
            let sourceHeight = grid.count
            let sourceWidth = grid.first?.count ?? 0
            guard sourceHeight > 0, sourceWidth > 0 else { return rows }
            let targetWidth = max(1, Int((Double(sourceWidth) * width).rounded()))
            let targetHeight = max(1, Int((Double(sourceHeight) * height).rounded()))

            // Extract facial features so nearest-neighbor scaling keeps eyes and mouth crisp.
            var facePoints: [Character: [(x: Int, y: Int)]] = [:]
            for y in 0..<sourceHeight {
                for x in 0..<sourceWidth {
                    let ch = grid[y][x]
                    if ch == "E" || ch == "m" || ch == "_" {
                        facePoints[ch, default: []].append((x, y))
                        grid[y][x] = eyeBackground
                    }
                }
            }

            var result = (0..<targetHeight).map { y -> [Character] in
                let sourceY = (2 * y + 1) * sourceHeight / (2 * targetHeight)
                return (0..<targetWidth).map { x in
                    let sourceX = (2 * x + 1) * sourceWidth / (2 * targetWidth)
                    return grid[sourceY][sourceX]
                }
            }

            let eyes = facePoints["E", default: []]
            let split = SpritePose.eyeSplitColumn(eyes.map(\.x), width: sourceWidth)
            let features: [(Character, [(x: Int, y: Int)])] = [
                ("E", eyes.filter { $0.x < split }),
                ("E", eyes.filter { $0.x >= split }),
                ("m", facePoints["m", default: []]),
                ("_", facePoints["_", default: []])
            ]
            for (ch, points) in features where !points.isEmpty {
                let cx = points.map(\.x).reduce(0, +) / points.count
                let cy = points.map(\.y).reduce(0, +) / points.count
                let targetCX = Int((Double(cx) * width).rounded())
                let targetCY = Int((Double(cy) * height).rounded())
                for pt in points {
                    let nx = pt.x - cx + targetCX
                    let ny = pt.y - cy + targetCY
                    if (0..<targetHeight).contains(ny) && (0..<targetWidth).contains(nx)
                        && result[ny][nx] != "." && result[ny][nx] != "K" {
                        result[ny][nx] = ch
                    }
                }
            }
            return result.map { String($0) }
        }
        return SpriteBody(standing: resizedRows(standing), withoutArms: resizedRows(withoutArms),
                          armRow: Int((Double(armRow) * height).rounded()),
                          footRows: Int((Double(footRows) * height).rounded()),
                          limbFill: limbFill, limbShadow: limbShadow)
    }
}

struct SpriteMotionArtwork {
    private static let hangPace: [CGFloat] = [0.55, 1.45, 0.55, 1.45]
    static let frameCount = hangPace.count
    // Desired paw offsets in logical pixels, before fitting to the torso.
    struct ClimbStep {
        let hand, foot, lean, lift, tuck: Int

        static let cycle = [
            ClimbStep(hand:  0, foot: 3, lean: 0, lift: 0, tuck: 0),
            ClimbStep(hand: -2, foot: 4, lean: 1, lift: 0, tuck: 1),
            ClimbStep(hand: -3, foot: 4, lean: 2, lift: 0, tuck: 2),
            ClimbStep(hand: -1, foot: 3, lean: 2, lift: 1, tuck: 2),
            ClimbStep(hand:  1, foot: 2, lean: 1, lift: 2, tuck: 1),
            ClimbStep(hand:  1, foot: 1, lean: 0, lift: 2, tuck: 0),
            ClimbStep(hand:  1, foot: 1, lean: 0, lift: 1, tuck: 0),
            ClimbStep(hand:  1, foot: 2, lean: 0, lift: 0, tuck: 0),
        ]
    }

    static func frameCount(on surface: BorderSurface) -> Int {
        surface.isWall ? ClimbStep.cycle.count : frameCount
    }

    static let heldFrameInterval = 0.09
    let ceilingGripRow: Int
    private let forward: [BorderSurface: [SpritePose]]
    private let backward: [BorderSurface: [SpritePose]]
    private let held: [BorderSurface: [SpritePose]]

    init(body: [String], armHeight: Int, armRow: Int, footRows: Int, customWalk: [[String]],
         mirrorsArtwork: Bool, eyeBackground: Character,
         limbFill: Character = "B", limbShadow: Character = "S",
         pixelDensity: CGFloat = 1) {
        let artist = Artist(body: Grid(rows: body), armHeight: armHeight, armRow: armRow, footRows: footRows,
                            mirrorsArtwork: mirrorsArtwork, eyeBackground: eyeBackground,
                            limbFill: limbFill, limbShadow: limbShadow,
                            limbScale: max(1, Int(pixelDensity.rounded())))
        ceilingGripRow = artist.ceilingGripRow
        func sequence(travel: Int) -> [BorderSurface: [SpritePose]] {
            Dictionary(uniqueKeysWithValues: BorderSurface.allCases.map { surface in
                let poses = (0..<Self.frameCount(on: surface)).map { frame in
                    let grid: Grid
                    switch surface {
                    case .floor:
                        grid = artist.walk(travel: travel, frame: frame, customWalk: customWalk)
                    case .leftWall, .rightWall:
                        grid = artist.climb(wall: surface == .leftWall ? -1 : 1, travel: travel, frame: frame)
                    case .ceiling:
                        grid = artist.hang(travel: travel, frame: frame)
                    }
                    return SpritePose(grid.rows, eyeBackground: eyeBackground)
                }
                return (surface, poses)
            })
        }
        forward = sequence(travel: 1)
        backward = sequence(travel: -1)
        held = Dictionary(uniqueKeysWithValues: BorderSurface.allCases.map { surface in
            let poses = (0..<Self.frameCount).map { frame in
                SpritePose(artist.held(near: surface, frame: frame).rows, eyeBackground: eyeBackground)
            }
            return (surface, poses)
        })
    }

    init(rig: LayeredPetArtwork, eyeBackground: Character, scaledWidth: Int) {
        ceilingGripRow = rig.gripRow
        func sequence(backward: Bool, carried: Bool) -> [BorderSurface: [SpritePose]] {
            Dictionary(uniqueKeysWithValues: BorderSurface.allCases.map { surface in
                let action: LayeredPetArtwork.Action
                switch surface {
                case .floor: action = .walk
                case .leftWall, .rightWall: action = .climb
                case .ceiling: action = .hang
                }
                let mirror = action == .climb ? surface == .leftWall : backward
                let count = carried ? Self.frameCount : Self.frameCount(on: surface)
                let poses = (0..<count).map { frame in
                    let phase = action == .climb && backward ? count - 1 - frame : frame
                    let rows = rig.rows(carried ? .held : action, frame: phase, mirror: mirror)
                    return SpritePose(Self.scaleWidth(rows, to: scaledWidth), eyeBackground: eyeBackground)
                }
                return (surface, poses)
            })
        }
        forward = sequence(backward: false, carried: false)
        backward = sequence(backward: true, carried: false)
        held = sequence(backward: false, carried: true)
    }

    static func scaleWidth(_ rows: [String], to width: Int) -> [String] {
        guard rows.first?.count != width else { return rows }
        return rows.map { row in
            let cells = Array(row)
            let scaled: [Character] = (0..<width).map { column in
                let sample = (2 * column + 1) * cells.count
                let sourceColumn = sample / (2 * width)
                return cells[sourceColumn]
            }
            return String(scaled)
        }
    }

    func rows(on surface: BorderSurface, forward: Bool, frame: Int, eyesClosed: Bool) -> [String] {
        guard let frames = (forward ? self.forward : backward)[surface], !frames.isEmpty else { return [] }
        let index = (frame % frames.count + frames.count) % frames.count
        return frames[index].rows(eyesClosed: eyesClosed)
    }

    func heldRows(near surface: BorderSurface, frame: Int, eyesClosed: Bool) -> [String] {
        guard let frames = held[surface], !frames.isEmpty else { return [] }
        let index = (frame % frames.count + frames.count) % frames.count
        return frames[index].rows(eyesClosed: eyesClosed)
    }

    /// Most travel happens while the body swings under the new grip.
    static func ceilingPace(frame: Int) -> CGFloat { hangPace[frame % hangPace.count] }

    private struct Artist {
        let body: Grid
        let armHeight: Int
        let armRow: Int
        let footRows: Int
        let mirrorsArtwork: Bool
        let eyeBackground: Character
        let limbFill: Character
        let limbShadow: Character
        let limbScale: Int
        var w: Int { body.width }
        var h: Int { body.height }
        var ceilingGripY: Int { max(2, min(h - footRows - 9, armRow - 9)) }
        var ceilingGripRow: Int { max(0, ceilingGripY - 2) }

        func held(near surface: BorderSurface, frame: Int) -> Grid {
            let wall = surface == .leftWall ? -1 : surface == .rightWall ? 1 : 0
            let torso = positioned(body, dx: -wall, dy: 0, look: wall < 0 ? -1 : 1,
                                   includesFeet: false, turnFace: wall != 0)
                .tilted(degrees: wall * 9, columns: 0..<w, eyeBackground: eyeBackground)
            let shoulderY = min(h - footRows - 7, max(6, armRow))
            let hipY = h - footRows - 4
            let handLift = surface == .ceiling ? 5 : 1
            let swing = [0, 1, 0, -1][frame]
            var pose = Grid(width: w, height: h, limbScale: limbScale)
            var joins: [(Point, Character)] = []

            for side in [-1, 1] {
                let shoulder = torso.joint(side: side, row: shoulderY)
                let hip = torso.joint(side: side, row: hipY)
                let wave = swing * side
                let handX = max(2, min(w - 3, shoulder.x + side * (6 - wave)))
                let hand = Point(handX, shoulderY - handLift + wave * 3)
                let foot = Point(hip.x + side * (1 + wave), h - 3 - max(0, wave))
                pose.limb(from: shoulder, to: hand, fill: limbFill)
                pose.limb(from: hip, to: foot, fill: limbShadow)
                joins.append((shoulder, limbFill))
                joins.append((hip, limbShadow))
            }
            pose.overlay(torso)
            for (point, fill) in joins {
                pose.blendJoint(at: point, fill: fill)
            }
            pose.finishOutline(removeStranded: true)
            return pose
        }

        func walk(travel: Int, frame: Int, customWalk: [[String]]) -> Grid {
            if !customWalk.isEmpty {
                var source = Grid(rows: customWalk[frame % customWalk.count])
                if travel < 0 && mirrorsArtwork {
                    source.pixels = source.pixels.map { Array($0.reversed()) }
                }
                return source
            }

            let stride = [2, 0, -2, 0][frame] * travel
            let bob = frame.isMultiple(of: 2) ? 0 : -1
            let torso = positioned(body, dx: 0, dy: 0, look: travel, turnFace: true)

            var pose = Grid(width: w, height: h, limbScale: limbScale)
            let shoulderY = min(h - footRows - 5, max(4, armRow + bob))
            for side in [-1, 1] {
                let shoulder = torso.joint(side: side, row: shoulderY)
                let swing = side * stride
                let hand = Point(shoulder.x + side * 2 + swing, shoulderY + 3 - swing * travel / 2)
                pose.limb(from: shoulder, to: hand, fill: side == travel ? limbFill : limbShadow)
            }
            pose.overlay(torso)
            // Blend shoulder joins so arms connect smoothly into the body.
            for side in [-1, 1] {
                let shoulder = torso.joint(side: side, row: shoulderY)
                pose.blendJoint(at: shoulder, fill: side == travel ? limbFill : limbShadow)
            }

            let steppingSide = frame < 2 ? -travel : travel
            if frame.isMultiple(of: 2) {
                pose.moveFoot(side: steppingSide, rows: footRows, x: travel * 2, y: 0)
                pose.moveFoot(side: -steppingSide, rows: footRows, x: -travel, y: 0)
            } else {
                pose.moveFoot(side: steppingSide, rows: footRows, x: travel, y: -1)
            }
            pose.finishOutline(removeStranded: false)
            return pose
        }

        func climb(wall: Int, travel: Int, frame: Int) -> Grid {
            let cycle = ClimbStep.cycle
            let step = cycle[travel > 0 ? frame : cycle.count - 1 - frame]
            let torso = positioned(body, dx: 0, dy: 0, look: wall, includesFeet: false)
            var base = Grid(width: w, height: h, limbScale: limbScale)
            let shoulder = torso.joint(side: -wall, row: armRow + limbScale)
            let hip = torso.joint(side: -wall, row: h - footRows - 3 * limbScale)
            base.limb(from: shoulder, to: Point(shoulder.x - wall * 2 * limbScale,
                      shoulder.y + (4 - step.tuck) * limbScale), fill: limbShadow)
            base.limb(from: hip, to: Point(hip.x + wall * 2 * limbScale,
                      h - (4 + step.tuck) * limbScale), fill: limbShadow)
            base.overlay(torso)
            base.blendJoint(at: shoulder, fill: limbShadow)
            base.blendJoint(at: hip, fill: limbShadow)
            return base.climbing(wall: wall, step: step, shoulder: armRow,
                                 armHeight: armHeight, footHeight: footRows,
                                 hand: limbFill, foot: limbShadow, cleanOutline: true)
        }

        func hang(travel: Int, frame: Int) -> Grid {
            // Single-hand alternating pendulum swing with natural short arm proportions:
            // gripping paw rests on `ceilingGripY` (top border `ceilingGripRow`), while the view
            // lifts the sprite so that exact row aligns with the ceiling/window edge.
            let gripSide = (frame < 2) ? -travel : travel
            let freeSide = -gripSide
            let isSwinging = (frame == 1 || frame == 3)
            let swingDeg = isSwinging ? 18 : 11
            let angle = -gripSide * swingDeg

            let torso = positioned(body, dx: -gripSide * 2, dy: 0, look: travel, includesFeet: false, turnFace: true)
                .tilted(degrees: angle, columns: 0..<w, eyeBackground: eyeBackground)

            var pose = Grid(width: w, height: h, limbScale: limbScale)
            func clamped(_ x: Int, _ y: Int) -> Point {
                Point(max(2, min(w - 3, x)), max(2, min(h - 3, y)))
            }

            // Gripping arm: keep short (~8-9px) diagonal reach up-outward to ceilingGripY.
            let gripShoulderY = min(h - footRows - 6, max(ceilingGripY + 4, armRow - 2))
            let gripShoulder = torso.joint(side: gripSide, row: gripShoulderY)
            let gripHand = Point(max(2, min(w - 3, gripShoulder.x + gripSide * 5)), ceilingGripY)
            let gripElbow = clamped((gripShoulder.x + gripHand.x) / 2 + gripSide, (gripShoulder.y + gripHand.y) / 2 + 1)
            pose.limb(from: gripShoulder, via: gripElbow, to: gripHand, fill: limbFill)

            // Free arm: short relaxed stubby arm outward/downward on hold, reaching up slightly before swapping.
            let freeShoulderY = min(h - footRows - 5, max(8, armRow))
            let freeShoulder = torso.joint(side: freeSide, row: freeShoulderY)
            let freeHand = isSwinging
                ? clamped(freeShoulder.x + freeSide * 5, max(ceilingGripY + 2, freeShoulderY - 5))
                : clamped(freeShoulder.x + freeSide * 4, freeShoulderY + 2)
            pose.limb(from: freeShoulder, to: freeHand, fill: limbShadow)

            // Dangling feet trailing slightly behind the pendulum swing.
            let hipY = min(h - 6, h - footRows - 3)
            let footSwing = -gripSide * (isSwinging ? 3 : 1)
            var hips: [Point] = []
            for side in [-1, 1] {
                let hip = torso.joint(side: side, row: hipY)
                let foot = clamped(hip.x + side + footSwing, h - 3)
                pose.limb(from: hip, to: foot, fill: limbShadow)
                hips.append(hip)
            }

            pose.overlay(torso)
            pose.blendJoint(at: gripShoulder, fill: limbFill)
            pose.blendJoint(at: freeShoulder, fill: limbShadow)
            for hip in hips {
                pose.blendJoint(at: hip, fill: limbShadow)
            }
            pose.finishOutline(removeStranded: true)
            return pose
        }

        private func positioned(_ source: Grid, dx: Int, dy: Int, look: Int,
                                includesFeet: Bool = true, turnFace: Bool = true) -> Grid {
            var source = source
            if look < 0 && mirrorsArtwork {
                source.pixels = source.pixels.map { Array($0.reversed()) }
            }
            if turnFace { source.turnFace(towards: look, eyeBackground: eyeBackground) }
            let sourceHeight = includesFeet ? h : max(1, h - footRows)
            var canvas = Grid(width: w, height: h)
            for row in 0..<sourceHeight {
                for col in 0..<w where source.pixels[row][col] != "." {
                    canvas.put(source.pixels[row][col], x: col + dx, y: row + dy)
                }
            }
            return canvas
        }
    }

    static func climbingLayers(_ rows: [[Character]], step: ClimbStep, shoulder: Int,
                               armHeight: Int, footHeight: Int, hand: Character, foot: Character, density: Int) -> [String] {
        var base = Grid(width: rows[0].count, height: rows.count, limbScale: density)
        base.pixels = rows
        return base.climbing(wall: 1, step: step, shoulder: shoulder, armHeight: armHeight,
                             footHeight: footHeight, hand: hand, foot: foot).rows
    }

    private struct Point {
        var x: Int
        var y: Int
        init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    }

    private struct Grid {
        var pixels: [[Character]]
        let limbScale: Int
        var width: Int { pixels.first?.count ?? 0 }
        var height: Int { pixels.count }
        var rows: [String] { pixels.map { String($0) } }

        init(rows: [String]) {
            pixels = rows.map(Array.init)
            limbScale = 1
        }
        init(width: Int, height: Int, limbScale: Int = 1) {
            pixels = Array(repeating: Array(repeating: ".", count: width), count: height)
            self.limbScale = limbScale
        }

        mutating func put(_ cell: Character, x: Int, y: Int) {
            if (0..<height).contains(y) && (0..<width).contains(x) { pixels[y][x] = cell }
        }

        mutating func overlay(_ body: Grid) {
            for (y, row) in body.pixels.enumerated() {
                for (x, cell) in row.enumerated() where cell != "." { pixels[y][x] = cell }
            }
        }

        func climbing(wall: Int, step: ClimbStep, shoulder: Int,
                      armHeight: Int, footHeight: Int, hand: Character, foot: Character, cleanOutline: Bool = false) -> Grid {
            let unit = limbScale
            let edge = wall > 0 ? width - 1 : 0
            func margin(on side: Int) -> Int {
                pixels.compactMap { row -> Int? in
                    if side > 0 {
                        return row.lastIndex { $0 != "." }.map { width - 1 - $0 }
                    }
                    return row.firstIndex { $0 != "." }
                }.min() ?? 0
            }
            // Include the part of the limb hidden under the body outline.
            let armLength = min(9 * unit, max(6 * unit, armHeight + 2 * unit))
            let legLength = min(8 * unit, max(5 * unit, footHeight + 2 * unit))
            // Measure the grounded variant, including any transparent padding above
            // the head. Keep the entire paw below the eyes and mouth as the torso sways.
            let faceBottom = pixels.prefix(shoulder).lastIndex { $0.contains("E") || $0.contains("m") }
            let gripLimit = faceBottom.map { min(shoulder, $0 + 5 * unit) } ?? 0
            let defaultHip = height * 4 / 5 + unit
            let shoulderY = min(shoulder, max(defaultHip - height / 4 - 2 * unit, gripLimit + unit))
            let hipY = min(height - 5 * unit, max(defaultHip, shoulderY + height / 4 + unit))
            let contactX = edge - wall * 2 * unit
            let top = pixels.firstIndex { $0.contains { $0 != "." } } ?? 0
            let bottom = pixels.lastIndex { $0.contains { $0 != "." } } ?? height - 1
            let rest = min(height - 1 - bottom, max(0, 2 * unit - top))
            let dy = max(-top, rest - step.lift * unit)
            let wallMargin = margin(on: wall)

            // Choose stable joints on the flank, independent of the moving grip.
            func anchor(at row: Int, minimumRow: Int = 0) -> Point {
                let candidates = max(minimumRow, row - 3 * unit)...min(height - 1, row + 3 * unit)
                var best = Point(width / 2, row)
                var score = Int.max
                for y in candidates where pixels[y].contains(where: { $0 != "." }) {
                    let point = joint(side: wall, row: y)
                    let distance = abs(point.x - edge) + abs(y - row)
                    if distance < score {
                        score = distance
                        best = point
                    }
                }
                // Measure the visible reach from the outer seam. Grid.joint
                // normally starts one pixel inside the body for blending.
                return Point(best.x + wall, best.y + dy)
            }
            var arm = anchor(at: shoulderY, minimumRow: gripLimit)
            var leg = anchor(at: hipY)
            // Pull the torso in before posing short limbs. Keep one clear
            // column between the painted silhouette and the wall.
            let sway = wallMargin - (5 - step.lean) * unit
            let minimum = max(abs(contactX - arm.x) - armLength + unit,
                              abs(contactX - leg.x) - legLength + unit)
            let dx = wall * max(-margin(on: -wall), min(wallMargin - unit, max(sway, minimum)))
            arm.x += dx
            leg.x += dx
            // If a wide accessory blocks the torso, let the paw lift off
            // rather than stretching it beyond the standing limb's reach.
            func contact(at joint: Point, length: Int, target: Int) -> Point {
                let gap = min(length, max(-length, contactX - joint.x))
                let span = Int(sqrt(Double(length * length - gap * gap)))
                let y = min(joint.y + span, max(joint.y - span, target))
                return Point(joint.x + gap, y)
            }
            // Fit the pull between the moving chin and the lowest reachable foothold.
            let clearance = height / 4 + 3 * unit
            let lowestFoot = contact(at: leg, length: legLength, target: height - 3 * unit)
            let handTarget = min(shoulderY + step.hand * unit, lowestFoot.y - clearance)
            let grip = contact(at: arm, length: armLength, target: max(gripLimit + dy, handTarget))
            let footTarget = max(hipY + step.foot * unit, grip.y + clearance)
            let shoe = contact(at: leg, length: legLength, target: min(lowestFoot.y, footTarget))
            var pose = Grid(width: width, height: height, limbScale: unit)
            let elbow = Point((arm.x + grip.x) / 2, (arm.y + grip.y) / 2)
            let knee = Point((leg.x + shoe.x) / 2, (leg.y + shoe.y) / 2 - unit)
            pose.limb(from: arm, via: elbow, to: grip, fill: hand, gripping: true)
            pose.limb(from: leg, via: knee, to: shoe, fill: foot, gripping: true)
            // Replace only the wall-facing seam where the paw meets the
            // torso. A diagonal stroke can overlap the seam with its outline.
            for (y, row) in pixels.enumerated() {
                let seam = wall > 0 ? row.lastIndex { $0 != "." } : row.firstIndex { $0 != "." }
                for x in row.indices where row[x] != "." {
                    let column = x + dx
                    let line = y + dy
                    if x == seam, row[x] == "K", pose.filled(x: column, y: line),
                       pose.filled(x: column + wall, y: line),
                       pose.filled(x: column, y: line - 1), pose.filled(x: column, y: line + 1) {
                        let color = pose.pixels[line][column + wall]
                        if color != "K" {
                            pose.put(color, x: column, y: line)
                            continue
                        }
                    }
                    pose.put(row[x], x: column, y: line)
                }
            }
            if cleanOutline { pose.finishOutline(removeStranded: true) }
            return pose
        }

        func tilted(degrees: Int, columns: Range<Int>, eyeBackground: Character) -> Grid {
            guard degrees != 0 else { return self }
            let radians = Double(degrees) * .pi / 180
            let horizontal = -tan(radians / 2)
            let vertical = sin(radians)
            let midX = Double(width - 1) / 2
            let midY = Double(height - 1) / 2
            func rotated(_ point: Point) -> Point {
                let firstX = point.x + Int((horizontal * (Double(point.y) - midY)).rounded())
                let targetY = point.y + Int((vertical * (Double(firstX) - midX)).rounded())
                return Point(firstX + Int((horizontal * (Double(targetY) - midY)).rounded()), targetY)
            }

            var tilted = Grid(width: width, height: height)
            var face: [Character: [Point]] = [:]
            for (y, row) in pixels.enumerated() {
                for (x, color) in row.enumerated() where color != "." {
                    let point = Point(x, y)
                    let target = rotated(point)
                    guard columns.contains(target.x) else { continue }
                    switch color {
                    case "E", "m", "_":
                        face[color, default: []].append(point)
                        tilted.put(eyeBackground, x: target.x, y: target.y)
                    default:
                        tilted.put(color, x: target.x, y: target.y)
                    }
                }
            }

            let eyes = face["E", default: []]
            let split = SpritePose.eyeSplitColumn(eyes.map(\.x), width: width)
            let features: [(Character, [Point])] = [
                ("E", eyes.filter { $0.x < split }), ("E", eyes.filter { $0.x >= split }),
                ("m", face["m", default: []]), ("_", face["_", default: []])
            ]
            // Move each feature by its center so eyes and mouth stay intact on the pixel grid.
            for (color, points) in features where !points.isEmpty {
                let center = Point(points.map(\.x).reduce(0, +) / points.count,
                                   points.map(\.y).reduce(0, +) / points.count)
                let target = rotated(center)
                for point in points {
                    let x = point.x + target.x - center.x
                    let y = point.y + target.y - center.y
                    if tilted.filled(x: x, y: y) { tilted.put(color, x: x, y: y) }
                }
            }
            return tilted
        }

        mutating func finishOutline(removeStranded: Bool) {
            let shape = self
            for y in 1..<(height - 1) {
                for x in 1..<(width - 1) where shape.pixels[y][x] == "." {
                    let neighbors = [shape.pixels[y - 1][x], shape.pixels[y + 1][x],
                                     shape.pixels[y][x - 1], shape.pixels[y][x + 1]].filter { $0 != "." }
                    if neighbors.count >= 3 {
                        pixels[y][x] = neighbors.first { $0 != "K" } ?? "K"
                    }
                }
            }

            if removeStranded {
                var start = (height / 2) * width + (width / 2)
                if !filled(x: width / 2, y: height / 2) {
                    outer: for r in 1..<max(width, height) {
                        for dy in -r...r {
                            for dx in -r...r {
                                let nx = width / 2 + dx, ny = height / 2 + dy
                                if filled(x: nx, y: ny) {
                                    start = ny * width + nx
                                    break outer
                                }
                            }
                        }
                    }
                }
                var body = Set([start])
                var pending = [start]
                while let pixel = pending.popLast() {
                    let x = pixel % width, y = pixel / width
                    for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where filled(x: nx, y: ny) {
                        let index = ny * width + nx
                        if body.insert(index).inserted { pending.append(index) }
                    }
                }
                for y in 0..<height {
                    for x in 0..<width where pixels[y][x] != "." && !body.contains(y * width + x) {
                        pixels[y][x] = "."
                    }
                }
            }

            // Use 4-connected border detection for a clean 1px dark pixel-art outline.
            let cleaned = self
            for y in 0..<height {
                for x in 0..<width where cleaned.pixels[y][x] != "." {
                    let isBorder = !cleaned.filled(x: x - 1, y: y) || !cleaned.filled(x: x + 1, y: y)
                        || !cleaned.filled(x: x, y: y - 1) || !cleaned.filled(x: x, y: y + 1)
                    if isBorder { pixels[y][x] = "K" }
                }
            }
        }

        private func filled(x: Int, y: Int) -> Bool {
            (0..<width).contains(x) && (0..<height).contains(y) && pixels[y][x] != "."
        }

        func joint(side: Int, row: Int) -> Point {
            let safeRow = max(0, min(height - 1, row))
            let line = pixels[safeRow]
            let edge = side < 0 ? line.firstIndex(where: { $0 != "." }) : line.lastIndex(where: { $0 != "." })
            return Point((edge ?? width / 2) - side, safeRow)
        }

        mutating func blendJoint(at point: Point, fill: Character) {
            for dy in -1...1 {
                for dx in -1...1 {
                    let x = point.x + dx, y = point.y + dy
                    if filled(x: x, y: y), pixels[y][x] == "K",
                       filled(x: x - 1, y: y), filled(x: x + 1, y: y),
                       filled(x: x, y: y - 1), filled(x: x, y: y + 1) {
                        pixels[y][x] = fill
                    }
                }
            }
        }

        mutating func turnFace(towards direction: Int, eyeBackground: Character) {
            for (y, row) in pixels.enumerated() {
                let features = row.indices.filter { row[$0] == "E" || row[$0] == "m" }
                guard features.allSatisfy({ x in
                    let destination = x + direction
                    return row.indices.contains(destination) && row[destination] != "." && row[destination] != "K"
                }) else { continue }
                for x in features {
                    pixels[y][x] = eyeBackground
                }
                for x in features { put(row[x], x: x + direction, y: y) }
            }
        }

        mutating func moveFoot(side: Int, rows: Int, x: Int, y: Int) {
            let columns = side < 0 ? 0..<(width / 2) : (width / 2)..<width
            let bottom = pixels.suffix(rows)
            for (row, cells) in bottom.enumerated() {
                let start = height - rows + row
                for col in columns where cells[col] != "." { pixels[start][col] = "." }
            }
            for (row, cells) in bottom.enumerated() {
                let start = height - rows + row
                for col in columns where cells[col] != "." {
                    put(cells[col], x: col + x, y: start + y)
                }
            }
        }

        mutating func limb(from joint: Point, via bend: Point? = nil, to hand: Point, fill: Character, gripping: Bool = false) {
            func segment(from start: Point, to end: Point) -> [Point] {
                let dx = end.x - start.x, dy = end.y - start.y
                let steps = max(1, abs(dx), abs(dy))
                return (0...steps).map { Point(start.x + dx * $0 / steps, start.y + dy * $0 / steps) }
            }
            let path = bend.map { segment(from: joint, to: $0) + segment(from: $0, to: hand) }
                ?? segment(from: joint, to: hand)
            // Preserve the same logical limb width on high-density sprite grids.
            let outlineRadius = 2 * limbScale
            let fillRadius = limbScale
            // A diamond brush narrows to a single pixel on diagonal strokes.
            for point in path {
                let corner = gripping && point.x != hand.x ? limbScale : 0
                stampDisc(at: point, radius: outlineRadius, maxManhattan: outlineRadius + corner, color: "K")
            }
            let rounding = gripping ? limbScale : limbScale / 2
            stampDisc(at: hand, radius: outlineRadius, maxManhattan: outlineRadius + rounding, color: "K")
            for point in path {
                let corner = gripping && point.x != hand.x ? limbScale : 0
                stampDisc(at: point, radius: fillRadius, maxManhattan: fillRadius + corner, color: fill)
            }
            stampDisc(at: hand, radius: fillRadius, maxManhattan: fillRadius + rounding, color: fill)
        }

        private mutating func stampDisc(at point: Point, radius: Int, maxManhattan: Int, color: Character) {
            for y in -radius...radius {
                for x in -radius...radius where abs(x) + abs(y) <= maxManhattan {
                    put(color, x: point.x + x, y: point.y + y)
                }
            }
        }
    }
}
