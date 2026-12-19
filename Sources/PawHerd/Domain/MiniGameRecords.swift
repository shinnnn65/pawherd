import Foundation

/// Extensible catalog of desktop mini-games backed by `MiniGameRecordStore`.
enum MiniGameID: String, Codable, CaseIterable {
    case hideAndSeek
    case petPinball
    case slingshotDefense
}

struct MiniGameDescriptor: Equatable {
    let id: MiniGameID
    let title: String
    let subtitle: String
    let summary: String

    static var all: [MiniGameDescriptor] {
        [
            MiniGameDescriptor(
                id: .hideAndSeek,
                title: L10n.tr("窗口捉迷藏", en: "Window Hide & Seek", ja: "ウィンドウかくれんぼ"),
                subtitle: L10n.tr("20 秒跨屏搜寻 · 自动进阶难度",
                                  en: "20s Multi-Display Search · Auto Difficulty",
                                  ja: "20秒マルチディスプレイ探索・自動難易度"),
                summary: L10n.tr(
                    "所有桌面伙伴会散开躲到全屏幕的窗口边缘、桌面掩体与屏幕顶部。揭开或最小化窗口会惊出宠物，20 秒内全部点出来即可获胜并提升连胜难度。",
                    en: "Pets scatter and hide behind open windows, desktop cover, and screen tops. Drag or minimize windows to flush them out—click every pet within 20s to win and raise the streak difficulty.",
                    ja: "仲間たちが画面端やウィンドウの縁、デスクトップの茂みに散らばって隠れます。ウィンドウを動かしたり最小化して見つけ出し、20秒以内に全員クリックすれば勝利！"
                )
            ),
            MiniGameDescriptor(
                id: .petPinball,
                title: L10n.tr("团子弹珠台", en: "Pet Pinball", ja: "ペットピンボール"),
                subtitle: L10n.tr("双模式弹珠生存战 · 全员护航 / 最后团子",
                                  en: "Dual-Mode Pinball · All-Hands / Last Paw",
                                  ja: "2モードピンボール・全員キープ / 最後の1匹"),
                summary: L10n.tr(
                    "桌面伙伴化作弹性像素团子升空，移动底边蹦床接住大家！支持「全员护航」（任一落地即结束）与「最后团子」（淘汰生存 + 高连击复活返场）双模式。",
                    en: "Desktop pets curl into bouncy pixel pinballs! Play All-Hands (first drop ends the run) or Last Paw Standing (keep going while any pet stays aloft, with high-combo revives).",
                    ja: "仲間が弾むピクセル団子に変身！誰か1匹でも落ちたら終了の「全員キープ」と、最後の1匹まで粘り高コンボで復活できる「最後の1匹」の2モード搭載！"
                )
            ),
            MiniGameDescriptor(
                id: .slingshotDefense,
                title: L10n.tr("弹弓守卫", en: "Slingshot Defense", ja: "パチンコ防衛"),
                subtitle: L10n.tr("屋顶弹弓无尽防守 · 空中特技 / 双侧警戒",
                                  en: "Endless Roof Slingshot · Mid-Air Specials",
                                  ja: "屋根パチンコ防衛・空中特技 / 両側警戒"),
                summary: L10n.tr(
                    "拖动屋顶的团子，或按住 ⌥ Option 在小屋所在屏幕任意处反向拖拽，松开发射，守住 3 份零食！飞行中按住 ⌥ 单击可触发体型特技。",
                    en: "Drag the pet or hold ⌥ Option and pull back anywhere on the cabin screen to defend 3 snacks. ⌥-click during flight for a body-type special.",
                    ja: "屋根のペットを引くか、⌥ Option を押しながら小屋の画面でドラッグして、おやつ3つを守ろう！飛行中に ⌥ + クリックで体型別の特技が発動。"
                )
            ),
        ]
    }
}

/// Configurable difficulty base that auto-escalates with win streaks while supporting manual override.
enum HideAndSeekDifficulty: String, Codable, CaseIterable, Comparable {
    case standard
    case tricky
    case master

    static func < (lhs: HideAndSeekDifficulty, rhs: HideAndSeekDifficulty) -> Bool {
        lhs.rank < rhs.rank
    }

    var rank: Int {
        switch self {
        case .standard: return 0
        case .tricky: return 1
        case .master: return 2
        }
    }

    var label: String {
        switch self {
        case .standard: return L10n.tr("轻松入门", en: "Casual", ja: "かんたん")
        case .tricky: return L10n.tr("进阶藏匿", en: "Tricky", ja: "ふつう")
        case .master: return L10n.tr("躲猫猫大师", en: "Master", ja: "マスター")
        }
    }

    var windowTuckFraction: CGFloat {
        switch self {
        case .standard: return 0.78
        case .tricky: return 0.86
        case .master: return 0.94
        }
    }

    var coverVisibleSliver: CGFloat {
        switch self {
        case .standard: return 4
        case .tricky: return 0
        case .master: return -4
        }
    }

    var allowsCeilingPendant: Bool {
        self == .standard
    }

    var peekIntervalRange: ClosedRange<Double> {
        switch self {
        case .standard: return 3.8...6.2
        case .tricky: return 4.8...7.6
        case .master: return 5.6...8.8
        }
    }

    var peekDurationRange: ClosedRange<Double> {
        switch self {
        case .standard: return 0.55...0.85
        case .tricky: return 0.40...0.65
        case .master: return 0.28...0.48
        }
    }

    var extraDecoyCount: Int {
        switch self {
        case .standard: return 2
        case .tricky: return 3
        case .master: return 4
        }
    }

    var maxRelocations: Int {
        switch self {
        case .standard: return 1
        case .tricky: return 2
        case .master: return 3
        }
    }

    var hintRampSeconds: Double {
        switch self {
        case .standard: return 6.0
        case .tricky: return 5.0
        case .master: return 4.0
        }
    }

    var missTimePenalty: Double {
        switch self {
        case .standard: return 0.0
        case .tricky: return 0.8
        case .master: return 1.5
        }
    }

    var decoyRustleInterval: Double {
        switch self {
        case .standard: return 0
        case .tricky: return 3.2
        case .master: return 2.2
        }
    }

