import AppKit

extension PetWorld {

    // MARK: - Active Toy Dispatch & Lifecycle

    func stopActiveToy() {
        if isLaserActive { stopLaserPointer() }
        if isHideAndSeekActive { stopHideAndSeek() }
        if isPetPinballActive { stopPetPinball() }
        if isSlingshotDefenseActive { stopSlingshotDefense() }
    }

    func toggleHideAndSeek(difficultyOverride: HideAndSeekDifficulty? = nil) {
        if isHideAndSeekActive {
            stopHideAndSeek()
        } else {
            startHideAndSeek(difficultyOverride: difficultyOverride)
        }
    }

    func startHideAndSeek(difficultyOverride: HideAndSeekDifficulty? = nil) {
        if isLaserActive { stopLaserPointer() }
        if isPetPinballActive { stopPetPinball() }
        if isSlingshotDefenseActive { stopSlingshotDefense() }

        if activePets.isEmpty && !pets.isEmpty {
            let cap = maxDesktopPets ?? pets.count
            for p in pets.prefix(max(1, min(cap, pets.count))) {
                spawnOnDesktop(p, nearNest: false)
            }
        }
        guard !activePets.isEmpty else {
            showNestToast(L10n.tr(
                "先让几只伙伴出来溜达再玩捉迷藏吧~",
                en: "Send a few pets out to play Hide & Seek~",
                ja: "先にお出かけ中のペットを増やしてから遊ぼう~"
            ), duration: 2.6)
            return
        }

        activeToy = .hideAndSeek
        isMiniGameGuidePaused = false
        hoveredHideHudHelp = false
        pressedHideHudHelp = false
        hideSeekSessionID += 1
        hideSeekDifficulty = difficultyOverride ?? miniGameRecords?.hideAndSeek.nextAutoDifficulty ?? .standard
        hideSeekPhase = .hiding
        hideSeekTimer = 1.6
        hideSeekSeekElapsed = 0
        hideSeekClicks = 0
        hideSeekHits = 0
        hideSeekCombo = 0
        hideSeekMaxCombo = 0
        hideSeekLastCatchElapsed = -10
        hideSeekWindowFlushCatches = 0
        hideSeekDecoyRustleTimer = hideSeekDifficulty.decoyRustleInterval > 0 ? hideSeekDifficulty.decoyRustleInterval : 99
        hideSeekLastRecord = nil
        hideSeekNewBadges = []
        hoveredHideCoverID = nil
        hoveredHideSummaryCard = false
        hoveredHideSummaryAction = nil
        pressedHideSummaryAction = nil
        hoveredExitToyButton = false
        pressedExitToyButton = false
        nestExpanded = false
        if radialMenuOpen { closeRadialMenu() }

        triggerWindowSyncBurst(duration: 1.5)
        refreshWindowGeometry(for: activePets)

        let participants = activePets
        generateHideCovers(forCount: participants.count)
        assignHideSpots(to: participants)

        for p in participants {
            p.resetPetting()
            endWeatherPlay(p)
            p.reaction = (.surprised, t + 0.55)
            p.emit(.exclamation, count: 1)
            p.standingOn = nil
            p.windowGrip = nil
            p.edgeLeap = nil
            p.vx = 0
            p.vy = 0
            let startLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["藏好啦!", "不许偷看!", "快闭眼!", "找得到我算你赢~", "我闪!"]
                case .en: return ["Hidden!", "No peeking!", "Close your eyes!", "Catch me if you can~", "Poof!"]
                case .ja: return ["隠れたよ!", "見ちゃダメ!", "目をつぶって!", "見つけられるかな~", "しゅっ!"]
                }
            }()
            p.say(pickRandom(startLines), 1.5)
        }

        SoundEffectsManager.shared.play(.hideSeekStart)
        recordEvent(.hideAndSeekStarted(difficulty: hideSeekDifficulty.rawValue))
        recordEvent(.toyStarted("hideAndSeek"))
        onActiveToyChanged?()
        maybeAutoShowMiniGameGuide(for: .hideAndSeek)
    }

    func stopHideAndSeek() {
        guard isHideAndSeekActive else { return }
        activeToy = nil
        isMiniGameGuidePaused = false
        hideSeekPhase = .idle
        hideSeekTimer = 0
        hideSeekSeekElapsed = 0
        hideSeekCovers.removeAll(keepingCapacity: true)
        hideSeekLastRecord = nil
        hideSeekNewBadges.removeAll(keepingCapacity: true)
        hoveredHideCoverID = nil
        hoveredHideHudHelp = false
        pressedHideHudHelp = false
        hoveredHideSummaryCard = false
        hoveredHideSummaryAction = nil
        pressedHideSummaryAction = nil
        hoveredExitToyButton = false
        pressedExitToyButton = false

        for p in pets {
            let wasParticipating = p.hideSeek.phase != .none && !p.inNest
            p.hideSeek.reset()
            if wasParticipating {
                let s = screenContaining(CGPoint(x: p.cx, y: p.cy))
                p.windowGrip = nil
                p.edgeLeap = nil
                p.surface = .floor
                p.x = min(max(s.minX + 4, p.x), s.maxX - p.w - 4)
                if p.y <= s.minY + 4 {
                    p.y = s.minY
                    p.state = .idle
                    p.activity = .idle
                    p.stateTimer = .random(in: 0.6...1.4)
                } else {
                    startFall(p)
                }
            }
        }

        recordEvent(.toyEnded("hideAndSeek"))
        onActiveToyChanged?()
    }

    // MARK: - Update Loop

    func updateHideAndSeek(dt: Double, active: [Pet]) {
        guard isHideAndSeekActive else { return }

        for i in hideSeekCovers.indices {
            if hideSeekCovers[i].rustleTimer > 0 {
                hideSeekCovers[i].rustleTimer = max(0, hideSeekCovers[i].rustleTimer - dt)
            }
            if hideSeekCovers[i].emptyTagTimer > 0 {
                hideSeekCovers[i].emptyTagTimer = max(0, hideSeekCovers[i].emptyTagTimer - dt)
            }
        }

        let participants = active.filter {
            $0.hideSeek.sessionID == hideSeekSessionID && $0.hideSeek.phase != .none
        }

        switch hideSeekPhase {
        case .idle:
            return

        case .hiding:
            hideSeekTimer = max(0, hideSeekTimer - dt)
            // After a 0.28s "close your eyes!" beat, conceal all pets silently (zero running-path spoiler).
            if hideSeekTimer <= 1.32 {
                for p in participants where !p.hideSeek.isConcealed {
                    p.hideSeek.isConcealed = true
                    p.bubble = nil
                    p.particles.removeAll(keepingCapacity: true)
                    p.x = p.hideSeek.targetPos.x
                    p.y = p.hideSeek.targetPos.y
                    enterHiddenPose(for: p)
                }
                if Double.random(in: 0..<1) < dt * 3.5, let randomCover = hideSeekCovers.indices.randomElement() {
                    hideSeekCovers[randomCover].rustleTimer = 0.25
                }
            }
            if hideSeekTimer <= 0 {
                for p in participants {
                    if !p.hideSeek.isConcealed {
                        p.x = p.hideSeek.targetPos.x
                        p.y = p.hideSeek.targetPos.y
                        enterHiddenPose(for: p)
                    }
                    p.hideSeek.isConcealed = false
                    p.hideSeek.stealthTeleportTimer = 0
                    p.hideSeek.hiddenAtSeconds = 0
                }
                hideSeekPhase = .seeking
                hideSeekTimer = 20.0
                hideSeekSeekElapsed = 0
            }

        case .seeking:
            hideSeekTimer = max(0, hideSeekTimer - dt)
            hideSeekSeekElapsed += dt

            if hideSeekDifficulty.decoyRustleInterval > 0 {
                hideSeekDecoyRustleTimer -= dt
                if hideSeekDecoyRustleTimer <= 0 {
                    hideSeekDecoyRustleTimer = hideSeekDifficulty.decoyRustleInterval * .random(in: 0.75...1.25)
                    let emptyIndices = hideSeekCovers.indices.filter { hideSeekCovers[$0].occupantPetID == nil }
                    if let pick = emptyIndices.randomElement() {
                        hideSeekCovers[pick].rustleTimer = 0.30
                    }
                }
            }

            for p in participants where p.hideSeek.phase == .hidden || p.hideSeek.phase == .peeking {
                checkWindowFlush(for: p)
            }

            let hiddenRemaining = participants.count {
                $0.hideSeek.phase == .hidden || $0.hideSeek.phase == .peeking
                    || $0.hideSeek.phase == .flushedPanic || $0.hideSeek.phase == .runningToSpot
            }

            for p in participants {
                if p.hideSeek.stealthTeleportTimer > 0 {
                    p.hideSeek.stealthTeleportTimer = max(0, p.hideSeek.stealthTeleportTimer - dt)
                    if p.hideSeek.stealthTeleportTimer <= 0 {
                        p.hideSeek.isConcealed = false
                    }
                    continue
                }
                if p.hideSeek.relocateCooldown > 0 {
                    p.hideSeek.relocateCooldown = max(0, p.hideSeek.relocateCooldown - dt)
                }
                switch p.hideSeek.phase {
                case .runningToSpot:
                    if advanceHideRunner(p, dt: dt, panicSpeed: true) {
                        enterHiddenPose(for: p)
                    }

                case .flushedPanic:
                    p.hideSeek.flushStunTimer -= dt
                    p.petTickleShakeTimer = max(p.petTickleShakeTimer, 0.08)
                    if p.hideSeek.flushStunTimer <= 0 {
                        relocateFlushedPet(p)
                    }

                case .hidden:
                    if trySneakyRelocate(p, hiddenRemaining: hiddenRemaining) {
                        continue
                    }
                    advanceCoverStealthCrawl(p, dt: dt)

                    let hintActive = hideSeekTimer <= hideSeekDifficulty.hintRampSeconds
                        || (hideSeekSeekElapsed - hideSeekLastCatchElapsed) >= 5.5
                    let decay = dt * (hintActive ? 2.0 : 1.0)
                    p.hideSeek.nextPeekIn -= decay
                    if p.hideSeek.nextPeekIn <= 0 {
                        beginHidePeek(for: p)
                    }

                case .peeking:
                    // Shy reflex: duck back faster if the cursor closes in
                    var peekStep = dt
                    let shyRadius: CGFloat = hideSeekDifficulty == .master ? 175 : (hideSeekDifficulty == .tricky ? 150 : 130)
                    let shyMul: Double = hideSeekDifficulty == .master ? 3.4 : (hideSeekDifficulty == .tricky ? 2.6 : 2.0)
                    if let mouse = lastMousePos, hypot(mouse.x - p.cx, mouse.y - p.cy) < shyRadius {
                        peekStep *= shyMul
                    }
                    p.hideSeek.peekTimer -= peekStep
                    let dur = max(0.20, p.hideSeek.peekDuration)
                    let progress = 1.0 - max(0, p.hideSeek.peekTimer) / dur
                    let arc = sin(CGFloat(min(1, max(0, progress))) * .pi)
                    p.hideSeek.peekProgress = arc
                    p.x = p.hideSeek.hiddenPos.x + p.hideSeek.peekOffset.x * arc
                    p.y = p.hideSeek.hiddenPos.y + p.hideSeek.peekOffset.y * arc
                    refreshOccupancyAndClip(for: p)
                    if p.hideSeek.peekTimer <= 0 {
                        p.hideSeek.peekProgress = 0
                        p.x = p.hideSeek.hiddenPos.x
                        p.y = p.hideSeek.hiddenPos.y
                        p.hideSeek.phase = .hidden
                        p.hideSeek.nextPeekIn = .random(in: hideSeekDifficulty.peekIntervalRange)
                        refreshOccupancyAndClip(for: p)
                    }

                case .none, .caught, .escaped:
                    break
                }
            }

            let allFound = participants.allSatisfy { $0.hideSeek.phase == .caught }
            if allFound || hideSeekTimer <= 0 {
                finishHideAndSeekRound(cleared: allFound, participants: participants)
            }

        case .summary:
            break
        }
    }

    // MARK: - Segmented Multi-Style Cover Patches (All Screens, Dock & Titlebar Aware)

    func generateHideCovers(forCount petCount: Int) {
        hideSeekCovers.removeAll(keepingCapacity: true)
        let screens = visibleScreens.isEmpty ? [CGRect(x: 0, y: 0, width: 1440, height: 900)] : visibleScreens
        let isChristmas = AppearanceManager.shared.worldTheme == .christmas
        let px = HideAndSeekArtwork.borderPixel
        let fullCols = HideAndSeekArtwork.tileLengthCols
        let fullTileLen = CGFloat(fullCols) * px
        let styles = HidePatchStyle.allCases
        var styleCursor = Int.random(in: 0..<styles.count)

        for (screenIndex, screen) in screens.enumerated() {
            let dockEdge = screenIndex < screenDockEdges.count ? screenDockEdges[screenIndex] : nil
            let allowedEdges = BorderSurface.allCases.filter { edge in
                guard edge != dockEdge else { return false }
                switch edge {
                case .leftWall:
                    return !isDisplaySeam(at: screen.minX, height: screen.midY, direction: -1)
                case .rightWall:
                    return !isDisplaySeam(at: screen.maxX, height: screen.midY, direction: 1)
                case .floor, .ceiling:
                    return true
                }
            }

            func carve(_ base: [ClosedRange<CGFloat>], removing cuts: [ClosedRange<CGFloat>], minKeep: CGFloat) -> [ClosedRange<CGFloat>] {
                var spans = base
                for cut in cuts {
                    var next: [ClosedRange<CGFloat>] = []
                    for sp in spans {
                        if cut.lowerBound > sp.lowerBound + minKeep {
                            next.append(sp.lowerBound...min(sp.upperBound, cut.lowerBound))
                        }
                        if cut.upperBound < sp.upperBound - minKeep {
                            next.append(max(sp.lowerBound, cut.upperBound)...sp.upperBound)
                        }
                    }
                    spans = next
                }
                return spans
            }

            for surface in allowedEdges {
                let depthCols = (surface == .floor)
                    ? HideAndSeekArtwork.floorDepthCols
                    : HideAndSeekArtwork.edgeDepthCols

                var spans: [ClosedRange<CGFloat>]
                let minPatchTiles: Int
                let maxPatchTiles: Int
                let maxPatches: Int

                switch surface {
                case .floor:
                    let cuts: [ClosedRange<CGFloat>] = screen.intersects(nestHitRect.insetBy(dx: -8, dy: -8))
                        ? [(nestHitRect.minX - 12)...(nestHitRect.maxX + 12)]
                        : []
                    spans = carve([(screen.minX + 14)...(screen.maxX - 14)], removing: cuts, minKeep: fullTileLen * 1.4)
                    minPatchTiles = 2
                    maxPatchTiles = 3
                    maxPatches = max(2, min(4, Int((screen.width / 320).rounded())))

                case .leftWall, .rightWall:
                    let lo = screen.minY + (dockEdge == .floor ? 12 : 46)
                    let hi = screen.maxY - 46
                    guard hi - lo >= fullTileLen * 1.6 else { continue }
                    spans = [lo...hi]
                    minPatchTiles = 2
                    maxPatchTiles = 2
                    maxPatches = hi - lo >= 420 ? 2 : 1

                case .ceiling:
                    // Keep the screen top mostly clear so users can freely drag/minimize/close windows.
                    let titlebarCuts: [ClosedRange<CGFloat>] = windows.values.compactMap { w in
                        guard w.rect.intersects(screen), w.rect.maxY >= screen.maxY - 72 else { return nil }
                        return (w.rect.minX - 18)...(w.rect.maxX + 18)
                    }
                    spans = carve([(screen.minX + 24)...(screen.maxX - 24)], removing: titlebarCuts, minKeep: fullTileLen * 1.8)
                    minPatchTiles = 2
                    maxPatchTiles = 2
                    maxPatches = spans.isEmpty ? 0 : 1
                }

                guard maxPatches > 0, !spans.isEmpty else { continue }

                var placedOnSurface = 0
                let gapBetweenPatches: CGFloat = 78
                for sp in spans where placedOnSurface < maxPatches {
                    var cursor = sp.lowerBound + CGFloat.random(in: 0...min(28, max(0, (sp.upperBound - sp.lowerBound) * 0.08)))
                    while placedOnSurface < maxPatches && cursor + fullTileLen * 1.6 <= sp.upperBound {
                        let available = sp.upperBound - cursor
                        let desiredTiles = Int.random(in: minPatchTiles...maxPatchTiles)
                        let fitTiles = min(desiredTiles, max(1, Int(floor(available / fullTileLen))))
                        guard fitTiles >= 1 else { break }

                        let style = styles[styleCursor % styles.count]
                        styleCursor += 1
                        let patchID = "hide.patch.\(hideSeekSessionID).\(screenIndex).\(surface).\(placedOnSurface)"
                        let patchPhase = Int.random(in: 0..<HideAndSeekArtwork.phasePeriod)

                        for segIdx in 0..<fitTiles {
                            let origin: CGPoint
                            let size = HideAndSeekArtwork.segmentSize(surface: surface, cols: fullCols, depthCols: depthCols, pixel: px)
                            let pos = cursor + CGFloat(segIdx) * fullTileLen
                            switch surface {
                            case .floor:
                                origin = CGPoint(x: pos.rounded(), y: screen.minY.rounded())
                            case .ceiling:
                                origin = CGPoint(x: pos.rounded(), y: (screen.maxY - size.height).rounded())
                            case .leftWall:
                                origin = CGPoint(x: screen.minX.rounded(), y: pos.rounded())
                            case .rightWall:
                                origin = CGPoint(x: (screen.maxX - size.width).rounded(), y: pos.rounded())
                            }
                            let seg = HideCoverProp(
                                id: "\(patchID).\(segIdx)",
                                stripID: patchID,
                                style: style,
                                surface: surface,
                                screenIndex: screenIndex,
                                phaseOffset: (patchPhase + segIdx) % HideAndSeekArtwork.phasePeriod,
                                cols: fullCols,
                                depthCols: depthCols,
                                isChristmas: isChristmas,
                                leftTaper: segIdx == 0,
                                rightTaper: segIdx == fitTiles - 1,
                                origin: origin,
                                size: size,
                                pixel: px
                            )
                            hideSeekCovers.append(seg)
                        }

                        placedOnSurface += 1
                        cursor += CGFloat(fitTiles) * fullTileLen + gapBetweenPatches + CGFloat.random(in: 0...44)
                    }
                }
            }
        }
    }

    // MARK: - Deep Spot Selection & Occlusion Geometry

    private struct HideCandidate {
        let spot: HideSpotKind
        let screenIndex: Int
        let surface: BorderSurface
        let origin: CGPoint
        let facing: CGFloat
        let peekOffset: CGPoint
        let clipRect: CGRect?
        let crawlBounds: ClosedRange<CGFloat>?
        let weight: Double
    }

    private func assignHideSpots(to participants: [Pet]) {
        var usedWindowKeys: Set<String> = []
        var usedStripIDs: Set<String> = []
        var chosenCenters: [CGPoint] = []
        var usedCabinSide = false
        var screenUsageCount: [Int: Int] = [:]
        var windowPickCount = 0
        var coverPickCount = 0

        for (index, p) in participants.enumerated() {
            let candidates = buildCandidates(
                for: p,
                excludingWindows: usedWindowKeys,
                excludingStrips: usedStripIDs,
                cabinUsed: usedCabinSide
            )

            let chosen: HideCandidate
            if let pick = candidates.max(by: { lhs, rhs in
                func score(_ c: HideCandidate) -> Double {
                    var s = c.weight
                    let lu = screenUsageCount[c.screenIndex, default: 0]
                    if visibleScreens.count > 1 && index < visibleScreens.count && lu == 0 {
                        s += 3.0
                    }
                    // Encourage a healthy mix between windows/Stage Manager cards and cover patches
                    if case .windowBehind = c.spot {
                        if windowPickCount <= coverPickCount { s += 0.9 }
                    } else if case .coverProp = c.spot {
                        if coverPickCount < windowPickCount { s += 0.85 }
                    }
                    if let minDist = chosenCenters.map({ hypot(c.origin.x - $0.x, c.origin.y - $0.y) }).min(),
                       minDist < 200 {
                        s -= (200 - Double(minDist)) * 0.03
                    }
                    return s
                }
                return score(lhs) < score(rhs)
            }) {
                chosen = pick
            } else {
                let sIdx = index % max(1, visibleScreens.count)
                let screen = visibleScreens[sIdx]
                chosen = HideCandidate(
                    spot: .ceilingPendant(screenIndex: sIdx, x: screen.midX),
                    screenIndex: sIdx,
                    surface: .ceiling,
                    origin: CGPoint(x: min(max(screen.minX + 20, p.x), screen.maxX - p.w - 20), y: screen.maxY - p.h),
                    facing: 1,
                    peekOffset: CGPoint(x: 0, y: -9),
                    clipRect: screen,
                    crawlBounds: nil,
                    weight: 1
                )
            }

            screenUsageCount[chosen.screenIndex, default: 0] += 1
            chosenCenters.append(chosen.origin)
            switch chosen.spot {
            case .windowBehind(let wid, let surf, let anchor, _):
                windowPickCount += 1
                if windows[wid]?.stageManagerTilt != nil {
                    usedWindowKeys.insert("stage.\(wid)")
                } else {
                    usedWindowKeys.insert("\(wid)-\(surf)-\(Int((anchor / 80).rounded()))")
                }
            case .coverProp(let propID, _):
                coverPickCount += 1
                if let seg = hideSeekCovers.first(where: { $0.id == propID }) {
                    usedStripIDs.insert(seg.stripID)
                }
            case .cabinBehind:
                coverPickCount += 1
                usedCabinSide = true
            case .ceilingPendant:
                break
            }

            applyCandidate(chosen, to: p, asRunning: true)
            p.hideSeek.sessionID = hideSeekSessionID
            p.hideSeek.relocateCount = 0
            p.hideSeek.relocateCooldown = 3.0
            p.hideSeek.wasWindowFlushed = false
            p.hideSeek.caughtAtSeconds = nil
        }
    }

    private func buildCandidates(
        for p: Pet,
        excludingWindows: Set<String>,
        excludingStrips: Set<String>,
        cabinUsed: Bool
    ) -> [HideCandidate] {
        var out: [HideCandidate] = []
        let screens = visibleScreens.isEmpty ? [CGRect(x: 0, y: 0, width: 1440, height: 900)] : visibleScreens

        // 1. Real desktop windows & Stage Manager cards across all screens
        for window in windows.values.sorted(by: { $0.id < $1.id }) {
            guard window.rect.width >= 100, window.rect.height >= 90 else { continue }
            if window.stageManagerTilt != nil && excludingWindows.contains("stage.\(window.id)") {
                continue
            }
            let sIdx = screens.firstIndex(where: { $0.intersects(window.rect) }) ?? 0
            let screen = screens[sIdx]
            let dockEdge = sIdx < screenDockEdges.count ? screenDockEdges[sIdx] : nil

            for surface in [BorderSurface.floor, .leftWall, .rightWall] {
                if surface == dockEdge { continue }
                for span in window.exposed[surface, default: []] {
                    let minNeed = min(surface.isWall ? p.h : p.w, 28) + 8
                    guard span.upperBound - span.lowerBound >= minNeed else { continue }
                    let margin = minNeed * 0.5
                    let lo = span.lowerBound + margin
                    let hi = max(lo, span.upperBound - margin)
                    let anchor = CGFloat.random(in: lo...hi)
                    let key = "\(window.id)-\(surface)-\(Int((anchor / 80).rounded()))"
                    if excludingWindows.contains(key) { continue }

                    let geom = windowHideGeometry(for: p, window: window, surface: surface, anchorCoord: anchor, screen: screen)
                    var weight = (window.stageManagerTilt != nil ? 1.85 : 2.15) + Double.random(in: 0...0.6)
                    if p.personality.archetype == .scholar || p.personality.archetype == .chillDJ { weight += 0.35 }
                    out.append(HideCandidate(
                        spot: .windowBehind(windowID: window.id, surface: surface, anchorCoord: anchor, tuckDepth: geom.tuckDepth),
                        screenIndex: sIdx,
                        surface: .floor,
                        origin: geom.origin,
                        facing: geom.facing,
                        peekOffset: geom.peekOffset,
                        clipRect: geom.clipRect,
                        crawlBounds: nil,
                        weight: weight
                    ))
                }
            }
        }

        // 2. Segmented 4-edge cover patches across all screens
        let strips = Dictionary(grouping: hideSeekCovers, by: \.stripID)
        for (stripID, segments) in strips where !excludingStrips.contains(stripID) {
            guard !segments.isEmpty else { continue }
            guard let chosenSeg = segments.randomElement() else { continue }
            let screen = screens[min(chosenSeg.screenIndex, screens.count - 1)]

            let geom = borderStripHideGeometry(for: p, segment: chosenSeg, stripSegments: segments, screen: screen)
            var weight = 1.6 + Double.random(in: 0...0.6)
            if p.personality.archetype == .explorer && chosenSeg.surface != .floor { weight += 0.45 }
            out.append(HideCandidate(
                spot: .coverProp(propID: chosenSeg.id, surface: chosenSeg.surface),
                screenIndex: chosenSeg.screenIndex,
                surface: geom.petSurface,
                origin: geom.origin,
                facing: geom.facing,
                peekOffset: geom.peekOffset,
                clipRect: screen,
                crawlBounds: geom.crawlBounds,
                weight: weight
            ))
        }

        // 3. Ceiling pendant spots across non-dock ceilings (disabled on tricky/master tiers)
        if hideSeekDifficulty.allowsCeilingPendant {
            for (sIdx, screen) in screens.enumerated() {
                let dockEdge = sIdx < screenDockEdges.count ? screenDockEdges[sIdx] : nil
                guard dockEdge != .ceiling else { continue }
                let x = CGFloat.random(in: (screen.minX + 52)...max(screen.minX + 52, screen.maxX - p.w - 52))
                var weight = 0.9 + Double.random(in: 0...0.4)
                if p.personality.archetype == .explorer { weight += 0.4 }
                out.append(HideCandidate(
                    spot: .ceilingPendant(screenIndex: sIdx, x: x),
                    screenIndex: sIdx,
                    surface: .ceiling,
                    origin: CGPoint(x: x, y: screen.maxY - p.h),
                    facing: Bool.random() ? 1 : -1,
                    peekOffset: CGPoint(x: 0, y: -9),
                    clipRect: screen,
                    crawlBounds: nil,
                    weight: weight
                ))
            }
        }

        // 4. Behind cabin corner
        if !cabinUsed {
            let cabinScreenIdx = screens.firstIndex(where: { $0.contains(nestPos) }) ?? 0
            let screen = screens[cabinScreenIdx]
            let leftSide = nestPos.x - screen.minX >= p.w * 0.75
            let side: CGFloat = leftSide ? -1 : 1
            let tuckFrac: CGFloat = 0.72
            let x = leftSide ? (nestPos.x - p.w * (1 - tuckFrac)) : (nestPos.x + nestW - p.w * tuckFrac)
            let clip = leftSide
                ? CGRect(x: screen.minX, y: nestPos.y, width: max(20, nestPos.x - screen.minX), height: p.h + 40)
                : CGRect(x: nestPos.x + nestW, y: nestPos.y, width: max(20, screen.maxX - (nestPos.x + nestW)), height: p.h + 40)
            out.append(HideCandidate(
                spot: .cabinBehind(side: side),
                screenIndex: cabinScreenIdx,
                surface: .floor,
                origin: CGPoint(x: x, y: screen.minY),
                facing: side,
                peekOffset: CGPoint(x: side * 9, y: 0),
                clipRect: clip,
                crawlBounds: nil,
                weight: 1.2 + Double.random(in: 0...0.4)
            ))
        }

        return out
    }

    private func borderStripHideGeometry(
        for p: Pet,
        segment: HideCoverProp,
        stripSegments: [HideCoverProp],
        screen: CGRect
    ) -> (origin: CGPoint, facing: CGFloat, peekOffset: CGPoint, petSurface: BorderSurface, crawlBounds: ClosedRange<CGFloat>?) {
        let sorted = stripSegments.sorted {
            segment.surface.isWall ? ($0.rect.minY < $1.rect.minY) : ($0.rect.minX < $1.rect.minX)
        }
        let minC = segment.surface.isWall ? sorted.first!.rect.minY : sorted.first!.rect.minX
        let maxC = segment.surface.isWall ? sorted.last!.rect.maxY : sorted.last!.rect.maxX

        let sliver = hideSeekDifficulty.coverVisibleSliver
        switch segment.surface {
        case .floor:
            let y = min(screen.minY, screen.minY + segment.size.height * 0.74 - p.h + sliver)
            let x = min(max(minC + 8, segment.rect.midX - p.w / 2), max(minC + 8, maxC - p.w - 8))
            let bounds = (minC + 8)...max(minC + 8, maxC - p.w - 8)
            return (CGPoint(x: x, y: y), Bool.random() ? 1 : -1, CGPoint(x: 0, y: 9), .floor, bounds)

        case .ceiling:
            let y = max(screen.maxY - p.h, screen.maxY - segment.size.height * 0.74 - sliver)
            let x = min(max(minC + 8, segment.rect.midX - p.w / 2), max(minC + 8, maxC - p.w - 8))
            let bounds = (minC + 8)...max(minC + 8, maxC - p.w - 8)
            return (CGPoint(x: x, y: y), Bool.random() ? 1 : -1, CGPoint(x: 0, y: -9), .ceiling, bounds)

        case .leftWall:
            let x = min(screen.minX, screen.minX + segment.size.width * 0.74 - p.w + sliver)
            let y = min(max(minC + 8, segment.rect.midY - p.h / 2), max(minC + 8, maxC - p.h - 8))
            let bounds = (minC + 8)...max(minC + 8, maxC - p.h - 8)
            return (CGPoint(x: x, y: y), 1, CGPoint(x: 9, y: 0), .leftWall, bounds)

        case .rightWall:
            let x = max(screen.maxX - p.w, screen.maxX - segment.size.width * 0.74 - sliver)
            let y = min(max(minC + 8, segment.rect.midY - p.h / 2), max(minC + 8, maxC - p.h - 8))
            let bounds = (minC + 8)...max(minC + 8, maxC - p.h - 8)
            return (CGPoint(x: x, y: y), 1, CGPoint(x: -9, y: 0), .rightWall, bounds)
        }
    }

    private func windowHideGeometry(
        for p: Pet,
        window: WindowOutline,
        surface: BorderSurface,
        anchorCoord: CGFloat,
        screen: CGRect
    ) -> (origin: CGPoint, facing: CGFloat, peekOffset: CGPoint, clipRect: CGRect, tuckDepth: CGFloat) {
        let tuckFrac = hideSeekDifficulty.windowTuckFraction
        let chubbyMargin: CGFloat = p.hunger == .chubby ? 0.06 : 0
        let effectiveFrac = max(0.55, tuckFrac - chubbyMargin)

        switch surface {
        case .floor, .ceiling:
            let tuck = (p.h * effectiveFrac).rounded()
            let edgeY = window.stageManagerTilt?.topY(atX: anchorCoord, in: window.rect) ?? window.rect.maxY
            let origin = CGPoint(
                x: min(max(screen.minX + 4, anchorCoord - p.w / 2), screen.maxX - p.w - 4),
                y: edgeY - tuck
            )
            let clip = CGRect(
                x: window.rect.minX - 18,
                y: edgeY,
                width: window.rect.width + 36,
                height: p.h + 48
            )
            return (origin, Bool.random() ? 1 : -1, CGPoint(x: 0, y: 8), clip, tuck)

        case .leftWall:
            let tuck = (p.w * effectiveFrac).rounded()
            let origin = CGPoint(
                x: window.rect.maxX - tuck,
                y: min(max(screen.minY + 4, anchorCoord - p.h / 2), screen.maxY - p.h - 4)
            )
            let clip = CGRect(
                x: window.rect.maxX,
                y: window.rect.minY - 18,
                width: p.w + 48,
                height: window.rect.height + 36
            )
            return (origin, 1, CGPoint(x: 8, y: 0), clip, tuck)

        case .rightWall:
            let tuck = (p.w * effectiveFrac).rounded()
            let origin = CGPoint(
                x: window.rect.minX - p.w + tuck,
                y: min(max(screen.minY + 4, anchorCoord - p.h / 2), screen.maxY - p.h - 4)
            )
            let clip = CGRect(
                x: window.rect.minX - p.w - 48,
                y: window.rect.minY - 18,
                width: p.w + 48,
                height: window.rect.height + 36
            )
            return (origin, -1, CGPoint(x: -8, y: 0), clip, tuck)
        }
    }

    private func applyCandidate(_ c: HideCandidate, to p: Pet, asRunning: Bool) {
        for idx in hideSeekCovers.indices where hideSeekCovers[idx].occupantPetID == p.def.id {
            hideSeekCovers[idx].occupantPetID = nil
        }

        p.hideSeek.spot = c.spot
        p.hideSeek.screenIndex = c.screenIndex
        p.hideSeek.targetPos = c.origin
        p.hideSeek.hiddenPos = c.origin
        p.hideSeek.peekOffset = c.peekOffset
        p.hideSeek.peekProgress = 0
        p.hideSeek.crawlBounds = c.crawlBounds
        p.hideSeek.crawlDirection = Bool.random() ? 1 : -1
        p.hideSeek.visibleClipRect = asRunning ? nil : c.clipRect
        p.hideSeek.nextPeekIn = .random(in: hideSeekDifficulty.peekIntervalRange)
        p.hideSeek.peekDuration = .random(in: hideSeekDifficulty.peekDurationRange)

        if asRunning {
            p.hideSeek.phase = .runningToSpot
            p.surface = .floor
            p.state = .walk
            p.activity = .walk
            p.facing = (c.origin.x >= p.x ? 1 : -1)
        } else {
            p.surface = c.surface
            p.facing = c.facing
            p.x = c.origin.x
            p.y = c.origin.y
            enterHiddenPose(for: p)
        }

        if case .coverProp(let propID, _) = c.spot,
           let idx = hideSeekCovers.firstIndex(where: { $0.id == propID }) {
            hideSeekCovers[idx].occupantPetID = p.def.id
            hideSeekCovers[idx].rustleTimer = 0.35
        }
    }

    private func advanceHideRunner(_ p: Pet, dt: Double, panicSpeed: Bool) -> Bool {
        let dx = p.hideSeek.targetPos.x - p.x
        let dy = p.hideSeek.targetPos.y - p.y
        let dist = hypot(dx, dy)
        let speed: CGFloat = panicSpeed ? 460 : max(360, dist / max(0.75, CGFloat(max(0.75, hideSeekTimer * 0.72))))
        let step = speed * CGFloat(dt)

        p.surface = .floor
        p.state = .walk
        p.activity = .walk
        if abs(dx) > 2 {
            p.facing = dx >= 0 ? 1 : -1
        }
        let stride = max(4, p.w * 0.14)
        p.motionPlayer.advance(by: min(dist, step), perFrame: stride, count: 4)

        if dist <= step + 2 {
            p.x = p.hideSeek.targetPos.x
            p.y = p.hideSeek.targetPos.y
            return true
        }
        p.x += (dx / dist) * step
        p.y += (dy / dist) * step
        return false
    }

    private func advanceCoverStealthCrawl(_ p: Pet, dt: Double) {
        guard case .coverProp(_, let surface) = p.hideSeek.spot,
              let bounds = p.hideSeek.crawlBounds,
              bounds.upperBound - bounds.lowerBound > 12 else { return }

        let crawlSpeed: CGFloat = hideSeekDifficulty == .master ? 22 : (hideSeekDifficulty == .tricky ? 16 : 12)
        let delta = p.hideSeek.crawlDirection * crawlSpeed * CGFloat(dt)

        if surface.isWall {
            var nextY = p.hideSeek.hiddenPos.y + delta
            if nextY <= bounds.lowerBound {
                nextY = bounds.lowerBound
                p.hideSeek.crawlDirection = 1
            } else if nextY >= bounds.upperBound {
                nextY = bounds.upperBound
                p.hideSeek.crawlDirection = -1
            }
            p.hideSeek.hiddenPos.y = nextY
            p.y = nextY
        } else {
            var nextX = p.hideSeek.hiddenPos.x + delta
            if nextX <= bounds.lowerBound {
                nextX = bounds.lowerBound
                p.hideSeek.crawlDirection = 1
            } else if nextX >= bounds.upperBound {
                nextX = bounds.upperBound
                p.hideSeek.crawlDirection = -1
            }
            p.hideSeek.hiddenPos.x = nextX
            p.x = nextX
        }

        // Update occupant segment dynamically as the pet creeps along the continuous strip
        let petPt = CGPoint(x: p.cx, y: p.cy)
        var currentSegIndex: Int?
        var bestDist = CGFloat.infinity
        for idx in hideSeekCovers.indices where hideSeekCovers[idx].screenIndex == p.hideSeek.screenIndex && hideSeekCovers[idx].surface == surface {
            let r = hideSeekCovers[idx].rect
            let d = surface.isWall ? abs(r.midY - petPt.y) : abs(r.midX - petPt.x)
            if d < bestDist {
                bestDist = d
                currentSegIndex = idx
            }
            if hideSeekCovers[idx].occupantPetID == p.def.id {
                hideSeekCovers[idx].occupantPetID = nil
            }
        }
        if let currentSegIndex {
            hideSeekCovers[currentSegIndex].occupantPetID = p.def.id
            p.hideSeek.spot = .coverProp(propID: hideSeekCovers[currentSegIndex].id, surface: surface)
            if Double.random(in: 0..<1) < dt * 0.45 && hideSeekCovers[currentSegIndex].rustleTimer <= 0 {
                hideSeekCovers[currentSegIndex].rustleTimer = 0.28
            }
        }
    }

    private func enterHiddenPose(for p: Pet) {
        p.hideSeek.phase = .hidden
        p.hideSeek.peekProgress = 0
        p.hideSeek.nextPeekIn = .random(in: hideSeekDifficulty.peekIntervalRange)
        p.hideSeek.peekDuration = .random(in: hideSeekDifficulty.peekDurationRange)

        let sIdx = min(p.hideSeek.screenIndex, max(0, visibleScreens.count - 1))
        let screen = visibleScreens.isEmpty ? screenContaining(nestPos) : visibleScreens[sIdx]

        switch p.hideSeek.spot {
        case .windowBehind(let wid, let surface, let anchor, _):
            p.surface = .floor
            if let window = windows[wid] {
                let geom = windowHideGeometry(for: p, window: window, surface: surface, anchorCoord: anchor, screen: screen)
                p.hideSeek.hiddenPos = geom.origin
                p.hideSeek.peekOffset = geom.peekOffset
                p.hideSeek.visibleClipRect = geom.clipRect
                p.x = geom.origin.x
                p.y = geom.origin.y
            }
        case .coverProp(let propID, let surface):
            if let idx = hideSeekCovers.firstIndex(where: { $0.id == propID }) {
                hideSeekCovers[idx].occupantPetID = p.def.id
                hideSeekCovers[idx].rustleTimer = 0.42
            }
            p.surface = surface
            p.hideSeek.hiddenPos = p.hideSeek.targetPos
            p.x = p.hideSeek.targetPos.x
            p.y = p.hideSeek.targetPos.y
            p.hideSeek.visibleClipRect = screen
        case .ceilingPendant:
            p.surface = .ceiling
            p.hideSeek.hiddenPos = p.hideSeek.targetPos
            p.x = p.hideSeek.targetPos.x
            p.y = p.hideSeek.targetPos.y
            p.hideSeek.visibleClipRect = screen
        case .cabinBehind(let side):
            p.surface = .floor
            p.hideSeek.hiddenPos = p.hideSeek.targetPos
            p.x = p.hideSeek.targetPos.x
            p.y = p.hideSeek.targetPos.y
            let s = screenContaining(nestPos)
            p.hideSeek.visibleClipRect = side < 0
                ? CGRect(x: s.minX, y: nestPos.y, width: max(20, nestPos.x - s.minX), height: p.h + 40)
                : CGRect(x: nestPos.x + nestW, y: nestPos.y, width: max(20, s.maxX - (nestPos.x + nestW)), height: p.h + 40)
        case nil:
            break
        }

        p.state = .idle
        p.activity = .idle
        p.vx = 0
        p.vy = 0
    }

    private func refreshOccupancyAndClip(for p: Pet) {
        let sIdx = min(p.hideSeek.screenIndex, max(0, visibleScreens.count - 1))
        let screen = visibleScreens.isEmpty ? screenContaining(nestPos) : visibleScreens[sIdx]
        switch p.hideSeek.spot {
        case .windowBehind(let wid, let surface, let anchor, _):
            if let window = windows[wid] {
                let geom = windowHideGeometry(for: p, window: window, surface: surface, anchorCoord: anchor, screen: screen)
                p.hideSeek.visibleClipRect = geom.clipRect
            }
        case .coverProp, .ceilingPendant:
            p.hideSeek.visibleClipRect = screen
        case .cabinBehind, nil:
            break
        }
    }

    // MARK: - Peeking, Window Flushing & Relocation

    private func beginHidePeek(for p: Pet) {
        p.hideSeek.phase = .peeking
        p.hideSeek.peekTimer = p.hideSeek.peekDuration
        p.hideSeek.peekProgress = 0
        if case .coverProp(let propID, _) = p.hideSeek.spot,
           let idx = hideSeekCovers.firstIndex(where: { $0.id == propID }) {
            hideSeekCovers[idx].rustleTimer = 0.40
        }
        // Only occasionally hint with a quiet whisper in easier modes
        if hideSeekDifficulty == .standard && Double.random(in: 0..<1) < 0.25 && p.bubble == nil {
            let whisperLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["嘘…", "没看见我~"]
                case .en: return ["Shh…", "You didn't see me~"]
                case .ja: return ["しーっ…", "見えてないよね~"]
                }
            }()
            p.say(pickRandom(whisperLines), 0.9)
        }
    }

    private func checkWindowFlush(for p: Pet) {
        guard case .windowBehind(let wid, let surface, let anchor, let tuck) = p.hideSeek.spot else { return }
        guard let window = windows[wid] else {
            flushPetFromWindow(p)
            return
        }
        let edgeExposed = window.exposed[surface, default: []].contains { span in
            span.lowerBound - 8 <= anchor && anchor <= span.upperBound + 8
        }
        let sIdx = min(p.hideSeek.screenIndex, max(0, visibleScreens.count - 1))
        let screen = visibleScreens.isEmpty ? screenContaining(nestPos) : visibleScreens[sIdx]
        switch surface {
        case .floor, .ceiling:
            let edgeY = window.stageManagerTilt?.topY(atX: anchor, in: window.rect) ?? window.rect.maxY
            let expectedEdgeY = p.hideSeek.hiddenPos.y + tuck
            if abs(edgeY - expectedEdgeY) > 18 || !edgeExposed || !screen.intersects(window.rect) {
                flushPetFromWindow(p)
            }
        case .leftWall:
            let expectedMaxX = p.hideSeek.hiddenPos.x + tuck
            if abs(window.rect.maxX - expectedMaxX) > 18 || !edgeExposed || !screen.intersects(window.rect) {
                flushPetFromWindow(p)
            }
        case .rightWall:
            let expectedMinX = p.hideSeek.hiddenPos.x + p.w - tuck
            if abs(window.rect.minX - expectedMinX) > 18 || !edgeExposed || !screen.intersects(window.rect) {
                flushPetFromWindow(p)
            }
        }
    }

    func flushPetFromWindow(_ p: Pet) {
        guard p.hideSeek.phase == .hidden || p.hideSeek.phase == .peeking else { return }
        SoundEffectsManager.shared.play(.hideSeekWindowFlush)
        p.hideSeek.phase = .flushedPanic
        p.hideSeek.flushStunTimer = 0.72
        p.hideSeek.wasWindowFlushed = true
        p.hideSeek.visibleClipRect = nil
        p.hideSeek.peekProgress = 0
        p.surface = .floor
        p.reaction = (.surprised, t + 0.85)
        p.emit(.exclamation, count: 2)
        p.emit(.sweat, count: 1)
        p.petSquish = 0.24
        p.petSquishVel = 2.0
        let flushLines: [String] = {
            switch L10n.current {
            case .zhHans: return ["被掀盖子啦!!", "掩体没了!", "哇啊暴露了!!"]
            case .en: return ["Cover blown!!", "My hiding spot!", "Whoa, busted!!"]
            case .ja: return ["フタ開けられた!!", "隠れ場所が!", "うわ見つかった!!"]
            }
        }()
        p.say(pickRandom(flushLines), 1.6)
    }

    private func relocateFlushedPet(_ p: Pet) {
        let usedStrips = Set(hideSeekCovers.compactMap { $0.occupantPetID != nil ? $0.stripID : nil })
        let candidates = buildCandidates(
            for: p,
            excludingWindows: [],
            excludingStrips: usedStrips,
            cabinUsed: true
        ).filter { cand in
            if case .windowBehind(let wid, _, _, _) = cand.spot,
               case .windowBehind(let oldWid, _, _, _) = p.hideSeek.spot {
                return wid != oldWid
            }
            return true
        }

        if let next = candidates.max(by: { $0.weight < $1.weight }) {
            applyCandidate(next, to: p, asRunning: true)
            let fleeLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["赶紧换个地方躲!", "溜了溜了~"]
                case .en: return ["Find a new spot!", "Gotta run~"]
                case .ja: return ["別の場所に隠れなきゃ!", "逃げろ~"]
                }
            }()
            p.say(pickRandom(fleeLines), 1.3)
        } else {
            let s = screenContaining(CGPoint(x: p.cx, y: p.cy))
            let fallback = HideCandidate(
                spot: .ceilingPendant(screenIndex: p.hideSeek.screenIndex, x: min(max(s.minX + 20, p.x), s.maxX - p.w - 20)),
                screenIndex: p.hideSeek.screenIndex,
                surface: .ceiling,
                origin: CGPoint(x: min(max(s.minX + 20, p.x), s.maxX - p.w - 20), y: s.maxY - p.h),
                facing: 1,
                peekOffset: CGPoint(x: 0, y: -9),
                clipRect: s,
                crawlBounds: nil,
                weight: 1
            )
            applyCandidate(fallback, to: p, asRunning: true)
        }
    }

    private func trySneakyRelocate(_ p: Pet, hiddenRemaining: Int) -> Bool {
        guard hideSeekDifficulty.maxRelocations > 0,
              hiddenRemaining <= 2,
              p.hideSeek.relocateCooldown <= 0,
              p.hideSeek.relocateCount < hideSeekDifficulty.maxRelocations,
              hideSeekSeekElapsed >= 4.0 else { return false }

        if let mouse = lastMousePos, hypot(mouse.x - p.cx, mouse.y - p.cy) < 260 {
            return false
        }
        let prob = (p.personality.archetype == .explorer ? 0.015 : 0.008)
        guard Double.random(in: 0..<1) < prob else { return false }

        let usedStrips = Set(hideSeekCovers.compactMap { $0.occupantPetID != nil ? $0.stripID : nil })
        let candidates = buildCandidates(
            for: p,
            excludingWindows: [],
            excludingStrips: usedStrips,
            cabinUsed: true
        ).filter { cand in
            hypot(cand.origin.x - p.x, cand.origin.y - p.y) > 90
        }
        guard let target = candidates.max(by: { $0.weight < $1.weight }) else { return false }

        p.hideSeek.relocateCount += 1
        p.hideSeek.relocateCooldown = 6.5
        p.emit(.sweat, count: 1)
        p.hideSeek.isConcealed = true
        p.hideSeek.stealthTeleportTimer = 0.65
        p.bubble = nil
        applyCandidate(target, to: p, asRunning: false)
        return true
    }

    // MARK: - Strict Exposed Hitbox & Click Handling

    func isPointHittingHidePet(_ pet: Pet, at pt: CGPoint) -> Bool {
        guard pet.hideSeek.sessionID == hideSeekSessionID, !pet.hideSeek.isConcealed else { return false }
        let phase = pet.hideSeek.phase
        guard phase == .hidden || phase == .peeking || phase == .flushedPanic || phase == .runningToSpot else {
            return false
        }

        if phase == .flushedPanic || phase == .runningToSpot {
            return pet.rect.insetBy(dx: -6, dy: -6).contains(pt)
        }

        switch pet.hideSeek.spot {
        case .windowBehind, .cabinBehind:
            guard let clip = pet.hideSeek.visibleClipRect else {
                return pet.rect.insetBy(dx: -4, dy: -4).contains(pt)
            }
            let exposed = pet.rect.intersection(clip)
            guard !exposed.isNull, exposed.width > 1, exposed.height > 1 else { return false }
            return exposed.insetBy(dx: -6, dy: -6).contains(pt)

        case .coverProp(let propID, _):
            if let cover = hideSeekCovers.first(where: { $0.id == propID }),
               cover.rect.insetBy(dx: -2, dy: -2).contains(pt) {
                return true
            }
            if let clip = pet.hideSeek.visibleClipRect {
                let exposed = pet.rect.intersection(clip)
                if !exposed.isNull && exposed.insetBy(dx: -5, dy: -5).contains(pt) {
                    return true
                }
            }
            return false

        case .ceilingPendant, nil:
            return pet.rect.insetBy(dx: -5, dy: -5).contains(pt)
        }
    }

    func handleHideAndSeekClick(at pt: CGPoint) -> Bool {
        guard isHideAndSeekActive else { return false }

        if hideSeekPhase == .summary {
            let snap = HideAndSeekRenderSnapshot(world: self, screen: primaryHideSummaryScreen())
            if let playRect = snap?.playAgainRect, playRect.contains(pt) {
                startHideAndSeek()
                return true
            }
            if let exitRect = snap?.exitRect, exitRect.contains(pt) {
                stopHideAndSeek()
                return true
            }
            return snap?.summaryCardRect?.contains(pt) ?? false
        }

        guard hideSeekPhase == .seeking else { return false }

        let findable = pets.filter {
            $0.hideSeek.sessionID == hideSeekSessionID &&
            ($0.hideSeek.phase == .hidden || $0.hideSeek.phase == .peeking
                || $0.hideSeek.phase == .flushedPanic || $0.hideSeek.phase == .runningToSpot)
        }

        if let targetPet = findable.last(where: { isPointHittingHidePet($0, at: pt) }) {
            hideSeekClicks += 1
            hideSeekHits += 1
            hideSeekCombo += 1
            hideSeekMaxCombo = max(hideSeekMaxCombo, hideSeekCombo)
            hideSeekLastCatchElapsed = hideSeekSeekElapsed
            if targetPet.hideSeek.wasWindowFlushed {
                hideSeekWindowFlushCatches += 1
            }
            catchHidePet(targetPet)
            return true
        }

        if let coverIdx = hideSeekCovers.firstIndex(where: { $0.rect.insetBy(dx: -2, dy: -2).contains(pt) }) {
            hideSeekClicks += 1
            hideSeekCombo = 0
            hideSeekCovers[coverIdx].rustleTimer = 0.45
            hideSeekCovers[coverIdx].emptyTagTimer = 1.15
            SoundEffectsManager.shared.play(.hideSeekMiss)
            let penalty = hideSeekDifficulty.missTimePenalty
            if penalty > 0 {
                hideSeekTimer = max(0, hideSeekTimer - penalty)
            }
            return true
        }

        return false
    }

    private func catchHidePet(_ p: Pet) {
        let wasFlushed = p.hideSeek.wasWindowFlushed
        p.hideSeek.phase = .caught
        p.hideSeek.caughtAtSeconds = hideSeekSeekElapsed
        p.hideSeek.visibleClipRect = nil
        p.hideSeek.peekProgress = 0
        p.hideSeek.crawlBounds = nil
        p.hideSeek.isConcealed = false
        p.hideSeek.stealthTeleportTimer = 0

        for idx in hideSeekCovers.indices where hideSeekCovers[idx].occupantPetID == p.def.id {
            hideSeekCovers[idx].occupantPetID = nil
            hideSeekCovers[idx].rustleTimer = 0.45
        }

        let screen = screenContaining(CGPoint(x: p.cx, y: p.cy))
        p.surface = .floor
        p.x = min(max(screen.minX + 6, p.x), screen.maxX - p.w - 6)
        p.y = max(screen.minY, p.y)
        p.reaction = (.happy, t + 1.1)
        p.petSquish = 0.24
        p.petSquishVel = 2.0
        p.emit(.star, count: 3)
        p.emit(.heart, count: 2)
        if p.y <= screen.minY + 4 {
            jump(p, 210)
        } else {
            startFall(p)
        }
        let caughtLines: [String] = {
            switch L10n.current {
            case .zhHans: return ["被发现啦!!", "这都能看到?!", "呜被抓住了~", "哇! 眼睛好尖!"]
            case .en: return ["Found me!!", "How did you spot me?!", "Aww, caught~", "Whoa, eagle eyes!"]
            case .ja: return ["見つかった!!", "よく見つけたね?!", "うぅ捕まった~", "わっ! 目がよすぎ!"]
            }
        }()
        p.say(pickRandom(caughtLines), 1.8)
        recordEvent(.hideAndSeekCaught(petID: p.def.id, flushed: wasFlushed))

        let participants = pets.filter { $0.hideSeek.sessionID == hideSeekSessionID && $0.hideSeek.phase != .none }
        if participants.allSatisfy({ $0.hideSeek.phase == .caught }) {
            finishHideAndSeekRound(cleared: true, participants: participants)
        } else {
            SoundEffectsManager.shared.play(.hideSeekCatch)
        }
    }

    private func finishHideAndSeekRound(cleared: Bool, participants: [Pet]) {
        guard hideSeekPhase == .seeking else { return }
        hideSeekPhase = .summary
        SoundEffectsManager.shared.play(cleared ? .hideSeekWin : .hideSeekTimeout)
        let roundElapsed = cleared ? max(0.1, hideSeekSeekElapsed) : 20.0

        var participations: [HideAndSeekPetParticipation] = []
        for p in participants {
            if p.hideSeek.phase != .caught {
                p.hideSeek.phase = .escaped
                p.hideSeek.visibleClipRect = nil
                p.hideSeek.peekProgress = 0
                p.hideSeek.crawlBounds = nil
                p.hideSeek.isConcealed = false
                p.hideSeek.stealthTeleportTimer = 0
                p.surface = .floor
                let s = screenContaining(CGPoint(x: p.cx, y: p.cy))
                p.x = min(max(s.minX + 6, p.x), s.maxX - p.w - 6)
                p.y = max(s.minY, p.y)
                p.reaction = (.happy, t + 1.4)
                p.emit(.star, count: 2)
                let winLines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["嘿嘿我赢啦!", "我就是躲猫猫之王~", "根本找不到我!"]
                    case .en: return ["Hehe I win!", "Hide & Seek champion~", "Couldn't find me!"]
                    case .ja: return ["えへへ勝ち!", "かくれんぼ王はボク~", "全然見つからなかったね!"]
                    }
                }()
                p.say(pickRandom(winLines), 2.4)
                if p.y > s.minY + 4 {
                    startFall(p)
                }
            }
            let caughtElapsed = p.hideSeek.caughtAtSeconds
            let hiddenDuration = caughtElapsed ?? roundElapsed
            participations.append(HideAndSeekPetParticipation(
                petID: p.def.id,
                caught: p.hideSeek.phase == .caught,
                hiddenDuration: hiddenDuration,
                caughtElapsed: caughtElapsed
            ))
        }

        let found = participants.count { $0.hideSeek.phase == .caught }
        if let store = miniGameRecords {
            let outcome = store.recordHideAndSeekRound(
                difficulty: hideSeekDifficulty,
                totalPets: participants.count,
                foundPets: found,
                cleared: cleared,
                durationSeconds: roundElapsed,
                clicks: hideSeekClicks,
                hits: hideSeekHits,
                maxCombo: hideSeekMaxCombo,
                windowFlushCatches: hideSeekWindowFlushCatches,
                screenCount: max(1, visibleScreens.count),
                participations: participations
            )
            hideSeekLastRecord = outcome.record
            hideSeekNewBadges = outcome.newlyUnlockedBadges
            onHideAndSeekRecordSaved?()
        } else {
            hideSeekLastRecord = HideAndSeekRoundRecord(
                id: UUID(),
                playedAt: Date(),
                difficulty: hideSeekDifficulty,
                totalPets: participants.count,
                foundPets: found,
                cleared: cleared,
                durationSeconds: roundElapsed,
                clicks: hideSeekClicks,
                hits: hideSeekHits,
                maxCombo: hideSeekMaxCombo,
                windowFlushCatches: hideSeekWindowFlushCatches,
                screenCount: max(1, visibleScreens.count),
                grade: cleared ? .a : .c,
                mvpPetID: nil,
                isNewBest: false
            )
            hideSeekNewBadges = []
        }

        recordEvent(.hideAndSeekEnded(cleared: cleared, found: found, total: participants.count))
    }

    func primaryHideSummaryScreen() -> CGRect {
        if let mouse = lastMousePos, let s = visibleScreens.first(where: { $0.contains(mouse) }) {
            return s
        }
        return screenContaining(nestPos)
    }

    func updateHideAndSeekHover(at pt: CGPoint) -> Bool {
        guard isHideAndSeekActive else { return false }
        let hudScreen = visibleScreens.first(where: { $0.contains(pt) }) ?? primaryHideSummaryScreen()
        if let snap = HideAndSeekRenderSnapshot(world: self, screen: hudScreen),
           snap.hudHelpRect.insetBy(dx: -4, dy: -4).contains(pt) {
            hoveredHideHudHelp = true
            return true
        }
        if hideSeekPhase == .summary,
           let snap = HideAndSeekRenderSnapshot(world: self, screen: primaryHideSummaryScreen()) {
            hoveredHideSummaryCard = snap.summaryCardRect?.contains(pt) ?? false
            if let r = snap.playAgainRect, r.contains(pt) {
                hoveredHideSummaryAction = .playAgain
                return true
            }
            if let r = snap.exitRect, r.contains(pt) {
                hoveredHideSummaryAction = .exit
                return true
            }
            return hoveredHideSummaryCard
        }
        guard hideSeekPhase == .seeking else { return false }
        if pets.contains(where: { isPointHittingHidePet($0, at: pt) }) {
            return true
        }
        if let cover = hideSeekCovers.first(where: { $0.rect.insetBy(dx: -2, dy: -2).contains(pt) }) {
            hoveredHideCoverID = cover.id
            return true
        }
        return false
    }
}
