import AppKit
import Foundation

/// 头部配件基因（全部采用不遮挡五官的超大轮廓剪影，兼容眨眼与胖瘦三态）
enum HeadgearGene: String, Codable, CaseIterable {
    case none
    case goggles      // 冲浪探险家护目镜帽
    case headset      // 社交话痨短麦耳麦
    case beret        // 像素艺术家斜戴红贝雷帽
    case headphones   // 佛系乐手霓虹大耳机
    case coffeeCup    // 头顶热咖啡杯
    case mortarboard  // 效率学霸学士帽
    case antenna      // 摸鱼管家信号天线
    case crown        // 闪光/稀有宝石皇冠
}

/// 五官表情基因（低重心呆萌五官，E 全部落在素体底色上，深色素体自动反白）
enum FaceGene: String, Codable, CaseIterable {
    case dotEyes      // 经典圆润豆豆眼 + 微笑
    case sparkle      // 闪亮元气眼 + 开心小嘴
    case cheerful     // 开心眯眯笑
    case sleepy       // 佛系闭眼猫嘴 (u w u)
    case focused      // 专注微挑眉 + 额角汗滴
    case shyBlush     // 害羞 (> <) 大红晕
}

/// 独立悬浮身份徽章基因（脱离 42×48 素体单独图层绘制，走路/爬墙/胖瘦缩放永不截断变形）
enum BadgeGene: String, Codable, CaseIterable {
    case none
    case globe        // 地球仪（浏览器/冲浪）
    case chatBubble   // 双聊天气泡（社交）
    case palette      // 调色盘（设计）
    case terminal     // >_ 终端（编程/极客）
    case openBook     // 翻开书本（笔记/学霸）
    case musicNotes   // 漂浮双音符（影音）
    case compass      // 探险指南针（实用工具）

    struct Artwork {
        let rows: [String]
        let palette: [Character: NSColor]
    }

    private static let cachedArtwork: [BadgeGene: Artwork] = {
        let basePalette: [Character: NSColor] = [
            "K": hex("2B1D18"),
            "W": hex("FFFDF8"),
            "G": hex("5CC4F8"),
            "Y": hex("F7C948"),
            "R": hex("EC5B62"),
            "T": hex("E6C79C"),
            "B": hex("4E86F7"),
            "P": hex("B86BF2"),
            "D": hex("253042"),
            "C": hex("9D6B46"),
        ]

        func make(_ rows: [String], overrides: [Character: NSColor] = [:]) -> Artwork {
            var pal = basePalette
            for (k, v) in overrides { pal[k] = v }
            return Artwork(rows: rows, palette: pal)
        }

        return [
            .globe: make([
                "...KKKKKKK...",
                "..KWWWWWWWK..",
                ".KWKKGGGKWWK.",
                ".KWKGWGWGKWK.",
                ".KWKGGGGWKWK.",
                ".KWKGWGWGKWK.",
                ".KWKKGGGKKWK.",
                "..KWWWWWWWK..",
                "..KKKWWKKK...",
                "...KWWK......",
                "...KKK.......",
            ]),
            .chatBubble: make([
                ".....KKKKKKK..",
                "....KGGGGGGGK.",
                ".KKKKKKKGGGGK.",
                "KWWWWWWWKKKK..",
                "KWKWKWKWK.....",
                "KWWWWWWWK.....",
                ".KKKWWKKK.....",
                "...KWWK.......",
                "...KKK........",
            ], overrides: ["G": hex("4CC96E")]),
            .palette: make([
                "....KKKKKKK...",
                "..KKTTTTTTTKK.",
                ".KTTRRTTTYYTTK",
                "KTTTTTTTKKTTBK",
                "KTTPPTTK..KTTK",
                "KTTTTTTKKKKTK.",
                ".KKTTTTTTTTK..",
                "...KKKKKKKK...",
            ]),
            .terminal: make([
                ".KKKKKKKKKKK.",
                "KDDDDDDDDDDDK",
                "KDDYDDDDDDDDK",
                "KDDDYDDDDDDDK",
                "KDDYDDGGGGGDK",
                "KDDDDDDDDDDDK",
                ".KKKKKKKKKKK.",
            ], overrides: ["G": hex("6EE7B7"), "Y": hex("F7D060")]),
            .openBook: make([
                ".KKKKK.KKKKK.",
                "KWWWWWKWWWWWK",
                "KWCWCWKWWRWWK",
                "KWWWWWKWRWWWK",
                "KWCWCWKWWWWWK",
                "KWWWWWKWCWCWK",
                "KCCCCCKCCCCCK",
                ".KKKKK.KKKKK.",
            ]),
            .musicNotes: make([
                "...KKKKKKKK..",
                "...KGGGGGGK..",
                "...KGGKKKKK..",
                "...KGK...KK..",
                "...KGK...GK..",
                "KKKKGK.KKGK..",
                "KGGGGK.KGGK..",
                "KGGGGK.KGGK..",
                ".KKKK...KK...",
            ], overrides: ["G": hex("54E86C")]),
            .compass: make([
                "......KKK......",
                ".....KYKYK.....",
                "...KKYYYYYKK...",
                "..KYWWWWWWWYK..",
                ".KYWWWWWWRRWYK.",
                ".KYWWWWWWRRWYK.",
                ".KYWWWKGGWWWYK.",
                "..KYWGGGWWWWYK.",
                "...KKYYYYYKK...",
                ".....KKKKK.....",
            ], overrides: ["G": hex("3B82F6"), "R": hex("EF4444"), "Y": hex("F2B938")]),
        ]
    }()