    static func forStreak(_ streak: Int) -> HideAndSeekDifficulty {
        if streak <= 1 { return .standard }
        if streak <= 3 { return .tricky }
        return .master
    }
}

enum MiniGameGrade: String, Codable {
    case s = "S"
    case a = "A"
    case b = "B"
    case c = "C"
}

enum HideAndSeekBadge: String, Codable, CaseIterable {
    case eagleEye
    case windowFlipper
    case clutchClear
    case streakMaster
    case multiScreenHunter

    var title: String {
        switch self {
        case .eagleEye: return L10n.tr("火眼金睛", en: "Eagle Eye", ja: "千里眼")
        case .windowFlipper: return L10n.tr("掀盖大师", en: "Window Flipper", ja: "ウィンドウめくり名人")
        case .clutchClear: return L10n.tr("极限绝杀", en: "Clutch Clear", ja: "ギリギリクリア")
        case .streakMaster: return L10n.tr("五连胜王", en: "5-Win Streak", ja: "5連勝王")
        case .multiScreenHunter: return L10n.tr("跨屏猎手", en: "Multi-Display Hunter", ja: "マルチ画面ハンター")
        }
    }

    var detail: String {
        switch self {
        case .eagleEye:
            return L10n.tr("100% 命中零空点全清",
                           en: "Clear a round with 100% click accuracy",
                           ja: "ミスクリックなしの100%命中でクリア")
        case .windowFlipper:
            return L10n.tr("通过移动或最小化窗口惊出并抓获宠物",
                           en: "Flush out and catch a pet by moving or minimizing a window",
                           ja: "ウィンドウを移動・最小化して仲間を驚かせて捕獲")
        case .clutchClear:
            return L10n.tr("在最后 1.5 秒内惊险全清",
                           en: "Clear all pets with less than 1.5s left",
                           ja: "残り1.5秒以内で全匹キャッチしてクリア")
        case .streakMaster:
            return L10n.tr("窗口捉迷藏达成 5 连胜",
                           en: "Reach a 5-win streak in Window Hide & Seek",
                           ja: "ウィンドウかくれんぼで5連勝を達成")
        case .multiScreenHunter:
            return L10n.tr("在多块屏幕环境下全清一局",
                           en: "Clear a round across multiple displays",
                           ja: "マルチディスプレイ環境で1ラウンドクリア")
        }
    }
}

struct HideAndSeekPetParticipation: Equatable {
    let petID: String
    let caught: Bool
    let hiddenDuration: Double
    let caughtElapsed: Double?
}

struct HideAndSeekRoundRecord: Codable, Equatable, Identifiable {
    let id: UUID
    let playedAt: Date
    let difficulty: HideAndSeekDifficulty
    let totalPets: Int
    let foundPets: Int
    let cleared: Bool
    let durationSeconds: Double
    let clicks: Int
    let hits: Int
    let maxCombo: Int
    let windowFlushCatches: Int
    let screenCount: Int
    let grade: MiniGameGrade
    let mvpPetID: String?
    let isNewBest: Bool

    var accuracy: Double {
        guard clicks > 0 else { return hits > 0 ? 1.0 : 0.0 }
        return min(1.0, Double(hits) / Double(clicks))
    }
}

struct HideAndSeekPetStat: Codable, Equatable {
    let petID: String
    var roundsHidden: Int = 0
    var escapedCount: Int = 0
    var caughtCount: Int = 0
    var totalHiddenSeconds: Double = 0
    var fastestCaughtSeconds: Double?

    var escapeRate: Double {
        guard roundsHidden > 0 else { return 0 }
        return Double(escapedCount) / Double(roundsHidden)
    }

    var averageHiddenSeconds: Double {
        guard roundsHidden > 0 else { return 0 }
        return totalHiddenSeconds / Double(roundsHidden)
    }
}

struct HideAndSeekStats: Codable, Equatable {
    static let maxRecentRounds = 20

    var totalRounds: Int = 0
    var clearedRounds: Int = 0
    var currentStreak: Int = 0
    var bestStreak: Int = 0
    var bestClearSeconds: Double?
    var bestClearPetCount: Int = 0
    var maxFoundInRound: Int = 0
    var totalWindowFlushCatches: Int = 0
    var unlockedBadges: [HideAndSeekBadge] = []
    var petStats: [String: HideAndSeekPetStat] = [:]
    var recentRounds: [HideAndSeekRoundRecord] = []
    /// `nil` means difficulty automatically escalates with `currentStreak`.
    var preferredDifficulty: HideAndSeekDifficulty? = nil

    var winRate: Double {
        guard totalRounds > 0 else { return 0 }
        return Double(clearedRounds) / Double(totalRounds)
    }

    var nextAutoDifficulty: HideAndSeekDifficulty {
        preferredDifficulty ?? HideAndSeekDifficulty.forStreak(currentStreak)
    }

    var rankedPetStats: [HideAndSeekPetStat] {
        petStats.values.sorted { lhs, rhs in
            if lhs.escapedCount != rhs.escapedCount {
                return lhs.escapedCount > rhs.escapedCount
            }
            if abs(lhs.averageHiddenSeconds - rhs.averageHiddenSeconds) > 0.05 {
                return lhs.averageHiddenSeconds > rhs.averageHiddenSeconds
            }
            return lhs.petID < rhs.petID
        }
    }

    var hideKingPetStat: HideAndSeekPetStat? {
        rankedPetStats.first { $0.roundsHidden > 0 }
    }

    var mostExposedPetStat: HideAndSeekPetStat? {
        let caughtPets = petStats.values.filter { $0.caughtCount > 0 }
        return caughtPets.min { lhs, rhs in
            let lAvg = lhs.averageHiddenSeconds
            let rAvg = rhs.averageHiddenSeconds
            if abs(lAvg - rAvg) > 0.05 {
                return lAvg < rAvg
            }
            return lhs.petID < rhs.petID
        }
    }
}

private struct PersistedMiniGameRecords: Codable {
    var schemaVersion: Int = 3
    var hideAndSeek: HideAndSeekStats = HideAndSeekStats()
    var petPinball: PetPinballStats = PetPinballStats()
    var slingshotDefense: SlingshotDefenseStats = SlingshotDefenseStats()

