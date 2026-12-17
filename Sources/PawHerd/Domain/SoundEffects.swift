import AppKit
import Foundation

/// PawHerd 16-bit 像素木屋风格的轻量化音效（当前聚焦于勋章解锁与设置开关反馈）
enum SoundEffect: String, CaseIterable, Hashable {
    case toggleOn
    case achievementClaimBronze
    case achievementClaimSilver
    case achievementClaimGold
    case achievementClaimPrismatic

    static func achievementClaim(for rarity: AchievementRarity) -> SoundEffect {
        switch rarity {
        case .bronze: return .achievementClaimBronze
        case .silver: return .achievementClaimSilver
        case .gold: return .achievementClaimGold
        case .prismatic: return .achievementClaimPrismatic
        }
    }

    /// 同类音效最小触发间隔（秒），防止连续点击叠加刺耳
    var minInterval: TimeInterval {
        switch self {
        case .toggleOn: return 0.10
        case .achievementClaimBronze, .achievementClaimSilver,
             .achievementClaimGold, .achievementClaimPrismatic:
            return 0.15
        }
    }
}

/// 统一管理音效开关持久化与低延迟合成播放
final class SoundEffectsManager: NSObject, NSSoundDelegate {
    static let shared = SoundEffectsManager()
    static let didChangeNotification = Notification.Name("PawHerdSoundEffectsDidChange")
    static let defaultsKey = "pawherd.soundEffectsEnabled"

    private let defaults: UserDefaults
    private let playbackHandler: ((SoundEffect, Data) -> Void)?
    private let nowProvider: () -> TimeInterval
    private var cachedWAVData: [SoundEffect: Data] = [:]
    private var lastPlayedAt: [SoundEffect: TimeInterval] = [:]
    private var activeSounds: [NSSound] = []
    private let maxConcurrentSounds = 4

    init(
        defaults: UserDefaults = .standard,
        nowProvider: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        playbackHandler: ((SoundEffect, Data) -> Void)? = nil
    ) {
        self.defaults = defaults
        self.nowProvider = nowProvider
        self.playbackHandler = playbackHandler
        super.init()
    }

    var isEnabled: Bool {
        get {
            if defaults.object(forKey: Self.defaultsKey) == nil {
                return true
            }
            return defaults.bool(forKey: Self.defaultsKey)
        }
        set {
            let old = isEnabled
            defaults.set(newValue, forKey: Self.defaultsKey)
            if old != newValue {
                NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
            }
        }
    }

    @discardableResult
    func play(_ effect: SoundEffect) -> Bool {
        guard isEnabled else { return false }
        let now = nowProvider()
        if let last = lastPlayedAt[effect], now - last < effect.minInterval {
            return false
        }
        lastPlayedAt[effect] = now

        let data = wavData(for: effect)
        if let playbackHandler {
            playbackHandler(effect, data)
            return true
        }

        let performPlay = { [weak self] in
            guard let self else { return }
            guard let sound = NSSound(data: data) else { return }
            sound.delegate = self
            if self.activeSounds.count >= self.maxConcurrentSounds {
                let evicted = self.activeSounds.removeFirst()
                evicted.delegate = nil
                evicted.stop()
            }
            self.activeSounds.append(sound)
            sound.play()
        }

        if Thread.isMainThread {
            performPlay()
        } else {
            DispatchQueue.main.async(execute: performPlay)
        }
        return true
    }

    func wavData(for effect: SoundEffect) -> Data {
        if let cached = cachedWAVData[effect] {
            return cached
        }
        let generated = RetroSoundSynth.synthesizeWAV(for: effect)
        cachedWAVData[effect] = generated
        return generated
    }

    func sound(_ sound: NSSound, didFinishPlaying flag: Bool) {
        activeSounds.removeAll { $0 === sound }
    }
}

// MARK: - 16-bit 柔和像素风 PCM WAV 合成器

enum RetroSoundSynth {
    static let sampleRate: Double = 44_100

    private enum Waveform {
        case triangle
        case warmPulse
        case bell
        case woodblock
    }

    private struct Note {
        let start: Double
        let duration: Double
        let freqStart: Double
        let freqEnd: Double
        let gain: Double
        let wave: Waveform
        let attack: Double

        init(
            start: Double,
            duration: Double,
            freq: Double,
            freqEnd: Double? = nil,
            gain: Double = 0.24,
            wave: Waveform = .triangle,
            attack: Double = 0.006
        ) {
            self.start = start
            self.duration = duration
            self.freqStart = freq
            self.freqEnd = freqEnd ?? freq
            self.gain = gain
            self.wave = wave
            self.attack = attack
        }
    }

