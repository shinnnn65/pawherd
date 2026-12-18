import AppKit
import Foundation
import Metal
import QuartzCore

/// Atlas lookup adapter allowing pure-Swift batching tests/benchmarks without requiring a live GPU.
struct DesktopAtlasProvider {
    let spriteLookup: (
        _ key: MetalEngine.AtlasPetKey,
        _ rows: () -> [String],
        _ palette: () -> [Character: NSColor],
        _ stickerOutline: Bool,
        _ outlineColor: () -> NSColor,
        _ connectOutlineCorners: Bool,
        _ bleed: CGFloat,
        _ override: ((Character) -> NSColor?)?
    ) -> AtlasSpriteEntry?

    let uiLookup: (
        _ key: MetalEngine.UIAtlasKey,
        _ logicalSize: CGSize,
        _ scale: CGFloat,
        _ draw: (CGContext) -> Void
    ) -> AtlasSpriteEntry?

    static func live(engine: MetalEngine) -> DesktopAtlasProvider {
        DesktopAtlasProvider(
            spriteLookup: { key, rows, palette, outline, outlineCol, connect, bleed, override in
                engine.spriteEntry(
                    for: key,
                    rows: rows(),
                    palette: palette(),
                    stickerOutline: outline,
                    outlineColor: outlineCol(),
                    connectOutlineCorners: connect,
                    bleed: bleed,
                    override: override
                )
            },
            uiLookup: { key, size, scale, draw in
                engine.uiEntry(for: key, logicalSize: size, scale: scale, draw: draw)
            }
        )
    }

    static func headlessMock() -> DesktopAtlasProvider {
        DesktopAtlasProvider(
            spriteLookup: { _, rows, _, outline, _, _, _, _ in
                let grid = rows()
                let cols = grid.map(\.count).max() ?? 16
                let pad: CGFloat = outline ? 1 : 0
                return AtlasSpriteEntry(
                    uvRect: SIMD4<Float>(0, 0, 0.05, 0.05),
                    padding: pad,
                    logicalSize: CGSize(width: CGFloat(cols) + 2 * pad, height: CGFloat(max(1, grid.count)) + 2 * pad)
                )
            },
            uiLookup: { _, size, _, _ in
                AtlasSpriteEntry(
                    uvRect: SIMD4<Float>(0, 0, 0.05, 0.05),
                    padding: 0,
                    logicalSize: size
                )
            }
        )
    }
}

/// Pure-Swift desktop scene batcher producing GPU `SpriteInstance` arrays in exact painter order.
struct DesktopSceneBatcher {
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
    private static let radialHoverGlowVector = RoomLightingUniforms.srgbVector(PetRadialArtwork.hoverGlowColor)

    private enum TextStyleKind: Hashable {
        case nestTag
        case bubble
        case radialBadge
        case radialTooltip
    }

    private struct TextMeasureKey: Hashable {
        let kind: TextStyleKind
        let text: String
    }

    private struct MeasuredText {
        let attributed: NSAttributedString
        let size: CGSize
    }

    private(set) var spriteBatch = SpriteBatchBuffer(initialCapacity: 256)
    private(set) var uiBatch = SpriteBatchBuffer(initialCapacity: 32)
    private var activeScratch: [Pet] = []
    private var atmosphereScratch: [DesktopAtmosphereParticle] = []
    private var textCache: [TextMeasureKey: MeasuredText] = [:]

    private mutating func measuredText(
        kind: TextStyleKind,
        text: String,
        font: NSFont,
        color: NSColor
    ) -> MeasuredText {
        let key = TextMeasureKey(kind: kind, text: text)
        if let cached = textCache[key] { return cached }
        if textCache.count >= 256 { textCache.removeAll(keepingCapacity: true) }
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        let sz = str.size()
        let measured = MeasuredText(attributed: str, size: sz)
        textCache[key] = measured
        return measured
    }

    mutating func buildFrame(
        world: PetWorld,
        screenOrigin: CGPoint,
        viewportSize: CGSize,
        backingScale: CGFloat,
        atlas: DesktopAtlasProvider
    ) -> UInt64 {
        spriteBatch.beginFrame()
        uiBatch.beginFrame()

        let screen = CGRect(origin: screenOrigin, size: viewportSize)
        let scale = max(1, backingScale)
        let scaleKey = Int((scale * 100).rounded())

        // 0. Desktop Weather Atmosphere Layer (behind cabin, pets, and UI)
        let atmosphere = DesktopAtmosphereRenderSnapshot(world: world, screen: screen)
        if atmosphere.shouldRender {
            atmosphere.fillParticles(into: &atmosphereScratch)
            for p in atmosphereScratch {
                if let entry = atlas.spriteLookup(
                    .atmosphere(p.spriteKey, isNight: p.isNight),
                    { DesktopAtmosphere.spriteRows(for: p.spriteKey) },
                    { DesktopAtmosphere.spritePalette(for: p.spriteKey, isNight: p.isNight) },
                    false,
                    { .white },
                    false,
                    0,
                    nil
                ) {
                    let dest = CGRect(
                        x: p.origin.x - screenOrigin.x - entry.padding * p.px,
                        y: p.origin.y - screenOrigin.y - entry.padding * p.px,
                        width: entry.logicalSize.width * p.px,
                        height: entry.logicalSize.height * p.px
                    )
                    spriteBatch.appendTexturedQuad(
                        destRect: dest,
                        uvRect: entry.uvRect,
                        tint: SIMD4<Float>(1, 1, 1, p.opacity)
                    )
                }
            }
        }

        // 1. Mini Cabin + Sleep Zzz
        let cabinBounds = CGRect(origin: world.nestPos, size: CGSize(width: world.nestW, height: world.nestH))
            .insetBy(dx: -CabinScene.margin - 3, dy: -12)
        if screen.intersects(cabinBounds) {
            appendCabin(world: world, screenOrigin: screenOrigin, scale: scale, atlas: atlas)
        }

        // 2. Nest hover/toast tag
        if let tagText = resolveNestTag(world: world) {
            appendNestTag(tagText, world: world, screenOrigin: screenOrigin, scale: scale, scaleKey: scaleKey, atlas: atlas)
        }

        // 2b. Pinball hot-ball afterimage trails (behind pets)
        let pinballSnap = PetPinballRenderSnapshot(world: world, screen: screen, scale: scale)
        if let pinballSnap {
            appendPinballTrails(pinballSnap, screenOrigin: screenOrigin, atlas: atlas)
        }

        // 3. Active desktop pets (depth-sorted) + level 3+ crowns
        world.fillSortedActivePets(into: &activeScratch)
        for p in activeScratch {
            if world.isHideAndSeekActive && p.hideSeek.sessionID == world.hideSeekSessionID && p.hideSeek.isConcealed {
                continue
            }
            if world.isPetPinballActive && p.pinball.sessionID == world.pinballSessionID && p.pinball.phase == .waiting {
                continue
            }
            let expand: CGFloat = world.isPetPinballActive ? 24 : 12
            let region = p.rect.insetBy(dx: -expand, dy: -max(expand, p.h * 0.14 + 10)).integral
            guard screen.intersects(region) else { continue }
            appendPet(p, world: world, screenOrigin: screenOrigin, scale: scale, atlas: atlas)
        }

        // 4. Particles
        for p in activeScratch {
            for q in p.particles {
                let extent: CGFloat = q.kind == .snowImpact ? 32 : 20
                let bounds = q.renderCenterOffset == .zero
                    ? CGRect(x: q.x - 3, y: q.y - 3, width: extent, height: extent)
                    : CGRect(x: q.x - extent / 2, y: q.y - extent / 2, width: extent, height: extent)
                guard screen.intersects(bounds) else { continue }
                appendParticle(q, screenOrigin: screenOrigin, atlas: atlas)
            }
        }

        // 5. Laser toy overlay (beam, dot, pen)
        if let laser = DesktopLaserRenderSnapshot(world: world, screen: screen) {
            appendLaser(laser, screenOrigin: screenOrigin, atlas: atlas)
        }

        // 5b. Hide-and-seek foreground covers (rendered above hidden pets)
        let hideSnap = HideAndSeekRenderSnapshot(world: world, screen: screen)
        if let hideSnap {
            appendHideCovers(hideSnap, world: world, screenOrigin: screenOrigin, scale: scale, scaleKey: scaleKey, atlas: atlas)
        }

        // 5c. Pinball paddle, bumpers, edge flashes, sparks, and telegraph arrow
        if let pinballSnap {
            appendPinballElements(pinballSnap, world: world, screenOrigin: screenOrigin, scale: scale, scaleKey: scaleKey, atlas: atlas)
        }

        // 6. Speech bubbles
        for p in activeScratch where world.radialMenuPet !== p {
            if world.isHideAndSeekActive && p.hideSeek.sessionID == world.hideSeekSessionID && p.hideSeek.isConcealed {
                continue
            }
            if world.isPetPinballActive && p.pinball.sessionID == world.pinballSessionID && p.pinball.phase == .waiting {
                continue
            }
            if let text = p.bubble {
                appendBubble(text, over: p, world: world, screenOrigin: screenOrigin, scale: scale, scaleKey: scaleKey, atlas: atlas)
            }
        }

        // 7. Right-click radial menu
        if world.radialMenuOpen, world.radialProgress > 0.02 {
            appendRadialMenu(for: world.radialMenuPet, world: world, screenOrigin: screenOrigin, scale: scale, scaleKey: scaleKey, atlas: atlas)
        }

        // 7b. Hide-and-seek HUD pill & summary card
        if let hideSnap {
            appendHideUI(hideSnap, world: world, screenOrigin: screenOrigin, scale: scale, scaleKey: scaleKey, atlas: atlas)
        }

        // 7c. Pinball HUD pill & summary card
        if let pinballSnap {
            appendPinballUI(pinballSnap, world: world, screenOrigin: screenOrigin, scale: scale, scaleKey: scaleKey, atlas: atlas)
        }

        // 8. Persistent exit button for active desktop toy
        if let exitBtn = world.activeToyExitButton(),
           screen.intersects(exitBtn.rect.insetBy(dx: -48, dy: -48)) {
            appendActiveToyExitButton(exitBtn, world: world, screen: screen, screenOrigin: screenOrigin, scale: scale, scaleKey: scaleKey, atlas: atlas)
        }

        return spriteBatch.frameSignature ^ (uiBatch.frameSignature &* 0x9E37_79B9_7F4A_7C15)
    }

