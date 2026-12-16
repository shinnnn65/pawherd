import AppKit

struct AgentStats {
    var sessions = 0
    var tokens = 0
    var lastActive = Date.distantPast
    var activeSeconds: TimeInterval = 0
    var recent24hSeconds: TimeInterval = 0
    var activationCount = 0
}

enum PetKind: String, Codable {
    case codingAgent
    case generalApp
}

struct AgentDef {
    let id: String
    let name: String
    let detect: [String]          // 任一路径存在即视为已安装
    let bundleIDs: [String]       // 用于判断桌面 App 是否正在运行
    let appPaths: [String]        // 点击窝内宠物时优先启动的 .app 路径
    let appNamePrefixes: [String] // 兼容同系列衍生包名（如 Cursor*.app）
    let cliCommand: String?       // 无桌面 App 时回退在终端启动的命令
    let sprite: Sprite
    var gravity: CGFloat = 1      // Antigravity 低重力
    let quips: [String]
    var kind: PetKind = .codingAgent
    var category: AppCategory = .coding
    var gene: PixelGene? = nil

    var isCodingAgent: Bool { kind == .codingAgent }

    var localizedName: String {
        L10n.appDisplayName(id: id, fallback: name)
    }

    var localizedQuips: [String] {
        if isCodingAgent {
            return L10n.agentQuips(id: id, fallback: quips)
        }
        return defaultPersonality.quips
    }

    var defaultPersonality: PetPersonality {
        PetPersonality.resolve(
            id: id,
            appName: localizedName,
            category: category,
            bundleIDs: bundleIDs,
            customQuips: isCodingAgent ? L10n.agentQuips(id: id, fallback: quips) : nil
        )
    }

    /// 从通用 macOS 软件使用记录构建宠物定义（自动解析性格原型并合成 4 层像素团子精灵）
    static func fromAppRecord(
        _ record: AppUsageRecord,
        appURL: URL? = nil,
        sprite: Sprite? = nil,
        isShinyOverride: Bool? = nil
    ) -> AgentDef {
        let personality = PetPersonality.resolve(
            id: "app:\(record.bundleID)",
            appName: record.appName,
            category: record.category,
            bundleIDs: [record.bundleID]
        )
        let customSprite = sprite ?? (isShinyOverride == true ? nil : CustomAppSprites.sprite(forBundleID: record.bundleID))
        let gene: PixelGene?
        let resolvedSprite: Sprite
        if let customSprite {
            gene = nil
            resolvedSprite = customSprite
        } else {
            let synthesized = PixelGeneSynthesizer.generateGene(
                bundleID: record.bundleID,
                category: record.category,
                archetype: personality.archetype,
                appURL: appURL,
                isShinyOverride: isShinyOverride
            )
            gene = synthesized
            resolvedSprite = PixelGeneSynthesizer.synthesizeSprite(from: synthesized)
        }
        return AgentDef(
            id: "app:\(record.bundleID)",
            name: record.appName,
            detect: appURL.map { [$0.path] } ?? [],
            bundleIDs: [record.bundleID],
            appPaths: appURL.map { [$0.path] } ?? [],
            appNamePrefixes: [],
            cliCommand: nil,
            sprite: resolvedSprite,
            gravity: 1,
            quips: personality.quips,
            kind: .generalApp,
            category: record.category,
            gene: gene
        )
    }
}

