import AppKit

/// Slingshot palettes for Winter Holiday and Forest Cabin respectively.
enum SlingshotTheme: Int, CaseIterable {
    case snow
    case sunny
}

/// Enemy & supply archetypes in Slingshot Defense.
enum SlingshotMonsterKind: Int, CaseIterable {
    case grunt     // 捣蛋雪团 / 纸团怪 (1 HP, hop walk)
    case bucket    // 铁桶盾牌怪 / 纸箱怪 (3 HP: 2 armor + 1 body)
    case balloon   // 气球偷渡怪 (1 HP, high-altitude float → pop & fall crush)
    case runner    // 偷食飞毛腿 (1 HP, fast lean sprint + window-top parachute glide)
    case supply    // 热可可补给气球 (bonus heal / rapid-fire frenzy)
}

/// Discrete key-animation poses for Slingshot Defense monsters.
enum SlingshotMonsterAnimState: Equatable {
    case walk(frame: Int)      // 0 or 1
    case cracked(frame: Int)   // bucket with 1 armor left
    case exposed(frame: Int)   // bucket with armor knocked off
    case glide(frame: Int)     // runner descending from window top
    case fall(frame: Int)      // balloon popped & plummeting
    case knockout              // compact rolled/tumbled spin-out
}

/// Body-type mid-air special ability categories.
enum SlingshotSpecialKind: Int, CaseIterable {
    case skinnyDash   // Horizontal high-speed pierce (up to 3 enemies)
    case normalSplit  // 3-way split (+2 mini projectiles at ±18°)
    case chubbySlam   // Vertical meteor slam + 110pt armor-shattering shockwave
}

/// Pixel-art sprites, dual Snow/Sunny palettes, and dynamic canvas drawers for Slingshot Defense (弹弓守卫).
enum SlingshotDefenseArtwork {
    static let spritePixel: CGFloat = 2.4

    // MARK: - 1. Cabin Roof Y-Slingshot (16×22)

    /// Upright resting wooden Y-slingshot mounted on cabin roof.
    static let slingshotRestRows: [String] = [
        "..KKKK....KKKK..",
        ".KRRRRK..KRRRRK.",
        ".KRLRRK..KRLRRK.",
        ".KRRRRK..KRRRRK.",
        "..KWWK....KWWK..",
        "..KLWK....KLWK..",
        "..KWDK....KWDK..",
        "...KWWK..KWWK...",
        "...KLWK..KLWK...",
        "....KWWKKWWK....",
        "....KLWWWWLK....",
        ".....KWWWDK.....",
        ".....KLWWDK.....",
        ".....KWWWDK.....",
        ".....KLWWDK.....",
        ".....KWWWDK.....",
        "....KKMMMMKK....",
        "...KMHMMMMDMK...",
        "...KMMMMMMMMK...",
        "..KKKKKKKKKKKK..",
        "................",
        "................",
    ]

    /// Slingshot bent slightly backward when aiming right (pulled left).
    static let slingshotBentLeftRows: [String] = [
        ".KKKK....KKKK...",
        "KRRRRK..KRRRRK..",
        "KRLRRK..KRLRRK..",
        "KRRRRK..KRRRRK..",
        ".KWWK....KWWK...",
        ".KLWK....KLWK...",
        "..KWDK....KWDK..",
        "..KWWK...KWWK...",
        "...KLWK..KLWK...",
        "....KWWKKWWK....",
        "....KLWWWWLK....",
        ".....KWWWDK.....",
        ".....KLWWDK.....",
        ".....KWWWDK.....",
        ".....KLWWDK.....",
        ".....KWWWDK.....",
        "....KKMMMMKK....",
        "...KMHMMMMDMK...",
        "...KMMMMMMMMK...",
        "..KKKKKKKKKKKK..",
        "................",
        "................",
    ]

    /// Slingshot bent slightly backward when aiming left (pulled right).
    static let slingshotBentRightRows: [String] = [
        "...KKKK....KKKK.",
        "..KRRRRK..KRRRRK",
        "..KRLRRK..KRLRRK",
        "..KRRRRK..KRRRRK",
        "...KWWK....KWWK.",
        "...KLWK....KLWK.",
        "..KWDK....KWDK..",
        "...KWWK...KWWK..",
        "...KLWK..KLWK...",
        "....KWWKKWWK....",
        "....KLWWWWLK....",
        ".....KWWWDK.....",
        ".....KLWWDK.....",
        ".....KWWWDK.....",
        ".....KLWWDK.....",
        ".....KWWWDK.....",
        "....KKMMMMKK....",
        "...KMHMMMMDMK...",
        "...KMMMMMMMMK...",
        "..KKKKKKKKKKKK..",
        "................",
        "................",
    ]

    static let slingshotPalette: [Character: NSColor] = [
        "K": hex("2A1810"), // Dark timber outline
        "W": hex("9A6238"), // Warm wood midtone
        "L": hex("C68B59"), // Wood highlight
        "D": hex("6B3E1E"), // Wood shadow
        "R": hex("DC2626"), // Crimson grip wrap
        "M": hex("64748B"), // Iron mount bracket
        "H": hex("CBD5E1"), // Iron specular
    ]

    /// Fork tip anchors in pixel coordinates (origin top-left of 16×22 grid) for elastic bands.
    static func slingshotForkAnchors(pullDirectionX: CGFloat) -> (left: CGPoint, right: CGPoint) {
        if pullDirectionX < -0.25 {
            return (CGPoint(x: 3.0, y: 2.5), CGPoint(x: 11.0, y: 2.5))
        } else if pullDirectionX > 0.25 {
            return (CGPoint(x: 5.0, y: 2.5), CGPoint(x: 13.0, y: 2.5))
        }
        return (CGPoint(x: 4.0, y: 2.5), CGPoint(x: 12.0, y: 2.5))
    }

    static func slingshotRows(pullDirectionX: CGFloat) -> [String] {
        if pullDirectionX < -0.25 { return slingshotBentLeftRows }
        if pullDirectionX > 0.25 { return slingshotBentRightRows }
        return slingshotRestRows
    }

    // MARK: - 2. Monster 1: Grunt — 捣蛋雪团 / 纸团怪 (16×16)

