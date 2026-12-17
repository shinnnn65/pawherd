import AppKit

// MARK: - 外观设置与昼夜主题管理（跟随系统 / 浅色 / 深色）

enum AppAppearance: String, CaseIterable {
    case system
    case light
    case dark
    case custom

    var title: String {
        switch self {
        case .system: return L10n.tr("跟随系统", en: "System", ja: "システム")
        case .light: return L10n.tr("白天模式", en: "Daylight", ja: "デイライト")
        case .dark: return L10n.tr("夜间模式", en: "Night", ja: "ナイト")
        case .custom: return L10n.tr("自定义时段", en: "Custom Time", ja: "カスタム時間")
        }
    }

    var iconRows: [String] {
        switch self {
        case .system:
            return [
                ".XXXXXXXXXXX.",
                "X...........X",
                "X.XXXX......X",
                "X.XXXX......X",
                "X.XXXX......X",
                "X.XXXX......X",
                "X...........X",
                ".XXXXXXXXXXX.",
                ".....XXX.....",
                "...XXXXXXX...",
            ]
        case .light:
            return [
                "......X......",
                "..X...X...X..",
                "...X.XXX.X...",
                "....XXXXX....",
                "..XXXXXXXXX..",
                "XX..XXXXX..XX",
                "..XXXXXXXXX..",
                "....XXXXX....",
                "...X.XXX.X...",
                "..X...X...X..",
                "......X......",
            ]
        case .dark:
            return [
                "....XXXX...",
                "..XXXXXX...",
                ".XXXXX.....",
                ".XXXX....X.",
                "XXXX.......",
                "XXXX.......",
                "XXXX.......",
                ".XXXX...X..",
                ".XXXXX.....",
                "..XXXXXX...",
                "....XXXX...",
            ]
        case .custom:
            return [
                "...XX........",
                "XXXXXXXXXXXXX",
                "...XX........",
                ".............",
                "........XX...",
                "XXXXXXXXXXXXX",
                "........XX...",
                ".............",
                "....XX.......",
                "XXXXXXXXXXXXX",
                "....XX.......",
            ]
        }
    }
}

enum DesktopWeatherWindowMode: String, CaseIterable {
    case avoidWindows
    case coverWindows

    var title: String {
        switch self {
        case .avoidWindows: return L10n.tr("避让窗口", en: "Avoid Windows", ja: "ウィンドウ回避")
        case .coverWindows: return L10n.tr("覆盖窗口", en: "Over Windows", ja: "ウィンドウの上")
        }
    }

    var hint: String {
        switch self {
        case .avoidWindows:
            return L10n.tr("不路过窗口 · 房屋与窗顶可积累",
                           en: "Stay clear of windows · Accumulate on cabin & window tops",
                           ja: "ウィンドウを避ける・小屋と窓の上端に積もる")
        case .coverWindows:
            return L10n.tr("飘过窗口 · 仅房屋那一层积累",
                           en: "Drift over windows · Accumulate at cabin level only",
                           ja: "ウィンドウの上を通過・小屋の段にのみ積もる")
        }
    }
}

enum AppWeather: String, CaseIterable {
    case auto
    case sunny
    case rain
    case wind
    case snow

    var title: String {
        switch self {
        case .auto: return L10n.tr("自动天气", en: "Auto", ja: "自動天気")
        case .sunny: return L10n.tr("晴天", en: "Sunny", ja: "晴れ")
        case .rain: return L10n.tr("下雨", en: "Rain", ja: "雨")
        case .wind: return L10n.tr("刮风", en: "Wind", ja: "風")
        case .snow: return L10n.tr("下雪", en: "Snow", ja: "雪")
        }
    }

    var iconRows: [String] {
        switch self {
        case .auto:
            return [
                "....XXXXX....",
                "..XX.....XX..",
                ".X.......X.X.",
                "X..........XX",
                "X....X.......",
                "....XXX......",
                ".......X....X",
                "XX..........X",
                ".X.X.......X.",
                "..XX.....XX..",
                "....XXXXX....",
            ]
        case .sunny:
            return [
                "......X......",
                "..X...X...X..",
                "...X.XXX.X...",
                "....XXXXX....",
                "..XXXXXXXXX..",
                "XX..XXXXX..XX",
                "..XXXXXXXXX..",
                "....XXXXX....",
                "...X.XXX.X...",
                "..X...X...X..",
                "......X......",
            ]
        case .rain:
            return [
                "....XXXXX....",
                "..XXXXXXXXX..",
                ".XXXXXXXXXXX.",
                "XXXXXXXXXXXXX",
                ".XXXXXXXXXXX.",
                ".............",
                "..X...X...X..",
                ".X...X...X...",
                ".............",
                "...X...X...X.",
                "..X...X...X..",
            ]
        case .wind:
            return [
                ".......XXX...",
                "..........X..",
                ".XXXXXXXXXX..",
                ".............",
                "XXXXXXXXXXXX.",
                "............X",
                "..........XX.",
                ".............",
                "..XXXXXXX....",
                ".........X...",
                ".......XX....",
            ]
        case .snow:
            return [
                "......X......",
                "....X.X.X....",
                "..X..XXX..X..",
                "...X..X..X...",
                "..X.XXXXX.X..",
                "XXXXXXXXXXXXX",
                "..X.XXXXX.X..",
                "...X..X..X...",
                "..X..XXX..X..",
                "....X.X.X....",
                "......X......",
            ]
        }
    }
}

struct PixelPalette {
    let isDark: Bool

    // 窗口与容器
    let windowBg: NSColor
    let topBarBg: NSColor
    let panelBg: NSColor
    let cardBg: NSColor
    let border: NSColor
    let shadow: NSColor
    let divider: NSColor

    // 文字
    let textPrimary: NSColor
    let textSecondary: NSColor
    let textMuted: NSColor

    // 导航与交互控件
    let tabActiveBg: NSColor
    let tabActiveBorder: NSColor
    let tabActiveText: NSColor
    let tabInactiveBg: NSColor
    let tabInactiveBorder: NSColor
    let tabInactiveText: NSColor

    let primaryBtnBg: NSColor
    let primaryBtnHighlight: NSColor
    let primaryBtnShadow: NSColor
    let primaryBtnText: NSColor

    let secondaryBtnBg: NSColor
    let secondaryBtnHighlight: NSColor
    let secondaryBtnShadow: NSColor
    let secondaryBtnText: NSColor

    let mintBtnBg: NSColor
    let mintBtnHighlight: NSColor
    let mintBtnShadow: NSColor
    let mintBtnText: NSColor

