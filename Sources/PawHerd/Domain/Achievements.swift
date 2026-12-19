import AppKit
import CoreGraphics
import Foundation

/// Internal achievement grouping used for ordering and future extensibility (not shown as a filter bar).
enum AchievementCategory: String, Codable, CaseIterable {
    case collection
    case growth
    case game
}

enum AchievementRarity: String, Codable, CaseIterable {
    case bronze
    case silver
    case gold
    case prismatic

    var label: String {
        switch self {
        case .bronze: return L10n.tr("铜", en: "Bronze", ja: "ブロンズ")
        case .silver: return L10n.tr("银", en: "Silver", ja: "シルバー")
        case .gold: return L10n.tr("金", en: "Gold", ja: "ゴールド")
        case .prismatic: return L10n.tr("彩", en: "Prismatic", ja: "プリズム")
        }
    }

    var fullTitle: String {
        switch self {
        case .bronze: return L10n.tr("铜质勋章", en: "Bronze Medal", ja: "ブロンズ勲章")
        case .silver: return L10n.tr("银质勋章", en: "Silver Medal", ja: "シルバー勲章")
        case .gold: return L10n.tr("金质勋章", en: "Gold Medal", ja: "ゴールド勲章")
        case .prismatic: return L10n.tr("炫彩勋章", en: "Prismatic Medal", ja: "プリズム勲章")
        }
    }

    func accentColor(isDark: Bool) -> NSColor {
        switch self {
        case .bronze: return isDark ? hex("D48A5C") : hex("B86A3B")
        case .silver: return isDark ? hex("B7C8DC") : hex("6B7D92")
        case .gold: return isDark ? hex("F6C644") : hex("D68D18")
        case .prismatic: return isDark ? hex("D48CFF") : hex("9D4EDD")
        }
    }

    func badgeFillColor(isDark: Bool) -> NSColor {
        accentColor(isDark: isDark).withAlphaComponent(isDark ? 0.22 : 0.16)
    }
}

enum AchievementState: String, Codable, Equatable {
    case locked
    case readyToClaim
    case claimed
}

/// 29 permanent achievements across collection, growth, and mini-games using iteration-proof fixed thresholds.
enum AchievementID: String, Codable, CaseIterable {
    // Collection (7)
    case firstEncounter
    case smallRanch
    case livelyDesktop
    case categoryCollector
    case ranchMaster
    case aiSquad
    case ranchLegend

    // Growth & Companionship (6)
    case firstSprout
    case sevenDaysTogether
    case growingStrong
    case thirtyDaysTogether
    case desktopElder
    case hundredDaysTotal

    // Desktop Games · Window Hide & Seek (8)
    case hsFirstClear
    case hsWindowFlipper
    case hsEagleEye
    case hsMultiScreenHunter
    case hsClutchClear
    case hsStreakMaster
    case hsGradeS
    case hsMasterClear

    // Desktop Games · Pet Pinball (11)
    case pbFirstBounce
    case pbClutchSaver
    case pbTripleJuggle
    case pbBumperChaos
    case pbComboMaster
    case pbStreakMaster
    case pbGradeS
    case pbMasterLegend
    case pbLastPawSolo
    case pbClutchRevive
    case pbDualModeMaster

    // Desktop Games · Slingshot Defense (8)
    case sdFirstDefense
    case sdAirSpecial
    case sdArmorBreaker
    case sdBalloonCrush
    case sdComboSniper
    case sdDualFront
    case sdGradeS
    case sdSnackGuardian

    var category: AchievementCategory {
        switch self {
        case .firstEncounter, .smallRanch, .livelyDesktop, .categoryCollector, .ranchMaster, .aiSquad, .ranchLegend:
            return .collection
        case .firstSprout, .sevenDaysTogether, .growingStrong, .thirtyDaysTogether, .desktopElder, .hundredDaysTotal:
            return .growth
        case .hsFirstClear, .hsWindowFlipper, .hsEagleEye, .hsMultiScreenHunter, .hsClutchClear, .hsStreakMaster, .hsGradeS, .hsMasterClear,
             .pbFirstBounce, .pbClutchSaver, .pbTripleJuggle, .pbBumperChaos, .pbComboMaster, .pbStreakMaster, .pbGradeS, .pbMasterLegend,
             .pbLastPawSolo, .pbClutchRevive, .pbDualModeMaster,
             .sdFirstDefense, .sdAirSpecial, .sdArmorBreaker, .sdBalloonCrush, .sdComboSniper, .sdDualFront, .sdGradeS, .sdSnackGuardian:
            return .game
        }
    }

    var rarity: AchievementRarity {
        switch self {
        case .firstEncounter, .smallRanch, .firstSprout, .sevenDaysTogether, .hsFirstClear, .hsWindowFlipper, .pbFirstBounce, .pbClutchSaver, .sdFirstDefense, .sdAirSpecial:
            return .bronze
        case .livelyDesktop, .categoryCollector, .growingStrong, .thirtyDaysTogether, .hsEagleEye, .hsMultiScreenHunter, .pbTripleJuggle, .pbBumperChaos, .pbLastPawSolo, .sdArmorBreaker, .sdBalloonCrush:
            return .silver
        case .ranchMaster, .aiSquad, .desktopElder, .hsClutchClear, .hsStreakMaster, .hsGradeS, .pbComboMaster, .pbStreakMaster, .pbGradeS, .pbClutchRevive, .sdComboSniper, .sdDualFront, .sdGradeS:
            return .gold
        case .ranchLegend, .hundredDaysTotal, .hsMasterClear, .pbMasterLegend, .pbDualModeMaster, .sdSnackGuardian:
            return .prismatic
        }
    }