    private mutating func appendCabin(
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        atlas: DesktopAtlasProvider
    ) {
        let nx = world.nestPos.x
        let ny = world.nestPos.y
        let draggingNearNest = world.dragPet.map { world.nestDropRect.contains(CGPoint(x: $0.cx, y: $0.cy)) } ?? false
        let highlighted = world.hoveredNest || draggingNearNest
        let origin = CGPoint(x: nx.rounded(), y: ny.rounded())
        let scene = CabinScene(world.cabinEnv)
        let glow = 0.5 + 0.5 * sin(world.t * 2.2)
        let steps = Self.cabinGlowSteps
        let step = highlighted ? steps + 1 : Int((Double(steps) * glow).rounded())

        let env = world.cabinEnv
        if let entry = atlas.spriteLookup(
            .cabin(step: step, scene: scene),
            { scene.artwork() },
            {
                scene.palette(
                    hovered: highlighted,
                    glow: CGFloat(min(step, steps)) / CGFloat(steps)
                )
            },
            true,
            { highlighted ? Self.cabinHoverOutlineColor : NSColor.white },
            true,
            0,
            nil
        ) {
            let px = PortalArtwork.pixel
            let dest = CGRect(
                x: CabinScene.origin(origin).x - screenOrigin.x - entry.padding * px,
                y: CabinScene.origin(origin).y - screenOrigin.y - entry.padding * px,
                width: entry.logicalSize.width * px,
                height: entry.logicalSize.height * px
            )
            spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
        }

        if env.weather != .sunny {
            let fps = PortalArtwork.weatherFPS(for: env.weather)
            let frame = Int(floor(world.t * fps)) % PortalArtwork.weatherFrameCount
            if let wEntry = atlas.spriteLookup(
                .cabinWeather(kind: env.weather, frame: frame, isNight: env.isNight),
                { PortalArtwork.weatherOverlayRows(kind: env.weather, frame: frame) ?? [] },
                { PortalArtwork.weatherOverlayPalette(kind: env.weather, isNight: env.isNight) },
                false,
                { .white },
                false,
                0,
                nil
            ) {
                let px = PortalArtwork.pixel
                let dest = CGRect(
                    x: origin.x - 4 * px - screenOrigin.x - wEntry.padding * px,
                    y: origin.y - 2 * px - screenOrigin.y - wEntry.padding * px,
                    width: wEntry.logicalSize.width * px,
                    height: wEntry.logicalSize.height * px
                )
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: wEntry.uvRect)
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
            if let entry = atlas.spriteLookup(
                .cabinAlert,
                { Sprites.encounterAlert },
                { Sprites.encounterAlertPalette },
                true,
                { .white },
                true,
                0,
                nil
            ) {
                let px: CGFloat = 1.65
                let dest = CGRect(
                    x: alertPt.x - screenOrigin.x - entry.padding * px,
                    y: alertPt.y - screenOrigin.y - entry.padding * px,
                    width: entry.logicalSize.width * px,
                    height: entry.logicalSize.height * px
                )
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
            }
        }
        if showAchievement {
            let bob = (CGFloat(sin(world.t * 4.2 + 1.1) * 2.0) * 2).rounded() / 2
            let alertPt = CGPoint(
                x: showEncounter ? (nx - 2) : (nx + world.nestW - 14),
                y: ((ny + world.nestH - 4 + bob) * scale).rounded() / scale
            )
            if let entry = atlas.spriteLookup(
                .cabinAchievementAlert,
                { Sprites.achievementAlert },
                { Sprites.achievementAlertPalette },
                true,
                { .white },
                true,
                0,
                nil
            ) {
                let px: CGFloat = 1.65
                let dest = CGRect(
                    x: alertPt.x - screenOrigin.x - entry.padding * px,
                    y: alertPt.y - screenOrigin.y - entry.padding * px,
                    width: entry.logicalSize.width * px,
                    height: entry.logicalSize.height * px
                )
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
            }
        }
        if !showEncounter && !showAchievement && world.pets.contains(where: { $0.inNest }) && !highlighted && world.nestToast == nil {
            let bob = (CGFloat(sin(world.t * 2.1) * 1.5) * 2).rounded() / 2
            let zzzPt = CGPoint(
                x: nx + world.nestW - 6,
                y: ((ny + world.nestH - 4 + bob) * scale).rounded() / scale
            )
            if let entry = atlas.spriteLookup(
                .cabinZzz,
                { Sprites.zzz },
                { Self.cabinZzzPalette },
                true,
                { Self.cabinZzzOutlineColor },
                false,
                0,
                nil
            ) {
                let px: CGFloat = 1.05
                let dest = CGRect(
                    x: zzzPt.x - screenOrigin.x - entry.padding * px,
                    y: zzzPt.y - screenOrigin.y - entry.padding * px,
                    width: entry.logicalSize.width * px,
                    height: entry.logicalSize.height * px
                )
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
            }
        }
    }

