import AppKit
import CoreGraphics
import Foundation
import Metal
import QuartzCore

/// Pure-Swift builder for the 2.5D room's static geometry (`basePixels`) and dynamic region masks (`maskPixels`).
/// Rebuilt only when room dimensions, day/night mode, or door footprints change — never on time/weather updates.
enum RoomStaticGeometryBuilder {
    struct Key: Equatable {
        let gridW: Int
        let gridH: Int
        let isDark: Bool
        let showFootprints: Bool
    }

    struct Buffers {
        let key: Key
        let basePixels: [UInt32]
        let maskPixels: [UInt32]
    }

    struct Metrics {
        let gridW: Int
        let gridH: Int
        let cx: Double
        let topY: Double
        let halfW: Double
        let isoSlope: Double

        func project(u: Double, v: Double, z: Double = 0) -> (x: Double, y: Double) {
            let x = cx + (u - v) * halfW
            let y = topY + (u + v) * (halfW * isoSlope) - z
            return (x, y)
        }
    }

    // Mask bitflags in RGBA8888 (little-endian: R=bits0..7, G=bits8..15, B=bits16..23, A=bits24..31)
    private static let maskWindowGlass: UInt32 = 0x0000_00FF // R = 255
    private static let maskFloorOrRug: UInt32  = 0x0000_FF00 // G = 255
    private static let maskProp: UInt32        = 0x00FF_0000 // B = 255
    private static let maskLampShade: UInt32   = 0xFF00_0000 // A = 255

    static func pack(_ color: NSColor) -> UInt32 {
        let c = color.usingColorSpace(.sRGB) ?? color
        let r = UInt32(max(0, min(255, Int((c.redComponent * 255).rounded()))))
        let g = UInt32(max(0, min(255, Int((c.greenComponent * 255).rounded()))))
        let b = UInt32(max(0, min(255, Int((c.blueComponent * 255).rounded()))))
        let a = UInt32(max(0, min(255, Int((c.alphaComponent * 255).rounded()))))
        return (a << 24) | (b << 16) | (g << 8) | r
    }

