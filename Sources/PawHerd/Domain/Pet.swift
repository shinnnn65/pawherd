import AppKit

enum PetState {
    case idle
    case walk
    case sleep
    case fall
    case climbWindow      // 窗口上移时手脚并用往上爬升
    case returningToNest  // 软件关闭后小跑回右下角窝里
    case drag

    var usesLocomotionFrames: Bool {
        self == .walk || self == .climbWindow || self == .returningToNest
    }
}

enum BorderSurface: CaseIterable {
    case floor
    case leftWall
    case rightWall
    case ceiling

    var isWall: Bool { self == .leftWall || self == .rightWall }
}

enum PresenceMode: String {
    case auto        // 默认：软件运行则在桌面，软件关闭则回窝睡觉
    case forceOut    // 仅叫出来溜达（不启动软件，常驻桌面）
    case forceSleep  // 强制回窝睡觉（软件运行中也待在窝里免打扰）
}

enum ParticleKind: Equatable {
    case heart, anger, star, sweat, zzz, exclamation
    case snowball, snowballCharge, snowTrail, snowflake, snowImpact
}

struct Particle {
    var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat, life: CGFloat
    var kind: ParticleKind = .heart
    var maxLife: CGFloat = 1
    var trailTimer: CGFloat = 0
    var renderCenterOffset: CGPoint = .zero
    var targetPetID: String?

    var opacity: CGFloat {
        guard maxLife > 0 else { return 0 }
        return min(1, max(0, life / maxLife))
    }
}

struct WeatherPlay {
    enum Phase { case preparing, flying, landed }
    let weather: ResolvedWeather
    let direction: CGFloat
    var targetX: CGFloat
    var floorY: CGFloat
    var phase: Phase = .preparing
    var elapsed: Double = 0

    func leafCenter(for pet: Pet) -> CGPoint? {
        guard weather == .wind, elapsed < 2.36 else { return nil }
        let run = min(1, max(0, elapsed - 0.48))
        let lift = min(1, max(0, (elapsed - 1.48) / 0.88))
        let reach = pet.w / 2 + 14 * pet.px * pet.def.sprite.pixelDensity
        let offset = -60 + (94 + reach) * min(1, elapsed / 0.48) - 34 * run + 90 * lift
        return CGPoint(x: pet.cx + direction * offset,
                       y: floorY + pet.h * 0.52 + 8 * sin(elapsed * 6) + 67 * lift)
    }

    var frame: WeatherFrame {
        .play(weather, Int((elapsed * 25).rounded()))
    }

    var speed: CGFloat {
        if weather == .wind && phase == .preparing && elapsed >= 0.48 { return 108 }
        if weather == .rain && phase == .landed {
            let progress = min(1, max(0, (elapsed - 1.12) / 0.56))
            return elapsed < 1.12 ? 0 : 128 * (1 - progress)
        }
        return 0
    }
}

struct PetWeatherState {
    static let launchDuration = 0.14
    static let hitDuration = 0.32
    static let chaseDuration = 0.9

    var play: WeatherPlay?
    var groundSlipTimer: Double = 0
    var groundSlipVelocity: CGFloat = 0
    var groundSlipCooldown: Double = .random(in: 4...9)
    var climbSlipCooldown: Double = .random(in: 7...14)
    var windKnockdownCooldown: Double = .random(in: 8...16)
    var windQuipCooldown: Double = .random(in: 8...15)
    var floatTimer: Double = 0
    var snowChaseTimer: Double = 0
    var snowballQuipCooldown: Double = 0
    var snowballChargeTimer: Double = 0
    var snowballChargeDuration: Double = 0.38
    var snowballChargeTargetID: String?
    var snowballChargeTargetPoint: CGPoint?
    var snowballChargeShouldChase = false
    var snowballChargeParticleTimer: Double = 0
    var snowballHitTimer: Double = 0
    var snowballHitSquish: CGFloat = 0
    var snowballLaunchTimer: Double = 0
    var snowballSquish: CGFloat = 0
}

