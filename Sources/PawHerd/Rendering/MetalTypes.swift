import AppKit
import Foundation
import simd

/// 64-byte aligned GPU instance payload matching MSL `SpriteInstance`.
struct SpriteInstance {
    /// Screen-local `(x, y, width, height)` in points (bottom-left origin, Y-up).
    var destRect: SIMD4<Float>
    /// Normalized atlas `(u0, v0, uWidth, vHeight)` in `[0, 1]`.
    var uvRect: SIMD4<Float>
    /// Linear/sRGB `(r, g, b, alpha)` color modulation.
    var tint: SIMD4<Float>
    /// `(filterMode: 0=nearest/1=linear, solidMode: 0=textured/1=solid/2=roundedRect, cornerRadiusPt, unused)`.
    var flags: SIMD4<Float>

    init(
        destRect: SIMD4<Float>,
        uvRect: SIMD4<Float>,
        tint: SIMD4<Float>,
        flags: SIMD4<Float> = SIMD4<Float>(0, 0, 0, 0)
    ) {
        self.destRect = destRect
        self.uvRect = uvRect
        self.tint = tint
        self.flags = flags
    }
}

/// 16-byte aligned viewport uniform matching MSL `ViewportUniforms`.
struct ViewportUniforms {
    var viewportSize: SIMD2<Float>
    var backingScale: Float
    var time: Float
}

/// 224-byte aligned 2.5D room lighting & weather uniform matching MSL `RoomLightingUniforms`.
struct RoomLightingUniforms {
    /// `(gridW, gridH, cx, topY)`
    var gridMetrics: SIMD4<Float>
    /// `(halfW, isoSlope, elapsed, isDark)`
    var roomParams: SIMD4<Float>
    var skyTop: SIMD4<Float>
    var skyMid: SIMD4<Float>
    var skyBottom: SIMD4<Float>
    /// `(sunAlpha, sunV, sunZ, 0)`
    var sunParams: SIMD4<Float>
    var sunColor: SIMD4<Float>
    /// `(moonAlpha, moonV, moonZ, starAlpha)`
    var nightSkyParams: SIMD4<Float>
    /// `(cloudAlpha, cloudShiftV, rayReachU, raySkewV)`
    var rayParams: SIMD4<Float>
    /// `(r, g, b, strength)`
    var floorPatch: SIMD4<Float>
    /// `(r, g, b, strength)`
    var shaft: SIMD4<Float>
    /// `(lampGlowStrength, doorGlowStrength, showDustMotes, weatherKindFloat)`
    var envFlags: SIMD4<Float>
    /// `(weatherIntensity, windowHovered, propTintR, propTintG)`
    var weatherParams: SIMD4<Float>
    /// `(propTintB, 0, 0, prelit room)`
    var propParams: SIMD4<Float>

    init(
        lighting: RoomTimeLighting,
        gridW: Int,
        gridH: Int,
        cx: Double,
        topY: Double,
        halfW: Double,
        isoSlope: Double,
        elapsed: Double,
        isDark: Bool,
        windowHovered: Bool
    ) {
        let weatherKind: Float
        switch lighting.weather.kind {
        case .sunny: weatherKind = 0
        case .rain: weatherKind = 1
        case .wind: weatherKind = 2
        case .snow: weatherKind = 3
        }

        self.gridMetrics = SIMD4<Float>(Float(gridW), Float(gridH), Float(cx), Float(topY))
        self.roomParams = SIMD4<Float>(Float(halfW), Float(isoSlope), Float(elapsed), isDark ? 1 : 0)
        self.skyTop = Self.srgbVector(lighting.skyTop)
        self.skyMid = Self.srgbVector(lighting.skyMid)
        self.skyBottom = Self.srgbVector(lighting.skyBottom)
        self.sunParams = SIMD4<Float>(Float(lighting.sunAlpha), Float(lighting.sunV), Float(lighting.sunZ), 0)
        self.sunColor = Self.srgbVector(lighting.sunColor)
        self.nightSkyParams = SIMD4<Float>(
            Float(lighting.moonAlpha),
            Float(lighting.moonV),
            Float(lighting.moonZ),
            Float(lighting.starAlpha)
        )
        self.rayParams = SIMD4<Float>(
            Float(lighting.cloudAlpha),
            Float(lighting.cloudShiftV),
            Float(lighting.rayReachU),
            Float(lighting.raySkewV)
        )
        self.floorPatch = SIMD4<Float>(
            Float(lighting.floorPatchR),
            Float(lighting.floorPatchG),
            Float(lighting.floorPatchB),
            Float(lighting.floorPatchStrength)
        )
        self.shaft = SIMD4<Float>(
            Float(lighting.shaftR),
            Float(lighting.shaftG),
            Float(lighting.shaftB),
            Float(lighting.shaftStrength)
        )
        self.envFlags = SIMD4<Float>(
            Float(lighting.lampGlowStrength),
            Float(lighting.doorGlowStrength),
            lighting.showDustMotes ? 1 : 0,
            weatherKind
        )
        self.weatherParams = SIMD4<Float>(
            Float(lighting.weather.intensity),
            windowHovered ? 1 : 0,
            Float(lighting.propTintR),
            Float(lighting.propTintG)
        )
        self.propParams = SIMD4<Float>(Float(lighting.propTintB), 0, 0,
                                       RoomScene.usesArtwork && gridW >= RoomScene.width && gridH >= RoomScene.height ? 1 : 0)
    }

    static func srgbVector(_ color: NSColor) -> SIMD4<Float> {
        let c = color.usingColorSpace(.sRGB) ?? color
        return SIMD4<Float>(
            Float(c.redComponent),
            Float(c.greenComponent),
            Float(c.blueComponent),
            Float(c.alphaComponent)
        )
    }
}