    private mutating func appendPet(
        _ p: Pet,
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        atlas: DesktopAtlasProvider
    ) {
        let snapshot = PetRenderSnapshot(pet: p, world: world, scale: scale, quantizeSleepBreath: true)
        let override: (Character) -> NSColor? = { $0 == "_" ? snapshot.cursorColor : nil }

        let clipLocal = snapshot.visibleClipRect.map {
            CGRect(x: $0.minX - screenOrigin.x, y: $0.minY - screenOrigin.y, width: $0.width, height: $0.height)
        }

        if snapshot.snowballHitFlashOpacity > 0 {
            let auraRows = snapshot.makeSnowballHitAuraRows()
            let auraWidth = auraRows.map(\.count).max() ?? 0
            if auraWidth > 0,
               let auraEntry = atlas.spriteLookup(
                   .petSnowballAura(snapshot.spriteKey),
                   { auraRows },
                   { Self.snowballAuraPalette },
                   false,
                   { .white },
                   false,
                   0,
                   nil
               ) {
                let auraPx = snapshot.px
                let auraDest = CGRect(
                    x: snapshot.drawOrigin.x - screenOrigin.x - 2 * auraPx * snapshot.scaleX,
                    y: snapshot.drawOrigin.y - screenOrigin.y - 2 * auraPx * snapshot.scaleY,
                    width: auraEntry.logicalSize.width * auraPx * snapshot.scaleX,
                    height: auraEntry.logicalSize.height * auraPx * snapshot.scaleY
                )
                if let clipLocal {
                    if let clipped = PetRenderSnapshot.clippedQuad(dest: auraDest, visibleClipLocal: clipLocal) {
                        spriteBatch.appendTexturedQuad(
                            destRect: clipped.dest,
                            uvRect: clipped.remapTopDownUV(auraEntry.uvRect),
                            tint: SIMD4<Float>(1, 1, 1, Float(snapshot.snowballHitFlashOpacity))
                        )
                    }
                } else {
                    spriteBatch.appendTexturedQuad(
                        destRect: auraDest,
                        uvRect: auraEntry.uvRect,
                        tint: SIMD4<Float>(1, 1, 1, Float(snapshot.snowballHitFlashOpacity))
                    )
                }
            }
        }

        let pinballOutline = snapshot.pinballOutlineColor
        if let entry = atlas.spriteLookup(
            snapshot.atlasKey,
            { snapshot.makeRows() },
            { snapshot.sprite.palette },
            pinballOutline != nil,
            { pinballOutline ?? .white },
            pinballOutline != nil,
            0,
            override
        ) {
            let dest = CGRect(
                x: snapshot.drawOrigin.x - screenOrigin.x - entry.padding * snapshot.px * snapshot.scaleX,
                y: snapshot.drawOrigin.y - screenOrigin.y - entry.padding * snapshot.px * snapshot.scaleY,
                width: entry.logicalSize.width * snapshot.px * snapshot.scaleX,
                height: entry.logicalSize.height * snapshot.px * snapshot.scaleY
            )
            if let clipLocal {
                if let clipped = PetRenderSnapshot.clippedQuad(dest: dest, visibleClipLocal: clipLocal) {
                    spriteBatch.appendTexturedQuad(destRect: clipped.dest, uvRect: clipped.remapTopDownUV(entry.uvRect))
                }
            } else {
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
            }
        }

        if let crownOrigin = snapshot.crownOrigin,
           let crownEntry = atlas.spriteLookup(.crown, { Sprites.crown }, { Self.crownPalette }, false, { .white }, false, 0, nil) {
            let cpx = snapshot.px * 0.6
            let dest = CGRect(
                x: crownOrigin.x - screenOrigin.x - crownEntry.padding * cpx,
                y: crownOrigin.y - screenOrigin.y - crownEntry.padding * cpx,
                width: crownEntry.logicalSize.width * cpx,
                height: crownEntry.logicalSize.height * cpx
            )
            spriteBatch.appendTexturedQuad(destRect: dest, uvRect: crownEntry.uvRect)
        }

        if let badgeLayout = snapshot.badgeLayout,
           let art = badgeLayout.badge.artwork,
           let badgeEntry = atlas.spriteLookup(
               .badge(badgeLayout.badge),
               { art.rows },
               { art.palette },
               false,
               { .white },
               false,
               0,
               nil
           ) {
            let bpx = badgeLayout.px
            let dest = CGRect(
                x: badgeLayout.origin.x - screenOrigin.x - badgeEntry.padding * bpx,
                y: badgeLayout.origin.y - screenOrigin.y - badgeEntry.padding * bpx,
                width: badgeEntry.logicalSize.width * bpx,
                height: badgeEntry.logicalSize.height * bpx
            )
            spriteBatch.appendTexturedQuad(destRect: dest, uvRect: badgeEntry.uvRect)
        }
    }

    private mutating func appendParticle(
        _ q: Particle,
        screenOrigin: CGPoint,
        atlas: DesktopAtlasProvider
    ) {
        let a = Float(q.opacity)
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

        if let entry = atlas.spriteLookup(.particle(q.kind), rows, palette, outline, outlineColor, false, 0, nil) {
            let dest = CGRect(
                x: q.x - q.renderCenterOffset.x - screenOrigin.x - entry.padding * px,
                y: q.y - q.renderCenterOffset.y - screenOrigin.y - entry.padding * px,
                width: entry.logicalSize.width * px,
                height: entry.logicalSize.height * px
            )
            spriteBatch.appendTexturedQuad(
                destRect: dest,
                uvRect: entry.uvRect,
                tint: SIMD4<Float>(1, 1, 1, a)
            )
        }
    }

