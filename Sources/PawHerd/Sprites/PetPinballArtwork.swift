import AppKit

enum PinballBumperKind: Int, CaseIterable {
    case cloud
    case mushroom
    case star
}

/// Pixel-art bumpers, trampoline paddle, telegraph arrow, and shared HUD/summary drawers for Pet Pinball.
enum PetPinballArtwork {
    static let bumperPixel: CGFloat = 2.4

    static let cloudBumperRows: [String] = [
        "......KKKKKK......",
        "....KKHHHHHHKK....",
        "...KHHWWWWWWWHK...",
        "..KHWWWWWWWWWWWK..",
        ".KWWWWWWWWWWWWWWK.",
        "KWWWWWBBWWBBWWWWWK",
        "KWWWWWWBBBBWWWWWWK",
        "KBBBBWWWWWWWWBBBBK",
        ".KBBBBBBBBBBBBBBK.",
        "..KKDDDDDDDDDDKK..",
        "....KKKKKKKKKK....",
    ]

    static let cloudBumperPalette: [Character: NSColor] = [
        "K": hex("1E293B"),
        "H": hex("FFFFFF"),
        "W": hex("E0F2FE"),
        "B": hex("7DD3FC"),
        "D": hex("38BDF8"),
    ]

    static let cloudBumperFlashPalette: [Character: NSColor] = [
        "K": hex("92400E"),
        "H": hex("FFFFFF"),
        "W": hex("FEF9C3"),
        "B": hex("FDE047"),
        "D": hex("F59E0B"),
    ]

    static let mushroomBumperRows: [String] = [
        ".....KKKKKKKK.....",
        "...KKRRRRRRRRKK...",
        "..KRRWWWRRWWWRRK..",
        ".KRRWWWWWRWWWWWRK.",
        "KRRRRWWRRRRRWWRRRK",
        "KRRRRRRRRRRRRRRRRK",
        "KDDDDDDDDDDDDDDDDK",
        ".KKKKCCCCCCCCKKKK.",
        "....KCCCCCCCCK....",
        "....KCCSSSCCCK....",
        "....KKKKKKKKKK....",
    ]

    static let mushroomBumperPalette: [Character: NSColor] = [
        "K": hex("2D161E"),
        "R": hex("FB7185"),
        "D": hex("E11D48"),
        "W": hex("FFF1F2"),
        "C": hex("FEF3C7"),
        "S": hex("F59E0B"),
    ]

    static let mushroomBumperFlashPalette: [Character: NSColor] = [
        "K": hex("78350F"),
        "R": hex("FDE047"),
        "D": hex("F59E0B"),
        "W": hex("FFFFFF"),
        "C": hex("FEF9C3"),
        "S": hex("FBBF24"),
    ]

    static let starBumperRows: [String] = [
        "......KKK......",
        ".....KYYYK.....",
        "....KYWWWYK....",
        "....KYYYYYK....",
        "KKKKYYYYYYYKKKK",
        "KYYYYWWYYYYYYYK",
        ".KYYWWWWYYYYDK.",
        "..KYYYYYYYYDK..",
        "...KYYYYYDDK...",
        "..KYYYYYYDDDK..",
        "..KYYYYKKDDDK..",
        ".KYYYKK..KKDDK.",
        ".KYKK......KDK.",
        ".KK.........KK.",
    ]

    static let starBumperPalette: [Character: NSColor] = [
        "K": hex("451A03"),
        "Y": hex("FACC15"),
        "W": hex("FEF9C3"),
        "D": hex("EA580C"),
    ]

    static let starBumperFlashPalette: [Character: NSColor] = [
        "K": hex("78350F"),
        "Y": hex("FFFFFF"),
        "W": hex("FEF08A"),
        "D": hex("FACC15"),
    ]

    static func bumperRows(for kind: PinballBumperKind) -> [String] {
        switch kind {
        case .cloud: return cloudBumperRows
        case .mushroom: return mushroomBumperRows
        case .star: return starBumperRows
        }
    }

