import AppKit
import Foundation
import XCTest
@testable import PawHerd

final class MetalPipelineTests: XCTestCase {
    func testMetalStructMemoryLayouts() {
        XCTAssertEqual(MemoryLayout<SpriteInstance>.stride, 64)
        XCTAssertEqual(MemoryLayout<SpriteInstance>.alignment, 16)
        XCTAssertEqual(MemoryLayout<ViewportUniforms>.stride, 16)
        XCTAssertEqual(MemoryLayout<RoomLightingUniforms>.stride, 224)
        XCTAssertEqual(MemoryLayout<RoomLightingUniforms>.alignment, 16)
    }

    func testShelfAtlasPackerPackingGutterAndOverflow() {
        var packer = ShelfAtlasPacker(width: 256, height: 256, gutter: 1)
        var allocated: [ShelfAtlasPacker.Region] = []

        for i in 0..<40 {
            let w = 24 + (i % 3) * 4
            let h = 24 + (i % 2) * 8
            guard let r = packer.allocate(width: w, height: h) else {
                XCTFail("Unexpected overflow at \(i)")
                return
            }
            XCTAssertGreaterThanOrEqual(r.uvRect.x, 0)
            XCTAssertGreaterThanOrEqual(r.uvRect.y, 0)
            XCTAssertLessThanOrEqual(r.uvRect.x + r.uvRect.z, 1.0001)
            XCTAssertLessThanOrEqual(r.uvRect.y + r.uvRect.w, 1.0001)

            // Verify non-overlap with 1px gutter
            for prev in allocated {
                let rRect = CGRect(x: r.x, y: r.y, width: r.width + 1, height: r.height + 1)
                let pRect = CGRect(x: prev.x, y: prev.y, width: prev.width + 1, height: prev.height + 1)
                XCTAssertFalse(rRect.intersects(pRect), "Overlapping atlas regions \(r) and \(prev)")
            }
            allocated.append(r)
        }
        XCTAssertEqual(packer.allocationCount, 40)
        XCTAssertGreaterThan(packer.utilization, 0.4)

        // Too large -> nil
        XCTAssertNil(packer.allocate(width: 300, height: 32))
        // Fill until overflow
        while packer.allocate(width: 32, height: 32) != nil {}
        XCTAssertNil(packer.allocate(width: 32, height: 32))

        packer.reset()
        XCTAssertEqual(packer.allocationCount, 0)
        XCTAssertNotNil(packer.allocate(width: 64, height: 64))
    }

    func testSpriteBatchBufferDirtySignatureDetectsSinglePixelChange() {
        var batch = SpriteBatchBuffer()
        batch.beginFrame()
        batch.appendTexturedQuad(
            destRect: CGRect(x: 100, y: 200, width: 48, height: 48),
            uvRect: SIMD4<Float>(0.1, 0.2, 0.05, 0.05)
        )
        let sig1 = batch.frameSignature

        batch.beginFrame()
        batch.appendTexturedQuad(
            destRect: CGRect(x: 100, y: 200, width: 48, height: 48),
            uvRect: SIMD4<Float>(0.1, 0.2, 0.05, 0.05)
        )
        XCTAssertEqual(batch.frameSignature, sig1)

        batch.beginFrame()
        batch.appendTexturedQuad(
            destRect: CGRect(x: 101, y: 200, width: 48, height: 48),
            uvRect: SIMD4<Float>(0.1, 0.2, 0.05, 0.05)
        )
        XCTAssertNotEqual(batch.frameSignature, sig1)

        batch.beginFrame()
        batch.appendTexturedQuad(
            destRect: CGRect(x: 101, y: 200, width: 48, height: 48),
            uvRect: SIMD4<Float>(0.1, 0.2, 0.05, 0.05),
            tint: SIMD4<Float>(1, 1, 1, 0.5)
        )
        XCTAssertNotEqual(batch.frameSignature, sig1)
    }

