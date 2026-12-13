import AppKit

// MARK: - 高精度等距像素栅格画布（384px 宽，与宠物像素密度 1:1 对齐）

struct IsoPixelCanvas {
    let width: Int
    let height: Int
    private var pixels: [UInt32]

    init(width: Int, height: Int, fill: NSColor) {
        self.width = max(1, width)
        self.height = max(1, height)
        let rgba = Self.pack(fill)
        self.pixels = Array(repeating: rgba, count: self.width * self.height)
    }

    static func pack(_ color: NSColor) -> UInt32 {
        let c = color.usingColorSpace(.sRGB) ?? color
        let r = UInt32(max(0, min(255, Int((c.redComponent * 255).rounded()))))
        let g = UInt32(max(0, min(255, Int((c.greenComponent * 255).rounded()))))
        let b = UInt32(max(0, min(255, Int((c.blueComponent * 255).rounded()))))
        let a = UInt32(max(0, min(255, Int((c.alphaComponent * 255).rounded()))))
        return (a << 24) | (b << 16) | (g << 8) | r
    }

    mutating func set(_ x: Int, _ y: Int, color: UInt32) {
        guard x >= 0, x < width, y >= 0, y < height else { return }
        pixels[y * width + x] = color
    }

    /// 暖色滤色/柔光提亮：在深蓝夜色地面上投射清澈暖金光斑，不会发灰发脏
    mutating func addWarmLight(_ x: Int, _ y: Int, r lr: CGFloat, g lg: CGFloat, b lb: CGFloat, strength: CGFloat) {
        guard x >= 0, x < width, y >= 0, y < height else { return }
        let s = max(0, min(1, strength))
        if s <= 0.002 { return }
        let idx = y * width + x
        let dst = pixels[idx]
        let dr = CGFloat(dst & 0xFF) / 255.0
        let dg = CGFloat((dst >> 8) & 0xFF) / 255.0
        let db = CGFloat((dst >> 16) & 0xFF) / 255.0
        let sr = min(1.0, dr + (1.0 - dr) * lr * s + lr * s * 0.22)
        let sg = min(1.0, dg + (1.0 - dg) * lg * s + lg * s * 0.16)
        let sb: CGFloat = lb < 0.6
            ? min(1.0, db * (1.0 - s * 0.25) + lb * s * 0.65)
            : min(1.0, db + (1.0 - db) * lb * s)
        let rr = UInt32(max(0, min(255, Int((sr * 255).rounded()))))
        let rg = UInt32(max(0, min(255, Int((sg * 255).rounded()))))
        let rb = UInt32(max(0, min(255, Int((sb * 255).rounded()))))
        pixels[idx] = (0xFF << 24) | (rb << 16) | (rg << 8) | rr
    }

    /// 柔和阴影叠乘：用于墙角环境遮蔽、家具落地投影与夜间暗角
    mutating func darken(_ x: Int, _ y: Int, factor: CGFloat) {
        guard x >= 0, x < width, y >= 0, y < height else { return }
        let f = max(0, min(1, factor))
        let idx = y * width + x
        let dst = pixels[idx]
        let rr = UInt32(max(0, min(255, Int((CGFloat(dst & 0xFF) * f).rounded()))))
        let rg = UInt32(max(0, min(255, Int((CGFloat((dst >> 8) & 0xFF) * f).rounded()))))
        let rb = UInt32(max(0, min(255, Int((CGFloat((dst >> 16) & 0xFF) * f).rounded()))))
        pixels[idx] = (0xFF << 24) | (rb << 16) | (rg << 8) | rr
    }

    /// 基于精灵底部轮廓生成贴地接触阴影：紧贴底部轮廓线的深色接触缝 + 顺光柔和短投影，彻底消除悬浮感
    mutating func drawContactShadow(
        for sprite: PixelSpriteBuffer,
        anchorX: Int,
        anchorBottomY: Int,
        baseRows: Int,
        castDX: Int = 2,
        castDY: Int = 1,
        contactFactor: CGFloat,
        castFactor: CGFloat
    ) {
        let startX = anchorX - sprite.width / 2
        let topY = anchorBottomY - sprite.height + 1
        let firstRow = max(0, sprite.height - baseRows)
        let bytes = sprite.bytes

        let pad = max(abs(castDX), abs(castDY)) + 3
        let minX = max(0, startX - pad)
        let maxX = min(width - 1, startX + sprite.width + pad)
        let minY = max(0, topY + firstRow - pad)
        let maxY = min(height - 1, anchorBottomY + pad)
        guard minX <= maxX, minY <= maxY else { return }

        let mw = maxX - minX + 1
        let mh = maxY - minY + 1
        var mask = [CGFloat](repeating: 1.0, count: mw * mh)
        let softFactor = castFactor + (1.0 - castFactor) * 0.48

        @inline(__always)
        func applyMask(_ x: Int, _ y: Int, _ f: CGFloat) {
            guard x >= minX, x <= maxX, y >= minY, y <= maxY else { return }
            let idx = (y - minY) * mw + (x - minX)
            if f < mask[idx] { mask[idx] = f }
        }

        for sy in firstRow..<sprite.height {
            let py = topY + sy
            let rowBase = sy * sprite.width * 4
            for sx in 0..<sprite.width {
                if bytes[rowBase + sx * 4 + 3] < 128 { continue }
                let px = startX + sx
                applyMask(px, py + 1, contactFactor)
                applyMask(px + 1, py + 1, contactFactor)
                applyMask(px + castDX, py + castDY, castFactor)
                applyMask(px + castDX + 1, py + castDY, softFactor)
                applyMask(px + castDX, py + castDY + 1, softFactor)
            }
        }

        for y in minY...maxY {
            let rowOff = (y - minY) * mw
            for x in minX...maxX {
                let f = mask[rowOff + (x - minX)]
                if f < 0.999 {
                    darken(x, y, factor: f)
                }
            }
        }
    }

    mutating func drawLine(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, color: NSColor) {
        let rgba = Self.pack(color)
        var x = x0, y = y0
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var err = dx + dy
        while true {
            set(x, y, color: rgba)
            if x == x1 && y == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x += sx }
            if e2 <= dx { err += dx; y += sy }
        }
    }

    mutating func drawSprite(_ rows: [String], palette: [Character: NSColor], anchorX: Int, anchorBottomY: Int) {
        let packed = palette.mapValues { Self.pack($0) }
        let h = rows.count
        let topY = anchorBottomY - h + 1
        for (ry, row) in rows.enumerated() {
            let py = topY + ry
            let chars = Array(row)
            let startX = anchorX - chars.count / 2
            for (rx, ch) in chars.enumerated() {
                if let rgba = packed[ch] {
                    set(startX + rx, py, color: rgba)
                }
            }
        }
    }

    /// 贴合独立透明 PNG 像素道具（支持环境光照染色与局部自发光区域如台灯灯罩）
    mutating func drawImage(
        _ sprite: PixelSpriteBuffer,
        anchorX: Int,
        anchorBottomY: Int,
        tint: (r: CGFloat, g: CGFloat, b: CGFloat),
        litTopRows: Int = 0,
        litTint: (r: CGFloat, g: CGFloat, b: CGFloat) = (1.06, 0.96, 0.78)
    ) {
        let startX = anchorX - sprite.width / 2
        let topY = anchorBottomY - sprite.height + 1
        let bytes = sprite.bytes
        for sy in 0..<sprite.height {
            let py = topY + sy
            guard py >= 0, py < height else { continue }
            let rowTint = (litTopRows > 0 && sy < litTopRows) ? litTint : tint
            let rowBase = sy * sprite.width * 4
            for sx in 0..<sprite.width {
                let px = startX + sx
                guard px >= 0, px < width else { continue }
                let bi = rowBase + sx * 4
                let a = bytes[bi + 3]
                if a < 128 { continue }
                let sr = CGFloat(bytes[bi]) * rowTint.r
                let sg = CGFloat(bytes[bi + 1]) * rowTint.g
                let sb = CGFloat(bytes[bi + 2]) * rowTint.b
                let rr = UInt32(max(0, min(255, Int(sr.rounded()))))
                let rg = UInt32(max(0, min(255, Int(sg.rounded()))))
                let rb = UInt32(max(0, min(255, Int(sb.rounded()))))
                pixels[py * width + px] = (0xFF << 24) | (rb << 16) | (rg << 8) | rr
            }
        }
    }

    func makeCGImage() -> CGImage? {
        var copy = pixels
        return copy.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(
                data: buf.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
            ) else { return nil }
            return ctx.makeImage()
        }
    }
}

