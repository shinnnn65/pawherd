import AppKit

// MARK: - 底部横向 7 宠物正方形像素头像坞（Roster Dock）

final class PetRosterDockView: NSView {
    var onSelectPet: ((Pet) -> Void)?

    private let stack = NSStackView()
    private var slots: [PetDockSlotView] = []

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.distribution = .fillEqually
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        if p.isDark {
            PixelDraw.drawPixelBox(
                in: bounds,
                fill: p.dockContainerBg,
                border: p.dockContainerBorder,
                borderWidth: 2,
                cornerSteps: 2,
                ctx: ctx
            )
        }
    }

    func update(pets: [Pet], selectedID: String?) {
        if !slots.map(\.pet).elementsEqual(pets, by: { $0 === $1 }) {
            slots.forEach { $0.removeFromSuperview() }
            slots = pets.map { pet in
                let slot = PetDockSlotView(pet: pet)
                slot.onClick = { [weak self] in self?.onSelectPet?(pet) }
                slot.widthAnchor.constraint(equalToConstant: 78).isActive = true
                slot.heightAnchor.constraint(equalToConstant: 68).isActive = true
                stack.addArrangedSubview(slot)
                return slot
            }
        }
        for slot in slots {
            slot.isSelected = (slot.pet.def.id == selectedID)
            slot.needsDisplay = true
        }
        needsDisplay = true
    }

    func applyTheme() {
        slots.forEach { $0.needsDisplay = true }
        needsDisplay = true
    }
}

private final class PetDockSlotView: NSView {
    let pet: Pet
    var isSelected = false
    var onClick: (() -> Void)?

    private var isHovered = false
    private var tracking: NSTrackingArea?

    init(pet: Pet) {
        self.pet = pet
        super.init(frame: .zero)
        toolTip = "\(pet.def.localizedName) Lv.\(pet.level)"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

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
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onClick?()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette

        let fill = isSelected ? p.dockSlotSelectedBg : (isHovered ? p.dockSlotHoverBg : p.dockSlotBg)
        let border = isSelected ? p.dockSlotSelectedBorder : p.border
        let boxRect = CGRect(x: 0, y: 2, width: bounds.width, height: bounds.height - 2)
        PixelDraw.drawPixelBox(
            in: boxRect,
            fill: fill,
            border: border,
            innerHighlight: isSelected ? p.dockSlotSelectedBorder.withAlphaComponent(0.55) : p.border.withAlphaComponent(0.15),
            dropShadow: p.shadow,
            borderWidth: 2,
            cornerSteps: 2,
            ctx: ctx
        )

        // 饱满居中的像素宠物头像（占格子约 68%）
        let sprite = pet.def.sprite
        let variant = pet.variant
        let sleeping = pet.inNest
        let rows = variant.rows(resting: sleeping, eyesClosed: sleeping)
        let maxGrid = CGFloat(max(variant.width, variant.height)) / sprite.pixelDensity + 2
        let scale = max(1.0, min(2.0, (min(boxRect.width - 14, boxRect.height - 12) / maxGrid)))
        let crispScale = (scale * 2).rounded(.down) / 2 / sprite.pixelDensity
        let sw = CGFloat(variant.width) * crispScale
        let sh = CGFloat(variant.height) * crispScale
        let ox = (boxRect.midX - sw / 2).rounded()
        let oy = (boxRect.midY - sh / 2).rounded()

        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(
            rows,
            palette: sprite.palette,
            x: ox, y: oy, px: crispScale,
            stickerOutline: false,
            connectOutlineCorners: false,
            pixelBleed: 0.1,
            ctx: ctx
        ) { ch in
            ch == "_" && sleeping ? sprite.dimmedCursorColor : nil
        }

        // 圆润小状态圆点（与设计稿一致）
        let dotColor: NSColor
        if pet.inNest {
            dotColor = hex("94A3B8")
        } else if pet.state == .returningToNest || pet.working {
            dotColor = hex("F59E0B")
        } else if !pet.appRunning {
            dotColor = hex("38BDF8")
        } else {
            dotColor = hex("22C55E")
        }
        ctx.setShouldAntialias(true)
        let dotRect = CGRect(x: boxRect.maxX - 13, y: boxRect.maxY - 13, width: 7, height: 7)
        ctx.setFillColor(p.border.withAlphaComponent(0.75).cgColor)
        ctx.fillEllipse(in: dotRect.insetBy(dx: -1, dy: -1))
        ctx.setFillColor(dotColor.cgColor)
        ctx.fillEllipse(in: dotRect)
        ctx.restoreGState()
    }
}