    /// Hop frame 0: low squash, cheeky mischievous glare.
    static let gruntHop0Rows: [String] = [
        "................",
        "................",
        "....KKKKKKKK....",
        "..KKHHWWWWWWKK..",
        ".KHWWWWWWWWWWWK.",
        ".KWWWWWWWWWWWDK.",
        "KWWKWWWWWWKWWDDK",
        "KWWWEWWWWWEWWDDK",
        "KWWWWWAAWWWWDDDK",
        "KWWAAAAAAAAWDDDK",
        "KWWAAWKKWAAWDDDK",
        ".KWWWAAAAWWWDDK.",
        ".KKDDDDDDDDDDKK.",
        "..KDDK....KDDK..",
        "..KKKK....KKKK..",
        "................",
    ]

    /// Hop frame 1: stretched mid-air bounce, nubby feet dangling.
    static let gruntHop1Rows: [String] = [
        ".....KKKKKK.....",
        "...KKHHWWWWKK...",
        "..KHWWWWWWWWWK..",
        ".KWWWWWWWWWWWDK.",
        ".KWWKWWWWWWKWDK.",
        ".KWWWEWWWWWEWDK.",
        ".KWWWWWWWWWWDDK.",
        ".KWWAAAAAAAAWDK.",
        ".KWWAAWKKWAAWDK.",
        ".KWWWAAAAWWWDDK.",
        "..KWWDDDDDDWDK..",
        "..KKDDDDDDDDKK..",
        "...KDDK..KDDK...",
        "...KKKK..KKKK...",
        "................",
        "................",
    ]

    /// Knockout tumble ball (14×14) for spin-out off-screen.
    static let gruntKnockoutRows: [String] = [
        "....KKKKKK....",
        "..KKHHWWWWKK..",
        ".KHWWWWWWWWWK.",
        ".KWWKWWWWKWWK.",
        "KWWWKWWWKWWWDK",
        "KWWKWWWWWKWWWK",
        "KWWWWWKKWWWWWK",
        "KWWAAAAAAAAWDK",
        "KWWWDDDDDDWWWK",
        ".KWWDDDDDDWDK.",
        ".KDDDDDDDDDDK.",
        "..KKDDDDDDKK..",
        "....KKKKKK....",
        "..............",
    ]

    // MARK: - 3. Monster 2: Bucket — 铁桶盾牌怪 / 纸箱怪 (20×22)

    /// Armored stomp frame 0 (left foot planted).
    static let bucketArmored0Rows: [String] = [
        "....KKKKKKKKKKKK....",
        "...KBBBBBBBBBBBBK...",
        "...KBHHBBBBBBBDBK...",
        "..KBBBBBBBBBBBBDBK..",
        "..KBRRRRRRRRRRRRBK..",
        "..KBBBBBBBBBBBBDBK..",
        "..KBHHBBBBBBBBDBBK..",
        "..KBBBBBBBBBBBDBBK..",
        "..KBBKKKKKKKKKKBBK..",
        "..KBBKWWEWWWEWKBBK..",
        "..KBBBBBBBBBBBBBBK..",
        "..KKKKKKKKKKKKKKKK..",
        "...KWWWWWWWWWWWWK...",
        "..KWWAAAAAAAAAAWWK..",
        "..KWWAAWWWWWWAAWWK..",
        "..KWWWWDDDDDDWWWWK..",
        "...KWWDDDDDDDDWWK...",
        "...KKDDDDDDDDDDKK...",
        "...KDDDK....KDDDK...",
        "...KDDDK.....KKKK...",
        "...KKKKK............",
        "....................",
    ]

    /// Armored stomp frame 1 (right foot stomping).
    static let bucketArmored1Rows: [String] = [
        "....................",
        "....KKKKKKKKKKKK....",
        "...KBBBBBBBBBBBBK...",
        "...KBHHBBBBBBBDBK...",
        "..KBBBBBBBBBBBBDBK..",
        "..KBRRRRRRRRRRRRBK..",
        "..KBBBBBBBBBBBBDBK..",
        "..KBHHBBBBBBBBDBBK..",
        "..KBBBBBBBBBBBDBBK..",
        "..KBBKKKKKKKKKKBBK..",
        "..KBBKWWEWWWEWKBBK..",
        "..KBBBBBBBBBBBBBBK..",
        "..KKKKKKKKKKKKKKKK..",
        "...KWWWWWWWWWWWWK...",
        "..KWWAAAAAAAAAAWWK..",
        "..KWWAAWWWWWWAAWWK..",
        "..KWWWWDDDDDDWWWWK..",
        "...KWWDDDDDDDDWWK...",
        "...KKDDDDDDDDDDKK...",
        "....KKKK....KDDDK...",
        "............KDDDK...",
        "............KKKKK...",
    ]

    /// Cracked armor frame 0 (1 armor HP left: jagged crack + sweat drop).
    static let bucketCracked0Rows: [String] = [
        ".....KKKKKKKKKKKK...",
        "....KBBBBBBBBBBBBK..",
        "....KBHHBBKBBBBDBK..",
        "...KBBBBBBKBBBBDBK..",
        "...KBRRRRKKRRRRRBK..",
        "...KBBBBKBBBBBBDBK..",
        "...KBHHBBKBBBBDBBK..",
        ".SKBBBBBBKBBBBDBBK..",
        "KSSKBBKKKKKKKKKKBK..",
        ".SKKBBKWWEWWWEWKBK..",
        "...KBBBBBBBBBBBBBK..",
        "..KKKKKKKKKKKKKKKK..",
        "...KWWWWWWWWWWWWK...",
        "..KWWAAAAAAAAAAWWK..",
        "..KWWAAWWWWWWAAWWK..",
        "..KWWWWDDDDDDWWWWK..",
        "...KWWDDDDDDDDWWK...",
        "...KKDDDDDDDDDDKK...",
        "...KDDDK....KDDDK...",
        "...KDDDK.....KKKK...",
        "...KKKKK............",
        "....................",
    ]

