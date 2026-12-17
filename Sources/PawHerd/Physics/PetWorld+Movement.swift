import AppKit

extension PetWorld {

    // MARK: - 屏幕四周边框攀爬逻辑

    func updateBorderClimb(_ p: Pet, _ dt: CGFloat) {
        let cur = screenContaining(CGPoint(x: p.cx, y: p.cy))
        if !p.laser.isChasing && p.laser.skidTimer <= 0 && p.laser.pileupTimer <= 0 {
            updateActivity(p, dt)
        }
        guard p.state == .walk else {
            updateGroundedAnimations(p, dt)
            return
        }
        let step = edgeStep(p, dt)
        if p.laser.isChasing {
            p.laser.cadencePhase += Double(abs(step)) / Double(max(1, 9.5 * p.px * p.def.sprite.pixelDensity))
        }

        switch p.surface {
        case .leftWall:
            p.x = cur.minX
            p.y += step
            if p.top >= cur.maxY {
                // 左上角 -> 拐上顶边向右倒挂走
                p.surface = .ceiling
                p.y = cur.maxY - p.h
                p.x = cur.minX + 2
                p.facing = 1
            } else if p.y <= cur.minY {
                // 左下角 -> 回到地面向右走
                p.surface = .floor
                p.y = cur.minY
                p.x = cur.minX + 2
                p.facing = 1
            }

        case .rightWall:
            p.x = cur.maxX - p.w
            p.y += step
            if p.top >= cur.maxY {
                // 右上角 -> 拐上顶边向左倒挂走
                p.surface = .ceiling
                p.y = cur.maxY - p.h
                p.x = cur.maxX - p.w - 2
                p.facing = -1
            } else if p.y <= cur.minY {
                // 右下角 -> 回到地面向左走
                p.surface = .floor
                p.y = cur.minY
                p.x = cur.maxX - p.w - 2
                p.facing = -1
            }

        case .ceiling:
            p.y = cur.maxY - p.h
            p.x += step
            if p.facing > 0 && p.x + p.w >= cur.maxX {
                if let next = neighborScreen(from: cur, dir: 1) {
                    // 跨到右侧显示器的顶边继续走！
                    p.x = next.minX + 2
                    p.y = next.maxY - p.h
                } else {
                    // 最右侧顶角 -> 顺着右墙往下爬
                    p.surface = .rightWall
                    p.x = cur.maxX - p.w
                    p.y = cur.maxY - p.h - 2
                    p.facing = -1
                }
            } else if p.facing < 0 && p.x <= cur.minX {
                if let prev = neighborScreen(from: cur, dir: -1) {
                    // 跨到左侧显示器的顶边继续走！
                    p.x = prev.maxX - p.w - 2
                    p.y = prev.maxY - p.h
                } else {
                    // 最左侧顶角 -> 顺着左墙往下爬
                    p.surface = .leftWall
                    p.x = cur.minX
                    p.y = cur.maxY - p.h - 2
                    p.facing = -1
                }
            }

        case .floor:
            break
        }
    }

    func edgeStep(_ p: Pet, _ dt: CGFloat) -> CGFloat {
        if let play = p.weather.play { return play.direction * play.speed * dt }
        let pace = p.surface == .ceiling ? SpriteMotionArtwork.ceilingPace(frame: p.frame) : 1
        if p.laser.skidTimer > 0 {
            return p.laser.skidDirection * p.laser.skidSpeed * dt
        }
        if p.laser.isChasing {
            return p.facing * p.laser.chaseSpeed * pace * dt
        }
        return p.facing * p.walkSpeed * (p.hunger == .skinny ? 0.7 : 1)
            * weatherMovementMultiplier(for: p) * pace * dt
    }