    let toggleOnBg: NSColor
    let toggleOffBg: NSColor
    let toggleKnob: NSColor

    let dockContainerBg: NSColor
    let dockContainerBorder: NSColor
    let dockSlotBg: NSColor
    let dockSlotHoverBg: NSColor
    let dockSlotSelectedBg: NSColor
    let dockSlotSelectedBorder: NSColor
    let portraitBg: NSColor

    // 宠物空间房间像素色板（A 昼 / B 夜，陈设完全一致）
    let roomFrameBg: NSColor
    let wallMain: NSColor
    let wallShade: NSColor
    let wallRightMain: NSColor
    let wallRightShade: NSColor
    let baseboard: NSColor
    let floorLight: NSColor
    let floorMid: NSColor
    let floorDark: NSColor
    let floorSeam: NSColor
    let floorEdgeLight: NSColor
    let floorEdgeDark: NSColor

    let windowFrame: NSColor
    let windowFrameDark: NSColor
    let windowSkyTop: NSColor
    let windowSkyBottom: NSColor
    let windowAccent: NSColor
    let windowFloorLight: NSColor

    let rugOuter: NSColor
    let rugInner: NSColor
    let rugTrim: NSColor
    let rugAccent: NSColor

    let doorWood: NSColor
    let doorWoodDark: NSColor
    let doorFrame: NSColor
    let doorGlow: NSColor
    let doorKnob: NSColor
    let footprint: NSColor

    let bookshelfWood: NSColor
    let bookshelfDark: NSColor
    let lampStand: NSColor
    let lampShade: NSColor
    let lampGlow: NSColor

    let potBody: NSColor
    let potShade: NSColor
    let leafLight: NSColor
    let leafDark: NSColor

    let bowlA: NSColor
    let bowlB: NSColor
    let bowlC: NSColor
    let bowlRim: NSColor
    let foodFill: NSColor

    let cushionA: NSColor
    let cushionB: NSColor
    let cushionC: NSColor

    let zzzColor: NSColor
    let zzzOutline: NSColor

    /// 方案 A：暖色阳光像素小屋
    static let day = PixelPalette(
        isDark: false,
        windowBg: hex("361E14"),
        topBarBg: hex("361E14"),
        panelBg: hex("482A1B"),
        cardBg: hex("FBF2DE"),
        border: hex("22110A"),
        shadow: hex("22110A").withAlphaComponent(0.38),
        divider: hex("22110A"),

        textPrimary: hex("2A1710"),
        textSecondary: hex("765442"),
        textMuted: hex("9C7A65"),

        tabActiveBg: hex("DC8229"),
        tabActiveBorder: hex("F8C46C"),
        tabActiveText: hex("FFFDF8"),
        tabInactiveBg: hex("6A5244"),
        tabInactiveBorder: hex("8D705F"),
        tabInactiveText: hex("F0DFCE"),

        primaryBtnBg: hex("EFA137"),
        primaryBtnHighlight: hex("FFD485"),
        primaryBtnShadow: hex("C0721C"),
        primaryBtnText: hex("2A1710"),

        secondaryBtnBg: hex("6B4530"),
        secondaryBtnHighlight: hex("8E624A"),
        secondaryBtnShadow: hex("492C1E"),
        secondaryBtnText: hex("FFF8EA"),

        mintBtnBg: hex("68C79B"),
        mintBtnHighlight: hex("9EE6C4"),
        mintBtnShadow: hex("3E946C"),
        mintBtnText: hex("143627"),

        toggleOnBg: hex("45B66E"),
        toggleOffBg: hex("A58F80"),
        toggleKnob: hex("FFFDF8"),

        dockContainerBg: hex("361E14"),
        dockContainerBorder: hex("22110A"),
        dockSlotBg: hex("563220"),
        dockSlotHoverBg: hex("693E28"),
        dockSlotSelectedBg: hex("6E4026"),
        dockSlotSelectedBorder: hex("F5A623"),
        portraitBg: hex("2A170F"),

        roomFrameBg: hex("140B07"),
        wallMain: hex("F2E1BF"),
        wallShade: hex("E6D1A8"),
        wallRightMain: hex("E8D4AF"),
        wallRightShade: hex("DAC197"),
        baseboard: hex("9C623B"),
        floorLight: hex("D08A4C"),
        floorMid: hex("C0793D"),
        floorDark: hex("AE6831"),
        floorSeam: hex("8D5126"),
        floorEdgeLight: hex("8B5027"),
        floorEdgeDark: hex("5E3316"),

        windowFrame: hex("C78B4E"),
        windowFrameDark: hex("875329"),
        windowSkyTop: hex("FFFCE6"),
        windowSkyBottom: hex("FFEFA8"),
        windowAccent: hex("FFFFFF"),
        windowFloorLight: hex("FFEAA8").withAlphaComponent(0.24),

        rugOuter: hex("D4AF7E"),
        rugInner: hex("F3E2C5"),
        rugTrim: hex("B68854"),
        rugAccent: hex("DEC094"),

        doorWood: hex("9E5F34"),
        doorWoodDark: hex("703F20"),
        doorFrame: hex("593018"),
        doorGlow: hex("FFE59E").withAlphaComponent(0.16),
        doorKnob: hex("F6C65B"),
        footprint: hex("4E2B16"),

        bookshelfWood: hex("8F522B"),
        bookshelfDark: hex("5E3217"),
        lampStand: hex("6B442A"),
        lampShade: hex("F5DFAF"),
        lampGlow: hex("FFE9A8").withAlphaComponent(0.14),

        potBody: hex("B75B38"),
        potShade: hex("8B3F24"),
        leafLight: hex("5FA85B"),
        leafDark: hex("366D37"),

        bowlA: hex("D96D6D"),
        bowlB: hex("5D93C9"),
        bowlC: hex("69B387"),
        bowlRim: hex("E7DAC6"),
        foodFill: hex("7D4A28"),

        cushionA: hex("C65C63"),
        cushionB: hex("6EB05F"),
        cushionC: hex("5D92C4"),

        zzzColor: hex("3B4B75"),
        zzzOutline: hex("FFFDF8")
    )

