import AppKit

extension PetWorld {
    struct LaserProjection {
        let point: CGPoint
        let surface: BorderSurface
        let windowID: Int?
        let span: ClosedRange<CGFloat>
    }

    func recordEvent(_ event: WorldEvent) {
        recentEvents.append(event)
        if recentEvents.count > 64 {
            recentEvents.removeFirst(recentEvents.count - 64)
        }
    }

    func startLaserPointer() {
        if isHideAndSeekActive { stopHideAndSeek() }
        if isPetPinballActive { stopPetPinball() }
        if isSlingshotDefenseActive { stopSlingshotDefense() }
        guard !isLaserActive else { return }
        activeToy = .laserPointer
        laserSessionID += 1
        let activeCount = pets.count { !$0.inNest }
        let quotaRoll = Double.random(in: 0..<1)
        laserPersistentQuota = quotaRoll < 0.25 ? 0 : (quotaRoll < 0.80 || activeCount < 3 ? 1 : 2)
        laserElapsed = 0
        laserGlobalQuipCooldown = 0.35
        laserDotInitialized = false
        laserLastDotSample = nil
        laserTrail.removeAll(keepingCapacity: true)
        hoveredExitToyButton = false
        pressedExitToyButton = false
        triggerWindowSyncBurst(duration: 1.0)
        updateLaserBeam(dt: 0)
        laserLastDotSample = laserDotInitialized ? laserDotPos : nil
        recordEvent(.toyStarted("laserPointer"))
        onActiveToyChanged?()
    }

    func stopLaserPointer() {
        guard isLaserActive else { return }
        activeToy = nil
        laserElapsed = 0
        desktopProps.removeAll { $0.kind == .laserDot }
        laserTrail.removeAll(keepingCapacity: true)
        laserDotInitialized = false
        laserLastDotSample = nil
        hoveredExitToyButton = false
        pressedExitToyButton = false
        for p in pets {
            p.laser.chaseSpeed = 0
            p.laser.interested = false
            p.laser.isPersistentChaser = false
            p.laser.reigniteCooldown = 0
            p.laser.catchExciteTimer = 0
            p.laser.catchExciteCooldown = 0
        }
        recordEvent(.toyEnded("laserPointer"))
        onActiveToyChanged?()
    }

    func toggleLaserPointer() {
        if isLaserActive {
            stopLaserPointer()
        } else {
            startLaserPointer()
        }
    }

    func updateLaserPointer(dt: Double, active: [Pet]) {
        if laserGlobalQuipCooldown > 0 {
            laserGlobalQuipCooldown = max(0, laserGlobalQuipCooldown - dt)
        }
        for p in active {
            if p.laser.skidTimer > 0 {
                p.laser.skidTimer = max(0, p.laser.skidTimer - dt)
                p.laser.skidSpeed = max(0, p.laser.skidSpeed - 340 * CGFloat(dt))
            }
            if p.laser.pileupTimer > 0 {
                p.laser.pileupTimer = max(0, p.laser.pileupTimer - dt)
            }
            if p.laser.pileupCooldown > 0 {
                p.laser.pileupCooldown = max(0, p.laser.pileupCooldown - dt)
            }
            if p.laser.bonkCooldown > 0 {
                p.laser.bonkCooldown = max(0, p.laser.bonkCooldown - dt)
            }
            if p.laser.reachHopCooldown > 0 {
                p.laser.reachHopCooldown = max(0, p.laser.reachHopCooldown - dt)
            }
            if p.laser.interestRerollTimer > 0 {
                p.laser.interestRerollTimer = max(0, p.laser.interestRerollTimer - dt)
            }
            if p.laser.reigniteCooldown > 0 {
                p.laser.reigniteCooldown = max(0, p.laser.reigniteCooldown - dt)
            }
            if p.laser.catchExciteTimer > 0 {
                p.laser.catchExciteTimer = max(0, p.laser.catchExciteTimer - dt)
            }
            if p.laser.catchExciteCooldown > 0 {
                p.laser.catchExciteCooldown = max(0, p.laser.catchExciteCooldown - dt)
            }
            if p.laser.quipCooldown > 0 {
                p.laser.quipCooldown = max(0, p.laser.quipCooldown - dt)
            }
        }

        guard isLaserActive else { return }
        laserElapsed += dt

        let previousDot = laserLastDotSample ?? (laserDotInitialized ? laserDotPos : nil)
        updateLaserBeam(dt: dt)
        let dotSpeed: CGFloat
        if dt > 0.0001, let previousDot, laserDotInitialized {
            dotSpeed = hypot(laserDotPos.x - previousDot.x, laserDotPos.y - previousDot.y) / CGFloat(dt)
        } else {
            dotSpeed = 0
        }
        laserLastDotSample = laserDotInitialized ? laserDotPos : nil

        updateLaserPets(dt: dt, active: active, dotSpeed: dotSpeed)
        resolveLaserCollisions(active: active)
    }

    // MARK: - Beam & Reachable Edge Projection

