import AppKit
import Foundation
import XCTest
@testable import PawHerd

final class SoundEffectsTests: XCTestCase {
    private func makeIsolatedDefaults() -> (UserDefaults, String) {
        let suite = "pawherd.tests.sound.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (defaults, suite)
    }

    func testSynthesizeValidPCM16WAVForAllEffects() {
        for effect in SoundEffect.allCases {
            let wav = RetroSoundSynth.synthesizeWAV(for: effect)
            XCTAssertGreaterThan(wav.count, 44, "WAV data should contain PCM payload for \(effect)")
            XCTAssertEqual(String(data: wav.subdata(in: 0..<4), encoding: .ascii), "RIFF")
            XCTAssertEqual(String(data: wav.subdata(in: 8..<12), encoding: .ascii), "WAVE")
            XCTAssertEqual(String(data: wav.subdata(in: 12..<16), encoding: .ascii), "fmt ")
            XCTAssertEqual(String(data: wav.subdata(in: 36..<40), encoding: .ascii), "data")
            XCTAssertNotNil(NSSound(data: wav), "NSSound should parse WAV for \(effect)")
        }
    }

    func testCatalogResourceNamesAreUniqueAndVolumesInRange() {
        let specs = SoundEffect.allCases.map(SoundCatalog.spec(for:))
        let names = specs.map(\.resourceName)
        XCTAssertEqual(Set(names).count, names.count, "Every SoundEffect should have a unique resourceName")
        for spec in specs {
            XCTAssertFalse(spec.resourceName.isEmpty)
            XCTAssertGreaterThan(spec.volume, 0)
            XCTAssertLessThanOrEqual(spec.volume, 1)
        }
    }

    func testRarityMapsToDistinctUnlockSounds() {
        let mapped = AchievementRarity.allCases.map(SoundEffect.achievementClaim(for:))
        XCTAssertEqual(Set(mapped).count, AchievementRarity.allCases.count)
    }

    func testBundledFileOverrideTakesPrecedenceOverSynthFallback() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("pawherd-sound-override-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let customWAV = RetroSoundSynth.synthesizeWAV(notes: [
            SynthNote(start: 0, duration: 0.05, freq: Pitch.a4, gain: 0.15, wave: .triangle),
        ])
        let spec = SoundCatalog.spec(for: .hideSeekCatch)
        let overrideURL = tempDir.appendingPathComponent("\(spec.resourceName).wav")
        try customWAV.write(to: overrideURL)

        let manager = SoundEffectsManager(
            defaults: defaults,
            resourceSearchRoots: [tempDir],
            playbackHandler: { _, _, _ in }
        )
        XCTAssertEqual(manager.audioData(for: .hideSeekCatch), customWAV)
    }

    func testEnabledDefaultsTruePersistsAndGatesPlayback() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        var now: TimeInterval = 100
        var played: [SoundEffect] = []
        let manager = SoundEffectsManager(
            defaults: defaults,
            resourceSearchRoots: [],
            nowProvider: { now },
            playbackHandler: { effect, _, _ in played.append(effect) }
        )

        XCTAssertTrue(manager.isEnabled)
        XCTAssertTrue(manager.play(.hideSeekCatch))
        XCTAssertEqual(played, [.hideSeekCatch])

        // Cooldown prevents immediate duplicate playback
        XCTAssertFalse(manager.play(.hideSeekCatch))
        now += 0.5
        XCTAssertTrue(manager.play(.hideSeekWin))
        XCTAssertEqual(played, [.hideSeekCatch, .hideSeekWin])

        // Disabling persists and suppresses playback
        manager.isEnabled = false
        XCTAssertFalse(manager.isEnabled)
        XCTAssertFalse(defaults.bool(forKey: SoundEffectsManager.defaultsKey))
        now += 1.0
        XCTAssertFalse(manager.play(.achievementClaimBronze))
        XCTAssertEqual(played.count, 2)

        // New instance reads persisted disabled state
        let reloaded = SoundEffectsManager(defaults: defaults, resourceSearchRoots: [], playbackHandler: { _, _, _ in })
        XCTAssertFalse(reloaded.isEnabled)
    }
}