    /// 地面水平边界处理：两屏交界处直接跨屏走过去；最外侧屏幕边缘则大概率顺着侧边往上爬！
    func handleFloorHorizontalBounds(_ p: Pet) {
        let cur = screenContaining(CGPoint(x: p.cx, y: p.y + 4))
        let onBottomFloor = abs(p.y - cur.minY) < 6 && p.standingOn == nil

        if p.facing > 0 && p.x + p.w >= cur.maxX {
            if let next = neighborScreen(from: cur, dir: 1) {
                // 相邻显示器：直接跨过去！
                p.x = max(p.x, next.minX + 2)
                if onBottomFloor && abs(next.minY - cur.minY) < 80 { p.y = next.minY }
            } else if p.laser.isChasing && isLaserActive {
                if onBottomFloor && laserDotWindowID == nil && laserDotSurface != .floor {
                    p.surface = .rightWall
                    p.x = cur.maxX - p.w
                    p.y = cur.minY + 2
                    p.facing = 1
                    p.stateTimer = 4
                } else if p.laser.chaseSpeed > 135 && p.laser.bonkCooldown <= 0 {
                    p.x = cur.maxX - p.w
                    triggerLaserWallBonk(p, pushDir: -1)
                } else {
                    p.x = cur.maxX - p.w
                    p.facing = -1
                }
            } else if onBottomFloor && Double.random(in: 0..<1) < 0.72 {
                // 最外侧右边缘：顺着右边框往上爬！
                p.surface = .rightWall
                p.x = cur.maxX - p.w
                p.y = cur.minY + 2
                p.facing = 1
                p.stateTimer = .random(in: 4...9)
            } else {
                p.x = cur.maxX - p.w
                p.facing = -1
            }
        } else if p.facing < 0 && p.x <= cur.minX {
            if let prev = neighborScreen(from: cur, dir: -1) {
                // 相邻显示器：直接跨过去！
                p.x = min(p.x, prev.maxX - p.w - 2)
                if onBottomFloor && abs(prev.minY - cur.minY) < 80 { p.y = prev.minY }
            } else if p.laser.isChasing && isLaserActive {
                if onBottomFloor && laserDotWindowID == nil && laserDotSurface != .floor {
                    p.surface = .leftWall
                    p.x = cur.minX
                    p.y = cur.minY + 2
                    p.facing = 1
                    p.stateTimer = 4
                } else if p.laser.chaseSpeed > 135 && p.laser.bonkCooldown <= 0 {
                    p.x = cur.minX
                    triggerLaserWallBonk(p, pushDir: 1)
                } else {
                    p.x = cur.minX
                    p.facing = 1
                }
            } else if onBottomFloor && Double.random(in: 0..<1) < 0.72 {
                // 最外侧左边缘：顺着左边框往上爬！
                p.surface = .leftWall
                p.x = cur.minX
                p.y = cur.minY + 2
                p.facing = 1
                p.stateTimer = .random(in: 4...9)
            } else {
                p.x = cur.minX
                p.facing = 1
            }
        }
    }

    func neighborScreen(from s: CGRect, dir: Int) -> CGRect? {
        if dir > 0 {
            return visibleScreens.first { $0 != s && abs($0.minX - s.maxX) <= 80 && $0.maxY > s.minY + 100 && $0.minY < s.maxY - 100 }
        } else {
            return visibleScreens.first { $0 != s && abs($0.maxX - s.minX) <= 80 && $0.maxY > s.minY + 100 && $0.minY < s.maxY - 100 }
        }
    }

    func clampHorizontalAcrossScreens(_ p: Pet, bounce: Bool) {
        let cur = screenContaining(CGPoint(x: p.cx, y: p.cy))
        if p.x < cur.minX && neighborScreen(from: cur, dir: -1) == nil {
            p.x = cur.minX
            if bounce { p.vx = -p.vx * 0.45; p.facing = 1 }
        }
        if p.x + p.w > cur.maxX && neighborScreen(from: cur, dir: 1) == nil {
            p.x = cur.maxX - p.w
            if bounce { p.vx = -p.vx * 0.45; p.facing = -1 }
        }
    }

    // MARK: - 支撑面与碰撞

    func startFall(_ p: Pet) {
        p.vx = p.state == .walk ? p.facing * p.walkSpeed * 0.6 : 0
        p.vy = 0
        p.surface = .floor
        p.state = .fall
        p.standingOn = nil
        p.windowGrip = nil
        p.edgeLeap = nil
        p.fallCanGrabWall = false
    }

    func thrownWallContact(for p: Pet, from start: CGPoint) -> EdgeAttachment? {
        let dx = p.cx - start.x
        guard dx != 0 else { return nil }
        let direction: CGFloat = dx > 0 ? 1 : -1
        let surface: BorderSurface = dx > 0 ? .rightWall : .leftWall
        let leadingStart = start.x + direction * p.w / 2
        let dy = p.cy - start.y
        var firstHit: (time: CGFloat, target: EdgeAttachment)?

        func contact(on edge: PetEdge) -> (time: CGFloat, height: CGFloat)? {
            // The leading edge can already touch the wall when the mouse releases the pet.
            guard (edge.line - start.x) * direction >= 0 else { return nil }
            let time = max(0, (edge.line - leadingStart) / dx)
            guard time <= 1, time < (firstHit?.time ?? .infinity) else { return nil }
            return (time, start.y + dy * time)
        }

        for screen in visibleScreens {
            let edge = PetEdge(screen, surface: surface, outside: false)
            guard let hit = contact(on: edge),
                  hit.height - p.h / 2 > screen.minY,
                  hit.height + p.h / 2 <= screen.maxY,
                  !isDisplaySeam(at: edge.line, height: hit.height, direction: direction) else { continue }
            firstHit = (hit.time, EdgeAttachment(edge: edge, position: hit.height, facing: 1, grip: nil))
        }
        for window in windows.values {
            let edge = PetEdge(window.rect, surface: surface, outside: true)
            guard let hit = contact(on: edge),
                  window.exposed[surface, default: []].contains(where: { $0.contains(hit.height) }) else { continue }
            let center = edge.center(at: hit.height, width: p.w, height: p.h)
            guard center.y - p.h / 2 > screenContaining(center).minY else { continue }
            let grip = WindowGrip(id: window.id, surface: surface, offset: hit.height - edge.span.lowerBound)
            firstHit = (hit.time, EdgeAttachment(edge: edge, position: hit.height, facing: 1, grip: grip))
        }
        return firstHit?.target
    }

