import AppKit
import Foundation
import XCTest
@testable import PawHerd

final class DesktopAtmosphereTests: XCTestCase {
    func testDisabledAtmosphereProducesNoParticlesAndKeepsIdleTier() {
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

        XCTAssertTrue(buffer.isEmpty)
        XCTAssertEqual(world.desktopAnimationTier, .idle)
        XCTAssertFalse(world.hasActiveDesktopAnimation)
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
