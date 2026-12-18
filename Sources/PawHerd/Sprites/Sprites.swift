import AppKit

func hex(_ s: String) -> NSColor {
    var val: UInt32 = 0
    for b in s.utf8 {
        if b == 0x23 { continue } // '#'
        let nibble: UInt32
        switch b {
        case 0x30...0x39: nibble = UInt32(b - 0x30)
        case 0x41...0x46: nibble = UInt32(b - 0x41 + 10)
        case 0x61...0x66: nibble = UInt32(b - 0x61 + 10)
        default: continue
        }
        val = (val << 4) | nibble
    }
    return NSColor(
        srgbRed: CGFloat((val >> 16) & 0xFF) / 255,
        green: CGFloat((val >> 8) & 0xFF) / 255,
        blue: CGFloat(val & 0xFF) / 255,
        alpha: 1
    )
}

enum HungerState {
    case chubby, normal, skinny
}

struct SpriteVariant {
    let standing: [String]
    let withoutArms: [String]
    let resting: [String]?
    let mirrorsArtwork: Bool
    let width: Int
    let height: Int
    let eyeBackground: Character
    let limbFill: Character
    let armRow: Int
    private let standingPose: SpritePose
    private let restingPose: SpritePose?
    private let sittingPose: SpritePose
    private let motion: SpriteMotionArtwork
    let weatherInset: Int
    let weatherRows: (WeatherPose, Bool) -> [String]

    func climbPose(on surface: BorderSurface, forward: Bool, frame: Int) -> PetRig.ClimbPose? {
        motion.pose(on: surface, forward: forward, frame: frame)?.climb
    }

    init(_ body: SpriteBody, walking: [[String]] = [], resting: [String]? = nil,
         fixedFace: Bool = false, eyeBackground: Character = "B", pixelDensity: CGFloat = 1) {
        var frames = [body.standing] + walking
        if let resting { frames.append(resting) }
        width = frames.flatMap { $0 }.map(\.count).max() ?? 0
        height = frames.map(\.count).max() ?? 0
        let canvasWidth = width, canvasHeight = height
        self.standing = Self.padded(body.standing, width: canvasWidth, height: canvasHeight)
        self.resting = resting.map { Self.padded($0, width: canvasWidth, height: canvasHeight) }
        mirrorsArtwork = !fixedFace
        self.eyeBackground = eyeBackground
        self.limbFill = body.limbFill
        standingPose = SpritePose(self.standing, eyeBackground: eyeBackground)
        restingPose = self.resting.map { SpritePose($0, eyeBackground: eyeBackground) }
        let sat = Self.makeSitting(from: self.standing, footRows: body.footRows)
        sittingPose = SpritePose(sat, eyeBackground: eyeBackground)
        let paddedBody = Self.padded(body.withoutArms, width: canvasWidth, height: canvasHeight)
        self.withoutArms = paddedBody
        let standingHeight = Self.groundedRows(body.standing).count
        // The rows cut from the standing silhouette measure the hanging paw.
        let armHeight = zip(self.standing, paddedBody).filter { standing, torso in
            zip(standing, torso).contains { $0 != "." && $1 == "." }
        }.count
        let shoulder = body.armRow + canvasHeight - standingHeight
        self.armRow = shoulder
        let feet = body.footRows
        let fill = body.limbFill
        let density = max(1, Int(pixelDensity.rounded()))
        let reach = min(10 * density, max(6 * density, armHeight - density))
        weatherInset = reach + 3 * density
        weatherRows = { pose, closed in
            let rows = SpriteMotionArtwork.weather(body: paddedBody, pose: pose, shoulder: shoulder,
                reach: reach, footRows: feet, fill: fill, density: density)
            return closed ? SpritePose(rows, eyeBackground: eyeBackground).closed : rows
        }
        motion = SpriteMotionArtwork(body: paddedBody, armHeight: armHeight,
                                     armRow: shoulder,
                                     footRows: body.footRows,
                                     customWalk: walking.map { Self.padded($0, width: canvasWidth, height: canvasHeight) },
                                     mirrorsArtwork: !fixedFace, eyeBackground: eyeBackground,
                                     limbFill: body.limbFill, limbShadow: body.limbShadow,
                                     pixelDensity: pixelDensity)
    }