    var artwork: Artwork? { Self.cachedArtwork[self] }
}

/// 单个通用软件宠物的 4 层外观基因配方
struct PixelGene: Codable, Equatable, Hashable {
    let primaryHex: String
    let dualToneHex: String?
    let accentHex: String
    let headgear: HeadgearGene
    let face: FaceGene
    let badge: BadgeGene
    let isShiny: Bool
}

/// 从 macOS .app 图标采样主色与点缀色，输出适配像素团子的柔和糖果/深色域
enum AppIconColorExtractor {
    static func extractColors(
        appURL: URL?,
        bundleID: String,
        category: AppCategory
    ) -> (primary: String, accent: String, dualTone: String?) {
        let resolvedURL = appURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        if let url = resolvedURL, let extracted = sampleIcon(at: url, category: category) {
            return extracted
        }
        return fallbackPalette(for: category, seed: bundleID)
    }

    private static func sampleIcon(
        at url: URL,
        category: AppCategory
    ) -> (primary: String, accent: String, dualTone: String?)? {
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        let size = 16
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: size,
            pixelsHigh: size,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
            NSGraphicsContext.restoreGraphicsState()
            return nil
        }
        NSGraphicsContext.current = ctx
        icon.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
        NSGraphicsContext.restoreGraphicsState()

