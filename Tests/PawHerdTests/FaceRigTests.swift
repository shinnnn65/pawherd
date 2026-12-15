import XCTest
@testable import PawHerd

final class FaceRigTests: XCTestCase {
    func testDesktopFaceCoverageAcrossSizes() {
        let samples = Catalog.all.map { ($0.id, $0.sprite) } + CustomAppSprites.all.map { ($0.id, $0.sprite) }
        for (name, sprite) in samples {
            for (size, hunger) in MotionLab.sizes {
                let variant = sprite.variant(hunger)
                for rows in [variant.standing, variant.heldRows(near: .floor, frame: 0),
                             variant.rows(surface: .leftWall, frame: 1), variant.rows(surface: .rightWall, frame: 2)] {
                    let rig = FaceRig(rows: rows, palette: sprite.palette)
                    if rows.contains(where: { $0.contains("E") || $0.contains("e") }) {
                        XCTAssertNotNil(rig, "\(name) \(size)")
                    }
                }
            }
        }
    }

    func testCursorLeadsTurnAndRelaxes() {
        let world = PetWorld { [] }
        world.updateScreens([CGRect(x: 0, y: 0, width: 900, height: 600)])
        let pet = Pet(def: Catalog.all[0])
        pet.state = .idle
        pet.stateTimer = 10
        pet.blinkTimer = 6
        pet.x = 350
        world.pets = [pet]
        func snapshot() -> PetRenderSnapshot { PetRenderSnapshot(pet: pet, world: world, scale: 2) }
        let cursor = CGPoint(x: pet.cx - 130, y: pet.cy)
        let original = snapshot()
        for _ in 0..<5 {
            world.updateHover(globalMouse: cursor)
            world.tick(0.04)
        }
        XCTAssertEqual(pet.facing, 1)
        XCTAssertEqual(snapshot().spriteKey.gaze.x, -2)
        XCTAssertNotEqual(snapshot().atlasKey, original.atlasKey)
        XCTAssertNotEqual(snapshot().makeRows(), original.makeRows())
        for _ in 0..<7 { world.tick(0.04) }
        XCTAssertEqual(pet.facing, -1)
        XCTAssertEqual(snapshot().spriteKey.gaze.x, -2)
        for _ in 0..<44 {
            world.updateHover(globalMouse: cursor)
            world.tick(0.04)
        }
        XCTAssertEqual(snapshot().spriteKey.gaze, EyeOffset())
    }

    func testIncomingSnowballOverridesCursorAndSleepClearsGaze() {
        let world = PetWorld { [] }
        let pet = Pet(def: Catalog.all[0])
        let other = Pet(def: Catalog.all[1])
        pet.state = .idle
        other.x = 90
        let active = [pet, other]
        world.updateGaze(active, dt: 0.2)
        XCTAssertGreaterThan(pet.gaze.offset.x, 0)
        world.updateHover(globalMouse: CGPoint(x: pet.cx - 100, y: pet.cy))
        world.updateGaze(active, dt: 0.2)
        XCTAssertLessThan(pet.gaze.offset.x, 0)
        other.particles = [Particle(x: pet.cx, y: pet.cy + 110, vx: 0, vy: 0, life: 1,
                                    kind: .snowball, targetPetID: pet.def.id)]
        world.updateGaze(active, dt: 0.2)
        XCTAssertEqual(pet.gaze.offset, EyeOffset(x: 0, y: -1))
        pet.state = .sleep
        world.updateGaze(active, dt: 0.2)
        XCTAssertEqual(pet.gaze.offset, EyeOffset())
    }

    func testTouchReactionsAndCacheKeys() {
        let world = PetWorld { [] }
        world.updateScreens([CGRect(x: 0, y: 0, width: 900, height: 600)])
        let pet = Pet(def: Catalog.all[0])
        world.pets = [pet]
        pet.state = .idle
        pet.x = 200
        pet.y = 0
        func snapshot() -> PetRenderSnapshot { PetRenderSnapshot(pet: pet, world: world, scale: 2) }
        let idle = snapshot()
        pet.pettingTimer = 1
        let happy = snapshot()
        pet.petHoldDuration = 0.3
        let content = snapshot()
        XCTAssertEqual(happy.spriteKey.expression, .happy)
        XCTAssertEqual(content.spriteKey.expression, .content)
        XCTAssertNotEqual(happy.makeRows(), content.makeRows())
        XCTAssertNotEqual(happy.atlasKey, content.atlasKey)
        XCTAssertNotEqual(idle.spriteKey, happy.spriteKey)
        world.handleMouseDown(globalPt: CGPoint(x: pet.cx, y: pet.cy))
        let point = CGPoint(x: 300, y: 160)
        world.handleMouseDragged(globalPt: point)
        world.handleMouseDragged(globalPt: point)
        XCTAssertEqual(snapshot().spriteKey.expression, .surprised)
        XCTAssertEqual(pet.particles.filter { $0.kind == .exclamation }.count, 1)
        for _ in 0..<20 { world.tick(0.04) }
        XCTAssertEqual(snapshot().spriteKey.expression, .nervous)
        XCTAssertFalse(pet.particles.contains { $0.kind == .exclamation })
        for _ in 0..<20 { world.tick(0.04) }
        XCTAssertEqual(snapshot().spriteKey.expression, .sad)
        world.handleMouseUp(globalPt: point)
        XCTAssertEqual(snapshot().spriteKey.expression, .surprised)
        for _ in 0..<25 where !pet.grounded { world.tick(0.04) }
        XCTAssertEqual(snapshot().spriteKey.expression, .dizzy)
        for _ in 0..<12 { world.tick(0.04) }
        XCTAssertEqual(snapshot().spriteKey.expression, .neutral)
    }

    func testExpressionsPreserveBodyAndRestoreOriginalFace() throws {
        let sprites = [Sprites.claude, Sprites.codex, CustomAppSprites.deepseekSprite,
                       CustomAppSprites.wechatSprite, CustomAppSprites.chromeSprite, CustomAppSprites.finderSprite]
        for sprite in sprites {
            for (_, hunger) in MotionLab.sizes {
                let original = sprite.variant(hunger).standing
                let rig = try XCTUnwrap(FaceRig(rows: original, palette: sprite.palette))
                let left = rig.rows(.neutral, gaze: EyeOffset(x: -2, y: -1))
                let right = rig.rows(.neutral, gaze: EyeOffset(x: 2, y: 1))
                XCTAssertNotEqual(left, right)
                let poses = PetExpression.allCases.map { rig.rows($0) }
                XCTAssertEqual(Set(poses).count, 12)
                XCTAssertNotEqual(rig.rows(.neutral, blinking: true), original)
                XCTAssertEqual(rig.rows(.neutral), original)
                for pose in poses + [left, right] {
                    XCTAssertEqual(pose.count, original.count)
                    for (row, source) in zip(pose, original) {
                        XCTAssertEqual(row.count, source.count)
                        for (new, old) in zip(row, source) where new != old {
                            XCTAssertFalse([".", "K"].contains(old))
                            XCTAssertNotNil(sprite.palette[new])
                        }
                    }
                }
            }
        }
    }
}