    init(
        schemaVersion: Int = 3,
        hideAndSeek: HideAndSeekStats = HideAndSeekStats(),
        petPinball: PetPinballStats = PetPinballStats(),
        slingshotDefense: SlingshotDefenseStats = SlingshotDefenseStats()
    ) {
        self.schemaVersion = schemaVersion
        self.hideAndSeek = hideAndSeek
        self.petPinball = petPinball
        self.slingshotDefense = slingshotDefense
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        hideAndSeek = try c.decodeIfPresent(HideAndSeekStats.self, forKey: .hideAndSeek) ?? HideAndSeekStats()
        petPinball = try c.decodeIfPresent(PetPinballStats.self, forKey: .petPinball) ?? PetPinballStats()
        slingshotDefense = try c.decodeIfPresent(SlingshotDefenseStats.self, forKey: .slingshotDefense) ?? SlingshotDefenseStats()
    }
}

/// Difficulty ladder for Pet Pinball survival: higher tiers move faster and ramp speed harder on every bounce.
enum PetPinballDifficulty: String, Codable, CaseIterable, Comparable {
    case standard
    case tricky
    case master

    static func < (lhs: PetPinballDifficulty, rhs: PetPinballDifficulty) -> Bool {
        lhs.rank < rhs.rank
    }

    var rank: Int {
        switch self {
        case .standard: return 0
        case .tricky: return 1
        case .master: return 2
        }
    }

    var label: String {
        switch self {
        case .standard: return L10n.tr("轻松弹跳", en: "Casual", ja: "かんたん")
        case .tricky: return L10n.tr("进阶弹射", en: "Tricky", ja: "ふつう")
        case .master: return L10n.tr("大师乱斗", en: "Master", ja: "マスター")
        }
    }

    var gravity: CGFloat {
        switch self {
        case .standard: return 460
        case .tricky: return 680
        case .master: return 920
        }
    }

    var launchSpeed: CGFloat {
        switch self {
        case .standard: return 380
        case .tricky: return 460
        case .master: return 540
        }
    }

    var targetBounceHeightFraction: CGFloat {
        switch self {
        case .standard: return 0.76
        case .tricky: return 0.80
        case .master: return 0.84
        }
    }

    var apexRiseSeconds: CGFloat {
        switch self {
        case .standard: return 1.72
        case .tricky: return 1.44
        case .master: return 1.20
        }
    }

    var windowBoost: CGFloat {
        switch self {
        case .standard: return 1.03
        case .tricky: return 1.05
        case .master: return 1.07
        }
    }

    var cornerBoost: CGFloat {
        switch self {
        case .standard: return 1.08
        case .tricky: return 1.11
        case .master: return 1.14
        }
    }

    var petCollisionBoost: CGFloat {
        switch self {
        case .standard: return 1.06
        case .tricky: return 1.09
        case .master: return 1.12
        }
    }

    var starBoost: CGFloat {
        switch self {
        case .standard: return 1.14
        case .tricky: return 1.18
        case .master: return 1.22
        }
    }

    var cloudSlowFactor: CGFloat {
        switch self {
        case .standard: return 0.74
        case .tricky: return 0.76
        case .master: return 0.78
        }
    }

    var maxSpeed: CGFloat {
        switch self {
        case .standard: return 780
        case .tricky: return 960
        case .master: return 1180
        }
    }

    var maxSpeedMultiplier: CGFloat {
        switch self {
        case .standard: return 1.22
        case .tricky: return 1.32
        case .master: return 1.42
        }
    }

    var waveInterval: Double {
        switch self {
        case .standard: return 10.5
        case .tricky: return 8.5
        case .master: return 6.8
        }
    }

    var waveBounceThreshold: Int {
        switch self {
        case .standard: return 14
        case .tricky: return 11
        case .master: return 9
        }
    }

    var paddleBaseWidth: CGFloat {
        switch self {
        case .standard: return 220
        case .tricky: return 196
        case .master: return 172
        }
    }

    var paddleMinWidth: CGFloat {
        switch self {
        case .standard: return 108
        case .tricky: return 96
        case .master: return 86
        }
    }

    var paddleShrinkDuration: Double {
        switch self {
        case .standard: return 65.0
        case .tricky: return 55.0
        case .master: return 45.0
        }
    }

    var streakQualifySeconds: Double {
        switch self {
        case .standard: return 18.0
        case .tricky: return 22.0
        case .master: return 26.0
        }
    }

    static func forStreak(_ streak: Int) -> PetPinballDifficulty {
        if streak <= 1 { return .standard }
        if streak <= 3 { return .tricky }
        return .master
    }
}

struct PetPinballPetParticipation: Equatable {
    let petID: String
    let airborneSeconds: Double
    let windowHits: Int
    let petCollisions: Int
    let paddleSaves: Int
    let dropped: Bool
}

/// Playable rule modes for Pet Pinball.
enum PetPinballMode: String, Codable, CaseIterable {
    /// Classic 1-life survival: first pet to hit the floor ends the round.
    case allHands
    /// Survivor mode: keep playing as long as at least 1 pet stays airborne, with combo revives.
    case lastPaw

    var label: String {
        switch self {
        case .allHands: return L10n.tr("全员护航", en: "All-Hands", ja: "全員キープ")
        case .lastPaw: return L10n.tr("最后团子", en: "Last Paw", ja: "最後の1匹")
        }
    }

    var descriptionText: String {
        switch self {
        case .allHands:
            return L10n.tr("任意一只落地即结束，考验全员控场",
                           en: "First drop ends the run—keep everyone aloft",
                           ja: "1匹でも落ちたら終了・全員キープ勝負")
        case .lastPaw:
            return L10n.tr("剩 1 只也能继续，连击满 12 可复活落地伙伴",
                           en: "Play until the last paw drops; +12 combo revives a buddy",
                           ja: "最後の1匹まで続行・12コンボで落下した仲間が復活")
        }
    }

    var otherMode: PetPinballMode {
        switch self {
        case .allHands: return .lastPaw
        case .lastPaw: return .allHands
        }
    }

