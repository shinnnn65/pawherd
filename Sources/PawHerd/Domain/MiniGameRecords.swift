import Foundation

/// Extensible catalog of desktop mini-games backed by `MiniGameRecordStore`.
enum MiniGameID: String, Codable, CaseIterable {
    case hideAndSeek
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
    var schemaVersion: Int = 1
    var hideAndSeek: HideAndSeekStats = HideAndSeekStats()
}

/// Persistent mini-game archive stored cleanly alongside the user's PawHerd support files.
final class MiniGameRecordStore {
    let fileURL: URL
    private(set) var hideAndSeek: HideAndSeekStats
    var onChange: (() -> Void)?

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultFileURL()
        self.hideAndSeek = HideAndSeekStats()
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

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode(PersistedMiniGameRecords.self, from: data) else { return }
        hideAndSeek = decoded.hideAndSeek
    }

    private func save() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let payload = PersistedMiniGameRecords(schemaVersion: 1, hideAndSeek: hideAndSeek)
        guard let data = try? encoder.encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