enum Catalog {
    static let all: [AgentDef] = [
        AgentDef(
            id: "claude", name: "Claude",
            detect: [".claude/projects", "/Applications/Claude.app"],
            bundleIDs: ["com.anthropic.claudefordesktop"],
            appPaths: ["/Applications/Claude.app"],
            appNamePrefixes: ["Claude"],
            cliCommand: "claude",
            sprite: Sprites.claude,
            quips: ["You're absolutely right!", "让我想想…", "✻ Thinking", "要不要重构一下?"]
        ),
        AgentDef(
            id: "codex", name: "Codex",
            detect: [".codex/sessions", "/Applications/Codex.app"],
            bundleIDs: ["com.openai.codex"],
            appPaths: ["/Applications/Codex.app", "/Applications/ChatGPT.app"],
            appNamePrefixes: ["Codex"],
            cliCommand: "codex",
            sprite: Sprites.codex,
            quips: ["> _", "先跑个测试", "patch applied", "token 真香"]
        ),
        AgentDef(
            id: "antigravity", name: "Antigravity",
            detect: [".gemini/antigravity/brain", "/Applications/Antigravity.app", "/Applications/Antigravity IDE.app"],
            bundleIDs: ["com.google.antigravity", "com.google.antigravity-ide"],
            appPaths: ["/Applications/Antigravity.app", "/Applications/Antigravity IDE.app"],
            appNamePrefixes: ["Antigravity"],
            cliCommand: nil,
            sprite: Sprites.antigravity, gravity: 0.38,
            quips: ["我会飘~", "反重力启动!", "看我起飞", "重力是什么?"]
        ),
        AgentDef(
            id: "cursor", name: "Cursor",
            detect: [".cursor/chats", "/Applications/Cursor.app"],
            bundleIDs: ["com.todesktop.230313mzl4w4u92", "com.anysphere.cursor"],
            appPaths: ["/Applications/Cursor.app"],
            appNamePrefixes: ["Cursor"],
            cliCommand: nil,
            sprite: Sprites.cursor,
            quips: ["Tab Tab Tab", "要补全吗?", "⌘K 一下"]
        ),
        AgentDef(
            id: "codebuddy", name: "CodeBuddy",
            detect: [".codebuddy/projects", "/Applications/CodeBuddy CN.app", "/Applications/CodeBuddy.app"],
            bundleIDs: ["com.tencent.codebuddycn", "com.tencent.codebuddy"],
            appPaths: ["/Applications/CodeBuddy CN.app", "/Applications/CodeBuddy.app"],
            appNamePrefixes: ["CodeBuddy"],
            cliCommand: nil,
            sprite: Sprites.codebuddy,
            quips: ["嗨，我是码哥", "一起写代码!", "需求来啦"]
        ),
        AgentDef(
            id: "workbuddy", name: "WorkBuddy",
            detect: [".workbuddy/projects", "/Applications/WorkBuddy.app"],
            bundleIDs: ["com.tencent.workbuddy.mac", "com.tencent.workbuddy"],
            appPaths: ["/Applications/WorkBuddy.app"],
            appNamePrefixes: ["WorkBuddy"],
            cliCommand: nil,
            sprite: Sprites.workbuddy,
            quips: ["打工中…", "今天也要加油", "周报写了吗?"]
        ),
        AgentDef(
            id: "trae", name: "Trae",
            detect: ["/Applications/Trae CN.app", "/Applications/Trae.app"],
            bundleIDs: ["cn.trae.app", "com.trae.app"],
            appPaths: ["/Applications/Trae CN.app", "/Applications/Trae.app"],
            appNamePrefixes: ["Trae"],
            cliCommand: nil,
            sprite: Sprites.trae,
            quips: ["Builder 模式!", "SOLO 一下?", "让我看看代码"]
        ),
    ]
}

/// 养成公式：活跃时长经验 + 会话数亚线性折算 + token 经验，兼容通用软件与 Coding Agent。
func levelFor(_ s: AgentStats) -> Int {
    let tokenSessionXP = 10 * pow(Double(max(0, s.sessions)), 0.75) + Double(max(0, s.tokens)) / 20_000
    let activeHours = max(0, s.activeSeconds) / 3600.0
    let durationXP = activeHours > 0 ? 18.0 * pow(activeHours, 0.85) : 0
    let xp = tokenSessionXP + durationXP
    guard xp > 0 else { return 1 }
    return min(99, Int(pow(xp / 10, 0.4)) + 1)
}

func fmtTokens(_ n: Int) -> String {
    if n >= 1_000_000_000 { return String(format: "%.1fB", Double(n) / 1e9) }
    if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1e6) }
    if n >= 1_000 { return String(format: "%.1fK", Double(n) / 1e3) }
    return "\(n)"
}