        return sampleColors(from: rep, category: category)
    }

    static func sampleColors(
        from rep: NSBitmapImageRep,
        category: AppCategory
    ) -> (primary: String, accent: String, dualTone: String?)? {
        let size = min(rep.pixelsWide, rep.pixelsHigh)
        guard size >= 4 else { return nil }

        struct Bucket {
            var weight: Double = 0
            var r: Double = 0
            var g: Double = 0
            var b: Double = 0
        }
        var buckets = Array(repeating: Bucket(), count: 12)
        var opaqueWeight: Double = 0
        var chromaticWeight: Double = 0
        var neutralVSum: Double = 0
        var lightWeight: Double = 0
        var darkWeight: Double = 0

        for y in 1..<(size - 1) {
            for x in 1..<(size - 1) {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let a = Double(color.alphaComponent)
                guard a > 0.6 else { continue }
                let h = Double(color.hueComponent)
                let s = Double(color.saturationComponent)
                let v = Double(color.brightnessComponent)

                opaqueWeight += a
                neutralVSum += v * a
                if v > 0.72 { lightWeight += a }
                if v < 0.35 { darkWeight += a }

                guard s >= 0.14, v >= 0.12, v <= 0.96 else { continue }
                let idx = min(11, max(0, Int(h * 12.0)))
                let w = a * (0.4 + s * 0.6)
                chromaticWeight += a
                buckets[idx].weight += w
                buckets[idx].r += Double(color.redComponent) * w
                buckets[idx].g += Double(color.greenComponent) * w
                buckets[idx].b += Double(color.blueComponent) * w
            }
        }

        let ranked = buckets.enumerated()
            .filter { $0.element.weight > 0.25 }
            .sorted { $0.element.weight > $1.element.weight }
        if let best = ranked.first?.element,
           chromaticWeight >= max(0.25, opaqueWeight * 0.08) {
            let primaryColor = clampForDangoBody(
                r: best.r / best.weight,
                g: best.g / best.weight,
                b: best.b / best.weight
            )
            let secondBucket = ranked.dropFirst().first(where: { abs($0.offset - ranked[0].offset) >= 2 })?.element
            let accentColor: NSColor
            if let second = secondBucket {
                accentColor = clampForAccent(
                    r: second.r / second.weight,
                    g: second.g / second.weight,
                    b: second.b / second.weight
                )
            } else {
                accentColor = complementaryAccent(from: primaryColor)
            }

            let dualToneHex: String?
            if category == .design {
                if let second = secondBucket {
                    let dual = clampForDualTone(
                        r: second.r / second.weight,
                        g: second.g / second.weight,
                        b: second.b / second.weight
                    )
                    dualToneHex = hexString(dual)
                } else {
                    let shiftedHue = (primaryColor.hueComponent + 0.18).truncatingRemainder(dividingBy: 1.0)
                    let dual = NSColor(hue: shiftedHue, saturation: 0.60, brightness: 0.85, alpha: 1).usingColorSpace(.sRGB) ?? accentColor
                    dualToneHex = hexString(dual)
                }
            } else {
                dualToneHex = nil
            }

            return (hexString(primaryColor), hexString(accentColor), dualToneHex)
        }

        // 黑白 / 灰阶图标通道：识别无彩色 Logo 的底色明暗倾向，不再掉回随机彩色兜底
        guard opaqueWeight > 1.0 else { return nil }
        let lightRatio = lightWeight / opaqueWeight
        let darkRatio = darkWeight / opaqueWeight
        let avgV = neutralVSum / opaqueWeight

        if lightRatio > darkRatio && avgV >= 0.62 {
            return ("EAECEF", "3E4656", category == .design ? "C7CDD8" : nil)
        } else if darkRatio >= lightRatio || avgV < 0.38 {
            return ("343844", "CBD5E1", category == .design ? "4B5263" : nil)
        } else {
            return ("9AA2B1", "475569", category == .design ? "7C8596" : nil)
        }
    }

    static func fallbackPalette(
        for category: AppCategory,
        seed: String
    ) -> (primary: String, accent: String, dualTone: String?) {
        let h = PetPersonality.stableHash(seed)
        let pools: [AppCategory: [(String, String, String?)]] = [
            .coding: [("3D4663", "6EE7B7", nil), ("4E6E8E", "F7C948", nil), ("4B446E", "F59E0B", nil)],
            .social: [("5CC96E", "A8F0B4", nil), ("4CC49E", "FFE066", nil), ("5CC775", "80D8FF", nil)],
            .browser: [("58C0BA", "5CC4F8", nil), ("62A8E5", "F4A261", nil), ("52B7A0", "F7C948", nil)],
            .design: [("EC7878", "F7C948", "9D6CE8"), ("EB7D8E", "7BDFF2", "8B6EE8"), ("F08A65", "FFE066", "C86DD7")],
            .productivity: [("EAD4B4", "D99B52", nil), ("DFC9A6", "E6A85C", nil), ("CFD9E5", "F2C14E", nil)],
            .media: [("274C3B", "54E86C", nil), ("A84C63", "FFD166", nil), ("344E6C", "72EFDD", nil)],
            .game: [("7C66B8", "FF758F", nil), ("5A9CC4", "FFE066", nil), ("D46A6A", "72EFDD", nil)],
            .utility: [("6BA6D6", "F7D060", nil), ("6CB4A8", "F4A261", nil), ("8F96B8", "8ECAE6", nil)],
            .other: [("7CA8C4", "F5C469", nil), ("84BA82", "F29E74", nil), ("A987B8", "8CE0C8", nil)],
        ]
        let list = pools[category] ?? [("7CA8C4", "F5C469", nil)]
        return list[Int(h % UInt64(list.count))]
    }

    /// 保留深色系真实质感（深色素体会自动反白五官，不再强行提亮成灰调）
    private static func clampForDangoBody(r: Double, g: Double, b: Double) -> NSColor {
        let c = NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        let h = c.hueComponent
        let s = min(0.76, max(0.26, c.saturationComponent))
        let v = min(0.90, max(0.24, c.brightnessComponent))
        return NSColor(hue: h, saturation: s, brightness: v, alpha: 1).usingColorSpace(.sRGB) ?? c
    }

    private static func clampForDualTone(r: Double, g: Double, b: Double) -> NSColor {
        let c = NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        let h = c.hueComponent
        let s = min(0.76, max(0.38, c.saturationComponent))
        let v = min(0.92, max(0.55, c.brightnessComponent))
        return NSColor(hue: h, saturation: s, brightness: v, alpha: 1).usingColorSpace(.sRGB) ?? c
    }

    private static func clampForAccent(r: Double, g: Double, b: Double) -> NSColor {
        let c = NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        let h = c.hueComponent
        let s = min(0.88, max(0.45, c.saturationComponent))
        let v = min(0.94, max(0.58, c.brightnessComponent))
        return NSColor(hue: h, saturation: s, brightness: v, alpha: 1).usingColorSpace(.sRGB) ?? c
    }

    private static func complementaryAccent(from primary: NSColor) -> NSColor {
        let shiftedHue = (primary.hueComponent + 0.16).truncatingRemainder(dividingBy: 1.0)
        return NSColor(hue: shiftedHue, saturation: 0.72, brightness: 0.90, alpha: 1)
            .usingColorSpace(.sRGB) ?? hex("F5C451")
    }

    static func hexString(_ color: NSColor) -> String {
        let c = color.usingColorSpace(.sRGB) ?? color
        let r = Int((c.redComponent * 255).rounded())
        let g = Int((c.greenComponent * 255).rounded())
        let b = Int((c.blueComponent * 255).rounded())
        return String(format: "%02X%02X%02X", max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
    }
}

