import AppKit

// MARK: - 宠物图鉴页

final class PetDexViewController: NSViewController, NSTextFieldDelegate {
    enum Filter: Int, CaseIterable {
        case all
        case desktop
        case inNest
        case encounters

        var title: String {
            switch self {
            case .all: return L10n.tr("全部", en: "All", ja: "すべて")
            case .desktop: return L10n.tr("出行", en: "Roaming", ja: "お出かけ")
            case .inNest: return L10n.tr("居家", en: "Cabin", ja: "おうち")
            case .encounters: return L10n.tr("偶遇", en: "Wild", ja: "遭遇")
            }
        }
    }

    let world: PetWorld

    private let toolbarStack = NSStackView()
    private var filterButtons: [Filter: PixelFilterPillButton] = [:]
    private let searchBox = PixelSearchBoxView()
    private let scrollView = NSScrollView()
    private let gridContainer = PetDexGridView()
    private let emptyStateLabel = NSTextField(labelWithString: "")
    private let bottomDivider = NSView()
    private let detailCard = PetDetailCardView()

    struct WildEntry {
        let encounter: WildEncounter
        let previewPet: Pet
    }

    private var activeFilter: Filter = .all
    private var searchQuery: String = ""
    private var orderedPets: [Pet] = []
    private var filteredPets: [Pet] = []
    private var selectedPetID: String?
    var wildEntries: [WildEntry] = []
    private var filteredWildEntries: [WildEntry] = []
    private var selectedWildID: String?
    var onCaptureEncounter: ((WildEncounter) -> Void)?
    var onSkipEncounter: ((WildEncounter) -> Void)?
    var encounterCount: Int { wildEntries.count }

    init(world: PetWorld) {
        self.world = world
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func loadView() {
        view = NSView()

        toolbarStack.orientation = .horizontal
        toolbarStack.alignment = .centerY
        toolbarStack.spacing = 8
        toolbarStack.translatesAutoresizingMaskIntoConstraints = false

        for filter in Filter.allCases {
            let btn = PixelFilterPillButton(title: filter.title, target: self, action: #selector(selectFilter(_:)))
            btn.tag = filter.rawValue
            filterButtons[filter] = btn
            toolbarStack.addArrangedSubview(btn)
        }

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        toolbarStack.addArrangedSubview(spacer)

        searchBox.textField.delegate = self
        searchBox.translatesAutoresizingMaskIntoConstraints = false
        searchBox.widthAnchor.constraint(equalToConstant: 186).isActive = true
        searchBox.heightAnchor.constraint(equalToConstant: 32).isActive = true
        toolbarStack.addArrangedSubview(searchBox)

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .legacy
        scrollView.verticalScroller = PixelScroller()
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = gridContainer

        gridContainer.onSelectPet = { [weak self] pet in
            self?.selectPet(pet)
        }
        gridContainer.onDoubleClickPet = { [weak self] pet in
            self?.togglePresence(for: pet)
        }
        gridContainer.onSelectWild = { [weak self] entry in
            self?.selectWild(entry)
        }

        emptyStateLabel.font = .systemFont(ofSize: 13, weight: .medium)
        emptyStateLabel.alignment = .center
        emptyStateLabel.isHidden = true
        emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false

        bottomDivider.wantsLayer = true
        bottomDivider.translatesAutoresizingMaskIntoConstraints = false

        detailCard.translatesAutoresizingMaskIntoConstraints = false
        detailCard.onTogglePresence = { [weak self] pet in
            self?.togglePresence(for: pet)
        }
        detailCard.onLaunchApp = { [weak self] pet in
            self?.world.wakeAndLaunch(pet)
            self?.reloadPets()
        }
        detailCard.onRestoreAuto = { [weak self] pet in
            self?.world.restoreAutomaticPresence(pet)
            self?.reloadPets()
        }
        detailCard.onCaptureWild = { [weak self] wild in
            self?.onCaptureEncounter?(wild)
        }
        detailCard.onSkipWild = { [weak self] wild in
            self?.onSkipEncounter?(wild)
        }

        view.addSubview(toolbarStack)
        view.addSubview(scrollView)
        view.addSubview(emptyStateLabel)
        view.addSubview(bottomDivider)
        view.addSubview(detailCard)

        NSLayoutConstraint.activate([
            toolbarStack.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            toolbarStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            toolbarStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            toolbarStack.heightAnchor.constraint(equalToConstant: 34),

            scrollView.topAnchor.constraint(equalTo: toolbarStack.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            scrollView.bottomAnchor.constraint(equalTo: bottomDivider.topAnchor, constant: -8),

            emptyStateLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),
            emptyStateLabel.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.leadingAnchor, constant: 24),
            emptyStateLabel.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.trailingAnchor, constant: -24),

            bottomDivider.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomDivider.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomDivider.heightAnchor.constraint(equalToConstant: 2),
            bottomDivider.bottomAnchor.constraint(equalTo: detailCard.topAnchor, constant: -10),

            detailCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            detailCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            detailCard.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -12),
            detailCard.heightAnchor.constraint(equalToConstant: 82),
        ])

