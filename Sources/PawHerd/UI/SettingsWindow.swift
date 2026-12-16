import AppKit

final class SettingsViewController: NSViewController {
    private let world: PetWorld
    private let refreshStats: (@escaping () -> Void) -> Void

    var onToggleWildAlerts: ((Bool) -> Void)?
    var onChangeMaxDesktopPets: ((Int?) -> Void)?

    private let themeChoices = WorldTheme.allCases.map(ThemeChoiceButton.init)
    private let appearanceControl = AppearanceSettingsControlView(compact: false)
    private var languageButtons: [AppLanguage: PixelActionButton] = [:]
    private let loginToggle = PixelToggleSwitch()
    private let loginStatus = NSTextField(labelWithString: "")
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
    private var headingLabels: [NSTextField] = []
    private var bodyLabels: [NSTextField] = []
    private var secondaryLabels: [NSTextField] = []
    private let mascotView = SettingsMascotView()

    private var appearanceHeading: NSTextField?
    private var themeBodyLabel: NSTextField?
    private var languageHeading: NSTextField?
    private var languageBodyLabel: NSTextField?
    private var launchHeading: NSTextField?
    private var launchBodyLabel: NSTextField?
    private var encounterHeading: NSTextField?
    private var wildAlertsBodyLabel: NSTextField?
    private var outingCapBodyLabel: NSTextField?
    private var updateHeading: NSTextField?
    private var autoCheckBodyLabel: NSTextField?
    private var dailyCheckBodyLabel: NSTextField?
    private var statsHeading: NSTextField?

    init(world: PetWorld, refreshStats: @escaping (@escaping () -> Void) -> Void) {
        self.world = world
        self.refreshStats = refreshStats
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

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
        autoCheckToggle.isOn = AutoUpdater.shared.autoCheckEnabled
        dailyCheckToggle.isOn = AutoUpdater.shared.dailyCheckEnabled
        updateEncounterSettings(alertsEnabled: wildAlertsEnabled, maxDesktopPets: maxDesktopPets)
        mascotView.pet = world.pets.first(where: { $0.def.id == "claude" }) ?? world.pets.first
        mascotView.needsDisplay = true
    }

