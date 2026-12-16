import AppKit

// MARK: - 活着的满画幅 2.5D 等距像素宠物空间画布

final class PetRoomCanvasView: NSView {
    private final class DrawingView: NSView {
        private let fillsBounds: Bool
        var paint: ((CGContext) -> Void)?

        init(opaque: Bool = false) {
            self.fillsBounds = opaque
            super.init(frame: .zero)
            wantsLayer = true
            layerContentsRedrawPolicy = .onSetNeedsDisplay
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

        override var isOpaque: Bool { fillsBounds }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func draw(_ dirtyRect: NSRect) {
            guard let ctx = NSGraphicsContext.current?.cgContext else { return }
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            ctx.interpolationQuality = .none
            paint?(ctx)
            ctx.restoreGState()
        }
    }

    typealias GridMetrics = (gridW: Int, gridH: Int, cx: Double, topY: Double, halfW: Double)

    private enum ActorMode {
        case walk
        case idle
        case sleep
    }

    private struct RoomParticle {
        var u: CGFloat
        var v: CGFloat
        var z: CGFloat
        var vu: CGFloat
        var vv: CGFloat
        var vz: CGFloat
        var life: CGFloat
        var maxLife: CGFloat
        var kind: ParticleKind
    }

    private final class RoomPetActor {
        let pet: Pet
        var u: CGFloat
        var v: CGFloat
        var targetU: CGFloat
        var targetV: CGFloat
        var facing: CGFloat = 1
        var mode: ActorMode = .idle
        var timer: Double = 2.0
        var animTimer: Double = 0
        var frame: Int = 0
        var blinkTimer: Double = Double.random(in: 2...5)
        var blinking = false
        var bounceZ: CGFloat = 0
        var bounceVel: CGFloat = 0
        var bubble: String?
        var bubbleTimer: Double = 0

        init(pet: Pet, index: Int) {
            self.pet = pet
            let presets: [(CGFloat, CGFloat)] = [
                (0.28, 0.44),
                (0.54, 0.28),
                (0.66, 0.50),
                (0.36, 0.70),
                (0.56, 0.72),
                (0.24, 0.26),
                (0.74, 0.34),
            ]
            let pos = presets[index % presets.count]
            self.u = pos.0
            self.v = pos.1
            self.targetU = pos.0
            self.targetV = pos.1
            self.mode = (index % 2 == 0) ? .sleep : .idle
            self.timer = Double.random(in: 2.5...7.0)
            self.facing = Bool.random() ? 1 : -1
            if self.mode == .idle && index % 3 == 1 {
                self.bubble = "..."
                self.bubbleTimer = 4.5
            }
        }
    }

    private struct BackdropCacheKey: Equatable {
        let gridW: Int
        let gridH: Int
        let isDark: Bool
        let lighting: RoomTimeLighting
        let foodBucket: Int
        let showFootprints: Bool
        let theme = AppearanceManager.shared.worldTheme
        let revision = AppearanceManager.shared.worldTheme.layout.revision
    }

    private struct RoomSpriteKey: Hashable {
        let petID: String
        let hunger: HungerState
        let facingPositive: Bool
        let walkFrame: Int
        let resting: Bool
        let sleeping: Bool
        let closedEyes: Bool
        let tintQuantized: Int
    }

    private struct ActorAppearance: Equatable {
        let size: CGSize
        let spriteKey: RoomSpriteKey
        let spriteOrigin: CGPoint
        let pixelSize: CGFloat
        let backingScale: CGFloat
        let shadow: CGRect
        let selected: Bool
        let zzzOrigin: CGPoint?
        let bubbleKey: BubbleKey?
        let bubbleRect: CGRect?
        let isDark: Bool
    }

    private struct ActorLayer {
        let view = DrawingView()
        var appearance: ActorAppearance?
    }

    struct BubbleKey: Hashable {
        let text: String
        let isSpeech: Bool
        let isDark: Bool
    }

    struct BubbleArtwork {
        let text: NSAttributedString
        let textSize: CGSize
        let size: CGSize
        let raster: CGImage?
    }

    private let useMetal: Bool
    private var metalRoomView: MetalRoomLayerView?
    private var roomSpriteBatch = SpriteBatchBuffer(initialCapacity: 64)
    private var roomUIBatch = SpriteBatchBuffer(initialCapacity: 16)
    private let backdropView = DrawingView(opaque: true)
    private let weatherView = DrawingView()
    private let actorContainer = NSView()
    private let effectsView = DrawingView()
    private var actorLayers: [String: ActorLayer] = [:]
    private var actorOrder: [String] = []
    private let world: PetWorld
    var onSelectPet: ((Pet) -> Void)?
    var onClickWindow: (() -> Void)?
    var onClickEmptyArea: (() -> Void)?
    var selectedPetID: String? {
        didSet { if selectedPetID != oldValue { refreshScene() } }
    }

    private var actors: [String: RoomPetActor] = [:]
    private var particles: [RoomParticle] = []
    private var hoveredPetID: String?
    private var hoveredWindow = false
    var usesExternalClock = false
    private var isAnimating = false
    private var lastRoomStepTime: CFTimeInterval = 0
    private var lastMetalRoomSignature: UInt64 = 0
    private var lastMetalRoomSize: CGSize = .zero
    private var hasPresentedMetalRoom = false

    private var timer: Timer?
    private var lastTick = CACurrentMediaTime()
    var elapsed: Double = 0
    private var trackingArea: NSTrackingArea?
    private var lastDrawnRects: [(pet: Pet, rect: CGRect)] = []
    private var totalTokens: Int = 0
    private var desktopPetCount: Int = 0
    private var cachedBackdrop: (key: BackdropCacheKey, image: CGImage)?
    private var spriteCache = PixelSpriteCache<RoomSpriteKey>(capacity: 256)
    var roomPalette = PixelPalette.day
    private var roomLighting: RoomTimeLighting?
    private var nextLightingCheck: CFTimeInterval = 0
    private var weatherLayout: (kind: ResolvedWeather, size: CGSize)?
    private var effectsKey: (hovered: Bool, emptyMessage: String?, isDark: Bool, size: CGSize)?
    var artworkScale: CGFloat = 0
    var zzzImages: [Bool: CGImage] = [:]
    var bubbleArtwork: [BubbleKey: BubbleArtwork] = [:]

    static let effectHeartColor = hex("FF6B9A")
    static let effectStarColor = hex("FACC15")
    static let rainDarkColor = hex("9CC2F0")
    static let rainLightColor = hex("CFE2F7")
    static let windSashTint = hex("E0F2FE")
    static let windLeafColors = [hex("6BBF59"), hex("EAB308"), hex("4ADE80")]
    static let speechTextColor = hex("2A1B14")
    static let zzzDarkFg = hex("DCE6FF")
    static let zzzLightFg = hex("2D3A59")
    static let zzzDarkOut = hex("0C101B")