    /// Cracked armor frame 1 (tilted & rattling).
    static let bucketCracked1Rows: [String] = [
        "....................",
        "...KKKKKKKKKKKK.....",
        "..KBBBBBBBBBBBBK....",
        "..KBHHBBKBBBBDBK....",
        ".KBBBBBBKBBBBDBK....",
        ".KBRRRRKKRRRRRBK.S..",
        ".KBBBBKBBBBBBDBKKSS.",
        ".KBHHBBKBBBBDBBK.S..",
        ".KBBBBBBKBBBBDBK....",
        ".KBBKKKKKKKKKKBK....",
        ".KBBKWWEWWWEWKBK....",
        "..KBBBBBBBBBBBBBK...",
        "..KKKKKKKKKKKKKKKK..",
        "...KWWWWWWWWWWWWK...",
        "..KWWAAAAAAAAAAWWK..",
        "..KWWAAWWWWWWAAWWK..",
        "..KWWWWDDDDDDWWWWK..",
        "...KWWDDDDDDDDWWK...",
        "...KKDDDDDDDDDDKK...",
        "....KKKK....KDDDK...",
        "............KDDDK...",
        "............KKKKK...",
    ]

    /// Exposed panic frame 0 (bucket knocked off! Wide O_O eyes + sweat + flailing).
    static let bucketExposed0Rows: [String] = [
        "....................",
        "....................",
        "....................",
        "....................",
        "....................",
        "......KKKKKKKK......",
        "....KKHHWWWWWWKK....",
        "...KHWWWWWWWWWWWK...",
        ".SKWWWWWWWWWWWWWDK..",
        "KSSKWWKKWWWWKKWWDK..",
        ".SKWWKWWKWWKWWKWDDK.",
        "..KWWKWEKWWKWEKWDDK.",
        ".KKWWKKKKWWKKKKWDDKK",
        "KWWKWWWWKKKKWWWWKWWK",
        ".KKWWAAWWKKWWAAWWKK.",
        "..KWWAAAAAAAAAAWWK..",
        "...KWWDDDDDDDDWWK...",
        "...KKDDDDDDDDDDKK...",
        "...KDDDK....KDDDK...",
        "...KKKKK....KKKKK...",
        "....................",
        "....................",
    ]

    /// Exposed panic frame 1 (arms raised in panic).
    static let bucketExposed1Rows: [String] = [
        "....................",
        "....................",
        "....................",
        "....................",
        "......KKKKKKKK......",
        "....KKHHWWWWWWKK....",
        "...KHWWWWWWWWWWWK...",
        "..KWWWWWWWWWWWWWDK..",
        ".KKWWKKWWWWWWKKWDKK.",
        "KWWKWKWWKWWKWWKWKWWK",
        ".KKWWKWEKWWKWEKWWKK.",
        "..KWWKKKKWWKKKKWDDK.",
        "..KWWWWWWKKWWWWDDDK.",
        "..KWWAAWWKKWWAAWDDK.",
        "..KWWAAAAAAAAAAWDDK.",
        "...KWWDDDDDDDDWWK...",
        "...KKDDDDDDDDDDKK...",
        "....KDDK....KDDK....",
        "....KKKK....KKKK....",
        "....................",
        "....................",
        "....................",
    ]

    /// Detached flying bucket / cardboard helmet debris (14×12) — rotates via `PetPinballArtwork.rotate90`.
    static let bucketDebrisRows: [String] = [
        "..KKKKKKKKKK..",
        ".KBBBBBBBBBBK.",
        ".KBHHBBKBBBDBK",
        "KBBBBBBKBBBBBK",
        "KBRRRRKKRRRRBK",
        "KBBBBKBBBBBBBK",
        "KBHHBBKBBBBDBK",
        "KBBBBBBKBBBBBK",
        "KBBBBBBBBBBBBK",
        "KKKKKKKKKKKKKK",
        "..............",
        "..............",
    ]

    // MARK: - 4. Monster 3: Balloon — 气球偷渡怪 (18×24)

    /// High-altitude sway frame 0 (leaning left).
    static let balloonSway0Rows: [String] = [
        ".....KKKKKKKK.....",
        "...KKRRRRRRRRKK...",
        "..KRRHHRRRRRRRDK..",
        ".KRRHHHRRRRRRRDDK.",
        ".KRRHHRRRRRRRRDDK.",
        ".KRRRRRRRRRRRRDDK.",
        ".KRRRRRRRRRRRRDDK.",
        "..KRRRRRRRRRRDDK..",
        "...KRRRRRRRRDDK...",
        "....KKRRRRDDKK....",
        "......KRRRRK......",
        ".......KKKK.......",
        "........K.........",
        ".......K..........",
        ".....KKKKKK.......",
        "...KKHHWWWWKK.....",
        "..KHWWWWWWWWWK....",
        "..KWWWEWWWEWWK....",
        "..KWWWAAAWWWDK....",
        "..KWWDDDDDDWDK....",
        "...KKDDDDDDKK.....",
        "....KDK..KDK......",
        "....KKK..KKK......",
        "..................",
    ]

    /// High-altitude sway frame 1 (leaning right).
    static let balloonSway1Rows: [String] = [
        ".....KKKKKKKK.....",
        "...KKRRRRRRRRKK...",
        "..KRRHHRRRRRRRDK..",
        ".KRRHHHRRRRRRRDDK.",
        ".KRRHHRRRRRRRRDDK.",
        ".KRRRRRRRRRRRRDDK.",
        ".KRRRRRRRRRRRRDDK.",
        "..KRRRRRRRRRRDDK..",
        "...KRRRRRRRRDDK...",
        "....KKRRRRDDKK....",
        "......KRRRRK......",
        ".......KKKK.......",
        "........K.........",
        ".........K........",
        ".......KKKKKK.....",
        ".....KKHHWWWWKK...",
        "....KHWWWWWWWWWK..",
        "....KWWWEWWWEWWK..",
        "....KWWWAAAWWWDK..",
        "....KWWDDDDDDWDK..",
        ".....KKDDDDDDKK...",
        "......KDK..KDK....",
        "......KKK..KKK....",
        "..................",
    ]

    /// Popped & plummeting frame 0 (arms flailing up, wide O_O eyes, 16×16).
    static let balloonFall0Rows: [String] = [
        "................",
        ".KK..........KK.",
        "KWWK.KKKKKK.KWWK",
        ".KWKKHHWWWWKKWK.",
        "..KWWWWWWWWWWK..",
        "..KWKKWWWWKKWK..",
        "..KWKWEWWKWEWK..",
        "..KWKKWWWWKKWK..",
        "..KWWWWKKWWWWK..",
        "..KWWAAKKAAWDK..",
        "...KWWDDDDWDK...",
        "...KKDDDDDDKK...",
        "....KDK..KDK....",
        "....KKK..KKK....",
        "................",
        "................",
    ]

