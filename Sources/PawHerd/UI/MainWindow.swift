import AppKit

final class MainWindowController: NSWindowController, NSWindowDelegate {
    enum Page: Int, CaseIterable {
        case pets, dex, games, achievements, settings

        var title: String {
            switch self {
            case .pets: return L10n.tr("宠物空间", en: "Pet Space", ja: "ペットスペース")
            case .dex: return L10n.tr("宠物图鉴", en: "Pet Dex", ja: "ペット図鑑")
            case .games: return L10n.tr("游戏", en: "Games", ja: "ゲーム")
            case .achievements: return L10n.tr("成就", en: "Achievements", ja: "実績")
            case .settings: return L10n.tr("设置", en: "Settings", ja: "設定")
            }
        }
    }

    private let rootView = PixelWindowRootView()
    private let topBar = PixelTopBarView()
    private let pageContainer = NSView()
    private let petsTab: PixelTabButton
    private let dexTab: PixelTabButton
    private let gamesTab: PixelTabButton
    private let achievementsTab: PixelTabButton
    private let settingsTab: PixelTabButton

    private let world: PetWorld
    private let rosterStore: PetRosterStore?
    private let achievementStore: AchievementStore?
    private let petSpace: PetSpaceViewController
    private let petDex: PetDexViewController
    private let games: GamesViewController
    private let achievements: AchievementsViewController
    private let settings: SettingsViewController
    private var currentPage: Page = .pets
    private var appearanceObserver: NSObjectProtocol?
    private var languageObserver: NSObjectProtocol?

    var onCaptureEncounter: ((WildEncounter) -> Void)?
    var onSkipEncounter: ((WildEncounter) -> Void)?
    var onEncounterSettingsChanged: (() -> Void)?
    var onStartHideAndSeek: (() -> Void)?
    var onIndoorRoomVisibilityChanged: ((Bool) -> Void)?
    private var lastReportedIndoorRoomVisible = false

    init(world: PetWorld,
         rosterStore: PetRosterStore? = nil,
         miniGameRecords: MiniGameRecordStore? = nil,
         achievementStore: AchievementStore? = nil,
         useMetal: Bool = MetalEngine.isAvailable,
         refreshStats: @escaping (@escaping () -> Void) -> Void) {
        self.world = world
        self.rosterStore = rosterStore
        let resolvedAchievements = achievementStore ?? AchievementStore(persist: false)
        self.achievementStore = resolvedAchievements
        petSpace = PetSpaceViewController(world: world, useMetal: useMetal)
        petDex = PetDexViewController(world: world)
        games = GamesViewController(world: world, recordStore: miniGameRecords ?? world.miniGameRecords)
        achievements = AchievementsViewController(store: resolvedAchievements)
        settings = SettingsViewController(world: world, refreshStats: refreshStats)
        petsTab = PixelTabButton(title: Page.pets.title, target: nil, action: nil)
        dexTab = PixelTabButton(title: Page.dex.title, target: nil, action: nil)
        gamesTab = PixelTabButton(title: Page.games.title, target: nil, action: nil)
        achievementsTab = PixelTabButton(title: Page.achievements.title, target: nil, action: nil)
        settingsTab = PixelTabButton(title: Page.settings.title, target: nil, action: nil)

        let size = NSSize(width: 780, height: 650)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        super.init(window: window)
        window.title = "PawHerd"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.contentMinSize = NSSize(width: 680, height: 500)
        window.isReleasedWhenClosed = false
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.delegate = self

        configureContent(in: window)
        wireCallbacks()
        window.setContentSize(size)
        window.center()

        appearanceObserver = NotificationCenter.default.addObserver(
            forName: AppearanceManager.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyTheme()
        }
        languageObserver = NotificationCenter.default.addObserver(
            forName: LocalizationManager.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reloadLanguage()
        }
        applyTheme()
    }

