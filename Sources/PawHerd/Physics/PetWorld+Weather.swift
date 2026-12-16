import AppKit

extension PetWorld {

    func updateAtmosphereVisualTransition() {
        guard let startedAt = atmosphereTransitionStartTime else {
            cabinEnv.weatherOpacity = cabinEnv.desktopAtmosphereEnabled ? 1 : 0
            cabinEnv.outgoingWeather = nil
            cabinEnv.outgoingWeatherOpacity = 0
            atmosphereOutgoingWeather = nil
            return
        }

        let progress = CGFloat(max(0, min(1, (t - startedAt) / atmosphereTransitionDuration)))
        cabinEnv.weatherOpacity = cabinEnv.desktopAtmosphereEnabled ? progress : 0
        cabinEnv.outgoingWeather = atmosphereOutgoingWeather
        cabinEnv.outgoingWeatherOpacity = atmosphereOutgoingWeather == nil ? 0 : 1 - progress

        guard progress >= 1 else { return }
        atmosphereTransitionStartTime = nil
        atmosphereOutgoingWeather = nil
        cabinEnv.outgoingWeather = nil
        cabinEnv.outgoingWeatherOpacity = 0
        cabinEnv.weatherOpacity = cabinEnv.desktopAtmosphereEnabled ? 1 : 0
    }

    func updateWeatherAccumulations(dt: Double) {
        guard dt > 0 else { return }

        // Full-pile decay durations keep snow, puddles, and leaves distinct.
        let snowMeltDuration: CGFloat = 100
        let puddleEvaporationDuration: CGFloat = 32
        let leafScatterDuration: CGFloat = 18
        let step = CGFloat(dt)

        func update(_ progress: CGFloat, weather: ResolvedWeather, decayDuration: CGFloat) -> CGFloat {
            if cabinEnv.desktopAtmosphereEnabled, cabinEnv.weather == weather {
                return min(1, progress + step / 40)
            }
            return max(0, progress - step / decayDuration)
        }

        snowAccumulationProgress = update(
            snowAccumulationProgress,
            weather: .snow,
            decayDuration: snowMeltDuration
        )
        rainAccumulationProgress = update(
            rainAccumulationProgress,
            weather: .rain,
            decayDuration: puddleEvaporationDuration
        )
        windAccumulationProgress = update(
            windAccumulationProgress,
            weather: .wind,
            decayDuration: leafScatterDuration
        )
        cabinEnv.snowProgress = snowAccumulationProgress
        cabinEnv.rainProgress = rainAccumulationProgress
        cabinEnv.windProgress = windAccumulationProgress
    }

    func updateWeatherCycle() {
        guard cabinEnv.desktopAtmosphereEnabled, cabinEnv.weather == .wind else {
            windGustStrength = 0
            windGustStartTime = 0
            windGustEndTime = 0
            if nextWindGustAt <= t {
                nextWindGustAt = t + .random(in: 4...8)
            }
            return
        }

        if windGustEndTime > windGustStartTime {
            if t >= windGustEndTime {
                windGustStartTime = 0
                windGustEndTime = 0
                windGustStrength = 0
                nextWindGustAt = t + .random(in: 4...8)
            } else {
                let duration = windGustEndTime - windGustStartTime
                let progress = (t - windGustStartTime) / duration
                windGustStrength = CGFloat(max(0, sin(.pi * progress)))
            }
        } else if t >= nextWindGustAt {
            windGustDirection = Bool.random() ? 1 : -1
            windGustStartTime = t
            windGustEndTime = t + .random(in: 1.8...3.0)
            windGustStrength = 0
        }
    }

