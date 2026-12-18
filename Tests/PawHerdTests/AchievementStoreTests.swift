import AppKit
import XCTest
@testable import PawHerd

final class AchievementStoreTests: XCTestCase {
    private func makeTempDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pawherd-achievements-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func testFixedThresholdsClaimFlowAndPersistenceAcrossReload() {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let rosterURL = dir.appendingPathComponent("roster.json")
        let gameURL = dir.appendingPathComponent("minigame-records.json")
        let achURL = dir.appendingPathComponent("achievements.json")

        let now = Date()
        let roster = PetRosterStore(storageURL: rosterURL, nowProvider: { now })
        let games = MiniGameRecordStore(fileURL: gameURL)
        let store = AchievementStore(fileURL: achURL)

        // Capture all predefined pets (>= 30 total, >= 5 Coding Agents, >= 5 categories)
        _ = roster.ensureStarterInitialized(
            installedAgents: Catalog.all.map { ($0, AgentStats(lastActive: now)) },
            installedApps: [],
            now: now
        )
        #if DEBUG
        let encounters = roster.debugTriggerAllPredefinedEncounters(now: now)
        for enc in encounters {
            _ = roster.capture(id: enc.id, now: now)
        }
        // Grant active days on the first pet so it reaches 30 active days & Lv.25,
        // plus active days across others to exceed 100 total active days
        let petIDs = Array(roster.captured.keys).sorted()
        if let leadID = petIDs.first {
            for _ in 0..<150 {
                _ = roster.debugGrantActiveDay(for: leadID)
            }
        }
        for id in petIDs.dropFirst().prefix(10) {
            for _ in 0..<6 {
                _ = roster.debugGrantActiveDay(for: id)
            }
        }
        #endif

        let newlyReady = store.sync(rosterStore: roster, miniGameRecords: games, now: now)
        XCTAssertTrue(newlyReady.contains(.firstEncounter))
        XCTAssertTrue(newlyReady.contains(.smallRanch))
        XCTAssertTrue(newlyReady.contains(.livelyDesktop))
        XCTAssertTrue(newlyReady.contains(.categoryCollector))
        XCTAssertTrue(newlyReady.contains(.ranchMaster))
        XCTAssertTrue(newlyReady.contains(.aiSquad))
        XCTAssertTrue(newlyReady.contains(.ranchLegend))
        XCTAssertTrue(newlyReady.contains(.firstSprout))
        XCTAssertTrue(newlyReady.contains(.sevenDaysTogether))
        XCTAssertTrue(newlyReady.contains(.growingStrong))
        XCTAssertTrue(newlyReady.contains(.thirtyDaysTogether))
        XCTAssertTrue(newlyReady.contains(.desktopElder))
        XCTAssertTrue(newlyReady.contains(.hundredDaysTotal))
        XCTAssertEqual(store.readyToClaimCount, 13)
        XCTAssertEqual(store.claimedCount, 0)

        // Claiming moves readyToClaim -> claimed and sets claimedAt
        XCTAssertTrue(store.claim(.ranchLegend, now: now))
        XCTAssertFalse(store.claim(.ranchLegend, now: now))
        XCTAssertEqual(store.state(for: .ranchLegend), .claimed)
        XCTAssertNotNil(store.entry(for: .ranchLegend).claimedAt)
        XCTAssertEqual(store.claimedCount, 1)
        XCTAssertEqual(store.claimedCount(for: .prismatic), 1)

        // Iteration-proof: resetting roster never revokes an already earned/claimed medal
        #if DEBUG
        roster.debugResetToSingleStarter(installedAgents: [(Catalog.all[0], AgentStats(lastActive: now))], installedApps: [])
        #endif
        let afterShrink = store.sync(rosterStore: roster, miniGameRecords: games, now: now)
        XCTAssertTrue(afterShrink.isEmpty)
        XCTAssertEqual(store.state(for: .ranchLegend), .claimed)
        XCTAssertEqual(store.state(for: .aiSquad), .readyToClaim)

        // Persisted across reload
        let reloaded = AchievementStore(fileURL: achURL)
        XCTAssertEqual(reloaded.state(for: .ranchLegend), .claimed)
        XCTAssertEqual(reloaded.state(for: .aiSquad), .readyToClaim)
        XCTAssertEqual(reloaded.readyToClaimCount, 12)
        XCTAssertEqual(reloaded.claimedCount, 1)
    }

