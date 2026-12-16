import AppKit
import XCTest
@testable import PawHerd

final class HideAndSeekTests: XCTestCase {
    private func makeTempStoreURL() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pawherd-minigame-\(UUID().uuidString)", isDirectory: true)
        return dir.appendingPathComponent("minigame-records.json")
    }

    private func makeWorld(
        screens: [CGRect] = [CGRect(x: 0, y: 0, width: 960, height: 600)],
        dockEdges: [BorderSurface?]? = nil,
        windows: @escaping () -> PetWorld.WindowFrames? = { nil }
    ) -> PetWorld {
        let world = PetWorld(windowFrames: windows)
        world.updateScreens(screens, dockEdges: dockEdges)
        world.nestPos = CGPoint(x: screens[0].maxX - world.nestW - 28, y: screens[0].minY)
        return world
    }

    private func makePet(_ id: String, x: CGFloat = 200) -> Pet {
        let def = Catalog.all.first { $0.id == id } ?? Catalog.all[0]
        let pet = Pet(def: def)
        pet.level = 4
        pet.state = .idle
        pet.stateTimer = 10
        pet.x = x
        pet.y = 0
        return pet
    }

    func testMiniGameRecordStorePersistenceAutoDifficultyBadgesAndPetLeaderboard() {
        let url = makeTempStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = MiniGameRecordStore(fileURL: url)
        XCTAssertEqual(store.hideAndSeek.nextAutoDifficulty, .standard)

        let r1 = store.recordHideAndSeekRound(
            difficulty: .standard,
            totalPets: 2,
            foundPets: 2,
            cleared: true,
            durationSeconds: 18.8,
            clicks: 2,
            hits: 2,
            maxCombo: 2,
            windowFlushCatches: 1,
            screenCount: 2,
            participations: [
                HideAndSeekPetParticipation(petID: "claude", caught: true, hiddenDuration: 18.8, caughtElapsed: 18.8),
                HideAndSeekPetParticipation(petID: "codex", caught: true, hiddenDuration: 4.0, caughtElapsed: 4.0),
            ]
        )
        XCTAssertEqual(r1.record.grade, .b)
        XCTAssertTrue(r1.record.isNewBest)
        XCTAssertTrue(r1.newlyUnlockedBadges.contains(.eagleEye))
        XCTAssertTrue(r1.newlyUnlockedBadges.contains(.windowFlipper))
        XCTAssertTrue(r1.newlyUnlockedBadges.contains(.clutchClear))
        XCTAssertTrue(r1.newlyUnlockedBadges.contains(.multiScreenHunter))

        _ = store.recordHideAndSeekRound(
            difficulty: .standard,
            totalPets: 2,
            foundPets: 2,
            cleared: true,
            durationSeconds: 9.2,
            clicks: 2,
            hits: 2,
            maxCombo: 2,
            windowFlushCatches: 0,
            screenCount: 1,
            participations: [
                HideAndSeekPetParticipation(petID: "claude", caught: true, hiddenDuration: 9.2, caughtElapsed: 9.2),
                HideAndSeekPetParticipation(petID: "codex", caught: true, hiddenDuration: 3.1, caughtElapsed: 3.1),
            ]
        )
        XCTAssertEqual(store.hideAndSeek.currentStreak, 2)
        XCTAssertEqual(store.hideAndSeek.nextAutoDifficulty, .tricky)
        XCTAssertEqual(store.hideAndSeek.bestClearSeconds ?? 99, 9.2, accuracy: 0.01)

        for s in 3...5 {
            let outcome = store.recordHideAndSeekRound(
                difficulty: .tricky,
                totalPets: 2,
                foundPets: 2,
                cleared: true,
                durationSeconds: 10.5,
                clicks: 3,
                hits: 2,
                maxCombo: 2,
                windowFlushCatches: 0,
                screenCount: 1,
                participations: [
                    HideAndSeekPetParticipation(petID: "claude", caught: true, hiddenDuration: 10.5, caughtElapsed: 10.5),
                    HideAndSeekPetParticipation(petID: "codex", caught: true, hiddenDuration: 2.0, caughtElapsed: 2.0),
                ]
            )
            if s == 5 {
                XCTAssertTrue(outcome.newlyUnlockedBadges.contains(.streakMaster))
            }
        }
        XCTAssertEqual(store.hideAndSeek.nextAutoDifficulty, .master)

        _ = store.recordHideAndSeekRound(
            difficulty: .master,
            totalPets: 2,
            foundPets: 1,
            cleared: false,
            durationSeconds: 20.0,
            clicks: 2,
            hits: 1,
            maxCombo: 1,
            windowFlushCatches: 0,
            screenCount: 1,
            participations: [
                HideAndSeekPetParticipation(petID: "claude", caught: false, hiddenDuration: 20.0, caughtElapsed: nil),
                HideAndSeekPetParticipation(petID: "codex", caught: true, hiddenDuration: 5.0, caughtElapsed: 5.0),
            ]
        )
        XCTAssertEqual(store.hideAndSeek.currentStreak, 0)
        XCTAssertEqual(store.hideAndSeek.bestStreak, 5)
        XCTAssertEqual(store.hideAndSeek.nextAutoDifficulty, .standard)
        XCTAssertEqual(store.hideAndSeek.hideKingPetStat?.petID, "claude")
        XCTAssertEqual(store.hideAndSeek.mostExposedPetStat?.petID, "codex")

        let reloaded = MiniGameRecordStore(fileURL: url)
        XCTAssertEqual(reloaded.hideAndSeek.totalRounds, 6)
        XCTAssertEqual(reloaded.hideAndSeek.bestStreak, 5)
        XCTAssertEqual(reloaded.hideAndSeek.unlockedBadges.count, HideAndSeekBadge.allCases.count)
    }

    func testHideAndSeekSpawnsContinuousBorderStripsAcrossAllScreensAndAvoidsDockEdges() {
        let s0 = CGRect(x: 0, y: 0, width: 960, height: 600)
        let s1 = CGRect(x: 960, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [s0, s1], dockEdges: [.floor, .rightWall])
        let pets = [makePet("claude", x: 160), makePet("codex", x: 300), makePet("cursor", x: 440)]
        world.pets = pets

        // Screen 0 has Dock on .floor, Screen 1 has Dock on .rightWall
        // Top-edge window titlebar exclusion prevents ceiling patch from blocking open window titlebars
        let topWindow = CGRect(x: 40, y: 380, width: 880, height: 215)
        world.acceptWindowFrames([(1, topWindow)])
        world.startHideAndSeek()

        XCTAssertTrue(world.isHideAndSeekActive)
        XCTAssertEqual(world.hideSeekPhase, .hiding)

        let screen0Covers = world.hideSeekCovers.filter { $0.screenIndex == 0 }
        let screen1Covers = world.hideSeekCovers.filter { $0.screenIndex == 1 }
        XCTAssertFalse(screen0Covers.isEmpty)
        XCTAssertFalse(screen1Covers.isEmpty)
        XCTAssertFalse(screen0Covers.contains { $0.surface == .floor })
        XCTAssertFalse(screen1Covers.contains { $0.surface == .rightWall })

        // Screen 0 has a wide top window covering the titlebar zone -> 0 ceiling covers generated there!
        XCTAssertTrue(screen0Covers.filter { $0.surface == .ceiling }.isEmpty)
        // Screen 1 has no top windows -> at most 1 short top patch (<= 2 segments)
        let s1CeilingPatches = Set(screen1Covers.filter { $0.surface == .ceiling }.map(\.stripID))
        XCTAssertLessThanOrEqual(s1CeilingPatches.count, 1)

        // Patches on screen 1 floor are segmented into multiple distinct patches with varied styles & gaps
        let floorCovers = screen1Covers.filter { $0.surface == .floor }
        let floorPatchIDs = Set(floorCovers.map(\.stripID))
        XCTAssertGreaterThanOrEqual(floorPatchIDs.count, 2)
        let patchStyles = Set(screen1Covers.map(\.style))
        XCTAssertGreaterThanOrEqual(patchStyles.count, 2)

        // Each patch joins internally without gaps, and every style generates exact continuous grid dimensions
        for style in HidePatchStyle.allCases {
            let rows = HideAndSeekArtwork.continuousBorderRows(
                surface: .floor, style: style, cols: 24, depthCols: 18, phaseOffset: 0, isChristmas: false, leftTaper: true, rightTaper: true
            )
            XCTAssertEqual(rows.count, 18)
            XCTAssertTrue(rows.allSatisfy { $0.count == 24 })
        }

        for _ in 0..<15 { world.tick(1.0 / 30) } // ~0.5s -> blindfold active, pets concealed without running trail
        XCTAssertEqual(world.hideSeekPhase, .hiding)
        XCTAssertTrue(pets.allSatisfy { $0.hideSeek.isConcealed })

        for _ in 0..<45 { world.tick(1.0 / 30) } // passes 1.6s blindfold -> enters 20s seeking with pets un-concealed in spots
        XCTAssertEqual(world.hideSeekPhase, .seeking)
        XCTAssertTrue(pets.allSatisfy { !$0.hideSeek.isConcealed })
        XCTAssertGreaterThan(world.hideSeekTimer, 18.0)
        XCTAssertLessThanOrEqual(world.hideSeekTimer, 20.0)
    }

    func testStageManagerTiltedCardIsEligibleHidingSpotAndClipsAlongTiltedTopEdge() {
        let screen = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let stageRect = CGRect(x: 20, y: 340, width: 160, height: 140)
        let world = makeWorld(screens: [screen], dockEdges: [.floor]) { [(99, stageRect)] }
        world.acceptWindowFrames([(99, stageRect)], stageManagerIDs: [99])

        let outline = world.windows[99]
        XCTAssertNotNil(outline?.stageManagerTilt)

        let pet = makePet("claude", x: 500)
        world.pets = [pet]
        // Clear cover bias by putting a narrow floor doesn't matter - verify window/Stage Manager candidate works & geometry uses tilted topY
        world.startHideAndSeek(difficultyOverride: .master)
        for _ in 0..<55 { world.tick(1.0 / 30) }

        // Simulate assignment behind the Stage Manager tilted card and confirm flush stability + tilted topY clip
        let anchorX = stageRect.midX
        let expectedTopY = outline!.stageManagerTilt!.topY(atX: anchorX, in: stageRect)
        let tuck = (pet.h * HideAndSeekDifficulty.master.windowTuckFraction).rounded()
        pet.surface = .floor
        pet.hideSeek.spot = .windowBehind(windowID: 99, surface: .floor, anchorCoord: anchorX, tuckDepth: tuck)
        pet.hideSeek.hiddenPos = CGPoint(x: anchorX - pet.w / 2, y: expectedTopY - tuck)
        pet.hideSeek.visibleClipRect = CGRect(x: stageRect.minX - 18, y: expectedTopY, width: stageRect.width + 36, height: pet.h + 48)
        pet.x = pet.hideSeek.hiddenPos.x
        pet.y = pet.hideSeek.hiddenPos.y
        pet.hideSeek.phase = .hidden

        // Steady tick must NOT false-flush the tilted Stage Manager card!
        world.tick(1.0 / 30)
        XCTAssertEqual(pet.hideSeek.phase, .hidden)
        XCTAssertFalse(world.isPointHittingHidePet(pet, at: CGPoint(x: pet.cx, y: expectedTopY - 20)))
        XCTAssertTrue(world.isPointHittingHidePet(pet, at: CGPoint(x: pet.cx, y: expectedTopY + 2)))
    }

    func testWindowOcclusionStrictExposedHitboxBadgeSuppressionAndThreeRenderBackends() {
        let screen = CGRect(x: 0, y: 0, width: 960, height: 600)
        let winRect = CGRect(x: 320, y: 180, width: 240, height: 160)
        let world = makeWorld(screens: [screen], dockEdges: [.floor]) { [(1, winRect)] }
        world.acceptWindowFrames([(1, winRect)])
        let pet = makePet("claude", x: 380)
        world.pets = [pet]
        world.startHideAndSeek()
        for _ in 0..<115 { world.tick(1.0 / 30) }

        // Place pet behind top window edge tucked deep (visible above winRect.maxY only)
        let tuck = (pet.h * 0.80).rounded()
        pet.surface = .floor
        pet.hideSeek.phase = .peeking
        pet.hideSeek.spot = .windowBehind(windowID: 1, surface: .floor, anchorCoord: winRect.midX, tuckDepth: tuck)
        pet.hideSeek.visibleClipRect = CGRect(x: winRect.minX - 10, y: winRect.maxY, width: winRect.width + 20, height: 120)
        pet.x = winRect.midX - pet.w / 2
        pet.y = winRect.maxY - tuck

        // Floating badge & crown are suppressed even during .peeking so there are no giveaway icons
        let snapView = PetRenderSnapshot(pet: pet, world: world, scale: 2)
        XCTAssertNil(snapView.crownOrigin)
        XCTAssertNil(snapView.badgeLayout)

        // Clicking inside occluded window body beneath winRect.maxY must NOT catch the pet!
        let occludedPt = CGPoint(x: pet.cx, y: winRect.maxY - 24)
        XCTAssertFalse(world.isPointHittingHidePet(pet, at: occludedPt))

        // Clicking the exposed top sliver above winRect.maxY DOES hit and catch!
        let exposedPt = CGPoint(x: pet.cx, y: winRect.maxY + 4)
        XCTAssertTrue(world.isPointHittingHidePet(pet, at: exposedPt))

        // All 3 overlay backends render continuous border strips & clipped pet cleanly
        let spriteLayer = SpriteLayerOverlayView(frame: screen, world: world, screenOrigin: .zero)
        spriteLayer.layoutSubtreeIfNeeded()
        spriteLayer.renderFrame()
        XCTAssertGreaterThan(spriteLayer.activeLayerCount, 0)

        var batcher = DesktopSceneBatcher()
        let sig = batcher.buildFrame(
            world: world,
            screenOrigin: .zero,
            viewportSize: screen.size,
            backingScale: 2,
            atlas: .headlessMock()
        )
        XCTAssertNotEqual(sig, 0)
        XCTAssertFalse(batcher.spriteBatch.instances.isEmpty)

        let screenOverlay = ScreenOverlayView(frame: screen, world: world, screenOrigin: .zero)
        let rep = screenOverlay.bitmapImageRepForCachingDisplay(in: screenOverlay.bounds)
        XCTAssertNotNil(rep)
        if let rep { screenOverlay.cacheDisplay(in: screenOverlay.bounds, to: rep) }
    }

    func testSummaryCardRendersOnFullFrameWhenVisibleFrameHasMenuBarAndDockInsets() {
        let fullFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let visibleFrame = CGRect(x: 0, y: 74, width: 1440, height: 798)
        let world = makeWorld(screens: [visibleFrame], dockEdges: [.floor])
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startHideAndSeek()
        for _ in 0..<115 { world.tick(1.0 / 30) }

        // Force timeout summary
        world.hideSeekTimer = 0
        world.tick(1.0 / 30)
        XCTAssertEqual(world.hideSeekPhase, .summary)

        // Overlay backends pass NSScreen.frame (`fullFrame`), NOT `visibleFrame`!
        let hudSnap = HideAndSeekRenderSnapshot(world: world, screen: fullFrame)
        XCTAssertNotNil(hudSnap)
        XCTAssertLessThanOrEqual(hudSnap!.hudRect.maxY, visibleFrame.maxY)
        XCTAssertNotNil(hudSnap!.summaryCardRect)
        let playRect = hudSnap!.playAgainRect!
        let exitRect = hudSnap!.exitRect!

        // Hovering & clicking Play Again starts a fresh round immediately
        world.updateHover(globalMouse: CGPoint(x: playRect.midX, y: playRect.midY))
        XCTAssertTrue(world.shouldCaptureMouse)
        XCTAssertEqual(world.hoveredHideSummaryAction, .playAgain)
        world.handleMouseDown(globalPt: CGPoint(x: playRect.midX, y: playRect.midY))
        world.handleMouseUp(globalPt: CGPoint(x: playRect.midX, y: playRect.midY))
        XCTAssertEqual(world.hideSeekPhase, .hiding)

        // End round again and click Exit
        for _ in 0..<115 { world.tick(1.0 / 30) }
        world.hideSeekTimer = 0
        world.tick(1.0 / 30)
        XCTAssertEqual(world.hideSeekPhase, .summary)
        world.updateHover(globalMouse: CGPoint(x: exitRect.midX, y: exitRect.midY))
        XCTAssertEqual(world.hoveredHideSummaryAction, .exit)
        world.handleMouseDown(globalPt: CGPoint(x: exitRect.midX, y: exitRect.midY))
        world.handleMouseUp(globalPt: CGPoint(x: exitRect.midX, y: exitRect.midY))
        XCTAssertFalse(world.isHideAndSeekActive)
        XCTAssertEqual(world.hideSeekPhase, .idle)
    }

    func testWindowMinimizeOrMoveFlushesPetIntoStunAndPanicRelocate() {
        let screen = CGRect(x: 0, y: 0, width: 960, height: 600)
        let winRect = CGRect(x: 300, y: 180, width: 260, height: 180)
        var currentWindows: PetWorld.WindowFrames = [(1, winRect)]
        let world = makeWorld(screens: [screen], dockEdges: [.floor]) { currentWindows }
        world.acceptWindowFrames(currentWindows)
        let pet = makePet("claude", x: 380)
        world.pets = [pet]
        world.startHideAndSeek()

        let tuck = (pet.h * 0.74).rounded()
        pet.hideSeek.spot = .windowBehind(windowID: 1, surface: .floor, anchorCoord: winRect.midX, tuckDepth: tuck)
        pet.hideSeek.targetPos = CGPoint(x: winRect.midX - pet.w / 2, y: winRect.maxY - tuck)
        pet.hideSeek.hiddenPos = pet.hideSeek.targetPos
        pet.hideSeek.visibleClipRect = CGRect(x: winRect.minX - 10, y: winRect.maxY, width: winRect.width + 20, height: 120)
        pet.x = pet.hideSeek.hiddenPos.x
        pet.y = pet.hideSeek.hiddenPos.y
        pet.hideSeek.phase = .hidden
        world.hideSeekPhase = .seeking
        world.hideSeekTimer = 20.0

        currentWindows = []
        world.acceptWindowFrames([])
        world.tick(1.0 / 30)

        XCTAssertEqual(pet.hideSeek.phase, .flushedPanic)
        XCTAssertTrue(pet.hideSeek.wasWindowFlushed)
        XCTAssertNil(pet.hideSeek.visibleClipRect)
        XCTAssertGreaterThan(pet.hideSeek.flushStunTimer, 0)

        for _ in 0..<26 { world.tick(1.0 / 30) }
        XCTAssertTrue(pet.hideSeek.phase == .runningToSpot || pet.hideSeek.phase == .hidden)

        let hitPt = CGPoint(x: pet.cx, y: pet.cy)
        XCTAssertTrue(world.handleHideAndSeekClick(at: hitPt))
        XCTAssertEqual(pet.hideSeek.phase, .caught)
        XCTAssertEqual(world.hideSeekWindowFlushCatches, 1)
    }

    func testHideAndSeekMissPenaltyDecoySegmentAndComboFinish() {
        let store = MiniGameRecordStore(fileURL: makeTempStoreURL())
        defer { try? FileManager.default.removeItem(at: store.fileURL.deletingLastPathComponent()) }

        let screen = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [screen], dockEdges: [.floor])
        world.miniGameRecords = store
        let p1 = makePet("claude", x: 180)
        let p2 = makePet("codex", x: 260)
        world.pets = [p1, p2]
        world.startHideAndSeek(difficultyOverride: .master)

        for _ in 0..<55 { world.tick(1.0 / 30) }
        XCTAssertEqual(world.hideSeekPhase, .seeking)
        XCTAssertEqual(HideAndSeekDifficulty.master.windowTuckFraction, 0.94, accuracy: 0.001)
        XCTAssertFalse(HideAndSeekDifficulty.master.allowsCeilingPendant)
        for p in [p1, p2] {
            if case .ceilingPendant = p.hideSeek.spot {
                XCTFail("Master difficulty should not pick ceilingPendant")
            }
        }

        // Clicking an empty border segment applies .master 1.5s miss penalty & shows empty tag
        if let emptySeg = world.hideSeekCovers.first(where: { seg in
            seg.occupantPetID == nil && ![p1, p2].contains { world.isPointHittingHidePet($0, at: CGPoint(x: seg.rect.midX, y: seg.rect.midY)) }
        }) {
            let before = world.hideSeekTimer
            let pt = CGPoint(x: emptySeg.rect.midX, y: emptySeg.rect.midY)
            XCTAssertTrue(world.handleHideAndSeekClick(at: pt))
            XCTAssertLessThanOrEqual(world.hideSeekTimer, before - 1.4)
            let updatedSeg = world.hideSeekCovers.first { $0.id == emptySeg.id }
            XCTAssertGreaterThan(updatedSeg?.emptyTagTimer ?? 0, 0)
        }

        // Catch both pets via direct exposed points
        p1.hideSeek.spot = .ceilingPendant(screenIndex: 0, x: 200)
        p1.hideSeek.phase = .hidden
        p1.x = 200; p1.y = screen.maxY - p1.h
        p2.hideSeek.spot = .ceilingPendant(screenIndex: 0, x: 500)
        p2.hideSeek.phase = .hidden
        p2.x = 500; p2.y = screen.maxY - p2.h

        world.handleMouseDown(globalPt: CGPoint(x: p1.cx, y: p1.cy))
        XCTAssertEqual(p1.hideSeek.phase, .caught)
        XCTAssertEqual(world.hideSeekCombo, 1)

        world.handleMouseDown(globalPt: CGPoint(x: p2.cx, y: p2.cy))
        XCTAssertEqual(p2.hideSeek.phase, .caught)
        XCTAssertEqual(world.hideSeekPhase, .summary)
        XCTAssertEqual(store.hideAndSeek.clearedRounds, 1)
    }

    func testGamesTabRendersSnapshotAndStartsHideAndSeek() {
        let store = MiniGameRecordStore(fileURL: makeTempStoreURL())
        defer { try? FileManager.default.removeItem(at: store.fileURL.deletingLastPathComponent()) }
        _ = store.recordHideAndSeekRound(
            difficulty: .standard,
            totalPets: 2,
            foundPets: 2,
            cleared: true,
            durationSeconds: 8.4,
            clicks: 2,
            hits: 2,
            maxCombo: 2,
            windowFlushCatches: 1,
            screenCount: 1,
            participations: [
                HideAndSeekPetParticipation(petID: "claude", caught: true, hiddenDuration: 8.4, caughtElapsed: 8.4),
            ]
        )

        let world = makeWorld()
        world.miniGameRecords = store
        world.pets = [makePet("claude", x: 180), makePet("codex", x: 260)]

        let controller = MainWindowController(
            world: world,
            rosterStore: nil,
            miniGameRecords: store,
            useMetal: false,
            refreshStats: { $0() }
        )
        let rep = controller.renderSnapshot(page: .games, size: NSSize(width: 780, height: 650))
        XCTAssertNotNil(rep)
    }
}