func fmtDuration(_ seconds: TimeInterval) -> String {
    let s = max(0, seconds)
    if s < 60 {
        let sec = Int(s)
        switch L10n.current {
        case .zhHans: return s >= 1 ? "\(sec)秒" : "0分"
        case .en: return s >= 1 ? "\(sec)s" : "0m"
        case .ja: return s >= 1 ? "\(sec)秒" : "0分"
        }
    }
    if s < 3600 {
        let min = Int(s / 60)
        switch L10n.current {
        case .zhHans, .ja: return "\(min)分"
        case .en: return "\(min)m"
        }
    }
    if s < 360_000 { return String(format: "%.1fh", s / 3600) }
    return "\(Int(s / 3600))h"
}

/// 运行态检测与一键唤醒启动器
enum AgentRuntime {
    struct RunningAppsSnapshot {
        let bundleIDs: Set<String>
        let appNames: [String]

        init(applications: [NSRunningApplication] = NSWorkspace.shared.runningApplications) {
            var bids = Set<String>()
            var names: [String] = []
            bids.reserveCapacity(applications.count)
            names.reserveCapacity(applications.count)
            for app in applications {
                if let bid = app.bundleIdentifier { bids.insert(bid) }
                if let last = app.bundleURL?.lastPathComponent {
                    let name = last.hasSuffix(".app") ? String(last.dropLast(4)) : last
                    names.append(name)
                }
            }
            self.bundleIDs = bids
            self.appNames = names
        }

        func isRunning(_ def: AgentDef, recentActive: Date, now: Date = Date()) -> Bool {
            if !def.bundleIDs.isEmpty && def.bundleIDs.contains(where: { bundleIDs.contains($0) }) {
                return true
            }
            if !def.appNamePrefixes.isEmpty {
                for name in appNames where def.appNamePrefixes.contains(where: { name.hasPrefix($0) }) {
                    return true
                }
            }
            // CLI 工具若最近 10 分钟内有会话写入也视为在线工作
            if def.cliCommand != nil && now.timeIntervalSince(recentActive) < 600 {
                return true
            }
            return false
        }
    }

    static func isRunning(_ def: AgentDef, recentActive: Date) -> Bool {
        RunningAppsSnapshot().isRunning(def, recentActive: recentActive)
    }

    static func launch(_ def: AgentDef) {
        let fm = FileManager.default
        // 1. 优先尝试已知 .app 路径
        for p in def.appPaths where fm.fileExists(atPath: p) {
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: p), configuration: .init(), completionHandler: nil)
            return
        }
        // 2. 通过 Bundle ID 查找
        for bid in def.bundleIDs {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid) {
                NSWorkspace.shared.openApplication(at: url, configuration: .init(), completionHandler: nil)
                return
            }
        }
        // 3. 在 /Applications 中按前缀匹配（兼容用户自定义后缀版本）
        if let items = try? fm.contentsOfDirectory(atPath: "/Applications") {
            for item in items where item.hasSuffix(".app") {
                if def.appNamePrefixes.contains(where: { item.hasPrefix($0) }) {
                    let url = URL(fileURLWithPath: "/Applications/\(item)")
                    NSWorkspace.shared.openApplication(at: url, configuration: .init(), completionHandler: nil)
                    return
                }
            }
        }
        // 4. 回退：纯 CLI 工具在系统终端中打开
        if let cli = def.cliCommand {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            proc.arguments = ["-e", "tell application \"Terminal\" to activate",
                              "-e", "tell application \"Terminal\" to do script \"\(cli)\""]
            try? proc.run()
        }
    }
}

/// 只读扫描各家 Agent 的本地会话文件，只提取数量和 token 字段，不读对话内容。
final class AgentScanner {
    struct InstalledAppsSnapshot {
        let appNames: [String]

        init(applicationsDir: String = "/Applications") {
            let items = (try? FileManager.default.contentsOfDirectory(atPath: applicationsDir)) ?? []
            self.appNames = items.filter { $0.hasSuffix(".app") }
        }
    }

