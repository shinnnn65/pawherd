import AppKit
import Foundation

enum DesktopAtmosphereSpriteKind: Int, Hashable, CaseIterable {
    case sunbeam, playPuddle
    case sunMoteSmall
    case sunMoteSparkle
    case firefly
    case rainFar
    case rainNear
    case rainSplash
    case rainPuddle
    case snowSmall
    case snowMid
    case snowLarge
    case windStreakShort
    case windStreakLong
    case leafGreen
    case leafGold
    case leafTumble
}

enum DesktopAtmosphereSpriteKey: Hashable {
    case fixed(DesktopAtmosphereSpriteKind)
    case snowBank(variant: Int, cols: Int, phaseOffset: Int, growthStep: Int, tiltPx: Int, leftTaper: Bool, rightTaper: Bool)
}

struct DesktopAtmosphereParticle: Equatable {
    let spriteKey: DesktopAtmosphereSpriteKey
    let origin: CGPoint
    let px: CGFloat
    let opacity: Float
    let isNight: Bool
}

/// Deterministic, stateless 16-bit pixel desktop weather atmosphere generator.
enum DesktopAtmosphere {
    struct AccumulationSpan: Equatable {
        let id: Int
        let startY: CGFloat
        let endY: CGFloat
        let range: ClosedRange<CGFloat>
        let isWindowTop: Bool
        let growthStep: Int
        let rainGrowthStep: Int
        let windGrowthStep: Int

        init(
            id: Int,
            startY: CGFloat,
            endY: CGFloat,
            range: ClosedRange<CGFloat>,
            isWindowTop: Bool,
            growthStep: Int,
            rainGrowthStep: Int? = nil,
            windGrowthStep: Int? = nil
        ) {
            self.id = id
            self.startY = startY
            self.endY = endY
            self.range = range
            self.isWindowTop = isWindowTop
            self.growthStep = growthStep
            self.rainGrowthStep = rainGrowthStep ?? growthStep
            self.windGrowthStep = windGrowthStep ?? growthStep
        }

        var minY: CGFloat { min(startY, endY) }

        func y(atFraction u: CGFloat) -> CGFloat {
            let clamped = max(0, min(1, u))
            return startY + (endY - startY) * clamped
        }
    }

    struct WindowOccluder: Equatable {
        let bounds: CGRect
        let fullRect: CGRect
        let tilt: StageManagerTilt?

        func intersects(_ target: CGRect) -> Bool {
            guard bounds.intersects(target) else { return false }
            guard let tilt else { return true }
            let cx = max(fullRect.minX, min(fullRect.maxX, target.midX))
            let top = tilt.topY(atX: cx, in: fullRect)
            let bot = tilt.bottomY(atX: cx, in: fullRect)
            return target.maxY >= bot && target.minY <= top
        }
    }

    static let defaultPixelSize: CGFloat = 2.0
    static let snowBankMaxHeightCols = 7
    static let snowGrowthSteps = 16

    static func quantizedGrowthStep(_ progress: CGFloat) -> Int {
        let clamped = max(0.05, min(1.0, progress))
        return max(1, min(snowGrowthSteps, Int((clamped * CGFloat(snowGrowthSteps)).rounded())))
    }

    static func spriteRows(for key: DesktopAtmosphereSpriteKey) -> [String] {
        switch key {
        case .fixed(let kind):
            return spriteRows(for: kind)
        case let .snowBank(variant, cols, phaseOffset, growthStep, tiltPx, leftTaper, rightTaper):
            return snowBankRows(
                variant: variant,
                cols: cols,
                phaseOffset: phaseOffset,
                growthStep: growthStep,
                tiltPx: tiltPx,
                leftTaper: leftTaper,
                rightTaper: rightTaper
            )
        }
    }

    static func spritePalette(for key: DesktopAtmosphereSpriteKey, isNight: Bool) -> [Character: NSColor] {
        switch key {
        case .fixed(let kind):
            return spritePalette(for: kind, isNight: isNight)
        case .snowBank:
            return isNight
                ? ["H": hex("FFFFFF"), "W": hex("E6EFFC"), "s": hex("9BB5DA")]
                : ["H": hex("FFFFFF"), "W": hex("ECF3FC"), "s": hex("A9C0DF")]
        }
    }

    static func spriteSize(for key: DesktopAtmosphereSpriteKey, px: CGFloat = defaultPixelSize) -> CGSize {
        switch key {
        case .fixed(let kind):
            return spriteSize(for: kind, px: px)
        case let .snowBank(_, cols, _, _, tiltPx, _, _):
            let rowsCount = snowBankMaxHeightCols + abs(tiltPx)
            return CGSize(width: CGFloat(max(4, cols)) * px, height: CGFloat(rowsCount) * px)
        }
    }

