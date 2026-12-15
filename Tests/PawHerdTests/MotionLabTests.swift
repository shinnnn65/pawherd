import XCTest
@testable import PawHerd

final class MotionLabTests: XCTestCase {
    func testTimingUsesExactBoundariesAndHoldsLastFrame() {
        let once = MotionTiming(milliseconds: [120, 50, 280], repeats: false)
        let loop = MotionTiming(milliseconds: [120, 50, 280], repeats: true)
        XCTAssertEqual(once.sample(at: 119).frame, 0)
        XCTAssertEqual(once.sample(at: 120).frame, 1)
        XCTAssertEqual(once.sample(at: 170).frame, 2)
        XCTAssertFalse(once.sample(at: 449).finished)
        XCTAssertTrue(once.sample(at: 450).finished)
        XCTAssertEqual(once.sample(at: 1020).frame, 2)
        XCTAssertEqual(loop.sample(at: 450).frame, 0)
        XCTAssertEqual(loop.sample(at: 1020).frame, 1)
    }

    func testFaceCollisionUsesLimbPixelsInsteadOfOnlyHeight() throws {
        func solve(eyeColumn: Int) throws -> PetRig.ClimbPose {
            var rows = Array(repeating: Array("....BBBBBBBBBBBBBBBB...."), count: 30)
            rows[12][eyeColumn] = "E"
            var result: PetRig.ClimbPose?
            _ = SpriteMotionArtwork.climbingLayers(rows, step: ClimbStep.clip[0], shoulder: 12,
                armHeight: 6, footHeight: 4, hand: "B", foot: "B", density: 1) { result = $0 }
            return try XCTUnwrap(result)
        }
        XCTAssertFalse(try solve(eyeColumn: 10).overlapsFace)
        XCTAssertTrue(try solve(eyeColumn: 19).overlapsFace)
    }

    func testLayeredOverlayFollowsMirroredScaledAndReversedArtwork() throws {
        let variant = CustomAppSprites.notesSprite.skinny
        let left = MotionLab.Action.leftUp.climbCycle(variant)
        let right = MotionLab.Action.rightDown.climbCycle(variant)
        XCTAssertEqual(left.count, 8)
        XCTAssertEqual(right.count, 8)
        for (a, b) in zip(left, right.reversed()) {
            let grip = a.project(a.grip, on: .leftWall, width: variant.width)
            let opposite = b.project(b.grip, on: .rightWall, width: variant.width)
            XCTAssertEqual(grip.y, opposite.y)
            XCTAssertEqual(grip.x + opposite.x, variant.width - 1)
            XCTAssertLessThan(grip.x, variant.width / 2)
        }
    }

    func testWeatherPosesPreserveFacesAndPaletteAcrossBodySizes() {
        let poses = [
            WeatherPose(leftArm: 115, rightArm: 115, leftLift: 0.8, rightLift: 0.7, stance: 0.85),
            WeatherPose(leftArm: 48, rightArm: 126, leftLift: 0.9, stance: 0.5),
            WeatherPose(leftArm: 3, rightArm: 3, leftLift: 1, rightLift: 1, stance: 0.7, fold: 1)
        ]
        let pets = Catalog.all.map { ($0.id, $0.sprite) } + CustomAppSprites.all.map { ($0.id, $0.sprite) }
        for (id, sprite) in pets {
            for (size, hunger) in MotionLab.sizes {
                let variant = sprite.variant(hunger)
                let neutral = variant.weatherRows(WeatherPose(), false)
                let eyes = neutral.joined().filter { $0 == "E" }.count
                for pose in poses {
                    let rows = variant.weatherRows(pose, false)
                    let label = "\(id) \(size) \(pose)"
                    XCTAssertNotEqual(rows, neutral, label)
                    XCTAssertEqual(rows.joined().filter { $0 == "E" }.count, eyes, label)
                    XCTAssertTrue(rows.joined().allSatisfy { $0 == "." || sprite.palette[$0] != nil }, label)
                }
            }
        }
    }
}