// MARK: - 底部选中宠物像素档案卡（简洁双行排版，对齐设计稿图 1 & 2）

final class PetDetailCardView: NSView {
    var onTogglePresence: ((Pet) -> Void)?
    var onLaunchApp: ((Pet) -> Void)?
    var onRestoreAuto: ((Pet) -> Void)?
    var onCaptureWild: ((WildEncounter) -> Void)?
    var onSkipWild: ((WildEncounter) -> Void)?

    private let panel = PixelPanelView()
    private let portraitBox = PixelPortraitTileView()
    private let nameLabel = NSTextField(labelWithString: "")
    private let statsLabel = NSTextField(labelWithString: "")
    private let presenceButton = PixelActionButton(title: L10n.tr("出来溜达", en: "Send Out", ja: "お出かけ"), style: .secondary)
    private let launchButton = PixelActionButton(title: L10n.tr("启动软件", en: "Launch App", ja: "アプリを開く"), style: .primary)
    private let autoButton = PixelActionButton(title: L10n.radialAutoFollow, style: .mint)

    private var currentPet: Pet?
    private var currentWildEncounter: WildEncounter?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        panel.usesCardBackground = true
        panel.showsDropShadow = true
        panel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(panel)

        nameLabel.font = NSFont.monospacedSystemFont(ofSize: 16, weight: .bold)
        statsLabel.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)

        presenceButton.target = self
        presenceButton.action = #selector(tapPresence)
        launchButton.target = self
        launchButton.action = #selector(tapLaunch)
        autoButton.target = self
        autoButton.action = #selector(tapAuto)
        autoButton.minWidth = 86

        let infoStack = NSStackView(views: [nameLabel, statsLabel])
        infoStack.orientation = .vertical
        infoStack.alignment = .leading
        infoStack.spacing = 4

        let actionStack = NSStackView(views: [autoButton, presenceButton, launchButton])
        actionStack.orientation = .horizontal
        actionStack.alignment = .centerY
        actionStack.spacing = 10

        portraitBox.translatesAutoresizingMaskIntoConstraints = false
        infoStack.translatesAutoresizingMaskIntoConstraints = false
        actionStack.translatesAutoresizingMaskIntoConstraints = false

        panel.addSubview(portraitBox)
        panel.addSubview(infoStack)
        panel.addSubview(actionStack)

        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: topAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),

            portraitBox.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            portraitBox.centerYAnchor.constraint(equalTo: panel.centerYAnchor, constant: 1),
            portraitBox.widthAnchor.constraint(equalToConstant: 58),
            portraitBox.heightAnchor.constraint(equalToConstant: 58),

            infoStack.leadingAnchor.constraint(equalTo: portraitBox.trailingAnchor, constant: 14),
            infoStack.centerYAnchor.constraint(equalTo: panel.centerYAnchor, constant: 1),
            infoStack.trailingAnchor.constraint(lessThanOrEqualTo: actionStack.leadingAnchor, constant: -12),

            actionStack.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -16),
            actionStack.centerYAnchor.constraint(equalTo: panel.centerYAnchor, constant: 1),
        ])

        applyTheme()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func reloadLanguage() {
        autoButton.title = L10n.radialAutoFollow
        if let wild = currentWildEncounter {
            update(wildEncounter: wild, previewPet: portraitBox.pet)
        } else {
            update(pet: currentPet)
        }
    }

    func update(pet: Pet?) {
        currentWildEncounter = nil
        currentPet = pet
        portraitBox.pet = pet
        portraitBox.needsDisplay = true

        guard let pet else {
            nameLabel.stringValue = L10n.tr("暂无宠物", en: "No Pets Yet", ja: "まだペットがいません")
            statsLabel.stringValue = L10n.tr(
                "安装并打开常用软件，即可慢慢遇到新的桌面伙伴",
                en: "Use your everyday apps to gradually encounter new desktop companions",
                ja: "普段使っているアプリを開くうちに、新しい仲間と出会えます"
            )
            presenceButton.isHidden = true
            launchButton.isHidden = true
            autoButton.isHidden = true
            return
        }

        presenceButton.isHidden = false
        launchButton.isHidden = false
        autoButton.isHidden = (pet.mode == .auto)

        nameLabel.stringValue = "\(pet.def.localizedName)  Lv.\(pet.level) · \(pet.personality.archetype.displayName)"
        var parts: [String] = []
        if pet.activeDays > 0 || pet.growthXP > 0 {
            let nextNeed = PetGrowthProfile.xpRequired(forLevel: min(99, pet.level + 1)) - pet.growthXP
            let xpHint = pet.level >= 99
                ? L10n.tr("已满级", en: "Max Level", ja: "最大レベル")
                : L10n.tr("距下级还差 \(max(0, nextNeed)) XP", en: "\(max(0, nextNeed)) XP to next", ja: "次まであと \(max(0, nextNeed)) XP")
            parts.append(L10n.tr("活跃 \(pet.activeDays) 天 (\(xpHint))", en: "\(pet.activeDays) active days (\(xpHint))", ja: "アクティブ \(pet.activeDays) 日 (\(xpHint))"))
        }
        if pet.def.isCodingAgent {
            if pet.stats.activeSeconds >= 60 {
                parts.append(L10n.tr("\(fmtDuration(pet.stats.activeSeconds)) 活跃", en: "\(fmtDuration(pet.stats.activeSeconds)) active", ja: "稼働 \(fmtDuration(pet.stats.activeSeconds))"))
            }
            parts.append("\(fmtTokens(pet.stats.tokens)) tokens")
            parts.append(L10n.tr("\(pet.stats.sessions) 会话", en: "\(pet.stats.sessions) sessions", ja: "\(pet.stats.sessions) セッション"))
        } else {
            parts.append(L10n.tr("\(fmtDuration(pet.stats.activeSeconds)) 活跃", en: "\(fmtDuration(pet.stats.activeSeconds)) active", ja: "稼働 \(fmtDuration(pet.stats.activeSeconds))"))
            parts.append(L10n.tr("\(pet.stats.activationCount) 次使用", en: "\(pet.stats.activationCount) launches", ja: "\(pet.stats.activationCount) 回起動"))
        }
        parts.append(pet.hungerLabel)
        statsLabel.stringValue = parts.joined(separator: " · ")

        let canLetOut = pet.inNest || pet.state == .returningToNest
        presenceButton.title = canLetOut
            ? L10n.tr("出来溜达", en: "Send Out", ja: "お出かけ")
            : L10n.tr("回窝睡觉", en: "Send Home", ja: "おうちへ")
        launchButton.title = pet.appRunning
            ? L10n.tr("切到软件", en: "Switch to App", ja: "アプリへ切替")
            : L10n.tr("启动软件", en: "Launch App", ja: "アプリを起動")
    }

    func update(wildEncounter: WildEncounter?, previewPet: Pet?) {
        currentPet = nil
        currentWildEncounter = wildEncounter
        portraitBox.pet = previewPet
        portraitBox.needsDisplay = true

        guard let wild = wildEncounter, let previewPet else {
            nameLabel.stringValue = L10n.tr("暂时没有新的偶遇", en: "No New Encounters", ja: "新しい出会いはありません")
            statsLabel.stringValue = L10n.tr(
                "继续日常使用软件或开启新的终端会话，新伙伴就会悄悄出现",
                en: "Keep using your apps or start coding sessions—new companions will appear soon",
                ja: "普段どおりアプリやエージェントを使うと、新しい仲間が現れます"
            )
            presenceButton.isHidden = true
            launchButton.isHidden = true
            autoButton.isHidden = true
            return
        }

        autoButton.isHidden = true
        presenceButton.isHidden = false
        presenceButton.title = L10n.tr("跳过", en: "Skip", ja: "スキップ")
        launchButton.isHidden = false
        launchButton.title = L10n.tr("收养", en: "Adopt", ja: "お迎え")

        let shinyTag = wild.isShiny ? L10n.tr(" ★ 闪光", en: " ★ Shiny", ja: " ★ 色違い") : ""
        nameLabel.stringValue = "\(wild.localizedAppName)\(shinyTag) · \(previewPet.personality.archetype.displayName)"
        if wild.isCodingAgent {
            statsLabel.stringValue = L10n.tr(
                "Coding Agent · 野生偶遇中 · 点击「收养」以 Lv.1 加入图鉴",
                en: "Coding Agent · Wild Encounter · Click Adopt to join at Lv.1",
                ja: "Coding Agent · 野生遭遇中 · 「お迎え」で Lv.1 から図鑑へ"
            )
        } else {
            statsLabel.stringValue = L10n.tr(
                "已活跃 \(fmtDuration(wild.activeSecondsAtEncounter)) · 点击「收养」以 Lv.1 加入图鉴",
                en: "Active \(fmtDuration(wild.activeSecondsAtEncounter)) · Click Adopt to join at Lv.1",
                ja: "稼働 \(fmtDuration(wild.activeSecondsAtEncounter)) · 「お迎え」で Lv.1 から図鑑へ"
            )
        }
    }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        panel.needsDisplay = true
        portraitBox.needsDisplay = true
        nameLabel.textColor = p.textPrimary
        statsLabel.textColor = p.textSecondary
        presenceButton.needsDisplay = true
        launchButton.needsDisplay = true
        autoButton.needsDisplay = true
    }

    @objc private func tapPresence() {
        if let wild = currentWildEncounter {
            onSkipWild?(wild)
            return
        }
        if let pet = currentPet { onTogglePresence?(pet) }
    }

    @objc private func tapLaunch() {
        if let wild = currentWildEncounter {
            onCaptureWild?(wild)
            return
        }
        if let pet = currentPet { onLaunchApp?(pet) }
    }

    @objc private func tapAuto() {
        if let pet = currentPet { onRestoreAuto?(pet) }
    }
}

