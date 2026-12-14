import AppKit
import CoreGraphics

final class DesktopCursorOverlay {
    private final class ScreenOverlay {
        let frame: CGRect
        let panel: NSPanel
        let view: DesktopCursorView

        init(screen: NSScreen) {
            let panel = NSPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            let view = DesktopCursorView(
                frame: CGRect(origin: .zero, size: screen.frame.size),
                screenFrame: screen.frame
            )
            frame = screen.frame
            self.panel = panel
            self.view = view
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.cursorWindow)))
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
            panel.ignoresMouseEvents = true
            panel.hidesOnDeactivate = false

            panel.contentView = view
            panel.orderFrontRegardless()
        }
    }

    private var overlays: [ScreenOverlay] = []
    private(set) var isActive = false
    private var systemCursorIsHidden = false

    func rebuild(screens: [NSScreen]) {
        restoreSystemCursor()
        overlays.forEach { $0.panel.orderOut(nil) }
        overlays = screens.map(ScreenOverlay.init)
        isActive = false
    }

    func update(cursor: NSCursor?, at point: CGPoint) {
        guard let cursor, let overlay = overlays.first(where: { $0.frame.contains(point) }) else {
            restoreSystemCursor()
            return
        }

        if !systemCursorIsHidden {
            guard CGDisplayHideCursor(CGMainDisplayID()) == .success else {
                restoreSystemCursor()
                return
            }
            systemCursorIsHidden = true
        }

        for candidate in overlays where candidate !== overlay {
            candidate.view.update(cursor: nil, at: .zero)
        }
        overlay.view.update(cursor: cursor, at: point)
        if !isActive {
            overlay.panel.orderFrontRegardless()
        }
        isActive = true
    }

    func restoreSystemCursor() {
        guard isActive || systemCursorIsHidden else { return }
        overlays.forEach { $0.view.update(cursor: nil, at: .zero) }
        if systemCursorIsHidden {
            systemCursorIsHidden = CGDisplayShowCursor(CGMainDisplayID()) != .success
        }
        isActive = false
    }
}

private final class DesktopCursorView: NSView {
    private let screenFrame: CGRect
    private var cursor: NSCursor?
    private var pointerLocation = CGPoint.zero

    init(frame: NSRect, screenFrame: CGRect) {
        self.screenFrame = screenFrame
        super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    func update(cursor: NSCursor?, at point: CGPoint) {
        guard self.cursor !== cursor || pointerLocation != point else { return }
        self.cursor = cursor
        pointerLocation = point
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cursor else { return }
        let image = cursor.image
        let localPoint = CGPoint(
            x: pointerLocation.x - screenFrame.minX,
            y: screenFrame.maxY - pointerLocation.y
        )
        let imageRect = CGRect(
            x: localPoint.x - cursor.hotSpot.x,
            y: localPoint.y - cursor.hotSpot.y,
            width: image.size.width,
            height: image.size.height
        )
        image.draw(
            in: imageRect,
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: true,
            hints: nil
        )
    }
}
