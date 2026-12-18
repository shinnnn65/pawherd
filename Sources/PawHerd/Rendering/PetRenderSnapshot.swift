import AppKit

/// Shared desktop atmosphere state and geometry for all three overlay renderers.
struct DesktopAtmosphereRenderSnapshot {
    private var playParticles: [DesktopAtmosphereParticle] = []
    let environment: PetWorld.CabinEnvironment
    let time: Double
    let screen: CGRect
    let accumulationSpans: [DesktopAtmosphere.AccumulationSpan]
    let occludingRects: [DesktopAtmosphere.WindowOccluder]

    var shouldRender: Bool { environment.hasVisibleAtmosphere }

    init(world: PetWorld, screen: CGRect) {
        environment = world.cabinEnv
        time = world.t
        self.screen = screen
        accumulationSpans = world.atmosphereAccumulationSpans(
            intersecting: screen,
            coversWindows: world.cabinEnv.coversWindows
        )
        occludingRects = world.cabinEnv.coversWindows
            ? []
            : world.occludingWindowRects(intersecting: screen)
        if environment.desktopAtmosphereEnabled {
            for pet in world.pets where !pet.inNest {
                if let play = pet.weather.play, play.weather == environment.weather {
                    DesktopAtmosphere.appendPlay(play, for: pet, into: &playParticles)
                }
            }
        }
    }

    func fillParticles(into buffer: inout [DesktopAtmosphereParticle]) {
        DesktopAtmosphere.fillParticles(
            into: &buffer,
            env: environment,
            time: time,
            screen: screen,
            accumulationSpans: accumulationSpans,
            occludingRects: occludingRects
        )
        buffer.append(contentsOf: playParticles)
    }
}

/// Shared cache key for CPU/CALayer pet sprite bitmaps.
struct PetSpriteKey: Hashable {
    let gaze: EyeOffset
    let expression: PetExpression
    let weather: WeatherFrame?
    let petID: String
    let hunger: HungerState
    let surface: BorderSurface
    let facingPositive: Bool
    let isHeldPose: Bool
    let frame: Int
    let resting: Bool
    let sitting: Bool
    let eyesClosed: Bool
    let cursorDimmed: Bool
    let pinballMode: PinballVisualMode
    let pinballRollPhase: Int
}

/// Shared visual state snapshot for a desktop pet across all three overlay backends
/// (`SpriteLayerOverlayView`, `PetView`, and `MetalOverlayView`).
struct PetRenderSnapshot {
    private let weatherPose: WeatherPose?
    let sprite: Sprite
    let variant: SpriteVariant
    let surface: BorderSurface
    let facing: CGFloat
    let motionFrame: Int?
    let heldFrame: Int?
    let eyesClosed: Bool
    let cursorDimmed: Bool
    let isSittingSleep: Bool
    let usesRestFrame: Bool
    let restScale: CGFloat
    let drawOrigin: CGPoint
    let scaleX: CGFloat
    let scaleY: CGFloat
    let px: CGFloat
    let crownOrigin: CGPoint?
    let badgeLayout: PixelGeneSynthesizer.FloatingBadgeLayout?
    let snowballHitFlashOpacity: CGFloat
    let visibleClipRect: CGRect?
    let pinballMode: PinballVisualMode
    let pinballRollPhase: Int
    let spriteKey: PetSpriteKey
    let atlasKey: MetalEngine.AtlasPetKey

    var cursorColor: NSColor? {
        cursorDimmed ? sprite.dimmedCursorColor : nil
    }

    var pinballOutlineColor: NSColor? {
        PetPinballArtwork.rimColor(for: pinballMode)
    }

