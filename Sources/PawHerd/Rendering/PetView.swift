import AppKit

struct PixelSpriteCache<Key: Hashable> {
    struct Sprite {
        let image: CGImage
        let padding: CGFloat
        let size: CGSize

        func draw(at origin: CGPoint, magnification: CGFloat = 1, ctx: CGContext) {
            ctx.interpolationQuality = .none
            ctx.draw(image, in: CGRect(x: origin.x - padding * magnification,
                                       y: origin.y - padding * magnification,
                                       width: size.width * magnification,
                                       height: size.height * magnification))
        }
    }

    private struct Entry {
        let sprite: Sprite
        var lastUsed: UInt64
    }

    let capacity: Int
    private var entries: [Key: Entry] = [:]
    private var clock: UInt64 = 0
    private var pixel: CGFloat = 0
    private var scale: CGFloat = 0
    private var bleed: CGFloat = 0
    private var stickerOutline: Bool = false
    private var indoorShading = false

    init(capacity: Int = 512) {
        self.capacity = max(16, capacity)
    }

    var count: Int { entries.count }
    func contains(key: Key) -> Bool { entries[key] != nil }

    mutating func removeAll(keepingCapacity: Bool = true) {
        entries.removeAll(keepingCapacity: keepingCapacity)
    }

    mutating func sprite(key: Key, rows: @autoclosure () -> [String], palette: [Character: NSColor],
                         pixel: CGFloat = 1, scale: CGFloat = 1, bleed: CGFloat = 0,
                         stickerOutline: Bool = false, outlineColor: NSColor? = nil, indoorShading: Bool = false,
                         override: ((Character) -> NSColor?)? = nil) -> Sprite? {
        if pixel != self.pixel || scale != self.scale || bleed != self.bleed || indoorShading != self.indoorShading {
            entries.removeAll(keepingCapacity: true)
            self.pixel = pixel
            self.scale = scale
            self.bleed = bleed
            self.indoorShading = indoorShading
        }
        clock &+= 1
        if var cached = entries[key] {
            cached.lastUsed = clock
            entries[key] = cached
            return cached.sprite
        }
        let rows = rows()
        let columns = rows.map(\.count).max() ?? 0
        guard columns > 0 else { return nil }
        let effectiveOutline = stickerOutline || outlineColor != nil
        let effectiveOutlineColor = outlineColor ?? .white
        let rawPad = effectiveOutline ? (pixel + bleed) : bleed
        let padding = ceil(rawPad * scale) / scale
        let width = Int(ceil((CGFloat(columns) * pixel + 2 * padding) * scale))
        let height = Int(ceil((CGFloat(rows.count) * pixel + 2 * padding) * scale))
        guard let raster = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                     bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        raster.scaleBy(x: scale, y: scale)
        raster.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(rows, palette: palette, x: padding, y: padding, px: pixel,
                                   stickerOutline: effectiveOutline, outlineColor: effectiveOutlineColor, connectOutlineCorners: true,
                                   pixelBleed: bleed, indoorShading: indoorShading, ctx: raster, override: override)
        guard let image = raster.makeImage() else { return nil }
        let sprite = Sprite(image: image, padding: padding,
                            size: CGSize(width: CGFloat(width) / scale, height: CGFloat(height) / scale))
        if entries.count >= capacity {
            let evictCount = max(1, capacity / 4)
            let sorted = entries.sorted { $0.value.lastUsed < $1.value.lastUsed }
            for (evictKey, _) in sorted.prefix(evictCount) {
                entries.removeValue(forKey: evictKey)
            }
        }
        entries[key] = Entry(sprite: sprite, lastUsed: clock)
        return sprite
    }
}

// MARK: - 单块显示器的透明渲染视图（把全局世界坐标平移到当前屏幕绘制）

final class ScreenOverlayView: NSView, DesktopOverlayPresenting {
    var overlayView: NSView { self }
    private typealias TextLayout = (text: NSAttributedString, rect: CGRect)
    private static let cabinGlowSteps = 16
    private static let bubblePadding: CGFloat = 2

    private static let heartColor = hex("FF6B9A")
    private static let angerColor = hex("EF4444")
    private static let starColor = hex("FACC15")
    private static let sweatColor = hex("38BDF8")
    private static let snowballPalette: [Character: NSColor] = [
        "K": hex("326A8C"), "C": hex("7CCFFF"), "W": .white,
    ]
    private static let snowballAuraPalette: [Character: NSColor] = [
        "W": hex("F3FBFF"), "C": hex("4EC9F5"),
    ]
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

    private struct BubbleImage {
        let text: NSAttributedString
        let size: CGSize
        let image: CGImage?
    }

    private struct Tile: Hashable {
        let column: Int
        let row: Int
    }

    private enum StaticSpriteKey: Hashable {
        case particle(ParticleKind)
        case petSnowballAura(PetSpriteKey)
        case atmosphere(DesktopAtmosphereSpriteKey, isNight: Bool)
        case cabinZzz
        case cabinAlert
        case cabinAchievementAlert
        case crown(Int) // quantized pixel*100
        case badge(BadgeGene, Int) // quantized pixel*100
        case radialButton(PetRadialAction, Bool, Bool)
        case laserPen(Bool, Bool)
        case laserDot
        case laserBeam
        case hideBorderSegment(BorderSurface, HidePatchStyle, Int, Int, Int, Bool, Bool, Bool)
        case pinballBumper(PinballBumperKind, Bool)
        case pinballTelegraphArrow
    }

    private struct PetDrawing: Equatable {
        let spriteKey: PetSpriteKey
        let origin: CGPoint
        let scale: CGSize
        let pixel: CGFloat
        let crownOrigin: CGPoint?
        let badge: PixelGeneSynthesizer.FloatingBadgeLayout?
        let snowballHitFlashOpacity: CGFloat
        let visibleClipRect: CGRect?
    }

    private enum Artwork: Equatable {
        case pet(PetDrawing)
        case particle(ParticleKind, CGPoint, CGFloat)
        case atmosphere(DesktopAtmosphereSpriteKey, CGPoint, CGFloat, Float, Bool)
        case cabin(CGPoint, Int, CGPoint?, Bool, CGPoint?, CabinScene)
        case tag(String)
        case bubble(String)
        case laser
        case hideSeek
        case petPinball
        case exitToy
        case menu
    }

    private struct DrawItem {
        let bounds: CGRect
        let artwork: Artwork
        let draw: (CGContext) -> Void
    }

    private final class DrawingTile: NSView {
        weak var scene: ScreenOverlayView?
        private var items: [DrawItem] = []

        func updateItems(_ items: [DrawItem]) {
            // Compare ordered visual content, including items that have moved away or disappeared.
            guard !self.items.elementsEqual(items, by: {
                $0.bounds == $1.bounds && $0.artwork == $1.artwork && $1.artwork != .menu
            }) else { return }
            self.items = items
            needsDisplay = true
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func draw(_ dirtyRect: NSRect) {
            guard let scene else { return }
            let origin = CGPoint(x: scene.screenOrigin.x + frame.minX, y: scene.screenOrigin.y + frame.minY)
            scene.drawItems(items, at: origin)
        }
    }

    let world: PetWorld
    let screenOrigin: CGPoint
    private let usesTiles: Bool
    private var spriteCache = PixelSpriteCache<PetSpriteKey>(capacity: 512)
    private var staticSprites: [StaticSpriteKey: PixelSpriteCache<StaticSpriteKey>.Sprite] = [:]
    private var staticSpritesScale: CGFloat = 0
    private var cachedCabinFrames: [Int: CGImage] = [:]
    private var cabinBackingScale: CGFloat = 0
    private var drawingTiles: [Tile: DrawingTile] = [:]
    private var bubbleCache: [String: BubbleImage] = [:]
    private var bubbleBackingScale: CGFloat = 0
    private var activeScratch: [Pet] = []
    private var atmosphereScratch: [DesktopAtmosphereParticle] = []

