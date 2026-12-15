import Foundation

/// Measurements in the local source grid, shared by ordinary and layered artwork.
struct PetRig {
    struct Point {
        var x: Int
        var y: Int
        init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    }

    // Keep the solved points beside the cached pose so diagnostics see the exact
    // frame used by the renderer. Layered artwork mirrors and scales after solving.
    final class ClimbPose {
        let dx, dy: Int
        let arm, leg, grip, shoe: Point
        let armLength, legLength: Int
        let sourceWidth, wall, density: Int
        private(set) var overlapsFace = false

        init(dx: Int, dy: Int, arm: Point, leg: Point, grip: Point, shoe: Point,
             armLength: Int, legLength: Int, sourceWidth: Int, wall: Int, density: Int) {
            self.dx = dx
            self.dy = dy
            self.arm = arm
            self.leg = leg
            self.grip = grip
            self.shoe = shoe
            self.armLength = armLength
            self.legLength = legLength
            self.sourceWidth = sourceWidth
            self.wall = wall
            self.density = density
        }

        func markFaceOverlap() {
            overlapsFace = true
        }

        var elbow: Point { Point((arm.x + grip.x) / 2, (arm.y + grip.y) / 2) }
        var knee: Point { Point((leg.x + shoe.x) / 2, (leg.y + shoe.y) / 2 - density) }

        func project(_ point: Point, on surface: BorderSurface, width: Int) -> Point {
            let mirror = (wall < 0) != (surface == .leftWall)
            let column = mirror ? sourceWidth - 1 - point.x : point.x
            return Point((2 * column + 1) * width / (2 * sourceWidth), point.y)
        }
    }

    let shoulder: Int
    let armHeight: Int
    let footHeight: Int
    let density: Int

    // The far limbs and accessories can change the silhouette on each baked frame.
    func climb(on pixels: [[Character]], wall: Int, step: ClimbStep) -> ClimbPose {
        let unit = density
        let width = pixels[0].count
        let height = pixels.count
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
            var best = Point(width / 2 + wall, row)
            var score = Int.max
            for y in candidates {
                let line = pixels[y]
                let seam = wall < 0 ? line.firstIndex { $0 != "." } : line.lastIndex { $0 != "." }
                guard let x = seam else { continue }
                let distance = abs(x - edge) + abs(y - row)
                if distance < score {
                    score = distance
                    best = Point(x, y)
                }
            }
            return Point(best.x, best.y + dy)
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
        return ClimbPose(dx: dx, dy: dy, arm: arm, leg: leg, grip: grip, shoe: shoe,
                         armLength: armLength, legLength: legLength, sourceWidth: width,
                         wall: wall, density: unit)
    }
}
