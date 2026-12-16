import Foundation

/// 面向 macOS 桌面端高频软件的 7 大离线性格原型
enum PetArchetype: String, Codable, CaseIterable {
    case geek       // 卷王极客：IDE / 终端 / Coding Agents
    case extrovert  // 社交话痨：微信 / Slack / 飞书 / 钉钉 / Discord
    case explorer   // 冲浪探险家：Chrome / Arc / Safari / Firefox / 游戏
    case artist     // 像素艺术家：Figma / Photoshop / Sketch / Blender / 剪映
    case scholar    // 效率学霸：Notion / Obsidian / Mail / Office / Linear
    case chillDJ    // 佛系乐手：Spotify / 网易云 / Apple Music / IINA / B站
    case butler     // 摸鱼管家：Finder / Raycast / Docker / Postman / 实用工具

    var displayName: String {
        switch self {
        case .geek: return L10n.tr("卷王极客", en: "Hustle Geek", ja: "ガチ勢ギーク")
        case .extrovert: return L10n.tr("社交话痨", en: "Social Butterfly", ja: "おしゃべり上手")
        case .explorer: return L10n.tr("冲浪探险家", en: "Web Explorer", ja: "ネット探検家")
        case .artist: return L10n.tr("像素艺术家", en: "Pixel Artist", ja: "ピクセル画家")
        case .scholar: return L10n.tr("效率学霸", en: "Focus Scholar", ja: "効率マスター")
        case .chillDJ: return L10n.tr("佛系乐手", en: "Chill DJ", ja: "まったりDJ")
        case .butler: return L10n.tr("摸鱼管家", en: "Desk Butler", ja: "デスク執事")
        }
    }

    var baseTraits: PersonalityTraits {
        switch self {
        case .geek:
            return PersonalityTraits(
                walkSpeedMul: 1.02,
                sleepWeightMul: 0.55,
                climbWeightMul: 1.35,
                socialWeightMul: 0.85,
                petPatienceMin: 2.8,
                petPatienceMax: 3.8,
                meetCooldownSeconds: 4.8,
                chattiness: 1.0
            )
        case .extrovert:
            return PersonalityTraits(
                walkSpeedMul: 1.12,
                sleepWeightMul: 0.70,
                climbWeightMul: 1.05,
                socialWeightMul: 1.55,
                petPatienceMin: 3.6,
                petPatienceMax: 4.8,
                meetCooldownSeconds: 2.2,
                chattiness: 1.45
            )
        case .explorer:
            return PersonalityTraits(
                walkSpeedMul: 1.24,
                sleepWeightMul: 0.65,
                climbWeightMul: 1.55,
                socialWeightMul: 1.05,
                petPatienceMin: 3.0,
                petPatienceMax: 4.0,
                meetCooldownSeconds: 3.8,
                chattiness: 1.15
            )
        case .artist:
            return PersonalityTraits(
                walkSpeedMul: 0.98,
                sleepWeightMul: 0.90,
                climbWeightMul: 1.15,
                socialWeightMul: 1.10,
                petPatienceMin: 3.8,
                petPatienceMax: 5.0,
                meetCooldownSeconds: 3.6,
                chattiness: 1.10
            )
        case .scholar:
            return PersonalityTraits(
                walkSpeedMul: 0.88,
                sleepWeightMul: 0.85,
                climbWeightMul: 0.80,
                socialWeightMul: 0.80,
                petPatienceMin: 3.2,
                petPatienceMax: 4.2,
                meetCooldownSeconds: 5.0,
                chattiness: 0.90
            )
        case .chillDJ:
            return PersonalityTraits(
                walkSpeedMul: 0.82,
                sleepWeightMul: 1.65,
                climbWeightMul: 0.70,
                socialWeightMul: 1.00,
                petPatienceMin: 4.0,
                petPatienceMax: 5.2,
                meetCooldownSeconds: 4.5,
                chattiness: 0.95
            )
        case .butler:
            return PersonalityTraits(
                walkSpeedMul: 0.95,
                sleepWeightMul: 1.10,
                climbWeightMul: 0.95,
                socialWeightMul: 0.90,
                petPatienceMin: 3.0,
                petPatienceMax: 4.0,
                meetCooldownSeconds: 4.2,
                chattiness: 0.90
            )
        }
    }

