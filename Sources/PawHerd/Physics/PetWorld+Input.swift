import AppKit

extension PetWorld {

    // MARK: - 小窝向上展开卡片布局与命中检测（全局坐标）

    func stackCardRect(index: Int, total: Int) -> CGRect {
        let s = screenContaining(nestPos)
        let cardX = min(max(s.minX + 10, nestPos.x + nestW - stackCardW), s.maxX - stackCardW - 10)
        let baseTop = nestPos.y + nestContentH + 24
        let targetY = baseTop + CGFloat(index) * (stackCardH + stackGap)
        let p = expandProgress
        let eased = 1 - pow(1 - p, 3)
        let curY = nestPos.y + (targetY - nestPos.y) * eased
        return CGRect(x: cardX, y: curY, width: stackCardW, height: stackCardH)
    }

    func playBtnRect(in card: CGRect) -> CGRect {
        CGRect(x: card.minX + 60, y: card.minY + 6, width: 92, height: 21)
    }

    func launchBtnRect(in card: CGRect) -> CGRect {
        CGRect(x: card.minX + 158, y: card.minY + 6, width: 96, height: 21)
    }

    // MARK: - 右键像素环形操作菜单布局与交互

    func radialActions(for p: Pet) -> [(action: PetRadialAction, title: String)] {
        var items: [(PetRadialAction, String)] = []
        if p.mode != .auto {
            items.append((.resetAuto, L10n.radialAutoFollow))
        }
        if cabinEnv.desktopAtmosphereEnabled {
            switch cabinEnv.weather {
            case .rain: items.append((.splash, L10n.radialSplash))
            case .wind: items.append((.chaseLeaf, L10n.radialChaseLeaf))
            case .sunny: items.append((.sunbathe, L10n.radialSunbathe))
            case .snow: items.append((.snowballPlay, L10n.radialSnowball))
            }
        }
        items.append((.forceSleep, L10n.radialSleepInNest))
        return items
    }

    func radialButtons(for p: Pet) -> [PetRadialButton] {
        let items = radialActions(for: p)
        guard !items.isEmpty else { return [] }

        let screen = screenContaining(CGPoint(x: p.cx, y: p.cy))
        let halfBtn = PetRadialArtwork.buttonSize / 2 + PetRadialArtwork.pixel
        let targetRadius = max(p.w, p.h) * 0.5 + 52
        let tNorm = min(1, max(0, radialProgress))
        let eased = 1 - pow(1 - tNorm, 3)
        let radius = targetRadius * eased

        // 边缘自适应：按宠物所在边框或距屏幕边缘的距离自动翻转半弧方向
        let baseAngle: CGFloat
        if p.surface == .ceiling || p.top > screen.maxY - 116 {
            baseAngle = -.pi / 2
        } else if p.surface == .leftWall || p.x < screen.minX + 86 {
            baseAngle = 0
        } else if p.surface == .rightWall || p.x + p.w > screen.maxX - 86 {
            baseAngle = .pi
        } else {
            baseAngle = .pi / 2
        }

        let spanDegrees: CGFloat
        switch items.count {
        case 1: spanDegrees = 0
        case 2: spanDegrees = 86
        case 3: spanDegrees = 128
        default: spanDegrees = 160
        }
        let span = spanDegrees * .pi / 180
        let anchor = CGPoint(x: p.cx, y: p.cy + (baseAngle == .pi / 2 ? 10 : (baseAngle == -.pi / 2 ? -10 : 0)))

        return items.enumerated().map { idx, item in
            let angle: CGFloat
            if items.count == 1 {
                angle = baseAngle
            } else {
                let ratio = CGFloat(idx) / CGFloat(items.count - 1)
                let offset = (0.5 - ratio) * span
                angle = baseAngle + offset
            }
            var cx = anchor.x + cos(angle) * radius
            var cy = anchor.y + sin(angle) * radius
            let pad = halfBtn + 6
            cx = min(max(screen.minX + pad, cx), screen.maxX - pad)
            cy = min(max(screen.minY + pad, cy), screen.maxY - pad)
            let rect = CGRect(x: cx - halfBtn, y: cy - halfBtn, width: halfBtn * 2, height: halfBtn * 2)
            return PetRadialButton(action: item.action, title: item.title, center: CGPoint(x: cx, y: cy), rect: rect)
        }
    }