/// 方案 A：32×32 原生像素麻薯团子 + 独立悬浮身份徽章合成器
enum PixelGeneSynthesizer {
    struct FloatingBadgeLayout: Equatable {
        let badge: BadgeGene
        let origin: CGPoint // 世界坐标系（AppKit Y-up 左下角）
        let px: CGFloat
    }

    private static let lock = NSLock()
    private static var spriteCache: [PixelGene: Sprite] = [:]

    /// 计算桌面宠物的独立悬浮身份徽章位置；在爬墙、睡眠、拖拽、晕倒或说话气泡激活时自动收起。
    static func floatingBadgeLayout(for pet: Pet, restScale: CGFloat, time: Double) -> FloatingBadgeLayout? {
        guard let badge = pet.def.gene?.badge, badge != .none,
              let art = badge.artwork,
              pet.surface == .floor,
              pet.state != .sleep,
              pet.state != .drag,
              !pet.isFainting,
              pet.bubble == nil else {
            return nil
        }

        let badgePx = pet.px
        let phase = Double(PetPersonality.stableHash(pet.def.id) % 360) * .pi / 180.0
        let bob = CGFloat(sin(time * 2.6 + phase)) * 2.2
        let badgeH = CGFloat(art.rows.count) * badgePx
        let bx = pet.x + pet.w - 3.0 * badgePx
        let by = pet.y + pet.h * restScale - badgeH + 2.5 * badgePx + bob
        return FloatingBadgeLayout(badge: badge, origin: CGPoint(x: bx, y: by), px: badgePx)
    }