    static func spriteRows(for kind: DesktopAtmosphereSpriteKind) -> [String] {
        switch kind {
        case .sunbeam:
            return sunbeamRows
        case .playPuddle:
            return ["...RRRRLLLLLLRRRR....", ".rRRRRRRRRRRRRRRRRRr."]
        case .sunMoteSmall:
            return [
                "GL",
                "SS",
            ]
        case .sunMoteSparkle:
            return [
                ".S.",
                "SLG",
                ".S.",
            ]
        case .firefly:
            return [
                ".S.",
                "GLG",
                ".S.",
            ]
        case .rainFar:
            return [
                "..L",
                ".R.",
                ".R.",
                "r..",
                "r..",
            ]
        case .rainNear:
            return [
                "...L",
                "..RL",
                "..R.",
                ".R..",
                ".R..",
                "r...",
                "r...",
            ]
        case .rainSplash:
            return [
                "L...L",
                ".R.R.",
                ".rRr.",
            ]
        case .rainPuddle:
            return [
                "..LLLLLL..",
                ".rRRRRRRr.",
            ]
        case .snowSmall:
            return [
                "W.",
                "sW",
            ]
        case .snowMid:
            return [
                ".s.",
                "sWs",
                ".s.",
            ]
        case .snowLarge:
            return [
                "..s..",
                ".sWs.",
                "sWWWs",
                ".sWs.",
                "..s..",
            ]
        case .windStreakShort:
            return [
                "....SSSS....",
                ".SSWWWWWWSS.",
                "sss......sss",
            ]
        case .windStreakLong:
            return [
                "......SSSSSS......",
                "..SSWWWWWWWWWWSS..",
                "sss............sss",
            ]
        case .leafGreen:
            return [
                ".LL.",
                "GBBS",
                ".SS.",
            ]
        case .leafGold:
            return [
                ".LL.",
                "GBBS",
                ".SS.",
            ]
        case .leafTumble:
            return [
                ".L.",
                "LBS",
                "BS.",
                ".S.",
            ]
        }
    }

    static func spritePalette(for kind: DesktopAtmosphereSpriteKind, isNight: Bool) -> [Character: NSColor] {
        switch kind {
        case .sunbeam:
            return ["G": hex("FFCD68")]
        case .sunMoteSmall, .sunMoteSparkle:
            return isNight
                ? ["L": hex("FFFDF2"), "G": hex("FDE68A"), "S": hex("93C5FD")]
                : ["L": hex("FFFDF2"), "G": hex("FCD34D"), "S": hex("F59E0B")]
        case .firefly:
            return isNight
                ? ["L": hex("FEF9C3"), "G": hex("FACC15"), "S": hex("D97706")]
                : ["L": hex("FEF9C3"), "G": hex("FDE047"), "S": hex("CA8A04")]
        case .rainFar, .rainNear, .rainSplash, .rainPuddle, .playPuddle:
            return isNight
                ? ["L": hex("E0F2FE"), "R": hex("93C5FD"), "r": hex("60A5FA")]
                : ["L": hex("FFFFFF"), "R": hex("7DD3FC"), "r": hex("38BDF8")]
        case .snowSmall, .snowMid, .snowLarge:
            return isNight
                ? ["W": hex("F0F7FF"), "s": hex("93C5FD")]
                : ["W": hex("FFFFFF"), "s": hex("BAE6FD")]
        case .windStreakShort, .windStreakLong:
            return isNight
                ? ["W": hex("E2E8F0"), "S": hex("94A3B8"), "s": hex("64748B")]
                : ["W": hex("FFFFFF"), "S": hex("E0F2FE"), "s": hex("93C5FD")]
        case .leafGreen:
            return isNight
                ? ["L": hex("86EFAC"), "G": hex("4ADE80"), "B": hex("22C55E"), "S": hex("15803D")]
                : ["L": hex("BBF7D0"), "G": hex("4ADE80"), "B": hex("22C55E"), "S": hex("16A34A")]
        case .leafGold, .leafTumble:
            return isNight
                ? ["L": hex("FDE68A"), "G": hex("FBBF24"), "B": hex("F59E0B"), "S": hex("B45309")]
                : ["L": hex("FEF08A"), "G": hex("FACC15"), "B": hex("F59E0B"), "S": hex("D97706")]
        }
    }

    static func spriteSize(for kind: DesktopAtmosphereSpriteKind, px: CGFloat = defaultPixelSize) -> CGSize {
        let rows = spriteRows(for: kind)
        let cols = rows.map(\.count).max() ?? 0
        return CGSize(width: CGFloat(cols) * px, height: CGFloat(rows.count) * px)
    }

