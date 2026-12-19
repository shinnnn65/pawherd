import AppKit
import CoreGraphics
import Foundation
import Metal
import QuartzCore

struct AtlasSpriteEntry {
    let uvRect: SIMD4<Float>
    let padding: CGFloat
    let logicalSize: CGSize
}

struct MetalTileRenderPass {
    let drawable: CAMetalDrawable
    let spriteInstances: [SpriteInstance]
    let uiInstances: [SpriteInstance]
    let viewport: ViewportUniforms
}

/// Manages a GPU `MTLTexture` backed by a `ShelfAtlasPacker`.
final class MetalTextureAtlas {
    let device: MTLDevice
    let texture: MTLTexture
    private(set) var packer: ShelfAtlasPacker

    init?(device: MTLDevice, width: Int, height: Int, gutter: Int = 1) {
        self.device = device
        self.packer = ShelfAtlasPacker(width: width, height: height, gutter: gutter)

        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: width,
            height: height,
            mipmapped: false
        )
        desc.usage = [.shaderRead]
        desc.storageMode = device.hasUnifiedMemory ? .shared : .managed
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }
        self.texture = tex
    }

    func reset() {
        packer.reset()
    }

    func uploadRGBA8(bytes: UnsafeRawPointer, width: Int, height: Int, bytesPerRow: Int) -> ShelfAtlasPacker.Region? {
        guard let region = packer.allocate(width: width, height: height) else { return nil }
        let mtlRegion = MTLRegionMake2D(region.x, region.y, width, height)
        texture.replace(region: mtlRegion, mipmapLevel: 0, withBytes: bytes, bytesPerRow: bytesPerRow)
        return region
    }

    func uploadCGContext(
        pixelWidth: Int,
        pixelHeight: Int,
        scale: CGFloat,
        draw: (CGContext) -> Void
    ) -> ShelfAtlasPacker.Region? {
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }
        let bytesPerRow = pixelWidth * 4
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * pixelHeight)
        let ok = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: pixelWidth,
                    height: pixelHeight,
                    bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
                  ) else { return false }
            ctx.clear(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
            if scale != 1 { ctx.scaleBy(x: scale, y: scale) }
            ctx.setShouldAntialias(false)
            draw(ctx)
            return true
        }
        guard ok else { return nil }
        return buffer.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return nil }
            return uploadRGBA8(bytes: base, width: pixelWidth, height: pixelHeight, bytesPerRow: bytesPerRow)
        }
    }
}

/// Shared Metal 2D rendering engine across all desktop displays and the 2.5D home window.
final class MetalEngine {
    static let shared: MetalEngine? = MetalEngine()
    static var isAvailable: Bool { shared != nil }

    enum AtlasPetKey: Hashable {
        indirect case indoor(AtlasPetKey)
        case pet(id: String, hunger: HungerState, surface: BorderSurface, facingPositive: Bool,
                 isHeld: Bool, frame: Int, resting: Bool, sitting: Bool, eyesClosed: Bool,
                 cursorDimmed: Bool, outlined: Bool)
        case desktopPet(PetSpriteKey)
        case petSnowballAura(PetSpriteKey)
        case particle(ParticleKind)
        case cabinZzz
        case cabinAlert
        case cabinAchievementAlert
        case crown
        case badge(BadgeGene)
        case radialButton(PetRadialAction, hovered: Bool, pressed: Bool)
        case laserPen(facingLeft: Bool, pointingUp: Bool)
        case laserDot
        case laserBeam
        case hideBorderSegment(surface: BorderSurface, style: HidePatchStyle, cols: Int, depthCols: Int, phaseOffset: Int, isChristmas: Bool, leftTaper: Bool, rightTaper: Bool)
        case pinballBumper(PinballBumperKind, flashing: Bool)
        case pinballTelegraphArrow
        case cabin(step: Int, scene: CabinScene)
        case cabinWeather(kind: ResolvedWeather, frame: Int, isNight: Bool)
        case atmosphere(DesktopAtmosphereSpriteKey, isNight: Bool)
    }

