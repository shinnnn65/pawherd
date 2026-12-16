import AppKit
import XCTest
@testable import PawHerd

final class WeatherPlayTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 900, height: 600)

    private func scene(_ weather: ResolvedWeather, windows: @escaping () -> PetWorld.WindowFrames = { [] }) -> (PetWorld, Pet) {
        let world = PetWorld { windows() }
        world.updateScreens([screen])
        world.cabinEnv = PetWorld.CabinEnvironment(weather: weather, desktopAtmosphereEnabled: true)
        let pet = Pet(def: Catalog.all[0])
        pet.x = 150
        pet.y = 0
        pet.state = .idle
        pet.stateTimer = 10
        world.pets = [pet]
        return (world, pet)
    }

    private func advance(_ world: PetWorld, frames: Int) {
        for _ in 0..<frames { world.tick(1.0 / 30) }
    }

    func testWeatherMenuPlaysDistinctFramesAndReturnsToGround() throws {
        let choices: [(ResolvedWeather, PetRadialAction, String, Int)] = [
            (.rain, .splash, L10n.radialSplash, 75),
            (.wind, .chaseLeaf, L10n.radialChaseLeaf, 90),
            (.sunny, .sunbathe, L10n.radialSunbathe, 138)
        ]
        for (weather, action, title, duration) in choices {
            let (world, pet) = scene(weather)
            world.handleRightMouseDown(globalPt: CGPoint(x: pet.cx, y: pet.cy))
            advance(world, frames: 8)
            let button = try XCTUnwrap(world.radialButtons(for: pet).first { $0.action == action })
            XCTAssertEqual(button.title, title)
            world.handleMouseDown(globalPt: button.center)
            world.handleMouseUp(globalPt: button.center)
            XCTAssertNil(world.radialMenuPet)
            XCTAssertEqual(pet.weather.play?.weather, weather)
            let initial = PetRenderSnapshot(pet: pet, world: world, scale: 2)
            advance(world, frames: 22)
            let active = PetRenderSnapshot(pet: pet, world: world, scale: 2)
            XCTAssertNotEqual(initial.spriteKey, active.spriteKey)
            XCTAssertNotEqual(initial.atlasKey, active.atlasKey)
            XCTAssertNotEqual(initial.makeRows(), active.makeRows())
            let width = CGFloat(try XCTUnwrap(active.makeRows().first).count) * active.px * active.scaleX
            XCTAssertEqual(active.drawOrigin.x + width / 2, pet.cx, accuracy: 0.5)
            let overlay = SpriteLayerOverlayView(frame: screen, world: world, screenOrigin: .zero)
            overlay.renderFrame()
            var batcher = DesktopSceneBatcher()
            _ = batcher.buildFrame(world: world, screenOrigin: .zero, viewportSize: screen.size,
                                   backingScale: 2, atlas: .headlessMock())
            advance(world, frames: duration - 22)
            XCTAssertNil(pet.weather.play)
            XCTAssertTrue(pet.grounded)
            XCTAssertEqual(pet.y, 0)
            world.cabinEnv.desktopAtmosphereEnabled = false
            XCTAssertFalse(world.radialActions(for: pet).contains { $0.action == action })
            world.performRadialAction(action, on: pet)
            XCTAssertNil(pet.weather.play)
        }
    }

    func testSplashWaitsForRealLandingAfterSupportDisappears() {
        var windows = [(id: 1, rect: CGRect(x: 60, y: 200, width: 500, height: 130))]
        let (world, pet) = scene(.rain) { windows }
        pet.y = windows[0].rect.maxY
        advance(world, frames: 3)
        world.performRadialAction(.splash, on: pet)
        advance(world, frames: 18)
        XCTAssertEqual(pet.weather.play?.phase, .flying)
        windows = []
        advance(world, frames: 15)
        XCTAssertGreaterThan(pet.y, 0)
        XCTAssertEqual(pet.weather.play?.phase, .flying)
        advance(world, frames: 12)
        XCTAssertEqual(pet.weather.play?.phase, .landed)
        XCTAssertEqual(pet.weather.play?.floorY, 0)
        var particles: [DesktopAtmosphereParticle] = []
        DesktopAtmosphereRenderSnapshot(world: world, screen: screen).fillParticles(into: &particles)
        XCTAssertTrue(particles.contains { $0.spriteKey == .fixed(.rainSplash) && $0.origin.y < 50 })
    }

    func testInterruptionsReleaseThePetAndStopWeatherEffects() {
        let (world, pet) = scene(.wind)
        pet.x = 710
        world.performRadialAction(.chaseLeaf, on: pet)
        advance(world, frames: 50)
        XCTAssertLessThan(pet.x, 710)
        XCTAssertGreaterThan(pet.weather.floatTimer, 0)
        world.cabinEnv.weather = .sunny
        advance(world, frames: 1)
        XCTAssertNil(pet.weather.play)
        XCTAssertEqual(pet.weather.floatTimer, 0)
        advance(world, frames: 18)
        world.performRadialAction(.sunbathe, on: pet)
        advance(world, frames: 65)
        XCTAssertTrue(PetRenderSnapshot(pet: pet, world: world, scale: 2).eyesClosed)
        world.clickPet(pet)
        XCTAssertNil(pet.weather.play)
    }

    func testDragAndNestCancelPlay() {
        let (world, pet) = scene(.rain)
        world.performRadialAction(.splash, on: pet)
        world.handleMouseDown(globalPt: CGPoint(x: pet.cx, y: pet.cy))
        XCTAssertNil(pet.weather.play)
        XCTAssertTrue(world.dragPet === pet)
        world.dragPet = nil
        world.performRadialAction(.splash, on: pet)
        XCTAssertNotNil(pet.weather.play)
        world.sendToNest(pet, immediate: true)
        XCTAssertNil(pet.weather.play)
    }

    func testSnowballFollowsPawAndPlaysThrowChaseAndHit() throws {
        let (world, pet) = scene(.snow)
        func snapshot(_ p: Pet) -> PetRenderSnapshot {
            PetRenderSnapshot(pet: p, world: world, scale: 2)
        }
        let neutral = snapshot(pet)
        world.performRadialAction(.snowballPlay, on: pet)
        advance(world, frames: 6)
        let charge = snapshot(pet)
        XCTAssertNotEqual(charge.makeRows(), neutral.makeRows())
        let ball = try XCTUnwrap(pet.particles.first { $0.kind == .snowballCharge })
        advance(world, frames: 4)
        let raised = pet.particles.filter { $0.kind == .snowballCharge }
        XCTAssertEqual(raised.count, 1)
        XCTAssertGreaterThan(try XCTUnwrap(raised.first).y, ball.y)
        advance(world, frames: 2)
        let release = snapshot(pet)
        XCTAssertNotEqual(charge.atlasKey, release.atlasKey)
        XCTAssertNotEqual(charge.makeRows(), release.makeRows())
        XCTAssertFalse(pet.particles.contains { $0.kind == .snowballCharge })
        advance(world, frames: 7)
        XCTAssertNotEqual(snapshot(pet).makeRows(), release.makeRows())
        XCTAssertGreaterThan(pet.weather.snowChaseTimer, 0)
        let target = Pet(def: Catalog.all[1])
        target.x = 350
        target.state = .idle
        let beforeHit = snapshot(target)
        world.throwSnowball(from: pet, to: CGPoint(x: target.cx, y: target.cy), targetPetID: target.def.id)
        let index = try XCTUnwrap(pet.particles.lastIndex { $0.kind == .snowball })
        pet.particles[index].x = target.cx
        pet.particles[index].y = target.cy
        world.resolveSnowballHits(for: pet, active: [pet, target])
        let hit = snapshot(target)
        XCTAssertTrue(hit.eyesClosed)
        XCTAssertNotEqual(hit.makeRows(), beforeHit.makeRows())
        XCTAssertGreaterThan(hit.snowballHitFlashOpacity, 0)
        world.cabinEnv.weather = .rain
        XCTAssertNil(snapshot(target).spriteKey.weather)
    }
}