    override func loadView() {
        view = NSView()

        loginToggle.target = self
        loginToggle.action = #selector(changeLaunchAtLogin(_:))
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

        // 1. 外观卡片（与空间窗户弹窗共用同一套控件）
        let appearanceCard = makeCard(title: L10n.tr("外观", en: "Appearance", ja: "外観"), headingRef: &appearanceHeading) { content in
            let themeLbl = self.makeBodyLabel(L10n.tr("全局主题", en: "Global Theme", ja: "テーマ"))
            self.themeBodyLabel = themeLbl
            content.addArrangedSubview(themeLbl)
            let themes = NSStackView(views: self.themeChoices)
            themes.distribution = .fill
            themes.spacing = 12
            content.addArrangedSubview(themes)
            themes.heightAnchor.constraint(equalToConstant: 106).isActive = true
            for choice in self.themeChoices {
                choice.widthAnchor.constraint(equalTo: choice.heightAnchor).isActive = true
                choice.heightAnchor.constraint(equalTo: themes.heightAnchor).isActive = true
            }
            content.addArrangedSubview(self.appearanceControl)
            self.appearanceControl.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        // 2. 语言卡片
        let languageCard = makeCard(title: L10n.tr("语言", en: "Language", ja: "言語"), headingRef: &languageHeading) { content in
            let langLbl = self.makeBodyLabel(L10n.tr("界面语言", en: "App Language", ja: "表示言語"))
            self.languageBodyLabel = langLbl
            let btnRow = NSStackView()
            btnRow.orientation = .horizontal
            btnRow.spacing = 8
            btnRow.alignment = .centerY
            for (idx, lang) in AppLanguage.allCases.enumerated() {
                let btn = PixelActionButton(
                    title: lang.displayTitle,
                    style: LocalizationManager.shared.selection == lang ? .primary : .secondary,
                    target: self,
                    action: #selector(self.selectLanguage(_:))
                )
                btn.fontSize = 12
                btn.minWidth = 72
                btn.buttonHeight = 30
                btn.tag = idx
                self.languageButtons[lang] = btn
                btnRow.addArrangedSubview(btn)
            }
            let row = self.makeRow(leading: langLbl, trailing: btnRow)
            content.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        // 3. 启动卡片
        let launchCard = makeCard(title: L10n.tr("启动", en: "Startup", ja: "起動"), headingRef: &launchHeading) { content in
            let label = self.makeBodyLabel(L10n.tr("登录时打开 PawHerd", en: "Open PawHerd at Login", ja: "ログイン時に PawHerd を開く"))
            self.launchBodyLabel = label
            let left = NSStackView(views: [label, self.loginStatus])
            left.orientation = .vertical
            left.alignment = .leading
            left.spacing = 2
            let row = self.makeRow(leading: left, trailing: self.loginToggle)
            content.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        // 4. 偶遇与出行卡片
        let encounterCard = makeCard(title: L10n.tr("偶遇与出行", en: "Encounters & Roaming", ja: "出会いとお出かけ"), headingRef: &encounterHeading) { content in
            let alertLbl = self.makeBodyLabel(L10n.tr("野生偶遇提示", en: "Wild Encounter Alerts", ja: "野生遭遇の通知"))
            self.wildAlertsBodyLabel = alertLbl
            let capLbl = self.makeBodyLabel(L10n.settingsOutingCapLabel)
            self.outingCapBodyLabel = capLbl
            let alertRow = self.makeRow(leading: alertLbl, trailing: self.wildAlertsToggle)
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

            content.addArrangedSubview(alertRow)
            content.addArrangedSubview(capRow)
            content.addArrangedSubview(sliderRow)
            alertRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            capRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            sliderRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        // 5. 更新卡片
        let updateCard = makeCard(title: L10n.tr("更新", en: "Updates", ja: "アップデート"), headingRef: &updateHeading) { content in
            let autoLbl = self.makeBodyLabel(L10n.tr("启动时自动检查更新", en: "Check for Updates at Launch", ja: "起動時に自動確認"))
            self.autoCheckBodyLabel = autoLbl
            let dailyLbl = self.makeBodyLabel(L10n.tr("每天自动检查更新", en: "Check for Updates Daily", ja: "毎日自動確認"))
            self.dailyCheckBodyLabel = dailyLbl
            let autoRow = self.makeRow(leading: autoLbl, trailing: self.autoCheckToggle)
            let verRow = self.makeRow(leading: self.versionLabel, trailing: self.checkButton)
            let dailyRow = self.makeRow(leading: dailyLbl, trailing: self.dailyCheckToggle)
            content.addArrangedSubview(autoRow)
            content.addArrangedSubview(dailyRow)
            dailyRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            content.addArrangedSubview(verRow)
            autoRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            verRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        // 6. 本地统计卡片
        let statsCard = makeCard(title: L10n.tr("本地统计", en: "Local Stats", ja: "ローカル統計"), headingRef: &statsHeading) { content in
            let row = self.makeRow(leading: self.refreshLabel, trailing: self.refreshButton)
            content.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        let stack = NSStackView(views: [appearanceCard, languageCard, launchCard, encounterCard, updateCard, statsCard])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.setCustomSpacing(38, after: languageCard)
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
        view.addSubview(scrollView)

        documentContainer.addSubview(stack)
        mascotView.translatesAutoresizingMaskIntoConstraints = false
        documentContainer.addSubview(mascotView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            documentContainer.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),

            stack.topAnchor.constraint(equalTo: documentContainer.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: documentContainer.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: documentContainer.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: documentContainer.trailingAnchor, constant: -24),
            appearanceCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            languageCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            launchCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            encounterCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            updateCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            statsCard.widthAnchor.constraint(equalTo: stack.widthAnchor),

            mascotView.trailingAnchor.constraint(equalTo: launchCard.trailingAnchor, constant: -84),
            mascotView.bottomAnchor.constraint(equalTo: launchCard.topAnchor, constant: 8),
            mascotView.widthAnchor.constraint(equalToConstant: 74),
            mascotView.heightAnchor.constraint(equalToConstant: 44),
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

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        for choice in themeChoices {
            choice.state = choice.theme == AppearanceManager.shared.worldTheme ? .on : .off
            choice.needsDisplay = true
        }
        cards.forEach { $0.needsDisplay = true }
        scrollView.verticalScroller?.needsDisplay = true
        headingLabels.forEach { $0.textColor = p.textPrimary }
        bodyLabels.forEach { $0.textColor = p.textPrimary }
        secondaryLabels.forEach { $0.textColor = p.textSecondary }
        appearanceControl.reload()
        appearanceControl.applyTheme()
        languageButtons.values.forEach { $0.needsDisplay = true }
        loginToggle.needsDisplay = true
        autoCheckToggle.needsDisplay = true
        dailyCheckToggle.needsDisplay = true
        wildAlertsToggle.needsDisplay = true
        outingSlider.trackFillColor = p.primaryBtnShadow
        checkButton.needsDisplay = true
        refreshButton.needsDisplay = true
        mascotView.needsDisplay = true
    }

    func reloadLanguage() {
        appearanceHeading?.stringValue = L10n.tr("外观", en: "Appearance", ja: "外観")
        themeBodyLabel?.stringValue = L10n.tr("全局主题", en: "Global Theme", ja: "テーマ")
        languageHeading?.stringValue = L10n.tr("语言", en: "Language", ja: "言語")
        languageBodyLabel?.stringValue = L10n.tr("界面语言", en: "App Language", ja: "表示言語")
        launchHeading?.stringValue = L10n.tr("启动", en: "Startup", ja: "起動")
        launchBodyLabel?.stringValue = L10n.tr("登录时打开 PawHerd", en: "Open PawHerd at Login", ja: "ログイン時に PawHerd を開く")
        encounterHeading?.stringValue = L10n.tr("偶遇与出行", en: "Encounters & Roaming", ja: "出会いとお出かけ")
        wildAlertsBodyLabel?.stringValue = L10n.tr("野生偶遇提示", en: "Wild Encounter Alerts", ja: "野生遭遇の通知")
        outingCapBodyLabel?.stringValue = L10n.settingsOutingCapLabel
        updateHeading?.stringValue = L10n.tr("更新", en: "Updates", ja: "アップデート")
        autoCheckBodyLabel?.stringValue = L10n.tr("启动时自动检查更新", en: "Check for Updates at Launch", ja: "起動時に自動確認")
        dailyCheckBodyLabel?.stringValue = L10n.tr("每天自动检查更新", en: "Check for Updates Daily", ja: "毎日自動確認")
        statsHeading?.stringValue = L10n.tr("本地统计", en: "Local Stats", ja: "ローカル統計")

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

/// 趴在设置卡片边缘打盹的小宠物装饰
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