    static func build(
        m: Metrics,
        palette p: PixelPalette,
        showFootprints: Bool
    ) -> Buffers {
        let count = m.gridW * m.gridH
        var base = [UInt32](repeating: pack(p.roomFrameBg), count: count)
        var mask = [UInt32](repeating: 0, count: count)

        @inline(__always)
        func setPixel(_ x: Int, _ y: Int, color: UInt32) {
            guard x >= 0, x < m.gridW, y >= 0, y < m.gridH else { return }
            base[y * m.gridW + x] = color
        }

        @inline(__always)
        func setMask(_ x: Int, _ y: Int, bits: UInt32) {
            guard x >= 0, x < m.gridW, y >= 0, y < m.gridH else { return }
            mask[y * m.gridW + x] = bits
        }

        @inline(__always)
        func darkenPixel(_ x: Int, _ y: Int, factor: CGFloat) {
            guard x >= 0, x < m.gridW, y >= 0, y < m.gridH else { return }
            let f = max(0, min(1, factor))
            let idx = y * m.gridW + x
            let dst = base[idx]
            let rr = UInt32(max(0, min(255, Int((CGFloat(dst & 0xFF) * f).rounded()))))
            let rg = UInt32(max(0, min(255, Int((CGFloat((dst >> 8) & 0xFF) * f).rounded()))))
            let rb = UInt32(max(0, min(255, Int((CGFloat((dst >> 16) & 0xFF) * f).rounded()))))
            base[idx] = (0xFF << 24) | (rb << 16) | (rg << 8) | rr
        }

        let wallLMain = pack(p.wallMain)
        let wallLShade = pack(p.wallShade)
        let wallRMain = pack(p.wallRightMain)
        let wallRShade = pack(p.wallRightShade)
        let baseboardCol = pack(p.baseboard)
        let baseboardHi = pack(p.baseboard.blended(withFraction: 0.18, of: .white) ?? p.baseboard)
        let borderCol = pack(p.border)

        let fLight = pack(p.floorLight)
        let fMid = pack(p.floorMid)
        let fDark = pack(p.floorDark)
        let fSeam = pack(p.floorSeam)
        let fHi = pack(p.floorLight.blended(withFraction: 0.14, of: .white) ?? p.floorLight)
        let slabL = pack(p.floorEdgeLight)
        let slabR = pack(p.floorEdgeDark)

        let rOuter = pack(p.rugOuter)
        let rInner = pack(p.rugInner)
        let rTrim = pack(p.rugTrim)
        let rAccent = pack(p.rugAccent)

        // 1. Walls & Baseboard
        for x in 0..<m.gridW {
            let dx = Double(x) - m.cx
            let floorY = m.topY + abs(dx) * m.isoSlope
            let yFloor = Int(floor(floorY))
            let isLeft = Double(x) < m.cx

            for y in 0...min(m.gridH - 1, yFloor) {
                if y >= yFloor - 5 && y <= yFloor {
                    if y == yFloor - 5 || y == yFloor {
                        setPixel(x, y, color: borderCol)
                    } else if y == yFloor - 4 {
                        setPixel(x, y, color: baseboardHi)
                    } else {
                        setPixel(x, y, color: baseboardCol)
                    }
                } else {
                    let nearCorner = abs(dx) < 8
                    setPixel(x, y, color: isLeft ? (nearCorner ? wallLShade : wallLMain) : (nearCorner ? wallRShade : wallRMain))
                    if p.isDark {
                        let edgeT = abs(dx) / m.halfW
                        if edgeT > 0.75 {
                            darkenPixel(x, y, factor: 1.0 - CGFloat((edgeT - 0.75) * 0.55))
                        }
                        if y < 18 {
                            darkenPixel(x, y, factor: 0.84 + CGFloat(y) / 18.0 * 0.16)
                        }
                    }
                }
            }
        }

        // Corner vertical seam
        let cornerCol = pack(p.isDark ? p.border : p.wallRightShade.blended(withFraction: 0.25, of: p.border) ?? p.border)
        let cornerX = Int(m.cx.rounded())
        for y in 0...Int(m.topY.rounded()) {
            setPixel(cornerX, y, color: cornerCol)
        }

        // 2. Floor Planks + Rug (tagged with maskFloorOrRug)
        let isoYScale = m.halfW * m.isoSlope
        for y in 0..<m.gridH {
            for x in 0..<m.gridW {
                let a = (Double(x) - m.cx) / m.halfW
                let b = (Double(y) - m.topY) / isoYScale
                let u = 0.5 * (a + b)
                let v = 0.5 * (b - a)
                guard u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0 else { continue }

                setMask(x, y, bits: maskFloorOrRug)

                let plankF = v * 14.0
                let plankIdx = Int(floor(plankF))
                let plankFrac = plankF - Double(plankIdx)
                let jointOffset = Double((plankIdx * 41) % 100) / 100.0
                let uShifted = u * 2.2 + jointOffset
                let uFrac = uShifted - floor(uShifted)

                if plankFrac < 0.065 || uFrac < 0.018 {
                    setPixel(x, y, color: fSeam)
                } else if plankFrac < 0.125 && !p.isDark {
                    setPixel(x, y, color: fHi)
                } else {
                    let tone = plankIdx % 3
                    var col = tone == 0 ? fLight : (tone == 1 ? fMid : fDark)
                    if (Int(u * 130) + plankIdx * 7) % 23 == 0 && plankFrac > 0.32 && plankFrac < 0.68 {
                        col = fDark
                    }
                    setPixel(x, y, color: col)
                }

                if u < 0.045 || v < 0.045 {
                    let ao = min(u, v) / 0.045
                    darkenPixel(x, y, factor: 0.78 + CGFloat(ao) * 0.22)
                }
                if u >= 0.22 && u <= 0.794 && v >= 0.22 && v <= 0.794 && !(u <= 0.78 && v <= 0.78) {
                    darkenPixel(x, y, factor: p.isDark ? 0.62 : 0.74)
                }

                if u >= 0.22 && u <= 0.78 && v >= 0.22 && v <= 0.78 {
                    let edgeU = min(u - 0.22, 0.78 - u)
                    let edgeV = min(v - 0.22, 0.78 - v)
                    let edge = min(edgeU, edgeV)
                    if edge < 0.009 {
                        setPixel(x, y, color: rTrim)
                    } else if edge < 0.018 {
                        setPixel(x, y, color: rInner)
                    } else if edge < 0.064 {
                        let gu = Int(floor((u - 0.22) * 86))
                        let gv = Int(floor((v - 0.22) * 86))
                        let pat = ((gu + gv) % 4 == 0) || ((gu - gv) % 4 == 0)
                        setPixel(x, y, color: pat ? rTrim : rOuter)
                    } else if edge < 0.074 {
                        setPixel(x, y, color: rTrim)
                    } else {
                        let weave = ((x + y * 2) % 9 == 0)
                        setPixel(x, y, color: weave ? rAccent : rInner)
                    }
                }
            }
        }

        // Rug tassels
        for step in stride(from: 0.235, through: 0.765, by: 0.026) {
            for k in 0..<3 {
                let du = 0.005 * Double(k + 1)
                let p1 = m.project(u: 0.22 - du, v: step)
                let p2 = m.project(u: 0.78 + du, v: step)
                setPixel(Int(p1.x.rounded()), Int(p1.y.rounded()), color: k == 2 ? rOuter : rInner)
                setPixel(Int(p2.x.rounded()), Int(p2.y.rounded()), color: k == 2 ? rOuter : rInner)
            }
        }

        // 3. 3D Floor Slab
        let slabDepth = 11
        let leftCorner = m.project(u: 0, v: 1)
        let rightCorner = m.project(u: 1, v: 0)
        let frontCorner = m.project(u: 1, v: 1)
        for x in 0..<m.gridW {
            let isLeftSlab = Double(x) <= frontCorner.x
            let topEdgeY: Double
            if isLeftSlab {
                let t = Double(x) / max(1, frontCorner.x)
                topEdgeY = leftCorner.y + t * (frontCorner.y - leftCorner.y)
            } else {
                let t = (Double(x) - frontCorner.x) / max(1, rightCorner.x - frontCorner.x)
                topEdgeY = frontCorner.y + t * (rightCorner.y - frontCorner.y)
            }
            let sy0 = Int(topEdgeY.rounded())
            if sy0 >= m.gridH { continue }
            for dy in 0...slabDepth {
                let py = sy0 + dy
                if py >= m.gridH { break }
                if dy == 0 || dy == slabDepth {
                    setPixel(x, py, color: borderCol)
                } else if dy == 1 {
                    setPixel(x, py, color: isLeftSlab ? fMid : fDark)
                } else {
                    let seam = (x % 18 == 0)
                    setPixel(x, py, color: seam ? borderCol : (isLeftSlab ? slabL : slabR))
                }
            }
        }

        // 4. Window Frame & Glass Mask
        let v0 = 0.44, v1 = 0.74
        let z0 = 26.0, z1 = 72.0
        let xStart = Int(m.project(u: 0, v: v1).x.rounded())
        let xEnd = Int(m.project(u: 0, v: v0).x.rounded())
        let frameCol = pack(p.windowFrame)
        let frameDark = pack(p.windowFrameDark)
        let frameHi = pack(p.windowFrame.blended(withFraction: 0.22, of: .white) ?? p.windowFrame)

        for x in xStart...xEnd {
            let v = (m.cx - Double(x)) / m.halfW
            let floorY = m.topY + v * isoYScale
            let yTop = Int((floorY - z1).rounded())
            let yBot = Int((floorY - z0).rounded())
            let vNorm = (v - v0) / (v1 - v0)
            let isBorderX = (x == xStart || x == xEnd)
            let isFrameX = (x <= xStart + 3 || x >= xEnd - 3)
            let isRecessX = (x > xEnd - 6 && x < xEnd - 3)
            let isMullionX = abs(vNorm - 0.5) < 0.032

            for y in max(0, yTop)...min(m.gridH - 1, yBot) {
                let z = floorY - Double(y)
                let zNorm = max(0.0, min(1.0, (z - z0) / (z1 - z0)))
                let isBorderZ = (y == yTop || y == yBot)
                let isFrameZ = (z <= z0 + 3.0 || z >= z1 - 3.0)
                let isMullionZ = abs(zNorm - 0.5) < 0.045

                if isBorderX || isBorderZ {
                    setPixel(x, y, color: borderCol)
                } else if isFrameX || isFrameZ || isMullionX || isMullionZ {
                    setPixel(x, y, color: (isFrameZ && z < z0 + 3.0) ? frameDark : frameCol)
                } else if isRecessX {
                    setPixel(x, y, color: frameDark)
                } else {
                    setMask(x, y, bits: maskWindowGlass)
                }
            }
            for sy in 1...4 {
                let col = sy == 4 ? borderCol : (sy == 1 ? frameHi : (sy == 2 ? frameCol : frameDark))
                setPixel(x, yBot + sy, color: col)
            }
            for sh in 5...8 {
                darkenPixel(x, yBot + sh, factor: 0.88 + CGFloat(sh - 5) * 0.03)
            }
        }

        // 5. Door & Footprints
        let du0 = 0.64, du1 = 0.80
        let dz1 = 54.0
        let dxStart = Int(m.project(u: du0, v: 0).x.rounded())
        let dxEnd = Int(m.project(u: du1, v: 0).x.rounded())
        let dFrame = pack(p.doorFrame)
        let dWood = pack(p.doorWood)
        let dWoodDark = pack(p.doorWoodDark)
        let dKnob = pack(p.doorKnob)

        for x in dxStart...dxEnd {
            let u = (Double(x) - m.cx) / m.halfW
            let floorY = m.topY + u * isoYScale
            let yTop = Int((floorY - dz1).rounded())
            let yBot = Int(floorY.rounded())
            let uNorm = (u - du0) / (du1 - du0)
            let isBorderX = (x == dxStart || x == dxEnd)
            let isFrameX = (x <= dxStart + 2 || x >= dxEnd - 2)
            for y in max(0, yTop)...min(m.gridH - 1, yBot) {
                let z = floorY - Double(y)
                let isBorderZ = (y == yTop || y == yBot)
                let isFrameZ = (z >= dz1 - 3.0)
                if isBorderX || isBorderZ {
                    setPixel(x, y, color: borderCol)
                } else if isFrameX || isFrameZ {
                    setPixel(x, y, color: dFrame)
                } else {
                    let groove = abs(uNorm - 0.34) < 0.032 || abs(uNorm - 0.66) < 0.032
                    let recess = (z > dz1 - 5.5 || x == dxStart + 3)
                    setPixel(x, y, color: (groove || recess) ? dWoodDark : dWood)
                }
            }
        }
        let kp = m.project(u: 0.76, v: 0, z: 22)
        let kx = Int(kp.x.rounded()), ky = Int(kp.y.rounded())
        setPixel(kx, ky, color: borderCol); setPixel(kx + 1, ky, color: dKnob)
        setPixel(kx, ky + 1, color: dKnob); setPixel(kx + 1, ky + 1, color: dKnob)

        if showFootprints {
            let fp = pack(p.footprint)
            for step in [(0.70, 0.05), (0.74, 0.11), (0.69, 0.17), (0.73, 0.23)] {
                let pt = m.project(u: step.0, v: step.1)
                let fx = Int(pt.x.rounded()), fy = Int(pt.y.rounded())
                setPixel(fx, fy, color: fp); setPixel(fx + 1, fy, color: fp); setPixel(fx + 2, fy, color: fp)
                setPixel(fx, fy + 1, color: fp); setPixel(fx + 1, fy + 1, color: fp); setPixel(fx + 2, fy + 1, color: fp)
                setPixel(fx - 1, fy - 1, color: fp); setPixel(fx + 1, fy - 2, color: fp); setPixel(fx + 3, fy - 1, color: fp)
            }
        }

        // 6. Furniture Props (untinted base + contact shadows + prop/lampShade masks)
        let contactF: CGFloat = p.isDark ? 0.44 : 0.62
        let castF: CGFloat = p.isDark ? 0.64 : 0.78

        func drawContactShadow(_ sprite: PixelSpriteBuffer, anchorX: Int, anchorBottomY: Int,
                               baseRows: Int, castDX: Int, castDY: Int) {
            let startX = anchorX - sprite.width / 2
            let topY = anchorBottomY - sprite.height + 1
            let firstRow = max(0, sprite.height - baseRows)
            let bytes = sprite.bytes
            let pad = max(abs(castDX), abs(castDY)) + 3
            let minX = max(0, startX - pad)
            let maxX = min(m.gridW - 1, startX + sprite.width + pad)
            let minY = max(0, topY + firstRow - pad)
            let maxY = min(m.gridH - 1, anchorBottomY + pad)
            guard minX <= maxX, minY <= maxY else { return }

            let mw = maxX - minX + 1
            let mh = maxY - minY + 1
            var shadowMask = [CGFloat](repeating: 1.0, count: mw * mh)
            let softF = castF + (1.0 - castF) * 0.48

            @inline(__always)
            func apply(_ x: Int, _ y: Int, _ f: CGFloat) {
                guard x >= minX, x <= maxX, y >= minY, y <= maxY else { return }
                let idx = (y - minY) * mw + (x - minX)
                if f < shadowMask[idx] { shadowMask[idx] = f }
            }

            for sy in firstRow..<sprite.height {
                let py = topY + sy
                let rowBase = sy * sprite.width * 4
                for sx in 0..<sprite.width where bytes[rowBase + sx * 4 + 3] >= 128 {
                    let px = startX + sx
                    apply(px, py + 1, contactF)
                    apply(px + 1, py + 1, contactF)
                    apply(px + castDX, py + castDY, castF)
                    apply(px + castDX + 1, py + castDY, softF)
                    apply(px + castDX, py + castDY + 1, softF)
                }
            }
            for y in minY...maxY {
                let rowOff = (y - minY) * mw
                for x in minX...maxX {
                    let f = shadowMask[rowOff + (x - minX)]
                    if f < 0.999 { darkenPixel(x, y, factor: f) }
                }
            }
        }

        func drawUntintedProp(_ sprite: PixelSpriteBuffer, anchorX: Int, anchorBottomY: Int, litTopRows: Int = 0) {
            let startX = anchorX - sprite.width / 2
            let topY = anchorBottomY - sprite.height + 1
            let bytes = sprite.bytes
            for sy in 0..<sprite.height {
                let py = topY + sy
                guard py >= 0, py < m.gridH else { continue }
                let isShade = litTopRows > 0 && sy < litTopRows
                let rowBase = sy * sprite.width * 4
                for sx in 0..<sprite.width {
                    let px = startX + sx
                    guard px >= 0, px < m.gridW else { continue }
                    let bi = rowBase + sx * 4
                    if bytes[bi + 3] < 128 { continue }
                    let r = UInt32(bytes[bi])
                    let g = UInt32(bytes[bi + 1])
                    let b = UInt32(bytes[bi + 2])
                    setPixel(px, py, color: (0xFF << 24) | (b << 16) | (g << 8) | r)
                    setMask(px, py, bits: isShade ? (maskProp | maskLampShade) : maskProp)
                }
            }
        }

        let shelfPos = m.project(u: 0.09, v: 0.23)
        if let img = PixelPropLibrary.sprite(named: "bookshelf") {
            let ax = Int(shelfPos.x.rounded()), ay = Int(shelfPos.y.rounded())
            drawContactShadow(img, anchorX: ax, anchorBottomY: ay, baseRows: 18, castDX: 3, castDY: 1)
            drawUntintedProp(img, anchorX: ax, anchorBottomY: ay)
        }

        for (i, name) in ["bowl_red", "bowl_blue", "bowl_green"].enumerated() {
            let bp = m.project(u: 0.16, v: 0.43 + Double(i) * 0.12)
            if let img = PixelPropLibrary.sprite(named: name) {
                let ax = Int(bp.x.rounded()), ay = Int(bp.y.rounded())
                drawContactShadow(img, anchorX: ax, anchorBottomY: ay, baseRows: 8, castDX: 2, castDY: 1)
                drawUntintedProp(img, anchorX: ax, anchorBottomY: ay)
            }
        }

        let plantPos = m.project(u: 0.14, v: 0.87)
        if let img = PixelPropLibrary.sprite(named: "plant") {
            let ax = Int(plantPos.x.rounded()), ay = Int(plantPos.y.rounded())
            drawContactShadow(img, anchorX: ax, anchorBottomY: ay, baseRows: 14, castDX: 3, castDY: 1)
            drawUntintedProp(img, anchorX: ax, anchorBottomY: ay)
        }

        let cushions: [(Double, Double, String)] = [
            (0.30, 0.12, "cushion_purple"),
            (0.76, 0.42, "cushion_green"),
            (0.82, 0.60, "cushion_blue"),
            (0.38, 0.86, "cushion_red"),
        ]
        for (cu, cv, name) in cushions {
            let cp = m.project(u: cu, v: cv)
            if let img = PixelPropLibrary.sprite(named: name) {
                let ax = Int(cp.x.rounded()), ay = Int(cp.y.rounded())
                drawContactShadow(img, anchorX: ax, anchorBottomY: ay, baseRows: 16, castDX: 2, castDY: 2)
                drawUntintedProp(img, anchorX: ax, anchorBottomY: ay)
            }
        }

        let toyPos = m.project(u: 0.42, v: 0.14)
        if let img = PixelPropLibrary.sprite(named: "fish_toy") {
            let ax = Int(toyPos.x.rounded()), ay = Int(toyPos.y.rounded())
            drawContactShadow(img, anchorX: ax, anchorBottomY: ay, baseRows: 10, castDX: 1, castDY: 1)
            drawUntintedProp(img, anchorX: ax, anchorBottomY: ay)
        }

        let lampPos = m.project(u: 0.88, v: 0.25)
        if let img = PixelPropLibrary.sprite(named: "floor_lamp") {
            let ax = Int(lampPos.x.rounded()), ay = Int(lampPos.y.rounded())
            drawContactShadow(img, anchorX: ax, anchorBottomY: ay, baseRows: 8, castDX: 2, castDY: 1)
            drawUntintedProp(img, anchorX: ax, anchorBottomY: ay, litTopRows: 18)
        }

        return Buffers(
            key: Key(gridW: m.gridW, gridH: m.gridH, isDark: p.isDark, showFootprints: showFootprints),
            basePixels: base,
            maskPixels: mask
        )
    }
}