    /// 基于软件 bundleID、分类与性格原型确定性生成 4 层基因
    static func generateGene(
        bundleID: String,
        category: AppCategory,
        archetype: PetArchetype,
        appURL: URL? = nil,
        isShinyOverride: Bool? = nil
    ) -> PixelGene {
        let colors = AppIconColorExtractor.extractColors(appURL: appURL, bundleID: bundleID, category: category)
        let h = PetPersonality.stableHash(bundleID)
        let isShiny = isShinyOverride ?? ((h % 100) < 3)

        let headgearPool: [HeadgearGene]
        let facePool: [FaceGene]
        let badgePool: [BadgeGene]

        switch archetype {
        case .explorer:
            headgearPool = [.goggles]
            facePool = [.sparkle, .cheerful, .dotEyes]
            badgePool = [.globe]
        case .extrovert:
            headgearPool = [.headset]
            facePool = [.cheerful, .sparkle]
            badgePool = [.chatBubble]
        case .artist:
            headgearPool = [.beret]
            facePool = [.cheerful, .sparkle, .shyBlush]
            badgePool = [.palette]
        case .geek:
            headgearPool = [.coffeeCup, .antenna]
            facePool = [.focused, .dotEyes]
            badgePool = [.terminal]
        case .scholar:
            headgearPool = [.mortarboard]
            facePool = [.focused, .dotEyes]
            badgePool = [.openBook]
        case .chillDJ:
            headgearPool = [.headphones]
            facePool = [.sleepy, .cheerful]
            badgePool = [.musicNotes]
        case .butler:
            headgearPool = [.antenna, .coffeeCup]
            facePool = [.dotEyes, .shyBlush, .cheerful]
            badgePool = [.compass]
        }

        let headgear: HeadgearGene = isShiny
            ? .crown
            : headgearPool[Int((h >> 8) % UInt64(headgearPool.count))]
        let face = facePool[Int((h >> 16) % UInt64(facePool.count))]
        let badge = badgePool[Int((h >> 24) % UInt64(badgePool.count))]

        return PixelGene(
            primaryHex: colors.primary,
            dualToneHex: colors.dualTone,
            accentHex: isShiny ? "F7D060" : colors.accent,
            headgear: headgear,
            face: face,
            badge: badge,
            isShiny: isShiny
        )
    }

    /// 将基因合成为通用梨形团子 `Sprite`（严格复用设计稿底座比例，自动派生瘦/标准/胖三体型）
    static func synthesizeSprite(from gene: PixelGene) -> Sprite {
        lock.lock()
        if let cached = spriteCache[gene] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        func compose(from baseRows: [String]) -> [String] {
            var grid = baseRows.map(Array.init)
            if gene.dualToneHex != nil {
                applyDualTone(to: &grid)
            }
            applyFace(gene.face, to: &grid)
            applyHeadgear(gene.headgear, to: &grid)
            if gene.isShiny && gene.headgear != .crown {
                put(&grid, x: 26, y: 12, ch: "W")
                put(&grid, x: 27, y: 12, ch: "Y")
                put(&grid, x: 26, y: 13, ch: "Y")
            }
            return grid.map { String($0) }
        }

        let hasDualTone = gene.dualToneHex != nil
        let body = SpriteBody(
            standing: compose(from: SpriteArtwork.universalBase),
            withoutArms: compose(from: SpriteArtwork.universalBaseWithoutArms),
            armRow: SpriteArtwork.universalBaseArmRow,
            footRows: 4,
            limbFill: hasDualTone ? "U" : "B",
            limbShadow: hasDualTone ? "s" : "S"
        )
        let palette = buildPalette(
            primaryHex: gene.primaryHex,
            dualToneHex: gene.dualToneHex,
            accentHex: gene.accentHex,
            headgear: gene.headgear,
            isShiny: gene.isShiny
        )
        let sprite = Sprite(body, palette: palette, fixedFace: false, eyeBackground: "B")

        lock.lock()
        spriteCache[gene] = sprite
        lock.unlock()
        return sprite
    }