    /// Popped & plummeting frame 1 (arms flailing down).
    static let balloonFall1Rows: [String] = [
        "................",
        "................",
        ".....KKKKKK.....",
        "...KKHHWWWWKK...",
        "..KHWWWWWWWWWK..",
        "..KWKKWWWWKKWK..",
        "..KWKWEWWKWEWK..",
        ".KKWKKWWWWKKWKK.",
        "KWWKWWWKKWWWKWWK",
        ".KKWWAAKKAAWDKK.",
        "...KWWDDDDWDK...",
        "...KKDDDDDDKK...",
        "...KDK....KDK...",
        "...KKK....KKK...",
        "................",
        "................",
    ]

    /// Crisp 8-point pixel pop burst when balloon bursts (16×16).
    static let balloonPopRingRows: [String] = [
        ".......KK.......",
        "..KK..KYYK..KK..",
        ".KYYK.KWWK.KYYK.",
        "..KWWK.KK.KWWK..",
        "...KK......KK...",
        ".....KRRRRK.....",
        ".KK.KRR..RRK.KK.",
        "KYYKRW....WRKYYK",
        "KWWKRW....WRKWWK",
        ".KK.KRR..RRK.KK.",
        ".....KRRRRK.....",
        "...KK......KK...",
        "..KWWK.KK.KWWK..",
        ".KYYK.KWWK.KYYK.",
        "..KK..KYYK..KK..",
        ".......KK.......",
    ]

    // MARK: - 5. Monster 4: Runner — 偷食飞毛腿 (16×16)

    /// Fast forward-leaning sprint frame 0 (facing left by default; flip horizontally for right).
    static let runnerSprint0Rows: [String] = [
        "................",
        "................",
        "................",
        "...KKKKKK.......",
        ".KKHHWWWWKK.....",
        "KHWWWWWWWWWK.KK.",
        "KWWEWWWEWWWKAAAK",
        "KWWWWWWWWWWKAAKK",
        "KWWAAAAAAAAKAK..",
        ".KWWDDDDDDWWK...",
        "..KKDDDDDDKK....",
        ".KDDK....KDDK...",
        "KDDK......KDDK..",
        "KKK........KKK..",
        "................",
        "................",
    ]

    /// Fast forward-leaning sprint frame 1 (stride tucked).
    static let runnerSprint1Rows: [String] = [
        "................",
        "................",
        "...KKKKKK.......",
        ".KKHHWWWWKK.....",
        "KHWWWWWWWWWK..KK",
        "KWWEWWWEWWWKAAAK",
        "KWWWWWWWWWWKAKK.",
        "KWWAAAAAAAAKK...",
        ".KWWDDDDDDWWK...",
        "..KKDDDDDDKK....",
        "....KDDKKDDK....",
        "....KDDKKDDK....",
        "....KKK..KKK....",
        "................",
        "................",
        "................",
    ]

    /// Window-top parachute glide frame 0 (18×20).
    static let runnerGlide0Rows: [String] = [
        "....KKKKKKKKKK....",
        "..KKAAWWAAWWAAKK..",
        ".KAAWWWWAAWWWWAAK.",
        "KAAWWAAWWWWAAWWAAK",
        "KAAWWAAWWWWAAWWAAK",
        "KKKKKKKKKKKKKKKKKK",
        "..K.....KK.....K..",
        "...K....KK....K...",
        "....K...KK...K....",
        ".....K.KKKK.K.....",
        "....KKHHWWWWKK....",
        "...KHWWWWWWWWWK...",
        "...KWWEWWWEWWWK...",
        "...KWWAAAAAAWDK...",
        "...KWWDDDDDDWDK...",
        "....KKDDDDDDKK....",
        ".....KDK..KDK.....",
        ".....KKK..KKK.....",
        "..................",
        "..................",
    ]

    /// Window-top parachute glide frame 1 (slight sway right).
    static let runnerGlide1Rows: [String] = [
        "....KKKKKKKKKK....",
        "..KKWWAAWWAAWWKK..",
        ".KWWAAAAWWAAAAWWK.",
        "KWWAAWWAAAAWWAAWWK",
        "KWWAAWWAAAAWWAAWWK",
        "KKKKKKKKKKKKKKKKKK",
        "..K.....KK.....K..",
        "...K.....K....K...",
        ".....K...K...K....",
        "......KKKKKK......",
        ".....KKHHWWWWKK...",
        "....KHWWWWWWWWWK..",
        "....KWWEWWWEWWWK..",
        "....KWWAAAAAAWDK..",
        "....KWWDDDDDDWDK..",
        ".....KKDDDDDDKK...",
        "......KDK..KDK....",
        "......KKK..KKK....",
        "..................",
        "..................",
    ]

    // MARK: - 6. Supply Balloon — 热可可补给气球 (18×22)

    static let supplyBob0Rows: [String] = [
        ".....KKKKKKKK.....",
        "...KKRRYYYYRRKK...",
        "..KRRHYYYYYYRRDK..",
        ".KRRHYYWWWWYYRDDK.",
        ".KRRHYYYYYYYYRDDK.",
        ".KRRRYYYYYYYYRDDK.",
        ".KRRRYYYYYYYYRDDK.",
        "..KRRYYYYYYYYDDK..",
        "...KRRYYYYYYDDK...",
        "....KKRYYYYDKK....",
        "......KRRRRK......",
        ".......KKKK.......",
        "......K....K......",
        ".....K......K.....",
        "....KKKKKKKKKK....",
        "...KCCWWWWWWCCK...",
        "...KCCYYYYYYCCK...",
        "...KCCCCCCCCCCKK..",
        "...KCCDDDDDDCCKCK.",
        "...KCCDDDDDDCCKK..",
        "....KKKKKKKKKK....",
        "..................",
    ]

    static let supplyBob1Rows: [String] = [
        "..................",
        ".....KKKKKKKK.....",
        "...KKRRYYYYRRKK...",
        "..KRRHYYYYYYRRDK..",
        ".KRRHYYWWWWYYRDDK.",
        ".KRRHYYYYYYYYRDDK.",
        ".KRRRYYYYYYYYRDDK.",
        ".KRRRYYYYYYYYRDDK.",
        "..KRRYYYYYYYYDDK..",
        "...KRRYYYYYYDDK...",
        "....KKRYYYYDKK....",
        "......KRRRRK......",
        ".......KKKK.......",
        "......K....K......",
        ".....K......K.....",
        "....KKKKKKKKKK....",
        "...KCCWWWWWWCCK...",
        "...KCCYYYYYYCCK...",
        "...KCCCCCCCCCCKK..",
        "...KCCDDDDDDCCKCK.",
        "...KCCDDDDDDCCKK..",
        "....KKKKKKKKKK....",
    ]

