import Foundation

/// A bounded frame index keeps repeated plays reusable in the desktop sprite caches.
enum WeatherFrame: Hashable {
    case play(ResolvedWeather, Int)
    case charge(Int), release(Int), hit(Int), chase(Int)
    case sprint(Int), skid(Int)

    static func snowball(_ state: PetWeatherState) -> WeatherFrame? {
        func step(_ remaining: Double, duration: Double, frames: Int) -> Int {
            let progress = 1 - remaining / duration
            return Int((max(0, min(1, progress)) * Double(frames)).rounded())
        }
        if state.snowballHitTimer > 0 {
            return .hit(step(state.snowballHitTimer, duration: PetWeatherState.hitDuration, frames: 8))
        }
        if state.snowballChargeTimer > 0 && state.snowballChargeDuration > 0 {
            return .charge(step(state.snowballChargeTimer, duration: state.snowballChargeDuration, frames: 10))
        }
        if state.snowballLaunchTimer > 0 {
            return .release(step(state.snowballLaunchTimer, duration: PetWeatherState.launchDuration, frames: 4))
        }
        if state.snowChaseTimer > 0 {
            return .chase(step(state.snowChaseTimer, duration: PetWeatherState.chaseDuration - PetWeatherState.launchDuration, frames: 19))
        }
        return nil
    }

    static func laser(_ state: PetLaserState) -> WeatherFrame? {
        if state.skidTimer > 0 {
            let progress = 1 - state.skidTimer / PetLaserState.skidDuration
            let frame = min(PetLaserState.skidFrameCount - 1,
                            max(0, Int((progress * Double(PetLaserState.skidFrameCount)).rounded(.down))))
            return .skid(frame)
        }
        if state.isSprinting {
            let raw = Int(state.cadencePhase.rounded(.down))
            let frame = ((raw % PetLaserState.sprintFrameCount) + PetLaserState.sprintFrameCount)
                % PetLaserState.sprintFrameCount
            return .sprint(frame)
        }
        return nil
    }

    var pose: WeatherPose {
        switch self {
        case let .play(weather, index):
            return Self.playPose(weather, at: CGFloat(index) / 25)
        case .charge(let index):
            // Scoop low, rock back onto the rear foot, then drive the throwing arm forward.
            let progress = CGFloat(index) / 10
            let scoop = sin(.pi * min(1, progress / 0.6))
            let lift = max(0, (progress - 0.3) / 0.7)
            return WeatherPose(leftArm: 20 + 52 * progress, rightArm: 20 + 94 * lift,
                               rightLift: 0.72 * sin(.pi * lift), stance: 0.65 * progress,
                               lean: 0.13 * scoop - 0.15 * sin(.pi * lift) + 0.13 * lift)
        case .release(let index):
            let follow = 1 - CGFloat(index) / 4
            return WeatherPose(leftArm: 20 + 52 * follow, rightArm: 20 + 94 * follow,
                               leftLift: 0.8 * sin(.pi * follow), stance: 0.65 * follow,
                               lean: 0.13 * follow + 0.12 * sin(.pi * follow))
        case .hit(let index):
            let progress = CGFloat(index) / 8
            let recoil = sin(.pi * min(1, progress / 0.72 + 0.16))
            let recover = sin(.pi * max(0, (progress - 0.6) / 0.4))
            return WeatherPose(leftArm: 20 + 102 * recoil, rightArm: 20 + 114 * recoil,
                               rightLift: 0.8 * recoil, stance: 0.7 * recoil,
                               lean: -0.21 * recoil + 0.06 * recover, closed: index < 5)
        case .chase(let index):
            let stride = sin(CGFloat(index) * .pi * 4 / 19)
            return WeatherPose(leftArm: 46 + 32 * stride, rightArm: 46 - 32 * stride,
                               leftLift: 0.8 * max(0, stride), rightLift: 0.8 * max(0, -stride),
                               stance: 0.55 * abs(stride), lean: 0.1, bob: 2 * abs(stride))
        case .sprint(let index):
            let angle = CGFloat(index) * 2 * .pi / CGFloat(PetLaserState.sprintFrameCount)
            let stride = sin(angle)
            return WeatherPose(leftArm: 52 + 38 * stride, rightArm: 52 - 38 * stride,
                               leftLift: 0.88 * max(0, stride), rightLift: 0.88 * max(0, -stride),
                               stance: 0.62 * abs(stride), lean: 0.14 + 0.03 * abs(stride),
                               squish: 0.04 * (1 - abs(stride)), bob: 2.4 * abs(stride))
        case .skid(let index):
            let progress = CGFloat(index) / CGFloat(max(1, PetLaserState.skidFrameCount - 1))
            let brace = sin(.pi * min(1, progress / 0.78 + 0.12))
            return WeatherPose(leftArm: 35 + 88 * brace, rightArm: 30 + 62 * brace,
                               leftLift: 0.72 * brace, rightLift: 0.15 * brace,
                               stance: 0.85 * brace, lean: -0.22 * brace,
                               squish: 0.12 * brace)
        }
    }

