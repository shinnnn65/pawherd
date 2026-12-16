import AppKit

// MARK: - 窗外天气解析（自动 3 小时稳定剧本 + 15 分钟渐进过渡，零外网请求）

enum ResolvedWeather: String, Equatable {
    case sunny
    case rain
    case wind
    case snow

    var label: String {
        switch self {
        case .sunny: return L10n.tr("晴天", en: "Sunny", ja: "晴れ")
        case .rain: return L10n.tr("下雨", en: "Rain", ja: "雨")
        case .wind: return L10n.tr("刮风", en: "Wind", ja: "風")
        case .snow: return L10n.tr("下雪", en: "Snow", ja: "雪")
        }
    }
}

struct WeatherState: Equatable {
    let kind: ResolvedWeather
    /// 强度（0.35...1.0，用于天气块交界处前后 15 分钟平滑渐入/渐出）
    let intensity: CGFloat

    /// 按「当天日期 + 3 小时时段号」做确定性哈希，保证同一天拖动时间滑块天气稳定不闪烁
    static func resolve(mode: AppWeather, hour: Double, date: Date = Date()) -> WeatherState {
        switch mode {
        case .sunny: return WeatherState(kind: .sunny, intensity: 1.0)
        case .rain: return WeatherState(kind: .rain, intensity: 1.0)
        case .wind: return WeatherState(kind: .wind, intensity: 1.0)
        case .snow: return WeatherState(kind: .snow, intensity: 1.0)
        case .auto:
            let wrapped = hour.truncatingRemainder(dividingBy: 24.0)
            let h = wrapped < 0 ? wrapped + 24.0 : wrapped
            let slot = Int(floor(h * 4.0)) % 96
            let block = slot / 12 // 每 3 小时一个稳定天气块（0..<8）
            let inBlockSlot = slot % 12 // 块内第 0..11 个 15 分钟

            let cal = Calendar.current
            let comps = cal.dateComponents([.year, .month, .day], from: date)
            let daySeed = (comps.year ?? 2026) * 10000 + (comps.month ?? 1) * 100 + (comps.day ?? 1)
            let isWinter = [12, 1, 2].contains(comps.month ?? 12)

            let kind = blockWeather(daySeed: daySeed, block: block, isWinter: isWinter)
            let prevKind = blockWeather(daySeed: daySeed, block: (block + 7) % 8, isWinter: isWinter)
            let nextKind = blockWeather(daySeed: daySeed, block: (block + 1) % 8, isWinter: isWinter)

            // 块交界处前后 15 分钟做渐进强弱过渡（如晴转雨先细雨再中雨）
            var intensity: CGFloat = 1.0
            if inBlockSlot == 0 && prevKind != kind {
                intensity = 0.50
            } else if inBlockSlot == 11 && nextKind != kind {
                intensity = 0.55
            }
            return WeatherState(kind: kind, intensity: intensity)
        }
    }

    private static func blockWeather(daySeed: Int, block: Int, isWinter: Bool) -> ResolvedWeather {
        // SplitMix64 风格的纯本地确定性伪随机
        var z = UInt64(bitPattern: Int64(daySeed &* 31 &+ block &* 131)) &+ 0x9E3779B97F4A7C15
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z = z ^ (z >> 31)
        let roll = Int(z % 100)

        let sunnyCap = isWinter ? 48 : 56
        let windCap = sunnyCap + 18
        let rainCap = windCap + (isWinter ? 14 : 18)
        if roll < sunnyCap { return .sunny }
        if roll < windCap { return .wind }
        if roll < rainCap { return .rain }
        return .snow
    }
}

// MARK: - 15 分钟级连续演变的窗外天空与入室光影配置（96 档/日 × 天气叠加）

struct RoomTimeLighting: Equatable {
    /// 15 分钟量化槽位（0..<96，固定白天/夜间模式为 nil）
    let quarterSlot: Int?
    let weather: WeatherState

    let skyTop: NSColor
    let skyMid: NSColor
    let skyBottom: NSColor