        applyTheme()
        reloadPets()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        gridContainer.layoutTiles(forWidth: scrollView.contentSize.width)
    }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        bottomDivider.layer?.backgroundColor = p.divider.cgColor
        scrollView.verticalScroller?.needsDisplay = true
        emptyStateLabel.textColor = p.textSecondary
        filterButtons.values.forEach { $0.needsDisplay = true }
        searchBox.applyTheme()
        gridContainer.applyTheme()
        detailCard.applyTheme()
    }

    func reloadLanguage() {
        for (filter, btn) in filterButtons {
            btn.baseTitle = filter.title
        }
        searchBox.reloadLanguage()
        reloadPets()
        detailCard.reloadLanguage()
    }

    func reloadPets() {
        _ = view
        orderedPets = world.pets.sorted {
            if $0.level != $1.level { return $0.level > $1.level }
            return $0.def.localizedName.localizedStandardCompare($1.def.localizedName) == .orderedAscending
        }

        let desktopCount = orderedPets.filter { !$0.inNest }.count
        let nestCount = orderedPets.filter { $0.inNest }.count

        filterButtons[.all]?.update(badge: "\(orderedPets.count)", selected: activeFilter == .all)
        filterButtons[.desktop]?.update(badge: "\(desktopCount)", selected: activeFilter == .desktop)
        filterButtons[.inNest]?.update(badge: "\(nestCount)", selected: activeFilter == .inNest)
        filterButtons[.encounters]?.update(
            badge: encounterCount > 0 ? "\(encounterCount)" : nil,
            selected: activeFilter == .encounters,
            showsAlertDot: encounterCount > 0
        )

        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if activeFilter == .encounters {
            if query.isEmpty {
                filteredWildEntries = wildEntries
            } else {
                filteredWildEntries = wildEntries.filter { entry in
                    entry.encounter.appName.lowercased().contains(query) ||
                    entry.encounter.localizedAppName.lowercased().contains(query) ||
                    entry.previewPet.personality.archetype.displayName.lowercased().contains(query)
                }
            }
            if let id = selectedWildID, !filteredWildEntries.contains(where: { $0.encounter.id == id }) {
                selectedWildID = nil
            }
            if selectedWildID == nil {
                selectedWildID = filteredWildEntries.first?.encounter.id
            }
            let selectedEntry = filteredWildEntries.first(where: { $0.encounter.id == selectedWildID })
            gridContainer.updateWild(
                entries: filteredWildEntries,
                selectedID: selectedWildID,
                maxSlots: PetRosterStore.maxWildQueueCount,
                width: max(600, scrollView.contentSize.width)
            )
            detailCard.update(wildEncounter: selectedEntry?.encounter, previewPet: selectedEntry?.previewPet)
            emptyStateLabel.isHidden = true
            return
        }

        let base: [Pet]
        switch activeFilter {
        case .all: base = orderedPets
        case .desktop: base = orderedPets.filter { !$0.inNest }
        case .inNest: base = orderedPets.filter { $0.inNest }
        case .encounters: base = []
        }

        if query.isEmpty {
            filteredPets = base
        } else {
            filteredPets = base.filter { pet in
                pet.def.name.lowercased().contains(query) ||
                pet.def.localizedName.lowercased().contains(query) ||
                pet.personality.archetype.displayName.lowercased().contains(query)
            }
        }

        if let id = selectedPetID, !filteredPets.contains(where: { $0.def.id == id }) {
            selectedPetID = nil
        }
        if selectedPetID == nil {
            selectedPetID = filteredPets.first?.def.id
        }

        let selected = filteredPets.first(where: { $0.def.id == selectedPetID })
        gridContainer.update(pets: filteredPets, selectedID: selectedPetID, width: max(600, scrollView.contentSize.width))
        detailCard.update(pet: selected)

        if filteredPets.isEmpty {
            emptyStateLabel.isHidden = false
            switch activeFilter {
            case .encounters:
                emptyStateLabel.stringValue = L10n.tr("暂时没有遇到新宠物", en: "No new wild encounters right now", ja: "まだ新しい出会いはないようです")
            case .desktop:
                emptyStateLabel.stringValue = query.isEmpty
                    ? L10n.tr("还没有宠物出门溜达，可到「居家」双击卡片让它出门",
                              en: "No pets are roaming yet. Double-click a pet in Cabin to send it out.",
                              ja: "お出かけ中のペットはいません。「おうち」でダブルクリックすると外に出ます。")
                    : L10n.tr("没有找到匹配的出行宠物", en: "No matching roaming pets", ja: "一致するお出かけ中のペットが見つかりません")
            case .inNest:
                emptyStateLabel.stringValue = query.isEmpty
                    ? L10n.tr("家里暂时没有宠物", en: "No pets resting in the cabin", ja: "おうちにいるペットはいません")
                    : L10n.tr("没有找到匹配的居家宠物", en: "No matching cabin pets", ja: "一致するおうちのペットが見つかりません")
            case .all:
                emptyStateLabel.stringValue = query.isEmpty
                    ? L10n.tr("还没有收录任何宠物", en: "No pets adopted yet", ja: "まだ仲間がいません")
                    : L10n.tr("没有找到「\(searchQuery)」相关的宠物",
                              en: "No pets matching \"\(searchQuery)\"",
                              ja: "「\(searchQuery)」に一致するペットが見つかりません")
            }
        } else {
            emptyStateLabel.isHidden = true
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        searchQuery = searchBox.textField.stringValue
        reloadPets()
    }

    @objc private func selectFilter(_ sender: PixelFilterPillButton) {
        guard let next = Filter(rawValue: sender.tag) else { return }
        activeFilter = next
        reloadPets()
    }

    func openEncountersTab(selectingID: String? = nil) {
        activeFilter = .encounters
        if let selectingID {
            selectedWildID = selectingID
        }
        reloadPets()
    }

    private func selectPet(_ pet: Pet) {
        selectedPetID = pet.def.id
        gridContainer.updateSelection(selectedID: selectedPetID)
        detailCard.update(pet: pet)
    }

    private func selectWild(_ entry: WildEntry) {
        selectedWildID = entry.encounter.id
        gridContainer.updateSelection(selectedID: selectedWildID)
        detailCard.update(wildEncounter: entry.encounter, previewPet: entry.previewPet)
    }

    private func togglePresence(for pet: Pet) {
        if pet.inNest || pet.state == .returningToNest {
            world.letOutToPlay(pet, from: CGPoint(x: world.nestPos.x, y: world.nestPos.y + 30))
        } else {
            world.forceBackToNest(pet)
        }
        reloadPets()
    }
}