    enum UIAtlasKey: Hashable {
        case desktopBubble(text: String, scale: Int)
        case nestTag(text: String, scale: Int)
        case radialBadge(text: String, scale: Int)
        case radialTooltip(text: String, scale: Int)
        case hideHud(text: String, helpHovered: Bool, helpPressed: Bool, width: Int, scale: Int)
        case hideEmptyTag(text: String, scale: Int)
        case hideSummaryCard(title: String, detail: String, badge: String, lang: String, hovered: Int, pressed: Int, width: Int, scale: Int)
        case pinballHud(text: String, exitLabel: String, hovered: Bool, pressed: Bool, helpHovered: Bool, helpPressed: Bool, width: Int, scale: Int)
        case pinballPaddle(width: Int, compressionBucket: Int, clutchGlow: Bool, scale: Int)
        case pinballSummaryCard(title: String, detail: String, highlight: String, switchLabel: String, lang: String, hovered: Int, pressed: Int, width: Int, scale: Int)
        case roomBubble(text: String, isSpeech: Bool, isDark: Bool, scale: Int)
        case roomZzz(isDark: Bool, scale: Int)
    }

    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    let spritePipeline: MTLRenderPipelineState
    let roomPipeline: MTLRenderPipelineState
    let spriteAtlas: MetalTextureAtlas
    let uiAtlas: MetalTextureAtlas

    private var petEntries: [AtlasPetKey: AtlasSpriteEntry] = [:]
    private var uiEntries: [UIAtlasKey: AtlasSpriteEntry] = [:]

    private let maxInflight = 3
    private let inflightSemaphore = DispatchSemaphore(value: 3)
    private var spriteRing: [MTLBuffer?] = [nil, nil, nil]
    private var uiRing: [MTLBuffer?] = [nil, nil, nil]
    private var ringIndex = 0
    private var tileSpriteScratch: [SpriteInstance] = []
    private var tileUIScratch: [SpriteInstance] = []

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else {
            return nil
        }
        self.device = device
        self.commandQueue = queue

        do {
            let library = try device.makeLibrary(source: MetalShaders.source, options: nil)
            guard let spriteV = library.makeFunction(name: "spriteVertex"),
                  let spriteF = library.makeFunction(name: "spriteFragment"),
                  let roomV = library.makeFunction(name: "roomFullscreenVertex"),
                  let roomF = library.makeFunction(name: "roomLightingFragment") else {
                return nil
            }

            let spriteDesc = MTLRenderPipelineDescriptor()
            spriteDesc.vertexFunction = spriteV
            spriteDesc.fragmentFunction = spriteF
            spriteDesc.colorAttachments[0].pixelFormat = .bgra8Unorm
            spriteDesc.colorAttachments[0].isBlendingEnabled = true
            spriteDesc.colorAttachments[0].rgbBlendOperation = .add
            spriteDesc.colorAttachments[0].alphaBlendOperation = .add
            spriteDesc.colorAttachments[0].sourceRGBBlendFactor = .one
            spriteDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
            spriteDesc.colorAttachments[0].sourceAlphaBlendFactor = .one
            spriteDesc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
            self.spritePipeline = try device.makeRenderPipelineState(descriptor: spriteDesc)

            let roomDesc = MTLRenderPipelineDescriptor()
            roomDesc.vertexFunction = roomV
            roomDesc.fragmentFunction = roomF
            roomDesc.colorAttachments[0].pixelFormat = .bgra8Unorm
            roomDesc.colorAttachments[0].isBlendingEnabled = false
            self.roomPipeline = try device.makeRenderPipelineState(descriptor: roomDesc)
        } catch {
            return nil
        }

