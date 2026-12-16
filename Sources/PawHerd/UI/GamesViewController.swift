import AppKit

/// Hosts PawHerd mini-game stats, streaks, per-pet leaderboards, and recent round history.
final class GamesViewController: NSViewController {
    let world: PetWorld
    let recordStore: MiniGameRecordStore?

    var onStartHideAndSeek: (() -> Void)?

    private let headerCard = PixelPanelView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let summaryLabel = NSTextField(wrappingLabelWithString: "")
    private let difficultyLabel = NSTextField(labelWithString: L10n.tr("难度模式", en: "Difficulty", ja: "難易度"))
    private let difficultySegment = NSSegmentedControl()
    private let startButton = PixelActionButton(title: L10n.tr("开始窗口捉迷藏", en: "Play Hide & Seek", ja: "かくれんぼを始める"), style: .primary, target: nil, action: nil)
    private let resetButton = PixelActionButton(title: L10n.tr("清空纪录", en: "Reset Stats", ja: "記録を消去"), style: .secondary, target: nil, action: nil)

    private let kpiStack = NSStackView()
    private var kpiCards: [(panel: PixelPanelView, title: NSTextField, value: NSTextField, sub: NSTextField)] = []

    private let badgePanel = PixelPanelView()
    private let badgeTitleLabel = NSTextField(labelWithString: L10n.tr("成就徽章", en: "Achievements", ja: "実績バッジ"))
    private let badgeStack = NSStackView()

    private let scrollView = NSScrollView()
    private let docView = FlippedGamesDocumentView()
    private let scrollStack = NSStackView()

    private let gameSelector = NSStackView()
    private var gameButtons: [(id: MiniGameID, button: PixelActionButton)] = []
    private var comingSoonLabel: NSTextField?
    private var selectedGame: MiniGameID = .hideAndSeek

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
        for desc in MiniGameDescriptor.all {
            let btn = PixelActionButton(title: desc.title, style: .primary, target: self, action: #selector(selectGameClicked(_:)))
            btn.fontSize = 12
            btn.minWidth = 112
            btn.buttonHeight = 28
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

        difficultyLabel.font = .systemFont(ofSize: 11.5, weight: .semibold)
        difficultySegment.segmentCount = 4
        updateDifficultySegmentLabels()
        difficultySegment.segmentStyle = .rounded
        difficultySegment.target = self
        difficultySegment.action = #selector(difficultySegmentChanged(_:))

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

        let topRow = NSStackView(views: [titleLabel, subtitleLabel, NSView()])
        topRow.orientation = .horizontal
        topRow.spacing = 10
        topRow.alignment = .firstBaseline

        let controlsRow = NSStackView(views: [difficultyLabel, difficultySegment, NSView(), startButton, resetButton])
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

        badgePanel.translatesAutoresizingMaskIntoConstraints = false
        badgeTitleLabel.font = .systemFont(ofSize: 12.5, weight: .bold)
        badgeStack.orientation = .horizontal
        badgeStack.distribution = .fillEqually
        badgeStack.spacing = 8
        let badgeWrap = NSStackView(views: [badgeTitleLabel, badgeStack])
        badgeWrap.orientation = .vertical
        badgeWrap.alignment = .leading
        badgeWrap.spacing = 8
        badgeWrap.translatesAutoresizingMaskIntoConstraints = false
        badgePanel.addSubview(badgeWrap)
        NSLayoutConstraint.activate([
            badgeWrap.leadingAnchor.constraint(equalTo: badgePanel.leadingAnchor, constant: 14),
            badgeWrap.trailingAnchor.constraint(equalTo: badgePanel.trailingAnchor, constant: -14),
            badgeWrap.topAnchor.constraint(equalTo: badgePanel.topAnchor, constant: 10),
            badgeWrap.bottomAnchor.constraint(equalTo: badgePanel.bottomAnchor, constant: -10),
            badgeStack.widthAnchor.constraint(equalTo: badgeWrap.widthAnchor),
        ])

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
        scrollStack.spacing = 12
        scrollStack.translatesAutoresizingMaskIntoConstraints = false
        docView.addSubview(scrollStack)
        scrollView.documentView = docView

        NSLayoutConstraint.activate([
            scrollStack.leadingAnchor.constraint(equalTo: docView.leadingAnchor),
            scrollStack.trailingAnchor.constraint(equalTo: docView.trailingAnchor),
            scrollStack.topAnchor.constraint(equalTo: docView.topAnchor),
            scrollStack.bottomAnchor.constraint(equalTo: docView.bottomAnchor),
            docView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
        ])

        view.addSubview(gameSelector)
        view.addSubview(headerCard)
        view.addSubview(kpiStack)
        view.addSubview(badgePanel)
        view.addSubview(scrollView)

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

            badgePanel.topAnchor.constraint(equalTo: kpiStack.bottomAnchor, constant: 10),
            badgePanel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            badgePanel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            scrollView.topAnchor.constraint(equalTo: badgePanel.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -14),
        ])