    /// Aperiodic multi-scale snow profile combining macro drifts, medium random value-noise mounds,
    /// and per-column micro jagged snow grain so wide spans never show uniform repeating bumps.
    static func snowProfile(globalX gx: Int, variant: Int) -> Double {
        let v = Double(variant)
        let p1 = Double((variant &* 19 + 3) % 13) * 0.48
        let p2 = Double((variant &* 31 + 7) % 17) * 0.37
        let p3 = Double((variant &* 43 + 11) % 19) * 0.33
        let x = Double(gx)

        let macro = 0.50
            + 0.22 * sin(x * 0.043 + p1)
            + 0.16 * sin(x * 0.079 + p2)
            + 0.12 * cos(x * 0.131 + p3)

        let cellSize = 9
        let cell = gx >= 0 ? (gx / cellSize) : ((gx - cellSize + 1) / cellSize)
        let frac = Double(gx - cell * cellSize) / Double(cellSize)
        let smooth = frac * frac * (3.0 - 2.0 * frac)
        let saltBase = UInt64(811 + Int(v) * 37)
        let n0 = unit(index: cell, salt: saltBase)
        let n1 = unit(index: cell + 1, salt: saltBase)
        let mound = n0 + (n1 - n0) * smooth

        let micro = (unit(index: gx, salt: UInt64(977 + Int(v) * 53)) - 0.5) * 0.26
        return max(0.0, min(1.0, 0.48 * macro + 0.40 * mound + 0.12 + micro))
    }

    static func snowBankRows(
        variant: Int,
        cols: Int,
        phaseOffset: Int,
        growthStep: Int,
        tiltPx: Int = 0,
        leftTaper: Bool,
        rightTaper: Bool
    ) -> [String] {
        let safeCols = max(4, cols)
        let clampedTilt = max(-24, min(24, tiltPx))
        let gridH = snowBankMaxHeightCols + abs(clampedTilt)
        var grid = Array(repeating: Array(repeating: Character("."), count: safeCols), count: gridH)

        let growth = Double(max(1, min(snowGrowthSteps, growthStep))) / Double(snowGrowthSteps)
        let threshold = (1.0 - growth) * 3.8
        let scale = 0.42 + 0.58 * growth
        let taperCols = min(10.0, Double(safeCols) * 0.28)

        for c in 0..<safeCols {
            let gx = phaseOffset + c
            let profile = snowProfile(globalX: gx, variant: variant)
            let potential = 1.7 + profile * 5.4
            var h = max(0.0, (potential - threshold) * scale)

            if leftTaper && Double(c) < taperCols {
                h *= sqrt((Double(c) + 0.65) / max(1.0, taperCols))
            }
            if rightTaper && Double(safeCols - 1 - c) < taperCols {
                h *= sqrt((Double(safeCols - 1 - c) + 0.65) / max(1.0, taperCols))
            }

            let colH = max(0, min(snowBankMaxHeightCols, Int(h.rounded())))
            guard colH > 0 else { continue }

            let u = safeCols > 1 ? Double(c) / Double(safeCols - 1) : 0.0
            let offsetFromBottomPx: Int
            if clampedTilt >= 0 {
                offsetFromBottomPx = Int((Double(clampedTilt) * u).rounded())
            } else {
                offsetFromBottomPx = Int((Double(-clampedTilt) * (1.0 - u)).rounded())
            }
            let baseRow = max(0, min(gridH - 1, gridH - 1 - offsetFromBottomPx))
            let topRow = max(0, baseRow - colH + 1)

            for r in topRow...baseRow {
                if r == topRow {
                    grid[r][c] = colH == 1 ? "s" : "H"
                } else if r == baseRow || (colH >= 5 && r == baseRow - 1) {
                    grid[r][c] = "s"
                } else {
                    grid[r][c] = "W"
                }
            }
        }
        return grid.map { String($0) }
    }

