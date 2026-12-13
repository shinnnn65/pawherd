import AppKit
import ServiceManagement

enum AppVersion {
    static var current: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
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
final class AutoUpdater {
    static let shared = AutoUpdater()
    static let repo = "shinnnn65/pawherd"
    static let releasesPageURL = URL(string: "https://github.com/\(repo)/releases")!
    private static let autoCheckKey = "pawherd.autoCheckUpdates"

    var autoCheckEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Self.autoCheckKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.autoCheckKey) }
    }

    private var isChecking = false

    struct ReleaseInfo: Decodable {
        let tag_name: String
        let html_url: String
        let body: String?
        let prerelease: Bool
        let assets: [Asset]
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
        }
    }

    func checkForUpdates(silent: Bool) {
        guard !isChecking else { return }
        isChecking = true

        let apiURL = URL(string: "https://api.github.com/repos/\(Self.repo)/releases?per_page=5")!
        var req = URLRequest(url: apiURL)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 12

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            DispatchQueue.main.async {
                self?.isChecking = false
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0

                guard err == nil, code == 200, let data,
                      let releases = try? JSONDecoder().decode([ReleaseInfo].self, from: data),
                      let latest = releases.first else {
                    guard !silent else { return }
                    let alert = NSAlert()
                    alert.messageText = "暂时无法在线获取版本列表"
                    alert.informativeText = code == 404
                        ? "当前仓库可能处于私有状态（Private）或尚未发布公开 Release。\n可前往 GitHub Releases 页面手动查看下载。"
                        : "请检查网络连接，或直接打开 GitHub Releases 页面查看。"
                    alert.addButton(withTitle: "打开 Releases 页面")
                    alert.addButton(withTitle: "取消")
                    if alert.runModal() == .alertFirstButtonReturn {
                        NSWorkspace.shared.open(Self.releasesPageURL)
                    }
                    return
                }

                let current = AppVersion.current
                guard AppVersion.isNewer(latest.tag_name, than: current) else {
                    guard !silent else { return }
                    let alert = NSAlert()
                    alert.messageText = "当前已是最新版本（\(current)）🐾"
                    alert.informativeText = "无需更新，继续愉快养宠吧！"
                    alert.addButton(withTitle: "好")
                    alert.runModal()
                    return
                }

                self?.promptUpdate(latest, current: current)
            }
        }.resume()
    }

    private func promptUpdate(_ release: ReleaseInfo, current: String) {
        let alert = NSAlert()
        let tagLabel = release.prerelease ? "\(release.tag_name)（预发布版）" : release.tag_name
        alert.messageText = "发现新版本 \(tagLabel)"
        let notes = (release.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        alert.informativeText = "当前版本：\(current)\n\n" + (notes.isEmpty ? "包含体验优化与问题修复。" : String(notes.prefix(400)))

        let zipAsset = release.assets.first { $0.name.hasSuffix(".zip") }
        if zipAsset != nil {
            alert.addButton(withTitle: "一键下载并重启更新")
            alert.addButton(withTitle: "前往下载页 (.dmg)")
            alert.addButton(withTitle: "稍后")
        } else {
            alert.addButton(withTitle: "前往 Releases 下载")
            alert.addButton(withTitle: "稍后")
        }

        let res = alert.runModal()
        if let zipAsset, res == .alertFirstButtonReturn, let url = URL(string: zipAsset.browser_download_url) {
            downloadAndInstall(zipURL: url)
        } else if (zipAsset != nil && res == .alertSecondButtonReturn) || (zipAsset == nil && res == .alertFirstButtonReturn) {
            if let u = URL(string: release.html_url) { NSWorkspace.shared.open(u) }
        }
    }

    private func downloadAndInstall(zipURL: URL) {
        let bundleURL = Bundle.main.bundleURL
        guard bundleURL.pathExtension == "app" else {
            NSWorkspace.shared.open(Self.releasesPageURL)
            return
        }

        URLSession.shared.downloadTask(with: zipURL) { tmpFile, resp, err in
            let ok = err == nil && ((resp as? HTTPURLResponse)?.statusCode ?? 0) == 200
            guard ok, let tmpFile else {
                DispatchQueue.main.async {
                    let a = NSAlert()
                    a.messageText = "更新包下载失败"
                    a.informativeText = "请前往 GitHub Releases 页面手动下载安装。"
                    a.addButton(withTitle: "打开下载页")
                    a.addButton(withTitle: "关闭")
                    if a.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(Self.releasesPageURL) }
                }
                return
            }

            let fm = FileManager.default
            let stageDir = fm.temporaryDirectory.appendingPathComponent("pawherd-update-\(UUID().uuidString)")
            try? fm.createDirectory(at: stageDir, withIntermediateDirectories: true)
            let zipPath = stageDir.appendingPathComponent("update.zip")
            try? fm.moveItem(at: tmpFile, to: zipPath)

            let unzip = Process()
            unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            unzip.arguments = ["-x", "-k", zipPath.path, stageDir.path]
            try? unzip.run()
            unzip.waitUntilExit()

            let newApp = stageDir.appendingPathComponent("PawHerd.app")
            let binary = newApp.appendingPathComponent("Contents/MacOS/PawHerd")
            guard fm.fileExists(atPath: newApp.path), fm.fileExists(atPath: binary.path) else { return }

            // 清除隔离属性并通过后台脚本完成原子热替换（带失败回滚）与自动重启
            let runner = Process()
            runner.executableURL = URL(fileURLWithPath: "/bin/zsh")
            runner.arguments = ["-c", Self.buildAtomicReplaceScript()]
            var env = ProcessInfo.processInfo.environment
            env["PAW_PID"] = String(ProcessInfo.processInfo.processIdentifier)
            env["PAW_NEW_APP"] = newApp.path
            env["PAW_TARGET"] = bundleURL.path
            env["PAW_STAGE"] = stageDir.path
            runner.environment = env
            try? runner.run()

            DispatchQueue.main.async { NSApp.terminate(nil) }
        }.resume()
    }

    static func buildAtomicReplaceScript() -> String {
        """
        set -e
        while kill -0 "$PAW_PID" 2>/dev/null; do sleep 0.2; done
        xattr -cr "$PAW_NEW_APP" 2>/dev/null || true
        BACKUP="${PAW_TARGET}.pawherd-bak"
        rm -rf "$BACKUP"
        mv "$PAW_TARGET" "$BACKUP"
        if ! mv "$PAW_NEW_APP" "$PAW_TARGET"; then
            mv "$BACKUP" "$PAW_TARGET" 2>/dev/null || true
            exit 1
        fi
        rm -rf "$BACKUP" "$PAW_STAGE"
        open "$PAW_TARGET"
        """
    }
}
