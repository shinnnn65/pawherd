import AppKit

final class SettingsViewController: NSViewController {
    enum Section: Int, CaseIterable {
        case appearance
        case general
        case pets
        case updates

        var title: String {
            switch self {
            case .appearance:
                return L10n.tr("外观与氛围", en: "Appearance", ja: "外観と雰囲気")
            case .general:
                return L10n.tr("通用", en: "General", ja: "一般")
            case .pets:
                return L10n.tr("伙伴与出行", en: "Pets & Roaming", ja: "ペットとお出かけ")
            case .updates:
                return L10n.tr("数据与更新", en: "Data & Updates", ja: "データと更新")
            }
        }

        var iconRows: [String] {
            switch self {
            case .appearance:
                // 太阳/氛围图标
                return [
                    "....X....",
                    ".X..X..X.",
                    "..XXXXX..",
                    "XX.XXX.XX",
                    "..XXXXX..",
                    ".X..X..X.",
                    "....X....",
                ]
            case .general:
                // 齿轮/滑块图标
                return [
                    "..XX.....",
                    "XXXXXXXXX",
                    "..XX.....",
                    ".........",
                    ".....XX..",
                    "XXXXXXXXX",
                    ".....XX..",
                ]
            case .pets:
                // 小爪印图标
                return [
                    ".XX...XX.",
                    ".XX...XX.",
                    ".........",
                    "XX.XXX.XX",
                    "..XXXXX..",
                    ".XXXXXXX.",
                    "..XX.XX..",
                ]
            case .updates:
                // 刷新/更新箭头图标
                return [
                    "..XXXXX..",
                    ".X.....XX",
                    "X.......X",
                    "X.......X",
                    "XX.....X.",
                    "..XXXXX..",
                    ".........",
                ]
            }
        }
    }

    private let world: PetWorld
    private let refreshStats: (@escaping () -> Void) -> Void

    var onToggleWildAlerts: ((Bool) -> Void)?
    var onChangeMaxDesktopPets: ((Int?) -> Void)?

    private let sidebarPanel = PixelPanelView()
    private var sidebarButtons: [Section: SettingsSidebarButton] = [:]
    private var sectionCards: [Section: PixelPanelView] = [:]
    private var selectedSection: Section = .appearance
    private var isProgrammaticScroll = false
    private var boundsObserver: NSObjectProtocol?

    private let themeChoices = WorldTheme.allCases.map(ThemeChoiceButton.init)
    private let appearanceControl = AppearanceSettingsControlView(compact: false)
    private var languageButtons: [AppLanguage: PixelActionButton] = [:]
    private let loginToggle = PixelToggleSwitch()
    private let loginStatus = NSTextField(labelWithString: "")
    private let soundEffectsToggle = PixelToggleSwitch()
    private let ambientSoundToggle = PixelToggleSwitch()
    private let ambientVolumeSlider = NSSlider(value: Double(AmbientAudioEngine.defaultVolume), minValue: 0.05, maxValue: 1.0, target: nil, action: nil)
    private let ambientVolumeValue = NSTextField(labelWithString: "")
    private let ambientVolumeRow = NSStackView()
    private let autoCheckToggle = PixelToggleSwitch()
    private let dailyCheckToggle = PixelToggleSwitch()
    private let wildAlertsToggle = PixelToggleSwitch()
    private let outingSlider = DesktopOutingSlider()
    private let outingValue = NSTextField(labelWithString: "")
    private let refreshLabel = NSTextField(labelWithString: "")
    private let versionLabel = NSTextField(labelWithString: "")

    private let checkButton = PixelActionButton(title: L10n.tr("检查更新…", en: "Check Updates…", ja: "アップデート確認…"), style: .primary)
    private let refreshButton = PixelActionButton(title: L10n.tr("立即刷新", en: "Refresh Now", ja: "今すぐ更新"), style: .mint)

    private var wildAlertsEnabled = true
    private var maxDesktopPets: Int? = EncounterSettings.defaultMaxDesktopPets
    private var hasRefreshedStats = false

    private let scrollView = NSScrollView()
    private let documentContainer = SettingsFlippedView()
    private var cards: [PixelPanelView] = []
    private var dividers: [SettingsDividerView] = []
    private var headingLabels: [NSTextField] = []
    private var bodyLabels: [NSTextField] = []
    private var secondaryLabels: [NSTextField] = []
    private let mascotView = SettingsMascotView()

    private var appearanceHeading: NSTextField?
    private var themeBodyLabel: NSTextField?
    private var generalHeading: NSTextField?
    private var languageBodyLabel: NSTextField?
    private var launchBodyLabel: NSTextField?
    private var soundBodyLabel: NSTextField?
    private var ambientBodyLabel: NSTextField?
    private var ambientVolumeBodyLabel: NSTextField?
    private var petsHeading: NSTextField?
    private var wildAlertsBodyLabel: NSTextField?
    private var outingCapBodyLabel: NSTextField?
    private var updatesHeading: NSTextField?
    private var autoCheckBodyLabel: NSTextField?
    private var dailyCheckBodyLabel: NSTextField?

