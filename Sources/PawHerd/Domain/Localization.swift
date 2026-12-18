import Foundation

/// User-facing language preference stored in UserDefaults.
enum AppLanguage: String, CaseIterable {
    case system
    case zhHans = "zh-Hans"
    case en
    case ja

    var displayTitle: String {
        switch self {
        case .system: return L10n.tr("跟随系统", en: "System", ja: "システム")
        case .zhHans: return "简体中文"
        case .en: return "English"
        case .ja: return "日本語"
        }
    }
}

/// Concrete resolved UI language.
enum ResolvedLanguage: String, CaseIterable {
    case zhHans = "zh-Hans"
    case en
    case ja
}

/// Manages language preference persistence, system locale resolution, and live change notifications.
final class LocalizationManager {
    static let shared = LocalizationManager()
    static let didChangeNotification = Notification.Name("PawHerdLanguageDidChange")

    private let defaultsKey = "pawherd.app.language"

    var preferredLanguagesProvider: () -> [String] = { Locale.preferredLanguages }

    private var _selection: AppLanguage

    private init() {
        let raw = UserDefaults.standard.string(forKey: defaultsKey) ?? AppLanguage.system.rawValue
        _selection = AppLanguage(rawValue: raw) ?? .system
    }

    static func resolveSystemLanguage(preferredLanguages: [String]) -> ResolvedLanguage {
        for tag in preferredLanguages {
            let lower = tag.lowercased()
            if lower.hasPrefix("zh") { return .zhHans }
            if lower.hasPrefix("ja") { return .ja }
            if lower.hasPrefix("en") { return .en }
        }
        return .en
    }

    var selection: AppLanguage {
        get { _selection }
        set { setSelection(newValue, persist: true) }
    }

    var resolvedLanguage: ResolvedLanguage {
        switch _selection {
        case .system:
            return Self.resolveSystemLanguage(preferredLanguages: preferredLanguagesProvider())
        case .zhHans:
            return .zhHans
        case .en:
            return .en
        case .ja:
            return .ja
        }
    }

    func setSelection(_ language: AppLanguage, persist: Bool = true) {
        let changed = _selection != language
        _selection = language
        if persist {
            if language == .system {
                UserDefaults.standard.removeObject(forKey: defaultsKey)
            } else {
                UserDefaults.standard.set(language.rawValue, forKey: defaultsKey)
            }
        }
        if changed {
            NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
        }
    }
}

/// Lightweight trilingual string lookup and shared UI copy helpers.
enum L10n {
    static var current: ResolvedLanguage {
        LocalizationManager.shared.resolvedLanguage
    }

    static func tr(_ zh: String, en: String, ja: String) -> String {
        switch current {
        case .zhHans: return zh
        case .en: return en
        case .ja: return ja
        }
    }

    /// Resolves localized display names for predefined bundled macOS apps.
    static func appDisplayName(id: String, fallback: String) -> String {
        let entryID: String
        if id.hasPrefix("app:") {
            let bundleID = String(id.dropFirst(4))
            entryID = CustomAppSprites.entry(forBundleID: bundleID)?.id ?? id
        } else {
            entryID = id
        }

        switch entryID {
        case "wechat": return tr("微信", en: "WeChat", ja: "WeChat")
        case "wechatDevTools": return tr("微信开发者工具", en: "WeChat DevTools", ja: "WeChat DevTools")
        case "wecom": return tr("企业微信", en: "WeCom", ja: "WeCom")
        case "notes": return tr("备忘录", en: "Notes", ja: "メモ")
        case "photos": return tr("照片", en: "Photos", ja: "写真")
        case "stocks": return tr("股市", en: "Stocks", ja: "株価")
        case "calendar": return tr("日历", en: "Calendar", ja: "カレンダー")
        case "weather": return tr("天气", en: "Weather", ja: "天気")
        case "clock": return tr("时钟", en: "Clock", ja: "時計")
        case "reminders": return tr("提醒事项", en: "Reminders", ja: "リマインダー")
        case "feishu": return tr("飞书", en: "Lark", ja: "Lark")
        case "terminal": return tr("终端", en: "Terminal", ja: "ターミナル")
        case "appleMusic": return tr("音乐", en: "Music", ja: "ミュージック")
        case "qqMusic": return tr("QQ音乐", en: "QQ Music", ja: "QQ Music")
        case "finder": return tr("访达", en: "Finder", ja: "Finder")
        case "mail": return tr("邮件", en: "Mail", ja: "メール")
        case "passwords": return tr("密码", en: "Passwords", ja: "パスワード")
        case "numbers": return tr("Numbers 表格", en: "Numbers", ja: "Numbers")
        case "pages": return tr("Pages 文稿", en: "Pages", ja: "Pages")
        case "calculator": return tr("计算器", en: "Calculator", ja: "計算機")
        case "maps": return tr("地图", en: "Maps", ja: "マップ")
        case "tencentMeeting": return tr("腾讯会议", en: "VooV Meeting", ja: "VooV Meeting")
        case "tencentDocs": return tr("腾讯文档", en: "Tencent Docs", ja: "Tencent Docs")
        default: return fallback
        }
    }