// MARK: - 顶部像素筛选胶囊按钮

private final class PixelFilterPillButton: NSControl {
    var baseTitle: String {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
            setAccessibilityLabel(baseTitle)
        }
    }
    private var badgeText: String?
    private var isSelectedPill = false
    private var showsAlertDot = false
    private var isHovered = false
    private var tracking: NSTrackingArea?

    init(title: String, target: AnyObject?, action: Selector?) {
        self.baseTitle = title
        super.init(frame: .zero)
        self.target = target
        self.action = action
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func update(badge: String?, selected: Bool, showsAlertDot: Bool = false) {
        self.badgeText = badge
        self.isSelectedPill = selected
        self.showsAlertDot = showsAlertDot
        invalidateIntrinsicContentSize()
        needsDisplay = true
    }

    private var displayTitle: String {
        if let badgeText { return "\(baseTitle) \(badgeText)" }
        return baseTitle
    }

    override var intrinsicContentSize: NSSize {
        let font = NSFont.systemFont(ofSize: 12, weight: .bold)
        let w = (displayTitle as NSString).size(withAttributes: [.font: font]).width
        return NSSize(width: ceil(w) + 24, height: 30)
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
        if bounds.contains(convert(event.locationInWindow, from: nil)), let action {
            NSApp.sendAction(action, to: target, from: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette

        let fill: NSColor
        let border: NSColor
        let textColor: NSColor
        if isSelectedPill {
            fill = p.primaryBtnBg
            border = p.border
            textColor = p.primaryBtnText
        } else {
            let base = p.isDark ? p.dockSlotBg : p.cardBg
            fill = isHovered ? (base.blended(withFraction: 0.12, of: p.primaryBtnBg) ?? base) : base
            border = p.isDark ? p.dockContainerBorder : p.border
            textColor = p.textPrimary
        }

        let boxRect = CGRect(x: 0, y: 1, width: bounds.width, height: bounds.height - 2)
        PixelDraw.drawPixelBox(
            in: boxRect,
            fill: fill,
            border: border,
            innerHighlight: isSelectedPill ? p.primaryBtnHighlight.withAlphaComponent(0.75) : nil,
            borderWidth: 2,
            cornerSteps: 1,
            ctx: ctx
        )

        let font = NSFont.systemFont(ofSize: 12, weight: .bold)
        let attr = NSAttributedString(string: displayTitle, attributes: [.font: font, .foregroundColor: textColor])
        let sz = attr.size()
        attr.draw(at: CGPoint(x: ((bounds.width - sz.width) / 2).rounded(),
                              y: (boxRect.minY + (boxRect.height - sz.height) / 2).rounded()))

        if showsAlertDot {
            ctx.saveGState()
            ctx.setFillColor(hex("EF4444").cgColor)
            ctx.fillEllipse(in: CGRect(x: bounds.maxX - 9, y: bounds.maxY - 9, width: 7, height: 7))
            ctx.restoreGState()
        }
    }
}

// MARK: - 像素风搜索输入框

private final class PixelSearchBoxView: NSView {
    let textField = NSTextField()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        reloadLanguage()
        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.font = .systemFont(ofSize: 12, weight: .medium)
        textField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(textField)
        NSLayoutConstraint.activate([
            textField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            textField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            textField.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        applyTheme()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        textField.textColor = p.textPrimary
        needsDisplay = true
    }

    func reloadLanguage() {
        textField.placeholderString = L10n.tr("搜索软件或性格…", en: "Search apps or traits…", ja: "アプリや性格を検索…")
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let fill = p.isDark ? p.dockSlotBg : p.cardBg
        let border = p.isDark ? p.dockContainerBorder : p.border
        PixelDraw.drawPixelBox(
            in: CGRect(x: 0, y: 1, width: bounds.width, height: bounds.height - 2),
            fill: fill,
            border: border,
            borderWidth: 2,
            cornerSteps: 1,
            ctx: ctx
        )
    }
}

// MARK: - 四列图鉴网格

private final class PetDexGridView: NSView {
    var onSelectPet: ((Pet) -> Void)?
    var onDoubleClickPet: ((Pet) -> Void)?
    var onSelectWild: ((PetDexViewController.WildEntry) -> Void)?

    private var tiles: [NSView] = []
    private let columns = 4
    private let spacing: CGFloat = 10
    private let pad: CGFloat = 4
    private let tileHeight: CGFloat = 128

    override var isFlipped: Bool { true }

    func update(pets: [Pet], selectedID: String?, width: CGFloat) {
        let petTiles = tiles.compactMap { $0 as? PetDexTileView }
        if tiles.count != petTiles.count || !petTiles.map(\.pet).elementsEqual(pets, by: { $0 === $1 }) {
            tiles.forEach { $0.removeFromSuperview() }
            tiles = pets.map { pet in
                let tile = PetDexTileView(pet: pet)
                tile.onClick = { [weak self] in self?.onSelectPet?(pet) }
                tile.onDoubleClick = { [weak self] in self?.onDoubleClickPet?(pet) }
                addSubview(tile)
                return tile
            }
        }
        updateSelection(selectedID: selectedID)
        layoutTiles(forWidth: width)
    }

    func updateWild(entries: [PetDexViewController.WildEntry], selectedID: String?, maxSlots: Int, width: CGFloat) {
        tiles.forEach { $0.removeFromSuperview() }
        var rebuilt: [NSView] = entries.map { entry in
            let tile = PetDexTileView(pet: entry.previewPet, wildEncounter: entry.encounter)
            tile.onClick = { [weak self] in self?.onSelectWild?(entry) }
            addSubview(tile)
            return tile
        }
        let emptySlots = max(0, maxSlots - entries.count)
        for _ in 0..<emptySlots {
            let slot = WildEmptySlotView()
            addSubview(slot)
            rebuilt.append(slot)
        }
        tiles = rebuilt
        updateSelection(selectedID: selectedID)
        layoutTiles(forWidth: width)
    }

    func updateSelection(selectedID: String?) {
        for view in tiles {
            if let tile = view as? PetDexTileView {
                tile.isSelected = (tile.itemID == selectedID)
                tile.needsDisplay = true
            }
        }
    }

    func layoutTiles(forWidth availableWidth: CGFloat) {
        let w = max(360, availableWidth)
        let colWidth = floor((w - pad * 2 - spacing * CGFloat(columns - 1)) / CGFloat(columns))
        for (idx, tile) in tiles.enumerated() {
            let col = idx % columns
            let row = idx / columns
            let x = pad + CGFloat(col) * (colWidth + spacing)
            let y = pad + CGFloat(row) * (tileHeight + spacing)
            tile.frame = CGRect(x: x, y: y, width: colWidth, height: tileHeight)
        }
        let rows = max(1, (tiles.count + columns - 1) / columns)
        let totalHeight = max(200, pad * 2 + CGFloat(rows) * tileHeight + CGFloat(max(0, rows - 1)) * spacing)
        frame = CGRect(x: 0, y: 0, width: w, height: totalHeight)
    }

    func applyTheme() {
        tiles.forEach { $0.needsDisplay = true }
    }
}

private final class WildEmptySlotView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let boxRect = CGRect(x: 2, y: 4, width: bounds.width - 6, height: bounds.height - 6)
        ctx.saveGState()
        ctx.setFillColor((p.isDark ? p.dockSlotBg : p.cardBg).withAlphaComponent(0.35).cgColor)
        ctx.fill(boxRect)
        ctx.setStrokeColor(p.border.withAlphaComponent(0.35).cgColor)
        ctx.setLineWidth(2)
        ctx.setLineDash(phase: 0, lengths: [5, 4])
        ctx.stroke(boxRect)
        let plusAttr = NSAttributedString(string: "+", attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 22, weight: .bold),
            .foregroundColor: p.textSecondary.withAlphaComponent(0.55),
        ])
        let sz = plusAttr.size()
        plusAttr.draw(at: CGPoint(x: boxRect.midX - sz.width / 2, y: boxRect.midY - sz.height / 2 + 2))
        ctx.restoreGState()
    }
}