    static func bumperPalette(for kind: PinballBumperKind, flashing: Bool) -> [Character: NSColor] {
        switch kind {
        case .cloud: return flashing ? cloudBumperFlashPalette : cloudBumperPalette
        case .mushroom: return flashing ? mushroomBumperFlashPalette : mushroomBumperPalette
        case .star: return flashing ? starBumperFlashPalette : starBumperPalette
        }
    }

    static func bumperSize(for kind: PinballBumperKind) -> CGSize {
        let rows = bumperRows(for: kind)
        let cols = rows.map(\.count).max() ?? 18
        return CGSize(width: CGFloat(cols) * bumperPixel, height: CGFloat(rows.count) * bumperPixel)
    }

    static let telegraphArrowRows: [String] = [
        "....KKK....",
        "...KYYYK...",
        "..KYYYYYK..",
        ".KYYWWWYYK.",
        "KYYWWWWWYYK",
        "KKKKYYYKDDD",
        "...KYYYK...",
        "...KYYYK...",
        "...KDDDK...",
        "....KKK....",
    ]

    static let telegraphArrowPalette: [Character: NSColor] = [
        "K": hex("451A03"),
        "Y": hex("FACC15"),
        "W": hex("FEF9C3"),
        "D": hex("EA580C"),
    ]