    init(rig: LayeredPetArtwork, width: Int, eyeBackground: Character, footRows: Int) {
        self.width = width
        height = rig.height
        mirrorsArtwork = true
        standing = SpriteMotionArtwork.scaleWidth(rig.rows(.idle), to: width)
        withoutArms = standing
        self.eyeBackground = eyeBackground
        self.limbFill = "B"
        self.armRow = max(1, rig.height / 2)
        resting = nil
        restingPose = nil
        standingPose = SpritePose(standing, eyeBackground: eyeBackground)
        sittingPose = SpritePose(Self.makeSitting(from: standing, footRows: footRows), eyeBackground: eyeBackground)
        weatherInset = 0
        weatherRows = { pose, closed in
            let rows = SpriteMotionArtwork.scaleWidth(rig.rows(.idle, weather: pose), to: width)
            return closed ? SpritePose(rows, eyeBackground: eyeBackground).closed : rows
        }
        motion = SpriteMotionArtwork(rig: rig, eyeBackground: eyeBackground, scaledWidth: width)
    }

    func rows(surface: BorderSurface = .floor, facing: CGFloat = 1, frame: Int? = nil,
              resting: Bool = false, sitting: Bool = false, eyesClosed: Bool = false) -> [String] {
        if let frame { return motion.rows(on: surface, forward: facing >= 0, frame: frame, eyesClosed: eyesClosed) }
        if surface != .floor { return motion.rows(on: surface, forward: facing >= 0, frame: 0, eyesClosed: eyesClosed) }
        let pose = sitting ? sittingPose : (resting ? restingPose ?? standingPose : standingPose)
        let rows = pose.rows(eyesClosed: eyesClosed)
        return facing < 0 && mirrorsArtwork ? rows.map { String($0.reversed()) } : rows
    }

    /// 全员通用的坐姿生成：收起站立双腿、躯干下沉贴地并把底部圆润封口。
    private static func makeSitting(from rows: [String], footRows: Int) -> [String] {
        let drop = max(2, min(footRows + 1, rows.count / 4))
        guard rows.count > drop + 2, let width = rows.first?.count else { return rows }
        let blank = String(repeating: ".", count: width)
        var body = Array(rows.dropLast(drop))
        if body.count >= 2 {
            let above = Array(body[body.count - 2])
            if let first = above.firstIndex(where: { $0 != "." }),
               let last = above.lastIndex(where: { $0 != "." }), last > first + 2 {
                var bottom = Array(repeating: Character("."), count: width)
                for col in (first + 1)...(last - 1) { bottom[col] = "K" }
                body[body.count - 1] = String(bottom)
            }
        }
        return Array(repeating: blank, count: drop) + body
    }

    var ceilingGripRow: Int { motion.ceilingGripRow }

    func heldRows(near surface: BorderSurface, frame: Int, eyesClosed: Bool = false) -> [String] {
        motion.heldRows(near: surface, frame: frame, eyesClosed: eyesClosed)
    }

    private static func groundedRows(_ rows: [String]) -> ArraySlice<String> {
        guard let baseline = rows.lastIndex(where: { $0.contains(where: { $0 != "." }) }) else {
            return rows[...]
        }
        return rows[...baseline]
    }

    private static func padded(_ rows: [String], width: Int, height: Int) -> [String] {
        // Keep the shared canvas size and align opaque feet to its baseline.
        let rows = groundedRows(rows)
        let blank = String(repeating: ".", count: width)
        return Array(repeating: blank, count: height - rows.count) + rows.map { row in
            let inset = (width - row.count) / 2
            return String(repeating: ".", count: inset) + row
                + String(repeating: ".", count: width - row.count - inset)
        }
    }
}

struct SpritePose {
    let open: [String]
    let closed: [String]

    let climb: PetRig.ClimbPose?

    init(_ rows: [String], eyeBackground: Character, climb: PetRig.ClimbPose? = nil) {
        self.climb = climb
        open = rows
        closed = Self.closingEyes(in: rows, background: eyeBackground)
    }