    var isoSlope: Double { RoomScene.usesArtwork ? RoomScene.slope : 0.47 }

    init(world: PetWorld, useMetal: Bool = false) {
        self.world = world
        self.useMetal = useMetal && MetalEngine.isAvailable
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        if self.useMetal, let engine = MetalEngine.shared {
            let mv = MetalRoomLayerView(engine: engine)
            self.metalRoomView = mv
            addSubview(mv)
            addSubview(weatherView)
        } else {
            for plane in [backdropView, weatherView, actorContainer, effectsView] { addSubview(plane) }
            backdropView.paint = { [weak self] ctx in self?.drawBackdrop(ctx) }
            effectsView.paint = { [weak self] ctx in self?.drawRoomEffects(ctx) }
        }
        weatherView.paint = { [weak self] ctx in self?.drawWeather(ctx) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Rendering subviews are transparent to input. The canvas handles all room interactions.
        super.hitTest(point) == nil ? nil : self
    }

    override func layout() {
        super.layout()
        refreshScene()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        refreshScene()
    }

    func invalidateBackdrop() {
        weatherLayout = nil
        nextLightingCheck = 0
        hasPresentedMetalRoom = false
        refreshScene()
    }

    var isVisiblyAnimating: Bool {
        isAnimating
            && window?.isVisible == true
            && window?.isMiniaturized == false
            && (window?.occlusionState.contains(.visible) == true)
    }

    func setAnimating(_ active: Bool) {
        isAnimating = active
        if usesExternalClock {
            timer?.invalidate()
            timer = nil
            if active {
                lastTick = CACurrentMediaTime()
                lastRoomStepTime = 0
                hasPresentedMetalRoom = false
                refreshScene()
            }
            return
        }
        if active {
            guard timer == nil else { return }
            lastTick = CACurrentMediaTime()
            refreshScene()
            let fps = useMetal ? 30.0 : 24.0
            let t = Timer(timeInterval: 1.0 / fps, repeats: true) { [weak self] _ in
                self?.step()
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        } else {
            timer?.invalidate()
            timer = nil
        }
    }

    func stepIfNeeded(now: CFTimeInterval) {
        guard isVisiblyAnimating else { return }
        let minInterval = useMetal ? (1.0 / 30.0) : (1.0 / 24.0)
        guard now - lastRoomStepTime + 1e-4 >= minInterval else { return }
        lastRoomStepTime = now
        step()
    }

    func syncPets(_ pets: [Pet], selectedID: String?) {
        totalTokens = pets.reduce(0) { $0 + $1.stats.tokens }
        desktopPetCount = pets.filter { !$0.inNest }.count

        let indoorPets = pets.filter(\.inNest)
        let indoorIDs = Set(indoorPets.map(\.def.id))
        actors = actors.filter { indoorIDs.contains($0.key) }
        for (idx, pet) in indoorPets.enumerated() {
            if actors[pet.def.id] == nil {
                actors[pet.def.id] = RoomPetActor(pet: pet, index: idx)
            }
        }
        if selectedPetID != selectedID { selectedPetID = selectedID }
        else { refreshScene() }
    }

    private func isPointInWindow(_ pt: CGPoint) -> Bool {
        guard bounds.width > 40, bounds.height > 40 else { return false }
        let m = gridMetrics()
        let gx = Double(pt.x) * Double(m.gridW) / Double(bounds.width)
        let gy = Double(bounds.height - pt.y) * Double(m.gridH) / Double(bounds.height)
        if RoomScene.usesArtwork {
            let quad = windowQuadInView()
            let path = CGMutablePath()
            path.addLines(between: [quad.tl, quad.tr, quad.br, quad.bl])
            path.closeSubpath()
            return path.contains(pt)
        }
        let v = (m.cx - gx) / m.halfW
        let floorY = m.topY + v * (m.halfW * isoSlope)
        let z = floorY - gy
        return v >= 0.43 && v <= 0.75 && z >= 22.0 && z <= 73.0
    }

    // Map the existing weather and sash animation into the tilted cabin window.
    func windowPoint(u: Double, v: Double, z: Double, m: GridMetrics) -> (x: Double, y: Double) {
        guard RoomScene.usesArtwork else { return project(u: u, v: v, z: z, m: m) }
        let x = (0.59 - v) * 420
        return (m.cx - 201 + x + u * m.halfW, m.topY - 79 - x * 0.41 - (z - 49) * 3.1 + u * 180)
    }

    private func windowQuadInView() -> (tl: CGPoint, tr: CGPoint, br: CGPoint, bl: CGPoint) {
        let m = gridMetrics()
        let sx = bounds.width / CGFloat(m.gridW)
        let sy = bounds.height / CGFloat(m.gridH)
        let h = bounds.height
        func viewPt(v: Double, z: Double) -> CGPoint {
            let pt = windowPoint(u: 0, v: v, z: z, m: m)
            return CGPoint(x: CGFloat(pt.x) * sx, y: h - CGFloat(pt.y) * sy)
        }
        return (viewPt(v: 0.74, z: 72), viewPt(v: 0.44, z: 72), viewPt(v: 0.44, z: 26), viewPt(v: 0.74, z: 26))
    }

    private func updateCursor() {
        if hoveredWindow || hoveredPetID != nil {
            NSCursor.pointingHand.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        trackingArea = area
    }

    override func cursorUpdate(with event: NSEvent) {
        updateCursor()
    }

    override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        let hitPet = lastDrawnRects.reversed().first { $0.rect.insetBy(dx: -4, dy: -4).contains(pt) }?.pet.def.id
        let hitWin = (hitPet == nil) && isPointInWindow(pt)
        let changed = (hitPet != hoveredPetID) || (hitWin != hoveredWindow)
        hoveredPetID = hitPet
        hoveredWindow = hitWin
        updateCursor()
        if changed {
            refreshScene()
        }
    }

    override func mouseExited(with event: NSEvent) {
        let changed = hoveredPetID != nil || hoveredWindow
        hoveredPetID = nil
        hoveredWindow = false
        NSCursor.arrow.set()
        if changed {
            refreshScene()
        }
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if let hit = lastDrawnRects.reversed().first(where: { $0.rect.insetBy(dx: -6, dy: -6).contains(pt) })?.pet {
            onSelectPet?(hit)
            if let actor = actors[hit.def.id] {
                pokeActor(actor)
            }
            refreshScene()
            return
        }
        if isPointInWindow(pt) {
            onClickWindow?()
            return
        }
        onClickEmptyArea?()
    }

    private func pokeActor(_ actor: RoomPetActor) {
        actor.bounceVel = 150
        if actor.mode == .sleep {
            actor.mode = .idle
            actor.timer = Double.random(in: 2.5...4.5)
            let wakeLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["嗯…醒啦!", "再睡五分钟~", "找我玩吗?"]
                case .en: return ["Mmm… I'm up!", "Five more minutes~", "Play with me?"]
                case .ja: return ["ん…起きたよ!", "あと5分だけ~", "あそんでくれる?"]
                }
            }()
            actor.bubble = wakeLines.randomElement()
        } else {
            let cozyLines: [String] = {
                switch L10n.current {
                case .zhHans: return ["贴贴!", "干嘛呀~", "屋里好暖和~", "喂点 token 嘛"]
                case .en: return ["Snuggle!", "What's up~", "So warm inside~", "Spare a token?"]
                case .ja: return ["すりすり!", "なあに~", "おうちぽかぽか~", "トークンちょうだい"]
                }
            }()
            actor.bubble = cozyLines.randomElement()
        }
        actor.bubbleTimer = 2.2
        for _ in 0..<3 {
            particles.append(RoomParticle(
                u: actor.u + CGFloat.random(in: -0.03...0.03),
                v: actor.v + CGFloat.random(in: -0.03...0.03),
                z: 22,
                vu: CGFloat.random(in: -0.04...0.04),
                vv: CGFloat.random(in: -0.04...0.04),
                vz: CGFloat.random(in: 16...28),
                life: 0.9,
                maxLife: 0.9,
                kind: Bool.random() ? .heart : .star
            ))
        }
    }