    private static func playPose(_ weather: ResolvedWeather, at t: CGFloat) -> WeatherPose {
        var motion = WeatherPose()
        func phase(_ start: CGFloat, _ duration: CGFloat) -> CGFloat {
            min(1, max(0, (t - start) / duration))
        }
        func arc(_ start: CGFloat, _ duration: CGFloat) -> CGFloat {
            let u = phase(start, duration)
            return 4 * u * (1 - u)
        }
        switch weather {
        case .snow:
            break
        case .rain:
            motion.squish = 0.12 * arc(0.24, 0.24) + 0.16 * arc(1.04, 0.20) - 0.04 * arc(1.24, 0.20)
            motion.closed = (1.04..<1.28).contains(t)
            let gather = arc(0.16, 0.32)
            let spread = arc(0.4, 0.72)
            let skid = arc(1.08, 0.76)
            let tuck = arc(0.48, 0.44)
            motion.leftArm += 34 * gather + 92 * spread + 105 * skid
            motion.rightArm += 34 * gather + 92 * spread + 60 * skid
            motion.leftLift = 0.8 * tuck + 0.7 * skid
            motion.rightLift = 0.7 * arc(0.56, 0.44)
            motion.stance = 0.85 * spread + 0.8 * skid
            motion.lean = 0.1 * gather - 0.21 * skid + 0.06 * arc(1.84, 0.4)
        case .wind:
            let run = phase(0.48, 1)
            let lift = phase(1.48, 0.88)
            let stride = sin(run * 6 * .pi)
            let chase = arc(0.44, 1.08)
            let reach = arc(1.04, 0.64)
            let float = arc(1.48, 0.88)
            let flutter = sin(lift * 6 * .pi) * float
            motion.leftArm += (36 + 32 * stride) * chase + 79 * float + 48 * flutter
            motion.rightArm += (25 - 22 * stride) * chase + 84 * reach + 67 * float - 44 * flutter
            motion.leftLift = 0.85 * max(0, stride) + 0.45 * (float - flutter)
            motion.rightLift = 0.85 * max(0, -stride) + 0.45 * (float + flutter)
            motion.stance = 0.5 * abs(stride) + 0.9 * float
            motion.lean = 0.12 * chase + 0.15 * reach - 0.16 * float
            motion.squish = 0.10 * arc(2.36, 0.24)
            motion.bob = 2 * abs(stride)
        case .sunny:
            motion.squish = -0.075 * arc(0.32, 0.8) + 0.12 * arc(1.12, 0.48)
            motion.closed = t > 0.92
            let stretch = phase(0.16, 0.56) - phase(1.08, 0.6)
            let sit = phase(1.24, 0.52)
            let nod = arc(1.92, 0.72) + 0.65 * arc(2.96, 0.88)
            motion.leftArm += 115 * stretch - 17 * sit
            motion.rightArm += 115 * stretch - 17 * sit
            motion.fold = phase(1.64, 0.4)
            motion.leftLift = sit
            motion.rightLift = sit
            motion.stance = 0.7 * phase(0.08, 0.48)
            motion.lean = 0.08 * sin(2 * .pi * phase(0.24, 1.28)) + 0.09 * nod
            motion.squish += 0.055 * nod + 0.025 * sit * sin(t * 4)
            motion.bob = -sit * 3
        }
        return motion
    }
}
