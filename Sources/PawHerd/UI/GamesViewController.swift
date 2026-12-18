import AppKit

/// Hosts PawHerd mini-game stats, streaks, per-pet leaderboards, and recent round history.
final class GamesViewController: NSViewController {
    enum RecordsSectionTab: Int, CaseIterable {
        case leaderboard = 0
        case recentRounds = 1
    }

    enum PinballLeaderboardSort: Int, CaseIterable {
        case overall = 0
        case airborne = 1
        case windowHits = 2
        case bonks = 3

        var title: String {
            switch self {
            case .overall: return L10n.tr("综合", en: "Overall", ja: "総合")
            case .airborne: return L10n.tr("最佳滞空", en: "Best Air", ja: "自己ベスト")
            case .windowHits: return L10n.tr("撞窗", en: "Windows", ja: "窓衝突")
            case .bonks: return L10n.tr("互撞", en: "Bonks", ja: "仲間衝突")
            }
        }
    }

    enum HideLeaderboardSort: Int, CaseIterable {
        case overall = 0
        case escapeRate = 1
        case avgDuration = 2

        var title: String {
            switch self {
            case .overall: return L10n.tr("综合", en: "Overall", ja: "総合")
            case .escapeRate: return L10n.tr("逃脱率", en: "Escape %", ja: "逃走率")
            case .avgDuration: return L10n.tr("均时长", en: "Avg Time", ja: "平均時間")
            }
        }
    }

    enum PinballRecentFilter: Int, CaseIterable {
        case all = 0
        case allHands = 1
        case lastPaw = 2

        var title: String {
            switch self {
            case .all: return L10n.tr("全部", en: "All", ja: "すべて")
            case .allHands: return PetPinballMode.allHands.label
            case .lastPaw: return PetPinballMode.lastPaw.label
            }
        }
    }

    enum HideRecentFilter: Int, CaseIterable {
        case all = 0
        case clearedOnly = 1

        var title: String {
            switch self {
            case .all: return L10n.tr("全部", en: "All", ja: "すべて")
            case .clearedOnly: return L10n.tr("仅全清", en: "Cleared", ja: "クリアのみ")
            }
        }
    }

    enum SlingshotLeaderboardSort: Int, CaseIterable {
        case kills = 0
        case specials = 1
        case shatters = 2
        case launches = 3

        var title: String {
            switch self {
            case .kills: return L10n.tr("击退", en: "Kills", ja: "撃退")
            case .specials: return L10n.tr("特技", en: "Specials", ja: "特技")
            case .shatters: return L10n.tr("破盾", en: "Shatters", ja: "破盾")
            case .launches: return L10n.tr("发射", en: "Launches", ja: "発射")
            }
        }
    }

    enum SlingshotRecentFilter: Int, CaseIterable {
        case all = 0
        case dualSideOnly = 1
        case highGradeOnly = 2

        var title: String {
            switch self {
            case .all: return L10n.tr("全部", en: "All", ja: "すべて")
            case .dualSideOnly: return L10n.tr("双侧出怪", en: "Dual-Front", ja: "両側襲来")
            case .highGradeOnly: return L10n.tr("A级以上", en: "A+ Grade", ja: "A以上")
            }
        }
    }

    let world: PetWorld
    let recordStore: MiniGameRecordStore?

    var onStartHideAndSeek: (() -> Void)?
    var onStartPetPinball: ((PetPinballMode) -> Void)?
    var onStartSlingshotDefense: (() -> Void)?
    var onShowMiniGameGuide: ((MiniGameID) -> Void)?

    private let headerCard = PixelPanelView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let summaryLabel = NSTextField(wrappingLabelWithString: "")
    private let modeLabel = NSTextField(labelWithString: L10n.tr("玩法模式", en: "Mode", ja: "モード"))
    private let modeSegment = NSSegmentedControl()
    private let difficultyLabel = NSTextField(labelWithString: L10n.tr("难度模式", en: "Difficulty", ja: "難易度"))
    private let difficultySegment = NSSegmentedControl()
    private let guideButton = PixelActionButton(title: L10n.tr("? 玩法", en: "? Guide", ja: "? 遊び方"), style: .secondary, target: nil, action: nil)
    private let startButton = PixelActionButton(title: L10n.tr("开始窗口捉迷藏", en: "Play Hide & Seek", ja: "かくれんぼを始める"), style: .primary, target: nil, action: nil)
    private let resetButton = PixelActionButton(title: L10n.tr("清空纪录", en: "Reset Stats", ja: "記録を消去"), style: .secondary, target: nil, action: nil)

    private let kpiStack = NSStackView()
    private var kpiCards: [(panel: PixelPanelView, title: NSTextField, value: NSTextField, sub: NSTextField)] = []

    private let sectionBar = NSStackView()
    private let leaderboardTabButton = PixelSectionTabButton(title: "", count: 0)
    private let recentTabButton = PixelSectionTabButton(title: "", count: 0)
    private let filterStack = NSStackView()
    private let recordsPanel = PixelPanelView()

    private let scrollView = NSScrollView()
    private let docView = FlippedGamesDocumentView()
    private let scrollStack = NSStackView()

    private let gameSelector = NSStackView()
    private var gameButtons: [(id: MiniGameID, button: PixelActionButton)] = []
    private var comingSoonLabel: NSTextField?
    private var selectedGame: MiniGameID = .hideAndSeek

    private(set) var selectedSectionTab: RecordsSectionTab = .leaderboard
    private(set) var pinballLeaderboardSort: PinballLeaderboardSort = .overall
    private(set) var hideLeaderboardSort: HideLeaderboardSort = .overall
    private(set) var slingshotLeaderboardSort: SlingshotLeaderboardSort = .kills
    private(set) var pinballRecentFilter: PinballRecentFilter = .all
    private(set) var hideRecentFilter: HideRecentFilter = .all
    private(set) var slingshotRecentFilter: SlingshotRecentFilter = .all

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()

