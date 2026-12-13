import Foundation
import XCTest
@testable import PawHerd

final class AppUsageTrackerTests: XCTestCase {
    func testAntiAFKAndPersistenceRoundTrip() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pawherd-usage-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let storeURL = tmpDir.appendingPathComponent("app-usage.json")

        var fakeNow = Date(timeIntervalSince1970: 1_700_000_000)
        var fakeIdle: TimeInterval = 5.0

        let tracker = AppUsageTracker(
            storageURL: storeURL,
            idleSecondsProvider: { fakeIdle },
            nowProvider: { fakeNow }
        )

        // 激活微信并活跃 5 秒
        tracker.activateApp(bundleID: "com.tencent.xinWeChat", appName: "微信")
        fakeNow = fakeNow.addingTimeInterval(5)
        tracker.sampleTick()

        // 进入 AFK（空闲 75 秒 > 60 秒阈值），不应累加时长
        fakeIdle = 75
        fakeNow = fakeNow.addingTimeInterval(5)
        tracker.sampleTick()

        // 恢复活跃并推进 20 秒（单次 tick 上限 10 秒，防卡顿尖刺）
        fakeIdle = 2
        fakeNow = fakeNow.addingTimeInterval(20)
        tracker.sampleTick()

        let rec = try XCTUnwrap(tracker.record(forBundleID: "com.tencent.xinWeChat"))
        XCTAssertEqual(rec.appName, "微信")
        XCTAssertEqual(rec.category, .social)
        XCTAssertEqual(rec.activationCount, 1)
        XCTAssertEqual(rec.totalActiveSeconds, 15.0, accuracy: 0.001)
        XCTAssertEqual(rec.recent24hSeconds(now: fakeNow), 15.0, accuracy: 0.001)

        // 收录宠物并保存发现状态
        tracker.setDiscoveryStatus(.captured, forBundleID: "com.tencent.xinWeChat")

        // 重新加载验证 JSON 往返一致
        let reloaded = AppUsageTracker(
            storageURL: storeURL,
            idleSecondsProvider: { 0 },
            nowProvider: { fakeNow }
        )
        let loadedRec = try XCTUnwrap(reloaded.record(forBundleID: "com.tencent.xinWeChat"))
        XCTAssertEqual(loadedRec.bundleID, "com.tencent.xinWeChat")
        XCTAssertEqual(loadedRec.status, .captured)
        XCTAssertEqual(loadedRec.totalActiveSeconds, 15.0, accuracy: 0.001)
    }

    func testUniversalLevelCurveAndBackwardsCompatibility() {
        // 原有 Coding Agent 纯 token/session 数据（activeSeconds = 0）保持原等级公式
        let agentOnly = AgentStats(sessions: 41, tokens: 21_400_000, lastActive: Date())
        XCTAssertEqual(levelFor(agentOnly), 7)

        // 通用软件（0 sessions / 0 tokens）依靠活跃时长平滑升级
        XCTAssertEqual(levelFor(AgentStats(activeSeconds: 0)), 1)
        XCTAssertGreaterThanOrEqual(levelFor(AgentStats(activeSeconds: 3600)), 2)
        XCTAssertGreaterThanOrEqual(levelFor(AgentStats(activeSeconds: 50 * 3600)), 5)
        XCTAssertLessThanOrEqual(levelFor(AgentStats(activeSeconds: 100_000 * 3600)), 99)
    }

    func testPetHungerAndWorkingDerivedFromActiveDuration() {
        let now = Date()
        let record = AppUsageRecord(
            bundleID: "com.spotify.client",
            appName: "Spotify",
            category: .media,
            totalActiveSeconds: 3600,
            activationCount: 4,
            firstSeen: now.addingTimeInterval(-3600),
            lastActive: now
        )
        let def = AgentDef.fromAppRecord(record)
        XCTAssertFalse(def.isCodingAgent)
        XCTAssertEqual(def.category, .media)

        let pet = Pet(def: def)
        // 无活跃时默认饿瘦
        XCTAssertEqual(pet.hunger, .skinny)

        // 近期 24h 活跃超过 20 分钟 -> 圆润饱满
        pet.stats = AgentStats(
            sessions: 0,
            tokens: 0,
            lastActive: now.addingTimeInterval(-300),
            activeSeconds: 3600,
            recent24hSeconds: 1500,
            activationCount: 4
        )
        XCTAssertEqual(pet.hunger, .chubby)
        XCTAssertFalse(pet.working)

        // 前台激活时实时进入工作态
        pet.isForegroundActive = true
        XCTAssertTrue(pet.working)

        // 超过 3 天未活跃 -> 饿瘦
        pet.isForegroundActive = false
        pet.stats = AgentStats(
            sessions: 0,
            tokens: 0,
            lastActive: now.addingTimeInterval(-4 * 86400),
            activeSeconds: 3600,
            recent24hSeconds: 0,
            activationCount: 4
        )
        XCTAssertEqual(pet.hunger, .skinny)
    }

    func testAppCategoryInference() {
        XCTAssertEqual(AppCategory.infer(bundleID: "com.tencent.xinWeChat"), .social)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.google.Chrome"), .browser)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.figma.Desktop"), .design)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.unknown.app", lsCategory: "public.app-category.developer-tools"), .coding)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.unknown.app", lsCategory: "public.app-category.music"), .media)
    }
}