    /// 窗外天体与云层透明度与轨迹坐标（v ∈ [0.47, 0.71], z ∈ [32, 64]）
    let sunAlpha: CGFloat
    let sunV: Double
    let sunZ: Double
    let sunColor: NSColor

    let moonAlpha: CGFloat
    let moonV: Double
    let moonZ: Double
    let starAlpha: CGFloat

    let cloudAlpha: CGFloat
    let cloudShiftV: Double

    /// 3D 窗户入射光参数：光柱沿 +u 投射的最大深度（z = z1 投射到地面的 u 值）与 v 方向微斜率
    let rayReachU: Double
    let raySkewV: Double

    /// 地板与地毯上的四格窗格光斑投影
    let floorPatchR: CGFloat
    let floorPatchG: CGFloat
    let floorPatchB: CGFloat
    let floorPatchStrength: CGFloat

    /// 空气中从窗户斜射入室的体积光束
    let shaftR: CGFloat
    let shaftG: CGFloat
    let shaftB: CGFloat
    let shaftStrength: CGFloat
    let showDustMotes: Bool

    /// 道具贴图的环境光照染色（同一套 PNG 道具随昼夜/时段自动融入场景）
    let propTintR: CGFloat
    let propTintG: CGFloat
    let propTintB: CGFloat

    /// 夜间落地灯与传送门暖光强度（0 = 关闭，1 = 全开）
    let lampGlowStrength: CGFloat
    let doorGlowStrength: CGFloat

    /// 白天晴朗暖阳（固定浅色模式基础）
    static let day = RoomTimeLighting(
        quarterSlot: nil,
        weather: WeatherState(kind: .sunny, intensity: 1.0),
        skyTop: hex("BEE3F8"),
        skyMid: hex("FFF8DC"),
        skyBottom: hex("FFECA6"),
        sunAlpha: 0.0, sunV: 0.58, sunZ: 56, sunColor: hex("FFF8D6"),
        moonAlpha: 0.0, moonV: 0.53, moonZ: 58, starAlpha: 0.0,
        cloudAlpha: 1.0, cloudShiftV: 0.0,
        rayReachU: 0.58,
        raySkewV: -0.05,
        floorPatchR: 1.0, floorPatchG: 0.97, floorPatchB: 0.78,
        floorPatchStrength: 0.46,
        shaftR: 1.0, shaftG: 0.98, shaftB: 0.86,
        shaftStrength: 0.36,
        showDustMotes: true,
        propTintR: 1.0, propTintG: 0.99, propTintB: 0.96,
        lampGlowStrength: 0.0,
        doorGlowStrength: 0.0
    )

    /// 深夜星月工作室（固定深色模式基础）
    static let night = RoomTimeLighting(
        quarterSlot: nil,
        weather: WeatherState(kind: .sunny, intensity: 1.0),
        skyTop: hex("0A1226"),
        skyMid: hex("111F40"),
        skyBottom: hex("1C315E"),
        sunAlpha: 0.0, sunV: 0.56, sunZ: 34, sunColor: hex("FFCC80"),
        moonAlpha: 1.0, moonV: 0.53, moonZ: 58, starAlpha: 1.0,
        cloudAlpha: 0.0, cloudShiftV: 0.0,
        rayReachU: 0.48,
        raySkewV: -0.04,
        floorPatchR: 0.62, floorPatchG: 0.80, floorPatchB: 1.0,
        floorPatchStrength: 0.22,
        shaftR: 0.65, shaftG: 0.82, shaftB: 1.0,
        shaftStrength: 0.16,
        showDustMotes: false,
        propTintR: 0.62, propTintG: 0.67, propTintB: 0.82,
        lampGlowStrength: 1.0,
        doorGlowStrength: 1.0
    )

    // MARK: - 24 小时关键帧（15 分钟步进连续插值）