    var iconEmoji: String {
        switch self {
        case .allHands: return "🎈"
        case .lastPaw: return "🏆"
        }
    }
}

struct PetPinballRoundRecord: Codable, Equatable, Identifiable {
    let id: UUID
    let playedAt: Date
    let mode: PetPinballMode
    let difficulty: PetPinballDifficulty
    let totalPets: Int
    let peakAirbornePets: Int
    let survivalSeconds: Double
    let maxCombo: Int
    let windowHits: Int
    let petCollisions: Int
    let clutchSaves: Int
    let revives: Int
    let lastStandingSeconds: Double
    let grade: MiniGameGrade
    let mvpPetID: String?
    let droppedPetID: String?
    let isNewBest: Bool

    init(
        id: UUID,
        playedAt: Date,
        mode: PetPinballMode = .allHands,
        difficulty: PetPinballDifficulty,
        totalPets: Int,
        peakAirbornePets: Int,
        survivalSeconds: Double,
        maxCombo: Int,
        windowHits: Int,
        petCollisions: Int,
        clutchSaves: Int,
        revives: Int = 0,
        lastStandingSeconds: Double = 0,
        grade: MiniGameGrade,
        mvpPetID: String?,
        droppedPetID: String?,
        isNewBest: Bool
    ) {
        self.id = id
        self.playedAt = playedAt
        self.mode = mode
        self.difficulty = difficulty
        self.totalPets = totalPets
        self.peakAirbornePets = peakAirbornePets
        self.survivalSeconds = survivalSeconds
        self.maxCombo = maxCombo
        self.windowHits = windowHits
        self.petCollisions = petCollisions
        self.clutchSaves = clutchSaves
        self.revives = revives
        self.lastStandingSeconds = lastStandingSeconds
        self.grade = grade
        self.mvpPetID = mvpPetID
        self.droppedPetID = droppedPetID
        self.isNewBest = isNewBest
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        playedAt = try c.decode(Date.self, forKey: .playedAt)
        mode = try c.decodeIfPresent(PetPinballMode.self, forKey: .mode) ?? .allHands
        difficulty = try c.decode(PetPinballDifficulty.self, forKey: .difficulty)
        totalPets = try c.decode(Int.self, forKey: .totalPets)
        peakAirbornePets = try c.decode(Int.self, forKey: .peakAirbornePets)
        survivalSeconds = try c.decode(Double.self, forKey: .survivalSeconds)
        maxCombo = try c.decode(Int.self, forKey: .maxCombo)
        windowHits = try c.decode(Int.self, forKey: .windowHits)
        petCollisions = try c.decode(Int.self, forKey: .petCollisions)
        clutchSaves = try c.decode(Int.self, forKey: .clutchSaves)
        revives = try c.decodeIfPresent(Int.self, forKey: .revives) ?? 0
        lastStandingSeconds = try c.decodeIfPresent(Double.self, forKey: .lastStandingSeconds) ?? 0
        grade = try c.decode(MiniGameGrade.self, forKey: .grade)
        mvpPetID = try c.decodeIfPresent(String.self, forKey: .mvpPetID)
        droppedPetID = try c.decodeIfPresent(String.self, forKey: .droppedPetID)
        isNewBest = try c.decode(Bool.self, forKey: .isNewBest)
    }
}

struct PetPinballPetStat: Codable, Equatable {
    let petID: String
    var roundsPlayed: Int = 0
    var totalAirborneSeconds: Double = 0
    var bestAirborneSeconds: Double = 0
    var windowHits: Int = 0
    var petCollisions: Int = 0
    var paddleSaves: Int = 0
    var droppedCount: Int = 0
}

struct PetPinballStats: Codable, Equatable {
    static let maxRecentRounds = 20