    func nestRadialButtons() -> [PetRadialButton] {
        let items: [(PetRadialAction, String)]
        switch nestRadialSubmenu {
        case .root:
            items = [
                (.toyBox, L10n.radialToyBox),
                (.letAllOut, L10n.radialLetAllOut),
                (.sleepAllInNest, L10n.radialSleepAll),
                (.resetAllAuto, L10n.radialResetAllAuto),
            ]
        case .toyBox:
            items = [
                (.radialBack, L10n.radialBack),
                (.laserPointer, isLaserActive ? L10n.radialExitLaser : L10n.radialLaserPointer),
                (.hideAndSeek, isHideAndSeekActive ? L10n.radialExitHideAndSeek : L10n.radialHideAndSeek),
                (.petPinball, isPetPinballActive ? L10n.radialExitPetPinball : L10n.radialPetPinball),
                (.slingshotDefense, isSlingshotDefenseActive ? L10n.radialExitSlingshotDefense : L10n.radialSlingshotDefense),
            ]
        case .pinballModes:
            items = [
                (.radialBack, L10n.radialBack),
                (.pinballAllHands, L10n.radialPinballAllHands),
                (.pinballLastPaw, L10n.radialPinballLastPaw),
            ]
        }
        let anchor = CGPoint(x: nestPos.x + nestW / 2, y: nestPos.y + nestH)
        let screen = screenContaining(anchor)
        let halfBtn = PetRadialArtwork.buttonSize / 2 + PetRadialArtwork.pixel
        let pad = halfBtn + 6
        let isSubmenu = nestRadialSubmenu != .root
        let targetRadius: CGFloat = isSubmenu ? 90 : (max(nestW, nestH) * 0.5 + 58)
        let tNorm = min(1, max(0, radialProgress))
        let radius = targetRadius * (1 - pow(1 - tNorm, 3))
        let spanDegrees: CGFloat = nestRadialSubmenu == .toyBox ? 146 : (nestRadialSubmenu == .pinballModes ? 116 : 114)
        let span = spanDegrees * .pi / 180

        var baseAngle: CGFloat = .pi / 2
        let rightCos = (screen.maxX - pad - anchor.x) / max(1, targetRadius)
        let leftCos = (anchor.x - (screen.minX + pad)) / max(1, targetRadius)
        if rightCos < cos(.pi / 2 - span / 2) {
            let minAngle = acos(min(1, max(-1, rightCos)))
            baseAngle = min(minAngle + span / 2, .pi - 0.14 - span / 2)
        } else if leftCos < cos(.pi / 2 - span / 2) {
            let minLeftAngle = acos(min(1, max(-1, leftCos)))
            baseAngle = max(.pi - minLeftAngle - span / 2, 0.14 + span / 2)
        }

        return items.enumerated().map { idx, item in
            let ratio = items.count > 1 ? CGFloat(idx) / CGFloat(items.count - 1) : 0.5
            let angle = baseAngle + (0.5 - ratio) * span
            var cx = anchor.x + cos(angle) * radius
            var cy = anchor.y + sin(angle) * radius
            cx = min(max(screen.minX + pad, cx), screen.maxX - pad)
            cy = min(max(screen.minY + pad, cy), screen.maxY - pad)
            let rect = CGRect(x: cx - halfBtn, y: cy - halfBtn, width: halfBtn * 2, height: halfBtn * 2)
            return PetRadialButton(action: item.0, title: item.1, center: CGPoint(x: cx, y: cy), rect: rect)
        }
    }

    func activeToyExitButton() -> PetRadialButton? {
        guard hasActiveToy, !radialMenuNest else { return nil }
        if isPetPinballActive && (pinballPhase == .intro || pinballPhase == .playing) {
            return nil
        }
        let screen = screenContaining(nestPos)
        let halfBtn = PetRadialArtwork.buttonSize / 2 + PetRadialArtwork.pixel
        let pad = halfBtn + 6
        var center = CGPoint(x: nestPos.x + nestW / 2, y: nestPos.y + nestH + 34)
        if isSlingshotDefenseActive {
            center.x += (center.x > screen.midX ? -1 : 1) * (nestW / 2 + pad + 8)
            center.y = nestPos.y + nestH + 6
        }
        let cx = min(max(screen.minX + pad, center.x), screen.maxX - pad)
        let cy = min(max(screen.minY + pad, center.y), screen.maxY - pad - 28)
        let rect = CGRect(x: cx - halfBtn, y: cy - halfBtn, width: halfBtn * 2, height: halfBtn * 2)
        let title: String
        if isHideAndSeekActive {
            title = L10n.exitHideAndSeekButton
        } else if isPetPinballActive {
            title = L10n.exitPetPinballButton
        } else if isSlingshotDefenseActive {
            title = L10n.exitSlingshotDefenseButton
        } else {
            title = L10n.exitLaserButton
        }
        return PetRadialButton(action: .exitToy, title: title, center: CGPoint(x: cx, y: cy), rect: rect)
    }

    func openRadialMenu(for p: Pet) {
        nestExpanded = false
        if radialMenuPet === p {
            closeRadialMenu()
            return
        }
        radialMenuPet = p
        radialMenuNest = false
        nestRadialSubmenu = .root
        radialProgress = 0.08
        hoveredRadialAction = nil
        pressedRadialAction = nil
    }