    var assetName: String {
        switch self {
        case .firstEncounter: return "medal_first_encounter"
        case .smallRanch: return "medal_small_ranch"
        case .livelyDesktop: return "medal_lively_desktop"
        case .categoryCollector: return "medal_category_collector"
        case .ranchMaster: return "medal_ranch_master"
        case .aiSquad: return "medal_ai_squad"
        case .ranchLegend: return "medal_ranch_legend"
        case .firstSprout: return "medal_first_sprout"
        case .sevenDaysTogether: return "medal_seven_days_together"
        case .growingStrong: return "medal_growing_strong"
        case .thirtyDaysTogether: return "medal_thirty_days_together"
        case .desktopElder: return "medal_desktop_elder"
        case .hundredDaysTotal: return "medal_hundred_days_total"
        case .hsFirstClear: return "medal_hs_first_clear"
        case .hsWindowFlipper: return "medal_hs_window_flipper"
        case .hsEagleEye: return "medal_hs_eagle_eye"
        case .hsMultiScreenHunter: return "medal_hs_multi_screen_hunter"
        case .hsClutchClear: return "medal_hs_clutch_clear"
        case .hsStreakMaster: return "medal_hs_streak_master"
        case .hsGradeS: return "medal_hs_grade_s"
        case .hsMasterClear: return "medal_hs_master_clear"
        case .pbFirstBounce: return "medal_pb_first_bounce"
        case .pbClutchSaver: return "medal_pb_clutch_saver"
        case .pbTripleJuggle: return "medal_pb_triple_juggle"
        case .pbBumperChaos: return "medal_pb_bumper_chaos"
        case .pbComboMaster: return "medal_pb_combo_master"
        case .pbStreakMaster: return "medal_pb_streak_master"
        case .pbGradeS: return "medal_pb_grade_s"
        case .pbMasterLegend: return "medal_pb_master_legend"
        case .pbLastPawSolo: return "medal_pb_last_paw_solo"
        case .pbClutchRevive: return "medal_pb_clutch_revive"
        case .pbDualModeMaster: return "medal_pb_dual_mode_master"
        case .sdFirstDefense: return "medal_sd_first_defense"
        case .sdAirSpecial: return "medal_sd_air_special"
        case .sdArmorBreaker: return "medal_sd_armor_breaker"
        case .sdBalloonCrush: return "medal_sd_balloon_crush"
        case .sdComboSniper: return "medal_sd_combo_sniper"
        case .sdDualFront: return "medal_sd_dual_front"
        case .sdGradeS: return "medal_sd_grade_s"
        case .sdSnackGuardian: return "medal_sd_snack_guardian"
        }
    }

    var title: String {
        switch self {
        case .firstEncounter: return L10n.tr("初次偶遇", en: "First Encounter", ja: "はじめての出会い")
        case .smallRanch: return L10n.tr("小小牧场", en: "Cozy Ranch", ja: "ちいさな牧場")
        case .livelyDesktop: return L10n.tr("热闹桌面", en: "Lively Desktop", ja: "にぎやかデスク")
        case .categoryCollector: return L10n.tr("全能藏家", en: "Well-Rounded", ja: "オールラウンダー")
        case .ranchMaster: return L10n.tr("牧场主", en: "Ranch Master", ja: "牧場マスター")
        case .aiSquad: return L10n.tr("AI 战队", en: "AI Squad", ja: "AI スクワッド")
        case .ranchLegend: return L10n.tr("牧场传奇", en: "Ranch Legend", ja: "伝説の牧場主")

        case .firstSprout: return L10n.tr("初露锋芒", en: "First Sprout", ja: "芽生えの季節")
        case .sevenDaysTogether: return L10n.tr("七日相伴", en: "Seven Days", ja: "7日間の相棒")
        case .growingStrong: return L10n.tr("茁壮成长", en: "Growing Strong", ja: "すくすく成長")
        case .thirtyDaysTogether: return L10n.tr("月度挚友", en: "Monthly Pal", ja: "ひと月の親友")
        case .desktopElder: return L10n.tr("桌面元老", en: "Desktop Elder", ja: "デスクトップ長老")
        case .hundredDaysTotal: return L10n.tr("百日同行", en: "100 Days Total", ja: "百日の軌跡")

        case .hsFirstClear: return L10n.tr("捉迷藏新秀", en: "First Clear", ja: "かくれんぼ初勝利")
        case .hsWindowFlipper: return L10n.tr("掀盖大师", en: "Window Flipper", ja: "窓めくり名人")
        case .hsEagleEye: return L10n.tr("火眼金睛", en: "Eagle Eye", ja: "千里眼")
        case .hsMultiScreenHunter: return L10n.tr("跨屏猎手", en: "Multi-Screen", ja: "マルチ画面ハンター")
        case .hsClutchClear: return L10n.tr("极限绝杀", en: "Clutch Clear", ja: "ギリギリクリア")
        case .hsStreakMaster: return L10n.tr("五连胜王", en: "5-Win Streak", ja: "5連勝王")
        case .hsGradeS: return L10n.tr("S 级猎手", en: "S-Rank Hunter", ja: "Sランクハンター")
        case .hsMasterClear: return L10n.tr("大师全清", en: "Master Clear", ja: "マスター全クリア")

        case .pbFirstBounce: return L10n.tr("弹珠初体验", en: "First Bounce", ja: "ピンボール初挑戦")
        case .pbClutchSaver: return L10n.tr("悬崖救球", en: "Clutch Saver", ja: "ギリギリセーブ")
        case .pbTripleJuggle: return L10n.tr("三宠杂耍", en: "Triple Juggle", ja: "トリプルジャグル")
        case .pbBumperChaos: return L10n.tr("碰碰车狂欢", en: "Bumper Chaos", ja: "バンパー乱闘")
        case .pbComboMaster: return L10n.tr("连击弹珠王", en: "Combo Master", ja: "コンボマスター")
        case .pbStreakMaster: return L10n.tr("不败蹦床", en: "Unstoppable", ja: "無敗トランポリン")
        case .pbGradeS: return L10n.tr("S 级弹珠手", en: "S-Rank Pinballer", ja: "Sランクピンボーラー")
        case .pbMasterLegend: return L10n.tr("大师乱斗王", en: "Master Juggler", ja: "マスター乱闘王")
        case .pbLastPawSolo: return L10n.tr("独苗求生", en: "Last Paw Hero", ja: "最後の1匹ヒーロー")
        case .pbClutchRevive: return L10n.tr("绝境返场", en: "Clutch Reviver", ja: "奇跡の復活劇")
        case .pbDualModeMaster: return L10n.tr("双模制霸", en: "Dual-Mode Ace", ja: "両モード制覇")

        case .sdFirstDefense: return L10n.tr("弹弓首秀", en: "First Launch", ja: "パチンコ初防衛")
        case .sdAirSpecial: return L10n.tr("空中特技手", en: "Air Acrobat", ja: "空中特技マスター")
        case .sdArmorBreaker: return L10n.tr("铁桶碎盾者", en: "Bucket Breaker", ja: "バケツ粉砕者")
        case .sdBalloonCrush: return L10n.tr("空降连环砸", en: "Balloon Bomber", ja: "バルーン連鎖落とし")
        case .sdComboSniper: return L10n.tr("连击神射手", en: "Combo Sniper", ja: "コンボスナイパー")
        case .sdDualFront: return L10n.tr("双面防线", en: "Two-Front Guard", ja: "両面ディフェンス")
        case .sdGradeS: return L10n.tr("S 级守卫官", en: "S-Rank Defender", ja: "Sランク防衛官")
        case .sdSnackGuardian: return L10n.tr("零食守护神", en: "Snack Guardian", ja: "おやつ守護神")
        }
    }