    // MARK: - 7. VFX & HUD Pixel Props

    /// 3-frame launch puff cloud/star burst (14×14).
    static let launchPuff0Rows: [String] = [
        "..............",
        "......KK......",
        ".....KYYK.....",
        "..KK.KWWK.KK..",
        ".KYYKKWWKKYYK.",
        "..KWWWWWWWWK..",
        ".KKWWWWWWWWKK.",
        "KYYWWWWWWWWYYK",
        ".KKWWWWWWWWKK.",
        "..KWWWWWWWWK..",
        ".KYYKKWWKKYYK.",
        "..KK.KWWK.KK..",
        ".....KYYK.....",
        "......KK......",
    ]

    static let launchPuff1Rows: [String] = [
        ".....KKKK.....",
        "...KKWWWWKK...",
        "..KWWYYYYWWK..",
        ".KWYY....YYWK.",
        "KWY........YWK",
        "KW..........WK",
        "KW..........WK",
        "KW..........WK",
        "KWY........YWK",
        ".KWYY....YYWK.",
        "..KWWYYYYWWK..",
        "...KKWWWWKK...",
        ".....KKKK.....",
        "..............",
    ]

    static let launchPuff2Rows: [String] = [
        "....KK..KK....",
        "...KWWKKWWK...",
        "....KK..KK....",
        ".KK........KK.",
        "KWWK......KWWK",
        ".KK........KK.",
        "..............",
        "..............",
        ".KK........KK.",
        "KWWK......KWWK",
        ".KK........KK.",
        "....KK..KK....",
        "...KWWKKWWK...",
        "....KK..KK....",
    ]

    static let launchPuffPalette: [Character: NSColor] = [
        "K": hex("334155"),
        "W": hex("FFFFFF"),
        "Y": hex("FDE047"),
    ]

    /// 1.2s Edge spawn warning `!` badge (12×12).
    static let warningBadgeRows: [String] = [
        "...KKKKKK...",
        "..KRRRRRRK..",
        ".KRRHWWWRRK.",
        "KRRHHWWWRRRK",
        "KRRRWWWWWRRK",
        "KRRRRWWWRRRK",
        "KRRRRWWWRRRK",
        "KRRRRRRRRRRK",
        "KRRRRWWWRRRK",
        ".KRRRWWWRRK.",
        "..KRRRRRRK..",
        "...KKKKKK...",
    ]

    static let warningBadgePalette: [Character: NSColor] = [
        "K": hex("450A0A"),
        "R": hex("EF4444"),
        "H": hex("FCA5A5"),
        "W": hex("FEF9C3"),
    ]

    /// Intact cabin snack cookie/biscuit icon (14×12) for 3-HP HUD.
    static let snackIntactRows: [String] = [
        "...KKKKKKKK...",
        "..KHHYYYYYYK..",
        ".KHYCCYYYYYYK.",
        "KYYYYYYYYCCYYK",
        "KYYYYCCYYYYDDK",
        "KYYYYYYYYYYDDK",
        "KYYCCYYYYYYDDK",
        "KYYYYYYCCYDDDK",
        ".KYYYYYYYYDDK.",
        "..KDDDDDDDDK..",
        "...KKKKKKKK...",
        "..............",
    ]

    static let snackIntactPalette: [Character: NSColor] = [
        "K": hex("451A03"),
        "H": hex("FEF3C7"),
        "Y": hex("F59E0B"),
        "D": hex("B45309"),
        "C": hex("78350F"), // Choco chips
    ]

    /// Stolen cabin snack hollow dashed outline (14×12).
    static let snackStolenRows: [String] = [
        "...KK..KK..K..",
        "..K..........K",
        ".K............",
        "K............K",
        "..............",
        "K............K",
        "..............",
        "K............K",
        ".K..........K.",
        "..K..KK..KK...",
        "..............",
        "..............",
    ]

    static let snackStolenPalette: [Character: NSColor] = [
        "K": hex("94A3B8"),
    ]

    /// Dizzy star above pet head during 0.15s landing recovery (10×10).
    static let dizzyStarRows: [String] = [
        "....KK....",
        "...KYYK...",
        "...KWWK...",
        "KKKKWWKKKK",
        "KYYWWWWYYK",
        ".KYYWWYYK.",
        "..KYYYYK..",
        ".KYYKKYYK.",
        ".KK....KK.",
        "..........",
    ]

    static let dizzyStarPalette: [Character: NSColor] = [
        "K": hex("78350F"),
        "Y": hex("FACC15"),
        "W": hex("FEF9C3"),
    ]

    /// Sprint-back dust puff (10×8).
    static let dustPuffRows: [String] = [
        "...KKKK...",
        ".KKWWWWKK.",
        "KWWWWWWWDK",
        "KWWWWWWDDK",
        "KWWDDDDDDK",
        ".KDDDDDDK.",
        "..KKKKKK..",
        "..........",
    ]

    static let dustPuffPalette: [Character: NSColor] = [
        "K": hex("64748B"),
        "W": hex("F8FAFC"),
        "D": hex("CBD5E1"),
    ]

    /// Mini projectile: Snowball (Snow) or Paper ball (Sunny) (10×10).
    static let miniProjectileRows: [String] = [
        "..KKKKKK..",
        ".KHHWWWWK.",
        "KHWWWWWWWK",
        "KWWWDWWWWK",
        "KWWWWDWWDK",
        "KWWWWWWDDK",
        "KWWDDDDDDK",
        ".KDDDDDDK.",
        "..KKKKKK..",
        "..........",
    ]

    /// Chubby meteor slam ground shockwave ring frame 0 (24×10).
    static let shockwaveRing0Rows: [String] = [
        "........................",
        "......KKKKKKKKKKKK......",
        "...KKKYYYYYYYYYYYYKKK...",
        "..KYYWWWWWWWWWWWWWWYYK..",
        ".KYYWKKKK......KKKKWYYK.",
        ".KYYW..............WYYK.",
        "..KYYWWWWWWWWWWWWWWYYK..",
        "...KKKDDDDDDDDDDDDKKK...",
        "......KKKKKKKKKKKK......",
        "........................",
    ]

