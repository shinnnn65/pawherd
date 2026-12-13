import AppKit
import Foundation
import XCTest
@testable import PawHerd

final class PerformanceAndStabilityTests: XCTestCase {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pawherd-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func testByteTokenScannerMatchesRegexAcrossChunkBoundaries() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        // Place JSON token keys deliberately straddling the 65536-byte chunk boundary.
        let claudeFile = dir.appendingPathComponent("claude.jsonl")
        let filler = String(repeating: "a", count: 65_530)
        let boundaryLine = #"{"pad":""# + filler + #"","input_tokens":1234,"cache_read_input_tokens":999,"output_tokens":567}"# + "\n"
        let normalLine = #"{"input_tokens":42,"output_tokens":8,"other_tokens":1000}"# + "\n"
        let claudeContent = boundaryLine + normalLine
        try Data(claudeContent.utf8).write(to: claudeFile)

        let claudeRes = ByteTokenScanner.scanAdditiveKeys(
            filePath: claudeFile.path,
            startOffset: 0,
            keys: ByteTokenScanner.claudeKeys
        )
        XCTAssertEqual(claudeRes.tokens, 1234 + 567 + 42 + 8)
        XCTAssertEqual(claudeRes.committedTokens, claudeRes.tokens)
        XCTAssertEqual(claudeRes.committedOffset, UInt64(claudeContent.utf8.count))

        // CodeBuddy/WorkBuddy totalTokens straddling 65536-byte boundary.
        let buddyFile = dir.appendingPathComponent("buddy.jsonl")
        let buddyBoundary = #"{"pad":""# + String(repeating: "b", count: 65_532) + #"","totalTokens":9001}"# + "\n"
        let buddyExtra = #"{"totalTokens":99}"# + "\n"
        try Data((buddyBoundary + buddyExtra).utf8).write(to: buddyFile)
        let buddyRes = ByteTokenScanner.scanAdditiveKeys(
            filePath: buddyFile.path,
            startOffset: 0,
            keys: ByteTokenScanner.totalTokensKeys
        )
        XCTAssertEqual(buddyRes.tokens, 9100)