    private func resolveNestTag(world: PetWorld) -> String? {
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

    private mutating func appendNestTag(
        _ text: String,
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        scaleKey: Int,
        atlas: DesktopAtlasProvider
    ) {
        let s = world.screenContaining(world.nestPos)
        let cx = world.nestPos.x + world.nestW / 2
        let y = world.nestPos.y + world.nestH + 6
        let measured = measuredText(kind: .nestTag, text: text, font: Self.tagFont, color: Self.tagTextColor)
        let str = measured.attributed
        let sz = measured.size
        let w = sz.width + 12, h = sz.height + 6
        let rx = min(max(s.minX + 4, cx - w / 2), s.maxX - w - 4)
        let rect = CGRect(x: rx, y: y, width: w, height: h)
        let pad: CGFloat = 2
        let boxSize = CGSize(width: w + pad * 2, height: h + pad * 2)

        if let entry = atlas.uiLookup(.nestTag(text: text, scale: scaleKey), boxSize, scale, { ctx in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            let localRect = CGRect(x: pad, y: pad, width: w, height: h)
            let p = NSBezierPath(roundedRect: localRect, xRadius: 5, yRadius: 5)
            Self.tagBgColor.setFill(); p.fill()
            Self.cabinHoverOutlineColor.setStroke(); p.lineWidth = 1; p.stroke()
            str.draw(at: CGPoint(x: localRect.minX + 6, y: localRect.minY + 3))
            NSGraphicsContext.restoreGraphicsState()
        }) {
            let dest = CGRect(
                x: rect.minX - screenOrigin.x - pad,
                y: rect.minY - screenOrigin.y - pad,
                width: entry.logicalSize.width,
                height: entry.logicalSize.height
            )
            uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
        }
    }

    private mutating func appendBubble(
        _ text: String,
        over p: Pet,
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        scaleKey: Int,
        atlas: DesktopAtlasProvider
    ) {
        let cur = world.screenContaining(CGPoint(x: p.cx, y: p.cy))
        let measured = measuredText(kind: .bubble, text: text, font: Self.bubbleFont, color: NSColor.black)
        let str = measured.attributed
        let textSize = measured.size
        let size = CGSize(width: textSize.width + 14, height: textSize.height + 8)
        let x = min(max(cur.minX + 4, p.cx - size.width / 2), cur.maxX - size.width - 4)
        let anchorY = p.surface == .ceiling ? (p.y - size.height - 6) : (p.top + (p.stage >= 3 ? 14 : 8))
        let y = min(max(cur.minY + 4, anchorY), cur.maxY - size.height - 4)
        let rx = (x * scale).rounded() / scale
        let ry = (y * scale).rounded() / scale
        let pad = Self.bubblePadding
        let boxSize = CGSize(width: size.width + pad * 2, height: size.height + pad * 2)

        if let entry = atlas.uiLookup(.desktopBubble(text: text, scale: scaleKey), boxSize, scale, { ctx in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            let localRect = CGRect(origin: CGPoint(x: pad, y: pad), size: size)
            let path = NSBezierPath(roundedRect: localRect, xRadius: 4, yRadius: 4)
            NSColor.white.setFill(); path.fill()
            NSColor.black.setStroke(); path.lineWidth = 2; path.stroke()
            str.draw(at: CGPoint(x: localRect.minX + 7, y: localRect.minY + 4))
            NSGraphicsContext.restoreGraphicsState()
        }) {
            let dest = CGRect(
                x: rx - screenOrigin.x - pad,
                y: ry - screenOrigin.y - pad,
                width: entry.logicalSize.width,
                height: entry.logicalSize.height
            )
            uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
        }
    }

    private mutating func appendRadialMenu(
        for p: Pet?,
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        scaleKey: Int,
        atlas: DesktopAtlasProvider
    ) {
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
        let measuredBadge = measuredText(kind: .radialBadge, text: badgeText, font: Self.badgeFont, color: NSColor.white)
        let badgeStr = measuredBadge.attributed
        let bSz = measuredBadge.size
        let bw = ceil(bSz.width) + 14
        let bh: CGFloat = 20
        let badgeY: CGFloat
        if let p {
            let onCeiling = p.surface == .ceiling || p.top > screen.maxY - 96
            badgeY = onCeiling ? (p.y - bh - 6) : (p.top + (p.stage >= 3 ? 14 : 6))
        } else {
            badgeY = world.nestPos.y + world.nestH + 6
        }
        var brx = min(max(screen.minX + 6, center.x - bw / 2), screen.maxX - bw - 6)
        var bry = badgeY
        bry = min(max(screen.minY + 6, bry), screen.maxY - bh - 6)
        brx = brx.rounded(); bry = bry.rounded()
        let badgePad: CGFloat = 3
        let badgeBox = CGSize(width: bw + badgePad * 2, height: bh + badgePad * 2)

        if let entry = atlas.uiLookup(.radialBadge(text: badgeText, scale: scaleKey), badgeBox, scale, { ctx in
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
        }) {
            let dest = CGRect(
                x: brx - screenOrigin.x - badgePad,
                y: bry - screenOrigin.y - badgePad,
                width: entry.logicalSize.width,
                height: entry.logicalSize.height
            )
            uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect, tint: SIMD4<Float>(1, 1, 1, alpha))
        }

        // 2. Buttons
        var hoveredButton: PetRadialButton?
        let glowColor = Self.radialHoverGlowVector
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
                spriteBatch.appendRoundedRect(
                    destRect: glowRect,
                    color: SIMD4<Float>(glowColor.x, glowColor.y, glowColor.z, glowColor.w * alpha),
                    cornerRadius: 10
                )
            }

