import AppKit
import Foundation

/// 已收养宠物的永久成长档案（只增不减，永不掉级）。
struct PetGrowthProfile: Codable, Equatable {
    let id: String
    var appName: String
    var bundleID: String
    var category: AppCategory
    var capturedAt: Date
    var activeDays: Int
    var totalXP: Int
    var lastCreditedDayKey: String?
    var lastCreditedDayOverflowXP: Int
    var lastActiveAt: Date
    var isShinyOverride: Bool?

    var level: Int {
        Self.level(forXP: totalXP)
    }

    var xpToNextLevel: Int {
        let current = level
        guard current < 99 else { return 0 }
        return max(0, Self.xpRequired(forLevel: current + 1) - totalXP)
    }

    var xpIntoCurrentLevel: Int {
        let current = level
        return max(0, totalXP - Self.xpRequired(forLevel: current))
    }

    var xpSpanForCurrentLevel: Int {
        let current = level
        guard current < 99 else { return 1 }
        return max(1, Self.xpRequired(forLevel: current + 1) - Self.xpRequired(forLevel: current))
    }

    /// 活跃日主干 + 同日微加成对应的单调升级表（Lv.1=0, Lv.2=100, Lv.5=450, Lv.12=1850, Lv.25=5750）
    static func xpRequired(forLevel level: Int) -> Int {
        let lv = max(1, min(99, level))
        switch lv {
        case 1: return 0
        case 2: return 100
        case 3: return 200
        case 4: return 320
        case 5: return 450
        case 6...12: return 450 + (lv - 5) * 200
        case 13...25: return 1850 + (lv - 12) * 300
        default: return 5750 + (lv - 25) * 650
        }
    }

    static func level(forXP xp: Int) -> Int {
        let clamped = max(0, xp)
        var result = 1
        for lv in 2...99 {
            if clamped >= xpRequired(forLevel: lv) {
                result = lv
            } else {
                break
            }
        }
        return result
    }
}

/// 野生偶遇条目（待在图鉴「偶遇」栏等待收养或跳过，最多保留 8 小时）。
struct WildEncounter: Codable, Equatable, Identifiable {
    let id: String
    let bundleID: String
    var appName: String
    var category: AppCategory
    let encounteredAt: Date
    var activeSecondsAtEncounter: Double
    let isCodingAgent: Bool
    let isShiny: Bool
}

/// 偶遇提示与手动出行上限配置（仅影响展示与出行队列，不含自动轮换）。
struct EncounterSettings: Codable, Equatable {
    static let defaultMaxDesktopPets = 5
    var wildEncounterAlertsEnabled: Bool = true
    var maxDesktopPets: Int? = Self.defaultMaxDesktopPets

    private enum CodingKeys: String, CodingKey {
        case wildEncounterAlertsEnabled, maxDesktopPets
    }
}

extension EncounterSettings {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        wildEncounterAlertsEnabled = try values.decodeIfPresent(Bool.self, forKey: .wildEncounterAlertsEnabled) ?? true
        let storedLimit = try values.decodeIfPresent(Int.self, forKey: .maxDesktopPets) ?? Self.defaultMaxDesktopPets
        maxDesktopPets = storedLimit == 0 ? nil : max(1, storedLimit)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(wildEncounterAlertsEnabled, forKey: .wildEncounterAlertsEnabled)
        // Keep the existing numeric field so older builds can still read the roster.
        try values.encode(maxDesktopPets ?? 0, forKey: .maxDesktopPets)
    }
}

/// 统一管理「1 只初始伙伴 + 慢节奏野生偶遇 + 活跃日成长档案 + 手动出行上限」的持久化存储。
final class PetRosterStore {
    struct PersistedState: Codable {
        var version: Int = 1
        var hasInitializedStarter: Bool = false
        var captured: [String: PetGrowthProfile] = [:]
        var wildEncounters: [String: WildEncounter] = [:]
        var skippedUntil: [String: Date] = [:]
        var lastEncounterAt: Date? = nil
        var encountersDayKey: String? = nil
        var encountersTodayCount: Int = 0
        var encountersLifetimeCount: Int = 0
        var agentSessionBaselines: [String: Date] = [:]
        var settings: EncounterSettings = EncounterSettings()