    init(frame: NSRect, world: PetWorld, screenOrigin: CGPoint, usesTiles: Bool = false) {
        self.world = world
        self.screenOrigin = screenOrigin
        self.usesTiles = usesTiles
        super.init(frame: frame)
        if usesTiles { wantsLayer = true }
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { false }
    // The desktop root handles input; only its occupied tiles have drawing contents.
    override var wantsUpdateLayer: Bool { usesTiles }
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
        // Only occupied tiles have a backing surface. Removing a tile also clears its old artwork.
        let tileSize: CGFloat = 256
        var occupied: [Tile: [DrawItem]] = [:]
        for item in prepareItems() {
            let local = item.bounds.offsetBy(dx: -screenOrigin.x, dy: -screenOrigin.y).intersection(bounds)
            guard !local.isEmpty else { continue }
            let firstColumn = Int(floor(local.minX / tileSize))
            let lastColumn = Int(ceil(local.maxX / tileSize)) - 1
            let firstRow = Int(floor(local.minY / tileSize))
            let lastRow = Int(ceil(local.maxY / tileSize)) - 1
            for row in firstRow...lastRow {
                for column in firstColumn...lastColumn {
                    occupied[Tile(column: column, row: row), default: []].append(item)
                }
            }
        }
        for tile in drawingTiles.keys.filter({ occupied[$0] == nil }) {
            drawingTiles.removeValue(forKey: tile)?.removeFromSuperview()
        }
        for (tile, items) in occupied {
            if let view = drawingTiles[tile] {
                view.updateItems(items)
                continue
            }
            let frame = CGRect(x: CGFloat(tile.column) * tileSize, y: CGFloat(tile.row) * tileSize,
                               width: tileSize, height: tileSize).intersection(bounds)
            let view = DrawingTile(frame: frame)
            view.scene = self
            view.wantsLayer = true
            addSubview(view)
            drawingTiles[tile] = view
            view.updateItems(items)
        }
    }

    private func petDrawingBounds(_ pet: Pet) -> CGRect {
        // Allow for the sticker outline, tickle shake, stretch, level crown and floating badge.
        var r = pet.rect.insetBy(dx: -12, dy: -max(10, pet.h * 0.14 + 10))
        if world.isPetPinballActive && pet.pinball.sessionID == world.pinballSessionID && pet.pinball.phase == .airborne {
            r = pet.rect.insetBy(dx: -24, dy: -24)
        }
        if pet.weather.play != nil || WeatherFrame.snowball(pet.weather) != nil || WeatherFrame.laser(pet.laser) != nil {
            let margin = CGFloat(pet.variant.weatherInset + pet.variant.height / 4) * pet.px
            r = r.insetBy(dx: -margin, dy: 0)
        }
        if pet.surface == .ceiling {
            r = CGRect(x: r.minX, y: r.minY, width: r.width,
                       height: r.height + CGFloat(pet.variant.ceilingGripRow) * pet.px)
        }
        if let badge = pet.def.gene?.badge, badge != .none {
            let extraRight = 16 * pet.px
            let extraTop = 10 * pet.px
            r = CGRect(x: r.minX, y: r.minY, width: r.width + extraRight, height: r.height + extraTop)
        }
        return r
    }

    private var cabinDrawingBounds: CGRect {
        CGRect(origin: world.nestPos, size: CGSize(width: world.nestW, height: world.nestH))
            .insetBy(dx: -CabinScene.margin - 3, dy: -12)
    }

    override func draw(_ dirtyRect: NSRect) {
        let items = prepareItems().filter {
            needsToDraw($0.bounds.offsetBy(dx: -screenOrigin.x, dy: -screenOrigin.y))
        }
        drawItems(items, at: screenOrigin)
    }

    private func prepareItems() -> [DrawItem] {
        world.fillSortedActivePets(into: &activeScratch)
        let active = activeScratch
        let screen = CGRect(origin: screenOrigin, size: bounds.size)
        var items: [DrawItem] = []
        items.reserveCapacity(active.count * 2 + 40)
        let atmosphere = DesktopAtmosphereRenderSnapshot(world: world, screen: screen)
        if atmosphere.shouldRender {
            atmosphere.fillParticles(into: &atmosphereScratch)
            let scale = window?.backingScaleFactor ?? 2
            for p in atmosphereScratch {
                let sz = DesktopAtmosphere.spriteSize(for: p.spriteKey, px: p.px)
                let bounds = CGRect(origin: p.origin, size: sz)
                if screen.intersects(bounds) {
                    items.append(atmosphereItem(p, bounds: bounds, scale: scale))
                }
            }
        }
        if screen.intersects(cabinDrawingBounds) { items.append(nestItem()) }
        if let text = nestTag {
            let layout = tagLayout(text)
            items.append(DrawItem(bounds: layout.rect.insetBy(dx: -2, dy: -2), artwork: .tag(text)) { [weak self] ctx in
                guard let self else { return }
                ctx.setShouldAntialias(true)
                self.drawSimpleTag(layout)
            })
        }
        let pinballSnap = PetPinballRenderSnapshot(world: world, screen: screen, scale: window?.backingScaleFactor ?? 2)
        if let pinballSnap, !pinballSnap.trails.isEmpty {
            items.append(DrawItem(bounds: screen, artwork: .petPinball) { [weak self] ctx in
                self?.drawPinballTrails(pinballSnap, ctx: ctx)
            })
        }
        for pet in active {
            if world.isHideAndSeekActive && pet.hideSeek.sessionID == world.hideSeekSessionID && pet.hideSeek.isConcealed {
                continue
            }
            if world.isPetPinballActive && pet.pinball.sessionID == world.pinballSessionID && pet.pinball.phase == .waiting {
                continue
            }
            let region = petDrawingBounds(pet).integral
            if screen.intersects(region) { items.append(petItem(for: pet, bounds: region)) }
        }
        for pet in active {
            for particle in pet.particles {
                items.append(particleItem(particle))
            }
        }
        if let laser = DesktopLaserRenderSnapshot(world: world, screen: screen) {
            items.append(DrawItem(bounds: screen, artwork: .laser) { [weak self] ctx in
                self?.drawLaser(laser, ctx: ctx)
            })
        }
        if let hideSnap = HideAndSeekRenderSnapshot(world: world, screen: screen) {
            items.append(DrawItem(bounds: screen, artwork: .hideSeek) { [weak self] ctx in
                self?.drawHideCovers(hideSnap, ctx: ctx)
            })
        }
        if let pinballSnap {
            items.append(DrawItem(bounds: screen, artwork: .petPinball) { [weak self] ctx in
                self?.drawPinballElements(pinballSnap, ctx: ctx)
            })
        }
        for pet in active where world.radialMenuPet !== pet {
            if world.isHideAndSeekActive && pet.hideSeek.sessionID == world.hideSeekSessionID && pet.hideSeek.isConcealed {
                continue
            }
            if world.isPetPinballActive && pet.pinball.sessionID == world.pinballSessionID && pet.pinball.phase == .waiting {
                continue
            }
            if let text = pet.bubble { items.append(bubbleItem(text, over: pet)) }
        }
        if world.radialMenuOpen, world.radialProgress > 0.02 {
            let menuPet = world.radialMenuPet
            items.append(DrawItem(bounds: radialMenuBounds(for: menuPet), artwork: .menu) { [weak self] ctx in
                guard let self else { return }
                self.drawRadialMenu(for: menuPet, ctx: ctx)
            })
        }
        if let hideSnap = HideAndSeekRenderSnapshot(world: world, screen: screen) {
            items.append(DrawItem(bounds: screen, artwork: .hideSeek) { [weak self] ctx in
                self?.drawHideUI(hideSnap, ctx: ctx)
            })
        }
        if let pinballSnap {
            items.append(DrawItem(bounds: screen, artwork: .petPinball) { [weak self] ctx in
                self?.drawPinballUI(pinballSnap, ctx: ctx)
            })
        }
        if let exitBtn = world.activeToyExitButton(),
           screen.intersects(exitBtn.rect.insetBy(dx: -48, dy: -48)) {
            let bounds = exitBtn.rect.union(radialTooltipLayout(exitBtn.title, for: exitBtn, in: screen).rect)
                .insetBy(dx: -8, dy: -8)
            items.append(DrawItem(bounds: bounds, artwork: .exitToy) { [weak self] ctx in
                self?.drawActiveToyExitButton(exitBtn, in: screen, ctx: ctx)
            })
        }
        return items
    }

    private func drawItems(_ items: [DrawItem], at origin: CGPoint) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        ctx.translateBy(x: -origin.x, y: -origin.y)
        for item in items { item.draw(ctx) }
        ctx.restoreGState()
    }

    // MARK: - 像素网格绘制

    private static let indoorShade = hex("48243A")
    private static let indoorHighlight = hex("FFDA9A")

