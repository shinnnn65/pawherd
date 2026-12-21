import AppKit
import Foundation
import XCTest
@testable import PawHerd

final class PetBehaviorTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 900, height: 700)
    private let off: [PetActivity: PetActivityRule] = Dictionary(uniqueKeysWithValues:
        PetActivity.allCases.map { ($0, PetActivityRule(duration: 1...1, weight: 0)) })

    func testNestDropRestoresOnSameDisplayAfterRestartAndReconnect() throws {
        let suite = "NestPlacementTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let external = CGRect(x: -1200, y: 60, width: 1200, height: 800)
        let world = PetWorld()
        world.onNestPlaced = { $0.save(to: defaults) }
        world.updateScreens([screen, external], displayIDs: ["main", "external"])
        let start = CGPoint(x: world.nestPos.x + 10, y: world.nestPos.y + 10)
        world.handleMouseDown(globalPt: start, modifiers: [])
        let drop = CGPoint(x: external.minX + (external.width - world.nestW) / 4 + 10, y: 300)
        world.handleMouseDragged(globalPt: drop)
        world.handleMouseUp(globalPt: drop)
        XCTAssertTrue(world.nestFalling)

        let restored = PetWorld()
        restored.nestPlacement = try XCTUnwrap(PetWorld.NestPlacement.load(from: defaults))
        restored.updateScreens([screen, external], displayIDs: ["main", "external"])
        XCTAssertEqual(restored.nestPos.x, drop.x - 10, accuracy: 0.001)
        XCTAssertEqual(restored.nestPos.y, external.minY + 2)
        XCTAssertFalse(restored.nestFalling)

        restored.updateScreens([screen], displayIDs: ["main"])
        XCTAssertTrue(screen.contains(restored.nestPos))
        let moved = CGRect(x: 900, y: -120, width: 1600, height: 900)
        restored.updateScreens([moved, screen], displayIDs: ["external", "main"])
        XCTAssertEqual(restored.nestPos.x, moved.minX + (moved.width - restored.nestW) / 4, accuracy: 0.001)
        XCTAssertEqual(restored.nestPos.y, moved.minY + 2)
    }

    func testBehaviorOverridesAndBreakAfterWalking() {
        let defaults = PetBehavior()
        let behavior = PetBehavior(globalOverrides: [.walk: .init(duration: 1...2, weight: 100)],
                                   petOverrides: ["codex": [.walk: .init(duration: 3...4, weight: 20)]])
        XCTAssertEqual(defaults.rule(for: .nap, petID: "claude").duration, 18...30)
        XCTAssertEqual(behavior.rule(for: .walk, petID: "claude").duration, 1...2)
        XCTAssertEqual(behavior.rule(for: .walk, petID: "codex").duration, 3...4)
        for roll in stride(from: 0.0, to: 1.0, by: 0.05) {
            let next = behavior.choose(petID: "codex", after: .walk, surface: .floor, working: true,
                                       sleepy: false, standingOnPet: false, canTryEdgeLeap: true, roll: roll)
            XCTAssertFalse([.walk, .jump, .edgeLeap].contains(next))
        }
    }

    func testNapStretchesOnWakeAndInputCanInterrupt() {
        var rules = off
        rules[.nap] = .init(duration: 18...18, weight: 1)
        let world = PetWorld(behavior: PetBehavior(globalOverrides: rules)) { [] }
        world.updateScreens([screen])
        let pet = Pet(def: Catalog.all[0])
        pet.x = 180
        pet.state = .idle
        world.pets = [pet]
        tick(world)
        XCTAssertEqual(pet.state, .sleep)
        XCTAssertEqual(pet.stateTimer, 18)
        world.clickPet(pet)
        // A poke can wake the pet with a jump, a sprint, or a faint.
        XCTAssertNotEqual(pet.state, .sleep)
        XCTAssertFalse(pet.particles.isEmpty)

        let options = PetBehavior()
        XCTAssertEqual(options.choose(petID: pet.def.id, after: .nap, surface: .floor,
                                      working: false, sleepy: false, standingOnPet: false,
                                      canTryEdgeLeap: false, roll: 0), .stretch)
        XCTAssertNotEqual(options.choose(petID: pet.def.id, after: .idle, surface: .ceiling,
                                         working: false, sleepy: true, standingOnPet: false,
                                         canTryEdgeLeap: false, roll: 0.99), .nap)
    }

    func testOverlayTilesFollowPetAcrossScreensAndClearOnReturn() throws {
        let left = CGRect(x: 0, y: 0, width: 768, height: 512)
        let right = left.offsetBy(dx: left.width, dy: 0)
        let world = PetWorld { [] }
        world.updateScreens([left, right])
        world.nestPos = CGPoint(x: 32, y: 16)

        let pet = Pet(def: Catalog.all[0])
        pet.x = left.maxX - 5
        pet.y = 120
        world.pets = [pet]
        let leftView = ScreenOverlayView(frame: left, world: world, screenOrigin: left.origin, usesTiles: true)
        let rightView = ScreenOverlayView(frame: left, world: world, screenOrigin: right.origin, usesTiles: true)
        leftView.renderFrame()
        rightView.renderFrame()
        XCTAssertEqual(leftView.subviews.count, 2)
        XCTAssertEqual(rightView.subviews.count, 1)
        let tile = try XCTUnwrap(rightView.subviews.first)
        XCTAssertNil(tile.hitTest(CGPoint(x: 20, y: 120)))
        let bitmap = try XCTUnwrap(tile.bitmapImageRepForCachingDisplay(in: tile.bounds))
        tile.cacheDisplay(in: tile.bounds, to: bitmap)
        XCTAssertTrue((0..<min(96, bitmap.pixelsWide)).contains { x in
            stride(from: 0, to: bitmap.pixelsHigh, by: 4).contains { y in
                (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5
            }
        })

        tile.needsDisplay = false
        rightView.renderFrame()
        XCTAssertFalse(tile.needsDisplay)

        pet.x = right.minX + 100
        leftView.renderFrame()
        rightView.renderFrame()
        XCTAssertEqual(leftView.subviews.count, 1)
        XCTAssertEqual(rightView.subviews.count, 1)

        func paintedPixels() throws -> Int {
            let image = try XCTUnwrap(tile.bitmapImageRepForCachingDisplay(in: tile.bounds))
            tile.cacheDisplay(in: tile.bounds, to: image)
            var count = 0
            for x in stride(from: 0, to: image.pixelsWide, by: 4) {
                for y in stride(from: 0, to: image.pixelsHigh, by: 4) {
                    if (image.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5 { count += 1 }
                }
            }
            return count
        }

        let petPixels = try paintedPixels()
        pet.say("桌面气泡")
        rightView.renderFrame()
        XCTAssertGreaterThan(try paintedPixels(), petPixels)
        tile.needsDisplay = false
        rightView.renderFrame()
        XCTAssertFalse(tile.needsDisplay)
        pet.bubble = nil
        rightView.renderFrame()
        XCTAssertEqual(try paintedPixels(), petPixels)

        world.sendToNest(pet, immediate: true)
        leftView.renderFrame()
        rightView.renderFrame()
        XCTAssertEqual(leftView.subviews.count, 1)
        XCTAssertTrue(rightView.subviews.isEmpty)
    }

    func testPetSpaceKeepsTheBackdropWhenAnIndoorPetLeaves() throws {
        _ = NSApplication.shared
        let world = PetWorld { [] }
        let indoors = Pet(def: Catalog.all[0])
        let outdoors = Pet(def: Catalog.all[1])
        indoors.inNest = true
        world.pets = [indoors, outdoors]
        let room = PetRoomCanvasView(world: world)
        room.frame = CGRect(x: 0, y: 0, width: 780, height: 420)
        room.syncPets(world.pets, selectedID: indoors.def.id)
        room.layoutSubtreeIfNeeded()
        let backdrop = try XCTUnwrap(room.subviews.first)
        let petLayer = try XCTUnwrap(room.subviews.dropFirst(2).first)
        XCTAssertEqual(petLayer.subviews.count, 1)
        XCTAssertNil(backdrop.hitTest(CGPoint(x: 10, y: 10)))
        func backdropImage() throws -> Data {
            let rep = try XCTUnwrap(backdrop.bitmapImageRepForCachingDisplay(in: backdrop.bounds))
            backdrop.cacheDisplay(in: backdrop.bounds, to: rep)
            XCTAssertEqual(rep.colorAt(x: 16, y: 16)?.alphaComponent, 1)
            return try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        }
        let before = try backdropImage()

        indoors.inNest = false
        room.syncPets(world.pets, selectedID: indoors.def.id)
        XCTAssertTrue(petLayer.subviews.isEmpty)
        XCTAssertTrue(room.subviews.first === backdrop)
        XCTAssertEqual(try backdropImage(), before)
    }

    func testWindowQueriesSpeedUpForFallingPetsAndPauseWhenTheyReturn() {
        var queryCount = 0
        let world = PetWorld(behavior: PetBehavior(globalOverrides: off)) {
            queryCount += 1
            return []
        }
        world.updateScreens([screen])
        let pet = Pet(def: Catalog.all[0])
        pet.x = 180
        pet.y = screen.minY
        pet.state = .idle
        world.pets = [pet]
        tick(world)
        XCTAssertEqual(queryCount, 1)
        tick(world, frames: 4)
        XCTAssertEqual(queryCount, 1)

        pet.y = 240
        pet.state = .fall
        tick(world)
        XCTAssertEqual(queryCount, 2)
        tick(world, frames: 2)
        XCTAssertEqual(queryCount, 3)

        world.sendToNest(pet, immediate: true)
        tick(world, frames: 15)
        XCTAssertEqual(queryCount, 3)
    }

    func testEverySpriteCanCompressAndSupportAnotherPet() {
        for def in Catalog.all {
            for hunger in [HungerState.skinny, .normal, .chubby] {
                let world = PetWorld { [] }
                world.updateScreens([screen])
                let base = Pet(def: def)
                switch hunger {
                case .skinny: break
                case .normal: base.stats = AgentStats(sessions: 1, tokens: 0, lastActive: Date())
                case .chubby: base.stats = AgentStats(sessions: 1, tokens: 1, lastActive: Date())
                }
                XCTAssertEqual(base.hunger, hunger)
                base.x = 170
                base.state = .walk
                base.stateTimer = 60
                let top = pet(on: base)
                let originalCenter = base.cx
                world.pets = [base, top]
                tick(world, frames: 24)

                XCTAssertEqual(base.state, .idle, def.id)
                XCTAssertEqual(base.cx, originalCenter, accuracy: 0.001)
                XCTAssertEqual(base.h, base.spriteH * (1 - 0.68 / 2.3), accuracy: 0.001)
                XCTAssertEqual(top.y, base.top, accuracy: 0.001)
                XCTAssertTrue(top.standingOn === base)
                world.clickPet(base)
                XCTAssertEqual(base.state, .idle)
                XCTAssertFalse(base.particles.isEmpty)
            }
        }
    }

    func testSpriteFramesShareTheirCanvasAndPalette() {
        for def in Catalog.all {
            let sprite = def.sprite
            XCTAssertLessThan(sprite.skinny.width, sprite.chubby.width, def.id)
            let standing = sprite.normal.standing.filter { $0.contains { $0 != "." } }
            XCTAssertGreaterThanOrEqual(standing.count, 27, def.id)
            for variant in [sprite.normal, sprite.chubby, sprite.skinny] {
                assertCleanFace(variant.standing, id: def.id)
                if let resting = variant.resting { assertCleanFace(resting, id: def.id) }
                for surface in BorderSurface.allCases {
                    for facing: CGFloat in [-1, 1] {
                        for frame in 0..<SpriteMotionArtwork.frameCount(on: surface) {
                            for eyesClosed in [false, true] {
                                let rows = variant.rows(surface: surface, facing: facing, frame: frame,
                                                        eyesClosed: eyesClosed)
                                XCTAssertEqual(rows.count, variant.height, def.id)
                                XCTAssertTrue(rows.allSatisfy { $0.count == variant.width }, def.id)
                                let characters = Set(rows.joined()).subtracting(["."])
                                XCTAssertTrue(characters.allSatisfy { sprite.palette[$0] != nil }, def.id)
                                if surface.isWall {
                                    let contacts = rows.map {
                                        (surface == .leftWall ? $0.first : $0.last) != "."
                                    }
                                    let contactStarts = contacts.indices.filter { index in
                                        contacts[index] && (index == 0 || !contacts[index - 1])
                                    }
                                    XCTAssertEqual(contactStarts.count, 2, def.id)
                                    assertContinuousWallPose(rows, id: def.id)
                                } else if surface == .floor {
                                    XCTAssertTrue(rows.last?.contains(where: { $0 != "." }) == true, def.id)
                                }
                            }
                        }
                    }
                }
            }
        }
        let walk = (0..<SpriteMotionArtwork.frameCount).map { Sprites.antigravity.normal.rows(frame: $0) }
        XCTAssertEqual(Set(walk).count, 4)
        XCTAssertNotNil(Sprites.antigravity.normal.resting)
    }

    func testMotionPlayerKeepsFractionalTravelAndResetsAtCorners() {
        let pet = Pet(def: Catalog.all[0])
        pet.surface = .leftWall
        let count = ClimbStep.clip.count
        pet.motionPlayer.advance(by: 3, perFrame: 2, count: count)
        XCTAssertEqual(pet.frame, 1)
        pet.motionPlayer.advance(by: 2, perFrame: 4, count: count)
        XCTAssertEqual(pet.frame, 2)
        pet.motionPlayer.advance(by: 27, perFrame: 2, count: count)
        XCTAssertEqual(pet.frame, 7)

        pet.surface = .ceiling
        XCTAssertEqual(pet.frame, 0)
        pet.motionPlayer.advance(by: 0.125, perFrame: 0.25, count: SpriteMotionArtwork.frameCount)
        XCTAssertEqual(pet.frame, 0)
    }

    func testClimbKeepsPawBelowGroundedFace() throws {
        let sprite = Sprites.antigravity
        for variant in [sprite.skinny, sprite.normal, sprite.chubby] {
            for wall in [BorderSurface.leftWall, .rightWall] {
                for facing: CGFloat in [-1, 1] {
                    for frame in 0..<SpriteMotionArtwork.frameCount(on: wall) {
                        let rows = variant.rows(surface: wall, facing: facing, frame: frame)
                        let mouth = try XCTUnwrap(rows.lastIndex { $0.contains("m") })
                        let contact = try XCTUnwrap(rows.firstIndex {
                            (wall == .leftWall ? $0.first : $0.last) != "."
                        })
                        XCTAssertGreaterThanOrEqual(contact - mouth, 4, "frame \(frame)")
                    }
                }
            }
        }
    }

    func testClimbingPawsJoinTorsoAcrossOutline() {
        for surface in [BorderSurface.leftWall, .rightWall] {
            for frame in 0..<SpriteMotionArtwork.frameCount(on: surface) {
                let rows = Sprites.codex.normal.rows(surface: surface, frame: frame)
                let grid = rows.map { surface == .leftWall ? Array($0) : Array($0.reversed()) }
                // Follow the colored interior from the wall toward the torso.
                // Each paw needs a continuous bridge through the old body outline.
                for start in grid.indices where grid[start][0] != "." && (start == 0 || grid[start - 1][0] == ".") {
                    var connected: Set<Int> = [start + 1]
                    for x in 1...9 {
                        connected = Set(grid.indices.filter { y in
                            grid[y][x] != "." && grid[y][x] != "K" &&
                                (connected.contains(y) || connected.contains(y - 1) || connected.contains(y + 1))
                        })
                    }
                    XCTAssertFalse(connected.isEmpty, "frame \(frame), contact \(start)")
                }
            }
        }
    }

    func testClimbKeepsShortGripsOnBothWalls() throws {
        for sprite in [Sprites.codex, Sprites.cursor, CustomAppSprites.wecomSprite, CustomAppSprites.notesSprite] {
            for surface in [BorderSurface.leftWall, .rightWall] {
                let count = SpriteMotionArtwork.frameCount(on: surface)
                XCTAssertEqual(count, 8)
                var grips: [Int] = []
                var headPoses = Set<[String]>()
                for frame in 0..<count {
                    let rows = sprite.normal.rows(surface: surface, facing: 1, frame: frame)
                    let contacts = rows.indices.filter {
                        (surface == .leftWall ? rows[$0].first : rows[$0].last) != "."
                    }
                    let first = try XCTUnwrap(contacts.first)
                    let gap = zip(contacts, contacts.dropFirst()).map { $1 - $0 - 1 }.max() ?? 0
                    XCTAssertGreaterThanOrEqual(gap, rows.count / 4, "frame \(frame)")
                    grips.append(first)
                    headPoses.insert(Array(rows.prefix(rows.count / 3)))
                    // A full-height column of body pixels must stay close to the wall.
                    let grid = rows.map(Array.init)
                    let offsets = 0..<min(10, sprite.normal.width)
                    XCTAssertTrue(offsets.contains { offset in
                        let x = surface == .leftWall ? offset : sprite.normal.width - 1 - offset
                        return grid.filter { $0[x] != "." }.count >= rows.count / 3
                    })
                    XCTAssertEqual(rows, sprite.normal.rows(surface: surface, facing: -1, frame: count - 1 - frame))
                }
                XCTAssertGreaterThan(headPoses.count, 1)
                // Short torsos shorten the pull to leave room under the chin.
                XCTAssertGreaterThan(Set(grips).count, 1)
                XCTAssertTrue(zip(grips, grips.dropFirst() + [grips[0]]).allSatisfy { abs($0 - $1) <= 3 })
            }
        }
    }

    func testCeilingFramesTransferContactBetweenTwoHands() {
        for def in Catalog.all {
            for hunger in [HungerState.skinny, .normal, .chubby] {
                let variant = def.sprite.variant(hunger)
                XCTAssertGreaterThan(variant.ceilingGripRow, 0, def.id)
                for facing: CGFloat in [-1, 1] {
                    let frames = (0..<SpriteMotionArtwork.frameCount).map {
                        variant.rows(surface: .ceiling, facing: facing, frame: $0)
                    }
                    let half = variant.width / 2
                    let expectedSide = [-Int(facing), -Int(facing), Int(facing), Int(facing)]
                    let gripRow = variant.ceilingGripRow
                    for (frame, rows) in frames.enumerated() {
                        XCTAssertEqual(rows.count, variant.height, def.id)
                        XCTAssertTrue(rows.allSatisfy { $0.count == variant.width }, def.id)
                        XCTAssertTrue(rows.joined().allSatisfy { $0 == "." || def.sprite.palette[$0] != nil }, def.id)
                        XCTAssertTrue(rows.last?.contains(where: { $0 != "." }) == true, def.id)
                        assertContinuousWallPose(rows, id: def.id)
                        // Single short gripping paw contacts `ceilingGripRow` and swaps left/right sides.
                        let topGripSlice = expectedSide[frame] < 0
                            ? rows[gripRow].prefix(half)
                            : rows[gripRow].dropFirst(variant.width - half)
                        XCTAssertTrue(topGripSlice.contains("K"), "\(def.id) frame \(frame)")
                    }
                    XCTAssertEqual(variant.rows(surface: .ceiling, facing: facing), frames[0], def.id)
                }
            }
        }
    }

    func testHeldFramesMoveBothHandsAndFeetForEveryBodyType() {
        for def in Catalog.all {
            for hunger in [HungerState.skinny, .normal, .chubby] {
                let variant = def.sprite.variant(hunger)
                for surface in BorderSurface.allCases {
                    let raisedLeft = variant.heldRows(near: surface, frame: 1)
                    let raisedRight = variant.heldRows(near: surface, frame: 3)
                    for rows in [raisedLeft, raisedRight] {
                        XCTAssertEqual(rows.count, variant.height, def.id)
                        XCTAssertTrue(rows.allSatisfy { $0.count == variant.width }, def.id)
                        XCTAssertTrue(rows.joined().allSatisfy { $0 == "." || def.sprite.palette[$0] != nil }, def.id)
                        assertContinuousWallPose(rows, id: def.id)
                    }
                    let changed = zip(raisedLeft, raisedRight).map { lhs, rhs in
                        zip(lhs, rhs).map { ($0 == ".") != ($1 == ".") }
                    }
                    let splits = [changed.dropLast(8).map { $0 }, Array(changed.suffix(8))]
                    for region in splits {
                        XCTAssertTrue(region.contains { $0.prefix(variant.width / 2).contains(true) }, "\(def.id) \(surface)")
                        XCTAssertTrue(region.contains { $0.suffix(variant.width / 2).contains(true) }, "\(def.id) \(surface)")
                    }
                }
            }
        }
    }

    func testHeldAnimationContinuesWhileMouseIsStillAndStopsOnRelease() {
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let pet = Pet(def: Catalog.all[0])
        pet.x = 180
        pet.y = 120
        world.pets = [pet]
        let pickup = CGPoint(x: pet.cx, y: pet.cy)
        world.handleMouseDown(globalPt: pickup)
        XCTAssertEqual(world.heldFrame(for: pet), 0)
        tick(world, frames: 6)
        XCTAssertEqual(world.heldFrame(for: pet), 1)
        XCTAssertEqual(CGPoint(x: pet.cx, y: pet.cy), pickup)

        let edge = CGPoint(x: screen.maxX - pet.w / 2, y: 320)
        world.handleMouseDragged(globalPt: edge)
        XCTAssertEqual(pet.surface, .rightWall)
        XCTAssertEqual(world.heldFrame(for: pet), 1)
        tick(world, frames: 6)
        XCTAssertEqual(world.heldFrame(for: pet), 2)
        world.handleMouseUp(globalPt: edge)
        XCTAssertNil(world.heldFrame(for: pet))
        XCTAssertEqual(pet.state, .walk)
        XCTAssertEqual(pet.frame, 0)
    }

    func testDragUsesCeilingPoseOnScreenAndUnderWindow() {
        let window = CGRect(x: 300, y: 360, width: 300, height: 140)
        for useWindow in [false, true] {
            let world = PetWorld { useWindow ? [(id: 1, rect: window)] : [] }
            world.updateScreens([screen])
            tick(world)
            let pet = Pet(def: Catalog.all[0])
            pet.stats = AgentStats(sessions: 1, tokens: 0, lastActive: Date().addingTimeInterval(-180))
            pet.x = 180
            pet.y = 120
            world.pets = [pet]
            let edgeY = useWindow ? window.minY : screen.maxY
            let target = CGPoint(x: 360, y: edgeY - pet.h / 2)
            world.handleMouseDown(globalPt: CGPoint(x: pet.cx, y: pet.cy))
            world.handleMouseDragged(globalPt: target)
            XCTAssertEqual(pet.surface, .ceiling)
            XCTAssertEqual(pet.state, .drag)
            XCTAssertEqual(pet.top, edgeY, accuracy: 0.001)
            world.handleMouseUp(globalPt: target)
            XCTAssertEqual(pet.state, .walk)
            XCTAssertEqual(pet.windowGrip?.id, useWindow ? 1 : nil)
            XCTAssertEqual(pet.frame, 0)
            let startX = pet.x
            tick(world, frames: 12)
            XCTAssertEqual(pet.surface, .ceiling)
            XCTAssertEqual(pet.top, edgeY, accuracy: 0.001)
            XCTAssertNotEqual(pet.x, startX)
            XCTAssertEqual(pet.frame, 1)
            let reachX = pet.x
            tick(world, frames: 12)
            XCTAssertEqual(pet.frame, 2)
            XCTAssertEqual(pet.top, edgeY, accuracy: 0.001)
            XCTAssertGreaterThan(abs(pet.x - reachX), abs(reachX - startX))
        }
    }

    func testFastThrowCatchesFirstWindowSideAndClimbs() {
        let first = CGRect(x: 400, y: 200, width: 30, height: 300)
        let second = first.offsetBy(dx: 60, dy: 0)
        for direction in [-1.0, 1.0] {
            let world = PetWorld { [(id: 1, rect: first), (id: 2, rect: second)] }
            world.updateScreens([screen])
            let startX: CGFloat = direction > 0 ? 330 : 560
            let pet = throwPet(in: world, to: CGPoint(x: startX, y: 360), dx: direction * 57)

            // One step can carry the entire pet past the narrow window.
            world.tick(0.18)
            let expected = direction > 0 ? first : second
            XCTAssertEqual(pet.windowGrip?.id, direction > 0 ? 1 : 2)
            XCTAssertEqual(pet.surface, direction > 0 ? .rightWall : .leftWall)
            XCTAssertEqual(pet.state, .walk)
            XCTAssertEqual(pet.vx, 0)
            XCTAssertEqual(pet.vy, 0)
            XCTAssertEqual(direction > 0 ? pet.rect.maxX : pet.rect.minX,
                           direction > 0 ? expected.minX : expected.maxX, accuracy: 0.001)
            let contactHeight = pet.cy
            tick(world, frames: 8)
            XCTAssertGreaterThan(pet.cy, contactHeight)
        }
    }

    func testThrowCrossesDisplaySeamAndCatchesExposedScreenWall() {
        let adjacent = screen.offsetBy(dx: screen.width, dy: 220)
        for height in [160.0, 390.0] {
            let world = PetWorld { [] }
            world.updateScreens([screen, adjacent])
            let pet = throwPet(in: world, to: CGPoint(x: screen.maxX - 55, y: height), dx: 57)
            tick(world, frames: 6)
            XCTAssertNil(pet.windowGrip)
            if height < adjacent.minY {
                XCTAssertEqual(pet.state, .walk)
                XCTAssertEqual(pet.surface, .rightWall)
                XCTAssertEqual(pet.rect.maxX, screen.maxX, accuracy: 0.001)
            } else {
                XCTAssertEqual(pet.state, .fall)
                XCTAssertGreaterThan(pet.cx, adjacent.minX)
            }
        }
    }

    func testThrowSkipsCoveredWindowSideAndLandsOnExposedTop() {
        let window = CGRect(x: 400, y: 200, width: 160, height: 190)
        let covering = CGRect(x: 350, y: 200, width: 90, height: 190)
        let world = PetWorld { [(id: 1, rect: covering), (id: 2, rect: window)] }
        world.updateScreens([screen])
        // Release inside the foreground window, in front of the covered side of the rear window.
        let pet = throwPet(in: world, to: CGPoint(x: 365, y: 340), dx: 57)
        tick(world, frames: 5)
        XCTAssertNil(pet.windowGrip)
        XCTAssertEqual(pet.state, .fall)

        let topLanding = throwPet(in: world, to: CGPoint(x: 460, y: window.maxY + 85), dx: 32, dy: -32)
        tick(world, frames: 7)
        XCTAssertEqual(topLanding.windowGrip?.id, 2)
        XCTAssertEqual(topLanding.surface, .floor)
        XCTAssertEqual(topLanding.y, window.maxY, accuracy: 0.001)
    }

    func testPauseBeforeReleaseDropsWithoutUsingStaleThrowVelocity() {
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let pet = throwPet(in: world, to: CGPoint(x: 320, y: 320), dx: 57, releaseDelay: 0.2)
        tick(world, frames: 8)
        XCTAssertEqual(pet.state, .fall)
        XCTAssertEqual(pet.cx, 320, accuracy: 0.001)
        XCTAssertLessThan(pet.cy, 320)
    }

    func testMiniPortalArtworkAndClickOpensPetSpace() {
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let sleepers = Catalog.all.prefix(4).map { def in
            let pet = Pet(def: def)
            pet.inNest = true
            return pet
        }
        world.pets = sleepers
        let palette = PortalArtwork.palette(hovered: false, glow: 0.5)
        XCTAssertEqual(PortalArtwork.rows.count, PortalArtwork.height)
        XCTAssertTrue(PortalArtwork.rows.allSatisfy { $0.count == PortalArtwork.width })
        XCTAssertTrue(Set(PortalArtwork.rows.joined()).subtracting(["."]).allSatisfy { palette[$0] != nil })
        XCTAssertEqual(world.sleepingPets.count, 4)
        XCTAssertTrue(world.nestDropRect.contains(CGPoint(x: world.nestPos.x + world.nestW / 2,
                                                         y: world.nestPos.y + world.nestH / 2)))
        var opened = false
        world.onOpenPetSpace = { opened = true }
        let portalCenter = CGPoint(x: world.nestPos.x + world.nestW / 2, y: world.nestPos.y + world.nestH / 2)
        world.handleMouseDown(globalPt: portalCenter)
        world.handleMouseUp(globalPt: portalCenter)
        XCTAssertTrue(opened)
    }

    func testStackLocksLowerPetsAndReboundsAsEachPassengerLeaves() {
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let base = Pet(def: Catalog.all[0])
        base.x = 180
        base.state = .idle
        let middle = pet(on: base)
        let top = pet(on: middle)
        world.pets = [base, middle, top]
        tick(world, frames: 24)

        XCTAssertEqual(base.compression, 0.412, accuracy: 0.001)
        XCTAssertEqual(middle.compression, 0.296, accuracy: 0.001)
        XCTAssertEqual(top.y, middle.top, accuracy: 0.001)
        world.handleMouseDown(globalPt: CGPoint(x: base.cx, y: base.cy))
        world.handleMouseDragged(globalPt: CGPoint(x: 400, y: 150))
        XCTAssertEqual(base.state, .idle)
        world.handleMouseUp(globalPt: CGPoint(x: 400, y: 150))

        world.handleMouseDown(globalPt: CGPoint(x: top.cx, y: top.cy))
        world.handleMouseDragged(globalPt: CGPoint(x: 500, y: 330))
        XCTAssertEqual(top.state, .drag)
        tick(world, frames: 16)
        XCTAssertEqual(base.compression, 0.296, accuracy: 0.001)
        XCTAssertEqual(middle.compression, 0, accuracy: 0.001)
        world.handleMouseUp(globalPt: CGPoint(x: 500, y: 330))

        world.sendToNest(middle, immediate: true)
        tick(world, frames: 12)
        XCTAssertEqual(base.compression, 0, accuracy: 0.001)
        XCTAssertEqual(base.state, .idle)
    }

    func testStackWeightTracksBuildAndGrowthThroughEveryLayer() {
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let base = Pet(def: Catalog.all[0])
        base.state = .idle
        base.x = 180
        let middle = pet(on: base)
        let top = pet(on: middle)
        world.pets = [top, middle, base]
        tick(world, frames: 24)
        let light = base.compression
        top.stats = AgentStats(sessions: 1, tokens: 100, lastActive: Date())
        top.x = middle.cx - top.w / 2
        tick(world, frames: 24)
        let plump = base.compression
        XCTAssertGreaterThan(plump, light)
        top.level = 12
        top.x = middle.cx - top.w / 2
        tick(world, frames: 24)
        XCTAssertGreaterThan(base.compression, plump)
        XCTAssertGreaterThan(base.compression, middle.compression)
        XCTAssertEqual(top.y, middle.top, accuracy: 0.001)
        XCTAssertEqual(base.h / base.spriteH, 1 - base.compression, accuracy: 0.001)
    }

    func testHeavyStackSpreadsOutAndStopsAtCompressionLimit() {
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let base = Pet(def: Catalog.all[0])
        base.state = .idle
        base.x = 180
        let center = base.cx
        world.pets = [base]
        var support = base
        for _ in 0..<5 {
            let passenger = pet(on: support)
            passenger.level = 12
            passenger.stats = AgentStats(sessions: 1, tokens: 100, lastActive: Date())
            passenger.x = center - passenger.w / 2
            world.pets.append(passenger)
            support = passenger
        }
        tick(world, frames: 30)
        XCTAssertEqual(base.h / base.spriteH, 0.38, accuracy: 0.001)
        XCTAssertEqual(base.w / base.spriteW, 1.341, accuracy: 0.001)
        for (lower, upper) in zip(world.pets, world.pets.dropFirst()) {
            XCTAssertEqual(upper.y, lower.top, accuracy: 0.001)
            XCTAssertEqual(upper.cx, center, accuracy: 0.001)
        }
    }

    func testStackTopRestsBeforeResumingAutonomousMovement() {
        let rules = Dictionary(uniqueKeysWithValues: PetActivity.allCases.map {
            ($0, PetActivityRule(duration: 2...4, weight: $0 == .walk ? 1 : 0))
        })
        let world = PetWorld(behavior: PetBehavior(globalOverrides: rules)) { [] }
        world.updateScreens([screen])
        let base = Pet(def: Catalog.all[0])
        base.state = .idle
        base.x = 180
        let top = pet(on: base)
        top.stateTimer = 0
        world.pets = [base, top]
        tick(world, frames: 60 * 44)
        XCTAssertTrue(top.standingOn === base)
        XCTAssertEqual(top.state, .idle)
        XCTAssertEqual(top.cx, base.cx, accuracy: 0.001)
        // Observe the first departure before the pets get a chance to stack again.
        for _ in 0..<(60 * 52) {
            tick(world)
            if top.standingOn == nil { break }
        }
        XCTAssertNil(top.standingOn)
    }

    func testStackMovesWithWindowAndDropsWhenItCloses() {
        let window = CGRect(x: 180, y: 210, width: 220, height: 180)
        var windows = [(id: 1, rect: window)]
        let world = PetWorld { windows }
        world.updateScreens([screen])
        let base = Pet(def: Catalog.all[0])
        base.x = window.midX - base.w / 2
        base.y = window.maxY
        base.state = .idle
        base.windowGrip = WindowGrip(id: 1, surface: .floor, offset: window.width / 2)
        let top = pet(on: base)
        world.pets = [base, top]
        tick(world, frames: 12)
        let before = top.cx
        windows = [(id: 1, rect: window.offsetBy(dx: 160, dy: 18))]
        tick(world, frames: 3)
        XCTAssertTrue(top.standingOn === base)
        XCTAssertEqual(top.cx, before + 160, accuracy: 0.001)
        XCTAssertEqual(top.y, base.top, accuracy: 0.001)

        windows = []
        tick(world, frames: 3)
        XCTAssertEqual(base.state, .fall)
        XCTAssertEqual(top.state, .fall)
        XCTAssertNil(top.standingOn)
    }

    func testPetDropsFromWindowAndRunsToNestBeforeSleeping() {
        let window = CGRect(x: 100, y: 280, width: 260, height: 160)
        let world = PetWorld { [(id: 1, rect: window)] }
        world.updateScreens([screen])
        let pet = Pet(def: Catalog.all.first { $0.id == "antigravity" }!)
        pet.x = window.midX - pet.w / 2
        pet.y = window.maxY
        pet.state = .walk
        pet.windowGrip = WindowGrip(id: 1, surface: .floor, offset: window.width / 2)
        world.pets = [pet]
        var arrivals = 0
        world.onNestArrival = { arrivals += 1 }

        world.sendToNest(pet, immediate: false)
        tick(world, frames: 24)
        XCTAssertFalse(pet.inNest)
        XCTAssertNil(pet.windowGrip)
        XCTAssertEqual(pet.cx, window.midX, accuracy: 0.001)
        XCTAssertLessThan(pet.y, window.maxY)
        XCTAssertGreaterThan(pet.y, screen.minY)

        // The old implementation put the pet in the nest after 1.1 seconds.
        tick(world, frames: 66)
        XCTAssertFalse(pet.inNest)
        XCTAssertEqual(pet.y, screen.minY, accuracy: 0.001)
        XCTAssertGreaterThan(pet.cx, window.midX)
        XCTAssertGreaterThan(pet.vx, 0)
        XCTAssertEqual(pet.facing, 1)
        XCTAssertEqual(arrivals, 0)

        tick(world, frames: 240)
        XCTAssertTrue(pet.inNest)
        XCTAssertEqual(pet.state, .sleep)
        XCTAssertEqual(pet.cx, world.nestPos.x + world.nestW / 2, accuracy: 0.001)
        XCTAssertEqual(arrivals, 1)
    }

    func testPetRunsAcrossOffsetDisplaysToNest() {
        let sideDisplay = CGRect(x: screen.maxX, y: 180, width: 500, height: 540)
        let world = PetWorld { [] }
        world.updateScreens([screen, sideDisplay])
        let pet = Pet(def: Catalog.all[0])
        pet.x = sideDisplay.midX - pet.w / 2
        pet.y = sideDisplay.minY
        pet.state = .walk
        world.pets = [pet]

        world.sendToNest(pet, immediate: false)
        tick(world, frames: 75)
        XCTAssertFalse(pet.inNest)
        XCTAssertEqual(pet.y, sideDisplay.minY, accuracy: 0.001)
        XCTAssertLessThan(pet.cx, sideDisplay.midX)
        XCTAssertGreaterThan(pet.cx, screen.maxX)

        tick(world, frames: 150)
        XCTAssertTrue(pet.inNest)
        XCTAssertEqual(pet.y, screen.minY, accuracy: 0.001)
        XCTAssertEqual(pet.cx, world.nestPos.x + world.nestW / 2, accuracy: 0.001)
    }

    func testCancellingNestReturnClearsTheRoute() {
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let pet = Pet(def: Catalog.all[0])
        pet.x = 160
        pet.y = 240
        pet.state = .walk
        world.pets = [pet]

        world.sendToNest(pet, immediate: false)
        tick(world)
        XCTAssertNotNil(pet.nestRoute)
        world.cancelNestReturn(pet)
        XCTAssertNil(pet.nestRoute)
        XCTAssertEqual(pet.state, .fall)
        XCTAssertFalse(pet.inNest)
    }

    func testDesktopCursorKindsForHoverDragNestAndRadialMenu() {
        let wideScreen = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let world = PetWorld { [] }
        world.updateScreens([wideScreen])

        let activePet = Pet(def: Catalog.all[0])
        let sleeper = Pet(def: Catalog.all[1])
        world.pets = [activePet, sleeper]
        world.spawnOnDesktop(activePet)
        world.sendToNest(sleeper, immediate: true)
        activePet.x = 220
        activePet.y = wideScreen.minY

        // Empty space -> arrow
        world.updateHover(globalMouse: CGPoint(x: 40, y: 400))
        XCTAssertEqual(world.desiredDesktopCursor, .arrow)

        // Hovering active desktop pet -> openHand
        let petCenter = CGPoint(x: activePet.cx, y: activePet.cy)
        world.updateHover(globalMouse: petCenter)
        XCTAssertEqual(world.desiredDesktopCursor, .openHand)

        // Dragging pet -> closedHand
        world.handleMouseDown(globalPt: petCenter)
        XCTAssertEqual(world.desiredDesktopCursor, .closedHand)
        let dragDest = CGPoint(x: 420, y: 260)
        world.handleMouseDragged(globalPt: dragDest, timestamp: 1.0)
        XCTAssertEqual(world.desiredDesktopCursor, .closedHand)

        // Releasing over the pet restores openHand immediately.
        world.updateHover(globalMouse: CGPoint(x: 40, y: 400))
        world.handleMouseUp(globalPt: dragDest, timestamp: 1.3)
        XCTAssertEqual(world.desiredDesktopCursor, .openHand)
        world.updateHover(globalMouse: CGPoint(x: 40, y: 400))
        XCTAssertEqual(world.desiredDesktopCursor, .arrow)

        // Drop into nestDropRect -> pet enters nest and does not remain openHand
        world.spawnOnDesktop(activePet)
        activePet.x = 220
        activePet.y = wideScreen.minY
        let startPt = CGPoint(x: activePet.cx, y: activePet.cy)
        world.handleMouseDown(globalPt: startPt)
        let nestCenter = CGPoint(x: world.nestPos.x + 12, y: world.nestPos.y + 12)
        world.handleMouseDragged(globalPt: nestCenter, timestamp: 2.0)
        XCTAssertEqual(world.desiredDesktopCursor, .closedHand)
        world.handleMouseUp(globalPt: nestCenter, timestamp: 2.3)
        XCTAssertTrue(activePet.inNest)
        XCTAssertNotEqual(world.desiredDesktopCursor, .openHand)

        // Right-click radial menu button hover -> pointingHand
        world.spawnOnDesktop(activePet)
        activePet.x = 300
        activePet.y = wideScreen.minY
        world.handleRightMouseDown(globalPt: CGPoint(x: activePet.cx, y: activePet.cy))
        world.radialProgress = 1
        if let firstButton = world.radialButtons(for: activePet).first {
            world.updateHover(globalMouse: firstButton.center)
            XCTAssertEqual(world.desiredDesktopCursor, .pointingHand)
        } else {
            XCTFail("Expected radial buttons for active pet")
        }
        world.closeRadialMenu()

        // Hovering nest -> pointingHand; dragging nest -> closedHand; mouseUp -> exits closedHand
        world.updateHover(globalMouse: nestCenter)
        XCTAssertEqual(world.desiredDesktopCursor, .pointingHand)
        world.handleMouseDown(globalPt: nestCenter)
        world.handleMouseDragged(globalPt: CGPoint(x: nestCenter.x - 20, y: nestCenter.y), timestamp: 3.0)
        XCTAssertEqual(world.desiredDesktopCursor, .closedHand)
        world.handleMouseUp(globalPt: CGPoint(x: nestCenter.x - 20, y: nestCenter.y), timestamp: 3.1)
        XCTAssertNotEqual(world.desiredDesktopCursor, .closedHand)

        // Hovering expanded nest card -> pointingHand
        world.nestExpanded = true
        world.expandProgress = 1
        let cardRect = world.stackCardRect(index: 0, total: world.sleepingPets.count)
        world.updateHover(globalMouse: CGPoint(x: cardRect.midX, y: cardRect.midY))
        XCTAssertEqual(world.desiredDesktopCursor, .pointingHand)
    }

    private func pet(on base: Pet) -> Pet {
        let top = Pet(def: Catalog.all[1])
        top.state = .idle
        top.stateTimer = 60
        top.x = base.cx - top.w / 2
        top.y = base.top
        top.standingOn = base
        return top
    }

    private func throwPet(in world: PetWorld, to end: CGPoint, dx: CGFloat, dy: CGFloat = 0,
                          releaseDelay: Double = 0.001) -> Pet {
        let pet = Pet(def: Catalog.all[0])
        let origin = CGPoint(x: end.x - dx - 35, y: end.y - dy)
        pet.x = origin.x - pet.w / 2
        pet.y = origin.y - pet.h / 2
        world.pets = [pet]
        tick(world)
        world.handleMouseDown(globalPt: CGPoint(x: pet.cx, y: pet.cy))
        world.handleMouseDragged(globalPt: CGPoint(x: end.x - dx, y: end.y - dy), timestamp: 1)
        world.handleMouseDragged(globalPt: end, timestamp: 1.06)
        world.handleMouseUp(globalPt: end, timestamp: 1.06 + releaseDelay)
        XCTAssertEqual(pet.state, .fall)
        return pet
    }

    private func assertContinuousWallPose(_ rows: [String], id: String) {
        let grid = rows.map(Array.init)
        let width = grid[0].count
        var remaining = Set(grid.joined().enumerated().compactMap { $0.element != "." ? $0.offset : nil })
        guard let start = remaining.popFirst() else {
            XCTFail("Empty wall pose for \(id)")
            return
        }
        var pending = [start]
        while let next = pending.popLast() {
            let x = next % width
            let neighbors = [x > 0 ? next - 1 : nil, x < width - 1 ? next + 1 : nil, next - width, next + width]
            for neighbor in neighbors.compactMap({ $0 }) where remaining.remove(neighbor) != nil {
                pending.append(neighbor)
            }
        }
        XCTAssertTrue(remaining.isEmpty, "\(id) has disconnected wall pixels")
    }

    private func assertCleanFace(_ rows: [String], id: String) {
        let grid = rows.map(Array.init)
        for (y, row) in grid.enumerated() {
            for (x, pixel) in row.enumerated() where pixel == "E" || pixel == "m" {
                for neighborY in y - 1...y + 1 where grid.indices.contains(neighborY) {
                    for neighborX in x - 1...x + 1 where row.indices.contains(neighborX) {
                        XCTAssertFalse(["D", "K", "S"].contains(grid[neighborY][neighborX]),
                                       "\(id) has a dark accent beside an eye or mouth")
                    }
                }
            }
        }
    }

    func testWithoutArmsSilhouettesHaveNoSleeveProtrusions() {
        let templates: [(String, [String], [String], Int)] = [
            ("claude", SpriteArtwork.claude, SpriteArtwork.claudeWithoutArms, SpriteArtwork.claudeArmRow),
            ("codex", SpriteArtwork.codex, SpriteArtwork.codexWithoutArms, SpriteArtwork.codexArmRow),
            ("antigravity", SpriteArtwork.antigravity, SpriteArtwork.antigravityWithoutArms, SpriteArtwork.antigravityArmRow),
            ("cursor", SpriteArtwork.cursor, SpriteArtwork.cursorWithoutArms, SpriteArtwork.cursorArmRow),
            ("buddy", SpriteArtwork.buddy, SpriteArtwork.buddyWithoutArms, SpriteArtwork.buddyArmRow),
            ("trae", SpriteArtwork.trae, SpriteArtwork.traeWithoutArms, SpriteArtwork.traeArmRow),
            ("universal", SpriteArtwork.universalBase, SpriteArtwork.universalBaseWithoutArms, SpriteArtwork.universalBaseArmRow),
        ]

        for (id, standing, withoutArms, armRow) in templates {
            XCTAssertEqual(withoutArms.count, standing.count, "\(id) height mismatch")
            let yStart = max(1, armRow - 1)
            let yEnd = min(withoutArms.count - 6, armRow + 5)
            for y in yStart...yEnd {
                let prevCols = withoutArms[y - 1].enumerated().compactMap { $0.element != "." ? $0.offset : nil }
                let curCols = withoutArms[y].enumerated().compactMap { $0.element != "." ? $0.offset : nil }
                guard let pFirst = prevCols.first, let pLast = prevCols.last,
                      let cFirst = curCols.first, let cLast = curCols.last else {
                    XCTFail("\(id) unexpected blank torso row at \(y)")
                    continue
                }
                let prevWidth = pLast - pFirst + 1
                let curWidth = cLast - cFirst + 1
                XCTAssertLessThanOrEqual(abs(curWidth - prevWidth), 4,
                                         "\(id) abrupt torso width jump at y=\(y): \(prevWidth) -> \(curWidth)")
            }
        }
    }

    func testPetRenderSnapshotMatchesOverlayState() {
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let pet = Pet(def: Catalog.all[4]) // CodeBuddy
        pet.level = 25
        pet.surface = .floor
        pet.state = .sleep
        pet.x = 140
        pet.y = 40
        world.pets = [pet]
        world.t = 1.2

        let sleepSnap = PetRenderSnapshot(pet: pet, world: world, scale: 2, quantizeSleepBreath: true)
        XCTAssertTrue(sleepSnap.isSittingSleep)
        XCTAssertTrue(sleepSnap.eyesClosed)
        XCTAssertNotNil(sleepSnap.crownOrigin)
        XCTAssertNil(sleepSnap.heldFrame)
        XCTAssertEqual(sleepSnap.spriteKey.sitting, true)
        XCTAssertEqual(sleepSnap.makeRows().count, pet.variant.height)

        world.handleMouseDown(globalPt: CGPoint(x: pet.cx, y: pet.cy))
        let heldSnap = PetRenderSnapshot(pet: pet, world: world, scale: 2, quantizeSleepBreath: true)
        XCTAssertEqual(heldSnap.heldFrame, 0)
        XCTAssertFalse(heldSnap.isSittingSleep)
        XCTAssertEqual(heldSnap.restScale, 1, accuracy: 0.0001)
        XCTAssertEqual(heldSnap.spriteKey.isHeldPose, true)
        XCTAssertEqual(heldSnap.makeRows().count, pet.variant.height)

        world.handleMouseUp(globalPt: CGPoint(x: pet.cx, y: pet.cy))
        pet.surface = .ceiling
        pet.state = .walk
        let ceilingSnap = PetRenderSnapshot(pet: pet, world: world, scale: 2, quantizeSleepBreath: true)
        XCTAssertGreaterThan(ceilingSnap.drawOrigin.y, pet.y)
        XCTAssertEqual(ceilingSnap.drawOrigin.y - pet.y,
                       CGFloat(pet.variant.ceilingGripRow) * pet.px * ceilingSnap.scaleY,
                       accuracy: 1.0)
    }

    private func tick(_ world: PetWorld, frames: Int = 1) {
        for _ in 0..<frames { world.tick(1.0 / 60.0) }
    }
}