        // Codex tail scanner with earlier + latest usage events.
        let codexFile = dir.appendingPathComponent("codex.jsonl")
        let codexOld = #"{"total_token_usage":{"input_tokens":100,"cached_input_tokens":20,"total_tokens":150}}"# + "\n"
        let codexNew = #"{"total_token_usage":{"input_tokens":5000,"cached_input_tokens":1200,"extra":1,"total_tokens":5800}}"# + "\n"
        try Data((codexOld + String(repeating: "{}\n", count: 500) + codexNew).utf8).write(to: codexFile)
        XCTAssertEqual(ByteTokenScanner.scanCodexTokens(filePath: codexFile.path), 5800 - 1200)
    }

    func testIncrementalAppendAndTruncationReset() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let subDir = dir.appendingPathComponent("proj", isDirectory: true)
        try FileManager.default.createDirectory(at: subDir, withIntermediateDirectories: true)
        let logFile = subDir.appendingPathComponent("session.jsonl")
        let indexFile = dir.appendingPathComponent("index.json")

        // Initial write with a complete line + an incomplete trailing line (no newline yet).
        let line1 = #"{"input_tokens":100,"output_tokens":50}"# + "\n"
        let partialLine = #"{"input_tokens":25"#
        try Data((line1 + partialLine).utf8).write(to: logFile)

        let scanner = AgentScanner(indexURL: indexFile)
        let s1 = scanner.scanAdditiveJSONL([subDir.path], keys: ByteTokenScanner.claudeKeys)
        XCTAssertEqual(s1.sessions, 1)
        XCTAssertEqual(s1.tokens, 175)

        // Complete the trailing partial line and append a second line.
        let completion = #","output_tokens":15}"# + "\n" + #"{"input_tokens":300,"output_tokens":10}"# + "\n"
        if let fh = try? FileHandle(forUpdating: logFile) {
            _ = try fh.seekToEnd()
            try fh.write(contentsOf: Data(completion.utf8))
            try fh.close()
        }
        let s2 = scanner.scanAdditiveJSONL([subDir.path], keys: ByteTokenScanner.claudeKeys)
        XCTAssertEqual(s2.tokens, 100 + 50 + 25 + 15 + 300 + 10)

        // Truncate/replace file with smaller content -> must reset cleanly.
        let replaced = #"{"input_tokens":12,"output_tokens":8}"# + "\n"
        try Data(replaced.utf8).write(to: logFile)
        let s3 = scanner.scanAdditiveJSONL([subDir.path], keys: ByteTokenScanner.claudeKeys)
        XCTAssertEqual(s3.tokens, 20)
    }

    func testScanIndexPersistenceAndPrivacy() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let secretDir = dir.appendingPathComponent("sensitive_user_project_name", isDirectory: true)
        try FileManager.default.createDirectory(at: secretDir, withIntermediateDirectories: true)
        let logFile = secretDir.appendingPathComponent("secret_chat_session.jsonl")
        try Data(#"{"input_tokens":777,"output_tokens":223}"#.utf8).write(to: logFile)

        let indexURL = dir.appendingPathComponent("scan-index.json")
        let store1 = ScanIndexStore(indexURL: indexURL)
        store1.beginPass()
        let key = ScanIndexStore.hashKey(for: logFile.path)
        store1.setEntry(
            ScanIndexStore.Entry(
                inode: 42, fileSize: 38, mtimeSec: 100.0,
                committedOffset: 38, committedTokens: 1000, totalTokens: 1000
            ),
            forHashedKey: key
        )
        store1.finishPassAndSave()

        let rawJSON = try String(contentsOf: indexURL, encoding: .utf8)
        XCTAssertFalse(rawJSON.contains("sensitive_user_project_name"))
        XCTAssertFalse(rawJSON.contains("secret_chat_session"))
        XCTAssertTrue(rawJSON.contains(key))

        // Reload from disk and prune stale entry on empty pass.
        let store2 = ScanIndexStore(indexURL: indexURL)
        XCTAssertEqual(store2.entry(forHashedKey: key)?.totalTokens, 1000)
        store2.beginPass()
        store2.finishPassAndSave()
        let store3 = ScanIndexStore(indexURL: indexURL)
        XCTAssertNil(store3.entry(forHashedKey: key))
    }

    func testPixelSpriteCacheLRUEviction() {
        var cache = PixelSpriteCache<Int>(capacity: 512)
        let rows = ["KKKK", "KBBK", "KKKK"]
        let palette: [Character: NSColor] = ["K": .black, "B": .white]

        for i in 0..<512 {
            _ = cache.sprite(key: i, rows: rows, palette: palette, pixel: 1, scale: 1, bleed: 0)
        }
        XCTAssertEqual(cache.count, 512)

        // Touch key 0 so it becomes the most recently used key.
        _ = cache.sprite(key: 0, rows: rows, palette: palette, pixel: 1, scale: 1, bleed: 0)

        // Inserting key 512 triggers eviction of oldest quarter (128), keeping hot key 0!
        _ = cache.sprite(key: 512, rows: rows, palette: palette, pixel: 1, scale: 1, bleed: 0)
        XCTAssertTrue(cache.contains(key: 0))
        XCTAssertTrue(cache.contains(key: 512))
        XCTAssertFalse(cache.contains(key: 1))
        XCTAssertEqual(cache.count, 512 - 128 + 1)
    }

    func testFastHexColorMatchesLegacyParsing() {
        func legacyHex(_ s: String) -> NSColor {
            var v: UInt64 = 0
            Scanner(string: s.replacingOccurrences(of: "#", with: "")).scanHexInt64(&v)
            return NSColor(
                srgbRed: CGFloat((v >> 16) & 0xFF) / 255,
                green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255,
                alpha: 1
            )
        }

        for sample in ["FF6B9A", "#1E293B", "000000", "#ffffff", "aAbBcC", "0F172A"] {
            let fast = hex(sample)
            let legacy = legacyHex(sample)
            XCTAssertEqual(fast.redComponent, legacy.redComponent, accuracy: 0.0001, sample)
            XCTAssertEqual(fast.greenComponent, legacy.greenComponent, accuracy: 0.0001, sample)
            XCTAssertEqual(fast.blueComponent, legacy.blueComponent, accuracy: 0.0001, sample)
            XCTAssertEqual(fast.alphaComponent, legacy.alphaComponent, accuracy: 0.0001, sample)
        }
    }

    func testHighDensityWorldStressStability() {
        let screens = [
            CGRect(x: 0, y: 0, width: 1440, height: 900),
            CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        ]
        var windows: PetWorld.WindowFrames = []
        for i in 0..<12 {
            let sx: CGFloat = i < 6 ? 0 : 1440
            windows.append((
                id: i + 1,
                rect: CGRect(x: sx + CGFloat((i % 6) * 180 + 60), y: CGFloat(140 + (i % 4) * 120), width: 380, height: 260)
            ))
        }
        let world = PetWorld { windows }
        world.updateScreens(screens)

        let now = Date()
        for i in 0..<100 {
            let p = Pet(def: Catalog.all[i % Catalog.all.count])
            p.stats = AgentStats(sessions: 10, tokens: 1_000_000, lastActive: now)
            p.level = 5 + (i % 20)
            let scr = screens[i % screens.count]
            p.x = scr.minX + 60 + CGFloat((i * 43) % Int(scr.width - 140))
            p.y = scr.minY + (i % 4 == 0 ? 300 : 0)
            p.state = (i % 4 == 0) ? .fall : .walk
            p.emit(.heart, count: 3)
            world.pets.append(p)
        }

        for _ in 0..<120 {
            world.tick(1.0 / 60.0)
        }

        for p in world.pets {
            XCTAssertFalse(p.x.isNaN || p.y.isNaN || p.vx.isNaN || p.vy.isNaN)
            XCTAssertTrue(p.x.isFinite && p.y.isFinite)
            XCTAssertGreaterThanOrEqual(p.y, -10)
            XCTAssertLessThanOrEqual(p.top, 1100)
            if let base = p.standingOn {
                XCTAssertTrue(base.grounded)
                XCTAssertFalse(p.isSupported(by: p))
            }
        }
    }

    func testAtomicUpdaterScriptHasRollbackAndNoPathInterpolation() {
        let script = AutoUpdater.buildAtomicReplaceScript()
        XCTAssertTrue(script.contains("\"$PAW_NEW_APP\""))
        XCTAssertTrue(script.contains("\"$PAW_TARGET\""))
        XCTAssertTrue(script.contains("pawherd-bak"))
        XCTAssertTrue(script.contains("mv \"$BACKUP\" \"$PAW_TARGET\""))
    }

    func testAgentScannerIncrementalChangedPathsOnlyRescansMatchingAgent() throws {
        let fm = FileManager.default
        let tempHome = fm.temporaryDirectory.appendingPathComponent("pawherd-scanner-test-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: tempHome) }

        let antigravityChatDir = tempHome.appendingPathComponent(".gemini/antigravity/brain/session-1/.system_generated/logs")
        let cursorChatDir = tempHome.appendingPathComponent(".cursor/chats/ws-1/chat-1")
        try fm.createDirectory(at: antigravityChatDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: cursorChatDir, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: antigravityChatDir.appendingPathComponent("transcript.jsonl"))
        try Data().write(to: cursorChatDir.appendingPathComponent("store.db"))

        let scanner = AgentScanner(home: tempHome.path, indexURL: nil)
        let agOnly = scanner.agentIDs(matchingChangedPaths: [
            antigravityChatDir.appendingPathComponent("transcript.jsonl").path
        ])
        XCTAssertEqual(agOnly, ["antigravity"])

        let cursorOnly = scanner.agentIDs(matchingChangedPaths: [
            cursorChatDir.appendingPathComponent("store.db-wal").path
        ])
        XCTAssertEqual(cursorOnly, ["cursor"])

        let initial = scanner.scanInstalled(changedPaths: nil)
        XCTAssertTrue(initial.contains { $0.0.id == "antigravity" })
        XCTAssertTrue(initial.contains { $0.0.id == "cursor" })

        // Appending to antigravity transcript & running incremental scan updates antigravity cleanly
        let extra = String(repeating: "x", count: 400)
        try Data(extra.utf8).write(to: antigravityChatDir.appendingPathComponent("transcript.jsonl"))
        let updated = scanner.scanInstalled(changedPaths: [antigravityChatDir.path])
        let agTokens = updated.first { $0.0.id == "antigravity" }?.1.tokens ?? 0
        let cursorSessions = updated.first { $0.0.id == "cursor" }?.1.sessions ?? 0
        XCTAssertGreaterThanOrEqual(agTokens, 100)
        XCTAssertEqual(cursorSessions, 1)
    }
}