    func updateLaserBeam(dt: Double) {
        let fallbackCursor = CGPoint(x: nestPos.x + nestW / 2 - 120, y: nestPos.y + nestH + 140)
        let cursor = laserCursorPos ?? lastMousePos ?? fallbackCursor
        laserCursorPos = cursor
        let screen = screenContaining(cursor)

        let penX = min(max(screen.minX + 14, cursor.x + 12), screen.maxX - 14)
        let penY = min(max(screen.minY + 14, cursor.y - 12), screen.maxY - 14)
        laserPenPos = CGPoint(x: penX, y: penY)

        guard let projection = projectLaserDot(from: cursor, on: screen) else { return }
        let surfaceChanged = !laserDotInitialized
            || projection.surface != laserDotSurface
            || projection.windowID != laserDotWindowID

        if !laserDotInitialized || surfaceChanged {
            laserDotPos = projection.point
            laserDotInitialized = true
        } else {
            let blend = dt > 0 ? CGFloat(1 - exp(-dt / 0.022)) : 1
            laserDotPos.x += (projection.point.x - laserDotPos.x) * blend
            laserDotPos.y += (projection.point.y - laserDotPos.y) * blend
        }
        laserDotSurface = projection.surface
        laserDotWindowID = projection.windowID
        laserDotSpan = projection.span

        if dt > 0 {
            if let lastTrail = laserTrail.last {
                if hypot(laserDotPos.x - lastTrail.x, laserDotPos.y - lastTrail.y) >= 10 {
                    laserTrail.append(laserDotPos)
                    if laserTrail.count > 5 { laserTrail.removeFirst() }
                }
            } else {
                laserTrail.append(laserDotPos)
            }
        }

        desktopProps.removeAll { $0.kind == .laserDot }
        desktopProps.append(DesktopProp(
            id: "laser.dot",
            kind: .laserDot,
            position: laserDotPos,
            surface: laserDotSurface,
            windowID: laserDotWindowID,
            edgeSpan: laserDotSpan,
            sourcePoint: laserPenPos,
            isActive: true
        ))
    }

    func projectLaserDot(from cursor: CGPoint, on screen: CGRect) -> LaserProjection? {
        var candidates: [(projection: LaserProjection, distance: CGFloat)] = []

        func addEdge(surface: BorderSurface, line: CGFloat, span: ClosedRange<CGFloat>, windowID: Int?, tilt: StageManagerTilt?, rect: CGRect?) {
            guard span.upperBound - span.lowerBound >= 8 else { return }
            let clampedX: CGFloat
            let clampedY: CGFloat
            if surface.isWall {
                clampedX = line
                clampedY = min(max(cursor.y, span.lowerBound), span.upperBound)
            } else {
                clampedX = min(max(cursor.x, span.lowerBound), span.upperBound)
                if surface == .floor, let tilt, let rect {
                    clampedY = tilt.topY(atX: clampedX, in: rect)
                } else {
                    clampedY = line
                }
            }
            let pt = CGPoint(x: clampedX, y: clampedY)
            let rawDist = hypot(pt.x - cursor.x, pt.y - cursor.y)
            let matchesCurrent = laserDotInitialized
                && surface == laserDotSurface
                && windowID == laserDotWindowID
            let effectiveDist = matchesCurrent ? max(0, rawDist - 28) : rawDist
            candidates.append((
                LaserProjection(point: pt, surface: surface, windowID: windowID, span: span),
                effectiveDist
            ))
        }

        // 1. Screen edges (skip internal display seams on left/right walls)
        addEdge(surface: .floor, line: screen.minY, span: (screen.minX + 4)...(screen.maxX - 4), windowID: nil, tilt: nil, rect: nil)
        addEdge(surface: .ceiling, line: screen.maxY, span: (screen.minX + 4)...(screen.maxX - 4), windowID: nil, tilt: nil, rect: nil)
        if !isDisplaySeam(at: screen.minX, height: screen.midY, direction: -1) {
            addEdge(surface: .leftWall, line: screen.minX, span: (screen.minY + 4)...(screen.maxY - 4), windowID: nil, tilt: nil, rect: nil)
        }
        if !isDisplaySeam(at: screen.maxX, height: screen.midY, direction: 1) {
            addEdge(surface: .rightWall, line: screen.maxX, span: (screen.minY + 4)...(screen.maxY - 4), windowID: nil, tilt: nil, rect: nil)
        }

        // 2. Exposed edges of visible windows
        for window in windows.values.sorted(by: { $0.id < $1.id }) {
            for surface in BorderSurface.allCases {
                let edge = PetEdge(window.rect, surface: surface, outside: true)
                for span in window.exposed[surface, default: []] {
                    addEdge(
                        surface: surface,
                        line: edge.line,
                        span: span,
                        windowID: window.id,
                        tilt: window.stageManagerTilt,
                        rect: window.rect
                    )
                }
            }
        }

        return candidates.min(by: { $0.distance < $1.distance })?.projection
    }

    // MARK: - Multi-Pet Laser Chasing & Enthusiasm Decay

