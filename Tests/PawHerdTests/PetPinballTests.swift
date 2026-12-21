import AppKit
import XCTest
@testable import PawHerd

final class PetPinballTests: XCTestCase {
    private func makeTempStoreURL() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pawherd-pinball-\(UUID().uuidString)", isDirectory: true)
        return dir.appendingPathComponent("minigame-records.json")
    }

    private func makeWorld(
        screens: [CGRect] = [CGRect(x: 0, y: 0, width: 960, height: 600)],
        windows: @escaping () -> PetWorld.WindowFrames? = { nil }
    ) -> PetWorld {
        let world = PetWorld(windowFrames: windows)
        world.updateScreens(screens)
        world.nestPos = CGPoint(x: screens[0].maxX - world.nestW - 28, y: screens[0].minY)
        return world
    }

    private func removeBumpers(in world: PetWorld) {
        world.pinballBumpers.removeAll()
        world.pinballBumperBlueprints.removeAll()
    }

    private func makePet(_ id: String, x: CGFloat = 200, hunger: HungerState? = nil) -> Pet {
        let def = Catalog.all.first { $0.id == id } ?? Catalog.all[0]
        let pet = Pet(def: def)
        pet.level = 4
        pet.state = .idle
        pet.stateTimer = 10
        pet.x = x
        pet.y = 0
        if let hunger {
            var stats = AgentStats()
            switch hunger {
            case .chubby:
                stats.sessions = 5
                stats.tokens = 5000
                stats.lastActive = Date()
            case .normal:
                stats.sessions = 1
                stats.tokens = 0
                stats.recent24hSeconds = 0
                stats.lastActive = Date().addingTimeInterval(-90000)
            case .skinny:
                stats.sessions = 0
            }
            pet.stats = stats
        }
        return pet
    }

    func testDifficultyEscalationLadderAndMonotonicTuning() {
        XCTAssertEqual(PetPinballDifficulty.forStreak(0), .standard)
        XCTAssertEqual(PetPinballDifficulty.forStreak(1), .standard)
        XCTAssertEqual(PetPinballDifficulty.forStreak(2), .tricky)
        XCTAssertEqual(PetPinballDifficulty.forStreak(3), .tricky)
        XCTAssertEqual(PetPinballDifficulty.forStreak(4), .master)

        XCTAssertLessThan(PetPinballDifficulty.standard.launchSpeed, PetPinballDifficulty.tricky.launchSpeed)
        XCTAssertLessThan(PetPinballDifficulty.tricky.launchSpeed, PetPinballDifficulty.master.launchSpeed)
        XCTAssertLessThan(PetPinballDifficulty.standard.maxSpeed, PetPinballDifficulty.tricky.maxSpeed)
        XCTAssertLessThan(PetPinballDifficulty.tricky.maxSpeed, PetPinballDifficulty.master.maxSpeed)
        XCTAssertLessThan(PetPinballDifficulty.standard.windowBoost, PetPinballDifficulty.master.windowBoost)
        XCTAssertLessThan(PetPinballDifficulty.standard.petCollisionBoost, PetPinballDifficulty.master.petCollisionBoost)
        XCTAssertGreaterThan(PetPinballDifficulty.standard.paddleBaseWidth, PetPinballDifficulty.master.paddleBaseWidth)
    }

    func testRecordStorePersistenceAndLegacyJSONBackwardCompatibility() throws {
        let url = makeTempStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        // Write legacy v1 JSON lacking `petPinball`
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let legacyJSON = """
        {
          "schemaVersion": 1,
          "hideAndSeek": {
            "totalRounds": 3,
            "clearedRounds": 2,
            "currentStreak": 2,
            "bestStreak": 2,
            "bestClearPetCount": 2,
            "maxFoundInRound": 2,
            "totalWindowFlushCatches": 1,
            "unlockedBadges": [],
            "petStats": {},
            "recentRounds": []
          }
        }
        """
        try legacyJSON.data(using: .utf8)!.write(to: url)

        let store = MiniGameRecordStore(fileURL: url)
        XCTAssertEqual(store.hideAndSeek.totalRounds, 3)
        XCTAssertEqual(store.petPinball.totalRounds, 0)
        XCTAssertEqual(store.petPinball.nextAutoDifficulty, .standard)

        let r1 = store.recordPetPinballRound(
            difficulty: .standard,
            totalPets: 3,
            peakAirbornePets: 3,
            fullAirborneSeconds: 4.5,
            survivalSeconds: 21.4,
            maxCombo: 14,
            windowHits: 11,
            petCollisions: 3,
            clutchSaves: 2,
            droppedPetID: "codex",
            participations: [
                PetPinballPetParticipation(petID: "claude", airborneSeconds: 21.4, windowHits: 7, petCollisions: 2, paddleSaves: 5, dropped: false),
                PetPinballPetParticipation(petID: "codex", airborneSeconds: 12.1, windowHits: 4, petCollisions: 2, paddleSaves: 3, dropped: true),
            ]
        )
        XCTAssertTrue(r1.isNewBest)
        XCTAssertEqual(r1.grade, .b)
        XCTAssertEqual(r1.mvpPetID, "claude")
        XCTAssertEqual(store.petPinball.currentStreak, 1)

        _ = store.recordPetPinballRound(
            difficulty: .standard,
            totalPets: 4,
            peakAirbornePets: 4,
            fullAirborneSeconds: 10.2,
            survivalSeconds: 46.0,
            maxCombo: 28,
            windowHits: 20,
            petCollisions: 6,
            clutchSaves: 1,
            droppedPetID: "codex",
            participations: [
                PetPinballPetParticipation(petID: "claude", airborneSeconds: 46.0, windowHits: 12, petCollisions: 4, paddleSaves: 9, dropped: false),
                PetPinballPetParticipation(petID: "codex", airborneSeconds: 30.0, windowHits: 8, petCollisions: 2, paddleSaves: 6, dropped: true),
            ]
        )
        XCTAssertEqual(store.petPinball.currentStreak, 2)
        XCTAssertEqual(store.petPinball.nextAutoDifficulty, .tricky)
        XCTAssertEqual(store.petPinball.airborneKingPetStat?.petID, "claude")
        XCTAssertEqual(store.petPinball.maxSimultaneousPets, 4)
        XCTAssertEqual(store.petPinball.maxBounceCombo, 28)

        let reloaded = MiniGameRecordStore(fileURL: url)
        XCTAssertEqual(reloaded.petPinball.totalRounds, 2)
        XCTAssertEqual(reloaded.petPinball.bestSurvivalSeconds ?? 0, 46.0, accuracy: 0.01)
        XCTAssertEqual(reloaded.petPinball.recentRounds.first?.grade, .s)
    }

    func testStartWaveProgressionAndParticipantCap() {
        let world = makeWorld()
        let extraDefs: [AgentDef] = CustomAppSprites.all.prefix(3).map { entry in
            AgentDef(
                id: entry.id,
                name: entry.displayName,
                detect: [],
                bundleIDs: entry.bundleIDs,
                appPaths: [],
                appNamePrefixes: [],
                cliCommand: nil,
                sprite: entry.sprite,
                quips: [],
                kind: .generalApp
            )
        }
        let pool = Catalog.all + extraDefs
        XCTAssertGreaterThanOrEqual(pool.count, 10)
        world.pets = Array(pool.prefix(10)).enumerated().map { idx, def in
            let p = Pet(def: def)
            p.level = 3
            p.state = .idle
            p.x = 120 + CGFloat(idx) * 50
            p.y = 0
            return p
        }

        world.startPetPinball(difficultyOverride: .standard)
        XCTAssertTrue(world.isPetPinballActive)
        XCTAssertEqual(world.pinballPhase, .intro)
        XCTAssertEqual(world.pinballParticipantIDs.count, PetWorld.pinballMaxParticipants)

        // Advance past intro (0.55s) so pet 1 launches
        world.tick(0.6)
        XCTAssertEqual(world.pinballPhase, .playing)
        let airborneAfterIntro = world.pets.count { $0.pinball.phase == .airborne }
        XCTAssertEqual(airborneAfterIntro, 1)

        // Keep floor safe by setting paddle below pet or advancing wave timer directly
        world.pinballWaveTimer = PetPinballDifficulty.standard.waveInterval
        world.tick(0.05)
        XCTAssertNotNil(world.pinballTelegraph)
        XCTAssertEqual(world.pets.count { $0.pinball.phase == .telegraph }, 1)

        // Advance telegraph duration (1.0s) so 2nd pet enters airborne
        for _ in 0..<25 {
            world.tick(0.05)
        }
        let airborneAfterWave2 = world.pets.count { $0.pinball.phase == .airborne }
        XCTAssertGreaterThanOrEqual(airborneAfterWave2, 2)
    }

    func testSubSteppedPaddleCatchClutchSaveAndFloorMissEndsRound() {
        let storeURL = makeTempStoreURL()
        defer { try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent()) }
        let store = MiniGameRecordStore(fileURL: storeURL)

        let world = makeWorld()
        world.miniGameRecords = store
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .master)
        world.pinballPhase = .playing
        world.pinballIntroTimer = 0
        world.pinballTelegraph = nil
        pet.pinball.phase = .airborne

        // High downward speed right above paddle center — sub-stepping prevents tunneling
        world.pinballPaddleX = 480
        pet.x = 480 - pet.w / 2
        pet.y = world.pinballPaddleTopY + 12
        pet.vx = 0
        pet.vy = -1050
        world.tick(1.0 / 60.0)
        XCTAssertEqual(world.pinballPhase, .playing)
        XCTAssertGreaterThan(pet.vy, 0, "Sub-stepped paddle must catch fast falling pet without tunneling")
        XCTAssertEqual(pet.pinball.paddleSaves, 1)

        // Clutch outer-15% save
        pet.pinball.paddleCooldown = 0
        let clutchX = world.pinballPaddleX + world.pinballPaddleWidth * 0.44
        pet.x = clutchX - pet.w / 2
        pet.y = world.pinballPaddleTopY + 4
        pet.vx = 40
        pet.vy = -520
        world.tick(1.0 / 60.0)
        XCTAssertEqual(world.pinballPhase, .playing)
        XCTAssertGreaterThan(pet.vy, 0)
        XCTAssertGreaterThanOrEqual(world.pinballClutchSaves, 1)

        // Floor miss away from paddle ends the 1-life survival round
        pet.pinball.paddleCooldown = 0
        pet.x = 40
        pet.y = world.pinballArenaScreen.minY - 2
        pet.vx = 0
        pet.vy = -400
        world.tick(1.0 / 30.0)
        XCTAssertEqual(world.pinballPhase, .summary)
        XCTAssertEqual(pet.pinball.phase, .dropped)
        XCTAssertEqual(store.petPinball.totalRounds, 1)
    }

    func testWindowBounceBoostStageManagerTiltAntiSwallowAndNarrowGapEscape() {
        let winRect = CGRect(x: 320, y: 260, width: 220, height: 140)
        var currentFrames: PetWorld.WindowFrames = [(10, CGRect(x: 30, y: 220, width: 180, height: 220))]
        var currentStageIDs: Set<Int> = [10]
        let world = makeWorld(windows: { currentFrames })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        pet.pinball.phase = .airborne

        // Stage Manager tilted window top edge bounce & speed boost
        world.acceptWindowFrames(currentFrames, stageManagerIDs: currentStageIDs)
        let stageWin = world.windows[10]!
        let hitX: CGFloat = 120
        let tiltedTop = stageWin.topY(atX: hitX)
        pet.x = hitX - pet.w / 2
        pet.y = tiltedTop + 2
        pet.vx = 180
        pet.vy = -420
        let speedBefore = hypot(pet.vx, pet.vy)
        for _ in 0..<4 {
            world.tick(1.0 / 60.0)
            if world.pinballWindowHits >= 1 { break }
        }
        XCTAssertGreaterThanOrEqual(world.pinballWindowHits, 1)
        XCTAssertGreaterThan(pet.vy, 0)
        XCTAssertGreaterThanOrEqual(hypot(pet.vx, pet.vy), speedBefore * 0.99)

        // Anti-window-swallow extrusion when pet is inside window bounds
        currentFrames = [(10, winRect)]
        currentStageIDs = []
        world.acceptWindowFrames(currentFrames, stageManagerIDs: currentStageIDs)
        pet.pinball.windowIgnoreTimer = 0
        pet.x = winRect.midX - pet.w / 2
        pet.y = winRect.midY - pet.h / 2
        pet.vx = 20
        pet.vy = -30
        world.tick(1.0 / 60.0)
        XCTAssertFalse(winRect.contains(CGPoint(x: pet.cx, y: pet.cy)), "Swallowed pet must be extruded outside window")

        // Narrow-gap escape: >= 4 bounces within 0.65s triggers downward escape & clears recentBounces
        world.pinballElapsed = 1.0
        let samplePos = CGPoint(x: winRect.midX, y: winRect.maxY)
        pet.pinball.recentBounces = [
            PetPinballBounceSample(time: world.pinballElapsed - 0.20, pos: samplePos),
            PetPinballBounceSample(time: world.pinballElapsed - 0.12, pos: samplePos),
            PetPinballBounceSample(time: world.pinballElapsed - 0.06, pos: samplePos),
        ]
        pet.pinball.windowIgnoreTimer = 0
        pet.x = winRect.midX - pet.w / 2
        pet.y = winRect.maxY + 2
        pet.vx = 150
        pet.vy = -450
        for _ in 0..<4 {
            world.tick(1.0 / 60.0)
            if pet.pinball.recentBounces.isEmpty && pet.pinball.windowIgnoreTimer > 0.04 { break }
        }
        XCTAssertTrue(pet.pinball.recentBounces.isEmpty, "Narrow gap (>=4 bounces in 0.65s) should trigger escape and clear recentBounces")
        XCTAssertLessThan(pet.vy, -200, "Narrow-gap escape should propel pet cleanly downward")
    }

    func testEmptyDesktopBumpersAndPetVsPetMassCollision() {
        let world = makeWorld(windows: { [] })
        let chubby = makePet("claude", x: 300, hunger: .chubby)
        let skinny = makePet("codex", x: 360, hunger: .skinny)
        world.pets = [chubby, skinny]
        world.startPetPinball(difficultyOverride: .standard)
        XCTAssertFalse(world.pinballBumpers.isEmpty, "Empty desktop should spawn floating bumpers")

        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        chubby.pinball.phase = .airborne
        skinny.pinball.phase = .airborne

        // Random bumpers must not deflect either pet during this isolated collision.
        removeBumpers(in: world)
        // Position chubby and skinny approaching head-on
        chubby.x = 400; chubby.y = 320; chubby.vx = 350; chubby.vy = 20
        skinny.x = 426; skinny.y = 320; skinny.vx = -350; skinny.vy = 20
        world.tick(1.0 / 60.0)

        XCTAssertGreaterThanOrEqual(world.pinballPetCollisions, 1)
        XCTAssertGreaterThan(skinny.vx, 0, "Skinny pet should rebound rightward off chubby pet")
        XCTAssertLessThan(abs(chubby.vx), abs(skinny.vx) + 40, "Heavier chubby pet should transfer greater velocity to lighter skinny pet")
    }

    func testStopAndMutualExclusionWithOtherToys() {
        let world = makeWorld()
        let pet = makePet("claude", x: 250)
        world.pets = [pet]

        world.startPetPinball()
        XCTAssertTrue(world.isPetPinballActive)

        world.startHideAndSeek()
        XCTAssertFalse(world.isPetPinballActive)
        XCTAssertTrue(world.isHideAndSeekActive)
        XCTAssertEqual(pet.pinball.phase, .none)

        world.startPetPinball()
        XCTAssertTrue(world.isPetPinballActive)
        XCTAssertFalse(world.isHideAndSeekActive)

        world.startLaserPointer()
        XCTAssertFalse(world.isPetPinballActive)
        XCTAssertTrue(world.isLaserActive)

        world.startPetPinball()
        XCTAssertTrue(world.isPetPinballActive)
        world.stopPetPinball()
        XCTAssertFalse(world.isPetPinballActive)
        XCTAssertEqual(world.pinballPhase, .idle)
        XCTAssertEqual(pet.pinball.phase, .none)
    }

    func testMultiDisplayFocusSelectsDisplayFromMenuBarAndPreservesOtherScreenPets() {
        let frame1 = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let visible1 = CGRect(x: 0, y: 60, width: 1200, height: 715)
        let frame2 = CGRect(x: 1200, y: 200, width: 1000, height: 700)
        let visible2 = CGRect(x: 1200, y: 200, width: 1000, height: 675)

        let world = PetWorld(windowFrames: { [] })
        world.updateScreens([visible1, visible2], screenFrames: [frame1, frame2])
        world.nestPos = CGPoint(x: visible1.maxX - world.nestW - 28, y: visible1.minY)

        let petOnMonitor2 = makePet("claude", x: 1500)
        petOnMonitor2.y = visible2.minY
        let petOnMonitor1 = makePet("codex", x: 300)
        petOnMonitor1.y = visible1.minY
        world.pets = [petOnMonitor2, petOnMonitor1]

        // Click inside Monitor 2's menu bar (above visible2.maxY, inside frame2)
        let menuBarPointOnMonitor2 = CGPoint(x: 1850, y: 890)
        world.startPetPinball(difficultyOverride: .standard, preferredPoint: menuBarPointOnMonitor2)

        XCTAssertEqual(world.pinballArenaScreen, visible2)
        XCTAssertNotNil(PetPinballRenderSnapshot(world: world, screen: frame2))
        XCTAssertNil(PetPinballRenderSnapshot(world: world, screen: frame1))

        // Unlaunched .waiting pet on Monitor 1 must stay on Monitor 1 after stop
        XCTAssertEqual(petOnMonitor1.pinball.phase, .waiting)
        XCTAssertEqual(petOnMonitor1.x, 300)
        world.stopPetPinball()
        XCTAssertEqual(petOnMonitor1.x, 300)
        XCTAssertEqual(petOnMonitor1.y, visible1.minY)

        // Stacked vertical display arrangement + live screen rearrangement resync
        let stackedFrameTop = CGRect(x: 0, y: 800, width: 1280, height: 720)
        let stackedVisibleTop = CGRect(x: 0, y: 800, width: 1280, height: 695)
        world.updateScreens([visible1, stackedVisibleTop], screenFrames: [frame1, stackedFrameTop])
        world.startPetPinball(difficultyOverride: .standard, preferredPoint: CGPoint(x: 640, y: 1508))
        XCTAssertEqual(world.pinballArenaScreen, stackedVisibleTop)

        let resizedVisibleTop = CGRect(x: 0, y: 800, width: 1100, height: 670)
        world.updateScreens([visible1, resizedVisibleTop], screenFrames: [frame1, CGRect(x: 0, y: 800, width: 1100, height: 720)])
        XCTAssertEqual(world.pinballArenaScreen, resizedVisibleTop)
    }

    func testTopSnappedWindowSlitSealedAndNeverTrapsPet() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        // Window sits 20pt below top of arena (< 76pt slit seal threshold)
        let topSnappedWin = CGRect(x: 260, y: 220, width: 420, height: 360)
        let world = makeWorld(screens: [arena], windows: { [(42, topSnappedWin)] })
        let pet = makePet("claude", x: 400)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)

        let obstacles = world.pinballArenaObstacles(in: arena)
        XCTAssertEqual(obstacles.count, 1)
        XCTAssertTrue(obstacles[0].sealedTop)
        XCTAssertEqual(obstacles[0].collisionRect.maxY, arena.maxY)

        // Place pet right inside the sealed top area and simulate 120 ticks (2 seconds)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        world.pinballPaddleX = 480
        pet.pinball.phase = .airborne
        pet.x = topSnappedWin.midX - pet.w / 2
        pet.y = topSnappedWin.maxY - 6
        pet.vx = 180
        pet.vy = 220

        for _ in 0..<120 {
            world.tick(1.0 / 60.0)
            if world.pinballPhase != .playing { break }
        }
        // Pet must not remain trapped inside the top slit above topSnappedWin
        XCTAssertFalse(pet.y > topSnappedWin.maxY - 10 && pet.x + pet.w > topSnappedWin.minX && pet.x < topSnappedWin.maxX,
                       "Pet must not be trapped in top slit above a top-snapped window")
    }

    func testSideCorridorDoesNotLevitateAndEscapesDownward() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        // Tall window on right-center leaving a ~140pt left side corridor (x: 0..140)
        let sideWindow = CGRect(x: 140, y: 120, width: 520, height: 460)
        let world = makeWorld(screens: [arena], windows: { [(77, sideWindow)] })
        let pet = makePet("claude", x: 60)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .tricky)

        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        world.pinballPaddleX = 70
        pet.pinball.phase = .airborne
        pet.x = 55
        pet.y = 480
        pet.vx = 480
        pet.vy = 10

        for _ in 0..<90 {
            world.tick(1.0 / 60.0)
            if world.pinballPhase != .playing || pet.y < 220 { break }
        }
        XCTAssertLessThan(pet.y, 260, "Pet bouncing in a vertical side corridor must descend smoothly rather than levitating")
    }

    func testMaximizedBackdropWindowExcludedAndSpawnsBumpers() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let maximizedBackdrop = CGRect(x: 0, y: 20, width: 960, height: 580)
        let world = makeWorld(screens: [arena], windows: { [(99, maximizedBackdrop)] })
        let pet = makePet("claude", x: 200)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)

        XCTAssertTrue(world.pinballArenaObstacles(in: arena).isEmpty, "Maximized backdrop window (>=72% area) should be excluded")
        XCTAssertGreaterThanOrEqual(world.pinballBumpers.count, 7, "Rich bumper field should spawn when only a maximized backdrop window is open")
        XCTAssertTrue(world.pinballBumpers.contains { $0.kind == .star }, "Bumper field should include golden star bumpers")
    }

    func testOpenSpaceAroundPartialWindowStillGetsBumpers() {
        let arena = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let rightHalfWindow = CGRect(x: 620, y: 120, width: 540, height: 580)
        let world = makeWorld(screens: [arena], windows: { [(55, rightHalfWindow)] })
        let pet = makePet("claude", x: 200)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)

        let obstacles = world.pinballArenaObstacles(in: arena)
        XCTAssertEqual(obstacles.count, 1)
        XCTAssertFalse(world.pinballBumpers.isEmpty, "Open left half should still receive bumpers")
        for bumper in world.pinballBumpers {
            XCTAssertFalse(obstacles[0].collisionRect.contains(bumper.center), "Bumpers must not overlap real window obstacles")
        }
    }

    func testPaddleBounceReachesUpperArenaHeightAcrossScreenSizes() {
        for screenSize in [CGSize(width: 960, height: 600), CGSize(width: 1600, height: 1200)] {
            let arena = CGRect(origin: .zero, size: screenSize)
            let world = makeWorld(screens: [arena], windows: { [] })
            let pet = makePet("claude", x: arena.midX)
            world.pets = [pet]
            world.startPetPinball(difficultyOverride: .standard)
            world.pinballPhase = .playing
            world.pinballTelegraph = nil
            world.pinballBumpers.removeAll() // measure pure ballistic arc height
            world.pinballBumperBlueprints.removeAll()

            world.pinballPaddleX = arena.minX + arena.width * 0.42
            pet.pinball.phase = .airborne
            pet.x = world.pinballPaddleX - pet.w / 2
            pet.y = world.pinballPaddleTopY + 4
            pet.vx = 0
            pet.vy = -480

            var maxY = pet.y
            for _ in 0..<150 {
                world.tick(1.0 / 60.0)
                maxY = max(maxY, pet.y + pet.h)
                if pet.vy <= 0 && maxY > arena.minY + arena.height * 0.5 { break }
            }
            XCTAssertGreaterThanOrEqual(
                maxY,
                arena.minY + arena.height * 0.72,
                "Paddle catch must soar into upper >=72% of arena on \(screenSize)"
            )
        }
    }

    func testStarPassThroughAcceleratesWithoutReversingDirection() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        // Window covers the upper zone except a clean pocket? No, put star via sync or place pet right on bumper_mid_star (0.50, 0.50)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        world.syncPinballBumpersIfNeeded(force: true)

        let star = world.pinballBumpers.first { $0.kind == .star }!
        pet.pinball.phase = .airborne
        pet.x = star.center.x - pet.w / 2 - 4
        pet.y = star.center.y - pet.h / 2
        pet.vx = 280
        pet.vy = 140
        let speedBefore = hypot(pet.vx, pet.vy)

        world.tick(1.0 / 60.0)
        XCTAssertGreaterThan(pet.vx, 0, "Star must let pet pass through without reversing X direction")
        XCTAssertGreaterThan(pet.vy, 0, "Star must keep upward direction")
        XCTAssertGreaterThan(hypot(pet.vx, pet.vy), speedBefore * 1.08, "Star must boost speed")
        XCTAssertFalse(world.pinballRings.isEmpty, "Star trigger should emit expanding pixel ring")
    }

    func testCloudPassThroughDeceleratesWithoutReversingDirection() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        world.syncPinballBumpersIfNeeded(force: true)

        let cloud = world.pinballBumpers.first { $0.kind == .cloud }!
        pet.pinball.phase = .airborne
        pet.x = cloud.center.x - pet.w / 2 - 4
        pet.y = cloud.center.y - pet.h / 2
        pet.vx = 420
        pet.vy = 200
        let speedBefore = hypot(pet.vx, pet.vy)

        world.tick(1.0 / 60.0)
        XCTAssertGreaterThan(pet.vx, 0, "Cloud must let pet pass through without bouncing backward")
        XCTAssertGreaterThan(pet.vy, 0, "Cloud must preserve forward trajectory")
        XCTAssertLessThan(hypot(pet.vx, pet.vy), speedBefore * 0.85, "Cloud must slow pet down")
        XCTAssertFalse(world.pinballRings.isEmpty, "Cloud trigger should emit expanding mist ring")
    }

    func testMushroomBumperBouncesPetBack() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        world.syncPinballBumpersIfNeeded(force: true)

        let mush = world.pinballBumpers.first { $0.kind == .mushroom }!
        pet.pinball.phase = .airborne
        // Approach mushroom from the left moving right
        pet.x = mush.center.x - mush.radius - pet.w * 0.6
        pet.y = mush.center.y - pet.h / 2
        pet.vx = 360
        pet.vy = 0

        world.tick(1.0 / 60.0)
        XCTAssertLessThan(pet.vx, 0, "Mushroom bumper must solidly bounce pet back")
        XCTAssertFalse(world.pinballRings.isEmpty, "Mushroom bounce should emit coral pixel ring")
    }

    func testPaddleStartsLongerAndGraduallyShrinksOverTime() {
        let arena = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)

        let initialWidth = world.pinballPaddleWidth
        XCTAssertGreaterThanOrEqual(initialWidth, 210, "Starting paddle should be generously wide")

        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        pet.pinball.phase = .airborne
        pet.x = 600
        pet.y = 500
        pet.vx = 0
        pet.vy = 50

        // Simulate elapsed time past half of shrink duration and near full duration
        world.pinballElapsed = PetPinballDifficulty.standard.paddleShrinkDuration * 0.5
        for _ in 0..<40 {
            pet.y = 500; pet.vy = 50 // keep pet safely in upper arena
            world.tick(1.0 / 30.0)
        }
        let midWidth = world.pinballPaddleWidth
        XCTAssertLessThan(midWidth, initialWidth - 20, "Paddle should shrink significantly halfway through round")

        world.pinballElapsed = PetPinballDifficulty.standard.paddleShrinkDuration + 5
        for _ in 0..<60 {
            pet.y = 500; pet.vy = 50
            world.tick(1.0 / 30.0)
        }
        XCTAssertLessThanOrEqual(world.pinballPaddleWidth, PetPinballDifficulty.standard.paddleMinWidth + 2.0)
        XCTAssertGreaterThanOrEqual(world.pinballPaddleWidth, PetPinballDifficulty.standard.paddleMinWidth - 0.5)
    }

    func testFeaturedTuckedBallRotationAndParachuteArtwork() {
        let pet = makePet("claude", x: 300)
        let variant = pet.variant
        let standing = variant.standing
        let expectedSize = PetPinballArtwork.featuredBallCanvasSize(for: standing)

        let normalBall = PetPinballArtwork.makeFeaturedTuckedBall(
            from: standing,
            eyeBackground: variant.eyeBackground,
            dizzy: false
        )
        XCTAssertEqual(normalBall.count, expectedSize)
        XCTAssertTrue(normalBall.allSatisfy { $0.count == expectedSize }, "Featured tucked ball must be a square pixel grid")
        XCTAssertTrue(normalBall.joined().contains("K"), "Featured tucked ball must include 1px dark outline")

        let dizzyBall = PetPinballArtwork.makeFeaturedTuckedBall(
            from: standing,
            eyeBackground: variant.eyeBackground,
            dizzy: true
        )
        XCTAssertEqual(dizzyBall.count, expectedSize)
        XCTAssertNotEqual(dizzyBall, normalBall, "Dizzy boost ball should replace normal eyes with >_< eyes")

        // 90° integer pixel rotation invariants
        let rot1 = PetPinballArtwork.rotate90(normalBall, steps: 1)
        let rot4 = PetPinballArtwork.rotate90(normalBall, steps: 4)
        XCTAssertEqual(rot4, normalBall, "4x90° rotation must return exact original grid")
        XCTAssertEqual(rot1.count, expectedSize)
        let sample = ["AB", "CD"]
        XCTAssertEqual(PetPinballArtwork.rotate90(sample, steps: 1), ["CA", "DB"])
        XCTAssertEqual(PetPinballArtwork.rotate90(sample, steps: 2), ["DC", "BA"])
        XCTAssertEqual(PetPinballArtwork.rotate90(sample, steps: 3), ["BD", "AC"])

        // Parachute pose expands canvas for outstretched arms with dark outline
        let parachute = PetPinballArtwork.makeParachutePose(
            withoutArms: variant.withoutArms,
            standing: standing,
            limbFill: variant.limbFill,
            armRow: variant.armRow
        )
        XCTAssertEqual(parachute.count, standing.count + PetPinballArtwork.parachutePadTop)
        XCTAssertEqual(parachute.first?.count, (standing.first?.count ?? 0) + PetPinballArtwork.parachutePadX * 2)
        XCTAssertTrue(parachute.joined().contains("K"), "Parachute pose must have 1px dark outline")
    }

    func testLaunchTuckAndFourPhasePixelRollProgression() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)

        // A randomly placed cloud or star would replace the normal rolling pose.
        removeBumpers(in: world)
        // Advance just past intro (0.55s) to trigger launch
        world.tick(0.56)
        XCTAssertEqual(pet.pinball.phase, .airborne)
        XCTAssertEqual(pet.pinball.visualMode, .tucking, "Pet should briefly tuck on launch")
        XCTAssertGreaterThan(pet.pinball.tuckTimer, 0)

        // Advance through tucking and rolling in a bumper-free upper-left lane, collecting observed rollPhases
        pet.x = 120
        pet.y = 330
        pet.vx = 180
        pet.vy = 40
        pet.pinball.boostTimer = 0
        pet.pinball.cushionTimer = 0
        pet.pinball.spinVelocity = 16.0
        var phases: Set<Int> = []
        var sawBallMode = false
        for _ in 0..<45 {
            pet.x = 120
            pet.y = 330
            pet.vx = 180
            pet.vy = 40
            world.tick(1.0 / 60.0)
            if pet.pinball.visualMode == .ball {
                sawBallMode = true
            }
            phases.insert(pet.pinball.rollPhase)
        }
        XCTAssertTrue(sawBallMode, "Pet should transition from .tucking into .ball")
        XCTAssertEqual(phases, Set([0, 1, 2, 3]), "Rolling pet should cycle through all 4 discrete 90° pixel phases")
    }

    func testStarBoostOverdriveHitstopSpeedLinesAndChromaticTrail() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        world.syncPinballBumpersIfNeeded(force: true)

        let star = world.pinballBumpers.first { $0.kind == .star }!
        pet.pinball.phase = .airborne
        pet.pinball.tuckTimer = 0
        pet.x = star.center.x - pet.w / 2 - 4
        pet.y = star.center.y - pet.h / 2
        pet.vx = 320
        pet.vy = 180

        world.tick(1.0 / 60.0)
        XCTAssertGreaterThan(pet.pinball.boostTimer, 0.5, "Star bumper should activate boostTimer")
        XCTAssertGreaterThan(world.pinballHitstopTimer, 0, "Star boost should trigger brief hitstop")
        XCTAssertFalse(world.pinballSpeedLines.isEmpty, "Star boost should emit pixel speed lines")
        XCTAssertEqual(pet.pinball.visualMode, .boostBall)

        // Track this pickup without another randomized collision.
        removeBumpers(in: world)
        // Advance a few ticks after hitstop to collect chromatic boost trail samples
        for _ in 0..<8 {
            world.tick(1.0 / 60.0)
        }
        let tints = Set(pet.pinball.trail.map(\.tint))
        XCTAssertTrue(tints.contains(.gold) || tints.contains(.coral), "Overdrive boost should emit gold/coral chromatic trails")

        let renderSnap = PetRenderSnapshot(pet: pet, world: world, scale: 2)
        XCTAssertEqual(renderSnap.pinballMode, .boostBall)
        XCTAssertEqual(renderSnap.pinballOutlineColor, PetPinballArtwork.rimColor(for: .boostBall))
    }

    func testCloudCushionParachuteFloatAndCleanRetuck() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        world.syncPinballBumpersIfNeeded(force: true)

        let cloud = world.pinballBumpers.first { $0.kind == .cloud }!
        pet.pinball.phase = .airborne
        pet.pinball.tuckTimer = 0
        pet.x = cloud.center.x - pet.w / 2 - 4
        pet.y = cloud.center.y - pet.h / 2
        pet.vx = 340
        pet.vy = -360

        world.tick(1.0 / 60.0)
        XCTAssertGreaterThan(pet.pinball.cushionTimer, 0.5, "Cloud bumper should activate cushionTimer")
        XCTAssertEqual(pet.pinball.visualMode, .parachute, "Cloud cushion should poof pet into parachute pose")
        XCTAssertGreaterThanOrEqual(pet.vy, -245, "Cloud parachute should clamp downward fall speed")

        // Track this pickup without another randomized collision.
        removeBumpers(in: world)
        // Keep pet elevated while cushion runs to collect cyan trails and test clean re-tuck at expiry
        var sawCyanTrail = false
        var sawRetuck = false
        for _ in 0..<65 {
            pet.y = max(pet.y, 320)
            world.tick(1.0 / 60.0)
            if pet.pinball.trail.contains(where: { $0.tint == .cyan }) {
                sawCyanTrail = true
            }
            if pet.pinball.cushionTimer <= 0 && pet.pinball.visualMode == .tucking {
                sawRetuck = true
            }
        }
        XCTAssertTrue(sawCyanTrail, "Cloud parachute should leave subtle cyan trails")
        XCTAssertTrue(sawRetuck || pet.pinball.visualMode == .ball, "After cushion expires, pet should cleanly re-tuck back into a ball")
    }

    func testDangerDropStopsRollEmitsReticleAndPaddleSaveRecovers() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]
        world.startPetPinball(difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        removeBumpers(in: world)

        pet.pinball.phase = .airborne
        pet.pinball.tuckTimer = 0
        pet.pinball.cushionTimer = 0
        pet.pinball.boostTimer = 0
        pet.pinball.spinVelocity = 12
        pet.pinball.rollPhase = 2
        // Place pet falling in lower 30% of arena (y < 180)
        world.pinballPaddleX = 200
        pet.x = 500
        pet.y = 140
        pet.vx = 20
        pet.vy = -220

        world.tick(1.0 / 60.0)
        XCTAssertEqual(pet.pinball.visualMode, .danger, "Fast fall in lower 30% should enter danger mode")
        XCTAssertEqual(pet.pinball.rollPhase, 0, "Danger drop should stop rolling upright")
        XCTAssertEqual(pet.pinball.spinVelocity, 0, accuracy: 0.001)

        let snap = PetPinballRenderSnapshot(world: world, screen: arena)
        XCTAssertNotNil(snap)
        XCTAssertFalse(snap?.dangerTargets.isEmpty ?? true, "Danger drop should project a floor landing reticle")

        let petSnap = PetRenderSnapshot(pet: pet, world: world, scale: 2)
        XCTAssertEqual(petSnap.pinballOutlineColor, PetPinballArtwork.rimColor(for: .danger))

        // Catching on paddle clears danger and re-tucks cleanly
        world.pinballPaddleX = pet.cx
        pet.y = world.pinballPaddleTopY + 4
        pet.vy = -380
        world.tick(1.0 / 60.0)
        XCTAssertGreaterThan(pet.vy, 0)
        XCTAssertNotEqual(pet.pinball.visualMode, .danger, "Paddle save must clear danger state")
    }

    func testCabinRadialMenuThreeLevelPinballModesAndBackNavigation() {
        let world = makeWorld()
        let pet = makePet("claude", x: 300)
        world.pets = [pet]

        // Level 1 (.root) -> open .toyBox
        world.openNestRadialMenu()
        world.radialProgress = 1.0
        XCTAssertEqual(world.nestRadialSubmenu, .root)
        let rootButtons = world.nestRadialButtons()
        guard let toyBoxBtn = rootButtons.first(where: { $0.action == .toyBox }) else {
            XCTFail("Expected .toyBox button in root radial menu")
            return
        }
        world.handleMouseDown(globalPt: toyBoxBtn.center)
        world.handleMouseUp(globalPt: toyBoxBtn.center)
        XCTAssertEqual(world.nestRadialSubmenu, .toyBox)
        world.radialProgress = 1.0

        // Level 2 (.toyBox) -> click .petPinball -> opens Level 3 (.pinballModes)
        let toyButtons = world.nestRadialButtons()
        guard let pinballBtn = toyButtons.first(where: { $0.action == .petPinball }) else {
            XCTFail("Expected .petPinball button in toyBox radial menu")
            return
        }
        world.handleMouseDown(globalPt: pinballBtn.center)
        world.handleMouseUp(globalPt: pinballBtn.center)
        XCTAssertEqual(world.nestRadialSubmenu, .pinballModes)
        XCTAssertFalse(world.isPetPinballActive)
        world.radialProgress = 1.0

        let modeButtons = world.nestRadialButtons()
        XCTAssertTrue(modeButtons.contains { $0.action == .radialBack })
        XCTAssertTrue(modeButtons.contains { $0.action == .pinballAllHands })
        XCTAssertTrue(modeButtons.contains { $0.action == .pinballLastPaw })

        // Back from .pinballModes returns to .toyBox (not .root)
        let backBtn = modeButtons.first { $0.action == .radialBack }!
        world.handleMouseDown(globalPt: backBtn.center)
        world.handleMouseUp(globalPt: backBtn.center)
        XCTAssertEqual(world.nestRadialSubmenu, .toyBox)
        world.radialProgress = 1.0

        // Re-enter .pinballModes and select Last Paw mode
        world.handleMouseDown(globalPt: pinballBtn.center)
        world.handleMouseUp(globalPt: pinballBtn.center)
        XCTAssertEqual(world.nestRadialSubmenu, .pinballModes)
        world.radialProgress = 1.0
        let lastPawBtn = world.nestRadialButtons().first { $0.action == .pinballLastPaw }!
        world.handleMouseDown(globalPt: lastPawBtn.center)
        world.handleMouseUp(globalPt: lastPawBtn.center)
        XCTAssertTrue(world.isPetPinballActive)
        XCTAssertEqual(world.pinballMode, .lastPaw)
        XCTAssertFalse(world.radialMenuOpen)
    }

    func testLastPawModeSurvivesFirstDropAndEndsWhenLastPetDrops() {
        let storeURL = makeTempStoreURL()
        defer { try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent()) }
        let store = MiniGameRecordStore(fileURL: storeURL)

        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        world.miniGameRecords = store
        let p1 = makePet("claude", x: 250)
        let p2 = makePet("codex", x: 550)
        world.pets = [p1, p2]

        world.startPetPinball(modeOverride: .lastPaw, difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        removeBumpers(in: world)
        p1.pinball.phase = .airborne
        p2.pinball.phase = .airborne

        // Drop p1 far from paddle while p2 stays safely high
        world.pinballPaddleX = 700
        p1.x = 60
        p1.y = arena.minY - 2
        p1.vx = 0
        p1.vy = -420
        p2.x = 500
        p2.y = 420
        p2.vx = 0
        p2.vy = 120

        world.tick(1.0 / 30.0)
        XCTAssertEqual(world.pinballPhase, .playing, "Last Paw mode must keep playing while at least 1 pet remains aloft")
        XCTAssertEqual(p1.pinball.phase, .dropped)
        XCTAssertEqual(p2.pinball.phase, .airborne)
        XCTAssertTrue(world.pinballHadElimination)

        // Advance a bit while p2 is the sole survivor -> lastStandingSeconds increases
        for _ in 0..<15 {
            p2.y = 420
            p2.vy = 40
            world.tick(1.0 / 30.0)
        }
        XCTAssertGreaterThan(world.pinballLastStandingSeconds, 0.4)

        // Now drop p2 -> round ends and records lastPaw stats
        p2.x = 60
        p2.y = arena.minY - 2
        p2.vx = 0
        p2.vy = -420
        world.tick(1.0 / 30.0)
        XCTAssertEqual(world.pinballPhase, .summary)
        XCTAssertEqual(world.pinballLastRecord?.mode, .lastPaw)
        XCTAssertEqual(store.petPinball.lastPawRounds, 1)
        XCTAssertNotNil(store.petPinball.bestLastPawSeconds)
        XCTAssertGreaterThan(store.petPinball.bestLastStandingSeconds, 0.4)
    }

    func testLastPawEndsImmediatelyWhenAllInPlayPetsDropEvenIfWaitingPetsRemain() {
        let storeURL = makeTempStoreURL()
        defer { try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent()) }
        let store = MiniGameRecordStore(fileURL: storeURL)

        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        world.miniGameRecords = store
        let p1 = makePet("claude", x: 200)
        let p2 = makePet("codex", x: 350)
        let p3 = makePet("gemini", x: 500)
        let p4 = makePet("cursor", x: 650)
        world.pets = [p1, p2, p3, p4]

        world.startPetPinball(modeOverride: .lastPaw, difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        removeBumpers(in: world)

        p1.pinball.phase = .airborne
        p2.pinball.phase = .airborne
        p3.pinball.phase = .airborne
        p4.pinball.phase = .waiting

        world.pinballPaddleX = 850
        p1.x = 60; p1.y = arena.minY - 2; p1.vx = 0; p1.vy = -420
        p2.x = 120; p2.y = arena.minY - 2; p2.vx = 0; p2.vy = -420
        p3.x = 180; p3.y = arena.minY - 2; p3.vx = 0; p3.vy = -420

        world.tick(1.0 / 30.0)
        XCTAssertEqual(world.pinballPhase, .summary, "Last Paw mode must end immediately when all in-play pets drop, even if .waiting pets remain")
        XCTAssertNil(world.pinballTelegraph, "Must not launch a waiting pet after all active pets have dropped")
        XCTAssertEqual(store.petPinball.lastPawRounds, 1)
    }

    func testRandomizedPinballBumperLayoutsVaryAcrossRoundsAndMoveSmoothly() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]

        // Standard: mostly stationary map (1 moving out of 8, mushrooms stay stationary)
        world.startPetPinball(difficultyOverride: .standard)
        let stdPositions = world.pinballBumpers.map(\.center)
        XCTAssertEqual(world.pinballBumpers.count, 8)
        XCTAssertGreaterThanOrEqual(world.pinballBumpers.count { $0.kind == .star }, 2)
        XCTAssertGreaterThanOrEqual(world.pinballBumpers.count { $0.kind == .cloud }, 2)
        XCTAssertGreaterThanOrEqual(world.pinballBumpers.count { $0.kind == .mushroom }, 2)
        let stdMobile = world.pinballBumpers.count { $0.motion != .stationary }
        XCTAssertEqual(stdMobile, 1, "Standard difficulty should keep most props stationary with only 1 gentle mover")
        XCTAssertTrue(world.pinballBumpers.filter { $0.kind == .mushroom }.allSatisfy { $0.motion == .stationary })

        // Tricky: half mobile (4/8)
        world.stopPetPinball()
        world.startPetPinball(difficultyOverride: .tricky)
        let trickyPositions = world.pinballBumpers.map(\.center)
        let trickyMobile = world.pinballBumpers.count { $0.motion != .stationary }
        XCTAssertEqual(trickyMobile, 4, "Tricky difficulty should have half mobile and half stationary props")
        XCTAssertNotEqual(stdPositions, trickyPositions, "Each round should generate a fresh randomized bumper layout")

        // Master: high-dynamics map (6/8 mobile, 2 stationary anchors) & movers actually move smoothly inside arena
        world.stopPetPinball()
        world.startPetPinball(difficultyOverride: .master)
        let masterMobile = world.pinballBumpers.count { $0.motion != .stationary }
        XCTAssertEqual(masterMobile, 6, "Master difficulty should have 6 mobile props and 2 stationary anchors")
        XCTAssertGreaterThan(masterMobile, trickyMobile)
        XCTAssertGreaterThan(trickyMobile, stdMobile)

        // Keep the generated motions, but give them room to move without random collisions.
        world.pinballBumperBlueprints = world.pinballBumperBlueprints.enumerated().map { index, spec in
            PinballBumperBlueprint(
                id: spec.id, kind: spec.kind,
                rx: (CGFloat(index % 4) + 0.5) / 4, ry: index < 4 ? 0.4 : 0.72,
                radius: spec.radius, motion: spec.motion, initialPhase: 0, initialDirection: 1
            )
        }
        world.syncPinballBumpersIfNeeded(force: true)
        let masterStartPositions = world.pinballBumpers.map(\.center)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        pet.pinball.phase = .airborne
        pet.x = 480; pet.y = 520; pet.vx = 0; pet.vy = 20
        for _ in 0..<45 {
            pet.x = 480; pet.y = 520; pet.vx = 0; pet.vy = 20
            world.tick(1.0 / 30.0)
        }
        let movedCount = zip(masterStartPositions, world.pinballBumpers).filter { prev, cur in
            hypot(prev.x - cur.center.x, prev.y - cur.center.y) > 2.0
        }.count
        XCTAssertGreaterThanOrEqual(movedCount, 4, "Mobile bumpers on Master should move smoothly during play")
        XCTAssertLessThanOrEqual(movedCount, 6, "Stationary anchor bumpers must not move")
        for b in world.pinballBumpers {
            XCTAssertTrue(arena.contains(b.center), "Moving bumper must stay inside arena")
        }
    }

    func testLastPawComboRevivesDroppedPetBackAirborne() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let p1 = makePet("claude", x: 250)
        let p2 = makePet("codex", x: 550)
        world.pets = [p1, p2]

        world.startPetPinball(modeOverride: .lastPaw, difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.pinballTelegraph = nil
        world.syncPinballBumpersIfNeeded(force: true)

        // Put p1 in .dropped state and p2 airborne
        p1.pinball.phase = .dropped
        p1.x = 180
        p1.y = arena.minY
        p2.pinball.phase = .airborne
        world.pinballHadElimination = true
        world.pinballReviveComboProgress = PetWorld.pinballReviveComboTarget - 2

        // Hit the mid star bumper (+2 combo) to reach 12/12 and trigger revive
        let star = world.pinballBumpers.first { $0.kind == .star }!
        p2.x = star.center.x - p2.w / 2 - 4
        p2.y = star.center.y - p2.h / 2
        p2.vx = 300
        p2.vy = 140
        world.tick(1.0 / 60.0)

        XCTAssertEqual(world.pinballRevives, 1, "Reaching +12 combo with a dropped pet should revive 1 pet")
        XCTAssertEqual(p1.pinball.phase, .airborne, "Revived pet should launch back into airborne phase")
        XCTAssertGreaterThan(p1.vy, 200, "Revived pet should launch upward into the arena")
        XCTAssertEqual(world.pinballReviveComboProgress, 0, "Revive combo gauge should reset after triggering")
    }

    func testSummaryCardSwitchModeButtonStartsOtherMode() {
        let arena = CGRect(x: 0, y: 0, width: 960, height: 600)
        let world = makeWorld(screens: [arena], windows: { [] })
        let pet = makePet("claude", x: 300)
        world.pets = [pet]

        world.startPetPinball(modeOverride: .allHands, difficultyOverride: .standard)
        world.pinballPhase = .playing
        world.finishPetPinballRound(droppedPet: pet)
        XCTAssertEqual(world.pinballPhase, .summary)

        guard let snap = PetPinballRenderSnapshot(world: world, screen: arena),
              let switchRect = snap.switchModeRect else {
            XCTFail("Expected summary snapshot with switchModeRect")
            return
        }
        XCTAssertFalse(snap.switchModeLabel.isEmpty)
        let center = CGPoint(x: switchRect.midX, y: switchRect.midY)
        XCTAssertTrue(world.updatePetPinballHover(at: center))
        XCTAssertEqual(world.hoveredPinballSummaryAction, .switchMode)

        world.handleMouseDown(globalPt: center)
        world.handleMouseUp(globalPt: center)
        XCTAssertEqual(world.pinballMode, .lastPaw, "Clicking switchMode should immediately start the other mode")
        XCTAssertEqual(world.pinballPhase, .intro)
    }

    func testDualModeAchievementsDistinguishModesAndUnlockNewMedals() {
        let storeURL = makeTempStoreURL()
        let achURL = storeURL.deletingLastPathComponent().appendingPathComponent("achievements.json")
        defer { try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent()) }

        let records = MiniGameRecordStore(fileURL: storeURL)
        let achievements = AchievementStore(fileURL: achURL)

        // 1. All-Hands A-grade round
        let rAll = records.recordPetPinballRound(
            mode: .allHands,
            difficulty: .standard,
            totalPets: 3,
            peakAirbornePets: 3,
            fullAirborneSeconds: 6.0,
            survivalSeconds: 32.0,
            maxCombo: 22,
            windowHits: 12,
            petCollisions: 4,
            clutchSaves: 2,
            droppedPetID: "codex",
            participations: []
        )
        _ = achievements.recordPetPinballRound(rAll, stats: records.petPinball)
        XCTAssertEqual(achievements.state(for: .pbTripleJuggle), .readyToClaim)
        XCTAssertEqual(achievements.state(for: .pbDualModeMaster), .locked, "Dual Mode Master requires A+ in BOTH modes")

        // 2. Last Paw A-grade round with revive + 15s solo clutch
        let rLast = records.recordPetPinballRound(
            mode: .lastPaw,
            difficulty: .standard,
            totalPets: 3,
            peakAirbornePets: 3,
            fullAirborneSeconds: 4.0,
            survivalSeconds: 48.0,
            maxCombo: 26,
            windowHits: 15,
            petCollisions: 5,
            clutchSaves: 2,
            revives: 1,
            lastStandingSeconds: 16.5,
            droppedPetID: "claude",
            participations: []
        )
        _ = achievements.recordPetPinballRound(rLast, stats: records.petPinball)
        XCTAssertEqual(achievements.state(for: .pbLastPawSolo), .readyToClaim)
        XCTAssertEqual(achievements.state(for: .pbClutchRevive), .readyToClaim)
        XCTAssertEqual(achievements.state(for: .pbDualModeMaster), .readyToClaim)
    }

    func testLeaderboardResolvesSpritesForCatalogCustomAppsAndBundleIDs() {
        let world = makeWorld()
        XCTAssertNotNil(GamesViewController.resolvePetSprite(for: "codex", in: world))
        for id in ["finder", "wecom", "deepseek", "weather", "gemini", "tencentMeeting"] {
            XCTAssertNotNil(GamesViewController.resolvePetSprite(for: id, in: world), "Expected sprite for custom app id \(id)")
        }
        XCTAssertNotNil(GamesViewController.resolvePetSprite(for: "app:com.apple.finder", in: world))
        XCTAssertNotNil(GamesViewController.resolvePetSprite(for: "app:com.tencent.WeWorkMac", in: world))
    }

    func testGamesRecordsSortingAndFiltering() {
        let pinballStats = [
            PetPinballPetStat(petID: "a", roundsPlayed: 5, totalAirborneSeconds: 120, bestAirborneSeconds: 20, windowHits: 10, petCollisions: 30, paddleSaves: 8, droppedCount: 1),
            PetPinballPetStat(petID: "b", roundsPlayed: 4, totalAirborneSeconds: 80, bestAirborneSeconds: 45, windowHits: 40, petCollisions: 5, paddleSaves: 6, droppedCount: 2),
            PetPinballPetStat(petID: "c", roundsPlayed: 6, totalAirborneSeconds: 100, bestAirborneSeconds: 30, windowHits: 20, petCollisions: 12, paddleSaves: 7, droppedCount: 1),
        ]
        XCTAssertEqual(GamesViewController.sortedPinballPetStats(pinballStats, by: .overall).map(\.petID), ["a", "c", "b"])
        XCTAssertEqual(GamesViewController.sortedPinballPetStats(pinballStats, by: .airborne).map(\.petID), ["b", "c", "a"])
        XCTAssertEqual(GamesViewController.sortedPinballPetStats(pinballStats, by: .windowHits).map(\.petID), ["b", "c", "a"])
        XCTAssertEqual(GamesViewController.sortedPinballPetStats(pinballStats, by: .bonks).map(\.petID), ["a", "c", "b"])

        let hideStats = [
            HideAndSeekPetStat(petID: "x", roundsHidden: 10, escapedCount: 4, caughtCount: 6, totalHiddenSeconds: 120, fastestCaughtSeconds: 2.0),
            HideAndSeekPetStat(petID: "y", roundsHidden: 4, escapedCount: 3, caughtCount: 1, totalHiddenSeconds: 68, fastestCaughtSeconds: 5.0),
        ]
        XCTAssertEqual(GamesViewController.sortedHidePetStats(hideStats, by: .overall).map(\.petID), ["x", "y"])
        XCTAssertEqual(GamesViewController.sortedHidePetStats(hideStats, by: .escapeRate).map(\.petID), ["y", "x"])
        XCTAssertEqual(GamesViewController.sortedHidePetStats(hideStats, by: .avgDuration).map(\.petID), ["y", "x"])

        let pbRounds = [
            PetPinballRoundRecord(id: UUID(), playedAt: Date(), mode: .allHands, difficulty: .standard, totalPets: 3, peakAirbornePets: 3, survivalSeconds: 20, maxCombo: 10, windowHits: 5, petCollisions: 2, clutchSaves: 1, grade: .b, mvpPetID: "a", droppedPetID: "b", isNewBest: false),
            PetPinballRoundRecord(id: UUID(), playedAt: Date(), mode: .lastPaw, difficulty: .tricky, totalPets: 3, peakAirbornePets: 3, survivalSeconds: 50, maxCombo: 25, windowHits: 12, petCollisions: 4, clutchSaves: 2, revives: 1, lastStandingSeconds: 15, grade: .s, mvpPetID: "b", droppedPetID: "a", isNewBest: true),
        ]
        XCTAssertEqual(GamesViewController.filteredPinballRounds(pbRounds, by: .all).count, 2)
        XCTAssertEqual(GamesViewController.filteredPinballRounds(pbRounds, by: .allHands).count, 1)
        XCTAssertEqual(GamesViewController.filteredPinballRounds(pbRounds, by: .lastPaw).count, 1)

        let hideRounds = [
            HideAndSeekRoundRecord(id: UUID(), playedAt: Date(), difficulty: .standard, totalPets: 3, foundPets: 3, cleared: true, durationSeconds: 10, clicks: 3, hits: 3, maxCombo: 3, windowFlushCatches: 1, screenCount: 1, grade: .s, mvpPetID: "x", isNewBest: true),
            HideAndSeekRoundRecord(id: UUID(), playedAt: Date(), difficulty: .tricky, totalPets: 3, foundPets: 2, cleared: false, durationSeconds: 20, clicks: 4, hits: 2, maxCombo: 2, windowFlushCatches: 0, screenCount: 1, grade: .b, mvpPetID: "y", isNewBest: false),
        ]
        XCTAssertEqual(GamesViewController.filteredHideRounds(hideRounds, by: .all).count, 2)
        XCTAssertEqual(GamesViewController.filteredHideRounds(hideRounds, by: .clearedOnly).count, 1)
    }
}
