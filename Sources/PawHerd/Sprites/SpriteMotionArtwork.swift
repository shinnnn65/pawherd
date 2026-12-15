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

struct WeatherPose {
    // Degrees outward from a hanging arm. Foot lifts are fractions of the foot height.
    var leftArm: CGFloat = 20
    var rightArm: CGFloat = 20
    var leftLift: CGFloat = 0
    var rightLift: CGFloat = 0
    var stance: CGFloat = 0
    var lean: CGFloat = 0
    var fold: CGFloat = 0
    var squish: CGFloat = 0
    var bob: CGFloat = 0
    var closed = false

    func lift(_ side: Int) -> CGFloat { side < 0 ? leftLift : rightLift }
}

struct SpriteMotionArtwork {
    private static let hangPace = MotionClip<CGFloat>([0.55, 1.45, 0.55, 1.45])
    static let frameCount = hangPace.count
    static func frameCount(on surface: BorderSurface) -> Int {
        surface.isWall ? ClimbStep.clip.count : frameCount
    }

    static let heldTiming = MotionTiming(milliseconds: Array(repeating: 90, count: frameCount), repeats: true)
    let ceilingGripRow: Int
    private let forward: [BorderSurface: MotionClip<SpritePose>]
    // Only floor and ceiling need distinct artwork for backward travel.
    private static let backwardSurfaces = BorderSurface.allCases.filter { !$0.isWall }
    private let backward: [BorderSurface: MotionClip<SpritePose>]
    private let held: [BorderSurface: MotionClip<SpritePose>]

    init(body: [String], armHeight: Int, armRow: Int, footRows: Int, customWalk: [[String]],
         mirrorsArtwork: Bool, eyeBackground: Character,
         limbFill: Character = "B", limbShadow: Character = "S",
         pixelDensity: CGFloat = 1) {
        let artist = Artist(body: Grid(rows: body), armHeight: armHeight, armRow: armRow, footRows: footRows,
                            mirrorsArtwork: mirrorsArtwork, eyeBackground: eyeBackground,
                            limbFill: limbFill, limbShadow: limbShadow,
                            limbScale: max(1, Int(pixelDensity.rounded())))
        ceilingGripRow = artist.ceilingGripRow
        func sequence(travel: Int) -> [BorderSurface: MotionClip<SpritePose>] {
            let surfaces = travel < 0 ? Self.backwardSurfaces : BorderSurface.allCases
            return Dictionary(uniqueKeysWithValues: surfaces.map { surface in
                let poses = (0..<Self.frameCount(on: surface)).map { frame in
                    let grid: Grid
                    switch surface {
                    case .floor:
                        grid = artist.walk(travel: travel, frame: frame, customWalk: customWalk)
                    case .leftWall, .rightWall:
                        grid = artist.climb(wall: surface == .leftWall ? -1 : 1, step: ClimbStep.clip[frame])
                    case .ceiling:
                        grid = artist.hang(travel: travel, frame: frame)
                    }
                    return SpritePose(grid.rows, eyeBackground: eyeBackground, climb: grid.climbPose)
                }
                return (surface, MotionClip(poses))
            })
        }
        forward = sequence(travel: 1)
        backward = sequence(travel: -1)
        held = Dictionary(uniqueKeysWithValues: BorderSurface.allCases.map { surface in
            let poses = (0..<Self.frameCount).map { frame in
                SpritePose(artist.held(near: surface, frame: frame).rows, eyeBackground: eyeBackground)
            }
            return (surface, MotionClip(poses))
        })
    }

