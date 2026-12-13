import AppKit

enum PetRadialAction: Equatable {
    case poke
    case forceSleep
    case launchApp
    case resetAuto
}

struct PetRadialButton {
    let action: PetRadialAction
    let title: String
    let center: CGPoint
    let rect: CGRect
}

/// 像素风环形操作按钮的纯像素网格与配色（与宠物共用的深色内框 + 白色贴纸外描边风格）。
enum PetRadialArtwork {
    static let gridSize = 17
    static let pixel: CGFloat = 2.0
    static let buttonSize: CGFloat = CGFloat(gridSize) * pixel // 34pt（加白边后 38pt）

    private static let hoverBorderColor = hex("FBBF24")
    private static let hoverInnerColor = hex("FEF08A")

    /// 1. 戳一戳：暖粉圆角像素按钮 + 像素手掌与小爱心
    static let pokeRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBKHKHBBBBBK.",
        "KBBBBKHHHHKBBBBBK",
        "KBBBBKHHHHKBBBBBK",
        "KBBBBBKHHKBBBBBBK",
        "KBBKBBKWWKBBBBBBK",
        "KBBKWKKWWKKBBBBBK",
        "KBBKWWWWWWKBBBBBK",
        "KBBKWWWWWWKBBBBBK",
        "KBBKWWWWWWKBBBBBK",
        "KBBBKWWWWKBBBBBBK",
        ".KBBBKWWKBBBBBBK.",
        ".KBBBBKKBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let pokePalette: [Character: NSColor] = [
        "K": hex("2D161E"),
        "B": hex("E47A8D"),
        "S": hex("C2596D"),
        "H": hex("FF3B6B"),
        "W": hex("FDE6C4"),
    ]

    /// 2. 回窝睡觉：深海蓝圆角像素按钮 + 浅黄弯月与 Zz
    static let sleepRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBZZZK.",
        "KBBBBBMYBBBBBBZBK",
        "KBBBBMMYBBBBZBBBK",
        "KBBBMMYBBBBZZZBBK",
        "KBBBMMYBBZZBBBBBK",
        "KBBBMMYBBBZBBBBBK",
        "KBBBMMMYBZZBBBBBK",
        "KBBBBMMMYBBBBBBBK",
        "KBBBBBMMMMYBBBBBK",
        "KBBBBBBMMMMYBBBBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let sleepPalette: [Character: NSColor] = [
        "K": hex("131B2E"),
        "B": hex("24324D"),
        "S": hex("182236"),
        "M": hex("FEF08A"),
        "Y": hex("F59E0B"),
        "Z": hex("E2E8F0"),
    ]

    /// 3. 启动软件：活力橙圆角像素按钮 + 像素小火箭
    static let launchRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBKKKBK.",
        "KBBBBBBBBKRRRKBBK",
        "KBBBBBBBKCCRRKBBK",
        "KBBBBBBKCCCCKBBBK",
        "KBBBBBKCCWWCKBBBK",
        "KBBBBKCCWWCKBBBBK",
        "KBBBKRRCCCCKBBBBK",
        "KBBBKRRCCKBBBBBBK",
        "KBBBBKKKFKBBBBBBK",
        "KBBBKYYFFKBBBBBBK",
        ".KBBKYYKBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let launchPalette: [Character: NSColor] = [
        "K": hex("3B170A"),
        "B": hex("F97316"),
        "S": hex("C2410C"),
        "C": hex("38BDF8"),
        "W": hex("F8FAFC"),
        "R": hex("EF4444"),
        "F": hex("FACC15"),
        "Y": hex("FEF08A"),
    ]

    /// 4. 自动跟随：薄荷绿圆角像素按钮 + 循环双箭头
    static let autoRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "KBBBBKKKKKKBBBBBK",
        "KBBBKBBBBBBKKBBBK",
        "KBBKBBBBBBBKKKBBK",
        "KBBKBBBBBBBBKBBBK",
        "KBBBBBBBBBBBBBBBK",
        "KBBBKBBBBBBBBKBBK",
        "KBBKKKBBBBBBBKBBK",
        "KBBBKKBBBBBBKBBBK",
        "KBBBBKKKKKKBBBBBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let autoPalette: [Character: NSColor] = [
        "K": hex("0B2E22"),
        "B": hex("6EE7B7"),
        "S": hex("34D399"),
    ]

    static func rows(for action: PetRadialAction) -> [String] {
        switch action {
        case .poke: return pokeRows
        case .forceSleep: return sleepRows
        case .launchApp: return launchRows
        case .resetAuto: return autoRows
        }
    }

    static func palette(for action: PetRadialAction, hovered: Bool, pressed: Bool) -> [Character: NSColor] {
        var base: [Character: NSColor]
        switch action {
        case .poke: base = pokePalette
        case .forceSleep: base = sleepPalette
        case .launchApp: base = launchPalette
        case .resetAuto: base = autoPalette
        }
        if pressed {
            if let b = base["B"] { base["B"] = b.blended(withFraction: 0.22, of: .black) ?? b }
            if let s = base["S"] { base["S"] = s.blended(withFraction: 0.25, of: .black) ?? s }
        } else if hovered {
            if let b = base["B"] { base["B"] = b.blended(withFraction: 0.14, of: .white) ?? b }
            base["S"] = hoverBorderColor
        }
        return base
    }

    static func outlineColor(hovered: Bool) -> NSColor {
        hovered ? hoverBorderColor : .white
    }

    static var hoverGlowColor: NSColor { hoverInnerColor.withAlphaComponent(0.45) }
}
