import Foundation

extension MotionLab {
    static func validate(_ arguments: [String]) {
        guard (1...2).contains(arguments.count) else {
            fail("Usage: --validate-motion <all|climb|action> [pet-id]")
        }
        let actions = Action.allCases.filter {
            arguments[0] == "all" || arguments[0] == $0.rawValue ||
                (arguments[0] == "climb" && $0.surface.isWall)
        }
        guard !actions.isEmpty else { fail("Unknown motion") }

        let target = arguments.count == 2 ? arguments[1] : nil
        var pets = 0
        var frames = 0
        var failures = 0
        func inspect(_ id: String, sprite: Sprite) {
            guard target == nil || target == id else { return }
            pets += 1
            for (size, hunger) in sizes {
                let variant = sprite.variant(hunger)
                for action in actions {
                    let count = action.frameCount
                    let expectedWidth = action.canvasWidth(for: variant)
                    let cycle = action.surface.isWall ? action.climbCycle(variant) : []
                    for frame in 0..<count {
                        frames += 1
                        let rows = action.rows(variant, palette: sprite.palette, frame: frame)
                        func report(_ problem: String) {
                            print("\(id) \(size) \(action.rawValue) frame \(frame + 1): \(problem)")
                            failures += 1
                        }
                        guard rows.count == variant.height, rows.allSatisfy({ $0.count == expectedWidth }),
                              rows.contains(where: { $0.contains { $0 != "." } }) else {
                            report("empty or malformed canvas")
                            continue
                        }
                        if rows.joined().contains(where: { $0 != "." && sprite.palette[$0] == nil }) {
                            report("missing palette color")
                        }
                        guard action.surface.isWall else { continue }
                        guard cycle.count == count else {
                            report("missing climb pose")
                            break
                        }
                        let pose = cycle[frame]
                        let previous = cycle[(frame + count - 1) % count]
                        for issue in climbIssues(pose, after: previous) { report(issue) }
                        for point in [pose.arm, pose.leg, pose.grip, pose.shoe] {
                            let p = pose.project(point, on: action.surface, width: variant.width)
                            if !rows.indices.contains(p.y) || !(0..<variant.width).contains(p.x) ||
                                Array(rows[p.y])[p.x] == "." {
                                report("joint outside silhouette at (\(p.x), \(p.y))")
                            }
                        }
                    }
                }
            }
        }
        for pet in Catalog.all { inspect(pet.id, sprite: pet.sprite) }
        for pet in CustomAppSprites.all { inspect(pet.id, sprite: pet.sprite) }
        guard pets > 0 else { fail("Unknown pet ID") }
        print("\(pets) pets, \(sizes.count) sizes, \(frames) frames, \(failures) issues")
        if failures > 0 { exit(EXIT_FAILURE) }
    }

    static func climbIssues(_ pose: PetRig.ClimbPose, after previous: PetRig.ClimbPose) -> [String] {
        var issues: [String] = []
        func lengthSquared(_ a: PetRig.Point, _ b: PetRig.Point) -> Int {
            let x = a.x - b.x
            let y = a.y - b.y
            return x * x + y * y
        }
        if lengthSquared(pose.arm, pose.grip) > pose.armLength * pose.armLength {
            issues.append("arm exceeds reach")
        }
        if lengthSquared(pose.leg, pose.shoe) > pose.legLength * pose.legLength {
            issues.append("leg exceeds reach")
        }
        let unit = pose.density
        if pose.overlapsFace {
            issues.append("limb intersects a facial feature")
        }
        if pose.shoe.y - pose.grip.y <= 4 * unit {
            issues.append("hand and foot overlap")
        }
        // The largest authored change between adjacent grip targets is two logical pixels.
        // Allow a third pixel for the change in reach as the body shifts toward the wall.
        if abs(pose.grip.y - previous.grip.y) > 3 * unit || abs(pose.shoe.y - previous.shoe.y) > 3 * unit {
            issues.append("abrupt contact movement")
        }
        if abs(pose.dx - previous.dx) > 2 * unit || abs(pose.dy - previous.dy) > 2 * unit {
            issues.append("abrupt torso movement")
        }
        return issues
    }
}