    var detail: String {
        switch self {
        case .firstEncounter:
            return L10n.tr("收养第 1 只偶遇伙伴", en: "Adopt your first encountered companion", ja: "最初の偶遇パートナーを1匹お迎えする")
        case .smallRanch:
            return L10n.tr("累计收养 5 只宠物", en: "Adopt a total of 5 companions", ja: "累計5匹のペットをお迎えする")
        case .livelyDesktop:
            return L10n.tr("累计收养 12 只宠物", en: "Adopt a total of 12 companions", ja: "累計12匹のペットをお迎えする")
        case .categoryCollector:
            return L10n.tr("收养的宠物覆盖至少 5 种软件类别", en: "Adopt pets across at least 5 app categories", ja: "5種類以上のアプリカテゴリのペットをお迎えする")
        case .ranchMaster:
            return L10n.tr("累计收养 24 只宠物", en: "Adopt a total of 24 companions", ja: "累計24匹のペットをお迎えする")
        case .aiSquad:
            return L10n.tr("累计收养 5 只 Coding Agent 伙伴", en: "Adopt 5 Coding Agent companions", ja: "Coding Agent の仲間を5匹お迎えする")
        case .ranchLegend:
            return L10n.tr("累计收养 30 只宠物", en: "Adopt a total of 30 companions", ja: "累計30匹のペットをお迎えする")

        case .firstSprout:
            return L10n.tr("任意一只宠物成长到 Lv.5", en: "Grow any pet to Lv.5", ja: "いずれかのペットが Lv.5 に到達する")
        case .sevenDaysTogether:
            return L10n.tr("任意一只宠物累计活跃满 7 天", en: "Reach 7 active days with any single pet", ja: "1匹のペットの累計アクティブ日数が7日に達する")
        case .growingStrong:
            return L10n.tr("任意一只宠物成长到 Lv.12", en: "Grow any pet to Lv.12", ja: "いずれかのペットが Lv.12 に到達する")
        case .thirtyDaysTogether:
            return L10n.tr("任意一只宠物累计活跃满 30 天", en: "Reach 30 active days with any single pet", ja: "1匹のペットの累計アクティブ日数が30日に達する")
        case .desktopElder:
            return L10n.tr("任意一只宠物成长到 Lv.25", en: "Grow any pet to Lv.25", ja: "いずれかのペットが Lv.25 に到達する")
        case .hundredDaysTotal:
            return L10n.tr("所有宠物累计活跃日总和满 100 天", en: "Accumulate 100 total active days across all pets", ja: "全ペットの累計アクティブ日数の合計が100日に達する")

        case .hsFirstClear:
            return L10n.tr("首次完成「窗口捉迷藏」全清", en: "Clear a full round of Window Hide & Seek", ja: "「ウィンドウかくれんぼ」を初めて全クリアする")
        case .hsWindowFlipper:
            return L10n.tr("通过移动或最小化窗口惊出并抓获宠物", en: "Flush out and catch a pet by moving or minimizing a window", ja: "ウィンドウを移動・最小化して仲間を驚かせて捕獲する")
        case .hsEagleEye:
            return L10n.tr("在窗口捉迷藏中以 100% 命中零空点全清", en: "Clear a round with 100% click accuracy", ja: "ミスクリックなしの100%命中で全クリアする")
        case .hsMultiScreenHunter:
            return L10n.tr("在多块屏幕环境下全清一局窗口捉迷藏", en: "Clear a round across multiple displays", ja: "マルチディスプレイ環境で1ラウンド全クリアする")
        case .hsClutchClear:
            return L10n.tr("在最后 1.5 秒内惊险全清一局窗口捉迷藏", en: "Clear all pets with less than 1.5s remaining", ja: "残り1.5秒以内で全匹キャッチしてクリアする")
        case .hsStreakMaster:
            return L10n.tr("在窗口捉迷藏中达成 5 连胜", en: "Reach a 5-win streak in Window Hide & Seek", ja: "ウィンドウかくれんぼで5連勝を達成する")
        case .hsGradeS:
            return L10n.tr("在窗口捉迷藏单局获得 S 级评分", en: "Earn an S grade in a round of Window Hide & Seek", ja: "ウィンドウかくれんぼでSランクを獲得する")
        case .hsMasterClear:
            return L10n.tr("在「躲猫猫大师」难度下完成全清", en: "Clear a round on Master difficulty", ja: "「マスター」難易度で全クリアを達成する")

        case .pbFirstBounce:
            return L10n.tr("在「全员护航」模式单局坚持满 15 秒", en: "Survive at least 15s in All-Hands Pet Pinball", ja: "「全員キープ」モードで15秒以上サバイバルする")
        case .pbClutchSaver:
            return L10n.tr("在团子弹珠台中完成一次蹦床边缘极限救球", en: "Pull off an edge clutch save on the trampoline", ja: "トランポリンの端でギリギリセーブを決める")
        case .pbTripleJuggle:
            return L10n.tr("单局同时保持至少 3 只宠物在空中弹跳", en: "Keep at least 3 pets airborne simultaneously", ja: "同時に3匹以上のペットを空中でキープする")
        case .pbBumperChaos:
            return L10n.tr("在团子弹珠台单局触发至少 6 次宠碰宠撞击", en: "Trigger at least 6 pet-on-pet collisions in one round", ja: "1ラウンドでペット同士の衝突を6回以上起こす")
        case .pbComboMaster:
            return L10n.tr("在团子弹珠台单局达成 20 连击以上", en: "Reach a 20+ bounce combo in a single round", ja: "1ラウンドで20コンボ以上を達成する")
        case .pbStreakMaster:
            return L10n.tr("在团子弹珠台中达成 5 局连续达标", en: "Reach a 5-round qualifying streak in Pet Pinball", ja: "ペットピンボールで5連続達成を記録する")
        case .pbGradeS:
            return L10n.tr("在团子弹珠台任意模式单局获得 S 级评分", en: "Earn an S grade in any mode of Pet Pinball", ja: "ペットピンボールのいずれかのモードでSランクを獲得する")
        case .pbMasterLegend:
            return L10n.tr("在「大师乱斗」难度下「全员护航」坚持满 30 秒", en: "Survive 30s in All-Hands on Master difficulty", ja: "「マスター」難易度の全員キープで30秒以上耐える")
        case .pbLastPawSolo:
            return L10n.tr("在「最后团子」模式中，仅剩最后 1 只在空时再坚持满 15 秒", en: "Survive 15s with only the last pet aloft in Last Paw mode", ja: "「最後の1匹」モードで残り1匹から15秒以上耐える")
        case .pbClutchRevive:
            return L10n.tr("在「最后团子」模式中，通过高连击复活 1 只落地伙伴", en: "Revive a dropped pet via high combo in Last Paw mode", ja: "「最後の1匹」モードで高コンボ復活を1回成功させる")
        case .pbDualModeMaster:
            return L10n.tr("在「全员护航」与「最后团子」双模式均获得 A 级以上评分", en: "Earn Grade A or higher in both All-Hands and Last Paw modes", ja: "「全員キープ」と「最後の1匹」の両モードでAランク以上を獲得する")

        case .sdFirstDefense:
            return L10n.tr("在「弹弓守卫」中单局击退至少 5 只捣蛋怪", en: "Knock out at least 5 monsters in a single Slingshot Defense run", ja: "「パチンコ防衛」で1ラウンドに5体以上撃退する")
        case .sdAirSpecial:
            return L10n.tr("在「弹弓守卫」中累计触发 5 次体型空中特技", en: "Trigger 5 body-type mid-air specials in Slingshot Defense", ja: "「パチンコ防衛」で累計5回の空中特技を発動する")
        case .sdArmorBreaker:
            return L10n.tr("在「弹弓守卫」中累计震碎 5 个铁桶怪护盾", en: "Shatter 5 bucket monster shields in Slingshot Defense", ja: "「パチンコ防衛」でバケツ怪の盾を累計5個破壊する")
        case .sdBalloonCrush:
            return L10n.tr("在「弹弓守卫」中击破气球怪并砸中至少 1 只地面怪", en: "Pop a balloon monster so it crushes a ground monster below", ja: "気球怪を落として地上の敵を1体以上押し潰す")
        case .sdComboSniper:
            return L10n.tr("在「弹弓守卫」单局达成 10 连击以上", en: "Reach a 10+ knockout combo in a single Slingshot Defense run", ja: "「パチンコ防衛」で1ラウンド10コンボ以上を達成する")
        case .sdDualFront:
            return L10n.tr("在小屋位于屏幕中间（双侧出怪）时单局达到 800 分以上", en: "Score 800+ points in a dual-side Slingshot Defense run", ja: "両側出現モードで1ラウンド800点以上を達成する")
        case .sdGradeS:
            return L10n.tr("在「弹弓守卫」单局获得 S 级评分（1800 分以上）", en: "Earn an S grade (1800+ pts) in Slingshot Defense", ja: "「パチンコ防衛」でSランク（1800点以上）を獲得する")
        case .sdSnackGuardian:
            return L10n.tr("在「弹弓守卫」单局突破 2500 分或累计击退 100 只捣蛋怪", en: "Score 2500+ in one run or knock out 100 monsters total", ja: "1ラウンド2500点突破、または累計100体撃退を達成する")
        }
    }