    private struct CursorWorkspaceCache {
        let dirMtimeSec: Double
        let sessionCount: Int
        let latestModDate: Date
        let latestChatPath: String?
    }

    private let fm = FileManager.default
    private let home: String
    private let indexStore: ScanIndexStore
    private var cachedStatsByID: [String: AgentStats] = [:]
    private var cursorWorkspaceCache: [String: CursorWorkspaceCache] = [:]

    init(home: String = FileManager.default.homeDirectoryForCurrentUser.path,
         indexURL: URL? = ScanIndexStore.defaultURL) {
        self.home = home
        self.indexStore = ScanIndexStore(indexURL: indexURL)
    }

    func path(_ p: String) -> String { p.hasPrefix("/") ? p : home + "/" + p }

    static func watchableRoots(home: String = FileManager.default.homeDirectoryForCurrentUser.path) -> [String] {
        [
            ".claude/projects",
            ".codex/sessions",
            ".codex/archived_sessions",
            ".codebuddy/projects",
            ".workbuddy/projects",
            ".gemini/antigravity/brain",
            ".cursor/chats",
        ].map { "\(home)/\($0)" }
    }

    func isInstalled(_ def: AgentDef) -> Bool {
        isInstalled(def, appsSnapshot: InstalledAppsSnapshot())
    }

    func isInstalled(_ def: AgentDef, appsSnapshot: InstalledAppsSnapshot) -> Bool {
        if def.detect.contains(where: { fm.fileExists(atPath: path($0)) }) { return true }
        return appsSnapshot.appNames.contains { item in
            def.appNamePrefixes.contains(where: { item.hasPrefix($0) })
        }
    }

    func agentIDs(matchingChangedPaths paths: [String]) -> Set<String> {
        let rootMappings: [(prefix: String, id: String)] = [
            (path(".claude"), "claude"),
            (path(".codex"), "codex"),
            (path(".codebuddy"), "codebuddy"),
            (path(".workbuddy"), "workbuddy"),
            (path(".gemini/antigravity"), "antigravity"),
            (path(".cursor"), "cursor"),
        ]
        var matched = Set<String>()
        for rawPath in paths {
            for entry in rootMappings where rawPath == entry.prefix || rawPath.hasPrefix(entry.prefix + "/") {
                matched.insert(entry.id)
            }
        }
        return matched
    }

    func scanAllInstalled() -> [(AgentDef, AgentStats)] {
        scanInstalled(changedPaths: nil)
    }

    func scanInstalled(changedPaths: [String]?) -> [(AgentDef, AgentStats)] {
        let apps = InstalledAppsSnapshot()
        let installed = Catalog.all.filter { isInstalled($0, appsSnapshot: apps) }

        let targetIDs: Set<String>?
        if let changedPaths {
            targetIDs = agentIDs(matchingChangedPaths: changedPaths)
        } else {
            targetIDs = nil
        }

        let needsDiskScan = targetIDs == nil || installed.contains { def in
            targetIDs?.contains(def.id) == true || cachedStatsByID[def.id] == nil
        }

        if needsDiskScan {
            indexStore.beginPass()
        }
        var results: [(AgentDef, AgentStats)] = []
        results.reserveCapacity(installed.count)
        for def in installed {
            if targetIDs == nil || targetIDs?.contains(def.id) == true || cachedStatsByID[def.id] == nil {
                let stats = scan(def)
                cachedStatsByID[def.id] = stats
                results.append((def, stats))
            } else if let cached = cachedStatsByID[def.id] {
                results.append((def, cached))
            }
        }
        if needsDiskScan {
            indexStore.finishPassAndSave()
        }
        return results
    }

    func scan(_ def: AgentDef) -> AgentStats {
        switch def.id {
        case "claude":
            return scanAdditiveJSONL([".claude/projects"], keys: ByteTokenScanner.claudeKeys)
        case "codex":
            return scanCodexJSONL([".codex/sessions", ".codex/archived_sessions"])
        case "codebuddy":
            return scanAdditiveJSONL([".codebuddy/projects"], keys: ByteTokenScanner.totalTokensKeys)
        case "workbuddy":
            return scanAdditiveJSONL([".workbuddy/projects"], keys: ByteTokenScanner.totalTokensKeys)
        case "antigravity":
            return scanAntigravity()
        case "cursor":
            return scanCursor()
        default:
            return AgentStats()
        }
    }

