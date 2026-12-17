import Foundation

extension WeatherFrame {
    // Match the 25 Hz pose samples, including the hold before a real landing.
    var mouthPose: PetExpression? {
        guard case let .play(weather, index) = self, index >= 2 else { return nil }
        let previous = WeatherFrame.play(weather, index - 2).expression
        return previous == expression ? nil : previous
    }

    var expression: PetExpression {
        switch self {
        case .charge: return .focused
        case .release: return .effort
        case .hit(let frame): return frame < 5 ? .effort : .dizzy
        case .chase: return .happy
        case .sprint: return .focused
        case .skid(let frame): return frame < 3 ? .surprised : .effort
        case .play(.rain, let frame):
            switch frame {
            case ..<5: return .focused
            case 5..<12: return .effort
            case 12..<26: return .happy
            case 26..<32: return .effort
            case 32..<44: return .surprised
            default: return .happy
            }
        case .play(.wind, let frame):
            switch frame {
            case ..<12: return .surprised
            case 12..<27: return .happy
            case 27..<37: return .focused
            case 37..<48: return .surprised
            case 48..<59: return .nervous
            case 59..<65: return .effort
            default: return .sad
            }
        case .play(.sunny, let frame):
            switch frame {
            case ..<12: return .happy
            case 12..<34: return .content
            case 34..<48: return .sleepy
            default: return .sleeping
            }
        case .play(.snow, _): return .neutral
        }
    }
}

extension Pet {
    func expression(at time: Double, heldFor: Double?, weatherFrame: WeatherFrame?) -> PetExpression {
        if let heldFor {
            if heldFor < 0.28 { return .surprised }
            return heldFor < 1.5 ? .nervous : .sad
        }
        if isFainting || pokeSpinTimer > 0 || laser.pileupTimer > 0 { return .dizzy }
        if pinball.phase == .dropped || pinball.dizzyTimer > 0 { return .dizzy }
        if pinball.phase == .airborne && pinball.isHotBall { return .surprised }
        if pinball.phase == .airborne && pinball.happyTimer > 0 { return .happy }
        if isBeingPetted { return petHoldDuration < 0.18 ? .happy : .content }
        if let weatherFrame { return weatherFrame.expression }
        if hideSeek.phase == .flushedPanic { return .surprised }
        if hideSeek.phase == .peeking { return .focused }
        if laser.catchExciteTimer > 0 {
            return (laser.catchSurprisePhase && laser.catchExciteTimer < 0.24) ? .surprised : .happy
        }
        if state == .sleep { return .sleeping }
        if petTickleShakeTimer > 0 { return .happy }
        if let reaction, time < reaction.until { return reaction.expression }
        if state == .fall && vy < -480 { return .nervous }
        if state == .climbWindow || (surface.isWall && state == .walk) {
            return frame % 4 == 1 ? .effort : .focused
        }
        if activity == .stretch { return .content }
        return .neutral
    }
}