    private func step() {
        let now = CACurrentMediaTime()
        let dt = min(0.08, max(0.001, now - lastTick))
        lastTick = now
        elapsed += dt

        let allActors = Array(actors.values)
        for actor in allActors {
            if actor.bubbleTimer > 0 {
                actor.bubbleTimer -= dt
                if actor.bubbleTimer <= 0 { actor.bubble = nil }
            }

            if actor.bounceZ > 0 || actor.bounceVel != 0 {
                actor.bounceZ += actor.bounceVel * CGFloat(dt)
                actor.bounceVel -= 640 * CGFloat(dt)
                if actor.bounceZ <= 0 {
                    actor.bounceZ = 0
                    actor.bounceVel = 0
                }
            }

            actor.blinkTimer -= dt
            if actor.blinkTimer <= 0 {
                actor.blinking.toggle()
                actor.blinkTimer = actor.blinking ? 0.14 : Double.random(in: 2.2...5.2)
            }

            actor.timer -= dt
            switch actor.mode {
            case .walk:
                actor.animTimer += dt
                if actor.animTimer >= 0.16 {
                    actor.animTimer = 0
                    actor.frame = (actor.frame + 1) % SpriteMotionArtwork.frameCount
                }
                let du = actor.targetU - actor.u
                let dv = actor.targetV - actor.v
                let dist = hypot(du, dv)
                let speed: CGFloat = actor.pet.hunger == .skinny ? 0.065 : 0.095
                if dist < 0.015 || actor.timer <= 0 {
                    pickNextState(for: actor, afterWalk: true)
                } else {
                    actor.u += (du / dist) * speed * CGFloat(dt)
                    actor.v += (dv / dist) * speed * CGFloat(dt)
                    let screenDX = du - dv
                    if abs(screenDX) > 0.004 {
                        actor.facing = screenDX >= 0 ? 1 : -1
                    }
                }

            case .idle:
                if actor.timer <= 0 {
                    pickNextState(for: actor, afterWalk: false)
                }

            case .sleep:
                if actor.timer <= 0 {
                    pickNextState(for: actor, afterWalk: false)
                }
            }

            for other in allActors where other !== actor {
                let du = actor.u - other.u
                let dv = actor.v - other.v
                let d = hypot(du, dv)
                if d > 0.0001 && d < 0.16 {
                    let push = (0.16 - d) * 0.45 * CGFloat(dt) * 8.0
                    actor.u = min(0.76, max(0.24, actor.u + (du / d) * push))
                    actor.v = min(0.76, max(0.24, actor.v + (dv / d) * push))
                }
            }
        }

        var writeIdx = 0
        let fdt = CGFloat(dt)
        for i in 0..<particles.count {
            var p = particles[i]
            p.u += p.vu * fdt
            p.v += p.vv * fdt
            p.z += p.vz * fdt
            p.life -= fdt
            if p.life > 0 {
                particles[writeIdx] = p
                writeIdx += 1
            }
        }
        if writeIdx < particles.count {
            particles.removeSubrange(writeIdx..<particles.count)
        }

        refreshScene(now: now)
    }

    private func pickNextState(for actor: RoomPetActor, afterWalk: Bool) {
        let roll = Double.random(in: 0..<1)
        if afterWalk {
            if roll < 0.52 {
                actor.mode = .sleep
                actor.timer = Double.random(in: 6.5...14.0)
            } else {
                actor.mode = .idle
                actor.timer = Double.random(in: 2.5...5.0)
                if Double.random(in: 0..<1) < 0.28 {
                    actor.bubble = "..."
                    actor.bubbleTimer = 3.2
                }
            }
        } else {
            if roll < 0.62 {
                actor.mode = .walk
                let target = pickSpacedTarget(for: actor)
                actor.targetU = target.0
                actor.targetV = target.1
                actor.timer = Double.random(in: 3.0...6.0)
                actor.frame = 0
                actor.animTimer = 0
            } else if roll < 0.85 {
                actor.mode = .sleep
                actor.timer = Double.random(in: 6.0...13.0)
            } else {
                actor.mode = .idle
                actor.timer = Double.random(in: 2.2...4.5)
                actor.facing *= -1
                if Double.random(in: 0..<1) < 0.3 {
                    actor.bubble = "..."
                    actor.bubbleTimer = 3.0
                }
            }
        }
    }

    private func pickSpacedTarget(for actor: RoomPetActor) -> (CGFloat, CGFloat) {
        var best: (CGFloat, CGFloat) = (CGFloat.random(in: 0.25...0.75), CGFloat.random(in: 0.25...0.75))
        var bestScore: CGFloat = -1
        for _ in 0..<16 {
            let cu = CGFloat.random(in: 0.24...0.76)
            let cv = CGFloat.random(in: 0.24...0.76)
            var minDist: CGFloat = 999
            for other in actors.values where other !== actor {
                minDist = min(minDist, hypot(cu - other.u, cv - other.v))
                minDist = min(minDist, hypot(cu - other.targetU, cv - other.targetV))
            }
            if minDist >= 0.21 { return (cu, cv) }
            if minDist > bestScore {
                bestScore = minDist
                best = (cu, cv)
            }
        }
        return best
    }