    /// 方案 B：深色夜间像素工作室
    static let night = PixelPalette(
        isDark: true,
        windowBg: hex("161D2C"),
        topBarBg: hex("161D2C"),
        panelBg: hex("1C2436"),
        cardBg: hex("1D263A"),
        border: hex("0C101B"),
        shadow: hex("070A12").withAlphaComponent(0.55),
        divider: hex("0C101B"),

        textPrimary: hex("F1F5F9"),
        textSecondary: hex("94A3B8"),
        textMuted: hex("64748B"),

        tabActiveBg: hex("2E2E39"),
        tabActiveBorder: hex("E5A93C"),
        tabActiveText: hex("FDE68A"),
        tabInactiveBg: hex("222B3F"),
        tabInactiveBorder: hex("354461"),
        tabInactiveText: hex("8E9DB6"),

        primaryBtnBg: hex("E59A34"),
        primaryBtnHighlight: hex("FCD34D"),
        primaryBtnShadow: hex("A86416"),
        primaryBtnText: hex("1A120A"),

        secondaryBtnBg: hex("354261"),
        secondaryBtnHighlight: hex("4B5C82"),
        secondaryBtnShadow: hex("20293E"),
        secondaryBtnText: hex("E2E8F0"),

        mintBtnBg: hex("34B387"),
        mintBtnHighlight: hex("6EE7B7"),
        mintBtnShadow: hex("1F7A5A"),
        mintBtnText: hex("08261B"),

        toggleOnBg: hex("34D399"),
        toggleOffBg: hex("475569"),
        toggleKnob: hex("F8FAFC"),

        dockContainerBg: hex("192133"),
        dockContainerBorder: hex("2B3750"),
        dockSlotBg: hex("20293E"),
        dockSlotHoverBg: hex("2A3550"),
        dockSlotSelectedBg: hex("3E362A"),
        dockSlotSelectedBorder: hex("E8A838"),
        portraitBg: hex("141B2B"),

        roomFrameBg: hex("0A0E18"),
        wallMain: hex("1A243B"),
        wallShade: hex("131B2D"),
        wallRightMain: hex("141D30"),
        wallRightShade: hex("0F1626"),
        baseboard: hex("27314A"),
        floorLight: hex("2C344A"),
        floorMid: hex("252C40"),
        floorDark: hex("1F2536"),
        floorSeam: hex("151A28"),
        floorEdgeLight: hex("283044"),
        floorEdgeDark: hex("161B29"),

        windowFrame: hex("3E4C6E"),
        windowFrameDark: hex("25304A"),
        windowSkyTop: hex("0B1224"),
        windowSkyBottom: hex("142344"),
        windowAccent: hex("FEF08A"),
        windowFloorLight: hex("93C5FD").withAlphaComponent(0.08),

        rugOuter: hex("474252"),
        rugInner: hex("595264"),
        rugTrim: hex("383444"),
        rugAccent: hex("72697D"),

        doorWood: hex("4A3229"),
        doorWoodDark: hex("30201A"),
        doorFrame: hex("261814"),
        doorGlow: NSColor.clear,
        doorKnob: hex("C99B49"),
        footprint: hex("111521"),

        bookshelfWood: hex("4A3533"),
        bookshelfDark: hex("2E2020"),
        lampStand: hex("475569"),
        lampShade: hex("FDE68A"),
        lampGlow: hex("FBBF24").withAlphaComponent(0.32),

        potBody: hex("7A4336"),
        potShade: hex("572D25"),
        leafLight: hex("3F7E5D"),
        leafDark: hex("26523C"),

        bowlA: hex("8E4752"),
        bowlB: hex("3E658C"),
        bowlC: hex("3F7A65"),
        bowlRim: hex("8D99AE"),
        foodFill: hex("5C3A24"),

        cushionA: hex("8C4655"),
        cushionB: hex("437857"),
        cushionC: hex("436996"),

        zzzColor: hex("C7D2FE"),
        zzzOutline: hex("0F172A")
    )
}

final class AppearanceManager: NSObject {
    static let shared = AppearanceManager()
    static let didChangeNotification = Notification.Name("PawHerdAppearanceDidChange")
    private static let key = "pawherd.appearance"
    private static let customHourKey = "pawherd.appearance.customHour"
    private static let customLiveKey = "pawherd.appearance.customLive"
    private static let weatherKey = "pawherd.appearance.weather"
    private static let desktopAtmosphereKey = "pawherd.appearance.desktopAtmosphere"
    private static let desktopWeatherWindowModeKey = "pawherd.appearance.desktopWeatherWindowMode"

    private var appObservation: NSKeyValueObservation?

    var overrideAppearance: AppAppearance? {
        didSet { notify() }
    }

    var worldTheme = WorldTheme(rawValue: UserDefaults.standard.string(forKey: "pawherd.worldTheme") ?? "") ?? .classic {
        didSet {
            guard worldTheme != oldValue else { return }
            UserDefaults.standard.set(worldTheme.rawValue, forKey: "pawherd.worldTheme")
            notify()
        }
    }

    var selection: AppAppearance {
        didSet {
            guard selection != oldValue else { return }
            UserDefaults.standard.set(selection.rawValue, forKey: Self.key)
            notify()
        }
    }

    var weather: AppWeather {
        didSet {
            guard weather != oldValue else { return }
            UserDefaults.standard.set(weather.rawValue, forKey: Self.weatherKey)
            notify()
        }
    }

    var desktopAtmosphereEnabled: Bool {
        didSet {
            guard desktopAtmosphereEnabled != oldValue else { return }
            UserDefaults.standard.set(desktopAtmosphereEnabled, forKey: Self.desktopAtmosphereKey)
            notify()
        }
    }

    var desktopWeatherWindowMode: DesktopWeatherWindowMode {
        didSet {
            guard desktopWeatherWindowMode != oldValue else { return }
            UserDefaults.standard.set(desktopWeatherWindowMode.rawValue, forKey: Self.desktopWeatherWindowModeKey)
            notify()
        }
    }

    var customHour: Double {
        didSet {
            let clamped = max(0.0, min(24.0, customHour))
            if clamped != customHour { customHour = clamped; return }
            guard abs(customHour - oldValue) > 0.01 else { return }
            UserDefaults.standard.set(customHour, forKey: Self.customHourKey)
            if selection == .custom { notify() }
        }
    }

    var customUseLiveTime: Bool {
        didSet {
            guard customUseLiveTime != oldValue else { return }
            UserDefaults.standard.set(customUseLiveTime, forKey: Self.customLiveKey)
            if selection == .custom { notify() }
        }
    }