final class Pet {
    let def: AgentDef
    var personality: PetPersonality
    var stats = AgentStats() {
        didSet { refreshTimeDerived(now: Date()) }
    }
    var level = 1
    var capturedAt: Date? = nil {
        didSet { refreshTimeDerived(now: Date()) }
    }
    var growthXP: Int = 0
    var activeDays: Int = 0
    var isForegroundActive: Bool = false {
        didSet { if isForegroundActive != oldValue { refreshTimeDerived(now: Date()) } }
    }
    private(set) var hunger: HungerState = .skinny
    private(set) var working: Bool = false

    // 全局屏幕坐标（NSScreen 坐标系）
    var x: CGFloat = 0, y: CGFloat = 0
    var vx: CGFloat = 0, vy: CGFloat = 0
    var dx: CGFloat = 0
    // 在 floor/ceiling 为左右方向(±1)，在 leftWall/rightWall 为上下方向(±1)。
    var facing: CGFloat = 1 {
        didSet { if facing != oldValue { resetMotionFrame() } }
    }
    var walkSpeed: CGFloat = 42

    var state: PetState = .fall {
        didSet {
            if state != oldValue { resetMotionFrame() }
            if state != .returningToNest { nestRoute = nil }
            if state != .fall { fallCanGrabWall = false }
        }
    }
    var activity: PetActivity = .idle
    var activityDuration: Double = 0
    var activityFacing: CGFloat = 1
    var surface: BorderSurface = .floor {
        didSet { if surface != oldValue { resetMotionFrame() } }
    }
    var windowGrip: WindowGrip?
    var edgeLeap: EdgeLeap?
    var fallCanGrabWall = false
    var nextEdgeLeapAt: Double = 0
    var climbTargetY: CGFloat = 0
    var stateTimer: Double = 0
    var motionPlayer = MotionPlayer()
    var frame: Int { motionPlayer.frame }
    var blinkTimer = Double.random(in: 2...5)
    var blinking = false
    var gaze = PetGaze()
    var reaction: (expression: PetExpression, until: Double)?
    var meetCooldown: Double = 0

    // 宠物窝与进程在线状态
    var inNest: Bool = false
    var nestRoute: NestRoute?
    var appRunning: Bool = true
    var wakeGraceUntil: Date = .distantPast
    var mode: PresenceMode = .auto

    var bubble: String?
    var bubbleTimer: Double = 0
    weak var standingOn: Pet? {
        didSet {
            if standingOn !== oldValue { stackRestRemaining = nil }
        }
    }
    var stackRestRemaining: CGFloat?
    var stackLoad: CGFloat = 0
    // 用成长倍率和胖瘦估重，避免画布留白、像素密度和压扁动画改变重量。
    var stackWeight: CGFloat {
        let size = Self.stagePixels[stage]
        switch hunger {
        case .skinny: return size
        case .normal: return size * 1.25
        case .chubby: return size * 1.6
        }
    }
    static let maxStackCompression: CGFloat = 0.62
    var compression: CGFloat = 0
    // 摸头揉扁状态、弹簧回弹与随机情绪参数
    var petSquish: CGFloat = 0
    var petSquishVel: CGFloat = 0
    var pettingTimer: Double = 0
    var petHoldDuration: Double = 0
    var petPatience: Double = 3.6
    var petCooldown: Double = 0
    var petSprintTimer: Double = 0
    var petSprintSpeedMul: CGFloat = 1
    var petShyLookBack = false
    var petTickleJumps = 0
    var petTickleShakeTimer: Double = 0
    var petRollResolved = false
    var petRubAccum: CGFloat = 0
    var petLastRubDir: CGFloat = 0
    var petHeartCooldown: Double = 0
    var petQuipCooldown: Double = 0
    var sleepZzzTimer: Double = 0.6
    var weather = PetWeatherState()
    var laser = PetLaserState()
    var hideSeek = PetHideAndSeekState()
    var pinball = PetPinballState()
    var slingshot = PetSlingshotState()
    // 左键戳一戳专属反应状态
    var pokeComboCount = 0
    var lastPokeTime: Double = -10
    var pokeSpinTimer: Double = 0
    var pokeSpinFlipTimer: Double = 0
    var pokeFaintTimer: Double = 0
    var pokeStartledLook = false
    var particles: [Particle] = []

