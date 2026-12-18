import AppKit
import QuartzCore

/// Zero-GPU-context desktop overlay backed directly by reused `CALayer` sprite slots.
final class SpriteLayerOverlayView: NSView, DesktopOverlayPresenting {
    var overlayView: NSView { self }

    private enum StaticSpriteKey: Hashable {
        case cabin(step: Int, scene: CabinScene)
        case cabinWeather(kind: ResolvedWeather, frame: Int, isNight: Bool)
        case atmosphere(DesktopAtmosphereSpriteKey, isNight: Bool)
        case cabinZzz
        case cabinAlert
        case cabinAchievementAlert
        case crown
        case badge(BadgeGene)
        case petSnowballAura(PetSpriteKey)
        case particle(ParticleKind)
        case radialButton(PetRadialAction, Bool, Bool)
        case laserPen(Bool, Bool)
        case laserDot
        case laserBeam
        case hideBorderSegment(BorderSurface, HidePatchStyle, Int, Int, Int, Bool, Bool, Bool)
        case pinballBumper(PinballBumperKind, Bool)
        case pinballTelegraphArrow
        case slingshotFrame(Int)
        case slingshotMonster(SlingshotMonsterKind, Int, Int, Bool, Bool, SlingshotTheme)
        case slingshotDebris(Int, SlingshotTheme)
        case slingshotMiniProjectile(SlingshotTheme)
        case slingshotWarning
        case slingshotLaunchPuff(Int)
        case slingshotPopRing(SlingshotTheme)
        case slingshotShockwave(Int)
        case slingshotDizzyStar
        case slingshotDustPuff
        case slingshotSnack(Bool)
    }

    private enum TextImageKey: Hashable {
        case nestTag(String)
        case bubble(String)
        case radialBadge(String)
        case radialTooltip(String)
        case hideHud(String)
        case hideEmptyTag(String)
        case hideSummary(String, String, String, String, Int, Int, Int)
        case pinballHud(String, String, Bool, Bool, Int)
        case pinballPaddle(Int, Int, Bool)
        case pinballSummary(String, String, String, String, String, Int, Int, Int)
        case slingshotHud(String, String, Bool, Bool, Bool, Int)
        case slingshotSummary(String, String, String, String, Int, Int, Int)
        case slingshotFloatingText(String, String)
    }

    private struct CachedTextImage {
        let image: CGImage
        let logicalSize: CGSize
    }

    private struct LayerItem: Equatable {
        let frame: CGRect
        let image: CGImage?
        let fillColor: CGColor?
        let cornerRadius: CGFloat
        let opacity: Float
        let nearest: Bool
        let contentsScale: CGFloat
        var contentsRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)

        static func sameColor(_ a: CGColor?, _ b: CGColor?) -> Bool {
            switch (a, b) {
            case (nil, nil): return true
            case let (lhs?, rhs?): return lhs === rhs || CFEqual(lhs, rhs)
            default: return false
            }
        }