    static func fillParticles(
        into buffer: inout [DesktopAtmosphereParticle],
        env: PetWorld.CabinEnvironment,
        time: Double,
        screen: CGRect,
        accumulationSpans: [AccumulationSpan],
        occludingRects: [WindowOccluder]
    ) {
        buffer.removeAll(keepingCapacity: true)
        guard env.hasVisibleAtmosphere, screen.width >= 40, screen.height >= 40 else { return }

        let px = defaultPixelSize
        let areaScale = max(0.55, min(1.5, Double((screen.width * screen.height) / (1440.0 * 900.0))))
        let intensity = max(0.35, min(1.0, Double(env.intensity)))
        let activeOcclusion = env.coversWindows ? [] : occludingRects

        for span in accumulationSpans where env.snowProgress > 0 {
            appendSnowBank(
                into: &buffer,
                span: span,
                px: px,
                alpha: 0.90 * accumulationFadeOpacity(env.snowProgress),
                isNight: env.isNight
            )
        }
        for span in accumulationSpans where env.rainProgress > 0 {
            appendRainPuddles(
                into: &buffer,
                span: span,
                growthStep: span.rainGrowthStep,
                px: px,
                time: time,
                fadeOpacity: accumulationFadeOpacity(env.rainProgress),
                isRaining: env.weather == .rain,
                isNight: env.isNight
            )
        }
        for span in accumulationSpans where env.windProgress > 0 {
            appendLeafLitter(
                into: &buffer,
                span: span,
                growthStep: span.windGrowthStep,
                px: px,
                time: time,
                fadeOpacity: accumulationFadeOpacity(env.windProgress),
                isWindy: env.weather == .wind,
                isNight: env.isNight
            )
        }

        if let outgoingWeather = env.outgoingWeather,
           env.outgoingWeatherOpacity > 0.001 {
            var outgoingEnv = env
            outgoingEnv.weather = outgoingWeather
            outgoingEnv.desktopAtmosphereEnabled = true
            outgoingEnv.snowProgress = 0
            outgoingEnv.rainProgress = 0
            outgoingEnv.windProgress = 0
            outgoingEnv.weatherOpacity = 1
            outgoingEnv.outgoingWeather = nil
            outgoingEnv.outgoingWeatherOpacity = 0

            var outgoingParticles: [DesktopAtmosphereParticle] = []
            fillParticles(
                into: &outgoingParticles,
                env: outgoingEnv,
                time: time,
                screen: screen,
                accumulationSpans: accumulationSpans,
                occludingRects: occludingRects
            )
            let opacity = Float(env.outgoingWeatherOpacity)
            buffer.append(contentsOf: outgoingParticles.map {
                DesktopAtmosphereParticle(
                    spriteKey: $0.spriteKey,
                    origin: $0.origin,
                    px: $0.px,
                    opacity: $0.opacity * opacity,
                    isNight: $0.isNight
                )
            })
        }

        let currentWeatherStart = buffer.count
        if env.desktopAtmosphereEnabled, env.weatherOpacity > 0.001 {
        switch env.weather {
        case .sunny:
            let count = max(8, min(14, Int((11.0 * areaScale * (0.7 + 0.3 * intensity)).rounded())))
            for i in 0..<count {
                let u0 = unit(index: i, salt: 11)
                let u1 = unit(index: i, salt: 23)
                let u2 = unit(index: i, salt: 37)
                let u3 = unit(index: i, salt: 53)
                let u4 = unit(index: i, salt: 71)

                let kind: DesktopAtmosphereSpriteKind
                if env.isNight {
                    kind = u4 < 0.75 ? .firefly : .sunMoteSparkle
                } else {
                    kind = u4 < 0.70 ? .sunMoteSmall : .sunMoteSparkle
                }
                let size = spriteSize(for: kind, px: px)

                let baseX = screen.minX + CGFloat(u0) * max(1, screen.width - size.width)
                let minBandY = screen.minY + screen.height * (env.isNight ? 0.14 : 0.28)
                let bandH = max(1, screen.maxY - minBandY - size.height)
                let baseY = minBandY + CGFloat(u1) * bandH

                let driftX = env.isNight
                    ? sin(time * (0.45 + 0.35 * u2) + u3 * 6.28) * (16 + 18 * u0)
                    : (time * (4.0 + 5.0 * u2)).truncatingRemainder(dividingBy: Double(screen.width + 24))
                let rawX = env.isNight
                    ? baseX + CGFloat(driftX)
                    : wrap(Double(baseX) + driftX, min: Double(screen.minX - size.width), span: Double(screen.width + size.width + 24))

                let driftY = env.isNight
                    ? cos(time * (0.55 + 0.40 * u3) + u2 * 6.28) * (10 + 14 * u1)
                    : sin(time * (0.65 + 0.35 * u3) + u2 * 6.28) * 10
                let rawY = max(screen.minY + 4, min(screen.maxY - size.height - 4, baseY + CGFloat(driftY)))

                let pulse = 0.5 + 0.5 * sin(time * (1.1 + 1.2 * u2) + u4 * 6.28)
                let rawAlpha = env.isNight
                    ? (0.20 + 0.60 * pulse) * intensity
                    : (0.22 + 0.40 * pulse) * intensity

                appendFloatingParticle(
                    into: &buffer,
                    kind: kind,
                    rawOrigin: CGPoint(x: rawX, y: rawY),
                    px: px,
                    rawAlpha: rawAlpha,
                    isNight: env.isNight,
                    occludingRects: activeOcclusion
                )
            }

        case .rain:
            if !accumulationSpans.isEmpty {
                let splashCount = min(7, max(4, accumulationSpans.count + 2))
                for i in 0..<splashCount {
                    let target = accumulationSpans[i % accumulationSpans.count]
                    let cycle = 1.45 + 0.5 * unit(index: i, salt: 211)
                    let localT = (time + unit(index: i, salt: 227) * cycle).truncatingRemainder(dividingBy: cycle)
                    let life = 0.24
                    guard localT >= 0, localT < life else { continue }
                    let bucket = Int(floor((time + unit(index: i, salt: 227) * cycle) / cycle))
                    let posU = CGFloat(unit(index: i &* 31 &+ bucket, salt: 241))
                    let fullSpanW = max(12, target.range.upperBound - target.range.lowerBound)
                    let usableW = max(12, fullSpanW - 24)
                    let sx = target.range.lowerBound + 12 + posU * usableW
                    let u = max(0, min(1, (sx - target.range.lowerBound) / fullSpanW))
                    let targetY = target.y(atFraction: u)
                    let sy = target.isWindowTop ? targetY : (targetY + 1)
                    let progress = localT / life
                    let rawAlpha = (1.0 - progress) * 0.80 * intensity
                    appendAccumulationParticle(
                        into: &buffer,
                        spriteKey: .fixed(.rainSplash),
                        rawOrigin: CGPoint(x: sx, y: sy),
                        px: px,
                        rawAlpha: rawAlpha,
                        isNight: env.isNight
                    )
                }
            }

            let count = max(16, min(34, Int((28.0 * areaScale * (0.5 + 0.5 * intensity)).rounded())))
            let wrapW = Double(screen.width + 48)
            let wrapH = Double(screen.height + 40)

            for i in 0..<count {
                let u0 = unit(index: i, salt: 101)
                let u1 = unit(index: i, salt: 131)
                let u2 = unit(index: i, salt: 157)
                let u3 = unit(index: i, salt: 193)

                let isNear = u3 >= 0.60
                let kind: DesktopAtmosphereSpriteKind = isNear ? .rainNear : .rainFar
                let vx = isNear ? -(110.0 + 20.0 * u2) : -(92.0 + 16.0 * u2)
                let vy = isNear ? -(325.0 + 55.0 * u2) : -(265.0 + 45.0 * u2)

                let startX = Double(screen.minX - 24) + u0 * wrapW
                let startY = Double(screen.minY - 20) + u1 * wrapH
                let x = wrap(startX + time * vx, min: Double(screen.minX - 24), span: wrapW)
                let y = wrap(startY + time * vy, min: Double(screen.minY - 20), span: wrapH)

                let rawAlpha = (isNear ? (0.62 + 0.20 * u2) : (0.35 + 0.17 * u2)) * intensity
                appendFloatingParticle(
                    into: &buffer,
                    kind: kind,
                    rawOrigin: CGPoint(x: x, y: y),
                    px: px,
                    rawAlpha: rawAlpha,
                    isNight: env.isNight,
                    occludingRects: activeOcclusion
                )
            }

        case .snow:
            let count = max(16, min(34, Int((28.0 * areaScale * (0.5 + 0.5 * intensity)).rounded())))
            let wrapW = Double(screen.width + 48)
            let wrapH = Double(screen.height + 32)
            for i in 0..<count {
                let u0 = unit(index: i, salt: 307)
                let u1 = unit(index: i, salt: 331)
                let u2 = unit(index: i, salt: 353)
                let u3 = unit(index: i, salt: 389)

                let kind: DesktopAtmosphereSpriteKind
                if u3 < 0.45 {
                    kind = .snowSmall
                } else if u3 < 0.80 {
                    kind = .snowMid
                } else {
                    kind = .snowLarge
                }

                let vy = -(26.0 + 30.0 * u2)
                let vx = 6.0 + 8.0 * u3
                let amp = 10.0 + 14.0 * u2
                let freq = 0.6 + 0.7 * u3
                let phase = u0 * 6.28

                let baseX = Double(screen.minX - 24) + u0 * wrapW + sin(time * freq + phase) * amp
                let baseY = Double(screen.minY - 16) + u1 * wrapH
                let x = wrap(baseX + time * vx, min: Double(screen.minX - 24), span: wrapW)
                let y = wrap(baseY + time * vy, min: Double(screen.minY - 16), span: wrapH)

                let baseAlpha = kind == .snowSmall ? 0.60 : (kind == .snowMid ? 0.78 : 0.90)
                let nightBoost = env.isNight ? 0.05 : 0.0
                let rawAlpha = min(0.95, baseAlpha + nightBoost) * intensity
                appendFloatingParticle(
                    into: &buffer,
                    kind: kind,
                    rawOrigin: CGPoint(x: x, y: y),
                    px: px,
                    rawAlpha: rawAlpha,
                    isNight: env.isNight,
                    occludingRects: activeOcclusion
                )
            }

        case .wind:
            let streakCount = max(4, min(6, Int((5.0 * areaScale * (0.6 + 0.4 * intensity)).rounded())))
            for i in 0..<streakCount {
                let u0 = unit(index: i, salt: 401)
                let u1 = unit(index: i, salt: 431)
                let u2 = unit(index: i, salt: 461)
                let kind: DesktopAtmosphereSpriteKind = u2 < 0.55 ? .windStreakShort : .windStreakLong
                let size = spriteSize(for: kind, px: px)
                let spanW = Double(screen.width + size.width + 64)
                let vx = 210.0 + 100.0 * u2
                let progress = ((time * vx / spanW) + u0).truncatingRemainder(dividingBy: 1.0)
                let normalized = progress < 0 ? progress + 1.0 : progress
                let x = Double(screen.minX - size.width - 32) + normalized * spanW
                let y = Double(screen.minY + 48) + u1 * max(1, Double(screen.height - 96))
                    + sin(time * 1.4 + u0 * 6.28) * 6.0
                let fade = sin(normalized * .pi)
                let rawAlpha = fade * 0.50 * intensity
                appendFloatingParticle(
                    into: &buffer,
                    kind: kind,
                    rawOrigin: CGPoint(x: x, y: y),
                    px: px,
                    rawAlpha: rawAlpha,
                    isNight: env.isNight,
                    occludingRects: activeOcclusion
                )
            }

            let leafCount = max(8, min(14, Int((11.0 * areaScale * (0.55 + 0.45 * intensity)).rounded())))
            let wrapW = Double(screen.width + 60)
            let wrapH = Double(screen.height + 40)
            for i in 0..<leafCount {
                let u0 = unit(index: i, salt: 503)
                let u1 = unit(index: i, salt: 523)
                let u2 = unit(index: i, salt: 547)
                let u3 = unit(index: i, salt: 577)

                let tumblePhase = Int(floor((time + u3 * 2.0) / 0.35)) % 2
                let kind: DesktopAtmosphereSpriteKind
                if tumblePhase == 1 && u2 > 0.45 {
                    kind = .leafTumble
                } else {
                    kind = u3 < 0.52 ? .leafGreen : .leafGold
                }

                let vx = 95.0 + 70.0 * u2
                let vy = -(12.0 + 14.0 * u3)
                let freq = 1.6 + 1.1 * u2
                let waveY = sin(time * freq + u0 * 6.28) * 20.0
                let x = wrap(Double(screen.minX - 30) + u0 * wrapW + time * vx,
                             min: Double(screen.minX - 30), span: wrapW)
                let y = wrap(Double(screen.minY - 20) + u1 * wrapH + time * vy + waveY,
                             min: Double(screen.minY - 20), span: wrapH)

                let rawAlpha = (0.74 + 0.18 * u3) * intensity
                appendFloatingParticle(
                    into: &buffer,
                    kind: kind,
                    rawOrigin: CGPoint(x: x, y: y),
                    px: px,
                    rawAlpha: rawAlpha,
                    isNight: env.isNight,
                    occludingRects: activeOcclusion
                )
            }
        }
        }

        if env.weatherOpacity < 0.999 {
            let opacity = Float(max(0, min(1, env.weatherOpacity)))
            for index in currentWeatherStart..<buffer.count {
                let particle = buffer[index]
                buffer[index] = DesktopAtmosphereParticle(
                    spriteKey: particle.spriteKey,
                    origin: particle.origin,
                    px: particle.px,
                    opacity: particle.opacity * opacity,
                    isNight: particle.isNight
                )
            }
        }
    }

