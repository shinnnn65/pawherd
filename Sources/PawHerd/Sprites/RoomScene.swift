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

    static func compose(width w: Int, height h: Int, isDark: Bool, layout: RoomLayout) -> IsoPixelCanvas {
        var canvas = IsoPixelCanvas(width: w, height: h, fill: hex("28130D"))
        let left = (w - width) / 2
        let top = (h - height) / 2
        let suffix = isDark ? "_night" : ""
        if let landscape = PixelPropLibrary.sceneImage(named: layout.theme.landscape + suffix),
           let room = PixelPropLibrary.sceneImage(named: layout.theme.shell + suffix) {
            canvas.drawLandscape(landscape, room: room)
        }
        layout.drawFurniture(isDark: isDark, project: { u, v, z in
            (Double(left + 380) + (u - v) * halfWidth, Double(top + 340) + (u + v) * halfWidth * slope - z)
        }) { prop, image, x, y in
            let tint: (CGFloat, CGFloat, CGFloat)
            if isDark && layout.theme == .classic && prop.asset != "winterLamp" && prop.asset != "winterShelf" {
                tint = prop.asset == "monstera" ? (0.48, 0.55, 0.70) : (0.77, 0.70, 0.72)
            } else {
                tint = (1, 1, 1)
            }
            canvas.drawImage(image, anchorX: x, anchorBottomY: y, tint: tint)
        }
        return canvas
    }
}
