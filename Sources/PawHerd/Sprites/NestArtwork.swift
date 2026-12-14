import AppKit

// MARK: - 桌面迷你入口：方案 1 暖光 3/4 立体像素小木屋（支持昼夜亮度与晴/雨/风/雪天气同步）

enum PortalArtwork {
    static let width = 44
    static let height = 42
    static let pixel: CGFloat = 1.55

    static let weatherOverlayWidth = 52
    static let weatherOverlayHeight = 48
    static let weatherFrameCount = 6

    /// 精确 3/4 透视暖光像素小木屋：人字斜顶木瓦 + 平行四边形右侧屋顶 + 深木色侧墙 + 居中爪印牌匾 + 圆拱暖黄发光门洞
    static let rows: [String] = [
        "............................................",
        "...........................KK...............",
        ".........................KKLLK..............",
        ".......................KKLLLRRK.............",
        "....................KKKLLLRSHRRK............",
        "..................KKLLLRSHHRSHRRK...........",
        "..............KKKKLLLSHRRSHHRSHRRK..........",
        ".............KLKLLLHHRSHRRSHHRSHRRK.........",
        "............KLHLKRRSHHRSHRRSHHRSHRRK........",
        "...........KLHKHLKRRSHHRSHRRSHHRSHRRK.......",
        "..........KLHKDKHLKRRSHHRSHRRSHHRSHRRK......",
        "........KKLHKDSDKHLKRRSHHRSHRRSHHRSHRRK.....",
        ".......KLLHKDLLLDKHLKRRSHHRSHRRSHHRSHRRK....",
        "......KLHHKDSBBBBDKHLKRRSHHRSHRRSHHRSHDDK...",
        ".....KLHKKKKKKKKKKKKHLKRRSHHRSHRRSHDDDDDKK..",
        "....KLHKDDKPpPpPpPPKKHLKRRSHHRSHRDDDDDKK....",
        "...KLHKDDSKPPpppPPPKDKHLKRRSHHRDDDDDKK......",
        "..KLHKDDLLKPPPpPPPPKBDKHLKRRDDDDDKKKSK......",
        ".KLHKKDSBBKKKKKKKKKKSDDKHLKDDDDKKSSDDK......",
        ".KHKKKLLSSSSSBBBBLLLLLDDKHLKDKKSSDDRRK......",
        "..KK.KBBLLLLLSSSSBBBBBLDKKHLKSSDDRRSSK......",
        ".....KSSBBBBBLLLLSSSSSBBKDKKSDDRRSSDDK......",
        ".....KLLSSSSSKKKKLLLLLSSKSSKDRRSSDDRRK......",
        ".....KBBLLLKGGGGGGKBBBLLKDDRRSSDDRRSSK......",
        ".....KSSBBKGGGGGGGGKSSBBKRRSSDDRRSSDDK......",
        ".....KLLSKGGGYYYYGGGKLSSKSSDDRRSSDDRRK......",
        ".....KBBLKGGYYYYYYGGKBLLKDDRRSSDDRRSSK......",
        ".....KSSBKGGYYWWYYGGKSBBKRRSSDDRRSSDDK......",
        ".....KLLSKGYYWWWWYYGKLSSKSSDDRRSSDDRRK......",
        ".....KBBLKGYYWWWWYYGKBLLKDDRRSSDDRRSSK......",
        ".....KSSBKGYWWWWWWYGKSBBKRRSSDDRRSSDDK......",
        ".....KLLSKGYWWWWWWYGKLSSKSSDDRRSSDDRRK......",
        ".....KBBLKGYWWWWWWYGKBLLKDDRRSSDDRRSSK......",
        ".....KSSBKGYWWWWWWYGKSBBKRRSSDDRRSSKK.......",
        ".....KLLSKGYYWWWWYYGKLSSKSSDDRRSSKK.........",
        ".....KKKLKGYYWWWWYYGKBLLKDDRRSSKK...........",
        "........KKKKKYWWYYGGKSBBKRRSSKK.............",
        ".............KKKKYGGKLSSKSSKK...............",
        ".................KKKKKLLKKK.................",
        "......................KKK...................",
        "............................................",
        "............................................",
    ]