    /// Chubby meteor slam ground shockwave ring frame 1 (wider & dissipating, 24×10).
    static let shockwaveRing1Rows: [String] = [
        "....KKKK........KKKK....",
        "..KKYYYYKKKKKKKKYYYYKK..",
        ".KYYWWWW........WWWWYYK.",
        "KYYW................WYYK",
        "KYY..................YYK",
        "KYYW................WYYK",
        ".KYYWWWW........WWWWYYK.",
        "..KKDDDDKKKKKKKKDDDDKK..",
        "....KKKK........KKKK....",
        "........................",
    ]

    static let shockwavePalette: [Character: NSColor] = [
        "K": hex("7C2D12"),
        "Y": hex("FBBF24"),
        "W": hex("FEF9C3"),
        "D": hex("EA580C"),
    ]

    // MARK: - 8. Dual Theme Palettes (Snow vs Sunny)

    static func monsterPalette(for kind: SlingshotMonsterKind, theme: SlingshotTheme) -> [Character: NSColor] {
        switch (kind, theme) {
        case (.grunt, .snow):
            return [
                "K": hex("1E293B"), // Deep slate outline
                "H": hex("FFFFFF"), // Snow specular
                "W": hex("E0F2FE"), // Crisp ice white
                "D": hex("93C5FD"), // Cool snow shadow
                "E": hex("0F172A"), // Mischievous eyes
                "A": hex("EF4444"), // Cozy red scarf
            ]
        case (.grunt, .sunny):
            return [
                "K": hex("3F2E1E"), // Warm sepia ink outline
                "H": hex("FFFDF7"), // Paper crease highlight
                "W": hex("F5EFE6"), // Warm cream paper
                "D": hex("D6C7B2"), // Crumpled paper shadow
                "E": hex("1C1917"), // Ink eyes
                "A": hex("3B82F6"), // Blue notebook stripe
            ]
        case (.bucket, .snow):
            return [
                "K": hex("1E293B"),
                "H": hex("F8FAFC"),
                "W": hex("E0F2FE"),
                "D": hex("93C5FD"),
                "E": hex("0F172A"),
                "A": hex("38BDF8"), // Frost scarf
                "B": hex("94A3B8"), // Steel bucket body
                "R": hex("FACC15"), // Caution rim band
                "S": hex("7DD3FC"), // Sweat drop
            ]
        case (.bucket, .sunny):
            return [
                "K": hex("3B2314"),
                "H": hex("FFFBEB"),
                "W": hex("FEF3C7"),
                "D": hex("E7C99A"),
                "E": hex("1C1917"),
                "A": hex("F97316"), // Sunny bandana
                "B": hex("C08552"), // Corrugated cardboard box
                "R": hex("FDE68A"), // Packing tape strip
                "S": hex("38BDF8"), // Sweat drop
            ]
        case (.balloon, .snow):
            return [
                "K": hex("1E1B4B"),
                "H": hex("FFFFFF"),
                "W": hex("E0F2FE"),
                "D": hex("7DD3FC"),
                "E": hex("0F172A"),
                "A": hex("F43F5E"),
                "R": hex("FB7185"), // Coral-red winter balloon
                "Y": hex("FDE047"), // Pop sparks
            ]
        case (.balloon, .sunny):
            return [
                "K": hex("2E1065"),
                "H": hex("FFFFFF"),
                "W": hex("FEF9C3"),
                "D": hex("FCD34D"),
                "E": hex("1C1917"),
                "A": hex("10B981"),
                "R": hex("A855F7"), // Sunny grape balloon
                "Y": hex("FDE047"),
            ]
        case (.runner, .snow):
            return [
                "K": hex("1E293B"),
                "H": hex("FFFFFF"),
                "W": hex("E0F2FE"),
                "D": hex("93C5FD"),
                "E": hex("0F172A"),
                "A": hex("F97316"), // Flame-orange speed scarf
            ]
        case (.runner, .sunny):
            return [
                "K": hex("3F2E1E"),
                "H": hex("FFFBEB"),
                "W": hex("FDE68A"),
                "D": hex("F59E0B"),
                "E": hex("1C1917"),
                "A": hex("EF4444"), // Crimson speed bandana
            ]
        case (.supply, _):
            return [
                "K": hex("451A03"),
                "H": hex("FFFFFF"),
                "W": hex("FFF7ED"), // Marshmallow foam
                "Y": hex("FACC15"), // Gold stripe
                "R": hex("EF4444"), // Festive red stripe
                "D": hex("B45309"), // Cocoa shadow
                "C": hex("D97706"), // Warm mug body
            ]
        }
    }

    static func miniProjectilePalette(theme: SlingshotTheme) -> [Character: NSColor] {
        switch theme {
        case .snow:
            return [
                "K": hex("1E3A5F"),
                "H": hex("FFFFFF"),
                "W": hex("E0F2FE"),
                "D": hex("93C5FD"),
            ]
        case .sunny:
            return [
                "K": hex("44403C"),
                "H": hex("FFFFFF"),
                "W": hex("F5EFE6"),
                "D": hex("D6C7B2"),
            ]
        }
    }

    /// 1-frame crisp white hit-flash palette for impact feedback (35ms hitstop).
    static func hitFlashPalette(from base: [Character: NSColor]) -> [Character: NSColor] {
        var out: [Character: NSColor] = [:]
        out.reserveCapacity(base.count)
        for key in base.keys {
            out[key] = (key == "K") ? hex("BAE6FD") : hex("FFFFFF")
        }
        return out
    }

    // MARK: - 9. Frame Selection Helpers

