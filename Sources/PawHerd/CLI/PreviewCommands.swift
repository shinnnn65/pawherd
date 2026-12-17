import AppKit

/// 无界面 CLI 调试与离屏渲染入口（`--bench` / `--dump` / `--preview*`）。
enum PreviewCommands {
    static func runIfRequested(arguments: [String] = CommandLine.arguments) -> Bool {
        if let index = arguments.firstIndex(of: "--preview-expressions") {
            guard index + 1 < arguments.count else { MotionLab.fail("Usage: --preview-expressions <directory>") }
            MotionLab.exportExpressions(to: URL(fileURLWithPath: arguments[index + 1]))
            return true
        }

        if let index = arguments.firstIndex(of: "--preview-weather-motion") {
            guard index + 2 < arguments.count else {
                MotionLab.fail("Usage: --preview-weather-motion <pet-id> <output-directory>")
            }
            WeatherMotionPreview.export(petID: arguments[index + 1], directory: arguments[index + 2])
            return true
        }

        if let index = arguments.firstIndex(of: "--preview-laser") {
            guard index + 1 < arguments.count else {
                MotionLab.fail("Usage: --preview-laser <output.gif>")
            }
            WeatherMotionPreview.exportLaser(to: arguments[index + 1])
            return true
        }

        if let index = arguments.firstIndex(of: "--validate-motion") {
            MotionLab.validate(Array(arguments.dropFirst(index + 1)))
            return true
        }

        if let index = arguments.firstIndex(of: "--preview-action") {
            MotionLab.export(Array(arguments.dropFirst(index + 1)))
            return true
        }

        if arguments.contains("--bench") {
            BenchmarkRunner.run()
            return true
        }

        if arguments.contains("--dump") {
            runDump()
            return true
        }

        if let i = arguments.firstIndex(of: "--preview-ui"), i + 1 < arguments.count {
            runPreviewUI(outputDirPath: arguments[i + 1])
            return true
        }

        if let i = arguments.firstIndex(of: "--preview-nest-menu"), i + 1 < arguments.count {
            runPreviewNestMenu(outputDirPath: arguments[i + 1])
            return true
        }

        if let i = arguments.firstIndex(of: "--preview"), i + 1 < arguments.count {
            runPreviewDesktop(outputPath: arguments[i + 1])
            return true
        }

        if let i = arguments.firstIndex(of: "--preview-genes"), i + 1 < arguments.count {
            runPreviewGenes(outputPath: arguments[i + 1])
            return true
        }

        if let i = arguments.firstIndex(of: "--preview-motion"), i + 1 < arguments.count {
            runPreviewMotion(outputDirPath: arguments[i + 1])
            return true
        }

        if let i = arguments.firstIndex(of: "--preview-atmosphere"), i + 1 < arguments.count {
            runPreviewAtmosphere(outputPath: arguments[i + 1])
            return true
        }

        if let i = arguments.firstIndex(of: "--preview-snowball"), i + 1 < arguments.count {
            runPreviewSnowball(outputPath: arguments[i + 1])
            return true
        }

        if let i = arguments.firstIndex(of: "--preview-pinball"), i + 1 < arguments.count {
            runPreviewPinball(outputPath: arguments[i + 1])
            return true
        }

        return false
    }

    private static func runDump() {
        let scanner = AgentScanner()
        let tracker = AppUsageTracker()
        let now = Date()
        for def in Catalog.all where scanner.isInstalled(def) {
            var st = scanner.scan(def)
            let usage = tracker.mergedUsage(forBundleIDs: def.bundleIDs, now: now)
            st.activeSeconds = usage.totalSeconds
            st.recent24hSeconds = usage.recent24hSeconds
            st.activationCount = usage.activationCount
            st.lastActive = max(st.lastActive, usage.lastActive)
            let p = Pet(def: def)
            p.stats = st
            p.level = levelFor(st)
            let running = AgentRuntime.isRunning(def, recentActive: st.lastActive)
            print("\(def.name)\tLv.\(p.level)\t\(p.hungerLabel)\t\(running ? "运行中" : "窝内睡觉")\t\(fmtDuration(st.activeSeconds)) 活跃\t\(fmtTokens(st.tokens)) tokens\t\(st.sessions) 会话")
        }
    }