    // MARK: - Layer 1: 双色上下渐层（还原设计稿 Artist 粉紫分层）

    private static func applyDualTone(to grid: inout [[Character]]) {
        let remap: [Character: Character] = [
            "B": "U",
            "L": "u",
            "H": "h",
            "S": "s",
            "D": "d",
        ]
        for y in 27..<grid.count {
            for x in 0..<grid[y].count {
                guard let mapped = remap[grid[y][x]] else { continue }
                grid[y][x] = mapped
            }
        }
    }

    // MARK: - Layer 2: 8 种不遮脸大剪影头饰（均落在头部上方与两侧，绝不遮挡五官）

    private static func applyHeadgear(_ headgear: HeadgearGene, to grid: inout [[Character]]) {
        switch headgear {
        case .none:
            break

        case .goggles:
            stamp(&grid, x: 6, y: 6, art: [
                "..........KKKKKKKKKK..........",
                ".......KKKTTTTTTTTTTKKK.......",
                ".....KKTTTTTTTKKTTTTTTKK......",
                "....KTTTTTTTTTTTTTTTTTTTK.....",
                "...KKKKKKKKKKKKKKKKKKKKKKK....",
                "..KKGGGGGGGKKTTTKKGGGGGGGKK...",
                "..KGWGGGGGGGKKKKKGWGGGGGGGK...",
                "..KGGGGGGGGGKKKKKGGGGGGGGGK...",
                "...KKKKKKKKK.....KKKKKKKKK....",
                "..KTTK..................KTTK..",
                "..KTTK..................KTTK..",
                "..KKK....................KKK..",
            ])

        case .beret:
            stamp(&grid, x: 9, y: 4, art: [
                ".........KKKK..........",
                "........KRRRRK.........",
                ".....KKKRRRRRRKKK......",
                "...KKRRRRWWWRRRRRKK....",
                "..KRRRRRRWWWRRRRRRRKK..",
                ".KRRRRRRRRRRRRRRRRRRRK.",
                ".KRRRRRRRRRRRRRRRRRRRK.",
                "..KRRRRRRRRRRRRRRRRRK..",
                "...KKKKKKKKKKKKKKKKK...",
            ])

        case .headphones:
            stamp(&grid, x: 3, y: 7, art: [
                "...........KKKKKKKKKKKKKK............",
                ".........KKTTTTTTTTTTTTTTKK..........",
                "........KTTKKKKKKKKKKKKKKTTK.........",
                ".......KTTK..............KTTK........",
                "......KTTK................KTTK.......",
                "......KTK..................KTK.......",
                ".....KKKK..................KKKK......",
                "....KAAAK..................KAAAK.....",
                "...KTTTTK..................KTTTTK....",
                "...KTWWTTK................KTTWWTK....",
                "...KTWWTTK................KTTWWTK....",
                "...KTTTTTK................KTTTTTK....",
                "...KTTTTK..................KTTTTK....",
                "....KKKK....................KKKK.....",
            ])

        case .headset:
            stamp(&grid, x: 5, y: 7, art: [
                ".........KKKKKKKKKKKKKK.........",
                ".......KKMMWWWWWWWWWWMMKK.......",
                "......KMMKKKKKKKKKKKKKKMMK......",
                ".....KMMK..............KMMK.....",
                "....KMMK................KMMK....",
                "....KMK..................KMK....",
                "...KKKK..................KKKK...",
                "..KMMAAK................KAAMMK..",
                "..KMMAAK................KAAMMK..",
                "..KMMAAK................KAAMMK..",
                "...KKKK..................KKKK...",
                "....KMK.........................",
                "....KKK.........................",
            ])

        case .coffeeCup:
            stamp(&grid, x: 14, y: 1, art: [
                "...W..W.......",
                "..W..W........",
                "..KKKKKKKK....",
                ".KWCCCCCCWK...",
                ".KWWWWWWWWKKK.",
                ".KWWWWWWWWK.K.",
                ".KWWWCCCWWKKK.",
                "KKWWWWWWWWWWKK",
                ".KKKKKKKKKKKK.",
            ])

        case .mortarboard:
            stamp(&grid, x: 7, y: 5, art: [
                "........KKKKKKKKKKKK........",
                ".....KKKMMMMMMMMMMMMKKK.....",
                "...KKMMMMMMMYMMMMMMMMMMKK...",
                "..KMMMMMMMMMMMMMMMMMMMMMMK..",
                "...KKKKKKKKKKKKKKKKKKKKKK...",
                "......KMMMMMMMMMMMMMMK...KY.",
                ".......KKKKKKKKKKKKKK....KY.",
                ".........................KYK",
                ".........................KYK",
            ])

        case .antenna:
            stamp(&grid, x: 13, y: 2, art: [
                "...KKKKKKKK...",
                "..KGGGGGGGGK..",
                "....KKKKKK....",
                "...KGGGGGGK...",
                ".....KKKK.....",
                "......KK......",
                "......KK......",
                ".....KKKK.....",
            ])

        case .crown:
            stamp(&grid, x: 14, y: 4, art: [
                "K.....KK.....K",
                "KY...KYYK...YK",
                "KYY.KYYYYK.YYK",
                "KYYKYRWWYKYRYK",
                "KYYYYYYYYYYYYK",
                ".KKKKKKKKKKKK.",
            ])
            put(&grid, x: 26, y: 12, ch: "W")
            put(&grid, x: 27, y: 12, ch: "Y")
            put(&grid, x: 26, y: 13, ch: "Y")
        }
    }