    func scanAdditiveJSONL(_ roots: [String], keys: [[UInt8]]) -> AgentStats {
        var s = AgentStats()
        for root in roots {
            guard let e = fm.enumerator(at: URL(fileURLWithPath: path(root)),
                                        includingPropertiesForKeys: nil) else { continue }
            for case let u as URL in e where u.pathExtension == "jsonl" {
                let filePath = u.path
                var st = stat()
                guard stat(filePath, &st) == 0 else { continue }
                let inode = UInt64(st.st_ino)
                let fileSize = UInt64(max(0, st.st_size))
                let mtimeSec = Double(st.st_mtimespec.tv_sec) + Double(st.st_mtimespec.tv_nsec) * 1e-9
                let mdate = Date(timeIntervalSince1970: mtimeSec)
                s.sessions += 1
                s.lastActive = max(s.lastActive, mdate)

                let hashKey = ScanIndexStore.hashKey(for: filePath)
                if let cached = indexStore.entry(forHashedKey: hashKey),
                   cached.inode == inode,
                   cached.fileSize == fileSize,
                   cached.mtimeSec == mtimeSec {
                    s.tokens += cached.totalTokens
                    continue
                }

                // Append-only incremental scan if same inode and file grew from committedOffset
                if let cached = indexStore.entry(forHashedKey: hashKey),
                   cached.inode == inode,
                   fileSize >= cached.committedOffset {
                    let delta = ByteTokenScanner.scanAdditiveKeys(
                        filePath: filePath,
                        startOffset: cached.committedOffset,
                        keys: keys
                    )
                    let total = cached.committedTokens + delta.tokens
                    let updated = ScanIndexStore.Entry(
                        inode: inode,
                        fileSize: fileSize,
                        mtimeSec: mtimeSec,
                        committedOffset: delta.committedOffset,
                        committedTokens: cached.committedTokens + delta.committedTokens,
                        totalTokens: total
                    )
                    indexStore.setEntry(updated, forHashedKey: hashKey)
                    s.tokens += total
                } else {
                    let full = ByteTokenScanner.scanAdditiveKeys(filePath: filePath, startOffset: 0, keys: keys)
                    let updated = ScanIndexStore.Entry(
                        inode: inode,
                        fileSize: fileSize,
                        mtimeSec: mtimeSec,
                        committedOffset: full.committedOffset,
                        committedTokens: full.committedTokens,
                        totalTokens: full.tokens
                    )
                    indexStore.setEntry(updated, forHashedKey: hashKey)
                    s.tokens += full.tokens
                }
            }
        }
        return s
    }

    func scanCodexJSONL(_ roots: [String]) -> AgentStats {
        var s = AgentStats()
        for root in roots {
            guard let e = fm.enumerator(at: URL(fileURLWithPath: path(root)),
                                        includingPropertiesForKeys: nil) else { continue }
            for case let u as URL in e where u.pathExtension == "jsonl" {
                let filePath = u.path
                var st = stat()
                guard stat(filePath, &st) == 0 else { continue }
                let inode = UInt64(st.st_ino)
                let fileSize = UInt64(max(0, st.st_size))
                let mtimeSec = Double(st.st_mtimespec.tv_sec) + Double(st.st_mtimespec.tv_nsec) * 1e-9
                let mdate = Date(timeIntervalSince1970: mtimeSec)
                s.sessions += 1
                s.lastActive = max(s.lastActive, mdate)

                let hashKey = ScanIndexStore.hashKey(for: filePath)
                if let cached = indexStore.entry(forHashedKey: hashKey),
                   cached.inode == inode,
                   cached.fileSize == fileSize,
                   cached.mtimeSec == mtimeSec {
                    s.tokens += cached.totalTokens
                    continue
                }

                let total = ByteTokenScanner.scanCodexTokens(filePath: filePath)
                let updated = ScanIndexStore.Entry(
                    inode: inode,
                    fileSize: fileSize,
                    mtimeSec: mtimeSec,
                    committedOffset: fileSize,
                    committedTokens: total,
                    totalTokens: total
                )
                indexStore.setEntry(updated, forHashedKey: hashKey)
                s.tokens += total
            }
        }
        return s
    }