    var totalRounds: Int = 0
    var currentStreak: Int = 0
    var bestStreak: Int = 0
    /// Best survival time in Classic All-Hands mode.
    var bestSurvivalSeconds: Double?
    var bestSurvivalPetCount: Int = 0
    var maxSimultaneousPets: Int = 0
    var maxBounceCombo: Int = 0
    var totalWindowHits: Int = 0
    var totalPetCollisions: Int = 0
    var totalClutchSaves: Int = 0
    /// Mode-specific records for Last Paw Standing (Survivor) mode.
    var lastPawRounds: Int = 0
    var bestLastPawSeconds: Double?
    var bestLastPawPetCount: Int = 0
    var bestLastStandingSeconds: Double = 0
    var totalRevives: Int = 0
    var allHandsBestGrade: MiniGameGrade?
    var lastPawBestGrade: MiniGameGrade?
    var preferredMode: PetPinballMode = .allHands
    var petStats: [String: PetPinballPetStat] = [:]
    var recentRounds: [PetPinballRoundRecord] = []
    /// `nil` means difficulty automatically escalates with `currentStreak`.
    var preferredDifficulty: PetPinballDifficulty? = nil

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalRounds = try c.decodeIfPresent(Int.self, forKey: .totalRounds) ?? 0
        currentStreak = try c.decodeIfPresent(Int.self, forKey: .currentStreak) ?? 0
        bestStreak = try c.decodeIfPresent(Int.self, forKey: .bestStreak) ?? 0
        bestSurvivalSeconds = try c.decodeIfPresent(Double.self, forKey: .bestSurvivalSeconds)
        bestSurvivalPetCount = try c.decodeIfPresent(Int.self, forKey: .bestSurvivalPetCount) ?? 0
        maxSimultaneousPets = try c.decodeIfPresent(Int.self, forKey: .maxSimultaneousPets) ?? 0
        maxBounceCombo = try c.decodeIfPresent(Int.self, forKey: .maxBounceCombo) ?? 0
        totalWindowHits = try c.decodeIfPresent(Int.self, forKey: .totalWindowHits) ?? 0
        totalPetCollisions = try c.decodeIfPresent(Int.self, forKey: .totalPetCollisions) ?? 0
        totalClutchSaves = try c.decodeIfPresent(Int.self, forKey: .totalClutchSaves) ?? 0
        lastPawRounds = try c.decodeIfPresent(Int.self, forKey: .lastPawRounds) ?? 0
        bestLastPawSeconds = try c.decodeIfPresent(Double.self, forKey: .bestLastPawSeconds)
        bestLastPawPetCount = try c.decodeIfPresent(Int.self, forKey: .bestLastPawPetCount) ?? 0
        bestLastStandingSeconds = try c.decodeIfPresent(Double.self, forKey: .bestLastStandingSeconds) ?? 0
        totalRevives = try c.decodeIfPresent(Int.self, forKey: .totalRevives) ?? 0
        allHandsBestGrade = try c.decodeIfPresent(MiniGameGrade.self, forKey: .allHandsBestGrade)
        lastPawBestGrade = try c.decodeIfPresent(MiniGameGrade.self, forKey: .lastPawBestGrade)
        preferredMode = try c.decodeIfPresent(PetPinballMode.self, forKey: .preferredMode) ?? .allHands
        petStats = try c.decodeIfPresent([String: PetPinballPetStat].self, forKey: .petStats) ?? [:]
        recentRounds = try c.decodeIfPresent([PetPinballRoundRecord].self, forKey: .recentRounds) ?? []
        preferredDifficulty = try c.decodeIfPresent(PetPinballDifficulty.self, forKey: .preferredDifficulty)
    }

    var allHandsRounds: Int {
        max(0, totalRounds - lastPawRounds)
    }

    static func gradeRank(_ grade: MiniGameGrade?) -> Int {
        switch grade {
        case .s: return 4
        case .a: return 3
        case .b: return 2
        case .c: return 1
        case nil: return 0
        }
    }

    var nextAutoDifficulty: PetPinballDifficulty {
        preferredDifficulty ?? PetPinballDifficulty.forStreak(currentStreak)
    }

    var rankedPetStats: [PetPinballPetStat] {
        petStats.values.sorted { lhs, rhs in
            if abs(lhs.totalAirborneSeconds - rhs.totalAirborneSeconds) > 0.05 {
                return lhs.totalAirborneSeconds > rhs.totalAirborneSeconds
            }
            if abs(lhs.bestAirborneSeconds - rhs.bestAirborneSeconds) > 0.05 {
                return lhs.bestAirborneSeconds > rhs.bestAirborneSeconds
            }
            return lhs.petID < rhs.petID
        }
    }

    var airborneKingPetStat: PetPinballPetStat? {
        rankedPetStats.first { $0.roundsPlayed > 0 }
    }

    var bumperChampPetStat: PetPinballPetStat? {
        petStats.values
            .filter { $0.petCollisions > 0 }
            .max { lhs, rhs in
                if lhs.petCollisions != rhs.petCollisions {
                    return lhs.petCollisions < rhs.petCollisions
                }
                return lhs.petID > rhs.petID
            }
    }
}

struct SlingshotDefensePetParticipation: Equatable {
    let petID: String
    let launches: Int
    let hits: Int
    let kills: Int
    let specialsUsed: Int
    let armorShatters: Int
}

struct SlingshotDefenseRoundRecord: Codable, Equatable, Identifiable {
    let id: UUID
    let playedAt: Date
    /// `"snow"` or `"sunny"`.
    let theme: String
    let dualSide: Bool
    let totalPets: Int
    let score: Int
    let kills: Int
    let maxCombo: Int
    let survivedSeconds: Double
    let bucketShatters: Int
    let balloonCrushes: Int
    let suppliesPopped: Int
    let specialsUsed: Int
    let grade: MiniGameGrade
    let mvpPetID: String?
    let isNewBest: Bool
}

struct SlingshotDefensePetStat: Codable, Equatable {
    let petID: String
    var roundsPlayed: Int = 0
    var launches: Int = 0
    var hits: Int = 0
    var kills: Int = 0
    var specialsUsed: Int = 0
    var armorShatters: Int = 0
    var bestRoundKills: Int = 0
}

struct SlingshotDefenseStats: Codable, Equatable {
    static let maxRecentRounds = 20

    var totalRounds: Int = 0
    var bestScore: Int = 0
    var bestKills: Int = 0
    var bestCombo: Int = 0
    var bestSurvivedSeconds: Double = 0
    var totalKills: Int = 0
    var totalBucketShatters: Int = 0
    var totalBalloonCrushes: Int = 0
    var totalSuppliesPopped: Int = 0
    var totalSpecialsUsed: Int = 0
    var dualSideRounds: Int = 0
    var dualSideBestScore: Int = 0
    var bestGrade: MiniGameGrade? = nil
    var petStats: [String: SlingshotDefensePetStat] = [:]
    var recentRounds: [SlingshotDefenseRoundRecord] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalRounds = try c.decodeIfPresent(Int.self, forKey: .totalRounds) ?? 0
        bestScore = try c.decodeIfPresent(Int.self, forKey: .bestScore) ?? 0
        bestKills = try c.decodeIfPresent(Int.self, forKey: .bestKills) ?? 0
        bestCombo = try c.decodeIfPresent(Int.self, forKey: .bestCombo) ?? 0
        bestSurvivedSeconds = try c.decodeIfPresent(Double.self, forKey: .bestSurvivedSeconds) ?? 0
        totalKills = try c.decodeIfPresent(Int.self, forKey: .totalKills) ?? 0
        totalBucketShatters = try c.decodeIfPresent(Int.self, forKey: .totalBucketShatters) ?? 0
        totalBalloonCrushes = try c.decodeIfPresent(Int.self, forKey: .totalBalloonCrushes) ?? 0
        totalSuppliesPopped = try c.decodeIfPresent(Int.self, forKey: .totalSuppliesPopped) ?? 0
        totalSpecialsUsed = try c.decodeIfPresent(Int.self, forKey: .totalSpecialsUsed) ?? 0
        dualSideRounds = try c.decodeIfPresent(Int.self, forKey: .dualSideRounds) ?? 0
        dualSideBestScore = try c.decodeIfPresent(Int.self, forKey: .dualSideBestScore) ?? 0
        bestGrade = try c.decodeIfPresent(MiniGameGrade.self, forKey: .bestGrade)
        petStats = try c.decodeIfPresent([String: SlingshotDefensePetStat].self, forKey: .petStats) ?? [:]
        recentRounds = try c.decodeIfPresent([SlingshotDefenseRoundRecord].self, forKey: .recentRounds) ?? []
    }

    var rankedPetStats: [SlingshotDefensePetStat] {
        petStats.values.sorted { lhs, rhs in
            if lhs.kills != rhs.kills { return lhs.kills > rhs.kills }
            if lhs.hits != rhs.hits { return lhs.hits > rhs.hits }
            if lhs.specialsUsed != rhs.specialsUsed { return lhs.specialsUsed > rhs.specialsUsed }
            return lhs.petID < rhs.petID
        }
    }

    var aceDefenderPetStat: SlingshotDefensePetStat? {
        rankedPetStats.first { $0.kills > 0 }
    }

    var specialMasterPetStat: SlingshotDefensePetStat? {
        petStats.values
            .filter { $0.specialsUsed > 0 }
            .max { lhs, rhs in
                if lhs.specialsUsed != rhs.specialsUsed { return lhs.specialsUsed < rhs.specialsUsed }
                return lhs.petID > rhs.petID
            }
    }
}