    func testDesktopSceneBatcherCoversAllElementsAndDepthOrdering() {
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let now = Date()

        for i in 0..<50 {
            let p = Pet(def: Catalog.all[i % Catalog.all.count])
            p.stats = AgentStats(sessions: 20, tokens: 5_000_000, lastActive: now)
            p.level = 30 // includes crown
            p.x = 60 + CGFloat(i * 32)
            p.y = 0
            p.state = .idle
            p.emit(.heart, count: 2)
            if i == 0 { p.say("Hello GPU!") }
            world.pets.append(p)
        }
        world.openRadialMenu(for: world.pets[1])
        world.radialProgress = 1.0
        world.hoveredRadialAction = .forceSleep

        var batcher = DesktopSceneBatcher()
        let sig1 = batcher.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .headlessMock()
        )
        // Expected sprites: 1 cabin + 50 pets + 50 crowns + 100 particles + 1 hover glow + radial buttons
        XCTAssertGreaterThan(batcher.spriteBatch.instances.count, 200)
        // Expected UI: 1 bubble + 1 radial badge + 1 radial tooltip
        XCTAssertGreaterThanOrEqual(batcher.uiBatch.instances.count, 3)

        for inst in batcher.spriteBatch.instances + batcher.uiBatch.instances {
            XCTAssertTrue(inst.destRect.x.isFinite && inst.destRect.y.isFinite)
            XCTAssertGreaterThan(inst.destRect.z, 0)
            XCTAssertGreaterThan(inst.destRect.w, 0)
        }

