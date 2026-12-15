import Foundation

/// All part origins and pivots are expressed in the neutral pose's pixel canvas.
struct LayeredPetArtwork {
    enum Role { case body, hand, wing, foot }
    struct Part {
        let role: Role
        let side, x, y, pivotX, pivotY: Int
        let pixels: [[Character]]
        init(_ role: Role, side: Int, x: Int, y: Int, pivotX: Int, pivotY: Int, rows: [String]) {
            self.role = role
            self.side = side
            self.x = x
            self.y = y
            self.pivotX = pivotX
            self.pivotY = pivotY
            pixels = rows.map(Array.init)
        }
    }

    let width, height, density: Int
    let parts: [Part]

    var neutralRows: [String]? = nil
    var ceilingContact: Int? = nil
    var footLift: Int = 4
    var gripAngle: Int = 155

    enum Action { case idle, walk, climb, hang, held }
    var gripRow: Int { ceilingContact ?? (height * 2 / 5) }

    func rows(_ action: Action, frame: Int = 0, mirror: Bool = false,
              weather: WeatherPose? = nil, onClimb: (PetRig.ClimbPose) -> Void = { _ in }) -> [String] {
        if action == .idle, weather == nil, let neutralRows {
            return mirror ? neutralRows.map { String($0.reversed()) } : neutralRows
        }
        var grid = Array(repeating: Array(repeating: Character("."), count: width), count: height)
        let phase = [0, 1, 0, -1][frame % 4]
        let gripSide = frame < 2 ? -1 : 1
        for part in parts {
            let side = part.side
            if action == .climb && side == 1 && (part.role == .hand || part.role == .foot) { continue }
            var angle = 0, dy = 0
            switch (action, part.role) {
            case (.walk, .foot): dy = min(0, phase * side * min(3, footLift))
            case (.walk, .hand): angle = phase * side * 9
            case (.walk, .wing): angle = phase * side * 3
            case (.held, .wing): angle = -side * (23 + phase * 7)
            case (.held, .foot): dy = -footLift + phase * side
            case (.held, .hand): angle = -side * (8 + phase * 5)
            case (.hang, .hand): angle = side == gripSide ? -side * gripAngle : -side * (12 + phase * 7)
            case (.hang, .wing): angle = side * (side == gripSide ? 9 : -8)
            case (.climb, .hand): angle = 15
            case (.climb, .wing): angle = side * 10
            case (.climb, .foot), (.hang, .foot): angle = side * (10 + phase * 7)
            default: break
            }
            if let weather {
                let arm = side < 0 ? weather.leftArm : weather.rightArm
                switch part.role {
                case .hand: angle = -side * Int((arm - 32 * weather.fold).rounded())
                case .wing: angle = -side * Int((arm / 3).rounded())
                case .foot: dy = -Int((weather.lift(side) * CGFloat(footLift)).rounded())
                case .body: break
                }
            }
            // Inverse nearest-neighbour sampling keeps rotated pixel parts solid.
            let a = Double(angle) * .pi / 180, c = cos(a), s = sin(a)
            let hw = part.pixels[0].count, hh = part.pixels.count
            let corners = [(0,0),(hw,0),(0,hh),(hw,hh)].map { point -> (Int,Int) in
                let x = Double(part.x + point.0 - part.pivotX), y = Double(part.y + point.1 - part.pivotY)
                return (part.pivotX + Int((x*c-y*s).rounded()), part.pivotY + Int((x*s+y*c).rounded()))
            }
            let xs = corners.map { $0.0 }, ys = corners.map { $0.1 }
            var ink: [(Int,Int,Character)] = []
            for y in (ys.min()!-1)...(ys.max()!+1) {
                for x in (xs.min()!-1)...(xs.max()!+1) {
                    let u = Double(x-part.pivotX), v = Double(y-part.pivotY)
                    let i = Int((u*c+v*s).rounded()) + part.pivotX-part.x
                    let j = Int((v*c-u*s).rounded()) + part.pivotY-part.y
                    if (0..<hw).contains(i), (0..<hh).contains(j), part.pixels[j][i] != "." {
                        ink.append((x,y,part.pixels[j][i]))
                    }
                }
            }
            // Stretch from the joint to the contact, keeping the shoulder attached.
            let reachUp = action == .hang && part.role == .hand && side == gripSide
            let reachY = reachUp ? Double(part.pivotY - gripRow) /
                Double(max(1, part.pivotY - (ink.map { $0.1 }.min() ?? part.pivotY))) : 1
            for (x,y,ch) in ink {
                let row = dy + part.pivotY + Int((Double(y-part.pivotY) * reachY).rounded())
                // Cover the complete transformed cell when extending a gripping hand.
                for yy in row..<(row + max(1, Int(ceil(reachY)))) where (0..<height).contains(yy) {
                    if (0..<width).contains(x) { grid[yy][x] = ch }
                }
            }
        }
        let rows: [String]
        if action == .climb {
            let grip = parts.first { $0.role == .hand && $0.side == 1 }
            let shoe = parts.first { $0.role == .foot && $0.side == 1 }
            func color(_ part: Part?) -> Character {
                part?.pixels.joined().first { $0 != "." && $0 != "K" } ?? "K"
            }
            rows = SpriteMotionArtwork.climbingLayers(grid, step: ClimbStep.clip[frame],
                shoulder: grip?.pivotY ?? height / 2,
                armHeight: grip?.pixels.count ?? 0, footHeight: shoe?.pixels.count ?? 0,
                hand: color(grip), foot: color(shoe), density: density, onClimb: onClimb)
        } else {
            rows = grid.map { String($0) }
        }
        return mirror ? rows.map { String($0.reversed()) } : rows
    }
}