// MARK: - 图鉴卡片

private final class PetDexTileView: NSView {
    let pet: Pet
    let wildEncounter: WildEncounter?
    var itemID: String { wildEncounter?.id ?? pet.def.id }
    var isSelected = false
    var onClick: (() -> Void)?
    var onDoubleClick: (() -> Void)?

    private var isHovered = false
    private var tracking: NSTrackingArea?

    init(pet: Pet, wildEncounter: WildEncounter? = nil) {
        self.pet = pet
        self.wildEncounter = wildEncounter
        super.init(frame: .zero)
        if let wildEncounter {
            toolTip = L10n.tr(
                "\(wildEncounter.localizedAppName)（野生偶遇中）\n点击查看详情并收养或跳过",
                en: "\(wildEncounter.localizedAppName) (Wild Encounter)\nClick to inspect, adopt, or skip",
                ja: "\(wildEncounter.localizedAppName)（野生遭遇中）\nクリックで詳細・お迎え・スキップ"
            )
        } else {
            toolTip = L10n.tr(
                "\(pet.def.localizedName) Lv.\(pet.level) · \(pet.personality.archetype.displayName)\n双击切换出行与居家",
                en: "\(pet.def.localizedName) Lv.\(pet.level) · \(pet.personality.archetype.displayName)\nDouble-click to toggle roaming & cabin",
                ja: "\(pet.def.localizedName) Lv.\(pet.level) · \(pet.personality.archetype.displayName)\nダブルクリックでお出かけ/おうち切替"
            )
        }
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
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        if event.clickCount >= 2 {
            onDoubleClick?()
        } else {
            onClick?()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette

        let cardFill: NSColor
        if isSelected {
            cardFill = p.isDark ? p.dockSlotSelectedBg : hex("FFF3D6")
        } else if isHovered {
            cardFill = p.isDark ? p.dockSlotHoverBg : hex("FFF8E8")
        } else {
            cardFill = p.isDark ? p.dockSlotBg : p.cardBg
        }

        let border = isSelected ? p.dockSlotSelectedBorder : p.border
        let boxRect = CGRect(x: 0, y: 2, width: bounds.width - 2, height: bounds.height - 2)
        PixelDraw.drawPixelBox(
            in: boxRect,
            fill: cardFill,
            border: border,
            innerHighlight: isSelected ? p.dockSlotSelectedBorder.withAlphaComponent(0.55) : p.border.withAlphaComponent(0.10),
            dropShadow: p.shadow,
            borderWidth: 2,
            cornerSteps: 2,
            ctx: ctx
        )

        // 居中像素宠物立绘（占卡片上半区）
        let sprite = pet.def.sprite
        let variant = pet.variant
        let sleeping = pet.inNest
        let rows = variant.rows(resting: sleeping, eyesClosed: sleeping)
        let portraitZone = CGRect(x: boxRect.minX + 10, y: boxRect.minY + 30, width: boxRect.width - 20, height: boxRect.height - 40)
        let maxGrid = CGFloat(max(variant.width, variant.height)) / sprite.pixelDensity + 2
        let scale = max(1.0, min(2.5, min(portraitZone.width, portraitZone.height) / maxGrid))
        let crispScale = (scale * 2).rounded(.down) / 2 / sprite.pixelDensity
        let sw = CGFloat(variant.width) * crispScale
        let sh = CGFloat(variant.height) * crispScale
        let ox = (portraitZone.midX - sw / 2).rounded()
        let oy = (portraitZone.midY - sh / 2).rounded()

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

        // 闪光宠物左上角金色星星标识
        if pet.def.gene?.isShiny == true || wildEncounter?.isShiny == true {
            let starAttr = NSAttributedString(string: "★", attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .bold),
                .foregroundColor: hex("F59E0B"),
            ])
            starAttr.draw(at: CGPoint(x: boxRect.minX + 8, y: boxRect.maxY - 19))
        }