private final class PixelPortraitTileView: NSView {
    var pet: Pet?

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        PixelDraw.drawPixelBox(in: bounds, fill: p.portraitBg, border: p.border, borderWidth: 2, cornerSteps: 2, ctx: ctx)

        guard let pet else { return }
        let sprite = pet.def.sprite
        let variant = pet.variant
        let sleeping = pet.inNest
        let rows = variant.rows(resting: sleeping, eyesClosed: sleeping)
        let maxGrid = CGFloat(max(variant.width, variant.height)) / sprite.pixelDensity + 2
        let scale = max(1.0, min(2.0, (min(bounds.width - 10, bounds.height - 10) / maxGrid)))
        let crispScale = (scale * 2).rounded(.down) / 2 / sprite.pixelDensity
        let sw = CGFloat(variant.width) * crispScale
        let sh = CGFloat(variant.height) * crispScale
        let ox = (bounds.midX - sw / 2).rounded()
        let oy = (bounds.midY - sh / 2).rounded()

        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(
            rows,
            palette: sprite.palette,
            x: ox, y: oy, px: crispScale,
            stickerOutline: false,
            connectOutlineCorners: false,
            pixelBleed: 0.1,
            ctx: ctx
        ) { ch in
            ch == "_" && sleeping ? sprite.dimmedCursorColor : nil
        }
        ctx.restoreGState()
    }
}