    func isDisplaySeam(at x: CGFloat, height: CGFloat, direction: CGFloat) -> Bool {
        visibleScreens.contains { screen in
            let entryX = direction > 0 ? screen.minX : screen.maxX
            return abs(entryX - x) <= 1 && height > screen.minY && height < screen.maxY
        }
    }

    func jump(_ p: Pet, _ power: CGFloat = 340) {
        let horizontalSpeed = p.state == .walk ? p.facing * p.walkSpeed : 0
        startFall(p)
        p.vx = horizontalSpeed
        p.vy = power
    }

    func land(_ p: Pet, y: CGFloat, onPet: Pet?, window: WindowGrip?, impact: CGFloat) {
        p.y = y
        p.vx = 0; p.vy = 0
        p.surface = .floor
        p.standingOn = onPet
        p.windowGrip = window
        p.state = .idle
        if p.pokeStartledLook {
            p.pokeStartledLook = false
            setActivity(p, .lookAround)
        } else {
            p.activity = .idle
            p.activityDuration = 0
            p.stateTimer = .random(in: 0.6...1.6)
        }
        let startled = p.reaction.map { $0.expression == .surprised && $0.until > t } ?? false
        if p.weather.play == nil && (impact < -600 || startled) {
            p.reaction = (.dizzy, t + 0.38)
        }
        landWeatherPlay(p)
        if impact < -1050 {
            p.say(L10n.tr("哎哟!", en: "Ouch!", ja: "いたっ!"), 1.4)
        } else if let base = onPet, p.bubble == nil {
            let stackLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["叠叠乐!", "坐稳了", "借过~"]
                case .en: return ["Piggyback!", "Hold steady!", "Comin' through~"]
                case .ja: return ["組体操!", "しっかり乗った!", "失礼しま~す"]
                }
            }()
            p.say(pickRandom(stackLines), 1.8)
            base.hearts(1)
        }
    }

    func support(for p: Pet, minY: CGFloat, maxY: CGFloat, active: [Pet])
        -> (y: CGFloat, pet: Pet?, window: WindowGrip?, hasSupport: Bool) {
        let cur = screenContaining(CGPoint(x: p.cx, y: p.cy))
        var bestY = cur.minY
        var bestPet: Pet? = nil
        var bestWindow: WindowGrip? = nil
        var found = cur.minY >= minY && cur.minY <= maxY

        for window in windows.values {
            let top = window.rect.maxY
            guard top > bestY, top >= minY, top <= maxY,
                  window.exposed[.floor, default: []].contains(where: { $0.contains(p.cx) }) else { continue }
            bestY = top
            bestWindow = WindowGrip(id: window.id, surface: .floor, offset: p.cx - window.rect.minX)
            found = true
        }
        if useSpatialGrid {
            spatialGrid.query(minX: p.cx - 80, maxX: p.cx + 80, minY: minY - 80, maxY: maxY + 80) { o in
                guard o !== p && o.grounded && !o.isSupported(by: p) else { return true }
                let top = o.top
                if p.cx >= o.x + o.w * 0.12 && p.cx <= o.x + o.w * 0.88 && top >= minY && top <= maxY && top >= bestY {
                    bestY = top
                    bestPet = o
                    bestWindow = nil
                    found = true
                }
                return true
            }
        } else {
            for o in active where o !== p && o.grounded && !o.isSupported(by: p) {
                let top = o.top
                if p.cx >= o.x + o.w * 0.12 && p.cx <= o.x + o.w * 0.88 && top >= minY && top <= maxY && top >= bestY {
                    bestY = top
                    bestPet = o
                    bestWindow = nil
                    found = true
                }
            }
        }
        return (bestY, bestPet, bestWindow, found)
    }

    // MARK: - 行为 AI

    func chance(_ perSecond: Double, dt: CGFloat) -> Bool { Double.random(in: 0..<1) < perSecond * Double(dt) }

    func updateActivity(_ p: Pet, _ dt: CGFloat) {
        if p.weather.play != nil { return }
        if p.stackLoad > 0 {
            p.stackRestRemaining = nil
        } else if p.standingOn != nil {
            // 新成为塔顶时先坐稳，之后恢复普通行为选择。
            p.stackRestRemaining = max(0, (p.stackRestRemaining ?? .random(in: 45...90)) - dt)
        }
        let restingOnPet = p.standingOn != nil && (p.stackRestRemaining ?? 0) > 0 && p.petSprintTimer <= 0
        if p.stackLoad > 0 || restingOnPet {
            p.state = .idle
            p.activity = .idle
            p.activityDuration = 0
            p.stateTimer = 0.45
            return
        }
        p.stateTimer -= Double(dt)
        if p.stateTimer > 0 {
            if p.state == .idle && p.activity == .lookAround {
                let lookingBack = (0.25..<0.60).contains(p.activityProgress)
                p.facing = lookingBack ? -p.activityFacing : p.activityFacing
            }
            return
        }

        let previous: PetActivity = p.state == .walk ? .walk : p.activity
        if previous == .lookAround { p.facing = p.activityFacing }
        let working = p.working
        let sleepy = p.hunger == .skinny || cachedHour < 7
        let activity = behavior.choose(petID: p.def.id, after: previous, surface: p.surface,
                                       working: working, sleepy: sleepy, standingOnPet: p.standingOn != nil,
                                       canTryEdgeLeap: t >= p.nextEdgeLeapAt, roll: .random(in: 0..<1),
                                       personality: p.personality)

        switch activity {
        case .walk:
            p.state = .walk
            let baseSpeed: CGFloat = p.standingOn != nil ? 24 : (working ? 82 : .random(in: 36...56))
            p.walkSpeed = baseSpeed * CGFloat(p.personality.traits.walkSpeedMul)
            if p.windowGrip == nil && p.surface == .floor && chance(0.35, dt: 1) { p.facing *= -1 }
        case .nap:
            p.state = .sleep
        case .jump:
            if p.surface == .floor {
                jump(p, working ? 380 : 340)
            } else {
                startFall(p)
                p.vx = .random(in: -90...90)
                p.vy = 60
                let jumpLines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["跳伞~", "手滑啦!"]
                    case .en: return ["Parachute~", "Slipped!"]
                    case .ja: return ["パラシュート~", "手が滑った!"]
                    }
                }()
                p.say(pickRandom(jumpLines), 1.5)
            }
            return
        case .edgeLeap:
            if startEdgeLeap(p) { return }
            p.state = .idle
            setActivity(p, .idle)
            return
        case .idle, .lookAround, .stretch, .work:
            p.state = .idle
        }
        setActivity(p, activity)
    }

    func setActivity(_ p: Pet, _ activity: PetActivity) {
        p.activity = activity
        p.activityFacing = p.facing
        p.stateTimer = .random(in: behavior.rule(for: activity, petID: p.def.id).duration)
        p.activityDuration = p.stateTimer
    }

    func hasPassenger(_ p: Pet) -> Bool {
        pets.contains { !$0.inNest && $0.standingOn === p }
    }

    func checkMeet(_ p: Pet, active: [Pet]) {
        guard p.weather.play == nil, p.meetCooldown <= 0, p.standingOn == nil, p.surface == .floor else { return }
        func tryMeet(_ o: Pet) -> Bool {
            guard o !== p && o.weather.play == nil && o.grounded && o.standingOn == nil && abs(o.y - p.y) < 4 else { return true }
            let gap = abs(o.cx - p.cx)
            guard gap < (p.w + o.w) / 2 * 0.78, (o.cx - p.cx) * p.facing > 0 else { return true }
            p.meetCooldown = p.personality.traits.meetCooldownSeconds
            o.meetCooldown = o.personality.traits.meetCooldownSeconds
            let stackChance = min(0.68, 0.42 * p.personality.traits.socialWeightMul)
            if Double.random(in: 0..<1) < stackChance && !o.isSupported(by: p) && o.state != .walk {
                jump(p, 420)
                p.vx = (o.cx - p.cx) * 1.65
            } else {
                p.say(pickRandom(greetings), 1.8)
                if o.bubble == nil { o.say(pickRandom(greetings), 1.8) }
                p.facing *= -1
                if o.state == .walk { o.facing *= -1 }
                p.hearts(1)
            }
            return false
        }
        if useSpatialGrid {
            spatialGrid.query(minX: p.cx - 100, maxX: p.cx + 100, minY: p.cy - 80, maxY: p.cy + 80, body: tryMeet)
        } else {
            for o in active {
                if !tryMeet(o) { return }
            }
        }
    }
}