    deinit {
        if let appearanceObserver {
            NotificationCenter.default.removeObserver(appearanceObserver)
        }
        if let languageObserver {
            NotificationCenter.default.removeObserver(languageObserver)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func show(_ page: Page) {
        display(page)
        bringToFront()
    }

    func bringToFront() {
        guard let window else { return }
        if NSApp.isHidden { NSApp.unhideWithoutActivation() }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        if !NSApp.isActive {
            // The cabin's nonactivating panel can deliver a click while another app owns focus.
            window.orderFrontRegardless()
            if #available(macOS 14.0, *) {
                NSApp.activate()
            } else {
                NSApp.activate(ignoringOtherApps: true)
            }
        }
        refreshPets()
        petSpace.setActive(currentPage == .pets)
        achievements.setActive(currentPage == .achievements)
        notifyIndoorRoomVisibilityIfNeeded()
    }

    func showPetDexEncounters(selectingID: String? = nil) {
        syncRosterUI()
        show(.dex)
        petDex.openEncountersTab(selectingID: selectingID)
    }

    func showAchievements() {
        reloadAchievements()
        show(.achievements)
    }

    var isShowingPets: Bool {
        window?.isVisible == true && (currentPage == .pets || currentPage == .dex)
    }

    var isIndoorRoomVisible: Bool {
        window?.isVisible == true && window?.isMiniaturized != true && currentPage == .pets
    }

    var isActivelyAnimatingRoom: Bool {
        window?.isVisible == true && currentPage == .pets && petSpace.isVisiblyAnimatingRoom
    }

    private func notifyIndoorRoomVisibilityIfNeeded(overrideVisible: Bool? = nil) {
        let visible = overrideVisible ?? isIndoorRoomVisible
        guard visible != lastReportedIndoorRoomVisible else { return }
        lastReportedIndoorRoomVisible = visible
        onIndoorRoomVisibilityChanged?(visible)
    }

    func tickRoomIfVisible(now: CFTimeInterval) {
        guard window?.isVisible == true && currentPage == .pets else { return }
        petSpace.tickRoomIfVisible(now: now)
    }

    private func wireCallbacks() {
        petDex.onCaptureEncounter = { [weak self] wild in
            self?.onCaptureEncounter?(wild)
            self?.syncRosterUI()
        }
        petDex.onSkipEncounter = { [weak self] wild in
            self?.onSkipEncounter?(wild)
            self?.syncRosterUI()
        }
        settings.onToggleWildAlerts = { [weak self] enabled in
            self?.rosterStore?.updateSettings { $0.wildEncounterAlertsEnabled = enabled }
            self?.world.wildEncounterAlertsEnabled = enabled
            self?.onEncounterSettingsChanged?()
            self?.syncRosterUI()
        }
        settings.onChangeMaxDesktopPets = { [weak self] cap in
            self?.rosterStore?.updateSettings { $0.maxDesktopPets = cap }
            self?.world.maxDesktopPets = cap
            self?.onEncounterSettingsChanged?()
            self?.syncRosterUI()
        }
        games.onStartHideAndSeek = { [weak self] in
            self?.onStartHideAndSeek?()
        }
    }

    func syncRosterUI() {
        if let rosterStore {
            petDex.wildEntries = rosterStore.sortedWildEncounters.map { enc in
                let def = rosterStore.agentDef(forWild: enc)
                let preview = Pet(def: def)
                preview.stats = AgentStats(sessions: 0, tokens: 0, lastActive: enc.encounteredAt, activeSeconds: enc.activeSecondsAtEncounter)
                return PetDexViewController.WildEntry(encounter: enc, previewPet: preview)
            }
            settings.updateEncounterSettings(
                alertsEnabled: rosterStore.settings.wildEncounterAlertsEnabled,
                maxDesktopPets: rosterStore.settings.maxDesktopPets
            )
            world.wildEncounterCount = rosterStore.wildEncounters.count
            world.wildEncounterAlertsEnabled = rosterStore.settings.wildEncounterAlertsEnabled
            world.maxDesktopPets = rosterStore.settings.maxDesktopPets
        }
        updateSummary()
        if window?.isVisible == true {
            petDex.reloadPets()
        }
    }

    func reloadLanguage() {
        petsTab.title = Page.pets.title
        dexTab.title = Page.dex.title
        gamesTab.title = Page.games.title
        achievementsTab.title = Page.achievements.title
        settingsTab.title = Page.settings.title
        petSpace.reloadLanguage()
        petDex.reloadLanguage()
        games.reloadLanguage()
        achievements.reloadLanguage()
        settings.reloadLanguage()
        rootView.layoutSubtreeIfNeeded()
    }

    func reloadGames() {
        games.reloadData()
    }

    func reloadAchievements() {
        let readyCount = achievementStore?.readyToClaimCount ?? 0
        achievementsTab.showsAlertDot = readyCount > 0
        achievements.reloadData()
    }

    func refreshPets() {
        syncRosterUI()
        achievementsTab.showsAlertDot = (achievementStore?.readyToClaimCount ?? 0) > 0
        guard window?.isVisible == true else { return }
        switch currentPage {
        case .pets: petSpace.reloadPets()
        case .dex: petDex.reloadPets()
        case .games: games.reloadData()
        case .achievements: achievements.reloadData()
        case .settings: settings.reloadPreferences()
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        achievementsTab.showsAlertDot = (achievementStore?.readyToClaimCount ?? 0) > 0
        switch currentPage {
        case .settings:
            petSpace.setActive(false)
            achievements.setActive(false)
            settings.reloadPreferences()
        case .pets:
            achievements.setActive(false)
            petSpace.setActive(true)
            petSpace.reloadPets()
        case .dex:
            petSpace.setActive(false)
            achievements.setActive(false)
            petDex.reloadPets()
        case .games:
            petSpace.setActive(false)
            achievements.setActive(false)
            games.reloadData()
        case .achievements:
            petSpace.setActive(false)
            achievements.setActive(true)
            achievements.reloadData()
        }
        notifyIndoorRoomVisibilityIfNeeded()
    }

    func windowWillClose(_ notification: Notification) {
        petSpace.setActive(false)
        achievements.setActive(false)
        notifyIndoorRoomVisibilityIfNeeded(overrideVisible: false)
    }

    func windowDidMiniaturize(_ notification: Notification) {
        notifyIndoorRoomVisibilityIfNeeded(overrideVisible: false)
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        notifyIndoorRoomVisibilityIfNeeded()
    }

    private func configureContent(in window: NSWindow) {
        let root = NSViewController()
        root.view = rootView
        root.addChild(petSpace)
        root.addChild(petDex)
        root.addChild(games)
        root.addChild(achievements)
        root.addChild(settings)
        window.contentViewController = root

        petsTab.target = self
        petsTab.action = #selector(selectPetsTab)
        dexTab.target = self
        dexTab.action = #selector(selectDexTab)
        gamesTab.target = self
        gamesTab.action = #selector(selectGamesTab)
        achievementsTab.target = self
        achievementsTab.action = #selector(selectAchievementsTab)
        settingsTab.target = self
        settingsTab.action = #selector(selectSettingsTab)

        let tabStack = NSStackView(views: [petsTab, dexTab, gamesTab, achievementsTab, settingsTab])
        tabStack.orientation = .horizontal
        tabStack.spacing = 6
        tabStack.alignment = .centerY
        tabStack.translatesAutoresizingMaskIntoConstraints = false

        topBar.translatesAutoresizingMaskIntoConstraints = false
        pageContainer.translatesAutoresizingMaskIntoConstraints = false
        rootView.addSubview(topBar)
        rootView.addSubview(pageContainer)
        topBar.addSubview(tabStack)

        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: rootView.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 46),

            tabStack.centerXAnchor.constraint(equalTo: topBar.centerXAnchor),
            tabStack.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),

            pageContainer.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            pageContainer.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            pageContainer.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            pageContainer.bottomAnchor.constraint(equalTo: rootView.bottomAnchor),
        ])

        display(.pets)
    }

    private func display(_ page: Page) {
        currentPage = page
        petsTab.isSelected = (page == .pets)
        dexTab.isSelected = (page == .dex)
        gamesTab.isSelected = (page == .games)
        achievementsTab.isSelected = (page == .achievements)
        settingsTab.isSelected = (page == .settings)

        let controller: NSViewController
        switch page {
        case .pets: controller = petSpace
        case .dex: controller = petDex
        case .games: controller = games
        case .achievements: controller = achievements
        case .settings: controller = settings
        }
        let pageView = controller.view
        if pageView.superview !== pageContainer {
            pageContainer.subviews.forEach { $0.removeFromSuperview() }
            pageView.translatesAutoresizingMaskIntoConstraints = false
            pageContainer.addSubview(pageView)
            NSLayoutConstraint.activate([
                pageView.topAnchor.constraint(equalTo: pageContainer.topAnchor),
                pageView.bottomAnchor.constraint(equalTo: pageContainer.bottomAnchor),
                pageView.leadingAnchor.constraint(equalTo: pageContainer.leadingAnchor),
                pageView.trailingAnchor.constraint(equalTo: pageContainer.trailingAnchor),
            ])
        }

        switch page {
        case .pets:
            achievements.setActive(false)
            petSpace.reloadPets()
            petSpace.setActive(window?.isVisible == true)
        case .dex:
            petSpace.setActive(false)
            achievements.setActive(false)
            petDex.reloadPets()
        case .games:
            petSpace.setActive(false)
            achievements.setActive(false)
            games.reloadData()
        case .achievements:
            petSpace.setActive(false)
            achievements.reloadData()
            achievements.setActive(window?.isVisible == true)
        case .settings:
            petSpace.setActive(false)
            achievements.setActive(false)
            settings.reloadPreferences()
        }
        updateSummary()
        notifyIndoorRoomVisibilityIfNeeded()
    }

    private func updateSummary() {
        achievementsTab.showsAlertDot = (achievementStore?.readyToClaimCount ?? 0) > 0
    }

    func renderSnapshot(page: Page = .pets, size: NSSize = NSSize(width: 780, height: 650)) -> NSBitmapImageRep? {
        syncRosterUI()
        display(page)
        rootView.frame = NSRect(origin: .zero, size: size)
        rootView.layoutSubtreeIfNeeded()
        switch page {
        case .pets: petSpace.reloadPets()
        case .dex: petDex.reloadPets()
        case .games: games.reloadData()
        case .achievements: achievements.reloadData()
        case .settings: settings.reloadPreferences()
        }
        rootView.layoutSubtreeIfNeeded()
        guard let rep = rootView.bitmapImageRepForCachingDisplay(in: rootView.bounds) else { return nil }
        rootView.cacheDisplay(in: rootView.bounds, to: rep)
        return rep
    }

    private func applyTheme() {
        let p = AppearanceManager.shared.palette
        window?.appearance = NSAppearance(named: p.isDark ? .darkAqua : .aqua)
        window?.backgroundColor = p.windowBg
        rootView.needsDisplay = true
        topBar.needsDisplay = true
        petsTab.needsDisplay = true
        dexTab.needsDisplay = true
        gamesTab.needsDisplay = true
        achievementsTab.needsDisplay = true
        settingsTab.needsDisplay = true
        petSpace.applyTheme()
        petDex.applyTheme()
        games.applyTheme()
        achievements.applyTheme()
        settings.applyTheme()
    }

    @objc private func selectPetsTab() { display(.pets) }
    @objc private func selectDexTab() { display(.dex) }
    @objc private func selectGamesTab() { display(.games) }
    @objc private func selectAchievementsTab() { display(.achievements) }
    @objc private func selectSettingsTab() { display(.settings) }
}

private final class PixelWindowRootView: NSView {
    override var isOpaque: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        AppearanceManager.shared.palette.windowBg.setFill()
        dirtyRect.fill()
    }
}

private final class PixelTopBarView: NSView {
    override var isOpaque: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let p = AppearanceManager.shared.palette
        p.topBarBg.setFill()
        dirtyRect.fill()

        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ctx.setFillColor(p.divider.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: bounds.width, height: 2))
        ctx.restoreGState()
    }
}