        guard let sAtlas = MetalTextureAtlas(device: device, width: 1024, height: 1024, gutter: 1),
              let uAtlas = MetalTextureAtlas(device: device, width: 1024, height: 512, gutter: 1) else {
            return nil
        }
        self.spriteAtlas = sAtlas
        self.uiAtlas = uAtlas
    }

    // MARK: - Atlas Entry Population

    func spriteEntry(
        for key: AtlasPetKey,
        rows: @autoclosure () -> [String],
        palette: @autoclosure () -> [Character: NSColor],
        stickerOutline: Bool = true,
        indoorShading: Bool = false,
        outlineColor: @autoclosure () -> NSColor = .white,
        connectOutlineCorners: Bool = true,
        bleed: CGFloat = 0,
        override: ((Character) -> NSColor?)? = nil
    ) -> AtlasSpriteEntry? {
        let key = indoorShading ? AtlasPetKey.indoor(key) : key
        if let hit = petEntries[key] { return hit }
        let grid = rows()
        let cols = grid.map(\.count).max() ?? 0
        guard cols > 0, !grid.isEmpty else { return nil }

        let resolvedPalette = palette()
        let resolvedOutlineColor = outlineColor()
        let pad: Int = stickerOutline ? 1 : 0
        let pw = cols + 2 * pad
        let ph = grid.count + 2 * pad

        var region = spriteAtlas.uploadCGContext(pixelWidth: pw, pixelHeight: ph, scale: 1) { ctx in
            ScreenOverlayView.drawGrid(
                grid, palette: resolvedPalette,
                x: CGFloat(pad), y: CGFloat(pad), px: 1,
                stickerOutline: stickerOutline,
                outlineColor: resolvedOutlineColor,
                connectOutlineCorners: connectOutlineCorners,
                pixelBleed: bleed, indoorShading: indoorShading,
                ctx: ctx,
                override: override
            )
        }
        if region == nil {
            spriteAtlas.reset()
            petEntries.removeAll(keepingCapacity: true)
            region = spriteAtlas.uploadCGContext(pixelWidth: pw, pixelHeight: ph, scale: 1) { ctx in
                ScreenOverlayView.drawGrid(
                    grid, palette: resolvedPalette,
                    x: CGFloat(pad), y: CGFloat(pad), px: 1,
                    stickerOutline: stickerOutline,
                    outlineColor: resolvedOutlineColor,
                    connectOutlineCorners: connectOutlineCorners,
                    pixelBleed: bleed, indoorShading: indoorShading,
                    ctx: ctx,
                    override: override
                )
            }
        }
        guard let region else { return nil }
        let entry = AtlasSpriteEntry(
            uvRect: region.uvRect,
            padding: CGFloat(pad),
            logicalSize: CGSize(width: pw, height: ph)
        )
        petEntries[key] = entry
        return entry
    }

    func uiEntry(
        for key: UIAtlasKey,
        logicalSize: CGSize,
        scale: CGFloat,
        draw: (CGContext) -> Void
    ) -> AtlasSpriteEntry? {
        if let hit = uiEntries[key] { return hit }
        let pw = max(1, Int(ceil(logicalSize.width * scale)))
        let ph = max(1, Int(ceil(logicalSize.height * scale)))

        var region = uiAtlas.uploadCGContext(pixelWidth: pw, pixelHeight: ph, scale: scale, draw: draw)
        if region == nil {
            uiAtlas.reset()
            uiEntries.removeAll(keepingCapacity: true)
            region = uiAtlas.uploadCGContext(pixelWidth: pw, pixelHeight: ph, scale: scale, draw: draw)
        }
        guard let region else { return nil }
        let entry = AtlasSpriteEntry(
            uvRect: region.uvRect,
            padding: 0,
            logicalSize: CGSize(width: CGFloat(pw) / scale, height: CGFloat(ph) / scale)
        )
        uiEntries[key] = entry
        return entry
    }

    // MARK: - GPU Rendering

    func renderSprites(
        instances: [SpriteInstance],
        atlasTexture: MTLTexture? = nil,
        viewport: ViewportUniforms,
        clearColor: MTLClearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0),
        to drawable: CAMetalDrawable
    ) {
        inflightSemaphore.wait()
        guard let cmdBuffer = commandQueue.makeCommandBuffer() else {
            inflightSemaphore.signal()
            return
        }
        cmdBuffer.addCompletedHandler { [weak self] _ in
            self?.inflightSemaphore.signal()
        }

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = drawable.texture
        rpd.colorAttachments[0].loadAction = .clear
        rpd.colorAttachments[0].storeAction = .store
        rpd.colorAttachments[0].clearColor = clearColor

        if let encoder = cmdBuffer.makeRenderCommandEncoder(descriptor: rpd) {
            ringIndex = (ringIndex + 1) % maxInflight
            if !instances.isEmpty, let instBuf = writeBuffer(instances, into: &spriteRing, slot: ringIndex) {
                var vp = viewport
                encoder.setRenderPipelineState(spritePipeline)
                encoder.setVertexBuffer(instBuf, offset: 0, index: 0)
                encoder.setVertexBytes(&vp, length: MemoryLayout<ViewportUniforms>.stride, index: 1)
                encoder.setFragmentTexture(atlasTexture ?? spriteAtlas.texture, index: 0)
                encoder.drawPrimitives(
                    type: .triangleStrip,
                    vertexStart: 0,
                    vertexCount: 4,
                    instanceCount: instances.count
                )
            }
            encoder.endEncoding()
        }

        cmdBuffer.present(drawable)
        cmdBuffer.commit()
    }

    /// Renders sprite + optional UI overlays in two ordered instanced batches sharing one render pass.
    func renderLayeredSprites(
        spriteInstances: [SpriteInstance],
        uiInstances: [SpriteInstance],
        viewport: ViewportUniforms,
        clearColor: MTLClearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0),
        to drawable: CAMetalDrawable
    ) {
        inflightSemaphore.wait()
        guard let cmdBuffer = commandQueue.makeCommandBuffer() else {
            inflightSemaphore.signal()
            return
        }
        cmdBuffer.addCompletedHandler { [weak self] _ in
            self?.inflightSemaphore.signal()
        }

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = drawable.texture
        rpd.colorAttachments[0].loadAction = .clear
        rpd.colorAttachments[0].storeAction = .store
        rpd.colorAttachments[0].clearColor = clearColor

        if let encoder = cmdBuffer.makeRenderCommandEncoder(descriptor: rpd) {
            encodeSpritePasses(
                encoder: encoder,
                spriteInstances: spriteInstances,
                uiInstances: uiInstances,
                viewport: viewport
            )
            encoder.endEncoding()
        }

        cmdBuffer.present(drawable)
        cmdBuffer.commit()
    }

    /// Renders multiple desktop tile passes in a single shared command buffer submission.
    func renderTilePasses(
        _ passes: [MetalTileRenderPass],
        clearColor: MTLClearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
    ) {
        guard !passes.isEmpty else { return }
        inflightSemaphore.wait()
        guard let cmdBuffer = commandQueue.makeCommandBuffer() else {
            inflightSemaphore.signal()
            return
        }
        cmdBuffer.addCompletedHandler { [weak self] _ in
            self?.inflightSemaphore.signal()
        }

        tileSpriteScratch.removeAll(keepingCapacity: true)
        tileUIScratch.removeAll(keepingCapacity: true)
        var ranges: [(spriteOffset: Int, spriteCount: Int, uiOffset: Int, uiCount: Int)] = []
        ranges.reserveCapacity(passes.count)
        for pass in passes {
            let sOff = tileSpriteScratch.count
            tileSpriteScratch.append(contentsOf: pass.spriteInstances)
            let sCnt = pass.spriteInstances.count
            let uOff = tileUIScratch.count
            tileUIScratch.append(contentsOf: pass.uiInstances)
            let uCnt = pass.uiInstances.count
            ranges.append((sOff, sCnt, uOff, uCnt))
        }

        ringIndex = (ringIndex + 1) % maxInflight
        let spriteBuf = tileSpriteScratch.isEmpty ? nil : writeBuffer(tileSpriteScratch, into: &spriteRing, slot: ringIndex)
        let uiBuf = tileUIScratch.isEmpty ? nil : writeBuffer(tileUIScratch, into: &uiRing, slot: ringIndex)
        let instStride = MemoryLayout<SpriteInstance>.stride

        for i in 0..<passes.count {
            let pass = passes[i]
            let r = ranges[i]
            let rpd = MTLRenderPassDescriptor()
            rpd.colorAttachments[0].texture = pass.drawable.texture
            rpd.colorAttachments[0].loadAction = .clear
            rpd.colorAttachments[0].storeAction = .store
            rpd.colorAttachments[0].clearColor = clearColor

            if let encoder = cmdBuffer.makeRenderCommandEncoder(descriptor: rpd) {
                var vp = pass.viewport
                encoder.setRenderPipelineState(spritePipeline)
                encoder.setVertexBytes(&vp, length: MemoryLayout<ViewportUniforms>.stride, index: 1)

                if r.spriteCount > 0, let spriteBuf {
                    encoder.setVertexBuffer(spriteBuf, offset: r.spriteOffset * instStride, index: 0)
                    encoder.setFragmentTexture(spriteAtlas.texture, index: 0)
                    encoder.drawPrimitives(
                        type: .triangleStrip,
                        vertexStart: 0,
                        vertexCount: 4,
                        instanceCount: r.spriteCount
                    )
                }
                if r.uiCount > 0, let uiBuf {
                    encoder.setVertexBuffer(uiBuf, offset: r.uiOffset * instStride, index: 0)
                    encoder.setFragmentTexture(uiAtlas.texture, index: 0)
                    encoder.drawPrimitives(
                        type: .triangleStrip,
                        vertexStart: 0,
                        vertexCount: 4,
                        instanceCount: r.uiCount
                    )
                }
                encoder.endEncoding()
            }
            cmdBuffer.present(pass.drawable)
        }

        cmdBuffer.commit()
    }

    func encodeSpritePasses(
        encoder: MTLRenderCommandEncoder,
        spriteInstances: [SpriteInstance],
        uiInstances: [SpriteInstance],
        viewport: ViewportUniforms
    ) {
        ringIndex = (ringIndex + 1) % maxInflight
        var vp = viewport
        encoder.setRenderPipelineState(spritePipeline)
        encoder.setVertexBytes(&vp, length: MemoryLayout<ViewportUniforms>.stride, index: 1)

        if !spriteInstances.isEmpty, let buf = writeBuffer(spriteInstances, into: &spriteRing, slot: ringIndex) {
            encoder.setVertexBuffer(buf, offset: 0, index: 0)
            encoder.setFragmentTexture(spriteAtlas.texture, index: 0)
            encoder.drawPrimitives(
                type: .triangleStrip,
                vertexStart: 0,
                vertexCount: 4,
                instanceCount: spriteInstances.count
            )
        }
        if !uiInstances.isEmpty, let buf = writeBuffer(uiInstances, into: &uiRing, slot: ringIndex) {
            encoder.setVertexBuffer(buf, offset: 0, index: 0)
            encoder.setFragmentTexture(uiAtlas.texture, index: 0)
            encoder.drawPrimitives(
                type: .triangleStrip,
                vertexStart: 0,
                vertexCount: 4,
                instanceCount: uiInstances.count
            )
        }
    }

    func renderSpritesOffscreen(
        spriteInstances: [SpriteInstance],
        uiInstances: [SpriteInstance] = [],
        viewport: ViewportUniforms,
        clearColor: MTLClearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
    ) -> CGImage? {
        inflightSemaphore.wait()
        defer { inflightSemaphore.signal() }

        let pxW = max(1, Int(ceil(viewport.viewportSize.x * viewport.backingScale)))
        let pxH = max(1, Int(ceil(viewport.viewportSize.y * viewport.backingScale)))
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: pxW,
            height: pxH,
            mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = device.hasUnifiedMemory ? .shared : .managed
        guard let targetTex = device.makeTexture(descriptor: desc),
              let cmdBuffer = commandQueue.makeCommandBuffer() else {
            return nil
        }

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = targetTex
        rpd.colorAttachments[0].loadAction = .clear
        rpd.colorAttachments[0].storeAction = .store
        rpd.colorAttachments[0].clearColor = clearColor

        if let encoder = cmdBuffer.makeRenderCommandEncoder(descriptor: rpd) {
            encodeSpritePasses(
                encoder: encoder,
                spriteInstances: spriteInstances,
                uiInstances: uiInstances,
                viewport: viewport
            )
            encoder.endEncoding()
        }

        #if arch(x86_64)
        if targetTex.storageMode == .managed, let blit = cmdBuffer.makeBlitCommandEncoder() {
            blit.synchronize(resource: targetTex)
            blit.endEncoding()
        }
        #endif
        cmdBuffer.commit()
        cmdBuffer.waitUntilCompleted()
        return Self.cgImage(fromBGRA8Texture: targetTex)
    }

    func renderRoomFrame(
        baseTexture: MTLTexture,
        maskTexture: MTLTexture,
        uniforms: RoomLightingUniforms,
        spriteInstances: [SpriteInstance],
        uiInstances: [SpriteInstance],
        viewport: ViewportUniforms,
        to drawable: CAMetalDrawable
    ) {
        inflightSemaphore.wait()
        guard let cmdBuffer = commandQueue.makeCommandBuffer() else {
            inflightSemaphore.signal()
            return
        }
        cmdBuffer.addCompletedHandler { [weak self] _ in
            self?.inflightSemaphore.signal()
        }

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = drawable.texture
        rpd.colorAttachments[0].loadAction = .dontCare
        rpd.colorAttachments[0].storeAction = .store

        if let encoder = cmdBuffer.makeRenderCommandEncoder(descriptor: rpd) {
            var u = uniforms
            encoder.setRenderPipelineState(roomPipeline)
            encoder.setFragmentTexture(baseTexture, index: 0)
            encoder.setFragmentTexture(maskTexture, index: 1)
            encoder.setFragmentBytes(&u, length: MemoryLayout<RoomLightingUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

            encodeSpritePasses(
                encoder: encoder,
                spriteInstances: spriteInstances,
                uiInstances: uiInstances,
                viewport: viewport
            )
            encoder.endEncoding()
        }

        cmdBuffer.present(drawable)
        cmdBuffer.commit()
    }

    func renderRoomOffscreen(
        baseTexture: MTLTexture,
        maskTexture: MTLTexture,
        uniforms: RoomLightingUniforms,
        spriteInstances: [SpriteInstance],
        uiInstances: [SpriteInstance],
        viewport: ViewportUniforms
    ) -> CGImage? {
        inflightSemaphore.wait()
        defer { inflightSemaphore.signal() }

        let pxW = max(1, Int(ceil(viewport.viewportSize.x * viewport.backingScale)))
        let pxH = max(1, Int(ceil(viewport.viewportSize.y * viewport.backingScale)))
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: pxW,
            height: pxH,
            mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = device.hasUnifiedMemory ? .shared : .managed
        guard let targetTex = device.makeTexture(descriptor: desc),
              let cmdBuffer = commandQueue.makeCommandBuffer() else {
            return nil
        }

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = targetTex
        rpd.colorAttachments[0].loadAction = .dontCare
        rpd.colorAttachments[0].storeAction = .store

        if let encoder = cmdBuffer.makeRenderCommandEncoder(descriptor: rpd) {
            var u = uniforms
            encoder.setRenderPipelineState(roomPipeline)
            encoder.setFragmentTexture(baseTexture, index: 0)
            encoder.setFragmentTexture(maskTexture, index: 1)
            encoder.setFragmentBytes(&u, length: MemoryLayout<RoomLightingUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

            encodeSpritePasses(
                encoder: encoder,
                spriteInstances: spriteInstances,
                uiInstances: uiInstances,
                viewport: viewport
            )
            encoder.endEncoding()
        }

        #if arch(x86_64)
        if targetTex.storageMode == .managed, let blit = cmdBuffer.makeBlitCommandEncoder() {
            blit.synchronize(resource: targetTex)
            blit.endEncoding()
        }
        #endif
        cmdBuffer.commit()
        cmdBuffer.waitUntilCompleted()
        return Self.cgImage(fromBGRA8Texture: targetTex)
    }

    static func cgImage(fromBGRA8Texture tex: MTLTexture) -> CGImage? {
        let w = tex.width
        let h = tex.height
        let bytesPerRow = w * 4
        var bytes = [UInt8](repeating: 0, count: bytesPerRow * h)
        bytes.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return }
            tex.getBytes(base, bytesPerRow: bytesPerRow, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        }
        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            width: w,
            height: h,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    private func writeBuffer(_ instances: [SpriteInstance], into ring: inout [MTLBuffer?], slot: Int) -> MTLBuffer? {
        let byteCount = instances.count * MemoryLayout<SpriteInstance>.stride
        if ring[slot] == nil || (ring[slot]?.length ?? 0) < byteCount {
            let cap = max(byteCount, 256 * MemoryLayout<SpriteInstance>.stride)
            ring[slot] = device.makeBuffer(
                length: cap,
                options: device.hasUnifiedMemory ? .storageModeShared : .storageModeManaged
            )
        }
        guard let buf = ring[slot] else { return nil }
        instances.withUnsafeBytes { raw in
            if let src = raw.baseAddress {
                memcpy(buf.contents(), src, byteCount)
            }
        }
        #if arch(x86_64)
        if buf.storageMode == .managed {
            buf.didModifyRange(0..<byteCount)
        }
        #endif
        return buf
    }
}