    private func updateLaserPets(dt: Double, active: [Pet], dotSpeed: CGFloat) {
        guard laserDotInitialized else { return }

        for (index, p) in active.enumerated() {
            guard p.state != .returningToNest,
                  p.state != .drag,
                  dragPet !== p,
                  radialMenuPet !== p,
                  !p.isBeingPetted,
                  !p.isFainting,
                  p.weather.play == nil,
                  !isSnowballSessionParticipant(p)
            else {
                p.laser.chaseSpeed = 0
                continue
            }

            if p.laser.sessionID != laserSessionID {
                rollLaserInterest(for: p, index: index, total: active.count)
            } else {
                checkLaserReignite(for: p, dotSpeed: dotSpeed)
                if !p.laser.interested && p.laser.interestRerollTimer <= 0 {
                    considerReengagingLaser(for: p)
                }
            }

            guard p.laser.interested else {
                p.laser.chaseSpeed = 0
                continue
            }

            updateLaserEnthusiasm(for: p, dt: dt, active: active)
            guard p.laser.interested else { continue }

            if p.laser.pileupTimer > 0 || p.laser.skidTimer > 0 || p.state == .fall || p.state == .climbWindow {
                if p.laser.skidTimer <= 0 { p.laser.chaseSpeed = 0 }
                continue
            }

            if p.standingOn != nil {
                jump(p, 260)
                p.laser.chaseSpeed = 0
                continue
            }

            steerPetTowardLaser(p, dt: dt)
        }
    }

