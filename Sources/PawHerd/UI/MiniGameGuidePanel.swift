import AppKit

enum MiniGameGuideContext: Equatable {
    case lobby
    case inGame(isFirstLaunch: Bool)
}

// MARK: - Crisp Nearest-Neighbor Pixel Sprite Preview Box

private final class PixelGuideSpriteView: NSView {
    var rows: [String] = [] { didSet { needsDisplay = true } }
    var palette: [Character: NSColor] = [:] { didSet { needsDisplay = true } }
    var accentColor: NSColor = hex("F59E0B") { didSet { needsDisplay = true } }

    override var isOpaque: Bool { false }
    override var intrinsicContentSize: NSSize { NSSize(width: 52, height: 52) }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        PixelDraw.drawPixelBox(
            in: bounds,
            fill: p.isDark ? hex("111827") : hex("F5E6C8"),
            border: accentColor.withAlphaComponent(0.75),
            borderWidth: 2,
            cornerSteps: 1,
            ctx: ctx
        )

        let cols = rows.map(\.count).max() ?? 0
        let rowCount = rows.count
        guard cols > 0, rowCount > 0 else { return }
        let availW = bounds.width - 10
        let availH = bounds.height - 10
        let rawPx = min(availW / CGFloat(cols), availH / CGFloat(rowCount))
        let px = max(1.0, min(2.4, floor(rawPx * 2) / 2))
        let drawW = CGFloat(cols) * px
        let drawH = CGFloat(rowCount) * px
        let ox = ((bounds.width - drawW) / 2).rounded()
        let oy = ((bounds.height - drawH) / 2).rounded()

        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ScreenOverlayView.drawGrid(
            rows,
            palette: palette,
            x: ox,
            y: oy,
            px: px,
            stickerOutline: false,
            pixelBleed: 0.1,
            ctx: ctx
        )
        ctx.restoreGState()
    }
}

// MARK: - Key-Cap Badge Pill

private final class PixelGuideKeyBadge: NSView {
    var text: String = "" {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
        }
    }

    override var isOpaque: Bool { false }

    override var intrinsicContentSize: NSSize {
        let font = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .bold)
        let w = (text as NSString).size(withAttributes: [.font: font]).width
        return NSSize(width: max(54, ceil(w) + 14), height: 22)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        PixelDraw.drawPixelBox(
            in: bounds,
            fill: p.tabActiveBg,
            border: p.border,
            innerHighlight: p.tabActiveBorder.withAlphaComponent(0.6),
            borderWidth: 2,
            cornerSteps: 1,
            ctx: ctx
        )
        let font = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .bold)
        let attr = NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: p.tabActiveText]
        )
        let sz = attr.size()
        attr.draw(at: CGPoint(
            x: ((bounds.width - sz.width) / 2).rounded(),
            y: ((bounds.height - sz.height) / 2).rounded()
        ))
    }
}

// MARK: - Floating Pixel Panel with Keyboard Shortcuts (Enter / Space / Esc)

private final class MiniGameGuideWindow: NSPanel {
    var onConfirmKey: (() -> Void)?
    var onCancelKey: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 36, 76, 49: // Return, Enter, Space
            onConfirmKey?()
        case 53: // Esc
            onCancelKey?()
        default:
            super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        onCancelKey?()
    }
}

// MARK: - Quick Guide Card Controller (Shared by Lobby & Desktop Overlay)

final class MiniGameGuidePanelController {
    private let guideStore: MiniGameGuideStore
    private let panel: MiniGameGuideWindow
    private let rootCard = PixelPanelView()

    private let titleLabel = NSTextField(labelWithString: "")
    private let taglineLabel = NSTextField(wrappingLabelWithString: "")
    private let closeButton = PixelActionButton(title: "×", style: .secondary)

    private let controlsHeaderLabel = NSTextField(labelWithString: "")
    private let controlsStack = NSStackView()

    private let legendHeaderLabel = NSTextField(labelWithString: "")
    private let legendStack = NSStackView()

    private let goalBanner = PixelPanelView()
    private let goalLabel = NSTextField(wrappingLabelWithString: "")