    func withPinballTrail(mode: PinballVisualMode, rollPhase: Int) -> PetRenderSnapshot {
        let phase = (mode == .ball || mode == .boostBall) ? ((rollPhase % 4) + 4) % 4 : 0
        let nextKey = PetSpriteKey(
            gaze: spriteKey.gaze,
            expression: spriteKey.expression,
            weather: spriteKey.weather,
            petID: spriteKey.petID,
            hunger: spriteKey.hunger,
            surface: spriteKey.surface,
            facingPositive: spriteKey.facingPositive,
            isHeldPose: spriteKey.isHeldPose,
            frame: spriteKey.frame,
            resting: spriteKey.resting,
            sitting: spriteKey.sitting,
            eyesClosed: spriteKey.eyesClosed,
            cursorDimmed: spriteKey.cursorDimmed,
            pinballMode: mode,
            pinballRollPhase: phase
        )
        return PetRenderSnapshot(
            weatherPose: weatherPose,
            sprite: sprite,
            variant: variant,
            surface: surface,
            facing: facing,
            motionFrame: motionFrame,
            heldFrame: heldFrame,
            eyesClosed: eyesClosed,
            cursorDimmed: cursorDimmed,
            isSittingSleep: isSittingSleep,
            usesRestFrame: usesRestFrame,
            restScale: restScale,
            drawOrigin: drawOrigin,
            scaleX: scaleX,
            scaleY: scaleY,
            px: px,
            crownOrigin: nil,
            badgeLayout: nil,
            snowballHitFlashOpacity: 0,
            visibleClipRect: nil,
            pinballMode: mode,
            pinballRollPhase: phase,
            spriteKey: nextKey,
            atlasKey: .desktopPet(nextKey)
        )
    }

    private init(
        weatherPose: WeatherPose?,
        sprite: Sprite,
        variant: SpriteVariant,
        surface: BorderSurface,
        facing: CGFloat,
        motionFrame: Int?,
        heldFrame: Int?,
        eyesClosed: Bool,
        cursorDimmed: Bool,
        isSittingSleep: Bool,
        usesRestFrame: Bool,
        restScale: CGFloat,
        drawOrigin: CGPoint,
        scaleX: CGFloat,
        scaleY: CGFloat,
        px: CGFloat,
        crownOrigin: CGPoint?,
        badgeLayout: PixelGeneSynthesizer.FloatingBadgeLayout?,
        snowballHitFlashOpacity: CGFloat,
        visibleClipRect: CGRect?,
        pinballMode: PinballVisualMode,
        pinballRollPhase: Int,
        spriteKey: PetSpriteKey,
        atlasKey: MetalEngine.AtlasPetKey
    ) {
        self.weatherPose = weatherPose
        self.sprite = sprite
        self.variant = variant
        self.surface = surface
        self.facing = facing
        self.motionFrame = motionFrame
        self.heldFrame = heldFrame
        self.eyesClosed = eyesClosed
        self.cursorDimmed = cursorDimmed
        self.isSittingSleep = isSittingSleep
        self.usesRestFrame = usesRestFrame
        self.restScale = restScale
        self.drawOrigin = drawOrigin
        self.scaleX = scaleX
        self.scaleY = scaleY
        self.px = px
        self.crownOrigin = crownOrigin
        self.badgeLayout = badgeLayout
        self.snowballHitFlashOpacity = snowballHitFlashOpacity
        self.visibleClipRect = visibleClipRect
        self.pinballMode = pinballMode
        self.pinballRollPhase = pinballRollPhase
        self.spriteKey = spriteKey
        self.atlasKey = atlasKey
    }