            if let entry = atlas.spriteLookup(
                .radialButton(btn.action, hovered: isHovered, pressed: isPressed),
                { PetRadialArtwork.rows(for: btn.action) },
                { PetRadialArtwork.palette(for: btn.action, hovered: isHovered, pressed: isPressed) },
                true,
                { PetRadialArtwork.outlineColor(hovered: isHovered && !isPressed) },
                true,
                0,
                nil
            ) {
                let dest = CGRect(
                    x: ox - screenOrigin.x - entry.padding * px,
                    y: oy - screenOrigin.y - entry.padding * px,
                    width: entry.logicalSize.width * px,
                    height: entry.logicalSize.height * px
                )
                spriteBatch.appendTexturedQuad(
                    destRect: dest,
                    uvRect: entry.uvRect,
                    tint: SIMD4<Float>(1, 1, 1, alpha)
                )
            }
        }

        // 3. Tooltip
        if let hovered = hoveredButton {
            let measuredTip = measuredText(
                kind: .radialTooltip,
                text: hovered.title,
                font: Self.tooltipFont,
                color: Self.radialBadgeStrokeColor
            )
            let tipStr = measuredTip.attributed
            let tSz = measuredTip.size
            let tw = ceil(tSz.width) + 14
            let th: CGFloat = 22
            var tx = min(max(screen.minX + 6, hovered.center.x - tw / 2), screen.maxX - tw - 6)
            var ty = hovered.rect.maxY + 8
            if ty + th > screen.maxY - 6 { ty = hovered.rect.minY - th - 6 }
            ty = min(max(screen.minY + 6, ty), screen.maxY - th - 6)
            tx = tx.rounded(); ty = ty.rounded()
            let tipPad: CGFloat = 3
            let tipBox = CGSize(width: tw + tipPad * 2, height: th + tipPad * 2)

            if let entry = atlas.uiLookup(.radialTooltip(text: hovered.title, scale: scaleKey), tipBox, scale, { ctx in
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
            }) {
                let dest = CGRect(
                    x: tx - screenOrigin.x - tipPad,
                    y: ty - screenOrigin.y - tipPad,
                    width: entry.logicalSize.width,
                    height: entry.logicalSize.height
                )
                uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect, tint: SIMD4<Float>(1, 1, 1, alpha))
            }
        }
    }

    private mutating func appendLaser(
        _ laser: DesktopLaserRenderSnapshot,
        screenOrigin: CGPoint,
        atlas: DesktopAtlasProvider
    ) {
        if let beamEntry = atlas.spriteLookup(
            .laserBeam,
            { DesktopLaserArtwork.beamRows },
            { DesktopLaserArtwork.beamPalette },
            false,
            { .white },
            false,
            0,
            nil
        ) {
            let bpx = DesktopLaserArtwork.beamPixel
            for sample in laser.beamSamples {
                let dest = CGRect(
                    x: sample.origin.x - screenOrigin.x - beamEntry.padding * bpx,
                    y: sample.origin.y - screenOrigin.y - beamEntry.padding * bpx,
                    width: beamEntry.logicalSize.width * bpx,
                    height: beamEntry.logicalSize.height * bpx
                )
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: beamEntry.uvRect, tint: SIMD4<Float>(1, 1, 1, sample.opacity))
            }
        }

        if let dotEntry = atlas.spriteLookup(
            .laserDot,
            { DesktopLaserArtwork.dotRows },
            { DesktopLaserArtwork.dotPalette },
            true,
            { hex("FF3B5C").withAlphaComponent(0.75) },
            false,
            0,
            nil
        ) {
            let dpx = DesktopLaserArtwork.dotPixel
            for trail in laser.trailOrigins {
                let dest = CGRect(
                    x: trail.origin.x - screenOrigin.x - dotEntry.padding * dpx,
                    y: trail.origin.y - screenOrigin.y - dotEntry.padding * dpx,
                    width: dotEntry.logicalSize.width * dpx,
                    height: dotEntry.logicalSize.height * dpx
                )
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: dotEntry.uvRect, tint: SIMD4<Float>(1, 1, 1, trail.opacity))
            }
            let dest = CGRect(
                x: laser.dotOrigin.x - screenOrigin.x - dotEntry.padding * dpx,
                y: laser.dotOrigin.y - screenOrigin.y - dotEntry.padding * dpx,
                width: dotEntry.logicalSize.width * dpx,
                height: dotEntry.logicalSize.height * dpx
            )
            spriteBatch.appendTexturedQuad(destRect: dest, uvRect: dotEntry.uvRect)
        }

        if let penEntry = atlas.spriteLookup(
            .laserPen(facingLeft: laser.penFacingLeft, pointingUp: laser.penPointingUp),
            { DesktopLaserArtwork.penRows(facingLeft: laser.penFacingLeft, pointingUp: laser.penPointingUp) },
            { DesktopLaserArtwork.penPalette },
            true,
            { .white },
            true,
            0,
            nil
        ) {
            let ppx = DesktopLaserArtwork.penPixel
            let dest = CGRect(
                x: laser.penOrigin.x - screenOrigin.x - penEntry.padding * ppx,
                y: laser.penOrigin.y - screenOrigin.y - penEntry.padding * ppx,
                width: penEntry.logicalSize.width * ppx,
                height: penEntry.logicalSize.height * ppx
            )
            spriteBatch.appendTexturedQuad(destRect: dest, uvRect: penEntry.uvRect)
        }
    }

    private mutating func appendActiveToyExitButton(
        _ btn: PetRadialButton,
        world: PetWorld,
        screen: CGRect,
        screenOrigin: CGPoint,
        scale: CGFloat,
        scaleKey: Int,
        atlas: DesktopAtlasProvider
    ) {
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
            spriteBatch.appendRoundedRect(
                destRect: glowRect,
                color: Self.radialHoverGlowVector,
                cornerRadius: 10
            )
        }

        if let entry = atlas.spriteLookup(
            .radialButton(.exitToy, hovered: isHovered, pressed: isPressed),
            { PetRadialArtwork.rows(for: .exitToy) },
            { PetRadialArtwork.palette(for: .exitToy, hovered: isHovered, pressed: isPressed) },
            true,
            { PetRadialArtwork.outlineColor(hovered: isHovered && !isPressed) },
            true,
            0,
            nil
        ) {
            let dest = CGRect(
                x: ox - screenOrigin.x - entry.padding * px,
                y: oy - screenOrigin.y - entry.padding * px,
                width: entry.logicalSize.width * px,
                height: entry.logicalSize.height * px
            )
            spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
        }

        let measuredTip = measuredText(
            kind: .radialTooltip,
            text: btn.title,
            font: Self.tooltipFont,
            color: Self.radialBadgeStrokeColor
        )
        let tipStr = measuredTip.attributed
        let tSz = measuredTip.size
        let tw = ceil(tSz.width) + 14
        let th: CGFloat = 22
        var tx = min(max(screen.minX + 6, btn.center.x - tw / 2), screen.maxX - tw - 6)
        var ty = btn.rect.maxY + 6
        if ty + th > screen.maxY - 6 { ty = btn.rect.minY - th - 6 }
        ty = min(max(screen.minY + 6, ty), screen.maxY - th - 6)
        tx = tx.rounded(); ty = ty.rounded()
        let tipPad: CGFloat = 3
        let tipBox = CGSize(width: tw + tipPad * 2, height: th + tipPad * 2)

        if let entry = atlas.uiLookup(.radialTooltip(text: btn.title, scale: scaleKey), tipBox, scale, { ctx in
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
        }) {
            let dest = CGRect(
                x: tx - screenOrigin.x - tipPad,
                y: ty - screenOrigin.y - tipPad,
                width: entry.logicalSize.width,
                height: entry.logicalSize.height
            )
            uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
        }
    }

    private mutating func appendHideCovers(
        _ snap: HideAndSeekRenderSnapshot,
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        scaleKey: Int,
        atlas: DesktopAtlasProvider
    ) {
        for cover in snap.covers {
            let shake = cover.rustleTimer > 0 ? CGFloat(sin(world.t * 50) * 1.8) : 0
            let ox = cover.surface.isWall ? cover.origin.x : cover.origin.x + shake
            let oy = cover.surface.isWall ? cover.origin.y + shake : cover.origin.y
            if let entry = atlas.spriteLookup(
                .hideBorderSegment(surface: cover.surface, style: cover.style, cols: cover.cols, depthCols: cover.depthCols, phaseOffset: cover.phaseOffset, isChristmas: cover.isChristmas, leftTaper: cover.leftTaper, rightTaper: cover.rightTaper),
                {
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
                { HideAndSeekArtwork.continuousBorderPalette(style: cover.style, isChristmas: cover.isChristmas) },
                false,
                { .white },
                false,
                0,
                nil
            ) {
                let dest = CGRect(
                    x: ox - screenOrigin.x - entry.padding * cover.pixel,
                    y: oy - screenOrigin.y - entry.padding * cover.pixel,
                    width: entry.logicalSize.width * cover.pixel,
                    height: entry.logicalSize.height * cover.pixel
                )
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
            }

            if cover.emptyTagTimer > 0 {
                let pad: CGFloat = 2
                let emptyText = L10n.emptyNestTag
                let str = NSAttributedString(string: emptyText, attributes: [.font: Self.tagFont, .foregroundColor: NSColor.white])
                let sSz = str.size()
                let box = CGSize(width: ceil(sSz.width) + 12 + pad * 2, height: 18 + pad * 2)
                if let entry = atlas.uiLookup(.hideEmptyTag(text: emptyText, scale: scaleKey), box, scale, { ctx in
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                    let r = CGRect(x: pad, y: pad, width: box.width - pad * 2, height: 18)
                    let p = NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5)
                    Self.tagBgColor.setFill(); p.fill()
                    NSColor.white.withAlphaComponent(0.6).setStroke(); p.lineWidth = 1; p.stroke()
                    str.draw(at: CGPoint(x: r.minX + 6, y: r.minY + (r.height - sSz.height) / 2))
                    NSGraphicsContext.restoreGraphicsState()
                }) {
                    let tagOrigin = HideAndSeekArtwork.emptyTagOrigin(for: cover, tagSize: entry.logicalSize)
                    let dest = CGRect(
                        x: tagOrigin.x - screenOrigin.x,
                        y: tagOrigin.y - screenOrigin.y,
                        width: entry.logicalSize.width,
                        height: entry.logicalSize.height
                    )
                    uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect, tint: SIMD4<Float>(1, 1, 1, Float(min(1, cover.emptyTagTimer * 1.5))))
                }
            }
        }
    }

    private mutating func appendHideUI(
        _ snap: HideAndSeekRenderSnapshot,
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        scaleKey: Int,
        atlas: DesktopAtlasProvider
    ) {
        let hudPad: CGFloat = 3
        let hudBox = CGSize(width: snap.hudRect.width + hudPad * 2, height: snap.hudRect.height + hudPad * 2)
        let helpHovered = world.hoveredHideHudHelp
        let helpPressed = world.pressedHideHudHelp && helpHovered
        let hudKey = MetalEngine.UIAtlasKey.hideHud(
            text: snap.hudText,
            helpHovered: helpHovered,
            helpPressed: helpPressed,
            width: Int(snap.hudRect.width),
            scale: scaleKey
        )
        if let entry = atlas.uiLookup(hudKey, hudBox, scale, { ctx in
            HideAndSeekArtwork.drawHudPill(
                ctx: ctx,
                boxOrigin: CGPoint(x: hudPad, y: hudPad),
                hudRect: snap.hudRect,
                helpRect: snap.hudHelpRect,
                hudText: snap.hudText,
                helpHovered: helpHovered,
                helpPressed: helpPressed
            )
        }) {
            let dest = CGRect(
                x: snap.hudRect.minX - screenOrigin.x - hudPad,
                y: snap.hudRect.minY - screenOrigin.y - hudPad,
                width: entry.logicalSize.width,
                height: entry.logicalSize.height
            )
            uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
        }

        if let card = snap.summaryCardRect, let playRect = snap.playAgainRect, let exitRect = snap.exitRect {
            let hoverCode = world.hoveredHideSummaryAction == .playAgain ? 1 : (world.hoveredHideSummaryAction == .exit ? 2 : 0)
            let pressCode = world.pressedHideSummaryAction == .playAgain ? 1 : (world.pressedHideSummaryAction == .exit ? 2 : 0)
            let badgeLine = snap.summaryBadgeLine ?? ""
            let cardPad: CGFloat = 4
            let cardBox = CGSize(width: card.width + cardPad * 2, height: card.height + cardPad * 2)
            let key = MetalEngine.UIAtlasKey.hideSummaryCard(
                title: snap.summaryTitle,
                detail: snap.summaryDetail,
                badge: badgeLine,
                lang: L10n.current.rawValue,
                hovered: hoverCode,
                pressed: pressCode,
                width: Int(card.width),
                scale: scaleKey
            )
            if let entry = atlas.uiLookup(key, cardBox, scale, { ctx in
                SpriteLayerOverlayView.drawHideSummaryCard(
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
            }) {
                let dest = CGRect(
                    x: card.minX - screenOrigin.x - cardPad,
                    y: card.minY - screenOrigin.y - cardPad,
                    width: entry.logicalSize.width,
                    height: entry.logicalSize.height
                )
                uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
            }
        }
    }

    // MARK: - Pet Pinball Rendering

    private mutating func appendPinballTrails(
        _ snap: PetPinballRenderSnapshot,
        screenOrigin: CGPoint,
        atlas: DesktopAtlasProvider
    ) {
        for ghost in snap.trails {
            let s = ghost.petSnapshot
            let override: (Character) -> NSColor? = { $0 == "_" ? s.cursorColor : nil }
            let pinballOutline = s.pinballOutlineColor
            guard let entry = atlas.spriteLookup(
                s.atlasKey,
                { s.makeRows() },
                { s.sprite.palette },
                pinballOutline != nil,
                { pinballOutline ?? .white },
                pinballOutline != nil,
                0,
                override
            ) else { continue }
            let w = entry.logicalSize.width * s.px * ghost.scaleX
            let h = entry.logicalSize.height * s.px * ghost.scaleY
            let dest = CGRect(
                x: ghost.center.x - w / 2 - screenOrigin.x,
                y: ghost.center.y - h / 2 - screenOrigin.y,
                width: w,
                height: h
            )
            let tintVec: SIMD4<Float>
            switch ghost.tint {
            case .gold: tintVec = SIMD4<Float>(1.0, 0.85, 0.35, ghost.opacity)
            case .coral: tintVec = SIMD4<Float>(1.0, 0.52, 0.58, ghost.opacity)
            case .cyan: tintVec = SIMD4<Float>(0.65, 0.90, 1.0, ghost.opacity)
            case .none: tintVec = SIMD4<Float>(1, 1, 1, ghost.opacity)
            }
            spriteBatch.appendTexturedQuad(
                destRect: dest,
                uvRect: entry.uvRect,
                tint: tintVec
            )
        }
    }

    private mutating func appendPinballElements(
        _ snap: PetPinballRenderSnapshot,
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        scaleKey: Int,
        atlas: DesktopAtlasProvider
    ) {
        for flash in snap.edgeFlashes {
            let alpha = Float(min(1, max(0, flash.life / max(0.01, flash.maxLife))))
            let color = flash.isCornerCrit
                ? SIMD4<Float>(0.992, 0.878, 0.278, alpha)
                : SIMD4<Float>(0.369, 0.918, 0.831, alpha)
            let minX = min(flash.start.x, flash.end.x) - 2
            let minY = min(flash.start.y, flash.end.y) - 2
            let w = max(4, abs(flash.end.x - flash.start.x) + 4)
            let h = max(4, abs(flash.end.y - flash.start.y) + 4)
            spriteBatch.appendSolidRect(
                destRect: CGRect(x: minX - screenOrigin.x, y: minY - screenOrigin.y, width: w, height: h),
                color: color
            )
        }

        for line in snap.speedLines {
            let alpha = Float(min(1, max(0, line.life / max(0.01, line.maxLife))))
            let color = line.isGold
                ? SIMD4<Float>(0.992, 0.878, 0.278, alpha)
                : SIMD4<Float>(0.984, 0.443, 0.522, alpha)
            let steps = 5
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(max(1, steps - 1))
                let lx = (line.start.x + (line.end.x - line.start.x) * t).rounded() - screenOrigin.x
                let ly = (line.start.y + (line.end.y - line.start.y) * t).rounded() - screenOrigin.y
                spriteBatch.appendSolidRect(
                    destRect: CGRect(x: lx - 1, y: ly - 1, width: 3, height: 3),
                    color: color
                )
            }
        }

        for bumper in snap.bumpers {
            let flashing = bumper.hitTimer > 0
            if let entry = atlas.spriteLookup(
                .pinballBumper(bumper.kind, flashing: flashing),
                { PetPinballArtwork.bumperRows(for: bumper.kind) },
                { PetPinballArtwork.bumperPalette(for: bumper.kind, flashing: flashing) },
                true,
                { flashing ? hex("FEF08A") : .white },
                true,
                0,
                nil
            ) {
                let anim = bumper.animationMetrics()
                let w = entry.logicalSize.width * PetPinballArtwork.bumperPixel * anim.scaleX
                let h = entry.logicalSize.height * PetPinballArtwork.bumperPixel * anim.scaleY
                let dest = CGRect(
                    x: bumper.center.x - w / 2 - screenOrigin.x,
                    y: bumper.center.y - h / 2 - screenOrigin.y,
                    width: w,
                    height: h
                )
                spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect, tint: SIMD4<Float>(1, 1, 1, anim.opacity))
            }
        }

        for ring in snap.rings {
            let progress = CGFloat(min(1, max(0, 1 - ring.life / max(0.01, ring.maxLife))))
            let alpha = Float(min(1, max(0, ring.life / max(0.01, ring.maxLife))))
            let radius = ring.startRadius + (ring.endRadius - ring.startRadius) * progress
            let color: SIMD4<Float> = {
                switch ring.kind {
                case .star: return SIMD4<Float>(0.992, 0.878, 0.278, alpha)
                case .mushroom: return SIMD4<Float>(0.984, 0.443, 0.522, alpha)
                case .cloud: return SIMD4<Float>(0.729, 0.902, 0.992, alpha)
                }
            }()
            let sz: CGFloat = ring.kind == .cloud ? 4.5 : 3.5
            for idx in 0..<12 {
                let angle = CGFloat(idx) * (2 * .pi / 12) + progress * 0.4
                let rx = ring.center.x + cos(angle) * radius - sz / 2 - screenOrigin.x
                let ry = ring.center.y + sin(angle) * radius - sz / 2 - screenOrigin.y
                spriteBatch.appendSolidRect(destRect: CGRect(x: rx, y: ry, width: sz, height: sz), color: color)
            }
        }

        for target in snap.dangerTargets {
            let halfW = max(10, 26 - target.progress * 14)
            let pulse = Float(0.65 + 0.35 * abs(sin(world.t * 16)))
            let red = SIMD4<Float>(0.984, 0.443, 0.522, pulse)
            let bright = SIMD4<Float>(0.996, 0.804, 0.827, pulse)
            let lx = (target.x - halfW).rounded() - screenOrigin.x
            let rx = (target.x + halfW - 3).rounded() - screenOrigin.x
            let fy = target.floorY - screenOrigin.y
            spriteBatch.appendSolidRect(destRect: CGRect(x: lx, y: fy, width: (halfW * 2).rounded(), height: 3), color: red)
            spriteBatch.appendSolidRect(destRect: CGRect(x: lx, y: fy, width: 3, height: 8), color: red)
            spriteBatch.appendSolidRect(destRect: CGRect(x: rx, y: fy, width: 3, height: 8), color: red)
            spriteBatch.appendSolidRect(destRect: CGRect(x: (target.x - 3).rounded() - screenOrigin.x, y: fy + 1, width: 6, height: 3), color: bright)
        }

        if !snap.paddleRect.isEmpty {
            let compBucket = Int((snap.paddleCompression * 8).rounded())
            let glowFlag = snap.paddleClutchGlow > 0.05
            let pad: CGFloat = 4
            let boxSize = CGSize(width: snap.paddleRect.width + pad * 2, height: snap.paddleRect.height + pad * 2)
            let key = MetalEngine.UIAtlasKey.pinballPaddle(
                width: Int(snap.paddleRect.width.rounded()),
                compressionBucket: compBucket,
                clutchGlow: glowFlag,
                scale: scaleKey
            )
            if let entry = atlas.uiLookup(key, boxSize, scale, { ctx in
                let localRect = CGRect(x: pad, y: pad, width: snap.paddleRect.width, height: snap.paddleRect.height)
                PetPinballArtwork.drawPaddle(in: localRect, compression: CGFloat(compBucket) / 8.0, clutchGlow: glowFlag ? 1 : 0, ctx: ctx)
            }) {
                let dest = CGRect(
                    x: snap.paddleRect.minX - screenOrigin.x - pad,
                    y: snap.paddleRect.minY - screenOrigin.y - pad,
                    width: entry.logicalSize.width,
                    height: entry.logicalSize.height
                )
                uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
            }
        }

        for spark in snap.sparks {
            let alpha = Float(min(1, max(0, spark.life / max(0.01, spark.maxLife))))
            let color: SIMD4<Float>
            let sz: CGFloat
            switch spark.style {
            case .gold: color = SIMD4<Float>(0.992, 0.878, 0.278, alpha); sz = 4
            case .cyan: color = SIMD4<Float>(0.369, 0.918, 0.831, alpha); sz = 3
            case .coral: color = SIMD4<Float>(0.984, 0.443, 0.522, alpha); sz = 4
            case .cloud: color = SIMD4<Float>(0.878, 0.949, 0.996, alpha); sz = 5
            }
            spriteBatch.appendSolidRect(
                destRect: CGRect(x: spark.x - sz / 2 - screenOrigin.x, y: spark.y - sz / 2 - screenOrigin.y, width: sz, height: sz),
                color: color
            )
        }

        if let tele = snap.telegraph,
           let entry = atlas.spriteLookup(
               .pinballTelegraphArrow,
               { PetPinballArtwork.telegraphArrowRows },
               { PetPinballArtwork.telegraphArrowPalette },
               true,
               { .white },
               true,
               0,
               nil
           ) {
            let pulse = Float(0.55 + 0.45 * abs(sin(world.t * 10)))
            let bob = CGFloat(sin(world.t * 12) * 3)
            let px: CGFloat = 2.0
            let w = entry.logicalSize.width * px
            let h = entry.logicalSize.height * px
            let dest = CGRect(
                x: tele.origin.x - w / 2 - screenOrigin.x,
                y: tele.origin.y + 26 + bob - screenOrigin.y,
                width: w,
                height: h
            )
            spriteBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect, tint: SIMD4<Float>(1, 1, 1, pulse))
        }
    }

    private mutating func appendPinballUI(
        _ snap: PetPinballRenderSnapshot,
        world: PetWorld,
        screenOrigin: CGPoint,
        scale: CGFloat,
        scaleKey: Int,
        atlas: DesktopAtlasProvider
    ) {
        let hudPad: CGFloat = 3
        let hudBox = CGSize(width: snap.hudRect.width + hudPad * 2, height: snap.hudRect.height + hudPad * 2)
        let hudHovered = world.hoveredPinballHudExit
        let hudPressed = world.pressedPinballHudExit && hudHovered
        let helpHovered = world.hoveredPinballHudHelp
        let helpPressed = world.pressedPinballHudHelp && helpHovered
        let hudKey = MetalEngine.UIAtlasKey.pinballHud(
            text: snap.hudText,
            exitLabel: snap.hudExitLabel,
            hovered: hudHovered,
            pressed: hudPressed,
            helpHovered: helpHovered,
            helpPressed: helpPressed,
            width: Int(snap.hudRect.width),
            scale: scaleKey
        )
        if let entry = atlas.uiLookup(hudKey, hudBox, scale, { ctx in
            PetPinballArtwork.drawHudPill(
                ctx: ctx,
                boxOrigin: CGPoint(x: hudPad, y: hudPad),
                hudRect: snap.hudRect,
                helpRect: snap.hudHelpRect,
                exitRect: snap.hudExitRect,
                hudText: snap.hudText,
                exitLabel: snap.hudExitLabel,
                helpHovered: helpHovered,
                helpPressed: helpPressed,
                exitHovered: hudHovered,
                exitPressed: hudPressed
            )
        }) {
            let dest = CGRect(
                x: snap.hudRect.minX - screenOrigin.x - hudPad,
                y: snap.hudRect.minY - screenOrigin.y - hudPad,
                width: entry.logicalSize.width,
                height: entry.logicalSize.height
            )
            uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
        }

        if let card = snap.summaryCardRect, let playRect = snap.playAgainRect, let exitRect = snap.exitRect {
            let hoverCode = world.hoveredPinballSummaryAction == .playAgain ? 1 : (world.hoveredPinballSummaryAction == .exit ? 2 : (world.hoveredPinballSummaryAction == .switchMode ? 3 : 0))
            let pressCode = world.pressedPinballSummaryAction == .playAgain ? 1 : (world.pressedPinballSummaryAction == .exit ? 2 : (world.pressedPinballSummaryAction == .switchMode ? 3 : 0))
            let cardPad: CGFloat = 4
            let cardBox = CGSize(width: card.width + cardPad * 2, height: card.height + cardPad * 2)
            let key = MetalEngine.UIAtlasKey.pinballSummaryCard(
                title: snap.summaryTitle,
                detail: snap.summaryDetail,
                highlight: snap.summaryHighlightLine,
                switchLabel: snap.switchModeLabel,
                lang: L10n.current.rawValue,
                hovered: hoverCode,
                pressed: pressCode,
                width: Int(card.width),
                scale: scaleKey
            )
            if let entry = atlas.uiLookup(key, cardBox, scale, { ctx in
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
            }) {
                let dest = CGRect(
                    x: card.minX - screenOrigin.x - cardPad,
                    y: card.minY - screenOrigin.y - cardPad,
                    width: entry.logicalSize.width,
                    height: entry.logicalSize.height
                )
                uiBatch.appendTexturedQuad(destRect: dest, uvRect: entry.uvRect)
            }
        }
    }
}