    init(world: PetWorld, refreshStats: @escaping (@escaping () -> Void) -> Void) {
        self.world = world
        self.refreshStats = refreshStats
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    deinit {
        if let boundsObserver {
            NotificationCenter.default.removeObserver(boundsObserver)
        }
    }

    func updateEncounterSettings(alertsEnabled: Bool, maxDesktopPets: Int?) {
        self.wildAlertsEnabled = alertsEnabled
        self.maxDesktopPets = maxDesktopPets
        wildAlertsToggle.isOn = alertsEnabled
        guard !outingSlider.isTrackingMouse else { return }
        let finiteMax = max(24, world.pets.count, maxDesktopPets ?? 1)
        outingSlider.maxValue = Double(finiteMax) + 1
        outingSlider.doubleValue = maxDesktopPets.map(Double.init) ?? outingSlider.maxValue
        showOutingValue(maxDesktopPets)
    }

    func reloadPreferences() {
        appearanceControl.reload()
        updateLoginControls()
        soundEffectsToggle.isOn = SoundEffectsManager.shared.isEnabled
        ambientSoundToggle.isOn = AmbientAudioEngine.shared.isEnabled
        ambientVolumeSlider.doubleValue = Double(AmbientAudioEngine.shared.volume)
        updateAmbientVolumeUI()
        autoCheckToggle.isOn = AutoUpdater.shared.autoCheckEnabled
        dailyCheckToggle.isOn = AutoUpdater.shared.dailyCheckEnabled
        updateEncounterSettings(alertsEnabled: wildAlertsEnabled, maxDesktopPets: maxDesktopPets)
        mascotView.pet = world.pets.first(where: { $0.def.id == "claude" }) ?? world.pets.first
        mascotView.needsDisplay = true
    }

    func selectSection(_ section: Section, animated: Bool = true) {
        updateSidebarSelection(section)
        guard let card = sectionCards[section] else { return }
        documentContainer.layoutSubtreeIfNeeded()
        let clipView = scrollView.contentView
        let docHeight = documentContainer.frame.height
        let visibleHeight = clipView.bounds.height
        let maxY = max(0, docHeight - visibleHeight)
        let cardMinY = documentContainer.convert(card.bounds, from: card).minY
        let targetY = min(max(0, cardMinY - 12), maxY)
        let targetOrigin = NSPoint(x: 0, y: targetY)

        if animated {
            isProgrammaticScroll = true
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.22
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                clipView.animator().setBoundsOrigin(targetOrigin)
            }, completionHandler: { [weak self] in
                guard let self else { return }
                self.scrollView.reflectScrolledClipView(clipView)
                self.isProgrammaticScroll = false
            })
        } else {
            clipView.setBoundsOrigin(targetOrigin)
            scrollView.reflectScrolledClipView(clipView)
        }
    }

    override func loadView() {
        view = NSView()

        loginToggle.target = self
        loginToggle.action = #selector(changeLaunchAtLogin(_:))
        soundEffectsToggle.target = self
        soundEffectsToggle.action = #selector(changeSoundEffects(_:))
        ambientSoundToggle.target = self
        ambientSoundToggle.action = #selector(changeAmbientSound(_:))
        ambientVolumeSlider.target = self
        ambientVolumeSlider.action = #selector(changeAmbientVolume(_:))
        ambientVolumeSlider.isContinuous = true
        ambientVolumeValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        secondaryLabels.append(ambientVolumeValue)
        dailyCheckToggle.target = self
        dailyCheckToggle.action = #selector(changeAutoCheck(_:))
        autoCheckToggle.target = self
        autoCheckToggle.action = #selector(changeAutoCheck(_:))
        wildAlertsToggle.target = self
        wildAlertsToggle.action = #selector(changeWildAlerts(_:))
        outingSlider.target = self
        outingSlider.action = #selector(changeOutingLimit(_:))
        outingSlider.minValue = 1
        outingSlider.isContinuous = true
        outingSlider.setAccessibilityLabel(L10n.settingsOutingCapLabel)

        checkButton.target = self
        checkButton.action = #selector(checkForUpdates)
        checkButton.minWidth = 104

        refreshButton.target = self
        refreshButton.action = #selector(refreshLocalStats(_:))
        refreshButton.minWidth = 104

        loginStatus.font = .systemFont(ofSize: 11)
        versionLabel.font = .systemFont(ofSize: 12)
        refreshLabel.font = .systemFont(ofSize: 13, weight: .medium)
        outingValue.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        secondaryLabels.append(contentsOf: [loginStatus, versionLabel])
        bodyLabels.append(contentsOf: [refreshLabel, outingValue])

        // 左侧固定锚点侧边栏
        sidebarPanel.usesCardBackground = false
        sidebarPanel.showsDropShadow = false
        sidebarPanel.translatesAutoresizingMaskIntoConstraints = false

        let navStack = NSStackView()
        navStack.orientation = .vertical
        navStack.alignment = .leading
        navStack.spacing = 6
        navStack.translatesAutoresizingMaskIntoConstraints = false
        for section in Section.allCases {
            let btn = SettingsSidebarButton(section: section, target: self, action: #selector(sidebarButtonClicked(_:)))
            btn.tag = section.rawValue
            btn.isSelected = (section == selectedSection)
            sidebarButtons[section] = btn
            navStack.addArrangedSubview(btn)
            btn.widthAnchor.constraint(equalTo: navStack.widthAnchor).isActive = true
        }
        sidebarPanel.addSubview(navStack)

        mascotView.translatesAutoresizingMaskIntoConstraints = false
        sidebarPanel.addSubview(mascotView)

        // 1. 外观与氛围卡片（与空间窗户弹窗共用同一套控件）
        let appearanceCard = makeCard(title: Section.appearance.title, headingRef: &appearanceHeading) { content in
            let themeLbl = self.makeBodyLabel(L10n.tr("全局主题", en: "Global Theme", ja: "テーマ"))
            self.themeBodyLabel = themeLbl
            content.addArrangedSubview(themeLbl)
            let themes = NSStackView(views: self.themeChoices)
            themes.distribution = .fill
            themes.spacing = 12
            content.addArrangedSubview(themes)
            themes.heightAnchor.constraint(equalToConstant: 102).isActive = true
            for choice in self.themeChoices {
                choice.widthAnchor.constraint(equalTo: choice.heightAnchor).isActive = true
                choice.heightAnchor.constraint(equalTo: themes.heightAnchor).isActive = true
            }
            content.addArrangedSubview(self.appearanceControl)
            self.appearanceControl.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }
        sectionCards[.appearance] = appearanceCard

        // 2. 通用卡片（语言 + 启动 + 音效）
        let generalCard = makeCard(title: Section.general.title, headingRef: &generalHeading) { content in
            let langLbl = self.makeBodyLabel(L10n.tr("界面语言", en: "App Language", ja: "表示言語"))
            self.languageBodyLabel = langLbl
            let btnRow = NSStackView()
            btnRow.orientation = .horizontal
            btnRow.spacing = 6
            btnRow.alignment = .centerY
            for (idx, lang) in AppLanguage.allCases.enumerated() {
                let btn = PixelActionButton(
                    title: lang.displayTitle,
                    style: LocalizationManager.shared.selection == lang ? .primary : .secondary,
                    target: self,
                    action: #selector(self.selectLanguage(_:))
                )
                btn.fontSize = 12
                btn.minWidth = 68
                btn.buttonHeight = 30
                btn.tag = idx
                self.languageButtons[lang] = btn
                btnRow.addArrangedSubview(btn)
            }
            let langRow = self.makeRow(leading: langLbl, trailing: btnRow)
            content.addArrangedSubview(langRow)
            langRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let div1 = self.makeDivider()
            content.addArrangedSubview(div1)
            div1.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let launchLbl = self.makeBodyLabel(L10n.tr("登录时打开 PawHerd", en: "Open PawHerd at Login", ja: "ログイン時に PawHerd を開く"))
            self.launchBodyLabel = launchLbl
            let launchLeft = NSStackView(views: [launchLbl, self.loginStatus])
            launchLeft.orientation = .vertical
            launchLeft.alignment = .leading
            launchLeft.spacing = 2
            let launchRow = self.makeRow(leading: launchLeft, trailing: self.loginToggle)
            content.addArrangedSubview(launchRow)
            launchRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let div2 = self.makeDivider()
            content.addArrangedSubview(div2)
            div2.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let soundLbl = self.makeBodyLabel(L10n.tr("启用音效", en: "Enable Sound Effects", ja: "効果音を有効にする"))
            self.soundBodyLabel = soundLbl
            let soundRow = self.makeRow(leading: soundLbl, trailing: self.soundEffectsToggle)
            content.addArrangedSubview(soundRow)
            soundRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let div3 = self.makeDivider()
            content.addArrangedSubview(div3)
            div3.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let ambientLbl = self.makeBodyLabel(L10n.tr("启用环境音", en: "Enable Ambient Sound", ja: "環境音を有効にする"))
            self.ambientBodyLabel = ambientLbl
            let ambientRow = self.makeRow(leading: ambientLbl, trailing: self.ambientSoundToggle)
            content.addArrangedSubview(ambientRow)
            ambientRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let volLbl = self.makeBodyLabel(L10n.tr("环境音音量", en: "Ambient Volume", ja: "環境音の音量"))
            self.ambientVolumeBodyLabel = volLbl
            self.ambientVolumeSlider.widthAnchor.constraint(equalToConstant: 148).isActive = true
            let volSpacer = NSView()
            volSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            self.ambientVolumeRow.orientation = .horizontal
            self.ambientVolumeRow.alignment = .centerY
            self.ambientVolumeRow.spacing = 10
            [volLbl, volSpacer, self.ambientVolumeSlider, self.ambientVolumeValue].forEach { self.ambientVolumeRow.addArrangedSubview($0) }
            content.addArrangedSubview(self.ambientVolumeRow)
            self.ambientVolumeRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }
        sectionCards[.general] = generalCard

        // 3. 伙伴与出行卡片
        let petsCard = makeCard(title: Section.pets.title, headingRef: &petsHeading) { content in
            let alertLbl = self.makeBodyLabel(L10n.tr("野生偶遇提示", en: "Wild Encounter Alerts", ja: "野生遭遇の通知"))
            self.wildAlertsBodyLabel = alertLbl
            let alertRow = self.makeRow(leading: alertLbl, trailing: self.wildAlertsToggle)
            content.addArrangedSubview(alertRow)
            alertRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let div = self.makeDivider()
            content.addArrangedSubview(div)
            div.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let capLbl = self.makeBodyLabel(L10n.settingsOutingCapLabel)
            self.outingCapBodyLabel = capLbl
            let capRow = self.makeRow(leading: capLbl, trailing: self.outingValue)

            let endpoints = ["1", "∞"].map { text in
                let label = NSTextField(labelWithString: text)
                label.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
                label.setContentCompressionResistancePriority(.required, for: .horizontal)
                self.secondaryLabels.append(label)
                return label
            }
            let sliderRow = NSStackView(views: [endpoints[0], self.outingSlider, endpoints[1]])
            sliderRow.orientation = .horizontal
            sliderRow.alignment = .centerY
            sliderRow.spacing = 10

            content.addArrangedSubview(capRow)
            content.addArrangedSubview(sliderRow)
            capRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            sliderRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }
        sectionCards[.pets] = petsCard

        // 4. 数据与更新卡片
        let updatesCard = makeCard(title: Section.updates.title, headingRef: &updatesHeading) { content in
            let statsRow = self.makeRow(leading: self.refreshLabel, trailing: self.refreshButton)
            content.addArrangedSubview(statsRow)
            statsRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let div = self.makeDivider()
            content.addArrangedSubview(div)
            div.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

            let autoLbl = self.makeBodyLabel(L10n.tr("启动时自动检查更新", en: "Check for Updates at Launch", ja: "起動時に自動確認"))
            self.autoCheckBodyLabel = autoLbl
            let dailyLbl = self.makeBodyLabel(L10n.tr("每天自动检查更新", en: "Check for Updates Daily", ja: "毎日自動確認"))
            self.dailyCheckBodyLabel = dailyLbl
            let autoRow = self.makeRow(leading: autoLbl, trailing: self.autoCheckToggle)
            let dailyRow = self.makeRow(leading: dailyLbl, trailing: self.dailyCheckToggle)
            let verRow = self.makeRow(leading: self.versionLabel, trailing: self.checkButton)

            content.addArrangedSubview(autoRow)
            content.addArrangedSubview(dailyRow)
            content.addArrangedSubview(verRow)
            autoRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            dailyRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            verRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }
        sectionCards[.updates] = updatesCard

        let stack = NSStackView(views: [appearanceCard, generalCard, petsCard, updatesCard])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .legacy
        scrollView.verticalScroller = PixelScroller()
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        documentContainer.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = documentContainer

        scrollView.contentView.postsBoundsChangedNotifications = true
        boundsObserver = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: scrollView.contentView,
            queue: .main
        ) { [weak self] _ in
            self?.syncSidebarToScrollPosition()
        }

        view.addSubview(sidebarPanel)
        view.addSubview(scrollView)
        documentContainer.addSubview(stack)

        NSLayoutConstraint.activate([
            sidebarPanel.topAnchor.constraint(equalTo: view.topAnchor, constant: 14),
            sidebarPanel.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -14),
            sidebarPanel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            sidebarPanel.widthAnchor.constraint(equalToConstant: 146),

            navStack.topAnchor.constraint(equalTo: sidebarPanel.topAnchor, constant: 12),
            navStack.leadingAnchor.constraint(equalTo: sidebarPanel.leadingAnchor, constant: 8),
            navStack.trailingAnchor.constraint(equalTo: sidebarPanel.trailingAnchor, constant: -8),

            mascotView.centerXAnchor.constraint(equalTo: sidebarPanel.centerXAnchor),
            mascotView.bottomAnchor.constraint(equalTo: sidebarPanel.bottomAnchor, constant: -10),
            mascotView.widthAnchor.constraint(equalToConstant: 74),
            mascotView.heightAnchor.constraint(equalToConstant: 44),

            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: sidebarPanel.trailingAnchor, constant: 6),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            documentContainer.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),

            stack.topAnchor.constraint(equalTo: documentContainer.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: documentContainer.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(equalTo: documentContainer.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: documentContainer.trailingAnchor, constant: -16),
            appearanceCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            generalCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            petsCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            updatesCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])

        reloadLanguage()
        reloadPreferences()
        applyTheme()
    }

    private func makeCard(title: String, headingRef: inout NSTextField?, build: (NSStackView) -> Void) -> PixelPanelView {
        let card = PixelPanelView()
        card.usesCardBackground = true
        card.showsDropShadow = true
        card.translatesAutoresizingMaskIntoConstraints = false
        cards.append(card)

        let heading = NSTextField(labelWithString: title)
        heading.font = .systemFont(ofSize: 15, weight: .bold)
        headingLabels.append(heading)
        headingRef = heading

        let content = NSStackView(views: [heading])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 10
        content.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(content)

        build(content)

        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            content.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
        ])
        return card
    }

    private func makeDivider() -> SettingsDividerView {
        let div = SettingsDividerView()
        div.translatesAutoresizingMaskIntoConstraints = false
        div.heightAnchor.constraint(equalToConstant: 2).isActive = true
        dividers.append(div)
        return div
    }

    private func makeBodyLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 13, weight: .medium)
        bodyLabels.append(label)
        return label
    }

    private func makeRow(leading: NSView, trailing: NSView) -> NSStackView {
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [leading, spacer, trailing])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        return row
    }

    private func updateSidebarSelection(_ section: Section) {
        selectedSection = section
        for (s, btn) in sidebarButtons {
            btn.isSelected = (s == section)
        }
    }

    private func syncSidebarToScrollPosition() {
        guard !isProgrammaticScroll else { return }
        let visibleRect = scrollView.contentView.documentVisibleRect
        let docHeight = documentContainer.frame.height

        // 滚到底部时自动高亮最后一项
        if docHeight > visibleRect.height + 4,
           visibleRect.maxY >= docHeight - 10 {
            if selectedSection != .updates {
                updateSidebarSelection(.updates)
            }
            return
        }

        let probeY = visibleRect.minY + 42
        var active: Section = .appearance
        for section in Section.allCases {
            if let card = sectionCards[section] {
                let cardMinY = documentContainer.convert(card.bounds, from: card).minY
                if cardMinY <= probeY {
                    active = section
                }
            }
        }
        if active != selectedSection {
            updateSidebarSelection(active)
        }
    }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        for choice in themeChoices {
            choice.state = choice.theme == AppearanceManager.shared.worldTheme ? .on : .off
            choice.needsDisplay = true
        }
        sidebarPanel.needsDisplay = true
        sidebarButtons.values.forEach { $0.needsDisplay = true }
        cards.forEach { $0.needsDisplay = true }
        dividers.forEach { $0.needsDisplay = true }
        scrollView.verticalScroller?.needsDisplay = true
        headingLabels.forEach { $0.textColor = p.textPrimary }
        bodyLabels.forEach { $0.textColor = p.textPrimary }
        secondaryLabels.forEach { $0.textColor = p.textSecondary }
        appearanceControl.reload()
        appearanceControl.applyTheme()
        languageButtons.values.forEach { $0.needsDisplay = true }
        loginToggle.needsDisplay = true
        soundEffectsToggle.needsDisplay = true
        ambientSoundToggle.needsDisplay = true
        ambientVolumeSlider.trackFillColor = p.primaryBtnShadow
        autoCheckToggle.needsDisplay = true
        dailyCheckToggle.needsDisplay = true
        wildAlertsToggle.needsDisplay = true
        outingSlider.trackFillColor = p.primaryBtnShadow
        checkButton.needsDisplay = true
        refreshButton.needsDisplay = true
        mascotView.needsDisplay = true
    }

    func reloadLanguage() {
        for (section, btn) in sidebarButtons {
            btn.title = section.title
        }
        appearanceHeading?.stringValue = Section.appearance.title
        themeBodyLabel?.stringValue = L10n.tr("全局主题", en: "Global Theme", ja: "テーマ")
        generalHeading?.stringValue = Section.general.title
        languageBodyLabel?.stringValue = L10n.tr("界面语言", en: "App Language", ja: "表示言語")
        launchBodyLabel?.stringValue = L10n.tr("登录时打开 PawHerd", en: "Open PawHerd at Login", ja: "ログイン時に PawHerd を開く")
        soundBodyLabel?.stringValue = L10n.tr("启用音效", en: "Enable Sound Effects", ja: "効果音を有効にする")
        ambientBodyLabel?.stringValue = L10n.tr("启用环境音", en: "Enable Ambient Sound", ja: "環境音を有効にする")
        ambientVolumeBodyLabel?.stringValue = L10n.tr("环境音音量", en: "Ambient Volume", ja: "環境音の音量")
        petsHeading?.stringValue = Section.pets.title
        wildAlertsBodyLabel?.stringValue = L10n.tr("野生偶遇提示", en: "Wild Encounter Alerts", ja: "野生遭遇の通知")
        outingCapBodyLabel?.stringValue = L10n.settingsOutingCapLabel
        updatesHeading?.stringValue = Section.updates.title
        autoCheckBodyLabel?.stringValue = L10n.tr("启动时自动检查更新", en: "Check for Updates at Launch", ja: "起動時に自動確認")
        dailyCheckBodyLabel?.stringValue = L10n.tr("每天自动检查更新", en: "Check for Updates Daily", ja: "毎日自動確認")

        outingSlider.setAccessibilityLabel(L10n.settingsOutingCapLabel)
        versionLabel.stringValue = L10n.tr("当前版本 \(AppVersion.current)", en: "Version \(AppVersion.current)", ja: "現在のバージョン \(AppVersion.current)")
        refreshLabel.stringValue = hasRefreshedStats
            ? L10n.tr("会话与 Token 数据已刷新", en: "Session & token stats refreshed", ja: "セッションとトークン統計を更新しました")
            : L10n.tr("会话与 Token 数据", en: "Session & Token Data", ja: "セッションとトークン統計")
        checkButton.title = L10n.tr("检查更新…", en: "Check Updates…", ja: "アップデート確認…")
        refreshButton.title = L10n.tr("立即刷新", en: "Refresh Now", ja: "今すぐ更新")

        let currentLang = LocalizationManager.shared.selection
        for (lang, btn) in languageButtons {
            btn.title = lang.displayTitle
            btn.style = (lang == currentLang) ? .primary : .secondary
        }
        for choice in themeChoices {
            choice.title = choice.theme.title
            choice.needsDisplay = true
        }
        appearanceControl.reloadLanguage()
        updateLoginControls()
        showOutingValue(maxDesktopPets)
    }

    private func updateLoginControls() {
        let status = LaunchAtLogin.status
        loginToggle.isOn = (status == .enabled || status == .requiresApproval)
        loginStatus.stringValue = status == .requiresApproval
            ? L10n.tr("等待在系统设置的登录项中批准", en: "Pending approval in System Settings → Login Items", ja: "システム設定のログイン項目での承認待ち")
            : ""
        loginStatus.isHidden = loginStatus.stringValue.isEmpty
    }

    @objc private func sidebarButtonClicked(_ sender: SettingsSidebarButton) {
        guard let section = Section(rawValue: sender.tag) else { return }
        selectSection(section, animated: true)
    }

    @objc private func selectLanguage(_ sender: PixelActionButton) {
        let all = AppLanguage.allCases
        guard all.indices.contains(sender.tag) else { return }
        LocalizationManager.shared.selection = all[sender.tag]
    }

    @objc private func changeLaunchAtLogin(_ sender: PixelToggleSwitch) {
        do {
            try LaunchAtLogin.setEnabled(sender.isOn)
        } catch {
            if let window = view.window {
                let alert = NSAlert()
                alert.messageText = L10n.tr("无法更改登录启动设置", en: "Unable to Update Login Item", ja: "ログイン時の起動設定を変更できませんでした")
                alert.informativeText = L10n.tr(
                    "请在 macOS 系统设置的「登录项」中查看 PawHerd。",
                    en: "Please check PawHerd under Login Items in macOS System Settings.",
                    ja: "macOS の「システム設定 → ログイン項目」で PawHerd をご確認ください。"
                )
                alert.addButton(withTitle: L10n.tr("好", en: "OK", ja: "OK"))
                alert.beginSheetModal(for: window)
            }
        }
        updateLoginControls()
    }

    @objc private func changeSoundEffects(_ sender: PixelToggleSwitch) {
        SoundEffectsManager.shared.isEnabled = sender.isOn
        if sender.isOn {
            SoundEffectsManager.shared.play(.toggleOn)
        }
    }

    private func updateAmbientVolumeUI() {
        let pct = Int((AmbientAudioEngine.shared.volume * 100).rounded())
        ambientVolumeValue.stringValue = "\(pct)%"
        ambientVolumeRow.isHidden = !ambientSoundToggle.isOn
    }

    @objc private func changeAmbientSound(_ sender: PixelToggleSwitch) {
        AmbientAudioEngine.shared.isEnabled = sender.isOn
        if sender.isOn {
            AmbientAudioEngine.shared.syncFromEnvironment()
        }
        updateAmbientVolumeUI()
    }

    @objc private func changeAmbientVolume(_ sender: NSSlider) {
        AmbientAudioEngine.shared.volume = Float(sender.doubleValue)
        updateAmbientVolumeUI()
    }

    @objc private func changeAutoCheck(_ sender: PixelToggleSwitch) {
        let updater = AutoUpdater.shared
        if sender === dailyCheckToggle {
            updater.dailyCheckEnabled = sender.isOn
        } else {
            updater.autoCheckEnabled = sender.isOn
        }
        updater.scheduleAutomaticChecks()
    }

    @objc private func changeWildAlerts(_ sender: PixelToggleSwitch) {
        wildAlertsEnabled = sender.isOn
        onToggleWildAlerts?(sender.isOn)
    }

    private func showOutingValue(_ cap: Int?) {
        let description = L10n.outingCapValue(cap)
        outingValue.stringValue = description
        outingSlider.setAccessibilityValueDescription(description)
    }

    @objc private func changeOutingLimit(_ sender: DesktopOutingSlider) {
        let position = sender.doubleValue.rounded()
        let cap = position < sender.maxValue ? Int(position) : nil
        showOutingValue(cap)
        guard !sender.isTrackingMouse else { return }
        sender.doubleValue = position
        guard cap != maxDesktopPets else { return }
        maxDesktopPets = cap
        onChangeMaxDesktopPets?(cap)
    }

    @objc private func checkForUpdates() {
        AutoUpdater.shared.checkForUpdates(silent: false)
    }

    @objc private func refreshLocalStats(_ sender: PixelActionButton) {
        sender.isEnabled = false
        refreshLabel.stringValue = L10n.tr("正在刷新会话与 Token 数据…", en: "Refreshing session & token stats…", ja: "セッションとトークン統計を更新中…")
        refreshStats { [weak self, weak sender] in
            self?.hasRefreshedStats = true
            self?.refreshLabel.stringValue = L10n.tr("会话与 Token 数据已刷新", en: "Session & token stats refreshed", ja: "セッションとトークン統計を更新しました")
            sender?.isEnabled = true
        }
    }
}

