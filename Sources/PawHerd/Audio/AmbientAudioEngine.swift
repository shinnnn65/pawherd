import AVFoundation
import Foundation

/// 描述当前环境音所处的外部与空间场景（天气 × 昼夜 × 是否在宠物空间屋内）
struct AmbientScene: Equatable {
    var weather: ResolvedWeather
    var weatherIntensity: Double
    var isNight: Bool
    var isIndoor: Bool

    static let `default` = AmbientScene(
        weather: .sunny,
        weatherIntensity: 1.0,
        isNight: false,
        isIndoor: false
    )
}

/// 环境音播放与场景同步。
final class AmbientAudioEngine {
    static let shared = AmbientAudioEngine()
    static let didChangeNotification = Notification.Name("PawHerdAmbientAudioDidChange")
    static let enabledKey = "pawherd.ambientAudioEnabled"
    static let volumeKey = "pawherd.ambientAudioVolume"
    static let defaultVolume: Float = 0.45

    private let defaults: UserDefaults
    private let enableHardwareEngine: Bool
    private let lock = NSLock()

    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var stopWorkItem: DispatchWorkItem?

    private var isSystemSuspended = false
    private(set) var currentScene: AmbientScene = .default
    private(set) var currentTarget: AmbientMixTarget = AmbientMixTarget.resolve(for: .default)

    // 音频线程共享状态（通过极轻量锁拷贝目标参数，音频回调内零内存分配）
    private var targetMasterGain: Float = 0
    private var targetMix: AmbientMixTarget = AmbientMixTarget.resolve(for: .default)

    init(defaults: UserDefaults = .standard, enableHardwareEngine: Bool = true) {
        self.defaults = defaults
        self.enableHardwareEngine = enableHardwareEngine
    }

    var isEnabled: Bool {
        get {
            // 默认关闭，避免用户初次打开 App 突然出声打扰
            defaults.bool(forKey: Self.enabledKey)
        }
        set {
            let old = isEnabled
            defaults.set(newValue, forKey: Self.enabledKey)
            if old != newValue {
                NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
            }
            applyPlaybackState()
        }
    }

    var volume: Float {
        get {
            guard defaults.object(forKey: Self.volumeKey) != nil else {
                return Self.defaultVolume
            }
            return Self.clampVolume(defaults.float(forKey: Self.volumeKey))
        }
        set {
            let clamped = Self.clampVolume(newValue)
            let old = volume
            defaults.set(clamped, forKey: Self.volumeKey)
            if abs(old - clamped) > 0.001 {
                NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
            }
            applyPlaybackState()
        }
    }

    func updateScene(_ scene: AmbientScene) {
        guard scene != currentScene else { return }
        currentScene = scene
        let mix = AmbientMixTarget.resolve(for: scene)
        currentTarget = mix

        lock.lock()
        targetMix = mix
        lock.unlock()
    }

    func syncFromEnvironment(isIndoor: Bool? = nil) {
        let mgr = AppearanceManager.shared
        let lighting = RoomTimeLighting.current(isDark: mgr.isDark)
        let resolvedIndoor = isIndoor ?? currentScene.isIndoor
        let scene = AmbientScene(
            weather: lighting.weather.kind,
            weatherIntensity: Double(lighting.weather.intensity),
            isNight: mgr.isDark,
            isIndoor: resolvedIndoor
        )
        updateScene(scene)
        applyPlaybackState()
    }

    func setSystemSuspended(_ suspended: Bool) {
        guard isSystemSuspended != suspended else { return }
        isSystemSuspended = suspended
        if suspended {
            stopImmediately()
        } else {
            applyPlaybackState()
        }
    }

    func stopImmediately() {
        stopWorkItem?.cancel()
        stopWorkItem = nil
        lock.lock()
        targetMasterGain = 0
        lock.unlock()
        engine?.stop()
        engine?.reset()
        engine = nil
        sourceNode = nil
    }

    /// 供单元测试离屏渲染若干采样，验证零 NaN / 有界输出与静音收敛
    func renderTestFrames(count: Int, sampleRate: Double = 44_100) -> [Float] {
        let mix = currentTarget
        var kernel = AmbientDSPKernel(sampleRate: sampleRate, initialMix: mix, seed: 42)
        let master = isEnabled ? volume : 0
        var out = [Float](repeating: 0, count: max(0, count))
        for i in 0..<out.count {
            let (l, r) = kernel.nextStereoSample(
                targetMix: mix,
                targetMasterGain: master
            )
            out[i] = (l + r) * 0.5
        }
        return out
    }

    private func applyPlaybackState() {
        let shouldRun = isEnabled && !isSystemSuspended
        let desiredGain: Float = shouldRun ? volume : 0

        lock.lock()
        targetMasterGain = desiredGain
        targetMix = currentTarget
        lock.unlock()

        guard enableHardwareEngine else { return }

        if shouldRun {
            stopWorkItem?.cancel()
            stopWorkItem = nil
            startEngineIfNeeded()
        } else {
            scheduleEngineStopAfterFadeOut()
        }
    }

    private func startEngineIfNeeded() {
        if let engine, engine.isRunning { return }

        let newEngine = AVAudioEngine()
        let outputFormat = newEngine.outputNode.outputFormat(forBus: 0)
        let sampleRate = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 44_100
        let channels = max(1, min(2, Int(outputFormat.channelCount)))
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: AVAudioChannelCount(channels)) else {
            return
        }

        var mix = currentTarget
        var master: Float = 0
        var dsp = AmbientDSPKernel(sampleRate: sampleRate, initialMix: mix)

        let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)

            // Keep the last snapshot if the main thread is publishing a new scene.
            if self.lock.try() {
                mix = self.targetMix
                master = self.targetMasterGain
                self.lock.unlock()
            }

            let frames = Int(frameCount)
            if abl.count >= 2,
               let leftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self),
               let rightPtr = abl[1].mData?.assumingMemoryBound(to: Float.self) {
                for i in 0..<frames {
                    let (l, r) = dsp.nextStereoSample(
                        targetMix: mix,
                        targetMasterGain: master
                    )
                    leftPtr[i] = l
                    rightPtr[i] = r
                }
            } else if let monoPtr = abl.first?.mData?.assumingMemoryBound(to: Float.self) {
                for i in 0..<frames {
                    let (l, r) = dsp.nextStereoSample(
                        targetMix: mix,
                        targetMasterGain: master
                    )
                    monoPtr[i] = (l + r) * 0.5
                }
            }
            return noErr
        }

        newEngine.attach(node)
        newEngine.connect(node, to: newEngine.mainMixerNode, format: format)
        newEngine.prepare()
        do {
            try newEngine.start()
            self.engine = newEngine
            self.sourceNode = node
        } catch {
            newEngine.stop()
        }
    }

    private func scheduleEngineStopAfterFadeOut() {
        guard engine != nil else { return }
        stopWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, (!self.isEnabled || self.isSystemSuspended) else { return }
            self.stopImmediately()
        }
        stopWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: work)
    }

    private static func clampVolume(_ v: Float) -> Float {
        max(0.05, min(1.0, v))
    }
}