    /// 下雪变体：在人字屋顶和右侧斜屋面覆盖蓬松白雪（N = 雪顶高光，n = 雪缘冷影）
    static let snowRows: [String] = {
        var grid = rows.map(Array.init)
        // 屋顶区域（第 1..15 行）：把屋顶上部木瓦替换为蓬松积雪，保留外框 K 与下方牌匾/墙体
        for r in 1...15 {
            for c in 0..<width {
                let ch = grid[r][c]
                if r <= 8 && (ch == "L" || ch == "R" || ch == "H" || ch == "S") {
                    grid[r][c] = (r <= 5 || (c + r) % 3 != 0) ? "N" : "n"
                } else if r <= 12 && (ch == "L" || ch == "H" || ch == "R") && c >= 12 {
                    if r <= 10 || (c % 2 == 0) {
                        grid[r][c] = (r == 12 || (c % 4 == 0)) ? "n" : "N"
                    }
                } else if r <= 14 && (ch == "L" || ch == "H") && c <= 14 {
                    grid[r][c] = (r == 14) ? "n" : "N"
                }
            }
        }
        return grid.map { String($0) }
    }()

    /// 下雨变体：在屋檐边缘点缀反光小水珠（C = 晶莹雨滴）
    static let rainRows: [String] = {
        var grid = rows.map(Array.init)
        let droplets: [(Int, Int)] = [(20, 4), (17, 36), (15, 40)]
        for (r, c) in droplets where r < height && c < width {
            if grid[r][c] == "." || grid[r][c] == "K" {
                grid[r][c] = "C"
            }
        }
        return grid.map { String($0) }
    }()

    static func rows(for weather: ResolvedWeather) -> [String] {
        switch weather {
        case .snow: return snowRows
        case .rain: return rainRows
        case .sunny, .wind: return rows
        }
    }

    static func palette(
        hovered: Bool,
        glow: CGFloat,
        weather: ResolvedWeather = .sunny,
        isNight: Bool = false
    ) -> [Character: NSColor] {
        let nightBoost: CGFloat = isNight ? 0.16 : 0.0
        let weatherWarmBoost: CGFloat = (weather == .rain || weather == .snow) ? 0.10 : 0.0
        let warmBoost: CGFloat = min(0.45, (hovered ? 0.24 : (0.08 * glow)) + nightBoost + weatherWarmBoost)

        let doorCore = hex("FFF9D2").blended(withFraction: warmBoost, of: .white) ?? hex("FFF9D2")
        let doorMid = hex("FBBF24").blended(withFraction: warmBoost * 0.85, of: hex("FEF08A")) ?? hex("FBBF24")
        let doorEdge = hex("D97706").blended(withFraction: warmBoost * 0.65, of: hex("F59E0B")) ?? hex("D97706")

        func tintWood(_ base: NSColor) -> NSColor {
            var c = base
            if isNight {
                c = c.blended(withFraction: 0.30, of: hex("17223B")) ?? c
            }
            if weather == .rain {
                c = c.blended(withFraction: 0.20, of: hex("364C66")) ?? c
            } else if weather == .snow {
                c = c.blended(withFraction: 0.10, of: hex("94B0CF")) ?? c
            }
            return c
        }

        return [
            "K": isNight ? hex("190E0B") : hex("2B160E"),
            "R": tintWood(hex("9B5730")),
            "H": tintWood(hex("C27644")),
            "L": tintWood(hex("E3A96B")),
            "B": tintWood(hex("C8854B")),
            "S": tintWood(hex("854C29")),
            "D": tintWood(hex("5F3319")),
            "P": tintWood(hex("F6E4C5")),
            "p": hex("4B2818"),
            "G": doorEdge,
            "Y": doorMid,
            "W": doorCore,
            "N": isNight ? hex("E6F0FF") : hex("FFFFFF"),
            "n": isNight ? hex("96B0D4") : hex("C9DCF2"),
            "C": isNight ? hex("93C5FD") : hex("E0F2FE"),
        ]
    }

    // MARK: - 屋周轻量 6 帧循环天气叠加层（零粒子对象分配，直接走 CALayer 缓存）

    static func weatherFPS(for kind: ResolvedWeather) -> Double {
        switch kind {
        case .sunny: return 0
        case .rain: return 7.0
        case .wind: return 5.0
        case .snow: return 3.5
        }
    }

    static func weatherOverlayPalette(kind: ResolvedWeather, isNight: Bool) -> [Character: NSColor] {
        switch kind {
        case .sunny:
            return [:]
        case .rain:
            return [
                "R": (isNight ? hex("93C5FD") : hex("BAE6FD")).withAlphaComponent(0.85),
                "r": (isNight ? hex("60A5FA") : hex("E0F2FE")).withAlphaComponent(0.55),
            ]
        case .snow:
            return [
                "S": (isNight ? hex("E2ECFF") : NSColor.white).withAlphaComponent(0.92),
                "s": (isNight ? hex("93C5FD") : hex("E0F2FE")).withAlphaComponent(0.65),
            ]
        case .wind:
            return [
                "W": (isNight ? hex("CBD5E1") : NSColor.white).withAlphaComponent(0.72),
                "G": hex("6BBF59"),
                "Y": hex("FACC15"),
            ]
        }
    }