    func openNestRadialMenu() {
        if radialMenuNest {
            closeRadialMenu()
            return
        }
        nestExpanded = false
        radialMenuPet = nil
        radialMenuNest = true
        nestRadialSubmenu = .root
        radialProgress = 0.08
        hoveredRadialAction = nil
        pressedRadialAction = nil
    }

    func closeRadialMenu() {
        radialMenuPet = nil
        radialMenuNest = false
        nestRadialSubmenu = .root
        radialProgress = 0
        hoveredRadialAction = nil
        pressedRadialAction = nil
    }

    func isPointInRadialMenu(_ pt: CGPoint) -> Bool {
        if let p = radialMenuPet {
            if p.rect.insetBy(dx: -8, dy: -8).contains(pt) { return true }
            return radialButtons(for: p).contains { $0.rect.insetBy(dx: -4, dy: -4).contains(pt) }
        }
        guard radialMenuNest else { return false }
        return nestHitRect.insetBy(dx: -8, dy: -8).contains(pt)
            || nestRadialButtons().contains { $0.rect.insetBy(dx: -4, dy: -4).contains(pt) }
    }

    func handleRightMouseDown(globalPt pt: CGPoint) {
        updateHover(globalMouse: pt)
        if hoveredNest {
            openNestRadialMenu()
        } else if let p = hoveredPet {
            openRadialMenu(for: p)
        } else {
            closeRadialMenu()
        }
    }

    func performRadialAction(_ action: PetRadialAction, on p: Pet) {
        closeRadialMenu()
        switch action {
        case .poke:
            clickPet(p)
        case .forceSleep:
            forceBackToNest(p)
        case .resetAuto:
            restoreAutomaticPresence(p)
        case .splash, .chaseLeaf, .sunbathe:
            triggerWeatherPlay(action, for: p)
        case .snowballPlay:
            triggerManualSnowballPlay(for: p)
        case .toyBox, .laserPointer, .hideAndSeek, .petPinball, .slingshotDefense, .pinballAllHands, .pinballLastPaw, .radialBack, .exitToy,
             .letAllOut, .sleepAllInNest, .resetAllAuto:
            break
        }
    }

    func performNestRadialAction(_ action: PetRadialAction) {
        switch action {
        case .toyBox:
            nestRadialSubmenu = .toyBox
            radialProgress = 0.18
            hoveredRadialAction = nil
            pressedRadialAction = nil
        case .radialBack:
            nestRadialSubmenu = nestRadialSubmenu == .pinballModes ? .toyBox : .root
            radialProgress = 0.18
            hoveredRadialAction = nil
            pressedRadialAction = nil
        case .laserPointer:
            closeRadialMenu()
            toggleLaserPointer()
        case .hideAndSeek:
            closeRadialMenu()
            toggleHideAndSeek()
        case .petPinball:
            if isPetPinballActive {
                closeRadialMenu()
                stopPetPinball()
            } else {
                nestRadialSubmenu = .pinballModes
                radialProgress = 0.18
                hoveredRadialAction = nil
                pressedRadialAction = nil
            }
        case .slingshotDefense:
            closeRadialMenu()
            toggleSlingshotDefense()
        case .pinballAllHands:
            let nestCenter = CGPoint(x: nestPos.x + nestW / 2, y: nestPos.y + nestH / 2)
            closeRadialMenu()
            startPetPinball(modeOverride: .allHands, preferredPoint: nestCenter)
        case .pinballLastPaw:
            let nestCenter = CGPoint(x: nestPos.x + nestW / 2, y: nestPos.y + nestH / 2)
            closeRadialMenu()
            startPetPinball(modeOverride: .lastPaw, preferredPoint: nestCenter)
        case .exitToy:
            closeRadialMenu()
            stopActiveToy()
        case .letAllOut:
            closeRadialMenu()
            onLetAllOut?()
        case .sleepAllInNest:
            closeRadialMenu()
            onSleepAllInNest?()
        case .resetAllAuto:
            closeRadialMenu()
            onResetAllAuto?()
        case .poke, .forceSleep, .resetAuto, .snowballPlay, .splash, .chaseLeaf, .sunbathe:
            closeRadialMenu()
        }
    }

    // MARK: - 悬停、摸头与戳一戳互动

