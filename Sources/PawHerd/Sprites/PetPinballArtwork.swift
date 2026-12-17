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
        exitRect: CGRect,
        hudText: String,
        exitLabel: String,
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

    static func drawSummaryCard(
        ctx: CGContext,
        boxOrigin: CGPoint,
        card: CGRect,
        playRect: CGRect,
        exitRect: CGRect,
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
        hiAttr.draw(in: CGRect(x: localCard.minX + 16, y: localCard.maxY - 110, width: localCard.width - 32, height: 22))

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
            let str = NSAttributedString(
                string: label,
                attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: NSColor.white]
            )
            let sSz = str.size()
            str.draw(at: CGPoint(x: local.midX - sSz.width / 2, y: local.midY - sSz.height / 2))
        }

        drawBtn(playRect, label: L10n.playAgain, baseColor: hex("0D9488"), strokeColor: hex("99F6E4"), hovered: hoverCode == 1, pressed: pressCode == 1)
        drawBtn(exitRect, label: L10n.exitAction, baseColor: hex("334155"), strokeColor: hex("94A3B8"), hovered: hoverCode == 2, pressed: pressCode == 2)

        NSGraphicsContext.restoreGraphicsState()
    }
}