    // MARK: - Layer 3: 6 种低重心呆萌五官（全员兼容眨眼与胖瘦缩放）

    private static func applyFace(_ face: FaceGene, to grid: inout [[Character]]) {
        switch face {
        case .dotEyes:
            stamp(&grid, x: 12, y: 18, art: [
                ".WE............WE.",
                ".EE............EE.",
                "PP.....m..m.....PP",
                "........mm........",
            ])

        case .sparkle:
            stamp(&grid, x: 11, y: 18, art: [
                ".WEE............WEE.",
                ".EEW............EEW.",
                "PP.....mRRm......PP.",
                "........mm..........",
            ])

        case .cheerful:
            stamp(&grid, x: 12, y: 18, art: [
                ".EE............EE.",
                "E..E..........E..E",
                "PP.....mRRm.....PP",
                "........RR........",
            ])

        case .sleepy:
            stamp(&grid, x: 12, y: 18, art: [
                "..................",
                "E..E..........E..E",
                ".EE....m..m....EE.",
                "PP......mm......PP",
            ])

        case .focused:
            stamp(&grid, x: 12, y: 17, art: [
                ".EE............EE.GG",
                "..................GG",
                ".WE............WE...",
                ".EE............EE...",
                "PP.....mmmm......PP.",
            ])

        case .shyBlush:
            stamp(&grid, x: 12, y: 18, art: [
                "E................E",
                ".E..............E.",
                "E..PPP..mm..PPP..E",
                "...PPP......PPP...",
            ])
        }
    }

    // MARK: - 调色板生成（深色素体自动反白五官）