    func rows(eyesClosed: Bool) -> [String] { eyesClosed ? closed : open }

    static func eyeSplitColumn(_ eyeColumns: [Int], width: Int) -> Int {
        let columns = Set(eyeColumns).sorted()
        return zip(columns, columns.dropFirst())
            .filter { $1 - $0 > 1 }
            .max(by: { $0.1 - $0.0 < $1.1 - $1.0 })?.1 ?? width
    }

    private static func closingEyes(in rows: [String], background: Character) -> [String] {
        var grid = rows.map(Array.init)
        guard let width = grid.first?.count, width >= 5 else { return rows }
        var eyePixels: [(row: Int, column: Int)] = []
        for (row, cells) in grid.enumerated() {
            for (column, cell) in cells.enumerated() where cell == "E" {
                grid[row][column] = background
                eyePixels.append((row, column))
            }
        }
        // 闭眼时同步擦除紧邻眼睛的 1px 白色高光，避免残留白点
        for (er, ec) in eyePixels {
            for dr in -1...1 {
                for dc in -1...1 {
                    let nr = er + dr
                    let nc = ec + dc
                    if (0..<grid.count).contains(nr), (0..<width).contains(nc), grid[nr][nc] == "W" {
                        grid[nr][nc] = background
                    }
                }
            }
        }
        let splitColumn = eyeSplitColumn(eyePixels.map(\.column), width: width)
        let eyes = [eyePixels.filter { $0.column < splitColumn }, eyePixels.filter { $0.column >= splitColumn }]
        for eye in eyes {
            guard let left = eye.map(\.column).min(), let right = eye.map(\.column).max(),
                  let bottom = eye.map(\.row).max(), bottom > 0 else { continue }
            let span = max(3, min(5, right - left + 2))
            let start = max(0, min(width - span, (left + right - span + 1) / 2))
            for column in start..<(start + span) where ![".", "K", "m"].contains(grid[bottom][column]) {
                grid[bottom][column] = "E"
            }
            let corner = left < width / 2 ? start + span - 1 : start
            if ![".", "K", "m"].contains(grid[bottom - 1][corner]) {
                grid[bottom - 1][corner] = "E"
            }
        }
        return grid.map { String($0) }
    }
}

/// Native pixel art shared across desktop, window climbing, and the nest.
struct Sprite {
    let normal: SpriteVariant
    let chubby: SpriteVariant
    let skinny: SpriteVariant
    let palette: [Character: NSColor]
    let dimmedCursorColor: NSColor?
    let pixelDensity: CGFloat

    init(normal: SpriteVariant, chubby: SpriteVariant, skinny: SpriteVariant,
         palette: [Character: String], dimmedCursor: String? = nil, pixelDensity: CGFloat = 1) {
        self.normal = normal
        self.chubby = chubby
        self.skinny = skinny
        self.pixelDensity = max(1, pixelDensity)
        var colors = palette.mapValues(hex)
        if colors["E"] == nil { colors["E"] = .white }
        if colors["m"] == nil { colors["m"] = .white }
        self.palette = colors
        dimmedCursorColor = dimmedCursor.map(hex)
    }

    init(rig: LayeredPetArtwork, palette: [Character: String], eyeBackground: Character, footRows: Int) {
        let base = SpriteVariant(rig: rig, width: rig.width, eyeBackground: eyeBackground, footRows: footRows)
        let lean = SpriteVariant(rig: rig, width: Int(Double(rig.width) * 0.88),
                                 eyeBackground: eyeBackground, footRows: footRows)
        self.init(normal: base, chubby: base, skinny: lean, palette: palette, pixelDensity: CGFloat(rig.density))
    }

