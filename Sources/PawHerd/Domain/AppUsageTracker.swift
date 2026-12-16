import AppKit
import CoreGraphics
import Foundation

/// 通用软件分类（用于后续性格原型与配件基因映射）
enum AppCategory: String, Codable, CaseIterable {
    case coding
    case social
    case media
    case design
    case productivity
    case browser
    case game
    case utility
    case other

    var displayName: String {
        switch self {
        case .coding: return L10n.tr("编程开发", en: "Coding", ja: "開発")
        case .social: return L10n.tr("社交沟通", en: "Social", ja: "SNS・チャット")
        case .media: return L10n.tr("影音娱乐", en: "Media", ja: "メディア")
        case .design: return L10n.tr("设计创作", en: "Design", ja: "デザイン")
        case .productivity: return L10n.tr("效率办公", en: "Productivity", ja: "仕事効率化")
        case .browser: return L10n.tr("浏览器", en: "Browser", ja: "ブラウザ")
        case .game: return L10n.tr("游戏", en: "Games", ja: "ゲーム")
        case .utility: return L10n.tr("实用工具", en: "Utilities", ja: "ユーティリティ")
        case .other: return L10n.tr("其他", en: "Other", ja: "その他")
        }
    }

    static func infer(bundleID: String, lsCategory: String? = nil) -> AppCategory {
        let lowerID = bundleID.lowercased()
        if let mapped = knownBundleCategory(lowerID) {
            return mapped
        }
        if let ls = lsCategory?.lowercased() {
            if ls.contains("developer-tools") { return .coding }
            if ls.contains("social-networking") { return .social }
            if ls.contains("music") || ls.contains("video") || ls.contains("entertainment") { return .media }
            if ls.contains("graphics-design") || ls.contains("photography") { return .design }
            if ls.contains("productivity") || ls.contains("business") || ls.contains("finance") || ls.contains("education") {
                return .productivity
            }
            if ls.contains("games") || ls.hasSuffix("-games") { return .game }
            if ls.contains("utilities") { return .utility }
        }
        return .other
    }