struct DesktopTileCoord: Hashable {
    let col: Int
    let row: Int
}

/// Pure-Swift spatial tile binner for sparse `256×256` desktop `CAMetalLayer` tiles.
struct DesktopTileBinner {
    static let tileSize: CGFloat = 256
    private static let fnvOffsetBasis: UInt64 = 14_695_981_039_346_656_037
    private static let fnvPrime: UInt64 = 1_099_511_628_211

    struct TileContent {
        let frame: CGRect
        var sprites: [SpriteInstance] = []
        var uis: [SpriteInstance] = []
        var signature: UInt64 = fnvOffsetBasis
    }

    private(set) var tiles: [DesktopTileCoord: TileContent] = [:]

    mutating func bin(
        sprites: [SpriteInstance],
        uis: [SpriteInstance],
        viewportSize: CGSize
    ) -> [DesktopTileCoord: TileContent] {
        tiles.removeAll(keepingCapacity: true)
        guard viewportSize.width > 0, viewportSize.height > 0 else { return tiles }
        let viewportRect = CGRect(origin: .zero, size: viewportSize)

        for inst in sprites {
            appendInstance(inst, isUI: false, viewportRect: viewportRect, viewportSize: viewportSize)
        }
        for inst in uis {
            appendInstance(inst, isUI: true, viewportRect: viewportRect, viewportSize: viewportSize)
        }

        for coord in tiles.keys {
            if var tile = tiles[coord] {
                tile.signature = (tile.signature ^ UInt64(tile.sprites.count)) &* Self.fnvPrime
                tile.signature = (tile.signature ^ UInt64(tile.uis.count)) &* Self.fnvPrime
                tiles[coord] = tile
            }
        }
        return tiles
    }