    // MARK: - 满画幅等距投影几何（384 × ~203 高密度逻辑像素）

    private func gridMetrics() -> GridMetrics {
        let w = max(120, bounds.width)
        let h = max(80, bounds.height)
        if RoomScene.usesArtwork {
            return RoomScene.metrics(for: CGSize(width: w, height: h))
        }
        let gridW = 384
        let gridH = max(180, Int((Double(gridW) * Double(h / w)).rounded()))
        let cx = Double(gridW) * 0.50
        let halfW = Double(gridW) * 0.50
        let topY = max(26.0, Double(gridH) * 0.165)
        return (gridW, gridH, cx, topY, halfW)
    }

    func project(u: Double, v: Double, z: Double = 0, m: GridMetrics) -> (x: Double, y: Double) {
        let x = m.cx + (u - v) * m.halfW
        let y = m.topY + (u + v) * (m.halfW * isoSlope) - z
        return (x, y)
    }

    private func refreshScene(now: CFTimeInterval = CACurrentMediaTime()) {
        guard bounds.width > 40, bounds.height > 40 else { return }
        if now >= nextLightingCheck || roomLighting == nil {
            roomPalette = AppearanceManager.shared.palette
            roomLighting = RoomTimeLighting.current(isDark: roomPalette.isDark)
            nextLightingCheck = now + 1
        }
        guard let lighting = roomLighting else { return }
        let metrics = gridMetrics()
        let scale = window?.backingScaleFactor ?? 2
        if scale != artworkScale {
            artworkScale = scale
            zzzImages.removeAll(keepingCapacity: true)
            bubbleArtwork.removeAll(keepingCapacity: true)
            effectsKey = nil
        }

        weatherView.isHidden = lighting.weather.kind == .sunny || (useMetal && !RoomScene.usesArtwork)
        if !weatherView.isHidden {
            if weatherLayout?.kind != lighting.weather.kind || weatherLayout?.size != bounds.size {
                weatherLayout = (lighting.weather.kind, bounds.size)
                weatherView.frame = weatherFrame(kind: lighting.weather.kind, m: metrics)
            }
            weatherView.needsDisplay = true
        }

        if useMetal, let mv = metalRoomView, let engine = MetalEngine.shared {
            if mv.frame != bounds { mv.frame = bounds }
            renderMetalScene(metrics: metrics, lighting: lighting, scale: scale, metalView: mv, engine: engine)
            return
        }

        let foodBucket = min(4, Int((min(1.0, Double(totalTokens) / 20_000_000.0) * 4.0).rounded()))
        let key = BackdropCacheKey(gridW: metrics.gridW, gridH: metrics.gridH, isDark: roomPalette.isDark,
                                   lighting: lighting, foodBucket: foodBucket, showFootprints: desktopPetCount > 0)
        if cachedBackdrop?.key != key,
           let image = renderIsometricBackdrop(m: metrics, palette: roomPalette, light: lighting,
                                               foodRatio: Double(foodBucket) / 4.0, showFootprints: key.showFootprints) {
            cachedBackdrop = (key, image)
            backdropView.needsDisplay = true
        }
        if backdropView.frame != bounds {
            backdropView.frame = bounds
            backdropView.needsDisplay = true
        }
        if actorContainer.frame != bounds { actorContainer.frame = bounds }
        updateActorLayers(m: metrics)
        refreshEffects()
    }

    private static let contactShadow = hex("321B17").withAlphaComponent(0.38)
    private static let softShadow = hex("321B17").withAlphaComponent(0.19)

    private func roomPetPixel(scaleX: CGFloat) -> CGFloat {
        RoomScene.usesArtwork ? scaleX * 1.45 : max(1.18, min(1.52, scaleX * 0.72))
    }

    private func roomPetTint(for actor: RoomPetActor, lighting: RoomTimeLighting) -> SIMD4<Float> {
        let u = Float(actor.u), v = Float(actor.v)
        func falloff(_ x: Float, _ y: Float) -> Float {
            let dx = u - x, dy = v - y
            return max(0, 1 - (dx * dx + dy * dy) / 0.24)
        }
        let lamp = falloff(0.39, 0.07) * Float(lighting.lampGlowStrength)
        let fire = falloff(0.13, 0.13) * (roomPalette.isDark || AppearanceManager.shared.worldTheme == .christmas ? 1 : 0)
        let warmth = max(lamp, fire)
        let ambient = SIMD3<Float>(Float(lighting.propTintR), Float(lighting.propTintG), Float(lighting.propTintB))
        let color = ambient * SIMD3<Float>(0.68, 0.61, 0.53) + SIMD3<Float>(0.31, 0.29, 0.30)
        return SIMD4<Float>(color + SIMD3<Float>(0.18, 0.08, 0.01) * warmth, 1)
    }