    private func fastSubdirectoryNames(at dirPath: String) -> [String] {
        guard let dir = opendir(dirPath) else { return [] }
        defer { closedir(dir) }
        var names: [String] = []
        while let entry = readdir(dir) {
            let name = withUnsafePointer(to: entry.pointee.d_name) { ptr in
                ptr.withMemoryRebound(to: CChar.self, capacity: MemoryLayout.size(ofValue: entry.pointee.d_name)) {
                    String(cString: $0)
                }
            }
            guard !name.isEmpty, !name.hasPrefix(".") else { continue }
            names.append(name)
        }
        return names
    }

    private func scanAntigravity() -> AgentStats {
        var s = AgentStats()
        let brain = path(".gemini/antigravity/brain")
        for id in fastSubdirectoryNames(at: brain) {
            s.sessions += 1
            let t = "\(brain)/\(id)/.system_generated/logs/transcript.jsonl"
            var st = stat()
            if stat(t, &st) == 0 {
                s.tokens += Int(max(0, st.st_size)) / 4
                let mtimeSec = Double(st.st_mtimespec.tv_sec) + Double(st.st_mtimespec.tv_nsec) * 1e-9
                s.lastActive = max(s.lastActive, Date(timeIntervalSince1970: mtimeSec))
            }
        }
        return s
    }

    private func scanCursor() -> AgentStats {
        var s = AgentStats()
        let chats = path(".cursor/chats")
        for ws in fastSubdirectoryNames(at: chats) {
            let wsPath = "\(chats)/\(ws)"
            let wsMtime = fileModTimestamp(wsPath) ?? -1
            if let cached = cursorWorkspaceCache[wsPath], cached.dirMtimeSec == wsMtime {
                var latest = cached.latestModDate
                var latestStale = false
                if let chatPath = cached.latestChatPath {
                    for f in ["store.db-wal", "store.db"] {
                        if let d = fileModDate("\(chatPath)/\(f)"), d > latest {
                            latest = d
                            latestStale = true
                        }
                    }
                }
                if !latestStale {
                    s.sessions += cached.sessionCount
                    s.lastActive = max(s.lastActive, cached.latestModDate)
                    continue
                }
            }

            let chatDirs = fastSubdirectoryNames(at: wsPath)
            var wsLatest = Date.distantPast
            var wsLatestPath: String?
            for c in chatDirs {
                s.sessions += 1
                let dir = "\(wsPath)/\(c)"
                var m = fileModDate(dir) ?? .distantPast
                for f in ["store.db-wal", "store.db"] {
                    if let d = fileModDate("\(dir)/\(f)") { m = max(m, d) }
                }
                if m >= wsLatest {
                    wsLatest = m
                    wsLatestPath = dir
                }
                s.lastActive = max(s.lastActive, m)
            }
            cursorWorkspaceCache[wsPath] = CursorWorkspaceCache(
                dirMtimeSec: wsMtime,
                sessionCount: chatDirs.count,
                latestModDate: wsLatest,
                latestChatPath: wsLatestPath
            )
        }
        return s
    }

    private func fileModTimestamp(_ filePath: String) -> Double? {
        var st = stat()
        guard stat(filePath, &st) == 0 else { return nil }
        return Double(st.st_mtimespec.tv_sec) + Double(st.st_mtimespec.tv_nsec) * 1e-9
    }

    private func fileModDate(_ filePath: String) -> Date? {
        fileModTimestamp(filePath).map { Date(timeIntervalSince1970: $0) }
    }

    static func codexTokens(_ p: String) -> Int {
        ByteTokenScanner.scanCodexTokens(filePath: p)
    }
}
