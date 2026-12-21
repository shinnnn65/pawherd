import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let world = PetWorld()
    var panels: [NSPanel] = []
    var overlayViews: [any DesktopOverlayPresenting] = []
    var status: NSStatusItem!
    let scanner = AgentScanner()
    let usageTracker = AppUsageTracker()
    let rosterStore = PetRosterStore()
    let miniGameRecords = MiniGameRecordStore()
    let miniGameGuideStore = MiniGameGuideStore()
    let achievementStore = AchievementStore()
    let scanQueue = DispatchQueue(label: "pawherd.scan", qos: .utility)
    var lastTick = CACurrentMediaTime()
    var runtimeCheckTimer = 0.0
    private var latestAgentSnapshots: [(AgentDef, AgentStats)] = []
    private var displayClock: DisplayClock?
    private var directoryWatcher: AgentDirectoryWatcher?
    private var fallbackScanTimer: Timer?
    private var mainWindow: MainWindowController?
    private var miniGameGuidePanel: MiniGameGuidePanelController?
    private var menuBarPopover: NSPopover?
    private var globalDismissMonitor: Any?
    private var localKeyMonitor: Any?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var systemSleeping = false
    private var runningAppsSnapshot = AgentRuntime.RunningAppsSnapshot()
    private var runningSnapshotRefreshTimer = 30.0
    private let desktopCursorOverlay = DesktopCursorOverlay()
    private var currentPaceTier: PetWorld.DesktopAnimationTier = .idle
    private var paceStepDownDeadline: CFTimeInterval = 0
    private var scanInFlight = false
    private var pendingScanFull = false
    private var pendingScanPaths: Set<String> = []
    private var queuedFollowUpScan: DispatchWorkItem?
    private var queuedActiveAppSync: DispatchWorkItem?

    func applicationDidFinishLaunching(_ n: Notification) {
        AppearanceManager.shared.startObservingSystemAppearance()
        setupMainMenu()
        world.refreshCabinEnvironment()
        NotificationCenter.default.addObserver(
            self, selector: #selector(appearanceChanged),
            name: AppearanceManager.didChangeNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(languageChanged),
            name: LocalizationManager.didChangeNotification, object: nil
        )
        world.onModeChanged = { [weak self] in
            self?.syncRunningStates(initial: false)
            self?.rebuildMenu()
        }
        world.nestPlacement = PetWorld.NestPlacement.load(from: .standard)
        world.onNestPlaced = { $0.save(to: .standard) }
        world.onNestArrival = { [weak self] in self?.rebuildMenu() }
        world.onOpenPetSpace = { [weak self] in self?.showMainWindow(.pets) }
        world.onOpenPetDexEncounters = { [weak self] in self?.showPetDexEncounters() }
        world.onOpenAchievements = { [weak self] in self?.showAchievements() }
        world.onLetAllOut = { [weak self] in self?.letAllOut() }
        world.onSleepAllInNest = { [weak self] in self?.sleepAllInNest() }
        world.onResetAllAuto = { [weak self] in self?.resetAllAuto() }
        world.wildEncounterCount = rosterStore.wildEncounters.count
        world.wildEncounterAlertsEnabled = rosterStore.settings.wildEncounterAlertsEnabled
        world.readyAchievementCount = achievementStore.readyToClaimCount
        world.maxDesktopPets = rosterStore.settings.maxDesktopPets
        world.miniGameRecords = miniGameRecords
        miniGameGuideStore.migrateFromRecordsIfNeeded(miniGameRecords)
        world.miniGameGuideStore = miniGameGuideStore
        world.onRequestMiniGameGuide = { [weak self] game, isFirstLaunch in
            self?.presentMiniGameGuide(for: game, context: .inGame(isFirstLaunch: isFirstLaunch))
        }
        achievementStore.onChange = { [weak self] in
            self?.syncAchievementUI()
        }
        world.onHideAndSeekRecordSaved = { [weak self] in
            self?.handleHideAndSeekRecordSaved()
        }
        world.onPetPinballRecordSaved = { [weak self] in
            self?.handlePetPinballRecordSaved()
        }
        world.onSlingshotDefenseRecordSaved = { [weak self] in
            self?.handleSlingshotDefenseRecordSaved()
        }
        world.onOpenGamesTab = { [weak self] in
            self?.showGames()
        }
        rebuildScreenPanels()

        // 监听显示器插拔、分辨率或排列变化，自动重建多屏穿透图层
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )

        // 实时监听系统内 App 启动与退出、系统休眠与唤醒
        let wsNC = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(wsNC.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.appsChanged() })
        workspaceObservers.append(wsNC.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.appsChanged() })
        workspaceObservers.append(wsNC.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.world.triggerWindowSyncBurst(duration: 0.9)
        })
        workspaceObservers.append(wsNC.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.systemSleeping = true
            self?.world.stopActiveToy()
            self?.desktopCursorOverlay.restoreSystemCursor()
            self?.displayClock?.setPace(.paused)
        })
        workspaceObservers.append(wsNC.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.systemSleeping = false
            self.lastTick = CACurrentMediaTime()
            self.updateDisplayClockPace()
        })

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let paw = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "PawHerd")?
            .withSymbolConfiguration(.init(pointSize: 15, weight: .medium))
        paw?.isTemplate = true
        status.button?.image = paw
        status.button?.imagePosition = .imageOnly
        status.button?.setAccessibilityLabel("PawHerd")
        refreshUpdateMenu()
        status.button?.target = self
        status.button?.action = #selector(statusItemClicked(_:))
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        rebuildMenu()

        usageTracker.onActiveAppChanged = { [weak self] _ in
            guard let self else { return }
            self.queuedActiveAppSync?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.queuedActiveAppSync = nil
                self.syncUsageStatsToPets()
                self.evaluateWildEncounters()
            }
            self.queuedActiveAppSync = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
        }
        usageTracker.start()

        refreshStats(initial: true)
        directoryWatcher = AgentDirectoryWatcher(roots: AgentScanner.watchableRoots()) { [weak self] paths in
            self?.refreshStats(initial: false, changedPaths: paths)
        }
        let scan = Timer(timeInterval: 300, repeats: true) { [weak self] _ in self?.refreshStats(initial: false) }
        scan.tolerance = 30
        RunLoop.main.add(scan, forMode: .common)
        fallbackScanTimer = scan

        let clock = DisplayClock { [weak self] in self?.tick() }
        displayClock = clock
        updateDisplayClockPace()

        // 点击弹出面板外部（含其他 App）时收起面板与像素环形菜单；按 Esc 收起两者
        globalDismissMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .keyDown]
        ) { [weak self] e in
            _ = self?.dismissTransientSurfaces(for: e)
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .keyDown]
        ) { [weak self] e in
            guard let self else { return e }
            if e.type == .keyDown {
                return self.dismissTransientSurfaces(for: e) ? nil : e
            }
            _ = self.dismissTransientSurfaces(for: e)
            return e
        }

        AutoUpdater.shared.scheduleAutomaticChecks(atLaunch: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        usageTracker.stop()
        displayClock?.stop()
        directoryWatcher?.stop()
        queuedFollowUpScan?.cancel()
        queuedFollowUpScan = nil
        queuedActiveAppSync?.cancel()
        queuedActiveAppSync = nil
        fallbackScanTimer?.invalidate()
        if let globalDismissMonitor { NSEvent.removeMonitor(globalDismissMonitor) }
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor) }
        desktopCursorOverlay.restoreSystemCursor()
        world.stopActiveToy()
        let wsNC = NSWorkspace.shared.notificationCenter
        for obs in workspaceObservers { wsNC.removeObserver(obs) }
        workspaceObservers.removeAll()
        NotificationCenter.default.removeObserver(self)
    }

    func applicationDidResignActive(_ notification: Notification) {
        desktopCursorOverlay.restoreSystemCursor()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        ensureMainWindow()
        mainWindow?.bringToFront()
        return false
    }

    private func updateDisplayClockPace(now: CFTimeInterval = CACurrentMediaTime()) {
        guard !systemSleeping else {
            displayClock?.setPace(.paused)
            return
        }
        var desired = world.desktopAnimationTier
        if mainWindow?.isActivelyAnimatingRoom == true && desired < .medium {
            desired = .medium
        }
        if desktopCursorOverlay.isActive {
            desired = .high
        }
        if desired >= currentPaceTier {
            currentPaceTier = desired
            paceStepDownDeadline = now + 1.5
        } else if now >= paceStepDownDeadline {
            currentPaceTier = desired
            paceStepDownDeadline = now + 1.5
        }

        switch currentPaceTier {
        case .high:
            displayClock?.setPace(.vsync)
        case .medium:
            displayClock?.setPace(.lowPower(hz: 30))
        case .low:
            displayClock?.setPace(.lowPower(hz: 12))
        case .idle:
            displayClock?.setPace(.lowPower(hz: 4))
        }
    }

    /// 为每块物理显示器创建一个独立的透明置顶面板，突破 macOS 单窗口不能跨 Space/屏幕的限制
    func rebuildScreenPanels() {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        overlayViews.removeAll()

        let screens = NSScreen.screens
        let dockEdges = screens.map { Self.detectDockEdge(for: $0) }
        let displayIDs = screens.enumerated().map { index, screen -> String in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                  let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue()
            else { return "screen-\(index)" }
            return CFUUIDCreateString(nil, uuid) as String
        }
        world.updateScreens(screens.map { $0.visibleFrame }, screenFrames: screens.map { $0.frame },
                            dockEdges: dockEdges, displayIDs: displayIDs)

        for s in screens {
            let f = s.frame
            let panel = NSPanel(contentRect: f, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
            panel.ignoresMouseEvents = true
            panel.acceptsMouseMovedEvents = true
            panel.hidesOnDeactivate = false

            let v = SpriteLayerOverlayView(frame: NSRect(origin: .zero, size: f.size), world: world,
                                           screenOrigin: f.origin)
            panel.contentView = v.overlayView
            panel.orderFrontRegardless()

            panels.append(panel)
            overlayViews.append(v)
        }
        desktopCursorOverlay.rebuild(screens: screens)
    }

    private static func detectDockEdge(for screen: NSScreen) -> BorderSurface? {
        let f = screen.frame
        let v = screen.visibleFrame
        let bottomInset = v.minY - f.minY
        let leftInset = v.minX - f.minX
        let rightInset = f.maxX - v.maxX
        let threshold: CGFloat = 28
        if bottomInset >= threshold && bottomInset >= leftInset && bottomInset >= rightInset {
            return .floor
        }
        if leftInset >= threshold && leftInset >= rightInset {
            return .leftWall
        }
        if rightInset >= threshold {
            return .rightWall
        }
        if let raw = UserDefaults(suiteName: "com.apple.dock")?.string(forKey: "orientation") {
            switch raw {
            case "left": return .leftWall
            case "right": return .rightWall
            case "bottom": return .floor
            default: break
            }
        }
        return .floor
    }

    @objc func screensChanged() {
        rebuildScreenPanels()
    }

    @objc func appearanceChanged() {
        world.refreshCabinEnvironment()
        updateDisplayClockPace()
        for v in overlayViews { v.renderFrame() }
    }

    @objc func languageChanged() {
        setupMainMenu()
        menuBarPopover?.performClose(nil)
        menuBarPopover = nil
        if world.radialMenuOpen { world.closeRadialMenu() }
        mainWindow?.reloadLanguage()
        for v in overlayViews { v.renderFrame() }
    }

    @objc func appsChanged() {
        runningAppsSnapshot = AgentRuntime.RunningAppsSnapshot()
        syncRunningStates(initial: false)
        rebuildMenu()
        updateDisplayClockPace()
    }

    func tick() {
        let now = CACurrentMediaTime()
        let dt = min(0.05, now - lastTick)
        lastTick = now

        runtimeCheckTimer -= dt
        if runtimeCheckTimer <= 0 {
            runtimeCheckTimer = 3.0
            world.refreshCabinEnvironment()
            syncUsageStatsToPets()
            evaluateWildEncounters()
            let changed = syncRunningStates(initial: false)
            if changed || mainWindow?.isShowingPets == true {
                mainWindow?.refreshPets()
            }
        }

        runningSnapshotRefreshTimer -= dt
        if runningSnapshotRefreshTimer <= 0 {
            runningSnapshotRefreshTimer = 30.0
            scanQueue.async { [weak self] in
                let apps = NSWorkspace.shared.runningApplications
                let snap = AgentRuntime.RunningAppsSnapshot(applications: apps)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.runningAppsSnapshot = snap
                    _ = self.syncRunningStates(initial: false)
                }
            }
        }

        let mouse = NSEvent.mouseLocation
        world.updateHover(globalMouse: mouse)
        let overMainWindow = mainWindow?.window.map { $0.isKeyWindow && $0.frame.contains(mouse) } ?? false
        let overGuidePanel = miniGameGuidePanel.map { $0.isVisible && $0.panelFrame.contains(mouse) } ?? false
        let ignore = !world.shouldCaptureMouse || ((overMainWindow || overGuidePanel) && !world.isDragging && !world.slingshotAiming)
        for panel in panels where panel.ignoresMouseEvents != ignore {
            panel.ignoresMouseEvents = ignore
        }
        syncDesktopCursor(ignore: ignore, mouse: mouse)

        world.tick(dt)
        for v in overlayViews { v.renderFrame() }
        mainWindow?.tickRoomIfVisible(now: now)
        updateDisplayClockPace(now: now)
    }

    private func syncDesktopCursor(ignore: Bool, mouse: CGPoint) {
        guard NSApp.isActive else {
            desktopCursorOverlay.restoreSystemCursor()
            return
        }
        let desired = world.desiredDesktopCursor
        let cursor = ignore || desired == .arrow ? nil : desired.nsCursor
        desktopCursorOverlay.update(cursor: cursor, at: mouse)
    }

    func shouldBeOnDesktop(_ p: Pet, running: Bool, now: Date) -> Bool {
        switch p.mode {
        case .forceOut: return true
        case .forceSleep: return false
        case .auto: return running || now < p.wakeGraceUntil
        }
    }

    @discardableResult
    func syncRunningStates(initial: Bool) -> Bool {
        let now = Date()
        if initial {
            runningAppsSnapshot = AgentRuntime.RunningAppsSnapshot()
        }
        let runningSnapshot = runningAppsSnapshot
        var changed = false
        for p in world.pets {
            let running = runningSnapshot.isRunning(p.def, recentActive: p.stats.lastActive, now: now)
            let prevRunning = p.appRunning
            p.appRunning = running
            let wantDesktop = shouldBeOnDesktop(p, running: running, now: now)

            if initial {
                if wantDesktop && (!p.inNest || world.reachedDesktopPetLimit == nil) {
                    world.spawnOnDesktop(p)
                } else {
                    world.sendToNest(p, immediate: true)
                }
                changed = true
            } else {
                if wantDesktop && p.inNest {
                    if world.reachedDesktopPetLimit == nil {
                        world.spawnOnDesktop(p, nearNest: true)
                        p.say(L10n.tr(
                            "开工啦! \(p.def.localizedName) 上线~",
                            en: "Back online! \(p.def.localizedName) ready~",
                            ja: "お仕事開始! \(p.def.localizedName) 出動~"
                        ), 3.0)
                        p.hearts(3)
                        changed = true
                    }
                } else if wantDesktop && p.state == .returningToNest {
                    world.cancelNestReturn(p)
                    changed = true
                } else if !wantDesktop && !p.inNest && p.state != .returningToNest {
                    world.sendToNest(p, immediate: false)
                    changed = true
                } else if running != prevRunning {
                    changed = true
                }
            }
        }
        if initial && world.activePets.isEmpty, let first = world.pets.first {
            world.spawnOnDesktop(first)
            changed = true
        }
        if changed { rebuildMenu() }
        return changed
    }

    func refreshStats(initial: Bool, changedPaths: [String]? = nil, completion: (() -> Void)? = nil) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.refreshStats(initial: initial, changedPaths: changedPaths, completion: completion)
            }
            return
        }

        if scanInFlight {
            if let changedPaths {
                for p in changedPaths { pendingScanPaths.insert(p) }
            } else {
                pendingScanFull = true
            }
            if let completion { DispatchQueue.main.async(execute: completion) }
            return
        }

        scanInFlight = true
        queuedFollowUpScan?.cancel()
        queuedFollowUpScan = nil
        let targetPaths = initial ? nil : changedPaths

        scanQueue.async { [weak self] in
            guard let self else { return }
            let results = self.scanner.scanInstalled(changedPaths: targetPaths)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.scanInFlight = false
                self.apply(results, initial: initial)
                self.directoryWatcher?.restart(watching: AgentScanner.watchableRoots())
                self.updateDisplayClockPace()
                completion?()

                if self.pendingScanFull || !self.pendingScanPaths.isEmpty {
                    let nextFull = self.pendingScanFull
                    let nextPaths = nextFull ? nil : Array(self.pendingScanPaths)
                    self.pendingScanFull = false
                    self.pendingScanPaths.removeAll(keepingCapacity: true)
                    let work = DispatchWorkItem { [weak self] in
                        self?.refreshStats(initial: false, changedPaths: nextPaths)
                    }
                    self.queuedFollowUpScan = work
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
                }
            }
        }
    }

    func syncUsageStatsToPets(now: Date = Date()) {
        var anyGrowthUpdated = false
        for pet in world.pets {
            let usage = usageTracker.mergedUsage(forBundleIDs: pet.def.bundleIDs, now: now)
            pet.isForegroundActive = usage.isForeground
            var updated = pet.stats
            updated.activeSeconds = usage.totalSeconds
            updated.recent24hSeconds = usage.recent24hSeconds
            updated.activationCount = usage.activationCount
            updated.lastActive = max(updated.lastActive, usage.lastActive)
            pet.stats = updated

            let agentSnapshot = latestAgentSnapshots.first(where: { $0.0.id == pet.def.id })
            let hasNewSession: Bool
            if let agentSnapshot, let baseline = rosterStore.agentSessionBaselines[pet.def.id] {
                hasNewSession = agentSnapshot.1.lastActive > baseline.addingTimeInterval(5)
                    && Calendar.current.isDate(agentSnapshot.1.lastActive, inSameDayAs: now)
            } else {
                hasNewSession = false
            }

            let prevXP = pet.growthXP
            let prevDays = pet.activeDays
            let growth = rosterStore.creditGrowth(
                for: pet.def.id,
                todayActiveSeconds: usage.todaySeconds,
                hasNewAgentSession: hasNewSession,
                lastActiveAt: updated.lastActive,
                now: now
            )
            syncPetFromProfile(pet)
            if growth.didLevelUp || pet.growthXP != prevXP || pet.activeDays != prevDays {
                anyGrowthUpdated = true
            }
            if growth.didLevelUp && !pet.inNest {
                pet.say(L10n.tr("升级啦! Lv.\(pet.level)", en: "Level Up! Lv.\(pet.level)", ja: "レベルアップ! Lv.\(pet.level)"), 4)
                pet.hearts(6)
            }
        }
        if anyGrowthUpdated {
            syncAchievements(notifyToast: true)
        }
    }

    func apply(_ results: [(AgentDef, AgentStats)], initial: Bool) {
        let now = Date()
        latestAgentSnapshots = results
        if initial {
            runningAppsSnapshot = AgentRuntime.RunningAppsSnapshot()
        }
        rosterStore.ensureStarterInitialized(
            installedAgents: results,
            installedApps: usageTracker.allRecords(),
            now: now
        )
        rebuildPetsFromRoster(results: results, now: now)
        evaluateWildEncounters(now: now)
        syncAchievements(notifyToast: !initial)
        if initial { syncRunningStates(initial: false) }
        rebuildMenu()
    }

    private func handleHideAndSeekRecordSaved() {
        mainWindow?.reloadGames()
        var newlyReady: [AchievementID] = []
        if let record = world.hideSeekLastRecord {
            newlyReady.append(contentsOf: achievementStore.recordHideAndSeekRound(record, stats: miniGameRecords.hideAndSeek))
        }
        newlyReady.append(contentsOf: achievementStore.sync(rosterStore: rosterStore, miniGameRecords: miniGameRecords))
        syncAchievementUI()
        if !newlyReady.isEmpty {
            showNewAchievementToast()
        }
    }

    private func handlePetPinballRecordSaved() {
        mainWindow?.reloadGames()
        var newlyReady: [AchievementID] = []
        if let record = world.pinballLastRecord {
            newlyReady.append(contentsOf: achievementStore.recordPetPinballRound(record, stats: miniGameRecords.petPinball))
        }
        newlyReady.append(contentsOf: achievementStore.sync(rosterStore: rosterStore, miniGameRecords: miniGameRecords))
        syncAchievementUI()
        if !newlyReady.isEmpty {
            showNewAchievementToast()
        }
    }

    private func handleSlingshotDefenseRecordSaved() {
        mainWindow?.reloadGames()
        var newlyReady: [AchievementID] = []
        if let record = world.slingshotLastRecord {
            newlyReady.append(contentsOf: achievementStore.recordSlingshotDefenseRound(record, stats: miniGameRecords.slingshotDefense))
        }
        newlyReady.append(contentsOf: achievementStore.sync(rosterStore: rosterStore, miniGameRecords: miniGameRecords))
        syncAchievementUI()
        if !newlyReady.isEmpty {
            showNewAchievementToast()
        }
    }

    private func syncAchievements(notifyToast: Bool) {
        let newlyReady = achievementStore.sync(rosterStore: rosterStore, miniGameRecords: miniGameRecords)
        syncAchievementUI()
        if notifyToast && !newlyReady.isEmpty {
            showNewAchievementToast()
        }
    }

    private func syncAchievementUI() {
        world.readyAchievementCount = achievementStore.readyToClaimCount
        mainWindow?.reloadAchievements()
        updateDisplayClockPace()
    }

    private func showNewAchievementToast() {
        world.showNestToast(L10n.tr(
            "🏅 解锁了新的成就勋章！点小木屋查看",
            en: "🏅 New achievement medal ready! Click the cabin to view",
            ja: "🏅 新しい実績メダルを獲得！小屋をクリックして確認"
        ), duration: 8.0)
    }

    private func rebuildPetsFromRoster(results: [(AgentDef, AgentStats)], now: Date) {
        let runningSnapshot = runningAppsSnapshot
        let agentStatsByID = Dictionary(uniqueKeysWithValues: results.map { ($0.0.id, $0.1) })
        let sortedProfiles = rosterStore.captured.values.sorted { $0.capturedAt < $1.capturedAt }

        for profile in sortedProfiles {
            let def = rosterStore.agentDef(forProfile: profile)
            let usage = usageTracker.mergedUsage(forBundleIDs: def.bundleIDs, now: now)
            var stats = agentStatsByID[profile.id] ?? AgentStats()
            stats.activeSeconds = usage.totalSeconds
            stats.recent24hSeconds = usage.recent24hSeconds
            stats.activationCount = usage.activationCount
            stats.lastActive = max(stats.lastActive, usage.lastActive)

            let pet: Pet
            let isNew: Bool
            if let existing = world.pets.first(where: { $0.def.id == def.id }) {
                pet = existing
                isNew = false
            } else {
                pet = Pet(def: def)
                isNew = true
            }
            pet.isForegroundActive = usage.isForeground
            pet.stats = stats

            let hasNewSession: Bool
            if let rawStats = agentStatsByID[profile.id],
               let baseline = rosterStore.agentSessionBaselines[profile.id] {
                hasNewSession = rawStats.lastActive > baseline.addingTimeInterval(5)
                    && Calendar.current.isDate(rawStats.lastActive, inSameDayAs: now)
            } else {
                hasNewSession = false
            }
            let oldLevel = profile.level
            let growth = rosterStore.creditGrowth(
                for: profile.id,
                todayActiveSeconds: usage.todaySeconds,
                hasNewAgentSession: hasNewSession,
                lastActiveAt: stats.lastActive,
                now: now
            )
            syncPetFromProfile(pet)

            if isNew {
                let running = runningSnapshot.isRunning(def, recentActive: stats.lastActive, now: now)
                pet.appRunning = running
                if shouldBeOnDesktop(pet, running: running, now: now) && world.reachedDesktopPetLimit == nil {
                    world.spawnOnDesktop(pet)
                } else {
                    world.sendToNest(pet, immediate: true)
                }
                world.pets.append(pet)
            } else if growth.didLevelUp && oldLevel >= 1 && !pet.inNest {
                pet.say(L10n.tr("升级啦! Lv.\(pet.level)", en: "Level Up! Lv.\(pet.level)", ja: "レベルアップ! Lv.\(pet.level)"), 4)
                pet.hearts(6)
            }
        }
        world.wildEncounterCount = rosterStore.wildEncounters.count
        world.wildEncounterAlertsEnabled = rosterStore.settings.wildEncounterAlertsEnabled
        world.maxDesktopPets = rosterStore.settings.maxDesktopPets
    }

    private func syncPetFromProfile(_ pet: Pet) {
        guard let profile = rosterStore.captured[pet.def.id] else { return }
        pet.capturedAt = profile.capturedAt
        pet.growthXP = profile.totalXP
        pet.activeDays = profile.activeDays
        pet.level = profile.level
    }

    private func evaluateWildEncounters(now: Date = Date()) {
        let prevCount = rosterStore.wildEncounters.count
        let newlyDiscovered = rosterStore.evaluateEncounters(
            agentSnapshots: latestAgentSnapshots,
            usageRecords: usageTracker.allRecords(),
            now: now
        )
        world.wildEncounterCount = rosterStore.wildEncounters.count
        world.wildEncounterAlertsEnabled = rosterStore.settings.wildEncounterAlertsEnabled
        if let enc = newlyDiscovered {
            if rosterStore.settings.wildEncounterAlertsEnabled {
                world.showNestToast(L10n.tr(
                    "✨ 发现野生 \(enc.localizedAppName)！点小木屋前往图鉴",
                    en: "✨ Wild \(enc.localizedAppName) appeared! Click the cabin for Pet Dex",
                    ja: "✨ 野生の \(enc.localizedAppName) が現れた！小屋から図鑑へ"
                ), duration: 10.0)
            }
            rebuildMenu()
        } else if rosterStore.wildEncounters.count != prevCount {
            rebuildMenu()
        }
    }

    private func captureWildEncounter(_ enc: WildEncounter) {
        let now = Date()
        guard let profile = rosterStore.capture(id: enc.id, now: now) else { return }
        let def = rosterStore.agentDef(forProfile: profile)
        let usage = usageTracker.mergedUsage(forBundleIDs: def.bundleIDs, now: now)
        var stats = latestAgentSnapshots.first(where: { $0.0.id == def.id })?.1 ?? AgentStats()
        stats.activeSeconds = max(usage.totalSeconds, enc.activeSecondsAtEncounter)
        stats.recent24hSeconds = usage.recent24hSeconds
        stats.activationCount = usage.activationCount
        stats.lastActive = max(stats.lastActive, max(usage.lastActive, now))

        let pet = Pet(def: def)
        pet.stats = stats
        pet.appRunning = runningAppsSnapshot.isRunning(def, recentActive: stats.lastActive, now: now)
        syncPetFromProfile(pet)

        if let cap = world.reachedDesktopPetLimit {
            world.sendToNest(pet, immediate: true)
            world.showNestToast(L10n.tr(
                "✨ \(enc.localizedAppName) 已入住小木屋，桌面出行上限为 \(cap) 只",
                en: "✨ \(enc.localizedAppName) moved into the cabin (desktop limit: \(cap))",
                ja: "✨ \(enc.localizedAppName) が小屋に入居しました（お出かけ上限: \(cap) 匹）"
            ), duration: 3.6)
        } else {
            world.spawnOnDesktop(pet, nearNest: true)
            pet.say(L10n.tr("加入大家庭啦! ♪", en: "Joined the herd! ♪", ja: "仲間に加わったよ! ♪"), 3.4)
            pet.hearts(5)
            pet.emit(.star, count: 4)
        }
        world.pets.append(pet)
        world.wildEncounterCount = rosterStore.wildEncounters.count
        syncAchievements(notifyToast: true)
        rebuildMenu()
    }

    private func skipWildEncounter(_ enc: WildEncounter) {
        rosterStore.skip(id: enc.id)
        world.wildEncounterCount = rosterStore.wildEncounters.count
        rebuildMenu()
    }

    func rebuildMenu() {
        mainWindow?.refreshPets()
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.buttonNumber == 1 {
            menuBarPopover?.performClose(nil)
            menuBarPopover = nil
            makeSystemMenu().popUp(positioning: nil, at: NSPoint(x: sender.bounds.midX, y: 0), in: sender)
        } else {
            showPetActionsPanel(from: sender)
        }
    }

    private var updateTitle: String? {
        guard let version = AutoUpdater.shared.availableVersion else { return nil }
        return L10n.tr("发现新版本 \(version)…", en: "Update Available: \(version)…", ja: "新しいバージョン \(version)…")
    }

    private let availableUpdateItem = NSMenuItem()

    private func refreshUpdateMenu() {
        let title = updateTitle
        availableUpdateItem.title = title ?? ""
        availableUpdateItem.isHidden = title == nil
        status?.button?.toolTip = title ?? "PawHerd"
    }

    @objc private func showAvailableUpdate() {
        AutoUpdater.shared.showAvailableUpdate()
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu(title: "MainMenu")

        let appMenuItem = NSMenuItem(title: "PawHerd", action: nil, keyEquivalent: "")
        let appMenu = NSMenu(title: "PawHerd")
        appMenu.addItem(withTitle: L10n.tr("关于 PawHerd", en: "About PawHerd", ja: "PawHerd について"),
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())
        let settingsItem = appMenu.addItem(
            withTitle: L10n.tr("设置…", en: "Settings…", ja: "設定…"),
            action: #selector(showSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        availableUpdateItem.menu?.removeItem(availableUpdateItem)
        availableUpdateItem.target = self
        availableUpdateItem.action = #selector(showAvailableUpdate)
        appMenu.addItem(availableUpdateItem)
        refreshUpdateMenu()
        AutoUpdater.shared.onAvailabilityChanged = { [weak self] in
            self?.refreshUpdateMenu()
        }
        let updateItem = appMenu.addItem(
            withTitle: L10n.tr("检查更新…", en: "Check for Updates…", ja: "アップデートを確認…"),
            action: #selector(checkForUpdates),
            keyEquivalent: ""
        )
        updateItem.target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L10n.tr("隐藏 PawHerd", en: "Hide PawHerd", ja: "PawHerd を隠す"),
                        action: #selector(NSApplication.hide(_:)),
                        keyEquivalent: "h")
        let hideOthers = appMenu.addItem(
            withTitle: L10n.tr("隐藏其他", en: "Hide Others", ja: "ほかを隠す"),
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: L10n.tr("全部显示", en: "Show All", ja: "すべてを表示"),
                        action: #selector(NSApplication.unhideAllApplications(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())
        let quitItem = appMenu.addItem(
            withTitle: L10n.tr("退出 PawHerd", en: "Quit PawHerd", ja: "PawHerd を終了"),
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let windowMenuItem = NSMenuItem(title: L10n.tr("窗口", en: "Window", ja: "ウインドウ"), action: nil, keyEquivalent: "")
        let windowMenu = NSMenu(title: L10n.tr("窗口", en: "Window", ja: "ウインドウ"))
        windowMenu.addItem(withTitle: L10n.tr("关闭窗口", en: "Close Window", ja: "ウインドウを閉じる"),
                           action: #selector(NSWindow.performClose(_:)),
                           keyEquivalent: "w")
        windowMenu.addItem(withTitle: L10n.tr("最小化", en: "Minimize", ja: "しまう"),
                           action: #selector(NSWindow.performMiniaturize(_:)),
                           keyEquivalent: "m")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }

    private func makeSystemMenu() -> NSMenu {
        let menu = NSMenu(title: "PawHerd")
        menu.addItem(withTitle: L10n.tr("宠物空间…", en: "Pet Space…", ja: "ペットスペース…"), action: #selector(showPetSpace), keyEquivalent: "").target = self
        menu.addItem(withTitle: L10n.tr("游戏战绩…", en: "Game Stats…", ja: "ゲーム戦績…"), action: #selector(showGames), keyEquivalent: "").target = self
        menu.addItem(withTitle: L10n.tr("成就勋章…", en: "Achievements…", ja: "実績メダル…"), action: #selector(showAchievements), keyEquivalent: "").target = self
        menu.addItem(.separator())

        let version = menu.addItem(withTitle: L10n.tr("版本 \(AppVersion.current)", en: "Version \(AppVersion.current)", ja: "バージョン \(AppVersion.current)"), action: nil, keyEquivalent: "")
        version.isEnabled = false
        if let updateTitle {
            menu.addItem(withTitle: updateTitle, action: #selector(showAvailableUpdate), keyEquivalent: "").target = self
        }
        menu.addItem(withTitle: L10n.tr("检查更新…", en: "Check for Updates…", ja: "アップデートを確認…"), action: #selector(checkForUpdates), keyEquivalent: "").target = self
        menu.addItem(.separator())
        #if DEBUG
        let debugTitle = L10n.tr("Debug 调试", en: "Debug", ja: "デバッグ")
        let debugItem = NSMenuItem(title: debugTitle, action: nil, keyEquivalent: "")
        let debugMenu = NSMenu(title: debugTitle)
        let debugActions: [(String, Selector)] = [
            (L10n.tr("一键触发随机偶遇", en: "Trigger Random Encounter", ja: "ランダム遭遇を発生"), #selector(debugTriggerRandomEncounter)),
            (L10n.tr("一键偶遇全部预置宠物", en: "Encounter All Preset Pets", ja: "定義済みペットをすべて遭遇"), #selector(debugTriggerAllEncounters)),
            (L10n.tr("全员 +1 活跃日（+100 XP）", en: "Grant +1 Active Day (+100 XP) All", ja: "全員 +1 アクティブ日（+100 XP）"), #selector(debugGrantActiveDayAll)),
            (L10n.tr("模拟待解锁勋章", en: "Simulate Ready Medal", ja: "未受取メダルをシミュレート"), #selector(debugUnlockNextAchievement)),
            (L10n.tr("重置成就勋章", en: "Reset Achievements", ja: "実績メダルをリセット"), #selector(debugResetAchievements)),
            (L10n.tr("重置图鉴", en: "Reset Roster", ja: "図鑑をリセット"), #selector(debugResetRoster)),
        ]
        for (title, action) in debugActions {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            debugMenu.addItem(item)
        }
        debugItem.submenu = debugMenu
        menu.addItem(debugItem)
        menu.addItem(.separator())
        #endif
        menu.addItem(withTitle: L10n.tr("设置…", en: "Settings…", ja: "設定…"), action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: L10n.tr("退出 PawHerd", en: "Quit PawHerd", ja: "PawHerd を終了"), action: #selector(quit), keyEquivalent: "q").target = self
        return menu
    }

    /// 收起点击点以外的弹出内容。返回值表示 Esc 是否关闭了内容。
    private func dismissTransientSurfaces(for event: NSEvent) -> Bool {
        if event.type == .keyDown {
            if miniGameGuidePanel?.isVisible == true,
               (event.keyCode == 53 || event.keyCode == 36 || event.keyCode == 76 || event.keyCode == 49) {
                miniGameGuidePanel?.dismiss()
                return true
            }
            if (event.keyCode == 36 || event.keyCode == 76),
               world.isHideAndSeekActive, world.hideSeekPhase == .summary {
                world.startHideAndSeek()
                return true
            }
            if (event.keyCode == 36 || event.keyCode == 76),
               world.isPetPinballActive, world.pinballPhase == .summary {
                world.startPetPinball(modeOverride: world.pinballMode)
                return true
            }
            if (event.keyCode == 36 || event.keyCode == 76),
               world.isSlingshotDefenseActive, world.slingshotPhase == .summary {
                world.startSlingshotDefense()
                return true
            }
            guard event.keyCode == 53 else { return false }
            let hadPopover = menuBarPopover?.isShown == true
            let hadRadialMenu = world.radialMenuOpen
            let hadToy = world.hasActiveToy
            menuBarPopover?.performClose(nil)
            menuBarPopover = nil
            if hadRadialMenu { world.closeRadialMenu() }
            if hadToy { world.stopActiveToy() }
            return hadPopover || hadRadialMenu || hadToy
        }

        let location = NSEvent.mouseLocation
        if world.radialMenuOpen, !world.isPointInRadialMenu(location) {
            world.closeRadialMenu()
        }

        guard let popover = menuBarPopover, popover.isShown else { return false }
        let isInsidePopover = popover.contentViewController?.view.window?.frame.contains(location) == true
        let isOnStatusItem = statusItemFrameOnScreen()?.contains(location) == true
        if !isInsidePopover, !isOnStatusItem {
            popover.performClose(nil)
            menuBarPopover = nil
        }
        return false
    }

    private func statusItemFrameOnScreen() -> NSRect? {
        guard let button = status.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    private func showPetActionsPanel(from button: NSStatusBarButton) {
        if let menuBarPopover, menuBarPopover.isShown {
            menuBarPopover.performClose(nil)
            self.menuBarPopover = nil
            return
        }

        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        let vc = MenuBarPetPanelViewController(
            hasResetAutoAction: world.pets.contains(where: { $0.mode != .auto }),
            isLaserActive: world.isLaserActive,
            isHideAndSeekActive: world.isHideAndSeekActive,
            isPetPinballActive: world.isPetPinballActive,
            isSlingshotDefenseActive: world.isSlingshotDefenseActive
        ) { [weak self] action in
            self?.menuBarPopover?.performClose(nil)
            self?.menuBarPopover = nil
            self?.performMenuBarPetAction(action)
        }
        vc.onSizeChanged = { [weak popover] size in
            popover?.contentSize = size
        }
        popover.contentViewController = vc
        menuBarPopover = popover
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func performMenuBarPetAction(_ action: MenuBarPetAction) {
        switch action {
        case .showPetDex:
            showPetDex()
        case .letAllOut:
            letAllOut()
        case .sleepAllInNest:
            sleepAllInNest()
        case .resetAllAuto:
            resetAllAuto()
        case .respawnAll:
            respawnAll()
        case .toggleLaserPointer:
            world.toggleLaserPointer()
        case .toggleHideAndSeek:
            world.toggleHideAndSeek()
        case .togglePetPinball:
            world.togglePetPinball(preferredPoint: NSEvent.mouseLocation)
        case .startPetPinballMode(let mode):
            world.startPetPinball(modeOverride: mode, preferredPoint: NSEvent.mouseLocation)
        case .toggleSlingshotDefense:
            world.toggleSlingshotDefense()
        case .showGames:
            showGames()
        }
    }

    @objc func letAllOut() {
        var reachedLimit: Int?
        for p in world.pets {
            if !p.inNest {
                world.cancelNestReturn(p)
                continue
            }
            if let limit = world.reachedDesktopPetLimit {
                reachedLimit = limit
                continue
            }
            if !p.appRunning { p.setMode(.forceOut) } else { p.setMode(.auto) }
            world.spawnOnDesktop(p, nearNest: true)
            p.say(L10n.tr("出来放风咯~", en: "Out for a stroll~", ja: "お出かけタイム~"), 2.2)
        }
        world.nestExpanded = false
        if let cap = reachedLimit {
            world.showNestToast(L10n.tr(
                "桌面出行已达上限（\(cap) 只），其余伙伴留在小屋",
                en: "Desktop limit reached (\(cap)), others stay in the cabin",
                ja: "お出かけ上限（\(cap) 匹）に達しました。残りは小屋でお留守番"
            ), duration: 3.4)
        }
        rebuildMenu()
    }

    @objc func sleepAllInNest() {
        for p in world.pets {
            p.setMode(p.appRunning ? .forceSleep : .auto)
            p.wakeGraceUntil = .distantPast
            if !p.inNest { world.sendToNest(p, immediate: false) }
        }
        rebuildMenu()
    }

    @objc func resetAllAuto() {
        for p in world.pets { p.setMode(.auto) }
        syncRunningStates(initial: false)
        rebuildMenu()
    }

    @objc func toggleNest() {
        if !world.sleepingPets.isEmpty { world.nestExpanded.toggle() }
    }
    @objc func respawnAll() { world.activePets.forEach { world.spawnOnDesktop($0) } }
    @objc func showPetSpace() { showMainWindow(.pets) }
    @objc func showPetDex() { showMainWindow(.dex) }
    @objc func showGames() { showMainWindow(.games) }
    @objc func showAchievements() { showMainWindow(.achievements) }
    @objc func showSettings() { showMainWindow(.settings) }
    @objc private func checkForUpdates() { AutoUpdater.shared.checkForUpdates(silent: false) }
    @objc func quit() { NSApp.terminate(nil) }

    @objc func showPetDexEncounters() {
        ensureMainWindow()
        mainWindow?.showPetDexEncounters()
    }

    private func ensureMainWindow() {
        if mainWindow == nil {
            let controller = MainWindowController(
                world: world,
                rosterStore: rosterStore,
                miniGameRecords: miniGameRecords,
                achievementStore: achievementStore
            ) { [weak self] completion in
                self?.refreshStats(initial: false, completion: completion)
            }
            controller.onStartHideAndSeek = { [weak self] in
                self?.mainWindow?.window?.orderOut(nil)
                self?.world.startHideAndSeek()
            }
            controller.onStartPetPinball = { [weak self] mode in
                let anchor = self?.mainWindow?.window.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }
                    ?? NSEvent.mouseLocation
                self?.mainWindow?.window?.orderOut(nil)
                self?.world.startPetPinball(modeOverride: mode, preferredPoint: anchor)
            }
            controller.onStartSlingshotDefense = { [weak self] in
                self?.mainWindow?.window?.orderOut(nil)
                self?.world.startSlingshotDefense()
            }
            controller.onShowMiniGameGuide = { [weak self] game in
                self?.presentMiniGameGuide(for: game, context: .lobby)
            }
            controller.onCaptureEncounter = { [weak self] enc in
                self?.captureWildEncounter(enc)
            }
            controller.onSkipEncounter = { [weak self] enc in
                self?.skipWildEncounter(enc)
            }
            controller.onEncounterSettingsChanged = { [weak self] in
                self?.rebuildMenu()
            }
            mainWindow = controller
        }
    }

    private func presentMiniGameGuide(for game: MiniGameID, context: MiniGameGuideContext) {
        let panel = miniGameGuidePanel ?? MiniGameGuidePanelController(guideStore: miniGameGuideStore)
        miniGameGuidePanel = panel

        let anchorScreen: CGRect?
        switch context {
        case .lobby:
            anchorScreen = mainWindow?.window?.screen?.visibleFrame
        case .inGame:
            switch game {
            case .petPinball:
                anchorScreen = world.pinballArenaScreen.isEmpty ? nil : world.pinballArenaScreen
            case .slingshotDefense:
                anchorScreen = world.slingshotArenaScreen.isEmpty ? nil : world.slingshotArenaScreen
            case .hideAndSeek:
                anchorScreen = world.visibleScreens.first(where: { $0.contains(NSEvent.mouseLocation) })
                    ?? world.visibleScreens.first(where: { $0.contains(world.nestPos) })
            }
        }

        panel.present(for: game, context: context, anchorScreen: anchorScreen) { [weak self] in
            self?.world.resumeFromMiniGameGuide()
        }
    }

    private func showMainWindow(_ page: MainWindowController.Page) {
        ensureMainWindow()
        mainWindow?.syncRosterUI()
        mainWindow?.show(page)
    }

    #if DEBUG
    @objc private func debugTriggerRandomEncounter() {
        if let enc = rosterStore.debugTriggerEncounter() {
            world.wildEncounterCount = rosterStore.wildEncounters.count
            world.showNestToast(L10n.tr(
                "🛠 [Debug] 发现野生 \(enc.localizedAppName)！点小木屋前往图鉴",
                en: "🛠 [Debug] Wild \(enc.localizedAppName) appeared! Click the cabin for Pet Dex",
                ja: "🛠 [Debug] 野生の \(enc.localizedAppName) が現れた！小屋から図鑑へ"
            ), duration: 6.0)
            rebuildMenu()
        }
    }

    @objc private func debugTriggerAllEncounters() {
        let encounters = rosterStore.debugTriggerAllPredefinedEncounters()
        world.wildEncounterCount = rosterStore.wildEncounters.count
        let message = encounters.isEmpty
            ? L10n.tr("🛠 [Debug] 所有尚未收录的系统预置宠物都已在偶遇列表中",
                      en: "🛠 [Debug] All uncollected preset pets are already in Encounters",
                      ja: "🛠 [Debug] 未収集の定義済みペットはすべて遭遇リストにいます")
            : L10n.tr("🛠 [Debug] 已将 \(encounters.count) 只系统预置宠物加入偶遇列表",
                      en: "🛠 [Debug] Added \(encounters.count) preset pets to Encounters",
                      ja: "🛠 [Debug] \(encounters.count) 匹の定義済みペットを遭遇リストに追加しました")
        world.showNestToast(message, duration: 6.0)
        rebuildMenu()
    }

    @objc private func debugGrantActiveDayAll() {
        for p in world.pets {
            let res = rosterStore.debugGrantActiveDay(for: p.def.id)
            syncPetFromProfile(p)
            if res.didLevelUp && !p.inNest {
                p.say(L10n.tr("升级啦! Lv.\(p.level)", en: "Level Up! Lv.\(p.level)", ja: "レベルアップ! Lv.\(p.level)"), 3.5)
                p.hearts(6)
            }
        }
        syncAchievements(notifyToast: true)
        rebuildMenu()
    }

    @objc private func debugUnlockNextAchievement() {
        if let id = achievementStore.debugMarkNextReadyToClaim() {
            syncAchievementUI()
            world.showNestToast(L10n.tr(
                "🛠 [Debug] 勋章「\(id.title)」已就绪！点小木屋前往成就页",
                en: "🛠 [Debug] Medal '\(id.title)' ready! Click the cabin for Achievements",
                ja: "🛠 [Debug] メダル「\(id.title)」準備完了！小屋から実績へ"
            ), duration: 6.0)
        }
    }

    @objc private func debugResetAchievements() {
        achievementStore.debugResetAll()
        syncAchievementUI()
    }

    @objc private func debugResetRoster() {
        world.pets.removeAll()
        rosterStore.debugResetToSingleStarter(
            installedAgents: latestAgentSnapshots,
            installedApps: usageTracker.allRecords()
        )
        rebuildPetsFromRoster(results: latestAgentSnapshots, now: Date())
        syncRunningStates(initial: true)
        rebuildMenu()
    }
    #endif
}

// MARK: - CLI 调试与离屏渲染入口

if PreviewCommands.runIfRequested() {
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