    var effectiveCustomHour: Double {
        if customUseLiveTime {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: Date())
            return Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60.0
        }
        return customHour
    }

    var isDark: Bool {
        switch overrideAppearance ?? selection {
        case .light: return false
        case .dark: return true
        case .custom:
            let h = effectiveCustomHour
            return h < 6.0 || h >= 19.0
        case .system:
            let match = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua
        }
    }

    var palette: PixelPalette { isDark ? .night : .day }

    private override init() {
        if let raw = UserDefaults.standard.string(forKey: Self.key),
           let saved = AppAppearance(rawValue: raw) {
            selection = saved
        } else {
            selection = .system
        }
        if UserDefaults.standard.object(forKey: Self.customHourKey) != nil {
            customHour = UserDefaults.standard.double(forKey: Self.customHourKey)
        } else {
            customHour = 17.5
        }
        customUseLiveTime = UserDefaults.standard.bool(forKey: Self.customLiveKey)
        if let rawW = UserDefaults.standard.string(forKey: Self.weatherKey),
           let savedW = AppWeather(rawValue: rawW) {
            weather = savedW
        } else {
            weather = .auto
        }
        if UserDefaults.standard.object(forKey: Self.desktopAtmosphereKey) != nil {
            desktopAtmosphereEnabled = UserDefaults.standard.bool(forKey: Self.desktopAtmosphereKey)
        } else {
            desktopAtmosphereEnabled = true
        }
        if let rawWM = UserDefaults.standard.string(forKey: Self.desktopWeatherWindowModeKey),
           let savedWM = DesktopWeatherWindowMode(rawValue: rawWM) {
            desktopWeatherWindowMode = savedWM
        } else {
            desktopWeatherWindowMode = .avoidWindows
        }
        super.init()
        startObservingSystemAppearance()
    }

    func startObservingSystemAppearance() {
        guard appObservation == nil, let app = NSApp else { return }
        appObservation = app.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            guard let self, self.selection == .system else { return }
            DispatchQueue.main.async { self.notify() }
        }
    }

    private func notify() {
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }
}

// MARK: - 通用像素绘制辅助

enum PixelDraw {
    /// 绘制带 1 或 2 格像素切角的像素卡片（无模糊渐变，硬像素轮廓 + 底部硬投影）
    static func drawPixelBox(
        in rect: CGRect,
        fill: NSColor,
        border: NSColor,
        innerHighlight: NSColor? = nil,
        innerShadow: NSColor? = nil,
        dropShadow: NSColor? = nil,
        borderWidth bw: CGFloat = 2,
        cornerSteps: Int = 1,
        ctx: CGContext
    ) {
        ctx.saveGState()
        ctx.setShouldAntialias(false)

        let r = rect.integral
        let cut = CGFloat(max(1, min(2, cornerSteps))) * bw
        guard r.width > cut * 2 + bw, r.height > cut * 2 + bw else {
            ctx.restoreGState()
            return
        }

        // 底部硬阴影
        if let dropShadow {
            ctx.setFillColor(dropShadow.cgColor)
            ctx.fill(CGRect(x: r.minX + cut, y: r.minY - bw, width: r.width - cut * 2 + bw, height: bw))
            ctx.fill(CGRect(x: r.maxX, y: r.minY + bw, width: bw, height: r.height - cut * 2))
        }

        // 切角填充主体
        ctx.setFillColor(fill.cgColor)
        ctx.fill(CGRect(x: r.minX + cut, y: r.minY + bw, width: r.width - cut * 2, height: r.height - bw * 2))
        ctx.fill(CGRect(x: r.minX + bw, y: r.minY + cut, width: r.width - bw * 2, height: r.height - cut * 2))

        // 内高光 / 内阴影（让像素按钮有实体按压感）
        if let innerHighlight {
            ctx.setFillColor(innerHighlight.cgColor)
            ctx.fill(CGRect(x: r.minX + cut, y: r.maxY - bw * 2, width: r.width - cut * 2, height: bw))
        }
        if let innerShadow {
            ctx.setFillColor(innerShadow.cgColor)
            ctx.fill(CGRect(x: r.minX + cut, y: r.minY + bw, width: r.width - cut * 2, height: bw))
        }

        // 像素外框（4 条直边 + 1 或 2 阶像素圆角）
        ctx.setFillColor(border.cgColor)
        ctx.fill(CGRect(x: r.minX + cut, y: r.maxY - bw, width: r.width - cut * 2, height: bw))
        ctx.fill(CGRect(x: r.minX + cut, y: r.minY, width: r.width - cut * 2, height: bw))
        ctx.fill(CGRect(x: r.minX, y: r.minY + cut, width: bw, height: r.height - cut * 2))
        ctx.fill(CGRect(x: r.maxX - bw, y: r.minY + cut, width: bw, height: r.height - cut * 2))

        if cornerSteps >= 2 {
            // 4 个 45° 转角像素块
            ctx.fill(CGRect(x: r.minX + bw, y: r.maxY - bw * 2, width: bw, height: bw))
            ctx.fill(CGRect(x: r.maxX - bw * 2, y: r.maxY - bw * 2, width: bw, height: bw))
            ctx.fill(CGRect(x: r.minX + bw, y: r.minY + bw, width: bw, height: bw))
            ctx.fill(CGRect(x: r.maxX - bw * 2, y: r.minY + bw, width: bw, height: bw))
        }

        ctx.restoreGState()
    }
}

// MARK: - 像素卡片容器

final class PixelPanelView: NSView {
    var usesCardBackground = true
    var showsDropShadow = true
    var customFill: NSColor?
    var customBorder: NSColor?

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let insetRect = showsDropShadow
            ? CGRect(x: 0, y: 2, width: bounds.width - 2, height: bounds.height - 2)
            : bounds
        PixelDraw.drawPixelBox(
            in: insetRect,
            fill: customFill ?? (usesCardBackground ? p.cardBg : p.panelBg),
            border: customBorder ?? p.border,
            dropShadow: showsDropShadow ? p.shadow : nil,
            borderWidth: 2,
            cornerSteps: 2,
            ctx: ctx
        )
    }
}

// MARK: - 像素顶部导航 Tab 按钮