    func updateHover(globalMouse pt: CGPoint, modifiers: NSEvent.ModifierFlags = NSEvent.modifierFlags) {
        if lastMousePos != pt { cursorMovedAt = t }
        if isLaserActive { laserCursorPos = pt }
        defer { lastMousePos = pt }
        hoveredPet = nil
        hoveredNest = false
        hoveredStackPet = nil
        hoveredStackAction = .none
        hoveredRadialAction = nil
        hoveredExitToyButton = false
        hoveredHideCoverID = nil
        hoveredHideHudHelp = false
        hoveredHideSummaryCard = false
        hoveredHideSummaryAction = nil
        hoveredPinballHudExit = false
        hoveredPinballHudHelp = false
        hoveredPinballSummaryCard = false
        hoveredPinballSummaryAction = nil
        hoveredSlingshotAim = false
        hoveredSlingshotHudExit = false
        hoveredSlingshotHudHelp = false
        hoveredSlingshotSummaryCard = false
        hoveredSlingshotSummaryAction = nil

        if let menuPet = radialMenuPet, radialProgress > 0.2 {
            if let btn = radialButtons(for: menuPet).first(where: { $0.rect.insetBy(dx: -3, dy: -3).contains(pt) }) {
                hoveredRadialAction = btn.action
                return
            }
        } else if radialMenuNest, radialProgress > 0.2 {
            if let btn = nestRadialButtons().first(where: { $0.rect.insetBy(dx: -3, dy: -3).contains(pt) }) {
                hoveredRadialAction = btn.action
                return
            }
        }

        if let exitBtn = activeToyExitButton(), exitBtn.rect.insetBy(dx: -4, dy: -4).contains(pt) {
            hoveredExitToyButton = true
            return
        }

        if expandProgress > 0.5 {
            let sleepers = sleepingPets
            for (i, sp) in sleepers.enumerated() {
                let r = stackCardRect(index: i, total: sleepers.count)
                if r.contains(pt) {
                    hoveredStackPet = sp
                    if launchBtnRect(in: r).contains(pt) {
                        hoveredStackAction = .launchApp
                    } else {
                        hoveredStackAction = .playOnly
                    }
                    return
                }
            }
        }
        hoveredSlingshotAim = canAimSlingshot(at: pt, modifiers: modifiers)
        if nestHitRect.contains(pt) {
            hoveredNest = true
            return
        }
        if isHideAndSeekActive && (hideSeekPhase == .hiding || hideSeekPhase == .seeking || hideSeekPhase == .summary) {
            _ = updateHideAndSeekHover(at: pt)
            if hoveredHideHudHelp { return }
        }
        if isPetPinballActive {
            let consumed = updatePetPinballHover(at: pt)
            if pinballPhase == .intro || pinballPhase == .playing {
                return
            }
            if consumed {
                return
            }
        }
        if isSlingshotDefenseActive {
            let consumed = updateSlingshotDefenseHover(at: pt)
            if slingshotPhase == .intro || slingshotPhase == .playing {
                return
            }
            if consumed {
                return
            }
        }
        if pets.contains(where: { !$0.inNest }) {
            fillSortedActivePets(into: &activeScratch)
            if isHideAndSeekActive && hideSeekPhase == .seeking {
                hoveredPet = activeScratch.last { isPointHittingHidePet($0, at: pt) }
            } else {
                hoveredPet = activeScratch.last {
                    $0.rect.insetBy(dx: -5, dy: -5).contains(pt)
                }
            }
        }
        if !isHideAndSeekActive && !isMiniGameGuidePaused {
            updatePetting(globalMouse: pt)
        }
    }

    func updatePetting(globalMouse pt: CGPoint) {
        guard !isDragging, !radialMenuOpen, !nestExpanded,
              let prev = lastMousePos,
              let p = hoveredPet, p.grounded, p.petCooldown <= 0 else { return }
        let dx = pt.x - prev.x
        let dy = pt.y - prev.y
        let dist = hypot(dx, dy)
        guard dist >= 1.2, dist < 120 else { return }

        let dir: CGFloat = abs(dx) > 1.0 ? (dx > 0 ? 1 : -1) : 0
        let reversed = dir != 0 && p.petLastRubDir != 0 && dir != p.petLastRubDir
        if reversed {
            // 来回摩擦时给予额外灵敏度奖励，避免单向扫过误触发
            p.petRubAccum += 14
        }
        if dir != 0 { p.petLastRubDir = dir }
        p.petRubAccum += dist

        guard p.isBeingPetted || p.petRubAccum >= 26 else { return }
        let justStarted = !p.isBeingPetted
        if justStarted { p.reaction = nil }

        // 1. 初触随机情绪判定：傲娇生气跑开 / 害羞躲半步 / 常规享受
        if justStarted && !p.petRollResolved {
            p.petRollResolved = true
            p.petPatience = .random(in: p.personality.traits.petPatienceRange)
            let roll = Double.random(in: 0..<1)
            let angryChance = (p.working || p.hunger == .skinny) ? 0.20 : 0.13
            if roll < angryChance {
                triggerAngryFlee(p, awayFrom: pt)
                return
            } else if roll < angryChance + 0.08 {
                triggerShyStep(p, awayFrom: pt)
                return
            }
        }

        // 2. 持续揉搓过头 -> 耐心耗尽，傲娇生气加速跑开
        if p.petHoldDuration >= p.petPatience {
            triggerAngryFlee(p, awayFrom: pt)
            return
        }

        // 3. 高频快速摩擦 -> 挠痒痒大笑原地连跳
        if p.petHoldDuration > 0.35 && (dist > 18 || (reversed && dist > 10)) && Double.random(in: 0..<1) < 0.06 {
            triggerTickleLaugh(p)
            return
        }

        // 4. 持续轻抚超过 1.6s 且不忙碌 -> 有概率摸到犯困当场坐下打盹
        if p.petHoldDuration > 1.6 && !p.working && p.state != .sleep && Double.random(in: 0..<1) < 0.008 {
            triggerPetSleep(p)
            return
        }

        // 5. 常规享受：闭眼揉扁 + 粉色爱心 + 治愈气泡
        p.pettingTimer = 0.28
        if justStarted || p.petHeartCooldown <= 0 {
            p.hearts(justStarted ? 2 : 1)
            p.petHeartCooldown = 0.42
        }
        if (justStarted || p.petQuipCooldown <= 0) && p.bubble == nil {
            p.say(pickRandom(pettingLines), 2.0)
            p.petQuipCooldown = 2.8
        }
    }

