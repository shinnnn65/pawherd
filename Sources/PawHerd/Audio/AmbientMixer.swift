import AVFoundation

enum AmbientSource: Int, CaseIterable {
    case birds, cricket, cicada, gust, leaves, ground, pane, hearth

    var indoor: Bool { self == .pane || self == .hearth }

    // Keep the windows short enough to vary the start point on every phrase.
    var duration: ClosedRange<Double> {
        switch self {
        case .birds: return 3...7
        case .cricket: return 1.6...3.8
        case .cicada: return 2.5...5
        case .gust: return 6...12
        case .leaves, .hearth: return 10...18
        case .ground, .pane: return 5...11
        }
    }

    func pause(snow: Bool) -> ClosedRange<Double>? {
        switch self {
        case .birds: return 5...15
        case .cricket: return 3...8
        case .cicada: return 7...14
        case .gust where snow: return 7...16
        default: return nil
        }
    }

    func load() -> [Float] {
        let name = String(describing: self)
        var url = Bundle.main.url(forResource: name, withExtension: "m4a", subdirectory: "Sounds/Ambient")
        #if SWIFT_PACKAGE
        if url == nil && !Bundle.main.bundlePath.hasSuffix(".app") {
            url = Bundle.module.url(forResource: name, withExtension: "m4a", subdirectory: "Resources/Sounds/Ambient")
        }
        #endif
        guard let url, let file = try? AVAudioFile(forReading: url),
              file.processingFormat.sampleRate == 32_000, file.length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                            frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil,
              let samples = buffer.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: samples, count: Int(buffer.frameLength)))
    }
}

struct AmbientMixTarget: Equatable {
    var levels = SIMD8<Float>.zero
    var outdoorLowpassHz: Float = 11500
    var outdoorScale: Float = 1
    var snow = false

    subscript(source: AmbientSource) -> Float {
        get { levels[source.rawValue] }
        set { levels[source.rawValue] = newValue }
    }

    static func resolve(for scene: AmbientScene) -> Self {
        let intensity = Float(max(0.35, min(1, scene.weatherIntensity)))
        var mix = Self()
        if scene.isIndoor {
            mix.outdoorLowpassHz = 1350
            mix.outdoorScale = 0.72
        }
        switch scene.weather {
        case .sunny:
            if scene.isNight {
                mix[.cricket] = 0.18
                mix[.cicada] = 0.075
            } else {
                mix[.birds] = 0.24
            }
        case .snow:
            mix.snow = true
            mix[.gust] = (scene.isIndoor ? 0.04 : 0.18) * intensity
            if scene.isIndoor { mix[.hearth] = scene.isNight ? 0.52 : 0.4 }
        case .wind:
            mix[.gust] = 0.49 * intensity
        case .rain:
            mix[.leaves] = 0.53 * intensity
            mix[.ground] = 0.21 * intensity
            if scene.isIndoor {
                mix[.pane] = 0.25 * intensity
                if scene.isNight { mix[.hearth] = 0.075 }
            }
        }
        return mix
    }
}

// One playhead per source. Continuous recordings overlap their next excerpt
// during the fade. Calls and snow gusts fade to silence between phrases.
private struct AmbientVoice {
    let source: AmbientSource
    let samples: [Float]
    var seed: UInt64
    var position = 0.0
    var remaining = 0.0
    var waiting = 0.0
    var elapsed = 0.0
    var pan = SIMD2<Float>.zero
    var previousPan = SIMD2<Float>.zero
    var previousPosition = 0.0
    var pauseAfterPhrase: ClosedRange<Double>?
    var active = false

    private mutating func random(_ range: ClosedRange<Double>) -> Double {
        seed ^= seed << 13
        seed ^= seed >> 7
        seed ^= seed << 17
        return range.lowerBound + (range.upperBound - range.lowerBound) * Double(seed >> 11) / 9007199254740992
    }