    private static func buildPalette(
        primaryHex: String,
        dualToneHex: String?,
        accentHex: String,
        headgear: HeadgearGene,
        isShiny: Bool
    ) -> [Character: String] {
        let base = hex(primaryHex).usingColorSpace(.sRGB) ?? hex("7CA8C4")
        let h = base.hueComponent
        let s = base.saturationComponent
        let v = base.brightnessComponent
        let isDark = v < 0.45
        let isNeutral = s < 0.12

        let light = NSColor(
            hue: h,
            saturation: isNeutral ? s * 0.75 : max(0.14, s * 0.72),
            brightness: isNeutral ? min(0.97, v * 1.14 + 0.04) : min(0.97, v * 1.18),
            alpha: 1
        )
        let highlight = NSColor(
            hue: h,
            saturation: isNeutral ? s * 0.40 : max(0.10, s * 0.35),
            brightness: isNeutral ? min(0.99, v * 1.24 + 0.06) : min(0.99, v * 1.35),
            alpha: 1
        )
        let shadow = NSColor(
            hue: h,
            saturation: isNeutral ? min(0.14, s * 1.10) : min(0.92, s * 1.12),
            brightness: isNeutral ? max(0.16, v * 0.80) : max(0.18, v * 0.78),
            alpha: 1
        )
        let deep = NSColor(
            hue: h,
            saturation: isNeutral ? min(0.16, s * 1.15) : min(0.94, s * 1.15),
            brightness: isNeutral ? max(0.10, v * 0.62) : max(0.12, v * 0.58),
            alpha: 1
        )

        let outlineHex = isDark ? "231B1A" : "32221D"
        let faceInkHex = isDark ? "F4F7EE" : "2B1B17"
        let blushHex = isDark ? "F08A9B" : "F598AC"

        var palette: [Character: String] = [
            "K": outlineHex,
            "E": faceInkHex,
            "m": faceInkHex,
            "D": AppIconColorExtractor.hexString(deep),
            "S": AppIconColorExtractor.hexString(shadow),
            "B": primaryHex,
            "L": isShiny ? "FFF3B0" : AppIconColorExtractor.hexString(light),
            "H": isShiny ? "FFFDF5" : AppIconColorExtractor.hexString(highlight),
            "P": blushHex,
            "A": accentHex,
            "W": "FFFDF8",
            "G": "6BC6FA",
            "M": headgear == .mortarboard ? "383447" : "AEB8C7",
            "T": "CFA06E",
            "Y": "F7D060",
            "R": "EB5D65",
            "C": "8C5B3C",
        ]

        if let dualHex = dualToneHex {
            let dual = hex(dualHex).usingColorSpace(.sRGB) ?? hex("9D6CE8")
            let dh = dual.hueComponent
            let ds = dual.saturationComponent
            let dv = dual.brightnessComponent
            let dNeutral = ds < 0.12
            let dLight = NSColor(
                hue: dh,
                saturation: dNeutral ? ds * 0.75 : max(0.14, ds * 0.72),
                brightness: dNeutral ? min(0.97, dv * 1.14 + 0.04) : min(0.97, dv * 1.18),
                alpha: 1
            )
            let dHigh = NSColor(
                hue: dh,
                saturation: dNeutral ? ds * 0.40 : max(0.10, ds * 0.35),
                brightness: dNeutral ? min(0.99, dv * 1.24 + 0.06) : min(0.99, dv * 1.35),
                alpha: 1
            )
            let dShadow = NSColor(
                hue: dh,
                saturation: dNeutral ? min(0.14, ds * 1.10) : min(0.92, ds * 1.12),
                brightness: dNeutral ? max(0.16, dv * 0.80) : max(0.18, dv * 0.78),
                alpha: 1
            )
            let dDeep = NSColor(
                hue: dh,
                saturation: dNeutral ? min(0.16, ds * 1.15) : min(0.94, ds * 1.15),
                brightness: dNeutral ? max(0.10, dv * 0.62) : max(0.12, dv * 0.58),
                alpha: 1
            )
            palette["U"] = dualHex
            palette["u"] = AppIconColorExtractor.hexString(dLight)
            palette["h"] = AppIconColorExtractor.hexString(dHigh)
            palette["s"] = AppIconColorExtractor.hexString(dShadow)
            palette["d"] = AppIconColorExtractor.hexString(dDeep)
        }

        return palette
    }

    private static func stamp(_ grid: inout [[Character]], x ox: Int, y oy: Int, art: [String]) {
        for (dy, row) in art.enumerated() {
            for (dx, ch) in row.enumerated() where ch != "." {
                put(&grid, x: ox + dx, y: oy + dy, ch: ch)
            }
        }
    }

    private static func put(_ grid: inout [[Character]], x: Int, y: Int, ch: Character) {
        guard y >= 0, y < grid.count, x >= 0, x < grid[y].count else { return }
        grid[y][x] = ch
    }
}
