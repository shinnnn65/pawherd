import AppKit

final class SettingsViewController: NSViewController {
    private let world: PetWorld
    private let refreshStats: (@escaping () -> Void) -> Void

    var onToggleWildAlerts: ((Bool) -> Void)?
    var onChangeMaxDesktopPets: ((Int?) -> Void)?

    private let themeChoices = WorldTheme.allCases.map(ThemeChoiceButton.init)
    private let appearanceControl = AppearanceSettingsControlView(compact: false)
    private let loginToggle = PixelToggleSwitch()
    private let loginStatus = NSTextField(labelWithString: "")
    private let autoCheckToggle = PixelToggleSwitch()
    private let dailyCheckToggle = PixelToggleSwitch()
    private let wildAlertsToggle = PixelToggleSwitch()
    private let outingSlider = DesktopOutingSlider()
    private let outingValue = NSTextField(labelWithString: "")
    private let refreshLabel = NSTextField(labelWithString: "会话与 Token 数据")
    private let versionLabel = NSTextField(labelWithString: "当前版本 \(AppVersion.current)")

    private let checkButton = PixelActionButton(title: "检查更新…", style: .primary)
    private let refreshButton = PixelActionButton(title: "立即刷新", style: .mint)

    private var wildAlertsEnabled = true
    private var maxDesktopPets: Int? = EncounterSettings.defaultMaxDesktopPets

    private let scrollView = NSScrollView()
    private let documentContainer = SettingsFlippedView()
    private var cards: [PixelPanelView] = []
    private var headingLabels: [NSTextField] = []
    private var bodyLabels: [NSTextField] = []
    private var secondaryLabels: [NSTextField] = []
    private let mascotView = SettingsMascotView()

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
        outingSlider.setAccessibilityLabel("桌面同时出行上限")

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
        let appearanceCard = makeCard(title: "外观") { content in
            content.addArrangedSubview(self.makeBodyLabel("全局主题"))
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

        // 2. 启动卡片
        let launchCard = makeCard(title: "启动") { content in
            let label = self.makeBodyLabel("登录时打开 PawHerd")
            let left = NSStackView(views: [label, self.loginStatus])
            left.orientation = .vertical
            left.alignment = .leading
            left.spacing = 2
            let row = self.makeRow(leading: left, trailing: self.loginToggle)
            content.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        // 3. 偶遇与出行卡片
        let encounterCard = makeCard(title: "偶遇与出行") { content in
            let alertRow = self.makeRow(leading: self.makeBodyLabel("野生偶遇提示"), trailing: self.wildAlertsToggle)
            let capRow = self.makeRow(leading: self.makeBodyLabel("桌面同时出行上限"), trailing: self.outingValue)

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

        // 4. 更新卡片
        let updateCard = makeCard(title: "更新") { content in
            let autoRow = self.makeRow(leading: self.makeBodyLabel("启动时自动检查更新"), trailing: self.autoCheckToggle)
            let verRow = self.makeRow(leading: self.versionLabel, trailing: self.checkButton)
            let dailyRow = self.makeRow(leading: self.makeBodyLabel("每天自动检查更新"), trailing: self.dailyCheckToggle)
            content.addArrangedSubview(autoRow)
            content.addArrangedSubview(dailyRow)
            dailyRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            content.addArrangedSubview(verRow)
            autoRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            verRow.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        // 5. 本地统计卡片
        let statsCard = makeCard(title: "本地统计") { content in
            let row = self.makeRow(leading: self.refreshLabel, trailing: self.refreshButton)
            content.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }

        let stack = NSStackView(views: [appearanceCard, launchCard, encounterCard, updateCard, statsCard])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.setCustomSpacing(38, after: appearanceCard)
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
            launchCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            encounterCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            updateCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            statsCard.widthAnchor.constraint(equalTo: stack.widthAnchor),

            mascotView.trailingAnchor.constraint(equalTo: launchCard.trailingAnchor, constant: -84),
            mascotView.bottomAnchor.constraint(equalTo: launchCard.topAnchor, constant: 8),
            mascotView.widthAnchor.constraint(equalToConstant: 74),
            mascotView.heightAnchor.constraint(equalToConstant: 44),
        ])

        reloadPreferences()
        applyTheme()
    }

    private func makeCard(title: String, build: (NSStackView) -> Void) -> PixelPanelView {
        let card = PixelPanelView()
        card.usesCardBackground = true
        card.showsDropShadow = true
        card.translatesAutoresizingMaskIntoConstraints = false
        cards.append(card)

        let heading = NSTextField(labelWithString: title)
        heading.font = .systemFont(ofSize: 15, weight: .bold)
        headingLabels.append(heading)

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
        loginToggle.needsDisplay = true
        autoCheckToggle.needsDisplay = true
        dailyCheckToggle.needsDisplay = true
        wildAlertsToggle.needsDisplay = true
        outingSlider.trackFillColor = p.primaryBtnShadow
        checkButton.needsDisplay = true
        refreshButton.needsDisplay = true
        mascotView.needsDisplay = true
    }

    private func updateLoginControls() {
        let status = LaunchAtLogin.status
        loginToggle.isOn = (status == .enabled || status == .requiresApproval)
        loginStatus.stringValue = status == .requiresApproval ? "等待在系统设置的登录项中批准" : ""
        loginStatus.isHidden = loginStatus.stringValue.isEmpty
    }

    @objc private func changeLaunchAtLogin(_ sender: PixelToggleSwitch) {
        do {
            try LaunchAtLogin.setEnabled(sender.isOn)
        } catch {
            if let window = view.window {
                let alert = NSAlert()
                alert.messageText = "无法更改登录启动设置"
                alert.informativeText = "请在 macOS 系统设置的「登录项」中查看 PawHerd。"
                alert.addButton(withTitle: "好")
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
        let description = cap.map { "\($0) 只" } ?? "无限"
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
        refreshLabel.stringValue = "正在刷新会话与 Token 数据…"
        refreshStats { [weak self, weak sender] in
            self?.refreshLabel.stringValue = "会话与 Token 数据已刷新"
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
        let text = NSAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                                                                  .foregroundColor: palette.textPrimary])
        text.draw(at: CGPoint(x: (bounds.midX - text.size().width / 2).rounded(), y: 6))
    }
}