    static func drawGrid(_ rows: [String], palette: [Character: NSColor], x: CGFloat, y: CGFloat, px: CGFloat,
                         stickerOutline: Bool = false, outlineColor: NSColor = .white, connectOutlineCorners: Bool = false,
                         pixelBleed: CGFloat = 0.25, indoorShading: Bool = false, ctx: CGContext,
                         override: ((Character) -> NSColor?)? = nil) {
        let W = rows.map { $0.count }.max() ?? 0
        let H = rows.count
        func pixelRect(ri: Int, col: Int) -> CGRect {
            CGRect(x: x + CGFloat(col) * px, y: y + CGFloat(H - 1 - ri) * px,
                   width: px, height: px)
        }
        if stickerOutline {
            let pixels = rows.map { Array($0) + Array(repeating: Character("."), count: W - $0.count) }
            func filled(_ row: Int, _ column: Int) -> Bool {
                row >= 0 && row < H && column >= 0 && column < W && pixels[row][column] != "."
            }
            ctx.setFillColor(outlineColor.cgColor)
            for row in -1...H {
                for column in -1...W where !filled(row, column) {
                    let beside = filled(row - 1, column) || filled(row + 1, column)
                        || filled(row, column - 1) || filled(row, column + 1)
                    let atCorner = connectOutlineCorners && (filled(row - 1, column - 1) || filled(row - 1, column + 1)
                        || filled(row + 1, column - 1) || filled(row + 1, column + 1))
                    guard beside || atCorner else { continue }
                    ctx.fill(pixelRect(ri: row, col: column).insetBy(dx: -pixelBleed, dy: -pixelBleed))
                }
            }
        }
        for (ri, row) in rows.enumerated() {
            var span: ClosedRange<Int>?
            if indoorShading, let start = row.firstIndex(where: { $0 != "." }),
               let end = row.lastIndex(where: { $0 != "." }) {
                span = row.distance(from: row.startIndex, to: start)...row.distance(from: row.startIndex, to: end)
            }
            for (ci, ch) in row.enumerated() where ch != "." {
                guard var color = override?(ch) ?? palette[ch] else { continue }
                if let span, ci > span.lowerBound, ci < span.upperBound {
                    // Discrete bands follow the silhouette, preserving the outermost ink pixels.
                    let band = (ci - span.lowerBound) * 10 / span.count + ri * 5 / H
                    if band >= 10 {
                        color = color.blended(withFraction: 0.22, of: indoorShade) ?? color
                    } else if band >= 8 {
                        color = color.blended(withFraction: 0.11, of: indoorShade) ?? color
                    } else if band < 3 {
                        color = color.blended(withFraction: 0.16, of: indoorHighlight) ?? color
                    }
                }
                ctx.setFillColor(color.cgColor)
                ctx.fill(pixelRect(ri: ri, col: ci).insetBy(dx: -pixelBleed, dy: -pixelBleed))
            }
        }
    }

    private func petItem(for p: Pet, bounds: CGRect) -> DrawItem {
        let backingScale = window?.backingScaleFactor ?? 2
        let snapshot = PetRenderSnapshot(pet: p, world: world, scale: backingScale, quantizeSleepBreath: false)
        let drawing = PetDrawing(
            spriteKey: snapshot.spriteKey,
            origin: snapshot.drawOrigin,
            scale: CGSize(width: snapshot.scaleX, height: snapshot.scaleY),
            pixel: snapshot.px,
            crownOrigin: snapshot.crownOrigin,
            badge: snapshot.badgeLayout,
            snowballHitFlashOpacity: snapshot.snowballHitFlashOpacity,
            visibleClipRect: snapshot.visibleClipRect
        )
        let cursorColor = snapshot.cursorColor
        let palette = snapshot.sprite.palette
        return DrawItem(bounds: bounds, artwork: .pet(drawing)) { [weak self] ctx in
            guard let self else { return }
            ctx.saveGState()
            if let clip = drawing.visibleClipRect {
                ctx.clip(to: clip)
            }
            ctx.setShouldAntialias(false)
            if drawing.snowballHitFlashOpacity > 0 {
                let auraRows = snapshot.makeSnowballHitAuraRows()
                if let aura = self.staticSprite(
                    key: .petSnowballAura(snapshot.spriteKey),
                    rows: auraRows,
                    palette: Self.snowballAuraPalette,
                    px: drawing.pixel,
                    stickerOutline: false,
                    bleed: 0,
                    scale: backingScale
                ) {
                    ctx.saveGState()
                    ctx.setAlpha(drawing.snowballHitFlashOpacity)
                    ctx.translateBy(
                        x: drawing.origin.x - 2 * drawing.pixel * drawing.scale.width,
                        y: drawing.origin.y - 2 * drawing.pixel * drawing.scale.height
                    )
                    ctx.scaleBy(x: drawing.scale.width, y: drawing.scale.height)
                    aura.draw(at: .zero, ctx: ctx)
                    ctx.restoreGState()
                }
            }
            ctx.saveGState()
            ctx.translateBy(x: drawing.origin.x, y: drawing.origin.y)
            ctx.scaleBy(x: drawing.scale.width, y: drawing.scale.height)
            let colorOverride: (Character) -> NSColor? = { $0 == "_" ? cursorColor : nil }
            let pinballOutline = snapshot.pinballOutlineColor
            if let sprite = self.spriteCache.sprite(key: drawing.spriteKey, rows: snapshot.makeRows(), palette: palette,
                                                    outlineColor: pinballOutline, override: colorOverride) {
                sprite.draw(at: .zero, magnification: drawing.pixel, ctx: ctx)
            } else {
                Self.drawGrid(snapshot.makeRows(), palette: palette, x: 0, y: 0, px: drawing.pixel,
                              stickerOutline: pinballOutline != nil, outlineColor: pinballOutline ?? .white,
                              connectOutlineCorners: pinballOutline != nil, ctx: ctx, override: colorOverride)
            }
            ctx.restoreGState()
            if let crown = drawing.crownOrigin {
                let crownPx = drawing.pixel * 0.6
                let crownKey = StaticSpriteKey.crown(Int((crownPx * 100).rounded()))
                if let crownSprite = self.staticSprite(
                    key: crownKey, rows: Sprites.crown, palette: ["Y": Self.crownColor],
                    px: crownPx, stickerOutline: false, scale: backingScale
                ) {
                    crownSprite.draw(at: crown, ctx: ctx)
                } else {
                    Self.drawGrid(Sprites.crown, palette: ["Y": Self.crownColor], x: crown.x, y: crown.y,
                                  px: crownPx, ctx: ctx)
                }
            }
            if let badge = drawing.badge, let art = badge.badge.artwork {
                let badgeKey = StaticSpriteKey.badge(badge.badge, Int((badge.px * 100).rounded()))
                if let badgeSprite = self.staticSprite(
                    key: badgeKey, rows: art.rows, palette: art.palette,
                    px: badge.px, stickerOutline: false, connectOutlineCorners: false, scale: backingScale
                ) {
                    badgeSprite.draw(at: badge.origin, ctx: ctx)
                } else {
                    Self.drawGrid(art.rows, palette: art.palette, x: badge.origin.x, y: badge.origin.y,
                                  px: badge.px, stickerOutline: false, connectOutlineCorners: false, ctx: ctx)
                }
            }
            ctx.restoreGState()
        }
    }

    private func staticSprite(
        key: StaticSpriteKey,
        rows: [String],
        palette: [Character: NSColor],
        px: CGFloat,
        stickerOutline: Bool,
        outlineColor: NSColor = .white,
        connectOutlineCorners: Bool = false,
        bleed: CGFloat = 0.25,
        scale: CGFloat
    ) -> PixelSpriteCache<StaticSpriteKey>.Sprite? {
        if scale != staticSpritesScale {
            staticSprites.removeAll(keepingCapacity: true)
            staticSpritesScale = scale
        }
        if let cached = staticSprites[key] { return cached }
        let columns = rows.map(\.count).max() ?? 0
        guard columns > 0 else { return nil }
        let padRaw = stickerOutline ? (px + bleed) : bleed
        let padding = ceil(padRaw * scale) / scale
        let width = Int(ceil((CGFloat(columns) * px + 2 * padding) * scale))
        let height = Int(ceil((CGFloat(rows.count) * px + 2 * padding) * scale))
        guard let raster = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        raster.scaleBy(x: scale, y: scale)
        raster.setShouldAntialias(false)
        Self.drawGrid(
            rows, palette: palette, x: padding, y: padding, px: px,
            stickerOutline: stickerOutline, outlineColor: outlineColor,
            connectOutlineCorners: connectOutlineCorners, pixelBleed: bleed, ctx: raster
        )
        guard let image = raster.makeImage() else { return nil }
        let sprite = PixelSpriteCache<StaticSpriteKey>.Sprite(
            image: image, padding: padding,
            size: CGSize(width: CGFloat(width) / scale, height: CGFloat(height) / scale)
        )
        if staticSprites.count >= 400 {
            staticSprites.removeAll(keepingCapacity: true)
        }
        staticSprites[key] = sprite
        return sprite
    }