    private struct Keyframe {
        let hour: Double
        let skyTop: NSColor
        let skyMid: NSColor
        let skyBottom: NSColor
        let floorPatch: (CGFloat, CGFloat, CGFloat, CGFloat)
        let shaft: (CGFloat, CGFloat, CGFloat, CGFloat)
        let propTint: (CGFloat, CGFloat, CGFloat)
        let lampGlow: CGFloat
        let doorGlow: CGFloat
        let sunColor: NSColor
    }

    private static let keyframes: [Keyframe] = [
        Keyframe(hour: 0.0,
                 skyTop: hex("070D1E"), skyMid: hex("0E1B3A"), skyBottom: hex("192D58"),
                 floorPatch: (0.60, 0.78, 1.00, 0.22), shaft: (0.64, 0.80, 1.00, 0.16),
                 propTint: (0.60, 0.66, 0.81), lampGlow: 1.00, doorGlow: 1.00, sunColor: hex("FFB36B")),
        Keyframe(hour: 4.5,
                 skyTop: hex("111A38"), skyMid: hex("212F59"), skyBottom: hex("374775"),
                 floorPatch: (0.68, 0.80, 0.98, 0.18), shaft: (0.72, 0.82, 0.98, 0.13),
                 propTint: (0.66, 0.71, 0.84), lampGlow: 0.92, doorGlow: 0.88, sunColor: hex("FFA86E")),
        Keyframe(hour: 5.5,
                 skyTop: hex("3C4A78"), skyMid: hex("B87E8B"), skyBottom: hex("F2B696"),
                 floorPatch: (1.00, 0.82, 0.68, 0.28), shaft: (1.00, 0.85, 0.72, 0.20),
                 propTint: (0.84, 0.81, 0.84), lampGlow: 0.58, doorGlow: 0.45, sunColor: hex("FFB878")),
        Keyframe(hour: 6.5,
                 skyTop: hex("6E8BB8"), skyMid: hex("F5BE9E"), skyBottom: hex("FFE5B4"),
                 floorPatch: (1.00, 0.86, 0.66, 0.39), shaft: (1.00, 0.90, 0.74, 0.29),
                 propTint: (0.95, 0.91, 0.88), lampGlow: 0.26, doorGlow: 0.16, sunColor: hex("FFE099")),
        Keyframe(hour: 8.0,
                 skyTop: hex("9CCEF2"), skyMid: hex("FBF2D5"), skyBottom: hex("FFEAA8"),
                 floorPatch: (1.00, 0.95, 0.76, 0.45), shaft: (1.00, 0.96, 0.84, 0.34),
                 propTint: (0.99, 0.98, 0.95), lampGlow: 0.00, doorGlow: 0.00, sunColor: hex("FFF6C8")),
        Keyframe(hour: 12.0,
                 skyTop: hex("80C9F4"), skyMid: hex("E2F2FD"), skyBottom: hex("FFF9E0"),
                 floorPatch: (1.00, 0.98, 0.86, 0.48), shaft: (1.00, 0.99, 0.90, 0.37),
                 propTint: (1.00, 1.00, 0.98), lampGlow: 0.00, doorGlow: 0.00, sunColor: hex("FFFCE6")),
        Keyframe(hour: 15.5,
                 skyTop: hex("AAD7F5"), skyMid: hex("FFF4CE"), skyBottom: hex("FFE296"),
                 floorPatch: (1.00, 0.94, 0.72, 0.46), shaft: (1.00, 0.95, 0.78, 0.35),
                 propTint: (1.00, 0.97, 0.92), lampGlow: 0.00, doorGlow: 0.00, sunColor: hex("FFEB9E")),
        Keyframe(hour: 17.0,
                 skyTop: hex("6D6BA6"), skyMid: hex("EC9B72"), skyBottom: hex("FFD08A"),
                 floorPatch: (1.00, 0.82, 0.52, 0.45), shaft: (1.00, 0.84, 0.58, 0.33),
                 propTint: (1.00, 0.91, 0.82), lampGlow: 0.28, doorGlow: 0.20, sunColor: hex("FFD180")),
        Keyframe(hour: 18.25,
                 skyTop: hex("443570"), skyMid: hex("D86A52"), skyBottom: hex("F6B670"),
                 floorPatch: (1.00, 0.71, 0.40, 0.41), shaft: (1.00, 0.75, 0.46, 0.29),
                 propTint: (0.94, 0.83, 0.78), lampGlow: 0.56, doorGlow: 0.44, sunColor: hex("FF9E57")),
        Keyframe(hour: 19.25,
                 skyTop: hex("1E234A"), skyMid: hex("4B4270"), skyBottom: hex("87596C"),
                 floorPatch: (0.80, 0.74, 0.86, 0.24), shaft: (0.82, 0.76, 0.90, 0.17),
                 propTint: (0.72, 0.72, 0.83), lampGlow: 0.86, doorGlow: 0.82, sunColor: hex("F58258")),
        Keyframe(hour: 20.5,
                 skyTop: hex("0B1329"), skyMid: hex("132145"), skyBottom: hex("1E3464"),
                 floorPatch: (0.62, 0.80, 1.00, 0.22), shaft: (0.65, 0.82, 1.00, 0.16),
                 propTint: (0.62, 0.67, 0.82), lampGlow: 1.00, doorGlow: 1.00, sunColor: hex("FFB36B")),
        Keyframe(hour: 24.0,
                 skyTop: hex("070D1E"), skyMid: hex("0E1B3A"), skyBottom: hex("192D58"),
                 floorPatch: (0.60, 0.78, 1.00, 0.22), shaft: (0.64, 0.80, 1.00, 0.16),
                 propTint: (0.60, 0.66, 0.81), lampGlow: 1.00, doorGlow: 1.00, sunColor: hex("FFB36B")),
    ]

