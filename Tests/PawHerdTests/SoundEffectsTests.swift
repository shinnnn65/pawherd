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

        XCTAssertFalse(manager.play(.hideSeekCatch))
        now += 0.5
        XCTAssertTrue(manager.play(.hideSeekWin))
        XCTAssertEqual(played, [.hideSeekCatch, .hideSeekWin])

        manager.isEnabled = false
        XCTAssertFalse(manager.isEnabled)
        XCTAssertFalse(defaults.bool(forKey: SoundEffectsManager.defaultsKey))
        now += 1.0
        XCTAssertFalse(manager.play(.achievementClaimBronze))
        XCTAssertEqual(played.count, 2)

        let reloaded = SoundEffectsManager(defaults: defaults, resourceSearchRoots: [], playbackHandler: { _, _, _ in })
        XCTAssertFalse(reloaded.isEnabled)
    }

    func testAmbientAudioDefaultsDisabledPersistsAndMapsIndoorOutdoorScenes() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let engine = AmbientAudioEngine(defaults: defaults, enableHardwareEngine: false)
        XCTAssertFalse(engine.isEnabled, "Ambient audio should default to OFF")
        XCTAssertEqual(engine.volume, AmbientAudioEngine.defaultVolume, accuracy: 0.001)

        let outdoorRain = AmbientMixTarget.resolve(for: AmbientScene(weather: .rain, weatherIntensity: 1.0, isNight: false, isIndoor: false))
        let indoorRainNight = AmbientMixTarget.resolve(for: AmbientScene(weather: .rain, weatherIntensity: 1.0, isNight: true, isIndoor: true))
        XCTAssertGreaterThan(outdoorRain[.leaves], 0.5)
        XCTAssertEqual(outdoorRain[.hearth], 0)
        XCTAssertGreaterThan(indoorRainNight[.hearth], 0)
        XCTAssertLessThan(indoorRainNight.outdoorLowpassHz, outdoorRain.outdoorLowpassHz)
        XCTAssertLessThan(indoorRainNight.outdoorScale, outdoorRain.outdoorScale)

        // When disabled, rendered samples remain silent
        let silent = engine.renderTestFrames(count: 512)
        XCTAssertTrue(silent.allSatisfy { $0 == 0 })

        // When enabled, rendered samples are finite, bounded, and non-zero
        engine.isEnabled = true
        engine.volume = 0.6
        engine.updateScene(AmbientScene(weather: .rain, weatherIntensity: 1.0, isNight: true, isIndoor: true))
        let active = engine.renderTestFrames(count: 4096)
        XCTAssertTrue(active.allSatisfy { $0.isFinite && abs($0) <= 1.0 })
        XCTAssertTrue(active.contains { abs($0) > 0.0005 })

        let reloaded = AmbientAudioEngine(defaults: defaults, enableHardwareEngine: false)
        XCTAssertTrue(reloaded.isEnabled)
        XCTAssertEqual(reloaded.volume, 0.6, accuracy: 0.001)
    }

    func testAmbientRecordingsAndSceneIsolation() {
        for source in AmbientSource.allCases {
            let samples = source.load()
            XCTAssertGreaterThan(samples.count, Int(source.duration.upperBound * 32000), String(describing: source))
            XCTAssertTrue(samples.contains { abs($0) > 0.01 })
        }
        var scene = AmbientScene(weather: .sunny, weatherIntensity: 1, isNight: true, isIndoor: false)
        let night = AmbientMixTarget.resolve(for: scene)
        XCTAssertEqual(AmbientSource.allCases.filter { night[$0] > 0 }, [.cricket, .cicada])
        scene.weather = .snow
        XCTAssertEqual(AmbientMixTarget.resolve(for: scene)[.hearth], 0)
        scene.isIndoor = true
        let cabin = AmbientMixTarget.resolve(for: scene)
        XCTAssertGreaterThan(cabin[.hearth], 10 * cabin[.gust])
        scene.weather = .rain
        XCTAssertGreaterThan(AmbientMixTarget.resolve(for: scene)[.pane], 0)
        scene.isIndoor = false
        XCTAssertEqual(AmbientMixTarget.resolve(for: scene)[.pane], 0)
    }
}