    private func particleItem(_ q: Particle) -> DrawItem {
        let origin = CGPoint(x: q.x - q.renderCenterOffset.x, y: q.y - q.renderCenterOffset.y)
        let a = q.opacity
        let scale = window?.backingScaleFactor ?? 2
        // Snow impact art is centered on its collision point; legacy particles use their original origin.
        let extent: CGFloat = q.kind == .snowImpact ? 32 : 20
        let bounds = q.renderCenterOffset == .zero
            ? CGRect(x: q.x - 3, y: q.y - 3, width: extent, height: extent)
            : CGRect(x: q.x - extent / 2, y: q.y - extent / 2, width: extent, height: extent)
        return DrawItem(bounds: bounds, artwork: .particle(q.kind, origin, a)) { [weak self] ctx in
            guard let self else { return }
            ctx.setShouldAntialias(false)
            let sprite: PixelSpriteCache<StaticSpriteKey>.Sprite?
            switch q.kind {
            case .heart:
                sprite = self.staticSprite(
                    key: .particle(.heart), rows: Sprites.heart,
                    palette: ["X": Self.heartColor], px: 2.2, stickerOutline: false, scale: scale
                )
            case .anger, .exclamation:
                sprite = self.staticSprite(
                    key: .particle(q.kind), rows: q.kind == .anger ? Sprites.anger : Sprites.exclamation,
                    palette: ["X": Self.angerColor], px: 2.0, stickerOutline: true,
                    outlineColor: .white, scale: scale
                )
            case .star:
                sprite = self.staticSprite(
                    key: .particle(.star), rows: Sprites.star,
                    palette: ["X": Self.starColor], px: 2.2, stickerOutline: false, scale: scale
                )
            case .sweat:
                sprite = self.staticSprite(
                    key: .particle(.sweat), rows: Sprites.sweat,
                    palette: ["X": Self.sweatColor, "W": .white], px: 2.0, stickerOutline: false, scale: scale
                )
            case .zzz:
                sprite = self.staticSprite(
                    key: .particle(.zzz), rows: Sprites.zzz,
                    palette: ["X": Self.zzzColor], px: 1.9, stickerOutline: true,
                    outlineColor: Self.zzzOutlineColor, scale: scale
                )
            case .snowball:
                sprite = self.staticSprite(
                    key: .particle(.snowball), rows: Sprites.snowball,
                    palette: Self.snowballPalette, px: 2.0,
                    stickerOutline: false, scale: scale
                )
            case .snowballCharge:
                sprite = self.staticSprite(
                    key: .particle(.snowballCharge), rows: Sprites.snowball,
                    palette: Self.snowballPalette, px: 2.0,
                    stickerOutline: false, scale: scale
                )
            case .snowTrail:
                sprite = self.staticSprite(
                    key: .particle(.snowTrail), rows: Sprites.snowTrail,
                    palette: Self.snowballPalette, px: 1.4,
                    stickerOutline: false, scale: scale
                )
            case .snowflake:
                sprite = self.staticSprite(
                    key: .particle(.snowflake), rows: Sprites.snowflake,
                    palette: Self.snowballPalette, px: 1.7,
                    stickerOutline: false, scale: scale
                )
            case .snowImpact:
                sprite = self.staticSprite(
                    key: .particle(.snowImpact), rows: Sprites.snowImpact,
                    palette: Self.snowballPalette, px: 2.7,
                    stickerOutline: false, scale: scale
                )
            }
            if let sprite {
                ctx.saveGState()
                ctx.setAlpha(a)
                sprite.draw(at: origin, ctx: ctx)
                ctx.restoreGState()
            }
        }
    }

    private func atmosphereItem(_ p: DesktopAtmosphereParticle, bounds: CGRect, scale: CGFloat) -> DrawItem {
        DrawItem(bounds: bounds, artwork: .atmosphere(p.spriteKey, p.origin, p.px, p.opacity, p.isNight)) { [weak self] ctx in
            guard let self else { return }
            ctx.setShouldAntialias(false)
            let rows = DesktopAtmosphere.spriteRows(for: p.spriteKey)
            let palette = DesktopAtmosphere.spritePalette(for: p.spriteKey, isNight: p.isNight)
            ctx.saveGState()
            ctx.setAlpha(CGFloat(p.opacity))
            if let sprite = self.staticSprite(
                key: .atmosphere(p.spriteKey, isNight: p.isNight),
                rows: rows,
                palette: palette,
                px: p.px,
                stickerOutline: false,
                connectOutlineCorners: false,
                bleed: 0,
                scale: scale
            ) {
                sprite.draw(at: p.origin, ctx: ctx)
            } else {
                Self.drawGrid(
                    rows, palette: palette, x: p.origin.x, y: p.origin.y, px: p.px,
                    stickerOutline: false, connectOutlineCorners: false, pixelBleed: 0, ctx: ctx
                )
            }
            ctx.restoreGState()
        }
    }

    // MARK: - 右下角迷你像素小木屋入口（点击打开宠物空间）

    private var draggingNearNest: Bool {
        guard let pet = world.dragPet else { return false }
        return world.nestDropRect.contains(CGPoint(x: pet.cx, y: pet.cy))
    }

    private func nestItem() -> DrawItem {
        let nx = world.nestPos.x
        let ny = world.nestPos.y
        let highlighted = world.hoveredNest || draggingNearNest

        let origin = CGPoint(x: nx.rounded(), y: ny.rounded())
        let scene = CabinScene(world.cabinEnv)
        let scale = window?.backingScaleFactor ?? 2
        let glow = 0.5 + 0.5 * sin(world.t * 2.2)
        let steps = Self.cabinGlowSteps
        let step = highlighted ? steps + 1 : Int((Double(steps) * glow).rounded())

        // 若有待处理偶遇或待领取成就，在屋顶跳动对应提示图标；否则若屋内有宠物休息则飘小 Zzz
        let showsAlert = world.showsCabinEncounterAlert && !highlighted
        let showsAchievement = world.showsCabinAchievementAlert && !highlighted
        let zzzBob = CGFloat(sin(world.t * 2.1) * 1.5)
        let alertBob = CGFloat(sin(world.t * 4.2) * 2.0)
        let achBob = CGFloat(sin(world.t * 4.2 + 1.1) * 2.0)
        let cornerBadgePt: CGPoint?
        if showsAlert {
            cornerBadgePt = CGPoint(x: nx + world.nestW - 14, y: ((ny + world.nestH - 4 + alertBob) * scale).rounded() / scale)
        } else if !showsAchievement && world.pets.contains(where: { $0.inNest }) && !highlighted && world.nestToast == nil {
            cornerBadgePt = CGPoint(x: nx + world.nestW - 6, y: ((ny + world.nestH - 4 + zzzBob) * scale).rounded() / scale)
        } else {
            cornerBadgePt = nil
        }
        let achievementBadgePt: CGPoint? = showsAchievement
            ? CGPoint(x: showsAlert ? (nx - 2) : (nx + world.nestW - 14), y: ((ny + world.nestH - 4 + achBob) * scale).rounded() / scale)
            : nil
        return DrawItem(bounds: cabinDrawingBounds, artwork: .cabin(origin, step, cornerBadgePt, showsAlert, achievementBadgePt, scene)) { [weak self] ctx in
            guard let self else { return }
            ctx.setShouldAntialias(false)
            self.drawCabin(at: origin, step: step, scene: scene, ctx: ctx)
            if let badgePt = cornerBadgePt {
                if showsAlert {
                    if let sprite = self.staticSprite(
                        key: .cabinAlert, rows: Sprites.encounterAlert, palette: Sprites.encounterAlertPalette,
                        px: 1.65, stickerOutline: true, connectOutlineCorners: true, scale: scale
                    ) {
                        sprite.draw(at: badgePt, ctx: ctx)
                    } else {
                        Self.drawGrid(Sprites.encounterAlert, palette: Sprites.encounterAlertPalette, x: badgePt.x, y: badgePt.y,
                                      px: 1.65, stickerOutline: true, connectOutlineCorners: true, ctx: ctx)
                    }
                } else if let sprite = self.staticSprite(
                    key: .cabinZzz, rows: Sprites.zzz, palette: ["X": Self.cabinZzzColor],
                    px: 1.05, stickerOutline: true, outlineColor: Self.cabinZzzOutlineColor, scale: scale
                ) {
                    sprite.draw(at: badgePt, ctx: ctx)
                } else {
                    Self.drawGrid(Sprites.zzz, palette: ["X": Self.cabinZzzColor], x: badgePt.x, y: badgePt.y,
                                  px: 1.05, stickerOutline: true, outlineColor: Self.cabinZzzOutlineColor, ctx: ctx)
                }
            }
            if let achPt = achievementBadgePt {
                if let sprite = self.staticSprite(
                    key: .cabinAchievementAlert, rows: Sprites.achievementAlert, palette: Sprites.achievementAlertPalette,
                    px: 1.65, stickerOutline: true, connectOutlineCorners: true, scale: scale
                ) {
                    sprite.draw(at: achPt, ctx: ctx)
                } else {
                    Self.drawGrid(Sprites.achievementAlert, palette: Sprites.achievementAlertPalette, x: achPt.x, y: achPt.y,
                                  px: 1.65, stickerOutline: true, connectOutlineCorners: true, ctx: ctx)
                }
            }
        }
    }