    private func renderMetalScene(
        metrics m: GridMetrics,
        lighting: RoomTimeLighting,
        scale: CGFloat,
        metalView: MetalRoomLayerView,
        engine: MetalEngine
    ) {
        let p = roomPalette
        let sorted = actors.values.sorted { lhs, rhs in
            let depth = lhs.u + lhs.v
            let otherDepth = rhs.u + rhs.v
            return depth == otherDepth ? lhs.pet.def.id < rhs.pet.def.id : depth < otherDepth
        }

        roomSpriteBatch.beginFrame()
        roomUIBatch.beginFrame()
        lastDrawnRects.removeAll(keepingCapacity: true)

        let scaleX = bounds.width / CGFloat(m.gridW)
        let scaleY = bounds.height / CGFloat(m.gridH)
        let pixel = roomPetPixel(scaleX: scaleX)
        let scaleKey = Int((scale * 100).rounded())
        let shadowCore = RoomLightingUniforms.srgbVector(Self.contactShadow)
        let shadowSoft = RoomLightingUniforms.srgbVector(Self.softShadow)
        let selectedColor = RoomLightingUniforms.srgbVector(p.dockSlotSelectedBorder.withAlphaComponent(0.14))

        for actor in sorted {
            let id = actor.pet.def.id
            let point = project(u: Double(actor.u), v: Double(actor.v), z: Double(actor.bounceZ), m: m)
            let floorPoint = project(u: Double(actor.u), v: Double(actor.v), m: m)
            let x = (CGFloat(point.x) * scaleX).rounded()
            let y = (bounds.height - CGFloat(point.y) * scaleY).rounded()
            let floorY = (bounds.height - CGFloat(floorPoint.y) * scaleY).rounded()

            let hunger = actor.pet.hunger
            let sp = actor.pet.def.sprite
            let variant = sp.variant(hunger)
            let petPixel = pixel / sp.pixelDensity
            let width = CGFloat(variant.width) * petPixel
            let height = CGFloat(variant.height) * petPixel
            let body = CGRect(x: (x - width / 2).rounded(), y: y, width: width, height: height)
            lastDrawnRects.append((actor.pet, body))

            let shadowWidth = (width * 0.74).rounded()
            let shadow = CGRect(x: (x - shadowWidth / 2).rounded() - 2, y: floorY - 5,
                                width: shadowWidth + 4, height: 10)
            roomSpriteBatch.appendRoundedRect(
                destRect: shadow,
                color: shadowSoft,
                cornerRadius: 5
            )
            roomSpriteBatch.appendRoundedRect(
                destRect: CGRect(x: shadow.minX + 4, y: shadow.minY + 1.5, width: shadow.width - 8, height: 7),
                color: shadowCore,
                cornerRadius: 3.5
            )
            roomSpriteBatch.appendRoundedRect(
                destRect: CGRect(x: shadow.minX + 9, y: shadow.minY + 3, width: max(4, shadow.width - 18), height: 4),
                color: shadowCore,
                cornerRadius: 2
            )
            if id == selectedPetID {
                roomSpriteBatch.appendRoundedRect(
                    destRect: shadow.insetBy(dx: -2, dy: -1),
                    color: selectedColor,
                    cornerRadius: 6
                )
            }

            let sleeping = actor.mode == .sleep
            let walking = actor.mode == .walk
            let closedEyes = sleeping || actor.blinking
            let breath = sleeping && sin(elapsed * 2.2 + Double(actor.u * 10)) <= 0 ? -1.0 : 0
            let resting = !sleeping && !walking && sin(elapsed * 1.6 + Double(actor.v * 10)) > 0.4
            let facing = actor.facing
            let walkFrame = walking ? actor.frame : nil
            let cursorDimmed = sleeping && sp.dimmedCursorColor != nil
            let dimCursor: (Character) -> NSColor? = { $0 == "_" && sleeping ? sp.dimmedCursorColor : nil }
            let key = MetalEngine.AtlasPetKey.pet(
                id: id, hunger: hunger, surface: .floor, facingPositive: facing >= 0,
                isHeld: false, frame: walkFrame ?? -1, resting: resting, sitting: sleeping,
                eyesClosed: closedEyes, cursorDimmed: cursorDimmed, outlined: false
            )
            if let entry = engine.spriteEntry(
                for: key,
                rows: variant.rows(surface: .floor, facing: facing, frame: walkFrame,
                                   resting: resting, sitting: sleeping, eyesClosed: closedEyes),
                palette: sp.palette,
                stickerOutline: false, indoorShading: true,
                override: dimCursor
            ) {
                let dest = CGRect(
                    x: body.minX - entry.padding * petPixel,
                    y: body.minY + breath - entry.padding * petPixel,
                    width: entry.logicalSize.width * petPixel,
                    height: entry.logicalSize.height * petPixel
                )
                roomSpriteBatch.appendTexturedQuad(
                    destRect: dest,
                    uvRect: entry.uvRect,
                    tint: roomPetTint(for: actor, lighting: lighting)
                )
            }

            if sleeping {
                let zzzPt = CGPoint(
                    x: (body.maxX - 4).rounded(),
                    y: (body.maxY - 6 + CGFloat(sin(elapsed * 2.2 + Double(actor.u * 7)) * 1.8)).rounded()
                )
                let zzzRect = zzzImageRect(at: zzzPt)
                if let zzzEntry = engine.uiEntry(
                    for: .roomZzz(isDark: p.isDark, scale: scaleKey),
                    logicalSize: zzzRect.size,
                    scale: scale,
                    draw: { ctx in
                        NSGraphicsContext.saveGraphicsState()
                        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                        self.drawThreeStepZzz(at: CGPoint(x: 4, y: 4), palette: p, ctx: ctx)
                        NSGraphicsContext.restoreGraphicsState()
                    }
                ) {
                    roomUIBatch.appendTexturedQuad(destRect: zzzRect, uvRect: zzzEntry.uvRect)
                }
            }

            let bubble: (key: BubbleKey, rect: CGRect)?
            if let speech = actor.bubble {
                bubble = positionBubble(speech, centerX: x + width * 0.28, bottomY: body.maxY + 4, speech: true)
            } else if id == hoveredPetID {
                let label = "\(actor.pet.def.localizedName) Lv.\(actor.pet.level) \(sleeping ? "💤" : "")"
                bubble = positionBubble(label, centerX: x, bottomY: body.maxY + 6, speech: false)
            } else {
                bubble = nil
            }
            if let b = bubble {
                appendMetalRoomBubble(b.key, in: b.rect, palette: p, scale: scale, scaleKey: scaleKey, engine: engine)
            }
        }

        // Room particles
        for q in particles {
            let pt = project(u: Double(q.u), v: Double(q.v), z: Double(q.z), m: m)
            let qx = (CGFloat(pt.x) * scaleX).rounded()
            let qy = (bounds.height - CGFloat(pt.y) * scaleY).rounded()
            let a = Float(min(1, q.life / max(0.1, q.maxLife) * 1.3))
            let rows = q.kind == .heart ? Sprites.heart : Sprites.star
            let col = q.kind == .heart ? Self.effectHeartColor : Self.effectStarColor
            if let entry = engine.spriteEntry(
                for: .particle(q.kind), rows: rows, palette: ["X": col], stickerOutline: false
            ) {
                let px: CGFloat = 1.8
                let dest = CGRect(
                    x: qx - entry.padding * px, y: qy - entry.padding * px,
                    width: entry.logicalSize.width * px, height: entry.logicalSize.height * px
                )
                roomSpriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect, tint: SIMD4<Float>(1, 1, 1, a))
            }
        }

        if hoveredWindow {
            let quad = windowQuadInView()
            let midX = (quad.tl.x + quad.tr.x) / 2
            let topY = max(quad.tl.y, quad.tr.y) + 6
            let bubble = positionBubble(L10n.tr("外观设置", en: "Appearance", ja: "外観設定"), centerX: midX, bottomY: min(bounds.height - 28, topY), speech: false)
            appendMetalRoomBubble(bubble.key, in: bubble.rect, palette: p, scale: scale, scaleKey: scaleKey, engine: engine)
        }
        if let message = emptyRoomMessage {
            let bubble = positionBubble(message, centerX: bounds.width / 2, bottomY: bounds.height * 0.36, speech: false)
            appendMetalRoomBubble(bubble.key, in: bubble.rect, palette: p, scale: scale, scaleKey: scaleKey, engine: engine)
        }