    private static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    private static func blend(_ c1: NSColor, _ c2: NSColor, _ t: CGFloat) -> NSColor {
        let s1 = c1.usingColorSpace(.sRGB) ?? c1
        let s2 = c2.usingColorSpace(.sRGB) ?? c2
        return s1.blended(withFraction: max(0, min(1, t)), of: s2) ?? s1
    }

    private static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> CGFloat {
        let t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
        return CGFloat(t * t * (3.0 - 2.0 * t))
    }

    /// 精确到 15 分钟（0.25h，全天 96 档）的连续天色、天体位置与入室光影计算，再叠加天气视觉效果
    static func forHour(_ rawHour: Double, weather: WeatherState) -> RoomTimeLighting {
        let wrapped = rawHour.truncatingRemainder(dividingBy: 24.0)
        let normHour = wrapped < 0 ? wrapped + 24.0 : wrapped
        let slot = Int(floor(normHour * 4.0)) % 96
        let hour = Double(slot) / 4.0

        var k0 = keyframes[0]
        var k1 = keyframes[1]
        for i in 0..<(keyframes.count - 1) {
            if hour >= keyframes[i].hour && hour <= keyframes[i + 1].hour {
                k0 = keyframes[i]
                k1 = keyframes[i + 1]
                break
            }
        }
        let span = max(0.001, k1.hour - k0.hour)
        let rawT = max(0.0, min(1.0, (hour - k0.hour) / span))
        let t = CGFloat(rawT * rawT * (3.0 - 2.0 * rawT))

        let dayProgress = max(0.0, min(1.0, (hour - 5.5) / 13.5))
        let sunV = 0.69 - 0.20 * dayProgress
        let sunZ = 33.0 + 30.0 * sin(dayProgress * .pi)
        let morningSun = smoothstep(5.25, 6.25, hour) * (1.0 - smoothstep(8.25, 9.5, hour))
        let eveningSun = smoothstep(15.75, 17.0, hour) * (1.0 - smoothstep(18.75, 19.5, hour))
        let sunAlpha = max(morningSun, eveningSun)

        let nightHours: Double = hour >= 19.0 ? (hour - 19.0) : (hour + 5.0)
        let nightProgress = max(0.0, min(1.0, nightHours / 10.5))
        let moonV = 0.68 - 0.20 * nightProgress
        let moonZ = 40.0 + 21.0 * sin(nightProgress * .pi)
        let nightFadeIn = smoothstep(18.75, 20.0, hour)
        let nightFadeOut = 1.0 - smoothstep(4.75, 6.0, hour)
        let isNightBand = (hour >= 18.75 || hour <= 6.0)
        let moonAlpha: CGFloat = isNightBand ? (hour >= 18.75 ? nightFadeIn : nightFadeOut) : 0.0
        let starAlpha: CGFloat = moonAlpha

        let cloudAlpha = smoothstep(6.75, 8.0, hour) * (1.0 - smoothstep(16.5, 18.0, hour))
        let cloudShiftV = sin(Double(slot) * 0.14) * 0.032

        let rayReachU: Double
        let raySkewV: Double
        if hour >= 5.5 && hour <= 19.0 {
            rayReachU = 0.74 - 0.28 * sin(dayProgress * .pi)
            raySkewV = -0.11 + 0.21 * dayProgress
        } else {
            rayReachU = 0.56 - 0.10 * sin(nightProgress * .pi)
            raySkewV = -0.07 + 0.10 * nightProgress
        }

        let base = RoomTimeLighting(
            quarterSlot: slot,
            weather: weather,
            skyTop: blend(k0.skyTop, k1.skyTop, t),
            skyMid: blend(k0.skyMid, k1.skyMid, t),
            skyBottom: blend(k0.skyBottom, k1.skyBottom, t),
            sunAlpha: sunAlpha,
            sunV: sunV,
            sunZ: sunZ,
            sunColor: blend(k0.sunColor, k1.sunColor, t),
            moonAlpha: moonAlpha,
            moonV: moonV,
            moonZ: moonZ,
            starAlpha: starAlpha,
            cloudAlpha: cloudAlpha,
            cloudShiftV: cloudShiftV,
            rayReachU: rayReachU,
            raySkewV: raySkewV,
            floorPatchR: lerp(k0.floorPatch.0, k1.floorPatch.0, t),
            floorPatchG: lerp(k0.floorPatch.1, k1.floorPatch.1, t),
            floorPatchB: lerp(k0.floorPatch.2, k1.floorPatch.2, t),
            floorPatchStrength: lerp(k0.floorPatch.3, k1.floorPatch.3, t),
            shaftR: lerp(k0.shaft.0, k1.shaft.0, t),
            shaftG: lerp(k0.shaft.1, k1.shaft.1, t),
            shaftB: lerp(k0.shaft.2, k1.shaft.2, t),
            shaftStrength: lerp(k0.shaft.3, k1.shaft.3, t),
            showDustMotes: hour >= 6.0 && hour <= 18.5,
            propTintR: lerp(k0.propTint.0, k1.propTint.0, t),
            propTintG: lerp(k0.propTint.1, k1.propTint.1, t),
            propTintB: lerp(k0.propTint.2, k1.propTint.2, t),
            lampGlowStrength: lerp(k0.lampGlow, k1.lampGlow, t),
            doorGlowStrength: lerp(k0.doorGlow, k1.doorGlow, t)
        )
        return base.applying(weather: weather)
    }

