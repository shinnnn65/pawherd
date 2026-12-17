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
        }
    }

    func testRarityMapsToDistinctUnlockSounds() {
        let mapped = AchievementRarity.allCases.map(SoundEffect.achievementClaim(for:))
        XCTAssertEqual(Set(mapped).count, AchievementRarity.allCases.count)
    }

    func testEnabledDefaultsTruePersistsAndGatesPlayback() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        var now: TimeInterval = 100
        var played: [SoundEffect] = []
        let manager = SoundEffectsManager(
            defaults: defaults,
            nowProvider: { now },
            playbackHandler: { effect, _ in played.append(effect) }
        )

        XCTAssertTrue(manager.isEnabled)
        XCTAssertTrue(manager.play(.achievementClaimGold))
        XCTAssertEqual(played, [.achievementClaimGold])

        // Cooldown prevents immediate duplicate playback
        XCTAssertFalse(manager.play(.achievementClaimGold))
        now += 0.5
        XCTAssertTrue(manager.play(.achievementClaimPrismatic))
        XCTAssertEqual(played, [.achievementClaimGold, .achievementClaimPrismatic])

        // Disabling persists and suppresses playback
        manager.isEnabled = false
        XCTAssertFalse(manager.isEnabled)
        XCTAssertFalse(defaults.bool(forKey: SoundEffectsManager.defaultsKey))
        now += 1.0
        XCTAssertFalse(manager.play(.achievementClaimBronze))
        XCTAssertEqual(played.count, 2)

        // New instance reads persisted disabled state
        let reloaded = SoundEffectsManager(defaults: defaults, playbackHandler: { _, _ in })
        XCTAssertFalse(reloaded.isEnabled)
    }
}