/// Persistent mini-game archive stored cleanly alongside the user's PawHerd support files.
final class MiniGameRecordStore {
    let fileURL: URL
    private(set) var hideAndSeek: HideAndSeekStats
    private(set) var petPinball: PetPinballStats
    private(set) var slingshotDefense: SlingshotDefenseStats
    var onChange: (() -> Void)?

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultFileURL()
        self.hideAndSeek = HideAndSeekStats()
        self.petPinball = PetPinballStats()
        self.slingshotDefense = SlingshotDefenseStats()
        load()
    }

    static func defaultFileURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport
            .appendingPathComponent("PawHerd", isDirectory: true)
            .appendingPathComponent("minigame-records.json")
    }

    func setPreferredDifficulty(_ difficulty: HideAndSeekDifficulty?) {
        hideAndSeek.preferredDifficulty = difficulty
        save()
        onChange?()
    }

    func setPetPinballPreferredDifficulty(_ difficulty: PetPinballDifficulty?) {
        petPinball.preferredDifficulty = difficulty
        save()
        onChange?()
    }

    func setPetPinballPreferredMode(_ mode: PetPinballMode) {
        guard petPinball.preferredMode != mode else { return }
        petPinball.preferredMode = mode
        save()
        onChange?()
    }

    @discardableResult
    func recordHideAndSeekRound(
        difficulty: HideAndSeekDifficulty,
        totalPets: Int,
        foundPets: Int,
        cleared: Bool,
        durationSeconds: Double,
        clicks: Int,
        hits: Int,
        maxCombo: Int,
        windowFlushCatches: Int,
        screenCount: Int,
        participations: [HideAndSeekPetParticipation],
        playedAt: Date = Date()
    ) -> (record: HideAndSeekRoundRecord, newlyUnlockedBadges: [HideAndSeekBadge]) {
        let clampedDuration = max(0.1, min(20.0, durationSeconds))
        let safeClicks = max(clicks, hits)
        let accuracy = safeClicks > 0 ? Double(hits) / Double(safeClicks) : (cleared ? 1.0 : 0.0)

        let grade: MiniGameGrade
        if cleared && clampedDuration <= 11.0 && accuracy >= 0.85 {
            grade = .s
        } else if cleared && clampedDuration <= 16.0 {
            grade = .a
        } else if cleared || (totalPets > 0 && Double(foundPets) / Double(totalPets) >= 0.6) {
            grade = .b
        } else {
            grade = .c
        }

        var isNewBest = false
        if cleared {
            if let prevBest = hideAndSeek.bestClearSeconds {
                if clampedDuration < prevBest - 0.01 {
                    isNewBest = true
                    hideAndSeek.bestClearSeconds = clampedDuration
                    hideAndSeek.bestClearPetCount = totalPets
                }
            } else {
                isNewBest = true
                hideAndSeek.bestClearSeconds = clampedDuration
                hideAndSeek.bestClearPetCount = totalPets
            }
        }

        hideAndSeek.totalRounds += 1
        if cleared {
            hideAndSeek.clearedRounds += 1
            hideAndSeek.currentStreak += 1
            hideAndSeek.bestStreak = max(hideAndSeek.bestStreak, hideAndSeek.currentStreak)
        } else {
            hideAndSeek.currentStreak = 0
        }
        hideAndSeek.maxFoundInRound = max(hideAndSeek.maxFoundInRound, foundPets)
        hideAndSeek.totalWindowFlushCatches += windowFlushCatches

        for entry in participations {
            var stat = hideAndSeek.petStats[entry.petID] ?? HideAndSeekPetStat(petID: entry.petID)
            stat.roundsHidden += 1
            stat.totalHiddenSeconds += max(0, entry.hiddenDuration)
            if entry.caught {
                stat.caughtCount += 1
                if let t = entry.caughtElapsed {
                    if let prev = stat.fastestCaughtSeconds {
                        stat.fastestCaughtSeconds = min(prev, t)
                    } else {
                        stat.fastestCaughtSeconds = t
                    }
                }
            } else {
                stat.escapedCount += 1
            }
            hideAndSeek.petStats[entry.petID] = stat
        }

        let mvpPetID = participations.sorted { lhs, rhs in
            if lhs.caught != rhs.caught { return !lhs.caught }
            if abs(lhs.hiddenDuration - rhs.hiddenDuration) > 0.05 {
                return lhs.hiddenDuration > rhs.hiddenDuration
            }
            return lhs.petID < rhs.petID
        }.first?.petID

        var newlyUnlocked: [HideAndSeekBadge] = []
        func unlock(_ badge: HideAndSeekBadge) {
            guard !hideAndSeek.unlockedBadges.contains(badge) else { return }
            hideAndSeek.unlockedBadges.append(badge)
            newlyUnlocked.append(badge)
        }

        if cleared && safeClicks > 0 && hits == safeClicks && foundPets > 0 {
            unlock(.eagleEye)
        }
        if windowFlushCatches > 0 {
            unlock(.windowFlipper)
        }
        if cleared && clampedDuration >= 18.5 {
            unlock(.clutchClear)
        }
        if hideAndSeek.currentStreak >= 5 {
            unlock(.streakMaster)
        }
        if cleared && screenCount > 1 {
            unlock(.multiScreenHunter)
        }

        let record = HideAndSeekRoundRecord(
            id: UUID(),
            playedAt: playedAt,
            difficulty: difficulty,
            totalPets: totalPets,
            foundPets: foundPets,
            cleared: cleared,
            durationSeconds: clampedDuration,
            clicks: safeClicks,
            hits: hits,
            maxCombo: maxCombo,
            windowFlushCatches: windowFlushCatches,
            screenCount: screenCount,
            grade: grade,
            mvpPetID: mvpPetID,
            isNewBest: isNewBest
        )
        hideAndSeek.recentRounds.insert(record, at: 0)
        if hideAndSeek.recentRounds.count > HideAndSeekStats.maxRecentRounds {
            hideAndSeek.recentRounds.removeSubrange(HideAndSeekStats.maxRecentRounds...)
        }

        save()
        onChange?()
        return (record, newlyUnlocked)
    }

    func resetHideAndSeekRecords() {
        let keptDifficulty = hideAndSeek.preferredDifficulty
        hideAndSeek = HideAndSeekStats()
        hideAndSeek.preferredDifficulty = keptDifficulty
        save()
        onChange?()
    }

    @discardableResult
    func recordPetPinballRound(
        mode: PetPinballMode = .allHands,
        difficulty: PetPinballDifficulty,
        totalPets: Int,
        peakAirbornePets: Int,
        fullAirborneSeconds: Double,
        survivalSeconds: Double,
        maxCombo: Int,
        windowHits: Int,
        petCollisions: Int,
        clutchSaves: Int,
        revives: Int = 0,
        lastStandingSeconds: Double = 0,
        droppedPetID: String?,
        participations: [PetPinballPetParticipation],
        playedAt: Date = Date()
    ) -> PetPinballRoundRecord {
        let clampedSurvival = max(0.1, survivalSeconds)
        let grade: MiniGameGrade
        switch mode {
        case .allHands:
            if clampedSurvival >= 45.0 || fullAirborneSeconds >= 10.0 {
                grade = .s
            } else if clampedSurvival >= 28.0 {
                grade = .a
            } else if clampedSurvival >= 15.0 {
                grade = .b
            } else {
                grade = .c
            }
        case .lastPaw:
            if clampedSurvival >= 65.0 || (clampedSurvival >= 48.0 && revives >= 1) {
                grade = .s
            } else if clampedSurvival >= 42.0 {
                grade = .a
            } else if clampedSurvival >= 24.0 {
                grade = .b
            } else {
                grade = .c
            }
        }

        var isNewBest = false
        switch mode {
        case .allHands:
            if let prevBest = petPinball.bestSurvivalSeconds {
                if clampedSurvival > prevBest + 0.05 {
                    isNewBest = true
                    petPinball.bestSurvivalSeconds = clampedSurvival
                    petPinball.bestSurvivalPetCount = peakAirbornePets
                }
            } else {
                isNewBest = true
                petPinball.bestSurvivalSeconds = clampedSurvival
                petPinball.bestSurvivalPetCount = peakAirbornePets
            }
            if PetPinballStats.gradeRank(grade) > PetPinballStats.gradeRank(petPinball.allHandsBestGrade) {
                petPinball.allHandsBestGrade = grade
            }
        case .lastPaw:
            petPinball.lastPawRounds += 1
            if let prevBest = petPinball.bestLastPawSeconds {
                if clampedSurvival > prevBest + 0.05 {
                    isNewBest = true
                    petPinball.bestLastPawSeconds = clampedSurvival
                    petPinball.bestLastPawPetCount = peakAirbornePets
                }
            } else {
                isNewBest = true
                petPinball.bestLastPawSeconds = clampedSurvival
                petPinball.bestLastPawPetCount = peakAirbornePets
            }
            petPinball.bestLastStandingSeconds = max(petPinball.bestLastStandingSeconds, lastStandingSeconds)
            petPinball.totalRevives += max(0, revives)
            if PetPinballStats.gradeRank(grade) > PetPinballStats.gradeRank(petPinball.lastPawBestGrade) {
                petPinball.lastPawBestGrade = grade
            }
        }

        petPinball.totalRounds += 1
        let qualifyThreshold = mode == .lastPaw ? difficulty.streakQualifySeconds * 1.4 : difficulty.streakQualifySeconds
        if clampedSurvival >= qualifyThreshold {
            petPinball.currentStreak += 1
            petPinball.bestStreak = max(petPinball.bestStreak, petPinball.currentStreak)
        } else {
            petPinball.currentStreak = 0
        }
        petPinball.maxSimultaneousPets = max(petPinball.maxSimultaneousPets, peakAirbornePets)
        petPinball.maxBounceCombo = max(petPinball.maxBounceCombo, maxCombo)
        petPinball.totalWindowHits += windowHits
        petPinball.totalPetCollisions += petCollisions
        petPinball.totalClutchSaves += clutchSaves

        for entry in participations {
            var stat = petPinball.petStats[entry.petID] ?? PetPinballPetStat(petID: entry.petID)
            stat.roundsPlayed += 1
            stat.totalAirborneSeconds += max(0, entry.airborneSeconds)
            stat.bestAirborneSeconds = max(stat.bestAirborneSeconds, entry.airborneSeconds)
            stat.windowHits += entry.windowHits
            stat.petCollisions += entry.petCollisions
            stat.paddleSaves += entry.paddleSaves
            if entry.dropped {
                stat.droppedCount += 1
            }
            petPinball.petStats[entry.petID] = stat
        }

        let mvpPetID = participations.sorted { lhs, rhs in
            if abs(lhs.airborneSeconds - rhs.airborneSeconds) > 0.05 {
                return lhs.airborneSeconds > rhs.airborneSeconds
            }
            let lhsImpact = lhs.windowHits + lhs.petCollisions
            let rhsImpact = rhs.windowHits + rhs.petCollisions
            if lhsImpact != rhsImpact {
                return lhsImpact > rhsImpact
            }
            return lhs.petID < rhs.petID
        }.first?.petID

        let record = PetPinballRoundRecord(
            id: UUID(),
            playedAt: playedAt,
            mode: mode,
            difficulty: difficulty,
            totalPets: totalPets,
            peakAirbornePets: peakAirbornePets,
            survivalSeconds: clampedSurvival,
            maxCombo: maxCombo,
            windowHits: windowHits,
            petCollisions: petCollisions,
            clutchSaves: clutchSaves,
            revives: revives,
            lastStandingSeconds: lastStandingSeconds,
            grade: grade,
            mvpPetID: mvpPetID,
            droppedPetID: droppedPetID,
            isNewBest: isNewBest
        )
        petPinball.recentRounds.insert(record, at: 0)
        if petPinball.recentRounds.count > PetPinballStats.maxRecentRounds {
            petPinball.recentRounds.removeSubrange(PetPinballStats.maxRecentRounds...)
        }

        save()
        onChange?()
        return record
    }

    func resetPetPinballRecords() {
        let keptDifficulty = petPinball.preferredDifficulty
        let keptMode = petPinball.preferredMode
        petPinball = PetPinballStats()
        petPinball.preferredDifficulty = keptDifficulty
        petPinball.preferredMode = keptMode
        save()
        onChange?()
    }

    @discardableResult
    func recordSlingshotDefenseRound(
        theme: String,
        dualSide: Bool,
        totalPets: Int,
        score: Int,
        kills: Int,
        maxCombo: Int,
        survivedSeconds: Double,
        bucketShatters: Int,
        balloonCrushes: Int,
        suppliesPopped: Int,
        specialsUsed: Int,
        participations: [SlingshotDefensePetParticipation],
        playedAt: Date = Date()
    ) -> SlingshotDefenseRoundRecord {
        let safeScore = max(0, score)
        let safeKills = max(0, kills)
        let safeCombo = max(0, maxCombo)
        let clampedSurvived = max(0.1, survivedSeconds)

        let grade: MiniGameGrade
        if safeScore >= 1800 {
            grade = .s
        } else if safeScore >= 1000 {
            grade = .a
        } else if safeScore >= 450 {
            grade = .b
        } else {
            grade = .c
        }

        let isNewBest = safeScore > slingshotDefense.bestScore && safeScore > 0
        if isNewBest {
            slingshotDefense.bestScore = safeScore
        }
        slingshotDefense.totalRounds += 1
        slingshotDefense.bestKills = max(slingshotDefense.bestKills, safeKills)
        slingshotDefense.bestCombo = max(slingshotDefense.bestCombo, safeCombo)
        slingshotDefense.bestSurvivedSeconds = max(slingshotDefense.bestSurvivedSeconds, clampedSurvived)
        slingshotDefense.totalKills += safeKills
        slingshotDefense.totalBucketShatters += max(0, bucketShatters)
        slingshotDefense.totalBalloonCrushes += max(0, balloonCrushes)
        slingshotDefense.totalSuppliesPopped += max(0, suppliesPopped)
        slingshotDefense.totalSpecialsUsed += max(0, specialsUsed)
        if dualSide {
            slingshotDefense.dualSideRounds += 1
            slingshotDefense.dualSideBestScore = max(slingshotDefense.dualSideBestScore, safeScore)
        }
        if PetPinballStats.gradeRank(grade) > PetPinballStats.gradeRank(slingshotDefense.bestGrade) {
            slingshotDefense.bestGrade = grade
        }

        for entry in participations {
            var stat = slingshotDefense.petStats[entry.petID] ?? SlingshotDefensePetStat(petID: entry.petID)
            stat.roundsPlayed += 1
            stat.launches += max(0, entry.launches)
            stat.hits += max(0, entry.hits)
            stat.kills += max(0, entry.kills)
            stat.specialsUsed += max(0, entry.specialsUsed)
            stat.armorShatters += max(0, entry.armorShatters)
            stat.bestRoundKills = max(stat.bestRoundKills, entry.kills)
            slingshotDefense.petStats[entry.petID] = stat
        }

        let mvpPetID = participations.sorted { lhs, rhs in
            if lhs.kills != rhs.kills { return lhs.kills > rhs.kills }
            if lhs.hits != rhs.hits { return lhs.hits > rhs.hits }
            if lhs.specialsUsed != rhs.specialsUsed { return lhs.specialsUsed > rhs.specialsUsed }
            if lhs.launches != rhs.launches { return lhs.launches > rhs.launches }
            return lhs.petID < rhs.petID
        }.first?.petID

        let record = SlingshotDefenseRoundRecord(
            id: UUID(),
            playedAt: playedAt,
            theme: theme,
            dualSide: dualSide,
            totalPets: totalPets,
            score: safeScore,
            kills: safeKills,
            maxCombo: safeCombo,
            survivedSeconds: clampedSurvived,
            bucketShatters: max(0, bucketShatters),
            balloonCrushes: max(0, balloonCrushes),
            suppliesPopped: max(0, suppliesPopped),
            specialsUsed: max(0, specialsUsed),
            grade: grade,
            mvpPetID: mvpPetID,
            isNewBest: isNewBest
        )
        slingshotDefense.recentRounds.insert(record, at: 0)
        if slingshotDefense.recentRounds.count > SlingshotDefenseStats.maxRecentRounds {
            slingshotDefense.recentRounds.removeSubrange(SlingshotDefenseStats.maxRecentRounds...)
        }

        save()
        onChange?()
        return record
    }

    func resetSlingshotDefenseRecords() {
        slingshotDefense = SlingshotDefenseStats()
        save()
        onChange?()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode(PersistedMiniGameRecords.self, from: data) else { return }
        hideAndSeek = decoded.hideAndSeek
        petPinball = decoded.petPinball
        slingshotDefense = decoded.slingshotDefense
    }

    private func save() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let payload = PersistedMiniGameRecords(
            schemaVersion: 3,
            hideAndSeek: hideAndSeek,
            petPinball: petPinball,
            slingshotDefense: slingshotDefense
        )
        guard let data = try? encoder.encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
