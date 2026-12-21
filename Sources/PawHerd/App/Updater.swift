import AppKit
import CryptoKit
import ServiceManagement

enum AppVersion {
    static var current: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.3.1"
    }

    /// 语义化版本比对（支持 0.1.0-alpha.1 < 0.1.0-alpha.2 < 0.1.0-beta.1 < 0.1.0）
    static func isNewer(_ remoteRaw: String, than localRaw: String) -> Bool {
        let r = parse(remoteRaw)
        let l = parse(localRaw)
        if r.core != l.core {
            for i in 0..<max(r.core.count, l.core.count) {
                let rv = i < r.core.count ? r.core[i] : 0
                let lv = i < l.core.count ? l.core[i] : 0
                if rv != lv { return rv > lv }
            }
        }
        // 核心版本号相同时：正式版（无后缀） > 预发布版（有后缀）
        if r.pre.isEmpty && !l.pre.isEmpty { return true }
        if !r.pre.isEmpty && l.pre.isEmpty { return false }
        if r.pre == l.pre { return false }
        return comparePre(r.pre, l.pre) > 0
    }

    private static func parse(_ raw: String) -> (core: [Int], pre: String) {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^v", with: "", options: .regularExpression)
        let parts = clean.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let core = parts[0].split(separator: ".").map { Int($0) ?? 0 }
        let pre = parts.count > 1 ? String(parts[1]) : ""
        return (core, pre)
    }

    private static func comparePre(_ a: String, _ b: String) -> Int {
        let pa = a.split(separator: ".")
        let pb = b.split(separator: ".")
        for i in 0..<max(pa.count, pb.count) {
            if i >= pa.count { return -1 }
            if i >= pb.count { return 1 }
            if let na = Int(pa[i]), let nb = Int(pb[i]) {
                if na != nb { return na > nb ? 1 : -1 }
            } else {
                let s = String(pa[i]).compare(String(pb[i]))
                if s != .orderedSame { return s == .orderedDescending ? 1 : -1 }
            }
        }
        return 0
    }
}

/// 开机自启管理（macOS 13+ 原生 SMAppService）
enum LaunchAtLogin {
    static var status: SMAppService.Status {
        SMAppService.mainApp.status
    }

    static func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

/// 基于 GitHub Releases（含 Pre-release）的应用内检查与一键热更新
final class AutoUpdater: NSObject, NSWindowDelegate {
    static let shared = AutoUpdater()
    static let repo = "shinnnn65/pawherd"
    static let releasesPageURL = URL(string: "https://github.com/\(repo)/releases")!
    static let periodicCheckInterval: TimeInterval = 8 * 3600
    private static let autoCheckKey = "pawherd.autoCheckUpdates"

    var autoCheckEnabled: Bool {
        get { UserDefaults.standard.object(forKey: Self.autoCheckKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.autoCheckKey) }
    }

    private static let dailyKey = "pawherd.dailyUpdateChecks"
    private static let lastDailyKey = "pawherd.lastDailyUpdateCheck"
    private var automaticTimer: Timer?
    private var automaticTask: Task<Void, Never>?
    private var isChecking = false
    private var isInstalling = false
    private var activeAlert: NSAlert?
    private var alertAction: ((Int) -> Void)?
    private var availableRelease: ReleaseInfo? {
        didSet { onAvailabilityChanged?() }
    }
    var onAvailabilityChanged: (() -> Void)?
    var availableVersion: String? { availableRelease?.tag_name }

    func showAvailableUpdate() {
        guard !isInstalling, let release = availableRelease else { return }
        if activeAlert != nil {
            bringAlertForward()
            return
        }
        promptUpdate(release, current: AppVersion.current)
    }

    // runModal inside the main queue prevents DisplayClock's queued ticks from running.
    private func present(_ alert: NSAlert, action: @escaping (Int) -> Void = { _ in }) {
        activeAlert?.window.close()
        activeAlert = alert
        alertAction = action
        alert.layout()
        let window = alert.window
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        for (index, button) in alert.buttons.enumerated() {
            button.tag = index
            button.target = self
            button.action = #selector(chooseAlertButton(_:))
        }
        if alert.buttons.count > 1 { alert.buttons.last?.keyEquivalent = "\u{1b}" }
        bringAlertForward()
    }