        applyTheme()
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
        difficultyLabel.stringValue = L10n.tr("难度模式", en: "Difficulty", ja: "難易度")
        updateDifficultySegmentLabels()
        startButton.title = L10n.tr("开始窗口捉迷藏", en: "Play Hide & Seek", ja: "かくれんぼを始める")
        resetButton.title = L10n.tr("清空纪录", en: "Reset Stats", ja: "記録を消去")
        badgeTitleLabel.stringValue = L10n.tr("成就徽章", en: "Achievements", ja: "実績バッジ")
        reloadData()
    }

    func reloadData() {
        guard isViewLoaded else { return }
        let desc = MiniGameDescriptor.all.first { $0.id == selectedGame } ?? MiniGameDescriptor.all[0]
        let stats = (recordStore ?? world.miniGameRecords)?.hideAndSeek ?? HideAndSeekStats()

        titleLabel.stringValue = desc.title
        subtitleLabel.stringValue = L10n.tr(
            "当前下一局难度: \(stats.nextAutoDifficulty.label)",
            en: "Next Auto Difficulty: \(stats.nextAutoDifficulty.label)",
            ja: "次の自動難易度: \(stats.nextAutoDifficulty.label)"
        )
        summaryLabel.stringValue = desc.summary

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

        rebuildBadges(stats: stats)
        rebuildScrollSections(stats: stats)
        applyTheme()
    }

    private func rebuildBadges(stats: HideAndSeekStats) {
        badgeStack.arrangedSubviews.forEach {
            badgeStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let p = AppearanceManager.shared.palette
        for badge in HideAndSeekBadge.allCases {
            let unlocked = stats.unlockedBadges.contains(badge)
            let pill = PixelPanelView()
            pill.usesCardBackground = false
            pill.showsDropShadow = false
            pill.customFill = unlocked ? p.primaryBtnBg.withAlphaComponent(0.16) : p.panelBg.withAlphaComponent(0.55)
            pill.customBorder = unlocked ? p.primaryBtnBg : p.border.withAlphaComponent(0.30)
            pill.toolTip = badge.detail

            let iconTitle = NSTextField(labelWithString: (unlocked ? "🏅 " : "🔒 ") + badge.title)
            iconTitle.font = .systemFont(ofSize: 11, weight: .bold)
            iconTitle.textColor = unlocked ? p.textPrimary : p.textSecondary
            iconTitle.translatesAutoresizingMaskIntoConstraints = false
            pill.addSubview(iconTitle)
            NSLayoutConstraint.activate([
                iconTitle.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 8),
                iconTitle.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -8),
                iconTitle.topAnchor.constraint(equalTo: pill.topAnchor, constant: 6),
                iconTitle.bottomAnchor.constraint(equalTo: pill.bottomAnchor, constant: -6),
            ])
            badgeStack.addArrangedSubview(pill)
        }
    }

    private func rebuildScrollSections(stats: HideAndSeekStats) {
        scrollStack.arrangedSubviews.forEach {
            scrollStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let p = AppearanceManager.shared.palette

        // Section 1: Pet leaderboard
        let leaderPanel = PixelPanelView()
        let leaderHeader = NSTextField(labelWithString: L10n.tr("宠物躲藏排行榜", en: "Pet Hiding Leaderboard", ja: "ペット隠れランキング"))
        leaderHeader.font = .systemFont(ofSize: 13.5, weight: .bold)
        leaderHeader.textColor = p.textPrimary

        let leaderRows = NSStackView()
        leaderRows.orientation = .vertical
        leaderRows.alignment = .leading
        leaderRows.spacing = 6

        let ranked = stats.rankedPetStats
        let kingID = stats.hideKingPetStat?.petID
        let exposedID = stats.mostExposedPetStat?.petID

        if ranked.isEmpty {
            let empty = NSTextField(labelWithString: L10n.tr(
                "还没有捉迷藏对局记录，点上方「开始窗口捉迷藏」来一局吧！",
                en: "No rounds recorded yet—click Play Hide & Seek above to start!",
                ja: "まだ記録がありません。上のボタンからかくれんぼを始めましょう！"
            ))
            empty.font = .systemFont(ofSize: 12)
            empty.textColor = p.textSecondary
            leaderRows.addArrangedSubview(empty)
        } else {
            for (idx, item) in ranked.prefix(12).enumerated() {
                let row = NSStackView()
                row.orientation = .horizontal
                row.spacing = 10
                row.alignment = .centerY

                let rankLbl = NSTextField(labelWithString: "#\(idx + 1)")
                rankLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
                rankLbl.textColor = p.textSecondary
                rankLbl.widthAnchor.constraint(equalToConstant: 28).isActive = true

                let def = Catalog.all.first { $0.id == item.petID }
                let petDisplayName = world.pets.first { $0.def.id == item.petID }?.def.localizedName
                    ?? def?.localizedName
                    ?? L10n.appDisplayName(id: item.petID, fallback: item.petID)
                let portrait = MiniGamePetThumbView(petID: item.petID)
                portrait.widthAnchor.constraint(equalToConstant: 24).isActive = true
                portrait.heightAnchor.constraint(equalToConstant: 24).isActive = true

                var roleBadge = ""
                if item.petID == kingID {
                    roleBadge = L10n.tr(" [👑躲猫猫之王]", en: " [👑Hide King]", ja: " [👑かくれんぼ王]")
                } else if item.petID == exposedID {
                    roleBadge = L10n.tr(" [👀露馅王]", en: " [👀Most Spotted]", ja: " [👀見つかり王]")
                }
                let nameLbl = NSTextField(labelWithString: petDisplayName + roleBadge)
                nameLbl.font = .systemFont(ofSize: 12, weight: .semibold)
                nameLbl.textColor = p.textPrimary

                let fastText = item.fastestCaughtSeconds.map {
                    L10n.tr(
                        String(format: " · 最快被抓 %.1fs", $0),
                        en: String(format: " · Fastest %.1fs", $0),
                        ja: String(format: " · 最速発見 %.1fs", $0)
                    )
                } ?? ""
                let detailLbl = NSTextField(
                    labelWithString: L10n.tr(
                        String(format: "藏身 %d 次 · 逃脱 %d 次 (%.0f%%) · 均时长 %.1fs%@",
                               item.roundsHidden, item.escapedCount, item.escapeRate * 100, item.averageHiddenSeconds, fastText),
                        en: String(format: "Hid %d · Escaped %d (%.0f%%) · Avg %.1fs%@",
                                   item.roundsHidden, item.escapedCount, item.escapeRate * 100, item.averageHiddenSeconds, fastText),
                        ja: String(format: "隠れ %d回 · 逃走 %d回 (%.0f%%) · 平均 %.1fs%@",
                                   item.roundsHidden, item.escapedCount, item.escapeRate * 100, item.averageHiddenSeconds, fastText)
                    )
                )
                detailLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
                detailLbl.textColor = p.textSecondary

                row.addArrangedSubview(rankLbl)
                row.addArrangedSubview(portrait)
                row.addArrangedSubview(nameLbl)
                row.addArrangedSubview(NSView())
                row.addArrangedSubview(detailLbl)
                leaderRows.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: leaderRows.widthAnchor).isActive = true
            }
        }

        let leaderInner = NSStackView(views: [leaderHeader, leaderRows])
        leaderInner.orientation = .vertical
        leaderInner.alignment = .leading
        leaderInner.spacing = 8
        leaderInner.translatesAutoresizingMaskIntoConstraints = false
        leaderPanel.addSubview(leaderInner)
        NSLayoutConstraint.activate([
            leaderInner.leadingAnchor.constraint(equalTo: leaderPanel.leadingAnchor, constant: 14),
            leaderInner.trailingAnchor.constraint(equalTo: leaderPanel.trailingAnchor, constant: -14),
            leaderInner.topAnchor.constraint(equalTo: leaderPanel.topAnchor, constant: 12),
            leaderInner.bottomAnchor.constraint(equalTo: leaderPanel.bottomAnchor, constant: -12),
            leaderRows.widthAnchor.constraint(equalTo: leaderInner.widthAnchor),
        ])
        scrollStack.addArrangedSubview(leaderPanel)
        leaderPanel.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true

        // Section 2: Recent rounds
        let recentPanel = PixelPanelView()
        let recentHeader = NSTextField(labelWithString: L10n.tr(
            "最近战绩（最近 \(HideAndSeekStats.maxRecentRounds) 局）",
            en: "Recent Rounds (Last \(HideAndSeekStats.maxRecentRounds))",
            ja: "最近の戦績（直近 \(HideAndSeekStats.maxRecentRounds) 戦）"
        ))
        recentHeader.font = .systemFont(ofSize: 13.5, weight: .bold)
        recentHeader.textColor = p.textPrimary

        let recentRows = NSStackView()
        recentRows.orientation = .vertical
        recentRows.alignment = .leading
        recentRows.spacing = 6

        if stats.recentRounds.isEmpty {
            let empty = NSTextField(labelWithString: L10n.tr("暂无对局战绩。", en: "No recent rounds yet.", ja: "戦績はまだありません。"))
            empty.font = .systemFont(ofSize: 12)
            empty.textColor = p.textSecondary
            recentRows.addArrangedSubview(empty)
        } else {
            for rec in stats.recentRounds {
                let row = NSStackView()
                row.orientation = .horizontal
                row.spacing = 8
                row.alignment = .centerY

                let gradeLbl = NSTextField(labelWithString: rec.grade.rawValue)
                gradeLbl.font = .monospacedSystemFont(ofSize: 12, weight: .bold)
                gradeLbl.alignment = .center
                gradeLbl.textColor = rec.cleared ? hex("F59E0B") : p.textSecondary
                gradeLbl.widthAnchor.constraint(equalToConstant: 24).isActive = true

                let statusText = rec.cleared
                    ? L10n.tr("全清 \(rec.foundPets)/\(rec.totalPets)", en: "Cleared \(rec.foundPets)/\(rec.totalPets)", ja: "クリア \(rec.foundPets)/\(rec.totalPets)")
                    : L10n.tr("找到 \(rec.foundPets)/\(rec.totalPets)", en: "Found \(rec.foundPets)/\(rec.totalPets)", ja: "発見 \(rec.foundPets)/\(rec.totalPets)")
                let mvpName = rec.mvpPetID.flatMap { id in
                    world.pets.first { $0.def.id == id }?.def.localizedName
                        ?? Catalog.all.first { $0.id == id }?.localizedName
                        ?? L10n.appDisplayName(id: id, fallback: id)
                }
                let mvpText = mvpName.map { " · MVP \($0)" } ?? ""
                let bestText = rec.isNewBest ? " · NEW BEST" : ""
                let summary = NSTextField(
                    labelWithString: L10n.tr(
                        String(format: "%@ · %@ · %.1fs · 命中 %.0f%% · 连击 x%d · 掀窗 %d%@%@",
                               rec.difficulty.label, statusText, rec.durationSeconds, rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches, mvpText, bestText),
                        en: String(format: "%@ · %@ · %.1fs · Acc %.0f%% · Combo x%d · Flushed %d%@%@",
                                   rec.difficulty.label, statusText, rec.durationSeconds, rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches, mvpText, bestText),
                        ja: String(format: "%@ · %@ · %.1fs · 命中 %.0f%% · コンボ x%d · めくり %d%@%@",
                                   rec.difficulty.label, statusText, rec.durationSeconds, rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches, mvpText, bestText)
                    )
                )
                summary.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
                summary.textColor = p.textPrimary

                let dateLbl = NSTextField(labelWithString: Self.dateFormatter.string(from: rec.playedAt))
                dateLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
                dateLbl.textColor = p.textSecondary

                row.addArrangedSubview(gradeLbl)
                row.addArrangedSubview(summary)
                row.addArrangedSubview(NSView())
                row.addArrangedSubview(dateLbl)
                recentRows.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: recentRows.widthAnchor).isActive = true
            }
        }

        let recentInner = NSStackView(views: [recentHeader, recentRows])
        recentInner.orientation = .vertical
        recentInner.alignment = .leading
        recentInner.spacing = 8
        recentInner.translatesAutoresizingMaskIntoConstraints = false
        recentPanel.addSubview(recentInner)
        NSLayoutConstraint.activate([
            recentInner.leadingAnchor.constraint(equalTo: recentPanel.leadingAnchor, constant: 14),
            recentInner.trailingAnchor.constraint(equalTo: recentPanel.trailingAnchor, constant: -14),
            recentInner.topAnchor.constraint(equalTo: recentPanel.topAnchor, constant: 12),
            recentInner.bottomAnchor.constraint(equalTo: recentPanel.bottomAnchor, constant: -12),
            recentRows.widthAnchor.constraint(equalTo: recentInner.widthAnchor),
        ])
        scrollStack.addArrangedSubview(recentPanel)
        recentPanel.widthAnchor.constraint(equalTo: scrollStack.widthAnchor).isActive = true
    }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        titleLabel.textColor = p.textPrimary
        subtitleLabel.textColor = p.primaryBtnBg
        summaryLabel.textColor = p.textSecondary
        difficultyLabel.textColor = p.textSecondary
        badgeTitleLabel.textColor = p.textPrimary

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
        badgePanel.needsDisplay = true
    }

    @objc private func selectGameClicked(_ sender: PixelActionButton) {
        selectedGame = .hideAndSeek
        reloadData()
    }

    @objc private func difficultySegmentChanged(_ sender: NSSegmentedControl) {
        let chosen: HideAndSeekDifficulty?
        switch sender.selectedSegment {
        case 1: chosen = .standard
        case 2: chosen = .tricky
        case 3: chosen = .master
        default: chosen = nil
        }
        (recordStore ?? world.miniGameRecords)?.setPreferredDifficulty(chosen)
        reloadData()
    }

    @objc private func startHideAndSeekClicked() {
        onStartHideAndSeek?()
    }

    @objc private func resetRecordsClicked() {
        let alert = NSAlert()
        alert.messageText = L10n.tr("清空「窗口捉迷藏」战绩？", en: "Reset Hide & Seek Stats?", ja: "「ウィンドウかくれんぼ」の記録を消去しますか？")
        alert.informativeText = L10n.tr(
            "将重置所有最快全清时间、连胜记录、成就徽章和宠物躲藏排行榜，且不可恢复。",
            en: "This will permanently clear all best times, win streaks, badges, and pet leaderboards.",
            ja: "最速クリア記録、連勝記録、実績バッジ、ペットランキングがすべて完全にリセットされます。"
        )
        alert.alertStyle = .warning
        alert.addButton(withTitle: L10n.tr("确认清空", en: "Reset", ja: "消去"))
        alert.addButton(withTitle: L10n.tr("取消", en: "Cancel", ja: "キャンセル"))
        if alert.runModal() == .alertFirstButtonReturn {
            (recordStore ?? world.miniGameRecords)?.resetHideAndSeekRecords()
            reloadData()
        }
    }
}

private final class FlippedGamesDocumentView: NSView {
    override var isFlipped: Bool { true }
}

private final class MiniGamePetThumbView: NSView {
    private let petID: String

    init(petID: String) {
        self.petID = petID
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext,
              let def = Catalog.all.first(where: { $0.id == petID }) else { return }
        let rows = def.sprite.normal.rows()
        let cols = rows.map(\.count).max() ?? 16
        let h = max(1, rows.count)
        let px = max(0.5, min(bounds.width / CGFloat(cols), bounds.height / CGFloat(h)))
        let ox = ((bounds.width - CGFloat(cols) * px) / 2).rounded()
        let oy = ((bounds.height - CGFloat(h) * px) / 2).rounded()
        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(
            rows,
            palette: def.sprite.palette,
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