    private static func knownBundleCategory(_ lowerID: String) -> AppCategory? {
        // Coding & terminal tools
        if lowerID.hasPrefix("com.jetbrains.") ||
            lowerID.contains("vscode") ||
            lowerID.contains("cursor") ||
            lowerID.contains("claude") ||
            lowerID.contains("codex") ||
            lowerID.contains("antigravity") ||
            lowerID.contains("codebuddy") ||
            lowerID.contains("workbuddy") ||
            lowerID.contains("trae") ||
            lowerID == "com.tencent.webplusdevtools" ||
            lowerID == "com.apple.dt.xcode" ||
            lowerID == "com.apple.terminal" ||
            lowerID == "com.googlecode.iterm2" ||
            lowerID == "dev.warp.warp-stable" ||
            lowerID == "com.mitchellh.ghostty" ||
            lowerID == "com.github.wez.wezterm" {
            return .coding
        }
        // Browsers
        if lowerID == "com.apple.safari" ||
            lowerID == "com.google.chrome" ||
            lowerID == "com.google.chrome.canary" ||
            lowerID == "company.thebrowser.browser" ||
            lowerID == "org.mozilla.firefox" ||
            lowerID == "com.microsoft.edgemac" ||
            lowerID == "com.brave.browser" ||
            lowerID == "com.operasoftware.opera" ||
            lowerID == "com.vivaldi.vivaldi" {
            return .browser
        }
        // Social & messaging
        if lowerID == "com.tencent.xinwechat" ||
            lowerID == "com.tencent.qq" ||
            lowerID == "com.tinyspeck.slackmacgap" ||
            lowerID == "com.hnc.discord" ||
            lowerID == "ru.keepcoder.telegram" ||
            lowerID == "com.apple.mobilesms" ||
            lowerID == "net.whatsapp.whatsapp" ||
            lowerID == "com.electron.lark" ||
            lowerID == "com.bytedance.feishu" ||
            lowerID == "com.larksuite.larkapp" ||
            lowerID == "com.alibaba.dingtalkmac" ||
            lowerID == "com.tencent.weworkmac" ||
            lowerID == "com.tencent.meeting" ||
            lowerID == "com.xingin.xhs" {
            return .social
        }
        // Media & entertainment
        if lowerID == "com.spotify.client" ||
            lowerID == "com.netease.163music" ||
            lowerID == "com.tencent.qqmusicmac" ||
            lowerID == "com.apple.music" ||
            lowerID == "com.apple.tv" ||
            lowerID == "com.colliderli.iina" ||
            lowerID == "org.videolan.vlc" ||
            lowerID.hasPrefix("tv.danmaku.") ||
            lowerID.contains("douyin") ||
            lowerID.contains("tiktok") {
            return .media
        }
        // Design & creative
        if lowerID == "com.figma.desktop" ||
            lowerID == "com.bohemiancoding.sketch3" ||
            lowerID.hasPrefix("com.adobe.") ||
            lowerID == "org.blenderfoundation.blender" ||
            lowerID == "com.pixelmatorteam.pixelmator.x" {
            return .design
        }
        // Productivity
        if lowerID == "md.obsidian" ||
            lowerID == "notion.id" ||
            lowerID == "com.apple.notes" ||
            lowerID == "com.apple.mail" ||
            lowerID == "com.apple.ical" ||
            lowerID == "com.apple.reminders" ||
            lowerID == "com.apple.stocks" ||
            lowerID == "com.apple.iwork.numbers" ||
            lowerID == "com.apple.iwork.pages" ||
            lowerID == "com.tencent.docs" ||
            lowerID == "com.tencent.tdocs" ||
            lowerID == "com.tencent.docs.mac" ||
            lowerID == "com.microsoft.word" ||
            lowerID == "com.microsoft.excel" ||
            lowerID == "com.microsoft.powerpoint" ||
            lowerID == "com.linear" ||
            lowerID == "com.google.gemini" ||
            lowerID.hasPrefix("com.deepseek.") {
            return .productivity
        }
        // Utilities
        if lowerID == "com.apple.weather" || lowerID == "com.apple.clock" || lowerID == "com.apple.passwords" || lowerID == "com.apple.calculator" || lowerID == "com.apple.maps" {
            return .utility
        }
        // Games
        if lowerID == "com.valvesoftware.steam" ||
            lowerID.hasPrefix("com.blizzard.") ||
            lowerID.hasPrefix("com.riotgames.") {
            return .game
        }
        return nil
    }
}

/// 软件宠物的发现与收录状态。
enum DiscoveryStatus: String, Codable {
    case undiscovered
    case captured
    case ignored
}

/// 单个 macOS 软件的本地零隐私使用元数据（仅记录 bundleID、名称、分类与聚合时长，绝不记录窗口标题或内容）
struct AppUsageRecord: Codable, Equatable {
    let bundleID: String
    var appName: String
    var category: AppCategory
    var totalActiveSeconds: Double
    var dailyActiveSeconds: [String: Double]
    var hourlyActiveSeconds: [String: Double]
    var activationCount: Int
    var firstSeen: Date
    var lastActive: Date
    var status: DiscoveryStatus

    init(
        bundleID: String,
        appName: String,
        category: AppCategory,
        totalActiveSeconds: Double = 0,
        dailyActiveSeconds: [String: Double] = [:],
        hourlyActiveSeconds: [String: Double] = [:],
        activationCount: Int = 0,
        firstSeen: Date = Date(),
        lastActive: Date = .distantPast,
        status: DiscoveryStatus = .undiscovered
    ) {
        self.bundleID = bundleID
        self.appName = appName
        self.category = category
        self.totalActiveSeconds = totalActiveSeconds
        self.dailyActiveSeconds = dailyActiveSeconds
        self.hourlyActiveSeconds = hourlyActiveSeconds
        self.activationCount = activationCount
        self.firstSeen = firstSeen
        self.lastActive = lastActive
        self.status = status
    }