    /// 把天气视觉规则叠加到任意时间基准光影之上（雨/雪/风都保留昼夜明暗差异）
    func applying(weather w: WeatherState) -> RoomTimeLighting {
        let s = w.intensity
        switch w.kind {
        case .sunny:
            return self
        case .wind:
            return RoomTimeLighting(
                quarterSlot: quarterSlot,
                weather: w,
                skyTop: Self.blend(skyTop, hex("A7C7E7"), 0.10 * s),
                skyMid: skyMid,
                skyBottom: skyBottom,
                sunAlpha: sunAlpha, sunV: sunV, sunZ: sunZ, sunColor: sunColor,
                moonAlpha: moonAlpha, moonV: moonV, moonZ: moonZ, starAlpha: starAlpha,
                cloudAlpha: max(cloudAlpha, 0.35 * s),
                cloudShiftV: cloudShiftV * 1.6,
                rayReachU: rayReachU, raySkewV: raySkewV,
                floorPatchR: floorPatchR, floorPatchG: floorPatchG, floorPatchB: floorPatchB,
                floorPatchStrength: floorPatchStrength * 0.94,
                shaftR: shaftR, shaftG: shaftG, shaftB: shaftB,
                shaftStrength: shaftStrength * 0.92,
                showDustMotes: false,
                propTintR: propTintR, propTintG: propTintG, propTintB: propTintB,
                lampGlowStrength: lampGlowStrength,
                doorGlowStrength: doorGlowStrength
            )
        case .rain:
            let overcastTop = Self.blend(skyTop, hex("3B4B63"), 0.62 * s)
            let overcastMid = Self.blend(skyMid, hex("586C84"), 0.60 * s)
            let overcastBot = Self.blend(skyBottom, hex("788DA3"), 0.56 * s)
            return RoomTimeLighting(
                quarterSlot: quarterSlot,
                weather: w,
                skyTop: overcastTop,
                skyMid: overcastMid,
                skyBottom: overcastBot,
                sunAlpha: 0, sunV: sunV, sunZ: sunZ, sunColor: sunColor,
                moonAlpha: 0, moonV: moonV, moonZ: moonZ, starAlpha: 0,
                cloudAlpha: 0, cloudShiftV: cloudShiftV,
                rayReachU: min(rayReachU, 0.52), raySkewV: raySkewV * 0.5,
                floorPatchR: Self.lerp(floorPatchR, 0.68, 0.72 * s),
                floorPatchG: Self.lerp(floorPatchG, 0.80, 0.72 * s),
                floorPatchB: Self.lerp(floorPatchB, 0.96, 0.72 * s),
                floorPatchStrength: floorPatchStrength * (1.0 - 0.36 * s),
                shaftR: Self.lerp(shaftR, 0.70, 0.75 * s),
                shaftG: Self.lerp(shaftG, 0.82, 0.75 * s),
                shaftB: Self.lerp(shaftB, 0.98, 0.75 * s),
                shaftStrength: shaftStrength * (1.0 - 0.42 * s),
                showDustMotes: false,
                propTintR: propTintR * (1.0 - 0.10 * s),
                propTintG: propTintG * (1.0 - 0.06 * s),
                propTintB: min(1.0, propTintB * (1.0 + 0.04 * s)),
                lampGlowStrength: max(lampGlowStrength, 0.38 * s),
                doorGlowStrength: max(doorGlowStrength, 0.24 * s)
            )
        case .snow:
            let winterTop = Self.blend(skyTop, hex("5E7699"), 0.54 * s)
            let winterMid = Self.blend(skyMid, hex("9FB5CF"), 0.52 * s)
            let winterBot = Self.blend(skyBottom, hex("D5E2F0"), 0.50 * s)
            return RoomTimeLighting(
                quarterSlot: quarterSlot,
                weather: w,
                skyTop: winterTop,
                skyMid: winterMid,
                skyBottom: winterBot,
                sunAlpha: 0, sunV: sunV, sunZ: sunZ, sunColor: sunColor,
                moonAlpha: moonAlpha * 0.45, moonV: moonV, moonZ: moonZ, starAlpha: starAlpha * 0.3,
                cloudAlpha: 0, cloudShiftV: cloudShiftV,
                rayReachU: min(rayReachU, 0.54), raySkewV: raySkewV * 0.6,
                floorPatchR: Self.lerp(floorPatchR, 0.82, 0.70 * s),
                floorPatchG: Self.lerp(floorPatchG, 0.90, 0.70 * s),
                floorPatchB: Self.lerp(floorPatchB, 1.00, 0.70 * s),
                floorPatchStrength: floorPatchStrength * (1.0 - 0.24 * s),
                shaftR: Self.lerp(shaftR, 0.84, 0.75 * s),
                shaftG: Self.lerp(shaftG, 0.92, 0.75 * s),
                shaftB: Self.lerp(shaftB, 1.00, 0.75 * s),
                shaftStrength: shaftStrength * (1.0 - 0.30 * s),
                showDustMotes: false,
                propTintR: propTintR * (1.0 - 0.06 * s),
                propTintG: propTintG * (1.0 - 0.03 * s),
                propTintB: min(1.0, propTintB * (1.0 + 0.05 * s)),
                lampGlowStrength: max(lampGlowStrength, 0.46 * s),
                doorGlowStrength: max(doorGlowStrength, 0.30 * s)
            )
        }
    }