    private static func accumulationFadeOpacity(_ progress: CGFloat) -> Double {
        let fade = max(0, min(1, Double(progress) / 0.16))
        return fade * fade * (3 - 2 * fade)
    }

    private static func appendRainPuddles(
        into buffer: inout [DesktopAtmosphereParticle],
        span: AccumulationSpan,
        growthStep: Int,
        px: CGFloat,
        time: Double,
        fadeOpacity: Double,
        isRaining: Bool,
        isNight: Bool
    ) {
        let spanWidth = span.range.upperBound - span.range.lowerBound
        let puddleSize = spriteSize(for: .rainPuddle, px: px)
        guard spanWidth >= puddleSize.width + 32 else { return }

        let maxPuddles = max(1, min(6, Int(spanWidth / 260)))
        let step = max(1, min(snowGrowthSteps, growthStep))
        let visiblePuddles = max(1, (maxPuddles * step + snowGrowthSteps - 1) / snowGrowthSteps)
        let progress = Double(step) / Double(snowGrowthSteps)

        for index in 0..<visiblePuddles {
            let slotWidth = spanWidth / CGFloat(maxPuddles)
            let jitter = CGFloat(unit(index: span.id &* 31 &+ index, salt: 719) - 0.5) * slotWidth * 0.14
            let centerX = span.range.lowerBound + (CGFloat(index) + 0.5) * slotWidth + jitter
            let fraction = max(0, min(1, (centerX - span.range.lowerBound) / spanWidth))
            let spanY = span.y(atFraction: fraction)
            let shimmer = isRaining ? 0.04 * (0.5 + 0.5 * sin(time * 2.4 + Double(span.id &* 3 &+ index))) : 0

            appendAccumulationParticle(
                into: &buffer,
                spriteKey: .fixed(.rainPuddle),
                rawOrigin: CGPoint(
                    x: centerX - puddleSize.width / 2,
                    y: span.isWindowTop ? spanY - 1 : spanY
                ),
                px: px,
                rawAlpha: (0.38 + 0.16 * progress + shimmer) * fadeOpacity,
                isNight: isNight
            )
        }
    }

