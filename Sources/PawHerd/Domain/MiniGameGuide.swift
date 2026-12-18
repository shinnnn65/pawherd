import AppKit
import Foundation

// MARK: - Unified Mini-Game Guide Content (Single Source of Truth)

struct MiniGameGuideControl {
    let badge: String
    let title: String
    let detail: String
}

struct MiniGameGuideLegendItem {
    let title: String
    let detail: String
    let spriteRows: [String]
    let spritePalette: [Character: NSColor]
    let accentHex: String
}

struct MiniGameGuideContent {
    let game: MiniGameID
    let title: String
    let tagline: String
    let controls: [MiniGameGuideControl]
    let legend: [MiniGameGuideLegendItem]
    let goalHint: String

    static func content(for game: MiniGameID) -> MiniGameGuideContent {
        switch game {
        case .hideAndSeek:
            return hideAndSeekContent()
        case .petPinball:
            return petPinballContent()
        case .slingshotDefense:
            return slingshotDefenseContent()
        }
    }

    private static func hideAndSeekContent() -> MiniGameGuideContent {
        let isChristmas = AppearanceManager.shared.worldTheme == .christmas
        let bushRows = HideAndSeekArtwork.continuousBorderRows(
            surface: .floor,
            style: .primary,
            cols: 16,
            depthCols: 12,
            phaseOffset: 1,
            isChristmas: isChristmas,
            leftTaper: true,
            rightTaper: true
        )
        let bushPalette = HideAndSeekArtwork.continuousBorderPalette(style: .primary, isChristmas: isChristmas)

        let windowRows: [String] = [
            ".KKKKKKKKKKKKKK.",
            "KHHHHHHHHHHHHHHK",
            "KHRRHYHGGHHHHHHK",
            "KKKKKKKKKKKKKKKK",
            "KWWWWWWWWWWWWWWK",
            "KWWWWWWWWWWWWWWK",
            "KWWWWWWWWWWWWWWK",
            "KWWWWWWWWWWWWWWK",
            "KWWWWWWWWWWWWWWK",
            "KDDDDDDDDDDDDDDK",
            ".KKKKKKKKKKKKKK.",
        ]
        let windowPalette: [Character: NSColor] = [
            "K": hex("1E293B"),
            "H": hex("E2E8F0"),
            "R": hex("EF4444"),
            "Y": hex("FACC15"),
            "G": hex("22C55E"),
            "W": hex("F8FAFC"),
            "D": hex("CBD5E1"),
        ]

        let petDef = Catalog.all.first
        let petRows = petDef?.sprite.normal.standing ?? Sprites.star
        let petPalette = petDef?.sprite.palette ?? ["X": hex("FACC15")]

        return MiniGameGuideContent(
            game: .hideAndSeek,
            title: L10n.tr("窗口捉迷藏", en: "Window Hide & Seek", ja: "ウィンドウかくれんぼ"),
            tagline: L10n.tr(
                "20 秒内找出所有藏在桌面窗口后、草丛里或屏幕边缘的伙伴",
                en: "Spot every pet hiding behind windows, bushes, or screen edges within 20s",
                ja: "20秒以内にウィンドウの裏や草むら・画面端に隠れたペットを全員見つけよう"
            ),
            controls: [
                MiniGameGuideControl(
                    badge: L10n.tr("左键点击", en: "Left Click", ja: "左クリック"),
                    title: L10n.tr("揪出伙伴", en: "Catch Hidden Pets", ja: "見つけてタッチ"),
                    detail: L10n.tr(
                        "点击探头露出的伙伴或抖动的草丛；点空草丛会打断连击",
                        en: "Click peeking pets or rustling bushes; empty bushes break combo",
                        ja: "顔を出したペットや揺れる草むらをクリック。空振りするとコンボ切れ"
                    )
                ),
                MiniGameGuideControl(
                    badge: L10n.tr("拖动窗口", en: "Move Windows", ja: "窓を動かす"),
                    title: L10n.tr("掀盖逼出", en: "Flush From Cover", ja: "フタめくり"),
                    detail: L10n.tr(
                        "移开或最小化桌面窗口会把藏在后面的伙伴吓出来",
                        en: "Dragging or minimizing a window flushes pets hiding behind it",
                        ja: "ウィンドウを動かすと裏に隠れていたペットが驚いて飛び出す"
                    )
                ),
            ],
            legend: [
                MiniGameGuideLegendItem(
                    title: L10n.tr("草丛掩体", en: "Edge Bushes", ja: "草むら"),
                    detail: L10n.tr("伙伴会悄悄挪动并让草丛沙沙作响", en: "Pets creep inside and rustle the leaves", ja: "中で動くと草がカサッと揺れる"),
                    spriteRows: bushRows,
                    spritePalette: bushPalette,
                    accentHex: "22C55E"
                ),
                MiniGameGuideLegendItem(
                    title: L10n.tr("窗口边缘", en: "Behind Windows", ja: "窓の裏側"),
                    detail: L10n.tr("伙伴会贴在窗口边偷偷露头，也可直接移开窗口", en: "Pets peek from edges; move the window to flush", ja: "端からチラ見。窓を動かして追い出せる"),
                    spriteRows: windowRows,
                    spritePalette: windowPalette,
                    accentHex: "38BDF8"
                ),
                MiniGameGuideLegendItem(
                    title: L10n.tr("怕生探头", en: "Shy Peeking", ja: "ひょっこり"),
                    detail: L10n.tr("鼠标靠近时会立刻缩回去，抓准时机快点下手", en: "Ducks back fast when your cursor gets close", ja: "カーソルが近づくとすぐ隠れるので素早く！"),
                    spriteRows: petRows,
                    spritePalette: petPalette,
                    accentHex: "A855F7"
                ),
            ],
            goalHint: L10n.tr(
                "S 级目标：20 秒内全员抓齐，尽量不点空草丛、多用连续命中与掀窗抓捕",
                en: "S-Rank Tip: Clear all pets fast with high accuracy, combos, and window flushes",
                ja: "Sランク狙い：空振りを減らし、連続ヒットと窓めくりで素早く全員見つけよう"
            )
        )
    }