    static func agentQuips(id: String, fallback: [String]) -> [String] {
        switch id {
        case "claude":
            switch current {
            case .zhHans: return ["You're absolutely right!", "让我想想…", "✻ Thinking", "要不要重构一下?"]
            case .en: return ["You're absolutely right!", "Let me think…", "✻ Thinking", "Time to refactor?"]
            case .ja: return ["You're absolutely right!", "ちょっと考え中…", "✻ Thinking", "リファクタリングする?"]
            }
        case "codex":
            switch current {
            case .zhHans: return ["> _", "先跑个测试", "patch applied", "token 真香"]
            case .en: return ["> _", "Running tests first", "patch applied", "Fresh tokens!"]
            case .ja: return ["> _", "まずテストを回そう", "patch applied", "トークンおいしい!"]
            }
        case "antigravity":
            switch current {
            case .zhHans: return ["我会飘~", "反重力启动!", "看我起飞", "重力是什么?"]
            case .en: return ["I can float~", "Anti-gravity on!", "Watch me lift off", "What is gravity?"]
            case .ja: return ["ふわふわ浮くよ~", "反重力モード!", "飛ぶところ見て!", "重力ってなに?"]
            }
        case "cursor":
            switch current {
            case .zhHans: return ["Tab Tab Tab", "要补全吗?", "⌘K 一下"]
            case .en: return ["Tab Tab Tab", "Need a completion?", "Press ⌘K!"]
            case .ja: return ["Tab Tab Tab", "補完する?", "⌘K でいこう!"]
            }
        case "codebuddy":
            switch current {
            case .zhHans: return ["嗨，我是码哥", "一起写代码!", "需求来啦"]
            case .en: return ["Hi, I'm CodeBuddy!", "Let's code together!", "New spec incoming"]
            case .ja: return ["やあ、CodeBuddyだよ", "一緒にコード書こう!", "新しい要件だ!"]
            }
        case "workbuddy":
            switch current {
            case .zhHans: return ["打工中…", "今天也要加油", "周报写了吗?"]
            case .en: return ["On the clock…", "Let's crush today", "Weekly report done?"]
            case .ja: return ["お仕事中…", "今日もがんばろう", "週報もう書いた?"]
            }
        case "trae":
            switch current {
            case .zhHans: return ["Builder 模式!", "SOLO 一下?", "让我看看代码"]
            case .en: return ["Builder mode!", "Go SOLO?", "Show me the code"]
            case .ja: return ["Builder モード!", "SOLO でいく?", "コードを見せて"]
            }
        default:
            return fallback
        }
    }

    // MARK: - Shared Cross-Layer Labels

    static var radialToyBox: String { tr("玩具箱", en: "Toybox", ja: "おもちゃ箱") }
    static var radialCabinActions: String { tr("小屋操作", en: "Cabin", ja: "小屋メニュー") }
    static var radialLaserPointer: String { tr("红点激光笔", en: "Laser Pointer", ja: "レーザーポインター") }
    static var radialExitLaser: String { tr("退出红点激光笔", en: "Exit Laser", ja: "レーザー終了") }
    static var radialHideAndSeek: String { tr("窗口捉迷藏", en: "Hide & Seek", ja: "かくれんぼ") }
    static var radialExitHideAndSeek: String { tr("退出捉迷藏", en: "Exit Hide & Seek", ja: "かくれんぼ終了") }
    static var radialPetPinball: String { tr("团子弹珠台", en: "Pet Pinball", ja: "ペットピンボール") }
    static var radialExitPetPinball: String { tr("退出弹珠台", en: "Exit Pinball", ja: "ピンボール終了") }
    static var radialSlingshotDefense: String { tr("弹弓守卫", en: "Slingshot Defense", ja: "パチンコ防衛") }
    static var radialExitSlingshotDefense: String { tr("退出弹弓守卫", en: "Exit Slingshot", ja: "パチンコ終了") }
    static var radialPinballModes: String { tr("选择模式", en: "Pick Mode", ja: "モード選択") }
    static var radialPinballAllHands: String { tr("全员护航", en: "All-Hands", ja: "全員キープ") }
    static var radialPinballLastPaw: String { tr("最后团子", en: "Last Paw", ja: "最後の1匹") }
    static var radialSnowball: String { tr("打雪仗", en: "Snowball", ja: "雪合戦") }
    static var radialSplash: String { tr("踩水花", en: "Splash", ja: "水たまり") }
    static var radialChaseLeaf: String { tr("追落叶", en: "Chase Leaves", ja: "落ち葉追い") }
    static var radialSunbathe: String { tr("晒太阳", en: "Sunbathe", ja: "ひなたぼっこ") }
    static var radialSleepInNest: String { tr("回窝睡觉", en: "Sleep in Cabin", ja: "小屋で寝る") }
    static var radialAutoFollow: String { tr("自动跟随", en: "Auto Follow", ja: "自動追従") }
    static var radialBack: String { tr("返回", en: "Back", ja: "戻る") }
    static var radialLetAllOut: String { tr("全员出来溜达", en: "Send All Out", ja: "みんなでお出かけ") }
    static var radialSleepAll: String { tr("全员回屋睡觉", en: "Send All Home", ja: "みんなでおやすみ") }
    static var radialResetAllAuto: String { tr("全员恢复自动跟随", en: "Reset All to Auto", ja: "全員を自動に戻す") }

