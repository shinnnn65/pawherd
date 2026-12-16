import AppKit

extension PetWorld {
    func triggerWeatherPlay(_ action: PetRadialAction, for p: Pet) {
        guard radialActions(for: p).contains(where: { $0.action == action }),
              p.weather.play == nil else { return }
        guard p.grounded, !p.inNest, p.standingOn == nil, !hasPassenger(p),
              dragPet !== p, !p.isBeingPetted, !p.isFainting,
              p.weather.snowballChargeTimer == 0, !isSnowballSessionParticipant(p)
        else {
            p.say(L10n.tr("等我站稳啦～", en: "Let me steady myself~", ja: "ちゃんと立ってからにして~"), 1.2)
            return
        }

        let screen = screenContaining(CGPoint(x: p.cx, y: p.cy))
        var span = screen.minX...screen.maxX
        if let grip = p.windowGrip, let window = windows[grip.id],
           let edge = window.exposed[.floor]?.first(where: { $0.contains(p.cx) }) {
            span = edge
        }
        let direction: CGFloat = p.cx > (span.lowerBound + span.upperBound) / 2 ? -1 : 1
        p.reaction = nil
        p.weather.play = WeatherPlay(weather: cabinEnv.weather, direction: direction,
                                     targetX: p.cx + direction * 40, floorY: p.y)
        p.weather.groundSlipTimer = 0
        p.weather.snowChaseTimer = 0
        p.activity = .idle
        p.state = .idle
        p.stateTimer = 0.6
        updateWeatherPlay(p, dt: 0)
    }

    func endWeatherPlay(_ p: Pet) {
        guard let play = p.weather.play else { return }
        p.weather.play = nil
        if play.phase == .flying && play.weather == .wind { p.weather.floatTimer = 0 }
        if play.weather == .sunny { p.particles.removeAll { $0.kind == .zzz } }
        if p.grounded {
            p.state = .idle
            p.activity = .idle
            p.stateTimer = 0.8
        }
    }

    func updateWeatherPlay(_ p: Pet, dt: Double) {
        guard var play = p.weather.play else { return }
        guard cabinEnv.desktopAtmosphereEnabled, cabinEnv.weather == play.weather,
              p.surface == .floor, p.stackLoad == 0, p.standingOn == nil,
              !p.isBeingPetted, !p.isFainting, dragPet !== p,
              play.phase == .flying ? p.state == .fall : p.grounded else {
            endWeatherPlay(p)
            return
        }
        if radialMenuPet === p {
            if play.phase == .flying && play.weather == .wind { p.weather.floatTimer += dt }
            return
        }
        if play.phase == .preparing {
            play.targetX = p.cx + play.direction * 40
            play.floorY = p.y
        }
        let previous = play.elapsed
        play.elapsed += dt
        let wind = play.weather == .wind
        let launch = wind ? 1.48 : 0.48
        let landing = wind ? 2.36 : 1.04
        if play.weather == .sunny {
            if previous < 0.48 && play.elapsed >= 0.48 { p.hearts(1) }
            if previous < 1.92 && play.elapsed >= 1.92 { p.emit(.zzz, count: 1) }
            if play.elapsed >= 4.4 {
                endWeatherPlay(p)
                return
            }
        } else {
            p.facing = wind && play.elapsed < 0.28 ? -play.direction : play.direction
            switch play.phase {
            case .preparing:
                if play.elapsed >= launch {
                    play.phase = .flying
                    let duration = landing - launch
                    let acceleration = gravity * p.def.gravity * (wind ? 0.28 : 1)
                    jump(p, acceleration * duration * 0.5)
                    p.vx = play.direction * (wind ? 54 : 40) / duration
                    if wind {
                        p.weather.floatTimer = duration + 0.1
                        p.emit(.exclamation, count: 1)
                    }
                }
            case .flying:
                // A window can move during the jump. Hold the airborne pose until land() fires.
                play.elapsed = min(play.elapsed, landing - 0.04)
            case .landed:
                if play.elapsed >= (wind ? 2.84 : 2.28) {
                    endWeatherPlay(p)
                    return
                }
            }
            if play.phase != .flying {
                p.state = play.speed > 0 ? .walk : .idle
                p.activity = p.state == .walk ? .walk : .idle
            }
        }
        p.weather.play = play
    }

    func landWeatherPlay(_ p: Pet) {
        guard var play = p.weather.play, play.phase == .flying else { return }
        guard p.standingOn == nil else {
            endWeatherPlay(p)
            return
        }
        play.targetX = p.cx
        play.floorY = p.y
        if play.weather == .rain { p.emit(.sweat, count: 1) }
        play.phase = .landed
        play.elapsed = play.weather == .wind ? 2.36 : 1.04
        p.weather.floatTimer = 0
        p.weather.play = play
    }
}
