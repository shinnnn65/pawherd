import AppKit
import XCTest
@testable import PawHerd

final class SlingshotDefenseTests: XCTestCase {
    private func makeWorld(width: CGFloat = 3440, cabinOnLeft: Bool = false) -> PetWorld {
        let arena = CGRect(x: -width, y: -200, width: width, height: 1440)
        let world = PetWorld(windowFrames: { [] })
        world.updateScreens([arena])
        world.nestPos = CGPoint(x: cabinOnLeft ? arena.minX : arena.maxX - world.nestW, y: arena.minY)
        world.pets = Catalog.all.prefix(2).map { Pet(def: $0) }
        world.startSlingshotDefense()
        world.slingshotSpawnTimer = 120
        world.slingshotSupplyTimer = 120
        return world
    }

    func testDesktopPassThroughAndOptionDrag() {
        let world = makeWorld()
        let arena = world.slingshotArenaScreen
        let point = CGPoint(x: arena.midX, y: arena.midY)
        for flags: NSEvent.ModifierFlags in [[], .shift, [.option, .command]] {
            world.updateHover(globalMouse: point, modifiers: flags)
            XCTAssertFalse(world.shouldCaptureMouse)
            world.handleMouseDown(globalPt: point, modifiers: flags)
            XCTAssertFalse(world.slingshotAiming)
        }
        world.updateHover(globalMouse: CGPoint(x: arena.maxX + 10, y: point.y), modifiers: .option)
        XCTAssertFalse(world.shouldCaptureMouse)
        world.updateHover(globalMouse: point, modifiers: .option)
        XCTAssertTrue(world.shouldCaptureMouse)
        world.handleMouseDown(globalPt: point, modifiers: .option)
        let end = CGPoint(x: point.x + 25, y: point.y - 45)
        world.handleMouseDragged(globalPt: end)
        world.updateHover(globalMouse: end, modifiers: [])
        XCTAssertTrue(world.shouldCaptureMouse)
        world.handleMouseUp(globalPt: end)
        XCTAssertFalse(world.shouldCaptureMouse)
        XCTAssertEqual(world.pets[0].slingshot.phase, .flying)
        world.handleMouseDown(globalPt: point, modifiers: .option)
        world.handleMouseUp(globalPt: point)
        XCTAssertTrue(world.pets[0].slingshot.specialUsed)
        world.updateHover(globalMouse: point, modifiers: [])
        XCTAssertFalse(world.shouldCaptureMouse)
        world.updateHover(globalMouse: world.slingshotForkCenter, modifiers: [])
        XCTAssertTrue(world.shouldCaptureMouse)
    }

    func testMonsterPaletteFollowsCabinThemeAcrossWeatherChanges() {
        let world = makeWorld()
        let appearance = AppearanceManager.shared
        let original = appearance.worldTheme
        defer { appearance.worldTheme = original }
        for theme in WorldTheme.allCases {
            appearance.worldTheme = theme
            let expected: SlingshotTheme = theme == .christmas ? .snow : .sunny
            for weather: ResolvedWeather in [.sunny, .snow] {
                world.cabinEnv.weather = weather
                for enabled in [false, true] {
                    world.cabinEnv.desktopAtmosphereEnabled = enabled
                    let snapshot = SlingshotDefenseRenderSnapshot(world: world, screen: world.slingshotArenaScreen)
                    XCTAssertEqual(snapshot?.theme, expected)
                }
            }
        }
    }

    func testLoadedPetRollsAndCabinExitTakesPriority() throws {
        for left in [true, false] {
            let world = makeWorld(cabinOnLeft: left)
            let pet = try XCTUnwrap(world.pets.first)
            let button = try XCTUnwrap(world.activeToyExitButton())
            XCTAssertFalse(button.rect.contains(world.slingshotForkCenter))
            XCTAssertEqual(pet.slingshot.phase, .loaded)
            XCTAssertEqual(world.pets.last?.slingshot.phase, .queued)
            for _ in 0..<24 { world.tick(1.0 / 60) }
            let snapshot = PetRenderSnapshot(pet: pet, world: world, scale: 2, quantizeSleepBreath: true)
            XCTAssertEqual(snapshot.pinballMode, .ball)
            XCTAssertNotEqual(snapshot.pinballRollPhase, 0)
            world.handleMouseDown(globalPt: button.center)
            XCTAssertFalse(world.slingshotAiming)
            world.handleMouseUp(globalPt: button.center)
            XCTAssertFalse(world.isSlingshotDefenseActive)
            XCTAssertEqual(pet.slingshot.phase, .none)
        }
    }