    private mutating func appendInstance(
        _ inst: SpriteInstance,
        isUI: Bool,
        viewportRect: CGRect,
        viewportSize: CGSize
    ) {
        let rect = CGRect(
            x: CGFloat(inst.destRect.x),
            y: CGFloat(inst.destRect.y),
            width: CGFloat(inst.destRect.z),
            height: CGFloat(inst.destRect.w)
        )
        let clipped = rect.intersection(viewportRect)
        guard !clipped.isEmpty else { return }

        let ts = Self.tileSize
        let minCol = max(0, Int(floor(clipped.minX / ts)))
        let maxCol = max(minCol, Int(ceil(clipped.maxX / ts)) - 1)
        let minRow = max(0, Int(floor(clipped.minY / ts)))
        let maxRow = max(minRow, Int(ceil(clipped.maxY / ts)) - 1)

        for row in minRow...maxRow {
            let ty = CGFloat(row) * ts
            let th = min(ts, viewportSize.height - ty)
            guard th > 0 else { continue }
            for col in minCol...maxCol {
                let tx = CGFloat(col) * ts
                let tw = min(ts, viewportSize.width - tx)
                guard tw > 0 else { continue }

                let coord = DesktopTileCoord(col: col, row: row)
                var local = inst
                local.destRect.x -= Float(tx)
                local.destRect.y -= Float(ty)

                var entry = tiles[coord] ?? TileContent(frame: CGRect(x: tx, y: ty, width: tw, height: th))
                if isUI {
                    entry.uis.append(local)
                } else {
                    entry.sprites.append(local)
                }
                entry.signature = Self.mix(entry.signature, instance: local)
                tiles[coord] = entry
            }
        }
    }