// MARK: - 窗外夜空像素弯月遮罩（其余房间道具已升级为 Resources/Props/*.png 独立像素精灵）

enum IsoProps {
    static let crescentMoon: [String] = [
        "...KKK...",
        "..KMMH...",
        ".KMHH....",
        ".KMM.....",
        ".KMM.....",
        ".KMHH....",
        "..KMMH...",
        "...KKK...",
    ]
}

// MARK: - 满画幅 2.5D 等距房间栅格化与气泡/天气绘制

extension PetRoomCanvasView {

    func renderIsometricBackdrop(
        m: GridMetrics,
        palette p: PixelPalette,
        light: RoomTimeLighting,
        foodRatio: Double,
        showFootprints: Bool
    ) -> CGImage? {
        var canvas = IsoPixelCanvas(width: m.gridW, height: m.gridH, fill: p.roomFrameBg)

        let wallLMain = IsoPixelCanvas.pack(p.wallMain)
        let wallLShade = IsoPixelCanvas.pack(p.wallShade)
        let wallRMain = IsoPixelCanvas.pack(p.wallRightMain)
        let wallRShade = IsoPixelCanvas.pack(p.wallRightShade)
        let baseboardCol = IsoPixelCanvas.pack(p.baseboard)
        let baseboardHi = IsoPixelCanvas.pack(p.baseboard.blended(withFraction: 0.18, of: .white) ?? p.baseboard)
        let borderCol = IsoPixelCanvas.pack(p.border)

        let fLight = IsoPixelCanvas.pack(p.floorLight)
        let fMid = IsoPixelCanvas.pack(p.floorMid)
        let fDark = IsoPixelCanvas.pack(p.floorDark)
        let fSeam = IsoPixelCanvas.pack(p.floorSeam)
        let fHi = IsoPixelCanvas.pack(p.floorLight.blended(withFraction: 0.14, of: .white) ?? p.floorLight)
        let slabL = IsoPixelCanvas.pack(p.floorEdgeLight)
        let slabR = IsoPixelCanvas.pack(p.floorEdgeDark)

        let rOuter = IsoPixelCanvas.pack(p.rugOuter)
        let rInner = IsoPixelCanvas.pack(p.rugInner)
        let rTrim = IsoPixelCanvas.pack(p.rugTrim)
        let rAccent = IsoPixelCanvas.pack(p.rugAccent)

        // 1. 满画幅左右后墙 + 立体踢脚线（顶部直接铺满画布上缘，彻底消除黑边）
        for x in 0..<m.gridW {
            let dx = Double(x) - m.cx
            let floorY = m.topY + abs(dx) * isoSlope
            let yFloor = Int(floor(floorY))
            let isLeft = Double(x) < m.cx

            for y in 0...min(m.gridH - 1, yFloor) {
                if y >= yFloor - 5 && y <= yFloor {
                    if y == yFloor - 5 || y == yFloor {
                        canvas.set(x, y, color: borderCol)
                    } else if y == yFloor - 4 {
                        canvas.set(x, y, color: baseboardHi)
                    } else {
                        canvas.set(x, y, color: baseboardCol)
                    }
                } else {
                    let nearCorner = abs(dx) < 8
                    canvas.set(x, y, color: isLeft ? (nearCorner ? wallLShade : wallLMain) : (nearCorner ? wallRShade : wallRMain))
                    // 夜间顶部与外侧微弱环境暗角，营造静谧氛围
                    if p.isDark {
                        let edgeT = abs(dx) / m.halfW
                        if edgeT > 0.75 {
                            canvas.darken(x, y, factor: 1.0 - CGFloat((edgeT - 0.75) * 0.55))
                        }
                        if y < 18 {
                            canvas.darken(x, y, factor: 0.84 + CGFloat(y) / 18.0 * 0.16)
                        }
                    }
                }
            }
        }
        // 细腻墙角垂直分界线
        let cornerLineColor = p.isDark ? p.border : p.wallRightShade.blended(withFraction: 0.25, of: p.border) ?? p.border
        canvas.drawLine(Int(m.cx.rounded()), 0, Int(m.cx.rounded()), Int(m.topY.rounded()), color: cornerLineColor)

        // 2. 等距木纹地板（沿 u 方向铺设，细腻深暖棕缝隙）+ 精致复古编织地毯
        let isoYScale = m.halfW * isoSlope
        for y in 0..<m.gridH {
            for x in 0..<m.gridW {
                let a = (Double(x) - m.cx) / m.halfW      // u - v
                let b = (Double(y) - m.topY) / isoYScale   // u + v
                let u = 0.5 * (a + b)
                let v = 0.5 * (b - a)
                guard u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0 else { continue }

                // 木纹地板：沿 u 方向 14 条温润木板
                let plankF = v * 14.0
                let plankIdx = Int(floor(plankF))
                let plankFrac = plankF - Double(plankIdx)
                let jointOffset = Double((plankIdx * 41) % 100) / 100.0
                let uShifted = u * 2.2 + jointOffset
                let uFrac = uShifted - floor(uShifted)

                if plankFrac < 0.065 || uFrac < 0.018 {
                    canvas.set(x, y, color: fSeam)
                } else if plankFrac < 0.125 && !p.isDark {
                    canvas.set(x, y, color: fHi)
                } else {
                    let tone = plankIdx % 3
                    var col = tone == 0 ? fLight : (tone == 1 ? fMid : fDark)
                    if (Int(u * 130) + plankIdx * 7) % 23 == 0 && plankFrac > 0.32 && plankFrac < 0.68 {
                        col = fDark
                    }
                    canvas.set(x, y, color: col)
                }

                // 靠墙柔和环境遮蔽
                if u < 0.045 || v < 0.045 {
                    let ao = min(u, v) / 0.045
                    canvas.darken(x, y, factor: 0.78 + CGFloat(ao) * 0.22)
                }

                // 地毯前沿柔和阴影
                if u >= 0.22 && u <= 0.794 && v >= 0.22 && v <= 0.794 && !(u <= 0.78 && v <= 0.78) {
                    canvas.darken(x, y, factor: p.isDark ? 0.62 : 0.74)
                }

                // 中央编织地毯（u, v ∈ [0.22, 0.78]）
                if u >= 0.22 && u <= 0.78 && v >= 0.22 && v <= 0.78 {
                    let edgeU = min(u - 0.22, 0.78 - u)
                    let edgeV = min(v - 0.22, 0.78 - v)
                    let edge = min(edgeU, edgeV)
                    if edge < 0.009 {
                        canvas.set(x, y, color: rTrim)
                    } else if edge < 0.018 {
                        canvas.set(x, y, color: rInner)
                    } else if edge < 0.064 {
                        // 复古编织几何菱形纹样边框
                        let gu = Int(floor((u - 0.22) * 86))
                        let gv = Int(floor((v - 0.22) * 86))
                        let pat = ((gu + gv) % 4 == 0) || ((gu - gv) % 4 == 0)
                        canvas.set(x, y, color: pat ? rTrim : rOuter)
                    } else if edge < 0.074 {
                        canvas.set(x, y, color: rTrim)
                    } else {
                        // 温润柔和米白编织底纹（留白给宠物，不画生硬内框）
                        let weave = ((x + y * 2) % 9 == 0)
                        canvas.set(x, y, color: weave ? rAccent : rInner)
                    }
                }
            }
        }

        // 地毯流苏（紧贴 u = 0.22 和 u = 0.78 边缘外伸 3px，绝不悬空断节）
        for step in stride(from: 0.235, through: 0.765, by: 0.026) {
            for k in 0..<3 {
                let du = 0.005 * Double(k + 1)
                let p1 = project(u: 0.22 - du, v: step, z: 0, m: m)
                let p2 = project(u: 0.78 + du, v: step, z: 0, m: m)
                canvas.set(Int(p1.x.rounded()), Int(p1.y.rounded()), color: k == 2 ? rOuter : rInner)
                canvas.set(Int(p2.x.rounded()), Int(p2.y.rounded()), color: k == 2 ? rOuter : rInner)
            }
        }

        // 3. 地板前沿 3D 立体木板厚边（仅在左下与右下角自然收口，满画幅贴底）
        let slabDepth = 11
        let leftCorner = project(u: 0, v: 1, z: 0, m: m)
        let rightCorner = project(u: 1, v: 0, z: 0, m: m)
        let frontCorner = project(u: 1, v: 1, z: 0, m: m)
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
                    canvas.set(x, py, color: borderCol)
                } else if dy == 1 {
                    canvas.set(x, py, color: isLeftSlab ? fMid : fDark)
                } else {
                    let seam = (x % 18 == 0)
                    canvas.set(x, py, color: seam ? borderCol : (isLeftSlab ? slabL : slabR))
                }
            }
        }

        // 4. 左侧立体内凹窗户（由 RoomTimeLighting 驱动窗外天空与天体）
        drawIsoWindow(on: &canvas, m: m, palette: p, light: light)

        // 5. 右侧等距木门（昼：立体木板门 + 门前脚印 / 夜：柔和暖金光晕传送门 + 脚印）
        drawIsoDoor(on: &canvas, m: m, palette: p, light: light, showFootprints: showFootprints)

        // 6. 3D 射线投射的四格窗格地面光斑（落在木地板与地毯上，含柔和十字窗棂投影）
        drawProjectedWindowFloorLight(on: &canvas, m: m, light: light)

        // 7. 独立透明 PNG 像素家具道具（贴底轮廓接触阴影，消除悬浮感）
        let contactF: CGFloat = p.isDark ? 0.44 : 0.62
        let castF: CGFloat = p.isDark ? 0.64 : 0.78
        let tint = (r: light.propTintR, g: light.propTintG, b: light.propTintB)

        // 7a. 后角 3D 书架 (u = 0.09, v = 0.23)
        let shelfPos = project(u: 0.09, v: 0.23, z: 0, m: m)
        let sx0 = Int(shelfPos.x.rounded()), sy0 = Int(shelfPos.y.rounded())
        if let img = PixelPropLibrary.sprite(named: "bookshelf") {
            canvas.drawContactShadow(for: img, anchorX: sx0, anchorBottomY: sy0, baseRows: 18,
                                     castDX: 3, castDY: 1, contactFactor: contactF, castFactor: castF)
            canvas.drawImage(img, anchorX: sx0, anchorBottomY: sy0, tint: tint)
        }

        // 7b. 左墙窗下三只立体陶瓷食盆
        let bowlNames = ["bowl_red", "bowl_blue", "bowl_green"]
        for i in 0..<3 {
            let bv = 0.43 + Double(i) * 0.12
            let bp = project(u: 0.16, v: bv, z: 0, m: m)
            let bx = Int(bp.x.rounded()), by = Int(bp.y.rounded())
            if let img = PixelPropLibrary.sprite(named: bowlNames[i]) {
                canvas.drawContactShadow(for: img, anchorX: bx, anchorBottomY: by, baseRows: 8,
                                         castDX: 2, castDY: 1, contactFactor: contactF, castFactor: castF)
                canvas.drawImage(img, anchorX: bx, anchorBottomY: by, tint: tint)
            }
        }

        // 7c. 左角高大有机多层观叶盆栽 (u = 0.14, v = 0.87)
        let plantPos = project(u: 0.14, v: 0.87, z: 0, m: m)
        let px0 = Int(plantPos.x.rounded()), py0 = Int(plantPos.y.rounded())
        if let img = PixelPropLibrary.sprite(named: "plant") {
            canvas.drawContactShadow(for: img, anchorX: px0, anchorBottomY: py0, baseRows: 14,
                                     castDX: 3, castDY: 1, contactFactor: contactF, castFactor: castF)
            canvas.drawImage(img, anchorX: px0, anchorBottomY: py0, tint: tint)
        }

        // 7d. 4 只厚实饱满的等距方软垫 + 可爱小鱼干玩偶
        let cushions: [(Double, Double, String)] = [
            (0.30, 0.12, "cushion_purple"),
            (0.76, 0.42, "cushion_green"),
            (0.82, 0.60, "cushion_blue"),
            (0.38, 0.86, "cushion_red"),
        ]
        for (cu, cv, name) in cushions {
            let cp = project(u: cu, v: cv, z: 0, m: m)
            let cx0 = Int(cp.x.rounded()), cy0 = Int(cp.y.rounded())
            if let img = PixelPropLibrary.sprite(named: name) {
                canvas.drawContactShadow(for: img, anchorX: cx0, anchorBottomY: cy0, baseRows: 16,
                                         castDX: 2, castDY: 2, contactFactor: contactF, castFactor: castF)
                canvas.drawImage(img, anchorX: cx0, anchorBottomY: cy0, tint: tint)
            }
        }
        let toyPos = project(u: 0.42, v: 0.14, z: 0, m: m)
        let tx0 = Int(toyPos.x.rounded()), ty0 = Int(toyPos.y.rounded())
        if let img = PixelPropLibrary.sprite(named: "fish_toy") {
            canvas.drawContactShadow(for: img, anchorX: tx0, anchorBottomY: ty0, baseRows: 10,
                                     castDX: 1, castDY: 1, contactFactor: contactF, castFactor: castF)
            canvas.drawImage(img, anchorX: tx0, anchorBottomY: ty0, tint: tint)
        }

        // 7e. 右角修长复古落地灯 (u = 0.88, v = 0.25)
        let lampPos = project(u: 0.88, v: 0.25, z: 0, m: m)
        let lx0 = Int(lampPos.x.rounded()), ly0 = Int(lampPos.y.rounded())
        if let img = PixelPropLibrary.sprite(named: "floor_lamp") {
            canvas.drawContactShadow(for: img, anchorX: lx0, anchorBottomY: ly0, baseRows: 8,
                                     castDX: 2, castDY: 1, contactFactor: contactF, castFactor: castF)
            canvas.drawImage(img, anchorX: lx0, anchorBottomY: ly0, tint: tint,
                             litTopRows: light.lampGlowStrength > 0.1 ? 18 : 0)
        }

        // 8. 空气中斜射入室的体积光束（叠加在墙面、地面与道具之上，呈现真实光照穿室感）
        drawVolumetricWindowShaft(on: &canvas, m: m, light: light)

        // 9. 落地灯暖金光池（叠加在右侧木板、地毯与临近抱枕上，自然照亮周围家具）
        if light.lampGlowStrength > 0.01 {
            drawNightLampGlow(on: &canvas, m: m, strength: light.lampGlowStrength)
            let shadeCenter = project(u: 0.88, v: 0.25, z: 54, m: m)
            for dy in -18...18 {
                for dx in -20...20 {
                    let r2 = Double(dx * dx + dy * dy) / 340.0
                    if r2 < 1.0 {
                        canvas.addWarmLight(Int(shadeCenter.x.rounded()) + dx, Int(shadeCenter.y.rounded()) + dy,
                                            r: 1.0, g: 0.85, b: 0.42,
                                            strength: CGFloat(pow(1.0 - r2, 1.8)) * 0.28 * light.lampGlowStrength)
                    }
                }
            }
        }

        return canvas.makeCGImage()
    }

    private func drawIsoWindow(
        on canvas: inout IsoPixelCanvas,
        m: GridMetrics,
        palette p: PixelPalette,
        light: RoomTimeLighting
    ) {
        let v0 = 0.44, v1 = 0.74
        let z0 = 26.0, z1 = 72.0
        let xStart = Int(project(u: 0, v: v1, z: 0, m: m).x.rounded())
        let xEnd = Int(project(u: 0, v: v0, z: 0, m: m).x.rounded())
        let frameCol = IsoPixelCanvas.pack(p.windowFrame)
        let frameDark = IsoPixelCanvas.pack(p.windowFrameDark)
        let frameHi = IsoPixelCanvas.pack(p.windowFrame.blended(withFraction: 0.22, of: .white) ?? p.windowFrame)
        let border = IsoPixelCanvas.pack(p.border)

        let cTop = light.skyTop.usingColorSpace(.sRGB) ?? light.skyTop
        let cMid = light.skyMid.usingColorSpace(.sRGB) ?? light.skyMid
        let cBot = light.skyBottom.usingColorSpace(.sRGB) ?? light.skyBottom

        for x in xStart...xEnd {
            let v = (m.cx - Double(x)) / m.halfW
            let floorY = m.topY + v * (m.halfW * isoSlope)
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
                    canvas.set(x, y, color: border)
                } else if isFrameX || isFrameZ || isMullionX || isMullionZ {
                    canvas.set(x, y, color: (isFrameZ && z < z0 + 3.0) ? frameDark : frameCol)
                } else if isRecessX {
                    canvas.set(x, y, color: frameDark)
                } else {
                    // 三段平滑天空色带（供昼/昏/夜自然过渡）
                    let skyColor: NSColor
                    if zNorm > 0.5 {
                        let t = CGFloat((zNorm - 0.5) * 2.0)
                        skyColor = cMid.blended(withFraction: t, of: cTop) ?? cMid
                    } else {
                        let t = CGFloat(zNorm * 2.0)
                        skyColor = cBot.blended(withFraction: t, of: cMid) ?? cBot
                    }
                    canvas.set(x, y, color: IsoPixelCanvas.pack(skyColor))
                }
            }
            // 立体突出窗台 + 窗台下方柔和投影
            for sy in 1...4 {
                let col = sy == 4 ? border : (sy == 1 ? frameHi : (sy == 2 ? frameCol : frameDark))
                canvas.set(x, yBot + sy, color: col)
            }
            for sh in 5...8 {
                canvas.darken(x, yBot + sh, factor: 0.88 + CGFloat(sh - 5) * 0.03)
            }
        }

        // 窗外天体与云朵图层（随 15 分钟槽位平滑移动并渐变显隐，且始终裁剪在玻璃区域内）
        let glassMinX = xStart + 4
        let glassMaxX = xEnd - 4
        func setInGlass(_ gx: Int, _ gy: Int, color: UInt32) {
            guard gx >= glassMinX && gx <= glassMaxX else { return }
            let gv = (m.cx - Double(gx)) / m.halfW
            let gFloor = m.topY + gv * (m.halfW * isoSlope)
            let gz = gFloor - Double(gy)
            guard gz > z0 + 3.0 && gz < z1 - 3.0 else { return }
            // 避开十字窗棂让天体看起来在玻璃外侧
            let vNorm = (gv - v0) / (v1 - v0)
            let zNorm = (gz - z0) / (z1 - z0)
            if abs(vNorm - 0.5) < 0.032 || abs(zNorm - 0.5) < 0.045 { return }
            canvas.set(gx, gy, color: color)
        }

        // 1) 夜空星点（随 starAlpha 渐变）
        if light.starAlpha > 0.05 {
            let stars: [(Double, Double, Bool)] = [
                (0.66, 62, true), (0.58, 63, false), (0.70, 52, false),
                (0.64, 42, false), (0.50, 38, false), (0.68, 36, true),
            ]
            for (sv, sz, big) in stars {
                let sp = project(u: 0, v: sv, z: sz, m: m)
                let sx = Int(sp.x.rounded()), sy = Int(sp.y.rounded())
                guard sx >= glassMinX && sx <= glassMaxX else { continue }
                canvas.addWarmLight(sx, sy, r: 0.95, g: 0.96, b: 1.0, strength: light.starAlpha * 0.92)
                if big {
                    let halo = light.starAlpha * 0.42
                    canvas.addWarmLight(sx - 1, sy, r: 0.8, g: 0.9, b: 1.0, strength: halo)
                    canvas.addWarmLight(sx + 1, sy, r: 0.8, g: 0.9, b: 1.0, strength: halo)
                    canvas.addWarmLight(sx, sy - 1, r: 0.8, g: 0.9, b: 1.0, strength: halo)
                    canvas.addWarmLight(sx, sy + 1, r: 0.8, g: 0.9, b: 1.0, strength: halo)
                }
            }
        }

        // 2) 月亮（沿夜空弧线随 15 分钟移动）
        if light.moonAlpha > 0.08 {
            let moonPt = project(u: 0, v: light.moonV, z: light.moonZ, m: m)
            let mx = Int(moonPt.x.rounded()), my = Int(moonPt.y.rounded())
            let mCol = IsoPixelCanvas.pack(hex("FEF08A"))
            let hCol = IsoPixelCanvas.pack(hex("FFFBEB"))
            let rows = IsoProps.crescentMoon
            let topY = my - rows.count + 1
            for (ry, row) in rows.enumerated() {
                let chars = Array(row)
                let startX = mx - chars.count / 2
                for (rx, ch) in chars.enumerated() {
                    if ch == "M" { setInGlass(startX + rx, topY + ry, color: mCol) }
                    else if ch == "H" { setInGlass(startX + rx, topY + ry, color: hCol) }
                }
            }
        }

        // 3) 朝霞 / 落日太阳（沿白天弧线随 15 分钟升降）
        if light.sunAlpha > 0.08 {
            let sunPt = project(u: 0, v: light.sunV, z: light.sunZ, m: m)
            let sx = Int(sunPt.x.rounded()), sy = Int(sunPt.y.rounded())
            let sCol = IsoPixelCanvas.pack(light.sunColor)
            let cRGB = light.sunColor.usingColorSpace(.sRGB) ?? light.sunColor
            for dy in -8...8 {
                for dx in -8...8 {
                    let d2 = dx * dx + dy * dy
                    if d2 <= 18 && light.sunAlpha > 0.25 {
                        setInGlass(sx + dx, sy + dy, color: sCol)
                    } else if d2 <= 64 {
                        let gx = sx + dx, gy = sy + dy
                        if gx >= glassMinX && gx <= glassMaxX {
                            let falloff = CGFloat(1.0 - Double(d2) / 64.0) * light.sunAlpha * 0.45
                            canvas.addWarmLight(gx, gy, r: cRGB.redComponent, g: cRGB.greenComponent, b: cRGB.blueComponent, strength: falloff)
                        }
                    }
                }
            }
        }

        // 4) 白天晴空云朵（随 15 分钟轻微飘移）
        if light.cloudAlpha > 0.15 {
            let cloud = IsoPixelCanvas.pack(hex("FFFDF6"))
            let shift = light.cloudShiftV
            for (cv, cz, cw) in [(0.65 + shift, 58.0, 7), (0.53 + shift * 0.7, 55.0, 5), (0.66 - shift * 0.8, 37.0, 6)] {
                let cp = project(u: 0, v: cv, z: cz, m: m)
                let cx = Int(cp.x.rounded()), cy = Int(cp.y.rounded())
                for dx in -cw...cw {
                    setInGlass(cx + dx, cy, color: cloud)
                    if abs(dx) < cw - 2 { setInGlass(cx + dx, cy - 1, color: cloud) }
                }
            }
        }

        // 5) 下雪天：窗台与横棂上积起一截蓬松白雪（随时间天色柔和染色）
        if light.weather.kind == .snow {
            let snowTint = p.isDark ? hex("DCE8FA") : hex("FFFFFF")
            let snowShade = p.isDark ? hex("9BB2D4") : hex("DCE7F5")
            let sCol = IsoPixelCanvas.pack(snowTint)
            let sShade = IsoPixelCanvas.pack(snowShade)
            let pileH = max(2, Int((3.5 * light.weather.intensity).rounded()))
            for x in (xStart + 2)...(xEnd - 2) {
                let v = (m.cx - Double(x)) / m.halfW
                let floorY = m.topY + v * (m.halfW * isoSlope)
                let yBot = Int((floorY - z0).rounded())
                let yMid = Int((floorY - (z0 + z1) * 0.5).rounded())
                let bump = (abs(x * 7) % 3 == 0) ? 1 : 0
                for dy in 0..<(pileH + bump) {
                    canvas.set(x, yBot - dy, color: dy == 0 ? sShade : sCol)
                }
                if x >= xStart + 4 && x <= xEnd - 4 {
                    canvas.set(x, yMid - 1, color: sCol)
                    if bump == 1 { canvas.set(x, yMid - 2, color: sCol) }
                }
            }
        }
    }

    /// 实时像素天气动效层（下雨严格裁剪在玻璃内不滴进房间；下雪慢飘；刮风窗扇微开晃动+风痕落叶）
    func drawWeatherAnimation(
        weather: WeatherState,
        palette p: PixelPalette,
        m: GridMetrics,
        ctx: CGContext
    ) {
        guard weather.kind != .sunny else { return }
        let sx = bounds.width / CGFloat(m.gridW)
        let sy = bounds.height / CGFloat(m.gridH)
        let h = bounds.height
        func viewPt(u: Double = 0, v: Double, z: Double) -> CGPoint {
            let pt = project(u: u, v: v, z: z, m: m)
            return CGPoint(x: CGFloat(pt.x) * sx, y: h - CGFloat(pt.y) * sy)
        }

        // 玻璃内部裁剪多边形（严格限定在窗框内侧，保证雨雪绝不滴进房间）
        let gTL = viewPt(v: 0.72, z: 69)
        let gTR = viewPt(v: 0.46, z: 69)
        let gBR = viewPt(v: 0.46, z: 29)
        let gBL = viewPt(v: 0.72, z: 29)

        func clipToWindowGlass(_ body: () -> Void) {
            ctx.saveGState()
            let path = CGMutablePath()
            path.move(to: gTL); path.addLine(to: gTR); path.addLine(to: gBR); path.addLine(to: gBL)
            path.closeSubpath()
            ctx.addPath(path)
            ctx.clip()
            body()
            ctx.restoreGState()
        }

        let minX = min(gTL.x, gBL.x)
        let maxX = max(gTR.x, gBR.x)
        let minY = min(gBL.y, gBR.y)
        let maxY = max(gTL.y, gTR.y)
        let spanW = max(1, maxX - minX)
        let spanH = max(1, maxY - minY)
        let intensity = weather.intensity

        switch weather.kind {
        case .sunny:
            break

        case .rain:
            // 雨丝与玻璃滑落水珠全部严格裁剪在窗格玻璃内，不滴入房间
            clipToWindowGlass {
                ctx.setShouldAntialias(false)
                let streakCount = Int((22 * intensity).rounded())
                let rainColor = (p.isDark ? Self.rainDarkColor : Self.rainLightColor).withAlphaComponent(0.75 * intensity)
                ctx.setFillColor(rainColor.cgColor)
                for i in 0..<streakCount {
                    let seed = Double(i) * 1.6180339
                    let speed = 1.15 + (seed.truncatingRemainder(dividingBy: 0.65))
                    let prog = (elapsed * speed + seed).truncatingRemainder(dividingBy: 1.0)
                    let baseX = minX + CGFloat((seed * 7.3).truncatingRemainder(dividingBy: 1.0)) * (spanW + 24) - 8
                    let rx = (baseX - CGFloat(prog) * 16).rounded()
                    let ry = (maxY - CGFloat(prog) * (spanH + 14)).rounded()
                    ctx.fill(CGRect(x: rx + 2, y: ry + 4, width: 2, height: 3))
                    ctx.fill(CGRect(x: rx + 1, y: ry + 2, width: 2, height: 3))
                    ctx.fill(CGRect(x: rx, y: ry, width: 2, height: 2))
                }

                let dropCount = Int((9 * intensity).rounded())
                let dropColor = NSColor.white.withAlphaComponent(0.72 * intensity)
                ctx.setFillColor(dropColor.cgColor)
                for i in 0..<dropCount {
                    let seed = Double(i) * 2.371
                    let prog = (elapsed * 0.14 + seed).truncatingRemainder(dividingBy: 1.0)
                    let dx = (minX + 6 + CGFloat((seed * 3.9).truncatingRemainder(dividingBy: 1.0)) * max(1, spanW - 12)).rounded()
                    let dy = (maxY - 6 - CGFloat(prog) * max(1, spanH - 12)).rounded()
                    ctx.fill(CGRect(x: dx, y: dy, width: 2, height: 2))
                }
            }

        case .snow:
            clipToWindowGlass {
                ctx.setShouldAntialias(false)
                let flakeCount = Int((26 * intensity).rounded())
                let flakeColor = NSColor.white.withAlphaComponent(0.88 * intensity)
                ctx.setFillColor(flakeColor.cgColor)
                for i in 0..<flakeCount {
                    let seed = Double(i) * 1.913
                    let speed = 0.22 + (seed.truncatingRemainder(dividingBy: 0.18))
                    let prog = (elapsed * speed + seed).truncatingRemainder(dividingBy: 1.0)
                    let sway = sin(elapsed * 1.8 + seed * 5.0) * 5.0
                    let fx = (minX + CGFloat((seed * 5.7).truncatingRemainder(dividingBy: 1.0)) * spanW + CGFloat(sway)).rounded()
                    let fy = (maxY - CGFloat(prog) * (spanH + 8)).rounded()
                    let sz: CGFloat = (i % 4 == 0) ? 3 : 2
                    ctx.fill(CGRect(x: fx, y: fy, width: sz, height: sz))
                }
            }

        case .wind:
            let gust = 0.5 + 0.35 * sin(elapsed * 1.35) + 0.15 * sin(elapsed * 3.1)
            let openAmt = (0.14 + 0.52 * gust) * Double(intensity)
            let hingeTop = viewPt(u: 0, v: 0.44, z: 71)
            let hingeBot = viewPt(u: 0, v: 0.44, z: 27)
            let sashU = 0.17 * openAmt
            let sashV = 0.44 + 0.15 * (1.0 - openAmt * 0.45)
            let edgeTop = viewPt(u: sashU, v: sashV, z: 71)
            let edgeBot = viewPt(u: sashU, v: sashV, z: 27)

            ctx.saveGState()
            ctx.setShouldAntialias(true)
            let sashPath = CGMutablePath()
            sashPath.move(to: hingeTop); sashPath.addLine(to: edgeTop)
            sashPath.addLine(to: edgeBot); sashPath.addLine(to: hingeBot)
            sashPath.closeSubpath()
            ctx.addPath(sashPath)
            ctx.setFillColor(Self.windSashTint.withAlphaComponent(p.isDark ? 0.14 : 0.24).cgColor)
            ctx.fillPath()

            ctx.addPath(sashPath)
            ctx.setStrokeColor(p.windowFrame.cgColor)
            ctx.setLineWidth(4.0)
            ctx.strokePath()
            ctx.addPath(sashPath)
            ctx.setStrokeColor(p.border.cgColor)
            ctx.setLineWidth(1.5)
            ctx.strokePath()

            let midHinge = CGPoint(x: (hingeTop.x + hingeBot.x) * 0.5, y: (hingeTop.y + hingeBot.y) * 0.5)
            let midEdge = CGPoint(x: (edgeTop.x + edgeBot.x) * 0.5, y: (edgeTop.y + edgeBot.y) * 0.5)
            ctx.beginPath()
            ctx.move(to: midHinge); ctx.addLine(to: midEdge)
            ctx.setStrokeColor(p.windowFrameDark.cgColor)
            ctx.setLineWidth(2.5)
            ctx.strokePath()

            for i in 0..<2 {
                let prog = (elapsed * (0.48 + Double(i) * 0.15) + Double(i) * 0.55).truncatingRemainder(dividingBy: 1.0)
                let fade = CGFloat(sin(prog * .pi)) * 0.48 * intensity
                let startU = 0.02 + prog * 0.36
                let baseV = 0.50 + Double(i) * 0.14 + sin(prog * 6.0) * 0.03
                let baseZ = 48.0 - prog * 18.0
                let p0 = viewPt(u: startU, v: baseV, z: baseZ)
                let p1 = viewPt(u: startU + 0.06, v: baseV + 0.02, z: baseZ + 2)
                let p2 = viewPt(u: startU + 0.12, v: baseV - 0.01, z: baseZ - 1)
                ctx.beginPath()
                ctx.move(to: p0); ctx.addLine(to: p1); ctx.addLine(to: p2)
                ctx.setStrokeColor(NSColor.white.withAlphaComponent(fade).cgColor)
                ctx.setLineWidth(2.0)
                ctx.strokePath()
            }

            ctx.setShouldAntialias(false)
            let leafColors = Self.windLeafColors
            for i in 0..<3 {
                let seed = Double(i) * 0.37
                let prog = (elapsed * 0.32 + seed).truncatingRemainder(dividingBy: 1.0)
                let fade = CGFloat(sin(prog * .pi)) * intensity
                let lu = 0.02 + prog * 0.42
                let lv = 0.52 + Double(i) * 0.09 + sin(elapsed * 3.0 + seed * 9.0) * 0.04
                let lz = 54.0 - prog * 44.0
                let lp = viewPt(u: lu, v: lv, z: lz)
                ctx.setFillColor(p.border.withAlphaComponent(fade * 0.8).cgColor)
                ctx.fill(CGRect(x: lp.x.rounded() - 1, y: lp.y.rounded() - 1, width: 6, height: 4))
                ctx.setFillColor(leafColors[i % leafColors.count].withAlphaComponent(fade).cgColor)
                ctx.fill(CGRect(x: lp.x.rounded(), y: lp.y.rounded(), width: 4, height: 2))
            }
            ctx.restoreGState()
        }
    }

    private func drawIsoDoor(
        on canvas: inout IsoPixelCanvas,
        m: GridMetrics,
        palette p: PixelPalette,
        light: RoomTimeLighting,
        showFootprints: Bool
    ) {
        let u0 = 0.64, u1 = 0.80
        let z0 = 0.0, z1 = 54.0
        let xStart = Int(project(u: u0, v: 0, z: 0, m: m).x.rounded())
        let xEnd = Int(project(u: u1, v: 0, z: 0, m: m).x.rounded())
        let border = IsoPixelCanvas.pack(p.border)
        let frame = IsoPixelCanvas.pack(p.doorFrame)
        let wood = IsoPixelCanvas.pack(p.doorWood)
        let woodDark = IsoPixelCanvas.pack(p.doorWoodDark)
        let knob = IsoPixelCanvas.pack(p.doorKnob)

        for x in xStart...xEnd {
            let u = (Double(x) - m.cx) / m.halfW
            let floorY = m.topY + u * (m.halfW * isoSlope)
            let yTop = Int((floorY - z1).rounded())
            let yBot = Int((floorY - z0).rounded())
            let uNorm = (u - u0) / (u1 - u0)
            let isBorderX = (x == xStart || x == xEnd)
            let isFrameX = (x <= xStart + 2 || x >= xEnd - 2)

            for y in max(0, yTop)...min(m.gridH - 1, yBot) {
                let z = floorY - Double(y)
                let isBorderZ = (y == yTop || y == yBot)
                let isFrameZ = (z >= z1 - 3.0)
                if isBorderX || isBorderZ {
                    canvas.set(x, y, color: border)
                } else if isFrameX || isFrameZ {
                    canvas.set(x, y, color: frame)
                } else {
                    let groove = abs(uNorm - 0.34) < 0.032 || abs(uNorm - 0.66) < 0.032
                    let recess = (z > z1 - 5.5 || x == xStart + 3)
                    canvas.set(x, y, color: (groove || recess) ? woodDark : wood)
                }
            }
        }
        let kp = project(u: 0.76, v: 0, z: 22, m: m)
        let kx = Int(kp.x.rounded()), ky = Int(kp.y.rounded())
        canvas.set(kx, ky, color: border); canvas.set(kx + 1, ky, color: knob)
        canvas.set(kx, ky + 1, color: knob); canvas.set(kx + 1, ky + 1, color: knob)

        if showFootprints {
            let fp = IsoPixelCanvas.pack(p.footprint)
            for step in [(0.70, 0.05), (0.74, 0.11), (0.69, 0.17), (0.73, 0.23)] {
                let pt = project(u: step.0, v: step.1, z: 0, m: m)
                let fx = Int(pt.x.rounded()), fy = Int(pt.y.rounded())
                canvas.set(fx, fy, color: fp); canvas.set(fx + 1, fy, color: fp); canvas.set(fx + 2, fy, color: fp)
                canvas.set(fx, fy + 1, color: fp); canvas.set(fx + 1, fy + 1, color: fp); canvas.set(fx + 2, fy + 1, color: fp)
                canvas.set(fx - 1, fy - 1, color: fp); canvas.set(fx + 1, fy - 2, color: fp); canvas.set(fx + 3, fy - 1, color: fp)
            }
        }
    }

    /// 3D 射线将四格窗户精确投射到木地板与地毯上（带柔和十字窗棂影子，随太阳角度自然移动）
    private func drawProjectedWindowFloorLight(
        on canvas: inout IsoPixelCanvas,
        m: GridMetrics,
        light: RoomTimeLighting
    ) {
        guard light.floorPatchStrength > 0.005 else { return }
        let v0 = 0.45, v1 = 0.73
        let z0 = 28.0, z1 = 70.0
        let tanU = light.rayReachU / z1
        let tanV = light.raySkewV / z1
        let isoYScale = m.halfW * isoSlope

        for y in 0..<m.gridH {
            for x in 0..<m.gridW {
                let a = (Double(x) - m.cx) / m.halfW
                let b = (Double(y) - m.topY) / isoYScale
                let u = 0.5 * (a + b)
                let v = 0.5 * (b - a)
                guard u >= 0.02 && u <= 0.98 && v >= 0.02 && v <= 0.98 else { continue }

                let zHit = u / tanU
                let vHit = v - zHit * tanV
                guard zHit >= z0 && zHit <= z1 && vHit >= v0 && vHit <= v1 else { continue }

                let zn = (zHit - z0) / (z1 - z0)
                let vn = (vHit - v0) / (v1 - v0)

                // 窗框外边缘柔化
                let edgeZ = min(zn, 1.0 - zn)
                let edgeV = min(vn, 1.0 - vn)
                let edgeFade = min(1.0, min(edgeZ, edgeV) / 0.08)

                // 十字窗棂在地板上留下的柔和阴影条（让四格窗光一眼可辨）
                let barZ = min(1.0, abs(zn - 0.5) / 0.055)
                let barV = min(1.0, abs(vn - 0.5) / 0.050)
                let mullionFactor = 0.22 + 0.78 * min(barZ, barV)

                // 越远离窗户光线略柔和衰减
                let distFade = 1.0 - zn * 0.26
                let strength = light.floorPatchStrength * CGFloat(edgeFade * mullionFactor * distFade)
                canvas.addWarmLight(x, y, r: light.floorPatchR, g: light.floorPatchG, b: light.floorPatchB, strength: strength)
            }
        }
    }

    /// 空气中从窗户玻璃斜射到地板光斑的体积丁达尔光柱（叠加在墙面与家具之上）
    private func drawVolumetricWindowShaft(
        on canvas: inout IsoPixelCanvas,
        m: GridMetrics,
        light: RoomTimeLighting
    ) {
        guard light.shaftStrength > 0.005 else { return }
        let v0 = 0.45, v1 = 0.73
        let z0 = 28.0, z1 = 70.0
        let tanU = light.rayReachU / z1
        let tanV = light.raySkewV / z1

        // 窗户上下两端与对应地板落点构成斜向光束包络
        let wTR = project(u: 0, v: v0, z: z1, m: m) // 窗户右上角
        let wBL = project(u: 0, v: v1, z: z0, m: m) // 窗户左下角
        let fTR = project(u: z1 * tanU, v: v0 + z1 * tanV, z: 0, m: m) // 地面最远右上角
        let fBL = project(u: z0 * tanU, v: v1 + z0 * tanV, z: 0, m: m) // 地面最近左下角

        // 用双线性逆参数化近似判断像素是否落在斜射光束带内
        let ax = wTR.x, ay = wTR.y
        let bx = wBL.x - wTR.x, by = wBL.y - wTR.y   // 沿窗户斜边方向 (s ∈ [0,1])
        let rx = fTR.x - wTR.x, ry = fTR.y - wTR.y   // 沿光线传播方向 (t ∈ [0,1])
        let det = bx * ry - by * rx
        guard abs(det) > 1.0 else { return }

        let minX = max(0, Int(floor(min(wTR.x, wBL.x, fTR.x, fBL.x))))
        let maxX = min(m.gridW - 1, Int(ceil(max(wTR.x, wBL.x, fTR.x, fBL.x))))
        let minY = max(0, Int(floor(min(wTR.y, wBL.y, fTR.y, fBL.y))))
        let maxY = min(m.gridH - 1, Int(ceil(max(wTR.y, wBL.y, fTR.y, fBL.y))))

        for y in minY...maxY {
            for x in minX...maxX {
                let dx = Double(x) - ax
                let dy = Double(y) - ay
                let s = (dx * ry - dy * rx) / det
                let t = (bx * dy - by * dx) / det
                guard s >= 0.0 && s <= 1.0 && t >= 0.02 && t <= 1.0 else { continue }

                // 两侧羽化 + 随距离柔和衰减 + 对应两列窗格的微弱分束条纹
                let sideFade = sin(s * .pi)
                let lengthFade = pow(1.0 - t, 0.85) * min(1.0, t / 0.08)
                let rayStreak = 0.72 + 0.28 * abs(cos((s - 0.5) * .pi * 2.0))
                let strength = light.shaftStrength * CGFloat(sideFade * lengthFade * rayStreak)
                canvas.addWarmLight(x, y, r: light.shaftR, g: light.shaftG, b: light.shaftB, strength: strength)
            }
        }

        if light.showDustMotes {
            let motes: [(Double, Double, Double)] = [
                (0.11, 0.56, 40), (0.18, 0.62, 30), (0.24, 0.53, 22),
                (0.14, 0.67, 36), (0.30, 0.58, 16), (0.21, 0.49, 28),
            ]
            let moteCol = IsoPixelCanvas.pack(hex("FFFDF4"))
            for (mu, mv, mz) in motes {
                let mp = project(u: mu, v: mv, z: mz, m: m)
                canvas.set(Int(mp.x.rounded()), Int(mp.y.rounded()), color: moteCol)
            }
        }
    }

    private func drawNightLampGlow(
        on canvas: inout IsoPixelCanvas,
        m: GridMetrics,
        strength mul: CGFloat
    ) {
        let poolCenter = project(u: 0.75, v: 0.36, z: 0, m: m)
        let innerCenter = project(u: 0.82, v: 0.31, z: 0, m: m)
        let isoYScale = m.halfW * isoSlope
        for y in 0..<m.gridH {
            for x in 0..<m.gridW {
                let a = (Double(x) - m.cx) / m.halfW
                let b = (Double(y) - m.topY) / isoYScale
                let u = 0.5 * (a + b)
                let v = 0.5 * (b - a)
                guard u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0 else { continue }

                let dx1 = (Double(x) - poolCenter.x) / 120.0
                let dy1 = (Double(y) - poolCenter.y) / 64.0
                let d1 = dx1 * dx1 + dy1 * dy1
                if d1 < 1.0 {
                    let s1 = CGFloat(pow(1.0 - d1, 1.45) * 0.46) * mul
                    canvas.addWarmLight(x, y, r: 1.0, g: 0.74, b: 0.24, strength: s1)
                }

                let dx2 = (Double(x) - innerCenter.x) / 56.0
                let dy2 = (Double(y) - innerCenter.y) / 30.0
                let d2 = dx2 * dx2 + dy2 * dy2
                if d2 < 1.0 {
                    let s2 = CGFloat(pow(1.0 - d2, 1.3) * 0.42) * mul
                    canvas.addWarmLight(x, y, r: 1.0, g: 0.88, b: 0.42, strength: s2)
                }
            }
        }
    }

    /// 三阶斜排像素 zZZ（对齐设计稿图 1 & 图 2）
    func drawThreeStepZzz(at origin: CGPoint, palette p: PixelPalette, ctx: CGContext) {
        let fg = p.isDark ? Self.zzzDarkFg : Self.zzzLightFg
        let out = p.isDark ? Self.zzzDarkOut : NSColor.white
        let zSmall = ["XXX", "..X", ".X.", "XXX"]
        let zMed = ["XXXX", "..X.", ".X..", "XXXX"]
        let zLarge = Sprites.zzz
        ScreenOverlayView.drawGrid(zSmall, palette: ["X": fg], x: origin.x.rounded(), y: origin.y.rounded(),
                                   px: 1.25, stickerOutline: true, outlineColor: out, ctx: ctx)
        ScreenOverlayView.drawGrid(zMed, palette: ["X": fg], x: (origin.x + 7).rounded(), y: (origin.y + 6).rounded(),
                                   px: 1.45, stickerOutline: true, outlineColor: out, ctx: ctx)
        ScreenOverlayView.drawGrid(zLarge, palette: ["X": fg], x: (origin.x + 15).rounded(), y: (origin.y + 13).rounded(),
                                   px: 1.65, stickerOutline: true, outlineColor: out, ctx: ctx)
    }

    func roomRaster(size: CGSize, paint: (CGContext) -> Void) -> CGImage? {
        let width = Int(ceil(size.width * artworkScale))
        let height = Int(ceil(size.height * artworkScale))
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: artworkScale, y: artworkScale)
        ctx.setShouldAntialias(false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        defer { NSGraphicsContext.restoreGraphicsState() }
        paint(ctx)
        return ctx.makeImage()
    }

    func zzzImageRect(at origin: CGPoint) -> CGRect {
        CGRect(x: origin.x - 4, y: origin.y - 4, width: 32, height: 30)
    }

    func drawSleepArtwork(at origin: CGPoint, palette p: PixelPalette, ctx: CGContext) {
        let rect = zzzImageRect(at: origin)
        if let raster = zzzImages[p.isDark] {
            ctx.draw(raster, in: rect)
        } else if let raster = roomRaster(size: rect.size, paint: {
            self.drawThreeStepZzz(at: CGPoint(x: 4, y: 4), palette: p, ctx: $0)
        }) {
            zzzImages[p.isDark] = raster
            ctx.draw(raster, in: rect)
        } else {
            drawThreeStepZzz(at: origin, palette: p, ctx: ctx)
        }
    }

    func bubbleImageRect(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: rect.minY - 6, width: rect.width, height: rect.height + 6)
    }

    func artwork(for key: BubbleKey, palette p: PixelPalette) -> BubbleArtwork {
        if let cached = bubbleArtwork[key] { return cached }
        let font = NSFont.systemFont(ofSize: key.isSpeech ? 11.5 : 11, weight: .bold)
        let fg = key.isSpeech ? Self.speechTextColor : p.textPrimary
        let text = NSAttributedString(string: key.text, attributes: [.font: font, .foregroundColor: fg])
        let textSize = text.size()
        let size = CGSize(width: max(28, ceil(textSize.width) + 14), height: 22)
        let rect = CGRect(origin: CGPoint(x: 0, y: 6), size: size)
        let raster = roomRaster(size: bubbleImageRect(rect).size) { ctx in
            self.paintBubble(text, textSize: textSize, in: rect, isSpeech: key.isSpeech, palette: p, ctx: ctx)
        }
        let art = BubbleArtwork(text: text, textSize: textSize, size: size, raster: raster)
        if bubbleArtwork.count >= 48 { bubbleArtwork.removeAll(keepingCapacity: true) }
        bubbleArtwork[key] = art
        return art
    }

    func positionBubble(_ text: String, centerX: CGFloat, bottomY: CGFloat, speech: Bool)
        -> (key: BubbleKey, rect: CGRect) {
        let key = BubbleKey(text: text, isSpeech: speech, isDark: roomPalette.isDark)
        let size = artwork(for: key, palette: roomPalette).size
        let x = min(max(6, centerX - size.width / 2), bounds.width - size.width - 6).rounded()
        let y = min(max(10, bottomY), bounds.height - size.height - 6).rounded()
        return (key, CGRect(origin: CGPoint(x: x, y: y), size: size))
    }

    func drawRoomBubble(_ key: BubbleKey, in rect: CGRect, palette p: PixelPalette, ctx: CGContext) {
        let art = artwork(for: key, palette: p)
        if let raster = art.raster {
            ctx.draw(raster, in: bubbleImageRect(rect))
        } else {
            paintBubble(art.text, textSize: art.textSize, in: rect, isSpeech: key.isSpeech, palette: p, ctx: ctx)
        }
    }

    /// 圆角像素气泡（带可爱小尾巴）或悬停铭牌
    func paintBubble(_ text: NSAttributedString, textSize: CGSize, in rect: CGRect,
                     isSpeech: Bool, palette p: PixelPalette, ctx: CGContext) {
        ctx.saveGState()
        ctx.setShouldAntialias(true)
        let bg = isSpeech ? NSColor.white : p.cardBg
        PixelDraw.drawPixelBox(in: rect, fill: bg, border: p.border, borderWidth: 2, cornerSteps: 2, ctx: ctx)
        if isSpeech {
            // 底部左侧小尾巴像素块
            ctx.setShouldAntialias(false)
            ctx.setFillColor(p.border.cgColor)
            ctx.fill(CGRect(x: rect.minX + 6, y: rect.minY - 3, width: 6, height: 3))
            ctx.fill(CGRect(x: rect.minX + 4, y: rect.minY - 5, width: 4, height: 2))
            ctx.setFillColor(bg.cgColor)
            ctx.fill(CGRect(x: rect.minX + 8, y: rect.minY - 1, width: 4, height: 3))
            ctx.setShouldAntialias(true)
        }
        text.draw(at: CGPoint(x: rect.minX + ((rect.width - textSize.width) / 2).rounded(),
                              y: rect.minY + ((rect.height - textSize.height) / 2).rounded()))
        ctx.restoreGState()
    }
}