    func clickPet(_ p: Pet) {
        endWeatherPlay(p)
        guard p.state != .returningToNest, !hasPassenger(p) else {
            p.hearts(4)
            return
        }
        p.reaction = (.happy, t + 0.65)
        let wasSleepingOrIdle = (p.state == .sleep || (p.state == .idle && p.activity == .idle))
        if p.state == .sleep { p.state = .idle; p.stateTimer = 2 }
        if p.surface != .floor {
            p.hearts(4)
            if startEdgeLeap(p, automatic: false) { return }
            startFall(p)
            p.vx = .random(in: -80...80)
            p.vy = 180
            return
        }

        // 连戳统计：2 秒内连戳累加，第 3 次起必触发嫌弃/生气加速跑开
        if t - p.lastPokeTime <= 2.0 {
            p.pokeComboCount += 1
        } else {
            p.pokeComboCount = 1
        }
        p.lastPokeTime = t

        let mousePt = lastMousePos ?? CGPoint(x: p.cx - p.facing * 20, y: p.cy)
        if p.pokeComboCount >= 3 {
            p.pokeComboCount = 0
            triggerPokeAngry(p, awayFrom: mousePt)
            return
        }

        // 戳一戳专属随机反应池（打盹/发呆时惊吓概率翻倍）
        let roll = Double.random(in: 0..<1)
        let angryP = 0.10
        let startleP = wasSleepingOrIdle ? 0.32 : 0.18
        let spinP = 0.15
        let faintP = 0.12

        if roll < angryP {
            p.pokeComboCount = 0
            triggerPokeAngry(p, awayFrom: mousePt)
        } else if roll < angryP + startleP {
            p.resetPetting()
            p.emit(.sweat, count: 2)
            p.say(pickRandom(pokeStartleLines), 2.0)
            p.reaction = (.surprised, t + 0.65)
            p.pokeStartledLook = true
            jump(p, 430)
        } else if roll < angryP + startleP + spinP {
            p.resetPetting()
            p.emit(.star, count: 3)
            p.say(pickRandom(pokeSpinLines), 2.0)
            p.reaction = (.dizzy, t + 0.66)
            p.pokeSpinTimer = 0.66
            p.pokeSpinFlipTimer = 0.11
            jump(p, 260)
        } else if roll < angryP + startleP + spinP + faintP {
            p.resetPetting()
            p.pokeFaintTimer = 1.5
            p.petSquishVel = 2.6
            p.emit(.star, count: 2)
            p.say(pickRandom(pokeFaintLines), 2.2)
        } else {
            p.hearts(4)
            if p.bubble == nil && Double.random(in: 0..<1) < 0.45 {
                p.say(pickRandom(pokeHappyLines), 1.8)
            }
            if startEdgeLeap(p, automatic: false) { return }
            jump(p, 310)
        }
    }

    func triggerPokeAngry(_ p: Pet, awayFrom pt: CGPoint) {
        triggerAngryFlee(p, awayFrom: pt)
        p.say(pickRandom(pokeAngryLines), 2.0)
    }

    func triggerAngryFlee(_ p: Pet, awayFrom pt: CGPoint) {
        p.resetPetting()
        p.petSquish = 0
        p.petSquishVel = -2.2
        p.petCooldown = 3.2
        p.reaction = (.angry, t + 1.65)
        p.emit(.anger, count: 2)
        p.say(pickRandom(angryLines), 2.0)

        let awayDir: CGFloat = p.cx >= pt.x ? 1 : -1
        p.facing = awayDir
        p.walkSpeed = 62
        p.petSprintSpeedMul = 2.2
        p.petSprintTimer = 1.65
        p.petShyLookBack = false
        p.state = .walk
        p.activity = .walk
        p.stateTimer = 2.0
    }