    private static func runPreviewUI(outputDirPath: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let outDir = URL(fileURLWithPath: outputDirPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        AppearanceManager.shared.overrideAppearance = .light
        let menuPanel = MenuBarPetPanelViewController(hasResetAutoAction: true) { _ in }
        let menuPanelView = menuPanel.view
        let menuPanelSize = menuPanel.preferredContentSize
        let menuPreview = NSView(frame: NSRect(
            x: 0, y: 0, width: menuPanelSize.width + 32, height: menuPanelSize.height + 32
        ))
        menuPreview.wantsLayer = true
        menuPreview.layer?.backgroundColor = hex("F8FAFC").cgColor
        menuPreview.layer?.cornerRadius = 14
        menuPreview.layer?.borderWidth = 1
        menuPreview.layer?.borderColor = hex("D7DEE8").cgColor
        menuPanelView.frame = NSRect(x: 16, y: 16, width: menuPanelSize.width, height: menuPanelSize.height)
        menuPreview.addSubview(menuPanelView)
        menuPreview.layoutSubtreeIfNeeded()
        if let rep = menuPreview.bitmapImageRepForCachingDisplay(in: menuPreview.bounds) {
            menuPreview.cacheDisplay(in: menuPreview.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(
                to: outDir.appendingPathComponent("menubar-left-panel.png")
            )
        }

        for hour in [7, 12, 18, 23] {
            let lighting = RoomTimeLighting.forHour(Double(hour), weather: .init(kind: .sunny, intensity: 1))
            let scene = RoomScene.compose(width: RoomScene.width, height: RoomScene.height, isDark: hour >= 19,
                                          layout: AppearanceManager.shared.worldTheme.layout, lighting: lighting)
            if let image = scene.makeCGImage() {
                let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                try? png?.write(to: outDir.appendingPathComponent("room-\(hour).png"))
            }
        }

        assert(PortalArtwork.rows.count == PortalArtwork.height, "PortalArtwork height mismatch")
        assert(PortalArtwork.rows.allSatisfy { $0.count == PortalArtwork.width }, "PortalArtwork width mismatch")

        let world = PetWorld()
        let now = Date()
        let sampleLevels = [7, 8, 5, 4, 6, 3, 2]
        let sampleTokens = [21_400_000, 26_900_000, 9_200_000, 2_300_000, 12_500_000, 1_100_000, 600_000]
        let sampleSessions = [41, 17, 22, 18, 29, 9, 5]
        for (idx, def) in Catalog.all.enumerated() {
            let p = Pet(def: def)
            p.level = sampleLevels[idx % sampleLevels.count]
            p.stats = AgentStats(
                sessions: sampleSessions[idx % sampleSessions.count],
                tokens: sampleTokens[idx % sampleTokens.count],
                lastActive: idx == 3 ? now.addingTimeInterval(-3 * 86400) : now.addingTimeInterval(-600)
            )
            p.inNest = idx < 5
            p.appRunning = idx >= 5
            world.pets.append(p)
        }

        let previewStore = PetRosterStore(storageURL: nil, nowProvider: { now })
        let previousDay = Calendar.current.startOfDay(for: now).addingTimeInterval(-4 * 3600)
        _ = previewStore.evaluateEncounters(
            agentSnapshots: [],
            usageRecords: [
                AppUsageRecord(bundleID: "com.google.Chrome", appName: "Chrome", category: .browser,
                               totalActiveSeconds: 1800, activationCount: 6, firstSeen: now.addingTimeInterval(-3600), lastActive: now)
            ],
            now: previousDay
        )
        _ = previewStore.evaluateEncounters(
            agentSnapshots: [],
            usageRecords: [
                AppUsageRecord(bundleID: "com.apple.weather", appName: "天气", category: .utility,
                               totalActiveSeconds: 1500, activationCount: 5, firstSeen: now.addingTimeInterval(-2000), lastActive: now)
            ],
            now: now
        )

        let previewGames = MiniGameRecordStore(
            fileURL: FileManager.default.temporaryDirectory
                .appendingPathComponent("pawherd-preview-games-\(UUID().uuidString).json")
        )
        let pbPart = [
            PetPinballPetParticipation(petID: "claude", airborneSeconds: 32.0, windowHits: 12, petCollisions: 6, paddleSaves: 8, dropped: false),
            PetPinballPetParticipation(petID: "codex", airborneSeconds: 28.0, windowHits: 8, petCollisions: 4, paddleSaves: 5, dropped: true),
        ]
        for roundIdx in 0..<5 {
            _ = previewGames.recordPetPinballRound(
                difficulty: .master,
                totalPets: 3,
                peakAirbornePets: 3,
                fullAirborneSeconds: 10.5,
                survivalSeconds: roundIdx == 0 ? 32.0 : 26.5,
                maxCombo: roundIdx == 0 ? 22 : 12,
                windowHits: 12,
                petCollisions: roundIdx == 0 ? 6 : 2,
                clutchSaves: roundIdx == 0 ? 1 : 0,
                droppedPetID: "codex",
                participations: pbPart,
                playedAt: now
            )
        }
        let previewAchievements = AchievementStore(persist: false)
        _ = previewAchievements.sync(rosterStore: previewStore, miniGameRecords: previewGames, now: now)
        for id in AchievementID.allCases where id != .pbStreakMaster {
            _ = previewAchievements.claim(id, now: now)
        }

        let controller = MainWindowController(
            world: world,
            rosterStore: previewStore,
            miniGameRecords: previewGames,
            achievementStore: previewAchievements,
            useMetal: false
        ) { done in done() }

        let extraApps: [(String, String, AppCategory)] = [
            ("com.tencent.xinWeChat", "微信", .social),
            ("md.obsidian", "Obsidian", .productivity),
            ("com.apple.Notes", "备忘录", .productivity),
            ("com.apple.Photos", "照片", .design),
            ("com.electron.lark", "飞书", .social),
        ]
        for (idx, item) in extraApps.enumerated() {
            let rec = AppUsageRecord(bundleID: item.0, appName: item.1, category: item.2)
            let def = AgentDef.fromAppRecord(rec)
            let p = Pet(def: def)
            p.level = 4 + idx
            p.stats = AgentStats(
                sessions: 0, tokens: 0, lastActive: now.addingTimeInterval(-300),
                activeSeconds: Double(3600 * (idx + 2)), recent24hSeconds: 2400, activationCount: 8 + idx * 3
            )
            p.inNest = idx >= 2
            p.appRunning = idx < 2
            world.pets.append(p)
        }

        AppearanceManager.shared.overrideAppearance = .light
        if let rep = controller.renderSnapshot(page: .pets) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("petspace-day.png"))
        }
        for (name, size) in [("wide", NSSize(width: 1300, height: 600)), ("tall", NSSize(width: 780, height: 1150))] {
            if let rep = controller.renderSnapshot(page: .pets, size: size) {
                try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("petspace-\(name).png"))
            }
        }
        if let rep = controller.renderSnapshot(page: .dex) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("petdex-day.png"))
        }
        if let rep = controller.renderSnapshot(page: .dex, size: NSSize(width: 780, height: 425)) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("petdex-scroll-day.png"))
        }
        controller.showPetDexEncounters()
        if let rep = controller.renderSnapshot(page: .dex, size: NSSize(width: 780, height: 425)) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("petdex-wild-day.png"))
        }
        if let rep = controller.renderSnapshot(page: .settings) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("settings-day.png"))
        }
        if let rep = controller.renderSnapshot(page: .achievements, size: NSSize(width: 1120, height: 960)) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("achievements-day.png"))
        }

        AppearanceManager.shared.overrideAppearance = .dark
        if let rep = controller.renderSnapshot(page: .settings) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("settings-night.png"))
        }
        if let rep = controller.renderSnapshot(page: .achievements, size: NSSize(width: 1120, height: 960)) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("achievements-night.png"))
        }
        if let rep = controller.renderSnapshot(page: .pets) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("petspace-night.png"))
        }
        if let rep = controller.renderSnapshot(page: .dex) {
            try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("petdex-night.png"))
        }
        AppearanceManager.shared.overrideAppearance = nil

        let scenes = [
            CabinScene(.init(), theme: .classic), CabinScene(.init(), theme: .christmas),
            CabinScene(.init(weather: .rain, rainProgress: 1), theme: .christmas),
            CabinScene(.init(weather: .wind, windProgress: 1), theme: .christmas),
            CabinScene(.init(weather: .snow, snowProgress: 1), theme: .christmas),
            CabinScene(.init(weather: .snow, isNight: true, snowProgress: 1), theme: .christmas)
        ]
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1080, pixelsHigh: 500,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
        ctx.setShouldAntialias(false)
        for (index, scene) in scenes.enumerated() {
            let cell = CGRect(x: index % 3 * 360, y: index < 3 ? 250 : 0, width: 360, height: 250)
            ctx.saveGState()
            ctx.clip(to: cell)
            ctx.setFillColor(hex(["548C94", "609EA5", "456B83", "679197", "829DBB", "1C3456"][index]).cgColor)
            ctx.fill(cell)
            ScreenOverlayView.drawGrid(scene.artwork(), palette: scene.palette(hovered: false, glow: 0.5),
                                       x: cell.minX + 25, y: cell.minY - 3, px: 5, stickerOutline: true,
                                       connectOutlineCorners: true, ctx: ctx)
            if let overlay = PortalArtwork.weatherOverlayRows(kind: scene.weather, frame: 2) {
                ScreenOverlayView.drawGrid(overlay, palette: PortalArtwork.weatherOverlayPalette(kind: scene.weather, isNight: scene.night),
                                           x: cell.minX + 50, y: cell.minY - 3, px: 5, ctx: ctx)
            }
            ctx.restoreGState()
        }
        try? rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent("portal-cabin.png"))
    }

    private static func runPreviewDesktop(outputPath: String) {
        let size = CGSize(width: 432, height: 128)
        let frame = CGRect(origin: .zero, size: size)
        let world = PetWorld()
        world.updateScreens([frame])
        world.nestPos = CGPoint(x: size.width - world.nestW - 56, y: 26)

        let now = Date()
        let agent = Pet(def: Catalog.all.first { $0.id == "codex" }!)
        agent.stats = AgentStats(sessions: 25, tokens: 8_000_000, lastActive: now)
        agent.level = 8
        agent.x = 70
        agent.y = 26
        agent.state = .idle

        let weather = AppUsageRecord(bundleID: "com.apple.weather", appName: "天气", category: .utility)
        let appPet = Pet(def: AgentDef.fromAppRecord(weather))
        appPet.stats = AgentStats(lastActive: now, activeSeconds: 3600, recent24hSeconds: 1500)
        appPet.level = 7
        appPet.x = 190
        appPet.y = 26
        appPet.state = .idle
        world.pets = [agent, appPet]

        let v = ScreenOverlayView(frame: frame, world: world, screenOrigin: .zero)
        let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
        let bg = NSImage(size: v.bounds.size, flipped: false) { r in hex("161922").setFill(); r.fill(); return true }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        bg.draw(in: v.bounds)
        NSGraphicsContext.restoreGraphicsState()
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: outputPath))
    }

    private static func runPreviewNestMenu(outputDirPath: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let size = CGSize(width: 560, height: 360)
        let frame = CGRect(origin: .zero, size: size)
        let world = PetWorld()
        world.updateScreens([frame])
        world.nestPos = CGPoint(x: size.width - world.nestW - 38, y: 12)
        world.radialMenuNest = true
        world.radialProgress = 1

        let view = ScreenOverlayView(frame: frame, world: world, screenOrigin: .zero)
        let outputDirectory = URL(fileURLWithPath: outputDirPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        func savePreview(named name: String) {
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(size.width),
                pixelsHigh: Int(size.height),
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )!
            NSGraphicsContext.saveGraphicsState()
            let context = NSGraphicsContext(bitmapImageRep: rep)!
            NSGraphicsContext.current = context
            hex("161922").setFill()
            NSBezierPath(rect: CGRect(origin: .zero, size: size)).fill()
            view.draw(view.bounds)
            NSGraphicsContext.restoreGraphicsState()
            try? rep.representation(using: .png, properties: [:])?.write(to: outputDirectory.appendingPathComponent(name))
        }

        savePreview(named: "cabin-radial-menu.png")
        if let button = world.nestRadialButtons().first(where: { $0.action == .letAllOut }) {
            world.updateHover(globalMouse: button.center)
            savePreview(named: "cabin-radial-menu-hover.png")
        }
        world.performNestRadialAction(.toyBox)
        world.radialProgress = 1
        savePreview(named: "cabin-radial-toybox.png")

        world.performNestRadialAction(.laserPointer)
        world.updateHover(globalMouse: CGPoint(x: 240, y: 170))
        world.tick(1.0 / 25)
        savePreview(named: "cabin-laser-exit.png")
    }

    private static func runPreviewGenes(outputPath: String) {
        let outURL = URL(fileURLWithPath: outputPath)
        let samples: [(bundleID: String, name: String, category: AppCategory, shiny: Bool)] = [
            ("com.google.Chrome", "Chrome", .browser, false),
            ("com.tencent.xinWeChat", "微信", .social, false),
            ("com.figma.Desktop", "Figma", .design, false),
            ("com.microsoft.VSCode", "VS Code", .coding, false),
            ("notion.id", "Notion", .productivity, false),
            ("com.spotify.client", "Spotify", .media, false),
            ("com.apple.finder", "Finder", .utility, false),
            ("company.thebrowser.Browser", "Arc ★", .browser, true),
        ]
        let cols = 4, rowsCount = 2
        let cellW: CGFloat = 216, cellH: CGFloat = 204
        let stripH: CGFloat = 152
        let W = CGFloat(cols) * cellW + 40
        let H = CGFloat(rowsCount) * cellH + stripH + 74
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        if let gctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = gctx
            let ctx = gctx.cgContext
            ctx.setFillColor(hex("F6EFE2").cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 15, weight: .bold),
                .foregroundColor: hex("3D2B1F"),
            ]
            ("PawHerd 通用软件宠物渲染预览（梨形团子底座 + 模块化配饰与独立徽章）" as NSString)
                .draw(at: CGPoint(x: 24, y: H - 34), withAttributes: titleAttrs)

            let nameAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .bold),
                .foregroundColor: hex("3D2B1F"),
            ]
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10.5, weight: .medium),
                .foregroundColor: hex("7A5F4D"),
            ]

            var builtPets: [(name: String, pet: Pet)] = []
            for (idx, item) in samples.enumerated() {
                let col = idx % cols
                let row = idx / cols
                let cardX = 20 + CGFloat(col) * cellW + 8
                let cardY = H - 48 - CGFloat(row + 1) * cellH + 8
                let cardRect = CGRect(x: cardX, y: cardY, width: cellW - 16, height: cellH - 16)

                ctx.setFillColor(hex("FFFDF7").cgColor)
                ctx.fill(cardRect)
                ctx.setStrokeColor(hex("5C4033").cgColor)
                ctx.setLineWidth(2)
                ctx.stroke(cardRect)

                let rec = AppUsageRecord(bundleID: item.bundleID, appName: item.name, category: item.category)
                let def = AgentDef.fromAppRecord(rec, isShinyOverride: item.shiny)
                let pet = Pet(def: def)
                builtPets.append((item.name, pet))

                let px: CGFloat = 2.6
                let variant = pet.def.sprite.normal
                let sw = CGFloat(variant.width) * px
                let sh = CGFloat(variant.height) * px
                let hasBadge = (def.gene?.badge ?? .none) != .none
                let ox = (cardRect.midX - sw / 2 - (hasBadge ? 18 : 0)).rounded()
                let oy = (cardRect.minY + 46 + (cardRect.height - 56 - sh) / 2).rounded()

                ctx.setFillColor(hex("E6DCCB").cgColor)
                ctx.fillEllipse(in: CGRect(x: ox + sw * 0.14, y: oy - 6, width: sw * 0.72, height: 12))

                ctx.saveGState()
                ctx.setShouldAntialias(false)
                ScreenOverlayView.drawGrid(
                    variant.rows(),
                    palette: pet.def.sprite.palette,
                    x: ox, y: oy, px: px,
                    stickerOutline: false,
                    outlineColor: .white,
                    connectOutlineCorners: false,
                    pixelBleed: 0.1,
                    ctx: ctx
                )
                if let badge = def.gene?.badge, let art = badge.artwork {
                    let bh = CGFloat(art.rows.count) * px
                    let bx = (ox + sw - 2.0 * px).rounded()
                    let by = (oy + sh - bh + 1.0 * px).rounded()
                    ScreenOverlayView.drawGrid(
                        art.rows,
                        palette: art.palette,
                        x: bx, y: by, px: px,
                        stickerOutline: false,
                        outlineColor: .white,
                        connectOutlineCorners: false,
                        pixelBleed: 0.1,
                        ctx: ctx
                    )
                }
                ctx.restoreGState()

                let label = "\(item.name)" as NSString
                let labelSize = label.size(withAttributes: nameAttrs)
                label.draw(at: CGPoint(x: cardRect.midX - labelSize.width / 2, y: cardRect.minY + 24), withAttributes: nameAttrs)

                let sub = "\(pet.personality.archetype.displayName)" as NSString
                let subSize = sub.size(withAttributes: subAttrs)
                sub.draw(at: CGPoint(x: cardRect.midX - subSize.width / 2, y: cardRect.minY + 8), withAttributes: subAttrs)
            }

            let stripRect = CGRect(x: 28, y: 18, width: W - 56, height: stripH - 12)
            ctx.setFillColor(hex("1B202C").cgColor)
            ctx.fill(stripRect)
            ctx.setStrokeColor(hex("5C4033").cgColor)
            ctx.setLineWidth(2)
            ctx.stroke(stripRect)

            let stripTitleAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: hex("D9E1EC"),
            ]
            ("桌面 1:1 真实尺寸（px = 1.55）· Coding Agent 与通用软件宠物同屏画风对比" as NSString)
                .draw(at: CGPoint(x: stripRect.minX + 12, y: stripRect.maxY - 22), withAttributes: stripTitleAttrs)

            let stripLabelAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 9.5, weight: .medium),
                .foregroundColor: hex("C8D3E3"),
            ]

            let origItems: [(String, Sprite)] = [
                ("Claude", Sprites.claude),
                ("WorkBuddy", Sprites.workbuddy),
                ("Codex", Sprites.codex),
                ("Antigravity", Sprites.antigravity),
            ]
            let newIndices = [0, 2, 3, 5]
            let slotCount = 8
            let slotSpan = (stripRect.width - 24) / CGFloat(slotCount)
            let dpx: CGFloat = 1.55
            let floorY = stripRect.minY + 26

            for sIdx in 0..<slotCount {
                let slotMidX = stripRect.minX + 12 + slotSpan * (CGFloat(sIdx) + 0.5)
                let label: String
                let sprite: Sprite
                let badge: BadgeGene?
                if sIdx < 4 {
                    label = origItems[sIdx].0
                    sprite = origItems[sIdx].1
                    badge = nil
                } else {
                    let bp = builtPets[newIndices[sIdx - 4]]
                    label = bp.name
                    sprite = bp.pet.def.sprite
                    badge = bp.pet.def.gene?.badge
                }
                let v = sprite.normal
                let sw = CGFloat(v.width) * dpx
                let sh = CGFloat(v.height) * dpx
                let ox = (slotMidX - sw / 2 - (badge != nil ? 6 : 0)).rounded()
                let oy = floorY.rounded()
                ctx.saveGState()
                ctx.setShouldAntialias(false)
                ScreenOverlayView.drawGrid(
                    v.rows(),
                    palette: sprite.palette,
                    x: ox, y: oy, px: dpx,
                    stickerOutline: false,
                    outlineColor: .white,
                    connectOutlineCorners: false,
                    pixelBleed: 0.05,
                    ctx: ctx
                )
                if let badge, let art = badge.artwork {
                    let bh = CGFloat(art.rows.count) * dpx
                    let bx = (ox + sw - 2.0 * dpx).rounded()
                    let by = (oy + sh - bh + 1.5 * dpx).rounded()
                    ScreenOverlayView.drawGrid(
                        art.rows,
                        palette: art.palette,
                        x: bx, y: by, px: dpx,
                        stickerOutline: false,
                        outlineColor: .white,
                        connectOutlineCorners: false,
                        pixelBleed: 0.05,
                        ctx: ctx
                    )
                }
                ctx.restoreGState()
                let lbl = label as NSString
                let ls = lbl.size(withAttributes: stripLabelAttrs)
                lbl.draw(at: CGPoint(x: slotMidX - ls.width / 2, y: stripRect.minY + 6), withAttributes: stripLabelAttrs)
            }

            let divX = stripRect.midX
            ctx.setStrokeColor(hex("475569").cgColor)
            ctx.setLineWidth(1)
            ctx.move(to: CGPoint(x: divX, y: stripRect.minY + 10))
            ctx.addLine(to: CGPoint(x: divX, y: stripRect.maxY - 28))
            ctx.strokePath()
        }
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: outURL)
    }

    private static func runPreviewMotion(outputDirPath: String) {
        let dir = URL(fileURLWithPath: outputDirPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let synthDef = AgentDef.fromAppRecord(AppUsageRecord(bundleID: "notion.id", appName: "Notion", category: .productivity))
        let rowsMeta: [(String, Sprite)] = [
            ("Claude", Sprites.claude),
            ("Codex", Sprites.codex),
            ("Antigravity", Sprites.antigravity),
            ("Cursor", Sprites.cursor),
            ("CodeBuddy", Sprites.codebuddy),
            ("WorkBuddy", Sprites.workbuddy),
            ("Trae", Sprites.trae),
            ("Notion(合成)", synthDef.sprite),
            ("微信", CustomAppSprites.wechatSprite),
            ("微信开发工具", CustomAppSprites.wechatDevToolsSprite),
            ("企业微信", CustomAppSprites.wecomSprite),
            ("备忘录", CustomAppSprites.notesSprite),
            ("照片", CustomAppSprites.photosSprite),
            ("股市", CustomAppSprites.stocksSprite),
            ("日历", CustomAppSprites.calendarSprite),
            ("天气", CustomAppSprites.weatherSprite),
            ("时钟", CustomAppSprites.clockSprite),
            ("提醒事项", CustomAppSprites.remindersSprite),
            ("Gemini", CustomAppSprites.geminiSprite),
            ("飞书", CustomAppSprites.feishuSprite),
            ("DeepSeek", CustomAppSprites.deepseekSprite),
            ("Chrome", CustomAppSprites.chromeSprite),
            ("Obsidian", CustomAppSprites.obsidianSprite),
            ("Safari", CustomAppSprites.safariSprite),
            ("终端", CustomAppSprites.terminalSprite),
            ("音乐", CustomAppSprites.appleMusicSprite),
            ("QQ音乐", CustomAppSprites.qqMusicSprite),
            ("访达", CustomAppSprites.finderSprite),
            ("邮件", CustomAppSprites.mailSprite),
            ("密码", CustomAppSprites.passwordsSprite),
            ("Figma", CustomAppSprites.figmaSprite),
            ("Numbers", CustomAppSprites.numbersSprite),
            ("Pages", CustomAppSprites.pagesSprite),
            ("计算器", CustomAppSprites.calculatorSprite),
            ("地图", CustomAppSprites.mapsSprite),
            ("腾讯会议", CustomAppSprites.tencentMeetingSprite),
            ("腾讯文档", CustomAppSprites.tencentDocsSprite),
        ]
        let colsMeta: [(String, (SpriteVariant) -> [String])] = [
            ("Standing", { $0.rows() }),
            ("Walk f1", { $0.rows(surface: .floor, facing: 1, frame: 1) }),
            ("Climb R f1", { $0.rows(surface: .rightWall, facing: 1, frame: 1) }),
            ("Hang f0", { $0.rows(surface: .ceiling, facing: 1, frame: 0) }),
            ("Hang f1", { $0.rows(surface: .ceiling, facing: 1, frame: 1) }),
            ("Hang f2", { $0.rows(surface: .ceiling, facing: 1, frame: 2) }),
            ("Hang f3", { $0.rows(surface: .ceiling, facing: 1, frame: 3) }),
            ("Held f1", { $0.heldRows(near: .floor, frame: 1) }),
        ]

        drawMotionSheet(rowsMeta, colsMeta, title: "Motion Pose QA Sheet (Standing / Walk / Climb / Hang / Held)",
                        output: dir.appendingPathComponent("motion-qa.png"))
        for surface in [BorderSurface.leftWall, .rightWall] {
            for facing: CGFloat in [1, -1] {
                let direction = facing > 0 ? "up" : "down"
                let side = surface == .leftWall ? "left" : "right"
                let columns: [(String, (SpriteVariant) -> [String])] =
                    (0..<SpriteMotionArtwork.frameCount(on: surface)).map { frame in
                        ("Frame \(frame + 1)", { $0.rows(surface: surface, facing: facing, frame: frame) })
                    }
                drawMotionSheet(rowsMeta, columns, title: "Climb \(direction) / \(side) wall",
                                output: dir.appendingPathComponent("climb-\(side)-\(direction).png"), wall: surface)
            }
        }
    }

    private static func drawMotionSheet(_ rowsMeta: [(String, Sprite)],
                                        _ colsMeta: [(String, (SpriteVariant) -> [String])],
                                        title: String, output outURL: URL, wall: BorderSurface? = nil) {
        let labelColW: CGFloat = 112
        let cellW: CGFloat = 122
        let cellH: CGFloat = 120
        let headerH: CGFloat = 44
        let W = labelColW + CGFloat(colsMeta.count) * cellW + 24
        let H = headerH + CGFloat(rowsMeta.count) * cellH + 24

        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        if let gctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = gctx
            let ctx = gctx.cgContext
            ctx.setFillColor(hex("D8D4CC").cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 13, weight: .bold),
                .foregroundColor: hex("2C2620"),
            ]
            let colAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: hex("3E372F"),
            ]
            (title as NSString)
                .draw(at: CGPoint(x: 18, y: H - 24), withAttributes: titleAttrs)

            for (cIdx, col) in colsMeta.enumerated() {
                let cx = labelColW + CGFloat(cIdx) * cellW + cellW / 2
                let s = col.0 as NSString
                let sz = s.size(withAttributes: colAttrs)
                s.draw(at: CGPoint(x: cx - sz.width / 2, y: H - headerH + 6), withAttributes: colAttrs)
            }

            let basePixel: CGFloat = 1.85
            for (rIdx, (name, sprite)) in rowsMeta.enumerated() {
                let rowTop = H - headerH - CGFloat(rIdx) * cellH
                let rowBot = rowTop - cellH
                let label = name as NSString
                let lsz = label.size(withAttributes: titleAttrs)
                label.draw(at: CGPoint(x: 16, y: rowBot + (cellH - lsz.height) / 2), withAttributes: titleAttrs)

                let v = sprite.normal
                let px = basePixel / sprite.pixelDensity
                for (cIdx, (colTitle, poseFn)) in colsMeta.enumerated() {
                    let cardRect = CGRect(
                        x: labelColW + CGFloat(cIdx) * cellW + 5,
                        y: rowBot + 5,
                        width: cellW - 10,
                        height: cellH - 10
                    )
                    ctx.setFillColor(hex("CFCAC0").cgColor)
                    ctx.fill(cardRect)
                    ctx.setStrokeColor(hex("B6B0A4").cgColor)
                    ctx.setLineWidth(1)
                    ctx.stroke(cardRect)

                    let rows = poseFn(v)
                    let sw = CGFloat(v.width) * px
                    let sh = CGFloat(v.height) * px
                    let ox = (cardRect.midX - sw / 2).rounded()
                    let oy = (cardRect.midY - sh / 2 - (colTitle.hasPrefix("Hang") ? 6 : 0)).rounded()
                    if let wall {
                        let x = wall == .leftWall ? ox - 2 : (ox + sw).rounded()
                        ctx.setFillColor(hex("586574").cgColor)
                        ctx.fill(CGRect(x: x, y: cardRect.minY, width: 2, height: cardRect.height))
                    }
                    if colTitle.hasPrefix("Hang") {
                        let gripLineY = oy + sh - CGFloat(v.ceilingGripRow) * px
                        ctx.setStrokeColor(hex("D9534F").withAlphaComponent(0.6).cgColor)
                        ctx.setLineWidth(1)
                        ctx.move(to: CGPoint(x: cardRect.minX + 6, y: gripLineY))
                        ctx.addLine(to: CGPoint(x: cardRect.maxX - 6, y: gripLineY))
                        ctx.strokePath()
                    }
                    ctx.saveGState()
                    ctx.setShouldAntialias(false)
                    ScreenOverlayView.drawGrid(
                        rows,
                        palette: sprite.palette,
                        x: ox, y: oy, px: px,
                        stickerOutline: false,
                        outlineColor: .white,
                        connectOutlineCorners: false,
                        pixelBleed: 0.05,
                        ctx: ctx
                    )
                    ctx.restoreGState()
                }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: outURL)
    }

    private static func runPreviewAtmosphere(outputPath: String) {
        let outURL = URL(fileURLWithPath: outputPath)
        try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        let totalW: CGFloat = 1120
        let totalH: CGFloat = 1360
        let pad: CGFloat = 16
        let cols = 2
        let rows = 4
        let cellW = (totalW - pad * CGFloat(cols + 1)) / CGFloat(cols)
        let cellH = (totalH - pad * CGFloat(rows + 1)) / CGFloat(rows)

        struct PanelSpec {
            let title: String
            let weather: ResolvedWeather
            let isNight: Bool
            let coversWindows: Bool
            let snowProgress: CGFloat
            let rainProgress: CGFloat
            let windProgress: CGFloat
            let stageManagerDemo: Bool
            let bgHex: String
            let winBgHex: String
            let winTitleHex: String
            let labelHex: String
        }

        let panelsMeta: [PanelSpec] = [
            PanelSpec(title: "晴天 · 天气切换后保留积累", weather: .sunny, isNight: true, coversWindows: false, snowProgress: 0.52, rainProgress: 0.72, windProgress: 0.60, stageManagerDemo: false, bgHex: "141926", winBgHex: "1F2638", winTitleHex: "CBD5E1", labelHex: "F8FAFC"),
            PanelSpec(title: "下雨 · 初期积水 (20%) · 避让窗口", weather: .rain, isNight: true, coversWindows: false, snowProgress: 0, rainProgress: 0.20, windProgress: 0, stageManagerDemo: false, bgHex: "162032", winBgHex: "222D42", winTitleHex: "CBD5E1", labelHex: "F8FAFC"),
            PanelSpec(title: "下雨 · 充分积水 · 窗顶+房屋层", weather: .rain, isNight: true, coversWindows: false, snowProgress: 0, rainProgress: 1.0, windProgress: 0, stageManagerDemo: false, bgHex: "162032", winBgHex: "222D42", winTitleHex: "CBD5E1", labelHex: "F8FAFC"),
            PanelSpec(title: "刮风 · 初期落叶 (20%) · 避让窗口", weather: .wind, isNight: false, coversWindows: false, snowProgress: 0, rainProgress: 0, windProgress: 0.20, stageManagerDemo: false, bgHex: "E7EFF6", winBgHex: "FFFFFF", winTitleHex: "334155", labelHex: "1E293B"),
            PanelSpec(title: "刮风 · 叶堆形成 · 台前调度斜窗", weather: .wind, isNight: false, coversWindows: false, snowProgress: 0, rainProgress: 0, windProgress: 1.0, stageManagerDemo: true, bgHex: "E7EFF6", winBgHex: "FFFFFF", winTitleHex: "334155", labelHex: "1E293B"),
            PanelSpec(title: "下雪 · 初期薄积雪 (16%) · 避让窗口", weather: .snow, isNight: false, coversWindows: false, snowProgress: 0.16, rainProgress: 0, windProgress: 0, stageManagerDemo: false, bgHex: "4B607F", winBgHex: "F8FAFC", winTitleHex: "334155", labelHex: "F8FAFC"),
            PanelSpec(title: "下雪 · 台前调度斜窗口 + 渐进堆积 (65%)", weather: .snow, isNight: true, coversWindows: false, snowProgress: 0.65, rainProgress: 0, windProgress: 0, stageManagerDemo: true, bgHex: "122624", winBgHex: "E2E8F0", winTitleHex: "334155", labelHex: "F8FAFC"),
            PanelSpec(title: "下雪 · 大堆积随机起伏 (100%) · 避让窗口", weather: .snow, isNight: true, coversWindows: false, snowProgress: 1.0, rainProgress: 0, windProgress: 0, stageManagerDemo: false, bgHex: "121826", winBgHex: "1E2638", winTitleHex: "CBD5E1", labelHex: "F8FAFC"),
        ]

        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(totalW), pixelsHigh: Int(totalH),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!

        NSGraphicsContext.saveGraphicsState()
        if let gctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = gctx
            let ctx = gctx.cgContext
            ctx.setFillColor(hex("0F172A").cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: totalW, height: totalH))

            for (idx, meta) in panelsMeta.enumerated() {
                let col = idx % cols
                let row = idx / cols
                let cx = pad + CGFloat(col) * (cellW + pad)
                let cy = totalH - pad - CGFloat(row + 1) * (cellH + pad) + pad
                let panelRect = CGRect(x: cx, y: cy, width: cellW, height: cellH)

                let screen = CGRect(x: 0, y: 0, width: cellW, height: cellH)
                let frames: PetWorld.WindowFrames
                let stageIDs: Set<Int>
                if meta.stageManagerDemo {
                    frames = [
                        (id: 101, rect: CGRect(x: 12, y: 212, width: 112, height: 74)),
                        (id: 102, rect: CGRect(x: 12, y: 124, width: 112, height: 70)),
                        (id: 103, rect: CGRect(x: 12, y: 36, width: 112, height: 74)),
                        (id: 104, rect: CGRect(x: 162, y: 46, width: 286, height: 174)),
                    ]
                    stageIDs = [101, 102, 103]
                } else {
                    frames = [(id: 1, rect: CGRect(x: 24, y: 42, width: 416, height: 156))]
                    stageIDs = []
                }

                let world = PetWorld { frames }
                world.updateScreens([screen])
                world.acceptWindowFrames(frames, stageManagerIDs: stageIDs)
                world.t = 44.32
                world.snowAccumulationProgress = meta.snowProgress
                world.rainAccumulationProgress = meta.rainProgress
                world.windAccumulationProgress = meta.windProgress
                world.cabinEnv = PetWorld.CabinEnvironment(
                    weather: meta.weather,
                    isNight: meta.isNight,
                    intensity: 1.0,
                    desktopAtmosphereEnabled: true,
                    coversWindows: meta.coversWindows,
                    snowProgress: meta.snowProgress,
                    rainProgress: meta.rainProgress,
                    windProgress: meta.windProgress
                )
                world.nestPos = CGPoint(x: cellW - world.nestW - 22, y: 4)

                let mainWin = frames.last!.rect
                let p1 = Pet(def: Catalog.all.first { $0.id == "claude" } ?? Catalog.all[0])
                p1.level = 5
                p1.x = mainWin.minX + 86
                p1.y = mainWin.maxY
                p1.state = .idle
                world.pets.append(p1)

                let p2 = Pet(def: Catalog.all.first { $0.id == "codex" } ?? Catalog.all[1])
                p2.level = 6
                p2.x = cellW - world.nestW - 96
                p2.y = 4
                p2.facing = -1
                p2.state = .walk
                world.pets.append(p2)
                if meta.weather == .snow, meta.snowProgress >= 0.5 {
                    p2.particles.append(Particle(
                        x: (p1.cx + p2.cx) / 2,
                        y: (p1.cy + p2.cy) / 2 + 26,
                        vx: 0,
                        vy: 0,
                        life: 1,
                        kind: .snowball
                    ))
                }

                let view = ScreenOverlayView(frame: screen, world: world, screenOrigin: .zero)
                let subRep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: subRep)
                if let subCtx = NSGraphicsContext.current?.cgContext {
                    subCtx.setFillColor(hex(meta.bgHex).cgColor)
                    subCtx.fill(screen)

                    for (wid, wRect) in frames {
                        if let tilt = world.windows[wid]?.stageManagerTilt {
                            let quad = CGMutablePath()
                            quad.move(to: CGPoint(x: wRect.minX, y: tilt.leftBottomY))
                            quad.addLine(to: CGPoint(x: wRect.maxX, y: tilt.rightBottomY))
                            quad.addLine(to: CGPoint(x: wRect.maxX, y: tilt.rightTopY))
                            quad.addLine(to: CGPoint(x: wRect.minX, y: tilt.leftTopY))
                            quad.closeSubpath()
                            subCtx.addPath(quad)
                            subCtx.setFillColor(hex(meta.winBgHex).cgColor)
                            subCtx.fillPath()
                            subCtx.addPath(quad)
                            subCtx.setStrokeColor(hex("475569").cgColor)
                            subCtx.setLineWidth(1.5)
                            subCtx.strokePath()
                        } else {
                            let winPath = CGPath(roundedRect: wRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
                            subCtx.addPath(winPath)
                            subCtx.setFillColor(hex(meta.winBgHex).cgColor)
                            subCtx.fillPath()
                            subCtx.addPath(winPath)
                            subCtx.setStrokeColor(hex(meta.isNight ? "334155" : "CBD5E1").cgColor)
                            subCtx.setLineWidth(1.5)
                            subCtx.strokePath()

                            for (ti, dotHex) in ["FF5F56", "FFBD2E", "27C93F"].enumerated() {
                                subCtx.setFillColor(hex(dotHex).cgColor)
                                subCtx.fillEllipse(in: CGRect(x: wRect.minX + 12 + CGFloat(ti) * 16, y: wRect.maxY - 18, width: 8, height: 8))
                            }
                            let winTitle = "Workspace.swift" as NSString
                            winTitle.draw(
                                at: CGPoint(x: wRect.minX + 68, y: wRect.maxY - 20),
                                withAttributes: [
                                    .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .medium),
                                    .foregroundColor: hex(meta.winTitleHex),
                                ]
                            )
                        }
                    }
                }
                NSGraphicsContext.restoreGraphicsState()

                view.cacheDisplay(in: view.bounds, to: subRep)

                NSGraphicsContext.current = gctx
                ctx.saveGState()
                ctx.clip(to: panelRect)
                subRep.draw(in: panelRect)
                ctx.restoreGState()

                ctx.setStrokeColor(hex("334155").cgColor)
                ctx.setLineWidth(2)
                ctx.stroke(panelRect)

                let labelAttr: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 12, weight: .bold),
                    .foregroundColor: hex(meta.labelHex),
                ]
                let titleStr = meta.title as NSString
                let tsz = titleStr.size(withAttributes: labelAttr)
                let pillRect = CGRect(x: panelRect.minX + 12, y: panelRect.maxY - tsz.height - 16, width: tsz.width + 16, height: tsz.height + 8)
                ctx.setFillColor(hex(meta.isNight ? "0F172A" : (meta.weather == .snow ? "1E293B" : "FFFFFF")).withAlphaComponent(0.82).cgColor)
                ctx.fill(pillRect)
                titleStr.draw(at: CGPoint(x: pillRect.minX + 8, y: pillRect.minY + 4), withAttributes: labelAttr)
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: outURL)
    }

    private static func runPreviewSnowball(outputPath: String) {
        let outURL = URL(fileURLWithPath: outputPath)
        try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        let totalW: CGFloat = 720
        let totalH: CGFloat = 216
        let panelW: CGFloat = 220
        let panelH: CGFloat = 184
        let gap: CGFloat = 12
        let left: CGFloat = 18
        let bottom: CGFloat = 16
        let screen = CGRect(x: 0, y: 0, width: panelW, height: panelH)
        let previewDef = Catalog.all.first { $0.id == "claude" } ?? Catalog.all[0]

        func makeWorld(petX: CGFloat) -> (PetWorld, Pet) {
            let world = PetWorld { [] }
            world.updateScreens([screen])
            world.nestPos = CGPoint(x: -500, y: -500)
            world.cabinEnv = PetWorld.CabinEnvironment(weather: .snow, desktopAtmosphereEnabled: true)

            let pet = Pet(def: previewDef)
            pet.stats = AgentStats(sessions: 1, tokens: 1, lastActive: Date())
            pet.level = 5
            pet.x = petX
            pet.y = 55
            pet.facing = 1
            pet.state = .idle
            world.pets = [pet]
            return (world, pet)
        }

        let charge = makeWorld(petX: 62)
        let chargePet = charge.1
        chargePet.petSquish = 0.065
        chargePet.weather.snowballChargeTimer = 0.08
        let chargeCenter = charge.0.snowballOrigin(for: chargePet)
        chargePet.particles = [
            Particle(
                x: chargeCenter.x - 11, y: chargeCenter.y - 3, vx: 15, vy: 6,
                life: 0.8, kind: .snowflake, maxLife: 0.8,
                renderCenterOffset: CGPoint(x: 4.25, y: 4.25)
            ),
            Particle(
                x: chargeCenter.x + 9, y: chargeCenter.y + 8, vx: -10, vy: -12,
                life: 0.8, kind: .snowflake, maxLife: 0.8,
                renderCenterOffset: CGPoint(x: 4.25, y: 4.25)
            ),
            Particle(
                x: chargeCenter.x + 10, y: chargeCenter.y - 7, vx: -12, vy: 9,
                life: 0.8, kind: .snowflake, maxLife: 0.8,
                renderCenterOffset: CGPoint(x: 4.25, y: 4.25)
            ),
            Particle(
                x: chargeCenter.x, y: chargeCenter.y, vx: 0, vy: 0,
                life: 0.8, kind: .snowballCharge, maxLife: 0.8,
                renderCenterOffset: CGPoint(x: 7, y: 7)
            ),
        ]

        let flight = makeWorld(petX: 34)
        let flightPet = flight.1
        flightPet.weather.snowballLaunchTimer = 0.11
        flightPet.particles = [
            Particle(
                x: 174, y: 92, vx: 0, vy: 0, life: 0.8,
                kind: .snowball, maxLife: 0.8, renderCenterOffset: CGPoint(x: 7, y: 7)
            ),
            Particle(
                x: 157, y: 87, vx: 0, vy: 0, life: 0.72,
                kind: .snowTrail, maxLife: 0.72, renderCenterOffset: CGPoint(x: 2.1, y: 2.1)
            ),
            Particle(
                x: 142, y: 78, vx: 0, vy: 0, life: 0.60,
                kind: .snowTrail, maxLife: 0.60, renderCenterOffset: CGPoint(x: 2.1, y: 2.1)
            ),
            Particle(
                x: 127, y: 67, vx: 0, vy: 0, life: 0.48,
                kind: .snowTrail, maxLife: 0.48, renderCenterOffset: CGPoint(x: 2.1, y: 2.1)
            ),
        ]

        let impact = makeWorld(petX: 116)
        let targetPet = impact.1
        let impactPoint = CGPoint(x: targetPet.cx + targetPet.w * 0.38, y: targetPet.y + targetPet.h * 0.53)
        targetPet.petSquish = 0.14
        targetPet.weather.snowballHitSquish = 0.14
        targetPet.weather.snowballHitTimer = 0.24
        targetPet.particles.append(Particle(
            x: impactPoint.x, y: impactPoint.y, vx: 0, vy: 0, life: 0.42,
            kind: .snowImpact, maxLife: 0.42, renderCenterOffset: CGPoint(x: 12.15, y: 12.15)
        ))
        for idx in 0..<12 {
            let angle = CGFloat(idx) * 2 * .pi / 12
            let life = CGFloat(0.30 + Double(idx % 3) * 0.07)
            targetPet.particles.append(Particle(
                x: impactPoint.x + cos(angle) * 16,
                y: impactPoint.y + sin(angle) * 16,
                vx: cos(angle) * 54,
                vy: sin(angle) * 54 + 14,
                life: life,
                kind: .snowflake,
                maxLife: life,
                renderCenterOffset: CGPoint(x: 4.25, y: 4.25)
            ))
        }

        let panels: [(String, PetWorld)] = [
            ("蓄力 · 雪粒在身体侧边聚拢", charge.0),
            ("投掷 · 独立雪球沿抛物线飞行", flight.0),
            ("命中 · 冰蓝星芒与雪屑爆散", impact.0),
        ]
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(totalW), pixelsHigh: Int(totalH),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!

        NSGraphicsContext.saveGraphicsState()
        guard let gctx = NSGraphicsContext(bitmapImageRep: rep) else {
            NSGraphicsContext.restoreGraphicsState()
            return
        }
        NSGraphicsContext.current = gctx
        let ctx = gctx.cgContext
        ctx.setFillColor(hex("F7EFE1").cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: totalW, height: totalH))

        for (idx, panel) in panels.enumerated() {
            let panelRect = CGRect(
                x: left + CGFloat(idx) * (panelW + gap),
                y: bottom,
                width: panelW,
                height: panelH
            )
            let view = ScreenOverlayView(frame: screen, world: panel.1, screenOrigin: .zero)
            let subRep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!

            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: subRep)
            NSGraphicsContext.current?.cgContext.setFillColor(hex("FFFDF8").cgColor)
            NSGraphicsContext.current?.cgContext.fill(screen)
            NSGraphicsContext.restoreGraphicsState()
            view.cacheDisplay(in: view.bounds, to: subRep)

            NSGraphicsContext.current = gctx
            subRep.draw(in: panelRect)
            ctx.setStrokeColor(hex("D7CABB").cgColor)
            ctx.setLineWidth(1)
            ctx.stroke(panelRect)

            let title = panel.0 as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12, weight: .bold),
                .foregroundColor: hex("3D2B1F"),
            ]
            title.draw(at: CGPoint(x: panelRect.minX + 10, y: panelRect.maxY - 18), withAttributes: attrs)
        }

        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: outURL)
    }

    private static func runPreviewPinball(outputPath: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let outURL = URL(fileURLWithPath: outputPath)
        try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        let screen = CGRect(x: 0, y: 0, width: 820, height: 520)
        let mockWindows: PetWorld.WindowFrames = [
            (101, CGRect(x: 70, y: 240, width: 220, height: 150)),
            (102, CGRect(x: 520, y: 220, width: 230, height: 170)),
        ]
        let world = PetWorld(windowFrames: { mockWindows })
        world.updateScreens([screen])
        world.nestPos = CGPoint(x: screen.maxX - world.nestW - 24, y: screen.minY)
        world.acceptWindowFrames(mockWindows)

        let ids = ["claude", "codex", "gemini", "cursor"]
        world.pets = ids.enumerated().map { idx, id in
            let def = Catalog.all.first { $0.id == id } ?? Catalog.all[idx % Catalog.all.count]
            let p = Pet(def: def)
            p.level = 5
            p.state = .idle
            p.x = 200 + CGFloat(idx) * 80
            p.y = 0
            return p
        }

        world.startPetPinball(difficultyOverride: .tricky)
        world.pinballPhase = .playing
        world.pinballElapsed = 14.6
        world.pinballCombo = 9
        world.pinballMaxCombo = 9
        world.pinballPaddleX = 410
        world.pinballPaddleCompression = 0.65
        world.pinballPaddleClutchGlow = 0.40

        // Pose 3 airborne pets (hot-ball with trail, mid-squish, happy bounce) + 1 telegraph
        if world.pets.count >= 4 {
            let p0 = world.pets[0]
            p0.pinball.phase = .airborne
            p0.x = 340; p0.y = 330; p0.vx = 540; p0.vy = 210
            p0.pinball.isHotBall = true
            p0.pinball.scaleX = 1.18; p0.pinball.scaleY = 0.86
            p0.pinball.trail = [
                PetPinballTrailSample(center: CGPoint(x: p0.cx - 42, y: p0.cy - 18), scaleX: 1.15, scaleY: 0.88, age: 0.10),
                PetPinballTrailSample(center: CGPoint(x: p0.cx - 26, y: p0.cy - 11), scaleX: 1.16, scaleY: 0.87, age: 0.06),
                PetPinballTrailSample(center: CGPoint(x: p0.cx - 12, y: p0.cy - 5), scaleX: 1.18, scaleY: 0.86, age: 0.03),
            ]

            let p1 = world.pets[1]
            p1.pinball.phase = .airborne
            p1.x = 290; p1.y = 265; p1.vx = 280; p1.vy = -310
            p1.pinball.scaleX = 0.78; p1.pinball.scaleY = 1.24
            p1.pinball.dizzyTimer = 0.5
            p1.say(L10n.tr("暴击弹射!", en: "Corner crit!", ja: "コーナー会心!"), 1.0)

            let p2 = world.pets[2]
            p2.pinball.phase = .airborne
            p2.x = 402; p2.y = 66; p2.vx = -120; p2.vy = 410
            p2.pinball.scaleX = 1.24; p2.pinball.scaleY = 0.78
            p2.pinball.happyTimer = 0.5

            let p3 = world.pets[3]
            p3.pinball.phase = .telegraph
            p3.x = 40; p3.y = 360
            world.pinballTelegraph = PinballTelegraph(
                petID: p3.def.id,
                origin: CGPoint(x: p3.cx, y: p3.cy),
                launchVelocity: CGVector(dx: 280, dy: 280),
                remaining: 0.6,
                duration: 1.0,
                fromLeft: true
            )
        }

        world.pinballBumpers = [
            PinballBumper(id: "qa_cloud", kind: .cloud, center: CGPoint(x: 410, y: 260), radius: 26, hitTimer: 0.25, hitDuration: 0.50),
            PinballBumper(id: "qa_mush", kind: .mushroom, center: CGPoint(x: 365, y: 385), radius: 26, hitTimer: 0.20, hitDuration: 0.42),
            PinballBumper(id: "qa_star", kind: .star, center: CGPoint(x: 455, y: 385), radius: 24, hitTimer: 0.22, hitDuration: 0.45),
        ]
        world.pinballEdgeFlashes = [
            PinballEdgeFlash(start: CGPoint(x: 290, y: 240), end: CGPoint(x: 290, y: 300), isCornerCrit: true, life: 0.22, maxLife: 0.24),
            PinballEdgeFlash(start: CGPoint(x: 520, y: 330), end: CGPoint(x: 520, y: 390), isCornerCrit: false, life: 0.18, maxLife: 0.24),
        ]
        world.pinballRings = [
            PinballRingEffect(center: CGPoint(x: 410, y: 260), startRadius: 20, endRadius: 54, kind: .cloud, life: 0.22, maxLife: 0.42),
            PinballRingEffect(center: CGPoint(x: 455, y: 385), startRadius: 16, endRadius: 52, kind: .star, life: 0.20, maxLife: 0.36),
        ]
        world.pinballSparks = [
            PinballSpark(x: 295, y: 250, vx: 60, vy: 80, life: 0.28, maxLife: 0.34, style: .gold),
            PinballSpark(x: 285, y: 262, vx: -50, vy: 90, life: 0.24, maxLife: 0.34, style: .gold),
            PinballSpark(x: 412, y: 28, vx: 35, vy: 70, life: 0.26, maxLife: 0.34, style: .cyan),
        ]

        let view = ScreenOverlayView(frame: screen, world: world, screenOrigin: .zero)
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.setFillColor(hex("F4F1EA").cgColor)
            ctx.fill(screen)
            // Draw faint mock desktop windows for visual context
            for (_, r) in mockWindows {
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.72).cgColor)
                ctx.fill(r)
                ctx.setStrokeColor(hex("94A3B8").cgColor)
                ctx.setLineWidth(1.5)
                ctx.stroke(r)
            }
        }
        NSGraphicsContext.restoreGraphicsState()

        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: outURL)
    }
}