        let roomMetrics = RoomStaticGeometryBuilder.Metrics(
            gridW: m.gridW, gridH: m.gridH, cx: m.cx, topY: m.topY, halfW: m.halfW, isoSlope: isoSlope
        )
        var roomSig: UInt64 = 14_695_981_039_346_656_037
        let fnvPrime: UInt64 = 1_099_511_628_211
        let layout = AppearanceManager.shared.worldTheme.layout
        roomSig = (roomSig ^ UInt64(layout.revision)) &* fnvPrime
        roomSig = (roomSig ^ (layout.theme == .classic ? 0 : 1)) &* fnvPrime
        roomSig = (roomSig ^ roomSpriteBatch.frameSignature) &* fnvPrime
        roomSig = (roomSig ^ roomUIBatch.frameSignature) &* fnvPrime
        roomSig = (roomSig ^ UInt64(bounds.width.bitPattern)) &* fnvPrime
        roomSig = (roomSig ^ UInt64(bounds.height.bitPattern)) &* fnvPrime
        roomSig = (roomSig ^ UInt64(scale.bitPattern)) &* fnvPrime
        roomSig = (roomSig ^ (p.isDark ? 1 : 0)) &* fnvPrime
        roomSig = (roomSig ^ (desktopPetCount > 0 ? 2 : 0)) &* fnvPrime
        roomSig = (roomSig ^ (hoveredWindow ? 4 : 0)) &* fnvPrime
        let weatherTag: UInt64
        switch lighting.weather.kind {
        case .sunny: weatherTag = 0
        case .rain: weatherTag = 1
        case .wind: weatherTag = 2
        case .snow: weatherTag = 3
        }
        roomSig = (roomSig ^ UInt64(bitPattern: Int64(lighting.quarterSlot ?? -1))) &* fnvPrime
        roomSig = (roomSig ^ weatherTag) &* fnvPrime
        roomSig = (roomSig ^ UInt64(lighting.weather.intensity.bitPattern)) &* fnvPrime
        roomSig = (roomSig ^ UInt64(lighting.lampGlowStrength.bitPattern)) &* fnvPrime
        roomSig = (roomSig ^ UInt64(lighting.doorGlowStrength.bitPattern)) &* fnvPrime
        roomSig = (roomSig ^ UInt64(lighting.propTintR.bitPattern)) &* fnvPrime
        roomSig = (roomSig ^ UInt64(lighting.propTintG.bitPattern)) &* fnvPrime
        roomSig = (roomSig ^ UInt64(lighting.propTintB.bitPattern)) &* fnvPrime
        if !RoomScene.usesArtwork && (lighting.weather.kind != .sunny || lighting.showDustMotes || lighting.starAlpha > 0) {
            roomSig = (roomSig ^ UInt64(bitPattern: Int64((elapsed * 30.0).rounded()))) &* fnvPrime
        }

        if hasPresentedMetalRoom && roomSig == lastMetalRoomSignature && bounds.size == lastMetalRoomSize {
            return
        }
        guard let drawable = metalView.nextDrawable(scale: scale) else { return }

        let viewport = ViewportUniforms(
            viewportSize: SIMD2<Float>(Float(bounds.width), Float(bounds.height)),
            backingScale: Float(scale),
            time: Float(elapsed)
        )
        metalView.renderer.render(
            metrics: roomMetrics,
            palette: p,
            showFootprints: desktopPetCount > 0,
            lighting: lighting,
            windowHovered: hoveredWindow,
            spriteInstances: roomSpriteBatch.instances,
            uiInstances: roomUIBatch.instances,
            viewport: viewport,
            to: drawable
        )
        lastMetalRoomSignature = roomSig
        lastMetalRoomSize = bounds.size
        hasPresentedMetalRoom = true
    }

    private func appendMetalRoomBubble(
        _ key: BubbleKey,
        in rect: CGRect,
        palette p: PixelPalette,
        scale: CGFloat,
        scaleKey: Int,
        engine: MetalEngine
    ) {
        let art = artwork(for: key, palette: p)
        let boxRect = bubbleImageRect(rect)
        let uiKey = MetalEngine.UIAtlasKey.roomBubble(
            text: key.text, isSpeech: key.isSpeech, isDark: key.isDark, scale: scaleKey
        )
        let localRect = CGRect(origin: CGPoint(x: 0, y: 6), size: art.size)
        if let entry = engine.uiEntry(for: uiKey, logicalSize: boxRect.size, scale: scale, draw: { ctx in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            self.paintBubble(art.text, textSize: art.textSize, in: localRect, isSpeech: key.isSpeech, palette: p, ctx: ctx)
            NSGraphicsContext.restoreGraphicsState()
        }) {
            roomUIBatch.appendTexturedQuad(destRect: boxRect, uvRect: entry.uvRect)
        }
    }

    private func drawBackdrop(_ ctx: CGContext) {
        if let image = cachedBackdrop?.image {
            ctx.draw(image, in: backdropView.bounds)
        } else {
            ctx.setFillColor(roomPalette.roomFrameBg.cgColor)
            ctx.fill(backdropView.bounds)
        }
    }

    private func weatherFrame(kind: ResolvedWeather, m: GridMetrics) -> CGRect {
        let quad = windowQuadInView()
        var points = [quad.tl, quad.tr, quad.br, quad.bl]
        if kind == .wind {
            // The swinging sash and leaves can extend from the window into the room.
            for u in [0.0, 0.5] {
                for v in [0.44, 0.75] {
                    for z in [10.0, 72.0] {
                        let pt = windowPoint(u: u, v: v, z: z, m: m)
                        points.append(CGPoint(x: CGFloat(pt.x) * bounds.width / CGFloat(m.gridW),
                                              y: bounds.height - CGFloat(pt.y) * bounds.height / CGFloat(m.gridH)))
                    }
                }
            }
        }
        let rect = points.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
        return rect.insetBy(dx: -6, dy: -6).integral.intersection(bounds)
    }

    private func drawWeather(_ ctx: CGContext) {
        guard let lighting = roomLighting else { return }
        ctx.translateBy(x: -weatherView.frame.minX, y: -weatherView.frame.minY)
        drawWeatherAnimation(weather: lighting.weather, palette: roomPalette, m: gridMetrics(), ctx: ctx)
    }