    init(pet p: Pet, world: PetWorld, scale: CGFloat, quantizeSleepBreath: Bool = true) {
        let sp = p.def.sprite
        let v = p.variant
        let surface = p.surface
        let facing = p.facing
        let usesMotion = p.state.usesLocomotionFrames && (p.state != .returningToNest || p.vx != 0)
        let heldFrame = world.heldFrame(for: p)
        let snowFrame = world.cabinEnv.desktopAtmosphereEnabled && world.cabinEnv.weather == .snow
            && (p.state == .idle || p.state == .walk) && !p.isBeingPetted && !p.isFainting
            ? WeatherFrame.snowball(p.weather) : nil
        let laserFrame = (p.state == .idle || p.state == .walk) && !p.isBeingPetted && !p.isFainting
            ? WeatherFrame.laser(p.laser) : nil
        let weather = heldFrame == nil && surface == .floor ? p.weather.play?.frame ?? snowFrame ?? laserFrame : nil
        let motion = weather?.pose
        weatherPose = motion
        let frame = usesMotion && weather == nil ? p.frame : nil
        let expression = p.expression(at: world.t, heldFor: heldFrame.map { _ in world.t - world.grabStartedAt },
                                      weatherFrame: weather)
        let eyesClosed = motion?.closed == true || (expression == .neutral && p.blinking)
            || p.state == .sleep || p.isBeingPetted || p.isFainting

        var cursorDimmed = false
        if sp.dimmedCursorColor != nil {
            let period = p.working ? 0.62 : 1.45
            cursorDimmed = p.state == .sleep || world.t.truncatingRemainder(dividingBy: period) >= period * 0.78
        }

        let isSittingSleep = heldFrame == nil && p.state == .sleep && p.surface == .floor && !p.isBeingPetted && !p.isFainting
        let usesRestFrame = weather == nil && heldFrame == nil && !isSittingSleep && !p.isBeingPetted && !p.isFainting
            && abs(p.petSquish) < 0.01 && v.resting != nil && p.state == .idle && p.activity == .idle
            && p.stackLoad == 0 && p.standingOn == nil && p.compression == 0 && p.surface == .floor
            && world.t.truncatingRemainder(dividingBy: 3.4) > 2.4

        let restScale: CGFloat
        if let motion {
            restScale = 1 - motion.squish
        } else if heldFrame != nil || usesRestFrame {
            restScale = 1
        } else if p.surface == .floor && p.standingOn == nil && p.stackLoad == 0 && p.compression == 0
                    && (p.state == .idle || p.state == .sleep) {
            if p.state == .sleep && !p.isBeingPetted {
                let rawWave = 0.5 + 0.5 * sin(world.t * 2.1)
                let breath = quantizeSleepBreath ? (Double(8) * rawWave).rounded() / 8.0 : rawWave
                restScale = 1 - 0.035 * CGFloat(breath)
            } else if p.activity == .stretch {
                restScale = 1 + 0.14 * sin(.pi * p.activityProgress)
            } else {
                restScale = 1
            }
        } else {
            restScale = 1
        }

        let tickleShake: CGFloat = p.petTickleShakeTimer > 0 ? CGFloat(sin(world.t * 48) * 2.2) : 0
        let inPinballAir = world.isPetPinballActive
            && p.pinball.sessionID == world.pinballSessionID
            && p.pinball.phase == .airborne
        let inSlingshotBall = world.isSlingshotDefenseActive
            && p.slingshot.sessionID == world.slingshotSessionID
            && (p.slingshot.phase == .loaded || p.slingshot.phase == .aiming || p.slingshot.phase == .flying)
        let inAirBall = inPinballAir || inSlingshotBall
        let pinballMode: PinballVisualMode
        let pinballRollPhase: Int
        if inPinballAir {
            pinballMode = p.pinball.visualMode
            pinballRollPhase = (pinballMode == .ball || pinballMode == .boostBall) ? ((p.pinball.rollPhase % 4) + 4) % 4 : 0
        } else if inSlingshotBall {
            pinballMode = (p.slingshot.isFullCharge || p.slingshot.boostTimer > 0) ? .boostBall : .ball
            pinballRollPhase = ((p.slingshot.rollPhase % 4) + 4) % 4
        } else {
            pinballMode = .none
            pinballRollPhase = 0
        }
        let tuckFactor: CGFloat = pinballMode == .tucking ? 0.88 : 1.0
        let pinballSX: CGFloat = inPinballAir ? p.pinball.scaleX * tuckFactor : (inSlingshotBall ? p.slingshot.scaleX : 1)
        let pinballSY: CGFloat = inPinballAir ? p.pinball.scaleY * tuckFactor : (inSlingshotBall ? p.slingshot.scaleY : 1)
        let scaleX = p.w / p.spriteW * (1 + (motion?.squish ?? 0) * 0.42) * pinballSX
        let scaleY = p.h / p.spriteH * restScale * pinballSY
        let inset = motion == nil ? 0 : CGFloat(v.weatherInset + v.height / 4) * p.px
        let pinballCanvasW: CGFloat
        let pinballCanvasH: CGFloat
        switch pinballMode {
        case .ball, .boostBall:
            let sz = CGFloat(PetPinballArtwork.featuredBallCanvasSize(for: v.standing)) * p.px
            pinballCanvasW = sz
            pinballCanvasH = sz
        case .parachute:
            pinballCanvasW = CGFloat(v.width + PetPinballArtwork.parachutePadX * 2) * p.px
            pinballCanvasH = CGFloat(v.height + PetPinballArtwork.parachutePadTop) * p.px
        case .none, .tucking, .danger:
            pinballCanvasW = p.spriteW
            pinballCanvasH = p.spriteH
        }
        let parachuteSway: CGFloat = pinballMode == .parachute ? CGFloat(sin(p.pinball.parachuteSwayPhase) * 4.0) : 0
        let parachuteBob: CGFloat = pinballMode == .parachute ? CGFloat(cos(p.pinball.parachuteSwayPhase * 2) * 1.8) : 0
        let dangerJitter: CGFloat = pinballMode == .danger ? CGFloat(sin(world.t * 58) * 2.4) : 0
        let slingshotShiver: CGFloat = (inSlingshotBall && p.slingshot.phase == .aiming && p.slingshot.isFullCharge)
            ? CGFloat(sin(world.t * 68) * 1.2) : 0
        let originX = inAirBall
            ? (p.cx - pinballCanvasW * scaleX / 2 + parachuteSway + dangerJitter + slingshotShiver)
            : (p.cx - (p.spriteW / 2 + inset) * scaleX)
        let ceilingLift: CGFloat = (surface == .ceiling && heldFrame == nil) ? CGFloat(v.ceilingGripRow) * p.px * scaleY : 0
        let safeScale = max(1, scale)
        let baseDrawY = inAirBall
            ? (p.cy - pinballCanvasH * scaleY / 2 + parachuteBob)
            : (p.y + ceilingLift + (motion?.bob ?? 0) * p.px)
        let drawX = ((originX + tickleShake) * safeScale).rounded() / safeScale
        let drawY = (baseDrawY * safeScale).rounded() / safeScale

        self.sprite = sp
        self.variant = v
        self.surface = surface
        self.facing = facing
        self.motionFrame = frame
        self.heldFrame = heldFrame
        self.eyesClosed = eyesClosed
        self.cursorDimmed = cursorDimmed
        self.isSittingSleep = isSittingSleep
        self.usesRestFrame = usesRestFrame
        self.restScale = restScale
        self.drawOrigin = CGPoint(x: drawX, y: drawY)
        self.scaleX = scaleX
        self.scaleY = scaleY
        self.px = p.px
        let hideConcealed = world.isHideAndSeekActive
            && p.hideSeek.sessionID == world.hideSeekSessionID
            && p.hideSeek.phase != .none
            && p.hideSeek.phase != .caught
            && p.hideSeek.phase != .escaped
        self.crownOrigin = (!hideConcealed && !inAirBall && p.stage >= 3 && surface == .floor)
            ? CGPoint(x: p.cx - 2.5 * p.px * 0.6, y: p.y + p.h * restScale + 2)
            : nil
        self.badgeLayout = (hideConcealed || inAirBall) ? nil : PixelGeneSynthesizer.floatingBadgeLayout(for: p, restScale: restScale, time: world.t)
        self.snowballHitFlashOpacity = min(1, max(0, CGFloat(p.weather.snowballHitTimer / PetWeatherState.hitDuration)))
        self.visibleClipRect = (world.isHideAndSeekActive && p.hideSeek.sessionID == world.hideSeekSessionID)
            ? p.hideSeek.visibleClipRect
            : nil
        self.pinballMode = pinballMode
        self.pinballRollPhase = pinballRollPhase
        var gaze = p.gaze.offset
        if eyesClosed || !expression.tracksGaze { gaze = EyeOffset() }
        // Weather artwork is mirrored after the face is drawn.
        if motion != nil && facing < 0 { gaze.x = -gaze.x }
        self.spriteKey = PetSpriteKey(
            gaze: gaze,
            expression: expression,
            weather: weather,
            petID: p.def.id,
            hunger: p.hunger,
            surface: surface,
            facingPositive: facing >= 0,
            isHeldPose: heldFrame != nil,
            frame: heldFrame ?? frame ?? -1,
            resting: usesRestFrame,
            sitting: isSittingSleep,
            eyesClosed: eyesClosed,
            cursorDimmed: cursorDimmed,
            pinballMode: pinballMode,
            pinballRollPhase: pinballRollPhase
        )
        self.atlasKey = .desktopPet(spriteKey)
    }