/// GPU 2.5D home renderer driving `roomLightingFragment` + instanced indoor actors/bubbles/particles.
final class MetalRoomRenderer {
    private let engine: MetalEngine
    private var cachedKey: RoomStaticGeometryBuilder.Key?
    private var baseTexture: MTLTexture?
    private var maskTexture: MTLTexture?

    init(engine: MetalEngine) {
        self.engine = engine
    }

    func ensureTextures(
        metrics: RoomStaticGeometryBuilder.Metrics,
        palette: PixelPalette,
        showFootprints: Bool
    ) -> (base: MTLTexture, mask: MTLTexture)? {
        let key = RoomStaticGeometryBuilder.Key(
            gridW: metrics.gridW,
            gridH: metrics.gridH,
            isDark: palette.isDark,
            showFootprints: showFootprints
        )
        if key == cachedKey, let baseTexture, let maskTexture {
            return (baseTexture, maskTexture)
        }

        let buffers = RoomStaticGeometryBuilder.build(m: metrics, palette: palette, showFootprints: showFootprints)
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: metrics.gridW,
            height: metrics.gridH,
            mipmapped: false
        )
        desc.usage = [.shaderRead]
        desc.storageMode = engine.device.hasUnifiedMemory ? .shared : .managed

        guard let baseTex = engine.device.makeTexture(descriptor: desc),
              let maskTex = engine.device.makeTexture(descriptor: desc) else {
            return nil
        }