    func triggerShyStep(_ p: Pet, awayFrom pt: CGPoint) {
        p.resetPetting()
        p.petCooldown = 2.2
        p.hearts(2)
        p.emit(.sweat, count: 1)
        p.reaction = (.nervous, t + 0.85)
        p.say(pickRandom(shyLines), 2.2)

        let awayDir: CGFloat = p.cx >= pt.x ? 1 : -1
        p.facing = awayDir
        p.walkSpeed = 48
        p.petSprintSpeedMul = 1.35
        p.petSprintTimer = 0.55
        p.petShyLookBack = true
        p.state = .walk
        p.activity = .walk
        p.stateTimer = 1.0
    }

    func triggerTickleLaugh(_ p: Pet) {
        p.resetPetting()
        p.petSquish = 0
        p.petCooldown = 2.4
        p.petTickleShakeTimer = 0.75
        p.petTickleJumps = 2
        p.emit(.star, count: 3)
        p.say(pickRandom(tickleLines), 2.0)
    }

    func triggerPetSleep(_ p: Pet) {
        p.resetPetting()
        p.petCooldown = 2.5
        p.state = .sleep
        p.activity = .nap
        p.stateTimer = .random(in: 16...24)
        p.sleepZzzTimer = 0.35
        p.emit(.zzz, count: 2)
        p.say(pickRandom(sleepyPetLines), 2.2)
    }

    var isDragging: Bool { dragPet != nil || draggingNest }

    enum DesktopCursorKind: Equatable {
        case arrow
        case openHand
        case closedHand
        case pointingHand

        var nsCursor: NSCursor {
            switch self {
            case .arrow: return .arrow
            case .openHand: return .openHand
            case .closedHand: return .closedHand
            case .pointingHand: return .pointingHand
            }
        }
    }

    var desiredDesktopCursor: DesktopCursorKind {
        if dragPet != nil || (draggingNest && dragMoved) || slingshotAiming {
            return .closedHand
        }
        if hoveredSlingshotAim && !hoveredSlingshotHudExit && !hoveredSlingshotHudHelp { return .openHand }
        if pressedRadialAction != nil || hoveredRadialAction != nil || hoveredExitToyButton
            || pressedExitToyButton || hoveredStackPet != nil || hoveredNest
            || hoveredHideHudHelp || pressedHideHudHelp
            || hoveredHideSummaryAction != nil || pressedHideSummaryAction != nil
            || hoveredHideCoverID != nil
            || hoveredPinballHudExit || pressedPinballHudExit
            || hoveredPinballHudHelp || pressedPinballHudHelp
            || hoveredPinballSummaryAction != nil || pressedPinballSummaryAction != nil
            || hoveredSlingshotHudExit || pressedSlingshotHudExit
            || hoveredSlingshotHudHelp || pressedSlingshotHudHelp
            || hoveredSlingshotSummaryAction != nil || pressedSlingshotSummaryAction != nil {
            return .pointingHand
        }
        if let pet = hoveredPet, !pet.inNest {
            if isHideAndSeekActive && hideSeekPhase == .seeking {
                return .pointingHand
            }
            return .openHand
        }
        return .arrow
    }

    var shouldCaptureMouse: Bool {
        isDragging || slingshotAiming || hoveredRadialAction != nil || pressedRadialAction != nil
            || hoveredExitToyButton || pressedExitToyButton
            || hoveredHideHudHelp || pressedHideHudHelp
            || hoveredHideSummaryCard || hoveredHideSummaryAction != nil || pressedHideSummaryAction != nil
            || hoveredHideCoverID != nil
            || hoveredPinballHudExit || pressedPinballHudExit
            || hoveredPinballHudHelp || pressedPinballHudHelp
            || hoveredPinballSummaryCard || hoveredPinballSummaryAction != nil || pressedPinballSummaryAction != nil
            || hoveredSlingshotHudExit || pressedSlingshotHudExit
            || hoveredSlingshotHudHelp || pressedSlingshotHudHelp
            || hoveredSlingshotSummaryCard || hoveredSlingshotSummaryAction != nil || pressedSlingshotSummaryAction != nil
            || hoveredSlingshotAim
            || hoveredPet != nil || hoveredNest || hoveredStackPet != nil
    }

    func heldFrame(for p: Pet) -> Int? {
        guard dragPet === p, !hasPassenger(p) else { return nil }
        let elapsedMS = Int((t - grabStartedAt) * 1000)
        return SpriteMotionArtwork.heldTiming.sample(at: elapsedMS).frame
    }

    // MARK: - 鼠标事件（全部使用全局坐标，天然跨屏拖拽）

