import AppKit
import Foundation
import XCTest
@testable import PawHerd

final class PetRosterAndEncounterTests: XCTestCase {
    private func makeTempStore(now: @escaping () -> Date) throws -> (PetRosterStore, URL) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pawherd-roster-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("pet-roster.json")
        return (PetRosterStore(storageURL: url, nowProvider: now), dir)
    }

    func testStarterInitializesSinglePetPrefersCodingAgentAndPersists() throws {
        var fakeNow = Date(timeIntervalSince1970: 1_700_000_000)
        let (store, dir) = try makeTempStore { fakeNow }
        defer { try? FileManager.default.removeItem(at: dir) }

        let installedAgents: [(AgentDef, AgentStats)] = [
            (Catalog.all[0], AgentStats(sessions: 12, tokens: 500_000, lastActive: fakeNow)),
            (Catalog.all[1], AgentStats(sessions: 5, tokens: 100_000, lastActive: fakeNow)),
        ]
        let apps = [
            AppUsageRecord(bundleID: "com.google.Chrome", appName: "Chrome", category: .browser, totalActiveSeconds: 900, activationCount: 6, firstSeen: fakeNow, lastActive: fakeNow)
        ]

        let starter = try XCTUnwrap(store.ensureStarterInitialized(
            installedAgents: installedAgents,
            installedApps: apps,
            now: fakeNow,
            randomPicker: { _ in 1 }
        ))
        XCTAssertEqual(starter.id, Catalog.all[1].id)
        XCTAssertEqual(starter.level, 1)
        XCTAssertEqual(store.captured.count, 1)
        XCTAssertTrue(store.wildEncounters.isEmpty)

        // 重启后重新加载，不重复初始化第二只
        fakeNow = fakeNow.addingTimeInterval(600)
        let reloaded = PetRosterStore(storageURL: dir.appendingPathComponent("pet-roster.json"), nowProvider: { fakeNow })
        let again = reloaded.ensureStarterInitialized(installedAgents: installedAgents, installedApps: apps, now: fakeNow)
        XCTAssertEqual(again?.id, starter.id)
        XCTAssertEqual(reloaded.captured.count, 1)
    }

    func testGrowthCurveMonotonicWithActiveDaysOverflowCapAndNewbornGrace() throws {
        var fakeNow = Date(timeIntervalSince1970: 1_700_000_000)
        let (store, dir) = try makeTempStore { fakeNow }
        defer { try? FileManager.default.removeItem(at: dir) }

        let starter = try XCTUnwrap(store.ensureStarterInitialized(
            installedAgents: [(Catalog.all[0], AgentStats())],
            installedApps: [],
            now: fakeNow
        ))

        // 首日未满 3 分钟不发活跃日
        var res = store.creditGrowth(for: starter.id, todayActiveSeconds: 120, now: fakeNow)
        XCTAssertFalse(res.didLevelUp)
        XCTAssertEqual(store.captured[starter.id]?.level, 1)

        // 当天达到 3 分钟 -> +1 活跃日 (+100 XP -> Lv.2)
        res = store.creditGrowth(for: starter.id, todayActiveSeconds: 180, now: fakeNow)
        XCTAssertTrue(res.didLevelUp)
        XCTAssertEqual(res.newLevel, 2)
        XCTAssertEqual(store.captured[starter.id]?.activeDays, 1)
        XCTAssertEqual(store.captured[starter.id]?.totalXP, 100)

        // 当天继续超长时间陪伴，同日溢出上限严格封顶 +50 XP (共 150 XP)
        _ = store.creditGrowth(for: starter.id, todayActiveSeconds: 10 * 3600, now: fakeNow)
        XCTAssertEqual(store.captured[starter.id]?.activeDays, 1)
        XCTAssertEqual(store.captured[starter.id]?.totalXP, 150)
        XCTAssertEqual(store.captured[starter.id]?.level, 2)

        // 24h 内新生儿享受饥饿保护，不会直接饿瘦
        let newborn = Pet(def: Catalog.all[0])
        newborn.capturedAt = fakeNow
        newborn.stats = AgentStats(sessions: 0, tokens: 0, lastActive: .distantPast)
        newborn.refreshTimeDerived(now: fakeNow)
        XCTAssertEqual(newborn.hunger, .normal)

        // 连续多天活跃（Lv.5 节点 = 450 XP）
        for day in 1...3 {
            fakeNow = fakeNow.addingTimeInterval(86400)
            _ = store.creditGrowth(for: starter.id, todayActiveSeconds: 200, now: fakeNow)
            XCTAssertEqual(store.captured[starter.id]?.activeDays, 1 + day)
        }
        // Day0(150) + Day1(100) + Day2(100) + Day3(100) = 450 XP -> Lv.5!
        XCTAssertEqual(store.captured[starter.id]?.totalXP, 450)
        XCTAssertEqual(store.captured[starter.id]?.level, 5)
    }

    func testSlowPaceEncountersCooldownDailyCapQueueLimitAndExpiration() throws {
        var fakeNow = Date(timeIntervalSince1970: 1_700_000_000)
        let (store, dir) = try makeTempStore { fakeNow }
        defer { try? FileManager.default.removeItem(at: dir) }

        let starterAgent = (Catalog.all[0], AgentStats(sessions: 10, tokens: 500_000, lastActive: fakeNow))
        let secondAgent = (Catalog.all[1], AgentStats(sessions: 8, tokens: 200_000, lastActive: fakeNow))
        _ = store.ensureStarterInitialized(
            installedAgents: [starterAgent, secondAgent],
            installedApps: [],
            now: fakeNow,
            randomPicker: { _ in 0 }
        )

        // 未满 10 分钟且未有新会话时不触发偶遇
        let wechatEarly = AppUsageRecord(bundleID: "com.tencent.xinWeChat", appName: "微信", category: .social,
                                         totalActiveSeconds: 500, activationCount: 3, firstSeen: fakeNow, lastActive: fakeNow)
        XCTAssertNil(store.evaluateEncounters(agentSnapshots: [starterAgent, secondAgent], usageRecords: [wechatEarly], now: fakeNow))

        // 达到 10 分钟 -> 触发系统预置的微信宠物偶遇
        let wechatReady = AppUsageRecord(bundleID: "com.tencent.xinWeChat", appName: "微信", category: .social,
                                         totalActiveSeconds: 600, activationCount: 3, firstSeen: fakeNow, lastActive: fakeNow)
        let enc1 = try XCTUnwrap(store.evaluateEncounters(agentSnapshots: [starterAgent, secondAgent], usageRecords: [wechatReady], now: fakeNow))
        XCTAssertEqual(enc1.appName, "微信")
        XCTAssertEqual(store.wildEncounters.count, 1)

        // 两次偶遇间隔不足 2 小时：即使第二只 Coding Agent 产生新会话也不触发
        fakeNow = fakeNow.addingTimeInterval(600)
        let secondAgentFresh = (Catalog.all[1], AgentStats(sessions: 9, tokens: 210_000, lastActive: fakeNow))
        XCTAssertNil(store.evaluateEncounters(agentSnapshots: [starterAgent, secondAgentFresh], usageRecords: [wechatReady], now: fakeNow))

        // 次日的新会话触发第二个 Coding Agent 偶遇
        fakeNow = fakeNow.addingTimeInterval(86400)
        let enc2 = try XCTUnwrap(store.evaluateEncounters(agentSnapshots: [starterAgent, secondAgentFresh], usageRecords: [wechatReady], now: fakeNow))
        XCTAssertEqual(enc2.id, secondAgent.0.id)
        XCTAssertTrue(enc2.isCodingAgent)
        XCTAssertEqual(store.wildEncounters.count, 1)

        // 跳过后的 48 小时内不重复生成，期满后仍可再次偶遇
        store.skip(id: enc2.id, now: fakeNow)
        XCTAssertNil(store.wildEncounters[enc2.id])
        XCTAssertTrue(store.isSkipped(enc2.id, at: fakeNow))

        // 48 小时冷却期内，即便新会话再次出现也不会触发
        fakeNow = fakeNow.addingTimeInterval(47 * 3600)
        _ = store.pruneExpiredWildEncounters(now: fakeNow)
        XCTAssertTrue(store.wildEncounters.isEmpty)
        XCTAssertTrue(store.isSkipped(enc2.id, at: fakeNow))
        let secondAgentFreshAgain = (Catalog.all[1], AgentStats(sessions: 10, tokens: 220_000, lastActive: fakeNow))
        XCTAssertNil(store.evaluateEncounters(agentSnapshots: [starterAgent, secondAgentFreshAgain], usageRecords: [], now: fakeNow))

        // 满 48 小时后，继续活跃可以再次遇到 enc2
        fakeNow = fakeNow.addingTimeInterval(3600)
        XCTAssertFalse(store.isSkipped(enc2.id, at: fakeNow))
        let enc2Again = try XCTUnwrap(store.evaluateEncounters(agentSnapshots: [starterAgent, secondAgentFreshAgain], usageRecords: [], now: fakeNow))
        XCTAssertEqual(enc2Again.id, enc2.id)
    }

    func testAcceleratedEncounterSchedulePersistsAcrossRestart() throws {
        var fakeNow = Date(timeIntervalSince1970: 1_700_000_000)
        let (store, dir) = try makeTempStore { fakeNow }
        defer { try? FileManager.default.removeItem(at: dir) }

        let starterAgent = (Catalog.all[0], AgentStats(lastActive: fakeNow))
        let starterProfile = try XCTUnwrap(store.ensureStarterInitialized(
            installedAgents: [starterAgent],
            installedApps: [],
            now: fakeNow
        ))

        let usageRecords = CustomAppSprites.all.map { entry in
            AppUsageRecord(
                bundleID: entry.bundleIDs[0],
                appName: entry.displayName,
                category: AppCategory.infer(bundleID: entry.bundleIDs[0]),
                totalActiveSeconds: 600,
                activationCount: 1,
                firstSeen: fakeNow,
                lastActive: fakeNow
            )
        }

        for encounterNumber in 0..<3 {
            fakeNow = fakeNow.addingTimeInterval(encounterNumber == 0 ? 0 : 2 * 3600)
            let encounter = try XCTUnwrap(store.evaluateEncounters(
                agentSnapshots: [starterAgent],
                usageRecords: usageRecords,
                now: fakeNow
            ))
            XCTAssertEqual(store.encountersLifetimeCount, encounterNumber + 1)
            _ = store.capture(id: encounter.id, now: fakeNow)
        }

        fakeNow = fakeNow.addingTimeInterval(2 * 3600)
        XCTAssertNil(store.evaluateEncounters(agentSnapshots: [starterAgent], usageRecords: usageRecords, now: fakeNow))

        let reloaded = PetRosterStore(storageURL: dir.appendingPathComponent("pet-roster.json"), nowProvider: { fakeNow })
        XCTAssertEqual(reloaded.encountersLifetimeCount, 3)

        let nextDay = Calendar.current.date(byAdding: .day, value: 1, to: fakeNow)!
        fakeNow = nextDay
        for expectedTotal in 4...5 {
            let encounter = try XCTUnwrap(reloaded.evaluateEncounters(
                agentSnapshots: [starterAgent],
                usageRecords: usageRecords,
                now: fakeNow
            ))
            XCTAssertEqual(reloaded.encountersLifetimeCount, expectedTotal)
            _ = reloaded.capture(id: encounter.id, now: fakeNow)
            fakeNow = fakeNow.addingTimeInterval(2 * 3600)
        }
        XCTAssertNil(reloaded.evaluateEncounters(agentSnapshots: [starterAgent], usageRecords: usageRecords, now: fakeNow))

        let thirdDay = Calendar.current.date(byAdding: .day, value: 2, to: starterProfile.capturedAt)!
        fakeNow = thirdDay
        let sixthEncounter = try XCTUnwrap(reloaded.evaluateEncounters(
            agentSnapshots: [starterAgent],
            usageRecords: usageRecords,
            now: fakeNow
        ))
        _ = reloaded.capture(id: sixthEncounter.id, now: fakeNow)
        fakeNow = fakeNow.addingTimeInterval(2 * 3600)
        XCTAssertNil(reloaded.evaluateEncounters(agentSnapshots: [starterAgent], usageRecords: usageRecords, now: fakeNow))
    }

    func testWildEncounterExpiresAfterEightHours() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let (store, dir) = try makeTempStore { start }
        defer { try? FileManager.default.removeItem(at: dir) }

        let starterAgent = (Catalog.all[0], AgentStats(lastActive: start))
        _ = store.ensureStarterInitialized(
            installedAgents: [starterAgent],
            installedApps: [],
            now: start
        )
        let wechat = AppUsageRecord(
            bundleID: "com.tencent.xinWeChat",
            appName: "微信",
            category: .social,
            totalActiveSeconds: 600,
            firstSeen: start,
            lastActive: start
        )
        let encounter = try XCTUnwrap(store.evaluateEncounters(
            agentSnapshots: [starterAgent],
            usageRecords: [wechat],
            now: start
        ))

        XCTAssertFalse(store.pruneExpiredWildEncounters(now: start.addingTimeInterval(8 * 3600 - 1)))
        XCTAssertTrue(store.pruneExpiredWildEncounters(now: start.addingTimeInterval(8 * 3600)))
        XCTAssertNil(store.wildEncounters[encounter.id])
    }

    func testManualOutingCapBlocksWithoutAutoEviction() throws {
        let world = PetWorld()
        world.updateScreens([CGRect(x: 0, y: 0, width: 1200, height: 800)])
        world.maxDesktopPets = 3

        let p1 = Pet(def: Catalog.all[0])
        let p2 = Pet(def: Catalog.all[1])
        let p3 = Pet(def: Catalog.all[2])
        let p4 = Pet(def: Catalog.all[3])
        world.pets = [p1, p2, p3, p4]

        for p in [p1, p2, p3] {
            world.spawnOnDesktop(p)
        }
        world.sendToNest(p4, immediate: true)

        XCTAssertEqual(world.activePets.count, 3)
        let allowed = world.letOutToPlay(p4, from: CGPoint(x: 900, y: 40))
        XCTAssertFalse(allowed)
        XCTAssertTrue(p4.inNest)
        XCTAssertEqual(world.activePets.count, 3)
        XCTAssertNotNil(world.nestToast)
    }

    func testOutingLimitPreservesLegacySettingAndPersistsNewValues() throws {
        let (_, dir) = try makeTempStore(now: Date.init)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("pet-roster.json")
        try Data(#"{"settings":{"wildEncounterAlertsEnabled":false,"maxDesktopPets":8}}"#.utf8).write(to: url)

        let store = PetRosterStore(storageURL: url)
        XCTAssertEqual(store.settings.maxDesktopPets, 8)
        for limit: Int? in [1, 16, nil] {
            store.updateSettings { $0.maxDesktopPets = limit }
            let reloaded = PetRosterStore(storageURL: url)
            XCTAssertEqual(reloaded.settings.maxDesktopPets, limit)
            XCTAssertFalse(reloaded.settings.wildEncounterAlertsEnabled)
        }
    }

    func testUnlimitedOutingsAllowMoreThanEightAndLoweringLimitKeepsPetsOut() {
        let world = PetWorld { [] }
        let pets = (0..<10).map { Pet(def: Catalog.all[$0 % Catalog.all.count]) }
        world.pets = pets
        for pet in pets { world.sendToNest(pet, immediate: true) }
        let origin = CGPoint(x: 200, y: 40)

        world.maxDesktopPets = 1
        XCTAssertTrue(world.letOutToPlay(pets[0], from: origin))
        XCTAssertFalse(world.letOutToPlay(pets[1], from: origin))

        world.maxDesktopPets = nil
        for pet in pets[1..<9] {
            XCTAssertTrue(world.letOutToPlay(pet, from: origin))
        }
        XCTAssertEqual(world.activePets.count, 9)

        world.maxDesktopPets = 1
        XCTAssertFalse(world.letOutToPlay(pets[9], from: origin))
        XCTAssertEqual(world.activePets.count, 9)
    }

    func testOutingSliderUpdatesLiveLimitAndRosterSetting() throws {
        _ = NSApplication.shared
        let world = PetWorld { [] }
        let store = PetRosterStore(storageURL: nil)
        let controller = MainWindowController(world: world, rosterStore: store, useMetal: false) { done in done() }
        XCTAssertNotNil(controller.renderSnapshot(page: .settings))

        func outingSlider(in view: NSView) -> NSSlider? {
            if let slider = view as? NSSlider, slider.accessibilityLabel() == L10n.settingsOutingCapLabel {
                return slider
            }
            for subview in view.subviews {
                if let slider = outingSlider(in: subview) { return slider }
            }
            return nil
        }

        let content = try XCTUnwrap(controller.window?.contentView)
        let slider = try XCTUnwrap(outingSlider(in: content))
        XCTAssertEqual(slider.doubleValue, 5)
        for (position, limit) in [(1, 1), (24, 24), (slider.maxValue, nil)] as [(Double, Int?)] {
            slider.doubleValue = position
            XCTAssertTrue(slider.sendAction(slider.action, to: slider.target))
            XCTAssertEqual(world.maxDesktopPets, limit)
            XCTAssertEqual(store.settings.maxDesktopPets, limit)
        }
        XCTAssertEqual(slider.accessibilityValueDescription(), L10n.outingCapValue(nil))

        world.pets = (0..<30).map { Pet(def: Catalog.all[$0 % Catalog.all.count]) }
        controller.syncRosterUI()
        XCTAssertEqual(slider.maxValue, 31)
        XCTAssertEqual(slider.doubleValue, slider.maxValue)
    }
}