        if wildEncounter != nil {
            let badgeRect = CGRect(x: boxRect.maxX - 24, y: boxRect.maxY - 22, width: 16, height: 15)
            PixelDraw.drawPixelBox(in: badgeRect, fill: hex("FCD34D"), border: hex("3B1E0D"), borderWidth: 1.5, cornerSteps: 1, ctx: ctx)
            let exAttr = NSAttributedString(string: "!", attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 10.5, weight: .bold),
                .foregroundColor: hex("3B1E0D"),
            ])
            let esz = exAttr.size()
            exAttr.draw(at: CGPoint(x: badgeRect.midX - esz.width / 2, y: badgeRect.midY - esz.height / 2 + 0.5))
        } else {
            // 右上角状态指示灯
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
            let dotRect = CGRect(x: boxRect.maxX - 15, y: boxRect.maxY - 15, width: 8, height: 8)
            ctx.setFillColor(p.border.withAlphaComponent(0.70).cgColor)
            ctx.fillEllipse(in: dotRect.insetBy(dx: -1, dy: -1))
            ctx.setFillColor(dotColor.cgColor)
            ctx.fillEllipse(in: dotRect)
        }
        ctx.restoreGState()

        // 底部信息行：左侧名称 + 右侧 Lv.X / 野生 徽章
        let lvText = wildEncounter != nil ? L10n.tr("野生", en: "Wild", ja: "野生") : "Lv.\(pet.level)"
        let lvFont = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .bold)
        let lvAttr = NSAttributedString(string: lvText, attributes: [
            .font: lvFont,
            .foregroundColor: p.textSecondary,
        ])
        let lvSz = lvAttr.size()
        let lvBadgeRect = CGRect(
            x: boxRect.maxX - lvSz.width - 16,
            y: boxRect.minY + 7,
            width: lvSz.width + 8,
            height: 17
        )
        let badgeFill = p.isDark ? p.panelBg : hex("F2E3C6")
        PixelDraw.drawPixelBox(in: lvBadgeRect, fill: badgeFill, border: p.border.withAlphaComponent(0.35), borderWidth: 1, cornerSteps: 1, ctx: ctx)
        lvAttr.draw(at: CGPoint(x: lvBadgeRect.minX + 4, y: lvBadgeRect.minY + 2))

        let nameFont = NSFont.systemFont(ofSize: 12.5, weight: .bold)
        let nameMaxW = max(32, lvBadgeRect.minX - (boxRect.minX + 10) - 6)
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        let nameAttr = NSAttributedString(string: wildEncounter?.localizedAppName ?? pet.def.localizedName, attributes: [
            .font: nameFont,
            .foregroundColor: p.textPrimary,
            .paragraphStyle: para,
        ])
        nameAttr.draw(in: CGRect(x: boxRect.minX + 10, y: boxRect.minY + 7, width: nameMaxW, height: 18))
    }
}