        let region = MTLRegionMake2D(0, 0, metrics.gridW, metrics.gridH)
        let bytesPerRow = metrics.gridW * 4
        buffers.basePixels.withUnsafeBytes { raw in
            if let ptr = raw.baseAddress {
                baseTex.replace(region: region, mipmapLevel: 0, withBytes: ptr, bytesPerRow: bytesPerRow)
            }
        }
        buffers.maskPixels.withUnsafeBytes { raw in
            if let ptr = raw.baseAddress {
                maskTex.replace(region: region, mipmapLevel: 0, withBytes: ptr, bytesPerRow: bytesPerRow)
            }
        }
        cachedKey = key
        baseTexture = baseTex
        maskTexture = maskTex
        return (baseTex, maskTex)
    }

    func render(
        metrics: RoomStaticGeometryBuilder.Metrics,
        palette: PixelPalette,
        showFootprints: Bool,
        uniforms: RoomLightingUniforms,
        spriteInstances: [SpriteInstance],
        uiInstances: [SpriteInstance],
        viewport: ViewportUniforms,
        to drawable: CAMetalDrawable
    ) {
        guard let (baseTex, maskTex) = ensureTextures(
            metrics: metrics,
            palette: palette,
            showFootprints: showFootprints
        ) else { return }

        engine.renderRoomFrame(
            baseTexture: baseTex,
            maskTexture: maskTex,
            uniforms: uniforms,
            spriteInstances: spriteInstances,
            uiInstances: uiInstances,
            viewport: viewport,
            to: drawable
        )
    }

    func renderOffscreen(
        metrics: RoomStaticGeometryBuilder.Metrics,
        palette: PixelPalette,
        showFootprints: Bool,
        uniforms: RoomLightingUniforms,
        spriteInstances: [SpriteInstance],
        uiInstances: [SpriteInstance],
        viewport: ViewportUniforms
    ) -> CGImage? {
        guard let (baseTex, maskTex) = ensureTextures(
            metrics: metrics,
            palette: palette,
            showFootprints: showFootprints
        ) else { return nil }

        return engine.renderRoomOffscreen(
            baseTexture: baseTex,
            maskTexture: maskTex,
            uniforms: uniforms,
            spriteInstances: spriteInstances,
            uiInstances: uiInstances,
            viewport: viewport
        )
    }
}