    func makeRows() -> [String] {
        switch pinballMode {
        case .ball:
            let base = PetPinballArtwork.makeFeaturedTuckedBall(from: variant.standing, eyeBackground: variant.eyeBackground, dizzy: false)
            return PetPinballArtwork.rotate90(base, steps: pinballRollPhase)
        case .boostBall:
            let base = PetPinballArtwork.makeFeaturedTuckedBall(from: variant.standing, eyeBackground: variant.eyeBackground, dizzy: true)
            return PetPinballArtwork.rotate90(base, steps: pinballRollPhase)
        case .parachute:
            return PetPinballArtwork.makeParachutePose(withoutArms: variant.withoutArms, standing: variant.standing, limbFill: variant.limbFill, armRow: variant.armRow)
        case .none, .tucking, .danger:
            break
        }
        let expression = spriteKey.expression
        func posed(_ closed: Bool) -> [String] {
            if let motion = weatherPose { return variant.weatherRows(motion, closed) }
            if let heldFrame { return variant.heldRows(near: surface, frame: heldFrame, eyesClosed: closed) }
            return variant.rows(surface: surface, facing: facing, frame: motionFrame,
                                resting: usesRestFrame, sitting: isSittingSleep, eyesClosed: closed)
        }
        let source = posed(expression == .neutral && eyesClosed)
        let rows: [String]
        if expression == .neutral && spriteKey.gaze == EyeOffset() {
            rows = source
        } else if let rig = FaceRig(rows: source, palette: sprite.palette) {
            rows = rig.rows(expression, mouthPose: spriteKey.weather?.mouthPose, gaze: spriteKey.gaze)
        } else {
            rows = eyesClosed ? posed(true) : source
        }
        guard let motion = weatherPose else { return rows }
        let padding = variant.height / 4
        return rows.enumerated().map { index, row in
            let lean = Int((motion.lean * CGFloat(rows.count - 1 - index)).rounded())
            let left = min(2 * padding, max(0, padding + lean))
            let line = String(repeating: ".", count: left) + row
                + String(repeating: ".", count: 2 * padding - left)
            return facing < 0 ? String(line.reversed()) : line
        }
    }