    private func drawCabin(at origin: CGPoint, step: Int, scene: CabinScene, ctx: CGContext) {
        let scale = window?.backingScaleFactor ?? 2
        let env = world.cabinEnv
        let envHash = scene.hashValue
        let base = CabinScene.origin(origin)
        let cacheKey = (step &* 131) ^ envHash
        if scale != cabinBackingScale {
            cachedCabinFrames.removeAll(keepingCapacity: true)
            cabinBackingScale = scale
        }
        let steps = Self.cabinGlowSteps
        let highlighted = step > steps
        let padding: CGFloat = 2
        let width = Int(ceil((CGFloat(CabinScene.columns) * PortalArtwork.pixel + 2 * padding) * scale))
        let height = Int(ceil((CGFloat(CabinScene.rows) * PortalArtwork.pixel + 2 * padding) * scale))
        let destination = CGRect(x: base.x - padding, y: base.y - padding,
                                 width: CGFloat(width) / scale, height: CGFloat(height) / scale)
        if let image = cachedCabinFrames[cacheKey] {
            ctx.draw(image, in: destination)
        } else {
            let palette = scene.palette(
                hovered: highlighted,
                glow: CGFloat(min(step, steps)) / CGFloat(steps)
            )
            let outline = highlighted ? Self.cabinHoverOutlineColor : NSColor.white
            let raster = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                   bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            raster?.scaleBy(x: scale, y: scale)
            raster?.setShouldAntialias(false)
            Self.drawGrid(scene.artwork(), palette: palette,
                          x: raster == nil ? base.x : padding, y: raster == nil ? base.y : padding,
                          px: PortalArtwork.pixel, stickerOutline: true, outlineColor: outline,
                          connectOutlineCorners: true, pixelBleed: 0.2, ctx: raster ?? ctx)
            if let image = raster?.makeImage() {
                if cachedCabinFrames.count > 96 { cachedCabinFrames.removeAll(keepingCapacity: true) }
                cachedCabinFrames[cacheKey] = image
                ctx.draw(image, in: destination)
            }
        }

        if env.weather != .sunny {
            let fps = PortalArtwork.weatherFPS(for: env.weather)
            let frame = Int(floor(world.t * fps)) % PortalArtwork.weatherFrameCount
            if let rows = PortalArtwork.weatherOverlayRows(kind: env.weather, frame: frame) {
                let px = PortalArtwork.pixel
                Self.drawGrid(rows, palette: PortalArtwork.weatherOverlayPalette(kind: env.weather, isNight: env.isNight),
                              x: origin.x - 4 * px, y: origin.y - 2 * px, px: px,
                              stickerOutline: false, pixelBleed: 0.15, ctx: ctx)
            }
        }
    }