    private func bringAlertForward() {
        guard let window = activeAlert?.window else { return }
        NSApp.activate(ignoringOtherApps: true)
        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) {
            let frame = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: frame.midX - window.frame.width / 2,
                                          y: frame.midY - window.frame.height / 2))
        }
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func chooseAlertButton(_ sender: NSButton) {
        let action = alertAction
        activeAlert?.window.close()
        action?(sender.tag)
    }

    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === activeAlert?.window else { return }
        activeAlert = nil
        alertAction = nil
    }

    var dailyCheckEnabled: Bool {
        get { UserDefaults.standard.object(forKey: Self.dailyKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.dailyKey) }
    }

    static func nextCheckDelay(launch: Bool, daily: Bool, lastDaily: Date?, now: Date) -> TimeInterval? {
        if launch { return 5 }
        guard daily else { return nil }
        guard let lastDaily, lastDaily <= now else { return 5 }
        return max(5, periodicCheckInterval - now.timeIntervalSince(lastDaily))
    }

    func scheduleAutomaticChecks(atLaunch: Bool = false) {
        automaticTimer?.invalidate()
        automaticTask?.cancel()
        let last = UserDefaults.standard.object(forKey: Self.lastDailyKey) as? Date
        guard let delay = Self.nextCheckDelay(launch: atLaunch && autoCheckEnabled,
                                              daily: dailyCheckEnabled, lastDaily: last, now: Date()) else { return }
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            guard let self, self.dailyCheckEnabled || (atLaunch && self.autoCheckEnabled) else { return }
            if self.dailyCheckEnabled {
                UserDefaults.standard.set(Date(), forKey: Self.lastDailyKey)
            }
            self.scheduleAutomaticChecks()
            self.checkForUpdates(silent: true)
        }
        timer.fireDate = Date().addingTimeInterval(delay)
        timer.tolerance = min(300, delay / 10)
        RunLoop.main.add(timer, forMode: .common)
        automaticTimer = timer
    }

    struct ReleaseInfo: Decodable {
        let tag_name: String
        let html_url: String
        let body: String?
        let prerelease: Bool
        let assets: [Asset]
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
            let digest: String?
        }
    }

    static func newest(_ releases: [ReleaseInfo], stableOnly: Bool = false) -> ReleaseInfo? {
        releases.filter { !stableOnly || (!$0.prerelease && !$0.tag_name.contains("-")) }
            .filter { $0.tag_name.range(of: #"^v?[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?$"#, options: .regularExpression) != nil }
            .max { AppVersion.isNewer($1.tag_name, than: $0.tag_name) }
    }

    private struct Manifest: Decodable {
        let tag: String
        let notes: String
        let sha256: String
    }

    private static func stableRelease(tag: String, notes: String?, assets: [ReleaseInfo.Asset]) -> ReleaseInfo? {
        guard tag.range(of: #"^v[0-9]+\.[0-9]+\.[0-9]+\z"#, options: .regularExpression) != nil else { return nil }
        return ReleaseInfo(tag_name: tag, html_url: "\(releasesPageURL)/tag/\(tag)", body: notes,
                           prerelease: false, assets: assets)
    }

    static func manifestRelease(_ data: Data) -> ReleaseInfo? {
        guard let manifest = try? JSONDecoder().decode(Manifest.self, from: data),
              manifest.sha256.range(of: #"^[0-9a-f]{64}\z"#, options: .regularExpression) != nil else { return nil }
        // Bind the download to the advertised tag even if another release goes live.
        let name = "PawHerd-macos.zip"
        let asset = ReleaseInfo.Asset(name: name,
                                      browser_download_url: "\(releasesPageURL)/download/\(manifest.tag)/\(name)",
                                      digest: "sha256:\(manifest.sha256)")
        return stableRelease(tag: manifest.tag, notes: manifest.notes, assets: [asset])
    }

    static func fetchLatest(session: URLSession = .shared, stableOnly: Bool = false) async throws -> ReleaseInfo {
        let api = URL(string: "https://api.github.com/repos/\(repo)/releases?per_page=100")!
        var request = URLRequest(url: api, timeoutInterval: 12)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        if let (data, response) = try? await session.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200,
           let releases = try? JSONDecoder().decode([ReleaseInfo].self, from: data),
           let latest = newest(releases, stableOnly: stableOnly) {
            return latest
        }

        try Task.checkCancellation()
        let page = releasesPageURL.appendingPathComponent("latest")
        let manifest = page.appendingPathComponent("download/latest.json")
        let fallback = URLRequest(url: manifest, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        let (data, response) = try await session.data(for: fallback)
        let status = (response as? HTTPURLResponse)?.statusCode
        if status == 200, let release = manifestRelease(data) { return release }

        // Older releases have no manifest. Offer the release page only, without an installer.
        if status == 404 {
            var head = URLRequest(url: page, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
            head.httpMethod = "HEAD"
            let (_, result) = try await session.data(for: head)
            if (result as? HTTPURLResponse)?.statusCode == 200, let url = result.url,
               let release = stableRelease(tag: url.lastPathComponent, notes: nil, assets: []),
               url.absoluteString == release.html_url { return release }
        }
        throw URLError(.badServerResponse)
    }

    func checkForUpdates(silent: Bool) {
        if activeAlert != nil {
            if !silent { bringAlertForward() }
            return
        }
        guard !isChecking, !isInstalling else { return }
        isChecking = true
        let task = Task { @MainActor in
            defer {
                self.isChecking = false
                if silent { self.automaticTask = nil }
            }
            guard !Task.isCancelled else { return }
            guard let latest = try? await Self.fetchLatest(stableOnly: silent) else {
                guard !silent else { return }
                let alert = NSAlert()
                alert.messageText = L10n.tr("暂时无法在线获取版本列表", en: "Unable to check for updates", ja: "アップデートを確認できませんでした")
                alert.informativeText = L10n.tr(
                    "GitHub 接口和备用更新渠道均不可用，请稍后重试或打开发布页。",
                    en: "Neither GitHub Releases nor the fallback update feed is reachable right now. Please try again later or open the Releases page.",
                    ja: "GitHub API と代替アップデートチャンネルの両方に接続できませんでした。後ほど再試行するか、リリースページを開いてください。"
                )
                alert.addButton(withTitle: L10n.tr("打开 Releases 页面", en: "Open Releases", ja: "リリースページを開く"))
                alert.addButton(withTitle: L10n.tr("取消", en: "Cancel", ja: "キャンセル"))
                self.present(alert) { index in
                    if index == 0 { NSWorkspace.shared.open(Self.releasesPageURL) }
                }
                return
            }
            guard !Task.isCancelled else { return }
            let current = AppVersion.current
            let newer = AppVersion.isNewer(latest.tag_name, than: current)
            if silent {
                self.availableRelease = newer ? latest : nil
                return
            }
            guard self.activeAlert == nil else { return }
            guard newer else {
                let alert = NSAlert()
                alert.messageText = L10n.tr(
                    "当前已是最新版本（\(current)）🐾",
                    en: "You're up to date (\(current)) 🐾",
                    ja: "最新バージョンです（\(current)）🐾"
                )
                alert.addButton(withTitle: L10n.tr("好", en: "OK", ja: "OK"))
                self.present(alert)
                return
            }
            self.promptUpdate(latest, current: current)
        }
        if silent { automaticTask = task }
    }

    private func promptUpdate(_ release: ReleaseInfo, current: String) {
        let alert = NSAlert()
        let tagLabel = release.prerelease
            ? L10n.tr("\(release.tag_name)（预发布版）", en: "\(release.tag_name) (Pre-release)", ja: "\(release.tag_name)（プレリリース）")
            : release.tag_name
        alert.messageText = L10n.tr("发现新版本 \(tagLabel)", en: "Update Available: \(tagLabel)", ja: "新しいバージョン \(tagLabel) が利用可能です")
        let notes = (release.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let defaultNotes = L10n.tr("包含体验优化与问题修复。", en: "Includes improvements and bug fixes.", ja: "機能改善と不具合修正が含まれます。")
        alert.informativeText = L10n.tr(
            "当前版本：\(current)\n\n",
            en: "Current version: \(current)\n\n",
            ja: "現在のバージョン：\(current)\n\n"
        ) + (notes.isEmpty ? defaultNotes : String(notes.prefix(400)))

        let zipAsset = release.assets.first { $0.name == "PawHerd-macos.zip" && $0.digest?.hasPrefix("sha256:") == true }
        if zipAsset != nil {
            alert.addButton(withTitle: L10n.tr("一键下载并重启更新", en: "Download & Restart", ja: "ダウンロードして再起動"))
            alert.addButton(withTitle: L10n.tr("前往下载页 (.dmg)", en: "Download Page (.dmg)", ja: "ダウンロードページ (.dmg)"))
            alert.addButton(withTitle: L10n.tr("稍后", en: "Later", ja: "後で"))
        } else {
            alert.addButton(withTitle: L10n.tr("前往 Releases 下载", en: "Open Releases", ja: "リリースページを開く"))
            alert.addButton(withTitle: L10n.tr("稍后", en: "Later", ja: "後で"))
        }

        present(alert) { [weak self] index in
            if let zipAsset, index == 0, let url = URL(string: zipAsset.browser_download_url) {
                self?.downloadAndInstall(zipURL: url, asset: zipAsset, tag: release.tag_name)
            } else if index == (zipAsset == nil ? 0 : 1), let url = URL(string: release.html_url) {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func downloadAndInstall(zipURL: URL, asset: ReleaseInfo.Asset, tag: String) {
        let bundleURL = Bundle.main.bundleURL
        guard bundleURL.pathExtension == "app",
              FileManager.default.isWritableFile(atPath: bundleURL.deletingLastPathComponent().path) else {
            NSWorkspace.shared.open(Self.releasesPageURL)
            return
        }

        isInstalling = true
        URLSession.shared.downloadTask(with: zipURL) { tmpFile, resp, err in
            let stageDir = FileManager.default.temporaryDirectory.appendingPathComponent("pawherd-update-\(UUID().uuidString)")
            do {
                guard err == nil, (resp as? HTTPURLResponse)?.statusCode == 200, let tmpFile else {
                    throw URLError(.badServerResponse)
                }
                let newApp = try Self.prepareUpdate(tmpFile, in: stageDir, digest: asset.digest, tag: tag)
                let runner = Process()
                runner.executableURL = URL(fileURLWithPath: "/bin/zsh")
                runner.arguments = ["-c", Self.buildAtomicReplaceScript()]
                var env = ProcessInfo.processInfo.environment
                env["PAW_PID"] = String(ProcessInfo.processInfo.processIdentifier)
                env["PAW_NEW_APP"] = newApp.path
                env["PAW_TARGET"] = bundleURL.path
                env["PAW_STAGE"] = stageDir.path
                runner.environment = env
                try runner.run()
                DispatchQueue.main.async { NSApp.terminate(nil) }
            } catch {
                try? FileManager.default.removeItem(at: stageDir)
                DispatchQueue.main.async {
                    self.isInstalling = false
                    let a = NSAlert()
                    a.messageText = L10n.tr("更新包下载、校验或安装失败", en: "Update failed", ja: "アップデートのダウンロード・検証・インストールに失敗しました")
                    a.informativeText = L10n.tr(
                        "请前往 GitHub Releases 页面手动下载安装。",
                        en: "Please download and install the update manually from GitHub Releases.",
                        ja: "GitHub Releases ページから手動でダウンロードしてインストールしてください。"
                    )
                    a.addButton(withTitle: L10n.tr("打开下载页", en: "Open Releases", ja: "ダウンロードページを開く"))
                    a.addButton(withTitle: L10n.tr("关闭", en: "Close", ja: "閉じる"))
                    self.present(a) { index in
                        if index == 0 { NSWorkspace.shared.open(Self.releasesPageURL) }
                    }
                }
                return
            }

        }.resume()
    }

    static func prepareUpdate(_ zip: URL, in stage: URL, digest: String?, tag: String) throws -> URL {
        let hash = SHA256.hash(data: try Data(contentsOf: zip, options: .mappedIfSafe))
        guard digest == "sha256:" + hash.map({ String(format: "%02x", $0) }).joined() else {
            throw URLError(.cannotDecodeContentData)
        }
        try FileManager.default.createDirectory(at: stage, withIntermediateDirectories: false)
        try runTool("/usr/bin/ditto", ["-x", "-k", zip.path, stage.path])
        let app = stage.appendingPathComponent("PawHerd.app")
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        guard let bundle = Bundle(url: app), bundle.bundleIdentifier == "io.github.shinnnn65.pawherd",
              bundle.infoDictionary?["CFBundleShortVersionString"] as? String == version,
              bundle.executableURL?.lastPathComponent == "PawHerd",
              FileManager.default.isExecutableFile(atPath: app.appendingPathComponent("Contents/MacOS/PawHerd").path) else {
            throw URLError(.cannotDecodeContentData)
        }
        try runTool("/usr/bin/codesign", ["--verify", "--deep", "--strict", app.path])
        return app
    }

    private static func runTool(_ path: String, _ arguments: [String]) throws {
        let tool = Process()
        tool.executableURL = URL(fileURLWithPath: path)
        tool.arguments = arguments
        try tool.run()
        tool.waitUntilExit()
        guard tool.terminationStatus == 0 else { throw URLError(.cannotDecodeContentData) }
    }

    static func buildAtomicReplaceScript() -> String {
        """
        set -e
        while kill -0 "$PAW_PID" 2>/dev/null; do sleep 0.2; done
        BACKUP="${PAW_TARGET}.pawherd-bak"
        [[ ! -e "$BACKUP" ]] || exit 1
        mv "$PAW_TARGET" "$BACKUP"
        if ! mv "$PAW_NEW_APP" "$PAW_TARGET"; then
            mv "$BACKUP" "$PAW_TARGET" 2>/dev/null || true
            exit 1
        fi
        if ! open "$PAW_TARGET"; then
            mv "$PAW_TARGET" "$PAW_NEW_APP"
            mv "$BACKUP" "$PAW_TARGET"
            open "$PAW_TARGET"
            exit 1
        fi
        rm -rf "$BACKUP" "$PAW_STAGE"
        """
    }
}