// MARK: - 左侧像素风锚点导航按钮

private final class SettingsSidebarButton: NSControl {
    let section: SettingsViewController.Section
    var title: String {
        didSet {
            setAccessibilityLabel(title)
            needsDisplay = true
        }
    }
    var isSelected: Bool = false {
        didSet {
            if isSelected != oldValue { needsDisplay = true }
        }
    }

    private var isHovered = false
    private var isPressed = false
    private var tracking: NSTrackingArea?

    init(section: SettingsViewController.Section, target: AnyObject?, action: Selector?) {
        self.section = section
        self.title = section.title
        super.init(frame: .zero)
        self.target = target
        self.action = action
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 130, height: 34)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        isPressed = false
        needsDisplay = true
    }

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

        if isSelected || isHovered || isPressed {
            let fill: NSColor
            let border: NSColor
            let highlight: NSColor?
            if isSelected {
                fill = p.tabActiveBg
                border = p.isDark ? p.tabActiveBorder : p.border
                highlight = p.tabActiveBorder.withAlphaComponent(p.isDark ? 0.35 : 0.75)
            } else {
                let hoverBase = p.tabInactiveBg.withAlphaComponent(isPressed ? 0.85 : 0.6)
                fill = hoverBase
                border = p.border.withAlphaComponent(0.55)
                highlight = nil
            }
            PixelDraw.drawPixelBox(
                in: bounds,
                fill: fill,
                border: border,
                innerHighlight: highlight,
                borderWidth: 2,
                cornerSteps: 1,
                ctx: ctx
            )
        }

        let fg = isSelected ? p.tabActiveText : (isHovered ? p.tabActiveText.withAlphaComponent(0.95) : p.tabInactiveText)
        let iconRows = section.iconRows
        let px: CGFloat = 1.5
        let iconW = CGFloat(iconRows.first?.count ?? 0) * px
        let iconH = CGFloat(iconRows.count) * px
        let iconX: CGFloat = 10
        let iconY: CGFloat = ((bounds.height - iconH) / 2).rounded()

        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(iconRows, palette: ["X": fg], x: iconX, y: iconY, px: px, ctx: ctx)
        ctx.restoreGState()

        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        let font = NSFont.systemFont(ofSize: 12.5, weight: isSelected ? .bold : .medium)
        let attr = NSAttributedString(
            string: title,
            attributes: [
                .font: font,
                .foregroundColor: fg,
                .paragraphStyle: para,
            ]
        )
        let textX = iconX + iconW + 8
        let textH = attr.size().height
        let textRect = CGRect(
            x: textX,
            y: ((bounds.height - textH) / 2).rounded(),
            width: max(20, bounds.width - textX - 8),
            height: textH
        )
        attr.draw(in: textRect)
    }
}