    private mutating func start() {
        remaining = random(source.duration) * 32000
        position = random(0...max(0, Double(samples.count) - remaining - 2))
        elapsed = 0
        let width = source.indoor ? 0.13 : 0.55
        let side = Float(random(-width...width))
        pan = SIMD2(sqrt(1 - side), sqrt(1 + side)) * Float(random(0.82...1))
    }

    private func read(_ offset: Double) -> Float {
        let index = Int(offset)
        guard index + 1 < samples.count else { return 0 }
        return samples[index] + (samples[index + 1] - samples[index]) * Float(offset - Double(index))
    }

    mutating func next(step: Double, snow: Bool) -> SIMD2<Float> {
        if !active {
            active = true
            previousPan = .zero
            pauseAfterPhrase = source.pause(snow: snow)
            waiting = source == .cicada ? 96000 : 0
            start()
        }
        // A snow lull must not delay the first gust when the weather changes.
        if source == .gust && !snow { waiting = 0 }
        if waiting > 0 {
            waiting -= step
            return .zero
        }
        let fade = source == .gust ? 32000.0 : 11200.0
        if remaining <= 0 {
            previousPan = .zero
            pauseAfterPhrase = source.pause(snow: snow)
            if let gap = pauseAfterPhrase { waiting = random(gap) * 32000 }
            start()
        } else if pauseAfterPhrase == nil && remaining <= fade {
            pauseAfterPhrase = source.pause(snow: snow)
            previousPan = pan
            previousPosition = position
            start()
        }

        var frame = pan * read(position)
        if elapsed < fade {
            let blend = Float(elapsed / fade)
            frame *= sqrt(blend)
            if previousPan != .zero {
                frame += previousPan * (read(previousPosition) * sqrt(1 - blend))
                previousPosition += step
            }
        }
        if pauseAfterPhrase != nil && remaining < fade {
            frame *= Float(remaining / fade)
        }
        position += step
        elapsed += step
        remaining -= step
        return frame
    }
}

struct AmbientDSPKernel {
    private var voices: [AmbientVoice]
    private var mix: AmbientMixTarget
    private var master: Float = 0
    private var window = SIMD2<Float>.zero
    private let step: Double
    private let smoothing: Float
    private let sampleRate: Float

    init(sampleRate: Double, initialMix: AmbientMixTarget, seed: UInt64 = .random(in: 1...UInt64.max)) {
        self.sampleRate = Float(sampleRate)
        self.step = 32000 / sampleRate
        self.smoothing = 2.4 / Float(sampleRate)
        self.mix = initialMix
        voices = AmbientSource.allCases.map { source in
            AmbientVoice(source: source, samples: source.load(),
                         seed: (seed &+ UInt64(source.rawValue) &* 0x9E3779B97F4A7C15) | 1)
        }
    }

    mutating func nextStereoSample(targetMix target: AmbientMixTarget, targetMasterGain: Float) -> (Float, Float) {
        master += (targetMasterGain - master) * smoothing * 6
        guard master > 0.00001 else { return (0, 0) }
        mix.levels += (target.levels - mix.levels) * smoothing
        mix.outdoorScale += (target.outdoorScale - mix.outdoorScale) * smoothing
        mix.outdoorLowpassHz += (target.outdoorLowpassHz - mix.outdoorLowpassHz) * smoothing
        var outside = SIMD2<Float>.zero
        var inside = SIMD2<Float>.zero
        for i in voices.indices {
            let gain = mix.levels[i]
            if gain < 0.00001 {
                if voices[i].active { voices[i].active = false }
                continue
            }
            let frame = voices[i].next(step: step, snow: target.snow) * gain
            if voices[i].source.indoor { inside += frame } else { outside += frame }
        }
        let cutoff = 2 * Float.pi * mix.outdoorLowpassHz
        window += (outside * mix.outdoorScale - window) * (cutoff / (sampleRate + cutoff))
        let result = (window + inside) * master
        return (tanh(result.x), tanh(result.y))
    }
}