    init(def: AgentDef) {
        self.def = def
        self.personality = def.defaultPersonality
        if let raw = UserDefaults.standard.string(forKey: "pawherd.mode.\(def.id)"),
           let saved = PresenceMode(rawValue: raw) {
            self.mode = saved
        }
        refreshTimeDerived(now: Date())
    }

    func refreshTimeDerived(now: Date) {
        let hasActivity = stats.sessions > 0 || stats.activeSeconds >= 60
        if !hasActivity {
            if let capturedAt, now.timeIntervalSince(capturedAt) < 86400 {
                hunger = .normal
            } else {
                hunger = .skinny
            }
        } else {
            let idle = now.timeIntervalSince(stats.lastActive)
            if idle > 3 * 86400 {
                if let capturedAt, now.timeIntervalSince(capturedAt) < 86400 {
                    hunger = .normal
                } else {
                    hunger = .skinny
                }
            } else if idle < 86400 && (stats.tokens > 0 || stats.recent24hSeconds >= 1200) {
                hunger = .chubby
            } else {
                hunger = .normal
            }
        }
        working = isForegroundActive || now.timeIntervalSince(stats.lastActive) < 120
    }

    func updateParticles(_ dt: CGFloat) {
        guard !particles.isEmpty else { return }
        var writeIdx = 0
        var snowballTrails: [Particle] = []
        for i in 0..<particles.count {
            var q = particles[i]
            if q.kind == .snowball {
                q.vy -= 520 * dt
                q.trailTimer -= dt
            }
            q.x += q.vx * dt
            q.y += q.vy * dt
            if q.kind == .exclamation {
                let elapsed = q.maxLife - q.life
                q.x = cx + facing * w * 0.46 + elapsed * q.vx
                q.y = top - 8 + elapsed * q.vy
            }
            q.life -= dt
            if q.life > 0 {
                if q.kind == .snowball, q.trailTimer <= 0, q.life > 0.08 {
                    let life: CGFloat = 0.22
                    snowballTrails.append(Particle(
                        x: q.x - q.vx * 0.015,
                        y: q.y - q.vy * 0.015,
                        vx: .random(in: -8...8),
                        vy: .random(in: -5...5),
                        life: life,
                        kind: .snowTrail,
                        maxLife: life,
                        renderCenterOffset: CGPoint(x: 2.1, y: 2.1)
                    ))
                    q.trailTimer = 0.045
                }
                particles[writeIdx] = q
                writeIdx += 1
            }
        }
        if writeIdx < particles.count {
            particles.removeSubrange(writeIdx..<particles.count)
        }
        particles.append(contentsOf: snowballTrails)
    }

    private func resetMotionFrame() {
        motionPlayer = MotionPlayer()
    }

    func setMode(_ newMode: PresenceMode) {
        mode = newMode
        if newMode == .auto {
            UserDefaults.standard.removeObject(forKey: "pawherd.mode.\(def.id)")
        } else {
            UserDefaults.standard.set(newMode.rawValue, forKey: "pawherd.mode.\(def.id)")
        }
    }

    var hungerLabel: String {
        switch hunger {
        case .chubby: return L10n.tr("圆润饱满", en: "Plump", ja: "まるまる")
        case .normal: return L10n.tr("体型标准", en: "Balanced", ja: "ふつう")
        case .skinny: return L10n.tr("饿瘦了🥺", en: "Hungry 🥺", ja: "ぺこぺこ🥺")
        }
    }