    private static func petPinballContent() -> MiniGameGuideContent {
        let paddleRows: [String] = [
            "................",
            "................",
            "KKKKKKKKKKKKKKKK",
            "KYYHHHHHHHHHHYYK",
            "KYYTTTTWWTTTTYYK",
            "KDDTTTTTTTTTTDDK",
            "KKKKKKKKKKKKKKKK",
            "...KMMK..KMMK...",
            "...KSSK..KSSK...",
            "...KKKK..KKKK...",
        ]
        let paddlePalette: [Character: NSColor] = [
            "K": hex("0F172A"),
            "Y": hex("FBBF24"),
            "D": hex("D97706"),
            "H": hex("CCFBF1"),
            "T": hex("2DD4BF"),
            "W": hex("F8FAFC"),
            "M": hex("94A3B8"),
            "S": hex("E2E8F0"),
        ]

        return MiniGameGuideContent(
            game: .petPinball,
            title: L10n.tr("团子弹珠台", en: "Pet Pinball", ja: "だんごピンボール"),
            tagline: L10n.tr(
                "移动底部弹簧蹦床接住团子伙伴，利用窗口与悬浮保险杠打高分连击",
                en: "Slide the spring trampoline to bounce pets off windows and bumpers for huge combos",
                ja: "トランポリンでだんごペットを弾き返し、ウィンドウやバンパーで高得点を狙おう"
            ),
            controls: [
                MiniGameGuideControl(
                    badge: L10n.tr("移动鼠标", en: "Move Mouse", ja: "マウス移動"),
                    title: L10n.tr("控制弹簧蹦床", en: "Steer Trampoline", ja: "トランポリン操作"),
                    detail: L10n.tr(
                        "接住下落的团子；击中左右边缘金色区可触发极限救球加分",
                        en: "Catch falling pets; golden outer tips trigger Clutch Save bonus",
                        ja: "落下するペットをキャッチ。両端の金色エリアでギリギリ救出ボーナス"
                    )
                ),
                MiniGameGuideControl(
                    badge: L10n.tr("多球 / 双模式", en: "2 Modes", ja: "2モード"),
                    title: L10n.tr("限时 60 秒 / 3 命生存", en: "60s Rush / 3-Life Survival", ja: "60秒 / 3ライフ"),
                    detail: L10n.tr(
                        "桌面上打开的窗口也会变成天然反弹墙，撞击窗口顶角可暴击",
                        en: "Open desktop windows act as bounce walls; corners trigger crits",
                        ja: "開いているウィンドウも反射壁に。角に当てるとクリティカル"
                    )
                ),
            ],
            legend: [
                MiniGameGuideLegendItem(
                    title: L10n.tr("金色救球区", en: "Clutch Tips", ja: "金色救出ゾーン"),
                    detail: L10n.tr("蹦床两端金色边救球可加倍得分并稳住轨迹", en: "Paddle ends award Clutch Save bonus", ja: "端で拾うと救出ボーナス加算"),
                    spriteRows: paddleRows,
                    spritePalette: paddlePalette,
                    accentHex: "2DD4BF"
                ),
                MiniGameGuideLegendItem(
                    title: L10n.tr("星标加速", en: "Star Bumper", ja: "スター"),
                    detail: L10n.tr("撞击大幅提速并触发高额倍率与狂热", en: "Boosts ball speed & score multiplier", ja: "大幅加速＆スコア倍率アップ"),
                    spriteRows: PetPinballArtwork.starBumperRows,
                    spritePalette: PetPinballArtwork.starBumperPalette,
                    accentHex: "FACC15"
                ),
                MiniGameGuideLegendItem(
                    title: L10n.tr("蘑菇弹射", en: "Mushroom", ja: "キノコ"),
                    detail: L10n.tr("强力随机反弹，快速叠加连击段数", en: "High-energy bounce to stack combos", ja: "強く跳ね返してコンボ稼ぎ"),
                    spriteRows: PetPinballArtwork.mushroomBumperRows,
                    spritePalette: PetPinballArtwork.mushroomBumperPalette,
                    accentHex: "FB7185"
                ),
                MiniGameGuideLegendItem(
                    title: L10n.tr("云朵缓冲", en: "Cloud Cushion", ja: "くもクッション"),
                    detail: L10n.tr("减缓下落速度，帮你从容救回多球", en: "Slows descent for easier multi-ball saves", ja: "落下をゆっくりにして救出しやすく"),
                    spriteRows: PetPinballArtwork.cloudBumperRows,
                    spritePalette: PetPinballArtwork.cloudBumperPalette,
                    accentHex: "38BDF8"
                ),
            ],
            goalHint: L10n.tr(
                "S 级目标：保持高连击不断档，善用星标加速与窗口顶角暴击冲刺高分",
                en: "S-Rank Tip: Keep combos alive and chain Star Bumpers with window corner crits",
                ja: "Sランク狙い：コンボを維持し、スター加速とウィンドウ角クリティカルを繋げよう"
            )
        )
    }

