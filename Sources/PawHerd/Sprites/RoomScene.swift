import AppKit

/// Native artwork coordinates, with equal padding on both sides of the longer axis.
enum RoomScene {
    static var usesArtwork: Bool {
        availableThemes.contains(AppearanceManager.shared.worldTheme)
    }

    private static let availableThemes = Set(WorldTheme.allCases.filter { theme in
        [theme.shell, theme.landscape].allSatisfy { name in
            PixelPropLibrary.resolveURL(for: name) != nil && PixelPropLibrary.resolveURL(for: name + "_night") != nil
        }
    })

    static let width = 760
    static let height = 730
    static let halfWidth = 360.0
    static let slope = 0.5

    static func metrics(for size: CGSize) -> PetRoomCanvasView.GridMetrics {
        let aspect = size.width / size.height
        let w = max(width, Int((CGFloat(height) * aspect).rounded()))
        let h = max(height, Int((CGFloat(width) / aspect).rounded()))
        return (w, h, Double((w - width) / 2 + 380), Double((h - height) / 2 + 340), halfWidth)
    }

    static func compose(width w: Int, height h: Int, isDark: Bool, layout: RoomLayout,
                        lighting: RoomTimeLighting? = nil) -> IsoPixelCanvas {
        let light = lighting ?? (isDark ? .night : .day)
        var canvas = IsoPixelCanvas(width: w, height: h, fill: hex("28130D"))
        let left = (w - width) / 2
        let top = (h - height) / 2
        let suffix = isDark ? "_night" : ""
        if let landscape = PixelPropLibrary.sceneImage(named: layout.theme.landscape + suffix),
           let room = PixelPropLibrary.sceneImage(named: layout.theme.shell + suffix) {
            canvas.drawLandscape(landscape, room: room, lighting: light)
        }
        // Project onto wood and rugs before painting upright furniture.
        let metrics: PetRoomCanvasView.GridMetrics = (w, h, Double(left + 380), Double(top + 340), halfWidth)
        func drawLight() {
            canvas.drawProjectedWindowFloorLight(m: metrics, isoSlope: slope, themed: true, light: light)
        }
        var lit = false
        layout.drawFurniture(isDark: isDark, project: { u, v, z in
            (Double(left + 380) + (u - v) * halfWidth, Double(top + 340) + (u + v) * halfWidth * slope - z)
        }) { prop, image, x, y in
            if !lit && prop.layer != .ground {
                drawLight()
                lit = true
            }
            let tint: (CGFloat, CGFloat, CGFloat)
            if isDark && layout.theme == .classic && prop.asset != "winterLamp" && prop.asset != "winterShelf" {
                tint = prop.asset == "monstera" ? (0.48, 0.55, 0.70) : (0.77, 0.70, 0.72)
            } else {
                tint = (1, 1, 1)
            }
            canvas.drawImage(image, anchorX: x, anchorBottomY: y, tint: tint)
        }
        if !lit { drawLight() }
        return canvas
    }
}

extension RoomScene {
    /// Glass in artwork coordinates. The lower panes retain the forest painted into each theme.
    static let glass: CGPath = {
        let path = CGMutablePath()
        let panes: [[CGPoint]] = [
            [.init(x: 141, y: 206), .init(x: 172, y: 193), .init(x: 172, y: 248),
             .init(x: 122, y: 269), .init(x: 136, y: 231)],
            [.init(x: 185, y: 188), .init(x: 220, y: 174), .init(x: 238, y: 222), .init(x: 185, y: 244)],
            [.init(x: 118, y: 282), .init(x: 172, y: 260), .init(x: 172, y: 327),
             .init(x: 117, y: 350), .init(x: 111, y: 305)],
            [.init(x: 185, y: 255), .init(x: 239, y: 233), .init(x: 239, y: 299), .init(x: 185, y: 322)]
        ]
        for pane in panes {
            path.addLines(between: pane)
            path.closeSubpath()
        }
        return path
    }()

    private static func drawShaft(in ctx: CGContext, lighting light: RoomTimeLighting) {
        let color = NSColor(srgbRed: light.shaftR, green: light.shaftG, blue: light.shaftB, alpha: 1)
        let colors = [0.0, 0.50, 0.22, 0.0].map { color.withAlphaComponent($0 * light.shaftStrength).cgColor }
        guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray,
                                        locations: [0, 0.26, 0.82, 1]) else { return }
        let reach = light.rayReachU * 0.74
        let dx = (reach - light.raySkewV) * halfWidth
        let dy = (reach + light.raySkewV) * halfWidth * slope
        for x in [119.0, 185.0] {
            let start = CGPoint(x: x, y: 252 - (x - 179) * 0.42)
            let end = CGPoint(x: x + dx, y: 340 + (380 - x) * slope + dy)
            ctx.saveGState()
            ctx.addLines(between: [start, CGPoint(x: start.x + 54, y: start.y - 23),
                                   CGPoint(x: end.x + 54, y: end.y - 27), end])
            ctx.closePath()
            ctx.clip()
            ctx.drawLinearGradient(gradient, start: start, end: end, options: [])
            ctx.restoreGState()
        }
    }

    static func drawWindow(in ctx: CGContext, lighting light: RoomTimeLighting) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        drawShaft(in: ctx, lighting: light)
        ctx.addPath(glass)
        ctx.clip()
        // The sky fades into the treetops along the sloping sill. Cover the original fixed sun/moon.
        let colors = [light.skyTop, light.skyMid, light.skyBottom.withAlphaComponent(0.48),
                      light.skyBottom.withAlphaComponent(0.12)].map { ($0.usingColorSpace(.sRGB) ?? $0).cgColor }
        if let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray,
                                     locations: [0, 0.32, 0.52, 1]) {
            ctx.drawLinearGradient(gradient, start: .init(x: 179, y: 190), end: .init(x: 228, y: 307),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        ctx.setShouldAntialias(false)
        if light.starAlpha > 0 {
            ctx.setFillColor(NSColor.white.withAlphaComponent(light.starAlpha).cgColor)
            for (x, y) in [(144, 213), (155, 234), (166, 205), (194, 217), (209, 190), (223, 205)] {
                ctx.fill(CGRect(x: x, y: y, width: 2, height: 2))
            }
        }
        if light.cloudAlpha > 0 {
            ctx.setFillColor(NSColor.white.withAlphaComponent(light.cloudAlpha * 0.56).cgColor)
            for (x, y) in [(139.0, 239.0), (216.0, 204.0)] {
                let center = (x + light.cloudShiftV * 400).rounded()
                ctx.fill(CGRect(x: center - 15, y: y, width: 30, height: 4))
                ctx.fill(CGRect(x: center - 8, y: y - 4, width: 14, height: 4))
            }
        }
        func orb(v: Double, z: Double, color: NSColor, alpha: CGFloat) {
            guard alpha > 0 else { return }
            let x = (179 + (0.59 - v) * 350).rounded()
            let y = (226 - (x - 179) * 0.41 - (z - 33) * 0.78).rounded()
            ctx.setFillColor(color.withAlphaComponent(alpha).cgColor)
            ctx.setShadow(offset: .zero, blur: 12, color: color.withAlphaComponent(alpha * 0.8).cgColor)
            ctx.fillEllipse(in: CGRect(x: x - 10, y: y - 10, width: 20, height: 20))
        }
        orb(v: light.sunV, z: light.sunZ, color: light.sunColor, alpha: light.sunAlpha)
        orb(v: light.moonV, z: light.moonZ, color: hex("E0F2FF"), alpha: light.moonAlpha)
    }
}