    @inline(__always)
    private static func mix(_ h: UInt64, instance: SpriteInstance) -> UInt64 {
        var sig = h
        sig = mix4(sig, instance.destRect)
        sig = mix4(sig, instance.uvRect)
        sig = mix4(sig, instance.tint)
        sig = mix4(sig, instance.flags)
        return sig
    }

    @inline(__always)
    private static func mix4(_ h: UInt64, _ v: SIMD4<Float>) -> UInt64 {
        var sig = h
        sig = (sig ^ UInt64(v.x.bitPattern)) &* fnvPrime
        sig = (sig ^ UInt64(v.y.bitPattern)) &* fnvPrime
        sig = (sig ^ UInt64(v.z.bitPattern)) &* fnvPrime
        sig = (sig ^ UInt64(v.w.bitPattern)) &* fnvPrime
        return sig
    }
}

/// GPU-accelerated transparent desktop overlay using sparse `256×256` `CAMetalLayer` tiles.
final class MetalOverlayView: NSView, DesktopOverlayPresenting {
    var overlayView: NSView { self }

    private final class TileSlot {
        let layer: CAMetalLayer
        var lastSignature: UInt64 = 0
        var lastDrawableSize: CGSize = .zero
        var hasPresented = false

        init(device: MTLDevice) {
            let ml = CAMetalLayer()
            ml.device = device
            ml.pixelFormat = .bgra8Unorm
            ml.isOpaque = false
            ml.backgroundColor = NSColor.clear.cgColor
            ml.framebufferOnly = true
            ml.maximumDrawableCount = 2
            ml.presentsWithTransaction = false
            self.layer = ml
        }
    }

    private let world: PetWorld
    private let screenOrigin: CGPoint
    private let engine: MetalEngine
    private let atlasProvider: DesktopAtlasProvider
    private var batcher = DesktopSceneBatcher()
    private var binner = DesktopTileBinner()
    private var activeTiles: [DesktopTileCoord: TileSlot] = [:]
    private var localPassScratch: [MetalTileRenderPass] = []

    init(frame: NSRect, world: PetWorld, screenOrigin: CGPoint, engine: MetalEngine) {
        self.world = world
        self.screenOrigin = screenOrigin
        self.engine = engine
        self.atlasProvider = .live(engine: engine)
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
        localPassScratch.removeAll(keepingCapacity: true)
        collectTilePasses(into: &localPassScratch)
        if !localPassScratch.isEmpty {
            engine.renderTilePasses(localPassScratch)
        }
    }

    func collectTilePasses(into passes: inout [MetalTileRenderPass]) {
        guard bounds.width > 0, bounds.height > 0, let rootLayer = layer else { return }
        let scale = window?.backingScaleFactor ?? 2
        _ = batcher.buildFrame(
            world: world,
            screenOrigin: screenOrigin,
            viewportSize: bounds.size,
            backingScale: scale,
            atlas: atlasProvider
        )
        let binned = binner.bin(
            sprites: batcher.spriteBatch.instances,
            uis: batcher.uiBatch.instances,
            viewportSize: bounds.size
        )

        var beganTransaction = false
        func ensureTransaction() {
            if !beganTransaction {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                beganTransaction = true
            }
        }
        defer {
            if beganTransaction {
                CATransaction.commit()
            }
        }

        for coord in activeTiles.keys where binned[coord] == nil {
            ensureTransaction()
            activeTiles.removeValue(forKey: coord)?.layer.removeFromSuperlayer()
        }

        for (coord, content) in binned {
            let slot: TileSlot
            if let existing = activeTiles[coord] {
                slot = existing
            } else {
                ensureTransaction()
                let created = TileSlot(device: engine.device)
                created.layer.frame = content.frame
                rootLayer.addSublayer(created.layer)
                activeTiles[coord] = created
                slot = created
            }

            let ml = slot.layer
            if ml.frame != content.frame {
                ensureTransaction()
                ml.frame = content.frame
            }
            if ml.contentsScale != scale {
                ensureTransaction()
                ml.contentsScale = scale
            }
            let targetSize = CGSize(
                width: max(1, (content.frame.width * scale).rounded()),
                height: max(1, (content.frame.height * scale).rounded())
            )
            if ml.drawableSize != targetSize {
                ensureTransaction()
                ml.drawableSize = targetSize
                slot.hasPresented = false
            }

            if slot.hasPresented && slot.lastSignature == content.signature && ml.drawableSize == slot.lastDrawableSize {
                continue
            }

            guard let drawable = ml.nextDrawable() else { continue }
            let viewport = ViewportUniforms(
                viewportSize: SIMD2<Float>(Float(content.frame.width), Float(content.frame.height)),
                backingScale: Float(scale),
                time: Float(world.t)
            )
            passes.append(MetalTileRenderPass(
                drawable: drawable,
                spriteInstances: content.sprites,
                uiInstances: content.uis,
                viewport: viewport
            ))
            slot.lastSignature = content.signature
            slot.lastDrawableSize = ml.drawableSize
            slot.hasPresented = true
        }
    }
}