    private func rollLaserInterest(for p: Pet, index: Int, total: Int) {
        p.laser.sessionID = laserSessionID
        p.laser.gaveUp = false
        p.laser.tiredQuipDone = false
        p.laser.climbQuipDone = false
        p.laser.interestRerollTimer = 14.0

        var prob = 0.86
        switch p.personality.archetype {
        case .explorer: prob = 0.96
        case .extrovert: prob = 0.90
        case .chillDJ: prob = 0.66
        case .scholar: prob = 0.78
        default: break
        }
        if p.state == .sleep { prob -= 0.25 }
        if p.hunger == .skinny { prob -= 0.12 }
        prob = min(0.96, max(0.55, prob))

        let interested = Double.random(in: 0..<1) < prob
        p.laser.interested = interested

        if interested {
            let routes = LaserRoute.allCases
            p.laser.route = routes[index % routes.count]
            let spread = total > 1 ? CGFloat(index) - CGFloat(total - 1) / 2 : 0
            p.laser.standoffOffsetX = spread * 34 + .random(in: -8...8)

            let sizeFactor: CGFloat
            switch p.hunger {
            case .skinny: sizeFactor = 1.14
            case .normal: sizeFactor = 1.00
            case .chubby: sizeFactor = 0.86
            }
            p.laser.speedScale = min(
                1.45,
                max(0.72, sizeFactor * CGFloat(p.personality.traits.walkSpeedMul) * .random(in: 0.86...1.18))
            )
            p.laser.enthusiasm = .random(in: 0.62...1.0)
            let archetypeDecayMul: CGFloat = {
                switch p.personality.archetype {
                case .explorer: return 0.72
                case .chillDJ: return 1.55
                case .scholar: return 1.25
                default: return 1.0
                }
            }()
            let hungerDecayMul: CGFloat = p.hunger == .skinny ? 1.25 : 1.0
            p.laser.enthusiasmDecayRate = .random(in: 0.011...0.023) * archetypeDecayMul * hungerDecayMul
            let existingPersistent = pets.count { !$0.inNest && $0.laser.sessionID == laserSessionID && $0.laser.isPersistentChaser }
            let remainingPets = max(1, total - index)
            let neededPersistent = max(0, laserPersistentQuota - existingPersistent)
            let persistentChance = remainingPets <= neededPersistent ? 1.0 : (p.personality.archetype == .explorer ? 0.85 : 0.45)
            p.laser.isPersistentChaser = existingPersistent < laserPersistentQuota && Double.random(in: 0..<1) < persistentChance
            p.laser.persistentFloor = .random(in: 0.28...0.52)
            p.laser.cadencePhase = .random(in: 0..<Double(PetLaserState.sprintFrameCount))

            if p.state == .sleep {
                p.state = .idle
                p.activity = .idle
                p.stateTimer = 0.3
            }
            p.emit(.exclamation, count: 1)
            if Double.random(in: 0..<1) < 0.55 {
                let lines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["红点! 别跑!", "抓到你了!", "冲鸭!!", "哪里来的小光点?!"]
                    case .en: return ["Red dot! Wait up!", "Gotcha!", "Charge!!", "Where'd that dot come from?!"]
                    case .ja: return ["赤い点! 待て!", "捕まえた!", "突撃!!", "どこから来た光?!"]
                    }
                }()
                sayLaserQuip(p, lines)
            }
        } else {
            p.laser.chaseSpeed = 0
            if !p.laser.interestQuipDone && Double.random(in: 0..<1) < 0.50 {
                p.laser.interestQuipDone = true
                let lines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["幼稚…", "省点电~", "你自己玩吧", "无聊~"]
                    case .en: return ["Childish…", "Saving battery~", "Play by yourself", "Boring~"]
                    case .ja: return ["子どもっぽい…", "省エネモード~", "ひとりであそんで", "つまんない~"]
                    }
                }()
                sayLaserQuip(p, lines, duration: 1.8)
            }
        }
    }

    private func checkLaserReignite(for p: Pet, dotSpeed: CGFloat) {
        guard p.laser.reigniteCooldown <= 0, dotSpeed >= 35 else { return }
        guard !p.laser.interested || p.laser.enthusiasm < 0.60 else { return }

        let dx = max(0, max(p.x - laserDotPos.x, laserDotPos.x - (p.x + p.w)))
        let dy = max(0, max(p.y - laserDotPos.y, laserDotPos.y - p.top))
        let dist = hypot(dx, dy)
        guard dist < 72 else { return }

        let triggerChance = dist < 38 ? 1.0 : 0.55
        guard Double.random(in: 0..<1) < triggerChance else { return }

        p.laser.interested = true
        p.laser.gaveUp = false
        p.laser.tiredQuipDone = false
        let lowFloor: CGFloat = dist < 38 ? 0.64 : 0.52
        let highCap: CGFloat = dist < 38 ? 0.88 : 0.72
        p.laser.enthusiasm = min(1.0, max(p.laser.enthusiasm + 0.36, .random(in: lowFloor...highCap)))
        p.laser.reigniteCooldown = 3.2
        p.laser.interestRerollTimer = 14.0

        if p.state == .sleep {
            p.state = .idle
            p.activity = .idle
            p.stateTimer = 0.25
        }
        p.emit(.exclamation, count: 1)
        if p.surface == .floor && p.windowGrip == nil && p.grounded && Double.random(in: 0..<1) < 0.35 {
            jump(p, 155)
        }
        let reigniteLines: [String] = {
            switch L10n.current {
            case .zhHans: return ["咦, 扫到我了?!", "又来撩我~", "好吧再冲一把!", "别走啊红点!"]
            case .en: return ["Ooh, right past me?!", "Teasing me again~", "Alright, one more dash!", "Don't run, dot!"]
            case .ja: return ["あっ、かすった?!", "また誘うの~", "よし、もう一回!", "逃げないで赤い点!"]
            }
        }()
        sayLaserQuip(p, reigniteLines)
    }

    private func considerReengagingLaser(for p: Pet) {
        p.laser.interestRerollTimer = 10.0
        let dist = hypot(laserDotPos.x - p.cx, laserDotPos.y - p.cy)
        let threshold: Double = p.laser.gaveUp ? (dist < 48 ? 0.12 : 0.0) : max(0.08, 0.35 - laserElapsed * 0.005)
        guard Double.random(in: 0..<1) < threshold else { return }
        p.laser.interested = true
        p.laser.gaveUp = false
        p.laser.enthusiasm = .random(in: 0.42...0.58)
        p.emit(.exclamation, count: 1)
        let reengageLines: [String] = {
            switch L10n.current {
            case .zhHans: return ["咦, 又飘过来了?!", "再追最后一下…", "好吧我再去看看"]
            case .en: return ["Wait, it drifted back?!", "One last chase…", "Fine, I'll check it out"]
            case .ja: return ["あれ、また来た?!", "最後にもう一回だけ…", "しかたない、見に行くか"]
            }
        }()
        sayLaserQuip(p, reengageLines)
    }

    private func updateLaserEnthusiasm(for p: Pet, dt: Double, active: [Pet]) {
        let rate = p.laser.isPersistentChaser ? p.laser.enthusiasmDecayRate * 0.35 : p.laser.enthusiasmDecayRate
        p.laser.enthusiasm = max(0, p.laser.enthusiasm - rate * CGFloat(dt))
        if p.laser.isPersistentChaser {
            p.laser.enthusiasm = max(p.laser.persistentFloor, p.laser.enthusiasm)
        }

        if p.laser.enthusiasm < 0.52 && !p.laser.tiredQuipDone {
            p.laser.tiredQuipDone = true
            let activeChasers = active.filter { $0.laser.interested }.count
            if p.laser.isPersistentChaser && activeChasers <= 1 && laserElapsed > 18 {
                let soloLines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["怎么只剩我一个在追…", "慢点跑, 喘口气~", "其他伙伴都摆烂了吗"]
                    case .en: return ["Am I the only one left chasing…", "Slow down, breather~", "Did everyone else quit?"]
                    case .ja: return ["ボクしか追ってない…", "ちょっと休憩~", "みんなサボり?"]
                    }
                }()
                sayLaserQuip(p, soloLines)
            } else {
                let tiredLines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["跑不动了…", "呼哧呼哧…", "这红点到底吃什么长大的", "歇两秒再追…"]
                    case .en: return ["Can't run anymore…", "Huff… puff…", "What does that dot run on?!", "Catching my breath…"]
                    case .ja: return ["もう走れない…", "ぜぇぜぇ…", "この赤い点スタミナ無限?!", "ちょっと一休み…"]
                    }
                }()
                sayLaserQuip(p, tiredLines)
            }
        }

        if !p.laser.isPersistentChaser && p.laser.enthusiasm <= 0.28 {
            p.laser.interested = false
            p.laser.gaveUp = true
            p.laser.chaseSpeed = 0
            p.laser.interestRerollTimer = 18.0
            p.laser.reigniteCooldown = max(p.laser.reigniteCooldown, 1.5)
            let giveUpLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["不追了, 累趴…", "骗人的红点!", "摆烂了, 自己玩吧", "抓不到的啦~"]
                case .en: return ["I give up, wiped out…", "Rigged dot!", "Done for now~", "Impossible to catch~"]
                case .ja: return ["もうギブアップ…", "インチキな赤い点!", "もう寝る、バイバイ", "捕まるわけないよ~"]
                }
            }()
            sayLaserQuip(p, giveUpLines, duration: 2.0, priority: true)
            if p.surface == .floor && p.windowGrip == nil && Double.random(in: 0..<1) < 0.35 {
                p.state = .sleep
                p.activity = .nap
                p.stateTimer = .random(in: 12...20)
            } else {
                p.state = .idle
                p.activity = .idle
                p.stateTimer = 1.5
            }
        }
    }

    // MARK: - Multi-Route Steering (Climb / Flank / Leap)

    private func steerPetTowardLaser(_ p: Pet, dt: Double) {
        let energyMul = 0.42 + 0.58 * p.laser.enthusiasm
        let onSameSurface: Bool
        if let wid = p.windowGrip?.id {
            onSameSurface = (laserDotWindowID == wid && p.surface == laserDotSurface)
        } else {
            onSameSurface = (laserDotWindowID == nil && p.surface == laserDotSurface)
        }

        // 1. Already on the exact same surface as the laser dot
        if onSameSurface {
            let delta = p.surface.isWall ? (laserDotPos.y - p.cy) : (laserDotPos.x - p.cx)
            let baseSpeed: CGFloat = p.surface == .floor ? 195 : (p.surface.isWall ? 125 : 115)
            let targetSpeed = baseSpeed * p.laser.speedScale * energyMul

            if p.surface == .floor && p.windowGrip == nil && p.laser.chaseSpeed > 130 && p.laser.enthusiasm > 0.45 && delta * p.facing < -24 {
                triggerLaserSkid(p)
                return
            }

            if abs(delta) <= 16 && p.laser.catchExciteCooldown <= 0 {
                triggerLaserCatchExcitement(p)
            }

            if abs(delta) <= 10 {
                p.laser.chaseSpeed = 0
                p.state = .idle
                p.activity = .idle
                p.stateTimer = 0.25
                if abs(delta) > 2 && !p.surface.isWall {
                    p.facing = delta > 0 ? 1 : -1
                }
                return
            }

            p.facing = delta > 0 ? 1 : -1
            p.state = .walk
            p.activity = .walk
            p.stateTimer = 0.25
            p.laser.chaseSpeed = targetSpeed
            return
        }

        // 2. Pet is on the target window, but dot moved to another edge of the same window -> traverse around corners!
        if let wid = p.windowGrip?.id, wid == laserDotWindowID, let window = windows[wid] {
            if p.surface.isWall {
                let climbUp = laserDotSurface == .floor || (laserDotSurface != .ceiling && laserDotPos.y >= p.cy)
                p.facing = climbUp ? 1 : -1
                p.state = .walk
                p.activity = .walk
                p.stateTimer = 0.25
                p.laser.chaseSpeed = 125 * p.laser.speedScale * energyMul
                return
            } else {
                let targetX: CGFloat
                if laserDotSurface == .rightWall {
                    targetX = window.rect.minX - 6
                } else if laserDotSurface == .leftWall {
                    targetX = window.rect.maxX + 6
                } else {
                    targetX = laserDotPos.x
                }
                let dx = targetX - p.cx
                p.facing = dx >= 0 ? 1 : -1
                p.state = .walk
                p.activity = .walk
                p.stateTimer = 0.25
                p.laser.chaseSpeed = 145 * p.laser.speedScale * energyMul
                return
            }
        }

        // 3. Dot is on a window while pet is on screen floor (or on another surface)
        if let targetWID = laserDotWindowID, let targetWindow = windows[targetWID] {
            if p.surface == .floor && p.windowGrip == nil {
                if tryBoardWindowForLaser(p, window: targetWindow, energyMul: energyMul) {
                    return
                }
            } else {
                if p.windowGrip != nil, startLaserEdgeLeap(for: p, window: targetWindow, preferOppositeSide: p.laser.route == .flankClimb) {
                    p.laser.chaseSpeed = 0
                    let hopLines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["空中换窗!", "飞檐走壁~"]
                        case .en: return ["Window hop!", "Parkour~"]
                        case .ja: return ["ウィンドウ乗り換え!", "忍者ジャンプ~"]
                        }
                    }()
                    sayLaserQuip(p, hopLines)
                    return
                }
                p.laser.chaseSpeed = 0
                startFall(p)
                p.vx = (laserDotPos.x >= p.cx ? 1 : -1) * 95
                p.vy = 60
                return
            }
        }

        // 4. Dot is on a screen edge (floor / leftWall / rightWall / ceiling)
        if p.windowGrip == nil && laserDotWindowID == nil {
            if p.surface == .floor {
                let cur = screenContaining(CGPoint(x: p.cx, y: p.cy))
                let climbLeft = (laserDotSurface == .leftWall)
                    || (laserDotSurface == .ceiling && (p.laser.route == .flankClimb ? p.cx >= cur.midX : p.cx < cur.midX))
                let targetX: CGFloat
                if laserDotSurface == .leftWall || (laserDotSurface == .ceiling && climbLeft) {
                    targetX = cur.minX + 4
                } else if laserDotSurface == .rightWall || (laserDotSurface == .ceiling && !climbLeft) {
                    targetX = cur.maxX - 4
                } else {
                    targetX = laserDotPos.x + p.laser.standoffOffsetX * (p.laser.enthusiasm < 0.6 ? 0.8 : 0.35)
                }

                let deltaX = targetX - p.cx
                if abs(deltaX) > 12 {
                    p.facing = deltaX > 0 ? 1 : -1
                    p.state = .walk
                    p.activity = .walk
                    p.stateTimer = 0.25
                    p.laser.chaseSpeed = 185 * p.laser.speedScale * energyMul
                } else {
                    p.laser.chaseSpeed = 0
                    p.state = .idle
                    p.activity = .idle
                    if laserDotPos.y > p.top + 28 && p.laser.enthusiasm > 0.4 && p.laser.reachHopCooldown <= 0 {
                        p.laser.reachHopCooldown = .random(in: 1.8...3.0)
                        jump(p, 240)
                        let highLines: [String] = {
                            switch L10n.current {
                            case .zhHans: return ["太高了够不着!", "飞到天上去了?!"]
                            case .en: return ["Too high to reach!", "Did it fly away?!"]
                            case .ja: return ["高くて届かない!", "空に飛んでった?!"]
                            }
                        }()
                        sayLaserQuip(p, highLines)
                    }
                }
                return
            }

            if p.surface.isWall {
                let targetUp = (laserDotSurface == .ceiling) || (laserDotPos.y > p.cy)
                p.facing = targetUp ? 1 : -1
                p.state = .walk
                p.activity = .walk
                p.stateTimer = 0.25
                p.laser.chaseSpeed = 125 * p.laser.speedScale * energyMul
                return
            }

            if p.surface == .ceiling {
                if laserDotSurface == .floor && laserDotPos.y < p.y - 120 {
                    p.laser.chaseSpeed = 0
                    startFall(p)
                    p.vx = (laserDotPos.x >= p.cx ? 1 : -1) * 70
                    p.vy = 20
                    return
                }
                let deltaX = laserDotPos.x - p.cx
                if abs(deltaX) > 12 {
                    p.facing = deltaX > 0 ? 1 : -1
                    p.state = .walk
                    p.activity = .walk
                    p.stateTimer = 0.25
                    p.laser.chaseSpeed = 115 * p.laser.speedScale * energyMul
                } else {
                    p.laser.chaseSpeed = 0
                    p.state = .idle
                    p.activity = .idle
                }
                return
            }
        }

        // 5. Fallback: dot moved from a window back to screen floor while pet is still on that window
        p.laser.chaseSpeed = 0
        startFall(p)
        p.vx = (laserDotPos.x >= p.cx ? 1 : -1) * 90
        p.vy = 60
    }

    private func tryBoardWindowForLaser(_ p: Pet, window: WindowOutline, energyMul: CGFloat) -> Bool {
        let sideCandidates: [(surface: BorderSurface, edge: PetEdge, span: ClosedRange<CGFloat>, boardX: CGFloat)] = [BorderSurface.rightWall, .leftWall].compactMap { surface in
            guard let span = window.exposed[surface, default: []].min(by: { $0.lowerBound < $1.lowerBound }),
                  span.upperBound - span.lowerBound >= 16 else { return nil }
            let edge = PetEdge(window.rect, surface: surface, outside: true)
            let bx = edge.center(at: span.lowerBound, width: p.w, height: p.h).x
            return (surface, edge, span, bx)
        }

        // Low-hanging / floor-touching window wall -> run to wall side & climb straight up!
        let climbable = sideCandidates.filter { $0.span.lowerBound <= p.top + 46 }
        if !climbable.isEmpty && p.laser.route != .hopper {
            let chosen: (surface: BorderSurface, edge: PetEdge, span: ClosedRange<CGFloat>, boardX: CGFloat)
            if p.laser.route == .flankClimb && climbable.count > 1 {
                chosen = climbable.max { abs($0.boardX - laserDotPos.x) < abs($1.boardX - laserDotPos.x) } ?? climbable[0]
            } else {
                chosen = climbable.min { abs($0.boardX - p.cx) < abs($1.boardX - p.cx) } ?? climbable[0]
            }

            if abs(p.cx - chosen.boardX) <= 24 {
                let startY = max(chosen.span.lowerBound + 2, min(chosen.span.upperBound - 2, max(p.cy, chosen.span.lowerBound + 4)))
                let grip = WindowGrip(id: window.id, surface: chosen.surface, offset: startY - chosen.edge.span.lowerBound)
                attachPet(p, to: EdgeAttachment(edge: chosen.edge, position: startY, facing: 1, grip: grip))
                p.laser.chaseSpeed = 125 * p.laser.speedScale * energyMul
                if !p.laser.climbQuipDone {
                    p.laser.climbQuipDone = true
                    let climbLines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["爬上去抓你!", "走窗户捷径~", "看我飞檐走壁!"]
                        case .en: return ["Climbing up to getcha!", "Window shortcut~", "Wall-climb mode!"]
                        case .ja: return ["登って捕まえる!", "ウィンドウ近道~", "壁登りアタック!"]
                        }
                    }()
                    sayLaserQuip(p, climbLines)
                }
                return true
            }

            let dx = chosen.boardX - p.cx
            p.facing = dx >= 0 ? 1 : -1
            p.state = .walk
            p.activity = .walk
            p.stateTimer = 0.25
            p.laser.chaseSpeed = 185 * p.laser.speedScale * energyMul
            return true
        }

        // Floating window -> try directed leap (after stepping out from directly underneath if needed)
        if p.laser.enthusiasm > 0.36 && p.laser.reachHopCooldown <= 0 {
            if startLaserEdgeLeap(for: p, window: window, preferOppositeSide: p.laser.route == .flankClimb) {
                p.laser.chaseSpeed = 0
                let leapLines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["看我飞扑!", "起飞抓红点!", "嘿咻—跳!"]
                    case .en: return ["Pounce!", "Liftoff for the dot!", "Super jump!"]
                    case .ja: return ["とびかかるよ!", "赤い点へジャンプ!", "そーれっ!"]
                    }
                }()
                sayLaserQuip(p, leapLines)
                return true
            }
        }

        let cur = screenContaining(CGPoint(x: p.cx, y: p.cy))
        let underWindow = window.rect.minY > p.top + 6
            && window.rect.minY - cur.minY < 235
            && p.cx >= window.rect.minX - 6 && p.cx <= window.rect.maxX + 6
        let desiredX: CGFloat
        if underWindow {
            let leftClear = window.rect.minX - p.w * 0.85
            let rightClear = window.rect.maxX + p.w * 0.85
            if p.laser.route == .flankClimb {
                desiredX = abs(p.cx - leftClear) >= abs(p.cx - rightClear) ? leftClear : rightClear
            } else {
                desiredX = abs(p.cx - leftClear) <= abs(p.cx - rightClear) ? leftClear : rightClear
            }
        } else {
            desiredX = min(max(cur.minX + p.w * 0.6, laserDotPos.x + p.laser.standoffOffsetX), cur.maxX - p.w * 0.6)
        }

        let deltaX = desiredX - p.cx
        if abs(deltaX) > 14 {
            p.facing = deltaX > 0 ? 1 : -1
            p.state = .walk
            p.activity = .walk
            p.stateTimer = 0.25
            p.laser.chaseSpeed = 175 * p.laser.speedScale * energyMul
        } else {
            p.laser.chaseSpeed = 0
            p.state = .idle
            p.activity = .idle
            p.stateTimer = 0.25
            if laserDotPos.y > p.top + 24 && p.laser.enthusiasm > 0.38 && p.laser.reachHopCooldown <= 0 {
                p.laser.reachHopCooldown = .random(in: 1.5...2.7)
                if !startLaserEdgeLeap(for: p, window: window, preferOppositeSide: p.laser.route == .flankClimb) {
                    jump(p, 240)
                    let almostLines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["差一点就够到了!", "快下来呀红点~", "这窗口好高…"]
                        case .en: return ["So close!", "Come down, dot~", "Tall window…"]
                        case .ja: return ["あと少しだったのに!", "降りてきて赤い点~", "高いウィンドウだ…"]
                        }
                    }()
                    sayLaserQuip(p, almostLines)
                } else {
                    let leapLines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["看我飞扑!", "起飞抓红点!"]
                        case .en: return ["Pounce!", "Liftoff!"]
                        case .ja: return ["とびかかるよ!", "ジャンプ!"]
                        }
                    }()
                    sayLaserQuip(p, leapLines)
                }
            }
        }
        return true
    }

    // MARK: - Skids, Bonks, Catch Excitement, Pileups & Quips

    private func triggerLaserCatchExcitement(_ p: Pet) {
        p.laser.catchExciteTimer = 0.85
        p.laser.catchExciteCooldown = .random(in: 2.4...3.6)
        p.laser.catchSurprisePhase = Bool.random()
        p.emit(.star, count: 2)
        p.emit(.heart, count: 1)
        p.petSquish = max(p.petSquish, 0.20)
        p.petSquishVel = 1.8
        if p.surface == .floor {
            p.petTickleShakeTimer = max(p.petTickleShakeTimer, 0.24)
            if p.windowGrip == nil && p.grounded && Double.random(in: 0..<1) < 0.35 {
                jump(p, 185)
            }
        }
        let catchLines: [String] = {
            switch L10n.current {
            case .zhHans: return ["抓到了!!", "按住啦!!", "诶? 怎么空空的?!", "好耶! 踩住小光点了!"]
            case .en: return ["Caught it!!", "Pinned it!!", "Huh? Nothing under my paws?!", "Yes! Stepped on the dot!"]
            case .ja: return ["捕まえた!!", "押さえた!!", "あれ? なにもない?!", "やった! 光を踏んだよ!"]
            }
        }()
        sayLaserQuip(p, catchLines)
        recordEvent(.laserCaught(petID: p.def.id))
    }

    private func triggerLaserSkid(_ p: Pet) {
        p.laser.skidTimer = PetLaserState.skidDuration
        p.laser.skidDirection = p.facing
        p.laser.skidSpeed = min(155, max(85, p.laser.chaseSpeed * 0.72))
        p.laser.chaseSpeed = 0
        p.state = .idle
        p.activity = .idle
        p.emit(.sweat, count: 1)
        if Double.random(in: 0..<1) < 0.45 {
            let skidLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["急刹车!", "脚底打滑啦!", "诶诶刹不住~"]
                case .en: return ["Hard brake!", "Slipping!", "Whoa, can't stop~"]
                case .ja: return ["急ブレーキ!", "足が滑る!", "と、止まらない~"]
                }
            }()
            sayLaserQuip(p, skidLines)
        }
    }

    func handleFloorLaserSkidBounds(_ p: Pet) {
        let cur = screenContaining(CGPoint(x: p.cx, y: p.y + 4))
        if p.x <= cur.minX && neighborScreen(from: cur, dir: -1) == nil {
            p.x = cur.minX
            if p.laser.skidSpeed > 55 && p.laser.bonkCooldown <= 0 {
                triggerLaserWallBonk(p, pushDir: 1)
            } else {
                p.laser.skidTimer = 0
                p.laser.skidSpeed = 0
            }
        } else if p.x + p.w >= cur.maxX && neighborScreen(from: cur, dir: 1) == nil {
            p.x = cur.maxX - p.w
            if p.laser.skidSpeed > 55 && p.laser.bonkCooldown <= 0 {
                triggerLaserWallBonk(p, pushDir: -1)
            } else {
                p.laser.skidTimer = 0
                p.laser.skidSpeed = 0
            }
        }
    }

    func triggerLaserWallBonk(_ p: Pet, pushDir: CGFloat) {
        p.laser.skidTimer = 0
        p.laser.skidSpeed = 0
        p.laser.chaseSpeed = 0
        p.laser.pileupTimer = 0.70
        p.laser.pileupCooldown = 2.4
        p.laser.bonkCooldown = 1.6
        p.petSquish = 0.30
        p.petSquishVel = 2.2
        p.reaction = (.dizzy, t + 0.70)
        p.emit(.star, count: 3)
        let bonkLines: [String] = {
            switch L10n.current {
            case .zhHans: return ["哎哟!", "撞墙啦!", "刹不住!"]
            case .en: return ["Ouch!", "Wall bonk!", "No brakes!"]
            case .ja: return ["いたっ!", "壁にゴツン!", "止まれない!"]
            }
        }()
        sayLaserQuip(p, bonkLines, duration: 1.5, priority: true)
        startFall(p)
        p.vx = pushDir * 80
        p.vy = 145
        p.facing = -pushDir
        recordEvent(.petWallBonk(petID: p.def.id))
    }

    private func resolveLaserCollisions(active: [Pet]) {
        let floorPets = active.filter {
            $0.surface == .floor && $0.grounded && $0.windowGrip == nil && $0.standingOn == nil
        }
        guard floorPets.count >= 2 else { return }

        for i in 0..<floorPets.count {
            let a = floorPets[i]
            guard (a.laser.chaseSpeed > 135 || a.laser.skidTimer > 0),
                  a.laser.pileupTimer <= 0,
                  a.laser.pileupCooldown <= 0 else { continue }
            for j in 0..<floorPets.count where j != i {
                let b = floorPets[j]
                guard b.laser.pileupTimer <= 0.35, b.laser.pileupCooldown <= 0 else { continue }
                guard abs(a.y - b.y) < 16 else { continue }
                let threshold = (a.w + b.w) * 0.42
                guard abs(a.cx - b.cx) < threshold else { continue }

                let aDir = a.laser.skidTimer > 0 ? a.laser.skidDirection : a.facing
                let approaching = (b.cx - a.cx) * aDir > 0
                let bCrowded = b.laser.skidTimer > 0 || b.laser.pileupTimer > 0 || abs(b.cx - laserDotPos.x) < 68
                guard approaching && bCrowded else { continue }

                let pushDir: CGFloat = a.cx <= b.cx ? -1 : 1
                let aLines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["追尾啦!", "刹不住!", "撞成一团!"]
                    case .en: return ["Fender bender!", "Can't brake!", "Pileup!"]
                    case .ja: return ["追突した!", "ブレーキ効かない!", "ぐちゃっ!"]
                    }
                }()
                let bLines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["哎呀!", "压扁了!", "头好晕~"]
                    case .en: return ["Yikes!", "Squished!", "So dizzy~"]
                    case .ja: return ["うわっ!", "つぶれた!", "目が回る~"]
                    }
                }()
                applyLaserPileup(a, pushDir: pushDir, message: pickRandom(aLines))
                applyLaserPileup(b, pushDir: -pushDir, message: pickRandom(bLines))
                recordEvent(.laserPileup(petIDs: [a.def.id, b.def.id]))
                break
            }
        }
    }

    private func applyLaserPileup(_ p: Pet, pushDir: CGFloat, message: String) {
        p.laser.skidTimer = 0
        p.laser.skidSpeed = 0
        p.laser.chaseSpeed = 0
        p.laser.pileupTimer = PetLaserState.pileupDuration
        p.laser.pileupCooldown = 2.4
        p.petSquish = 0.32
        p.petSquishVel = 2.4
        p.reaction = (.dizzy, t + PetLaserState.pileupDuration)
        p.emit(.star, count: 3)
        p.laser.quipCooldown = 2.4
        p.say(message, 1.6)
        startFall(p)
        p.vx = pushDir * .random(in: 75...115)
        p.vy = .random(in: 130...175)
    }

    private func sayLaserQuip(_ p: Pet, _ lines: [String], duration: Double = 1.9, priority: Bool = false) {
        guard let line = lines.randomElement() else { return }
        if !priority {
            guard p.bubble == nil, p.laser.quipCooldown <= 0, laserGlobalQuipCooldown <= 0 else { return }
        }
        p.say(line, duration)
        p.laser.quipCooldown = priority ? 2.6 : .random(in: 4.5...7.5)
        laserGlobalQuipCooldown = priority ? 0.6 : 1.4
    }
}