    func testLegacyHideAndSeekBadgesMigrateSilentlyAndSurviveGameReset() {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let roster = PetRosterStore(storageURL: dir.appendingPathComponent("roster.json"))
        let games = MiniGameRecordStore(fileURL: dir.appendingPathComponent("minigame-records.json"))
        let achURL = dir.appendingPathComponent("achievements.json")

        // Record a legacy round unlocking eagleEye, windowFlipper, clutchClear, multiScreenHunter
        _ = games.recordHideAndSeekRound(
            difficulty: .master,
            totalPets: 2,
            foundPets: 2,
            cleared: true,
            durationSeconds: 18.9,
            clicks: 2,
            hits: 2,
            maxCombo: 2,
            windowFlushCatches: 1,
            screenCount: 2,
            participations: [
                HideAndSeekPetParticipation(petID: "claude", caught: true, hiddenDuration: 18.9, caughtElapsed: 18.9),
                HideAndSeekPetParticipation(petID: "codex", caught: true, hiddenDuration: 4.0, caughtElapsed: 4.0),
            ]
        )
        XCTAssertTrue(games.hideAndSeek.unlockedBadges.contains(.eagleEye))
        XCTAssertTrue(games.hideAndSeek.unlockedBadges.contains(.windowFlipper))

        let store = AchievementStore(fileURL: achURL)
        let newlyReady = store.sync(rosterStore: roster, miniGameRecords: games)

        // Legacy 4 badges should be silently migrated as .claimed (not readyToClaim)
        XCTAssertEqual(store.state(for: .hsEagleEye), .claimed)
        XCTAssertEqual(store.state(for: .hsWindowFlipper), .claimed)
        XCTAssertEqual(store.state(for: .hsClutchClear), .claimed)
        XCTAssertEqual(store.state(for: .hsMultiScreenHunter), .claimed)
        XCTAssertFalse(newlyReady.contains(.hsEagleEye))

        // New achievement medals (hsFirstClear, hsMasterClear) should become .readyToClaim
        XCTAssertEqual(store.state(for: .hsFirstClear), .readyToClaim)
        XCTAssertEqual(store.state(for: .hsMasterClear), .readyToClaim)
        XCTAssertTrue(newlyReady.contains(.hsFirstClear))
        XCTAssertTrue(newlyReady.contains(.hsMasterClear))

        // Claim hsFirstClear, then reset game records -> achievements remain intact!
        XCTAssertTrue(store.claim(.hsFirstClear))
        games.resetHideAndSeekRecords()
        XCTAssertEqual(games.hideAndSeek.totalRounds, 0)
        _ = store.sync(rosterStore: roster, miniGameRecords: games)
        XCTAssertEqual(store.state(for: .hsEagleEye), .claimed)
        XCTAssertEqual(store.state(for: .hsFirstClear), .claimed)
        XCTAssertEqual(store.state(for: .hsMasterClear), .readyToClaim)

        // Direct round hook grants hsGradeS when a round earns S (fast clean clear)
        let sOutcome = games.recordHideAndSeekRound(
            difficulty: .standard,
            totalPets: 2,
            foundPets: 2,
            cleared: true,
            durationSeconds: 4.5,
            clicks: 2,
            hits: 2,
            maxCombo: 2,
            windowFlushCatches: 0,
            screenCount: 1,
            participations: [
                HideAndSeekPetParticipation(petID: "claude", caught: true, hiddenDuration: 4.5, caughtElapsed: 4.5),
                HideAndSeekPetParticipation(petID: "codex", caught: true, hiddenDuration: 2.0, caughtElapsed: 2.0),
            ]
        )
        XCTAssertEqual(sOutcome.record.grade, .s)
        let sReady = store.recordHideAndSeekRound(sOutcome.record, stats: games.hideAndSeek)
        XCTAssertTrue(sReady.contains(.hsGradeS))
        XCTAssertEqual(store.state(for: .hsGradeS), .readyToClaim)
    }

    func testUnknownFutureAchievementIDsSurviveRoundTrip() throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let achURL = dir.appendingPathComponent("achievements.json")
        let rawJSON = """
        {
          "entries": {
            "futureMedalV2": {
              "claimedAt": "2027-01-01T00:00:00Z",
              "earnedAt": "2027-01-01T00:00:00Z",
              "state": "claimed"
            }
          },
          "hasMigratedLegacyHideAndSeekBadges": true,
          "schemaVersion": 1
        }
        """
        try rawJSON.data(using: .utf8)!.write(to: achURL)