    private var nestTag: String? {
        if draggingNearNest {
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
        return L10n.nestOpenSpaceHint(sleepers: world.sleepingPets.count, weatherLabel: world.cabinEnv.weather.label)
    }

    private func tagLayout(_ text: String) -> TextLayout {
        let s = world.screenContaining(world.nestPos)
        let cx = world.nestPos.x + world.nestW / 2
        let y = world.nestPos.y + world.nestH + 6
        let font = NSFont.systemFont(ofSize: 10.5, weight: .bold)
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: Self.tagTextColor])
        let sz = str.size()
        let w = sz.width + 12, h = sz.height + 6
        let rx = min(max(s.minX + 4, cx - w / 2), s.maxX - w - 4)
        return (str, CGRect(x: rx, y: y, width: w, height: h))
    }

    private func drawSimpleTag(_ layout: TextLayout) {
        let p = NSBezierPath(roundedRect: layout.rect, xRadius: 5, yRadius: 5)
        Self.tagBgColor.setFill(); p.fill()
        Self.cabinHoverOutlineColor.setStroke(); p.lineWidth = 1; p.stroke()
        layout.text.draw(at: CGPoint(x: layout.rect.minX + 6, y: layout.rect.minY + 3))
    }

    private func bubbleImage(for text: String, scale: CGFloat) -> BubbleImage {
        if scale != bubbleBackingScale {
            bubbleCache.removeAll(keepingCapacity: true)
            bubbleBackingScale = scale
        }
        if let cached = bubbleCache[text] { return cached }

        let font = NSFont.systemFont(ofSize: 11, weight: .bold)
        let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.black])
        let textSize = attributed.size()
        let size = CGSize(width: textSize.width + 14, height: textSize.height + 8)
        let padding = Self.bubblePadding
        let width = Int(ceil((size.width + padding * 2) * scale))
        let height = Int(ceil((size.height + padding * 2) * scale))
        let raster = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                               bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        if let raster {
            raster.scaleBy(x: scale, y: scale)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: raster, flipped: false)
            let rect = CGRect(origin: CGPoint(x: padding, y: padding), size: size)
            drawBubble((attributed, rect))
            NSGraphicsContext.restoreGraphicsState()
        }
        let bubble = BubbleImage(text: attributed, size: size, image: raster?.makeImage())
        if bubbleCache.count >= 64 { bubbleCache.removeAll(keepingCapacity: true) }
        bubbleCache[text] = bubble
        return bubble
    }

    private func bubbleItem(_ text: String, over p: Pet) -> DrawItem {
        let cur = world.screenContaining(CGPoint(x: p.cx, y: p.cy))
        let scale = window?.backingScaleFactor ?? 2
        let bubble = bubbleImage(for: text, scale: scale)
        let w = bubble.size.width, h = bubble.size.height
        let x = min(max(cur.minX + 4, p.cx - w / 2), cur.maxX - w - 4)
        // 若倒挂在屏幕顶部，气泡画在宠物下方避免被菜单栏裁切
        let anchorY = p.surface == .ceiling ? (p.y - h - 6) : (p.top + (p.stage >= 3 ? 14 : 8))
        let y = min(max(cur.minY + 4, anchorY), cur.maxY - h - 4)
        let rect = CGRect(x: (x * scale).rounded() / scale, y: (y * scale).rounded() / scale, width: w, height: h)
        let padding = Self.bubblePadding
        return DrawItem(bounds: rect.insetBy(dx: -padding, dy: -padding), artwork: .bubble(text)) { [weak self] ctx in
            guard let self else { return }
            if let image = bubble.image {
                ctx.interpolationQuality = .none
                ctx.draw(image, in: CGRect(x: rect.minX - padding, y: rect.minY - padding,
                                           width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale))
            } else {
                ctx.setShouldAntialias(true)
                self.drawBubble((bubble.text, rect))
            }
        }
    }

    private func drawBubble(_ layout: TextLayout) {
        let path = NSBezierPath(roundedRect: layout.rect, xRadius: 4, yRadius: 4)
        NSColor.white.setFill()
        path.fill()
        NSColor.black.setStroke()
        path.lineWidth = 2
        path.stroke()
        layout.text.draw(at: CGPoint(x: layout.rect.minX + 7, y: layout.rect.minY + 4))
    }

    // MARK: - 右键像素环形操作菜单绘制（无虚线、平时仅图标、悬停弹出短提示）

    private func radialMenuBounds(for pet: Pet?) -> CGRect {
        let center = pet.map { CGPoint(x: $0.cx, y: $0.cy) }
            ?? CGPoint(x: world.nestPos.x + world.nestW / 2, y: world.nestPos.y + world.nestH / 2)
        let screen = world.screenContaining(center)
        let badge = pet.map { radialBadgeLayout(for: $0, in: screen) } ?? radialBadgeLayoutForNest(in: screen)
        let buttons = pet.map { world.radialButtons(for: $0) } ?? world.nestRadialButtons()
        var bounds = badge.rect.insetBy(dx: -3, dy: -3)
        for button in buttons {
            bounds = bounds.union(button.rect.insetBy(dx: -6, dy: -6))
            if world.hoveredRadialAction == button.action {
                bounds = bounds.union(radialTooltipLayout(button.title, for: button, in: screen).rect
                    .insetBy(dx: -3, dy: -3))
            }
        }
        return bounds
    }

    private func drawRadialMenu(for p: Pet?, ctx: CGContext) {
        let alpha = min(1, world.radialProgress * 1.35)
        let center = p.map { CGPoint(x: $0.cx, y: $0.cy) }
            ?? CGPoint(x: world.nestPos.x + world.nestW / 2, y: world.nestPos.y + world.nestH / 2)
        let buttons = p.map { world.radialButtons(for: $0) } ?? world.nestRadialButtons()
        let screen = world.screenContaining(center)
        let px = PetRadialArtwork.pixel
        let gridSpan = PetRadialArtwork.buttonSize

        ctx.saveGState()
        ctx.setAlpha(alpha)

        // 1. 目标附近的紧凑像素风铭牌
        ctx.setShouldAntialias(true)
        let badge = p.map { radialBadgeLayout(for: $0, in: screen) } ?? radialBadgeLayoutForNest(in: screen)
        drawRadialBadge(badge)

        // 2. 像素贴纸操作按钮（无虚线、无常驻底字）
        var hoveredButton: PetRadialButton?
        ctx.setShouldAntialias(false)
        for btn in buttons {
            let isHovered = world.hoveredRadialAction == btn.action
            let isPressed = world.pressedRadialAction == btn.action && isHovered
            if isHovered { hoveredButton = btn }

            let liftY: CGFloat = isPressed ? -1.5 : (isHovered ? 3.0 : 0)
            let ox = (btn.center.x - gridSpan / 2).rounded()
            let oy = (btn.center.y - gridSpan / 2 + liftY).rounded()
            let scale = window?.backingScaleFactor ?? 2

            if isHovered && !isPressed {
                let glowRect = CGRect(x: ox - px * 2, y: oy - px * 2,
                                      width: gridSpan + px * 4, height: gridSpan + px * 4)
                ctx.saveGState()
                ctx.setShouldAntialias(true)
                let glow = NSBezierPath(roundedRect: glowRect, xRadius: 10, yRadius: 10)
                PetRadialArtwork.hoverGlowColor.setFill()
                glow.fill()
                ctx.restoreGState()
                ctx.setShouldAntialias(false)
            }

            if let btnSprite = staticSprite(
                key: .radialButton(btn.action, isHovered, isPressed),
                rows: PetRadialArtwork.rows(for: btn.action),
                palette: PetRadialArtwork.palette(for: btn.action, hovered: isHovered, pressed: isPressed),
                px: px,
                stickerOutline: true,
                outlineColor: PetRadialArtwork.outlineColor(hovered: isHovered && !isPressed),
                connectOutlineCorners: true,
                bleed: 0.2,
                scale: scale
            ) {
                btnSprite.draw(at: CGPoint(x: ox, y: oy), ctx: ctx)
            } else {
                let rows = PetRadialArtwork.rows(for: btn.action)
                let palette = PetRadialArtwork.palette(for: btn.action, hovered: isHovered, pressed: isPressed)
                Self.drawGrid(rows, palette: palette, x: ox, y: oy, px: px,
                              stickerOutline: true,
                              outlineColor: PetRadialArtwork.outlineColor(hovered: isHovered && !isPressed),
                              connectOutlineCorners: true, pixelBleed: 0.2, ctx: ctx)
            }
        }

        // 3. 仅在悬停到某个按钮时显示紧凑黑框白底像素风短提示气泡
        if let hovered = hoveredButton {
            ctx.setShouldAntialias(true)
            drawRadialTooltip(radialTooltipLayout(hovered.title, for: hovered, in: screen))
        }

        ctx.restoreGState()
    }

    private func radialBadgeLayout(for p: Pet, in screen: CGRect) -> TextLayout {
        let font = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .bold)
        let text = "\(p.def.localizedName) · Lv.\(p.level)"
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.white])
        let sz = str.size()
        let w = ceil(sz.width) + 14
        let h: CGFloat = 20
        let onCeiling = p.surface == .ceiling || p.top > screen.maxY - 96
        var rx = p.cx - w / 2
        rx = min(max(screen.minX + 6, rx), screen.maxX - w - 6)
        var ry = onCeiling ? (p.y - h - 6) : (p.top + (p.stage >= 3 ? 14 : 6))
        ry = min(max(screen.minY + 6, ry), screen.maxY - h - 6)
        return (str, CGRect(x: rx.rounded(), y: ry.rounded(), width: w, height: h))
    }

    private func radialBadgeLayoutForNest(in screen: CGRect) -> TextLayout {
        let font = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .bold)
        let title: String = {
            switch world.nestRadialSubmenu {
            case .root: return L10n.radialCabinActions
            case .toyBox: return L10n.radialToyBox
            case .pinballModes: return L10n.radialPinballModes
            }
        }()
        let str = NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: NSColor.white])
        let size = str.size()
        let width = ceil(size.width) + 14
        let height: CGFloat = 20
        let centerX = world.nestPos.x + world.nestW / 2
        let x = min(max(screen.minX + 6, centerX - width / 2), screen.maxX - width - 6)
        let y = min(max(screen.minY + 6, world.nestPos.y + world.nestH + 6), screen.maxY - height - 6)
        return (str, CGRect(x: x.rounded(), y: y.rounded(), width: width, height: height))
    }

    private func drawRadialBadge(_ layout: TextLayout) {
        let rect = layout.rect
        let outer = NSBezierPath(roundedRect: rect.insetBy(dx: -2, dy: -2), xRadius: 6, yRadius: 6)
        NSColor.white.setFill()
        outer.fill()

        let inner = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
        Self.radialBadgeInnerColor.setFill()
        inner.fill()
        Self.radialBadgeStrokeColor.setStroke()
        inner.lineWidth = 1.5
        inner.stroke()

        layout.text.draw(at: CGPoint(x: rect.minX + 7, y: rect.minY + (rect.height - layout.text.size().height) / 2))
    }

    private func radialTooltipLayout(_ text: String, for btn: PetRadialButton, in screen: CGRect) -> TextLayout {
        let font = NSFont.systemFont(ofSize: 11, weight: .bold)
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: Self.radialBadgeStrokeColor])
        let sz = str.size()
        let w = ceil(sz.width) + 14
        let h: CGFloat = 22
        var x = btn.center.x - w / 2
        x = min(max(screen.minX + 6, x), screen.maxX - w - 6)
        var y = btn.rect.maxY + 8
        if y + h > screen.maxY - 6 {
            y = btn.rect.minY - h - 6
        }
        y = min(max(screen.minY + 6, y), screen.maxY - h - 6)
        return (str, CGRect(x: x.rounded(), y: y.rounded(), width: w, height: h))
    }

    private func drawRadialTooltip(_ layout: TextLayout) {
        let rect = layout.rect
        let outer = NSBezierPath(roundedRect: rect.insetBy(dx: -1.5, dy: -1.5), xRadius: 5, yRadius: 5)
        NSColor.white.setFill()
        outer.fill()

        let path = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
        NSColor.white.setFill()
        path.fill()
        Self.radialBadgeStrokeColor.setStroke()
        path.lineWidth = 2
        path.stroke()
        layout.text.draw(at: CGPoint(x: rect.minX + 7, y: rect.minY + (rect.height - layout.text.size().height) / 2))
    }

    private func drawLaser(_ laser: DesktopLaserRenderSnapshot, ctx: CGContext) {
        let scale = window?.backingScaleFactor ?? 2
        ctx.saveGState()
        ctx.setShouldAntialias(false)

        for sample in laser.beamSamples {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(sample.opacity))
            Self.drawGrid(DesktopLaserArtwork.beamRows, palette: DesktopLaserArtwork.beamPalette,
                          x: sample.origin.x, y: sample.origin.y, px: DesktopLaserArtwork.beamPixel,
                          pixelBleed: 0.15, ctx: ctx)
            ctx.restoreGState()
        }

        for trail in laser.trailOrigins {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(trail.opacity))
            Self.drawGrid(DesktopLaserArtwork.dotRows, palette: DesktopLaserArtwork.dotPalette,
                          x: trail.origin.x, y: trail.origin.y, px: DesktopLaserArtwork.dotPixel,
                          pixelBleed: 0.15, ctx: ctx)
            ctx.restoreGState()
        }

        Self.drawGrid(DesktopLaserArtwork.dotRows, palette: DesktopLaserArtwork.dotPalette,
                      x: laser.dotOrigin.x, y: laser.dotOrigin.y, px: DesktopLaserArtwork.dotPixel,
                      stickerOutline: true, outlineColor: hex("FF3B5C").withAlphaComponent(0.75),
                      pixelBleed: 0.2, ctx: ctx)

        if let penSprite = staticSprite(
            key: .laserPen(laser.penFacingLeft, laser.penPointingUp),
            rows: DesktopLaserArtwork.penRows(facingLeft: laser.penFacingLeft, pointingUp: laser.penPointingUp),
            palette: DesktopLaserArtwork.penPalette,
            px: DesktopLaserArtwork.penPixel,
            stickerOutline: true,
            outlineColor: .white,
            connectOutlineCorners: true,
            bleed: 0.2,
            scale: scale
        ) {
            penSprite.draw(at: laser.penOrigin, ctx: ctx)
        } else {
            Self.drawGrid(DesktopLaserArtwork.penRows(facingLeft: laser.penFacingLeft, pointingUp: laser.penPointingUp),
                          palette: DesktopLaserArtwork.penPalette,
                          x: laser.penOrigin.x, y: laser.penOrigin.y, px: DesktopLaserArtwork.penPixel,
                          stickerOutline: true, outlineColor: .white, connectOutlineCorners: true,
                          pixelBleed: 0.2, ctx: ctx)
        }
        ctx.restoreGState()
    }

    private func drawActiveToyExitButton(_ btn: PetRadialButton, in screen: CGRect, ctx: CGContext) {
        let px = PetRadialArtwork.pixel
        let gridSpan = PetRadialArtwork.buttonSize
        let isHovered = world.hoveredExitToyButton
        let isPressed = world.pressedExitToyButton && isHovered
        let liftY: CGFloat = isPressed ? -1.5 : (isHovered ? 3.0 : 0)
        let ox = (btn.center.x - gridSpan / 2).rounded()
        let oy = (btn.center.y - gridSpan / 2 + liftY).rounded()
        let scale = window?.backingScaleFactor ?? 2

        ctx.saveGState()
        if isHovered && !isPressed {
            let glowRect = CGRect(x: ox - px * 2, y: oy - px * 2,
                                  width: gridSpan + px * 4, height: gridSpan + px * 4)
            ctx.setShouldAntialias(true)
            let glow = NSBezierPath(roundedRect: glowRect, xRadius: 10, yRadius: 10)
            PetRadialArtwork.hoverGlowColor.setFill()
            glow.fill()
        }

        ctx.setShouldAntialias(false)
        if let sprite = staticSprite(
            key: .radialButton(.exitToy, isHovered, isPressed),
            rows: PetRadialArtwork.rows(for: .exitToy),
            palette: PetRadialArtwork.palette(for: .exitToy, hovered: isHovered, pressed: isPressed),
            px: px,
            stickerOutline: true,
            outlineColor: PetRadialArtwork.outlineColor(hovered: isHovered && !isPressed),
            connectOutlineCorners: true,
            bleed: 0.2,
            scale: scale
        ) {
            sprite.draw(at: CGPoint(x: ox, y: oy), ctx: ctx)
        } else {
            Self.drawGrid(PetRadialArtwork.rows(for: .exitToy),
                          palette: PetRadialArtwork.palette(for: .exitToy, hovered: isHovered, pressed: isPressed),
                          x: ox, y: oy, px: px, stickerOutline: true,
                          outlineColor: PetRadialArtwork.outlineColor(hovered: isHovered && !isPressed),
                          connectOutlineCorners: true, pixelBleed: 0.2, ctx: ctx)
        }

        ctx.setShouldAntialias(true)
        drawRadialTooltip(radialTooltipLayout(btn.title, for: btn, in: screen))
        ctx.restoreGState()
    }

    private func drawHideCovers(_ snap: HideAndSeekRenderSnapshot, ctx: CGContext) {
        let scale = window?.backingScaleFactor ?? 2
        for cover in snap.covers {
            let shake = cover.rustleTimer > 0 ? CGFloat(sin(world.t * 50) * 1.8) : 0
            let ox = cover.surface.isWall ? cover.origin.x : cover.origin.x + shake
            let oy = cover.surface.isWall ? cover.origin.y + shake : cover.origin.y
            let rows = HideAndSeekArtwork.continuousBorderRows(
                surface: cover.surface,
                style: cover.style,
                cols: cover.cols,
                depthCols: cover.depthCols,
                phaseOffset: cover.phaseOffset,
                isChristmas: cover.isChristmas,
                leftTaper: cover.leftTaper,
                rightTaper: cover.rightTaper
            )
            let palette = HideAndSeekArtwork.continuousBorderPalette(style: cover.style, isChristmas: cover.isChristmas)
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            if let sprite = staticSprite(
                key: .hideBorderSegment(cover.surface, cover.style, cover.cols, cover.depthCols, cover.phaseOffset, cover.isChristmas, cover.leftTaper, cover.rightTaper),
                rows: rows,
                palette: palette,
                px: cover.pixel,
                stickerOutline: false,
                connectOutlineCorners: false,
                bleed: 0.08,
                scale: scale
            ) {
                sprite.draw(at: CGPoint(x: ox, y: oy), ctx: ctx)
            } else {
                Self.drawGrid(
                    rows,
                    palette: palette,
                    x: ox,
                    y: oy,
                    px: cover.pixel,
                    stickerOutline: false,
                    connectOutlineCorners: false,
                    pixelBleed: 0.08,
                    ctx: ctx
                )
            }
            ctx.restoreGState()

            if cover.emptyTagTimer > 0 {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                let str = NSAttributedString(string: L10n.emptyNestTag, attributes: [.font: NSFont.systemFont(ofSize: 10.5, weight: .bold), .foregroundColor: NSColor.white])
                let sSz = str.size()
                let tagSize = CGSize(width: ceil(sSz.width) + 12, height: 18)
                let tagOrigin = HideAndSeekArtwork.emptyTagOrigin(for: cover, tagSize: tagSize)
                let r = CGRect(origin: tagOrigin, size: tagSize)
                let p = NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5)
                Self.tagBgColor.setFill(); p.fill()
                NSColor.white.withAlphaComponent(0.6).setStroke(); p.lineWidth = 1; p.stroke()
                str.draw(at: CGPoint(x: r.minX + 6, y: r.minY + (r.height - sSz.height) / 2))
                NSGraphicsContext.restoreGraphicsState()
            }
        }
    }

    private func drawHideUI(_ snap: HideAndSeekRenderSnapshot, ctx: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let r = snap.hudRect
        let outer = NSBezierPath(roundedRect: r.insetBy(dx: -1.5, dy: -1.5), xRadius: 8, yRadius: 8)
        NSColor.white.withAlphaComponent(0.9).setFill(); outer.fill()
        let bg = NSBezierPath(roundedRect: r, xRadius: 6, yRadius: 6)
        Self.radialBadgeStrokeColor.setFill(); bg.fill()
        hex("A855F7").setStroke(); bg.lineWidth = 1.5; bg.stroke()
        let str = NSAttributedString(string: snap.hudText, attributes: [.font: NSFont.monospacedSystemFont(ofSize: 10.5, weight: .bold), .foregroundColor: Self.tagTextColor])
        let sSz = str.size()
        str.draw(at: CGPoint(x: r.minX + max(8, (r.width - sSz.width) / 2), y: r.minY + (r.height - sSz.height) / 2))
        NSGraphicsContext.restoreGraphicsState()

        if let card = snap.summaryCardRect, let playRect = snap.playAgainRect, let exitRect = snap.exitRect {
            let hoverCode = world.hoveredHideSummaryAction == .playAgain ? 1 : (world.hoveredHideSummaryAction == .exit ? 2 : 0)
            let pressCode = world.pressedHideSummaryAction == .playAgain ? 1 : (world.pressedHideSummaryAction == .exit ? 2 : 0)
            SpriteLayerOverlayView.drawHideSummaryCard(
                ctx: ctx,
                boxOrigin: card.origin,
                card: card,
                playRect: playRect,
                exitRect: exitRect,
                title: snap.summaryTitle,
                detail: snap.summaryDetail,
                badgeLine: snap.summaryBadgeLine ?? "",
                hoverCode: hoverCode,
                pressCode: pressCode
            )
        }
    }

    // MARK: - Pet Pinball Rendering

    private func drawPinballTrails(_ snap: PetPinballRenderSnapshot, ctx: CGContext) {
        for ghost in snap.trails {
            let s = ghost.petSnapshot
            let colorOverride: (Character) -> NSColor? = { $0 == "_" ? s.cursorColor : nil }
            guard let sprite = spriteCache.sprite(
                key: s.spriteKey,
                rows: s.makeRows(),
                palette: s.sprite.palette,
                outlineColor: s.pinballOutlineColor,
                override: colorOverride
            ) else { continue }
            let drawW = sprite.size.width * s.px * ghost.scaleX
            let drawH = sprite.size.height * s.px * ghost.scaleY
            let dest = CGRect(
                x: ghost.center.x - drawW / 2,
                y: ghost.center.y - drawH / 2,
                width: drawW,
                height: drawH
            )
            ctx.saveGState()
            ctx.interpolationQuality = .none
            ctx.setAlpha(CGFloat(ghost.opacity))
            ctx.draw(sprite.image, in: dest)
            if let tint = ghost.tintColor {
                ctx.clip(to: dest, mask: sprite.image)
                ctx.setFillColor(tint.withAlphaComponent(0.45).cgColor)
                ctx.fill(dest)
            }
            ctx.restoreGState()
        }
    }

    private func drawPinballElements(_ snap: PetPinballRenderSnapshot, ctx: CGContext) {
        let scale = window?.backingScaleFactor ?? 2
        ctx.saveGState()
        ctx.setShouldAntialias(false)

        for flash in snap.edgeFlashes {
            let alpha = CGFloat(min(1, max(0, flash.life / max(0.01, flash.maxLife))))
            let color = (flash.isCornerCrit ? hex("FDE047") : hex("5EEAD4")).withAlphaComponent(alpha)
            ctx.setFillColor(color.cgColor)
            let minX = min(flash.start.x, flash.end.x) - 2
            let minY = min(flash.start.y, flash.end.y) - 2
            let w = max(4, abs(flash.end.x - flash.start.x) + 4)
            let h = max(4, abs(flash.end.y - flash.start.y) + 4)
            ctx.fill(CGRect(x: minX, y: minY, width: w, height: h))
        }

        for line in snap.speedLines {
            let alpha = CGFloat(min(1, max(0, line.life / max(0.01, line.maxLife))))
            let color = (line.isGold ? hex("FDE047") : hex("FB7185")).withAlphaComponent(alpha)
            ctx.setStrokeColor(color.cgColor)
            ctx.setLineWidth(2)
            ctx.move(to: line.start)
            ctx.addLine(to: line.end)
            ctx.strokePath()
        }

        for bumper in snap.bumpers {
            let flashing = bumper.hitTimer > 0
            let anim = bumper.animationMetrics()
            let px = PetPinballArtwork.bumperPixel
            let rows = PetPinballArtwork.bumperRows(for: bumper.kind)
            let palette = PetPinballArtwork.bumperPalette(for: bumper.kind, flashing: flashing)
            let sprite = staticSprite(
                key: .pinballBumper(bumper.kind, flashing),
                rows: rows,
                palette: palette,
                px: px,
                stickerOutline: true,
                outlineColor: flashing ? hex("FEF08A") : .white,
                connectOutlineCorners: true,
                bleed: 0,
                scale: scale
            )
            if let sprite {
                let drawW = sprite.size.width * anim.scaleX
                let drawH = sprite.size.height * anim.scaleY
                let dest = CGRect(
                    x: bumper.center.x - drawW / 2,
                    y: bumper.center.y - drawH / 2,
                    width: drawW,
                    height: drawH
                )
                ctx.saveGState()
                ctx.interpolationQuality = .none
                ctx.setAlpha(CGFloat(anim.opacity))
                ctx.draw(sprite.image, in: dest)
                ctx.restoreGState()
            } else {
                let sz = PetPinballArtwork.bumperSize(for: bumper.kind)
                let ox = bumper.center.x - sz.width / 2
                let oy = bumper.center.y - sz.height / 2
                Self.drawGrid(rows, palette: palette, x: ox, y: oy, px: px, stickerOutline: true, outlineColor: flashing ? hex("FEF08A") : .white, connectOutlineCorners: true, ctx: ctx)
            }
        }

        for ring in snap.rings {
            let progress = CGFloat(min(1, max(0, 1 - ring.life / max(0.01, ring.maxLife))))
            let alpha = CGFloat(min(1, max(0, ring.life / max(0.01, ring.maxLife))))
            let radius = ring.startRadius + (ring.endRadius - ring.startRadius) * progress
            let baseColor: NSColor = {
                switch ring.kind {
                case .star: return hex("FDE047")
                case .mushroom: return hex("FB7185")
                case .cloud: return hex("BAE6FD")
                }
            }()
            ctx.setFillColor(baseColor.withAlphaComponent(alpha).cgColor)
            let sz: CGFloat = ring.kind == .cloud ? 4.5 : 3.5
            for idx in 0..<12 {
                let angle = CGFloat(idx) * (2 * .pi / 12) + progress * 0.4
                let rx = ring.center.x + cos(angle) * radius - sz / 2
                let ry = ring.center.y + sin(angle) * radius - sz / 2
                ctx.fill(CGRect(x: rx, y: ry, width: sz, height: sz))
            }
        }

        for target in snap.dangerTargets {
            let halfW = max(10, 26 - target.progress * 14)
            let pulse = CGFloat(0.65 + 0.35 * abs(sin(world.t * 16)))
            let red = hex("FB7185").withAlphaComponent(pulse).cgColor
            let bright = hex("FECDD3").withAlphaComponent(pulse).cgColor
            ctx.setFillColor(red)
            ctx.fill(CGRect(x: (target.x - halfW).rounded(), y: target.floorY, width: (halfW * 2).rounded(), height: 3))
            ctx.fill(CGRect(x: (target.x - halfW).rounded(), y: target.floorY, width: 3, height: 8))
            ctx.fill(CGRect(x: (target.x + halfW - 3).rounded(), y: target.floorY, width: 3, height: 8))
            ctx.setFillColor(bright)
            ctx.fill(CGRect(x: (target.x - 3).rounded(), y: target.floorY + 1, width: 6, height: 3))
        }

        if !snap.paddleRect.isEmpty {
            PetPinballArtwork.drawPaddle(in: snap.paddleRect, compression: snap.paddleCompression, clutchGlow: snap.paddleClutchGlow, ctx: ctx)
        }

        for spark in snap.sparks {
            let alpha = CGFloat(min(1, max(0, spark.life / max(0.01, spark.maxLife))))
            let baseColor: NSColor
            let sz: CGFloat
            switch spark.style {
            case .gold: baseColor = hex("FDE047"); sz = 4
            case .cyan: baseColor = hex("5EEAD4"); sz = 3
            case .coral: baseColor = hex("FB7185"); sz = 4
            case .cloud: baseColor = hex("E0F2FE"); sz = 5
            }
            ctx.setFillColor(baseColor.withAlphaComponent(alpha).cgColor)
            ctx.fill(CGRect(x: spark.x - sz / 2, y: spark.y - sz / 2, width: sz, height: sz))
        }

        if let tele = snap.telegraph {
            let pulse = CGFloat(0.55 + 0.45 * abs(sin(world.t * 10)))
            let bob = CGFloat(sin(world.t * 12) * 3)
            let px: CGFloat = 2.0
            let rows = PetPinballArtwork.telegraphArrowRows
            let cols = rows.map(\.count).max() ?? 11
            let ox = tele.origin.x - CGFloat(cols) * px / 2
            let oy = tele.origin.y + 26 + bob
            ctx.saveGState()
            ctx.setAlpha(pulse)
            Self.drawGrid(rows, palette: PetPinballArtwork.telegraphArrowPalette, x: ox, y: oy, px: px, stickerOutline: true, outlineColor: .white, connectOutlineCorners: true, ctx: ctx)
            ctx.restoreGState()
        }

        ctx.restoreGState()
    }

    private func drawPinballUI(_ snap: PetPinballRenderSnapshot, ctx: CGContext) {
        let hudHovered = world.hoveredPinballHudExit
        let hudPressed = world.pressedPinballHudExit && hudHovered
        PetPinballArtwork.drawHudPill(
            ctx: ctx,
            boxOrigin: snap.hudRect.origin,
            hudRect: snap.hudRect,
            exitRect: snap.hudExitRect,
            hudText: snap.hudText,
            exitLabel: snap.hudExitLabel,
            exitHovered: hudHovered,
            exitPressed: hudPressed
        )

        if let card = snap.summaryCardRect, let playRect = snap.playAgainRect, let exitRect = snap.exitRect {
            let hoverCode = world.hoveredPinballSummaryAction == .playAgain ? 1 : (world.hoveredPinballSummaryAction == .exit ? 2 : (world.hoveredPinballSummaryAction == .switchMode ? 3 : 0))
            let pressCode = world.pressedPinballSummaryAction == .playAgain ? 1 : (world.pressedPinballSummaryAction == .exit ? 2 : (world.pressedPinballSummaryAction == .switchMode ? 3 : 0))
            PetPinballArtwork.drawSummaryCard(
                ctx: ctx,
                boxOrigin: card.origin,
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
    }
}