    func handleMouseDown(globalPt pt: CGPoint, modifiers: NSEvent.ModifierFlags = NSEvent.modifierFlags) {
        updateHover(globalMouse: pt, modifiers: modifiers)

        // 0. 点击像素环形操作按钮或常驻玩具退出按钮
        if hoveredExitToyButton {
            pressedExitToyButton = true
            return
        }
        if hoveredHideHudHelp {
            pressedHideHudHelp = true
            return
        }
        if hoveredPinballHudExit {
            pressedPinballHudExit = true
            return
        }
        if hoveredPinballHudHelp {
            pressedPinballHudHelp = true
            return
        }
        if let pinballAction = hoveredPinballSummaryAction {
            pressedPinballSummaryAction = pinballAction
            return
        }
        if isSlingshotDefenseActive {
            if handleSlingshotMouseDown(at: pt) {
                return
            }
        }
        if let summaryAction = hoveredHideSummaryAction {
            pressedHideSummaryAction = summaryAction
            return
        }
        if isHideAndSeekActive && hideSeekPhase == .seeking {
            if handleHideAndSeekClick(at: pt) {
                return
            }
        }
        if radialMenuOpen, let action = hoveredRadialAction {
            pressedRadialAction = action
            return
        }
        if radialMenuOpen {
            closeRadialMenu()
        }

        // 1. 二次点击：展开的窝内卡片区分「仅出来溜达」与「启动软件」
        if let sp = hoveredStackPet, nestExpanded {
            let sleepers = sleepingPets
            let idx = sleepers.firstIndex(where: { $0 === sp }) ?? 0
            let r = stackCardRect(index: idx, total: sleepers.count)
            let spawnPt = CGPoint(x: r.minX + 18, y: r.minY + 8)
            if hoveredStackAction == .launchApp {
                wakeAndLaunch(sp, from: spawnPt)
            } else {
                letOutToPlay(sp, from: spawnPt)
            }
            return
        }

        // 2. 点击右下角宠物窝本体（支持按住横向微调位置，单击则展开/收起或召集全员）
        if hoveredNest {
            draggingNest = true
            dragMoved = false
            downPoint = pt
            nestDragOffset = CGPoint(x: pt.x - nestPos.x, y: pt.y - nestPos.y)
            return
        }

        // 3. 点击或拖拽桌面上的活跃宠物（顺便收起已展开的小窝）
        nestExpanded = false
        if let p = hoveredPet {
            p.resetPetting()
            endWeatherPlay(p)
            p.reaction = nil
            dragPet = p
            grabStartedAt = t
            dragOffset = CGPoint(x: pt.x - p.cx, y: pt.y - p.cy)
            dragFacing = p.facing
            downPoint = pt
            dragMoved = false
            samples = []
        }
    }