    func defaultQuips(appName: String) -> [String] {
        switch self {
        case .geek:
            switch L10n.current {
            case .zhHans: return ["先跑个测试!", "别动我配置", "咖啡续命中☕", "今天零 Bug!"]
            case .en: return ["Run tests first!", "Don't touch my config", "Refilling coffee ☕", "Zero bugs today!"]
            case .ja: return ["まずテストを回そう!", "設定さわらないで", "コーヒー補給中☕", "今日はバグゼロ!"]
            }
        case .extrovert:
            switch L10n.current {
            case .zhHans: return ["有人 @ 你了!", "来群里唠两句~", "别已读不回呀", "滴滴! 新消息"]
            case .en: return ["Someone @'d you!", "Come chat for a sec~", "Don't leave 'em on read", "Ping! New message"]
            case .ja: return ["メンション来てます!", "ちょっとおしゃべりしよ~", "既読スルーはダメ!", "ピコン! 新着メッセージ"]
            }
        case .explorer:
            switch L10n.current {
            case .zhHans: return ["又开了 50 个标签页!", "内存告急~", "去那边看看!", "冲浪时间到"]
            case .en: return ["50 more tabs open!", "RAM is crying~", "Let's check over there!", "Surf time!"]
            case .ja: return ["またタブ50個開いた!", "メモリがピンチ~", "あっちも見てみよう!", "ネットサーフィンの時間"]
            }
        case .artist:
            switch L10n.current {
            case .zhHans: return ["差 1px 强迫症犯了", "配色真舒服~", "灵感来啦!", "导出 PNG 咯"]
            case .en: return ["Off by 1px—unbearable!", "Cozy palette~", "Inspiration struck!", "Exporting PNG!"]
            case .ja: return ["1pxズレてて気になる!", "いい配色だね~", "アイデア閃いた!", "PNG書き出し中"]
            }
        case .scholar:
            switch L10n.current {
            case .zhHans: return ["TODO 划掉一项!", "笔记归档完毕", "先列个大纲~", "专注模式开启"]
            case .en: return ["Checked off a TODO!", "Notes all filed away", "Outline first~", "Focus mode on"]
            case .ja: return ["TODOひとつ完了!", "ノート整理おわり", "まず構成を考えよう~", "集中モードON"]
            }
        case .chillDJ:
            switch L10n.current {
            case .zhHans: return ["切一首 Lo-Fi~", "摸鱼充电中♪", "节奏正好!", "戴上耳机歇会儿"]
            case .en: return ["Next track: Lo-Fi~", "Recharging ♪", "Right on beat!", "Headphones on, chill"]
            case .ja: return ["Lo-Fiに切り替え~", "まったり充電中♪", "いいリズム!", "ヘッドホンでひと休み"]
            }
        case .butler:
            switch L10n.current {
            case .zhHans: return ["\(appName) 随时待命~", "文件帮你收好啦", "要不要休息 5 分钟?", "桌面很整洁!"]
            case .en: return ["\(appName) at your service~", "Files tidied up!", "Take a 5-min break?", "Desktop looks spotless!"]
            case .ja: return ["\(appName) いつでも待機中~", "ファイル片付けたよ", "5分休憩しません?", "デスクトップすっきり!"]
            }
        }
    }

    static func infer(category: AppCategory, bundleIDs: [String] = []) -> PetArchetype {
        for bid in bundleIDs {
            let lower = bid.lowercased()
            if lower.contains("finder") || lower.contains("raycast") || lower.contains("docker") || lower.contains("postman") {
                return .butler
            }
            if lower.contains("spotify") || lower.contains("music") || lower.contains("iina") || lower.contains("danmaku") {
                return .chillDJ
            }
            if lower.contains("figma") || lower.contains("sketch") || lower.contains("adobe") || lower.contains("blender") {
                return .artist
            }
            if lower.contains("notion") || lower.contains("obsidian") || lower.contains("linear") || lower.contains("notes") {
                return .scholar
            }
            if lower.contains("wechat") || lower.contains("slack") || lower.contains("lark") || lower.contains("discord") || lower.contains("telegram") || lower.contains("dingtalk") {
                return .extrovert
            }
            if lower.contains("chrome") || lower.contains("safari") || lower.contains("firefox") || lower.contains("browser") || lower.contains("edge") {
                return .explorer
            }
        }
        switch category {
        case .coding: return .geek
        case .social: return .extrovert
        case .browser, .game: return .explorer
        case .design: return .artist
        case .productivity: return .scholar
        case .media: return .chillDJ
        case .utility, .other: return .butler
        }
    }
}