/// 卡片内柔和的像素分隔线
private final class SettingsDividerView: NSView {
    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ctx.setFillColor(p.border.withAlphaComponent(p.isDark ? 0.35 : 0.14).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: bounds.width, height: 1))
        ctx.restoreGState()
    }
}

private final class DesktopOutingSlider: NSSlider {
    private(set) var isTrackingMouse = false

    override func mouseDown(with event: NSEvent) {
        isTrackingMouse = true
        super.mouseDown(with: event)
        isTrackingMouse = false
        // Preview each value during tracking and commit once on release.
        _ = sendAction(action, to: target)
    }
}

/// 保持设置滚动容器从顶部排布
private final class SettingsFlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// 趴在侧边栏底部打盹的小宠物装饰
private final class SettingsMascotView: NSView {
    var pet: Pet?

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        guard let def = pet?.def ?? Catalog.all.first(where: { $0.id == "claude" }) ?? Catalog.all.first else { return }
        let variant = def.sprite.normal
        let rows = variant.rows(sitting: true, eyesClosed: true)
        let px: CGFloat = 1.5 / def.sprite.pixelDensity

        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(
            rows,
            palette: def.sprite.palette,
            x: 24, y: 2, px: px,
            stickerOutline: false,
            connectOutlineCorners: false,
            pixelBleed: 0.1,
            ctx: ctx
        )
        ScreenOverlayView.drawGrid(
            Sprites.zzz,
            palette: ["X": p.zzzColor],
            x: 4, y: 18, px: 1.5,
            stickerOutline: true,
            outlineColor: p.zzzOutline,
            ctx: ctx
        )
        ctx.restoreGState()
    }
}