    func updateWeatherPet(_ p: Pet, dt: Double, active: [Pet]) {
        p.weather.groundSlipCooldown = max(0, p.weather.groundSlipCooldown - dt)
        p.weather.climbSlipCooldown = max(0, p.weather.climbSlipCooldown - dt)
        p.weather.windKnockdownCooldown = max(0, p.weather.windKnockdownCooldown - dt)
        p.weather.windQuipCooldown = max(0, p.weather.windQuipCooldown - dt)
        p.weather.snowballQuipCooldown = max(0, p.weather.snowballQuipCooldown - dt)
        p.weather.snowballHitTimer = max(0, p.weather.snowballHitTimer - dt)
        p.weather.snowballLaunchTimer = max(0, p.weather.snowballLaunchTimer - dt)
        p.weather.snowballHitSquish = max(0, p.weather.snowballHitSquish - CGFloat(dt * 0.8))
        updateSnowballCharge(for: p, dt: dt, active: active)
        updateSnowballSquish(for: p)

        if p.weather.groundSlipTimer > 0 {
            p.weather.groundSlipTimer = max(0, p.weather.groundSlipTimer - dt)
            p.weather.groundSlipVelocity *= CGFloat(pow(0.10, dt))
        } else {
            p.weather.groundSlipVelocity = 0
        }
        if p.weather.floatTimer > 0 {
            p.weather.floatTimer = max(0, p.weather.floatTimer - dt)
        }
        if p.weather.snowChaseTimer > 0 {
            p.weather.snowChaseTimer = max(0, p.weather.snowChaseTimer - dt)
            if p.weather.snowChaseTimer == 0,
               p.state == .walk, p.activity == .walk, p.surface == .floor {
                p.state = .idle
                p.activity = .idle
                p.stateTimer = 1.2
            }
        }

        updateWeatherPlay(p, dt: dt)
        if p.weather.play != nil { return }
        guard cabinEnv.desktopAtmosphereEnabled,
              !p.inNest,
              dragPet !== p,
              radialMenuPet !== p,
              !p.isBeingPetted,
              !p.isFainting,
              p.state != .drag,
              p.state != .returningToNest
        else { return }

        let isClimbing = p.surface != .floor || p.windowGrip.map { $0.surface != .floor } == true
        if cabinEnv.weather == .rain, p.state == .walk {
            if isClimbing, p.weather.climbSlipCooldown == 0,
               chance(0.025, dt: CGFloat(dt)) {
                p.weather.climbSlipCooldown = .random(in: 9...15)
                startFall(p)
                p.emit(.sweat, count: 1)
                if p.bubbleTimer <= 0 {
                    let lines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["手滑啦!", "雨天真难爬…", "差点掉下去!"]
                        case .en: return ["Slipped!", "Rain makes walls slick…", "Whoa, almost fell!"]
                        case .ja: return ["手が滑った!", "雨の日は登りにくい…", "落ちかけた!"]
                        }
                    }()
                    p.say(pickRandom(lines), 1.6)
                }
                return
            }
            if !isClimbing, p.surface == .floor, p.weather.groundSlipCooldown == 0,
               chance(0.055, dt: CGFloat(dt)) {
                p.weather.groundSlipCooldown = .random(in: 5...9)
                p.weather.groundSlipTimer = .random(in: 0.45...0.7)
                p.weather.groundSlipVelocity = p.facing * .random(in: 64...92)
                p.emit(.sweat, count: 1)
                if p.bubbleTimer <= 0 {
                    let lines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["脚下好滑!", "哎呀，打滑了!", "走慢点…"]
                        case .en: return ["Slippery ground!", "Whoops, skid!", "Slowing down…"]
                        case .ja: return ["足元つるつる!", "わっ、滑った!", "ゆっくり歩こ…"]
                        }
                    }()
                    p.say(pickRandom(lines), 1.6)
                }
            }
        }

        if cabinEnv.weather == .wind,
           windGustStrength > 0.68,
           !isClimbing,
           p.surface == .floor,
           p.state == .walk,
           p.facing != windGustDirection,
           p.weather.windQuipCooldown == 0,
           chance(0.08, dt: CGFloat(dt)) {
            p.weather.windQuipCooldown = .random(in: 10...16)
            if p.bubbleTimer <= 0 {
                let lines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["顶风走不动…", "风别推我啦!", "呼，逆风好累~"]
                    case .en: return ["Too windy to walk…", "Stop pushing, wind!", "Headwind is tough~"]
                    case .ja: return ["向かい風で進めない…", "風さん押さないで!", "ふぅ、向かい風きつい~"]
                    }
                }()
                p.say(pickRandom(lines), 1.8)
            }
        }

        if cabinEnv.weather == .wind,
           windGustStrength > 0.68,
           isClimbing,
           p.state == .walk,
           p.weather.windKnockdownCooldown == 0,
           chance(0.045, dt: CGFloat(dt)) {
            p.weather.windKnockdownCooldown = .random(in: 10...16)
            startFall(p)
            p.vx = windGustDirection * .random(in: 125...170)
            p.vy = .random(in: 105...155)
            p.weather.floatTimer = .random(in: 0.75...1.05)
            p.emit(.sweat, count: 1)
            if p.bubbleTimer <= 0 {
                let lines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["哇，风好大!", "被吹下来了~", "抓不住啦!"]
                    case .en: return ["Whoa, huge gust!", "Blown right off~", "Can't hold on!"]
                    case .ja: return ["うわっ、強風!", "吹き飛ばされた~", "つかまれない!"]
                    }
                }()
                p.say(pickRandom(lines), 1.8)
            }
        }
    }

    private func updateSnowballCharge(for p: Pet, dt: Double, active: [Pet]) {
        guard p.weather.snowballChargeTimer > 0 else { return }

        guard cabinEnv.desktopAtmosphereEnabled,
              cabinEnv.weather == .snow,
              !p.isBeingPetted,
              !p.isFainting,
              dragPet !== p,
              radialMenuPet !== p
        else {
            p.weather.snowballChargeTimer = 0
            p.weather.snowballChargeTargetID = nil
            p.weather.snowballChargeTargetPoint = nil
            p.weather.snowballChargeShouldChase = false
            p.weather.snowballChargeParticleTimer = 0
            p.particles.removeAll { $0.kind == .snowballCharge }
            return
        }

        p.weather.snowballChargeTimer = max(0, p.weather.snowballChargeTimer - dt)
        p.weather.snowballChargeParticleTimer -= dt

        if p.weather.snowballChargeParticleTimer <= 0 {
            emitSnowballChargeSpark(for: p)
            p.weather.snowballChargeParticleTimer = 0.07
        }

        // Follow the lifting paw until release, even when the window moves.
        if p.weather.snowballChargeTimer > 0, p.weather.snowballChargeTimer <= 0.22 {
            let ball = snowballOrigin(for: p)
            p.particles.removeAll { $0.kind == .snowballCharge }
            p.particles.append(Particle(
                x: ball.x, y: ball.y, vx: 0, vy: 0, life: 1, kind: .snowballCharge,
                renderCenterOffset: CGPoint(x: 7, y: 7)
            ))
        }

        guard p.weather.snowballChargeTimer <= 0 else { return }

        let targetID = p.weather.snowballChargeTargetID
        let fallbackPoint = p.weather.snowballChargeTargetPoint
        let shouldChase = p.weather.snowballChargeShouldChase
        let target = targetID.flatMap { id in active.first { $0.def.id == id } }
        let point = target.map {
            CGPoint(x: $0.cx, y: $0.y + $0.h * 0.5)
        } ?? fallbackPoint

        p.particles.removeAll { $0.kind == .snowballCharge }
        p.weather.snowballChargeTargetID = nil
        p.weather.snowballChargeTargetPoint = nil
        p.weather.snowballChargeShouldChase = false
        p.weather.snowballLaunchTimer = PetWeatherState.launchDuration

        if let point {
            throwSnowball(from: p, to: point, targetPetID: targetID)
            if var session = snowballPlaySession,
               session.throwerID == p.def.id,
               session.targetID == targetID {
                session.phase = .inFlight
                session.throwsLaunched += 1
                snowballPlaySession = session
            }
        }

        if shouldChase {
            p.weather.snowChaseTimer = PetWeatherState.chaseDuration
            p.state = .walk
            p.activity = .walk
            p.activityDuration = PetWeatherState.chaseDuration
            p.stateTimer = PetWeatherState.chaseDuration
        } else {
            p.state = .idle
            p.activity = .idle
            p.activityDuration = 0.16
            p.stateTimer = 0.16
        }
    }

    private func updateSnowballSquish(for p: Pet) {
        let chargeProgress = p.weather.snowballChargeDuration > 0
            ? 1 - p.weather.snowballChargeTimer / p.weather.snowballChargeDuration
            : 0
        let chargeSquish = CGFloat(sin(.pi * max(0, min(1, chargeProgress)))) * 0.065
        let launchStretch = p.weather.snowballLaunchTimer > 0
            ? -0.035 * CGFloat(p.weather.snowballLaunchTimer / PetWeatherState.launchDuration)
            : 0
        if p.weather.snowballHitSquish > 0 {
            p.weather.snowballSquish = p.weather.snowballHitSquish
        } else if p.weather.snowballChargeTimer > 0 {
            p.weather.snowballSquish = chargeSquish
        } else {
            p.weather.snowballSquish = launchStretch
        }
    }

    func snowballOrigin(for p: Pet) -> CGPoint {
        let lift = 1 - min(1, p.weather.snowballChargeTimer / 0.22)
        let reach = p.w * (0.38 + 0.12 * lift) + 6 * p.px * p.def.sprite.pixelDensity
        return CGPoint(x: p.cx + p.facing * reach, y: p.y + p.h * (0.24 + 0.29 * lift))
    }

    private func emitSnowballChargeSpark(for p: Pet) {
        let center = snowballOrigin(for: p)
        let angle = CGFloat(t * 18)
        let radius: CGFloat = 13
        let x = center.x + cos(angle) * radius
        let y = center.y + sin(angle) * radius * 0.72
        let life: CGFloat = 0.22
        p.particles.append(Particle(
            x: x,
            y: y,
            vx: (center.x - x) * 2.1,
            vy: (center.y - y) * 2.1,
            life: life,
            kind: .snowflake,
            maxLife: life,
            renderCenterOffset: CGPoint(x: 4.25, y: 4.25)
        ))
    }

    func updateSnowballPlay(dt: Double, active: [Pet]) {
        if snowballPlaySession != nil {
            updateSnowballSession(dt: dt, active: active)
            return
        }

        guard cabinEnv.desktopAtmosphereEnabled,
              cabinEnv.weather == .snow,
              cabinEnv.snowProgress >= 0.5
        else { return }

        snowPlayCooldown -= dt
        guard snowPlayCooldown <= 0 else { return }

        let eligible = snowballEligiblePets(from: active)
        guard let thrower = eligible.randomElement() else {
            snowPlayCooldown = 5
            return
        }

        startSnowballPlay(from: thrower, eligible: eligible)
        snowPlayCooldown = .random(in: 22...34)
    }

    func triggerManualSnowballPlay(for thrower: Pet) {
        guard cabinEnv.desktopAtmosphereEnabled,
              cabinEnv.weather == .snow,
              snowballPlaySession == nil
        else { return }

        let active = pets.filter { !$0.inNest }
        let eligible = snowballEligiblePets(from: active)
        guard eligible.contains(where: { $0 === thrower }) else {
            if thrower.bubbleTimer <= 0 {
                thrower.say(L10n.tr("先站稳再玩雪球~", en: "Steady first before snowballs~", ja: "ちゃんと立ってから雪合戦~"), 1.5)
            }
            return
        }

        startSnowballPlay(from: thrower, eligible: eligible)
        snowPlayCooldown = max(snowPlayCooldown, .random(in: 22...34))
    }

    private func snowballEligiblePets(from active: [Pet]) -> [Pet] {
        active.filter {
            !$0.inNest
                && ($0.state == .idle || $0.state == .walk)
                && $0.surface == .floor
                && $0.standingOn == nil
                && $0.stackLoad == 0
                && !$0.isBeingPetted
                && !$0.isFainting
                && dragPet !== $0
                && radialMenuPet !== $0
                && $0.weather.play == nil
                && $0.weather.snowballChargeTimer <= 0
        }
    }

    private func startSnowballPlay(from thrower: Pet, eligible: [Pet]) {
        let nearbyTargets = eligible.filter {
            $0 !== thrower && abs($0.cx - thrower.cx) < 420
        }
        guard !nearbyTargets.isEmpty else {
            let direction = thrower.facing
            beginSnowballCharge(
                from: thrower,
                targetID: nil,
                targetPoint: CGPoint(
                    x: thrower.cx + direction * 110,
                    y: thrower.y + thrower.h * 0.34
                ),
                shouldChase: true
            )
            return
        }

        let participants = [thrower] + nearbyTargets.shuffled()
        let session = SnowballPlaySession(
            participantIDs: participants.map(\.def.id),
            throwerID: thrower.def.id,
            targetID: participants[1].def.id,
            throwLimit: min(12, max(4, participants.count * 2))
        )
        snowballPlaySession = session
        for participant in participants {
            participant.state = .idle
            participant.activity = .idle
            participant.activityDuration = 0
            participant.stateTimer = 0
        }
        beginSnowballCharge(
            from: thrower,
            targetID: participants[1].def.id,
            targetPoint: CGPoint(
                x: participants[1].cx,
                y: participants[1].y + participants[1].h * 0.5
            ),
            shouldChase: false
        )
    }

    func isSnowballSessionParticipant(_ pet: Pet) -> Bool {
        snowballPlaySession?.participantIDs.contains(pet.def.id) == true
    }

    func snowballCounterChance(after successfulCounters: Int) -> Double {
        switch successfulCounters {
        case ...0: return 0.70
        case 1: return 0.55
        default: return 0.40
        }
    }

    private func updateSnowballSession(dt: Double, active: [Pet]) {
        guard var session = snowballPlaySession else { return }
        guard cabinEnv.desktopAtmosphereEnabled, cabinEnv.weather == .snow else {
            finishSnowballSession(session)
            return
        }

        let participants = session.participantIDs.compactMap { id in
            active.first { $0.def.id == id }
        }
        guard participants.count == session.participantIDs.count,
              participants.allSatisfy(isEligibleSnowballParticipant)
        else {
            finishSnowballSession(session)
            return
        }

        session.elapsed += dt
        switch session.phase {
        case .charging:
            snowballPlaySession = session
        case .inFlight:
            let hasProjectile = active
                .first { $0.def.id == session.throwerID }?
                .particles.contains {
                    $0.kind == .snowball && $0.targetPetID == session.targetID
                } == true
            if hasProjectile {
                snowballPlaySession = session
            } else {
                finishSnowballSession(session)
            }
        case .impact:
            guard let target = active.first(where: { $0.def.id == session.targetID }),
                  target.weather.snowballHitTimer <= 0
            else {
                snowballPlaySession = session
                return
            }
            resolveSnowballReaction(
                active: active,
                roll: Double.random(in: 0..<1)
            )
        }
    }

    func resolveSnowballReaction(active: [Pet], roll: Double) {
        guard var session = snowballPlaySession,
              case .impact = session.phase,
              let target = active.first(where: { $0.def.id == session.targetID }),
              target.weather.snowballHitTimer <= 0,
              let thrower = active.first(where: { $0.def.id == session.throwerID })
        else { return }

        let mustFlee = session.throwsLaunched >= session.throwLimit || session.elapsed >= 18
        if !mustFlee,
           roll < snowballCounterChance(after: session.successfulCounters),
           let nextTarget = nextSnowballParticipant(
               after: target.def.id,
               order: session.participantIDs,
               excluding: [target.def.id],
               active: active
           ) {
            session.throwerID = target.def.id
            session.targetID = nextTarget.def.id
            session.phase = .charging
            session.successfulCounters += 1
            snowballPlaySession = session
            if target.bubbleTimer <= 0 {
                let lines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["接招!", "轮到我啦!", "看我的!"]
                    case .en: return ["Take that!", "My turn!", "Watch out!"]
                    case .ja: return ["くらえ!", "ボクの番!", "いくよー!"]
                    }
                }()
                target.say(pickRandom(lines), 1.5)
            }
            beginSnowballCharge(
                from: target,
                targetID: nextTarget.def.id,
                targetPoint: CGPoint(
                    x: nextTarget.cx,
                    y: nextTarget.y + nextTarget.h * 0.5
                ),
                shouldChase: false
            )
            return
        }

        startSnowballFlee(target, awayFrom: thrower)
        let nextTarget = nextSnowballParticipant(
            after: target.def.id,
            order: session.participantIDs,
            excluding: [target.def.id, thrower.def.id],
            active: active
        )
        session.participantIDs.removeAll { $0 == target.def.id }

        guard session.participantIDs.count > 1,
              let nextTarget
        else {
            if let winner = active.first(where: { session.participantIDs.contains($0.def.id) }),
               winner.bubbleTimer <= 0 {
                let lines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["我赢啦!", "雪球冠军是我~", "呼，守住啦!"]
                    case .en: return ["I win!", "Snowball champ~", "Phew, held the fort!"]
                    case .ja: return ["勝った!", "雪合戦チャンピオン~", "ふぅ、守りきった!"]
                    }
                }()
                winner.say(pickRandom(lines), 1.6)
            }
            finishSnowballSession(session)
            return
        }

        session.throwerID = thrower.def.id
        session.targetID = nextTarget.def.id
        session.phase = .charging
        session.successfulCounters = 0
        snowballPlaySession = session
        beginSnowballCharge(
            from: thrower,
            targetID: nextTarget.def.id,
            targetPoint: CGPoint(
                x: nextTarget.cx,
                y: nextTarget.y + nextTarget.h * 0.5
            ),
            shouldChase: false
        )
    }

    private func isEligibleSnowballParticipant(_ pet: Pet) -> Bool {
        !pet.inNest
            && pet.surface == .floor
            && pet.standingOn == nil
            && pet.stackLoad == 0
            && !pet.isBeingPetted
            && !pet.isFainting
            && dragPet !== pet
            && radialMenuPet !== pet
            && pet.state != .drag
            && pet.state != .returningToNest
    }

    private func nextSnowballParticipant(
        after participantID: String,
        order: [String],
        excluding excludedIDs: Set<String>,
        active: [Pet]
    ) -> Pet? {
        guard !order.isEmpty,
              let pivot = order.firstIndex(of: participantID)
        else { return nil }

        for offset in 1...order.count {
            let candidateID = order[(pivot + offset) % order.count]
            guard !excludedIDs.contains(candidateID),
                  let candidate = active.first(where: { $0.def.id == candidateID })
            else { continue }
            return candidate
        }
        return nil
    }

    private func startSnowballFlee(_ pet: Pet, awayFrom opponent: Pet) {
        let awayDirection: CGFloat
        if abs(pet.cx - opponent.cx) > 1 {
            awayDirection = pet.cx >= opponent.cx ? 1 : -1
        } else {
            awayDirection = opponent.facing == 0 ? 1 : -opponent.facing
        }
        pet.facing = awayDirection
        pet.walkSpeed = 62
        pet.petSprintSpeedMul = 2.2
        pet.reaction = (.nervous, t + 1.65)
        pet.petSprintTimer = 1.65
        pet.petShyLookBack = false
        pet.weather.snowChaseTimer = 0
        pet.state = .walk
        pet.activity = .walk
        pet.activityDuration = 1.65
        pet.stateTimer = 1.65
        if pet.bubbleTimer <= 0 {
            let lines: [String] = {
                switch L10n.current {
                case .zhHans: return ["太冰啦，我先跑了!", "不玩啦，溜了~", "雪球冠军让给你!"]
                case .en: return ["Too icy, I'm out!", "Done playing, bye~", "You take the crown!"]
                case .ja: return ["冷たすぎ、逃げよ!", "もうやめた、バイバイ~", "優勝はゆずるよ!"]
                }
            }()
            pet.say(pickRandom(lines), 1.8)
        }
    }

    private func finishSnowballSession(_ session: SnowballPlaySession) {
        snowballPlaySession = nil
        let participantIDs = Set(session.participantIDs)
        for pet in pets where participantIDs.contains(pet.def.id) {
            pet.weather.snowballChargeTimer = 0
            pet.weather.snowballChargeTargetID = nil
            pet.weather.snowballChargeTargetPoint = nil
            pet.weather.snowballChargeShouldChase = false
            pet.weather.snowballChargeParticleTimer = 0
            pet.particles.removeAll {
                $0.kind == .snowballCharge
                    || ($0.kind == .snowball && $0.targetPetID.map(participantIDs.contains) == true)
            }
            if pet.state == .idle || pet.state == .walk {
                pet.state = .idle
                pet.activity = .idle
                pet.activityDuration = 0.8
                pet.stateTimer = 0.8
            }
        }
    }

    private func beginSnowballCharge(
        from thrower: Pet,
        targetID: String?,
        targetPoint: CGPoint,
        shouldChase: Bool
    ) {
        let direction: CGFloat = targetPoint.x >= thrower.cx ? 1 : -1
        thrower.facing = direction
        thrower.state = .idle
        thrower.activity = .idle
        thrower.activityDuration = 0
        thrower.stateTimer = 0
        thrower.weather.snowballChargeTimer = thrower.weather.snowballChargeDuration
        thrower.weather.snowballChargeTargetID = targetID
        thrower.weather.snowballChargeTargetPoint = targetPoint
        thrower.weather.snowballChargeShouldChase = shouldChase
        thrower.weather.snowballChargeParticleTimer = 0
    }

    func throwSnowball(from thrower: Pet, to target: CGPoint, targetPetID: String?) {
        let direction: CGFloat = target.x >= thrower.cx ? 1 : -1
        thrower.facing = direction
        let start = snowballOrigin(for: thrower)
        let deltaX = target.x - start.x
        let flightTime = min(0.95, max(0.48, abs(deltaX) / 280))
        let deltaY = target.y - start.y
        let gravity: CGFloat = 520
        let velocityX = max(-520, min(520, deltaX / flightTime))
        let velocityY = (deltaY + gravity * flightTime * flightTime * 0.5) / flightTime
        let life = CGFloat(flightTime + 0.35)
        thrower.particles.append(Particle(
            x: start.x,
            y: start.y,
            vx: velocityX,
            vy: velocityY,
            life: life,
            kind: .snowball,
            maxLife: life,
            trailTimer: 0,
            renderCenterOffset: CGPoint(x: 7, y: 7),
            targetPetID: targetPetID
        ))
        if thrower.bubbleTimer <= 0 {
            let lines: [String] = {
                switch L10n.current {
                case .zhHans: return ["雪球来啦!", "接招~", "看雪球!"]
                case .en: return ["Snowball incoming!", "Catch~", "Incoming!"]
                case .ja: return ["雪玉いくよ!", "受けとれ~", "それっ!"]
                }
            }()
            thrower.say(pickRandom(lines), 1.5)
        }
    }

    func resolveSnowballHits(for owner: Pet, active: [Pet]) {
        guard !owner.particles.isEmpty else { return }
        for index in owner.particles.indices.reversed() {
            let snowball = owner.particles[index]
            guard snowball.kind == .snowball else { continue }
            guard let targetID = snowball.targetPetID else { continue }
            let point = CGPoint(x: snowball.x, y: snowball.y)
            let hitRadius: CGFloat = 7
            guard let target = active.first(where: {
                $0.def.id == targetID
                    && $0 !== owner
                    && !$0.inNest
                    && dragPet !== $0
                    && !$0.isBeingPetted
                    && !$0.isFainting
                    && $0.rect.insetBy(dx: -hitRadius, dy: -hitRadius).contains(point)
            }) else { continue }

            owner.particles.remove(at: index)
            target.facing = owner.cx < target.cx ? -1 : 1
            emitSnowballImpact(on: target, at: point)
            target.reaction = (.sad, t + 0.76)
            target.emit(.exclamation, count: 1)
            owner.reaction = (.happy, t + 0.55)
            if var session = snowballPlaySession,
               session.throwerID == owner.def.id,
               session.targetID == target.def.id,
               case .inFlight = session.phase {
                session.phase = .impact
                snowballPlaySession = session
            }
            if target.weather.snowballQuipCooldown == 0, target.bubbleTimer <= 0 {
                let lines: [String] = {
                    switch L10n.current {
                    case .zhHans: return ["被雪球打中啦!", "哎呀，好冰!", "这雪球真凉!"]
                    case .en: return ["Hit by a snowball!", "Brisk! So cold!", "Chilly direct hit!"]
                    case .ja: return ["雪玉あたった!", "ひゃっ、冷たい!", "つめたいっ!"]
                    }
                }()
                target.say(pickRandom(lines), 1.7)
                target.weather.snowballQuipCooldown = 3
            }
            if owner.bubbleTimer <= 0 { owner.say(L10n.tr("命中!", en: "Direct hit!", ja: "命中!"), 1.3) }
        }
    }

    private func emitSnowballImpact(on target: Pet, at point: CGPoint) {
        target.weather.snowballHitTimer = PetWeatherState.hitDuration
        target.weather.snowballHitSquish = 0.16
        let impactLife: CGFloat = 0.42
        target.particles.append(Particle(
            x: point.x,
            y: point.y,
            vx: 0,
            vy: 0,
            life: impactLife,
            kind: .snowImpact,
            maxLife: impactLife,
            renderCenterOffset: CGPoint(x: 12.15, y: 12.15)
        ))

        for _ in 0..<12 {
            let angle = CGFloat.random(in: 0...(2 * .pi))
            let speed = CGFloat.random(in: 38...82)
            let life = CGFloat.random(in: 0.30...0.52)
            target.particles.append(Particle(
                x: point.x + cos(angle) * 2,
                y: point.y + sin(angle) * 2,
                vx: cos(angle) * speed,
                vy: sin(angle) * speed + 14,
                life: life,
                kind: .snowflake,
                maxLife: life,
                renderCenterOffset: CGPoint(x: 4.25, y: 4.25)
            ))
        }
    }

    func weatherMovementMultiplier(for p: Pet) -> CGFloat {
        guard cabinEnv.desktopAtmosphereEnabled else { return 1 }
        var multiplier: CGFloat = 1
        let climbing = p.surface != .floor || p.windowGrip.map { $0.surface != .floor } == true
        if cabinEnv.weather == .rain, climbing {
            multiplier *= 0.72
        }
        if cabinEnv.weather == .wind, windGustStrength > 0 {
            let withWind = p.facing == windGustDirection
            multiplier *= withWind
                ? 1 + 0.32 * windGustStrength
                : 1 - 0.45 * windGustStrength
        }
        return multiplier
    }

    func weatherGroundDrift(for p: Pet) -> CGFloat {
        guard cabinEnv.desktopAtmosphereEnabled else { return 0 }
        var drift = p.weather.groundSlipTimer > 0 ? p.weather.groundSlipVelocity : 0
        if cabinEnv.weather == .wind, windGustStrength > 0 {
            drift += windGustDirection * 8 * windGustStrength
        }
        return drift
    }
}