    init(_ body: SpriteBody, palette: [Character: String], dimmedCursor: String? = nil,
         fixedFace: Bool = false, eyeBackground: Character = "B", pixelDensity: CGFloat = 1) {
        // normal 与 chubby 共享未裁切的原图网格，避免最近邻拉伸挤碎 1px 描边
        let baseVariant = SpriteVariant(body, fixedFace: fixedFace, eyeBackground: eyeBackground,
                                        pixelDensity: pixelDensity)
        self.init(normal: baseVariant,
                  chubby: baseVariant,
                  skinny: SpriteVariant(body.resized(width: 0.88, height: 1, eyeBackground: eyeBackground),
                                        fixedFace: fixedFace, eyeBackground: eyeBackground,
                                        pixelDensity: pixelDensity),
                  palette: palette, dimmedCursor: dimmedCursor, pixelDensity: pixelDensity)
    }

    func variant(_ hunger: HungerState) -> SpriteVariant {
        switch hunger {
        case .normal: return normal
        case .chubby: return chubby
        case .skinny: return skinny
        }
    }

}

enum Sprites {
    static let claude = Sprite(
        SpriteBody(standing: SpriteArtwork.claude, withoutArms: SpriteArtwork.claudeWithoutArms,
                   armRow: SpriteArtwork.claudeArmRow, footRows: 4),
        palette: [
            "K": "522214", "D": "AE4B2C", "S": "AE4B2C", "B": "D96C43", "L": "EB8A5E",
            "F": "F5C096", "P": "E78D7E", "W": "FFFDF2", "Y": "FCD869",
            "E": "3B170D", "m": "3B170D"
        ],
        fixedFace: true,
        eyeBackground: "F"
    )

    static let cursor = Sprite(
        SpriteBody(standing: SpriteArtwork.cursor, withoutArms: SpriteArtwork.cursorWithoutArms,
                   armRow: SpriteArtwork.cursorArmRow, footRows: 4,
                   limbFill: "B", limbShadow: "D"),
        palette: [
            "K": "15171F", "D": "21242E", "S": "21242E", "B": "303440", "L": "4E5568",
            "G": "7C8496", "C": "B8C0CE", "H": "DCE1EB", "W": "FFFDF8",
            "P": "F27D93", "E": "FFFBE8", "m": "FFFBE8"
        ],
        eyeBackground: "B"
    )

    private static let buddyBody = SpriteBody(
        standing: SpriteArtwork.buddy, withoutArms: SpriteArtwork.buddyWithoutArms,
        armRow: SpriteArtwork.buddyArmRow, footRows: 4,
        limbFill: "W", limbShadow: "H"
    )
    static let workbuddy = Sprite(buddyBody, palette: [
        "K": "395957", "D": "257E55", "S": "257E55", "B": "38A874", "L": "5BC490",
        "P": "F2BBB5", "W": "FAFCFF", "G": "BECACC", "H": "E2E9EB",
        "A": "85919F", "E": "143326", "m": "FFFFFF"
    ])

    static let trae = Sprite(
        SpriteBody(standing: SpriteArtwork.trae, withoutArms: SpriteArtwork.traeWithoutArms,
                   armRow: SpriteArtwork.traeArmRow, footRows: 4),
        palette: [
            "K": "08090C", "D": "121418", "S": "121418", "B": "1D2026", "L": "343842",
            "G": "2A8E50", "F": "52E588", "W": "DBFFE8",
            "E": "DBFFE8", "m": "52E588"
        ]
    )

    static let codex = Sprite(
        SpriteBody(standing: SpriteArtwork.codex, withoutArms: SpriteArtwork.codexWithoutArms,
                   armRow: SpriteArtwork.codexArmRow, footRows: 4,
                   limbFill: "M", limbShadow: "V"),
        palette: [
            "K": "1D1D48", "D": "26265F", "S": "624CC2", "T": "3658ED", "B": "4F62F2",
            "M": "7A6DF0", "V": "987EEF", "L": "B494F6", "W": "F7FBFF",
            "C": "CFE6FB", "A": "9CC2EE", "H": "728CB1", "_": "F7FBFF",
            "E": "F7FBFF", "m": "F7FBFF"
        ],
        dimmedCursor: "9DB2F2",
        fixedFace: true,
        eyeBackground: "T"
    )