final class PixelTabButton: NSControl {
    var title: String {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
            setAccessibilityLabel(title)
        }
    }
    var isSelected: Bool = false {
        didSet { needsDisplay = true }
    }
    var showsAlertDot: Bool = false {
        didSet {
            if showsAlertDot != oldValue { needsDisplay = true }
        }
    }
    private var isHovered = false
    private var isPressed = false
    private var tracking: NSTrackingArea?

    init(title: String, target: AnyObject?, action: Selector?) {
        self.title = title
        super.init(frame: .zero)
        self.target = target
        self.action = action
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: NSSize {
        let font = NSFont.systemFont(ofSize: 13, weight: .bold)
        let w = (title as NSString).size(withAttributes: [.font: font]).width
        return NSSize(width: ceil(w) + 40, height: 32)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { isHovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { isHovered = false; isPressed = false; needsDisplay = true }

    override func mouseDown(with event: NSEvent) {
        isPressed = true
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        isPressed = false
        needsDisplay = true
        if inside, let action {
            NSApp.sendAction(action, to: target, from: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let baseFill = isSelected ? p.tabActiveBg : p.tabInactiveBg
        let fill = (isHovered && !isSelected)
            ? (baseFill.blended(withFraction: 0.12, of: .white) ?? baseFill)
            : baseFill
        let border = isSelected ? p.tabActiveBorder : p.tabInactiveBorder
        let pressY: CGFloat = isPressed ? -1 : 0
        let boxRect = CGRect(x: 0, y: max(0, 1 + pressY), width: bounds.width, height: bounds.height - 1)

        let outerBorder = (isSelected && p.isDark) ? p.tabActiveBorder : p.border
        PixelDraw.drawPixelBox(
            in: boxRect,
            fill: fill,
            border: outerBorder,
            innerHighlight: border.withAlphaComponent(isSelected ? (p.isDark ? 0.35 : 0.85) : 0.25),
            innerShadow: p.border.withAlphaComponent(0.28),
            borderWidth: 2,
            cornerSteps: 2,
            ctx: ctx
        )

        let font = NSFont.systemFont(ofSize: 12.5, weight: .bold)
        let color = isSelected ? p.tabActiveText : p.tabInactiveText
        let attr = NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: color])
        let sz = attr.size()
        attr.draw(at: CGPoint(x: ((bounds.width - sz.width) / 2).rounded(),
                              y: ((bounds.height - sz.height) / 2 + pressY).rounded()))

        if showsAlertDot {
            let dotSize: CGFloat = 8
            let dotX = (boxRect.maxX - dotSize - 4).rounded()
            let dotY = (boxRect.maxY - dotSize - 4).rounded()
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            ctx.setFillColor(hex("32221D").cgColor)
            ctx.fill(CGRect(x: dotX, y: dotY, width: dotSize, height: dotSize))
            ctx.setFillColor(hex("F59E0B").cgColor)
            ctx.fill(CGRect(x: dotX + 1, y: dotY + 1, width: dotSize - 2, height: dotSize - 2))
            ctx.setFillColor(hex("FFFBEB").cgColor)
            ctx.fill(CGRect(x: dotX + 2, y: dotY + dotSize - 3, width: 2, height: 1))
            ctx.restoreGState()
        }
    }
}

// MARK: - 像素操作按钮（暖橙 / 深棕 / 薄荷绿）

final class PixelActionButton: NSControl {
    enum Style { case primary, secondary, mint }

    var title: String {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
            setAccessibilityLabel(title)
        }
    }
    var style: Style {
        didSet { needsDisplay = true }
    }
    var fontSize: CGFloat = 13
    var minWidth: CGFloat = 104
    var buttonHeight: CGFloat = 36

    override var isEnabled: Bool {
        didSet { needsDisplay = true }
    }

    private var isHovered = false
    private var isPressed = false
    private var tracking: NSTrackingArea?

    init(title: String = "", style: Style = .secondary, target: AnyObject? = nil, action: Selector? = nil) {
        self.title = title
        self.style = style
        super.init(frame: .zero)
        self.target = target
        self.action = action
        setAccessibilityRole(.button)
        setAccessibilityLabel(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: NSSize {
        let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
        let w = (title as NSString).size(withAttributes: [.font: font]).width
        let pad: CGFloat = minWidth < 80 ? 16 : 28
        return NSSize(width: max(minWidth, ceil(w) + pad), height: buttonHeight)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        guard isEnabled else { return }
        isHovered = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        isPressed = false
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        isPressed = true
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard isEnabled else { return }
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        isPressed = false
        needsDisplay = true
        if inside, let action {
            NSApp.sendAction(action, to: target, from: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette

        let (baseBg, hi, sh, fg): (NSColor, NSColor, NSColor, NSColor) = {
            switch style {
            case .primary: return (p.primaryBtnBg, p.primaryBtnHighlight, p.primaryBtnShadow, p.primaryBtnText)
            case .secondary: return (p.secondaryBtnBg, p.secondaryBtnHighlight, p.secondaryBtnShadow, p.secondaryBtnText)
            case .mint: return (p.mintBtnBg, p.mintBtnHighlight, p.mintBtnShadow, p.mintBtnText)
            }
        }()

        let fill: NSColor
        if !isEnabled {
            fill = baseBg.withAlphaComponent(0.45)
        } else if isPressed {
            fill = sh
        } else if isHovered {
            fill = baseBg.blended(withFraction: 0.12, of: .white) ?? baseBg
        } else {
            fill = baseBg
        }

        let offsetY: CGFloat = isPressed ? -1 : 0
        let boxRect = CGRect(x: 0, y: max(0, 2 + offsetY), width: bounds.width, height: bounds.height - 2)

        PixelDraw.drawPixelBox(
            in: boxRect,
            fill: fill,
            border: p.border,
            innerHighlight: isPressed ? nil : hi.withAlphaComponent(0.75),
            innerShadow: isPressed ? nil : sh,
            dropShadow: isPressed ? nil : p.shadow,
            borderWidth: 2,
            cornerSteps: 2,
            ctx: ctx
        )

        let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
        let textColor = isEnabled ? fg : fg.withAlphaComponent(0.55)
        let attr = NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: textColor])
        let sz = attr.size()
        attr.draw(at: CGPoint(x: ((bounds.width - sz.width) / 2).rounded(),
                              y: (boxRect.minY + (boxRect.height - sz.height) / 2).rounded()))
    }
}

// MARK: - 像素图标选择按钮（用于外观：系统 / 太阳 / 月亮 / 自定义）

final class PixelIconButton: NSControl {
    var iconRows: [String] {
        didSet { needsDisplay = true }
    }
    var isSelected: Bool = false {
        didSet { needsDisplay = true }
    }

    private var isHovered = false
    private var isPressed = false
    private var tracking: NSTrackingArea?

    init(iconRows: [String], tooltip: String, target: AnyObject? = nil, action: Selector? = nil) {
        self.iconRows = iconRows
        super.init(frame: .zero)
        self.target = target
        self.action = action
        self.toolTip = tooltip
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(tooltip)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: NSSize { NSSize(width: 44, height: 36) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { isHovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { isHovered = false; isPressed = false; needsDisplay = true }
    override func mouseDown(with event: NSEvent) { isPressed = true; needsDisplay = true }
    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        isPressed = false
        needsDisplay = true
        if inside, let action {
            NSApp.sendAction(action, to: target, from: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette

        let (baseBg, hi, sh, fg): (NSColor, NSColor, NSColor, NSColor) = isSelected
            ? (p.primaryBtnBg, p.primaryBtnHighlight, p.primaryBtnShadow, p.primaryBtnText)
            : (p.secondaryBtnBg, p.secondaryBtnHighlight, p.secondaryBtnShadow, p.secondaryBtnText)

        let fill: NSColor = isPressed ? sh : (isHovered ? (baseBg.blended(withFraction: 0.14, of: .white) ?? baseBg) : baseBg)
        let offsetY: CGFloat = isPressed ? -1 : 0
        let boxRect = CGRect(x: 0, y: max(0, 2 + offsetY), width: bounds.width, height: bounds.height - 2)

        PixelDraw.drawPixelBox(
            in: boxRect,
            fill: fill,
            border: p.border,
            innerHighlight: isPressed ? nil : hi.withAlphaComponent(0.75),
            innerShadow: isPressed ? nil : sh,
            dropShadow: isPressed ? nil : p.shadow,
            borderWidth: 2,
            cornerSteps: 2,
            ctx: ctx
        )

        let cols = iconRows.first?.count ?? 0
        let rowsCount = iconRows.count
        guard cols > 0, rowsCount > 0 else { return }
        let px: CGFloat = 1.5
        let iw = CGFloat(cols) * px
        let ih = CGFloat(rowsCount) * px
        let ox = (boxRect.midX - iw / 2).rounded()
        let oy = (boxRect.midY - ih / 2).rounded()
        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(iconRows, palette: ["X": fg], x: ox, y: oy, px: px, ctx: ctx)
        ctx.restoreGState()
    }
}

// MARK: - 像素拨动开关（Toggle）

final class PixelToggleSwitch: NSControl {
    var isOn: Bool = false {
        didSet {
            needsDisplay = true
            setAccessibilityValue(isOn ? 1 : 0)
        }
    }

    init(isOn: Bool = false, target: AnyObject? = nil, action: Selector? = nil) {
        self.isOn = isOn
        super.init(frame: .zero)
        self.target = target
        self.action = action
        setAccessibilityRole(.checkBox)
        setAccessibilityValue(isOn ? 1 : 0)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: NSSize { NSSize(width: 46, height: 24) }

    override func mouseUp(with event: NSEvent) {
        guard isEnabled, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        isOn.toggle()
        if let action {
            NSApp.sendAction(action, to: target, from: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let trackFill = isOn ? p.toggleOnBg : p.toggleOffBg
        let trackRect = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height)

        PixelDraw.drawPixelBox(
            in: trackRect,
            fill: trackFill,
            border: p.border,
            innerShadow: p.border.withAlphaComponent(0.18),
            borderWidth: 2,
            ctx: ctx
        )

        let knobSize: CGFloat = bounds.height - 8
        let knobX: CGFloat = isOn ? (bounds.width - knobSize - 4) : 4
        let knobRect = CGRect(x: knobX, y: 4, width: knobSize, height: knobSize)
        PixelDraw.drawPixelBox(
            in: knobRect,
            fill: p.toggleKnob,
            border: p.border,
            borderWidth: 2,
            ctx: ctx
        )
    }
}

// MARK: - 复用外观设置面板（设置页与空间窗户弹窗共用，实时联动）

final class AppearanceSettingsControlView: NSView {
    private let compact: Bool
    private var appearanceButtons: [AppAppearance: PixelIconButton] = [:]
    private var weatherButtons: [AppWeather: PixelIconButton] = [:]
    private var windowModeButtons: [DesktopWeatherWindowMode: PixelActionButton] = [:]
    private let titleLabel = NSTextField(labelWithString: L10n.tr("空间与界面配色", en: "Space & UI Theme", ja: "空間とUI配色"))
    private let liveLabel = NSTextField(labelWithString: L10n.tr("随实时时间", en: "Live Time", ja: "現在時刻に連動"))
    private let weatherLabel = NSTextField(labelWithString: L10n.tr("窗外天气", en: "Window Weather", ja: "窓の外の天気"))
    private let weatherStatusLabel = NSTextField(labelWithString: "")
    private let desktopAtmosphereLabel = NSTextField(labelWithString: L10n.tr("桌面天气氛围", en: "Desktop Weather", ja: "デスクトップ天気演出"))
    private let desktopAtmosphereToggle = PixelToggleSwitch()
    private let windowModeLabel = NSTextField(labelWithString: L10n.tr("天气与窗口", en: "Weather & Windows", ja: "天気とウィンドウ"))
    private let windowModeStatusLabel = NSTextField(labelWithString: "")
    private let windowModeContainer = NSStackView()
    private let customContainer = NSStackView()
    private let customLiveToggle = PixelToggleSwitch()
    private let customHourSlider = NSSlider(value: 17.5, minValue: 0, maxValue: 23.75, target: nil, action: nil)
    private let customTimeLabel = NSTextField(labelWithString: "")

    init(compact: Bool) {
        self.compact = compact
        super.init(frame: .zero)
        setupUI()
        reload()
        applyTheme()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    private func setupUI() {
        titleLabel.font = .systemFont(ofSize: compact ? 12.5 : 13, weight: .medium)
        liveLabel.font = .systemFont(ofSize: compact ? 12 : 13, weight: .medium)
        weatherLabel.font = .systemFont(ofSize: compact ? 12.5 : 13, weight: .medium)
        weatherStatusLabel.font = .systemFont(ofSize: 11, weight: .medium)
        desktopAtmosphereLabel.font = .systemFont(ofSize: compact ? 12.5 : 13, weight: .medium)
        windowModeLabel.font = .systemFont(ofSize: compact ? 12.5 : 13, weight: .medium)
        windowModeStatusLabel.font = .systemFont(ofSize: 11, weight: .medium)
        customTimeLabel.font = NSFont.monospacedSystemFont(ofSize: compact ? 11.5 : 12, weight: .semibold)

        let btnRow = NSStackView()
        btnRow.orientation = .horizontal
        btnRow.spacing = compact ? 6 : 8
        btnRow.alignment = .centerY
        for mode in AppAppearance.allCases {
            let btn = PixelIconButton(iconRows: mode.iconRows, tooltip: mode.title, target: self, action: #selector(selectAppearance(_:)))
            btn.tag = AppAppearance.allCases.firstIndex(of: mode) ?? 0
            appearanceButtons[mode] = btn
            btnRow.addArrangedSubview(btn)
        }

        let weatherBtnRow = NSStackView()
        weatherBtnRow.orientation = .horizontal
        weatherBtnRow.spacing = compact ? 6 : 8
        weatherBtnRow.alignment = .centerY
        for w in AppWeather.allCases {
            let btn = PixelIconButton(iconRows: w.iconRows, tooltip: w.title, target: self, action: #selector(selectWeather(_:)))
            btn.tag = AppWeather.allCases.firstIndex(of: w) ?? 0
            weatherButtons[w] = btn
            weatherBtnRow.addArrangedSubview(btn)
        }

        customLiveToggle.target = self
        customLiveToggle.action = #selector(changeCustomLiveTime(_:))
        desktopAtmosphereToggle.target = self
        desktopAtmosphereToggle.action = #selector(changeDesktopAtmosphere(_:))
        customHourSlider.target = self
        customHourSlider.action = #selector(changeCustomHour(_:))
        customHourSlider.isContinuous = true

        let windowModeBtnRow = NSStackView()
        windowModeBtnRow.orientation = .horizontal
        windowModeBtnRow.spacing = compact ? 6 : 8
        windowModeBtnRow.alignment = .centerY
        for (idx, mode) in DesktopWeatherWindowMode.allCases.enumerated() {
            let btn = PixelActionButton(title: mode.title, style: .secondary, target: self, action: #selector(selectWindowMode(_:)))
            btn.fontSize = compact ? 11 : 11.5
            btn.minWidth = compact ? 64 : 74
            btn.buttonHeight = compact ? 28 : 30
            btn.toolTip = mode.hint
            btn.tag = idx
            windowModeButtons[mode] = btn
            windowModeBtnRow.addArrangedSubview(btn)
        }

        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 10
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)

        if compact {
            let spacerTop = NSView()
            spacerTop.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let topRow = NSStackView(views: [titleLabel, spacerTop, btnRow])
            topRow.orientation = .horizontal
            topRow.alignment = .centerY
            topRow.spacing = 8
            root.addArrangedSubview(topRow)
            topRow.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true

            let spacerLive = NSView()
            spacerLive.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let liveRow = NSStackView(views: [liveLabel, customLiveToggle, spacerLive, customTimeLabel])
            liveRow.orientation = .horizontal
            liveRow.alignment = .centerY
            liveRow.spacing = 8

            customContainer.orientation = .vertical
            customContainer.alignment = .leading
            customContainer.spacing = 8
            customContainer.addArrangedSubview(liveRow)
            customContainer.addArrangedSubview(customHourSlider)
            liveRow.widthAnchor.constraint(equalTo: customContainer.widthAnchor).isActive = true
            customHourSlider.widthAnchor.constraint(equalTo: customContainer.widthAnchor).isActive = true

            root.addArrangedSubview(customContainer)
            customContainer.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true

            let weatherHeaderSpacer = NSView()
            weatherHeaderSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let weatherHeader = NSStackView(views: [weatherLabel, weatherHeaderSpacer, weatherStatusLabel])
            weatherHeader.orientation = .horizontal
            weatherHeader.alignment = .centerY
            root.addArrangedSubview(weatherHeader)
            weatherHeader.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true
            root.addArrangedSubview(weatherBtnRow)

            let atmoSpacer = NSView()
            atmoSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let atmoRow = NSStackView(views: [desktopAtmosphereLabel, atmoSpacer, desktopAtmosphereToggle])
            atmoRow.orientation = .horizontal
            atmoRow.alignment = .centerY
            atmoRow.spacing = 8
            root.addArrangedSubview(atmoRow)
            atmoRow.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true

            let wmSpacer = NSView()
            wmSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let wmRow = NSStackView(views: [windowModeLabel, wmSpacer, windowModeBtnRow])
            wmRow.orientation = .horizontal
            wmRow.alignment = .centerY
            wmRow.spacing = 8
            windowModeContainer.orientation = .vertical
            windowModeContainer.alignment = .leading
            windowModeContainer.spacing = 4
            windowModeContainer.addArrangedSubview(wmRow)
            wmRow.widthAnchor.constraint(equalTo: windowModeContainer.widthAnchor).isActive = true
            root.addArrangedSubview(windowModeContainer)
            windowModeContainer.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true
        } else {
            let spacer1 = NSView()
            spacer1.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let topRow = NSStackView(views: [titleLabel, spacer1, btnRow])
            topRow.orientation = .horizontal
            topRow.alignment = .centerY
            topRow.spacing = 12
            root.addArrangedSubview(topRow)
            topRow.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true

            customHourSlider.widthAnchor.constraint(equalToConstant: 160).isActive = true
            let spacer2 = NSView()
            spacer2.setContentHuggingPriority(.defaultLow, for: .horizontal)
            customContainer.orientation = .horizontal
            customContainer.alignment = .centerY
            customContainer.spacing = 10
            [liveLabel, customLiveToggle, spacer2, customHourSlider, customTimeLabel].forEach {
                customContainer.addArrangedSubview($0)
            }
            root.addArrangedSubview(customContainer)
            customContainer.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true

            let weatherLeft = NSStackView(views: [weatherLabel, weatherStatusLabel])
            weatherLeft.orientation = .horizontal
            weatherLeft.alignment = .centerY
            weatherLeft.spacing = 8
            let spacer3 = NSView()
            spacer3.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let weatherRow = NSStackView(views: [weatherLeft, spacer3, weatherBtnRow])
            weatherRow.orientation = .horizontal
            weatherRow.alignment = .centerY
            weatherRow.spacing = 12
            root.addArrangedSubview(weatherRow)
            weatherRow.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true

            let atmoSpacer = NSView()
            atmoSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let atmoRow = NSStackView(views: [desktopAtmosphereLabel, atmoSpacer, desktopAtmosphereToggle])
            atmoRow.orientation = .horizontal
            atmoRow.alignment = .centerY
            atmoRow.spacing = 12
            root.addArrangedSubview(atmoRow)
            atmoRow.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true

            let wmLeft = NSStackView(views: [windowModeLabel, windowModeStatusLabel])
            wmLeft.orientation = .horizontal
            wmLeft.alignment = .centerY
            wmLeft.spacing = 8
            let wmSpacer = NSView()
            wmSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let wmRow = NSStackView(views: [wmLeft, wmSpacer, windowModeBtnRow])
            wmRow.orientation = .horizontal
            wmRow.alignment = .centerY
            wmRow.spacing = 12
            windowModeContainer.orientation = .vertical
            windowModeContainer.alignment = .leading
            windowModeContainer.spacing = 4
            windowModeContainer.addArrangedSubview(wmRow)
            wmRow.widthAnchor.constraint(equalTo: windowModeContainer.widthAnchor).isActive = true
            root.addArrangedSubview(windowModeContainer)
            windowModeContainer.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true
        }

        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: topAnchor),
            root.bottomAnchor.constraint(equalTo: bottomAnchor),
            root.leadingAnchor.constraint(equalTo: leadingAnchor),
            root.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    func reload() {
        let mgr = AppearanceManager.shared
        let current = mgr.selection
        for (mode, button) in appearanceButtons {
            button.isSelected = (mode == current)
        }
        let currentWeather = mgr.weather
        for (w, button) in weatherButtons {
            button.isSelected = (w == currentWeather)
        }
        let activeWeather = RoomTimeLighting.current(isDark: mgr.isDark).weather
        if currentWeather == .auto {
            weatherStatusLabel.stringValue = L10n.tr(
                "自动 · 当前\(activeWeather.kind.label)",
                en: "Auto · \(activeWeather.kind.label)",
                ja: "自動 · 現在\(activeWeather.kind.label)"
            )
            weatherStatusLabel.isHidden = false
        } else {
            weatherStatusLabel.stringValue = currentWeather.title
            weatherStatusLabel.isHidden = !compact
        }

        customContainer.isHidden = (current != .custom)
        customLiveToggle.isOn = mgr.customUseLiveTime
        desktopAtmosphereToggle.isOn = mgr.desktopAtmosphereEnabled
        windowModeContainer.isHidden = !mgr.desktopAtmosphereEnabled
        let currentWindowMode = mgr.desktopWeatherWindowMode
        for (mode, btn) in windowModeButtons {
            btn.style = (mode == currentWindowMode) ? .primary : .secondary
        }
        windowModeStatusLabel.stringValue = currentWindowMode.hint
        windowModeStatusLabel.isHidden = compact
        customHourSlider.doubleValue = mgr.effectiveCustomHour
        customHourSlider.isEnabled = !mgr.customUseLiveTime
        let rawH = mgr.effectiveCustomHour
        let totalQ = Int(floor(rawH * 4.0)) % 96
        let h = Double(totalQ) / 4.0
        let hh = totalQ / 4
        let mm = (totalQ % 4) * 15
        let phase: String = {
            if h < 4.5 || h >= 21.0 { return L10n.tr("深夜", en: "Late Night", ja: "深夜") }
            if h < 5.5 { return L10n.tr("凌晨", en: "Wee Hours", ja: "未明") }
            if h < 7.0 { return L10n.tr("黎明", en: "Dawn", ja: "夜明け") }
            if h < 9.0 { return L10n.tr("清晨", en: "Early Morning", ja: "早朝") }
            if h < 11.5 { return L10n.tr("上午", en: "Morning", ja: "午前") }
            if h < 13.5 { return L10n.tr("正午", en: "Noon", ja: "正午") }
            if h < 16.5 { return L10n.tr("午后", en: "Afternoon", ja: "午後") }
            if h < 18.5 { return L10n.tr("黄昏", en: "Dusk", ja: "夕方") }
            if h < 19.75 { return L10n.tr("暮色", en: "Twilight", ja: "黄昏") }
            return L10n.tr("夜晚", en: "Evening", ja: "夜")
        }()
        customTimeLabel.stringValue = String(format: "%02d:%02d %@", hh, mm, phase)
    }

    func reloadLanguage() {
        titleLabel.stringValue = L10n.tr("空间与界面配色", en: "Space & UI Theme", ja: "空間とUI配色")
        liveLabel.stringValue = L10n.tr("随实时时间", en: "Live Time", ja: "現在時刻に連動")
        weatherLabel.stringValue = L10n.tr("窗外天气", en: "Window Weather", ja: "窓の外の天気")
        desktopAtmosphereLabel.stringValue = L10n.tr("桌面天气氛围", en: "Desktop Weather", ja: "デスクトップ天気演出")
        windowModeLabel.stringValue = L10n.tr("天气与窗口", en: "Weather & Windows", ja: "天気とウィンドウ")
        for (mode, btn) in appearanceButtons {
            btn.toolTip = mode.title
            btn.setAccessibilityLabel(mode.title)
        }
        for (w, btn) in weatherButtons {
            btn.toolTip = w.title
            btn.setAccessibilityLabel(w.title)
        }
        for (mode, btn) in windowModeButtons {
            btn.title = mode.title
            btn.toolTip = mode.hint
        }
        reload()
    }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        titleLabel.textColor = p.textPrimary
        liveLabel.textColor = p.textPrimary
        weatherLabel.textColor = p.textPrimary
        weatherStatusLabel.textColor = p.textSecondary
        desktopAtmosphereLabel.textColor = p.textPrimary
        windowModeLabel.textColor = p.textPrimary
        windowModeStatusLabel.textColor = p.textSecondary
        customTimeLabel.textColor = p.textSecondary
        appearanceButtons.values.forEach { $0.needsDisplay = true }
        weatherButtons.values.forEach { $0.needsDisplay = true }
        windowModeButtons.values.forEach { $0.needsDisplay = true }
        customLiveToggle.needsDisplay = true
        desktopAtmosphereToggle.needsDisplay = true
    }

    @objc private func selectAppearance(_ sender: PixelIconButton) {
        let all = AppAppearance.allCases
        guard all.indices.contains(sender.tag) else { return }
        AppearanceManager.shared.selection = all[sender.tag]
        reload()
    }

    @objc private func selectWeather(_ sender: PixelIconButton) {
        let all = AppWeather.allCases
        guard all.indices.contains(sender.tag) else { return }
        AppearanceManager.shared.weather = all[sender.tag]
        reload()
    }

    @objc private func changeCustomLiveTime(_ sender: PixelToggleSwitch) {
        AppearanceManager.shared.customUseLiveTime = sender.isOn
        reload()
    }

    @objc private func changeDesktopAtmosphere(_ sender: PixelToggleSwitch) {
        AppearanceManager.shared.desktopAtmosphereEnabled = sender.isOn
        reload()
    }

    @objc private func selectWindowMode(_ sender: PixelActionButton) {
        let all = DesktopWeatherWindowMode.allCases
        guard all.indices.contains(sender.tag) else { return }
        AppearanceManager.shared.desktopWeatherWindowMode = all[sender.tag]
        reload()
    }

    @objc private func changeCustomHour(_ sender: NSSlider) {
        let snapped = (sender.doubleValue * 4).rounded() / 4
        AppearanceManager.shared.customHour = snapped
        reload()
    }
}
