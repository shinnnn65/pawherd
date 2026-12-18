import AppKit

extension PetWorld {

    // MARK: - 窗口边缘

    func refreshWindowGeometry(for active: [Pet]) {
        // Prime the geometry on startup and after a display change, before the first pet can be dragged.
        let needsWindowEdges = isLaserActive || isHideAndSeekActive || isPetPinballActive || isSlingshotDefenseActive
            || !active.isEmpty
            || (cabinEnv.hasVisibleAtmosphere && !cabinEnv.coversWindows)
        guard !windowQueryInFlight, needsWindowEdges || lastWindowQuery == -.infinity else { return }
        let needsFastUpdates = isLaserActive || isHideAndSeekActive || isPetPinballActive || isSlingshotDefenseActive || dragPet != nil || active.contains {
            $0.windowGrip != nil || $0.edgeLeap != nil || $0.state == .fall
        }
        let inBurst = t < windowSyncBurstUntil
        let interval: Double = needsFastUpdates ? (1.0 / 30.0)
            : (inBurst ? (1.0 / 20.0) : ((cabinEnv.hasVisibleAtmosphere && !cabinEnv.coversWindows) ? 0.25 : 1.0))
        guard t - lastWindowQuery + 1e-9 >= interval else { return }
        lastWindowQuery = t

        if let windowFrames {
            acceptWindowFrames(windowFrames())
            return
        }
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let revision = screenLayoutRevision
        let screens = visibleScreens
        let previousFrames = cachedWindowFrames
        let previousStageIDs = cachedStageManagerIDs
        let previousTransitionIDs = transitioningWindowIDs
        windowQueryInFlight = true
        windowQueryQueue.async { [weak self] in
            guard let result = PetWorld.onScreenWindowFramesWithStageManager(primaryHeight: primaryHeight) else {
                DispatchQueue.main.async { [weak self] in self?.windowQueryInFlight = false }
                return
            }
            let frames = result.frames
            let stageIDs = result.stageManagerIDs
            let transIDs = result.transitioningIDs
            let changed = previousStageIDs != stageIDs || previousTransitionIDs != transIDs || previousFrames?.elementsEqual(frames, by: {
                $0.id == $1.id && $0.rect == $1.rect
            }) != true
            let outlines = changed ? PetWorld.buildWindowOutlines(frames, screens: screens, stageManagerIDs: stageIDs) : nil
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.windowQueryInFlight = false
                guard revision == self.screenLayoutRevision else { return }
                if let outlines {
                    self.cachedWindowFrames = frames
                    self.cachedStageManagerIDs = stageIDs
                    self.transitioningWindowIDs = transIDs
                    self.windows = outlines
                    self.syncWindowAccumulationStates()
                    self.triggerWindowSyncBurst(duration: 0.75)
                }
            }
        }
    }

    func acceptWindowFrames(
        _ frames: WindowFrames?,
        stageManagerIDs: Set<Int> = [],
        transitioningIDs: Set<Int> = []
    ) {
        guard let frames, cachedStageManagerIDs != stageManagerIDs || transitioningWindowIDs != transitioningIDs || cachedWindowFrames?.elementsEqual(frames, by: {
            $0.id == $1.id && $0.rect == $1.rect
        }) != true else { return }
        cachedWindowFrames = frames
        cachedStageManagerIDs = stageManagerIDs
        transitioningWindowIDs = transitioningIDs
        windows = Self.buildWindowOutlines(frames, screens: visibleScreens, stageManagerIDs: stageManagerIDs)
        syncWindowAccumulationStates()
    }

    static func onScreenWindowFrames(primaryHeight: CGFloat) -> WindowFrames? {
        onScreenWindowFramesWithStageManager(primaryHeight: primaryHeight)?.frames
    }

    static func onScreenWindowFramesWithStageManager(
        primaryHeight: CGFloat
    ) -> (frames: WindowFrames, stageManagerIDs: Set<Int>, transitioningIDs: Set<Int>)? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        var rawRects: [(id: Int, rect: CGRect)] = []
        var wmRects: [CGRect] = []

        for info in list {
            // 透明穿透面板为 .floating（layer != 0），仅保留普通层窗口（含 PawHerd 自己的宠物空间窗口）
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  ((info[kCGWindowAlpha as String] as? Double) ?? 1) > 0.1,
                  let id = info[kCGWindowNumber as String] as? Int,
                  let bd = info[kCGWindowBounds as String] as? NSDictionary,
                  let b = CGRect(dictionaryRepresentation: bd as CFDictionary),
                  b.width > 120, b.height > 60 else { continue }
            let globalY = primaryHeight - b.maxY
            let rect = CGRect(x: b.minX, y: globalY, width: b.width, height: b.height)
            let owner = (info[kCGWindowOwnerName as String] as? String) ?? ""
            if owner == "WindowManager" {
                wmRects.append(rect)
            } else {
                rawRects.append((id, rect))
            }
        }

        var rects: WindowFrames = []
        var stageManagerIDs: Set<Int> = []
        var transitioningIDs: Set<Int> = []
        rects.reserveCapacity(rawRects.count)
        for item in rawRects {
            rects.append((item.id, item.rect))
            let matchesWM = wmRects.contains { wm in
                abs(wm.minX - item.rect.minX) <= 2
                    && abs(wm.maxX - item.rect.maxX) <= 2
                    && abs(wm.minY - item.rect.minY) <= 2
                    && abs(wm.maxY - item.rect.maxY) <= 2
            }
            if matchesWM {
                if item.rect.width <= 260 {
                    stageManagerIDs.insert(item.id)
                } else {
                    transitioningIDs.insert(item.id)
                }
            }
        }

        return (rects, stageManagerIDs, transitioningIDs)
    }

    static func buildWindowOutlines(
        _ frames: WindowFrames,
        screens: [CGRect],
        stageManagerIDs: Set<Int> = []
    ) -> [Int: WindowOutline] {
        var covering: [CGRect] = []
        covering.reserveCapacity(frames.count)
        var outlines: [Int: WindowOutline] = [:]
        outlines.reserveCapacity(frames.count)
        for (id, rect) in frames {
            outlines[id] = WindowOutline(
                id: id,
                rect: rect,
                screens: screens,
                covering: covering,
                isStageManagerCard: stageManagerIDs.contains(id)
            )
            covering.append(rect)
        }
        return outlines
    }

    func place(_ p: Pet, on edge: PetEdge, at position: CGFloat) {
        p.surface = edge.surface
        let center = edge.center(at: position, width: p.w, height: p.h)
        p.x = center.x - p.w / 2
        p.y = center.y - p.h / 2
    }

    func updateWindowWalk(_ p: Pet, _ grip: WindowGrip, _ dt: CGFloat, active: [Pet]) {
        guard let window = windows[grip.id] else {
            startFall(p)
            return
        }
        let edge = PetEdge(window.rect, surface: grip.surface, outside: true)
        let position = window.coordinate(of: grip)
        guard let exposed = window.exposed[grip.surface, default: []].first(where: { $0.contains(position) }) else {
            startFall(p)
            return
        }
        place(p, on: edge, at: position)
        if grip.surface == .floor, let tilt = window.stageManagerTilt {
            p.y = tilt.topY(atX: position, in: window.rect)
        }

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
        let next = position + step
        if exposed.contains(next) {
            p.windowGrip?.offset = next - edge.span.lowerBound
            place(p, on: edge, at: next)
            if grip.surface == .floor, let tilt = window.stageManagerTilt {
                p.y = tilt.topY(atX: next, in: window.rect)
            }
            if p.surface == .floor && !p.laser.isChasing && p.laser.skidTimer <= 0 {
                checkMeet(p, active: active)
            }
            return
        }

        if p.weather.play != nil {
            endWeatherPlay(p)
            return
        }
        let end = p.facing > 0 ? exposed.upperBound : exposed.lowerBound
        let corner = p.facing > 0 ? edge.span.upperBound : edge.span.lowerBound
        if end == corner && turnWindowCorner(p, window, edge) { return }
        if p.laser.isChasing, isLaserActive, laserDotWindowID != window.id {
            p.laser.chaseSpeed = 0
            startFall(p)
            p.vx = (laserDotPos.x >= p.cx ? 1 : -1) * 95
            p.vy = 80
            return
        }
        p.facing *= -1
    }

    @discardableResult
    func startLaserEdgeLeap(for p: Pet, window: WindowOutline, preferOppositeSide: Bool) -> Bool {
        guard p.state == .walk || p.state == .idle, p.standingOn == nil,
              t >= p.nextEdgeLeapAt else { return false }
        let start = CGPoint(x: p.cx, y: p.cy)
        let targets = window.exposed.flatMap { surface, spans in
            let edge = PetEdge(window.rect, surface: surface, outside: true)
            return spans.map { span -> WindowGrip in
                let anchorPoint = preferOppositeSide
                    ? CGPoint(x: window.rect.midX + (window.rect.midX - laserDotPos.x), y: laserDotPos.y)
                    : laserDotPos
                let pos = min(max(edge.coordinate(of: anchorPoint), span.lowerBound), span.upperBound)
                return WindowGrip(id: window.id, surface: surface, offset: pos - edge.span.lowerBound)
            }
        }

        let candidates = targets.compactMap { grip -> (grip: WindowGrip, end: CGPoint, score: CGFloat)? in
            let target = EdgeLeapTarget.window(grip)
            guard let (edge, position) = edgePlacement(for: target) else { return nil }
            let end = edge.center(at: position, width: p.spriteW, height: p.spriteH)
            let dy = end.y - start.y
            let distance = hypot(end.x - start.x, dy)
            guard (20...290).contains(distance), (-220...225).contains(dy) else { return nil }
            let distToDot = hypot(end.x - laserDotPos.x, end.y - laserDotPos.y)
            let score = preferOppositeSide ? (distance - distToDot * 0.25) : (distToDot + distance * 0.35)
            return (grip, end, score)
        }.sorted { $0.score < $1.score }

        for candidate in candidates {
            let distance = hypot(candidate.end.x - start.x, candidate.end.y - start.y)
            let lift = min(68, max(22, abs(candidate.end.x - start.x) * 0.30))
            for height in [lift, lift / 2.5] {
                let leap = EdgeLeap(
                    target: .window(candidate.grip),
                    start: start,
                    end: candidate.end,
                    lift: height,
                    duration: min(0.75, 0.28 + distance / 480)
                )
                let steps = Int(ceil((distance + height * 2) / 8))
                guard (0...steps).allSatisfy({ leapClear(p, at: leap.center(at: CGFloat($0) / CGFloat(steps))) }) else { continue }
                startFall(p)
                p.x = start.x - p.w / 2
                p.y = start.y - p.h / 2
                p.edgeLeap = leap
                p.nextEdgeLeapAt = t + 2.2
                p.facing = candidate.end.x < start.x ? -1 : 1
                return true
            }
        }
        return false
    }

    func turnWindowCorner(_ p: Pet, _ window: WindowOutline, _ edge: PetEdge) -> Bool {
        let surface: BorderSurface
        let direction: CGFloat
        if edge.surface.isWall {
            surface = p.facing > 0 ? .floor : .ceiling
            direction = edge.surface == .leftWall ? -1 : 1
        } else {
            surface = p.facing > 0 ? .leftWall : .rightWall
            direction = edge.surface == .floor ? -1 : 1
        }
        guard window.exposed[surface, default: []].contains(where: { $0.contains(edge.line) }) else { return false }
        let nextEdge = PetEdge(window.rect, surface: surface, outside: true)
        p.windowGrip = WindowGrip(id: window.id, surface: surface, offset: edge.line - nextEdge.span.lowerBound)
        p.facing = direction
        place(p, on: nextEdge, at: edge.line)
        return true
    }

    // MARK: - 屏幕边框与窗口间的跳跃

    func nearestWindowEdges(to point: CGPoint) -> [WindowGrip] {
        windows.values.flatMap { window in
            window.exposed.flatMap { surface, spans in
                let edge = PetEdge(window.rect, surface: surface, outside: true)
                return spans.map { span in
                    let position = min(max(edge.coordinate(of: point), span.lowerBound), span.upperBound)
                    return WindowGrip(id: window.id, surface: surface, offset: position - edge.span.lowerBound)
                }
            }
        }
    }

    func edgePlacement(for target: EdgeLeapTarget) -> (edge: PetEdge, position: CGFloat)? {
        switch target {
        case .window(let grip):
            guard let window = windows[grip.id] else { return nil }
            let position = window.coordinate(of: grip)
            guard window.exposed[grip.surface, default: []].contains(where: { $0.contains(position) }) else { return nil }
            return (PetEdge(window.rect, surface: grip.surface, outside: true), position)
        case .screen(let screen, let surface, let position):
            guard visibleScreens.contains(screen) else { return nil }
            return (PetEdge(screen, surface: surface, outside: false), position)
        }
    }

    func startEdgeLeap(_ p: Pet, automatic: Bool = true) -> Bool {
        guard p.state == .walk || p.state == .idle, p.standingOn == nil,
              !automatic || t >= p.nextEdgeLeapAt else { return false }
        let center = CGPoint(x: p.cx, y: p.cy)
        let screen = screenContaining(center)
        let start: CGPoint
        var targets: [EdgeLeapTarget] = []
        if let grip = p.windowGrip {
            guard let (edge, position) = edgePlacement(for: .window(grip)) else { return false }
            start = edge.center(at: position, width: p.spriteW, height: p.spriteH)
            for surface in BorderSurface.allCases {
                let edge = PetEdge(screen, surface: surface, outside: false)
                let margin = p.spriteW / 2
                let position = min(max(edge.coordinate(of: start), edge.span.lowerBound + margin), edge.span.upperBound - margin)
                targets.append(.screen(screen, surface, position))
            }
        } else {
            guard p.surface != .floor || abs(p.y - screen.minY) < 4 else { return false }
            let edge = PetEdge(screen, surface: p.surface, outside: false)
            start = edge.center(at: edge.coordinate(of: center), width: p.spriteW, height: p.spriteH)
            targets = nearestWindowEdges(to: start).map(EdgeLeapTarget.window)
        }

        let candidates = targets.compactMap { target -> (target: EdgeLeapTarget, end: CGPoint, distance: CGFloat)? in
            guard let (edge, position) = edgePlacement(for: target) else { return nil }
            let end = edge.center(at: position, width: p.spriteW, height: p.spriteH)
            let dy = end.y - start.y
            let distance = hypot(end.x - start.x, dy)
            guard (22...220).contains(distance), (-185...135).contains(dy) else { return nil }
            return (target, end, distance)
        }.sorted { $0.distance < $1.distance }

        for candidate in candidates {
            let lift = min(55, max(18, abs(candidate.end.x - start.x) * 0.27))
            for height in [lift, lift / 3] {
                let leap = EdgeLeap(target: candidate.target, start: start, end: candidate.end,
                                    lift: height, duration: min(0.7, 0.29 + candidate.distance / 500))
                let steps = Int(ceil((candidate.distance + height * 2) / 8))
                guard (0...steps).allSatisfy({ leapClear(p, at: leap.center(at: CGFloat($0) / CGFloat(steps))) }) else { continue }
                startFall(p)
                p.x = start.x - p.w / 2
                p.y = start.y - p.h / 2
                p.edgeLeap = leap
                p.nextEdgeLeapAt = t + 5
                p.facing = candidate.end.x < start.x ? -1 : 1
                return true
            }
        }
        return false
    }

    func leapClear(_ p: Pet, at center: CGPoint) -> Bool {
        let flightRect = CGRect(x: center.x - p.spriteW / 2, y: center.y - p.spriteH / 2,
                                width: p.spriteW, height: p.spriteH)
        // Transparent margins and the change in sprite orientation at takeoff need a little slack.
        let body = flightRect.insetBy(dx: 4, dy: 4)
        return visibleScreens.contains(where: { $0.contains(body) })
            && !windows.values.contains(where: { $0.rect.intersects(body) })
    }

    func updateEdgeLeap(_ p: Pet, _ dt: CGFloat) {
        guard var leap = p.edgeLeap else { return }
        leap.elapsed += dt
        let progress = min(1, leap.elapsed / leap.duration)
        let center = leap.center(at: progress)
        guard let (edge, position) = edgePlacement(for: leap.target) else {
            startFall(p)
            return
        }
        let destination = edge.center(at: position, width: p.spriteW, height: p.spriteH)
        guard hypot(destination.x - leap.end.x, destination.y - leap.end.y) <= 8,
              leapClear(p, at: center), leapClear(p, at: destination) else {
            startFall(p)
            return
        }

        if progress < 1 {
            p.x = center.x - p.w / 2
            p.y = center.y - p.h / 2
            p.edgeLeap = leap
            return
        }
        p.edgeLeap = nil
        if case .window(let grip) = leap.target { p.windowGrip = grip }
        place(p, on: edge, at: position)
        if edge.surface.isWall { p.facing = leap.end.y < leap.start.y ? -1 : 1 }
        p.vx = 0; p.vy = 0
        p.state = .walk
        setActivity(p, .walk)
    }

    func dragEdge(for p: Pet, center: CGPoint) -> EdgeAttachment? {
        guard !nestDropRect.contains(center) else { return nil }
        let screen = screenContaining(center)
        let bottom = center.y - p.spriteH / 2
        let surface: BorderSurface?
        if center.y + p.spriteH / 2 >= screen.maxY - 28 {
            surface = .ceiling
        } else if bottom > screen.minY + 36 && center.x - p.spriteW / 2 <= screen.minX + 26
                    && !isDisplaySeam(at: screen.minX, height: center.y, direction: -1) {
            surface = .leftWall
        } else if bottom > screen.minY + 36 && center.x + p.spriteW / 2 >= screen.maxX - 26
                    && !isDisplaySeam(at: screen.maxX, height: center.y, direction: 1) {
            surface = .rightWall
        } else {
            surface = nil
        }

        if let surface {
            let edge = PetEdge(screen, surface: surface, outside: false)
            let margin = min(p.spriteW / 2, (edge.span.upperBound - edge.span.lowerBound) / 2)
            let position = min(max(edge.coordinate(of: center), edge.span.lowerBound + margin),
                               edge.span.upperBound - margin)
            return EdgeAttachment(edge: edge, position: position, facing: surface.isWall ? 1 : dragFacing, grip: nil)
        }

        var closest: EdgeAttachment?
        var distance: CGFloat = 24
        for grip in nearestWindowEdges(to: center) {
            guard let (edge, position) = edgePlacement(for: .window(grip)) else { continue }
            let target = edge.center(at: position, width: p.spriteW, height: p.spriteH)
            let gap = hypot(target.x - center.x, target.y - center.y)
            guard gap < distance else { continue }
            let facing: CGFloat = position < (edge.span.lowerBound + edge.span.upperBound) / 2 ? 1 : -1
            closest = EdgeAttachment(edge: edge, position: position, facing: facing, grip: grip)
            distance = gap
        }
        return closest
    }

    func updateDragPose(_ p: Pet, center: CGPoint) {
        let nearby = dragEdge(for: p, center: center)
        p.surface = nearby?.edge.surface ?? .floor
        p.facing = nearby?.facing ?? dragFacing
        p.x = center.x - p.w / 2
        p.y = center.y - p.h / 2
    }

    func attachPet(_ p: Pet, to target: EdgeAttachment) {
        p.windowGrip = target.grip
        place(p, on: target.edge, at: target.position)
        p.facing = target.facing
        p.vx = 0; p.vy = 0
        p.state = .walk
        setActivity(p, .walk)
        guard target.grip == nil else { return }
        switch target.edge.surface {
        case .ceiling: p.say(L10n.tr("抓住啦!", en: "Grabbed on!", ja: "つかまった!"), 1.5)
        case .leftWall: p.say(L10n.tr("爬墙咯~", en: "Wall climbing~", ja: "壁登り~"), 1.5)
        case .rightWall: p.say(L10n.tr("飞檐走壁!", en: "Parkour!", ja: "壁走り!"), 1.5)
        case .floor: break
        }
    }
}