    // CodeBuddy shares the snow-white cat-ear onesie with its blue-violet palette.
    static let codebuddy = Sprite(buddyBody, palette: [
        "K": "485278", "D": "443AC2", "S": "443AC2", "B": "5E54F0", "L": "7E76F7",
        "P": "DFBBE8", "W": "FAFCFF", "G": "BAC5DE", "H": "E1E7F4",
        "A": "85919F", "E": "1E1B4B", "m": "FFFFFF"
    ])

    private static let antBody = SpriteBody(
        standing: SpriteArtwork.antigravity, withoutArms: SpriteArtwork.antigravityWithoutArms,
        armRow: SpriteArtwork.antigravityArmRow, footRows: 4,
        limbFill: "B", limbShadow: "D"
    )
    private static let antNormalVariant = SpriteVariant(antBody, resting: SpriteArtwork.antIdleShort, eyeBackground: "W")
    static let antigravity = Sprite(
        normal: antNormalVariant,
        chubby: antNormalVariant,
        skinny: SpriteVariant(antBody.resized(width: 0.88, height: 1.0, eyeBackground: "W"), eyeBackground: "W"),
        palette: [
            "K": "1E2436", "W": "FFFDF8", "L": "D6DFED",
            "B": "4DA6F5", "C": "7AC4FF", "D": "2878CC",
            "R": "F25C54", "O": "F59342", "Y": "F7C948", "T": "4AC0C8",
            "S": "7DE8FF", "P": "F598AC",
            "E": "162033", "m": "162033"
        ]
    )

    static let heart = [".X.X.", "XXXXX", "XXXXX", ".XXX.", "..X.."]
    static let exclamation = ["XXX", "XXX", "XXX", ".X.", "...", ".X."]
    static let anger = [
        ".X...X.",
        "..X.X..",
        ".XX.XX.",
        ".......",
        ".XX.XX.",
        "..X.X..",
        ".X...X.",
    ]
    static let star = ["..X..", ".XXX.", "XXXXX", ".XXX.", "..X.."]
    static let sweat = ["..X..", ".XXX.", "XXWXX", "XXXXX", ".XXX."]
    static let snowball = [
        "..KKK..",
        ".KCCCK.",
        "KCCWWCK",
        "KCWWWWK",
        "KCCWWCK",
        ".KCCCK.",
        "..KKK..",
    ]
    static let snowflake = [
        "..C..",
        ".CWC.",
        "CWCWC",
        ".CWC.",
        "..C..",
    ]
    static let snowTrail = [
        ".C.",
        "CWC",
        ".C.",
    ]
    static let snowImpact = [
        "...C.C...",
        "..CW.CW..",
        ".CW...WC.",
        "C...W...C",
        ".C.WWW.C.",
        "C...W...C",
        ".CW...WC.",
        "..CW.CW..",
        "...C.C...",
    ]
    static let zzz = ["XXXXX", "...X.", "..X..", ".X...", "XXXXX"]
    static let crown = ["Y.Y.Y", "YYYYY"]
    static let encounterAlert = [
        "..KKKKKK..",
        ".KLLLLLLK.",
        "KLYYKKYYLK",
        "KYYYKKYYYK",
        "KYYYKKYYYK",
        "KSSYKKYSSK",
        "KSSSSSSSSK",
        "KSSSKKSSSK",
        ".KSSSSSSK.",
        "..KKKKKK..",
    ]
    static let encounterAlertPalette: [Character: NSColor] = [
        "K": hex("3B1E0D"),
        "L": hex("FFF4B8"),
        "Y": hex("FCD34D"),
        "S": hex("E59E22"),
    ]
    static let achievementAlert = [
        ".KK....KK.",
        "KRRK..KRRK",
        "KRDKKKKDRK",
        ".KLLLLLLK.",
        "KLYYWWYYLK",
        "KYYWWWWYYK",
        "KYYWYYWYYK",
        "KSSYYYYSSK",
        ".KSSSSSSK.",
        "..KKKKKK..",
    ]
    static let achievementAlertPalette: [Character: NSColor] = [
        "K": hex("32221D"),
        "R": hex("E05252"),
        "D": hex("A83232"),
        "L": hex("FFF3B0"),
        "Y": hex("F5B82E"),
        "S": hex("C98218"),
        "W": hex("FFFDF2"),
    ]
}