    static var exitLaserButton: String { tr("退出激光笔", en: "Exit Laser", ja: "レーザー終了") }
    static var exitHideAndSeekButton: String { tr("退出捉迷藏", en: "Exit Game", ja: "ゲーム終了") }
    static var exitPetPinballButton: String { tr("退出弹珠台", en: "Exit Pinball", ja: "ピンボール終了") }
    static var exitSlingshotDefenseButton: String { tr("退出弹弓守卫", en: "Exit Slingshot", ja: "パチンコ終了") }

    static var nestDropHint: String {
        tr("🏠 松手送回宠物空间休息（不关软件）",
           en: "🏠 Drop to send home for rest (keeps app open)",
           ja: "🏠 離すと小屋で休ませます（アプリは終了しません）")
    }

    static func nestWildHint(count: Int) -> String {
        tr("✨ 发现 \(count) 只新伙伴！点击前往图鉴偶遇",
           en: "✨ \(count) new companion(s) nearby! Click to open Pet Dex",
           ja: "✨ 新しい仲間を \(count) 匹発見！クリックで図鑑へ")
    }

    static func nestAchievementHint(count: Int) -> String {
        tr("🏅 有 \(count) 枚新成就勋章待解锁！点击前往成就",
           en: "🏅 \(count) new achievement medal(s) ready to claim! Click to open Achievements",
           ja: "🏅 新しい実績メダルが \(count) 個解放可能！クリックで実績へ")
    }

    static func nestWildAndAchievementHint(wildCount: Int, achievementCount: Int) -> String {
        tr("✨ 发现 \(wildCount) 只新伙伴 · 🏅 \(achievementCount) 枚新勋章待解锁",
           en: "✨ \(wildCount) new companion(s) · 🏅 \(achievementCount) medal(s) ready",
           ja: "✨ 新しい仲間 \(wildCount) 匹 · 🏅 新メダル \(achievementCount) 個")
    }

    static func nestOpenSpaceHint(sleepers: Int, weatherLabel: String) -> String {
        if sleepers == 0 {
            return tr("🏠 打开宠物空间（全员都在桌面 · \(weatherLabel)）",
                      en: "🏠 Open Pet Space (all roaming · \(weatherLabel))",
                      ja: "🏠 ペットスペースを開く（全員お出かけ中 · \(weatherLabel)）")
        }
        return tr("🏠 打开宠物空间（屋内 \(sleepers) 只 · \(weatherLabel)）",
                  en: "🏠 Open Pet Space (\(sleepers) inside · \(weatherLabel))",
                  ja: "🏠 ペットスペースを開く（小屋に \(sleepers) 匹 · \(weatherLabel)）")
    }

    static var emptyNestTag: String { tr("空的~", en: "Empty~", ja: "空っぽ~") }
    static var playAgain: String { tr("再来一局", en: "Play Again", ja: "もう一度") }
    static var exitAction: String { tr("退出", en: "Exit", ja: "終了") }

    static var settingsOutingCapLabel: String {
        tr("桌面同时出行上限", en: "Max roaming pets on desktop", ja: "デスクトップ同時お出かけ上限")
    }

    static func outingCapValue(_ cap: Int?) -> String {
        guard let cap else { return tr("无限", en: "Unlimited", ja: "無制限") }
        switch current {
        case .zhHans: return "\(cap) 只"
        case .en: return "\(cap)"
        case .ja: return "\(cap) 匹"
        }
    }

    static var snowballPreparingBubble: String {
        tr("雪球还在准备~", en: "Packing a snowball~", ja: "雪玉を丸め中~")
    }
}