        static func == (lhs: LayerItem, rhs: LayerItem) -> Bool {
            lhs.frame == rhs.frame
                && lhs.image === rhs.image
                && sameColor(lhs.fillColor, rhs.fillColor)
                && lhs.cornerRadius == rhs.cornerRadius
                && lhs.opacity == rhs.opacity
                && lhs.nearest == rhs.nearest
                && lhs.contentsScale == rhs.contentsScale
                && lhs.contentsRect == rhs.contentsRect
        }
    }

    private static let cabinGlowSteps = 16
    private static let bubblePadding: CGFloat = 2

    private static let heartColor = hex("FF6B9A")
    private static let angerColor = hex("EF4444")
    private static let starColor = hex("FACC15")
    private static let sweatColor = hex("38BDF8")
    private static let zzzColor = hex("93C5FD")
    private static let zzzOutlineColor = hex("1E293B").withAlphaComponent(0.85)
    private static let cabinZzzColor = hex("FEF08A")
    private static let cabinZzzOutlineColor = hex("2B160E")
    private static let crownColor = hex("FFD23F")
    private static let cabinHoverOutlineColor = hex("FBBF24")
    private static let tagBgColor = hex("0F172A").withAlphaComponent(0.88)
    private static let tagTextColor = hex("FEF08A")
    private static let radialBadgeInnerColor = hex("1C243B")
    private static let radialBadgeStrokeColor = hex("0F172A")

    private static let tagFont = NSFont.systemFont(ofSize: 10.5, weight: .bold)
    private static let bubbleFont = NSFont.systemFont(ofSize: 11, weight: .bold)
    private static let badgeFont = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .bold)
    private static let tooltipFont = NSFont.systemFont(ofSize: 11, weight: .bold)

    private static let cabinZzzPalette: [Character: NSColor] = ["X": cabinZzzColor]
    private static let crownPalette: [Character: NSColor] = ["Y": crownColor]
    private static let heartPalette: [Character: NSColor] = ["X": heartColor]
    private static let angerPalette: [Character: NSColor] = ["X": angerColor]
    private static let starPalette: [Character: NSColor] = ["X": starColor]
    private static let sweatPalette: [Character: NSColor] = ["X": sweatColor, "W": .white]
    private static let zzzPalette: [Character: NSColor] = ["X": zzzColor]
    private static let snowballPalette: [Character: NSColor] = [
        "K": hex("326A8C"), "C": hex("7CCFFF"), "W": .white,
    ]
    private static let snowballAuraPalette: [Character: NSColor] = [
        "W": hex("F3FBFF"), "C": hex("4EC9F5"),
    ]
    private static let radialHoverGlowCGColor = PetRadialArtwork.hoverGlowColor.cgColor

    private let world: PetWorld
    private let screenOrigin: CGPoint

    private var petCache = PixelSpriteCache<PetSpriteKey>(capacity: 512)
    private var staticSprites: [StaticSpriteKey: PixelSpriteCache<StaticSpriteKey>.Sprite] = [:]
    private var textImages: [TextImageKey: CachedTextImage] = [:]
    private var textBackingScale: CGFloat = 0

    private var activeScratch: [Pet] = []
    private var atmosphereScratch: [DesktopAtmosphereParticle] = []
    private var itemsScratch: [LayerItem] = []
    private var lastItems: [LayerItem] = []
    private var slotLayers: [CALayer] = []

    var activeLayerCount: Int { slotLayers.count }

    init(frame: NSRect, world: PetWorld, screenOrigin: CGPoint) {
        self.world = world
        self.screenOrigin = screenOrigin
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func makeBackingLayer() -> CALayer {
        let l = CALayer()
        l.isOpaque = false
        l.backgroundColor = NSColor.clear.cgColor
        return l
    }

    override var isFlipped: Bool { false }
    override var isOpaque: Bool { false }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {}
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with e: NSEvent) {
        world.handleMouseDown(globalPt: NSEvent.mouseLocation, modifiers: e.modifierFlags)
    }

    override func mouseDragged(with e: NSEvent) {
        world.handleMouseDragged(globalPt: NSEvent.mouseLocation)
    }

    override func mouseUp(with e: NSEvent) {
        world.handleMouseUp(globalPt: NSEvent.mouseLocation)
    }

    override func rightMouseDown(with e: NSEvent) {
        world.handleRightMouseDown(globalPt: NSEvent.mouseLocation)
    }

    func renderFrame() {
        guard bounds.width > 0, bounds.height > 0, let rootLayer = layer else { return }
        let scale = max(1, window?.backingScaleFactor ?? 2)
        if scale != textBackingScale {
            textImages.removeAll(keepingCapacity: true)
            textBackingScale = scale
        }

        buildLayerItems(scale: scale)

        if itemsScratch == lastItems {
            return
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        if itemsScratch.isEmpty {
            for layer in slotLayers { layer.removeFromSuperlayer() }
            slotLayers.removeAll(keepingCapacity: true)
            lastItems.removeAll(keepingCapacity: true)
            return
        }

        if slotLayers.count > itemsScratch.count {
            for idx in itemsScratch.count..<slotLayers.count {
                slotLayers[idx].removeFromSuperlayer()
            }
            slotLayers.removeSubrange(itemsScratch.count..<slotLayers.count)
        }
        while slotLayers.count < itemsScratch.count {
            let sub = CALayer()
            sub.isOpaque = false
            rootLayer.addSublayer(sub)
            slotLayers.append(sub)
        }

        for i in 0..<itemsScratch.count {
            let item = itemsScratch[i]
            let prev: LayerItem? = i < lastItems.count ? lastItems[i] : nil
            let layer = slotLayers[i]

            if prev?.frame != item.frame {
                layer.frame = item.frame
            }
            if !(prev?.image === item.image) {
                layer.contents = item.image
            }
            let sameFill = LayerItem.sameColor(prev?.fillColor, item.fillColor)
            if !sameFill || prev == nil {
                layer.backgroundColor = item.fillColor
            }
            if prev?.cornerRadius != item.cornerRadius {
                layer.cornerRadius = item.cornerRadius
            }
            if prev?.opacity != item.opacity {
                layer.opacity = item.opacity
            }
            if prev?.nearest != item.nearest {
                let filter: CALayerContentsFilter = item.nearest ? .nearest : .linear
                layer.magnificationFilter = filter
                layer.minificationFilter = filter
            }
            if prev?.contentsScale != item.contentsScale {
                layer.contentsScale = item.contentsScale
            }
            if prev?.contentsRect != item.contentsRect {
                layer.contentsRect = item.contentsRect
            }
        }

        lastItems = itemsScratch
    }

    private func buildLayerItems(scale: CGFloat) {
        itemsScratch.removeAll(keepingCapacity: true)
        let screen = CGRect(origin: screenOrigin, size: bounds.size)

        // 0. Desktop Weather Atmosphere Layer (behind cabin, pets, and UI)
        let atmosphere = DesktopAtmosphereRenderSnapshot(world: world, screen: screen)
        if atmosphere.shouldRender {
            atmosphere.fillParticles(into: &atmosphereScratch)
            for p in atmosphereScratch {
                if let sprite = staticSprite(
                    key: .atmosphere(p.spriteKey, isNight: p.isNight),
                    rows: { DesktopAtmosphere.spriteRows(for: p.spriteKey) },
                    palette: { DesktopAtmosphere.spritePalette(for: p.spriteKey, isNight: p.isNight) },
                    stickerOutline: false,
                    connectOutlineCorners: false
                ) {
                    appendSpriteLayer(sprite, at: p.origin, px: p.px, opacity: p.opacity)
                }
            }
        }

        // 1. Mini Cabin + Sleep Zzz (+ optional Slingshot Defense roof mount)
        let slingshotSnap = SlingshotDefenseRenderSnapshot(world: world, screen: screen)
        let cabinBounds = CGRect(origin: world.nestPos, size: CGSize(width: world.nestW, height: world.nestH))
            .insetBy(dx: -CabinScene.margin - 6, dy: -12)
        if screen.intersects(cabinBounds) {
            appendCabin(scale: scale, shakeOffsetX: slingshotSnap?.cabinShakeOffsetX ?? 0)
        }
        if let slingshotSnap {
            appendSlingshotMountAndBands(slingshotSnap, scale: scale)
        }

        // 2. Nest hover/toast tag
        if let tagText = resolveNestTag() {
            appendNestTag(tagText, scale: scale)
        }

        // 2b. Pinball hot-ball afterimage trails (behind pets)
        let pinballSnap = PetPinballRenderSnapshot(world: world, screen: screen, scale: scale)
        if let pinballSnap {
            appendPinballTrails(pinballSnap, scale: scale)
        }

        // 3. Active desktop pets (depth-sorted) + level 3+ crowns
        world.fillSortedActivePets(into: &activeScratch)
        if slingshotSnap != nil, let index = activeScratch.firstIndex(where: { $0.slingshot.phase == .aiming }) {
            let aiming = activeScratch.remove(at: index)
            activeScratch.append(aiming)
        }
        for p in activeScratch {
            if world.isHideAndSeekActive && p.hideSeek.sessionID == world.hideSeekSessionID && p.hideSeek.isConcealed {
                continue
            }
            if world.isPetPinballActive && p.pinball.sessionID == world.pinballSessionID && p.pinball.phase == .waiting {
                continue
            }
            let expand: CGFloat = (world.isPetPinballActive || world.isSlingshotDefenseActive) ? 24 : 12
            let region = p.rect.insetBy(dx: -expand, dy: -max(expand, p.h * 0.14 + 10)).integral
            guard screen.intersects(region) else { continue }
            appendPet(p, scale: scale)
        }

        // 4. Particles
        for p in activeScratch {
            for q in p.particles {
                let extent: CGFloat = q.kind == .snowImpact ? 32 : 20
                let bounds = CGRect(x: q.x - extent / 2, y: q.y - extent / 2, width: extent, height: extent)
                guard screen.intersects(bounds) else { continue }
                appendParticle(q)
            }
        }

        // 5. Laser toy overlay (beam, dot, pen)
        if let laser = DesktopLaserRenderSnapshot(world: world, screen: screen) {
            appendLaser(laser)
        }

        // 5b. Hide-and-seek foreground covers (rendered above hidden pets)
        let hideSnap = HideAndSeekRenderSnapshot(world: world, screen: screen)
        if let hideSnap {
            appendHideCovers(hideSnap, scale: scale)
        }

        // 5c. Pinball paddle, bumpers, edge flashes, sparks, and telegraph arrow
        if let pinballSnap {
            appendPinballElements(pinballSnap, scale: scale)
        }

        // 5d. Slingshot Defense monsters, projectiles, VFX, warnings & floating text
        if let slingshotSnap {
            appendSlingshotEntities(slingshotSnap, scale: scale)
        }

        // 6. Speech bubbles
        for p in activeScratch where world.radialMenuPet !== p {
            if world.isHideAndSeekActive && p.hideSeek.sessionID == world.hideSeekSessionID && p.hideSeek.isConcealed {
                continue
            }
            if world.isPetPinballActive && p.pinball.sessionID == world.pinballSessionID && p.pinball.phase == .waiting {
                continue
            }
            if p.slingshot.phase == .aiming || p.slingshot.phase == .loaded { continue }
            if let text = p.bubble {
                appendBubble(text, over: p, scale: scale)
            }
        }

        // 7. Right-click radial menu
        if world.radialMenuOpen, world.radialProgress > 0.02 {
            appendRadialMenu(for: world.radialMenuPet, scale: scale)
        }

        // 7b. Hide-and-seek HUD pill & summary card
        if let hideSnap {
            appendHideUI(hideSnap, screen: screen, scale: scale)
        }

        // 7c. Pinball HUD pill & summary card
        if let pinballSnap {
            appendPinballUI(pinballSnap, scale: scale)
        }

        // 7d. Slingshot Defense HUD pill & summary card
        if let slingshotSnap {
            appendSlingshotUI(slingshotSnap, scale: scale)
        }

        // 8. Persistent exit button for active desktop toy
        if let exitBtn = world.activeToyExitButton(),
           screen.intersects(exitBtn.rect.insetBy(dx: -40, dy: -40)) {
            appendActiveToyExitButton(exitBtn, screen: screen, scale: scale)
        }
    }

    private func staticSprite(
        key: StaticSpriteKey,
        rows: () -> [String],
        palette: () -> [Character: NSColor],
        stickerOutline: Bool = true,
        outlineColor: () -> NSColor = { .white },
        connectOutlineCorners: Bool = true
    ) -> PixelSpriteCache<StaticSpriteKey>.Sprite? {
        if let cached = staticSprites[key] { return cached }
        let grid = rows()
        let columns = grid.map(\.count).max() ?? 0
        guard columns > 0, !grid.isEmpty else { return nil }
        let pad: Int = stickerOutline ? 1 : 0
        let pw = columns + 2 * pad
        let ph = grid.count + 2 * pad
        guard let ctx = CGContext(
            data: nil,
            width: pw,
            height: ph,
            bitsPerComponent: 8,
            bytesPerRow: pw * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(
            grid,
            palette: palette(),
            x: CGFloat(pad),
            y: CGFloat(pad),
            px: 1,
            stickerOutline: stickerOutline,
            outlineColor: outlineColor(),
            connectOutlineCorners: connectOutlineCorners,
            pixelBleed: 0,
            ctx: ctx
        )
        guard let image = ctx.makeImage() else { return nil }
        let sprite = PixelSpriteCache<StaticSpriteKey>.Sprite(
            image: image,
            padding: CGFloat(pad),
            size: CGSize(width: pw, height: ph)
        )
        if staticSprites.count >= 400 {
            staticSprites.removeAll(keepingCapacity: true)
        }
        staticSprites[key] = sprite
        return sprite
    }

    private func textImage(
        key: TextImageKey,
        logicalSize: CGSize,
        scale: CGFloat,
        draw: (CGContext) -> Void
    ) -> CachedTextImage? {
        if let cached = textImages[key] { return cached }
        if textImages.count >= 128 {
            textImages.removeAll(keepingCapacity: true)
        }
        let pw = max(1, Int(ceil(logicalSize.width * scale)))
        let ph = max(1, Int(ceil(logicalSize.height * scale)))
        guard let ctx = CGContext(
            data: nil,
            width: pw,
            height: ph,
            bitsPerComponent: 8,
            bytesPerRow: pw * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        if scale != 1 { ctx.scaleBy(x: scale, y: scale) }
        draw(ctx)
        guard let img = ctx.makeImage() else { return nil }
        let entry = CachedTextImage(image: img, logicalSize: CGSize(width: CGFloat(pw) / scale, height: CGFloat(ph) / scale))
        textImages[key] = entry
        return entry
    }

    private func appendSpriteLayer(
        _ sprite: PixelSpriteCache<StaticSpriteKey>.Sprite,
        at origin: CGPoint,
        px: CGFloat,
        opacity: Float = 1
    ) {
        let frame = CGRect(
            x: origin.x - screenOrigin.x - sprite.padding * px,
            y: origin.y - screenOrigin.y - sprite.padding * px,
            width: sprite.size.width * px,
            height: sprite.size.height * px
        )
        itemsScratch.append(LayerItem(
            frame: frame,
            image: sprite.image,
            fillColor: nil,
            cornerRadius: 0,
            opacity: opacity,
            nearest: true,
            contentsScale: 1
        ))
    }

    private func appendCabin(scale: CGFloat, shakeOffsetX: CGFloat = 0) {
        let nx = world.nestPos.x + shakeOffsetX
        let ny = world.nestPos.y
        let draggingNearNest = world.dragPet.map { world.nestDropRect.contains(CGPoint(x: $0.cx, y: $0.cy)) } ?? false
        let highlighted = world.hoveredNest || draggingNearNest
        let origin = CGPoint(x: nx.rounded(), y: ny.rounded())
        let scene = CabinScene(world.cabinEnv)
        let glow = 0.5 + 0.5 * sin(world.t * 2.2)
        let steps = Self.cabinGlowSteps
        let step = highlighted ? steps + 1 : Int((Double(steps) * glow).rounded())
        let env = world.cabinEnv

        if let sprite = staticSprite(
            key: .cabin(step: step, scene: scene),
            rows: { scene.artwork() },
            palette: {
                scene.palette(
                    hovered: highlighted,
                    glow: CGFloat(min(step, steps)) / CGFloat(steps)
                )
            },
            stickerOutline: true,
            outlineColor: { highlighted ? Self.cabinHoverOutlineColor : NSColor.white },
            connectOutlineCorners: true
        ) {
            appendSpriteLayer(sprite, at: CabinScene.origin(origin), px: PortalArtwork.pixel)
        }

        // 屋周 6 帧预缓存天气叠加层（仅多 1 个复用 CALayer，顺应 DisplayClock 降频）
        if env.weather != .sunny {
            let fps = PortalArtwork.weatherFPS(for: env.weather)
            let frame = Int(floor(world.t * fps)) % PortalArtwork.weatherFrameCount
            if let weatherSprite = staticSprite(
                key: .cabinWeather(kind: env.weather, frame: frame, isNight: env.isNight),
                rows: { PortalArtwork.weatherOverlayRows(kind: env.weather, frame: frame) ?? [] },
                palette: { PortalArtwork.weatherOverlayPalette(kind: env.weather, isNight: env.isNight) },
                stickerOutline: false,
                connectOutlineCorners: false
            ) {
                let px = PortalArtwork.pixel
                let offsetOrigin = CGPoint(
                    x: origin.x - 4 * px,
                    y: origin.y - 2 * px
                )
                appendSpriteLayer(weatherSprite, at: offsetOrigin, px: px)
            }
        }

        let showEncounter = world.showsCabinEncounterAlert && !highlighted
        let showAchievement = world.showsCabinAchievementAlert && !highlighted
        if showEncounter {
            let bob = (CGFloat(sin(world.t * 4.2) * 2.0) * 2).rounded() / 2
            let alertPt = CGPoint(
                x: nx + world.nestW - 14,
                y: ((ny + world.nestH - 4 + bob) * scale).rounded() / scale
            )
            if let sprite = staticSprite(
                key: .cabinAlert,
                rows: { Sprites.encounterAlert },
                palette: { Sprites.encounterAlertPalette },
                stickerOutline: true,
                outlineColor: { .white },
                connectOutlineCorners: true
            ) {
                appendSpriteLayer(sprite, at: alertPt, px: 1.65)
            }
        }
        if showAchievement {
            let bob = (CGFloat(sin(world.t * 4.2 + 1.1) * 2.0) * 2).rounded() / 2
            let alertPt = CGPoint(
                x: showEncounter ? (nx - 2) : (nx + world.nestW - 14),
                y: ((ny + world.nestH - 4 + bob) * scale).rounded() / scale
            )
            if let sprite = staticSprite(
                key: .cabinAchievementAlert,
                rows: { Sprites.achievementAlert },
                palette: { Sprites.achievementAlertPalette },
                stickerOutline: true,
                outlineColor: { .white },
                connectOutlineCorners: true
            ) {
                appendSpriteLayer(sprite, at: alertPt, px: 1.65)
            }
        }
        if !showEncounter && !showAchievement && world.pets.contains(where: { $0.inNest }) && !highlighted && world.nestToast == nil {
            let bob = (CGFloat(sin(world.t * 2.1) * 1.5) * 2).rounded() / 2
            let zzzPt = CGPoint(
                x: nx + world.nestW - 6,
                y: ((ny + world.nestH - 4 + bob) * scale).rounded() / scale
            )
            if let sprite = staticSprite(
                key: .cabinZzz,
                rows: { Sprites.zzz },
                palette: { Self.cabinZzzPalette },
                stickerOutline: true,
                outlineColor: { Self.cabinZzzOutlineColor },
                connectOutlineCorners: false
            ) {
                appendSpriteLayer(sprite, at: zzzPt, px: 1.05)
            }
        }
    }

    private func appendPet(_ p: Pet, scale: CGFloat) {
        let snapshot = PetRenderSnapshot(pet: p, world: world, scale: scale, quantizeSleepBreath: true)
        let colorOverride: (Character) -> NSColor? = { $0 == "_" ? snapshot.cursorColor : nil }
        let clipLocal = snapshot.visibleClipRect.map {
            CGRect(x: $0.minX - screenOrigin.x, y: $0.minY - screenOrigin.y, width: $0.width, height: $0.height)
        }

        if snapshot.snowballHitFlashOpacity > 0 {
            let auraRows = snapshot.makeSnowballHitAuraRows()
            if let aura = staticSprite(
                key: .petSnowballAura(snapshot.spriteKey),
                rows: { auraRows },
                palette: { Self.snowballAuraPalette },
                stickerOutline: false,
                connectOutlineCorners: false
            ) {
                let auraFrame = CGRect(
                    x: snapshot.drawOrigin.x - screenOrigin.x - 2 * snapshot.px * snapshot.scaleX,
                    y: snapshot.drawOrigin.y - screenOrigin.y - 2 * snapshot.px * snapshot.scaleY,
                    width: aura.size.width * snapshot.px * snapshot.scaleX,
                    height: aura.size.height * snapshot.px * snapshot.scaleY
                )
                if let clipLocal {
                    if let clipped = PetRenderSnapshot.clippedQuad(dest: auraFrame, visibleClipLocal: clipLocal) {
                        itemsScratch.append(LayerItem(
                            frame: clipped.dest,
                            image: aura.image,
                            fillColor: nil,
                            cornerRadius: 0,
                            opacity: Float(snapshot.snowballHitFlashOpacity),
                            nearest: true,
                            contentsScale: 1,
                            contentsRect: clipped.contentsRect
                        ))
                    }
                } else {
                    itemsScratch.append(LayerItem(
                        frame: auraFrame,
                        image: aura.image,
                        fillColor: nil,
                        cornerRadius: 0,
                        opacity: Float(snapshot.snowballHitFlashOpacity),
                        nearest: true,
                        contentsScale: 1
                    ))
                }
            }
        }
        if let sprite = petCache.sprite(
            key: snapshot.spriteKey,
            rows: snapshot.makeRows(),
            palette: snapshot.sprite.palette,
            outlineColor: snapshot.pinballOutlineColor,
            override: colorOverride
        ) {
            let dest = CGRect(
                x: snapshot.drawOrigin.x - screenOrigin.x - sprite.padding * snapshot.px * snapshot.scaleX,
                y: snapshot.drawOrigin.y - screenOrigin.y - sprite.padding * snapshot.px * snapshot.scaleY,
                width: sprite.size.width * snapshot.px * snapshot.scaleX,
                height: sprite.size.height * snapshot.px * snapshot.scaleY
            )
            if let clipLocal {
                if let clipped = PetRenderSnapshot.clippedQuad(dest: dest, visibleClipLocal: clipLocal) {
                    itemsScratch.append(LayerItem(
                        frame: clipped.dest,
                        image: sprite.image,
                        fillColor: nil,
                        cornerRadius: 0,
                        opacity: 1,
                        nearest: true,
                        contentsScale: 1,
                        contentsRect: clipped.contentsRect
                    ))
                }
            } else {
                itemsScratch.append(LayerItem(
                    frame: dest,
                    image: sprite.image,
                    fillColor: nil,
                    cornerRadius: 0,
                    opacity: 1,
                    nearest: true,
                    contentsScale: 1
                ))
            }
        }

        if let crownOrigin = snapshot.crownOrigin,
           let crownSprite = staticSprite(
               key: .crown,
               rows: { Sprites.crown },
               palette: { Self.crownPalette },
               stickerOutline: false,
               connectOutlineCorners: false
           ) {
            appendSpriteLayer(crownSprite, at: crownOrigin, px: snapshot.px * 0.6)
        }

        if let badgeLayout = snapshot.badgeLayout,
           let art = badgeLayout.badge.artwork,
           let badgeSprite = staticSprite(
               key: .badge(badgeLayout.badge),
               rows: { art.rows },
               palette: { art.palette },
               stickerOutline: false,
               connectOutlineCorners: false
           ) {
            appendSpriteLayer(badgeSprite, at: badgeLayout.origin, px: badgeLayout.px)
        }
    }

    private func appendParticle(_ q: Particle) {
        let a = Float(q.opacity)
        let origin = CGPoint(x: q.x - q.renderCenterOffset.x, y: q.y - q.renderCenterOffset.y)
        let px: CGFloat
        let rows: () -> [String]
        let palette: () -> [Character: NSColor]
        let outline: Bool
        let outlineColor: () -> NSColor

        switch q.kind {
        case .heart:
            px = 2.2; rows = { Sprites.heart }; palette = { Self.heartPalette }; outline = false; outlineColor = { .white }
        case .anger, .exclamation:
            px = 2.0; rows = { q.kind == .anger ? Sprites.anger : Sprites.exclamation }; palette = { Self.angerPalette }; outline = true; outlineColor = { .white }
        case .star:
            px = 2.2; rows = { Sprites.star }; palette = { Self.starPalette }; outline = false; outlineColor = { .white }
        case .sweat:
            px = 2.0; rows = { Sprites.sweat }; palette = { Self.sweatPalette }; outline = false; outlineColor = { .white }
        case .zzz:
            px = 1.9; rows = { Sprites.zzz }; palette = { Self.zzzPalette }; outline = true; outlineColor = { Self.zzzOutlineColor }
        case .snowball:
            px = 2.0; rows = { Sprites.snowball }; palette = { Self.snowballPalette }; outline = false; outlineColor = { .white }
        case .snowballCharge:
            px = 2.0; rows = { Sprites.snowball }; palette = { Self.snowballPalette }; outline = false; outlineColor = { .white }
        case .snowTrail:
            px = 1.4; rows = { Sprites.snowTrail }; palette = { Self.snowballPalette }; outline = false; outlineColor = { .white }
        case .snowflake:
            px = 1.7; rows = { Sprites.snowflake }; palette = { Self.snowballPalette }; outline = false; outlineColor = { .white }
        case .snowImpact:
            px = 2.7; rows = { Sprites.snowImpact }; palette = { Self.snowballPalette }; outline = false; outlineColor = { .white }
        }

        if let sprite = staticSprite(
            key: .particle(q.kind),
            rows: rows,
            palette: palette,
            stickerOutline: outline,
            outlineColor: outlineColor,
            connectOutlineCorners: false
        ) {
            appendSpriteLayer(sprite, at: origin, px: px, opacity: a)
        }
    }

    private func resolveNestTag() -> String? {
        if let dragPet = world.dragPet, world.nestDropRect.contains(CGPoint(x: dragPet.cx, y: dragPet.cy)) {
            return L10n.nestDropHint
        }
        if let toast = world.nestToast { return toast }
        guard world.hoveredNest else { return nil }
        if world.showsCabinEncounterAlert && world.showsCabinAchievementAlert {
            return L10n.nestWildAndAchievementHint(
                wildCount: world.wildEncounterCount,
                achievementCount: world.readyAchievementCount
            )
        }
        if world.showsCabinEncounterAlert {
            return L10n.nestWildHint(count: world.wildEncounterCount)
        }
        if world.showsCabinAchievementAlert {
            return L10n.nestAchievementHint(count: world.readyAchievementCount)
        }
        let sleepers = world.pets.reduce(0) { $0 + ($1.inNest ? 1 : 0) }
        return L10n.nestOpenSpaceHint(sleepers: sleepers, weatherLabel: world.cabinEnv.weather.label)
    }

    private func appendNestTag(_ text: String, scale: CGFloat) {
        let s = world.screenContaining(world.nestPos)
        let cx = world.nestPos.x + world.nestW / 2
        let y = world.nestPos.y + world.nestH + 6
        let pad: CGFloat = 2
        let cached: CachedTextImage?
        if let existing = textImages[.nestTag(text)] {
            cached = existing
        } else {
            let str = NSAttributedString(string: text, attributes: [.font: Self.tagFont, .foregroundColor: Self.tagTextColor])
            let sz = str.size()
            let w = sz.width + 12, h = sz.height + 6
            let boxSize = CGSize(width: w + pad * 2, height: h + pad * 2)
            cached = textImage(key: .nestTag(text), logicalSize: boxSize, scale: scale) { ctx in
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                let localRect = CGRect(x: pad, y: pad, width: w, height: h)
                let path = NSBezierPath(roundedRect: localRect, xRadius: 5, yRadius: 5)
                Self.tagBgColor.setFill(); path.fill()
                Self.cabinHoverOutlineColor.setStroke(); path.lineWidth = 1; path.stroke()
                str.draw(at: CGPoint(x: localRect.minX + 6, y: localRect.minY + 3))
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        guard let cached else { return }

        let w = cached.logicalSize.width - pad * 2
        let rx = min(max(s.minX + 4, cx - w / 2), s.maxX - w - 4)
        let dest = CGRect(
            x: rx - screenOrigin.x - pad,
            y: y - screenOrigin.y - pad,
            width: cached.logicalSize.width,
            height: cached.logicalSize.height
        )
        itemsScratch.append(LayerItem(
            frame: dest,
            image: cached.image,
            fillColor: nil,
            cornerRadius: 0,
            opacity: 1,
            nearest: false,
            contentsScale: scale
        ))
    }

    private func appendBubble(_ text: String, over p: Pet, scale: CGFloat) {
        let cur = world.screenContaining(CGPoint(x: p.cx, y: p.cy))
        let pad = Self.bubblePadding
        let cached: CachedTextImage?
        if let existing = textImages[.bubble(text)] {
            cached = existing
        } else {
            let str = NSAttributedString(string: text, attributes: [.font: Self.bubbleFont, .foregroundColor: NSColor.black])
            let textSize = str.size()
            let size = CGSize(width: textSize.width + 14, height: textSize.height + 8)
            let boxSize = CGSize(width: size.width + pad * 2, height: size.height + pad * 2)
            cached = textImage(key: .bubble(text), logicalSize: boxSize, scale: scale) { ctx in
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                let localRect = CGRect(origin: CGPoint(x: pad, y: pad), size: size)
                let path = NSBezierPath(roundedRect: localRect, xRadius: 4, yRadius: 4)
                NSColor.white.setFill(); path.fill()
                NSColor.black.setStroke(); path.lineWidth = 2; path.stroke()
                str.draw(at: CGPoint(x: localRect.minX + 7, y: localRect.minY + 4))
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        guard let cached else { return }

        let sizeW = cached.logicalSize.width - pad * 2
        let sizeH = cached.logicalSize.height - pad * 2
        let x = min(max(cur.minX + 4, p.cx - sizeW / 2), cur.maxX - sizeW - 4)
        let anchorY = p.surface == .ceiling ? (p.y - sizeH - 6) : (p.top + (p.stage >= 3 ? 14 : 8))
        let y = min(max(cur.minY + 4, anchorY), cur.maxY - sizeH - 4)
        let rx = (x * scale).rounded() / scale
        let ry = (y * scale).rounded() / scale
        let dest = CGRect(
            x: rx - screenOrigin.x - pad,
            y: ry - screenOrigin.y - pad,
            width: cached.logicalSize.width,
            height: cached.logicalSize.height
        )
        itemsScratch.append(LayerItem(
            frame: dest,
            image: cached.image,
            fillColor: nil,
            cornerRadius: 0,
            opacity: 1,
            nearest: false,
            contentsScale: scale
        ))
    }

    private func appendRadialMenu(for p: Pet?, scale: CGFloat) {
        let alpha = Float(min(1, world.radialProgress * 1.35))
        let center = p.map { CGPoint(x: $0.cx, y: $0.cy) }
            ?? CGPoint(x: world.nestPos.x + world.nestW / 2, y: world.nestPos.y + world.nestH / 2)
        let screen = world.screenContaining(center)
        let buttons = p.map { world.radialButtons(for: $0) } ?? world.nestRadialButtons()
        let px = PetRadialArtwork.pixel
        let gridSpan = PetRadialArtwork.buttonSize

        // 1. Badge
        let badgeText = p.map { "\($0.def.localizedName) · Lv.\($0.level)" }
            ?? (world.nestRadialSubmenu == .toyBox ? L10n.radialToyBox : (world.nestRadialSubmenu == .pinballModes ? L10n.radialPinballModes : L10n.radialCabinActions))
        let badgePad: CGFloat = 3
        let badgeCached: CachedTextImage?
        if let existing = textImages[.radialBadge(badgeText)] {
            badgeCached = existing
        } else {
            let badgeStr = NSAttributedString(string: badgeText, attributes: [.font: Self.badgeFont, .foregroundColor: NSColor.white])
            let bSz = badgeStr.size()
            let bw = ceil(bSz.width) + 14
            let bh: CGFloat = 20
            let badgeBox = CGSize(width: bw + badgePad * 2, height: bh + badgePad * 2)
            badgeCached = textImage(key: .radialBadge(badgeText), logicalSize: badgeBox, scale: scale) { ctx in
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                let r = CGRect(x: badgePad, y: badgePad, width: bw, height: bh)
                let outer = NSBezierPath(roundedRect: r.insetBy(dx: -2, dy: -2), xRadius: 6, yRadius: 6)
                NSColor.white.setFill(); outer.fill()
                let inner = NSBezierPath(roundedRect: r, xRadius: 4, yRadius: 4)
                Self.radialBadgeInnerColor.setFill(); inner.fill()
                Self.radialBadgeStrokeColor.setStroke(); inner.lineWidth = 1.5; inner.stroke()
                badgeStr.draw(at: CGPoint(x: r.minX + 7, y: r.minY + (r.height - bSz.height) / 2))
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        if let badgeCached {
            let bw = badgeCached.logicalSize.width - badgePad * 2
            let bh = badgeCached.logicalSize.height - badgePad * 2
            let badgeCenterX = center.x
            let badgeY: CGFloat
            if let p {
                let onCeiling = p.surface == .ceiling || p.top > screen.maxY - 96
                badgeY = onCeiling ? (p.y - bh - 6) : (p.top + (p.stage >= 3 ? 14 : 6))
            } else {
                badgeY = world.nestPos.y + world.nestH + 6
            }
            var brx = min(max(screen.minX + 6, badgeCenterX - bw / 2), screen.maxX - bw - 6)
            var bry = badgeY
            bry = min(max(screen.minY + 6, bry), screen.maxY - bh - 6)
            brx = brx.rounded(); bry = bry.rounded()
            let dest = CGRect(
                x: brx - screenOrigin.x - badgePad,
                y: bry - screenOrigin.y - badgePad,
                width: badgeCached.logicalSize.width,
                height: badgeCached.logicalSize.height
            )
            itemsScratch.append(LayerItem(
                frame: dest,
                image: badgeCached.image,
                fillColor: nil,
                cornerRadius: 0,
                opacity: alpha,
                nearest: false,
                contentsScale: scale
            ))
        }

        // 2. Buttons
        var hoveredButton: PetRadialButton?
        for btn in buttons {
            let isHovered = world.hoveredRadialAction == btn.action
            let isPressed = world.pressedRadialAction == btn.action && isHovered
            if isHovered { hoveredButton = btn }

            let liftY: CGFloat = isPressed ? -1.5 : (isHovered ? 3.0 : 0)
            let ox = (btn.center.x - gridSpan / 2).rounded()
            let oy = (btn.center.y - gridSpan / 2 + liftY).rounded()

            if isHovered && !isPressed {
                let glowRect = CGRect(
                    x: ox - px * 2 - screenOrigin.x,
                    y: oy - px * 2 - screenOrigin.y,
                    width: gridSpan + px * 4,
                    height: gridSpan + px * 4
                )
                itemsScratch.append(LayerItem(
                    frame: glowRect,
                    image: nil,
                    fillColor: Self.radialHoverGlowCGColor,
                    cornerRadius: 10,
                    opacity: alpha,
                    nearest: true,
                    contentsScale: 1
                ))
            }

            if let sprite = staticSprite(
                key: .radialButton(btn.action, isHovered, isPressed),
                rows: { PetRadialArtwork.rows(for: btn.action) },
                palette: { PetRadialArtwork.palette(for: btn.action, hovered: isHovered, pressed: isPressed) },
                stickerOutline: true,
                outlineColor: { PetRadialArtwork.outlineColor(hovered: isHovered && !isPressed) },
                connectOutlineCorners: true
            ) {
                appendSpriteLayer(sprite, at: CGPoint(x: ox, y: oy), px: px, opacity: alpha)
            }
        }

        // 3. Tooltip
        if let hovered = hoveredButton {
            let tipPad: CGFloat = 3
            let tipCached: CachedTextImage?
            if let existing = textImages[.radialTooltip(hovered.title)] {
                tipCached = existing
            } else {
                let tipStr = NSAttributedString(
                    string: hovered.title,
                    attributes: [.font: Self.tooltipFont, .foregroundColor: Self.radialBadgeStrokeColor]
                )
                let tSz = tipStr.size()
                let tw = ceil(tSz.width) + 14
                let th: CGFloat = 22
                let tipBox = CGSize(width: tw + tipPad * 2, height: th + tipPad * 2)
                tipCached = textImage(key: .radialTooltip(hovered.title), logicalSize: tipBox, scale: scale) { ctx in
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                    let r = CGRect(x: tipPad, y: tipPad, width: tw, height: th)
                    let outer = NSBezierPath(roundedRect: r.insetBy(dx: -1.5, dy: -1.5), xRadius: 5, yRadius: 5)
                    NSColor.white.setFill(); outer.fill()
                    let path = NSBezierPath(roundedRect: r, xRadius: 4, yRadius: 4)
                    NSColor.white.setFill(); path.fill()
                    Self.radialBadgeStrokeColor.setStroke(); path.lineWidth = 2; path.stroke()
                    tipStr.draw(at: CGPoint(x: r.minX + 7, y: r.minY + (r.height - tSz.height) / 2))
                    NSGraphicsContext.restoreGraphicsState()
                }
            }
            if let tipCached {
                let tw = tipCached.logicalSize.width - tipPad * 2
                let th = tipCached.logicalSize.height - tipPad * 2
                var tx = min(max(screen.minX + 6, hovered.center.x - tw / 2), screen.maxX - tw - 6)
                var ty = hovered.rect.maxY + 8
                if ty + th > screen.maxY - 6 { ty = hovered.rect.minY - th - 6 }
                ty = min(max(screen.minY + 6, ty), screen.maxY - th - 6)
                tx = tx.rounded(); ty = ty.rounded()
                let dest = CGRect(
                    x: tx - screenOrigin.x - tipPad,
                    y: ty - screenOrigin.y - tipPad,
                    width: tipCached.logicalSize.width,
                    height: tipCached.logicalSize.height
                )
                itemsScratch.append(LayerItem(
                    frame: dest,
                    image: tipCached.image,
                    fillColor: nil,
                    cornerRadius: 0,
                    opacity: alpha,
                    nearest: false,
                    contentsScale: scale
                ))
            }
        }
    }

    private func appendLaser(_ laser: DesktopLaserRenderSnapshot) {
        if let beamSprite = staticSprite(
            key: .laserBeam,
            rows: { DesktopLaserArtwork.beamRows },
            palette: { DesktopLaserArtwork.beamPalette },
            stickerOutline: false,
            connectOutlineCorners: false
        ) {
            for sample in laser.beamSamples {
                appendSpriteLayer(beamSprite, at: sample.origin, px: DesktopLaserArtwork.beamPixel, opacity: sample.opacity)
            }
        }

        if let dotSprite = staticSprite(
            key: .laserDot,
            rows: { DesktopLaserArtwork.dotRows },
            palette: { DesktopLaserArtwork.dotPalette },
            stickerOutline: true,
            outlineColor: { hex("FF3B5C").withAlphaComponent(0.75) },
            connectOutlineCorners: false
        ) {
            for trail in laser.trailOrigins {
                appendSpriteLayer(dotSprite, at: trail.origin, px: DesktopLaserArtwork.dotPixel, opacity: trail.opacity)
            }
            appendSpriteLayer(dotSprite, at: laser.dotOrigin, px: DesktopLaserArtwork.dotPixel, opacity: 1)
        }

        if let penSprite = staticSprite(
            key: .laserPen(laser.penFacingLeft, laser.penPointingUp),
            rows: { DesktopLaserArtwork.penRows(facingLeft: laser.penFacingLeft, pointingUp: laser.penPointingUp) },
            palette: { DesktopLaserArtwork.penPalette },
            stickerOutline: true,
            outlineColor: { .white },
            connectOutlineCorners: true
        ) {
            appendSpriteLayer(penSprite, at: laser.penOrigin, px: DesktopLaserArtwork.penPixel, opacity: 1)
        }
    }

    private func appendActiveToyExitButton(_ btn: PetRadialButton, screen: CGRect, scale: CGFloat) {
        let px = PetRadialArtwork.pixel
        let gridSpan = PetRadialArtwork.buttonSize
        let isHovered = world.hoveredExitToyButton
        let isPressed = world.pressedExitToyButton && isHovered
        let liftY: CGFloat = isPressed ? -1.5 : (isHovered ? 3.0 : 0)
        let ox = (btn.center.x - gridSpan / 2).rounded()
        let oy = (btn.center.y - gridSpan / 2 + liftY).rounded()

        if isHovered && !isPressed {
            let glowRect = CGRect(
                x: ox - px * 2 - screenOrigin.x,
                y: oy - px * 2 - screenOrigin.y,
                width: gridSpan + px * 4,
                height: gridSpan + px * 4
            )
            itemsScratch.append(LayerItem(
                frame: glowRect,
                image: nil,
                fillColor: Self.radialHoverGlowCGColor,
                cornerRadius: 10,
                opacity: 1,
                nearest: true,
                contentsScale: 1
            ))
        }

        if let sprite = staticSprite(
            key: .radialButton(.exitToy, isHovered, isPressed),
            rows: { PetRadialArtwork.rows(for: .exitToy) },
            palette: { PetRadialArtwork.palette(for: .exitToy, hovered: isHovered, pressed: isPressed) },
            stickerOutline: true,
            outlineColor: { PetRadialArtwork.outlineColor(hovered: isHovered && !isPressed) },
            connectOutlineCorners: true
        ) {
            appendSpriteLayer(sprite, at: CGPoint(x: ox, y: oy), px: px, opacity: 1)
        }

        let tipPad: CGFloat = 3
        let tipCached: CachedTextImage?
        if let existing = textImages[.radialTooltip(btn.title)] {
            tipCached = existing
        } else {
            let tipStr = NSAttributedString(
                string: btn.title,
                attributes: [.font: Self.tooltipFont, .foregroundColor: Self.radialBadgeStrokeColor]
            )
            let tSz = tipStr.size()
            let tw = ceil(tSz.width) + 14
            let th: CGFloat = 22
            let tipBox = CGSize(width: tw + tipPad * 2, height: th + tipPad * 2)
            tipCached = textImage(key: .radialTooltip(btn.title), logicalSize: tipBox, scale: scale) { ctx in
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                let r = CGRect(x: tipPad, y: tipPad, width: tw, height: th)
                let outer = NSBezierPath(roundedRect: r.insetBy(dx: -1.5, dy: -1.5), xRadius: 5, yRadius: 5)
                NSColor.white.setFill(); outer.fill()
                let path = NSBezierPath(roundedRect: r, xRadius: 4, yRadius: 4)
                NSColor.white.setFill(); path.fill()
                Self.radialBadgeStrokeColor.setStroke(); path.lineWidth = 2; path.stroke()
                tipStr.draw(at: CGPoint(x: r.minX + 7, y: r.minY + (r.height - tSz.height) / 2))
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        if let tipCached {
            let tw = tipCached.logicalSize.width - tipPad * 2
            let th = tipCached.logicalSize.height - tipPad * 2
            var tx = min(max(screen.minX + 6, btn.center.x - tw / 2), screen.maxX - tw - 6)
            var ty = btn.rect.maxY + 6
            if ty + th > screen.maxY - 6 { ty = btn.rect.minY - th - 6 }
            ty = min(max(screen.minY + 6, ty), screen.maxY - th - 6)
            tx = tx.rounded(); ty = ty.rounded()
            let dest = CGRect(
                x: tx - screenOrigin.x - tipPad,
                y: ty - screenOrigin.y - tipPad,
                width: tipCached.logicalSize.width,
                height: tipCached.logicalSize.height
            )
            itemsScratch.append(LayerItem(
                frame: dest,
                image: tipCached.image,
                fillColor: nil,
                cornerRadius: 0,
                opacity: 1,
                nearest: false,
                contentsScale: scale
            ))
        }
    }

    private func appendHideCovers(_ snap: HideAndSeekRenderSnapshot, scale: CGFloat) {
        for cover in snap.covers {
            let shake = cover.rustleTimer > 0 ? CGFloat(sin(world.t * 50) * 1.8) : 0
            let ox = cover.surface.isWall ? cover.origin.x : cover.origin.x + shake
            let oy = cover.surface.isWall ? cover.origin.y + shake : cover.origin.y
            if let sprite = staticSprite(
                key: .hideBorderSegment(cover.surface, cover.style, cover.cols, cover.depthCols, cover.phaseOffset, cover.isChristmas, cover.leftTaper, cover.rightTaper),
                rows: {
                    HideAndSeekArtwork.continuousBorderRows(
                        surface: cover.surface,
                        style: cover.style,
                        cols: cover.cols,
                        depthCols: cover.depthCols,
                        phaseOffset: cover.phaseOffset,
                        isChristmas: cover.isChristmas,
                        leftTaper: cover.leftTaper,
                        rightTaper: cover.rightTaper
                    )
                },
                palette: { HideAndSeekArtwork.continuousBorderPalette(style: cover.style, isChristmas: cover.isChristmas) },
                stickerOutline: false,
                connectOutlineCorners: false
            ) {
                appendSpriteLayer(sprite, at: CGPoint(x: ox, y: oy), px: cover.pixel, opacity: 1)
            }

            if cover.emptyTagTimer > 0 {
                let pad: CGFloat = 2
                let emptyText = L10n.emptyNestTag
                let cached: CachedTextImage?
                if let existing = textImages[.hideEmptyTag(emptyText)] {
                    cached = existing
                } else {
                    let str = NSAttributedString(string: emptyText, attributes: [.font: Self.tagFont, .foregroundColor: NSColor.white])
                    let sSz = str.size()
                    let box = CGSize(width: ceil(sSz.width) + 12 + pad * 2, height: 18 + pad * 2)
                    cached = textImage(key: .hideEmptyTag(emptyText), logicalSize: box, scale: scale) { ctx in
                        NSGraphicsContext.saveGraphicsState()
                        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                        let r = CGRect(x: pad, y: pad, width: box.width - pad * 2, height: 18)
                        let p = NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5)
                        Self.tagBgColor.setFill(); p.fill()
                        NSColor.white.withAlphaComponent(0.6).setStroke(); p.lineWidth = 1; p.stroke()
                        str.draw(at: CGPoint(x: r.minX + 6, y: r.minY + (r.height - sSz.height) / 2))
                        NSGraphicsContext.restoreGraphicsState()
                    }
                }
                if let cached {
                    let tagOrigin = HideAndSeekArtwork.emptyTagOrigin(for: cover, tagSize: cached.logicalSize)
                    let dest = CGRect(
                        x: tagOrigin.x - screenOrigin.x,
                        y: tagOrigin.y - screenOrigin.y,
                        width: cached.logicalSize.width,
                        height: cached.logicalSize.height
                    )
                    itemsScratch.append(LayerItem(frame: dest, image: cached.image, fillColor: nil, cornerRadius: 0, opacity: Float(min(1, cover.emptyTagTimer * 1.5)), nearest: false, contentsScale: scale))
                }
            }
        }
    }

    private func appendHideUI(_ snap: HideAndSeekRenderSnapshot, screen: CGRect, scale: CGFloat) {
        let hudPad: CGFloat = 3
        let hudBox = CGSize(width: snap.hudRect.width + hudPad * 2, height: snap.hudRect.height + hudPad * 2)
        let hudCached: CachedTextImage?
        if let existing = textImages[.hideHud(snap.hudText)] {
            hudCached = existing
        } else {
            let str = NSAttributedString(string: snap.hudText, attributes: [.font: Self.badgeFont, .foregroundColor: Self.tagTextColor])
            let sSz = str.size()
            hudCached = textImage(key: .hideHud(snap.hudText), logicalSize: hudBox, scale: scale) { ctx in
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                let r = CGRect(x: hudPad, y: hudPad, width: snap.hudRect.width, height: snap.hudRect.height)
                let outer = NSBezierPath(roundedRect: r.insetBy(dx: -1.5, dy: -1.5), xRadius: 8, yRadius: 8)
                NSColor.white.withAlphaComponent(0.9).setFill(); outer.fill()
                let bg = NSBezierPath(roundedRect: r, xRadius: 6, yRadius: 6)
                Self.radialBadgeStrokeColor.setFill(); bg.fill()
                hex("A855F7").setStroke(); bg.lineWidth = 1.5; bg.stroke()
                str.draw(at: CGPoint(x: r.minX + max(8, (r.width - sSz.width) / 2), y: r.minY + (r.height - sSz.height) / 2))
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        if let hudCached {
            let dest = CGRect(
                x: snap.hudRect.minX - screenOrigin.x - hudPad,
                y: snap.hudRect.minY - screenOrigin.y - hudPad,
                width: hudCached.logicalSize.width,
                height: hudCached.logicalSize.height
            )
            itemsScratch.append(LayerItem(frame: dest, image: hudCached.image, fillColor: nil, cornerRadius: 0, opacity: 1, nearest: false, contentsScale: scale))
        }

        if let card = snap.summaryCardRect, let playRect = snap.playAgainRect, let exitRect = snap.exitRect {
            let hoverCode = world.hoveredHideSummaryAction == .playAgain ? 1 : (world.hoveredHideSummaryAction == .exit ? 2 : 0)
            let pressCode = world.pressedHideSummaryAction == .playAgain ? 1 : (world.pressedHideSummaryAction == .exit ? 2 : 0)
            let badgeLine = snap.summaryBadgeLine ?? ""
            let key = TextImageKey.hideSummary(snap.summaryTitle, snap.summaryDetail, badgeLine, L10n.current.rawValue, hoverCode, pressCode, Int(card.width))
            let cardPad: CGFloat = 4
            let cardBox = CGSize(width: card.width + cardPad * 2, height: card.height + cardPad * 2)
            let cardImg: CachedTextImage?
            if let existing = textImages[key] {
                cardImg = existing
            } else {
                cardImg = textImage(key: key, logicalSize: cardBox, scale: scale) { ctx in
                    Self.drawHideSummaryCard(
                        ctx: ctx,
                        boxOrigin: CGPoint(x: cardPad, y: cardPad),
                        card: card,
                        playRect: playRect,
                        exitRect: exitRect,
                        title: snap.summaryTitle,
                        detail: snap.summaryDetail,
                        badgeLine: badgeLine,
                        hoverCode: hoverCode,
                        pressCode: pressCode
                    )
                }
            }
            if let cardImg {
                let dest = CGRect(
                    x: card.minX - screenOrigin.x - cardPad,
                    y: card.minY - screenOrigin.y - cardPad,
                    width: cardImg.logicalSize.width,
                    height: cardImg.logicalSize.height
                )
                itemsScratch.append(LayerItem(frame: dest, image: cardImg.image, fillColor: nil, cornerRadius: 0, opacity: 1, nearest: false, contentsScale: scale))
            }
        }
    }

    static func drawHideSummaryCard(
        ctx: CGContext,
        boxOrigin: CGPoint,
        card: CGRect,
        playRect: CGRect,
        exitRect: CGRect,
        title: String,
        detail: String,
        badgeLine: String,
        hoverCode: Int,
        pressCode: Int
    ) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let localCard = CGRect(origin: boxOrigin, size: card.size)
        let outer = NSBezierPath(roundedRect: localCard.insetBy(dx: -2, dy: -2), xRadius: 10, yRadius: 10)
        NSColor.white.withAlphaComponent(0.92).setFill(); outer.fill()
        let bg = NSBezierPath(roundedRect: localCard, xRadius: 8, yRadius: 8)
        hex("111827").withAlphaComponent(0.95).setFill(); bg.fill()
        hex("8B5CF6").setStroke(); bg.lineWidth = 2; bg.stroke()

        let titleAttr = NSAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: .bold), .foregroundColor: NSColor.white])
        titleAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 38, width: localCard.width - 32, height: 22))

        let detailAttr = NSAttributedString(string: detail, attributes: [.font: NSFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: hex("CBD5E1")])
        detailAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 82, width: localCard.width - 32, height: 38))

        let badgeAttr = NSAttributedString(string: badgeLine, attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .bold), .foregroundColor: hex("FDE047")])
        badgeAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 110, width: localCard.width - 32, height: 22))

        func drawBtn(_ globalRect: CGRect, label: String, baseColor: NSColor, strokeColor: NSColor, hovered: Bool, pressed: Bool) {
            let local = CGRect(
                x: boxOrigin.x + (globalRect.minX - card.minX),
                y: boxOrigin.y + (globalRect.minY - card.minY),
                width: globalRect.width,
                height: globalRect.height
            )
            let fill = pressed ? (baseColor.blended(withFraction: 0.25, of: .black) ?? baseColor)
                : (hovered ? (baseColor.blended(withFraction: 0.16, of: .white) ?? baseColor) : baseColor)
            let p = NSBezierPath(roundedRect: local, xRadius: 6, yRadius: 6)
            fill.setFill(); p.fill()
            (hovered ? hex("FDE047") : strokeColor).setStroke(); p.lineWidth = 1.5; p.stroke()
            let str = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: NSColor.white])
            let sSz = str.size()
            str.draw(at: CGPoint(x: local.midX - sSz.width / 2, y: local.midY - sSz.height / 2))
        }

        drawBtn(playRect, label: L10n.playAgain, baseColor: hex("7C3AED"), strokeColor: hex("DDD6FE"), hovered: hoverCode == 1, pressed: pressCode == 1)
        drawBtn(exitRect, label: L10n.exitAction, baseColor: hex("334155"), strokeColor: hex("94A3B8"), hovered: hoverCode == 2, pressed: pressCode == 2)
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: - Pet Pinball Rendering

    private func appendPinballTrails(_ snap: PetPinballRenderSnapshot, scale: CGFloat) {
        for ghost in snap.trails {
            let s = ghost.petSnapshot
            let colorOverride: (Character) -> NSColor? = { $0 == "_" ? s.cursorColor : nil }
            guard let sprite = petCache.sprite(
                key: s.spriteKey,
                rows: s.makeRows(),
                palette: s.sprite.palette,
                outlineColor: s.pinballOutlineColor,
                override: colorOverride
            ) else { continue }
            let w = sprite.size.width * s.px * ghost.scaleX
            let h = sprite.size.height * s.px * ghost.scaleY
            let dest = CGRect(
                x: ghost.center.x - w / 2 - screenOrigin.x,
                y: ghost.center.y - h / 2 - screenOrigin.y,
                width: w,
                height: h
            )
            if let tintColor = ghost.tintColor {
                itemsScratch.append(LayerItem(
                    frame: dest.insetBy(dx: 3, dy: 3),
                    image: nil,
                    fillColor: tintColor.cgColor,
                    cornerRadius: min(w, h) * 0.35,
                    opacity: ghost.opacity * 0.42,
                    nearest: true,
                    contentsScale: 1
                ))
            }
            itemsScratch.append(LayerItem(
                frame: dest,
                image: sprite.image,
                fillColor: nil,
                cornerRadius: 0,
                opacity: ghost.opacity,
                nearest: true,
                contentsScale: 1
            ))
        }
    }

    private func appendPinballElements(_ snap: PetPinballRenderSnapshot, scale: CGFloat) {
        // Window impact edge flashes
        for flash in snap.edgeFlashes {
            let alpha = Float(min(1, max(0, flash.life / max(0.01, flash.maxLife))))
            let color = (flash.isCornerCrit ? hex("FDE047") : hex("5EEAD4")).cgColor
            let minX = min(flash.start.x, flash.end.x) - 2
            let minY = min(flash.start.y, flash.end.y) - 2
            let w = max(4, abs(flash.end.x - flash.start.x) + 4)
            let h = max(4, abs(flash.end.y - flash.start.y) + 4)
            itemsScratch.append(LayerItem(
                frame: CGRect(x: minX - screenOrigin.x, y: minY - screenOrigin.y, width: w, height: h),
                image: nil,
                fillColor: color,
                cornerRadius: 2,
                opacity: alpha,
                nearest: true,
                contentsScale: 1
            ))
        }

        // Pixel speed lines during overdrive / boost
        for line in snap.speedLines {
            let alpha = Float(min(1, max(0, line.life / max(0.01, line.maxLife))))
            let color = (line.isGold ? hex("FDE047") : hex("FB7185")).cgColor
            let steps = 5
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(max(1, steps - 1))
                let lx = (line.start.x + (line.end.x - line.start.x) * t).rounded() - screenOrigin.x
                let ly = (line.start.y + (line.end.y - line.start.y) * t).rounded() - screenOrigin.y
                itemsScratch.append(LayerItem(
                    frame: CGRect(x: lx - 1, y: ly - 1, width: 3, height: 3),
                    image: nil,
                    fillColor: color,
                    cornerRadius: 0,
                    opacity: alpha,
                    nearest: true,
                    contentsScale: 1
                ))
            }
        }

        // Empty-desktop floating bumpers & pass-through props
        for bumper in snap.bumpers {
            let flashing = bumper.hitTimer > 0
            if let sprite = staticSprite(
                key: .pinballBumper(bumper.kind, flashing),
                rows: { PetPinballArtwork.bumperRows(for: bumper.kind) },
                palette: { PetPinballArtwork.bumperPalette(for: bumper.kind, flashing: flashing) },
                stickerOutline: true,
                outlineColor: { flashing ? hex("FEF08A") : .white },
                connectOutlineCorners: true
            ) {
                let anim = bumper.animationMetrics()
                let w = sprite.size.width * PetPinballArtwork.bumperPixel * anim.scaleX
                let h = sprite.size.height * PetPinballArtwork.bumperPixel * anim.scaleY
                let dest = CGRect(
                    x: bumper.center.x - w / 2 - screenOrigin.x,
                    y: bumper.center.y - h / 2 - screenOrigin.y,
                    width: w,
                    height: h
                )
                itemsScratch.append(LayerItem(
                    frame: dest,
                    image: sprite.image,
                    fillColor: nil,
                    cornerRadius: 0,
                    opacity: anim.opacity,
                    nearest: true,
                    contentsScale: 1
                ))
            }
        }

        // Expanding pixel trigger rings
        for ring in snap.rings {
            let progress = CGFloat(min(1, max(0, 1 - ring.life / max(0.01, ring.maxLife))))
            let alpha = Float(min(1, max(0, ring.life / max(0.01, ring.maxLife))))
            let radius = ring.startRadius + (ring.endRadius - ring.startRadius) * progress
            let color: CGColor = {
                switch ring.kind {
                case .star: return hex("FDE047").cgColor
                case .mushroom: return hex("FB7185").cgColor
                case .cloud: return hex("BAE6FD").cgColor
                }
            }()
            let sz: CGFloat = ring.kind == .cloud ? 4.5 : 3.5
            for idx in 0..<12 {
                let angle = CGFloat(idx) * (2 * .pi / 12) + progress * 0.4
                let px = ring.center.x + cos(angle) * radius - sz / 2 - screenOrigin.x
                let py = ring.center.y + sin(angle) * radius - sz / 2 - screenOrigin.y
                itemsScratch.append(LayerItem(
                    frame: CGRect(x: px, y: py, width: sz, height: sz),
                    image: nil,
                    fillColor: color,
                    cornerRadius: 0,
                    opacity: alpha,
                    nearest: true,
                    contentsScale: 1
                ))
            }
        }

        // Danger-drop floor landing reticles
        for target in snap.dangerTargets {
            let halfW = max(10, 26 - target.progress * 14)
            let pulse = Float(0.65 + 0.35 * abs(sin(world.t * 16)))
            let red = hex("FB7185").cgColor
            let bright = hex("FECDD3").cgColor
            let lx = (target.x - halfW).rounded() - screenOrigin.x
            let rx = (target.x + halfW - 3).rounded() - screenOrigin.x
            let fy = target.floorY - screenOrigin.y
            itemsScratch.append(LayerItem(frame: CGRect(x: lx, y: fy, width: (halfW * 2).rounded(), height: 3), image: nil, fillColor: red, cornerRadius: 0, opacity: pulse, nearest: true, contentsScale: 1))
            itemsScratch.append(LayerItem(frame: CGRect(x: lx, y: fy, width: 3, height: 8), image: nil, fillColor: red, cornerRadius: 0, opacity: pulse, nearest: true, contentsScale: 1))
            itemsScratch.append(LayerItem(frame: CGRect(x: rx, y: fy, width: 3, height: 8), image: nil, fillColor: red, cornerRadius: 0, opacity: pulse, nearest: true, contentsScale: 1))
            itemsScratch.append(LayerItem(frame: CGRect(x: (target.x - 3).rounded() - screenOrigin.x, y: fy + 1, width: 6, height: 3), image: nil, fillColor: bright, cornerRadius: 0, opacity: pulse, nearest: true, contentsScale: 1))
        }

        // Trampoline paddle
        if !snap.paddleRect.isEmpty {
            let compBucket = Int((snap.paddleCompression * 8).rounded())
            let glowFlag = snap.paddleClutchGlow > 0.05
            let pad: CGFloat = 4
            let boxSize = CGSize(width: snap.paddleRect.width + pad * 2, height: snap.paddleRect.height + pad * 2)
            let key = TextImageKey.pinballPaddle(Int(snap.paddleRect.width.rounded()), compBucket, glowFlag)
            let img = textImages[key] ?? textImage(key: key, logicalSize: boxSize, scale: scale) { ctx in
                let localRect = CGRect(x: pad, y: pad, width: snap.paddleRect.width, height: snap.paddleRect.height)
                PetPinballArtwork.drawPaddle(in: localRect, compression: CGFloat(compBucket) / 8.0, clutchGlow: glowFlag ? 1 : 0, ctx: ctx)
            }
            if let img {
                let dest = CGRect(
                    x: snap.paddleRect.minX - screenOrigin.x - pad,
                    y: snap.paddleRect.minY - screenOrigin.y - pad,
                    width: img.logicalSize.width,
                    height: img.logicalSize.height
                )
                itemsScratch.append(LayerItem(frame: dest, image: img.image, fillColor: nil, cornerRadius: 0, opacity: 1, nearest: true, contentsScale: scale))
            }
        }

        // Spark bursts
        for spark in snap.sparks {
            let alpha = Float(min(1, max(0, spark.life / max(0.01, spark.maxLife))))
            let color: CGColor
            let sz: CGFloat
            switch spark.style {
            case .gold: color = hex("FDE047").cgColor; sz = 4
            case .cyan: color = hex("5EEAD4").cgColor; sz = 3
            case .coral: color = hex("FB7185").cgColor; sz = 4
            case .cloud: color = hex("E0F2FE").cgColor; sz = 5
            }
            itemsScratch.append(LayerItem(
                frame: CGRect(x: spark.x - sz / 2 - screenOrigin.x, y: spark.y - sz / 2 - screenOrigin.y, width: sz, height: sz),
                image: nil,
                fillColor: color,
                cornerRadius: 0,
                opacity: alpha,
                nearest: true,
                contentsScale: 1
            ))
        }

        // Wave-in telegraph arrow
        if let tele = snap.telegraph,
           let arrow = staticSprite(
               key: .pinballTelegraphArrow,
               rows: { PetPinballArtwork.telegraphArrowRows },
               palette: { PetPinballArtwork.telegraphArrowPalette },
               stickerOutline: true,
               outlineColor: { .white },
               connectOutlineCorners: true
           ) {
            let pulse = 0.55 + 0.45 * abs(sin(world.t * 10))
            let bob = CGFloat(sin(world.t * 12) * 3)
            let px: CGFloat = 2.0
            let origin = CGPoint(
                x: tele.origin.x - (arrow.size.width * px) / 2 + arrow.padding * px,
                y: tele.origin.y + 26 + bob
            )
            appendSpriteLayer(arrow, at: origin, px: px, opacity: Float(pulse))
        }
    }

    private func appendPinballUI(_ snap: PetPinballRenderSnapshot, scale: CGFloat) {
        let hudPad: CGFloat = 3
        let hudBox = CGSize(width: snap.hudRect.width + hudPad * 2, height: snap.hudRect.height + hudPad * 2)
        let hudHovered = world.hoveredPinballHudExit
        let hudPressed = world.pressedPinballHudExit && hudHovered
        let hudKey = TextImageKey.pinballHud(snap.hudText, snap.hudExitLabel, hudHovered, hudPressed, Int(snap.hudRect.width))
        let hudImg = textImages[hudKey] ?? textImage(key: hudKey, logicalSize: hudBox, scale: scale) { ctx in
            PetPinballArtwork.drawHudPill(
                ctx: ctx,
                boxOrigin: CGPoint(x: hudPad, y: hudPad),
                hudRect: snap.hudRect,
                exitRect: snap.hudExitRect,
                hudText: snap.hudText,
                exitLabel: snap.hudExitLabel,
                exitHovered: hudHovered,
                exitPressed: hudPressed
            )
        }
        if let hudImg {
            let dest = CGRect(
                x: snap.hudRect.minX - screenOrigin.x - hudPad,
                y: snap.hudRect.minY - screenOrigin.y - hudPad,
                width: hudImg.logicalSize.width,
                height: hudImg.logicalSize.height
            )
            itemsScratch.append(LayerItem(frame: dest, image: hudImg.image, fillColor: nil, cornerRadius: 0, opacity: 1, nearest: false, contentsScale: scale))
        }

        if let card = snap.summaryCardRect, let playRect = snap.playAgainRect, let exitRect = snap.exitRect {
            let hoverCode = world.hoveredPinballSummaryAction == .playAgain ? 1 : (world.hoveredPinballSummaryAction == .exit ? 2 : (world.hoveredPinballSummaryAction == .switchMode ? 3 : 0))
            let pressCode = world.pressedPinballSummaryAction == .playAgain ? 1 : (world.pressedPinballSummaryAction == .exit ? 2 : (world.pressedPinballSummaryAction == .switchMode ? 3 : 0))
            let key = TextImageKey.pinballSummary(snap.summaryTitle, snap.summaryDetail, snap.summaryHighlightLine, snap.switchModeLabel, L10n.current.rawValue, hoverCode, pressCode, Int(card.width))
            let cardPad: CGFloat = 4
            let cardBox = CGSize(width: card.width + cardPad * 2, height: card.height + cardPad * 2)
            let cardImg = textImages[key] ?? textImage(key: key, logicalSize: cardBox, scale: scale) { ctx in
                PetPinballArtwork.drawSummaryCard(
                    ctx: ctx,
                    boxOrigin: CGPoint(x: cardPad, y: cardPad),
                    card: card,
                    playRect: playRect,
                    exitRect: exitRect,
                    switchModeRect: snap.switchModeRect,
                    switchModeLabel: snap.switchModeLabel,
                    title: snap.summaryTitle,
                    detail: snap.summaryDetail,
                    highlightLine: snap.summaryHighlightLine,
                    hoverCode: hoverCode,
                    pressCode: pressCode
                )
            }
            if let cardImg {
                let dest = CGRect(
                    x: card.minX - screenOrigin.x - cardPad,
                    y: card.minY - screenOrigin.y - cardPad,
                    width: cardImg.logicalSize.width,
                    height: cardImg.logicalSize.height
                )
                itemsScratch.append(LayerItem(frame: dest, image: cardImg.image, fillColor: nil, cornerRadius: 0, opacity: 1, nearest: false, contentsScale: scale))
            }
        }
    }

    // MARK: - Slingshot Defense Rendering

    private func appendSlingshotMountAndBands(_ snap: SlingshotDefenseRenderSnapshot, scale: CGFloat) {
        let px = SlingshotDefenseArtwork.spritePixel

        // 1. Roof-mounted Y-slingshot
        let bendCode: Int = snap.pullDirectionX < -0.25 ? -1 : (snap.pullDirectionX > 0.25 ? 1 : 0)
        if let ssSprite = staticSprite(
            key: .slingshotFrame(bendCode),
            rows: { SlingshotDefenseArtwork.slingshotRows(pullDirectionX: snap.pullDirectionX) },
            palette: { SlingshotDefenseArtwork.slingshotPalette },
            stickerOutline: true,
            outlineColor: { .white },
            connectOutlineCorners: true
        ) {
            appendSpriteLayer(ssSprite, at: snap.slingshotOrigin, px: px, opacity: 1)
        }

        // 2. Cabin 3-snack HP row above slingshot
        let snackPx: CGFloat = 1.6
        let snackW = CGFloat(SlingshotDefenseArtwork.snackIntactRows[0].count) * snackPx
        let spacing: CGFloat = 4
        let totalW = CGFloat(snap.maxSnacks) * snackW + CGFloat(max(0, snap.maxSnacks - 1)) * spacing
        let startX = (snap.snackHudOrigin.x - totalW * 0.5).rounded()
        let snackY = snap.snackHudOrigin.y.rounded()
        for idx in 0..<snap.maxSnacks {
            let intact = idx < snap.snacksRemaining
            if let snackSprite = staticSprite(
                key: .slingshotSnack(intact),
                rows: { intact ? SlingshotDefenseArtwork.snackIntactRows : SlingshotDefenseArtwork.snackStolenRows },
                palette: { intact ? SlingshotDefenseArtwork.snackIntactPalette : SlingshotDefenseArtwork.snackStolenPalette },
                stickerOutline: intact,
                outlineColor: { .white },
                connectOutlineCorners: false
            ) {
                let ox = startX + CGFloat(idx) * (snackW + spacing)
                appendSpriteLayer(snackSprite, at: CGPoint(x: ox, y: snackY), px: snackPx, opacity: intact ? 1 : 0.65)
            }
        }

        // 3. Dynamic elastic bands & ballistic aiming trajectory
        let hasBands = snap.pouchGlobal != nil || snap.reboundPhase != nil
        // Separate layers keep the band bitmap small even on Retina ultrawides.
        let ink = hex("162033").cgColor
        let dot = snap.chargeRatio >= 0.85 ? hex("FDE047").cgColor : NSColor.white.cgColor
        for (index, point) in snap.trajectoryPoints.enumerated() {
            let frame = CGRect(x: (point.x - screenOrigin.x).rounded() - 2,
                               y: (point.y - screenOrigin.y).rounded() - 2, width: 5, height: 5)
            let progress = Float(index) / Float(max(1, snap.trajectoryPoints.count - 1))
            let alpha = (1 - progress) * (1 - progress * 0.45)
            itemsScratch.append(LayerItem(frame: frame.insetBy(dx: -1, dy: -1), image: nil,
                                          fillColor: ink, cornerRadius: 0, opacity: alpha, nearest: true, contentsScale: 1))
            itemsScratch.append(LayerItem(frame: frame, image: nil, fillColor: dot,
                                          cornerRadius: 0, opacity: alpha, nearest: true, contentsScale: 1))
        }
        if hasBands {
            var minX = min(snap.leftForkGlobal.x, snap.rightForkGlobal.x)
            var maxX = max(snap.leftForkGlobal.x, snap.rightForkGlobal.x)
            var minY = min(snap.leftForkGlobal.y, snap.rightForkGlobal.y)
            var maxY = max(snap.leftForkGlobal.y, snap.rightForkGlobal.y)
            if let pouch = snap.pouchGlobal {
                minX = min(minX, pouch.x); maxX = max(maxX, pouch.x)
                minY = min(minY, pouch.y); maxY = max(maxY, pouch.y)
            }
            let pad: CGFloat = 18
            let globalRect = CGRect(
                x: floor(minX - pad),
                y: floor(minY - pad),
                width: ceil(maxX - minX + pad * 2),
                height: ceil(maxY - minY + pad * 2)
            )
            let pw = max(1, Int(ceil(globalRect.width * scale)))
            let ph = max(1, Int(ceil(globalRect.height * scale)))
            if pw <= 4096, ph <= 4096, let ctx = CGContext(
                data: nil,
                width: pw,
                height: ph,
                bitsPerComponent: 8,
                bytesPerRow: pw * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) {
                if scale != 1 { ctx.scaleBy(x: scale, y: scale) }
                let toLocal: (CGPoint) -> CGPoint = { CGPoint(x: $0.x - globalRect.minX, y: $0.y - globalRect.minY) }
                SlingshotDefenseArtwork.drawSlingshotBands(
                    ctx: ctx,
                    leftFork: toLocal(snap.leftForkGlobal),
                    rightFork: toLocal(snap.rightForkGlobal),
                    pouchCenter: snap.pouchGlobal.map(toLocal),
                    chargeRatio: snap.chargeRatio,
                    reboundPhase: snap.reboundPhase
                )
                if let img = ctx.makeImage() {
                    let dest = CGRect(
                        x: globalRect.minX - screenOrigin.x,
                        y: globalRect.minY - screenOrigin.y,
                        width: CGFloat(pw) / scale,
                        height: CGFloat(ph) / scale
                    )
                    itemsScratch.append(LayerItem(
                        frame: dest,
                        image: img,
                        fillColor: nil,
                        cornerRadius: 0,
                        opacity: 1,
                        nearest: true,
                        contentsScale: scale
                    ))
                }
            }
        }
    }

    private func appendSlingshotEntities(_ snap: SlingshotDefenseRenderSnapshot, scale: CGFloat) {
        let px = SlingshotDefenseArtwork.spritePixel

        // 1. Speed lines (skinny dash / chubby slam)
        for line in snap.speedLines {
            let alpha = Float(min(1, max(0, line.life / max(0.01, line.maxLife))))
            let color = (line.isGold ? hex("FDE047") : hex("38BDF8")).cgColor
            let steps = 5
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(max(1, steps - 1))
                let lx = (line.start.x + (line.end.x - line.start.x) * t).rounded() - screenOrigin.x
                let ly = (line.start.y + (line.end.y - line.start.y) * t).rounded() - screenOrigin.y
                itemsScratch.append(LayerItem(
                    frame: CGRect(x: lx - 1, y: ly - 1, width: 3, height: 3),
                    image: nil,
                    fillColor: color,
                    cornerRadius: 0,
                    opacity: alpha,
                    nearest: true,
                    contentsScale: 1
                ))
            }
        }

        // 2. Sprint-back dust puffs
        if !snap.dustPuffs.isEmpty,
           let dustSprite = staticSprite(
               key: .slingshotDustPuff,
               rows: { SlingshotDefenseArtwork.dustPuffRows },
               palette: { SlingshotDefenseArtwork.dustPuffPalette },
               stickerOutline: false,
               connectOutlineCorners: false
           ) {
            let dPx: CGFloat = 1.6
            for puff in snap.dustPuffs {
                let alpha = Float(min(1, max(0, puff.life / max(0.01, puff.maxLife))))
                let origin = CGPoint(x: puff.x - dustSprite.size.width * dPx * 0.5, y: puff.y - dustSprite.size.height * dPx * 0.5)
                appendSpriteLayer(dustSprite, at: origin, px: dPx, opacity: alpha)
            }
        }

        // 3. Monsters & supply balloons
        for m in snap.monsters {
            let anim = m.animState
            let poseCode: Int = {
                switch anim {
                case .walk(let f): return f % 2
                case .cracked(let f): return 10 + (f % 2)
                case .exposed(let f): return 20 + (f % 2)
                case .glide(let f): return 30 + (f % 2)
                case .fall(let f): return 40 + (f % 2)
                case .knockout: return 50
                }
            }()
            let rotPhase = m.isKnockedOut ? (((Int(floor(m.knockoutSpin / (.pi / 2))) % 4) + 4) % 4) : 0
            let hitFlash = m.hitFlashTimer > 0
            let facingRight = m.facingRight
            if let mSprite = staticSprite(
                key: .slingshotMonster(m.kind, poseCode, rotPhase, facingRight, hitFlash, snap.theme),
                rows: {
                    var rows = SlingshotDefenseArtwork.monsterRows(for: m.kind, state: anim)
                    if facingRight && !m.isKnockedOut {
                        rows = SlingshotDefenseArtwork.flipHorizontal(rows)
                    }
                    if rotPhase > 0 {
                        rows = PetPinballArtwork.rotate90(rows, steps: rotPhase)
                    }
                    return rows
                },
                palette: {
                    let base = SlingshotDefenseArtwork.monsterPalette(for: m.kind, theme: snap.theme)
                    return hitFlash ? SlingshotDefenseArtwork.hitFlashPalette(from: base) : base
                },
                stickerOutline: true,
                outlineColor: { hitFlash ? hex("FEF08A") : .white },
                connectOutlineCorners: true
            ) {
                let drawOrigin = CGPoint(x: m.x.rounded(), y: m.y.rounded())
                appendSpriteLayer(mSprite, at: drawOrigin, px: px, opacity: 1)
            }

            // Overhead stolen snack carried by fleeing monster
            if m.hasStolenSnack,
               let snackSprite = staticSprite(
                   key: .slingshotSnack(true),
                   rows: { SlingshotDefenseArtwork.snackIntactRows },
                   palette: { SlingshotDefenseArtwork.snackIntactPalette },
                   stickerOutline: true,
                   outlineColor: { .white },
                   connectOutlineCorners: false
               ) {
                let sPx: CGFloat = 1.5
                let ox = (m.cx - snackSprite.size.width * sPx * 0.5).rounded()
                let oy = (m.y + m.height + 2).rounded()
                appendSpriteLayer(snackSprite, at: CGPoint(x: ox, y: oy), px: sPx, opacity: 1)
            }
        }

        // 4. Detached spinning bucket / cardboard debris
        for deb in snap.debris {
            let alpha = Float(min(1, max(0, deb.life / max(0.01, deb.maxLife))))
            if let debSprite = staticSprite(
                key: .slingshotDebris(deb.rotPhase, snap.theme),
                rows: { PetPinballArtwork.rotate90(SlingshotDefenseArtwork.bucketDebrisRows, steps: deb.rotPhase) },
                palette: { SlingshotDefenseArtwork.monsterPalette(for: .bucket, theme: snap.theme) },
                stickerOutline: true,
                outlineColor: { .white },
                connectOutlineCorners: false
            ) {
                let dPx: CGFloat = 2.0
                let ox = (deb.x - debSprite.size.width * dPx * 0.5).rounded()
                let oy = (deb.y - debSprite.size.height * dPx * 0.5).rounded()
                appendSpriteLayer(debSprite, at: CGPoint(x: ox, y: oy), px: dPx, opacity: alpha)
            }
        }

        // 5. Mini projectiles (normal 3-way split & fallback snowballs/paper balls)
        if !snap.miniProjectiles.isEmpty,
           let projSprite = staticSprite(
               key: .slingshotMiniProjectile(snap.theme),
               rows: { SlingshotDefenseArtwork.miniProjectileRows },
               palette: { SlingshotDefenseArtwork.miniProjectilePalette(theme: snap.theme) },
               stickerOutline: true,
               outlineColor: { .white },
               connectOutlineCorners: false
           ) {
            let pPx: CGFloat = 2.0
            for proj in snap.miniProjectiles {
                let ox = (proj.x - projSprite.size.width * pPx * 0.5).rounded()
                let oy = (proj.y - projSprite.size.height * pPx * 0.5).rounded()
                appendSpriteLayer(projSprite, at: CGPoint(x: ox, y: oy), px: pPx, opacity: 1)
            }
        }

        // 6. Orbiting dizzy stars above landed pets
        if !snap.dizzyPetPoints.isEmpty,
           let starSprite = staticSprite(
               key: .slingshotDizzyStar,
               rows: { SlingshotDefenseArtwork.dizzyStarRows },
               palette: { SlingshotDefenseArtwork.dizzyStarPalette },
               stickerOutline: false,
               connectOutlineCorners: false
           ) {
            let sPx: CGFloat = 1.6
            for pt in snap.dizzyPetPoints {
                for idx in 0..<2 {
                    let ang = world.t * 14.0 + Double(idx) * .pi
                    let ox = (pt.x + CGFloat(cos(ang) * 12.0) - starSprite.size.width * sPx * 0.5).rounded()
                    let oy = (pt.y + CGFloat(sin(ang) * 4.0) - starSprite.size.height * sPx * 0.5).rounded()
                    appendSpriteLayer(starSprite, at: CGPoint(x: ox, y: oy), px: sPx, opacity: 1)
                }
            }
        }

        // 7. 3-frame launch puffs
        for puff in snap.launchPuffs {
            let frame = min(2, max(0, Int(floor((puff.elapsed / max(0.01, puff.duration)) * 3.0))))
            if let puffSprite = staticSprite(
                key: .slingshotLaunchPuff(frame),
                rows: { SlingshotDefenseArtwork.launchPuffRows(frame: frame) },
                palette: { SlingshotDefenseArtwork.launchPuffPalette },
                stickerOutline: false,
                connectOutlineCorners: false
            ) {
                let pPx: CGFloat = 2.2
                let ox = (puff.x - puffSprite.size.width * pPx * 0.5).rounded()
                let oy = (puff.y - puffSprite.size.height * pPx * 0.5).rounded()
                appendSpriteLayer(puffSprite, at: CGPoint(x: ox, y: oy), px: pPx, opacity: 1)
            }
        }

        // 8. Balloon pop rings
        if !snap.popRings.isEmpty,
           let popSprite = staticSprite(
               key: .slingshotPopRing(snap.theme),
               rows: { SlingshotDefenseArtwork.balloonPopRingRows },
               palette: { SlingshotDefenseArtwork.monsterPalette(for: .balloon, theme: snap.theme) },
               stickerOutline: false,
               connectOutlineCorners: false
           ) {
            for pop in snap.popRings {
                let frac = min(1, max(0, pop.elapsed / max(0.01, pop.duration)))
                let pPx: CGFloat = 2.0 + CGFloat(frac) * 1.1
                let alpha = Float(max(0, 1.0 - frac))
                let ox = (pop.x - popSprite.size.width * pPx * 0.5).rounded()
                let oy = (pop.y - popSprite.size.height * pPx * 0.5).rounded()
                appendSpriteLayer(popSprite, at: CGPoint(x: ox, y: oy), px: pPx, opacity: alpha)
            }
        }

        // 9. Chubby slam shockwave rings
        for sw in snap.shockwaves {
            let frac = min(1, max(0, sw.elapsed / max(0.01, sw.duration)))
            let frame = frac < 0.45 ? 0 : 1
            if let swSprite = staticSprite(
                key: .slingshotShockwave(frame),
                rows: { SlingshotDefenseArtwork.shockwaveRows(frame: frame) },
                palette: { SlingshotDefenseArtwork.shockwavePalette },
                stickerOutline: false,
                connectOutlineCorners: false
            ) {
                let sPx: CGFloat = 3.2 + CGFloat(frac) * 2.4
                let alpha = Float(max(0, 1.0 - frac * 0.9))
                let ox = (sw.x - swSprite.size.width * sPx * 0.5).rounded()
                let oy = (sw.y - swSprite.size.height * sPx * 0.35).rounded()
                appendSpriteLayer(swSprite, at: CGPoint(x: ox, y: oy), px: sPx, opacity: alpha)
            }
        }

        // 10. 1.2s Edge spawn warnings (!)
        if !snap.warnings.isEmpty,
           let warnSprite = staticSprite(
               key: .slingshotWarning,
               rows: { SlingshotDefenseArtwork.warningBadgeRows },
               palette: { SlingshotDefenseArtwork.warningBadgePalette },
               stickerOutline: true,
               outlineColor: { .white },
               connectOutlineCorners: true
           ) {
            let wPx: CGFloat = 2.2
            let pulse = Float(0.55 + 0.45 * abs(sin(world.t * 14.0)))
            for warn in snap.warnings {
                let wx: CGFloat
                let wy: CGFloat
                if let wp = warn.spawnFromWindowTop {
                    wx = wp.x - warnSprite.size.width * wPx * 0.5
                    wy = wp.y + 8
                } else {
                    wx = warn.fromLeft ? (snap.arenaScreen.minX + 12) : (snap.arenaScreen.maxX - warnSprite.size.width * wPx - 12)
                    wy = warn.y
                }
                appendSpriteLayer(warnSprite, at: CGPoint(x: wx.rounded(), y: wy.rounded()), px: wPx, opacity: pulse)
            }
        }

        // 11. Floating score / combo / event callouts
        for ft in snap.floatingTexts {
            let alpha = Float(min(1, max(0, ft.life / max(0.01, ft.maxLife) * 1.4)))
            let key = TextImageKey.slingshotFloatingText(ft.text, ft.colorHex)
            let pad: CGFloat = 2
            let cached: CachedTextImage?
            if let existing = textImages[key] {
                cached = existing
            } else {
                let str = NSAttributedString(
                    string: ft.text,
                    attributes: [
                        .font: NSFont.systemFont(ofSize: 12, weight: .heavy),
                        .foregroundColor: hex(ft.colorHex),
                        .strokeColor: hex("0F172A"),
                        .strokeWidth: -3.5,
                    ]
                )
                let sz = str.size()
                let box = CGSize(width: ceil(sz.width) + pad * 2 + 4, height: ceil(sz.height) + pad * 2)
                cached = textImage(key: key, logicalSize: box, scale: scale) { ctx in
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                    str.draw(at: CGPoint(x: pad + 2, y: pad))
                    NSGraphicsContext.restoreGraphicsState()
                }
            }
            if let cached {
                let dest = CGRect(
                    x: (ft.x - cached.logicalSize.width * 0.5).rounded() - screenOrigin.x,
                    y: ft.y.rounded() - screenOrigin.y,
                    width: cached.logicalSize.width,
                    height: cached.logicalSize.height
                )
                itemsScratch.append(LayerItem(
                    frame: dest,
                    image: cached.image,
                    fillColor: nil,
                    cornerRadius: 0,
                    opacity: alpha,
                    nearest: false,
                    contentsScale: scale
                ))
            }
        }
    }

    private func appendSlingshotUI(_ snap: SlingshotDefenseRenderSnapshot, scale: CGFloat) {
        if snap.pouchGlobal != nil {
            let centerX = min(max(snap.snackHudOrigin.x, snap.arenaScreen.minX + 56), snap.arenaScreen.maxX - 56)
            let track = CGRect(x: (centerX - screenOrigin.x - 50).rounded(),
                               y: (snap.snackHudOrigin.y - screenOrigin.y + 24).rounded(),
                               width: 100, height: 8)
            let color = snap.chargeRatio >= 0.85 ? hex("FBBF24") : hex("34D399")
            itemsScratch.append(LayerItem(frame: track.insetBy(dx: -3, dy: -3), image: nil,
                                          fillColor: hex("172033").cgColor, cornerRadius: 4, opacity: 1, nearest: true, contentsScale: 1))
            itemsScratch.append(LayerItem(frame: track, image: nil, fillColor: hex("475569").cgColor,
                                          cornerRadius: 2, opacity: 1, nearest: true, contentsScale: 1))
            var fill = track
            fill.size.width = (track.width * snap.chargeRatio).rounded()
            itemsScratch.append(LayerItem(frame: fill, image: nil, fillColor: color.cgColor,
                                          cornerRadius: 2, opacity: 1, nearest: true, contentsScale: 1))
        }
        let hudPad: CGFloat = 3
        let hudBox = CGSize(width: snap.hudRect.width + hudPad * 2, height: snap.hudRect.height + hudPad * 2)
        let hudHovered = world.hoveredSlingshotHudExit
        let hudPressed = world.pressedSlingshotHudExit && hudHovered
        let hudKey = TextImageKey.slingshotHud(snap.hudText, snap.hudExitLabel, hudHovered, hudPressed, snap.frenzyActive, Int(snap.hudRect.width))
        let hudImg = textImages[hudKey] ?? textImage(key: hudKey, logicalSize: hudBox, scale: scale) { ctx in
            SlingshotDefenseArtwork.drawHudPill(
                ctx: ctx,
                boxOrigin: CGPoint(x: hudPad, y: hudPad),
                hudRect: snap.hudRect,
                exitRect: snap.hudExitRect,
                hudText: snap.hudText,
                exitLabel: snap.hudExitLabel,
                exitHovered: hudHovered,
                exitPressed: hudPressed,
                frenzyActive: snap.frenzyActive
            )
        }
        if let hudImg {
            let dest = CGRect(
                x: snap.hudRect.minX - screenOrigin.x - hudPad,
                y: snap.hudRect.minY - screenOrigin.y - hudPad,
                width: hudImg.logicalSize.width,
                height: hudImg.logicalSize.height
            )
            itemsScratch.append(LayerItem(frame: dest, image: hudImg.image, fillColor: nil, cornerRadius: 0, opacity: 1, nearest: false, contentsScale: scale))
        }

        if let card = snap.summaryCardRect, let playRect = snap.playAgainRect, let exitRect = snap.exitRect {
            let hoverCode = world.hoveredSlingshotSummaryAction == .playAgain ? 1 : (world.hoveredSlingshotSummaryAction == .exit ? 2 : 0)
            let pressCode = world.pressedSlingshotSummaryAction == .playAgain ? 1 : (world.pressedSlingshotSummaryAction == .exit ? 2 : 0)
            let key = TextImageKey.slingshotSummary(snap.summaryTitle, snap.summaryDetail, snap.summaryHighlightLine, L10n.current.rawValue, hoverCode, pressCode, Int(card.width))
            let cardPad: CGFloat = 4
            let cardBox = CGSize(width: card.width + cardPad * 2, height: card.height + cardPad * 2)
            let cardImg = textImages[key] ?? textImage(key: key, logicalSize: cardBox, scale: scale) { ctx in
                SlingshotDefenseArtwork.drawSummaryCard(
                    ctx: ctx,
                    boxOrigin: CGPoint(x: cardPad, y: cardPad),
                    card: card,
                    playRect: playRect,
                    exitRect: exitRect,
                    title: snap.summaryTitle,
                    detail: snap.summaryDetail,
                    highlightLine: snap.summaryHighlightLine,
                    hoverCode: hoverCode,
                    pressCode: pressCode
                )
            }
            if let cardImg {
                let dest = CGRect(
                    x: card.minX - screenOrigin.x - cardPad,
                    y: card.minY - screenOrigin.y - cardPad,
                    width: cardImg.logicalSize.width,
                    height: cardImg.logicalSize.height
                )
                itemsScratch.append(LayerItem(frame: dest, image: cardImg.image, fillColor: nil, cornerRadius: 0, opacity: 1, nearest: false, contentsScale: scale))
            }
        }
    }
}