    static func weatherOverlayRows(kind: ResolvedWeather, frame rawFrame: Int) -> [String]? {
        guard kind != .sunny else { return nil }
        let f = ((rawFrame % weatherFrameCount) + weatherFrameCount) % weatherFrameCount
        let w = weatherOverlayWidth
        let h = weatherOverlayHeight
        var grid = Array(repeating: Array(repeating: Character("."), count: w), count: h)

        func put(_ x: Int, _ y: Int, _ ch: Character) {
            guard x >= 0, x < w, y >= 0, y < h else { return }
            grid[y][x] = ch
        }

        switch kind {
        case .sunny:
            return nil

        case .rain:
            // 11 条紧凑斜雨丝，只落在小屋上方与屋檐周围（不洒满桌面）
            let seeds: [(x0: Int, y0: Int, phase: Int)] = [
                (8, 2, 0), (16, 0, 2), (24, 1, 4), (33, 0, 1), (42, 2, 3),
                (12, 8, 5), (21, 6, 3), (30, 5, 0), (39, 7, 2), (46, 10, 4), (5, 14, 1),
            ]
            for s in seeds {
                let step = (f + s.phase) % weatherFrameCount
                let rx = s.x0 - step * 2 + 6
                let ry = s.y0 + step * 5
                if ry < h - 6 {
                    put(rx + 1, ry, "r")
                    put(rx, ry + 1, "R")
                    put(rx - 1, ry + 2, "R")
                }
            }

        case .snow:
            // 14 片轻柔慢飘的白色像素雪花，带轻微左右摆动
            let seeds: [(x0: Int, y0: Int, phase: Int, big: Bool)] = [
                (7, 2, 0, true), (15, 0, 3, false), (22, 3, 1, false), (29, 1, 4, true),
                (37, 2, 2, false), (45, 4, 5, false), (10, 12, 2, false), (18, 10, 5, true),
                (27, 8, 0, false), (35, 11, 3, false), (43, 14, 1, true), (6, 22, 4, false),
                (47, 21, 0, false), (20, 18, 2, false),
            ]
            let sway = [0, 1, 1, 0, -1, -1]
            for s in seeds {
                let step = (f + s.phase) % weatherFrameCount
                let fx = s.x0 + sway[step]
                let fy = (s.y0 + step * 4) % (h - 6)
                put(fx, fy, s.big ? "S" : "s")
                if s.big { put(fx + 1, fy, "s") }
            }

        case .wind:
            // 2 道从左往右掠过屋顶与侧墙的白色像素风痕 + 2 片绿/金像素小树叶
            let shift = f * 5
            let y1 = 8 + (f % 2)
            for dx in 0..<7 {
                let x = (6 + shift + dx) % (w - 4)
                put(x, y1 + (dx > 4 ? -1 : 0), "W")
            }
            let y2 = 22 - (f % 2)
            for dx in 0..<6 {
                let x = (24 + shift + dx) % (w - 4)
                put(x, y2 + (dx > 3 ? 1 : 0), "W")
            }
            // 两片随风翻飞的小树叶
            let lx1 = (8 + f * 6) % (w - 4)
            let ly1 = 12 + [0, 1, 2, 1, 0, -1][f]
            put(lx1, ly1, "G"); put(lx1 + 1, ly1, "G")
            let lx2 = (28 + f * 6) % (w - 4)
            let ly2 = 24 + [1, 0, -1, 0, 1, 2][f]
            put(lx2, ly2, "Y"); put(lx2 + 1, ly2, "Y")
        }

        return grid.map { String($0) }
    }
}

extension CabinScene {
    func palette(hovered: Bool, glow: CGFloat) -> [Character: NSColor] {
        var colors = PortalArtwork.palette(hovered: hovered, glow: glow, weather: weather, isNight: night)
        let accents: [Character: String] = ["r":"B72F35", "h":"EF5C48", "s":"7E1F2B", "g":"235838",
            "f":"102F29", "a":"548439", "b":"8CA840", "m":"59432C", "t":"BCA581", "u":"706055",
            "w":"538EA6", "l":"EA9128"]
        for (key, value) in accents {
            let base = hex(value)
            colors[key] = night ? base.blended(withFraction: 0.34, of: hex("152345")) : base
        }
        colors["*"] = hex(night ? "FFFBC3" : "FFDE63")
        colors["+"] = hex(night ? "FFAA36" : "D88B1F")
        colors["T"] = hex(night ? "FDC374" : "DFCCA7")
        return colors
    }