    private static func slingshotDefenseContent() -> MiniGameGuideContent {
        let theme: SlingshotTheme = (AppearanceManager.shared.worldTheme == .christmas) ? .snow : .sunny
        return MiniGameGuideContent(
            game: .slingshotDefense,
            title: L10n.tr("弹弓守卫", en: "Slingshot Defense", ja: "パチンコ防衛"),
            tagline: L10n.tr(
                "用小屋屋顶弹弓把伙伴当炮弹发射出去，击退两侧来偷零食的捣蛋怪",
                en: "Launch pets from the cabin roof slingshot to fend off snack-stealing critters",
                ja: "小屋の屋根パチンコでペットを飛ばし、おやつを狙ういたずらモンスターを撃退しよう"
            ),
            controls: [
                MiniGameGuideControl(
                    badge: L10n.tr("左键拖拽", en: "Left Drag", ja: "左ドラッグ"),
                    title: L10n.tr("反向拉弓发射", en: "Pull Back & Launch", ja: "引いて発射"),
                    detail: L10n.tr(
                        "在屏幕任意位置按住反向拖动瞄准抛物线，松手发射宠物炮弹",
                        en: "Hold & drag back anywhere to aim the arc, release to fire",
                        ja: "画面のどこでも後ろに引いて軌道調整、離してペットを発射"
                    )
                ),
                MiniGameGuideControl(
                    badge: L10n.tr("空中左键", en: "Mid-Air Click", ja: "空中で左クリック"),
                    title: L10n.tr("触发体型特技", en: "Trigger Air Special", ja: "空中特技を発動"),
                    detail: L10n.tr(
                        "飞行中单击屏幕任意处：偏瘦直线冲刺 · 标准三分裂 · 胖嘟嘟震地破甲",
                        en: "Click anywhere mid-flight: Slim Dash · Normal Split · Chubby Slam",
                        ja: "飛行中にクリック：スリム貫通・ふつう3分裂・ぽっちゃり震地破甲"
                    )
                ),
            ],
            legend: [
                MiniGameGuideLegendItem(
                    title: L10n.tr("捣蛋雪团", en: "Grunt", ja: "いたずら団子"),
                    detail: L10n.tr("1 血基础怪，直接砸中或连撞即可击飞", en: "1 HP basic foe, easy combo fodder", ja: "HP1の基本敵。連続ヒットで高得点"),
                    spriteRows: SlingshotDefenseArtwork.gruntHop0Rows,
                    spritePalette: SlingshotDefenseArtwork.monsterPalette(for: .grunt, theme: theme),
                    accentHex: "38BDF8"
                ),
                MiniGameGuideLegendItem(
                    title: L10n.tr("铁桶重甲", en: "Bucket Tank", ja: "バケツ重装"),
                    detail: L10n.tr("3 血护甲，用胖嘟嘟震地可直接震碎护甲", en: "3 HP armored; Chubby Slam shatters armor", ja: "HP3装甲。ぽっちゃり震地で一撃破甲"),
                    spriteRows: SlingshotDefenseArtwork.bucketArmored0Rows,
                    spritePalette: SlingshotDefenseArtwork.monsterPalette(for: .bucket, theme: theme),
                    accentHex: "F59E0B"
                ),
                MiniGameGuideLegendItem(
                    title: L10n.tr("气球偷渡", en: "Balloon Floater", ja: "風船モンスター"),
                    detail: L10n.tr("高空飘来，打爆气球后坠落还能砸扁地面怪", en: "Pop to drop and crush ground enemies below", ja: "割って落とすと下の敵も巻き込める"),
                    spriteRows: SlingshotDefenseArtwork.balloonSway0Rows,
                    spritePalette: SlingshotDefenseArtwork.monsterPalette(for: .balloon, theme: theme),
                    accentHex: "FB7185"
                ),
                MiniGameGuideLegendItem(
                    title: L10n.tr("热可可补给", en: "Cocoa Supply", ja: "ココア補給"),
                    detail: L10n.tr("击落回复 1 块零食或触发 8 秒速射狂热", en: "Restores 1 snack or grants 8s Rapid-Fire", ja: "おやつ1回復、または8秒連射フィーバー"),
                    spriteRows: SlingshotDefenseArtwork.supplyBob0Rows,
                    spritePalette: SlingshotDefenseArtwork.monsterPalette(for: .supply, theme: theme),
                    accentHex: "FACC15"
                ),
            ],
            goalHint: L10n.tr(
                "S 级目标：守住小屋 3 块零食，善用空中特技破甲与一箭多杀，冲击 4000+ 分或第 5 波",
                en: "S-Rank Tip: Protect all 3 cabin snacks, chain multi-hits with air specials, and push past Wave 5",
                ja: "Sランク狙い：おやつ3個を守り、空中特技と同時撃破でウェーブ5＆4000点以上を目指そう"
            )
        )
    }
}