        enum CodingKeys: String, CodingKey {
            case version
            case hasInitializedStarter
            case captured
            case wildEncounters
            case skippedUntil
            case lastEncounterAt
            case encountersDayKey
            case encountersTodayCount
            case encountersLifetimeCount
            case agentSessionBaselines
            case settings
        }

        init(
            version: Int = 1,
            hasInitializedStarter: Bool = false,
            captured: [String: PetGrowthProfile] = [:],
            wildEncounters: [String: WildEncounter] = [:],
            skippedUntil: [String: Date] = [:],
            lastEncounterAt: Date? = nil,
            encountersDayKey: String? = nil,
            encountersTodayCount: Int = 0,
            encountersLifetimeCount: Int = 0,
            agentSessionBaselines: [String: Date] = [:],
            settings: EncounterSettings = EncounterSettings()
        ) {
            self.version = version
            self.hasInitializedStarter = hasInitializedStarter
            self.captured = captured
            self.wildEncounters = wildEncounters
            self.skippedUntil = skippedUntil
            self.lastEncounterAt = lastEncounterAt
            self.encountersDayKey = encountersDayKey
            self.encountersTodayCount = encountersTodayCount
            self.encountersLifetimeCount = encountersLifetimeCount
            self.agentSessionBaselines = agentSessionBaselines
            self.settings = settings
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
            hasInitializedStarter = try c.decodeIfPresent(Bool.self, forKey: .hasInitializedStarter) ?? false
            captured = try c.decodeIfPresent([String: PetGrowthProfile].self, forKey: .captured) ?? [:]
            wildEncounters = try c.decodeIfPresent([String: WildEncounter].self, forKey: .wildEncounters) ?? [:]
            skippedUntil = try c.decodeIfPresent([String: Date].self, forKey: .skippedUntil) ?? [:]
            lastEncounterAt = try c.decodeIfPresent(Date.self, forKey: .lastEncounterAt)
            encountersDayKey = try c.decodeIfPresent(String.self, forKey: .encountersDayKey)
            encountersTodayCount = try c.decodeIfPresent(Int.self, forKey: .encountersTodayCount) ?? 0
            let starterCount = hasInitializedStarter ? 1 : 0
            encountersLifetimeCount = try c.decodeIfPresent(Int.self, forKey: .encountersLifetimeCount)
                ?? max(0, captured.count - starterCount) + wildEncounters.count
            agentSessionBaselines = try c.decodeIfPresent([String: Date].self, forKey: .agentSessionBaselines) ?? [:]
            settings = try c.decodeIfPresent(EncounterSettings.self, forKey: .settings) ?? EncounterSettings()
        }
    }

    // 慢节奏偶遇阈值与防打扰节流常量
    static let encounterActiveSecondsThreshold: TimeInterval = 600   // 通用软件累计有效前台 >= 10 分钟
    static let encounterShortToolMinSeconds: TimeInterval = 120      // 短开工具累计 >= 2 分钟且激活 >= 5 次
    static let encounterShortToolMinActivations: Int = 5
    static let encounterCooldownSeconds: TimeInterval = 7200         // 两次偶遇间隔 >= 2 小时
    static let skipCooldownSeconds: TimeInterval = 48 * 3600         // 「跳过」本次后单个软件冷却 48 小时
    static let maxEncountersPerDay: Int = 1
    static let initialDayEncounterLimit: Int = 3
    static let initialTwoDayEncounterLimit: Int = 5
    static let maxWildQueueCount: Int = 3
    static let encounterExpirationSeconds: TimeInterval = 8 * 3600