/// 驱动桌面宠物行为权重、移速、社交频率与摸头耐心的结构化性格参数
struct PersonalityTraits: Codable, Equatable {
    var walkSpeedMul: Double
    var sleepWeightMul: Double
    var climbWeightMul: Double
    var socialWeightMul: Double
    var petPatienceMin: Double
    var petPatienceMax: Double
    var meetCooldownSeconds: Double
    var chattiness: Double

    var petPatienceRange: ClosedRange<Double> {
        let low = max(1.5, min(petPatienceMin, petPatienceMax))
        let high = max(low + 0.2, max(petPatienceMin, petPatienceMax))
        return low...high
    }

    func weightMultiplier(for activity: PetActivity) -> Double {
        switch activity {
        case .walk, .jump:
            return walkSpeedMul
        case .nap:
            return sleepWeightMul
        case .edgeLeap:
            return climbWeightMul
        case .work:
            return max(0.7, 2.0 - sleepWeightMul * 0.5)
        case .idle, .lookAround, .stretch:
            return 1.0
        }
    }
}

/// 预留给后续 AI Director 或用户手动定制的性格覆写接口
struct PersonalityOverride: Codable, Equatable {
    var archetype: PetArchetype?
    var traits: PersonalityTraits?
    var customQuips: [String]?
}

struct PetPersonality: Codable, Equatable {
    let archetype: PetArchetype
    let traits: PersonalityTraits
    let quips: [String]

    static func resolve(
        id: String,
        appName: String,
        category: AppCategory,
        bundleIDs: [String] = [],
        customQuips: [String]? = nil,
        override: PersonalityOverride? = nil
    ) -> PetPersonality {
        let archetype = override?.archetype ?? PetArchetype.infer(category: category, bundleIDs: bundleIDs)
        let seedKey = bundleIDs.first ?? id
        let traits = override?.traits ?? applyMicroVariation(to: archetype.baseTraits, seedKey: seedKey)
        let quips: [String]
        if let overrideQuips = override?.customQuips, !overrideQuips.isEmpty {
            quips = overrideQuips
        } else if let customQuips, !customQuips.isEmpty {
            quips = customQuips
        } else {
            quips = archetype.defaultQuips(appName: appName)
        }
        return PetPersonality(archetype: archetype, traits: traits, quips: quips)
    }

    /// 基于 bundleID 确定性哈希叠加 ±10% 个体微变异，让同分类软件也有细微个性差异
    private static func applyMicroVariation(to base: PersonalityTraits, seedKey: String) -> PersonalityTraits {
        let h = stableHash(seedKey)
        func jitter(_ shift: UInt64) -> Double {
            let bucket = Double((h >> shift) & 0xFF) / 255.0 // 0.0 ... 1.0
            return 0.90 + bucket * 0.20                      // 0.90 ... 1.10
        }
        return PersonalityTraits(
            walkSpeedMul: (base.walkSpeedMul * jitter(0)).clamped(to: 0.72...1.38),
            sleepWeightMul: (base.sleepWeightMul * jitter(8)).clamped(to: 0.40...1.95),
            climbWeightMul: (base.climbWeightMul * jitter(16)).clamped(to: 0.55...1.75),
            socialWeightMul: (base.socialWeightMul * jitter(24)).clamped(to: 0.55...1.75),
            petPatienceMin: (base.petPatienceMin * jitter(32)).clamped(to: 2.0...5.5),
            petPatienceMax: (base.petPatienceMax * jitter(40)).clamped(to: 2.5...6.2),
            meetCooldownSeconds: (base.meetCooldownSeconds * jitter(48)).clamped(to: 1.8...6.5),
            chattiness: (base.chattiness * jitter(56)).clamped(to: 0.70...1.65)
        )
    }

    static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