// MARK: - Independent Guide Persistence Store (Decoupled from MiniGameRecordStore)

struct MiniGameGuideData: Codable, Equatable {
    var seenIntroCard: Set<MiniGameID> = []
    var autoShowIntroEnabled: Bool = true
    var hasMigratedFromRecords: Bool = false
}

final class MiniGameGuideStore {
    private let fileURL: URL
    private let persist: Bool
    private(set) var data: MiniGameGuideData

    init(fileURL: URL? = nil, persist: Bool = true) {
        self.persist = persist
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.fileURL = support.appendingPathComponent("PawHerd/minigame-guide.json")
        }
        if persist, let raw = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode(MiniGameGuideData.self, from: raw) {
            self.data = decoded
        } else {
            self.data = MiniGameGuideData()
        }
    }

    var autoShowIntroEnabled: Bool {
        data.autoShowIntroEnabled
    }

    func hasSeenIntro(for game: MiniGameID) -> Bool {
        data.seenIntroCard.contains(game)
    }

    func shouldAutoShowIntro(for game: MiniGameID) -> Bool {
        data.autoShowIntroEnabled && !data.seenIntroCard.contains(game)
    }

    func markSeen(_ game: MiniGameID) {
        let inserted = data.seenIntroCard.insert(game).inserted
        if inserted {
            save()
        }
    }

    func setAutoShowIntroEnabled(_ enabled: Bool) {
        guard data.autoShowIntroEnabled != enabled else { return }
        data.autoShowIntroEnabled = enabled
        save()
    }

    func resetGuide(for game: MiniGameID) {
        if data.seenIntroCard.remove(game) != nil {
            save()
        }
    }

    func resetAllGuides() {
        data.seenIntroCard.removeAll()
        data.autoShowIntroEnabled = true
        save()
    }

    /// One-time silent migration for returning players: games that already have recorded rounds
    /// are silently marked as seen so veterans aren't interrupted, while never-played games
    /// (such as newly added Slingshot Defense) still auto-show the Quick Guide Card once.
    func migrateFromRecordsIfNeeded(_ records: MiniGameRecordStore) {
        guard !data.hasMigratedFromRecords else { return }
        if records.hideAndSeek.totalRounds >= 1 {
            data.seenIntroCard.insert(.hideAndSeek)
        }
        if records.petPinball.totalRounds >= 1 {
            data.seenIntroCard.insert(.petPinball)
        }
        if records.slingshotDefense.totalRounds >= 1 {
            data.seenIntroCard.insert(.slingshotDefense)
        }
        data.hasMigratedFromRecords = true
        save()
    }

    private func save() {
        guard persist else { return }
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let encoded = try? encoder.encode(data) {
            try? encoded.write(to: fileURL, options: .atomic)
        }
    }
}