    static func current(isDark: Bool) -> RoomTimeLighting {
        let mgr = AppearanceManager.shared
        let now = Date()
        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let liveHour = Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60.0
        let activeMode = mgr.overrideAppearance ?? mgr.selection
        if activeMode == .custom {
            let h = mgr.effectiveCustomHour
            let w = WeatherState.resolve(mode: mgr.weather, hour: h, date: now)
            return forHour(h, weather: w)
        }
        let w = WeatherState.resolve(mode: mgr.weather, hour: liveHour, date: now)
        let base = isDark ? RoomTimeLighting.night : RoomTimeLighting.day
        return base.applying(weather: w)
    }
}

// MARK: - 独立透明像素 PNG 道具加载器（兼容 .app Bundle 与 SwiftPM CLI）

struct PixelSpriteBuffer {
    let width: Int
    let height: Int
    /// 紧凑 RGBA8888 字节数组（行序从上到下）
    let bytes: [UInt8]
}

enum PixelPropLibrary {
    private static var cache: [String: PixelSpriteBuffer] = [:]

    private static var sceneImages: [String: CGImage] = [:]

    static func sceneImage(named name: String) -> CGImage? {
        if let image = sceneImages[name] { return image }
        guard let url = resolveURL(for: name), let image = NSImage(contentsOf: url),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        sceneImages[name] = cg
        return cg
    }