        let store = AchievementStore(fileURL: achURL)
        #if DEBUG
        _ = store.debugMarkNextReadyToClaim()
        #endif

        let savedText = try String(contentsOf: achURL, encoding: .utf8)
        XCTAssertTrue(savedText.contains("futureMedalV2"))
    }

    func testAll32MedalAssetsLoadAndAchievementsTabRenders() {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        XCTAssertEqual(AchievementID.allCases.count, 32)
        for id in AchievementID.allCases {
            XCTAssertNotNil(AchievementArtworkLibrary.shared.image(for: id), "Missing art for \(id.assetName)")
            XCTAssertNotNil(AchievementArtworkLibrary.shared.lockedImage(for: id, isDark: false), "Failed light silhouette for \(id)")
            XCTAssertNotNil(AchievementArtworkLibrary.shared.lockedImage(for: id, isDark: true), "Failed dark silhouette for \(id)")
            XCTAssertNotNil(AchievementArtworkLibrary.shared.readyToClaimImage(for: id, isDark: false), "Failed light readyToClaim silhouette for \(id)")
            XCTAssertNotNil(AchievementArtworkLibrary.shared.readyToClaimImage(for: id, isDark: true), "Failed dark readyToClaim silhouette for \(id)")
        }

        let world = PetWorld()
        world.updateScreens([CGRect(x: 0, y: 0, width: 960, height: 600)])
        let achStore = AchievementStore(fileURL: dir.appendingPathComponent("achievements.json"))
        #if DEBUG
        _ = achStore.debugMarkNextReadyToClaim()
        #endif

        let controller = MainWindowController(
            world: world,
            rosterStore: nil,
            miniGameRecords: nil,
            achievementStore: achStore,
            useMetal: false,
            refreshStats: { $0() }
        )
        let rep = controller.renderSnapshot(page: .achievements, size: NSSize(width: 780, height: 650))
        XCTAssertNotNil(rep)
        let wideRep = controller.renderSnapshot(page: .achievements, size: NSSize(width: 1280, height: 720))
        XCTAssertNotNil(wideRep)
    }

    func testCabinClickRoutesToAchievementsWhenReady() {
        let world = PetWorld()
        world.updateScreens([CGRect(x: 0, y: 0, width: 960, height: 600)])
        world.nestPos = CGPoint(x: 800, y: 2)
        world.readyAchievementCount = 1
        world.wildEncounterCount = 0

        var openedAchievements = 0
        var openedEncounters = 0
        world.onOpenAchievements = { openedAchievements += 1 }
        world.onOpenPetDexEncounters = { openedEncounters += 1 }

        let center = CGPoint(x: world.nestPos.x + world.nestW * 0.5, y: world.nestPos.y + world.nestH * 0.5)
        world.handleMouseDown(globalPt: center)
        world.handleMouseUp(globalPt: center)
        XCTAssertEqual(openedAchievements, 1)
        XCTAssertEqual(openedEncounters, 0)

        // When both encounter and achievement alerts are active, left half opens Achievements, right half opens Encounters
        world.wildEncounterCount = 2
        let leftPt = CGPoint(x: world.nestPos.x + world.nestW * 0.25, y: world.nestPos.y + world.nestH * 0.5)
        world.handleMouseDown(globalPt: leftPt)
        world.handleMouseUp(globalPt: leftPt)
        XCTAssertEqual(openedAchievements, 2)

        let rightPt = CGPoint(x: world.nestPos.x + world.nestW * 0.75, y: world.nestPos.y + world.nestH * 0.5)
        world.handleMouseDown(globalPt: rightPt)
        world.handleMouseUp(globalPt: rightPt)
        XCTAssertEqual(openedEncounters, 1)
    }

    func testPetPinballAchievementsEvaluateClaimSyncAndSurviveReset() {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let roster = PetRosterStore(storageURL: dir.appendingPathComponent("roster.json"))
        let games = MiniGameRecordStore(fileURL: dir.appendingPathComponent("minigame-records.json"))
        let achURL = dir.appendingPathComponent("achievements.json")
        let store = AchievementStore(fileURL: achURL)

        let participations = [
            PetPinballPetParticipation(petID: "claude", airborneSeconds: 32.0, windowHits: 10, petCollisions: 6, paddleSaves: 7, dropped: false),
            PetPinballPetParticipation(petID: "codex", airborneSeconds: 26.0, windowHits: 7, petCollisions: 4, paddleSaves: 5, dropped: false),
            PetPinballPetParticipation(petID: "gemini", airborneSeconds: 21.0, windowHits: 5, petCollisions: 2, paddleSaves: 3, dropped: true),
        ]

        // 1. Single Master round earning 7 of 8 Pet Pinball medals (all except 5-streak)
        let richRecord = games.recordPetPinballRound(
            difficulty: .master,
            totalPets: 3,
            peakAirbornePets: 3,
            fullAirborneSeconds: 10.5,
            survivalSeconds: 32.0,
            maxCombo: 22,
            windowHits: 22,
            petCollisions: 6,
            clutchSaves: 1,
            droppedPetID: "gemini",
            participations: participations
        )
        XCTAssertEqual(richRecord.grade, .s)

        let firstReady = store.recordPetPinballRound(richRecord, stats: games.petPinball)
        let expectedSeven: [AchievementID] = [
            .pbFirstBounce, .pbClutchSaver, .pbTripleJuggle,
            .pbBumperChaos, .pbComboMaster, .pbGradeS, .pbMasterLegend,
        ]
        for medal in expectedSeven {
            XCTAssertTrue(firstReady.contains(medal), "Expected \(medal) to become readyToClaim")
            XCTAssertEqual(store.state(for: medal), .readyToClaim)
        }
        XCTAssertEqual(store.state(for: .pbStreakMaster), .locked)

        // 2. Four more qualifying Master rounds (>= 26s) bring streak to 5 and unlock pbStreakMaster
        var latestRecord = richRecord
        for _ in 0..<4 {
            latestRecord = games.recordPetPinballRound(
                difficulty: .master,
                totalPets: 2,
                peakAirbornePets: 2,
                fullAirborneSeconds: 6.0,
                survivalSeconds: 26.5,
                maxCombo: 10,
                windowHits: 8,
                petCollisions: 2,
                clutchSaves: 0,
                droppedPetID: "gemini",
                participations: Array(participations.prefix(2))
            )
        }
        XCTAssertEqual(games.petPinball.bestStreak, 5)
        let streakReady = store.recordPetPinballRound(latestRecord, stats: games.petPinball)
        XCTAssertTrue(streakReady.contains(.pbStreakMaster))
        XCTAssertEqual(store.state(for: .pbStreakMaster), .readyToClaim)

        // 3. Claim selected medals, reset Pet Pinball records -> medals must survive intact
        XCTAssertTrue(store.claim(.pbMasterLegend))
        XCTAssertTrue(store.claim(.pbFirstBounce))
        games.resetPetPinballRecords()
        XCTAssertEqual(games.petPinball.totalRounds, 0)

        let afterReset = store.sync(rosterStore: roster, miniGameRecords: games)
        XCTAssertTrue(afterReset.isEmpty)
        XCTAssertEqual(store.state(for: .pbMasterLegend), .claimed)
        XCTAssertEqual(store.state(for: .pbFirstBounce), .claimed)
        XCTAssertEqual(store.state(for: .pbStreakMaster), .readyToClaim)
        XCTAssertEqual(store.state(for: .pbGradeS), .readyToClaim)

        // 4. Retroactive startup sync unlocks earned medals on a fresh AchievementStore
        let freshGames = MiniGameRecordStore(fileURL: dir.appendingPathComponent("minigame-records-retro.json"))
        _ = freshGames.recordPetPinballRound(
            difficulty: .master,
            totalPets: 3,
            peakAirbornePets: 3,
            fullAirborneSeconds: 10.5,
            survivalSeconds: 31.0,
            maxCombo: 21,
            windowHits: 18,
            petCollisions: 7,
            clutchSaves: 2,
            droppedPetID: "gemini",
            participations: participations
        )
        let freshAchStore = AchievementStore(fileURL: dir.appendingPathComponent("achievements-retro.json"))
        let retroReady = freshAchStore.sync(rosterStore: roster, miniGameRecords: freshGames)
        for medal in expectedSeven {
            XCTAssertTrue(retroReady.contains(medal), "Expected retroactive sync to unlock \(medal)")
        }
        XCTAssertEqual(freshAchStore.state(for: .pbStreakMaster), .locked)
    }
}