    private func updateActorLayers(m: GridMetrics) {
        let sorted = actors.values.sorted { lhs, rhs in
            let depth = lhs.u + lhs.v
            let otherDepth = rhs.u + rhs.v
            return depth == otherDepth ? lhs.pet.def.id < rhs.pet.def.id : depth < otherDepth
        }
        let order = sorted.map { $0.pet.def.id }
        if order != actorOrder {
            for id in actorLayers.keys where actors[id] == nil {
                actorLayers.removeValue(forKey: id)?.view.removeFromSuperview()
            }
            for id in order where actorLayers[id] == nil {
                let layer = ActorLayer()
                actorContainer.addSubview(layer.view)
                layer.view.needsDisplay = true
                actorLayers[id] = layer
            }
            var rankByView: [ObjectIdentifier: Int] = [:]
            rankByView.reserveCapacity(order.count)
            for (rank, id) in order.enumerated() {
                if let view = actorLayers[id]?.view {
                    rankByView[ObjectIdentifier(view)] = rank
                }
            }
            withUnsafeMutablePointer(to: &rankByView) { ptr in
                actorContainer.sortSubviews({ lhs, rhs, context in
                    guard let context else { return .orderedSame }
                    let map = context.assumingMemoryBound(to: [ObjectIdentifier: Int].self).pointee
                    let lRank = map[ObjectIdentifier(lhs)] ?? 0
                    let rRank = map[ObjectIdentifier(rhs)] ?? 0
                    if lRank < rRank { return .orderedAscending }
                    if lRank > rRank { return .orderedDescending }
                    return .orderedSame
                }, context: ptr)
            }
            actorOrder = order
        }

        lastDrawnRects.removeAll(keepingCapacity: true)
        let scaleX = bounds.width / CGFloat(m.gridW)
        let scaleY = bounds.height / CGFloat(m.gridH)
        let pixel = roomPetPixel(scaleX: scaleX)
        for actor in sorted {
            updateActorLayer(actor, m: m, scaleX: scaleX, scaleY: scaleY, pixel: pixel)
        }
    }

    private func updateActorLayer(_ actor: RoomPetActor, m: GridMetrics, scaleX: CGFloat,
                                  scaleY: CGFloat, pixel: CGFloat) {
        let id = actor.pet.def.id
        guard var layer = actorLayers[id] else { return }
        let p = roomPalette
        let point = project(u: Double(actor.u), v: Double(actor.v), z: Double(actor.bounceZ), m: m)
        let floorPoint = project(u: Double(actor.u), v: Double(actor.v), m: m)
        let x = (CGFloat(point.x) * scaleX).rounded()
        let y = (bounds.height - CGFloat(point.y) * scaleY).rounded()
        let floorY = (bounds.height - CGFloat(floorPoint.y) * scaleY).rounded()

        let hunger = actor.pet.hunger
        let sp = actor.pet.def.sprite
        let variant = sp.variant(hunger)
        let petPixel = pixel / sp.pixelDensity
        let width = CGFloat(variant.width) * petPixel
        let height = CGFloat(variant.height) * petPixel
        let body = CGRect(x: (x - width / 2).rounded(), y: y, width: width, height: height)
        lastDrawnRects.append((actor.pet, body))
        let shadowWidth = (width * 0.74).rounded()
        let shadow = CGRect(x: (x - shadowWidth / 2).rounded() - 2, y: floorY - 5,
                            width: shadowWidth + 4, height: 10)

        let selected = id == selectedPetID
        let sleeping = actor.mode == .sleep
        let walking = actor.mode == .walk
        let closedEyes = sleeping || actor.blinking
        let breath = sleeping && sin(elapsed * 2.2 + Double(actor.u * 10)) <= 0 ? -1.0 : 0
        let resting = !sleeping && !walking && sin(elapsed * 1.6 + Double(actor.v * 10)) > 0.4
        let facing = actor.facing
        let walkFrame = walking ? actor.frame : nil
        let lighting = roomLighting ?? (p.isDark ? .night : .day)
        let tintVec = roomPetTint(for: actor, lighting: lighting)
        let qtR = Int((tintVec.x * 32).rounded())
        let qtG = Int((tintVec.y * 32).rounded())
        let qtB = Int((tintVec.z * 32).rounded())
        let tintQuantized = (qtR << 12) | (qtG << 6) | qtB
        let spriteKey = RoomSpriteKey(
            petID: id,
            hunger: hunger,
            facingPositive: facing >= 0,
            walkFrame: walkFrame ?? -1,
            resting: resting,
            sleeping: sleeping,
            closedEyes: closedEyes,
            tintQuantized: tintQuantized
        )
        let zzz = sleeping ? CGPoint(x: (body.maxX - 4).rounded(),
                                     y: (body.maxY - 6 + CGFloat(sin(elapsed * 2.2 + Double(actor.u * 7)) * 1.8)).rounded()) : nil

        let bubble: (key: BubbleKey, rect: CGRect)?
        if let speech = actor.bubble {
            bubble = positionBubble(speech, centerX: x + width * 0.28, bottomY: body.maxY + 4, speech: true)
        } else if id == hoveredPetID {
            let label = "\(actor.pet.def.localizedName) Lv.\(actor.pet.level) \(sleeping ? "💤" : "")"
            bubble = positionBubble(label, centerX: x, bottomY: body.maxY + 6, speech: false)
        } else {
            bubble = nil
        }

        var canvas = body.insetBy(dx: -4, dy: -5).union(shadow)
        if let zzz { canvas = canvas.union(zzzImageRect(at: zzz)) }
        if let bubble { canvas = canvas.union(bubbleImageRect(bubble.rect)) }
        canvas = canvas.integral
        let appearance = ActorAppearance(
            size: canvas.size, spriteKey: spriteKey,
            spriteOrigin: CGPoint(x: body.minX - canvas.minX, y: body.minY + breath - canvas.minY),
            pixelSize: petPixel, backingScale: artworkScale, shadow: shadow.offsetBy(dx: -canvas.minX, dy: -canvas.minY),
            selected: selected, zzzOrigin: zzz.map { CGPoint(x: $0.x - canvas.minX, y: $0.y - canvas.minY) },
            bubbleKey: bubble?.key, bubbleRect: bubble?.rect.offsetBy(dx: -canvas.minX, dy: -canvas.minY), isDark: p.isDark
        )
        if layer.view.frame != canvas { layer.view.frame = canvas }
        guard layer.appearance != appearance else { return }
        layer.appearance = appearance
        actorLayers[id] = layer
        layer.view.paint = { [weak self] ctx in
            guard let self else { return }
            self.drawActorShadow(appearance.shadow, selected: selected, palette: p, ctx: ctx)
            let dimCursor: (Character) -> NSColor? = { ch in
                let baseColor = (ch == "_" && sleeping ? sp.dimmedCursorColor : nil) ?? sp.palette[ch]
                guard let baseColor else { return nil }
                let rgb = baseColor.usingColorSpace(.sRGB) ?? baseColor
                return NSColor(
                    srgbRed: min(1, rgb.redComponent * CGFloat(tintVec.x)),
                    green: min(1, rgb.greenComponent * CGFloat(tintVec.y)),
                    blue: min(1, rgb.blueComponent * CGFloat(tintVec.z)),
                    alpha: rgb.alphaComponent
                )
            }
            func rows() -> [String] {
                variant.rows(surface: .floor, facing: facing, frame: walkFrame,
                             resting: resting, sitting: sleeping, eyesClosed: closedEyes)
            }
            let at = appearance.spriteOrigin
            if let sprite = self.spriteCache.sprite(key: spriteKey, rows: rows(), palette: sp.palette,
                                                    pixel: pixel, scale: appearance.backingScale,
                                                    bleed: 0.2, stickerOutline: false, indoorShading: true, override: dimCursor) {
                sprite.draw(at: at, ctx: ctx)
            } else {
                ScreenOverlayView.drawGrid(rows(), palette: sp.palette, x: at.x, y: at.y, px: pixel,
                                           stickerOutline: false, connectOutlineCorners: true, pixelBleed: 0.2, indoorShading: true,
                                           ctx: ctx, override: dimCursor)
            }
            if let zzz = appearance.zzzOrigin { self.drawSleepArtwork(at: zzz, palette: p, ctx: ctx) }
            if let key = appearance.bubbleKey, let rect = appearance.bubbleRect {
                self.drawRoomBubble(key, in: rect, palette: p, ctx: ctx)
            }
        }
        layer.view.needsDisplay = true
    }