    static func fromLegacyHideAndSeekBadge(_ badge: HideAndSeekBadge) -> AchievementID {
        switch badge {
        case .eagleEye: return .hsEagleEye
        case .windowFlipper: return .hsWindowFlipper
        case .clutchClear: return .hsClutchClear
        case .streakMaster: return .hsStreakMaster
        case .multiScreenHunter: return .hsMultiScreenHunter
        }
    }
}

struct AchievementEntry: Codable, Equatable {
    var state: AchievementState = .locked
    var earnedAt: Date?
    var claimedAt: Date?
}

private struct PersistedAchievements: Codable {
    var schemaVersion: Int = 1
    var hasMigratedLegacyHideAndSeekBadges: Bool = false
    /// Keyed by raw string ID so future/unknown achievement IDs survive round-trips safely.
    var entries: [String: AchievementEntry] = [:]
}

/// Independent persistent store for PawHerd's permanent achievement medals.
final class AchievementStore {
    let fileURL: URL
    private let persist: Bool
    private var rawEntries: [String: AchievementEntry] = [:]
    private var hasMigratedLegacyHideAndSeekBadges = false
    var onChange: (() -> Void)?

    init(fileURL: URL? = nil, persist: Bool = true) {
        self.fileURL = fileURL ?? Self.defaultFileURL()
        self.persist = persist
        if persist {
            load()
        }
    }