private final class ThemeChoiceButton: NSButton {
    let theme: WorldTheme
    override var isFlipped: Bool { false }

    init(_ theme: WorldTheme) {
        self.theme = theme
        super.init(frame: .zero)
        title = theme.title
        isBordered = false
        setButtonType(.pushOnPushOff)
        target = self
        action = #selector(selectTheme)
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func selectTheme() {
        state = .on
        AppearanceManager.shared.worldTheme = theme
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let palette = AppearanceManager.shared.palette
        let active = AppearanceManager.shared.worldTheme == theme
        let border = active ? hex("E98A22") : palette.border
        ctx.setShouldAntialias(false)
        func panel(_ rect: CGRect, _ color: NSColor) {
            ctx.setFillColor(color.cgColor)
            ctx.fill(rect.insetBy(dx: 4, dy: 0))
            ctx.fill(rect.insetBy(dx: 0, dy: 4))
        }
        panel(bounds, border)
        let inner = bounds.insetBy(dx: active ? 3 : 2, dy: active ? 3 : 2)
        panel(inner, palette.cardBg)
        let sky = CGRect(x: inner.minX, y: 27, width: inner.width, height: inner.maxY - 27)
        ctx.saveGState()
        ctx.clip(to: sky)
        panel(inner, hex(isHighlighted ? "477980" : "639DA5"))
        let scene = CabinScene(.init(), theme: theme)
        let px = min((sky.width - 6) / CGFloat(CabinScene.columns), (sky.height - 5) / CGFloat(CabinScene.rows))
        ScreenOverlayView.drawGrid(scene.artwork(), palette: scene.palette(hovered: false, glow: 0.5),
                                   x: (bounds.midX - CGFloat(CabinScene.columns) * px / 2).rounded(), y: sky.minY,
                                   px: px, stickerOutline: true, connectOutlineCorners: true, ctx: ctx)
        if active {
            let x = inner.maxX - 23
            let y = inner.maxY - 23
            ctx.setFillColor(border.cgColor)
            ctx.fill(CGRect(x: x, y: y, width: 18, height: 18))
            ScreenOverlayView.drawGrid(["......X", ".....XX", "X...XX.", "XX.XX..", ".XXX...", "..X...."],
                                       palette: ["X": .white], x: x + 2, y: y + 3, px: 2, ctx: ctx)
        }
        ctx.restoreGState()
        ctx.setShouldAntialias(true)
        let label = theme.title
        var fontSize: CGFloat = 13
        var text = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: fontSize, weight: .semibold),
                                                                   .foregroundColor: palette.textPrimary])
        if text.size().width > bounds.width - 10 {
            fontSize = 11
            text = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: fontSize, weight: .semibold),
                                                                  .foregroundColor: palette.textPrimary])
        }
        text.draw(at: CGPoint(x: (bounds.midX - text.size().width / 2).rounded(), y: 6))
    }
}