/// Pure-Swift 2D shelf bin packer for texture atlases.
struct ShelfAtlasPacker {
    struct Region: Equatable {
        let x: Int
        let y: Int
        let width: Int
        let height: Int
        let uvRect: SIMD4<Float>
    }

    private struct Shelf {
        let y: Int
        let height: Int
        var cursorX: Int
    }

    let width: Int
    let height: Int
    let gutter: Int

    private var shelves: [Shelf] = []
    private var nextShelfY: Int = 0
    private(set) var usedPixelArea: Int = 0
    private(set) var allocationCount: Int = 0

    init(width: Int, height: Int, gutter: Int = 1) {
        self.width = max(1, width)
        self.height = max(1, height)
        self.gutter = max(0, gutter)
    }

    var utilization: Double {
        Double(usedPixelArea) / Double(width * height)
    }

    mutating func reset() {
        shelves.removeAll(keepingCapacity: true)
        nextShelfY = 0
        usedPixelArea = 0
        allocationCount = 0
    }

    mutating func allocate(width w: Int, height h: Int) -> Region? {
        guard w > 0, h > 0, w <= width, h <= height else { return nil }

        // First-fit across existing shelves with matching/taller height
        for idx in shelves.indices {
            if h <= shelves[idx].height && shelves[idx].cursorX + w <= width {
                let x = shelves[idx].cursorX
                let y = shelves[idx].y
                shelves[idx].cursorX = min(width, x + w + gutter)
                return finishRegion(x: x, y: y, w: w, h: h)
            }
        }

        // Open a new shelf
        guard nextShelfY + h <= height else { return nil }
        let shelfY = nextShelfY
        let nextX = min(width, w + gutter)
        shelves.append(Shelf(y: shelfY, height: h, cursorX: nextX))
        nextShelfY = min(height, shelfY + h + gutter)
        return finishRegion(x: 0, y: shelfY, w: w, h: h)
    }

    private mutating func finishRegion(x: Int, y: Int, w: Int, h: Int) -> Region {
        usedPixelArea += w * h
        allocationCount += 1
        let invW = 1.0 / Float(width)
        let invH = 1.0 / Float(height)
        let uv = SIMD4<Float>(
            Float(x) * invW,
            Float(y) * invH,
            Float(w) * invW,
            Float(h) * invH
        )
        return Region(x: x, y: y, width: w, height: h, uvRect: uv)
    }
}

/// Zero-allocation reusable instance batcher with incremental FNV-1a dirty signature.
struct SpriteBatchBuffer {
    private static let fnvOffset: UInt64 = 14_695_981_039_346_656_037
    private static let fnvPrime: UInt64 = 1_099_511_628_211

    private(set) var instances: [SpriteInstance] = []
    private(set) var frameSignature: UInt64 = fnvOffset

    init(initialCapacity: Int = 256) {
        instances.reserveCapacity(initialCapacity)
    }

    mutating func beginFrame() {
        instances.removeAll(keepingCapacity: true)
        frameSignature = Self.fnvOffset
    }

    mutating func append(_ instance: SpriteInstance) {
        instances.append(instance)
        hashSIMD4(instance.destRect)
        hashSIMD4(instance.uvRect)
        hashSIMD4(instance.tint)
        hashSIMD4(instance.flags)
    }

    mutating func appendTexturedQuad(
        destRect: CGRect,
        uvRect: SIMD4<Float>,
        tint: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1),
        filterLinear: Bool = false
    ) {
        append(SpriteInstance(
            destRect: SIMD4<Float>(
                Float(destRect.minX),
                Float(destRect.minY),
                Float(destRect.width),
                Float(destRect.height)
            ),
            uvRect: uvRect,
            tint: tint,
            flags: SIMD4<Float>(filterLinear ? 1 : 0, 0, 0, 0)
        ))
    }

    mutating func appendSolidRect(destRect: CGRect, color: SIMD4<Float>) {
        append(SpriteInstance(
            destRect: SIMD4<Float>(
                Float(destRect.minX),
                Float(destRect.minY),
                Float(destRect.width),
                Float(destRect.height)
            ),
            uvRect: .zero,
            tint: color,
            flags: SIMD4<Float>(0, 1, 0, 0)
        ))
    }

    mutating func appendRoundedRect(destRect: CGRect, color: SIMD4<Float>, cornerRadius: CGFloat) {
        append(SpriteInstance(
            destRect: SIMD4<Float>(
                Float(destRect.minX),
                Float(destRect.minY),
                Float(destRect.width),
                Float(destRect.height)
            ),
            uvRect: .zero,
            tint: color,
            flags: SIMD4<Float>(0, 2, Float(cornerRadius), 0)
        ))
    }

    @inline(__always)
    private mutating func hashSIMD4(_ v: SIMD4<Float>) {
        frameSignature = (frameSignature ^ UInt64(v.x.bitPattern)) &* Self.fnvPrime
        frameSignature = (frameSignature ^ UInt64(v.y.bitPattern)) &* Self.fnvPrime
        frameSignature = (frameSignature ^ UInt64(v.z.bitPattern)) &* Self.fnvPrime
        frameSignature = (frameSignature ^ UInt64(v.w.bitPattern)) &* Self.fnvPrime
    }
}

/// Shared interface for CoreGraphics (`ScreenOverlayView`) and Metal (`MetalOverlayView`) desktop overlays.
protocol DesktopOverlayPresenting: AnyObject {
    var overlayView: NSView { get }
    func renderFrame()
    func collectTilePasses(into passes: inout [MetalTileRenderPass])
}

extension DesktopOverlayPresenting {
    func collectTilePasses(into passes: inout [MetalTileRenderPass]) {
        renderFrame()
    }
}
