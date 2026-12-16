import AppKit
import Foundation
import XCTest
@testable import PawHerd

final class DesktopAtmosphereTests: XCTestCase {
    func testDisabledAtmosphereDissipatesAccumulationWithoutWeatherParticles() {
        let world = PetWorld { [] }
        world.updateScreens([CGRect(x: 0, y: 0, width: 1440, height: 900)])
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            isNight: true,
            intensity: 1.0,
            desktopAtmosphereEnabled: false,
            coversWindows: false,
            snowProgress: 1.0
        )

        var buffer: [DesktopAtmosphereParticle] = []
        DesktopAtmosphere.fillParticles(
            into: &buffer,
            env: world.cabinEnv,
            time: 3.5,
            screen: CGRect(x: 0, y: 0, width: 1440, height: 900),
            accumulationSpans: [DesktopAtmosphere.AccumulationSpan(id: 1, startY: 500, endY: 500, range: 100...600, isWindowTop: true, growthStep: 16)],
            occludingRects: []
        )

        XCTAssertTrue(buffer.contains {
            if case .snowBank = $0.spriteKey { return true }
            return false
        })
        XCTAssertFalse(buffer.contains {
            if case let .fixed(kind) = $0.spriteKey {
                return kind == .snowSmall || kind == .snowMid || kind == .snowLarge
            }
            return false
        })
        XCTAssertEqual(world.desktopAnimationTier, .low)
        XCTAssertTrue(world.hasActiveDesktopAnimation)
    }

    func testEmptyDisabledAtmosphereCanReturnToIdle() {
        let world = PetWorld { [] }
        world.cabinEnv = PetWorld.CabinEnvironment(desktopAtmosphereEnabled: false)

        var buffer: [DesktopAtmosphereParticle] = []
        DesktopAtmosphere.fillParticles(
            into: &buffer,
            env: world.cabinEnv,
            time: 3.5,
            screen: CGRect(x: 0, y: 0, width: 1440, height: 900),
            accumulationSpans: [],
            occludingRects: []
        )

        XCTAssertTrue(buffer.isEmpty)
        XCTAssertEqual(world.desktopAnimationTier, .idle)
        XCTAssertFalse(world.hasActiveDesktopAnimation)
    }

    func testWeatherLayersCrossfadeOnTransition() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let env = PetWorld.CabinEnvironment(
            weather: .snow,
            isNight: false,
            intensity: 1,
            desktopAtmosphereEnabled: true,
            coversWindows: false,
            weatherOpacity: 0.4,
            outgoingWeather: .rain,
            outgoingWeatherOpacity: 0.6
        )
        var buffer: [DesktopAtmosphereParticle] = []
        DesktopAtmosphere.fillParticles(
            into: &buffer,
            env: env,
            time: 3.5,
            screen: screen,
            accumulationSpans: [],
            occludingRects: []
        )

        XCTAssertTrue(buffer.contains {
            if case .fixed(.rainFar) = $0.spriteKey { return true }
            return false
        })
        XCTAssertTrue(buffer.contains {
            if case .fixed(.snowSmall) = $0.spriteKey { return true }
            return false
        })
        XCTAssertTrue(buffer.allSatisfy { $0.opacity <= 0.6 })
    }

    func testAtmosphereTransitionProgressesAndClearsOutgoingWeather() {
        let world = PetWorld { [] }
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .rain,
            desktopAtmosphereEnabled: true,
            weatherOpacity: 0,
            outgoingWeather: .snow,
            outgoingWeatherOpacity: 1
        )
        world.atmosphereOutgoingWeather = .snow
        world.atmosphereTransitionStartTime = 0

        world.t = world.atmosphereTransitionDuration / 2
        world.updateAtmosphereVisualTransition()
        XCTAssertEqual(world.cabinEnv.weatherOpacity, 0.5, accuracy: 0.001)
        XCTAssertEqual(world.cabinEnv.outgoingWeatherOpacity, 0.5, accuracy: 0.001)
        XCTAssertEqual(world.cabinEnv.outgoingWeather, .snow)

        world.t = world.atmosphereTransitionDuration
        world.updateAtmosphereVisualTransition()
        XCTAssertEqual(world.cabinEnv.weatherOpacity, 1)
        XCTAssertEqual(world.cabinEnv.outgoingWeatherOpacity, 0)
        XCTAssertNil(world.cabinEnv.outgoingWeather)
        XCTAssertNil(world.atmosphereTransitionStartTime)
    }

    func testDisablingAtmosphereFadesOutSkyWeatherButKeepsAccumulationVisible() {
        let world = PetWorld { [] }
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: false,
            snowProgress: 0.5,
            weatherOpacity: 0,
            outgoingWeather: .snow,
            outgoingWeatherOpacity: 1
        )
        world.snowAccumulationProgress = 0.5
        world.atmosphereOutgoingWeather = .snow
        world.atmosphereTransitionStartTime = 0
        world.t = world.atmosphereTransitionDuration / 2
        world.updateAtmosphereVisualTransition()

        var buffer: [DesktopAtmosphereParticle] = []
        DesktopAtmosphere.fillParticles(
            into: &buffer,
            env: world.cabinEnv,
            time: world.t,
            screen: CGRect(x: 0, y: 0, width: 1440, height: 900),
            accumulationSpans: [
                DesktopAtmosphere.AccumulationSpan(
                    id: 1,
                    startY: 500,
                    endY: 500,
                    range: 100...600,
                    isWindowTop: true,
                    growthStep: 8
                )
            ],
            occludingRects: []
        )

        XCTAssertEqual(world.cabinEnv.weatherOpacity, 0)
        XCTAssertEqual(world.cabinEnv.outgoingWeatherOpacity, 0.5, accuracy: 0.001)
        XCTAssertTrue(buffer.contains {
            if case .snowBank = $0.spriteKey { return true }
            return false
        })
        XCTAssertTrue(buffer.contains {
            if case .fixed(.snowSmall) = $0.spriteKey { return true }
            return false
        })
    }

    func testWeatherAccumulationsGrowAndDecayIndependently() {
        let world = PetWorld { [] }
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: true,
            snowProgress: 0.5,
            rainProgress: 0.5,
            windProgress: 0.5
        )
        world.snowAccumulationProgress = 0.5
        world.rainAccumulationProgress = 0.5
        world.windAccumulationProgress = 0.5
        world.updateWeatherAccumulations(dt: 10)

        XCTAssertEqual(world.snowAccumulationProgress, 0.75, accuracy: 0.001)
        XCTAssertEqual(world.rainAccumulationProgress, 0.5 - 10.0 / 32.0, accuracy: 0.001)
        XCTAssertEqual(world.windAccumulationProgress, 0, accuracy: 0.001)

        world.cabinEnv.desktopAtmosphereEnabled = false
        world.updateWeatherAccumulations(dt: 10)
        XCTAssertEqual(world.snowAccumulationProgress, 0.65, accuracy: 0.001)
        XCTAssertEqual(world.rainAccumulationProgress, 0, accuracy: 0.001)
        XCTAssertEqual(world.windAccumulationProgress, 0, accuracy: 0.001)
        XCTAssertEqual(world.cabinEnv.snowProgress, world.snowAccumulationProgress)
    }

    func testSnowballIsAContextualRightClickActionAndCanBeTriggeredManually() {
        let world = PetWorld { [] }
        let thrower = Pet(def: Catalog.all[0])
        let target = Pet(def: Catalog.all[1])
        thrower.state = .idle
        thrower.surface = .floor
        thrower.x = 100
        thrower.y = 0
        target.state = .idle
        target.surface = .floor
        target.x = 300
        target.y = 0
        world.pets = [thrower, target]
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: true
        )

        let actions = world.radialActions(for: thrower)
        XCTAssertTrue(actions.contains { $0.action == .snowballPlay && $0.title == L10n.radialSnowball })
        XCTAssertFalse(actions.contains { $0.action == .poke })
        XCTAssertEqual(actions.last?.action, .forceSleep)
        XCTAssertFalse(actions.contains { $0.title.hasPrefix(L10n.tr("启动", en: "Launch", ja: "アプリを起動")) })

        world.triggerManualSnowballPlay(for: thrower)
        XCTAssertGreaterThan(thrower.weather.snowballChargeTimer, 0)
        XCTAssertEqual(world.snowballPlaySession?.participantIDs.count, 2)
        let chargeTimer = thrower.weather.snowballChargeTimer
        world.triggerManualSnowballPlay(for: thrower)
        XCTAssertEqual(thrower.weather.snowballChargeTimer, chargeTimer)
        XCTAssertNotEqual(thrower.bubble, L10n.snowballPreparingBubble)

        world.cabinEnv.desktopAtmosphereEnabled = false
        XCTAssertFalse(world.radialActions(for: thrower).contains { $0.action == .snowballPlay })
    }

    func testSoloSnowballKeepsThrowAndChaseButCannotHitPets() {
        let world = PetWorld { [] }
        let thrower = Pet(def: Catalog.all[0])
        let bystander = Pet(def: Catalog.all[1])
        thrower.state = .idle
        thrower.surface = .floor
        thrower.x = 100
        thrower.y = 0
        bystander.state = .sleep
        bystander.surface = .floor
        bystander.x = thrower.cx + 110 - bystander.w / 2
        bystander.y = 0
        let pets = [thrower, bystander]
        world.pets = pets
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: true
        )

        world.triggerManualSnowballPlay(for: thrower)

        XCTAssertNil(world.snowballPlaySession)
        XCTAssertTrue(thrower.weather.snowballChargeShouldChase)
        world.updateWeatherPet(
            thrower,
            dt: thrower.weather.snowballChargeDuration,
            active: pets
        )

        guard let snowballIndex = thrower.particles.firstIndex(where: { $0.kind == .snowball }) else {
            return XCTFail("Solo play should launch the shared snowball particle")
        }
        XCTAssertNil(thrower.particles[snowballIndex].targetPetID)
        XCTAssertGreaterThan(thrower.weather.snowChaseTimer, 0)
        XCTAssertLessThanOrEqual(thrower.weather.snowChaseTimer, 0.9)
        if case .walk = thrower.state {
        } else {
            XCTFail("Solo thrower should chase after releasing the snowball")
        }

        thrower.particles[snowballIndex].x = bystander.cx
        thrower.particles[snowballIndex].y = bystander.y + bystander.h * 0.5
        world.resolveSnowballHits(for: thrower, active: pets)
        XCTAssertEqual(bystander.weather.snowballHitTimer, 0)
    }

    func testGroupSnowballLetsHitPetCounterIntoNextParticipant() {
        let world = PetWorld { [] }
        let pets = Catalog.all.prefix(3).enumerated().map { index, definition in
            let pet = Pet(def: definition)
            pet.state = .idle
            pet.surface = .floor
            pet.x = 100 + CGFloat(index) * 120
            pet.y = 0
            return pet
        }
        world.pets = pets
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: true
        )

        world.triggerManualSnowballPlay(for: pets[0])

        guard var session = world.snowballPlaySession else {
            return XCTFail("Nearby pets should enter a shared snowball session")
        }
        XCTAssertEqual(session.participantIDs.count, 3)
        XCTAssertEqual(session.throwerID, pets[0].def.id)
        let firstTargetID = session.targetID
        guard let firstTarget = pets.first(where: { $0.def.id == firstTargetID }) else {
            return XCTFail("Opening throw should have a participant target")
        }
        session.phase = .impact
        session.throwsLaunched = 1
        world.snowballPlaySession = session

        world.resolveSnowballReaction(active: pets, roll: 0)

        guard let nextSession = world.snowballPlaySession else {
            return XCTFail("A successful counter should continue the session")
        }
        XCTAssertEqual(nextSession.throwerID, firstTargetID)
        XCTAssertNotEqual(nextSession.targetID, firstTargetID)
        XCTAssertEqual(nextSession.successfulCounters, 1)
        XCTAssertGreaterThan(firstTarget.weather.snowballChargeTimer, 0)
    }

    func testAutomaticSnowballPlayStartsTheSameMultiPetSession() {
        let world = PetWorld { [] }
        let pets = Catalog.all.prefix(3).enumerated().map { index, definition in
            let pet = Pet(def: definition)
            pet.state = .idle
            pet.surface = .floor
            pet.x = 100 + CGFloat(index) * 120
            pet.y = 0
            return pet
        }
        world.pets = pets
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: true,
            snowProgress: 0.5
        )
        world.snowPlayCooldown = 0

        world.updateSnowballPlay(dt: 0, active: pets)

        XCTAssertEqual(world.snowballPlaySession?.participantIDs.count, 3)
        XCTAssertNotEqual(
            world.snowballPlaySession?.throwerID,
            world.snowballPlaySession?.targetID
        )
    }

    func testFiveNearbyPetsCanJoinTheSameSnowballSession() {
        let world = PetWorld { [] }
        let pets = Catalog.all.prefix(5).enumerated().map { index, definition in
            let pet = Pet(def: definition)
            pet.state = .idle
            pet.surface = .floor
            pet.x = 100 + CGFloat(index) * 72
            pet.y = 0
            return pet
        }
        world.pets = pets
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: true
        )

        world.triggerManualSnowballPlay(for: pets[0])

        XCTAssertEqual(world.snowballPlaySession?.participantIDs.count, 5)
        XCTAssertEqual(
            Set(world.snowballPlaySession?.participantIDs ?? []),
            Set(pets.map(\.def.id))
        )
    }

    func testGroupSnowballProjectileHitsOnlyItsSelectedParticipant() {
        let world = PetWorld { [] }
        let pets = Catalog.all.prefix(3).enumerated().map { index, definition in
            let pet = Pet(def: definition)
            pet.state = .idle
            pet.surface = .floor
            pet.x = 100 + CGFloat(index) * 120
            pet.y = 0
            return pet
        }
        world.pets = pets
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: true
        )
        world.triggerManualSnowballPlay(for: pets[0])

        guard var session = world.snowballPlaySession,
              let target = pets.first(where: { $0.def.id == session.targetID }),
              let bystander = pets.first(where: {
                  $0 !== pets[0] && $0 !== target
              })
        else {
            return XCTFail("Group play should have a target and a bystander")
        }
        session.phase = .inFlight
        session.throwsLaunched = 1
        world.snowballPlaySession = session
        world.throwSnowball(
            from: pets[0],
            to: CGPoint(x: target.cx, y: target.y + target.h * 0.5),
            targetPetID: target.def.id
        )
        guard let snowballIndex = pets[0].particles.firstIndex(where: { $0.kind == .snowball }) else {
            return XCTFail("Group throw should create a snowball projectile")
        }

        pets[0].particles[snowballIndex].x = bystander.cx
        pets[0].particles[snowballIndex].y = bystander.y + bystander.h * 0.5
        world.resolveSnowballHits(for: pets[0], active: pets)
        XCTAssertEqual(bystander.weather.snowballHitTimer, 0)

        pets[0].particles[snowballIndex].x = target.cx
        pets[0].particles[snowballIndex].y = target.y + target.h * 0.5
        world.resolveSnowballHits(for: pets[0], active: pets)
        XCTAssertGreaterThan(target.weather.snowballHitTimer, 0)
        XCTAssertEqual(world.snowballPlaySession?.phase, .impact)
    }

    func testGroupSnowballRemovesFleeingPetAndContinuesWithOthers() {
        let world = PetWorld { [] }
        let pets = Catalog.all.prefix(3).enumerated().map { index, definition in
            let pet = Pet(def: definition)
            pet.state = .idle
            pet.surface = .floor
            pet.x = 100 + CGFloat(index) * 120
            pet.y = 0
            return pet
        }
        world.pets = pets
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            desktopAtmosphereEnabled: true
        )

        world.triggerManualSnowballPlay(for: pets[0])

        guard var session = world.snowballPlaySession else {
            return XCTFail("Nearby pets should enter a shared snowball session")
        }
        let fleeingPetID = session.targetID
        guard let fleeingPet = pets.first(where: { $0.def.id == fleeingPetID }) else {
            return XCTFail("Opening throw should have a participant target")
        }
        session.phase = .impact
        session.throwsLaunched = 1
        world.snowballPlaySession = session

        world.resolveSnowballReaction(active: pets, roll: 0.99)

        guard let nextSession = world.snowballPlaySession else {
            return XCTFail("The remaining two pets should continue the group game")
        }
        XCTAssertFalse(nextSession.participantIDs.contains(fleeingPetID))
        XCTAssertEqual(nextSession.participantIDs.count, 2)
        XCTAssertEqual(nextSession.throwerID, pets[0].def.id)
        XCTAssertGreaterThan(fleeingPet.petSprintTimer, 0)
        if case .walk = fleeingPet.state {
        } else {
            XCTFail("A pet declining to counter should run away")
        }
    }

    func testSnowballCounterChanceFallsAsReturnsContinue() {
        let world = PetWorld { [] }

        XCTAssertEqual(world.snowballCounterChance(after: 0), 0.70, accuracy: 0.001)
        XCTAssertEqual(world.snowballCounterChance(after: 1), 0.55, accuracy: 0.001)
        XCTAssertEqual(world.snowballCounterChance(after: 2), 0.40, accuracy: 0.001)
        XCTAssertEqual(world.snowballCounterChance(after: 5), 0.40, accuracy: 0.001)
    }

    func testAllWeathersAndDayNightProduceBoundedDeterministicParticles() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let spans: [DesktopAtmosphere.AccumulationSpan] = [
            DesktopAtmosphere.AccumulationSpan(id: 0, startY: 0, endY: 0, range: 2...1438, isWindowTop: false, growthStep: 16),
            DesktopAtmosphere.AccumulationSpan(id: 1, startY: 420, endY: 420, range: 80...520, isWindowTop: true, growthStep: 16),
        ]

        for weather in [ResolvedWeather.sunny, .rain, .wind, .snow] {
            for isNight in [false, true] {
                let env = PetWorld.CabinEnvironment(
                    weather: weather,
                    isNight: isNight,
                    intensity: 1.0,
                    desktopAtmosphereEnabled: true,
                    coversWindows: false,
                    snowProgress: 1.0
                )
                var first: [DesktopAtmosphereParticle] = []
                var second: [DesktopAtmosphereParticle] = []

                DesktopAtmosphere.fillParticles(
                    into: &first,
                    env: env,
                    time: 2.75,
                    screen: screen,
                    accumulationSpans: spans,
                    occludingRects: []
                )
                DesktopAtmosphere.fillParticles(
                    into: &second,
                    env: env,
                    time: 2.75,
                    screen: screen,
                    accumulationSpans: spans,
                    occludingRects: []
                )

                XCTAssertEqual(first, second, "Atmosphere must be deterministic for \(weather) isNight=\(isNight)")
                XCTAssertGreaterThan(first.count, 0, "Expected particles for \(weather) isNight=\(isNight)")
                XCTAssertLessThanOrEqual(first.count, 96, "Particle count must stay lightweight for \(weather)")

                for p in first {
                    XCTAssertTrue(p.origin.x.isFinite && p.origin.y.isFinite)
                    XCTAssertGreaterThan(p.opacity, 0)
                    XCTAssertLessThanOrEqual(p.opacity, 1.0)
                    XCTAssertEqual(p.px, DesktopAtmosphere.defaultPixelSize)
                    XCTAssertEqual(p.isNight, isNight)
                    XCTAssertGreaterThanOrEqual(p.origin.x, screen.minX - 96)
                    XCTAssertLessThanOrEqual(p.origin.x, screen.maxX + 96)
                    XCTAssertGreaterThanOrEqual(p.origin.y, screen.minY - 64)
                    XCTAssertLessThanOrEqual(p.origin.y, screen.maxY + 64)
                }
            }
        }
    }

    func testAvoidWindowsVsCoverWindowsAccumulationAndOcclusion() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let w1 = CGRect(x: 80, y: 120, width: 420, height: 320)
        let w2 = CGRect(x: 640, y: 200, width: 360, height: 280)

        let worldA = PetWorld { [] }
        worldA.updateScreens([screen])
        worldA.acceptWindowFrames([(id: 10, rect: w1), (id: 20, rect: w2)])

        let worldB = PetWorld { [] }
        worldB.updateScreens([screen])
        worldB.acceptWindowFrames([(id: 20, rect: w2), (id: 10, rect: w1)])

        let avoidSpansA = worldA.atmosphereAccumulationSpans(intersecting: screen, coversWindows: false)
        let avoidSpansB = worldB.atmosphereAccumulationSpans(intersecting: screen, coversWindows: false)
        XCTAssertEqual(avoidSpansA, avoidSpansB)
        XCTAssertTrue(avoidSpansA.contains { !$0.isWindowTop && $0.startY == screen.minY })
        XCTAssertEqual(avoidSpansA.filter(\.isWindowTop).count, 2)

        let coverSpans = worldA.atmosphereAccumulationSpans(intersecting: screen, coversWindows: true)
        XCTAssertEqual(coverSpans.count, 1)
        XCTAssertFalse(coverSpans[0].isWindowTop)
        XCTAssertEqual(coverSpans[0].startY, screen.minY)

        let occluders = worldA.occludingWindowRects(intersecting: screen)
        var avoidSnow: [DesktopAtmosphereParticle] = []
        DesktopAtmosphere.fillParticles(
            into: &avoidSnow,
            env: PetWorld.CabinEnvironment(weather: .snow, isNight: false, intensity: 1.0, desktopAtmosphereEnabled: true, coversWindows: false, snowProgress: 1.0),
            time: 1.2,
            screen: screen,
            accumulationSpans: avoidSpansA,
            occludingRects: occluders
        )
        let avoidWindowBankTiles = avoidSnow.filter {
            if case .snowBank = $0.spriteKey { return $0.origin.y > screen.minY + 10 }
            return false
        }
        XCTAssertFalse(avoidWindowBankTiles.isEmpty)

        for p in avoidSnow {
            if case .fixed(let kind) = p.spriteKey {
                let rect = CGRect(origin: p.origin, size: DesktopAtmosphere.spriteSize(for: kind, px: p.px))
                XCTAssertFalse(occluders.contains { $0.intersects(rect) })
            }
        }

        var coverSnow: [DesktopAtmosphereParticle] = []
        DesktopAtmosphere.fillParticles(
            into: &coverSnow,
            env: PetWorld.CabinEnvironment(weather: .snow, isNight: false, intensity: 1.0, desktopAtmosphereEnabled: true, coversWindows: true, snowProgress: 1.0),
            time: 1.2,
            screen: screen,
            accumulationSpans: coverSpans,
            occludingRects: occluders
        )
        XCTAssertTrue(coverSnow.filter {
            if case .snowBank = $0.spriteKey { return $0.origin.y > screen.minY + 10 }
            return false
        }.isEmpty)
        XCTAssertFalse(coverSnow.filter {
            if case .snowBank = $0.spriteKey { return $0.origin.y == screen.minY }
            return false
        }.isEmpty)
    }

    func testStageManagerTiltedCardsMatchPerspectiveSlope() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let topCard = CGRect(x: 16, y: 620, width: 172, height: 170)
        let midCard = CGRect(x: 16, y: 370, width: 172, height: 160)
        let botCard = CGRect(x: 16, y: 120, width: 172, height: 170)

        let world = PetWorld { [] }
        world.updateScreens([screen])
        world.acceptWindowFrames(
            [(id: 1, rect: topCard), (id: 2, rect: midCard), (id: 3, rect: botCard)],
            stageManagerIDs: [1, 2, 3]
        )

        let spans = world.atmosphereAccumulationSpans(intersecting: screen, coversWindows: false)
        let topSpan = spans.first { $0.id == 1 }!
        let botSpan = spans.first { $0.id == 3 }!

        XCTAssertGreaterThan(topSpan.startY, topSpan.endY, "Top Stage Manager card should slope downward from left to right")
        XCTAssertLessThan(botSpan.startY, botSpan.endY, "Bottom Stage Manager card should slope upward from left to right")

        var snow: [DesktopAtmosphereParticle] = []
        DesktopAtmosphere.fillParticles(
            into: &snow,
            env: PetWorld.CabinEnvironment(weather: .snow, isNight: true, intensity: 1.0, desktopAtmosphereEnabled: true, coversWindows: false, snowProgress: 1.0),
            time: 1.0,
            screen: screen,
            accumulationSpans: spans,
            occludingRects: world.occludingWindowRects(intersecting: screen)
        )
        let tiltedTiles = snow.compactMap { particle -> Int? in
            if case let .snowBank(_, _, _, _, tiltPx, _, _) = particle.spriteKey, tiltPx != 0 {
                return tiltPx
            }
            return nil
        }
        XCTAssertTrue(tiltedTiles.contains { $0 < 0 })
        XCTAssertTrue(tiltedTiles.contains { $0 > 0 })
    }

    func testSnowGrowsProgressivelyAndIsAperiodicAcrossChunks() {
        var currentFrames: PetWorld.WindowFrames = []
        let world = PetWorld { currentFrames }
        world.updateScreens([CGRect(x: 0, y: 0, width: 1440, height: 900)])
        world.cabinEnv = PetWorld.CabinEnvironment(weather: .snow, isNight: true, intensity: 1.0, desktopAtmosphereEnabled: true, coversWindows: false, snowProgress: 0.08)
        world.snowAccumulationProgress = 0.08

        let initial = world.snowAccumulationProgress
        for _ in 0..<20 {
            world.tick(0.5)
        }
        XCTAssertGreaterThan(world.snowAccumulationProgress, initial + 0.2)

        // Window returning from Stage Manager card to main stage must reset snow back to small dusting and regrow
        let cardRect = CGRect(x: 16, y: 500, width: 173, height: 170)
        let mainRect = CGRect(x: 220, y: 120, width: 1100, height: 740)
        currentFrames = [(id: 42, rect: cardRect)]
        world.acceptWindowFrames(currentFrames, stageManagerIDs: [42])
        for _ in 0..<80 { world.tick(0.5) }
        XCTAssertGreaterThan(world.windowSnowProgress(for: 42), 0.7)

        // Mid-flight transition suppresses snow
        currentFrames = [(id: 42, rect: CGRect(x: 120, y: 200, width: 520, height: 420))]
        world.acceptWindowFrames(currentFrames, transitioningIDs: [42])
        XCTAssertTrue(world.isWindowSettling(42))

        // Settling back at main stage resets window snow to small dusting (~0.06) and grows again
        currentFrames = [(id: 42, rect: mainRect)]
        world.acceptWindowFrames(currentFrames, stageManagerIDs: [])
        XCTAssertLessThan(world.windowSnowProgress(for: 42), 0.15)
        for _ in 0..<2 { world.tick(0.25) }
        XCTAssertFalse(world.isWindowSettling(42))
        let smallProgress = world.windowSnowProgress(for: 42)
        XCTAssertLessThan(smallProgress, 0.15)
        for _ in 0..<30 { world.tick(0.5) }
        XCTAssertGreaterThan(world.windowSnowProgress(for: 42), smallProgress + 0.25)

        let smallRows = DesktopAtmosphere.snowBankRows(variant: 2, cols: 64, phaseOffset: 0, growthStep: 2, leftTaper: true, rightTaper: true)
        let largeRows = DesktopAtmosphere.snowBankRows(variant: 2, cols: 64, phaseOffset: 0, growthStep: 16, leftTaper: true, rightTaper: true)
        let smallInk = smallRows.joined().filter { $0 != "." }.count
        let largeInk = largeRows.joined().filter { $0 != "." }.count
        XCTAssertGreaterThan(largeInk, smallInk * 2)

        // Adjacent 64-col chunks must be unique (non-repeating) while aligning at their seam
        let chunk0 = DesktopAtmosphere.snowBankRows(variant: 3, cols: 64, phaseOffset: 0, growthStep: 16, leftTaper: false, rightTaper: false)
        let chunk1 = DesktopAtmosphere.snowBankRows(variant: 3, cols: 64, phaseOffset: 64, growthStep: 16, leftTaper: false, rightTaper: false)
        XCTAssertNotEqual(chunk0, chunk1)
    }

    func testDesktopSceneBatcherEmitsAtmosphereFirstAndTracksTime() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let world = PetWorld { [] }
        world.updateScreens([screen])
        world.cabinEnv = PetWorld.CabinEnvironment(
            weather: .snow,
            isNight: true,
            intensity: 1.0,
            desktopAtmosphereEnabled: true,
            coversWindows: false,
            snowProgress: 1.0
        )

        var batcherNoPets = DesktopSceneBatcher()
        let sigAtT1 = batcherNoPets.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .headlessMock()
        )
        let atmosphereOnlyCount = batcherNoPets.spriteBatch.instances.count
        XCTAssertGreaterThan(atmosphereOnlyCount, 10)

        let sigAtT1Repeat = batcherNoPets.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .headlessMock()
        )
        XCTAssertEqual(sigAtT1, sigAtT1Repeat)

        world.t = 1.5
        let sigAtT2 = batcherNoPets.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .headlessMock()
        )
        XCTAssertNotEqual(sigAtT1, sigAtT2)

        let pet = Pet(def: Catalog.all[0])
        pet.x = 300
        pet.y = 10
        world.pets.append(pet)
        _ = batcherNoPets.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .headlessMock()
        )
        XCTAssertGreaterThan(batcherNoPets.spriteBatch.instances.count, atmosphereOnlyCount)
    }

    func testAnimationTierElevatesForEnabledAtmosphere() {
        let world = PetWorld { [] }
        world.updateScreens([CGRect(x: 0, y: 0, width: 1440, height: 900)])

        world.cabinEnv = PetWorld.CabinEnvironment(weather: .sunny, isNight: false, intensity: 1.0, desktopAtmosphereEnabled: true, coversWindows: false, snowProgress: 0)
        XCTAssertEqual(world.desktopAnimationTier, .low)

        for weather in [ResolvedWeather.rain, .wind, .snow] {
            world.cabinEnv = PetWorld.CabinEnvironment(weather: weather, isNight: false, intensity: 1.0, desktopAtmosphereEnabled: true, coversWindows: false, snowProgress: 0.5)
            XCTAssertEqual(world.desktopAnimationTier, .medium)
        }
    }

    func testAllAtmosphereSpriteGridsAndSnowBanksAreValid() {
        for kind in DesktopAtmosphereSpriteKind.allCases {
            let key = DesktopAtmosphereSpriteKey.fixed(kind)
            let rows = DesktopAtmosphere.spriteRows(for: key)
            XCTAssertFalse(rows.isEmpty, "Rows must not be empty for \(kind)")
            let width = rows[0].count
            XCTAssertGreaterThan(width, 0)
            XCTAssertTrue(rows.allSatisfy { $0.count == width }, "Rows must be rectangular for \(kind)")

            for isNight in [false, true] {
                let palette = DesktopAtmosphere.spritePalette(for: key, isNight: isNight)
                for row in rows {
                    for ch in row where ch != "." {
                        XCTAssertNotNil(palette[ch], "Missing palette color '\(ch)' for \(kind) isNight=\(isNight)")
                    }
                }
            }
        }

        let snowballRows = PetRadialArtwork.rows(for: .snowballPlay)
        XCTAssertEqual(snowballRows.count, PetRadialArtwork.gridSize)
        XCTAssertTrue(snowballRows.allSatisfy { $0.count == PetRadialArtwork.gridSize })
        let snowballPalette = PetRadialArtwork.palette(for: .snowballPlay, hovered: false, pressed: false)
        for row in snowballRows {
            for ch in row where ch != "." {
                XCTAssertNotNil(snowballPalette[ch], "Missing snowball radial palette color '\(ch)'")
            }
        }

        for variant in 0..<8 {
            for tilt in [-8, 0, 8] {
                for step in [2, 8, 16] {
                    let key = DesktopAtmosphereSpriteKey.snowBank(
                        variant: variant, cols: 64, phaseOffset: 64, growthStep: step, tiltPx: tilt, leftTaper: true, rightTaper: true
                    )
                    let rows = DesktopAtmosphere.spriteRows(for: key)
                    XCTAssertEqual(rows.count, DesktopAtmosphere.snowBankMaxHeightCols + abs(tilt))
                    for isNight in [false, true] {
                        let pal = DesktopAtmosphere.spritePalette(for: key, isNight: isNight)
                        for row in rows {
                            for ch in row where ch != "." {
                                XCTAssertNotNil(pal[ch])
                            }
                        }
                    }
                }
            }
        }
    }
}