    private let autoShowLabel = NSTextField(labelWithString: "")
    private let autoShowToggle = PixelToggleSwitch()
    private let shortcutHintLabel = NSTextField(labelWithString: "")
    private let primaryButton = PixelActionButton(title: "", style: .primary)

    private(set) var currentGame: MiniGameID = .hideAndSeek
    private(set) var currentContext: MiniGameGuideContext = .lobby
    private var dismissHandler: (() -> Void)?
    private var appearanceObserver: NSObjectProtocol?
    private var languageObserver: NSObjectProtocol?

    var isVisible: Bool { panel.isVisible }
    var panelFrame: CGRect { panel.frame }

    init(guideStore: MiniGameGuideStore) {
        self.guideStore = guideStore
        let rect = NSRect(x: 0, y: 0, width: 520, height: 420)
        panel = MiniGameGuideWindow(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false

        panel.onConfirmKey = { [weak self] in self?.dismiss() }
        panel.onCancelKey = { [weak self] in self?.dismiss() }

        buildUI()
        applyTheme()

        appearanceObserver = NotificationCenter.default.addObserver(
            forName: AppearanceManager.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyTheme()
            if self?.isVisible == true {
                self?.reloadContent()
            }
        }
        languageObserver = NotificationCenter.default.addObserver(
            forName: LocalizationManager.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            if self?.isVisible == true {
                self?.reloadContent()
            }
        }
    }

    deinit {
        if let appearanceObserver { NotificationCenter.default.removeObserver(appearanceObserver) }
        if let languageObserver { NotificationCenter.default.removeObserver(languageObserver) }
    }

    private func buildUI() {
        let content = NSView(frame: panel.contentRect(forFrameRect: panel.frame))
        panel.contentView = content

        rootCard.usesCardBackground = true
        rootCard.showsDropShadow = true
        rootCard.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(rootCard)

        NSLayoutConstraint.activate([
            rootCard.topAnchor.constraint(equalTo: content.topAnchor, constant: 4),
            rootCard.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -4),
            rootCard.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 4),
            rootCard.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -4),
        ])

        titleLabel.font = .systemFont(ofSize: 17, weight: .heavy)
        taglineLabel.font = .systemFont(ofSize: 12, weight: .medium)
        taglineLabel.maximumNumberOfLines = 2

        closeButton.minWidth = 30
        closeButton.buttonHeight = 28
        closeButton.fontSize = 14
        closeButton.target = self
        closeButton.action = #selector(onCloseTapped)

        let titleCol = NSStackView(views: [titleLabel, taglineLabel])
        titleCol.orientation = .vertical
        titleCol.alignment = .leading
        titleCol.spacing = 3

        let headerSpacer = NSView()
        headerSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let headerRow = NSStackView(views: [titleCol, headerSpacer, closeButton])
        headerRow.orientation = .horizontal
        headerRow.alignment = .top
        headerRow.spacing = 10

        controlsHeaderLabel.font = .systemFont(ofSize: 11.5, weight: .bold)
        controlsStack.orientation = .horizontal
        controlsStack.distribution = .fillEqually
        controlsStack.alignment = .top
        controlsStack.spacing = 10

        legendHeaderLabel.font = .systemFont(ofSize: 11.5, weight: .bold)
        legendStack.orientation = .horizontal
        legendStack.distribution = .fillEqually
        legendStack.alignment = .top
        legendStack.spacing = 8

        goalBanner.usesCardBackground = false
        goalBanner.showsDropShadow = false
        goalLabel.font = .systemFont(ofSize: 11.5, weight: .semibold)
        goalLabel.maximumNumberOfLines = 2
        goalLabel.translatesAutoresizingMaskIntoConstraints = false
        goalBanner.addSubview(goalLabel)
        NSLayoutConstraint.activate([
            goalLabel.topAnchor.constraint(equalTo: goalBanner.topAnchor, constant: 8),
            goalLabel.bottomAnchor.constraint(equalTo: goalBanner.bottomAnchor, constant: -8),
            goalLabel.leadingAnchor.constraint(equalTo: goalBanner.leadingAnchor, constant: 10),
            goalLabel.trailingAnchor.constraint(equalTo: goalBanner.trailingAnchor, constant: -10),
        ])

        autoShowLabel.font = .systemFont(ofSize: 11.5, weight: .medium)
        autoShowToggle.target = self
        autoShowToggle.action = #selector(onAutoShowToggled(_:))
        shortcutHintLabel.font = NSFont.monospacedSystemFont(ofSize: 10, weight: .medium)

        primaryButton.minWidth = 112
        primaryButton.buttonHeight = 34
        primaryButton.fontSize = 13
        primaryButton.target = self
        primaryButton.action = #selector(onPrimaryTapped)

        let toggleGroup = NSStackView(views: [autoShowToggle, autoShowLabel])
        toggleGroup.orientation = .horizontal
        toggleGroup.alignment = .centerY
        toggleGroup.spacing = 6

        let footerSpacer = NSView()
        footerSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let footerRow = NSStackView(views: [toggleGroup, footerSpacer, shortcutHintLabel, primaryButton])
        footerRow.orientation = .horizontal
        footerRow.alignment = .centerY
        footerRow.spacing = 10

        let mainStack = NSStackView(views: [
            headerRow,
            controlsHeaderLabel,
            controlsStack,
            legendHeaderLabel,
            legendStack,
            goalBanner,
            footerRow,
        ])
        mainStack.orientation = .vertical
        mainStack.alignment = .leading
        mainStack.spacing = 10
        mainStack.setCustomSpacing(6, after: controlsHeaderLabel)
        mainStack.setCustomSpacing(6, after: legendHeaderLabel)
        mainStack.setCustomSpacing(12, after: goalBanner)
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        rootCard.addSubview(mainStack)

        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: rootCard.topAnchor, constant: 16),
            mainStack.bottomAnchor.constraint(equalTo: rootCard.bottomAnchor, constant: -14),
            mainStack.leadingAnchor.constraint(equalTo: rootCard.leadingAnchor, constant: 16),
            mainStack.trailingAnchor.constraint(equalTo: rootCard.trailingAnchor, constant: -16),

            headerRow.widthAnchor.constraint(equalTo: mainStack.widthAnchor),
            controlsStack.widthAnchor.constraint(equalTo: mainStack.widthAnchor),
            legendStack.widthAnchor.constraint(equalTo: mainStack.widthAnchor),
            goalBanner.widthAnchor.constraint(equalTo: mainStack.widthAnchor),
            footerRow.widthAnchor.constraint(equalTo: mainStack.widthAnchor),
        ])
    }

    func present(
        for game: MiniGameID,
        context: MiniGameGuideContext,
        anchorScreen: CGRect? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        currentGame = game
        currentContext = context
        dismissHandler = onDismiss
        reloadContent()

        panel.contentView?.layoutSubtreeIfNeeded()
        let fitSize = panel.contentView?.fittingSize ?? NSSize(width: 520, height: 420)
        let targetW = max(512, min(580, ceil(fitSize.width)))
        let targetH = max(360, min(480, ceil(fitSize.height)))

        let screenRect = anchorScreen
            ?? NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let origin = CGPoint(
            x: (screenRect.midX - targetW / 2).rounded(),
            y: (screenRect.midY - targetH / 2 + 12).rounded()
        )
        panel.setFrame(CGRect(origin: origin, size: CGSize(width: targetW, height: targetH)), display: true)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: false)
    }

    func dismiss() {
        guard panel.isVisible else { return }
        guideStore.markSeen(currentGame)
        let handler = dismissHandler
        dismissHandler = nil
        panel.orderOut(nil)
        handler?()
    }

    private func reloadContent() {
        let info = MiniGameGuideContent.content(for: currentGame)
        let p = AppearanceManager.shared.palette

        titleLabel.stringValue = info.title
        taglineLabel.stringValue = info.tagline
        controlsHeaderLabel.stringValue = L10n.tr("核心操作", en: "Controls", ja: "基本操作")
        legendHeaderLabel.stringValue = L10n.tr("元素与机制", en: "Key Mechanics", ja: "ギミックと要素")
        goalLabel.stringValue = info.goalHint
        autoShowLabel.stringValue = L10n.tr("首次游玩自动弹出", en: "Auto-show on 1st play", ja: "初回プレイ時に自動表示")
        autoShowToggle.isOn = guideStore.autoShowIntroEnabled
        shortcutHintLabel.stringValue = "Enter / Esc"

        switch currentContext {
        case .lobby:
            primaryButton.title = L10n.tr("知道了", en: "Got It", ja: "わかった")
        case .inGame(let isFirstLaunch):
            primaryButton.title = isFirstLaunch
                ? L10n.tr("开始游戏", en: "Start", ja: "スタート")
                : L10n.tr("继续游戏", en: "Resume", ja: "つづける")
        }

        controlsStack.arrangedSubviews.forEach {
            controlsStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        for ctrl in info.controls {
            controlsStack.addArrangedSubview(makeControlCard(ctrl, palette: p))
        }

        legendStack.arrangedSubviews.forEach {
            legendStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        for item in info.legend {
            legendStack.addArrangedSubview(makeLegendCard(item, palette: p))
        }

        applyTheme()
    }

    private func makeControlCard(_ ctrl: MiniGameGuideControl, palette p: PixelPalette) -> NSView {
        let card = PixelPanelView()
        card.usesCardBackground = false
        card.showsDropShadow = false
        card.customFill = p.isDark ? hex("253049") : hex("F2E3C4")
        card.customBorder = p.border

        let badge = PixelGuideKeyBadge()
        badge.text = ctrl.badge

        let nameLabel = NSTextField(labelWithString: ctrl.title)
        nameLabel.font = .systemFont(ofSize: 12.5, weight: .bold)
        nameLabel.textColor = p.textPrimary

        let topRow = NSStackView(views: [badge, nameLabel])
        topRow.orientation = .horizontal
        topRow.alignment = .centerY
        topRow.spacing = 8

        let descLabel = NSTextField(wrappingLabelWithString: ctrl.detail)
        descLabel.font = .systemFont(ofSize: 11, weight: .regular)
        descLabel.textColor = p.textSecondary
        descLabel.maximumNumberOfLines = 3

        let stack = NSStackView(views: [topRow, descLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            descLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        return card
    }

    private func makeLegendCard(_ item: MiniGameGuideLegendItem, palette p: PixelPalette) -> NSView {
        let card = PixelPanelView()
        card.usesCardBackground = false
        card.showsDropShadow = false
        card.customFill = p.isDark ? hex("222C42") : hex("F5E8CD")
        card.customBorder = p.border

        let spriteView = PixelGuideSpriteView()
        spriteView.rows = item.spriteRows
        spriteView.palette = item.spritePalette
        spriteView.accentColor = hex(item.accentHex)

        let title = NSTextField(labelWithString: item.title)
        title.font = .systemFont(ofSize: 11.5, weight: .bold)
        title.textColor = p.textPrimary
        title.alignment = .center

        let desc = NSTextField(wrappingLabelWithString: item.detail)
        desc.font = .systemFont(ofSize: 10.5, weight: .regular)
        desc.textColor = p.textSecondary
        desc.alignment = .center
        desc.maximumNumberOfLines = 3

        let stack = NSStackView(views: [spriteView, title, desc])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -6),
            desc.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        return card
    }

    private func applyTheme() {
        let p = AppearanceManager.shared.palette
        rootCard.needsDisplay = true
        titleLabel.textColor = p.textPrimary
        taglineLabel.textColor = p.textSecondary
        controlsHeaderLabel.textColor = p.textSecondary
        legendHeaderLabel.textColor = p.textSecondary
        goalBanner.customFill = p.isDark ? hex("2C251C") : hex("F6E1AE")
        goalBanner.customBorder = p.tabActiveBorder
        goalBanner.needsDisplay = true
        goalLabel.textColor = p.isDark ? hex("FDE68A") : hex("5C3409")
        autoShowLabel.textColor = p.textSecondary
        shortcutHintLabel.textColor = p.textMuted
        autoShowToggle.needsDisplay = true
        primaryButton.needsDisplay = true
        closeButton.needsDisplay = true
    }

    @objc private func onCloseTapped() {
        dismiss()
    }

    @objc private func onPrimaryTapped() {
        dismiss()
    }

    @objc private func onAutoShowToggled(_ sender: PixelToggleSwitch) {
        guideStore.setAutoShowIntroEnabled(sender.isOn)
    }
}