    static func synthesizeWAV(for effect: SoundEffect) -> Data {
        let notes = sequence(for: effect)
        let totalDuration = (notes.map { $0.start + $0.duration }.max() ?? 0.1) + 0.03
        let sampleCount = max(1, Int((totalDuration * sampleRate).rounded()))
        var mix = [Double](repeating: 0, count: sampleCount)

        for note in notes {
            let startIdx = max(0, Int((note.start * sampleRate).rounded()))
            let noteSamples = max(1, Int((note.duration * sampleRate).rounded()))
            let endIdx = min(sampleCount, startIdx + noteSamples)
            var phase = 0.0

            for i in startIdx..<endIdx {
                let localIdx = i - startIdx
                let t = Double(localIdx) / sampleRate
                let progress = min(1.0, max(0.0, t / max(0.001, note.duration)))
                let freq = note.freqStart + (note.freqEnd - note.freqStart) * progress
                phase += (2.0 * Double.pi * freq) / sampleRate

                let env: Double
                if t < note.attack {
                    env = t / max(0.0005, note.attack)
                } else {
                    let decayT = (t - note.attack) / max(0.001, note.duration - note.attack)
                    env = pow(max(0.0, 1.0 - decayT), 2.15)
                }

                let raw: Double
                switch note.wave {
                case .triangle:
                    let tri = (2.0 / Double.pi) * asin(sin(phase))
                    raw = tri * 0.72 + sin(phase) * 0.28
                case .warmPulse:
                    raw = sin(phase) * 0.72 + sin(phase * 3.0) * 0.18 + sin(phase * 5.0) * 0.06
                case .bell:
                    let overtoneFade = max(0.0, 1.0 - progress * 1.4)
                    raw = sin(phase) * 0.68
                        + sin(phase * 2.0) * 0.22 * overtoneFade
                        + sin(phase * 3.0) * 0.10 * overtoneFade
                case .woodblock:
                    let knock = max(0.0, 1.0 - progress * 2.4)
                    raw = sin(phase) * 0.78 + sin(phase * 1.5) * 0.22 * knock
                }

                mix[i] += raw * env * note.gain
            }
        }

        var prev = 0.0
        for i in 0..<sampleCount {
            let smoothed = prev * 0.28 + mix[i] * 0.72
            prev = smoothed
            mix[i] = tanh(smoothed)
        }

        return encodePCM16WAV(samples: mix, sampleRate: Int(sampleRate))
    }

    private static func sequence(for effect: SoundEffect) -> [Note] {
        switch effect {
        case .toggleOn:
            return [
                Note(start: 0.00, duration: 0.08, freq: 659.25, gain: 0.18, wave: .triangle),
                Note(start: 0.06, duration: 0.14, freq: 880.00, gain: 0.20, wave: .bell),
            ]

        case .achievementClaimBronze:
            return [
                Note(start: 0.00, duration: 0.08, freq: 523.25, gain: 0.20, wave: .woodblock),
                Note(start: 0.075, duration: 0.09, freq: 659.25, gain: 0.21, wave: .triangle),
                Note(start: 0.15, duration: 0.22, freq: 783.99, gain: 0.23, wave: .bell),
            ]

        case .achievementClaimSilver:
            return [
                Note(start: 0.00, duration: 0.08, freq: 587.33, gain: 0.20, wave: .triangle),
                Note(start: 0.07, duration: 0.08, freq: 739.99, gain: 0.21, wave: .triangle),
                Note(start: 0.14, duration: 0.09, freq: 880.00, gain: 0.22, wave: .bell),
                Note(start: 0.22, duration: 0.28, freq: 1174.66, gain: 0.23, wave: .bell),
                Note(start: 0.22, duration: 0.26, freq: 880.00, gain: 0.11, wave: .triangle),
            ]

        case .achievementClaimGold:
            return [
                Note(start: 0.00, duration: 0.08, freq: 523.25, gain: 0.20, wave: .warmPulse),
                Note(start: 0.07, duration: 0.08, freq: 659.25, gain: 0.21, wave: .warmPulse),
                Note(start: 0.14, duration: 0.09, freq: 783.99, gain: 0.22, wave: .bell),
                Note(start: 0.22, duration: 0.10, freq: 987.77, gain: 0.22, wave: .bell),
                Note(start: 0.30, duration: 0.36, freq: 1046.50, gain: 0.25, wave: .bell),
                Note(start: 0.30, duration: 0.34, freq: 783.99, gain: 0.13, wave: .triangle),
                Note(start: 0.30, duration: 0.34, freq: 523.25, gain: 0.10, wave: .triangle),
            ]

        case .achievementClaimPrismatic:
            return [
                Note(start: 0.00, duration: 0.07, freq: 523.25, gain: 0.19, wave: .bell),
                Note(start: 0.06, duration: 0.07, freq: 659.25, gain: 0.20, wave: .bell),
                Note(start: 0.12, duration: 0.07, freq: 783.99, gain: 0.21, wave: .bell),
                Note(start: 0.18, duration: 0.08, freq: 987.77, gain: 0.21, wave: .bell),
                Note(start: 0.24, duration: 0.09, freq: 1174.66, gain: 0.22, wave: .bell),
                Note(start: 0.31, duration: 0.42, freq: 1567.98, gain: 0.24, wave: .bell),
                Note(start: 0.31, duration: 0.40, freq: 1046.50, gain: 0.14, wave: .triangle),
                Note(start: 0.31, duration: 0.40, freq: 783.99, gain: 0.11, wave: .triangle),
            ]
        }
    }

    private static func encodePCM16WAV(samples: [Double], sampleRate: Int) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = UInt32(sampleRate) * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)
        let dataSize = UInt32(samples.count * 2)
        let chunkSize = 36 + dataSize

        var data = Data(capacity: Int(44 + dataSize))
        func appendASCII(_ s: String) {
            data.append(contentsOf: s.utf8)
        }
        func appendLE16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendLE32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendLE32(chunkSize)
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendLE32(16)
        appendLE16(1)
        appendLE16(numChannels)
        appendLE32(UInt32(sampleRate))
        appendLE32(byteRate)
        appendLE16(blockAlign)
        appendLE16(bitsPerSample)
        appendASCII("data")
        appendLE32(dataSize)

        for sample in samples {
            let clamped = max(-1.0, min(1.0, sample))
            let int16 = Int16((clamped * 32767.0).rounded())
            var le = int16.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        return data
    }
}