    static func monsterRows(
        for kind: SlingshotMonsterKind,
        state: SlingshotMonsterAnimState
    ) -> [String] {
        switch (kind, state) {
        case (.grunt, .walk(let f)):
            return (f % 2 == 0) ? gruntHop0Rows : gruntHop1Rows
        case (.grunt, .knockout):
            return gruntKnockoutRows
        case (.grunt, _):
            return gruntHop0Rows

        case (.bucket, .walk(let f)):
            return (f % 2 == 0) ? bucketArmored0Rows : bucketArmored1Rows
        case (.bucket, .cracked(let f)):
            return (f % 2 == 0) ? bucketCracked0Rows : bucketCracked1Rows
        case (.bucket, .exposed(let f)):
            return (f % 2 == 0) ? bucketExposed0Rows : bucketExposed1Rows
        case (.bucket, .knockout):
            return gruntKnockoutRows
        case (.bucket, _):
            return bucketArmored0Rows

        case (.balloon, .walk(let f)):
            return (f % 2 == 0) ? balloonSway0Rows : balloonSway1Rows
        case (.balloon, .fall(let f)):
            return (f % 2 == 0) ? balloonFall0Rows : balloonFall1Rows
        case (.balloon, .knockout):
            return balloonPopRingRows
        case (.balloon, _):
            return balloonSway0Rows

        case (.runner, .walk(let f)):
            return (f % 2 == 0) ? runnerSprint0Rows : runnerSprint1Rows
        case (.runner, .glide(let f)):
            return (f % 2 == 0) ? runnerGlide0Rows : runnerGlide1Rows
        case (.runner, .knockout):
            return gruntKnockoutRows
        case (.runner, _):
            return runnerSprint0Rows

        case (.supply, .walk(let f)):
            return (f % 2 == 0) ? supplyBob0Rows : supplyBob1Rows
        case (.supply, .knockout):
            return balloonPopRingRows
        case (.supply, _):
            return supplyBob0Rows
        }
    }

    static func launchPuffRows(frame: Int) -> [String] {
        switch frame {
        case 0: return launchPuff0Rows
        case 1: return launchPuff1Rows
        default: return launchPuff2Rows
        }
    }

    static func shockwaveRows(frame: Int) -> [String] {
        (frame % 2 == 0) ? shockwaveRing0Rows : shockwaveRing1Rows
    }

    static func spriteSize(for rows: [String], pixel: CGFloat = spritePixel) -> CGSize {
        let cols = rows.map(\.count).max() ?? 16
        return CGSize(width: CGFloat(cols) * pixel, height: CGFloat(rows.count) * pixel)
    }

    // MARK: - 10. Dynamic CGContext Drawers (Elastic Bands & Trajectory Arc)

    /// Draws the taut pixel-art slingshot elastic bands + leather pouch (or 0.12s spring rebound).
    /// - Parameters:
    ///   - leftFork: Left Y-fork anchor in context coordinates (Y-up).
    ///   - rightFork: Right Y-fork anchor in context coordinates (Y-up).
    ///   - pouchCenter: Current pulled pouch point (nil when idle/rebounding).
    ///   - chargeRatio: `0...1`; turns bright amber-red when `>= 0.85` full power.
    ///   - reboundPhase: `0...1` over 0.12s after release (damped horizontal oscillation between forks).
    static func drawSlingshotBands(
        ctx: CGContext,
        leftFork: CGPoint,
        rightFork: CGPoint,
        pouchCenter: CGPoint?,
        chargeRatio: CGFloat,
        reboundPhase: CGFloat? = nil
    ) {
        ctx.saveGState()
        ctx.setShouldAntialias(false)

        let bandColor = chargeRatio >= 0.85 ? hex("F97316") : hex("DC2626")
        let outlineColor = hex("2A1810")

        if let pouch = pouchCenter {
            let lineWidth: CGFloat = chargeRatio >= 0.85 ? 3.0 : 4.0
            for fork in [leftFork, rightFork] {
                ctx.setStrokeColor(outlineColor.cgColor)
                ctx.setLineWidth(lineWidth + 2.0)
                ctx.setLineCap(.square)
                ctx.move(to: fork)
                ctx.addLine(to: pouch)
                ctx.strokePath()

                ctx.setStrokeColor(bandColor.cgColor)
                ctx.setLineWidth(lineWidth)
                ctx.move(to: fork)
                ctx.addLine(to: pouch)
                ctx.strokePath()
            }
            // Leather pouch rectangle
            let pouchRect = CGRect(x: (pouch.x - 5).rounded(), y: (pouch.y - 4).rounded(), width: 10, height: 8)
            ctx.setFillColor(outlineColor.cgColor)
            ctx.fill(pouchRect.insetBy(dx: -1, dy: -1))
            ctx.setFillColor(hex("7C2D12").cgColor)
            ctx.fill(pouchRect)
        } else if let phase = reboundPhase, phase >= 0, phase <= 1 {
            let mid = CGPoint(x: (leftFork.x + rightFork.x) * 0.5, y: (leftFork.y + rightFork.y) * 0.5)
            let amp = (1.0 - phase) * 9.0
            let osc = sin(phase * .pi * 4.0) * amp
            let ctrl = CGPoint(x: mid.x, y: mid.y + osc)

            ctx.setStrokeColor(outlineColor.cgColor)
            ctx.setLineWidth(5.0)
            ctx.move(to: leftFork)
            ctx.addLine(to: ctrl)
            ctx.addLine(to: rightFork)
            ctx.strokePath()

            ctx.setStrokeColor(hex("DC2626").cgColor)
            ctx.setLineWidth(3.0)
            ctx.move(to: leftFork)
            ctx.addLine(to: ctrl)
            ctx.addLine(to: rightFork)
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    /// Horizontally mirrors a pixel-art grid so left-facing sprites can face right cleanly.
    static func flipHorizontal(_ rows: [String]) -> [String] {
        rows.map { String($0.reversed()) }
    }

    // MARK: - 11. HUD Pill & Summary Card Drawers

    static func drawHudPill(
        ctx: CGContext,
        boxOrigin: CGPoint,
        hudRect: CGRect,
        helpRect: CGRect,
        exitRect: CGRect,
        hudText: String,
        exitLabel: String,
        helpHovered: Bool,
        helpPressed: Bool,
        exitHovered: Bool,
        exitPressed: Bool,
        frenzyActive: Bool
    ) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

        let localHud = CGRect(origin: boxOrigin, size: hudRect.size)
        let outer = NSBezierPath(roundedRect: localHud.insetBy(dx: -1.5, dy: -1.5), xRadius: 8, yRadius: 8)
        NSColor.white.withAlphaComponent(0.92).setFill(); outer.fill()
        let bg = NSBezierPath(roundedRect: localHud, xRadius: 6, yRadius: 6)
        hex("0F172A").withAlphaComponent(0.94).setFill(); bg.fill()
        (frenzyActive ? hex("FACC15") : hex("F97316")).setStroke(); bg.lineWidth = 1.5; bg.stroke()

        let str = NSAttributedString(
            string: hudText,
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold),
                .foregroundColor: frenzyActive ? hex("FEF08A") : NSColor.white,
            ]
        )
        let sSz = str.size()
        str.draw(at: CGPoint(x: localHud.minX + 12, y: localHud.minY + (localHud.height - sSz.height) / 2))

