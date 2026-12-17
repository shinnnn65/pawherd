import Foundation

/// 音频通道分类（预留 ambient 通道，后续接入环境音开关与独立音量）
enum SoundCategory: String, CaseIterable, Hashable {
    case sfx
}

/// 语义化音效事件 ID（业务层只依赖事件语义，不关心底层是合成音还是音频文件）
enum SoundEffect: String, CaseIterable, Hashable {
    // 设置反馈
    case toggleOn

    // 成就勋章解锁（按稀有度分级）
    case achievementClaimBronze
    case achievementClaimSilver
    case achievementClaimGold
    case achievementClaimPrismatic

    // 窗口捉迷藏小游戏
    case hideSeekStart
    case hideSeekWindowFlush
    case hideSeekCatch
    case hideSeekMiss
    case hideSeekWin
    case hideSeekTimeout

    // 团子弹珠台小游戏
    case pinballStart
    case pinballWaveIn
    case pinballPaddleCatch
    case pinballClutchSave
    case pinballPetBonk
    case pinballCornerCrit
    case pinballStarBoost
    case pinballCloudSlow
    case pinballGameOver
    case pinballBounce1
    case pinballBounce2
    case pinballBounce3
    case pinballBounce4
    case pinballBounce5
    case pinballBounce6

    static func pinballBounce(combo: Int) -> SoundEffect {
        switch max(1, combo) {
        case 1: return .pinballBounce1
        case 2: return .pinballBounce2
        case 3: return .pinballBounce3
        case 4: return .pinballBounce4
        case 5: return .pinballBounce5
        default: return .pinballBounce6
        }
    }

    static func achievementClaim(for rarity: AchievementRarity) -> SoundEffect {
        switch rarity {
        case .bronze: return .achievementClaimBronze
        case .silver: return .achievementClaimSilver
        case .gold: return .achievementClaimGold
        case .prismatic: return .achievementClaimPrismatic
        }
    }
}

/// 单个音效的声明式规格：支持「本地音频文件优先 + 代码合成兜底」以及独立音量与冷却配置
struct SoundCueSpec {
    /// 对应 `Resources/Sounds/<resourceName>.{wav,caf,aiff,mp3}`
    let resourceName: String
    let category: SoundCategory
    /// 播放增益（0.0...1.0），用于统一平衡不同音效响度而无需重新导音频
    let volume: Float
    /// 同类音效最小触发间隔（秒），防止高频操作叠加刺耳
    let minInterval: TimeInterval
    /// 无外部音频文件时的默认 16-bit 合成乐谱
    let synthNotes: [SynthNote]
}

/// 常用音高常量（十二平均律，方便用乐谱思维微调旋律而非手写裸频率）
enum Pitch {
    static let c3: Double = 130.81
    static let e3: Double = 164.81
    static let f3: Double = 174.61
    static let g3: Double = 196.00
    static let b3: Double = 246.94

    static let c4: Double = 261.63
    static let d4: Double = 293.66
    static let e4: Double = 329.63
    static let f4: Double = 349.23
    static let g4: Double = 392.00
    static let a4: Double = 440.00
    static let b4: Double = 493.88

    static let c5: Double = 523.25
    static let d5: Double = 587.33
    static let e5: Double = 659.25
    static let f5: Double = 698.46
    static let fs5: Double = 739.99
    static let g5: Double = 783.99
    static let a5: Double = 880.00
    static let b5: Double = 987.77

    static let c6: Double = 1046.50
    static let d6: Double = 1174.66
    static let e6: Double = 1318.51
    static let g6: Double = 1567.98
}