    func testWideScreenShotReachesFarEdgeAndHitsHighSupply() throws {
        for width: CGFloat in [3440, 5120] {
            let world = makeWorld(width: width)
            let arena = world.slingshotArenaScreen
            let fork = world.slingshotForkCenter
            let end = CGPoint(x: fork.x + 10, y: fork.y - 32)
            world.handleMouseDown(globalPt: fork)
            world.handleMouseDragged(globalPt: end)
            let snap = try XCTUnwrap(SlingshotDefenseRenderSnapshot(world: world, screen: arena))
            XCTAssertEqual(snap.chargeRatio, 1, accuracy: 0.001)
            let last = try XCTUnwrap(snap.trajectoryPoints.last)
            XCTAssertEqual(last.x, arena.minX, accuracy: 0.01)
            let nearPeak = try XCTUnwrap(snap.trajectoryPoints.max { $0.y < $1.y })
            XCTAssertGreaterThan(nearPeak.y, arena.minY + arena.height * 0.8)
            XCTAssertLessThan(nearPeak.y, arena.maxY)
            let supply = world.spawnSlingshotMonster(kind: .supply, fromLeft: true, arena: arena, customStart: nil)
            world.slingshotMonsters[0].vx = 0
            world.slingshotMonsters[0].x = nearPeak.x - supply.width / 2
            world.slingshotMonsters[0].targetY = nearPeak.y - supply.height / 2
            world.handleMouseUp(globalPt: end)
            for _ in 0..<70 { world.tick(1.0 / 30) }
            XCTAssertEqual(world.slingshotScore, 150)
        }
    }

    func testFastLowShotHitsFarGroundTargetAtThirtyFPS() {
        let world = makeWorld(width: 5120)
        let arena = world.slingshotArenaScreen
        _ = world.spawnSlingshotMonster(kind: .grunt, fromLeft: true, arena: arena, customStart: nil)
        let start = CGPoint(x: arena.midX, y: arena.midY)
        let end = CGPoint(x: start.x + 63, y: start.y - 14)
        world.handleMouseDown(globalPt: start, modifiers: .option)
        world.handleMouseDragged(globalPt: end)
        world.handleMouseUp(globalPt: end)
        for _ in 0..<36 { world.tick(1.0 / 30) }
        XCTAssertEqual(world.slingshotKills, 1)
    }

    func testDragWhileFlyingLaunchesNextPetAndClickTriggersSpecial() {
        let world = makeWorld()
        let start = world.slingshotForkCenter
        let end = CGPoint(x: start.x + 12, y: start.y - 35)
        for _ in 0..<2 {
            world.handleMouseDown(globalPt: start)
            world.handleMouseDragged(globalPt: end)
            world.handleMouseUp(globalPt: end)
        }
        XCTAssertTrue(world.pets.allSatisfy { $0.slingshot.phase == .flying && !$0.slingshot.specialUsed })
        world.handleMouseDown(globalPt: start)
        world.handleMouseUp(globalPt: start)
        XCTAssertEqual(world.pets.filter { $0.slingshot.specialUsed }.count, 1)
    }

    func testAirborneThreatsReachDoorFromBothSides() {
        for left in [true, false] {
            for kind: SlingshotMonsterKind in [.runner, .balloon] {
                let world = makeWorld(cabinOnLeft: left)
                world.slingshotPhase = .playing
                let arena = world.slingshotArenaScreen
                let x = world.slingshotForkCenter.x + (left ? 150 : -150)
                let start = CGPoint(x: x, y: arena.maxY - 80)
                _ = world.spawnSlingshotMonster(kind: kind, fromLeft: !left, arena: arena, customStart: start)
                world.slingshotMonsters[0].x = x
                for _ in 0..<300 where world.slingshotSnacks == PetWorld.slingshotMaxSnacks {
                    world.updateSlingshotDefense(dt: 1.0 / 30, active: world.pets)
                }
                XCTAssertEqual(world.slingshotSnacks, PetWorld.slingshotMaxSnacks - 1)
                XCTAssertTrue(world.slingshotMonsters.first?.hasStolenSnack == true)
            }
        }
    }
}