    func handleMouseDragged(globalPt pt: CGPoint, timestamp: Double = CACurrentMediaTime()) {
        if pressedExitToyButton {
            updateHover(globalMouse: pt)
            return
        }
        if pressedHideHudHelp || pressedPinballHudExit || pressedPinballHudHelp || pressedPinballSummaryAction != nil {
            updateHover(globalMouse: pt)
            return
        }
        if isSlingshotDefenseActive {
            if handleSlingshotMouseDragged(at: pt) {
                return
            }
        }
        if pressedHideSummaryAction != nil {
            updateHover(globalMouse: pt)
            return
        }
        if pressedRadialAction != nil {
            updateHover(globalMouse: pt)
            return
        }
        if draggingNest {
            if !dragMoved && hypot(pt.x - downPoint.x, pt.y - downPoint.y) > 5 {
                if nestFalling {
                    nestDragOffset = CGPoint(x: pt.x - nestPos.x, y: pt.y - nestPos.y)
                    nestFallTargetY = nil
                    nestFallVelocity = 0
                }
                dragMoved = true
                nestUserMoved = true
            }
            if dragMoved {
                nestPos = CGPoint(x: pt.x - nestDragOffset.x, y: pt.y - nestDragOffset.y)
            }
            return
        }

        guard let p = dragPet, !hasPassenger(p) else { return }
        let starting = !dragMoved && hypot(pt.x - downPoint.x, pt.y - downPoint.y) > 4
        if starting {
            dragMoved = true
            startFall(p)
            p.state = .drag
            let dragLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["放我下来!", "哇~ 跨屏飞行!", "去哪儿?"]
                case .en: return ["Put me down!", "Wheee~ cross-screen flight!", "Where to?"]
                case .ja: return ["降ろして!", "わ~ ディスプレイ横断!", "どこ行くの?"]
                }
            }()
            p.say(pickRandom(dragLines), 1.5)
        }
        guard dragMoved else { return }
        updateDragPose(p, center: CGPoint(x: pt.x - dragOffset.x, y: pt.y - dragOffset.y))
        if starting { p.emit(.exclamation, count: 1) }
        samples.append((pt, timestamp))
        if samples.count > 6 { samples.removeFirst() }
    }

    func handleMouseUp(globalPt pt: CGPoint, timestamp: Double = CACurrentMediaTime()) {
        if pressedExitToyButton {
            pressedExitToyButton = false
            updateHover(globalMouse: pt)
            if hoveredExitToyButton {
                stopActiveToy()
            }
            return
        }
        if pressedHideHudHelp {
            pressedHideHudHelp = false
            updateHover(globalMouse: pt)
            if hoveredHideHudHelp {
                requestMiniGameGuide(for: .hideAndSeek, isFirstLaunch: false)
            }
            return
        }
        if pressedPinballHudExit {
            pressedPinballHudExit = false
            updateHover(globalMouse: pt)
            if hoveredPinballHudExit {
                stopPetPinball()
            }
            return
        }
        if pressedPinballHudHelp {
            pressedPinballHudHelp = false
            updateHover(globalMouse: pt)
            if hoveredPinballHudHelp {
                requestMiniGameGuide(for: .petPinball, isFirstLaunch: false)
            }
            return
        }
        if let pressedPinball = pressedPinballSummaryAction {
            pressedPinballSummaryAction = nil
            updateHover(globalMouse: pt)
            if hoveredPinballSummaryAction == pressedPinball {
                switch pressedPinball {
                case .playAgain: startPetPinball(modeOverride: pinballMode)
                case .switchMode: startPetPinball(modeOverride: pinballMode.otherMode)
                case .exit: stopPetPinball()
                }
            }
            return
        }
        if isSlingshotDefenseActive {
            if handleSlingshotMouseUp(at: pt) {
                return
            }
        }
        if let pressedSummary = pressedHideSummaryAction {
            pressedHideSummaryAction = nil
            updateHover(globalMouse: pt)
            if hoveredHideSummaryAction == pressedSummary {
                switch pressedSummary {
                case .playAgain: startHideAndSeek()
                case .exit: stopHideAndSeek()
                }
            }
            return
        }
        if let pressed = pressedRadialAction {
            pressedRadialAction = nil
            updateHover(globalMouse: pt)
            if let menuPet = radialMenuPet, hoveredRadialAction == pressed {
                performRadialAction(pressed, on: menuPet)
            } else if radialMenuNest, hoveredRadialAction == pressed {
                performNestRadialAction(pressed)
            }
            return
        }

        if draggingNest {
            draggingNest = false
            if dragMoved {
                let proposedOrigin = CGPoint(x: pt.x - nestDragOffset.x, y: pt.y - nestDragOffset.y)
                let draggedFrame = CGRect(origin: proposedOrigin, size: CGSize(width: nestW, height: nestH))
                let screen = screenForNestDrop(cursor: pt, nestFrame: draggedFrame)
                beginNestFall(from: proposedOrigin, on: screen)
            } else {
                if showsCabinEncounterAlert && showsCabinAchievementAlert {
                    if pt.x < nestPos.x + nestW * 0.5 {
                        onOpenAchievements?()
                    } else {
                        onOpenPetDexEncounters?()
                    }
                } else if showsCabinEncounterAlert {
                    onOpenPetDexEncounters?()
                } else if showsCabinAchievementAlert {
                    onOpenAchievements?()
                } else {
                    onOpenPetSpace?()
                }
            }
            return
        }

        guard let p = dragPet else { return }
        defer {
            updateHover(globalMouse: pt)
            dragPet = nil
        }

        guard dragMoved else {
            clickPet(p)
            return
        }

        let center = CGPoint(x: pt.x - dragOffset.x, y: pt.y - dragOffset.y)
        // 若把桌面上的宠物拖到右下角小窝上松手 -> 强制塞回窝里睡觉（不关软件）！
        if nestDropRect.contains(center) {
            forceBackToNest(p, immediate: true)
            nestToast = L10n.tr(
                "\(p.def.localizedName) 已回窝补觉💤",
                en: "\(p.def.localizedName) is back for a nap 💤",
                ja: "\(p.def.localizedName) は小屋でお昼寝中💤"
            )
            nestToastTimer = 2.2
            return
        }

        if let a = samples.first, let b = samples.last, timestamp - b.1 <= 0.12, b.1 - a.1 > 0.001 {
            let dt = CGFloat(b.1 - a.1)
            p.vx = max(-950, min(950, (b.0.x - a.0.x) / dt))
            p.vy = max(-950, min(1150, (b.0.y - a.0.y) / dt))
        }
        let thrown = hypot(p.vx, p.vy) >= 180
        if let target = dragEdge(for: p, center: center),
           !thrown || (target.grip == nil && target.edge.surface == .ceiling) {
            attachPet(p, to: target)
            return
        }
        p.surface = .floor
        p.facing = dragFacing
        p.x = center.x - p.w / 2
        p.y = center.y - p.h / 2
        p.state = .fall
        p.reaction = (.surprised, t + 0.55)
        p.fallCanGrabWall = thrown
    }
}