    /// Draws the crisp pixel-art spring trampoline paddle in the current graphics context.
    /// Expects `paddleRect` in global/local context coordinates (Y-up).
    static func drawPaddle(
        in paddleRect: CGRect,
        compression: CGFloat,
        clutchGlow: CGFloat,
        ctx: CGContext
    ) {
        ctx.saveGState()
        ctx.setShouldAntialias(false)

        let px: CGFloat = 2
        let dip = min(6, max(0, compression) * 6)
        let deckHeight: CGFloat = 10
        let deckRect = CGRect(
            x: paddleRect.minX,
            y: paddleRect.maxY - deckHeight - dip,
            width: paddleRect.width,
            height: deckHeight
        )

        // Two pixel coil springs under the trampoline mat
        let springTop = deckRect.minY
        let springBase = paddleRect.minY
        let springH = max(4, springTop - springBase)
        for ratio in [CGFloat(0.24), CGFloat(0.76)] {
            let sx = (paddleRect.minX + paddleRect.width * ratio - 4).rounded()
            ctx.setFillColor(hex("1E293B").cgColor)
            ctx.fill(CGRect(x: sx - 1, y: springBase, width: 10, height: springH))
            ctx.setFillColor(hex("94A3B8").cgColor)
            ctx.fill(CGRect(x: sx, y: springBase + 1, width: 8, height: max(2, springH - 2)))
            ctx.setFillColor(hex("E2E8F0").cgColor)
            ctx.fill(CGRect(x: sx + 1, y: springBase + springH * 0.45, width: 6, height: 2))
        }

        // White outer sticker halo around deck
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.92).cgColor)
        ctx.fill(deckRect.insetBy(dx: -px, dy: -px))

        // Dark pixel outline
        ctx.setFillColor(hex("0F172A").cgColor)
        ctx.fill(deckRect)

        // Inner mat fill
        let inner = deckRect.insetBy(dx: px, dy: px)
        let clutchFrac: CGFloat = 0.16
        let capW = max(8, (inner.width * clutchFrac).rounded())
        let midRect = CGRect(x: inner.minX + capW, y: inner.minY, width: max(4, inner.width - capW * 2), height: inner.height)

        let matColor = clutchGlow > 0.05 ? hex("34D399") : hex("2DD4BF")
        let matHighlight = hex("CCFBF1")
        let matShadow = hex("0F766E")

        ctx.setFillColor(matColor.cgColor)
        ctx.fill(midRect)
        ctx.setFillColor(matHighlight.cgColor)
        ctx.fill(CGRect(x: midRect.minX, y: midRect.maxY - px, width: midRect.width, height: px))
        ctx.setFillColor(matShadow.cgColor)
        ctx.fill(CGRect(x: midRect.minX, y: midRect.minY, width: midRect.width, height: px))

        // Golden outer 15% clutch-save endcaps
        let capColor = clutchGlow > 0.05 ? hex("FEF08A") : hex("FBBF24")
        let capShadow = hex("D97706")
        let leftCap = CGRect(x: inner.minX, y: inner.minY, width: capW, height: inner.height)
        let rightCap = CGRect(x: inner.maxX - capW, y: inner.minY, width: capW, height: inner.height)
        for cap in [leftCap, rightCap] {
            ctx.setFillColor(capColor.cgColor)
            ctx.fill(cap)
            ctx.setFillColor(hex("FEF9C3").cgColor)
            ctx.fill(CGRect(x: cap.minX, y: cap.maxY - px, width: cap.width, height: px))
            ctx.setFillColor(capShadow.cgColor)
            ctx.fill(CGRect(x: cap.minX, y: cap.minY, width: cap.width, height: px))
        }

        // Center aiming chevron pixel pip
        let pipW: CGFloat = 6
        let pipRect = CGRect(x: (inner.midX - pipW / 2).rounded(), y: inner.minY + px, width: pipW, height: max(2, inner.height - px * 2))
        ctx.setFillColor(hex("F8FAFC").cgColor)
        ctx.fill(pipRect)

        ctx.restoreGState()
    }

    static func drawHudPill(
        ctx: CGContext,
        boxOrigin: CGPoint,
        hudRect: CGRect,
        helpRect: CGRect,
        exitRect: CGRect,
        hudText: String,
        exitLabel: String,
        helpHovered: Bool,
        helpPressed: Bool,
        exitHovered: Bool,
        exitPressed: Bool
    ) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

        let localHud = CGRect(origin: boxOrigin, size: hudRect.size)
        let outer = NSBezierPath(roundedRect: localHud.insetBy(dx: -1.5, dy: -1.5), xRadius: 8, yRadius: 8)
        NSColor.white.withAlphaComponent(0.92).setFill(); outer.fill()
        let bg = NSBezierPath(roundedRect: localHud, xRadius: 6, yRadius: 6)
        hex("0F172A").withAlphaComponent(0.94).setFill(); bg.fill()
        hex("2DD4BF").setStroke(); bg.lineWidth = 1.5; bg.stroke()

        let str = NSAttributedString(
            string: hudText,
            attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold), .foregroundColor: NSColor.white]
        )
        let sSz = str.size()
        str.draw(at: CGPoint(x: localHud.minX + 12, y: localHud.minY + (localHud.height - sSz.height) / 2))

        let localHelp = CGRect(
            x: boxOrigin.x + (helpRect.minX - hudRect.minX),
            y: boxOrigin.y + (helpRect.minY - hudRect.minY),
            width: helpRect.width,
            height: helpRect.height
        )
        let helpBase = hex("334155")
        let helpFill = helpPressed ? (helpBase.blended(withFraction: 0.24, of: .black) ?? helpBase)
            : (helpHovered ? (helpBase.blended(withFraction: 0.20, of: .white) ?? helpBase) : helpBase)
        let helpPath = NSBezierPath(roundedRect: localHelp, xRadius: 5, yRadius: 5)
        helpFill.setFill(); helpPath.fill()
        (helpHovered ? hex("FEF08A") : hex("94A3B8")).setStroke(); helpPath.lineWidth = 1.25; helpPath.stroke()
        let helpStr = NSAttributedString(
            string: "?",
            attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .heavy), .foregroundColor: NSColor.white]
        )
        let hSz = helpStr.size()
        helpStr.draw(at: CGPoint(x: localHelp.midX - hSz.width / 2, y: localHelp.midY - hSz.height / 2))

        let localExit = CGRect(
            x: boxOrigin.x + (exitRect.minX - hudRect.minX),
            y: boxOrigin.y + (exitRect.minY - hudRect.minY),
            width: exitRect.width,
            height: exitRect.height
        )
        let exitBase = hex("EF4444")
        let exitFill = exitPressed ? (exitBase.blended(withFraction: 0.24, of: .black) ?? exitBase)
            : (exitHovered ? (exitBase.blended(withFraction: 0.16, of: .white) ?? exitBase) : exitBase)
        let exitPath = NSBezierPath(roundedRect: localExit, xRadius: 5, yRadius: 5)
        exitFill.setFill(); exitPath.fill()
        (exitHovered ? hex("FEF08A") : hex("FCA5A5")).setStroke(); exitPath.lineWidth = 1.25; exitPath.stroke()
        let exitStr = NSAttributedString(
            string: exitLabel,
            attributes: [.font: NSFont.systemFont(ofSize: 10.5, weight: .bold), .foregroundColor: NSColor.white]
        )
        let eSz = exitStr.size()
        exitStr.draw(at: CGPoint(x: localExit.midX - eSz.width / 2, y: localExit.midY - eSz.height / 2))

        NSGraphicsContext.restoreGraphicsState()
    }

    static func summaryCardRect(in screen: CGRect) -> CGRect {
        let w: CGFloat = 384
        let h: CGFloat = 204
        return CGRect(
            x: (screen.midX - w / 2).rounded(),
            y: (screen.midY - h / 2 + 24).rounded(),
            width: w,
            height: h
        )
    }

    static func summarySwitchModeRect(card: CGRect) -> CGRect {
        CGRect(x: card.minX + 16, y: card.minY + 52, width: card.width - 32, height: 26)
    }

    static func summaryPlayAgainRect(card: CGRect) -> CGRect {
        let btnW = (card.width - 42) / 2
        return CGRect(x: card.minX + 16, y: card.minY + 14, width: btnW, height: 30)
    }

    static func summaryExitRect(card: CGRect) -> CGRect {
        let btnW = (card.width - 42) / 2
        return CGRect(x: card.minX + 16 + btnW + 10, y: card.minY + 14, width: btnW, height: 30)
    }

    static func drawSummaryCard(
        ctx: CGContext,
        boxOrigin: CGPoint,
        card: CGRect,
        playRect: CGRect,
        exitRect: CGRect,
        switchModeRect: CGRect? = nil,
        switchModeLabel: String = "",
        title: String,
        detail: String,
        highlightLine: String,
        hoverCode: Int,
        pressCode: Int
    ) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

        let localCard = CGRect(origin: boxOrigin, size: card.size)
        let outer = NSBezierPath(roundedRect: localCard.insetBy(dx: -2, dy: -2), xRadius: 10, yRadius: 10)
        NSColor.white.withAlphaComponent(0.92).setFill(); outer.fill()
        let bg = NSBezierPath(roundedRect: localCard, xRadius: 8, yRadius: 8)
        hex("0F172A").withAlphaComponent(0.95).setFill(); bg.fill()
        hex("14B8A6").setStroke(); bg.lineWidth = 2; bg.stroke()

        let titleAttr = NSAttributedString(
            string: title,
            attributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: .bold), .foregroundColor: NSColor.white]
        )
        titleAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 38, width: localCard.width - 32, height: 22))

        let detailAttr = NSAttributedString(
            string: detail,
            attributes: [.font: NSFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: hex("CBD5E1")]
        )
        detailAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 82, width: localCard.width - 32, height: 38))

        let hiAttr = NSAttributedString(
            string: highlightLine,
            attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .bold), .foregroundColor: hex("5EEAD4")]
        )
        hiAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 108, width: localCard.width - 32, height: 20))

        func drawBtn(_ globalRect: CGRect, label: String, baseColor: NSColor, strokeColor: NSColor, hovered: Bool, pressed: Bool, fontSize: CGFloat = 12) {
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
            let str = NSAttributedString(
                string: label,
                attributes: [.font: NSFont.systemFont(ofSize: fontSize, weight: .bold), .foregroundColor: NSColor.white]
            )
            let sSz = str.size()
            str.draw(at: CGPoint(x: local.midX - sSz.width / 2, y: local.midY - sSz.height / 2))
        }

        if let switchRect = switchModeRect, !switchModeLabel.isEmpty {
            drawBtn(switchRect, label: switchModeLabel, baseColor: hex("3730A3"), strokeColor: hex("A5B4FC"), hovered: hoverCode == 3, pressed: pressCode == 3, fontSize: 11.5)
        }
        drawBtn(playRect, label: L10n.playAgain, baseColor: hex("0D9488"), strokeColor: hex("99F6E4"), hovered: hoverCode == 1, pressed: pressCode == 1)
        drawBtn(exitRect, label: L10n.exitAction, baseColor: hex("334155"), strokeColor: hex("94A3B8"), hovered: hoverCode == 2, pressed: pressCode == 2)

        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: - Featured Tucked Dango Ball, 90° Integer Roll, Parachute Pose & Visual Tints

    static func rimColor(for mode: PinballVisualMode) -> NSColor? {
        switch mode {
        case .none:
            return nil
        case .tucking, .ball:
            return .white
        case .boostBall:
            return hex("FBBF24")
        case .parachute:
            return hex("7DD3FC")
        case .danger:
            return hex("FB7185")
        }
    }

    static func trailTintColor(for tint: PinballTrailTint) -> NSColor? {
        switch tint {
        case .none:
            return nil
        case .gold:
            return hex("FBBF24")
        case .coral:
            return hex("FB7185")
        case .cyan:
            return hex("7DD3FC")
        }
    }

    static func featuredBallCanvasSize(for standing: [String]) -> Int {
        let srcH = standing.count
        guard srcH > 0 else { return 25 }
        var top = srcH, bottom = -1
        for (r, row) in standing.enumerated() where row.contains(where: { $0 != "." }) {
            if r < top { top = r }
            if r > bottom { bottom = r }
        }
        guard bottom >= top else { return 25 }
        let opaqueH = bottom - top + 1
        let radius = max(8, min(13, Int((Double(opaqueH) * 0.31).rounded())))
        let featureReach = max(4, min(7, radius / 2 + 1))
        let half = radius + featureReach + 2
        return half * 2 + 1
    }

    static let parachutePadX = 5
    static let parachutePadTop = 3

    /// Generates a compact round pixel dango ball that preserves upper silhouette signature features
    /// (claws, rainbow crown, cloud cowlick, cat ears, etc.) hugged onto the ball rim.
    static func makeFeaturedTuckedBall(
        from standing: [String],
        eyeBackground: Character,
        dizzy: Bool
    ) -> [String] {
        let src = standing.map(Array.init)
        let srcH = src.count
        guard srcH > 0, let srcW = src.first?.count, srcW > 0 else { return standing }

        var top = srcH, bottom = -1, left = srcW, right = -1
        for r in 0..<srcH {
            for c in 0..<srcW where src[r][c] != "." {
                if r < top { top = r }
                if r > bottom { bottom = r }
                if c < left { left = c }
                if c > right { right = c }
            }
        }
        guard bottom >= top, right >= left else { return standing }

        let opaqueH = bottom - top + 1
        let radius = max(8, min(13, Int((Double(opaqueH) * 0.31).rounded())))
        let featureReach = max(4, min(7, radius / 2 + 1))
        let featurePull = max(3, radius / 3)
        let half = radius + featureReach + 2
        let size = half * 2 + 1

        let cx = Double(left + right) * 0.5
        let cy = Double(top + bottom) * 0.5

        var grid = Array(repeating: Array(repeating: Character("."), count: size), count: size)
        var coreMask = Array(repeating: Array(repeating: false, count: size), count: size)

        // Pass 1: Core round dango ball sampled from the center of the pet silhouette.
        let coreLimit = Double(radius) + 0.15
        for tr in 0..<size {
            let dy = Double(tr - half)
            for tc in 0..<size {
                let dx = Double(tc - half)
                let dist = hypot(dx, dy)
                guard dist <= coreLimit else { continue }
                coreMask[tr][tc] = true
                let sr = max(0, min(srcH - 1, Int((cy + dy * 0.92).rounded())))
                let sc = max(0, min(srcW - 1, Int((cx + dx * 0.92).rounded())))
                var ch = src[sr][sc]
                if ch == "." || ch == "K" {
                    let inR = max(0, min(srcH - 1, Int((cy + dy * 0.65).rounded())))
                    let inC = max(0, min(srcW - 1, Int((cx + dx * 0.65).rounded())))
                    let inward = src[inR][inC]
                    ch = (inward != "." && inward != "K") ? inward : eyeBackground
                }
                grid[tr][tc] = ch
            }
        }

        // Pass 2: Hug signature upper silhouette features (ears, claws, crown, cowlick) onto ball rim.
        let featureBottom = max(top, min(bottom, Int(cy - Double(radius) * 0.25)))
        let maxFeatureDist = Double(radius + featureReach)
        let protectedCoreChars: Set<Character> = ["E", "m", "W", "P"]
        for sr in top..<featureBottom {
            for sc in left...right {
                let ch = src[sr][sc]
                guard ch != ".", ch != "K" else { continue }
                let odx = (Double(sc) - cx) * 0.74
                let ody = (Double(sr) - cy) * 0.72 + Double(featurePull) * 0.38
                guard ody < 2.0, hypot(odx, ody) <= maxFeatureDist else { continue }
                let tr = half + Int(ody.rounded())
                let tc = half + Int(odx.rounded())
                guard tr > 0, tr < size - 1, tc > 0, tc < size - 1 else { continue }
                if coreMask[tr][tc] && protectedCoreChars.contains(grid[tr][tc]) {
                    continue
                }
                grid[tr][tc] = ch
            }
        }

        // Pass 3: Remove 1px orphan specks outside core.
        let beforeClean = grid
        for r in 1..<(size - 1) {
            for c in 1..<(size - 1) where beforeClean[r][c] != "." && !coreMask[r][c] {
                var neighbors = 0
                if beforeClean[r - 1][c] != "." { neighbors += 1 }
                if beforeClean[r + 1][c] != "." { neighbors += 1 }
                if beforeClean[r][c - 1] != "." { neighbors += 1 }
                if beforeClean[r][c + 1] != "." { neighbors += 1 }
                if neighbors <= 1 {
                    grid[r][c] = "."
                }
            }
        }

        // Pass 4: Crisp 1px dark inner outline ("K") around the opaque ball + features.
        let beforeOutline = grid
        for r in 0..<size {
            for c in 0..<size where beforeOutline[r][c] == "." {
                let hasOpaqueNeighbor =
                    (r > 0 && beforeOutline[r - 1][c] != ".") ||
                    (r + 1 < size && beforeOutline[r + 1][c] != ".") ||
                    (c > 0 && beforeOutline[r][c - 1] != ".") ||
                    (c + 1 < size && beforeOutline[r][c + 1] != ".")
                if hasOpaqueNeighbor {
                    grid[r][c] = "K"
                }
            }
        }

        // Pass 5: Optional >_< dizzy eyes for Star Boost / Overdrive.
        if dizzy {
            applyDizzyEyes(to: &grid, eyeBackground: eyeBackground, center: half, radius: radius)
        }

        return grid.map { String($0) }
    }

    private static func applyDizzyEyes(
        to grid: inout [[Character]],
        eyeBackground: Character,
        center: Int,
        radius: Int
    ) {
        let size = grid.count
        var eyeCols: [Int] = []
        var eyeRows: [Int] = []
        for r in 0..<size {
            for c in 0..<size where grid[r][c] == "E" {
                eyeRows.append(r)
                eyeCols.append(c)
                grid[r][c] = eyeBackground
            }
        }
        for (er, ec) in zip(eyeRows, eyeCols) {
            for dr in -1...1 {
                for dc in -1...1 {
                    let nr = er + dr
                    let nc = ec + dc
                    if (0..<size).contains(nr), (0..<size).contains(nc), grid[nr][nc] == "W" {
                        grid[nr][nc] = eyeBackground
                    }
                }
            }
        }

        let eyeY = eyeRows.isEmpty ? center : (eyeRows.reduce(0, +) / eyeRows.count)
        let sep = max(3, min(5, radius / 2))
        let leftX = center - sep
        let rightX = center + sep

        let leftPixels = [(eyeY - 1, leftX - 1), (eyeY, leftX), (eyeY + 1, leftX - 1)]
        let rightPixels = [(eyeY - 1, rightX + 1), (eyeY, rightX), (eyeY + 1, rightX + 1)]
        for (r, c) in leftPixels + rightPixels {
            if (1..<(size - 1)).contains(r), (1..<(size - 1)).contains(c),
               grid[r][c] != ".", grid[r][c] != "K" {
                grid[r][c] = "E"
            }
        }
    }

    /// Exact 90° clockwise integer pixel rotation (0, 1, 2, 3 steps) with zero anti-aliasing blur.
    static func rotate90(_ rows: [String], steps: Int) -> [String] {
        let s = ((steps % 4) + 4) % 4
        guard s != 0, !rows.isEmpty else { return rows }
        let grid = rows.map(Array.init)
        let h = grid.count
        guard let w = grid.first?.count, w > 0 else { return rows }

        switch s {
        case 1:
            var out = Array(repeating: Array(repeating: Character("."), count: h), count: w)
            for r in 0..<h {
                for c in 0..<w {
                    out[c][h - 1 - r] = grid[r][c]
                }
            }
            return out.map { String($0) }
        case 2:
            return grid.reversed().map { String($0.reversed()) }
        default:
            var out = Array(repeating: Array(repeating: Character("."), count: h), count: w)
            for r in 0..<h {
                for c in 0..<w {
                    out[w - 1 - c][r] = grid[r][c]
                }
            }
            return out.map { String($0) }
        }
    }

    /// Generates an open-armed parachute float pose for the Cloud Cushion slowdown state.
    static func makeParachutePose(
        withoutArms: [String],
        standing: [String],
        limbFill: Character,
        armRow: Int
    ) -> [String] {
        let baseRows = withoutArms.isEmpty ? standing : withoutArms
        let src = baseRows.map(Array.init)
        let h = src.count
        guard h > 0, let w = src.first?.count, w > 0 else { return standing }

        let padX = parachutePadX
        let padTop = parachutePadTop
        let outW = w + padX * 2
        let outH = h + padTop
        var grid = Array(repeating: Array(repeating: Character("."), count: outW), count: outH)

        for r in 0..<h {
            for c in 0..<w {
                grid[r + padTop][c + padX] = src[r][c]
            }
        }

        let shoulderR = max(padTop + 2, min(outH - 4, armRow + padTop))
        var leftEdge = outW / 2
        var rightEdge = outW / 2
        for dr in -2...2 {
            let rr = max(0, min(outH - 1, shoulderR + dr))
            if let first = grid[rr].firstIndex(where: { $0 != "." }), first < leftEdge {
                leftEdge = first
            }
            if let last = grid[rr].lastIndex(where: { $0 != "." }), last > rightEdge {
                rightEdge = last
            }
        }

        let armReach = 5
        for step in 0..<armReach {
            let lift = (step + 1) / 2
            let lc = leftEdge - step
            let rc = rightEdge + step
            let ar = shoulderR - lift
            for (r, c) in [(ar, lc), (ar + 1, lc), (ar, rc), (ar + 1, rc)] {
                if (1..<(outH - 1)).contains(r), (1..<(outW - 1)).contains(c) {
                    grid[r][c] = limbFill
                }
            }
        }

        let snapshot = grid
        for r in 0..<outH {
            for c in 0..<outW where snapshot[r][c] == "." {
                let adj =
                    (r > 0 && snapshot[r - 1][c] != ".") ||
                    (r + 1 < outH && snapshot[r + 1][c] != ".") ||
                    (c > 0 && snapshot[r][c - 1] != ".") ||
                    (c + 1 < outW && snapshot[r][c + 1] != ".")
                if adj {
                    grid[r][c] = "K"
                }
            }
        }

        return grid.map { String($0) }
    }
}