    func artwork() -> [String] {
        var grid = Array(repeating: Array(repeating: Character("."), count: Self.columns), count: Self.rows)
        func stamp(_ x: Int, _ y: Int, _ rows: [String]) {
            for (j, row) in rows.enumerated() {
                for (i, ch) in row.enumerated() where ch != "." { grid[y+j][x+i] = ch }
            }
        }
        for x in 0..<Self.columns {
            let edge = min(x, Self.columns - 1 - x)
            let top = 41 - min(4, edge / 3) + (x * 7 % 3)
            for y in top..<Self.rows {
                let turf: Character = (x * 5 + y * 2) % 4 == 0 ? "a" : "g"
                grid[y][x] = y >= 42 ? "m" : (y == top ? "b" : turf)
            }
            if snow > 0 {
                let line = 42 - snow - min(2, edge / 3) + x / 3 % 2
                for y in line..<Self.rows { grid[y][x] = y < line + 2 ? "N" : "n" }
            }
        }
        let roof = PortalArtwork.snowRows.map(Array.init)
        let original = weather == .rain ? PortalArtwork.rainRows : PortalArtwork.rows
        let shingles: [Character: Character] = ["R":"r", "H":"h", "L":"h", "S":"s"]
        for (y, row) in original.enumerated() {
            for (x, ch) in row.enumerated() where ch != "." {
                var pixel = ch
                if theme == .christmas && (y < 10 || (y < 20 && x > y + 4)) { pixel = shingles[ch] ?? ch }
                if snow > 0 && y <= snow * 4 && (roof[y][x] == "N" || roof[y][x] == "n") {
                    pixel = roof[y][x]
                }
                grid[y][x + Self.side] = pixel
            }
        }
        if rain > 0 {
            for x in [4, 43] {
                for i in 0..<(rain * 4) {
                    grid[41][x+i] = i % 5 == 1 ? "C" : "w"
                    if i > 0 && i < rain * 4 - 1 { grid[40][x+i] = "w" }
                }
            }
        }
        for i in 0..<(2 * leaves) {
            stamp(36 + i * 4, 40 - i % 2, [".l+", "lmm"])
        }
        if theme == .christmas {
            for i in 0...12 {
                for side in [-1, 1] {
                    let x = 23 + i * side
                    let y = 9 + i
                    stamp(x - 1, y, ["ggg", "fgf"])
                    if i % 4 == 0 { stamp(x - 1, y, ["+*+", ".+."]) }
                }
            }
            stamp(1, 19, [".......*.......", ".....+***+.....", "......+*+......", ".......g.......",
                "......aga......", ".....agggg.....", "....ggg*ggg....", "...gg+gggfgf...", "....ffggffg....",
                "....agggg+g....", "...ag*gggggg...", "..gggggg*gggf..", ".gggg+ggggfgff.", "...ffgggffgg...",
                "...agg*gggggg..", "..aggggggg+ggf.", ".ggg+ggggggggg.", "ggggggg*gggfgff", ".ffffgggfffff..",
                "......KDK......", ".....KBBBK.....", ".....KDDDK....."])
            stamp(42, 30, [".++..++.", "..+**+..", "Khh**hhK", "Krr++rsK", "Krr++rsK", "Krr++rsK", "Krr++rsK", "KssssssK"])
            stamp(50, 34, [".+**+.", "Ka*aaK", "Kg+ggK", "Kg+gfK", "KffffK"])
            if snow > 1 {
                stamp(5, 25, ["..NNN..", ".NNnnN."])
                stamp(43, 32, ["NNN.NN"])
            }
            if snow > 2 {
                stamp(3, 30, [".NNN...NN.", "Nnn..NnnnN"])
                stamp(51, 35, ["NNNN"])
            }
            if night && snow > 0 {
                stamp(14, 40, ["....TTTTTTTTTTTT", "..TTTTTTTTTTTTTTTTT", "TTTTTTTTTTTTTTTTTTTT"])
            }
            stamp(16, 38, [".....TTTTTTu", "....uttttttu", "...uuuuuuuu", "..TTTTTTTTu", ".uttttttttu", "uuuuuuuuuu"])
        }
        return grid.map { String($0) }
    }
}
