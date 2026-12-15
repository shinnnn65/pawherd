import AppKit

/// A theme-aware, square-edged scroller used by PawHerd's long-form panels.
final class PixelScroller: NSScroller {
    override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {
        let palette = AppearanceManager.shared.palette
        palette.panelBg.setFill()
        NSBezierPath(rect: slotRect).fill()

        let rail = NSRect(
            x: floor((bounds.midX - 4) / 2) * 2,
            y: bounds.minY + 2,
            width: 8,
            height: max(0, bounds.height - 4)
        )
        drawPixelBlock(rail, fill: palette.cardBg, border: palette.border)

        let highlight = NSRect(x: rail.minX + 2, y: rail.minY + 2, width: 2, height: max(0, rail.height - 4))
        palette.primaryBtnHighlight.setFill()
        NSBezierPath(rect: highlight).fill()
    }

    override func drawKnob() {
        let palette = AppearanceManager.shared.palette
        let knob = rect(for: .knob).insetBy(dx: 2, dy: 1)
        guard knob.width > 4, knob.height > 4 else { return }

        drawPixelBlock(knob, fill: palette.primaryBtnBg, border: palette.border)

        let highlight = NSRect(x: knob.minX + 2, y: knob.maxY - 4, width: max(0, knob.width - 4), height: 2)
        palette.primaryBtnHighlight.setFill()
        NSBezierPath(rect: highlight).fill()
    }

    private func drawPixelBlock(_ rect: NSRect, fill: NSColor, border: NSColor) {
        border.setFill()
        NSBezierPath(rect: rect).fill()
        fill.setFill()
        NSBezierPath(rect: rect.insetBy(dx: 2, dy: 2)).fill()
    }
}