    private static func appendLeafLitter(
        into buffer: inout [DesktopAtmosphereParticle],
        span: AccumulationSpan,
        growthStep: Int,
        px: CGFloat,
        time: Double,
        fadeOpacity: Double,
        isWindy: Bool,
        isNight: Bool
    ) {
        let spanWidth = span.range.upperBound - span.range.lowerBound
        guard spanWidth >= 72 else { return }

        let maxLeaves = max(2, min(7, Int(spanWidth / 140)))
        let step = max(1, min(snowGrowthSteps, growthStep))
        let visibleLeaves = max(1, (maxLeaves * step + snowGrowthSteps - 1) / snowGrowthSteps)
        let clusterWidth = CGFloat(min(3, maxLeaves)) * px * 2
        let clusterStartX = span.range.upperBound - clusterWidth - 6

        for index in 0..<visibleLeaves {
            let column = index % 3
            let row = index / 3
            let kind: DesktopAtmosphereSpriteKind = index.isMultiple(of: 2) ? .leafGold : .leafGreen
            let fraction = max(0, min(1, (span.range.upperBound - 8 - CGFloat(column) * px * 2 - span.range.lowerBound) / spanWidth))
            let spanY = span.y(atFraction: fraction)
            let swayX = isWindy ? CGFloat(sin(time * 2.2 + Double(span.id + index)) * 1.5) : 0
            let x = clusterStartX + CGFloat(column) * px * 2 + swayX
            let y = spanY + CGFloat(row) * px

            appendAccumulationParticle(
                into: &buffer,
                spriteKey: .fixed(kind),
                rawOrigin: CGPoint(x: x, y: span.isWindowTop ? y - 1 : y),
                px: px,
                rawAlpha: 0.86 * fadeOpacity,
                isNight: isNight
            )
        }
    }