    // 成长阈值常量
    static let activeDayForegroundSeconds: TimeInterval = 180        // 当天 >= 3 分钟有效前台计 1 活跃日
    static let activeDayXP: Int = 100
    static let overflowStepSeconds: TimeInterval = 900               // 当日每多满 15 分钟 +10 XP
    static let overflowStepXP: Int = 10
    static let overflowMaxDailyXP: Int = 50

    private static let excludedBundleIDs: Set<String> = [
        "com.apple.systempreferences",
        "com.apple.SystemProfiler",
        "com.apple.ActivityMonitor",
        "com.apple.installer",
        "com.apple.SoftwareUpdate",
    ]

    static var defaultStorageURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("PawHerd", isDirectory: true)
            .appendingPathComponent("pet-roster.json")
    }

    private let storageURL: URL?
    private let nowProvider: () -> Date
    private let calendar: Calendar

    private(set) var hasInitializedStarter: Bool = false
    private(set) var captured: [String: PetGrowthProfile] = [:]
    private(set) var wildEncounters: [String: WildEncounter] = [:]
    private(set) var skippedUntil: [String: Date] = [:]
    private(set) var lastEncounterAt: Date? = nil
    private(set) var encountersDayKey: String? = nil
    private(set) var encountersTodayCount: Int = 0
    private(set) var encountersLifetimeCount: Int = 0
    private(set) var agentSessionBaselines: [String: Date] = [:]
    private(set) var settings: EncounterSettings = EncounterSettings()

    private let codingAgentByBundleID: [String: AgentDef]
    private let codingAgentByID: [String: AgentDef]

    init(
        storageURL: URL? = PetRosterStore.defaultStorageURL,
        nowProvider: @escaping () -> Date = { Date() },
        calendar: Calendar = .current
    ) {
        self.storageURL = storageURL
        self.nowProvider = nowProvider
        self.calendar = calendar

        var byID: [String: AgentDef] = [:]
        var byBundle: [String: AgentDef] = [:]
        for def in Catalog.all {
            byID[def.id] = def
            for bid in def.bundleIDs {
                byBundle[bid.lowercased()] = def
            }
        }
        self.codingAgentByID = byID
        self.codingAgentByBundleID = byBundle

        load()
    }

    var sortedWildEncounters: [WildEncounter] {
        wildEncounters.values.sorted { $0.encounteredAt > $1.encounteredAt }
    }

    func isSkipped(_ id: String, at now: Date? = nil) -> Bool {
        let refNow = now ?? nowProvider()
        guard let until = skippedUntil[id] else { return false }
        return until > refNow
    }

    // MARK: - 首次启动初始化（随机 1 只初始伙伴）

    /// 首次启动从本机已安装软件随机抽取 1 只作为初始伙伴（优先已装 Coding Agent，其次常用桌面软件，兜底 Catalog 随机 1 只）。
    @discardableResult
    func ensureStarterInitialized(
        installedAgents: [(AgentDef, AgentStats)],
        installedApps: [AppUsageRecord],
        now: Date? = nil,
        randomPicker: ((Int) -> Int)? = nil
    ) -> PetGrowthProfile? {
        recordAgentBaselinesIfNeeded(installedAgents)
        guard !hasInitializedStarter, captured.isEmpty else {
            return captured.values.sorted { $0.capturedAt < $1.capturedAt }.first
        }

        let refNow = now ?? nowProvider()
        let pickIndex: (Int) -> Int = { count in
            if let picker = randomPicker {
                return max(0, min(count - 1, picker(count)))
            }
            return Int.random(in: 0..<count)
        }

        let starterProfile: PetGrowthProfile
        if !installedAgents.isEmpty {
            let chosen = installedAgents[pickIndex(installedAgents.count)].0
            starterProfile = makeInitialProfile(
                id: chosen.id,
                appName: chosen.name,
                bundleID: chosen.bundleIDs.first ?? chosen.id,
                category: .coding,
                now: refNow,
                isShinyOverride: nil
            )
        } else {
            let validApps = installedApps.filter { isEligibleGeneralBundleID($0.bundleID) && canonicalCodingAgent(forBundleID: $0.bundleID) == nil }
            if !validApps.isEmpty {
                let rec = validApps[pickIndex(validApps.count)]
                starterProfile = makeInitialProfile(
                    id: "app:\(rec.bundleID)",
                    appName: rec.appName,
                    bundleID: rec.bundleID,
                    category: rec.category,
                    now: refNow,
                    isShinyOverride: nil
                )
            } else {
                let fallback = Catalog.all[pickIndex(Catalog.all.count)]
                starterProfile = makeInitialProfile(
                    id: fallback.id,
                    appName: fallback.name,
                    bundleID: fallback.bundleIDs.first ?? fallback.id,
                    category: .coding,
                    now: refNow,
                    isShinyOverride: nil
                )
            }
        }

        hasInitializedStarter = true
        captured[starterProfile.id] = starterProfile
        save()
        return starterProfile
    }

    func recordAgentBaselinesIfNeeded(_ snapshots: [(AgentDef, AgentStats)]) {
        var changed = false
        for (def, stats) in snapshots where agentSessionBaselines[def.id] == nil {
            agentSessionBaselines[def.id] = stats.lastActive
            changed = true
        }
        if changed { save() }
    }

    // MARK: - 统一慢节奏野生偶遇引擎

    @discardableResult
    func evaluateEncounters(
        agentSnapshots: [(AgentDef, AgentStats)],
        usageRecords: [AppUsageRecord],
        now: Date? = nil
    ) -> WildEncounter? {
        let refNow = now ?? nowProvider()
        var dirty = pruneExpiredWildEncounters(now: refNow)
        let beforeSkipped = skippedUntil.count
        skippedUntil = skippedUntil.filter { $0.value > refNow }
        if skippedUntil.count != beforeSkipped { dirty = true }

        let todayKey = AppUsageTracker.dayKey(for: refNow, calendar: calendar)
        if encountersDayKey != todayKey {
            encountersDayKey = todayKey
            encountersTodayCount = 0
            dirty = true
        }

        recordAgentBaselinesIfNeeded(agentSnapshots)

        guard wildEncounters.count < Self.maxWildQueueCount else {
            if dirty { save() }
            return nil
        }
        guard canGenerateEncounter(at: refNow) else {
            if dirty { save() }
            return nil
        }
        if let lastEncounterAt, refNow.timeIntervalSince(lastEncounterAt) < Self.encounterCooldownSeconds {
            if dirty { save() }
            return nil
        }

        let usageByBundle = Dictionary(uniqueKeysWithValues: usageRecords.map { ($0.bundleID.lowercased(), $0) })
        var bestCandidate: WildEncounter?
        var bestScore: Double = -1

        // 1. 检查已安装但尚未收养的 Coding Agents（桌面活跃 OR 新本地会话写入双通道）
        for (snapshotDef, stats) in agentSnapshots {
            guard let def = codingAgentByID[snapshotDef.id] else { continue }
            let id = def.id
            guard captured[id] == nil, wildEncounters[id] == nil, !isSkipped(id, at: refNow) else { continue }

            var mergedSeconds: Double = 0
            var mergedActivations = 0
            for bid in def.bundleIDs {
                if let rec = usageByBundle[bid.lowercased()] {
                    mergedSeconds += rec.totalActiveSeconds
                    mergedActivations += rec.activationCount
                }
            }
            let baseline = agentSessionBaselines[id] ?? .distantFuture
            let hasFreshSession = stats.lastActive > baseline.addingTimeInterval(5)
            let foregroundReady = mergedSeconds >= Self.encounterActiveSecondsThreshold
                || (mergedActivations >= Self.encounterShortToolMinActivations && mergedSeconds >= Self.encounterShortToolMinSeconds)

            guard foregroundReady || hasFreshSession else { continue }

            let score = mergedSeconds + (hasFreshSession ? 600 : 0)
            if score > bestScore {
                bestScore = score
                bestCandidate = WildEncounter(
                    id: id,
                    bundleID: def.bundleIDs.first ?? id,
                    appName: def.name,
                    category: .coding,
                    encounteredAt: refNow,
                    activeSecondsAtEncounter: mergedSeconds,
                    isCodingAgent: true,
                    isShiny: false
                )
            }
        }

        /*
        // 暂停未登记通用桌面软件的动态识别与基因拼装偶遇。
        for rec in usageRecords {
            guard isEligibleGeneralBundleID(rec.bundleID) else { continue }
            guard canonicalCodingAgent(forBundleID: rec.bundleID) == nil else { continue }

            let id = "app:\(rec.bundleID)"
            guard captured[id] == nil, wildEncounters[id] == nil, !isSkipped(id, at: refNow) else { continue }

            let ready = rec.totalActiveSeconds >= Self.encounterActiveSecondsThreshold
                || (rec.activationCount >= Self.encounterShortToolMinActivations && rec.totalActiveSeconds >= Self.encounterShortToolMinSeconds)
            guard ready else { continue }

            if rec.totalActiveSeconds > bestScore {
                bestScore = rec.totalActiveSeconds
                let def = AgentDef.fromAppRecord(rec)
                bestCandidate = WildEncounter(
                    id: id,
                    bundleID: rec.bundleID,
                    appName: rec.appName,
                    category: rec.category,
                    encounteredAt: refNow,
                    activeSecondsAtEncounter: rec.totalActiveSeconds,
                    isCodingAgent: false,
                    isShiny: def.gene?.isShiny ?? false
                )
            }
        }
        */

        // 已登记的精选 App 宠物仍可按活跃时长偶遇；定义来自 CustomAppSprites，不做动态基因拼装。
        for rec in usageRecords {
            guard isEligibleGeneralBundleID(rec.bundleID),
                  let def = predefinedAppDef(forBundleID: rec.bundleID) else { continue }
            let id = def.id
            guard captured[id] == nil, wildEncounters[id] == nil, !isSkipped(id, at: refNow) else { continue }

            let ready = rec.totalActiveSeconds >= Self.encounterActiveSecondsThreshold
                || (rec.activationCount >= Self.encounterShortToolMinActivations && rec.totalActiveSeconds >= Self.encounterShortToolMinSeconds)
            guard ready else { continue }

            if rec.totalActiveSeconds > bestScore {
                bestScore = rec.totalActiveSeconds
                bestCandidate = WildEncounter(
                    id: id,
                    bundleID: rec.bundleID,
                    appName: def.name,
                    category: def.category,
                    encounteredAt: refNow,
                    activeSecondsAtEncounter: rec.totalActiveSeconds,
                    isCodingAgent: false,
                    isShiny: def.gene?.isShiny ?? false
                )
            }
        }

        if let candidate = bestCandidate {
            wildEncounters[candidate.id] = candidate
            lastEncounterAt = refNow
            encountersDayKey = todayKey
            encountersTodayCount += 1
            encountersLifetimeCount += 1
            save()
            return candidate
        }

        if dirty { save() }
        return nil
    }

    @discardableResult
    func pruneExpiredWildEncounters(now: Date? = nil) -> Bool {
        let refNow = now ?? nowProvider()
        let before = wildEncounters.count
        wildEncounters = wildEncounters.filter { _, enc in
            refNow.timeIntervalSince(enc.encounteredAt) < Self.encounterExpirationSeconds
        }
        let changed = wildEncounters.count != before
        return changed
    }

    // MARK: - 收养 / 跳过 / 设置

    @discardableResult
    func capture(id: String, now: Date? = nil) -> PetGrowthProfile? {
        guard let wild = wildEncounters.removeValue(forKey: id) else { return nil }
        let refNow = now ?? nowProvider()
        let profile = makeInitialProfile(
            id: wild.id,
            appName: wild.appName,
            bundleID: wild.bundleID,
            category: wild.category,
            now: refNow,
            isShinyOverride: wild.isShiny ? true : nil
        )
        captured[id] = profile
        skippedUntil.removeValue(forKey: id)
        save()
        return profile
    }

    /// 本次跳过：移出当前偶遇列表并冷却 3 天，之后继续使用该软件可再次偶遇。
    func skip(id: String, now: Date? = nil) {
        let refNow = now ?? nowProvider()
        if wildEncounters.removeValue(forKey: id) != nil {
            skippedUntil[id] = refNow.addingTimeInterval(Self.skipCooldownSeconds)
            save()
        }
    }

    func updateSettings(_ update: (inout EncounterSettings) -> Void) {
        update(&settings)
        settings.maxDesktopPets = settings.maxDesktopPets.map { max(1, $0) }
        save()
    }

    // MARK: - 活跃日 + 同日微加成成长结算（永不掉级）

    @discardableResult
    func creditGrowth(
        for id: String,
        todayActiveSeconds: TimeInterval,
        hasNewAgentSession: Bool = false,
        lastActiveAt: Date? = nil,
        now: Date? = nil
    ) -> (didLevelUp: Bool, newLevel: Int) {
        guard var profile = captured[id] else { return (false, 1) }
        let refNow = now ?? nowProvider()
        let todayKey = AppUsageTracker.dayKey(for: refNow, calendar: calendar)
        let oldLevel = profile.level
        var changed = false

        if let lastActiveAt, lastActiveAt > profile.lastActiveAt {
            profile.lastActiveAt = lastActiveAt
            changed = true
        }

        if profile.lastCreditedDayKey != todayKey {
            if todayActiveSeconds >= Self.activeDayForegroundSeconds || hasNewAgentSession {
                profile.activeDays += 1
                profile.totalXP += Self.activeDayXP
                profile.lastCreditedDayKey = todayKey
                profile.lastCreditedDayOverflowXP = 0
                changed = true
            }
        }

        if profile.lastCreditedDayKey == todayKey {
            let extraSeconds = max(0, todayActiveSeconds - Self.activeDayForegroundSeconds)
            let steps = Int(extraSeconds / Self.overflowStepSeconds)
            let targetOverflow = min(Self.overflowMaxDailyXP, steps * Self.overflowStepXP)
            if targetOverflow > profile.lastCreditedDayOverflowXP {
                profile.totalXP += targetOverflow - profile.lastCreditedDayOverflowXP
                profile.lastCreditedDayOverflowXP = targetOverflow
                changed = true
            }
        }

        if changed {
            captured[id] = profile
            save()
        }
        return (profile.level > oldLevel, profile.level)
    }

    // MARK: - 解析宠物定义

    func canonicalCodingAgent(forBundleID bundleID: String) -> AgentDef? {
        codingAgentByBundleID[bundleID.lowercased()]
    }

    func agentDef(forWild encounter: WildEncounter) -> AgentDef {
        if let coding = codingAgentByID[encounter.id] {
            return coding
        }
        let rec = AppUsageRecord(bundleID: encounter.bundleID, appName: encounter.appName, category: encounter.category)
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: encounter.bundleID)
        return AgentDef.fromAppRecord(rec, appURL: url, isShinyOverride: encounter.isShiny)
    }

    func agentDef(forProfile profile: PetGrowthProfile) -> AgentDef {
        if let coding = codingAgentByID[profile.id] {
            return coding
        }
        let rec = AppUsageRecord(bundleID: profile.bundleID, appName: profile.appName, category: profile.category)
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: profile.bundleID)
        return AgentDef.fromAppRecord(rec, appURL: url, isShinyOverride: profile.isShinyOverride)
    }

    // MARK: - 仅本地 Debug 使用的工具方法（Release 编译完全剔除）

    #if DEBUG
    @discardableResult
    func debugTriggerEncounter(now: Date? = nil) -> WildEncounter? {
        let refNow = now ?? nowProvider()
        // Debug 偶遇限定在 Catalog 与 CustomAppSprites 中登记的系统预置宠物。
        let candidates = systemPredefinedPetDefs.filter { captured[$0.id] == nil && wildEncounters[$0.id] == nil }
        let randomizedCandidates = candidates.shuffled()
        if let def = randomizedCandidates.first(where: { !isSkipped($0.id, at: refNow) }) ?? randomizedCandidates.first {
            let enc = WildEncounter(
                id: def.id,
                bundleID: def.bundleIDs.first ?? def.id,
                appName: def.name,
                category: def.category,
                encounteredAt: refNow,
                activeSecondsAtEncounter: 600,
                isCodingAgent: def.isCodingAgent,
                isShiny: def.gene?.isShiny ?? false
            )
            wildEncounters[enc.id] = enc
            skippedUntil.removeValue(forKey: enc.id)
            lastEncounterAt = refNow
            let todayKey = AppUsageTracker.dayKey(for: refNow, calendar: calendar)
            if encountersDayKey != todayKey {
                encountersDayKey = todayKey
                encountersTodayCount = 0
            }
            encountersTodayCount += 1
            encountersLifetimeCount += 1
            save()
            return enc
        }
        return nil
    }

    @discardableResult
    func debugTriggerAllPredefinedEncounters(now: Date? = nil) -> [WildEncounter] {
        let refNow = now ?? nowProvider()
        let candidates = systemPredefinedPetDefs.filter {
            captured[$0.id] == nil && wildEncounters[$0.id] == nil
        }
        let encounters = candidates.map { def in
            WildEncounter(
                id: def.id,
                bundleID: def.bundleIDs.first ?? def.id,
                appName: def.name,
                category: def.category,
                encounteredAt: refNow,
                activeSecondsAtEncounter: Self.encounterActiveSecondsThreshold,
                isCodingAgent: def.isCodingAgent,
                isShiny: def.gene?.isShiny ?? false
            )
        }
        guard !encounters.isEmpty else { return [] }
        let todayKey = AppUsageTracker.dayKey(for: refNow, calendar: calendar)
        if encountersDayKey != todayKey {
            encountersDayKey = todayKey
            encountersTodayCount = 0
        }
        for encounter in encounters {
            wildEncounters[encounter.id] = encounter
            skippedUntil.removeValue(forKey: encounter.id)
        }
        lastEncounterAt = refNow
        encountersTodayCount += encounters.count
        encountersLifetimeCount += encounters.count
        save()
        return encounters
    }

    @discardableResult
    func debugGrantActiveDay(for id: String, now: Date? = nil) -> (didLevelUp: Bool, newLevel: Int) {
        guard var profile = captured[id] else { return (false, 1) }
        let oldLevel = profile.level
        profile.activeDays += 1
        profile.totalXP += Self.activeDayXP
        profile.lastActiveAt = now ?? nowProvider()
        captured[id] = profile
        save()
        return (profile.level > oldLevel, profile.level)
    }

    @discardableResult
    func debugResetToSingleStarter(
        installedAgents: [(AgentDef, AgentStats)],
        installedApps: [AppUsageRecord],
        now: Date? = nil
    ) -> PetGrowthProfile? {
        hasInitializedStarter = false
        captured.removeAll()
        wildEncounters.removeAll()
        skippedUntil.removeAll()
        lastEncounterAt = nil
        encountersDayKey = nil
        encountersTodayCount = 0
        encountersLifetimeCount = 0
        agentSessionBaselines.removeAll()
        return ensureStarterInitialized(installedAgents: installedAgents, installedApps: installedApps, now: now)
    }
    #endif

    // MARK: - Helpers & Persistence

    private var systemPredefinedPetDefs: [AgentDef] {
        Catalog.all + CustomAppSprites.all.compactMap { entry in
            guard let bundleID = entry.bundleIDs.first else { return nil }
            return predefinedAppDef(forBundleID: bundleID)
        }
    }

    private func predefinedAppDef(forBundleID bundleID: String) -> AgentDef? {
        guard let entry = CustomAppSprites.entry(forBundleID: bundleID) else { return nil }
        let record = AppUsageRecord(
            bundleID: bundleID,
            appName: entry.displayName,
            category: AppCategory.infer(bundleID: bundleID)
        )
        return AgentDef.fromAppRecord(record, sprite: entry.sprite)
    }

    private func isEligibleGeneralBundleID(_ bundleID: String) -> Bool {
        guard !bundleID.isEmpty else { return false }
        if bundleID == Bundle.main.bundleIdentifier { return false }
        return !Self.excludedBundleIDs.contains(bundleID)
    }

    private func canGenerateEncounter(at date: Date) -> Bool {
        guard let firstCapturedAt = captured.values.map(\.capturedAt).min() else {
            return encountersTodayCount < Self.maxEncountersPerDay
        }

        let firstDay = calendar.startOfDay(for: firstCapturedAt)
        let currentDay = calendar.startOfDay(for: date)
        let elapsedDays = calendar.dateComponents([.day], from: firstDay, to: currentDay).day ?? 0

        if elapsedDays <= 0 {
            return encountersTodayCount < Self.initialDayEncounterLimit
                && encountersLifetimeCount < Self.initialTwoDayEncounterLimit
        }
        if elapsedDays == 1 {
            return encountersLifetimeCount < Self.initialTwoDayEncounterLimit
        }
        return encountersTodayCount < Self.maxEncountersPerDay
    }

    private func makeInitialProfile(
        id: String,
        appName: String,
        bundleID: String,
        category: AppCategory,
        now: Date,
        isShinyOverride: Bool?
    ) -> PetGrowthProfile {
        PetGrowthProfile(
            id: id,
            appName: appName,
            bundleID: bundleID,
            category: category,
            capturedAt: now,
            activeDays: 0,
            totalXP: 0,
            lastCreditedDayKey: nil,
            lastCreditedDayOverflowXP: 0,
            lastActiveAt: now,
            isShinyOverride: isShinyOverride
        )
    }

    private func load() {
        guard let storageURL, let data = try? Data(contentsOf: storageURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let state = try? decoder.decode(PersistedState.self, from: data) else { return }
        hasInitializedStarter = state.hasInitializedStarter
        captured = state.captured
        wildEncounters = state.wildEncounters
        skippedUntil = state.skippedUntil
        lastEncounterAt = state.lastEncounterAt
        encountersDayKey = state.encountersDayKey
        encountersTodayCount = state.encountersTodayCount
        encountersLifetimeCount = state.encountersLifetimeCount
        agentSessionBaselines = state.agentSessionBaselines
        settings = state.settings
    }

    func save() {
        guard let storageURL else { return }
        let dir = storageURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let state = PersistedState(
            version: 1,
            hasInitializedStarter: hasInitializedStarter,
            captured: captured,
            wildEncounters: wildEncounters,
            skippedUntil: skippedUntil,
            lastEncounterAt: lastEncounterAt,
            encountersDayKey: encountersDayKey,
            encountersTodayCount: encountersTodayCount,
            encountersLifetimeCount: encountersLifetimeCount,
            agentSessionBaselines: agentSessionBaselines,
            settings: settings
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: storageURL, options: .atomic)
    }
}