    static func defaultFileURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport
            .appendingPathComponent("PawHerd", isDirectory: true)
            .appendingPathComponent("achievements.json")
    }

    func entry(for id: AchievementID) -> AchievementEntry {
        rawEntries[id.rawValue] ?? AchievementEntry()
    }

    func state(for id: AchievementID) -> AchievementState {
        entry(for: id).state
    }

    var readyToClaimIDs: [AchievementID] {
        AchievementID.allCases.filter { state(for: $0) == .readyToClaim }
    }

    var readyToClaimCount: Int {
        readyToClaimIDs.count
    }

    var claimedCount: Int {
        AchievementID.allCases.reduce(0) { $0 + (state(for: $1) == .claimed ? 1 : 0) }
    }

    func claimedCount(for rarity: AchievementRarity) -> Int {
        AchievementID.allCases.reduce(0) { acc, id in
            acc + (id.rarity == rarity && state(for: id) == .claimed ? 1 : 0)
        }
    }

    /// Evaluates roster, growth, and mini-game states using fixed thresholds.
    /// Legacy unlocked Hide & Seek badges are silently migrated as `.claimed` once;
    /// newly satisfied achievements become `.readyToClaim` and are never revoked.
    @discardableResult
    func sync(
        rosterStore: PetRosterStore,
        miniGameRecords: MiniGameRecordStore?,
        now: Date = Date()
    ) -> [AchievementID] {
        var changed = false
        var newlyReady: [AchievementID] = []

        if !hasMigratedLegacyHideAndSeekBadges, let stats = miniGameRecords?.hideAndSeek {
            for legacy in stats.unlockedBadges {
                let id = AchievementID.fromLegacyHideAndSeekBadge(legacy)
                if markClaimedSilently(id, at: now) {
                    changed = true
                }
            }
            hasMigratedLegacyHideAndSeekBadges = true
            changed = true
        }

        // 1. Collection (fixed thresholds)
        let captured = rosterStore.captured
        let capturedCount = captured.count
        let categoryCount = Set(captured.values.map(\.category)).count
        let codingAgentIDs = Set(Catalog.all.map(\.id))
        let codingCount = captured.keys.reduce(0) { $0 + (codingAgentIDs.contains($1) ? 1 : 0) }

        if capturedCount >= 2 { checkReady(.firstEncounter, at: now, changed: &changed, newlyReady: &newlyReady) }
        if capturedCount >= 5 { checkReady(.smallRanch, at: now, changed: &changed, newlyReady: &newlyReady) }
        if capturedCount >= 12 { checkReady(.livelyDesktop, at: now, changed: &changed, newlyReady: &newlyReady) }
        if categoryCount >= 5 { checkReady(.categoryCollector, at: now, changed: &changed, newlyReady: &newlyReady) }
        if capturedCount >= 24 { checkReady(.ranchMaster, at: now, changed: &changed, newlyReady: &newlyReady) }
        if codingCount >= 5 { checkReady(.aiSquad, at: now, changed: &changed, newlyReady: &newlyReady) }
        if capturedCount >= 30 { checkReady(.ranchLegend, at: now, changed: &changed, newlyReady: &newlyReady) }

        // 2. Growth & Companionship (fixed thresholds)
        let profiles = captured.values
        let maxLevel = profiles.map(\.level).max() ?? 0
        let maxActiveDays = profiles.map(\.activeDays).max() ?? 0
        let totalActiveDays = profiles.reduce(0) { $0 + $1.activeDays }

        if maxLevel >= 5 { checkReady(.firstSprout, at: now, changed: &changed, newlyReady: &newlyReady) }
        if maxActiveDays >= 7 { checkReady(.sevenDaysTogether, at: now, changed: &changed, newlyReady: &newlyReady) }
        if maxLevel >= 12 { checkReady(.growingStrong, at: now, changed: &changed, newlyReady: &newlyReady) }
        if maxActiveDays >= 30 { checkReady(.thirtyDaysTogether, at: now, changed: &changed, newlyReady: &newlyReady) }
        if maxLevel >= 25 { checkReady(.desktopElder, at: now, changed: &changed, newlyReady: &newlyReady) }
        if totalActiveDays >= 100 { checkReady(.hundredDaysTotal, at: now, changed: &changed, newlyReady: &newlyReady) }

        // 3. Desktop Games · Window Hide & Seek
        if let stats = miniGameRecords?.hideAndSeek {
            evaluateHideAndSeekStats(stats, latestRound: nil, at: now, changed: &changed, newlyReady: &newlyReady)
        }

        // 4. Desktop Games · Pet Pinball
        if let stats = miniGameRecords?.petPinball {
            evaluatePetPinballStats(stats, latestRound: nil, at: now, changed: &changed, newlyReady: &newlyReady)
        }

        // 5. Desktop Games · Slingshot Defense
        if let stats = miniGameRecords?.slingshotDefense {
            evaluateSlingshotDefenseStats(stats, latestRound: nil, at: now, changed: &changed, newlyReady: &newlyReady)
        }

        if changed {
            save()
            onChange?()
        }
        return newlyReady
    }

    @discardableResult
    func recordHideAndSeekRound(
        _ record: HideAndSeekRoundRecord,
        stats: HideAndSeekStats,
        now: Date = Date()
    ) -> [AchievementID] {
        var changed = false
        var newlyReady: [AchievementID] = []
        evaluateHideAndSeekStats(stats, latestRound: record, at: now, changed: &changed, newlyReady: &newlyReady)
        if changed {
            save()
            onChange?()
        }
        return newlyReady
    }

    @discardableResult
    func recordPetPinballRound(
        _ record: PetPinballRoundRecord,
        stats: PetPinballStats,
        now: Date = Date()
    ) -> [AchievementID] {
        var changed = false
        var newlyReady: [AchievementID] = []
        evaluatePetPinballStats(stats, latestRound: record, at: now, changed: &changed, newlyReady: &newlyReady)
        if changed {
            save()
            onChange?()
        }
        return newlyReady
    }

    @discardableResult
    func recordSlingshotDefenseRound(
        _ record: SlingshotDefenseRoundRecord,
        stats: SlingshotDefenseStats,
        now: Date = Date()
    ) -> [AchievementID] {
        var changed = false
        var newlyReady: [AchievementID] = []
        evaluateSlingshotDefenseStats(stats, latestRound: record, at: now, changed: &changed, newlyReady: &newlyReady)
        if changed {
            save()
            onChange?()
        }
        return newlyReady
    }

    @discardableResult
    func claim(_ id: AchievementID, now: Date = Date()) -> Bool {
        var current = entry(for: id)
        guard current.state == .readyToClaim else { return false }
        current.state = .claimed
        if current.earnedAt == nil { current.earnedAt = now }
        current.claimedAt = now
        rawEntries[id.rawValue] = current
        save()
        onChange?()
        return true
    }

    #if DEBUG
    @discardableResult
    func debugMarkNextReadyToClaim(now: Date = Date()) -> AchievementID? {
        guard let next = AchievementID.allCases.first(where: { state(for: $0) == .locked }) else {
            return nil
        }
        rawEntries[next.rawValue] = AchievementEntry(state: .readyToClaim, earnedAt: now, claimedAt: nil)
        save()
        onChange?()
        return next
    }

    func debugResetAll() {
        rawEntries.removeAll()
        hasMigratedLegacyHideAndSeekBadges = true
        save()
        onChange?()
    }
    #endif

    // MARK: - Internal Evaluation

    private func evaluateHideAndSeekStats(
        _ stats: HideAndSeekStats,
        latestRound: HideAndSeekRoundRecord?,
        at now: Date,
        changed: inout Bool,
        newlyReady: inout [AchievementID]
    ) {
        let rounds = latestRound.map { [$0] + stats.recentRounds } ?? stats.recentRounds

        if stats.clearedRounds >= 1 || rounds.contains(where: \.cleared) {
            checkReady(.hsFirstClear, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.totalWindowFlushCatches > 0
            || stats.unlockedBadges.contains(.windowFlipper)
            || rounds.contains(where: { $0.windowFlushCatches > 0 }) {
            checkReady(.hsWindowFlipper, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.unlockedBadges.contains(.eagleEye)
            || rounds.contains(where: { $0.cleared && $0.clicks > 0 && $0.hits == $0.clicks && $0.foundPets > 0 }) {
            checkReady(.hsEagleEye, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.unlockedBadges.contains(.multiScreenHunter)
            || rounds.contains(where: { $0.cleared && $0.screenCount > 1 }) {
            checkReady(.hsMultiScreenHunter, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.unlockedBadges.contains(.clutchClear)
            || rounds.contains(where: { $0.cleared && $0.durationSeconds >= 18.5 }) {
            checkReady(.hsClutchClear, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.bestStreak >= 5 || stats.unlockedBadges.contains(.streakMaster) {
            checkReady(.hsStreakMaster, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if rounds.contains(where: { $0.grade == .s }) {
            checkReady(.hsGradeS, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if rounds.contains(where: { $0.cleared && $0.difficulty == .master }) {
            checkReady(.hsMasterClear, at: now, changed: &changed, newlyReady: &newlyReady)
        }
    }

    private func evaluatePetPinballStats(
        _ stats: PetPinballStats,
        latestRound: PetPinballRoundRecord?,
        at now: Date,
        changed: inout Bool,
        newlyReady: inout [AchievementID]
    ) {
        let rounds = latestRound.map { [$0] + stats.recentRounds } ?? stats.recentRounds
        let allHandsRounds = rounds.filter { $0.mode == .allHands }
        let lastPawRounds = rounds.filter { $0.mode == .lastPaw }

        if (stats.bestSurvivalSeconds ?? 0) >= 15.0 || allHandsRounds.contains(where: { $0.survivalSeconds >= 15.0 }) {
            checkReady(.pbFirstBounce, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.totalClutchSaves >= 1 || rounds.contains(where: { $0.clutchSaves >= 1 }) {
            checkReady(.pbClutchSaver, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.maxSimultaneousPets >= 3 || rounds.contains(where: { $0.peakAirbornePets >= 3 }) {
            checkReady(.pbTripleJuggle, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if rounds.contains(where: { $0.petCollisions >= 6 }) {
            checkReady(.pbBumperChaos, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.maxBounceCombo >= 20 || rounds.contains(where: { $0.maxCombo >= 20 }) {
            checkReady(.pbComboMaster, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.bestStreak >= 5 {
            checkReady(.pbStreakMaster, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if rounds.contains(where: { $0.grade == .s }) {
            checkReady(.pbGradeS, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if allHandsRounds.contains(where: { $0.difficulty == .master && $0.survivalSeconds >= 30.0 }) {
            checkReady(.pbMasterLegend, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.bestLastStandingSeconds >= 15.0 || lastPawRounds.contains(where: { $0.lastStandingSeconds >= 15.0 }) {
            checkReady(.pbLastPawSolo, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.totalRevives >= 1 || lastPawRounds.contains(where: { $0.revives >= 1 }) {
            checkReady(.pbClutchRevive, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        let hasAllHandsA = PetPinballStats.gradeRank(stats.allHandsBestGrade) >= 3
            || allHandsRounds.contains(where: { $0.grade == .a || $0.grade == .s })
        let hasLastPawA = PetPinballStats.gradeRank(stats.lastPawBestGrade) >= 3
            || lastPawRounds.contains(where: { $0.grade == .a || $0.grade == .s })
        if hasAllHandsA && hasLastPawA {
            checkReady(.pbDualModeMaster, at: now, changed: &changed, newlyReady: &newlyReady)
        }
    }

    private func evaluateSlingshotDefenseStats(
        _ stats: SlingshotDefenseStats,
        latestRound: SlingshotDefenseRoundRecord?,
        at now: Date,
        changed: inout Bool,
        newlyReady: inout [AchievementID]
    ) {
        let rounds = latestRound.map { [$0] + stats.recentRounds } ?? stats.recentRounds

        if stats.bestKills >= 5 || rounds.contains(where: { $0.kills >= 5 }) {
            checkReady(.sdFirstDefense, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.totalSpecialsUsed >= 5 || rounds.contains(where: { $0.specialsUsed >= 5 }) {
            checkReady(.sdAirSpecial, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.totalBucketShatters >= 5 || rounds.contains(where: { $0.bucketShatters >= 5 }) {
            checkReady(.sdArmorBreaker, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.totalBalloonCrushes >= 1 || rounds.contains(where: { $0.balloonCrushes >= 1 }) {
            checkReady(.sdBalloonCrush, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.bestCombo >= 10 || rounds.contains(where: { $0.maxCombo >= 10 }) {
            checkReady(.sdComboSniper, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.dualSideBestScore >= 800 || rounds.contains(where: { $0.dualSide && $0.score >= 800 }) {
            checkReady(.sdDualFront, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if PetPinballStats.gradeRank(stats.bestGrade) >= 4 || rounds.contains(where: { $0.grade == .s }) {
            checkReady(.sdGradeS, at: now, changed: &changed, newlyReady: &newlyReady)
        }
        if stats.bestScore >= 2500 || stats.totalKills >= 100 || rounds.contains(where: { $0.score >= 2500 }) {
            checkReady(.sdSnackGuardian, at: now, changed: &changed, newlyReady: &newlyReady)
        }
    }

    private func checkReady(
        _ id: AchievementID,
        at now: Date,
        changed: inout Bool,
        newlyReady: inout [AchievementID]
    ) {
        let existing = entry(for: id)
        guard existing.state == .locked else { return }
        rawEntries[id.rawValue] = AchievementEntry(state: .readyToClaim, earnedAt: now, claimedAt: nil)
        changed = true
        newlyReady.append(id)
    }

    private func markClaimedSilently(_ id: AchievementID, at now: Date) -> Bool {
        let existing = entry(for: id)
        guard existing.state != .claimed else { return false }
        rawEntries[id.rawValue] = AchievementEntry(
            state: .claimed,
            earnedAt: existing.earnedAt ?? now,
            claimedAt: now
        )
        return true
    }

    // MARK: - Persistence

    private func load() {
        guard persist, let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode(PersistedAchievements.self, from: data) else { return }
        rawEntries = decoded.entries
        hasMigratedLegacyHideAndSeekBadges = decoded.hasMigratedLegacyHideAndSeekBadges
    }

    private func save() {
        guard persist else { return }
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let payload = PersistedAchievements(
            schemaVersion: 1,
            hasMigratedLegacyHideAndSeekBadges: hasMigratedLegacyHideAndSeekBadges,
            entries: rawEntries
        )
        guard let data = try? encoder.encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

// MARK: - Pixel Medal Artwork Loader & Locked Silhouette Generator

final class AchievementArtworkLibrary {
    static let shared = AchievementArtworkLibrary()

    private var colorCache: [AchievementID: NSImage] = [:]
    private var silhouetteCache: [String: NSImage] = [:]

    private static let closedPadlockRows: [String] = [
        "...KKKKKK...",
        "..KLLLLLLK..",
        "..KLKKKKLK..",
        "..KLK..KLK..",
        "..KLK..KLK..",
        ".KKKKKKKKKK.",
        "KGGGGGGGGGGK",
        "KGLLLLLLLLGK",
        "KGGGGKKGGGGK",
        "KGGGKYYKGGGK",
        "KGGGGKKGGGGK",
        "KGGGGKKGGGGK",
        "KSSSSSSSSSSK",
        ".KKKKKKKKKK.",
    ]

    private static let openPadlockRows: [String] = [
        "....KKKKKK..",
        "...KLLLLLLK.",
        "...KLKKKKLK.",
        "...KLK..KLK.",
        "........KLK.",
        "........KLK.",
        ".KKKKKKKKKK.",
        "KGGGGGGGGGGK",
        "KGLLLLLLLLGK",
        "KGGGGKKGGGGK",
        "KGGGKYYKGGGK",
        "KGGGGKKGGGGK",
        "KGGGGKKGGGGK",
        "KSSSSSSSSSSK",
        ".KKKKKKKKKK.",
    ]

    private init() {}

    func image(for id: AchievementID) -> NSImage? {
        if let cached = colorCache[id] { return cached }
        guard let url = Self.resourceURL(name: id.assetName),
              let image = NSImage(contentsOf: url) else {
            return nil
        }
        colorCache[id] = image
        return image
    }

    /// Generates a darkened silhouette matching the medal's exact custom shape with a crisp centered closed padlock.
    func lockedImage(for id: AchievementID, isDark: Bool) -> NSImage? {
        silhouetteImage(for: id, isDark: isDark, unlocked: false)
    }

    /// Generates a darkened silhouette matching the medal's exact custom shape with a crisp centered open padlock.
    func readyToClaimImage(for id: AchievementID, isDark: Bool) -> NSImage? {
        silhouetteImage(for: id, isDark: isDark, unlocked: true)
    }

    private func silhouetteImage(for id: AchievementID, isDark: Bool, unlocked: Bool) -> NSImage? {
        let key = "\(id.rawValue)-\(isDark ? "dark" : "light")-\(unlocked ? "open" : "locked")"
        if let cached = silhouetteCache[key] { return cached }
        guard let base = image(for: id),
              let cgBase = base.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        let w = cgBase.width
        let h = cgBase.height
        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setShouldAntialias(false)
        ctx.interpolationQuality = .none
        let fullRect = CGRect(x: 0, y: 0, width: w, height: h)

        // Draw silhouette tint masked by the medal's alpha channel
        ctx.saveGState()
        ctx.clip(to: fullRect, mask: cgBase)
        let silhouetteColor = isDark ? hex("2E3A52") : hex("B8A38F")
        ctx.setFillColor(silhouetteColor.withAlphaComponent(isDark ? 0.85 : 0.72).cgColor)
        ctx.fill(fullRect)
        ctx.restoreGState()

        // Subtle inner rim contrast by compositing the darkened luminance slightly
        ctx.saveGState()
        ctx.setAlpha(isDark ? 0.16 : 0.14)
        ctx.setBlendMode(.multiply)
        ctx.draw(cgBase, in: fullRect)
        ctx.restoreGState()

        // Centered pixel padlock (closed when locked, open when readyToClaim)
        let lockRows = unlocked ? Self.openPadlockRows : Self.closedPadlockRows
        let px: CGFloat = max(2, floor(CGFloat(min(w, h)) / 36.0))
        let cols = lockRows.first?.count ?? 12
        let rows = lockRows.count
        let lw = CGFloat(cols) * px
        let lh = CGFloat(rows) * px
        let ox = ((CGFloat(w) - lw) / 2).rounded()
        let oy = ((CGFloat(h) - lh) / 2).rounded()
        let palette: [Character: NSColor] = [
            "K": isDark ? hex("0B101B") : hex("2D1B12"),
            "L": isDark ? hex("E2E8F0") : hex("FFF5E0"),
            "G": unlocked ? (isDark ? hex("FBBF24") : hex("F59E0B")) : (isDark ? hex("94A3B8") : hex("D7B98E")),
            "S": unlocked ? (isDark ? hex("B45309") : hex("C27803")) : (isDark ? hex("64748B") : hex("A6825C")),
            "Y": isDark ? hex("FCD34D") : hex("E59A34"),
        ]
        ScreenOverlayView.drawGrid(
            lockRows,
            palette: palette,
            x: ox,
            y: oy,
            px: px,
            stickerOutline: false,
            connectOutlineCorners: false,
            pixelBleed: 0,
            ctx: ctx
        )

        guard let outCG = ctx.makeImage() else { return nil }
        let out = NSImage(cgImage: outCG, size: NSSize(width: w, height: h))
        silhouetteCache[key] = out
        return out
    }

    static func resourceURL(name: String) -> URL? {
        if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Achievements") {
            return url
        }
        if Bundle.main.bundlePath.hasSuffix(".app") {
            return nil
        }
        #if SWIFT_PACKAGE
        if let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Resources/Achievements") {
            return url
        }
        if let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Achievements") {
            return url
        }
        #endif
        return nil
    }
}