/// Opaque `CAMetalLayer` host view embedded inside `PetRoomCanvasView` when Metal is active.
final class MetalRoomLayerView: NSView {
    let renderer: MetalRoomRenderer
    private let engine: MetalEngine
    private var metalLayer: CAMetalLayer? { layer as? CAMetalLayer }

    init(engine: MetalEngine) {
        self.engine = engine
        self.renderer = MetalRoomRenderer(engine: engine)
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .duringViewResize
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func makeBackingLayer() -> CALayer {
        let ml = CAMetalLayer()
        ml.device = engine.device
        ml.pixelFormat = .bgra8Unorm
        ml.isOpaque = true
        ml.framebufferOnly = true
        ml.maximumDrawableCount = 2
        ml.presentsWithTransaction = false
        return ml
    }

    override var isOpaque: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func syncDrawableSize(scale: CGFloat) {
        guard let ml = metalLayer else { return }
        if ml.contentsScale != scale { ml.contentsScale = scale }
        let target = CGSize(
            width: max(1, (bounds.width * scale).rounded()),
            height: max(1, (bounds.height * scale).rounded())
        )
        if ml.drawableSize != target {
            ml.drawableSize = target
        }
    }

    func nextDrawable(scale: CGFloat) -> CAMetalDrawable? {
        syncDrawableSize(scale: scale)
        return metalLayer?.nextDrawable()
    }
}