        let sig2 = batcher.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .headlessMock()
        )
        XCTAssertEqual(sig1, sig2)

        world.pets[2].x += 1
        let sig3 = batcher.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .headlessMock()
        )
        XCTAssertNotEqual(sig1, sig3)
    }

    func testRoomStaticGeometryAndMaskBuilder() {
        let metrics = RoomStaticGeometryBuilder.Metrics(
            gridW: 384, gridH: 203, cx: 192, topY: 33.5, halfW: 192, isoSlope: 0.47
        )
        let bufs = RoomStaticGeometryBuilder.build(m: metrics, palette: .night, showFootprints: true)
        XCTAssertEqual(bufs.basePixels.count, 384 * 203)
        XCTAssertEqual(bufs.maskPixels.count, 384 * 203)

        var glassCount = 0
        var floorCount = 0
        var propCount = 0
        var shadeCount = 0
        for m in bufs.maskPixels {
            if (m & 0x0000_00FF) != 0 { glassCount += 1 }
            if (m & 0x0000_FF00) != 0 { floorCount += 1 }
            if (m & 0x00FF_0000) != 0 { propCount += 1 }
            if (m & 0xFF00_0000) != 0 { shadeCount += 1 }
        }
        XCTAssertGreaterThan(glassCount, 400)
        XCTAssertGreaterThan(floorCount, 10_000)
        XCTAssertGreaterThan(propCount, 500)
        XCTAssertGreaterThan(shadeCount, 20)

        for mode in [AppWeather.sunny, .rain, .wind, .snow] {
            let weather = WeatherState.resolve(mode: mode, hour: 18.0)
            let lighting = RoomTimeLighting.forHour(18.0, weather: weather)
            let u = RoomLightingUniforms(
                lighting: lighting, gridW: 384, gridH: 203, cx: 192, topY: 33.5,
                halfW: 192, isoSlope: 0.47, elapsed: 1.5, isDark: true, windowHovered: true
            )
            XCTAssertEqual(u.gridMetrics.x, 384)
            XCTAssertEqual(u.weatherParams.y, 1)
        }
    }

    func testMetalEngineShaderCompilationAndOffscreenRender() throws {
        guard let engine = MetalEngine.shared else {
            throw XCTSkip("Metal GPU unavailable in current sandbox environment")
        }

        let world = PetWorld { [] }
        let screen = CGRect(x: 0, y: 0, width: 640, height: 360)
        world.updateScreens([screen])
        let p = Pet(def: Catalog.all[0])
        p.x = 120; p.y = 40; p.state = .idle
        world.pets = [p]

        var batcher = DesktopSceneBatcher()
        _ = batcher.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .live(engine: engine)
        )
        let vp = ViewportUniforms(viewportSize: SIMD2<Float>(640, 360), backingScale: 2, time: 0)
        let overlayImg = engine.renderSpritesOffscreen(
            spriteInstances: batcher.spriteBatch.instances,
            uiInstances: batcher.uiBatch.instances,
            viewport: vp
        )
        XCTAssertNotNil(overlayImg)

        let roomRenderer = MetalRoomRenderer(engine: engine)
        let metrics = RoomStaticGeometryBuilder.Metrics(
            gridW: 384, gridH: 203, cx: 192, topY: 33.5, halfW: 192, isoSlope: 0.47
        )
        let lighting = RoomTimeLighting.night
        let roomImg = roomRenderer.renderOffscreen(
            metrics: metrics,
            palette: .night,
            showFootprints: true,
            lighting: lighting,
            spriteInstances: [],
            uiInstances: [],
            viewport: vp
        )
        XCTAssertNotNil(roomImg)
    }

    func testChristmasRoomMetalPreservesPrelitArtwork() throws {
        guard let engine = MetalEngine.shared else { throw XCTSkip("Metal unavailable") }
        let manager = AppearanceManager.shared
        let previous = manager.worldTheme
        defer { manager.worldTheme = previous }
        manager.worldTheme = .christmas
        let renderer = MetalRoomRenderer(engine: engine)
        let metrics = RoomStaticGeometryBuilder.Metrics(
            gridW: 760, gridH: 730, cx: 380, topY: 340, halfW: 360, isoSlope: 0.5
        )
        let viewport = ViewportUniforms(viewportSize: SIMD2<Float>(760, 730), backingScale: 1, time: 0)
        for dark in [false, true] {
            let image = try XCTUnwrap(renderer.renderOffscreen(
                metrics: metrics, palette: dark ? .night : .day, showFootprints: false,
                lighting: dark ? .night : .day, spriteInstances: [], uiInstances: [], viewport: viewport
            ))
            let output = NSBitmapImageRep(cgImage: image)
            let scene = RoomScene.compose(width: 760, height: 730, isDark: dark, layout: .christmas)
            for (x, y) in [(565, 380), (495, 260), (377, 480)] {
                let pixel = scene.pixels[y * 760 + x]
                let color = try XCTUnwrap(output.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB))
                XCTAssertEqual(color.redComponent * 255, CGFloat(pixel & 255), accuracy: 3)
            }
        }
    }

    func testRoomTimeChangesWindowAndFloorWithinSamePalette() throws {
        guard let engine = MetalEngine.shared else { throw XCTSkip("Metal unavailable") }
        let renderer = MetalRoomRenderer(engine: engine)
        let manager = AppearanceManager.shared
        let previous = manager.worldTheme
        defer { manager.worldTheme = previous }
        let metrics = RoomStaticGeometryBuilder.Metrics(
            gridW: 760, gridH: 730, cx: 380, topY: 340, halfW: 360, isoSlope: 0.5
        )
        let viewport = ViewportUniforms(viewportSize: SIMD2<Float>(760, 730), backingScale: 1, time: 0)
        for theme in WorldTheme.allCases {
            manager.worldTheme = theme
            var previousFrame: [UInt32]?
            for hour in [7, 12, 18, 23] {
                let dark = hour >= 19
                let light = RoomTimeLighting.forHour(Double(hour), weather: .init(kind: .sunny, intensity: 1))
                let frame = RoomScene.compose(width: 760, height: 730, isDark: dark, layout: theme.layout, lighting: light)
                let image = try XCTUnwrap(renderer.renderOffscreen(
                    metrics: metrics, palette: dark ? .night : .day, showFootprints: false,
                    lighting: light, spriteInstances: [], uiInstances: [], viewport: viewport
                ))
                let output = NSBitmapImageRep(cgImage: image)
                for (x, y) in [(155, 221), (284, 487), (362, 541)] {
                    let pixel = frame.pixels[y * 760 + x]
                    let color = try XCTUnwrap(output.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB))
                    XCTAssertEqual(color.redComponent * 255, CGFloat(pixel & 255), accuracy: 3)
                    XCTAssertEqual(color.blueComponent * 255, CGFloat((pixel >> 16) & 255), accuracy: 3)
                }
                if let previousFrame {
                    XCTAssertNotEqual(previousFrame[221 * 760 + 155], frame.pixels[221 * 760 + 155])
                    let floorChanged = (440..<560).contains { y in
                        let strip = (y * 760 + 185)..<(y * 760 + 410)
                        return previousFrame[strip] != frame.pixels[strip]
                    }
                    XCTAssertTrue(floorChanged, "Expected the floor projection to move at hour \(hour)")
                }
                previousFrame = frame.pixels
            }
        }
    }

    func testDesktopSceneBatcherSkipsPaletteEvaluationOnCacheHit() {
        let world = PetWorld { [] }
        let screen = CGRect(x: 0, y: 0, width: 1280, height: 720)
        world.updateScreens([screen])
        let p = Pet(def: Catalog.all[0])
        p.x = 200; p.y = 40; p.state = .idle
        world.pets = [p]

        var cache: [MetalEngine.AtlasPetKey: AtlasSpriteEntry] = [:]
        var paletteEvalCount = 0
        let provider = DesktopAtlasProvider(
            spriteLookup: { key, rows, palette, outline, outlineColor, _, _, _ in
                if let hit = cache[key] { return hit }
                _ = palette()
                _ = outlineColor()
                paletteEvalCount += 1
                let grid = rows()
                let cols = grid.map(\.count).max() ?? 16
                let pad: CGFloat = outline ? 1 : 0
                let entry = AtlasSpriteEntry(
                    uvRect: SIMD4<Float>(0, 0, 0.05, 0.05),
                    padding: pad,
                    logicalSize: CGSize(width: CGFloat(cols) + 2 * pad, height: CGFloat(max(1, grid.count)) + 2 * pad)
                )
                cache[key] = entry
                return entry
            },
            uiLookup: { _, size, _, _ in
                AtlasSpriteEntry(uvRect: SIMD4<Float>(0, 0, 0.05, 0.05), padding: 0, logicalSize: size)
            }
        )

        var batcher = DesktopSceneBatcher()
        _ = batcher.buildFrame(world: world, screenOrigin: .zero, viewportSize: screen.size, backingScale: 2, atlas: provider)
        let warmupCount = paletteEvalCount
        XCTAssertGreaterThan(warmupCount, 0)

        for _ in 0..<20 {
            _ = batcher.buildFrame(world: world, screenOrigin: .zero, viewportSize: screen.size, backingScale: 2, atlas: provider)
        }
        XCTAssertEqual(paletteEvalCount, warmupCount)
    }

    func testDesktopTileBinnerProducesMinimalTilesAndStableSignatures() {
        let viewport = CGSize(width: 2560, height: 1440)
        var binner = DesktopTileBinner()

        let petA = SpriteInstance(
            destRect: SIMD4<Float>(24, 24, 48, 48),
            uvRect: SIMD4<Float>(0, 0, 0.1, 0.1),
            tint: SIMD4<Float>(1, 1, 1, 1)
        )
        let petB = SpriteInstance(
            destRect: SIMD4<Float>(2200, 1100, 48, 48),
            uvRect: SIMD4<Float>(0.2, 0.2, 0.1, 0.1),
            tint: SIMD4<Float>(1, 1, 1, 1)
        )

        let tiles1 = binner.bin(sprites: [petA, petB], uis: [], viewportSize: viewport)
        XCTAssertEqual(tiles1.count, 2)
        let coordA = DesktopTileCoord(col: 0, row: 0)
        let coordB = DesktopTileCoord(col: 8, row: 4)
        XCTAssertNotNil(tiles1[coordA])
        XCTAssertNotNil(tiles1[coordB])
        let sigA1 = tiles1[coordA]!.signature
        let sigB1 = tiles1[coordB]!.signature

        // Identical frame yields identical signatures
        let tiles2 = binner.bin(sprites: [petA, petB], uis: [], viewportSize: viewport)
        XCTAssertEqual(tiles2[coordA]?.signature, sigA1)
        XCTAssertEqual(tiles2[coordB]?.signature, sigB1)

        // Move petA by 1px; only tile A changes signature, tile B stays identical
        var movedA = petA
        movedA.destRect.x += 1
        let tiles3 = binner.bin(sprites: [movedA, petB], uis: [], viewportSize: viewport)
        XCTAssertNotEqual(tiles3[coordA]?.signature, sigA1)
        XCTAssertEqual(tiles3[coordB]?.signature, sigB1)

        // Remove petB; empty tile B disappears
        let tiles4 = binner.bin(sprites: [movedA], uis: [], viewportSize: viewport)
        XCTAssertEqual(tiles4.count, 1)
        XCTAssertNil(tiles4[coordB])
    }

    func testMetalEngineRenderTilePassesEmptyNoOp() throws {
        guard let engine = MetalEngine.shared else {
            throw XCTSkip("Metal GPU unavailable in current sandbox environment")
        }
        engine.renderTilePasses([])
    }

    func testSpriteLayerOverlayViewRendersMinimalLayersAndSkipsUnchangedFrames() {
        let screen = CGRect(x: 0, y: 0, width: 2560, height: 1440)
        let world = PetWorld { [] }
        world.updateScreens([screen])

        let p1 = Pet(def: Catalog.all[0])
        p1.x = 120; p1.y = 0; p1.state = .idle
        p1.say("Hi")
        p1.emit(.heart, count: 1)

        let p2 = Pet(def: Catalog.all[1])
        p2.x = 400; p2.y = 0; p2.state = .idle
        world.pets = [p1, p2]

        let view = SpriteLayerOverlayView(frame: screen, world: world, screenOrigin: .zero)
        view.renderFrame()
        let activeCount = view.activeLayerCount
        XCTAssertGreaterThan(activeCount, 0)
        // Re-rendering without state change keeps identical sublayer count and skips work
        view.renderFrame()
        XCTAssertEqual(view.activeLayerCount, activeCount)

        // Empty viewport clears all sublayers
        let emptyView = SpriteLayerOverlayView(
            frame: CGRect(x: 0, y: 0, width: 2560, height: 1440),
            world: PetWorld { [] },
            screenOrigin: CGPoint(x: 5000, y: 0)
        )
        emptyView.renderFrame()
        XCTAssertEqual(emptyView.activeLayerCount, 0)
    }

    func testSpriteLayerOverlayViewRadialGlowAndSlotReuseTransitionsSafely() {
        let screen = CGRect(x: 0, y: 0, width: 1280, height: 720)
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let p = Pet(def: Catalog.all[0])
        p.x = 300; p.y = 40; p.state = .idle
        world.pets = [p]

        let view = SpriteLayerOverlayView(frame: screen, world: world, screenOrigin: .zero)
        view.renderFrame()

        // Open radial menu with hover glow (creates non-nil CGColor fill slot)
        world.openRadialMenu(for: p)
        world.radialProgress = 1.0
        world.hoveredRadialAction = .forceSleep
        view.renderFrame()
        XCTAssertGreaterThan(view.activeLayerCount, 2)

        // Hover off -> nil fillColor transition; close menu -> slot removal/reuse
        world.hoveredRadialAction = nil
        view.renderFrame()
        world.closeRadialMenu()
        world.radialProgress = 0
        world.hoveredNest = true
        view.renderFrame()
        world.hoveredNest = false
        view.renderFrame()
        XCTAssertGreaterThan(view.activeLayerCount, 0)
    }

    func testPetRoomCanvasViewMetalLayoutDoesNotTrapWithFixedDayNightLighting() throws {
        guard MetalEngine.isAvailable else {
            throw XCTSkip("Metal GPU unavailable in current sandbox environment")
        }
        let world = PetWorld { [] }
        world.updateScreens([CGRect(x: 0, y: 0, width: 1280, height: 720)])
        let pet = Pet(def: Catalog.all[0])
        world.pets = [pet]
        world.sendToNest(pet, immediate: true)

        let prevOverride = AppearanceManager.shared.overrideAppearance
        defer { AppearanceManager.shared.overrideAppearance = prevOverride }

        let controller = MainWindowController(world: world, useMetal: true, refreshStats: { $0() })
        for mode in [AppAppearance.light, .dark] {
            AppearanceManager.shared.overrideAppearance = mode
            let snapshot = controller.renderSnapshot(page: .pets)
            XCTAssertNotNil(snapshot)
        }
    }
}