    init(rig: LayeredPetArtwork, eyeBackground: Character, scaledWidth: Int) {
        ceilingGripRow = rig.gripRow
        func sequence(backward: Bool, carried: Bool) -> [BorderSurface: MotionClip<SpritePose>] {
            let surfaces = backward ? Self.backwardSurfaces : BorderSurface.allCases
            return Dictionary(uniqueKeysWithValues: surfaces.map { surface in
                let action: LayeredPetArtwork.Action
                switch surface {
                case .floor: action = .walk
                case .leftWall, .rightWall: action = .climb
                case .ceiling: action = .hang
                }
                let mirror = action == .climb ? surface == .leftWall : backward
                let count = carried ? Self.frameCount : Self.frameCount(on: surface)
                let poses = (0..<count).map { frame in
                    var climb: PetRig.ClimbPose?
                    let rows = rig.rows(carried ? .held : action, frame: frame, mirror: mirror) { climb = $0 }
                    return SpritePose(Self.scaleWidth(rows, to: scaledWidth), eyeBackground: eyeBackground, climb: climb)
                }
                return (surface, MotionClip(poses))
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
        pose(on: surface, forward: forward, frame: frame)?.rows(eyesClosed: eyesClosed) ?? []
    }

    func pose(on surface: BorderSurface, forward: Bool, frame: Int) -> SpritePose? {
        let reverseClimb = surface.isWall && !forward
        let clip = (forward || reverseClimb ? self.forward : backward)[surface]
        return clip?[frame, reversed: reverseClimb]
    }

    func heldRows(near surface: BorderSurface, frame: Int, eyesClosed: Bool) -> [String] {
        held[surface]?[frame].rows(eyesClosed: eyesClosed) ?? []
    }

    /// Most travel happens while the body swings under the new grip.
    static func ceilingPace(frame: Int) -> CGFloat { hangPace[frame] }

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

        func climb(wall: Int, step: ClimbStep) -> Grid {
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

    static func weather(body: [String], pose: WeatherPose, shoulder: Int, reach: Int,
                        footRows: Int, fill: Character, density: Int) -> [String] {
        let margin = String(repeating: ".", count: reach + 3 * density)
        var torso = Grid(rows: body.map { margin + $0 + margin })
        let feet = min(footRows, torso.height)
        let face = torso.pixels.lastIndex { $0.contains("E") || $0.contains("m") } ?? 0
        let row = min(torso.height - feet - 1, max(shoulder, face + 3 * density))
        for side in [-1, 1] {
            let lift = Int((pose.lift(side) * CGFloat(feet)).rounded())
            let stride = Int((pose.stance * CGFloat(min(feet, 3 * density))).rounded())
            torso.moveFoot(side: side, rows: feet, x: side * stride, y: -lift)
        }
        var result = Grid(width: torso.width, height: torso.height, limbScale: density)
        if pose.fold > 0 { result.overlay(torso) }
        for side in [-1, 1] {
            let joint = torso.joint(side: side, row: row)
            let angle = (side < 0 ? pose.leftArm : pose.rightArm) * .pi / 180
            let tuck = min(reach, max(0, abs(joint.x - torso.width / 2) - 3 * density))
            let dx = Int((CGFloat(reach) * sin(angle) - CGFloat(tuck) * pose.fold).rounded())
            let dy = Int((CGFloat(reach) * cos(angle) * (1 - 0.42 * pose.fold)).rounded())
            let hand = Point(joint.x + side * dx, min(torso.height - 2 * density - 1, joint.y + dy))
            let elbow = Point((joint.x + hand.x) / 2 + side * density, (joint.y + hand.y) / 2)
            result.limb(from: joint, via: elbow, to: hand, fill: fill, gripping: true)
        }
        if pose.fold == 0 { result.overlay(torso) }
        for side in [-1, 1] {
            result.blendJoint(at: torso.joint(side: side, row: row), fill: fill)
        }
        result.finishOutline(removeStranded: true)
        return result.rows
    }

    static func climbingLayers(_ rows: [[Character]], step: ClimbStep, shoulder: Int,
                               armHeight: Int, footHeight: Int, hand: Character, foot: Character, density: Int,
                               onClimb: (PetRig.ClimbPose) -> Void) -> [String] {
        var base = Grid(width: rows[0].count, height: rows.count, limbScale: density)
        base.pixels = rows
        let pose = base.climbing(wall: 1, step: step, shoulder: shoulder, armHeight: armHeight,
                                 footHeight: footHeight, hand: hand, foot: foot)
        if let joints = pose.climbPose { onClimb(joints) }
        return pose.rows
    }

    private typealias Point = PetRig.Point

    private struct Grid {
        var pixels: [[Character]]
        var climbPose: PetRig.ClimbPose?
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
            let rig = PetRig(shoulder: shoulder, armHeight: armHeight, footHeight: footHeight, density: limbScale)
            let joints = rig.climb(on: pixels, wall: wall, step: step)
            let arm = joints.arm, leg = joints.leg
            let grip = joints.grip, shoe = joints.shoe
            let unit = limbScale
            var pose = Grid(width: width, height: height, limbScale: unit)
            pose.climbPose = joints
            pose.limb(from: arm, via: joints.elbow, to: grip, fill: hand, gripping: true)
            pose.limb(from: leg, via: joints.knee, to: shoe, fill: foot, gripping: true)
            // Replace only the wall-facing seam where the paw meets the
            // torso. A diagonal stroke can overlap the seam with its outline.
            for (y, row) in pixels.enumerated() {
                let seam = wall > 0 ? row.lastIndex { $0 != "." } : row.firstIndex { $0 != "." }
                for x in row.indices where row[x] != "." {
                    let column = x + joints.dx
                    let line = y + joints.dy
                    // Check the actual limb mask before the torso covers it.
                    if (row[x] == "E" || row[x] == "m") && pose.filled(x: column, y: line) {
                        joints.markFaceOverlap()
                    }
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
                let features = row.indices.filter { x in
                    if row[x] == "E" || row[x] == "m" { return true }
                    // Move a glint enclosed by the pupil together with the eye.
                    return x > 0 && x + 1 < row.count && row[x - 1] == "E" && row[x + 1] == "E"
                        && (row[x] == "R" || row[x] == "W")
                }
                guard features.allSatisfy({ x in
                    let destination = x + direction
                    return row.indices.contains(destination) && row[destination] != "." && row[destination] != "K"
                }) else { continue }
                for x in features {
                    let behind = x - direction
                    if row[x] == "E", row.indices.contains(behind), !features.contains(behind),
                       row[behind] != ".", row[behind] != "K", row[behind] != "W", row[behind] != "P" {
                        pixels[y][x] = row[behind]
                    } else {
                        pixels[y][x] = eyeBackground
                    }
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