        let localHelp = CGRect(
            x: boxOrigin.x + (helpRect.minX - hudRect.minX),
            y: boxOrigin.y + (helpRect.minY - hudRect.minY),
            width: helpRect.width,
            height: helpRect.height
        )
        let helpBase = hex("334155")
        let helpFill = helpPressed ? (helpBase.blended(withFraction: 0.24, of: .black) ?? helpBase)
            : (helpHovered ? (helpBase.blended(withFraction: 0.20, of: .white) ?? helpBase) : helpBase)
        let helpPath = NSBezierPath(roundedRect: localHelp, xRadius: 5, yRadius: 5)
        helpFill.setFill(); helpPath.fill()
        (helpHovered ? hex("FEF08A") : hex("94A3B8")).setStroke(); helpPath.lineWidth = 1.25; helpPath.stroke()
        let helpStr = NSAttributedString(
            string: "?",
            attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .heavy), .foregroundColor: NSColor.white]
        )
        let hSz = helpStr.size()
        helpStr.draw(at: CGPoint(x: localHelp.midX - hSz.width / 2, y: localHelp.midY - hSz.height / 2))

        let localExit = CGRect(
            x: boxOrigin.x + (exitRect.minX - hudRect.minX),
            y: boxOrigin.y + (exitRect.minY - hudRect.minY),
            width: exitRect.width,
            height: exitRect.height
        )
        let exitBase = hex("EF4444")
        let exitFill = exitPressed ? (exitBase.blended(withFraction: 0.24, of: .black) ?? exitBase)
            : (exitHovered ? (exitBase.blended(withFraction: 0.16, of: .white) ?? exitBase) : exitBase)
        let exitPath = NSBezierPath(roundedRect: localExit, xRadius: 5, yRadius: 5)
        exitFill.setFill(); exitPath.fill()
        (exitHovered ? hex("FEF08A") : hex("FCA5A5")).setStroke(); exitPath.lineWidth = 1.25; exitPath.stroke()
        let exitStr = NSAttributedString(
            string: exitLabel,
            attributes: [.font: NSFont.systemFont(ofSize: 10.5, weight: .bold), .foregroundColor: NSColor.white]
        )
        let eSz = exitStr.size()
        exitStr.draw(at: CGPoint(x: localExit.midX - eSz.width / 2, y: localExit.midY - eSz.height / 2))

        NSGraphicsContext.restoreGraphicsState()
    }

    static func summaryCardRect(in screen: CGRect) -> CGRect {
        let w: CGFloat = 376
        let h: CGFloat = 176
        return CGRect(
            x: (screen.midX - w / 2).rounded(),
            y: (screen.midY - h / 2 + 24).rounded(),
            width: w,
            height: h
        )
    }

    static func summaryPlayAgainRect(card: CGRect) -> CGRect {
        let btnW = (card.width - 42) / 2
        return CGRect(x: card.minX + 16, y: card.minY + 14, width: btnW, height: 30)
    }

    static func summaryExitRect(card: CGRect) -> CGRect {
        let btnW = (card.width - 42) / 2
        return CGRect(x: card.minX + 16 + btnW + 10, y: card.minY + 14, width: btnW, height: 30)
    }

    static func drawSummaryCard(
        ctx: CGContext,
        boxOrigin: CGPoint,
        card: CGRect,
        playRect: CGRect,
        exitRect: CGRect,
        title: String,
        detail: String,
        highlightLine: String,
        hoverCode: Int,
        pressCode: Int
    ) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

        let localCard = CGRect(origin: boxOrigin, size: card.size)
        let outer = NSBezierPath(roundedRect: localCard.insetBy(dx: -2, dy: -2), xRadius: 10, yRadius: 10)
        NSColor.white.withAlphaComponent(0.92).setFill(); outer.fill()
        let bg = NSBezierPath(roundedRect: localCard, xRadius: 8, yRadius: 8)
        hex("0F172A").withAlphaComponent(0.95).setFill(); bg.fill()
        hex("F97316").setStroke(); bg.lineWidth = 2; bg.stroke()

        let titleAttr = NSAttributedString(
            string: title,
            attributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: .bold), .foregroundColor: NSColor.white]
        )
        titleAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 38, width: localCard.width - 32, height: 22))

        let detailAttr = NSAttributedString(
            string: detail,
            attributes: [.font: NSFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: hex("CBD5E1")]
        )
        detailAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 82, width: localCard.width - 32, height: 38))

        let hiAttr = NSAttributedString(
            string: highlightLine,
            attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .bold), .foregroundColor: hex("FDE047")]
        )
        hiAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 108, width: localCard.width - 32, height: 20))

        func drawBtn(_ globalRect: CGRect, label: String, baseColor: NSColor, strokeColor: NSColor, hovered: Bool, pressed: Bool) {
            let local = CGRect(
                x: boxOrigin.x + (globalRect.minX - card.minX),
                y: boxOrigin.y + (globalRect.minY - card.minY),
                width: globalRect.width,
                height: globalRect.height
            )
            let fill = pressed ? (baseColor.blended(withFraction: 0.25, of: .black) ?? baseColor)
                : (hovered ? (baseColor.blended(withFraction: 0.16, of: .white) ?? baseColor) : baseColor)
            let p = NSBezierPath(roundedRect: local, xRadius: 6, yRadius: 6)
            fill.setFill(); p.fill()
            (hovered ? hex("FDE047") : strokeColor).setStroke(); p.lineWidth = 1.5; p.stroke()
            let str = NSAttributedString(
                string: label,
                attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: NSColor.white]
            )
            let sSz = str.size()
            str.draw(at: CGPoint(x: local.midX - sSz.width / 2, y: local.midY - sSz.height / 2))
        }

        drawBtn(playRect, label: L10n.playAgain, baseColor: hex("EA580C"), strokeColor: hex("FED7AA"), hovered: hoverCode == 1, pressed: pressCode == 1)
        drawBtn(exitRect, label: L10n.exitAction, baseColor: hex("334155"), strokeColor: hex("94A3B8"), hovered: hoverCode == 2, pressed: pressCode == 2)

        NSGraphicsContext.restoreGraphicsState()
    }
}