    /// 计算最近 24 小时滚动活跃时长（基于按小时分桶）
    func recent24hSeconds(now: Date = Date(), calendar: Calendar = .current) -> Double {
        var total = 0.0
        for h in 0..<24 {
            if let date = calendar.date(byAdding: .hour, value: -h, to: now) {
                let key = AppUsageTracker.hourKey(for: date, calendar: calendar)
                total += hourlyActiveSeconds[key] ?? 0
            }
        }
        return total
    }

    /// 计算最近 N 天（含今天）累计活跃时长
    func recentDaysSeconds(_ days: Int, now: Date = Date(), calendar: Calendar = .current) -> Double {
        guard days > 0 else { return 0 }
        var total = 0.0
        for d in 0..<days {
            if let date = calendar.date(byAdding: .day, value: -d, to: now) {
                let key = AppUsageTracker.dayKey(for: date, calendar: calendar)
                total += dailyActiveSeconds[key] ?? 0
            }
        }
        return total
    }

    mutating func pruneBuckets(now: Date, calendar: Calendar = .current) {
        if dailyActiveSeconds.count > 14 {
            var validDays = Set<String>()
            validDays.reserveCapacity(14)
            for d in 0..<14 {
                if let date = calendar.date(byAdding: .day, value: -d, to: now) {
                    validDays.insert(AppUsageTracker.dayKey(for: date, calendar: calendar))
                }
            }
            dailyActiveSeconds = dailyActiveSeconds.filter { validDays.contains($0.key) }
        }
        if hourlyActiveSeconds.count > 48 {
            var validHours = Set<String>()
            validHours.reserveCapacity(48)
            for h in 0..<48 {
                if let date = calendar.date(byAdding: .hour, value: -h, to: now) {
                    validHours.insert(AppUsageTracker.hourKey(for: date, calendar: calendar))
                }
            }
            hourlyActiveSeconds = hourlyActiveSeconds.filter { validHours.contains($0.key) }
        }
    }
}

/// 合并后的活跃度快照（用于匹配可能拥有多个 bundleID 的宠物定义）
struct MergedAppUsage: Equatable {
    var totalSeconds: TimeInterval = 0
    var todaySeconds: TimeInterval = 0
    var recent24hSeconds: TimeInterval = 0
    var activationCount: Int = 0
    var lastActive: Date = .distantPast
    var isForeground: Bool = false
}

/// 零权限前台软件活跃度统计器：
/// - 仅通过 NSWorkspace 前台切换通知 + 系统/屏幕休眠通知 + CGEventSource 空闲秒数防挂机
/// - 无需任何屏幕录制、辅助功能或完全磁盘访问权限
/// - 本地 JSON 持久化仅保存聚合时长与元信息，不采集任何窗口标题或用户内容
final class AppUsageTracker {
    struct PersistedStore: Codable {
        var version: Int = 1
        var records: [String: AppUsageRecord]
    }

    static let afkThresholdSeconds: TimeInterval = 60.0
    static let sampleIntervalSeconds: TimeInterval = 5.0
    static let maxSingleTickSeconds: TimeInterval = 10.0
    static let saveDebounceSeconds: TimeInterval = 30.0

    private static let ignoredBundleIDs: Set<String> = [
        "com.apple.loginwindow",
        "com.apple.ScreenSaver.Engine",
        "com.apple.UserNotificationCenter",
        "com.apple.Spotlight",
        "com.apple.dock",
        "com.apple.systemuiserver",
        "com.apple.controlcenter",
        "com.apple.notificationcenterui",
    ]

