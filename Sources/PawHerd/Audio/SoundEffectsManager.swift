import AppKit
import Foundation

/// 统一管理音效开关持久化、音频资源解析（文件优先 + 合成兜底）与并发防抖播放
final class SoundEffectsManager: NSObject, NSSoundDelegate {
    static let shared = SoundEffectsManager()
    static let didChangeNotification = Notification.Name("PawHerdSoundEffectsDidChange")
    static let defaultsKey = "pawherd.soundEffectsEnabled"

    private static let supportedFileExtensions = ["wav", "caf", "aiff", "mp3"]

    private let defaults: UserDefaults
    private let resourceSearchRoots: [URL]
    private let playbackHandler: ((SoundEffect, Data, Float) -> Void)?
    private let nowProvider: () -> TimeInterval
    private var cachedAudioData: [SoundEffect: Data] = [:]
    private var lastPlayedAt: [SoundEffect: TimeInterval] = [:]
    private var activeSounds: [NSSound] = []
    private let maxConcurrentSounds = 6

    init(
        defaults: UserDefaults = .standard,
        resourceSearchRoots: [URL]? = nil,
        nowProvider: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        playbackHandler: ((SoundEffect, Data, Float) -> Void)? = nil
    ) {
        self.defaults = defaults
        self.resourceSearchRoots = resourceSearchRoots ?? Self.defaultResourceSearchRoots()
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
        let spec = SoundCatalog.spec(for: effect)
        guard isCategoryEnabled(spec.category) else { return false }

        let now = nowProvider()
        if let last = lastPlayedAt[effect], now - last < spec.minInterval {
            return false
        }
        lastPlayedAt[effect] = now

        let data = audioData(for: effect)
        if let playbackHandler {
            playbackHandler(effect, data, spec.volume)
            return true
        }

        let volume = spec.volume
        let performPlay = { [weak self] in
            guard let self else { return }
            guard let sound = NSSound(data: data) else { return }
            sound.volume = volume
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

    /// 优先从 `Resources/Sounds/<resourceName>.{wav,caf,aiff,mp3}` 加载外部音频；找不到时回退到内存合成并缓存
    func audioData(for effect: SoundEffect) -> Data {
        if let cached = cachedAudioData[effect] {
            return cached
        }
        let spec = SoundCatalog.spec(for: effect)
        if let fileData = loadBundledAudioData(named: spec.resourceName) {
            cachedAudioData[effect] = fileData
            return fileData
        }
        let synthesized = RetroSoundSynth.synthesizeWAV(notes: spec.synthNotes)
        cachedAudioData[effect] = synthesized
        return synthesized
    }

    func sound(_ sound: NSSound, didFinishPlaying flag: Bool) {
        activeSounds.removeAll { $0 === sound }
    }

    private func isCategoryEnabled(_ category: SoundCategory) -> Bool {
        switch category {
        case .sfx:
            return isEnabled
        }
    }

    private func loadBundledAudioData(named resourceName: String) -> Data? {
        let fm = FileManager.default
        for root in resourceSearchRoots {
            for ext in Self.supportedFileExtensions {
                let url = root.appendingPathComponent("\(resourceName).\(ext)")
                if fm.fileExists(atPath: url.path), let data = try? Data(contentsOf: url), !data.isEmpty {
                    return data
                }
            }
        }
        return nil
    }

    private static func defaultResourceSearchRoots() -> [URL] {
        var roots: [URL] = []
        if let res = Bundle.main.resourceURL {
            roots.append(res.appendingPathComponent("Sounds", isDirectory: true))
        }
        if !Bundle.main.bundlePath.hasSuffix(".app") {
            #if SWIFT_PACKAGE
            if let mod = Bundle.module.resourceURL {
                roots.append(mod.appendingPathComponent("Resources/Sounds", isDirectory: true))
                roots.append(mod.appendingPathComponent("Sounds", isDirectory: true))
            }
            #endif
        }
        return roots
    }
}