// MARK: - 点击空间窗户弹出的外观设置浮窗（复用与设置页一致的控件，拖动时间实时预览窗景）

final class WindowAppearancePopupView: NSView {
    var onClose: (() -> Void)?

    private let panel = PixelPanelView()
    private let headingLabel = NSTextField(labelWithString: L10n.tr("外观", en: "Appearance", ja: "外観"))
    private let closeButton = PixelActionButton(title: "×", style: .secondary)
    private let appearanceControl = AppearanceSettingsControlView(compact: true)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        panel.usesCardBackground = true
        panel.showsDropShadow = true
        panel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(panel)

        headingLabel.font = .systemFont(ofSize: 14, weight: .bold)
        closeButton.fontSize = 13
        closeButton.minWidth = 28
        closeButton.target = self
        closeButton.action = #selector(tapClose)
        closeButton.toolTip = L10n.tr("关闭", en: "Close", ja: "閉じる")

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = NSStackView(views: [headingLabel, spacer, closeButton])
        header.orientation = .horizontal
        header.alignment = .centerY

        let content = NSStackView(views: [header, appearanceControl])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 10
        content.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(content)

        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: topAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),

            closeButton.widthAnchor.constraint(equalToConstant: 28),
            closeButton.heightAnchor.constraint(equalToConstant: 26),

            content.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),
            content.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -14),
            content.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),

            header.widthAnchor.constraint(equalTo: content.widthAnchor),
            appearanceControl.widthAnchor.constraint(equalTo: content.widthAnchor),
        ])

        applyTheme()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func reload() {
        appearanceControl.reload()
    }

    func reloadLanguage() {
        headingLabel.stringValue = L10n.tr("外观", en: "Appearance", ja: "外観")
        closeButton.toolTip = L10n.tr("关闭", en: "Close", ja: "閉じる")
        appearanceControl.reloadLanguage()
    }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        panel.needsDisplay = true
        headingLabel.textColor = p.textPrimary
        closeButton.needsDisplay = true
        appearanceControl.applyTheme()
    }

    @objc private func tapClose() {
        onClose?()
    }
}