    private static func appendSnowBank(
        into buffer: inout [DesktopAtmosphereParticle],
        span: AccumulationSpan,
        px: CGFloat,
        alpha: Double,
        isNight: Bool
    ) {
        let spanWidth = span.range.upperBound - span.range.lowerBound
        let rawCols = Int((spanWidth / px).rounded())
        guard rawCols >= 12 else { return }

        let totalCols = max(12, (rawCols / 4) * 4)
        let variant = abs(span.id) % 8
        let growthStep = max(1, min(snowGrowthSteps, span.growthStep))
        let tiltPx = max(-24, min(24, Int(((span.endY - span.startY) / px).rounded())))
        var cursorX = span.range.lowerBound + (spanWidth - CGFloat(totalCols) * px) / 2

        if tiltPx != 0 || totalCols <= 128 {
            let singleCols = min(160, totalCols)
            let baseY = span.minY - (span.isWindowTop ? 2 : 0)
            appendAccumulationParticle(
                into: &buffer,
                spriteKey: .snowBank(
                    variant: variant,
                    cols: singleCols,
                    phaseOffset: 0,
                    growthStep: growthStep,
                    tiltPx: tiltPx,
                    leftTaper: true,
                    rightTaper: true
                ),
                rawOrigin: CGPoint(x: cursorX, y: baseY),
                px: px,
                rawAlpha: alpha,
                isNight: isNight
            )
            return
        }

        // Split wide horizontal spans into aperiodic sequential chunks so mounds never repeat uniformly.
        let baseY = span.minY - (span.isWindowTop ? 2 : 0)
        var offset = 0
        while offset < totalCols {
            let remaining = totalCols - offset
            let chunkCols = remaining > 96 ? 64 : remaining
            let isFirst = (offset == 0)
            let isLast = (offset + chunkCols >= totalCols)
            appendAccumulationParticle(
                into: &buffer,
                spriteKey: .snowBank(
                    variant: variant,
                    cols: chunkCols,
                    phaseOffset: offset % 1024,
                    growthStep: growthStep,
                    tiltPx: 0,
                    leftTaper: isFirst,
                    rightTaper: isLast
                ),
                rawOrigin: CGPoint(x: cursorX, y: baseY),
                px: px,
                rawAlpha: alpha,
                isNight: isNight
            )
            cursorX += CGFloat(chunkCols) * px
            offset += chunkCols
        }
    }

    private static func appendAccumulationParticle(
        into buffer: inout [DesktopAtmosphereParticle],
        spriteKey: DesktopAtmosphereSpriteKey,
        rawOrigin: CGPoint,
        px: CGFloat,
        rawAlpha: Double,
        isNight: Bool
    ) {
        let clampedAlpha = max(0.0, min(1.0, rawAlpha))
        let quantizedAlpha = Float((clampedAlpha * 32.0).rounded() / 32.0)
        guard quantizedAlpha > 0.02 else { return }
        buffer.append(DesktopAtmosphereParticle(
            spriteKey: spriteKey,
            origin: CGPoint(x: rawOrigin.x.rounded(), y: rawOrigin.y.rounded()),
            px: px,
            opacity: quantizedAlpha,
            isNight: isNight
        ))
    }