    init(world: PetWorld, recordStore: MiniGameRecordStore? = nil) {
        self.world = world
        self.recordStore = recordStore ?? world.miniGameRecords
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func loadView() {
        view = NSView()

        // Extensible mini-game selector bar
        gameSelector.orientation = .horizontal
        gameSelector.spacing = 8
        gameSelector.alignment = .centerY
        gameSelector.translatesAutoresizingMaskIntoConstraints = false
        for (idx, desc) in MiniGameDescriptor.all.enumerated() {
            let btn = PixelActionButton(title: desc.title, style: desc.id == selectedGame ? .primary : .secondary, target: self, action: #selector(selectGameClicked(_:)))
            btn.fontSize = 12
            btn.minWidth = 112
            btn.buttonHeight = 28
            btn.tag = idx
            gameButtons.append((desc.id, btn))
            gameSelector.addArrangedSubview(btn)
        }
        let comingSoon = NSTextField(labelWithString: L10n.tr("· 更多桌面小游戏敬请期待", en: "· More desktop mini-games coming soon", ja: "· さらにミニゲームを追加予定"))
        comingSoon.font = .systemFont(ofSize: 11.5)
        comingSoon.tag = 901
        comingSoonLabel = comingSoon
        gameSelector.addArrangedSubview(comingSoon)

        headerCard.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 17, weight: .bold)
        subtitleLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        summaryLabel.font = .systemFont(ofSize: 12)
        summaryLabel.maximumNumberOfLines = 2

        modeLabel.font = .systemFont(ofSize: 11.5, weight: .semibold)
        modeSegment.segmentCount = 2
        modeSegment.setLabel(PetPinballMode.allHands.label, forSegment: 0)
        modeSegment.setLabel(PetPinballMode.lastPaw.label, forSegment: 1)
        modeSegment.segmentStyle = .rounded
        modeSegment.target = self
        modeSegment.action = #selector(modeSegmentChanged(_:))

        difficultyLabel.font = .systemFont(ofSize: 11.5, weight: .semibold)
        difficultySegment.segmentCount = 4
        updateDifficultySegmentLabels()
        difficultySegment.segmentStyle = .rounded
        difficultySegment.target = self
        difficultySegment.action = #selector(difficultySegmentChanged(_:))

        guideButton.fontSize = 11.5
        guideButton.minWidth = 74
        guideButton.buttonHeight = 32
        guideButton.target = self
        guideButton.action = #selector(guideButtonClicked)

        startButton.fontSize = 12.5
        startButton.minWidth = 132
        startButton.buttonHeight = 32
        startButton.target = self
        startButton.action = #selector(startHideAndSeekClicked)

        resetButton.fontSize = 11.5
        resetButton.minWidth = 82
        resetButton.buttonHeight = 32
        resetButton.target = self
        resetButton.action = #selector(resetRecordsClicked)

        let topSpacer = NSView()
        topSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let topRow = NSStackView(views: [titleLabel, subtitleLabel, topSpacer])
        topRow.orientation = .horizontal
        topRow.spacing = 10
        topRow.alignment = .firstBaseline

        let controlsSpacer = NSView()
        controlsSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let controlsRow = NSStackView(views: [modeLabel, modeSegment, difficultyLabel, difficultySegment, controlsSpacer, guideButton, startButton, resetButton])
        controlsRow.orientation = .horizontal
        controlsRow.spacing = 8
        controlsRow.alignment = .centerY

        let headerStack = NSStackView(views: [topRow, summaryLabel, controlsRow])
        headerStack.orientation = .vertical
        headerStack.alignment = .leading
        headerStack.spacing = 8
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        headerCard.addSubview(headerStack)
        NSLayoutConstraint.activate([
            headerStack.leadingAnchor.constraint(equalTo: headerCard.leadingAnchor, constant: 16),
            headerStack.trailingAnchor.constraint(equalTo: headerCard.trailingAnchor, constant: -16),
            headerStack.topAnchor.constraint(equalTo: headerCard.topAnchor, constant: 14),
            headerStack.bottomAnchor.constraint(equalTo: headerCard.bottomAnchor, constant: -14),
            controlsRow.widthAnchor.constraint(equalTo: headerStack.widthAnchor),
            topRow.widthAnchor.constraint(equalTo: headerStack.widthAnchor),
        ])

        kpiStack.orientation = .horizontal
        kpiStack.distribution = .fillEqually
        kpiStack.spacing = 10
        kpiStack.translatesAutoresizingMaskIntoConstraints = false
        for _ in 0..<4 {
            let panel = PixelPanelView()
            let tLbl = NSTextField(labelWithString: "")
            tLbl.font = .systemFont(ofSize: 11, weight: .semibold)
            let vLbl = NSTextField(labelWithString: "--")
            vLbl.font = .monospacedDigitSystemFont(ofSize: 18, weight: .bold)
            let sLbl = NSTextField(labelWithString: "")
            sLbl.font = .systemFont(ofSize: 10.5)
            let st = NSStackView(views: [tLbl, vLbl, sLbl])
            st.orientation = .vertical
            st.alignment = .leading
            st.spacing = 3
            st.translatesAutoresizingMaskIntoConstraints = false
            panel.addSubview(st)
            NSLayoutConstraint.activate([
                st.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 12),
                st.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -12),
                st.topAnchor.constraint(equalTo: panel.topAnchor, constant: 10),
                st.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -10),
            ])
            kpiCards.append((panel, tLbl, vLbl, sLbl))
            kpiStack.addArrangedSubview(panel)
        }

        // Section tabs (Leaderboard / Recent Rounds) + right-aligned sort/filter chips
        leaderboardTabButton.tag = RecordsSectionTab.leaderboard.rawValue
        leaderboardTabButton.target = self
        leaderboardTabButton.action = #selector(sectionTabClicked(_:))
        recentTabButton.tag = RecordsSectionTab.recentRounds.rawValue
        recentTabButton.target = self
        recentTabButton.action = #selector(sectionTabClicked(_:))

        filterStack.orientation = .horizontal
        filterStack.spacing = 6
        filterStack.alignment = .centerY

        let barSpacer = NSView()
        barSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        sectionBar.orientation = .horizontal
        sectionBar.spacing = 8
        sectionBar.alignment = .centerY
        sectionBar.translatesAutoresizingMaskIntoConstraints = false
        sectionBar.addArrangedSubview(leaderboardTabButton)
        sectionBar.addArrangedSubview(recentTabButton)
        sectionBar.addArrangedSubview(barSpacer)
        sectionBar.addArrangedSubview(filterStack)

        recordsPanel.translatesAutoresizingMaskIntoConstraints = false

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .legacy
        scrollView.verticalScroller = PixelScroller()
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        docView.translatesAutoresizingMaskIntoConstraints = false
        scrollStack.orientation = .vertical
        scrollStack.alignment = .leading
        scrollStack.spacing = 10
        scrollStack.translatesAutoresizingMaskIntoConstraints = false
        docView.addSubview(scrollStack)
        scrollView.documentView = docView
        recordsPanel.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollStack.leadingAnchor.constraint(equalTo: docView.leadingAnchor),
            scrollStack.trailingAnchor.constraint(equalTo: docView.trailingAnchor),
            scrollStack.topAnchor.constraint(equalTo: docView.topAnchor),
            scrollStack.bottomAnchor.constraint(equalTo: docView.bottomAnchor),
            docView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),

            scrollView.leadingAnchor.constraint(equalTo: recordsPanel.leadingAnchor, constant: 12),
            scrollView.trailingAnchor.constraint(equalTo: recordsPanel.trailingAnchor, constant: -10),
            scrollView.topAnchor.constraint(equalTo: recordsPanel.topAnchor, constant: 10),
            scrollView.bottomAnchor.constraint(equalTo: recordsPanel.bottomAnchor, constant: -10),
        ])

        view.addSubview(gameSelector)
        view.addSubview(headerCard)
        view.addSubview(kpiStack)
        view.addSubview(sectionBar)
        view.addSubview(recordsPanel)

        NSLayoutConstraint.activate([
            gameSelector.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            gameSelector.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            gameSelector.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            headerCard.topAnchor.constraint(equalTo: gameSelector.bottomAnchor, constant: 10),
            headerCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            headerCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            kpiStack.topAnchor.constraint(equalTo: headerCard.bottomAnchor, constant: 10),
            kpiStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            kpiStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            sectionBar.topAnchor.constraint(equalTo: kpiStack.bottomAnchor, constant: 12),
            sectionBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            sectionBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            sectionBar.heightAnchor.constraint(equalToConstant: 30),

            recordsPanel.topAnchor.constraint(equalTo: sectionBar.bottomAnchor, constant: 6),
            recordsPanel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            recordsPanel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            recordsPanel.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -14),
        ])

        reloadData()
    }

    private func updateDifficultySegmentLabels() {
        difficultySegment.setLabel(L10n.tr("自动进阶", en: "Auto", ja: "自動"), forSegment: 0)
        difficultySegment.setLabel(L10n.tr("轻松", en: "Casual", ja: "かんたん"), forSegment: 1)
        difficultySegment.setLabel(L10n.tr("进阶", en: "Tricky", ja: "ふつう"), forSegment: 2)
        difficultySegment.setLabel(L10n.tr("大师", en: "Master", ja: "マスター"), forSegment: 3)
    }

    func reloadLanguage() {
        guard isViewLoaded else { return }
        for item in gameButtons {
            if let desc = MiniGameDescriptor.all.first(where: { $0.id == item.id }) {
                item.button.title = desc.title
            }
        }
        comingSoonLabel?.stringValue = L10n.tr("· 更多桌面小游戏敬请期待", en: "· More desktop mini-games coming soon", ja: "· さらにミニゲームを追加予定")
        modeLabel.stringValue = L10n.tr("玩法模式", en: "Mode", ja: "モード")
        modeSegment.setLabel(PetPinballMode.allHands.label, forSegment: 0)
        modeSegment.setLabel(PetPinballMode.lastPaw.label, forSegment: 1)
        difficultyLabel.stringValue = L10n.tr("难度模式", en: "Difficulty", ja: "難易度")
        updateDifficultySegmentLabels()
        guideButton.title = L10n.tr("? 玩法", en: "? Guide", ja: "? 遊び方")
        resetButton.title = L10n.tr("清空纪录", en: "Reset Stats", ja: "記録を消去")
        reloadData()
    }

    func reloadData() {
        guard isViewLoaded else { return }
        for item in gameButtons {
            item.button.style = item.id == selectedGame ? .primary : .secondary
        }
        updateDifficultySegmentLabels()
        let isPinball = (selectedGame == .petPinball)
        let isSlingshot = (selectedGame == .slingshotDefense)
        modeLabel.isHidden = !isPinball
        modeSegment.isHidden = !isPinball
        difficultyLabel.isHidden = isSlingshot
        difficultySegment.isHidden = isSlingshot

        let desc = MiniGameDescriptor.all.first { $0.id == selectedGame } ?? MiniGameDescriptor.all[0]
        titleLabel.stringValue = desc.title
        summaryLabel.stringValue = desc.summary

        switch selectedGame {
        case .hideAndSeek:
            startButton.title = L10n.tr("开始窗口捉迷藏", en: "Play Hide & Seek", ja: "かくれんぼを始める")
            let stats = (recordStore ?? world.miniGameRecords)?.hideAndSeek ?? HideAndSeekStats()
            subtitleLabel.stringValue = L10n.tr(
                "当前下一局难度: \(stats.nextAutoDifficulty.label)",
                en: "Next Auto Difficulty: \(stats.nextAutoDifficulty.label)",
                ja: "次の自動難易度: \(stats.nextAutoDifficulty.label)"
            )
            switch stats.preferredDifficulty {
            case nil: difficultySegment.selectedSegment = 0
            case .standard: difficultySegment.selectedSegment = 1
            case .tricky: difficultySegment.selectedSegment = 2
            case .master: difficultySegment.selectedSegment = 3
            }

            let bestText = stats.bestClearSeconds.map { String(format: "%.1fs", $0) } ?? "--"
            let bestSub = stats.bestClearPetCount > 0
                ? L10n.tr("\(stats.bestClearPetCount) 只全清最快", en: "Best \(stats.bestClearPetCount)-pet clear", ja: "\(stats.bestClearPetCount)匹最速クリア")
                : L10n.tr("尚未完成全清", en: "No full clear yet", ja: "まだ全クリアなし")
            let winText = stats.totalRounds > 0 ? String(format: "%.0f%%", stats.winRate * 100) : "--"
            let winSub = L10n.tr(
                "共 \(stats.totalRounds) 局 · 全清 \(stats.clearedRounds) 局",
                en: "\(stats.totalRounds) rounds · \(stats.clearedRounds) cleared",
                ja: "全 \(stats.totalRounds) 戦 · \(stats.clearedRounds) クリア"
            )
            let streakText = L10n.tr("\(stats.currentStreak) 连胜", en: "\(stats.currentStreak) Streak", ja: "\(stats.currentStreak)連勝")
            let streakSub = L10n.tr("历史最高 \(stats.bestStreak) 连胜", en: "Best streak: \(stats.bestStreak)", ja: "自己ベスト \(stats.bestStreak)連勝")
            let flushText = "\(stats.totalWindowFlushCatches)"
            let flushSub = L10n.tr("单局最多抓获 \(stats.maxFoundInRound) 只", en: "Max caught in 1 round: \(stats.maxFoundInRound)", ja: "1回の最多発見: \(stats.maxFoundInRound) 匹")

            let kpis = [
                (L10n.tr("最快全清", en: "Best Clear", ja: "最速クリア"), bestText, bestSub),
                (L10n.tr("全清胜率", en: "Clear Rate", ja: "クリア率"), winText, winSub),
                (L10n.tr("连胜状态", en: "Win Streak", ja: "連勝記録"), streakText, streakSub),
                (L10n.tr("掀窗抓获", en: "Window Flushes", ja: "窓めくり発見"), flushText, flushSub),
            ]
            for (idx, item) in kpis.enumerated() where idx < kpiCards.count {
                kpiCards[idx].title.stringValue = item.0
                kpiCards[idx].value.stringValue = item.1
                kpiCards[idx].sub.stringValue = item.2
            }

        case .petPinball:
            let stats = (recordStore ?? world.miniGameRecords)?.petPinball ?? PetPinballStats()
            let mode = stats.preferredMode
            modeSegment.selectedSegment = (mode == .allHands) ? 0 : 1
            startButton.title = L10n.tr("开始\(mode.label)", en: "Play \(mode.label)", ja: "\(mode.label)を開始")
            subtitleLabel.stringValue = L10n.tr(
                "\(mode.iconEmoji) \(mode.label) · 下一局难度: \(stats.nextAutoDifficulty.label)",
                en: "\(mode.iconEmoji) \(mode.label) · Next: \(stats.nextAutoDifficulty.label)",
                ja: "\(mode.iconEmoji) \(mode.label) · 次回: \(stats.nextAutoDifficulty.label)"
            )
            switch stats.preferredDifficulty {
            case nil: difficultySegment.selectedSegment = 0
            case .standard: difficultySegment.selectedSegment = 1
            case .tricky: difficultySegment.selectedSegment = 2
            case .master: difficultySegment.selectedSegment = 3
            }

            let kpis: [(String, String, String)]
            switch mode {
            case .allHands:
                let bestText = stats.bestSurvivalSeconds.map { String(format: "%.1fs", $0) } ?? "--"
                let bestSub = stats.bestSurvivalPetCount > 0
                    ? L10n.tr("最高同空 \(stats.bestSurvivalPetCount) 只时创下", en: "With \(stats.bestSurvivalPetCount) pets airborne", ja: "\(stats.bestSurvivalPetCount)匹同時滞空で記録")
                    : L10n.tr("尚无全员护航纪录", en: "No All-Hands run yet", ja: "まだ記録なし")
                let peakText = stats.maxSimultaneousPets > 0
                    ? L10n.tr("\(stats.maxSimultaneousPets) 只", en: "\(stats.maxSimultaneousPets) Pets", ja: "\(stats.maxSimultaneousPets)匹")
                    : "--"
                let peakSub = L10n.tr(
                    "全员 \(stats.allHandsRounds) 局 · 达标连胜 \(stats.currentStreak)",
                    en: "\(stats.allHandsRounds) runs · Streak \(stats.currentStreak)",
                    ja: "全員 \(stats.allHandsRounds) 戦 · 連続達成 \(stats.currentStreak)"
                )
                let comboText = stats.maxBounceCombo > 0 ? "x\(stats.maxBounceCombo)" : "--"
                let comboSub = L10n.tr("累计撞击桌面窗口 \(stats.totalWindowHits) 次", en: "\(stats.totalWindowHits) total window hits", ja: "累計ウィンドウ衝突 \(stats.totalWindowHits) 回")
                let bonkText = "\(stats.totalPetCollisions)"
                let bonkSub = L10n.tr("累计极限擦边救球 \(stats.totalClutchSaves) 次", en: "\(stats.totalClutchSaves) clutch edge saves", ja: "累計ギリギリ救出 \(stats.totalClutchSaves) 回")
                kpis = [
                    (L10n.tr("全员最长坚持", en: "Best All-Hands", ja: "全員最長記録"), bestText, bestSub),
                    (L10n.tr("最高同空", en: "Max Airborne", ja: "最大同時滞空"), peakText, peakSub),
                    (L10n.tr("最高连击", en: "Max Combo", ja: "最大コンボ"), comboText, comboSub),
                    (L10n.tr("宠碰宠总数", en: "Pet Bonks", ja: "仲間同士衝突"), bonkText, bonkSub),
                ]
            case .lastPaw:
                let bestText = stats.bestLastPawSeconds.map { String(format: "%.1fs", $0) } ?? "--"
                let bestSub = stats.bestLastPawPetCount > 0
                    ? L10n.tr("最后团子共 \(stats.lastPawRounds) 局", en: "\(stats.lastPawRounds) Last Paw runs", ja: "最後の1匹 \(stats.lastPawRounds) 戦")
                    : L10n.tr("尚无最后团子纪录", en: "No Last Paw run yet", ja: "まだ記録なし")
                let soloText = stats.bestLastStandingSeconds > 0.05
                    ? String(format: "%.1fs", stats.bestLastStandingSeconds)
                    : "--"
                let soloSub = L10n.tr("残局独苗最长坚持", en: "Longest solo clutch", ja: "残り1匹の最長粘り")
                let reviveText = "\(stats.totalRevives)"
                let reviveSub = L10n.tr("连击满 12 复活返场次数", en: "Buddies revived via +12 combo", ja: "12コンボ復活の累計回数")
                let comboText = stats.maxBounceCombo > 0 ? "x\(stats.maxBounceCombo)" : "--"
                let comboSub = L10n.tr("累计极限擦边救球 \(stats.totalClutchSaves) 次", en: "\(stats.totalClutchSaves) clutch edge saves", ja: "累計ギリギリ救出 \(stats.totalClutchSaves) 回")
                kpis = [
                    (L10n.tr("最后团子最长", en: "Best Last Paw", ja: "最後の1匹最長"), bestText, bestSub),
                    (L10n.tr("残局独撑", en: "Best Solo Clutch", ja: "独り粘り最長"), soloText, soloSub),
                    (L10n.tr("累计复活", en: "Total Revives", ja: "累計復活"), reviveText, reviveSub),
                    (L10n.tr("最高连击", en: "Max Combo", ja: "最大コンボ"), comboText, comboSub),
                ]
            }
            for (idx, item) in kpis.enumerated() where idx < kpiCards.count {
                kpiCards[idx].title.stringValue = item.0
                kpiCards[idx].value.stringValue = item.1
                kpiCards[idx].sub.stringValue = item.2
            }

        case .slingshotDefense:
            startButton.title = L10n.tr("开始弹弓守卫", en: "Play Slingshot", ja: "パチンコ防衛を開始")
            let stats = (recordStore ?? world.miniGameRecords)?.slingshotDefense ?? SlingshotDefenseStats()
            let gradeLabel = stats.bestGrade?.rawValue ?? "-"
            subtitleLabel.stringValue = L10n.tr(
                "共 \(stats.totalRounds) 局 · 最高评级 \(gradeLabel) · 双侧防守 \(stats.dualSideRounds) 局",
                en: "\(stats.totalRounds) runs · Best Grade \(gradeLabel) · Dual-Front \(stats.dualSideRounds)",
                ja: "全 \(stats.totalRounds) 戦 · 最高評価 \(gradeLabel) · 両側防衛 \(stats.dualSideRounds) 戦"
            )

            let bestScoreText = stats.bestScore > 0 ? "\(stats.bestScore)" : "--"
            let bestScoreSub = stats.bestSurvivedSeconds > 0.05
                ? L10n.tr(
                    String(format: "最长守卫 %.0fs · 最佳击退 %d", stats.bestSurvivedSeconds, stats.bestKills),
                    en: String(format: "Best %.0fs · Top %d kills", stats.bestSurvivedSeconds, stats.bestKills),
                    ja: String(format: "最長 %.0fs · 最多撃退 %d", stats.bestSurvivedSeconds, stats.bestKills)
                )
                : L10n.tr("尚未完成守卫对局", en: "No defense run yet", ja: "まだ記録なし")
            let killsText = "\(stats.totalKills)"
            let killsSub = L10n.tr(
                "破铁桶 \(stats.totalBucketShatters) · 气球压杀 \(stats.totalBalloonCrushes)",
                en: "Buckets \(stats.totalBucketShatters) · Balloons \(stats.totalBalloonCrushes)",
                ja: "バケツ破壊 \(stats.totalBucketShatters) · 風船撃破 \(stats.totalBalloonCrushes)"
            )
            let comboText = stats.bestCombo > 0 ? "x\(stats.bestCombo)" : "--"
            let comboSub = L10n.tr(
                "击落补给 \(stats.totalSuppliesPopped) 次",
                en: "\(stats.totalSuppliesPopped) supplies popped",
                ja: "補給撃墜 \(stats.totalSuppliesPopped) 回"
            )
            let specialText = "\(stats.totalSpecialsUsed)"
            let specialSub = stats.dualSideBestScore > 0
                ? L10n.tr("双侧最高 \(stats.dualSideBestScore) 分", en: "Dual-front best: \(stats.dualSideBestScore)", ja: "両側最高 \(stats.dualSideBestScore) 点")
                : L10n.tr("飞行中 ⌥+单击触发体型特技", en: "⌥-click mid-air for specials", ja: "飛行中 ⌥+クリックで特技発動")

            let kpis = [
                (L10n.tr("历史最高分", en: "Best Score", ja: "ハイスコア"), bestScoreText, bestScoreSub),
                (L10n.tr("累计击退", en: "Total Kills", ja: "累計撃退"), killsText, killsSub),
                (L10n.tr("最高连击", en: "Max Combo", ja: "最大コンボ"), comboText, comboSub),
                (L10n.tr("空中特技", en: "Air Specials", ja: "空中特技"), specialText, specialSub),
            ]
            for (idx, item) in kpis.enumerated() where idx < kpiCards.count {
                kpiCards[idx].title.stringValue = item.0
                kpiCards[idx].value.stringValue = item.1
                kpiCards[idx].sub.stringValue = item.2
            }
        }

        applyStaticTheme()
        rebuildSectionBarAndContent()
    }

    func applyTheme() {
        guard isViewLoaded else { return }
        applyStaticTheme()
        rebuildSectionBarAndContent()
    }

    private func applyStaticTheme() {
        let p = AppearanceManager.shared.palette
        titleLabel.textColor = p.textPrimary
        subtitleLabel.textColor = p.primaryBtnBg
        summaryLabel.textColor = p.textSecondary
        modeLabel.textColor = p.textSecondary
        difficultyLabel.textColor = p.textSecondary

        for sub in gameSelector.arrangedSubviews where sub.tag == 901 {
            (sub as? NSTextField)?.textColor = p.textSecondary
        }
        for card in kpiCards {
            card.title.textColor = p.textSecondary
            card.value.textColor = p.textPrimary
            card.sub.textColor = p.textSecondary
            card.panel.needsDisplay = true
        }
        headerCard.needsDisplay = true
        recordsPanel.needsDisplay = true
        leaderboardTabButton.needsDisplay = true
        recentTabButton.needsDisplay = true
    }

    // MARK: - Section Tabs, Filter Bar & Content Builder

    private func rebuildSectionBarAndContent() {
        let hideStats = (recordStore ?? world.miniGameRecords)?.hideAndSeek ?? HideAndSeekStats()
        let pinballStats = (recordStore ?? world.miniGameRecords)?.petPinball ?? PetPinballStats()
        let slingshotStats = (recordStore ?? world.miniGameRecords)?.slingshotDefense ?? SlingshotDefenseStats()

        let leaderCount: Int
        let recentCount: Int
        switch selectedGame {
        case .hideAndSeek:
            leaderCount = hideStats.rankedPetStats.count
            recentCount = hideStats.recentRounds.count
        case .petPinball:
            leaderCount = pinballStats.rankedPetStats.count
            recentCount = pinballStats.recentRounds.count
        case .slingshotDefense:
            leaderCount = slingshotStats.rankedPetStats.count
            recentCount = slingshotStats.recentRounds.count
        }

        leaderboardTabButton.title = L10n.tr("🏆 排行榜", en: "🏆 Leaderboard", ja: "🏆 ランキング")
        leaderboardTabButton.count = leaderCount
        leaderboardTabButton.isSelected = (selectedSectionTab == .leaderboard)

        recentTabButton.title = L10n.tr("📜 最近战绩", en: "📜 Recent Runs", ja: "📜 最近の戦績")
        recentTabButton.count = recentCount
        recentTabButton.isSelected = (selectedSectionTab == .recentRounds)

        rebuildFilterChips()

        scrollStack.arrangedSubviews.forEach {
            scrollStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        switch (selectedGame, selectedSectionTab) {
        case (.hideAndSeek, .leaderboard):
            buildHideLeaderboard(stats: hideStats)
        case (.hideAndSeek, .recentRounds):
            buildHideRecentRounds(stats: hideStats)
        case (.petPinball, .leaderboard):
            buildPinballLeaderboard(stats: pinballStats)
        case (.petPinball, .recentRounds):
            buildPinballRecentRounds(stats: pinballStats)
        case (.slingshotDefense, .leaderboard):
            buildSlingshotLeaderboard(stats: slingshotStats)
        case (.slingshotDefense, .recentRounds):
            buildSlingshotRecentRounds(stats: slingshotStats)
        }

        // Scroll back to top smoothly when switching sections/filters
        scrollView.contentView.scroll(to: .zero)
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private func rebuildFilterChips() {
        filterStack.arrangedSubviews.forEach {
            filterStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        switch (selectedGame, selectedSectionTab) {
        case (.petPinball, .leaderboard):
            for option in PinballLeaderboardSort.allCases {
                let chip = PixelChipButton(
                    title: option.title,
                    isSelected: option == pinballLeaderboardSort,
                    target: self,
                    action: #selector(filterChipClicked(_:))
                )
                chip.tag = option.rawValue
                filterStack.addArrangedSubview(chip)
            }
        case (.hideAndSeek, .leaderboard):
            for option in HideLeaderboardSort.allCases {
                let chip = PixelChipButton(
                    title: option.title,
                    isSelected: option == hideLeaderboardSort,
                    target: self,
                    action: #selector(filterChipClicked(_:))
                )
                chip.tag = option.rawValue
                filterStack.addArrangedSubview(chip)
            }
        case (.slingshotDefense, .leaderboard):
            for option in SlingshotLeaderboardSort.allCases {
                let chip = PixelChipButton(
                    title: option.title,
                    isSelected: option == slingshotLeaderboardSort,
                    target: self,
                    action: #selector(filterChipClicked(_:))
                )
                chip.tag = option.rawValue
                filterStack.addArrangedSubview(chip)
            }
        case (.petPinball, .recentRounds):
            for option in PinballRecentFilter.allCases {
                let chip = PixelChipButton(
                    title: option.title,
                    isSelected: option == pinballRecentFilter,
                    target: self,
                    action: #selector(filterChipClicked(_:))
                )
                chip.tag = option.rawValue
                filterStack.addArrangedSubview(chip)
            }
        case (.hideAndSeek, .recentRounds):
            for option in HideRecentFilter.allCases {
                let chip = PixelChipButton(
                    title: option.title,
                    isSelected: option == hideRecentFilter,
                    target: self,
                    action: #selector(filterChipClicked(_:))
                )
                chip.tag = option.rawValue
                filterStack.addArrangedSubview(chip)
            }
        case (.slingshotDefense, .recentRounds):
            for option in SlingshotRecentFilter.allCases {
                let chip = PixelChipButton(
                    title: option.title,
                    isSelected: option == slingshotRecentFilter,
                    target: self,
                    action: #selector(filterChipClicked(_:))
                )
                chip.tag = option.rawValue
                filterStack.addArrangedSubview(chip)
            }
        }
    }

    // MARK: - Pinball Leaderboard

    private func buildPinballLeaderboard(stats: PetPinballStats) {
        let ranked = Self.sortedPinballPetStats(Array(stats.petStats.values), by: pinballLeaderboardSort)
        let kingID = stats.airborneKingPetStat?.petID
        let bumperID = stats.bumperChampPetStat?.petID

        guard !ranked.isEmpty else {
            addEmptyState(L10n.tr(
                "还没有弹珠台对局记录，点上方按钮来一局吧！",
                en: "No pinball runs yet—click Play above to start!",
                ja: "まだ記録がありません。上のボタンからピンボールを始めましょう！"
            ))
            return
        }

        let maxAirborne = max(0.1, ranked.map(\.totalAirborneSeconds).max() ?? 1.0)
        let maxBest = max(0.1, ranked.map(\.bestAirborneSeconds).max() ?? 1.0)
        let maxWindowHits = max(1, ranked.map(\.windowHits).max() ?? 1)
        let maxBonks = max(1, ranked.map(\.petCollisions).max() ?? 1)

        // Top 3 Podium Strip
        let showPodium = ranked.count >= 3
        if showPodium {
            let podiumStack = NSStackView()
            podiumStack.orientation = .horizontal
            podiumStack.distribution = .fillEqually
            podiumStack.spacing = 10
            for idx in 0..<3 {
                let item = ranked[idx]
                let card = makePinballPodiumCard(
                    rank: idx + 1,
                    item: item,
                    isKing: item.petID == kingID,
                    isBumper: item.petID == bumperID
                )
                podiumStack.addArrangedSubview(card)
            }
            scrollStack.addArrangedSubview(podiumStack)
            podiumStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
        }

        let tableItems = showPodium ? Array(ranked.dropFirst(3).prefix(15)) : Array(ranked.prefix(15))
        guard !tableItems.isEmpty else { return }

        let barHeaderTitle: String = {
            switch pinballLeaderboardSort {
            case .overall: return L10n.tr("累计滞空", en: "Total Air", ja: "累計滞空")
            case .airborne: return L10n.tr("最佳单局", en: "Best Run", ja: "自己ベスト")
            case .windowHits: return L10n.tr("撞窗次数", en: "Win Hits", ja: "窓衝突")
            case .bonks: return L10n.tr("互撞次数", en: "Bonks", ja: "仲間衝突")
            }
        }()

        let header = makeTableHeaderRow(columns: [
            (L10n.tr("排名", en: "#", ja: "順位"), 36, .left),
            (L10n.tr("宠物伙伴", en: "Pet", ja: "パートナー"), nil, .left),
            (L10n.tr("出战", en: "Runs", ja: "出戦"), 48, .right),
            (barHeaderTitle, 134, .left),
            (L10n.tr("最佳单局", en: "Best", ja: "ベスト"), 66, .right),
            (L10n.tr("撞窗 / 互撞", en: "Win / Bonk", ja: "窓 / 衝突"), 82, .right),
        ])
        scrollStack.addArrangedSubview(header)
        header.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true

        let listStack = NSStackView()
        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 4

        let startRank = showPodium ? 4 : 1
        for (offset, item) in tableItems.enumerated() {
            let rank = startRank + offset
            let barRatio: CGFloat
            let barValueText: String
            let barAccent: NSColor
            switch pinballLeaderboardSort {
            case .overall:
                barRatio = CGFloat(item.totalAirborneSeconds / maxAirborne)
                barValueText = String(format: "%.1fs", item.totalAirborneSeconds)
                barAccent = hex("EFA137")
            case .airborne:
                barRatio = CGFloat(item.bestAirborneSeconds / maxBest)
                barValueText = String(format: "%.1fs", item.bestAirborneSeconds)
                barAccent = hex("14B8A6")
            case .windowHits:
                barRatio = CGFloat(Double(item.windowHits) / Double(maxWindowHits))
                barValueText = "\(item.windowHits)"
                barAccent = hex("3B82F6")
            case .bonks:
                barRatio = CGFloat(Double(item.petCollisions) / Double(maxBonks))
                barValueText = "\(item.petCollisions)"
                barAccent = hex("EF4444")
            }

            let row = makePinballLeaderboardRow(
                rank: rank,
                item: item,
                isKing: item.petID == kingID,
                isBumper: item.petID == bumperID,
                barRatio: barRatio,
                barValueText: barValueText,
                barAccent: barAccent,
                isZebra: offset % 2 == 1
            )
            listStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
        }

        scrollStack.addArrangedSubview(listStack)
        listStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
    }

    private func makePinballPodiumCard(rank: Int, item: PetPinballPetStat, isKing: Bool, isBumper: Bool) -> NSView {
        let p = AppearanceManager.shared.palette
        let style = podiumStyle(for: rank, isDark: p.isDark)
        let card = PixelSubCardView(fill: style.fill, border: style.border, accentStripe: style.accent)

        let rankPill = PixelBadgeView(
            text: "#\(rank)",
            fill: style.accent,
            textColor: style.rankText,
            border: p.border
        )

        let topRow = NSStackView()
        topRow.orientation = .horizontal
        topRow.spacing = 4
        topRow.alignment = .centerY
        topRow.addArrangedSubview(rankPill)
        let topSpacer = NSView()
        topSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        topRow.addArrangedSubview(topSpacer)
        if isKing {
            topRow.addArrangedSubview(makeRoleBadge(L10n.tr("👑 滞空王", en: "👑 Air King", ja: "👑 滞空王"), accent: hex("F59E0B")))
        }
        if isBumper {
            topRow.addArrangedSubview(makeRoleBadge(L10n.tr("💥 碰碰车", en: "💥 Bonk", ja: "💥 衝突王"), accent: hex("EF4444")))
        }

        let portrait = MiniGamePetThumbView(sprite: Self.resolvePetSprite(for: item.petID, in: world))
        portrait.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            portrait.widthAnchor.constraint(equalToConstant: 38),
            portrait.heightAnchor.constraint(equalToConstant: 38),
        ])

        let nameLbl = NSTextField(labelWithString: displayName(for: item.petID))
        nameLbl.font = .systemFont(ofSize: 13, weight: .bold)
        nameLbl.textColor = p.textPrimary
        nameLbl.lineBreakMode = .byTruncatingTail
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let (primaryVal, primaryUnit): (String, String) = {
            switch pinballLeaderboardSort {
            case .overall:
                return (String(format: "%.1fs", item.totalAirborneSeconds), L10n.tr("累计滞空", en: "total air", ja: "累計滞空"))
            case .airborne:
                return (String(format: "%.1fs", item.bestAirborneSeconds), L10n.tr("最佳单局", en: "best run", ja: "自己ベスト"))
            case .windowHits:
                return ("\(item.windowHits)", L10n.tr("次撞窗", en: "win hits", ja: "回窓衝突"))
            case .bonks:
                return ("\(item.petCollisions)", L10n.tr("次互撞", en: "bonks", ja: "回仲間衝突"))
            }
        }()

        let metricLbl = NSTextField(labelWithString: primaryVal)
        metricLbl.font = .monospacedDigitSystemFont(ofSize: 17, weight: .bold)
        metricLbl.textColor = p.textPrimary

        let unitLbl = NSTextField(labelWithString: primaryUnit)
        unitLbl.font = .systemFont(ofSize: 10, weight: .medium)
        unitLbl.textColor = p.textSecondary

        let metricRow = NSStackView(views: [metricLbl, unitLbl])
        metricRow.orientation = .horizontal
        metricRow.spacing = 4
        metricRow.alignment = .firstBaseline

        let infoStack = NSStackView(views: [nameLbl, metricRow])
        infoStack.orientation = .vertical
        infoStack.alignment = .leading
        infoStack.spacing = 2

        let bodyRow = NSStackView(views: [portrait, infoStack])
        bodyRow.orientation = .horizontal
        bodyRow.spacing = 8
        bodyRow.alignment = .centerY

        let subLbl = NSTextField(labelWithString: L10n.tr(
            String(format: "%d 局 · 最佳 %.1fs · 撞窗 %d · 互撞 %d",
                   item.roundsPlayed, item.bestAirborneSeconds, item.windowHits, item.petCollisions),
            en: String(format: "%d runs · best %.1fs · win %d · bonk %d",
                       item.roundsPlayed, item.bestAirborneSeconds, item.windowHits, item.petCollisions),
            ja: String(format: "%d 戦 · 最高 %.1fs · 窓 %d · 衝突 %d",
                       item.roundsPlayed, item.bestAirborneSeconds, item.windowHits, item.petCollisions)
        ))
        subLbl.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
        subLbl.textColor = p.textSecondary
        subLbl.lineBreakMode = .byTruncatingTail

        let inner = NSStackView(views: [topRow, bodyRow, subLbl])
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 6
        inner.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            inner.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            inner.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            inner.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -9),
            topRow.widthAnchor.constraint(equalTo: inner.widthAnchor),
            bodyRow.widthAnchor.constraint(equalTo: inner.widthAnchor),
            subLbl.widthAnchor.constraint(equalTo: inner.widthAnchor),
        ])
        return card
    }

    private func makePinballLeaderboardRow(
        rank: Int,
        item: PetPinballPetStat,
        isKing: Bool,
        isBumper: Bool,
        barRatio: CGFloat,
        barValueText: String,
        barAccent: NSColor,
        isZebra: Bool
    ) -> NSView {
        let p = AppearanceManager.shared.palette
        let rowBg = PixelRowView(isZebra: isZebra, showsBorder: false)

        let rankLbl = NSTextField(labelWithString: "#\(rank)")
        rankLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        rankLbl.textColor = p.textSecondary
        rankLbl.widthAnchor.constraint(equalToConstant: 36).isActive = true

        let portrait = MiniGamePetThumbView(sprite: Self.resolvePetSprite(for: item.petID, in: world))
        portrait.widthAnchor.constraint(equalToConstant: 24).isActive = true
        portrait.heightAnchor.constraint(equalToConstant: 24).isActive = true

        let nameLbl = NSTextField(labelWithString: displayName(for: item.petID))
        nameLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        nameLbl.textColor = p.textPrimary
        nameLbl.lineBreakMode = .byTruncatingTail
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let petGroup = NSStackView(views: [portrait, nameLbl])
        petGroup.orientation = .horizontal
        petGroup.spacing = 8
        petGroup.alignment = .centerY
        if isKing {
            petGroup.addArrangedSubview(makeRoleBadge(L10n.tr("👑 滞空王", en: "👑 Air King", ja: "👑 滞空王"), accent: hex("F59E0B")))
        }
        if isBumper {
            petGroup.addArrangedSubview(makeRoleBadge(L10n.tr("💥 碰碰车", en: "💥 Bonk", ja: "💥 衝突王"), accent: hex("EF4444")))
        }
        let petSpacer = NSView()
        petSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        petGroup.addArrangedSubview(petSpacer)

        let runsLbl = NSTextField(labelWithString: L10n.tr("\(item.roundsPlayed)局", en: "\(item.roundsPlayed)", ja: "\(item.roundsPlayed)戦"))
        runsLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        runsLbl.textColor = p.textSecondary
        runsLbl.alignment = .right
        runsLbl.widthAnchor.constraint(equalToConstant: 48).isActive = true

        let barContainer = makeMetricBarCell(valueText: barValueText, ratio: barRatio, accent: barAccent, width: 134)

        let bestLbl = NSTextField(labelWithString: String(format: "%.1fs", item.bestAirborneSeconds))
        bestLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        bestLbl.textColor = p.textPrimary
        bestLbl.alignment = .right
        bestLbl.widthAnchor.constraint(equalToConstant: 66).isActive = true

        let hitsLbl = NSTextField(labelWithString: "\(item.windowHits) / \(item.petCollisions)")
        hitsLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        hitsLbl.textColor = p.textSecondary
        hitsLbl.alignment = .right
        hitsLbl.widthAnchor.constraint(equalToConstant: 82).isActive = true

        let hStack = NSStackView(views: [rankLbl, petGroup, runsLbl, barContainer, bestLbl, hitsLbl])
        hStack.orientation = .horizontal
        hStack.spacing = 10
        hStack.alignment = .centerY
        hStack.translatesAutoresizingMaskIntoConstraints = false
        rowBg.addSubview(hStack)
        NSLayoutConstraint.activate([
            hStack.leadingAnchor.constraint(equalTo: rowBg.leadingAnchor, constant: 10),
            hStack.trailingAnchor.constraint(equalTo: rowBg.trailingAnchor, constant: -10),
            hStack.topAnchor.constraint(equalTo: rowBg.topAnchor, constant: 6),
            hStack.bottomAnchor.constraint(equalTo: rowBg.bottomAnchor, constant: -6),
        ])
        return rowBg
    }

    // MARK: - Hide & Seek Leaderboard

    private func buildHideLeaderboard(stats: HideAndSeekStats) {
        let ranked = Self.sortedHidePetStats(Array(stats.petStats.values), by: hideLeaderboardSort)
        let kingID = stats.hideKingPetStat?.petID
        let exposedID = stats.mostExposedPetStat?.petID

        guard !ranked.isEmpty else {
            addEmptyState(L10n.tr(
                "还没有捉迷藏对局记录，点上方「开始窗口捉迷藏」来一局吧！",
                en: "No rounds recorded yet—click Play Hide & Seek above to start!",
                ja: "まだ記録がありません。上のボタンからかくれんぼを始めましょう！"
            ))
            return
        }

        let maxAvg = max(0.1, ranked.map(\.averageHiddenSeconds).max() ?? 1.0)
        let showPodium = ranked.count >= 3
        if showPodium {
            let podiumStack = NSStackView()
            podiumStack.orientation = .horizontal
            podiumStack.distribution = .fillEqually
            podiumStack.spacing = 10
            for idx in 0..<3 {
                let item = ranked[idx]
                let card = makeHidePodiumCard(
                    rank: idx + 1,
                    item: item,
                    isKing: item.petID == kingID,
                    isExposed: item.petID == exposedID
                )
                podiumStack.addArrangedSubview(card)
            }
            scrollStack.addArrangedSubview(podiumStack)
            podiumStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
        }

        let tableItems = showPodium ? Array(ranked.dropFirst(3).prefix(15)) : Array(ranked.prefix(15))
        guard !tableItems.isEmpty else { return }

        let barHeaderTitle: String = {
            switch hideLeaderboardSort {
            case .overall, .escapeRate: return L10n.tr("逃脱率", en: "Escape Rate", ja: "逃走率")
            case .avgDuration: return L10n.tr("均藏身时长", en: "Avg Hidden", ja: "平均隠れ時間")
            }
        }()

        let header = makeTableHeaderRow(columns: [
            (L10n.tr("排名", en: "#", ja: "順位"), 36, .left),
            (L10n.tr("宠物伙伴", en: "Pet", ja: "パートナー"), nil, .left),
            (L10n.tr("藏身", en: "Hid", ja: "隠れ"), 48, .right),
            (barHeaderTitle, 134, .left),
            (L10n.tr("均时长", en: "Avg", ja: "平均"), 66, .right),
            (L10n.tr("最快被抓", en: "Fastest", ja: "最速発見"), 78, .right),
        ])
        scrollStack.addArrangedSubview(header)
        header.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true

        let listStack = NSStackView()
        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 4

        let startRank = showPodium ? 4 : 1
        for (offset, item) in tableItems.enumerated() {
            let rank = startRank + offset
            let barRatio: CGFloat
            let barValueText: String
            let barAccent: NSColor
            switch hideLeaderboardSort {
            case .overall, .escapeRate:
                barRatio = CGFloat(item.escapeRate)
                barValueText = String(format: "%.0f%% (%d)", item.escapeRate * 100, item.escapedCount)
                barAccent = hex("10B981")
            case .avgDuration:
                barRatio = CGFloat(item.averageHiddenSeconds / maxAvg)
                barValueText = String(format: "%.1fs", item.averageHiddenSeconds)
                barAccent = hex("EFA137")
            }

            let row = makeHideLeaderboardRow(
                rank: rank,
                item: item,
                isKing: item.petID == kingID,
                isExposed: item.petID == exposedID,
                barRatio: barRatio,
                barValueText: barValueText,
                barAccent: barAccent,
                isZebra: offset % 2 == 1
            )
            listStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
        }

        scrollStack.addArrangedSubview(listStack)
        listStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
    }

    private func makeHidePodiumCard(rank: Int, item: HideAndSeekPetStat, isKing: Bool, isExposed: Bool) -> NSView {
        let p = AppearanceManager.shared.palette
        let style = podiumStyle(for: rank, isDark: p.isDark)
        let card = PixelSubCardView(fill: style.fill, border: style.border, accentStripe: style.accent)

        let rankPill = PixelBadgeView(
            text: "#\(rank)",
            fill: style.accent,
            textColor: style.rankText,
            border: p.border
        )

        let topRow = NSStackView()
        topRow.orientation = .horizontal
        topRow.spacing = 4
        topRow.alignment = .centerY
        topRow.addArrangedSubview(rankPill)
        let topSpacer = NSView()
        topSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        topRow.addArrangedSubview(topSpacer)
        if isKing {
            topRow.addArrangedSubview(makeRoleBadge(L10n.tr("👑 躲猫猫王", en: "👑 Hide King", ja: "👑 隠れ王"), accent: hex("F59E0B")))
        } else if isExposed {
            topRow.addArrangedSubview(makeRoleBadge(L10n.tr("👀 露馅王", en: "👀 Spotted", ja: "👀 見つかり王"), accent: hex("6366F1")))
        }

        let portrait = MiniGamePetThumbView(sprite: Self.resolvePetSprite(for: item.petID, in: world))
        portrait.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            portrait.widthAnchor.constraint(equalToConstant: 38),
            portrait.heightAnchor.constraint(equalToConstant: 38),
        ])

        let nameLbl = NSTextField(labelWithString: displayName(for: item.petID))
        nameLbl.font = .systemFont(ofSize: 13, weight: .bold)
        nameLbl.textColor = p.textPrimary
        nameLbl.lineBreakMode = .byTruncatingTail
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let (primaryVal, primaryUnit): (String, String) = {
            switch hideLeaderboardSort {
            case .overall, .escapeRate:
                return (String(format: "%.0f%%", item.escapeRate * 100), L10n.tr("逃脱率", en: "escape", ja: "逃走率"))
            case .avgDuration:
                return (String(format: "%.1fs", item.averageHiddenSeconds), L10n.tr("均藏身", en: "avg hide", ja: "平均隠れ"))
            }
        }()

        let metricLbl = NSTextField(labelWithString: primaryVal)
        metricLbl.font = .monospacedDigitSystemFont(ofSize: 17, weight: .bold)
        metricLbl.textColor = p.textPrimary

        let unitLbl = NSTextField(labelWithString: primaryUnit)
        unitLbl.font = .systemFont(ofSize: 10, weight: .medium)
        unitLbl.textColor = p.textSecondary

        let metricRow = NSStackView(views: [metricLbl, unitLbl])
        metricRow.orientation = .horizontal
        metricRow.spacing = 4
        metricRow.alignment = .firstBaseline

        let infoStack = NSStackView(views: [nameLbl, metricRow])
        infoStack.orientation = .vertical
        infoStack.alignment = .leading
        infoStack.spacing = 2

        let bodyRow = NSStackView(views: [portrait, infoStack])
        bodyRow.orientation = .horizontal
        bodyRow.spacing = 8
        bodyRow.alignment = .centerY

        let fastText = item.fastestCaughtSeconds.map { String(format: "%.1fs", $0) } ?? "--"
        let subLbl = NSTextField(labelWithString: L10n.tr(
            String(format: "藏身 %d · 逃脱 %d · 均 %.1fs · 最快 %@",
                   item.roundsHidden, item.escapedCount, item.averageHiddenSeconds, fastText),
            en: String(format: "Hid %d · Esc %d · Avg %.1fs · Fast %@",
                       item.roundsHidden, item.escapedCount, item.averageHiddenSeconds, fastText),
            ja: String(format: "隠れ %d · 逃走 %d · 平均 %.1fs · 最速 %@",
                       item.roundsHidden, item.escapedCount, item.averageHiddenSeconds, fastText)
        ))
        subLbl.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
        subLbl.textColor = p.textSecondary
        subLbl.lineBreakMode = .byTruncatingTail

        let inner = NSStackView(views: [topRow, bodyRow, subLbl])
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 6
        inner.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            inner.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            inner.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            inner.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -9),
            topRow.widthAnchor.constraint(equalTo: inner.widthAnchor),
            bodyRow.widthAnchor.constraint(equalTo: inner.widthAnchor),
            subLbl.widthAnchor.constraint(equalTo: inner.widthAnchor),
        ])
        return card
    }

    private func makeHideLeaderboardRow(
        rank: Int,
        item: HideAndSeekPetStat,
        isKing: Bool,
        isExposed: Bool,
        barRatio: CGFloat,
        barValueText: String,
        barAccent: NSColor,
        isZebra: Bool
    ) -> NSView {
        let p = AppearanceManager.shared.palette
        let rowBg = PixelRowView(isZebra: isZebra, showsBorder: false)

        let rankLbl = NSTextField(labelWithString: "#\(rank)")
        rankLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        rankLbl.textColor = p.textSecondary
        rankLbl.widthAnchor.constraint(equalToConstant: 36).isActive = true

        let portrait = MiniGamePetThumbView(sprite: Self.resolvePetSprite(for: item.petID, in: world))
        portrait.widthAnchor.constraint(equalToConstant: 24).isActive = true
        portrait.heightAnchor.constraint(equalToConstant: 24).isActive = true

        let nameLbl = NSTextField(labelWithString: displayName(for: item.petID))
        nameLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        nameLbl.textColor = p.textPrimary
        nameLbl.lineBreakMode = .byTruncatingTail
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let petGroup = NSStackView(views: [portrait, nameLbl])
        petGroup.orientation = .horizontal
        petGroup.spacing = 8
        petGroup.alignment = .centerY
        if isKing {
            petGroup.addArrangedSubview(makeRoleBadge(L10n.tr("👑 躲猫猫王", en: "👑 Hide King", ja: "👑 隠れ王"), accent: hex("F59E0B")))
        } else if isExposed {
            petGroup.addArrangedSubview(makeRoleBadge(L10n.tr("👀 露馅王", en: "👀 Spotted", ja: "👀 見つかり王"), accent: hex("6366F1")))
        }
        let petSpacer = NSView()
        petSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        petGroup.addArrangedSubview(petSpacer)

        let hidLbl = NSTextField(labelWithString: L10n.tr("\(item.roundsHidden)次", en: "\(item.roundsHidden)", ja: "\(item.roundsHidden)回"))
        hidLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        hidLbl.textColor = p.textSecondary
        hidLbl.alignment = .right
        hidLbl.widthAnchor.constraint(equalToConstant: 48).isActive = true

        let barContainer = makeMetricBarCell(valueText: barValueText, ratio: barRatio, accent: barAccent, width: 134)

        let avgLbl = NSTextField(labelWithString: String(format: "%.1fs", item.averageHiddenSeconds))
        avgLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        avgLbl.textColor = p.textPrimary
        avgLbl.alignment = .right
        avgLbl.widthAnchor.constraint(equalToConstant: 66).isActive = true

        let fastLbl = NSTextField(labelWithString: item.fastestCaughtSeconds.map { String(format: "%.1fs", $0) } ?? "--")
        fastLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        fastLbl.textColor = p.textSecondary
        fastLbl.alignment = .right
        fastLbl.widthAnchor.constraint(equalToConstant: 78).isActive = true

        let hStack = NSStackView(views: [rankLbl, petGroup, hidLbl, barContainer, avgLbl, fastLbl])
        hStack.orientation = .horizontal
        hStack.spacing = 10
        hStack.alignment = .centerY
        hStack.translatesAutoresizingMaskIntoConstraints = false
        rowBg.addSubview(hStack)
        NSLayoutConstraint.activate([
            hStack.leadingAnchor.constraint(equalTo: rowBg.leadingAnchor, constant: 10),
            hStack.trailingAnchor.constraint(equalTo: rowBg.trailingAnchor, constant: -10),
            hStack.topAnchor.constraint(equalTo: rowBg.topAnchor, constant: 6),
            hStack.bottomAnchor.constraint(equalTo: rowBg.bottomAnchor, constant: -6),
        ])
        return rowBg
    }

    // MARK: - Pinball Recent Rounds

    private func buildPinballRecentRounds(stats: PetPinballStats) {
        let filtered = Self.filteredPinballRounds(stats.recentRounds, by: pinballRecentFilter)
        guard !filtered.isEmpty else {
            let msg = stats.recentRounds.isEmpty
                ? L10n.tr("暂无弹珠台对局战绩，来一局试试吧！", en: "No recent pinball rounds yet.", ja: "ピンボールの戦績はまだありません。")
                : L10n.tr("当前筛选模式下暂无战绩记录。", en: "No rounds match the selected mode filter.", ja: "このモードの戦績はまだありません。")
            addEmptyState(msg)
            return
        }

        let p = AppearanceManager.shared.palette
        let listStack = NSStackView()
        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 6

        for (idx, rec) in filtered.enumerated() {
            let rowBg = PixelRowView(isZebra: idx % 2 == 1, showsBorder: true)
            let gradeStamp = PixelGradeBadgeView(grade: rec.grade)
            gradeStamp.widthAnchor.constraint(equalToConstant: 28).isActive = true
            gradeStamp.heightAnchor.constraint(equalToConstant: 28).isActive = true

            // Top line: mode badge + difficulty badge + headline + NEW BEST
            let modeAccent = rec.mode == .lastPaw ? hex("E59A34") : hex("14B8A6")
            let modeBadge = PixelBadgeView(
                text: "\(rec.mode.iconEmoji) \(rec.mode.label)",
                fill: modeAccent.withAlphaComponent(p.isDark ? 0.24 : 0.18),
                textColor: p.isDark ? modeAccent : p.textPrimary,
                border: modeAccent.withAlphaComponent(0.65)
            )
            let diffBadge = PixelBadgeView(
                text: rec.difficulty.label,
                fill: p.textSecondary.withAlphaComponent(p.isDark ? 0.18 : 0.12),
                textColor: p.textSecondary,
                border: p.textSecondary.withAlphaComponent(0.32)
            )
            let headline = NSTextField(labelWithString: L10n.tr(
                String(format: "坚持 %.1fs", rec.survivalSeconds),
                en: String(format: "Survived %.1fs", rec.survivalSeconds),
                ja: String(format: "生存 %.1fs", rec.survivalSeconds)
            ))
            headline.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            headline.textColor = p.textPrimary

            let topLine = NSStackView(views: [modeBadge, diffBadge, headline])
            topLine.orientation = .horizontal
            topLine.spacing = 6
            topLine.alignment = .centerY
            if rec.isNewBest {
                topLine.addArrangedSubview(PixelBadgeView(
                    text: "★ NEW BEST",
                    fill: hex("F59E0B"),
                    textColor: hex("2A1710"),
                    border: p.border
                ))
            }

            // Bottom line: secondary telemetry
            let reviveText = rec.revives > 0
                ? L10n.tr(" · 复活 \(rec.revives)", en: " · Revives \(rec.revives)", ja: " · 復活 \(rec.revives)")
                : ""
            let subLine = NSTextField(labelWithString: L10n.tr(
                "同空 \(rec.peakAirbornePets)/\(rec.totalPets) · 连击 x\(rec.maxCombo) · 撞窗 \(rec.windowHits) · 互撞 \(rec.petCollisions)\(reviveText)",
                en: "Peak \(rec.peakAirbornePets)/\(rec.totalPets) · Combo x\(rec.maxCombo) · Win \(rec.windowHits) · Bonks \(rec.petCollisions)\(reviveText)",
                ja: "同時 \(rec.peakAirbornePets)/\(rec.totalPets) · コンボ x\(rec.maxCombo) · 窓 \(rec.windowHits) · 衝突 \(rec.petCollisions)\(reviveText)"
            ))
            subLine.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            subLine.textColor = p.textSecondary
            subLine.lineBreakMode = .byTruncatingTail

            let middleStack = NSStackView(views: [topLine, subLine])
            middleStack.orientation = .vertical
            middleStack.alignment = .leading
            middleStack.spacing = 4
            middleStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            let spacer = NSView()
            spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

            let hStack = NSStackView(views: [gradeStamp, middleStack, spacer])
            hStack.orientation = .horizontal
            hStack.spacing = 10
            hStack.alignment = .centerY

            if let mvpID = rec.mvpPetID {
                hStack.addArrangedSubview(makeMvpCapsule(petID: mvpID))
            }

            let dateLbl = NSTextField(labelWithString: Self.dateFormatter.string(from: rec.playedAt))
            dateLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            dateLbl.textColor = p.textMuted
            dateLbl.alignment = .right
            dateLbl.widthAnchor.constraint(equalToConstant: 74).isActive = true
            hStack.addArrangedSubview(dateLbl)

            hStack.translatesAutoresizingMaskIntoConstraints = false
            rowBg.addSubview(hStack)
            NSLayoutConstraint.activate([
                hStack.leadingAnchor.constraint(equalTo: rowBg.leadingAnchor, constant: 10),
                hStack.trailingAnchor.constraint(equalTo: rowBg.trailingAnchor, constant: -10),
                hStack.topAnchor.constraint(equalTo: rowBg.topAnchor, constant: 8),
                hStack.bottomAnchor.constraint(equalTo: rowBg.bottomAnchor, constant: -8),
            ])
            listStack.addArrangedSubview(rowBg)
            rowBg.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
        }

        scrollStack.addArrangedSubview(listStack)
        listStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
    }

    // MARK: - Hide & Seek Recent Rounds

    private func buildHideRecentRounds(stats: HideAndSeekStats) {
        let filtered = Self.filteredHideRounds(stats.recentRounds, by: hideRecentFilter)
        guard !filtered.isEmpty else {
            let msg = stats.recentRounds.isEmpty
                ? L10n.tr("暂无捉迷藏对局战绩。", en: "No recent Hide & Seek rounds yet.", ja: "かくれんぼの戦績はまだありません。")
                : L10n.tr("暂无全清记录，加油挑战全清吧！", en: "No full-clear rounds yet.", ja: "全クリア戦績はまだありません。")
            addEmptyState(msg)
            return
        }

        let p = AppearanceManager.shared.palette
        let listStack = NSStackView()
        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 6

        for (idx, rec) in filtered.enumerated() {
            let rowBg = PixelRowView(isZebra: idx % 2 == 1, showsBorder: true)
            let gradeStamp = PixelGradeBadgeView(grade: rec.grade)
            gradeStamp.widthAnchor.constraint(equalToConstant: 28).isActive = true
            gradeStamp.heightAnchor.constraint(equalToConstant: 28).isActive = true

            let statusAccent = rec.cleared ? hex("10B981") : p.textSecondary
            let statusText = rec.cleared
                ? L10n.tr("全清 \(rec.foundPets)/\(rec.totalPets)", en: "Cleared \(rec.foundPets)/\(rec.totalPets)", ja: "クリア \(rec.foundPets)/\(rec.totalPets)")
                : L10n.tr("找到 \(rec.foundPets)/\(rec.totalPets)", en: "Found \(rec.foundPets)/\(rec.totalPets)", ja: "発見 \(rec.foundPets)/\(rec.totalPets)")
            let statusBadge = PixelBadgeView(
                text: statusText,
                fill: statusAccent.withAlphaComponent(p.isDark ? 0.24 : 0.16),
                textColor: p.isDark ? statusAccent : p.textPrimary,
                border: statusAccent.withAlphaComponent(0.55)
            )
            let diffBadge = PixelBadgeView(
                text: rec.difficulty.label,
                fill: p.textSecondary.withAlphaComponent(p.isDark ? 0.18 : 0.12),
                textColor: p.textSecondary,
                border: p.textSecondary.withAlphaComponent(0.32)
            )
            let headline = NSTextField(labelWithString: String(format: "%.1fs", rec.durationSeconds))
            headline.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            headline.textColor = p.textPrimary

            let topLine = NSStackView(views: [statusBadge, diffBadge, headline])
            topLine.orientation = .horizontal
            topLine.spacing = 6
            topLine.alignment = .centerY
            if rec.isNewBest {
                topLine.addArrangedSubview(PixelBadgeView(
                    text: "★ NEW BEST",
                    fill: hex("F59E0B"),
                    textColor: hex("2A1710"),
                    border: p.border
                ))
            }

            let subLine = NSTextField(labelWithString: L10n.tr(
                String(format: "命中 %.0f%% · 连击 x%d · 掀窗抓获 %d",
                       rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches),
                en: String(format: "Acc %.0f%% · Combo x%d · Window Flushes %d",
                           rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches),
                ja: String(format: "命中 %.0f%% · コンボ x%d · 窓めくり %d",
                           rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches)
            ))
            subLine.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            subLine.textColor = p.textSecondary
            subLine.lineBreakMode = .byTruncatingTail

            let middleStack = NSStackView(views: [topLine, subLine])
            middleStack.orientation = .vertical
            middleStack.alignment = .leading
            middleStack.spacing = 4
            middleStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            let spacer = NSView()
            spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

            let hStack = NSStackView(views: [gradeStamp, middleStack, spacer])
            hStack.orientation = .horizontal
            hStack.spacing = 10
            hStack.alignment = .centerY

            if let mvpID = rec.mvpPetID {
                hStack.addArrangedSubview(makeMvpCapsule(petID: mvpID))
            }

            let dateLbl = NSTextField(labelWithString: Self.dateFormatter.string(from: rec.playedAt))
            dateLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            dateLbl.textColor = p.textMuted
            dateLbl.alignment = .right
            dateLbl.widthAnchor.constraint(equalToConstant: 74).isActive = true
            hStack.addArrangedSubview(dateLbl)

            hStack.translatesAutoresizingMaskIntoConstraints = false
            rowBg.addSubview(hStack)
            NSLayoutConstraint.activate([
                hStack.leadingAnchor.constraint(equalTo: rowBg.leadingAnchor, constant: 10),
                hStack.trailingAnchor.constraint(equalTo: rowBg.trailingAnchor, constant: -10),
                hStack.topAnchor.constraint(equalTo: rowBg.topAnchor, constant: 8),
                hStack.bottomAnchor.constraint(equalTo: rowBg.bottomAnchor, constant: -8),
            ])
            listStack.addArrangedSubview(rowBg)
            rowBg.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
        }

        scrollStack.addArrangedSubview(listStack)
        listStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
    }

    // MARK: - Slingshot Defense Leaderboard

    private func buildSlingshotLeaderboard(stats: SlingshotDefenseStats) {
        let ranked = Self.sortedSlingshotPetStats(Array(stats.petStats.values), by: slingshotLeaderboardSort)
        let aceID = stats.aceDefenderPetStat?.petID
        let specialID = stats.specialMasterPetStat?.petID

        guard !ranked.isEmpty else {
            addEmptyState(L10n.tr(
                "还没有弹弓守卫对局记录，点上方「开始弹弓守卫」守卫零食吧！",
                en: "No Slingshot Defense runs yet—click Play Slingshot above to start!",
                ja: "まだ記録がありません。上のボタンからパチンコ防衛を始めましょう！"
            ))
            return
        }

        let maxKills = max(1, ranked.map(\.kills).max() ?? 1)
        let maxSpecials = max(1, ranked.map(\.specialsUsed).max() ?? 1)
        let maxShatters = max(1, ranked.map(\.armorShatters).max() ?? 1)
        let maxLaunches = max(1, ranked.map(\.launches).max() ?? 1)

        let showPodium = ranked.count >= 3
        if showPodium {
            let podiumStack = NSStackView()
            podiumStack.orientation = .horizontal
            podiumStack.distribution = .fillEqually
            podiumStack.spacing = 10
            for idx in 0..<3 {
                let item = ranked[idx]
                let card = makeSlingshotPodiumCard(
                    rank: idx + 1,
                    item: item,
                    isAce: item.petID == aceID,
                    isSpecial: item.petID == specialID
                )
                podiumStack.addArrangedSubview(card)
            }
            scrollStack.addArrangedSubview(podiumStack)
            podiumStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
        }

        let tableItems = showPodium ? Array(ranked.dropFirst(3).prefix(15)) : Array(ranked.prefix(15))
        guard !tableItems.isEmpty else { return }

        let barHeaderTitle: String = {
            switch slingshotLeaderboardSort {
            case .kills: return L10n.tr("累计击退", en: "Total Kills", ja: "累計撃退")
            case .specials: return L10n.tr("空中特技", en: "Specials", ja: "空中特技")
            case .shatters: return L10n.tr("破盾次数", en: "Shatters", ja: "破盾回数")
            case .launches: return L10n.tr("发射次数", en: "Launches", ja: "発射回数")
            }
        }()

        let header = makeTableHeaderRow(columns: [
            (L10n.tr("排名", en: "#", ja: "順位"), 36, .left),
            (L10n.tr("宠物伙伴", en: "Pet", ja: "パートナー"), nil, .left),
            (L10n.tr("出战", en: "Runs", ja: "出戦"), 48, .right),
            (barHeaderTitle, 134, .left),
            (L10n.tr("最佳单局", en: "Best", ja: "ベスト"), 66, .right),
            (L10n.tr("特技 / 破盾", en: "Sp / Brk", ja: "特技 / 破盾"), 82, .right),
        ])
        scrollStack.addArrangedSubview(header)
        header.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true

        let listStack = NSStackView()
        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 4

        let startRank = showPodium ? 4 : 1
        for (offset, item) in tableItems.enumerated() {
            let rank = startRank + offset
            let barRatio: CGFloat
            let barValueText: String
            let barAccent: NSColor
            switch slingshotLeaderboardSort {
            case .kills:
                barRatio = CGFloat(Double(item.kills) / Double(maxKills))
                barValueText = "\(item.kills)"
                barAccent = hex("EFA137")
            case .specials:
                barRatio = CGFloat(Double(item.specialsUsed) / Double(maxSpecials))
                barValueText = "\(item.specialsUsed)"
                barAccent = hex("14B8A6")
            case .shatters:
                barRatio = CGFloat(Double(item.armorShatters) / Double(maxShatters))
                barValueText = "\(item.armorShatters)"
                barAccent = hex("EF4444")
            case .launches:
                barRatio = CGFloat(Double(item.launches) / Double(maxLaunches))
                barValueText = "\(item.launches)"
                barAccent = hex("3B82F6")
            }

            let row = makeSlingshotLeaderboardRow(
                rank: rank,
                item: item,
                isAce: item.petID == aceID,
                isSpecial: item.petID == specialID,
                barRatio: barRatio,
                barValueText: barValueText,
                barAccent: barAccent,
                isZebra: offset % 2 == 1
            )
            listStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
        }

        scrollStack.addArrangedSubview(listStack)
        listStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
    }

    private func makeSlingshotPodiumCard(rank: Int, item: SlingshotDefensePetStat, isAce: Bool, isSpecial: Bool) -> NSView {
        let p = AppearanceManager.shared.palette
        let style = podiumStyle(for: rank, isDark: p.isDark)
        let card = PixelSubCardView(fill: style.fill, border: style.border, accentStripe: style.accent)

        let rankPill = PixelBadgeView(
            text: "#\(rank)",
            fill: style.accent,
            textColor: style.rankText,
            border: p.border
        )

        let topRow = NSStackView()
        topRow.orientation = .horizontal
        topRow.spacing = 4
        topRow.alignment = .centerY
        topRow.addArrangedSubview(rankPill)
        let topSpacer = NSView()
        topSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        topRow.addArrangedSubview(topSpacer)
        if isAce {
            topRow.addArrangedSubview(makeRoleBadge(L10n.tr("👑 守卫王", en: "👑 Ace", ja: "👑 防衛王"), accent: hex("F59E0B")))
        }
        if isSpecial {
            topRow.addArrangedSubview(makeRoleBadge(L10n.tr("⚡ 特技王", en: "⚡ Special", ja: "⚡ 特技王"), accent: hex("14B8A6")))
        }

        let portrait = MiniGamePetThumbView(sprite: Self.resolvePetSprite(for: item.petID, in: world))
        portrait.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            portrait.widthAnchor.constraint(equalToConstant: 38),
            portrait.heightAnchor.constraint(equalToConstant: 38),
        ])

        let nameLbl = NSTextField(labelWithString: displayName(for: item.petID))
        nameLbl.font = .systemFont(ofSize: 13, weight: .bold)
        nameLbl.textColor = p.textPrimary
        nameLbl.lineBreakMode = .byTruncatingTail
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let (primaryVal, primaryUnit): (String, String) = {
            switch slingshotLeaderboardSort {
            case .kills:
                return ("\(item.kills)", L10n.tr("次击退", en: "kills", ja: "撃退"))
            case .specials:
                return ("\(item.specialsUsed)", L10n.tr("次特技", en: "specials", ja: "特技"))
            case .shatters:
                return ("\(item.armorShatters)", L10n.tr("次破盾", en: "shatters", ja: "破盾"))
            case .launches:
                return ("\(item.launches)", L10n.tr("次发射", en: "launches", ja: "発射"))
            }
        }()

        let metricLbl = NSTextField(labelWithString: primaryVal)
        metricLbl.font = .monospacedDigitSystemFont(ofSize: 17, weight: .bold)
        metricLbl.textColor = p.textPrimary

        let unitLbl = NSTextField(labelWithString: primaryUnit)
        unitLbl.font = .systemFont(ofSize: 10, weight: .medium)
        unitLbl.textColor = p.textSecondary

        let metricRow = NSStackView(views: [metricLbl, unitLbl])
        metricRow.orientation = .horizontal
        metricRow.spacing = 4
        metricRow.alignment = .firstBaseline

        let infoStack = NSStackView(views: [nameLbl, metricRow])
        infoStack.orientation = .vertical
        infoStack.alignment = .leading
        infoStack.spacing = 2

        let bodyRow = NSStackView(views: [portrait, infoStack])
        bodyRow.orientation = .horizontal
        bodyRow.spacing = 8
        bodyRow.alignment = .centerY

        let subLbl = NSTextField(labelWithString: L10n.tr(
            "\(item.roundsPlayed) 局 · 最佳 \(item.bestRoundKills) 击退 · 特技 \(item.specialsUsed) · 破盾 \(item.armorShatters)",
            en: "\(item.roundsPlayed) runs · best \(item.bestRoundKills) kills · sp \(item.specialsUsed) · brk \(item.armorShatters)",
            ja: "\(item.roundsPlayed) 戦 · 最高 \(item.bestRoundKills) 撃退 · 特技 \(item.specialsUsed) · 破盾 \(item.armorShatters)"
        ))
        subLbl.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
        subLbl.textColor = p.textSecondary
        subLbl.lineBreakMode = .byTruncatingTail

        let inner = NSStackView(views: [topRow, bodyRow, subLbl])
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 6
        inner.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            inner.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            inner.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            inner.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -9),
            topRow.widthAnchor.constraint(equalTo: inner.widthAnchor),
            bodyRow.widthAnchor.constraint(equalTo: inner.widthAnchor),
            subLbl.widthAnchor.constraint(equalTo: inner.widthAnchor),
        ])
        return card
    }

    private func makeSlingshotLeaderboardRow(
        rank: Int,
        item: SlingshotDefensePetStat,
        isAce: Bool,
        isSpecial: Bool,
        barRatio: CGFloat,
        barValueText: String,
        barAccent: NSColor,
        isZebra: Bool
    ) -> NSView {
        let p = AppearanceManager.shared.palette
        let rowBg = PixelRowView(isZebra: isZebra, showsBorder: false)

        let rankLbl = NSTextField(labelWithString: "#\(rank)")
        rankLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        rankLbl.textColor = p.textSecondary
        rankLbl.widthAnchor.constraint(equalToConstant: 36).isActive = true

        let portrait = MiniGamePetThumbView(sprite: Self.resolvePetSprite(for: item.petID, in: world))
        portrait.widthAnchor.constraint(equalToConstant: 24).isActive = true
        portrait.heightAnchor.constraint(equalToConstant: 24).isActive = true

        let nameLbl = NSTextField(labelWithString: displayName(for: item.petID))
        nameLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        nameLbl.textColor = p.textPrimary
        nameLbl.lineBreakMode = .byTruncatingTail
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let petGroup = NSStackView(views: [portrait, nameLbl])
        petGroup.orientation = .horizontal
        petGroup.spacing = 8
        petGroup.alignment = .centerY
        if isAce {
            petGroup.addArrangedSubview(makeRoleBadge(L10n.tr("👑 守卫王", en: "👑 Ace", ja: "👑 防衛王"), accent: hex("F59E0B")))
        }
        if isSpecial {
            petGroup.addArrangedSubview(makeRoleBadge(L10n.tr("⚡ 特技王", en: "⚡ Special", ja: "⚡ 特技王"), accent: hex("14B8A6")))
        }
        let petSpacer = NSView()
        petSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        petGroup.addArrangedSubview(petSpacer)

        let runsLbl = NSTextField(labelWithString: L10n.tr("\(item.roundsPlayed)局", en: "\(item.roundsPlayed)", ja: "\(item.roundsPlayed)戦"))
        runsLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        runsLbl.textColor = p.textSecondary
        runsLbl.alignment = .right
        runsLbl.widthAnchor.constraint(equalToConstant: 48).isActive = true

        let barContainer = makeMetricBarCell(valueText: barValueText, ratio: barRatio, accent: barAccent, width: 134)

        let bestLbl = NSTextField(labelWithString: "\(item.bestRoundKills)")
        bestLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        bestLbl.textColor = p.textPrimary
        bestLbl.alignment = .right
        bestLbl.widthAnchor.constraint(equalToConstant: 66).isActive = true

        let spLbl = NSTextField(labelWithString: "\(item.specialsUsed) / \(item.armorShatters)")
        spLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        spLbl.textColor = p.textSecondary
        spLbl.alignment = .right
        spLbl.widthAnchor.constraint(equalToConstant: 82).isActive = true

        let hStack = NSStackView(views: [rankLbl, petGroup, runsLbl, barContainer, bestLbl, spLbl])
        hStack.orientation = .horizontal
        hStack.spacing = 10
        hStack.alignment = .centerY
        hStack.translatesAutoresizingMaskIntoConstraints = false
        rowBg.addSubview(hStack)
        NSLayoutConstraint.activate([
            hStack.leadingAnchor.constraint(equalTo: rowBg.leadingAnchor, constant: 10),
            hStack.trailingAnchor.constraint(equalTo: rowBg.trailingAnchor, constant: -10),
            hStack.topAnchor.constraint(equalTo: rowBg.topAnchor, constant: 6),
            hStack.bottomAnchor.constraint(equalTo: rowBg.bottomAnchor, constant: -6),
        ])
        return rowBg
    }

    // MARK: - Slingshot Defense Recent Rounds

    private func buildSlingshotRecentRounds(stats: SlingshotDefenseStats) {
        let filtered = Self.filteredSlingshotRounds(stats.recentRounds, by: slingshotRecentFilter)
        guard !filtered.isEmpty else {
            let msg = stats.recentRounds.isEmpty
                ? L10n.tr("暂无弹弓守卫对局战绩，点上方按钮守卫零食吧！", en: "No recent Slingshot Defense rounds yet.", ja: "パチンコ防衛の戦績はまだありません。")
                : L10n.tr("当前筛选条件下暂无战绩记录。", en: "No rounds match the selected filter.", ja: "条件に合う戦績はまだありません。")
            addEmptyState(msg)
            return
        }

        let p = AppearanceManager.shared.palette
        let listStack = NSStackView()
        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 6

        for (idx, rec) in filtered.enumerated() {
            let rowBg = PixelRowView(isZebra: idx % 2 == 1, showsBorder: true)
            let gradeStamp = PixelGradeBadgeView(grade: rec.grade)
            gradeStamp.widthAnchor.constraint(equalToConstant: 28).isActive = true
            gradeStamp.heightAnchor.constraint(equalToConstant: 28).isActive = true

            let theme: WorldTheme = rec.theme == "snow" ? .christmas : .classic
            let themeAccent = theme == .christmas ? hex("38BDF8") : hex("16A34A")
            let themeBadge = PixelBadgeView(
                text: theme.title,
                fill: themeAccent.withAlphaComponent(p.isDark ? 0.24 : 0.16),
                textColor: p.isDark ? themeAccent : p.textPrimary,
                border: themeAccent.withAlphaComponent(0.55)
            )
            let headline = NSTextField(labelWithString: L10n.tr(
                "\(rec.score) 分",
                en: "\(rec.score) pts",
                ja: "\(rec.score) 点"
            ))
            headline.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            headline.textColor = p.textPrimary

            let topLine = NSStackView(views: [themeBadge])
            topLine.orientation = .horizontal
            topLine.spacing = 6
            topLine.alignment = .centerY
            if rec.dualSide {
                let dualAccent = hex("A855F7")
                topLine.addArrangedSubview(PixelBadgeView(
                    text: L10n.tr("⇄ 双侧", en: "⇄ Dual", ja: "⇄ 両側"),
                    fill: dualAccent.withAlphaComponent(p.isDark ? 0.24 : 0.16),
                    textColor: p.isDark ? dualAccent : p.textPrimary,
                    border: dualAccent.withAlphaComponent(0.55)
                ))
            }
            topLine.addArrangedSubview(headline)
            if rec.isNewBest {
                topLine.addArrangedSubview(PixelBadgeView(
                    text: "★ NEW BEST",
                    fill: hex("F59E0B"),
                    textColor: hex("2A1710"),
                    border: p.border
                ))
            }

            let subLine = NSTextField(labelWithString: L10n.tr(
                String(format: "击退 %d · 连击 x%d · 坚持 %.0fs · 破盾 %d · 特技 %d",
                       rec.kills, rec.maxCombo, rec.survivedSeconds, rec.bucketShatters, rec.specialsUsed),
                en: String(format: "Kills %d · Combo x%d · %.0fs · Shatters %d · Specials %d",
                           rec.kills, rec.maxCombo, rec.survivedSeconds, rec.bucketShatters, rec.specialsUsed),
                ja: String(format: "撃退 %d · コンボ x%d · %.0fs · 破盾 %d · 特技 %d",
                           rec.kills, rec.maxCombo, rec.survivedSeconds, rec.bucketShatters, rec.specialsUsed)
            ))
            subLine.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            subLine.textColor = p.textSecondary
            subLine.lineBreakMode = .byTruncatingTail

            let middleStack = NSStackView(views: [topLine, subLine])
            middleStack.orientation = .vertical
            middleStack.alignment = .leading
            middleStack.spacing = 4
            middleStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            let spacer = NSView()
            spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

            let hStack = NSStackView(views: [gradeStamp, middleStack, spacer])
            hStack.orientation = .horizontal
            hStack.spacing = 10
            hStack.alignment = .centerY

            if let mvpID = rec.mvpPetID {
                hStack.addArrangedSubview(makeMvpCapsule(petID: mvpID))
            }

            let dateLbl = NSTextField(labelWithString: Self.dateFormatter.string(from: rec.playedAt))
            dateLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            dateLbl.textColor = p.textMuted
            dateLbl.alignment = .right
            dateLbl.widthAnchor.constraint(equalToConstant: 74).isActive = true
            hStack.addArrangedSubview(dateLbl)

            hStack.translatesAutoresizingMaskIntoConstraints = false
            rowBg.addSubview(hStack)
            NSLayoutConstraint.activate([
                hStack.leadingAnchor.constraint(equalTo: rowBg.leadingAnchor, constant: 10),
                hStack.trailingAnchor.constraint(equalTo: rowBg.trailingAnchor, constant: -10),
                hStack.topAnchor.constraint(equalTo: rowBg.topAnchor, constant: 8),
                hStack.bottomAnchor.constraint(equalTo: rowBg.bottomAnchor, constant: -8),
            ])
            listStack.addArrangedSubview(rowBg)
            rowBg.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
        }

        scrollStack.addArrangedSubview(listStack)
        listStack.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
    }

    // MARK: - Shared UI Builders

    private func addEmptyState(_ text: String) {
        let p = AppearanceManager.shared.palette
        let container = NSView()
        let lbl = NSTextField(wrappingLabelWithString: text)
        lbl.font = .systemFont(ofSize: 12.5, weight: .medium)
        lbl.textColor = p.textSecondary
        lbl.alignment = .center
        lbl.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            lbl.topAnchor.constraint(equalTo: container.topAnchor, constant: 36),
            lbl.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -36),
            lbl.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor, constant: 20),
            lbl.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -20),
        ])
        scrollStack.addArrangedSubview(container)
        container.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
    }

    private func makeTableHeaderRow(columns: [(title: String, width: CGFloat?, alignment: NSTextAlignment)]) -> NSView {
        let p = AppearanceManager.shared.palette
        let wrapper = NSView()
        let hStack = NSStackView()
        hStack.orientation = .horizontal
        hStack.spacing = 10
        hStack.alignment = .centerY
        hStack.translatesAutoresizingMaskIntoConstraints = false

        for col in columns {
            let lbl = NSTextField(labelWithString: col.title)
            lbl.font = .systemFont(ofSize: 10.5, weight: .semibold)
            lbl.textColor = p.textMuted
            lbl.alignment = col.alignment
            if let width = col.width {
                lbl.widthAnchor.constraint(equalToConstant: width).isActive = true
            } else {
                lbl.setContentHuggingPriority(.defaultLow, for: .horizontal)
            }
            hStack.addArrangedSubview(lbl)
        }

        let divider = NSView()
        divider.wantsLayer = true
        divider.layer?.backgroundColor = p.textMuted.withAlphaComponent(0.28).cgColor
        divider.translatesAutoresizingMaskIntoConstraints = false

        wrapper.addSubview(hStack)
        wrapper.addSubview(divider)
        NSLayoutConstraint.activate([
            hStack.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 10),
            hStack.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -10),
            hStack.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 2),
            divider.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 6),
            divider.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -6),
            divider.topAnchor.constraint(equalTo: hStack.bottomAnchor, constant: 5),
            divider.heightAnchor.constraint(equalToConstant: 1),
            divider.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor),
        ])
        return wrapper
    }

    private func makeMetricBarCell(valueText: String, ratio: CGFloat, accent: NSColor, width: CGFloat) -> NSView {
        let p = AppearanceManager.shared.palette
        let valLbl = NSTextField(labelWithString: valueText)
        valLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        valLbl.textColor = p.textPrimary

        let bar = PixelProgressBar(progress: ratio, fillColor: accent)
        bar.heightAnchor.constraint(equalToConstant: 6).isActive = true

        let stack = NSStackView(views: [valLbl, bar])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 3
        stack.widthAnchor.constraint(equalToConstant: width).isActive = true
        bar.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        return stack
    }

    private func makeMvpCapsule(petID: String) -> NSView {
        let p = AppearanceManager.shared.palette
        let capsule = PixelSubCardView(
            fill: p.textSecondary.withAlphaComponent(p.isDark ? 0.16 : 0.10),
            border: p.textSecondary.withAlphaComponent(0.32),
            accentStripe: nil
        )
        let tag = NSTextField(labelWithString: "MVP")
        tag.font = .monospacedSystemFont(ofSize: 9, weight: .bold)
        tag.textColor = p.primaryBtnBg

        let thumb = MiniGamePetThumbView(sprite: Self.resolvePetSprite(for: petID, in: world))
        thumb.widthAnchor.constraint(equalToConstant: 20).isActive = true
        thumb.heightAnchor.constraint(equalToConstant: 20).isActive = true

        let name = NSTextField(labelWithString: displayName(for: petID))
        name.font = .systemFont(ofSize: 11, weight: .semibold)
        name.textColor = p.textPrimary
        name.lineBreakMode = .byTruncatingTail
        name.widthAnchor.constraint(lessThanOrEqualToConstant: 86).isActive = true

        let row = NSStackView(views: [tag, thumb, name])
        row.orientation = .horizontal
        row.spacing = 5
        row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        capsule.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: capsule.leadingAnchor, constant: 7),
            row.trailingAnchor.constraint(equalTo: capsule.trailingAnchor, constant: -8),
            row.topAnchor.constraint(equalTo: capsule.topAnchor, constant: 3),
            row.bottomAnchor.constraint(equalTo: capsule.bottomAnchor, constant: -3),
        ])
        return capsule
    }

    private func makeRoleBadge(_ text: String, accent: NSColor) -> PixelBadgeView {
        let p = AppearanceManager.shared.palette
        return PixelBadgeView(
            text: text,
            fill: accent.withAlphaComponent(p.isDark ? 0.25 : 0.18),
            textColor: p.isDark ? accent : p.textPrimary,
            border: accent.withAlphaComponent(0.65)
        )
    }

    private func podiumStyle(for rank: Int, isDark: Bool) -> (fill: NSColor, border: NSColor, accent: NSColor, rankText: NSColor) {
        switch rank {
        case 1:
            return (
                fill: isDark ? hex("2B251B") : hex("FFF8E1"),
                border: hex("D99B26"),
                accent: hex("F5B027"),
                rankText: hex("2A1710")
            )
        case 2:
            return (
                fill: isDark ? hex("232C3D") : hex("F5F3EE"),
                border: hex("94A3B8"),
                accent: hex("94A3B8"),
                rankText: hex("18202C")
            )
        default:
            return (
                fill: isDark ? hex("2A221E") : hex("FAF0E6"),
                border: hex("C87A4B"),
                accent: hex("D18252"),
                rankText: hex("2A1710")
            )
        }
    }

    private func displayName(for petID: String) -> String {
        world.pets.first { $0.def.id == petID }?.def.localizedName
            ?? Catalog.all.first { $0.id == petID }?.localizedName
            ?? L10n.appDisplayName(id: petID, fallback: petID)
    }

    // MARK: - Actions

    @objc private func selectGameClicked(_ sender: PixelActionButton) {
        if let match = gameButtons.first(where: { $0.button === sender }) {
            selectedGame = match.id
        } else if sender.tag >= 0 && sender.tag < gameButtons.count {
            selectedGame = gameButtons[sender.tag].id
        }
        reloadData()
    }

    @objc private func sectionTabClicked(_ sender: PixelSectionTabButton) {
        guard let tab = RecordsSectionTab(rawValue: sender.tag), tab != selectedSectionTab else { return }
        selectedSectionTab = tab
        rebuildSectionBarAndContent()
    }

    @objc private func filterChipClicked(_ sender: PixelChipButton) {
        switch (selectedGame, selectedSectionTab) {
        case (.petPinball, .leaderboard):
            if let chosen = PinballLeaderboardSort(rawValue: sender.tag) {
                pinballLeaderboardSort = chosen
            }
        case (.hideAndSeek, .leaderboard):
            if let chosen = HideLeaderboardSort(rawValue: sender.tag) {
                hideLeaderboardSort = chosen
            }
        case (.slingshotDefense, .leaderboard):
            if let chosen = SlingshotLeaderboardSort(rawValue: sender.tag) {
                slingshotLeaderboardSort = chosen
            }
        case (.petPinball, .recentRounds):
            if let chosen = PinballRecentFilter(rawValue: sender.tag) {
                pinballRecentFilter = chosen
            }
        case (.hideAndSeek, .recentRounds):
            if let chosen = HideRecentFilter(rawValue: sender.tag) {
                hideRecentFilter = chosen
            }
        case (.slingshotDefense, .recentRounds):
            if let chosen = SlingshotRecentFilter(rawValue: sender.tag) {
                slingshotRecentFilter = chosen
            }
        }
        rebuildSectionBarAndContent()
    }

    @objc private func modeSegmentChanged(_ sender: NSSegmentedControl) {
        let store = recordStore ?? world.miniGameRecords
        let chosen: PetPinballMode = (sender.selectedSegment == 1) ? .lastPaw : .allHands
        store?.setPetPinballPreferredMode(chosen)
        reloadData()
    }

    @objc private func difficultySegmentChanged(_ sender: NSSegmentedControl) {
        let store = recordStore ?? world.miniGameRecords
        switch selectedGame {
        case .hideAndSeek:
            let chosen: HideAndSeekDifficulty?
            switch sender.selectedSegment {
            case 1: chosen = .standard
            case 2: chosen = .tricky
            case 3: chosen = .master
            default: chosen = nil
            }
            store?.setPreferredDifficulty(chosen)
        case .petPinball:
            let chosen: PetPinballDifficulty?
            switch sender.selectedSegment {
            case 1: chosen = .standard
            case 2: chosen = .tricky
            case 3: chosen = .master
            default: chosen = nil
            }
            store?.setPetPinballPreferredDifficulty(chosen)
        case .slingshotDefense:
            break
        }
        reloadData()
    }

    @objc private func guideButtonClicked() {
        onShowMiniGameGuide?(selectedGame)
    }

    @objc private func startHideAndSeekClicked() {
        switch selectedGame {
        case .hideAndSeek:
            onStartHideAndSeek?()
        case .petPinball:
            let mode = (recordStore ?? world.miniGameRecords)?.petPinball.preferredMode ?? .allHands
            onStartPetPinball?(mode)
        case .slingshotDefense:
            onStartSlingshotDefense?()
        }
    }

    @objc private func resetRecordsClicked() {
        let alert = NSAlert()
        switch selectedGame {
        case .hideAndSeek:
            alert.messageText = L10n.tr("清空「窗口捉迷藏」战绩？", en: "Reset Hide & Seek Stats?", ja: "「ウィンドウかくれんぼ」の記録を消去しますか？")
            alert.informativeText = L10n.tr(
                "将重置所有最快全清时间、连胜记录和宠物躲藏排行榜，且不可恢复。已获得的永久成就勋章将被保留。",
                en: "This will permanently clear best times, win streaks, and pet leaderboards. Unlocked achievement medals are kept.",
                ja: "最速クリア記録、連勝記録、ペットランキングがリセットされます。獲得済みの実績メダルは保持されます。"
            )
        case .petPinball:
            alert.messageText = L10n.tr("清空「团子弹珠台」战绩？", en: "Reset Pet Pinball Stats?", ja: "「ペットピンボール」の記録を消去しますか？")
            alert.informativeText = L10n.tr(
                "将重置所有最长坚持时间、连胜记录和宠物弹珠排行榜，且不可恢复。已获得的永久成就勋章将被保留。",
                en: "This will permanently clear survival records, streaks, and pet pinball leaderboards. Unlocked achievement medals are kept.",
                ja: "最長サバイバル記録、連続達成記録、ペットピンボールランキングがリセットされます。獲得済みの実績メダルは保持されます。"
            )
        case .slingshotDefense:
            alert.messageText = L10n.tr("清空「弹弓守卫」战绩？", en: "Reset Slingshot Defense Stats?", ja: "「パチンコ防衛」の記録を消去しますか？")
            alert.informativeText = L10n.tr(
                "将重置所有历史最高分、累计击退、宠物守卫排行榜和最近战绩，且不可恢复。已获得的永久成就勋章将被保留。",
                en: "This will permanently clear high scores, kill totals, pet defender leaderboards, and recent runs. Unlocked achievement medals are kept.",
                ja: "ハイスコア、累計撃退数、ペット防衛ランキング、最近の戦績がリセットされます。獲得済みの実績メダルは保持されます。"
            )
        }
        alert.alertStyle = .warning
        alert.addButton(withTitle: L10n.tr("确认清空", en: "Reset", ja: "消去"))
        alert.addButton(withTitle: L10n.tr("取消", en: "Cancel", ja: "キャンセル"))
        if alert.runModal() == .alertFirstButtonReturn {
            let store = recordStore ?? world.miniGameRecords
            switch selectedGame {
            case .hideAndSeek: store?.resetHideAndSeekRecords()
            case .petPinball: store?.resetPetPinballRecords()
            case .slingshotDefense:
                store?.resetSlingshotDefenseRecords()
                UserDefaults.standard.removeObject(forKey: PetWorld.slingshotBestScoreKey)
            }
            reloadData()
        }
    }

    // MARK: - Pure Sorting, Filtering & Sprite Helpers (Testable)

    static func sortedPinballPetStats(_ stats: [PetPinballPetStat], by sort: PinballLeaderboardSort) -> [PetPinballPetStat] {
        stats.sorted { lhs, rhs in
            switch sort {
            case .overall:
                if abs(lhs.totalAirborneSeconds - rhs.totalAirborneSeconds) > 0.05 {
                    return lhs.totalAirborneSeconds > rhs.totalAirborneSeconds
                }
                if abs(lhs.bestAirborneSeconds - rhs.bestAirborneSeconds) > 0.05 {
                    return lhs.bestAirborneSeconds > rhs.bestAirborneSeconds
                }
            case .airborne:
                if abs(lhs.bestAirborneSeconds - rhs.bestAirborneSeconds) > 0.05 {
                    return lhs.bestAirborneSeconds > rhs.bestAirborneSeconds
                }
                if abs(lhs.totalAirborneSeconds - rhs.totalAirborneSeconds) > 0.05 {
                    return lhs.totalAirborneSeconds > rhs.totalAirborneSeconds
                }
            case .windowHits:
                if lhs.windowHits != rhs.windowHits {
                    return lhs.windowHits > rhs.windowHits
                }
                if abs(lhs.totalAirborneSeconds - rhs.totalAirborneSeconds) > 0.05 {
                    return lhs.totalAirborneSeconds > rhs.totalAirborneSeconds
                }
            case .bonks:
                if lhs.petCollisions != rhs.petCollisions {
                    return lhs.petCollisions > rhs.petCollisions
                }
                if abs(lhs.totalAirborneSeconds - rhs.totalAirborneSeconds) > 0.05 {
                    return lhs.totalAirborneSeconds > rhs.totalAirborneSeconds
                }
            }
            return lhs.petID < rhs.petID
        }
    }

    static func sortedHidePetStats(_ stats: [HideAndSeekPetStat], by sort: HideLeaderboardSort) -> [HideAndSeekPetStat] {
        stats.sorted { lhs, rhs in
            switch sort {
            case .overall:
                if lhs.escapedCount != rhs.escapedCount {
                    return lhs.escapedCount > rhs.escapedCount
                }
                if abs(lhs.averageHiddenSeconds - rhs.averageHiddenSeconds) > 0.05 {
                    return lhs.averageHiddenSeconds > rhs.averageHiddenSeconds
                }
            case .escapeRate:
                if abs(lhs.escapeRate - rhs.escapeRate) > 0.001 {
                    return lhs.escapeRate > rhs.escapeRate
                }
                if lhs.escapedCount != rhs.escapedCount {
                    return lhs.escapedCount > rhs.escapedCount
                }
            case .avgDuration:
                if abs(lhs.averageHiddenSeconds - rhs.averageHiddenSeconds) > 0.05 {
                    return lhs.averageHiddenSeconds > rhs.averageHiddenSeconds
                }
                if lhs.escapedCount != rhs.escapedCount {
                    return lhs.escapedCount > rhs.escapedCount
                }
            }
            return lhs.petID < rhs.petID
        }
    }

    static func sortedSlingshotPetStats(_ stats: [SlingshotDefensePetStat], by sort: SlingshotLeaderboardSort) -> [SlingshotDefensePetStat] {
        stats.sorted { lhs, rhs in
            switch sort {
            case .kills:
                if lhs.kills != rhs.kills { return lhs.kills > rhs.kills }
                if lhs.hits != rhs.hits { return lhs.hits > rhs.hits }
            case .specials:
                if lhs.specialsUsed != rhs.specialsUsed { return lhs.specialsUsed > rhs.specialsUsed }
                if lhs.kills != rhs.kills { return lhs.kills > rhs.kills }
            case .shatters:
                if lhs.armorShatters != rhs.armorShatters { return lhs.armorShatters > rhs.armorShatters }
                if lhs.kills != rhs.kills { return lhs.kills > rhs.kills }
            case .launches:
                if lhs.launches != rhs.launches { return lhs.launches > rhs.launches }
                if lhs.kills != rhs.kills { return lhs.kills > rhs.kills }
            }
            return lhs.petID < rhs.petID
        }
    }

    static func filteredPinballRounds(_ rounds: [PetPinballRoundRecord], by filter: PinballRecentFilter) -> [PetPinballRoundRecord] {
        switch filter {
        case .all: return rounds
        case .allHands: return rounds.filter { $0.mode == .allHands }
        case .lastPaw: return rounds.filter { $0.mode == .lastPaw }
        }
    }

    static func filteredHideRounds(_ rounds: [HideAndSeekRoundRecord], by filter: HideRecentFilter) -> [HideAndSeekRoundRecord] {
        switch filter {
        case .all: return rounds
        case .clearedOnly: return rounds.filter(\.cleared)
        }
    }

    static func filteredSlingshotRounds(_ rounds: [SlingshotDefenseRoundRecord], by filter: SlingshotRecentFilter) -> [SlingshotDefenseRoundRecord] {
        switch filter {
        case .all: return rounds
        case .dualSideOnly: return rounds.filter(\.dualSide)
        case .highGradeOnly: return rounds.filter { $0.grade == .s || $0.grade == .a }
        }
    }

    static func resolvePetSprite(for petID: String, in world: PetWorld) -> Sprite? {
        if let pet = world.pets.first(where: { $0.def.id == petID }) {
            return pet.def.sprite
        }
        if let def = Catalog.all.first(where: { $0.id == petID }) {
            return def.sprite
        }
        if let entry = CustomAppSprites.all.first(where: { $0.id == petID }) {
            return entry.sprite
        }
        if petID.hasPrefix("app:") {
            let bundleID = String(petID.dropFirst(4))
            if let entry = CustomAppSprites.entry(forBundleID: bundleID) {
                return entry.sprite
            }
        }
        return nil
    }
}

