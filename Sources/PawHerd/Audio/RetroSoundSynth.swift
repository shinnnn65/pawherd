import Foundation

enum SynthWaveform {
    /// 温暖圆润的三角波 + 基频正弦
    case triangle
    /// 柔化方波（奇次谐波），复古 16-bit 质感且不刺耳
    case warmPulse
    /// 清脆八音盒/风铃质感（含 2x、3x 泛音）
    case bell
    /// 木质轻敲感（快速衰减）
    case woodblock
}

struct SynthNote {
    let start: Double
    let duration: Double
    let freqStart: Double
    let freqEnd: Double
    let gain: Double
    let wave: SynthWaveform
    let attack: Double

    init(
        start: Double,
        duration: Double,
        freq: Double,
        freqEnd: Double? = nil,
        gain: Double = 0.22,
        wave: SynthWaveform = .triangle,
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

/// 纯无状态 16-bit 像素木屋风 PCM WAV 合成器（与具体业务事件解耦）
enum RetroSoundSynth {
    static let sampleRate: Double = 44_100

    static func synthesizeWAV(for effect: SoundEffect) -> Data {
        synthesizeWAV(notes: SoundCatalog.spec(for: effect).synthNotes)
    }

    static func synthesizeWAV(notes: [SynthNote]) -> Data {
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

        // 一阶低通平滑 + 软限幅，去除高频毛刺
        var prev = 0.0
        for i in 0..<sampleCount {
            let smoothed = prev * 0.28 + mix[i] * 0.72
            prev = smoothed
            mix[i] = tanh(smoothed)
        }

        return encodePCM16WAV(samples: mix, sampleRate: Int(sampleRate))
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