    static var defaultStorageURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("PawHerd", isDirectory: true)
            .appendingPathComponent("app-usage.json")
    }

    private let storageURL: URL?
    private let idleSecondsProvider: () -> TimeInterval
    private let nowProvider: () -> Date
    private let calendar: Calendar

    private var records: [String: AppUsageRecord] = [:]
    private var lsCategoryCache: [String: String?] = [:]
    private(set) var currentForegroundBundleID: String?
    private(set) var isPaused = false
    private var lastSampleDate: Date?
    private var lastSaveDate: Date = .distantPast
    private var dirty = false
    private var observers: [NSObjectProtocol] = []
    private var sampleTimer: Timer?

    var onActiveAppChanged: ((String?) -> Void)?

    init(
        storageURL: URL? = AppUsageTracker.defaultStorageURL,
        idleSecondsProvider: @escaping () -> TimeInterval = {
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        },
        nowProvider: @escaping () -> Date = { Date() },
        calendar: Calendar = .current
    ) {
        self.storageURL = storageURL
        self.idleSecondsProvider = idleSecondsProvider
        self.nowProvider = nowProvider
        self.calendar = calendar
        load()
    }

    deinit {
        stop()
    }

    func start() {
        guard sampleTimer == nil else { return }
        let wsNC = NSWorkspace.shared.notificationCenter

        observers.append(wsNC.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let self else { return }
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self.handleFrontmostApplication(app)
        })

        observers.append(wsNC.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.pause() })

        observers.append(wsNC.addObserver(
            forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.pause() })

        observers.append(wsNC.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.resume() })

        observers.append(wsNC.addObserver(
            forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.resume() })

        // 捕获启动瞬间的前台应用
        handleFrontmostApplication(NSWorkspace.shared.frontmostApplication)

        let timer = Timer(timeInterval: Self.sampleIntervalSeconds, repeats: true) { [weak self] _ in
            self?.sampleTick()
        }
        timer.tolerance = 1.0
        RunLoop.main.add(timer, forMode: .common)
        sampleTimer = timer
    }

    func stop() {
        sampleTimer?.invalidate()
        sampleTimer = nil
        let wsNC = NSWorkspace.shared.notificationCenter
        for obs in observers { wsNC.removeObserver(obs) }
        observers.removeAll()
        sampleTick()
        flushAndSave()
    }

    func pause() {
        sampleTick()
        isPaused = true
        lastSampleDate = nil
        flushAndSave()
    }

    func resume() {
        isPaused = false
        lastSampleDate = nowProvider()
        handleFrontmostApplication(NSWorkspace.shared.frontmostApplication)
    }

    /// 前台应用切换处理（可从通知直接调用，也支持单元测试注入）
    func handleFrontmostApplication(_ app: NSRunningApplication?) {
        guard let app,
              app.activationPolicy == .regular,
              let bundleID = app.bundleIdentifier,
              shouldTrack(bundleID: bundleID) else {
            sampleTick()
            let prev = currentForegroundBundleID
            currentForegroundBundleID = nil
            lastSampleDate = nowProvider()
            if prev != nil { onActiveAppChanged?(nil) }
            return
        }

        let name = app.localizedName ?? app.bundleURL?.deletingPathExtension().lastPathComponent ?? bundleID
        let lsCategory: String?
        if let cached = lsCategoryCache[bundleID] {
            lsCategory = cached
        } else if let existing = records[bundleID], existing.category != .other {
            lsCategory = nil
        } else {
            let resolved = app.bundleURL.flatMap { Bundle(url: $0)?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String }
            lsCategoryCache[bundleID] = resolved
            lsCategory = resolved
        }
        activateApp(bundleID: bundleID, appName: name, lsCategory: lsCategory)
    }

    /// 纯数据入口：记录某软件成为前台焦点（便于单元测试与解耦调用）
    func activateApp(bundleID: String, appName: String, lsCategory: String? = nil) {
        guard shouldTrack(bundleID: bundleID) else { return }
        let now = nowProvider()

        // 先结算上一个前台应用的未入账活跃时长
        if !isPaused, currentForegroundBundleID != nil {
            accumulateElapsed(until: now)
        }

        let prev = currentForegroundBundleID
        currentForegroundBundleID = bundleID
        lastSampleDate = now

        var rec = records[bundleID] ?? AppUsageRecord(
            bundleID: bundleID,
            appName: appName,
            category: AppCategory.infer(bundleID: bundleID, lsCategory: lsCategory),
            firstSeen: now,
            lastActive: now
        )
        rec.appName = appName
        if rec.category == .other {
            rec.category = AppCategory.infer(bundleID: bundleID, lsCategory: lsCategory)
        }
        if prev != bundleID {
            rec.activationCount += 1
        }
        rec.lastActive = max(rec.lastActive, now)
        records[bundleID] = rec
        dirty = true
        saveIfDebounced(now: now)

        if prev != bundleID {
            onActiveAppChanged?(bundleID)
        }
    }

    /// 定时采样：结合防挂机检测累加当前前台软件的有效活跃秒数
    func sampleTick() {
        let now = nowProvider()
        guard !isPaused else {
            lastSampleDate = nil
            return
        }
        accumulateElapsed(until: now)
        saveIfDebounced(now: now)
    }

    private func accumulateElapsed(until now: Date) {
        defer { lastSampleDate = now }
        guard let bundleID = currentForegroundBundleID,
              let last = lastSampleDate else {
            return
        }
        let rawDelta = now.timeIntervalSince(last)
        guard rawDelta > 0 else { return }
        let idle = idleSecondsProvider()
        guard idle < Self.afkThresholdSeconds else { return }

        let dt = min(rawDelta, Self.maxSingleTickSeconds)
        guard var rec = records[bundleID] else { return }

        let dKey = Self.dayKey(for: now, calendar: calendar)
        let hKey = Self.hourKey(for: now, calendar: calendar)
        rec.totalActiveSeconds += dt
        rec.dailyActiveSeconds[dKey, default: 0] += dt
        rec.hourlyActiveSeconds[hKey, default: 0] += dt
        rec.lastActive = max(rec.lastActive, now)
        rec.pruneBuckets(now: now, calendar: calendar)
        records[bundleID] = rec
        dirty = true
    }

    func shouldTrack(bundleID: String) -> Bool {
        guard !bundleID.isEmpty else { return false }
        if bundleID == Bundle.main.bundleIdentifier { return false }
        if Self.ignoredBundleIDs.contains(bundleID) { return false }
        return true
    }

    func record(forBundleID bundleID: String) -> AppUsageRecord? {
        records[bundleID]
    }

    func allRecords() -> [AppUsageRecord] {
        records.values.sorted { $0.totalActiveSeconds > $1.totalActiveSeconds }
    }

    func mergedUsage(forBundleIDs bundleIDs: [String], now: Date? = nil) -> MergedAppUsage {
        guard !bundleIDs.isEmpty else { return MergedAppUsage() }
        let refNow = now ?? nowProvider()
        let todayKey = Self.dayKey(for: refNow, calendar: calendar)
        let activeNotAFK = !isPaused && idleSecondsProvider() < Self.afkThresholdSeconds
        var merged = MergedAppUsage()
        for bid in bundleIDs {
            if let rec = records[bid] {
                merged.totalSeconds += rec.totalActiveSeconds
                merged.todaySeconds += rec.dailyActiveSeconds[todayKey] ?? 0
                merged.recent24hSeconds += rec.recent24hSeconds(now: refNow, calendar: calendar)
                merged.activationCount += rec.activationCount
                merged.lastActive = max(merged.lastActive, rec.lastActive)
            }
            if activeNotAFK && currentForegroundBundleID == bid {
                merged.isForeground = true
            }
        }
        return merged
    }

    func setDiscoveryStatus(_ status: DiscoveryStatus, forBundleID bundleID: String) {
        guard var rec = records[bundleID] else { return }
        guard rec.status != status else { return }
        rec.status = status
        records[bundleID] = rec
        dirty = true
        flushAndSave()
    }

    func flushAndSave() {
        guard dirty, let storageURL else { return }
        dirty = false
        lastSaveDate = nowProvider()
        let dir = storageURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(PersistedStore(records: records)) else { return }
        try? data.write(to: storageURL, options: .atomic)
    }

    private func saveIfDebounced(now: Date) {
        guard dirty, now.timeIntervalSince(lastSaveDate) >= Self.saveDebounceSeconds else { return }
        flushAndSave()
    }

    private func load() {
        guard let storageURL, let data = try? Data(contentsOf: storageURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let store = try? decoder.decode(PersistedStore.self, from: data) {
            records = store.records
        }
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func hourKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        return String(format: "%04d-%02d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0)
    }
}