// MARK: - Private Pixel UI Components for Games View

private final class FlippedGamesDocumentView: NSView {
    override var isFlipped: Bool { true }
}

private final class PixelSectionTabButton: NSControl {
    var title: String {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
        }
    }
    var count: Int {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
        }
    }
    var isSelected: Bool = false {
        didSet { needsDisplay = true }
    }

    private var isHovered = false
    private var tracking: NSTrackingArea?

    init(title: String, count: Int, target: AnyObject? = nil, action: Selector? = nil) {
        self.title = title
        self.count = count
        super.init(frame: .zero)
        self.target = target
        self.action = action
        setAccessibilityRole(.radioButton)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    private var displayTitle: String {
        count > 0 ? "\(title) (\(count))" : title
    }

    override var intrinsicContentSize: NSSize {
        let font = NSFont.systemFont(ofSize: 12, weight: .bold)
        let w = (displayTitle as NSString).size(withAttributes: [.font: font]).width
        return NSSize(width: max(108, ceil(w) + 26), height: 30)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { isHovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { isHovered = false; needsDisplay = true }
    override func mouseUp(with event: NSEvent) {
        guard bounds.contains(convert(event.locationInWindow, from: nil)), let action else { return }
        NSApp.sendAction(action, to: target, from: self)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let fill: NSColor
        let border: NSColor
        let textColor: NSColor
        if isSelected {
            fill = p.cardBg
            border = p.isDark ? p.primaryBtnBg : p.border
            textColor = p.textPrimary
        } else {
            let base = p.tabInactiveBg
            fill = isHovered ? (base.blended(withFraction: 0.12, of: .white) ?? base) : base
            border = p.tabInactiveBorder
            textColor = p.tabInactiveText
        }

        PixelDraw.drawPixelBox(
            in: bounds,
            fill: fill,
            border: border,
            innerHighlight: isSelected ? p.primaryBtnBg : nil,
            innerShadow: isSelected ? nil : p.border.withAlphaComponent(0.22),
            borderWidth: 2,
            cornerSteps: 1,
            ctx: ctx
        )

        if isSelected {
            // Crisp 3px accent stripe on top of active section tab
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            ctx.setFillColor(p.primaryBtnBg.cgColor)
            ctx.fill(CGRect(x: 4, y: bounds.maxY - 5, width: max(0, bounds.width - 8), height: 3))
            ctx.restoreGState()
        }

        let font = NSFont.systemFont(ofSize: 12, weight: isSelected ? .bold : .semibold)
        let attr = NSAttributedString(string: displayTitle, attributes: [.font: font, .foregroundColor: textColor])
        let sz = attr.size()
        attr.draw(at: CGPoint(
            x: ((bounds.width - sz.width) / 2).rounded(),
            y: ((bounds.height - sz.height) / 2 - (isSelected ? 1 : 0)).rounded()
        ))
    }
}

private final class PixelChipButton: NSControl {
    let title: String
    var isSelected: Bool {
        didSet { needsDisplay = true }
    }
    private var isHovered = false
    private var tracking: NSTrackingArea?

    init(title: String, isSelected: Bool, target: AnyObject?, action: Selector?) {
        self.title = title
        self.isSelected = isSelected
        super.init(frame: .zero)
        self.target = target
        self.action = action
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: NSSize {
        let font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        let w = (title as NSString).size(withAttributes: [.font: font]).width
        return NSSize(width: ceil(w) + 18, height: 24)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { isHovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { isHovered = false; needsDisplay = true }
    override func mouseUp(with event: NSEvent) {
        guard bounds.contains(convert(event.locationInWindow, from: nil)), let action else { return }
        NSApp.sendAction(action, to: target, from: self)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let fill: NSColor
        let border: NSColor
        let textColor: NSColor
        if isSelected {
            fill = p.primaryBtnBg
            border = p.border
            textColor = p.primaryBtnText
        } else {
            let base = p.tabInactiveBg
            fill = isHovered ? (base.blended(withFraction: 0.14, of: .white) ?? base) : base
            border = p.tabInactiveBorder
            textColor = p.tabInactiveText
        }

        PixelDraw.drawPixelBox(
            in: bounds,
            fill: fill,
            border: border,
            innerHighlight: isSelected ? p.primaryBtnHighlight.withAlphaComponent(0.7) : nil,
            borderWidth: 1,
            cornerSteps: 1,
            ctx: ctx
        )

        let font = NSFont.systemFont(ofSize: 11, weight: isSelected ? .bold : .medium)
        let attr = NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: textColor])
        let sz = attr.size()
        attr.draw(at: CGPoint(
            x: ((bounds.width - sz.width) / 2).rounded(),
            y: ((bounds.height - sz.height) / 2).rounded()
        ))
    }
}

private final class PixelSubCardView: NSView {
    private let fill: NSColor
    private let border: NSColor
    private let accentStripe: NSColor?

    init(fill: NSColor, border: NSColor, accentStripe: NSColor?) {
        self.fill = fill
        self.border = border
        self.accentStripe = accentStripe
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        PixelDraw.drawPixelBox(
            in: bounds,
            fill: fill,
            border: border,
            borderWidth: 2,
            cornerSteps: 1,
            ctx: ctx
        )
        if let accentStripe {
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            ctx.setFillColor(accentStripe.cgColor)
            ctx.fill(CGRect(x: 4, y: bounds.maxY - 4, width: max(0, bounds.width - 8), height: 2))
            ctx.restoreGState()
        }
    }
}

private final class PixelRowView: NSView {
    private let isZebra: Bool
    private let showsBorder: Bool

    init(isZebra: Bool, showsBorder: Bool) {
        self.isZebra = isZebra
        self.showsBorder = showsBorder
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let zebraFill: NSColor = p.isDark
            ? (isZebra ? NSColor.white.withAlphaComponent(0.045) : NSColor.white.withAlphaComponent(0.015))
            : (isZebra ? hex("6B4530").withAlphaComponent(0.075) : hex("6B4530").withAlphaComponent(0.02))

        if showsBorder {
            let border = p.isDark
                ? NSColor.white.withAlphaComponent(0.10)
                : hex("6B4530").withAlphaComponent(0.20)
            PixelDraw.drawPixelBox(
                in: bounds,
                fill: zebraFill,
                border: border,
                borderWidth: 1,
                cornerSteps: 1,
                ctx: ctx
            )
        } else if isZebra {
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            ctx.setFillColor(zebraFill.cgColor)
            ctx.fill(bounds.integral)
            ctx.restoreGState()
        }
    }
}

private final class PixelBadgeView: NSView {
    private let text: String
    private let fill: NSColor
    private let textColor: NSColor
    private let border: NSColor

    init(text: String, fill: NSColor, textColor: NSColor, border: NSColor) {
        self.text = text
        self.fill = fill
        self.textColor = textColor
        self.border = border
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: NSSize {
        let font = NSFont.systemFont(ofSize: 10, weight: .bold)
        let sz = (text as NSString).size(withAttributes: [.font: font])
        return NSSize(width: ceil(sz.width) + 10, height: 18)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        PixelDraw.drawPixelBox(
            in: bounds,
            fill: fill,
            border: border,
            borderWidth: 1,
            cornerSteps: 1,
            ctx: ctx
        )
        let font = NSFont.systemFont(ofSize: 10, weight: .bold)
        let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: textColor])
        let sz = attr.size()
        attr.draw(at: CGPoint(
            x: ((bounds.width - sz.width) / 2).rounded(),
            y: ((bounds.height - sz.height) / 2).rounded()
        ))
    }
}

private final class PixelGradeBadgeView: NSView {
    private let grade: MiniGameGrade

    init(grade: MiniGameGrade) {
        self.grade = grade
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let (fill, hi, fg): (NSColor, NSColor, NSColor) = {
            switch grade {
            case .s:
                return (hex("F5B027"), hex("FFE28A"), hex("2A1710"))
            case .a:
                return (hex("14B8A6"), hex("5EEAD4"), hex("0B2926"))
            case .b:
                return (hex("60A5FA"), hex("BFDBFE"), hex("10223A"))
            case .c:
                return p.isDark
                    ? (hex("334155"), hex("475569"), hex("CBD5E1"))
                    : (hex("D9C7AF"), hex("EDE0CE"), hex("4A3525"))
            }
        }()

        PixelDraw.drawPixelBox(
            in: bounds,
            fill: fill,
            border: p.border,
            innerHighlight: hi.withAlphaComponent(0.75),
            borderWidth: 2,
            cornerSteps: 1,
            ctx: ctx
        )
        let font = NSFont.monospacedSystemFont(ofSize: 13.5, weight: .black)
        let attr = NSAttributedString(string: grade.rawValue, attributes: [.font: font, .foregroundColor: fg])
        let sz = attr.size()
        attr.draw(at: CGPoint(
            x: ((bounds.width - sz.width) / 2).rounded(),
            y: ((bounds.height - sz.height) / 2).rounded()
        ))
    }
}

private final class PixelProgressBar: NSView {
    private let progress: CGFloat
    private let fillColor: NSColor

    init(progress: CGFloat, fillColor: NSColor) {
        self.progress = max(0, min(1, progress))
        self.fillColor = fillColor
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        ctx.saveGState()
        ctx.setShouldAntialias(false)
        let track = p.isDark
            ? NSColor.white.withAlphaComponent(0.10)
            : hex("6B4530").withAlphaComponent(0.16)
        ctx.setFillColor(track.cgColor)
        ctx.fill(bounds.integral)

        let fillW = (bounds.width * progress).rounded()
        if fillW > 0 {
            ctx.setFillColor(fillColor.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: max(2, fillW), height: bounds.height).integral)
        }
        ctx.restoreGState()
    }
}

private final class MiniGamePetThumbView: NSView {
    private let sprite: Sprite?

    init(sprite: Sprite?) {
        self.sprite = sprite
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext,
              let sprite else { return }
        let rows = sprite.normal.rows()
        let cols = rows.map(\.count).max() ?? 16
        let h = max(1, rows.count)
        let px = max(0.5, min(bounds.width / CGFloat(cols), bounds.height / CGFloat(h)))
        let ox = ((bounds.width - CGFloat(cols) * px) / 2).rounded()
        let oy = ((bounds.height - CGFloat(h) * px) / 2).rounded()
        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(
            rows,
            palette: sprite.palette,
            x: ox,
            y: oy,
            px: px,
            stickerOutline: false,
            connectOutlineCorners: false,
            pixelBleed: 0.05,
            ctx: ctx
        )
        ctx.restoreGState()
    }
}