    private func drawActorShadow(_ rect: CGRect, selected: Bool, palette p: PixelPalette, ctx: CGContext) {
        ctx.saveGState()
        ctx.setShouldAntialias(true)
        ctx.setFillColor(Self.softShadow.cgColor)
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 5, cornerHeight: 5, transform: nil))
        ctx.fillPath()

        ctx.setFillColor(Self.contactShadow.cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: rect.minX + 4, y: rect.minY + 1.5, width: rect.width - 8, height: 7),
                           cornerWidth: 3.5, cornerHeight: 3.5, transform: nil))
        ctx.fillPath()
        ctx.addPath(CGPath(roundedRect: CGRect(x: rect.minX + 9, y: rect.minY + 3, width: max(4, rect.width - 18), height: 4),
                           cornerWidth: 2, cornerHeight: 2, transform: nil))
        ctx.fillPath()

        if selected {
            ctx.setFillColor(p.dockSlotSelectedBorder.withAlphaComponent(0.14).cgColor)
            ctx.addPath(CGPath(roundedRect: rect.insetBy(dx: -2, dy: -1), cornerWidth: 6, cornerHeight: 6, transform: nil))
            ctx.fillPath()
        }
        ctx.restoreGState()
    }

    private var emptyRoomMessage: String? {
        guard actors.isEmpty else { return nil }
        return world.pets.isEmpty
            ? L10n.tr("还没有发现本地 Coding Agent 宠物", en: "No pets discovered yet", ja: "まだペットが見つかっていません")
            : L10n.tr("全员都去桌面打工啦 · 点击下方头像可随时召唤回屋",
                      en: "Everyone is roaming on desktop · Click a pet below to call home",
                      ja: "みんなデスクトップでお仕事中・下のカードからいつでも呼び戻せます")
    }

    private func refreshEffects() {
        let message = emptyRoomMessage
        effectsView.isHidden = particles.isEmpty && !hoveredWindow && message == nil
        if effectsView.frame != bounds { effectsView.frame = bounds }
        if effectsView.isHidden {
            effectsKey = nil
            return
        }
        let current = (hovered: hoveredWindow, emptyMessage: message, isDark: roomPalette.isDark, size: bounds.size)
        if !particles.isEmpty {
            effectsKey = nil
            effectsView.needsDisplay = true
        } else if effectsKey?.hovered != current.hovered || effectsKey?.emptyMessage != current.emptyMessage
                    || effectsKey?.isDark != current.isDark || effectsKey?.size != current.size {
            effectsKey = current
            effectsView.needsDisplay = true
        }
    }

    private func drawRoomEffects(_ ctx: CGContext) {
        let p = roomPalette
        let w = bounds.width
        let h = bounds.height
        let m = gridMetrics()
        let scaleX = w / CGFloat(m.gridW)
        let scaleY = h / CGFloat(m.gridH)

        // 房间互动粒子（爱心 / 星星）
        for q in particles {
            let pt = project(u: Double(q.u), v: Double(q.v), z: Double(q.z), m: m)
            let qx = (CGFloat(pt.x) * scaleX).rounded()
            let qy = (h - CGFloat(pt.y) * scaleY).rounded()
            let a = min(1, q.life / max(0.1, q.maxLife) * 1.3)
            switch q.kind {
            case .heart:
                ScreenOverlayView.drawGrid(
                    Sprites.heart,
                    palette: ["X": Self.effectHeartColor.withAlphaComponent(a)],
                    x: qx, y: qy, px: 1.8, ctx: ctx
                )
            case .star:
                ScreenOverlayView.drawGrid(
                    Sprites.star,
                    palette: ["X": Self.effectStarColor.withAlphaComponent(a)],
                    x: qx, y: qy, px: 1.8, ctx: ctx
                )
            default:
                break
            }
        }

        // 鼠标悬停在窗户上时：柔和暖金轮廓高亮 + 紧凑像素提示标签
        if hoveredWindow {
            let q = windowQuadInView()
            ctx.saveGState()
            ctx.setShouldAntialias(true)
            let path = CGMutablePath()
            path.move(to: q.tl)
            path.addLine(to: q.tr)
            path.addLine(to: q.br)
            path.addLine(to: q.bl)
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setStrokeColor(p.dockSlotSelectedBorder.withAlphaComponent(0.9).cgColor)
            ctx.setLineWidth(2.5)
            ctx.strokePath()
            ctx.restoreGState()
            let midX = (q.tl.x + q.tr.x) / 2
            let topY = max(q.tl.y, q.tr.y) + 6
            let bubble = positionBubble(L10n.tr("外观设置", en: "Appearance", ja: "外観設定"), centerX: midX, bottomY: min(h - 28, topY), speech: false)
            drawRoomBubble(bubble.key, in: bubble.rect, palette: p, ctx: ctx)
        }

        if let message = emptyRoomMessage {
            let bubble = positionBubble(message, centerX: w / 2, bottomY: h * 0.36, speech: false)
            drawRoomBubble(bubble.key, in: bubble.rect, palette: p, ctx: ctx)
        }
    }
}