    /// Two crisp pixels of exterior snow glow. Flooding from the canvas edge keeps
    /// facial cutouts and other enclosed transparent cells from glowing internally.
    func makeSnowballHitAuraRows() -> [String] {
        let source = makeRows()
        let sourceWidth = source.map(\.count).max() ?? 0
        guard sourceWidth > 0, !source.isEmpty else { return [] }

        let padding = 2
        let width = sourceWidth + padding * 2
        let height = source.count + padding * 2
        var body = Array(repeating: Array(repeating: false, count: width), count: height)
        for (row, line) in source.enumerated() {
            for (column, pixel) in line.enumerated() where pixel != "." {
                body[row + padding][column + padding] = true
            }
        }

        var exterior = Array(repeating: Array(repeating: false, count: width), count: height)
        var queue: [(Int, Int)] = []
        func enqueueExterior(_ x: Int, _ y: Int) {
            guard x >= 0, x < width, y >= 0, y < height,
                  !body[y][x], !exterior[y][x]
            else { return }
            exterior[y][x] = true
            queue.append((x, y))
        }

        for x in 0..<width {
            enqueueExterior(x, 0)
            enqueueExterior(x, height - 1)
        }
        for y in 0..<height {
            enqueueExterior(0, y)
            enqueueExterior(width - 1, y)
        }

        var queueIndex = 0
        while queueIndex < queue.count {
            let (x, y) = queue[queueIndex]
            queueIndex += 1
            enqueueExterior(x - 1, y)
            enqueueExterior(x + 1, y)
            enqueueExterior(x, y - 1)
            enqueueExterior(x, y + 1)
        }

        var aura = Array(repeating: Array(repeating: Character("."), count: width), count: height)
        for y in 0..<height {
            for x in 0..<width where exterior[y][x] {
                var distance = 3
                for dy in -2...2 {
                    for dx in -2...2 {
                        let nx = x + dx
                        let ny = y + dy
                        guard nx >= 0, nx < width, ny >= 0, ny < height, body[ny][nx] else { continue }
                        distance = min(distance, max(abs(dx), abs(dy)))
                    }
                }
                if distance == 1 {
                    aura[y][x] = "W"
                } else if distance == 2 {
                    aura[y][x] = "C"
                }
            }
        }
        return aura.map { String($0) }
    }