    var variant: SpriteVariant { def.sprite.variant(hunger) }
    var stage: Int { level < 5 ? 0 : level < 12 ? 1 : level < 25 ? 2 : 3 }
    /// 桌面渲染统一锁定 0.5pt 步长（在 2× Retina 下严格对应 2px / 3px / 4px 物理像素），消除非整数倍率锯齿
    private static let stagePixels: [CGFloat] = [1.0, 1.5, 2.0, 2.0]
    var px: CGFloat { Self.stagePixels[stage] / def.sprite.pixelDensity }
    var spriteW: CGFloat { CGFloat(variant.width) * px }
    var spriteH: CGFloat { CGFloat(variant.height) * px }

    private var effectiveSquish: CGFloat { min(max(0.36, compression), max(-0.08, compression + petSquish)) }
    var w: CGFloat { spriteW * (1 + effectiveSquish * 0.42 + compression * 0.13) }
    var h: CGFloat { spriteH * (1 - effectiveSquish) }

    var cx: CGFloat { x + w / 2 }
    var cy: CGFloat { y + h / 2 }
    var top: CGFloat { y + h }
    var rect: CGRect { CGRect(x: x, y: y, width: w, height: h) }
    var grounded: Bool { (state == .idle || state == .walk || state == .sleep) && surface == .floor }
    var isBeingPetted: Bool { pettingTimer > 0 }
    var isFainting: Bool { pokeFaintTimer > 0 }

    func resetPetting() {
        pettingTimer = 0
        petHoldDuration = 0
        petRubAccum = 0
        petLastRubDir = 0
        petRollResolved = false
        pokeFaintTimer = 0
        pokeSpinTimer = 0
        pokeStartledLook = false
    }
    var activityProgress: CGFloat {
        guard activityDuration > 0 else { return 0 }
        return CGFloat(min(1, max(0, 1 - stateTimer / activityDuration)))
    }

    func say(_ text: String, _ dur: Double = 2.5) {
        bubble = text
        bubbleTimer = dur
    }

    func hearts(_ n: Int = 3) { emit(.heart, count: n) }

    func emit(_ kind: ParticleKind, count: Int = 2) {
        for _ in 0..<count {
            let vx: CGFloat
            let vy: CGFloat
            let life: CGFloat
            switch kind {
            case .zzz:
                vx = .random(in: 6...16)
                vy = .random(in: 18...30)
                life = 1.6
            case .exclamation:
                vx = facing * 6
                vy = 17
                life = 0.58
            case .anger:
                vx = .random(in: -22...22)
                vy = .random(in: 38...68)
                life = 1.1
            case .sweat:
                vx = facing >= 0 ? .random(in: 10...24) : .random(in: -24 ... -10)
                vy = .random(in: 15...35)
                life = 1.0
            case .star:
                vx = .random(in: -38...38)
                vy = .random(in: 55...95)
                life = 1.1
            case .heart:
                vx = .random(in: -24...24)
                vy = .random(in: 45...85)
                life = 1.2
            case .snowball:
                vx = 0
                vy = 0
                life = 1.2
            case .snowballCharge, .snowTrail, .snowflake, .snowImpact:
                vx = .random(in: -16...16)
                vy = .random(in: -8...20)
                life = 0.32
            }
            if kind == .exclamation {
                particles.append(Particle(x: cx + facing * w * 0.46, y: top - 8,
                                          vx: vx, vy: vy, life: life, kind: kind, maxLife: life))
                continue
            }
            particles.append(Particle(x: cx + .random(in: -12...12), y: top + 4,
                                      vx: vx, vy: vy, life: life, kind: kind))
        }
    }

    func isSupported(by o: Pet) -> Bool {
        var p = standingOn
        while let q = p { if q === o { return true }; p = q.standingOn }
        return false
    }

    var depth: Int {
        var d = 0, p = standingOn
        while let q = p, d < 20 { d += 1; p = q.standingOn }
        return d
    }
}