    private static func appendFloatingParticle(
        into buffer: inout [DesktopAtmosphereParticle],
        kind: DesktopAtmosphereSpriteKind,
        rawOrigin: CGPoint,
        px: CGFloat,
        rawAlpha: Double,
        isNight: Bool,
        occludingRects: [WindowOccluder]
    ) {
        let snappedOrigin = CGPoint(x: rawOrigin.x.rounded(), y: rawOrigin.y.rounded())
        if !occludingRects.isEmpty {
            let sz = spriteSize(for: kind, px: px)
            let rect = CGRect(origin: snappedOrigin, size: sz)
            if occludingRects.contains(where: { $0.intersects(rect) }) {
                return
            }
        }
        let clampedAlpha = max(0.0, min(1.0, rawAlpha))
        let quantizedAlpha = Float((clampedAlpha * 32.0).rounded() / 32.0)
        guard quantizedAlpha > 0.02 else { return }
        buffer.append(DesktopAtmosphereParticle(
            spriteKey: .fixed(kind),
            origin: snappedOrigin,
            px: px,
            opacity: quantizedAlpha,
            isNight: isNight
        ))
    }

    private static func wrap(_ value: Double, min minVal: Double, span: Double) -> Double {
        guard span > 0 else { return minVal }
        let mod = (value - minVal).truncatingRemainder(dividingBy: span)
        return minVal + (mod < 0 ? mod + span : mod)
    }

    private static func unit(index: Int, salt: UInt64) -> Double {
        var z = UInt64(bitPattern: Int64(index)) &* 0x9E37_79B9_7F4A_7C15 &+ salt &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z = z ^ (z >> 31)
        return Double(z >> 11) / Double(1 << 53)
    }
}


extension DesktopAtmosphere {
    private static let sunbeamRows = (0..<36).map { row in
        let offset = row / 2
        return String(repeating: ".", count: 18 - offset) + String(repeating: "G", count: 30)
            + String(repeating: ".", count: offset)
    }

    static func appendPlay(_ play: WeatherPlay, for p: Pet, into buffer: inout [DesktopAtmosphereParticle]) {
        let t = play.elapsed
        let direction = play.direction
        func add(_ kind: DesktopAtmosphereSpriteKind, _ x: CGFloat, _ y: CGFloat,
                 px: CGFloat = 2.5, opacity: CGFloat = 1) {
            let size = spriteSize(for: kind, px: px)
            let origin = CGPoint(x: x - size.width / 2, y: y - size.height / 2)
            buffer.append(DesktopAtmosphereParticle(spriteKey: .fixed(kind), origin: origin,
                                                     px: px, opacity: Float(opacity), isNight: false))
        }
        switch play.weather {
        case .rain:
            if play.phase != .landed {
                add(.playPuddle, play.targetX, play.floorY + 3, px: 3)
            } else {
                let u = (t - 1.04) / 0.65
                guard u < 1 else { return }
                for side: CGFloat in [-1, 1] {
                    let base = play.targetX + side * (p.w / 2 + 4)
                    add(.rainSplash, base + side * 78 * u, play.floorY + 5 + 140 * u * (1 - u), opacity: 1 - u)
                    add(.rainSplash, base + side * 96 * u, play.floorY + 5 + 72 * u * (1 - u), opacity: 1 - u)
                    add(.rainPuddle, play.targetX + side * 45 * u, play.floorY + 2, opacity: 1 - u)
                }
            }
        case .wind:
            let run = min(1, max(0, t - 0.48))
            let lift = min(1, max(0, (t - 1.48) / 0.88))
            let reach = p.w / 2 + 14 * p.px * p.def.sprite.pixelDensity
            let offset = -60 + (94 + reach) * min(1, t / 0.48) - 34 * run + 90 * lift
            let y = play.floorY + p.h * 0.52 + 8 * sin(t * 6) + 67 * lift
            if lift < 1 {
                add(Int(t * 8).isMultiple(of: 2) ? .leafGold : .leafTumble, p.cx + direction * offset, y, px: 4)
            }
            if play.phase == .flying {
                add(.windStreakLong, p.cx - direction * (p.w / 2 + 28), p.y + 12)
                add(.windStreakShort, p.cx - direction * (p.w / 2 + 18), p.cy)
            }
        case .sunny:
            let glow = min(1, t / 0.8, (4.4 - t) / 0.5)
            add(.sunbeam, p.cx + 36, p.y + 72, px: 4, opacity: 0.12 * glow)
            for i in 0..<6 {
                let u = (t * 0.48 + Double(i) / 6).truncatingRemainder(dividingBy: 1)
                let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
                let x = p.cx + side * (p.w / 2 + 9 + 14 * sin(u * .pi))
                add(.sunMoteSparkle, x, p.y + 8 + u * (p.h + 20), opacity: sin(u * .pi))
            }
        case .snow:
            break
        }
    }
}