    struct ClippedQuadResult: Equatable {
        let dest: CGRect
        let uMin: CGFloat
        let uWidth: CGFloat
        let yBottom: CGFloat
        let yTop: CGFloat
        let vHeight: CGFloat

        var contentsRect: CGRect {
            CGRect(x: uMin, y: yBottom, width: uWidth, height: vHeight)
        }

        func remapTopDownUV(_ uv: SIMD4<Float>) -> SIMD4<Float> {
            SIMD4<Float>(
                uv.x + Float(uMin) * uv.z,
                uv.y + Float(1.0 - yTop) * uv.w,
                Float(uWidth) * uv.z,
                Float(vHeight) * uv.w
            )
        }
    }

    /// Crops a sprite quad to a local visible occlusion rectangle and computes both CALayer and top-down Metal UV slices.
    static func clippedQuad(dest: CGRect, visibleClipLocal: CGRect) -> ClippedQuadResult? {
        guard dest.width > 0, dest.height > 0 else { return nil }
        let cropped = dest.intersection(visibleClipLocal)
        guard !cropped.isNull, cropped.width > 0.5, cropped.height > 0.5 else { return nil }
        let uMin = (cropped.minX - dest.minX) / dest.width
        let uWidth = cropped.width / dest.width
        let yBottom = (cropped.minY - dest.minY) / dest.height
        let yTop = (cropped.maxY - dest.minY) / dest.height
        let vHeight = cropped.height / dest.height
        return ClippedQuadResult(
            dest: cropped,
            uMin: uMin,
            uWidth: uWidth,
            yBottom: yBottom,
            yTop: yTop,
            vHeight: vHeight
        )
    }
}

/// The artwork extends beyond the fixed interactive doorway and into the floor margin.
struct CabinScene: Hashable {
    static let side = 9
    static let columns = PortalArtwork.width + 2 * side
    static let rows = PortalArtwork.height + 2
    static let margin = CGFloat(side) * PortalArtwork.pixel
    let theme: WorldTheme
    let weather: ResolvedWeather
    let night: Bool
    let snow: Int
    let rain: Int
    let leaves: Int

    init(_ env: PetWorld.CabinEnvironment, theme: WorldTheme = AppearanceManager.shared.worldTheme) {
        self.theme = theme
        weather = env.weather
        night = env.isNight
        snow = Int(ceil(env.snowProgress * 4))
        rain = Int(ceil(env.rainProgress * 3))
        leaves = Int(ceil(env.windProgress * 3))
    }

    static func origin(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - margin, y: point.y - 2 * PortalArtwork.pixel)
    }
}