    static func sprite(named name: String) -> PixelSpriteBuffer? {
        if let hit = cache[name] { return hit }
        guard let url = resolveURL(for: name),
              let image = NSImage(contentsOf: url),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        let w = cg.width
        let h = cg.height
        guard w > 0, h > 0 else { return nil }
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let ok = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(
                data: raw.baseAddress,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
            ) else { return false }
            ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.interpolationQuality = .none
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        let buf = PixelSpriteBuffer(width: w, height: h, bytes: bytes)
        cache[name] = buf
        return buf
    }

    static func resolveURL(for name: String) -> URL? {
        // 1. 打包后的 PawHerd.app/Contents/Resources/Props/<name>.png
        if let u = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Props") {
            return u
        }
        // Packaged applications only ship Props, never the SwiftPM resource bundle.
        if Bundle.main.bundleURL.pathExtension == "app" { return nil }
        // 2. SwiftPM 构建产物内的 Bundle.module（.build/release/PawHerd_PawHerd.bundle）
        if let u = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Resources/Props") {
            return u
        }
        if let u = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Props") {
            return u
        }
        return nil
    }
}

extension RoomLayout {
    func drawFurniture(isDark: Bool = false, project: (Double, Double, Double) -> (x: Double, y: Double),
                       paint: (FurnitureDefinition, PixelSpriteBuffer, Int, Int) -> Void) {
        // Preserve preset order within each layer, including overlapping presents.
        for item in items.sorted(by: { depth($0) < depth($1) }) {
            let nightVariant = theme == .christmas || item.asset == "winterLamp" || item.asset == "winterShelf"
            let name = isDark && nightVariant ? item.asset + "_night" : item.asset
            guard let definition = Self.definitions[item.asset],
                  let image = PixelPropLibrary.sprite(named: name) ?? PixelPropLibrary.sprite(named: item.asset) else { continue }
            let point = project(item.u, item.v, item.elevation)
            paint(definition, image, Int(point.x.rounded()), Int(point.y.rounded()))
        }
    }

    private func depth(_ item: PlacedFurniture) -> Int {
        Self.definitions[item.asset]?.layer.rawValue ?? 0
    }
}
