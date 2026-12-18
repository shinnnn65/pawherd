import AppKit

enum PetRadialAction: Equatable {
    case poke
    case forceSleep
    case resetAuto
    case toyBox
    case laserPointer
    case hideAndSeek
    case petPinball
    case slingshotDefense
    case pinballAllHands
    case pinballLastPaw
    case radialBack
    case exitToy
    case letAllOut
    case sleepAllInNest
    case resetAllAuto
    case snowballPlay, splash, chaseLeaf, sunbathe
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

    /// 自动跟随：薄荷绿圆角像素按钮 + 循环双箭头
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

    /// 全员出来溜达：薄荷绿按钮 + 开门与向外箭头
    static let letAllOutRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "KBBBBBKKKBBBBBBBK",
        "KBBBBBKWWKBBBBBBK",
        "KBBBBBKWWKBBBBBBK",
        "KBBBBBKWWKBBBBBBK",
        "KBBBBBKKKWKBBBBBK",
        "KBBBBBBBBWWKBBBBK",
        "KBBBBBWWWWWWKBBBK",
        "KBBBBBBBBWWKBBBBK",
        "KBBBBBKKKWKBBBBBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let letAllOutPalette: [Character: NSColor] = [
        "K": hex("0B2E22"),
        "B": hex("6EE7B7"),
        "S": hex("34D399"),
        "W": hex("F0FDF4"),
    ]

    /// 雪球互动：冰蓝像素雪球与白色高光
    static let snowballRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "KBBBBBBBBBBBBBBBK",
        "KBBBBBBBBBBBBBBBK",
        "KBBBBBWWBBBBBBBBK",
        "KBBBBBWWBBBBBBBBK",
        "KBBBBBBWWBBBBBBBK",
        "KBBBBBBBBWBBBBBBK",
        "KBBBBBBBBWBBBBBBK",
        "KBBBBBBWWBBBBBBBK",
        "KBBBBBWWBBBBBBBBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let snowballPalette: [Character: NSColor] = [
        "K": hex("17324D"),
        "B": hex("7CCFFF"),
        "S": hex("4A9DCC"),
        "W": hex("FFFFFF"),
    ]

    private static func badge(_ icon: [String]) -> [String] {
        var rows = snowballRows.map { $0.replacingOccurrences(of: "W", with: "B") }
        for (index, row) in icon.enumerated() {
            let y = index + 4
            rows[y] = String(rows[y].prefix(4)) + row + String(rows[y].suffix(4))
        }
        return rows
    }

    private static let splashRows = badge([
        "BBBBWBBBB", "BBBWWWBBB", "BBBWWWBBB", "BBWWWWWBB", "BBWWWWWBB",
        "BWWWWWWWB", "BWWWSWWWB", "BBWWSSWBB", "BBBWWWBBB"
    ])
    private static let leafRows = badge([
        "BBBBBBBWW", "BBBBWWWWW", "BBWWWWWSW", "BWWWWWSWW", "BWWWWSWWW",
        "BWWWSWWWB", "BWWSWWWWB", "BWSWWWBBB", "BSBBBBBBB"
    ])
    private static let sunRows = badge([
        "BBBBWBBBB", "BWBBBBBWB", "BBBWWWBBB", "BBWWWWWBB", "WBWWWWWBW",
        "BBWWWWWBB", "BBBWWWBBB", "BWBBBBBWB", "BBBBWBBBB"
    ])

    /// 玩具箱：暖橙像素按钮 + 盒盖、卡扣与小星星
    static let toyBoxRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "KBBBBKKKKKKKBBBBK",
        "KBBBKWWWWWWWKBBBK",
        "KBBBKKKKKKKKKBBBK",
        "KBBBKBBKWKBBKBBBK",
        "KBBBKBBKKKBBKBBBK",
        "KBBBKBBBBBBBKBBBK",
        "KBBBKBBWBBBBKBBBK",
        "KBBBKKKKKKKKKBBBK",
        "KBBBBBBBBBBBBBBBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let toyBoxPalette: [Character: NSColor] = [
        "K": hex("3B1D0B"),
        "B": hex("F59E0B"),
        "S": hex("D97706"),
        "W": hex("FEF3C7"),
    ]

    /// 红点激光笔：深灰蓝按钮 + 斜向激光笔与红点
    static let laserPointerRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBKKBBBBBBBBBK.",
        "KBBKWWKBBBBBBBBBK",
        "KBBBKWWKBBBBBBBBK",
        "KBBBBKWWKBBBBBBBK",
        "KBBBBBKWWKBBBBBBK",
        "KBBBBBBKRRKBBBBBK",
        "KBBBBBBBKRRKBBBBK",
        "KBBBBBBBBKKBBRRBK",
        "KBBBBBBBBBBBRWWWK",
        "KBBBBBBBBBBBBRRBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let laserPointerPalette: [Character: NSColor] = [
        "K": hex("1E1B2E"),
        "B": hex("475569"),
        "S": hex("334155"),
        "W": hex("F8FAFC"),
        "R": hex("FF3B5C"),
    ]

    /// 窗口捉迷藏：亮紫像素按钮 + 探头尖耳与窥视眼睛
    static let hideSeekRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBKBBBKBBBBK.",
        "KBBBBKPKBPKBBBBBK",
        "KBBBBKPPPPPBBBBBK",
        "KBBBKPPPPPPPKBBBK",
        "KBBKPPWWKWWPPKBBK",
        "KBBKPPWKPKWPPKBBK",
        "KBBBKKKKKKKKKBBBK",
        "KBBBWWWWWWWWWKBBK",
        "KBBBWWWWWWWWWKBBK",
        "KBBBBKKKKKKKBBBBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let hideSeekPalette: [Character: NSColor] = [
        "K": hex("2E1065"),
        "B": hex("8B5CF6"),
        "S": hex("6D28D9"),
        "P": hex("FDE047"),
        "W": hex("F8FAFC"),
    ]

    /// 团子弹珠台：薄荷青圆角像素按钮 + 弹珠圆球与弹簧挡板
    static let petPinballRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "KBBBBBBKKKBBBBBBK",
        "KBBBBBKWWPKBBBBBK",
        "KBBBBBKPPPKBBBBBK",
        "KBBBBBBKKKBBBBBBK",
        "KBBBBBBBBBBBBBBBK",
        "KBBBBBBBBBBBBBBBK",
        "KBBKKKKKKKKKKKBBK",
        "KBBKYYMMMMMYYKBBK",
        "KBBKKKKKKKKKKKBBK",
        "KBBBBKBBBBBKBBBBK",
        ".KBBBKBBBBBKBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let petPinballPalette: [Character: NSColor] = [
        "K": hex("11302D"),
        "B": hex("14B8A6"),
        "S": hex("0F766E"),
        "M": hex("99F6E4"),
        "P": hex("FB7185"),
        "W": hex("FFF1F2"),
        "Y": hex("FDE047"),
    ]

    /// 全员护航模式：薄荷青按钮 + 三只小团子与宽弹簧挡板
    static let pinballAllHandsRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBKKKBBBBK.",
        "KBBKKBBKWWPKBBKKK",
        "KBKWPKBKPPPKBKWPK",
        "KBBKKBBBKKKBBBKKK",
        "KBBBBBBBBBBBBBBBK",
        "KBBBBBBBBBBBBBBBK",
        "KBBBBBBBBBBBBBBBK",
        "KBBKKKKKKKKKKKBBK",
        "KBBKYYMMMMMYYKBBK",
        "KBBKKKKKKKKKKKBBK",
        "KBBBBKBBBBBKBBBBK",
        ".KBBBKBBBBBKBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let pinballAllHandsPalette: [Character: NSColor] = [
        "K": hex("11302D"),
        "B": hex("0D9488"),
        "S": hex("0F766E"),
        "M": hex("99F6E4"),
        "P": hex("FB7185"),
        "W": hex("FFF1F2"),
        "Y": hex("FDE047"),
    ]

    /// 最后团子模式：琥珀金按钮 + 皇冠单团子（淘汰生存+连击复活）
    static let pinballLastPawRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBKBBKBBKBBK.",
        "KBBBBKYKKYKKYKBBK",
        "KBBBBKYYYYYYYKBBK",
        "KBBBBBKKKKKKKBBBK",
        "KBBBBBKWWPPPKBBBK",
        "KBBBBBKPPPPPKBBBK",
        "KBBBBBKPPPPPKBBBK",
        "KBBBBBBKKKKKBBBBK",
        "KBBBBBBBBBBBBBBBK",
        "KBBBBKWWWWWKKKKBK",
        "KBBBBBBBBBBBBBBBK",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let pinballLastPawPalette: [Character: NSColor] = [
        "K": hex("451A03"),
        "B": hex("F59E0B"),
        "S": hex("B45309"),
        "Y": hex("FEF08A"),
        "P": hex("38BDF8"),
        "W": hex("FFFFFF"),
    ]

    /// 弹弓守卫：暖橙棕圆角像素按钮 + Y字弹弓与弹性皮筋
    static let slingshotDefenseRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBKKBBBBBBKKBK.",
        "KBBKWWKRRRRKWWKBK",
        "KBBKWWKBBBBKWWKBK",
        "KBBBKWWKBBKWWKBBK",
        "KBBBBKWWKKWWKBBBK",
        "KBBBBBKWWWWKBBBBK",
        "KBBBBBBKWWKBBBBBK",
        "KBBBBBBKWWKBBBBBK",
        "KBBBBBBKWWKBBBBBK",
        "KBBBBBBKWWKBBBBBK",
        ".KBBBBBBKKBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let slingshotDefensePalette: [Character: NSColor] = [
        "K": hex("3B1D0B"),
        "B": hex("EA580C"),
        "S": hex("C2410C"),
        "W": hex("FDE68A"),
        "R": hex("FEF3C7"),
    ]

    /// 返回上一级：蓝灰按钮 + 向左像素箭头
    static let radialBackRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "KBBBBBBKKBBBBBBBK",
        "KBBBBBKWWKBBBBBBK",
        "KBBBBKWWKBBBBBBBK",
        "KBBBKWWKKKKKKBBBK",
        "KBBKWWWWWWWWWKBBK",
        "KBBBKWWKKKKKKBBBK",
        "KBBBBKWWKBBBBBBBK",
        "KBBBBBKWWKBBBBBBK",
        "KBBBBBBKKBBBBBBBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let radialBackPalette: [Character: NSColor] = [
        "K": hex("172033"),
        "B": hex("64748B"),
        "S": hex("475569"),
        "W": hex("F8FAFC"),
    ]

    /// 常驻退出按钮：醒目红底 + 白色粗叉
    static let exitToyRows: [String] = [
        "....KKKKKKKKK....",
        "..KKBBBBBBBBBKK..",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "KBBKWWKBBBKWWKBBK",
        "KBBBKWWKBKWWKBBBK",
        "KBBBBKWWKWWKBBBBK",
        "KBBBBBKWWWKBBBBBK",
        "KBBBBBBKWKBBBBBBK",
        "KBBBBBKWWWKBBBBBK",
        "KBBBBKWWKWWKBBBBK",
        "KBBBKWWKBKWWKBBBK",
        "KBBKWWKBBBKWWKBBK",
        ".KBBBBBBBBBBBBBK.",
        ".KBBBBBBBBBBBBBK.",
        "..KKSSSSSSSSSKK..",
        "....KKKKKKKKK....",
    ]

    static let exitToyPalette: [Character: NSColor] = [
        "K": hex("450A0A"),
        "B": hex("EF4444"),
        "S": hex("B91C1C"),
        "W": .white,
    ]

    static func rows(for action: PetRadialAction) -> [String] {
        switch action {
        case .poke: return pokeRows
        case .forceSleep: return sleepRows
        case .resetAuto: return autoRows
        case .toyBox: return toyBoxRows
        case .laserPointer: return laserPointerRows
        case .hideAndSeek: return hideSeekRows
        case .petPinball: return petPinballRows
        case .slingshotDefense: return slingshotDefenseRows
        case .pinballAllHands: return pinballAllHandsRows
        case .pinballLastPaw: return pinballLastPawRows
        case .radialBack: return radialBackRows
        case .exitToy: return exitToyRows
        case .letAllOut: return letAllOutRows
        case .sleepAllInNest: return sleepRows
        case .resetAllAuto: return autoRows
        case .snowballPlay: return snowballRows
        case .splash: return splashRows
        case .chaseLeaf: return leafRows
        case .sunbathe: return sunRows
        }
    }

    static func palette(for action: PetRadialAction, hovered: Bool, pressed: Bool) -> [Character: NSColor] {
        var base: [Character: NSColor]
        switch action {
        case .poke: base = pokePalette
        case .forceSleep: base = sleepPalette
        case .resetAuto, .resetAllAuto: base = autoPalette
        case .toyBox: base = toyBoxPalette
        case .laserPointer: base = laserPointerPalette
        case .hideAndSeek: base = hideSeekPalette
        case .petPinball: base = petPinballPalette
        case .slingshotDefense: base = slingshotDefensePalette
        case .pinballAllHands: base = pinballAllHandsPalette
        case .pinballLastPaw: base = pinballLastPawPalette
        case .radialBack: base = radialBackPalette
        case .exitToy: base = exitToyPalette
        case .letAllOut: base = letAllOutPalette
        case .sleepAllInNest: base = sleepPalette
        case .snowballPlay, .splash: base = snowballPalette
        case .chaseLeaf: base = ["K": hex("543715"), "B": hex("DB8437"), "S": hex("99531A"), "W": hex("FFF2A3")]
        case .sunbathe: base = ["K": hex("714214"), "B": hex("FFBC3C"), "S": hex("E68C20"), "W": .white]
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
