import AppKit
import QuartzCore

/// Dedicated Achievement Medal Wall with 3-state claim flow, shake-to-unlock affordance,
/// pixel star burst unlock animation, and click-to-inspect detail overlay.
final class AchievementsViewController: NSViewController {
    let store: AchievementStore

    private let summaryPanel = PixelPanelView()
    private let unlockedCountLabel = NSTextField(labelWithString: "")
    private let rarityStack = NSStackView()
    private var rarityBadges: [(rarity: AchievementRarity, panel: PixelPanelView, dot: NSView, label: NSTextField)] = []

    private let scrollView = NSScrollView()
    private let docView = FlippedAchievementsDocumentView()
    private var cardViews: [AchievementID: AchievementMedalCardView] = [:]

    private var detailOverlay: AchievementDetailOverlayView?

    private var isActive = false
    private var animTimer: Timer?
    private var animTime: Double = 0
    private var lastTickTime: CFTimeInterval = CACurrentMediaTime()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    init(store: AchievementStore) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    deinit {
        animTimer?.invalidate()
    }

    override func loadView() {
        view = NSView()

        // 1. Minimalist summary bar (unlocked count + 4 rarity tier counts; zero progress bars, zero filter UI)
        summaryPanel.translatesAutoresizingMaskIntoConstraints = false
        unlockedCountLabel.font = .systemFont(ofSize: 15, weight: .bold)

        rarityStack.orientation = .horizontal
        rarityStack.spacing = 8
        rarityStack.alignment = .centerY
        for rarity in AchievementRarity.allCases {
            let pill = PixelPanelView()
            pill.usesCardBackground = false
            pill.showsDropShadow = false

            let dot = NSView()
            dot.wantsLayer = true
            dot.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 8),
                dot.heightAnchor.constraint(equalToConstant: 8),
            ])

            let lbl = NSTextField(labelWithString: "")
            lbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)

            let inner = NSStackView(views: [dot, lbl])
            inner.orientation = .horizontal
            inner.spacing = 5
            inner.alignment = .centerY
            inner.translatesAutoresizingMaskIntoConstraints = false
            pill.addSubview(inner)
            NSLayoutConstraint.activate([
                inner.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 9),
                inner.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -9),
                inner.topAnchor.constraint(equalTo: pill.topAnchor, constant: 5),
                inner.bottomAnchor.constraint(equalTo: pill.bottomAnchor, constant: -5),
            ])

            rarityBadges.append((rarity, pill, dot, lbl))
            rarityStack.addArrangedSubview(pill)
        }

        let summaryRow = NSStackView(views: [unlockedCountLabel, NSView(), rarityStack])
        summaryRow.orientation = .horizontal
        summaryRow.alignment = .centerY
        summaryRow.spacing = 12
        summaryRow.translatesAutoresizingMaskIntoConstraints = false
        summaryPanel.addSubview(summaryRow)
        NSLayoutConstraint.activate([
            summaryRow.leadingAnchor.constraint(equalTo: summaryPanel.leadingAnchor, constant: 16),
            summaryRow.trailingAnchor.constraint(equalTo: summaryPanel.trailingAnchor, constant: -16),
            summaryRow.topAnchor.constraint(equalTo: summaryPanel.topAnchor, constant: 12),
            summaryRow.bottomAnchor.constraint(equalTo: summaryPanel.bottomAnchor, constant: -12),
        ])

        // 2. Scrollable responsive pixel medal wall
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .legacy
        scrollView.verticalScroller = PixelScroller()
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        scrollView.documentView = docView

        buildMedalGrid()

        view.addSubview(summaryPanel)
        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            summaryPanel.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            summaryPanel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            summaryPanel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            scrollView.topAnchor.constraint(equalTo: summaryPanel.bottomAnchor, constant: 12),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -14),
        ])

        applyTheme()
        reloadData()
        layoutMedalGrid(forWidth: max(520, scrollView.contentSize.width))
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        layoutMedalGrid(forWidth: scrollView.contentSize.width)
    }

    private func buildMedalGrid() {
        for (index, id) in AchievementID.allCases.enumerated() {
            let card = AchievementMedalCardView(id: id, phaseOffset: Double(index) * 0.42)
            card.onClick = { [weak self] clickedID in
                self?.handleCardClick(clickedID)
            }
            cardViews[id] = card
            docView.addSubview(card)
        }
    }

    private func layoutMedalGrid(forWidth availableWidth: CGFloat) {
        let all = AchievementID.allCases
        let w = max(360, availableWidth)
        let pad: CGFloat = 2
        let spacing: CGFloat = 12
        let minCardWidth: CGFloat = 164
        let cardHeight: CGFloat = 152

        let usableWidth = w - pad * 2
        let columns = max(2, min(7, Int(floor((usableWidth + spacing) / (minCardWidth + spacing)))))
        let colWidth = floor((usableWidth - spacing * CGFloat(columns - 1)) / CGFloat(columns))

        for (idx, id) in all.enumerated() {
            guard let card = cardViews[id] else { continue }
            let col = idx % columns
            let row = idx / columns
            let x = pad + CGFloat(col) * (colWidth + spacing)
            let y = pad + CGFloat(row) * (cardHeight + spacing)
            card.frame = CGRect(x: x, y: y, width: colWidth, height: cardHeight)
        }

        let rows = max(1, (all.count + columns - 1) / columns)
        let totalHeight = max(200, pad + CGFloat(rows) * cardHeight + CGFloat(max(0, rows - 1)) * spacing + 10)
        docView.frame = CGRect(x: 0, y: 0, width: w, height: totalHeight)
    }

    func setActive(_ active: Bool) {
        isActive = active
        if !active {
            dismissDetailOverlay()
        }
        updateAnimationTimer()
    }

    func reloadLanguage() {
        guard isViewLoaded else { return }
        for (id, card) in cardViews {
            card.reloadLanguage()
            _ = id
        }
        reloadData()
        detailOverlay?.reloadLanguage()
    }

    func reloadData() {
        guard isViewLoaded else { return }
        let claimed = store.claimedCount
        unlockedCountLabel.stringValue = L10n.tr(
            "已解锁 \(claimed) 枚",
            en: "\(claimed) Unlocked",
            ja: "\(claimed) 枚獲得"
        )
        for item in rarityBadges {
            let count = store.claimedCount(for: item.rarity)
            item.label.stringValue = "\(item.rarity.label) \(count)"
        }
        for id in AchievementID.allCases {
            cardViews[id]?.updateState(store.state(for: id))
        }
        applyTheme()
        updateAnimationTimer()
    }

    func applyTheme() {
        guard isViewLoaded else { return }
        let p = AppearanceManager.shared.palette
        unlockedCountLabel.textColor = p.textPrimary
        summaryPanel.needsDisplay = true

        for item in rarityBadges {
            let accent = item.rarity.accentColor(isDark: p.isDark)
            item.panel.customFill = item.rarity.badgeFillColor(isDark: p.isDark)
            item.panel.customBorder = accent.withAlphaComponent(p.isDark ? 0.55 : 0.45)
            item.dot.layer?.backgroundColor = accent.cgColor
            item.label.textColor = p.textPrimary
            item.panel.needsDisplay = true
        }

        for card in cardViews.values {
            card.applyTheme()
        }
        detailOverlay?.applyTheme()
    }

    private func handleCardClick(_ id: AchievementID) {
        let currentState = store.state(for: id)
        if currentState == .readyToClaim {
            guard store.claim(id) else { return }
            SoundEffectsManager.shared.play(.achievementClaim(for: id.rarity))
            reloadData()
            cardViews[id]?.triggerUnlockCelebration()
            updateAnimationTimer()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
                guard let self, self.isActive else { return }
                self.presentDetailOverlay(for: id, justUnlocked: true)
            }
        } else {
            presentDetailOverlay(for: id, justUnlocked: false)
        }
    }

    private func presentDetailOverlay(for id: AchievementID, justUnlocked: Bool) {
        dismissDetailOverlay()
        let entry = store.entry(for: id)
        let dateText = (entry.claimedAt ?? entry.earnedAt).map { Self.dateFormatter.string(from: $0) }
        let overlay = AchievementDetailOverlayView(
            id: id,
            state: entry.state,
            unlockedDateText: dateText,
            justUnlocked: justUnlocked
        )
        overlay.onDismiss = { [weak self] in
            self?.dismissDetailOverlay()
        }
        overlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        detailOverlay = overlay
    }

    private func dismissDetailOverlay() {
        detailOverlay?.removeFromSuperview()
        detailOverlay = nil
    }

    private func updateAnimationTimer() {
        let needsAnim = isActive && (
            store.readyToClaimCount > 0 || cardViews.values.contains(where: \.isAnimatingUnlock)
        )
        if needsAnim {
            guard animTimer == nil else { return }
            lastTickTime = CACurrentMediaTime()
            let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                self?.stepAnimations()
            }
            timer.tolerance = 1.0 / 60.0
            RunLoop.main.add(timer, forMode: .common)
            animTimer = timer
        } else {
            animTimer?.invalidate()
            animTimer = nil
            for card in cardViews.values {
                card.resetIdleMotion()
            }
        }
    }

    private func stepAnimations() {
        let now = CACurrentMediaTime()
        let dt = min(0.05, max(0.001, now - lastTickTime))
        lastTickTime = now
        animTime += dt

        var anyAnimating = false
        for card in cardViews.values {
            if card.stepAnimation(time: animTime, dt: dt) {
                anyAnimating = true
            }
        }
        if !anyAnimating && store.readyToClaimCount == 0 {
            updateAnimationTimer()
        }
    }
}

private final class FlippedAchievementsDocumentView: NSView {
    override var isFlipped: Bool { true }
}

// MARK: - Medal Card View (3 States + Shake Affordance + Pixel Star Burst)

private final class AchievementMedalCardView: NSView {
    private struct BurstParticle {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var life: Double
        var maxLife: Double
        var color: NSColor
        var scale: CGFloat
    }

    let id: AchievementID
    private let phaseOffset: Double
    var onClick: ((AchievementID) -> Void)?

    private(set) var state: AchievementState = .locked
    private var isHovered = false
    private var isPressed = false
    private var tracking: NSTrackingArea?

    // Shake + unlock celebration animation state
    private var shakeAngle: CGFloat = 0
    private var shakeOffsetX: CGFloat = 0
    private var glowPulse: CGFloat = 0
    private var popElapsed: Double = -1
    private var particles: [BurstParticle] = []

    var isAnimatingUnlock: Bool {
        popElapsed >= 0 || !particles.isEmpty
    }

    init(id: AchievementID, phaseOffset: Double) {
        self.id = id
        self.phaseOffset = phaseOffset
        super.init(frame: .zero)
        setAccessibilityRole(.button)
        setAccessibilityLabel(id.title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 180, height: 152)
    }

    override var isOpaque: Bool { false }

    func updateState(_ newState: AchievementState) {
        state = newState
        if state != .readyToClaim {
            shakeAngle = 0
            shakeOffsetX = 0
            glowPulse = 0
        }
        needsDisplay = true
    }

    func reloadLanguage() {
        setAccessibilityLabel(id.title)
        needsDisplay = true
    }

    func applyTheme() {
        needsDisplay = true
    }

    func resetIdleMotion() {
        if shakeAngle != 0 || shakeOffsetX != 0 || glowPulse != 0 {
            shakeAngle = 0
            shakeOffsetX = 0
            glowPulse = 0
            needsDisplay = true
        }
    }

    func triggerUnlockCelebration() {
        popElapsed = 0
        particles.removeAll(keepingCapacity: true)
        let isDark = AppearanceManager.shared.palette.isDark
        let accent = id.rarity.accentColor(isDark: isDark)
        let colors: [NSColor] = [hex("FDE047"), .white, accent, hex("F59E0B")]
        let cx = bounds.midX
        let cy = bounds.midY + 12
        let count = 14
        for i in 0..<count {
            let angle = (Double(i) / Double(count)) * .pi * 2.0 + Double.random(in: -0.18...0.18)
            let speed = CGFloat.random(in: 75...165)
            particles.append(BurstParticle(
                x: cx,
                y: cy,
                vx: cos(angle) * speed,
                vy: sin(angle) * speed + 24,
                life: 0,
                maxLife: Double.random(in: 0.48...0.72),
                color: colors[i % colors.count],
                scale: CGFloat.random(in: 1.6...2.4)
            ))
        }
        needsDisplay = true
    }

    func stepAnimation(time: Double, dt: Double) -> Bool {
        var dirty = false

        if state == .readyToClaim {
            let cycle = (time + phaseOffset).truncatingRemainder(dividingBy: 2.2)
            glowPulse = CGFloat(0.5 + 0.5 * sin((time + phaseOffset) * 3.8))
            if cycle < 0.55 {
                let p = cycle / 0.55
                let env = sin(p * .pi)
                let wave = sin(p * .pi * 6.0)
                shakeAngle = CGFloat(wave * env * 0.11)
                shakeOffsetX = CGFloat(wave * env * 2.5)
            } else {
                shakeAngle = 0
                shakeOffsetX = 0
            }
            dirty = true
        }

        if popElapsed >= 0 {
            popElapsed += dt
            if popElapsed >= 0.45 {
                popElapsed = -1
            }
            dirty = true
        }

        if !particles.isEmpty {
            let fdt = CGFloat(dt)
            for i in particles.indices {
                particles[i].life += dt
                particles[i].x += particles[i].vx * fdt
                particles[i].y += particles[i].vy * fdt
                particles[i].vy -= 210 * fdt
            }
            particles.removeAll { $0.life >= $0.maxLife }
            dirty = true
        }

        if dirty {
            needsDisplay = true
        }
        return state == .readyToClaim || isAnimatingUnlock
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        isPressed = false
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        isPressed = true
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        isPressed = false
        needsDisplay = true
        if inside {
            onClick?(id)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = AppearanceManager.shared.palette
        let isDark = p.isDark
        let rarityColor = id.rarity.accentColor(isDark: isDark)

        let pressOffset: CGFloat = isPressed ? -1 : 0
        let boxRect = CGRect(x: 0, y: max(0, 2 + pressOffset), width: bounds.width - 2, height: bounds.height - 2)

        let fill: NSColor
        let border: NSColor
        let highlight: NSColor?
        switch state {
        case .locked:
            let base = isDark ? p.panelBg : p.cardBg.blended(withFraction: 0.12, of: p.panelBg) ?? p.cardBg
            fill = isHovered ? (base.blended(withFraction: 0.06, of: .white) ?? base) : base
            border = isHovered ? p.border.withAlphaComponent(0.75) : p.border.withAlphaComponent(0.45)
            highlight = nil
        case .readyToClaim:
            let gold = hex("F5A623")
            let tintAlpha: CGFloat = isDark ? (0.14 + 0.08 * glowPulse) : (0.12 + 0.08 * glowPulse)
            fill = p.cardBg.blended(withFraction: tintAlpha, of: gold) ?? p.cardBg
            border = gold.blended(withFraction: 0.25 * glowPulse, of: hex("FFF3B0")) ?? gold
            highlight = hex("FFE082").withAlphaComponent(0.75)
        case .claimed:
            let base = p.cardBg
            fill = isHovered ? (base.blended(withFraction: 0.06, of: rarityColor) ?? base) : base
            border = isHovered ? rarityColor : p.border
            highlight = rarityColor.withAlphaComponent(isDark ? 0.30 : 0.24)
        }

        PixelDraw.drawPixelBox(
            in: boxRect,
            fill: fill,
            border: border,
            innerHighlight: highlight,
            dropShadow: isPressed ? nil : p.shadow,
            borderWidth: 2,
            cornerSteps: 2,
            ctx: ctx
        )

        // Small pulsing golden indicator square in top-right for readyToClaim
        if state == .readyToClaim {
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            let dotSize: CGFloat = 10
            let dx = boxRect.maxX - dotSize - 10
            let dy = boxRect.maxY - dotSize - 10
            ctx.setFillColor(hex("32221D").cgColor)
            ctx.fill(CGRect(x: dx - 2, y: dy - 2, width: dotSize + 4, height: dotSize + 4))
            ctx.setFillColor(hex("FACC15").cgColor)
            ctx.fill(CGRect(x: dx, y: dy, width: dotSize, height: dotSize))
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.85).cgColor)
            ctx.fill(CGRect(x: dx + 2, y: dy + dotSize - 4, width: 3, height: 2))
            ctx.restoreGState()
        }

        // Medal artwork (crisp nearest-neighbor); only claimed medals reveal full artwork
        let artwork: NSImage?
        switch state {
        case .locked:
            artwork = AchievementArtworkLibrary.shared.lockedImage(for: id, isDark: isDark)
        case .readyToClaim:
            artwork = AchievementArtworkLibrary.shared.readyToClaimImage(for: id, isDark: isDark)
        case .claimed:
            artwork = AchievementArtworkLibrary.shared.image(for: id)
        }

        let medalSize: CGFloat = 88
        let medalCenterX = boxRect.midX + shakeOffsetX
        let medalCenterY = boxRect.minY + 34 + (boxRect.height - 34) * 0.52

        var scale: CGFloat = isHovered ? 1.04 : 1.0
        if popElapsed >= 0 {
            let t = min(1.0, popElapsed / 0.45)
            // Elastic pop-bounce curve
            if t < 0.35 {
                scale = 1.0 + CGFloat(sin((t / 0.35) * .pi / 2.0) * 0.24)
            } else {
                let u = (t - 0.35) / 0.65
                scale = 1.0 + CGFloat(cos(u * .pi * 1.5) * exp(-u * 3.0) * 0.24)
            }
        }

        if let cgImage = artwork?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            ctx.interpolationQuality = .none
            ctx.translateBy(x: medalCenterX.rounded(), y: medalCenterY.rounded())
            if shakeAngle != 0 {
                ctx.rotate(by: shakeAngle)
            }
            if scale != 1.0 {
                ctx.scaleBy(x: scale, y: scale)
            }
            let drawRect = CGRect(x: -medalSize / 2, y: -medalSize / 2, width: medalSize, height: medalSize)
            ctx.draw(cgImage, in: drawRect)
            ctx.restoreGState()
        }

        // 1-line title at bottom
        let titleColor: NSColor
        switch state {
        case .locked: titleColor = p.textMuted
        case .readyToClaim: titleColor = isDark ? hex("FDE68A") : hex("8A4B08")
        case .claimed: titleColor = p.textPrimary
        }

        let para = NSMutableParagraphStyle()
        para.alignment = .center
        para.lineBreakMode = .byTruncatingTail
        let titleAttr = NSAttributedString(
            string: id.title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12.5, weight: .bold),
                .foregroundColor: titleColor,
                .paragraphStyle: para,
            ]
        )
        let titleRect = CGRect(x: boxRect.minX + 10, y: boxRect.minY + 12, width: boxRect.width - 20, height: 18)
        titleAttr.draw(in: titleRect)

        // Pixel star burst particles on unlock
        if !particles.isEmpty {
            ctx.saveGState()
            ctx.setShouldAntialias(false)
            for pt in particles {
                let alpha = max(0, 1.0 - pt.life / pt.maxLife)
                ctx.setAlpha(CGFloat(alpha))
                ScreenOverlayView.drawGrid(
                    Sprites.star,
                    palette: ["X": pt.color],
                    x: (pt.x - 2.5 * pt.scale).rounded(),
                    y: (pt.y - 2.5 * pt.scale).rounded(),
                    px: pt.scale,
                    stickerOutline: false,
                    connectOutlineCorners: false,
                    pixelBleed: 0,
                    ctx: ctx
                )
            }
            ctx.restoreGState()
        }
    }
}

// MARK: - Click-to-Inspect / Unlock Celebration Pixel Detail Overlay

private final class AchievementDetailOverlayView: NSView {
    let id: AchievementID
    let state: AchievementState
    let unlockedDateText: String?
    let justUnlocked: Bool
    var onDismiss: (() -> Void)?

    private let cardPanel = PixelPanelView()
    private let bannerLabel = NSTextField(labelWithString: "")
    private let medalView = PixelMedalPreviewView()
    private let rarityPill = PixelPanelView()
    private let rarityLabel = NSTextField(labelWithString: "")
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(wrappingLabelWithString: "")
    private let dateLabel = NSTextField(labelWithString: "")
    private let closeButton = PixelActionButton(title: "", style: .primary, target: nil, action: nil)

    init(id: AchievementID, state: AchievementState, unlockedDateText: String?, justUnlocked: Bool) {
        self.id = id
        self.state = state
        self.unlockedDateText = unlockedDateText
        self.justUnlocked = justUnlocked
        super.init(frame: .zero)
        setupUI()
        reloadLanguage()
        applyTheme()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    private func setupUI() {
        cardPanel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cardPanel)

        bannerLabel.font = .systemFont(ofSize: 12, weight: .bold)
        bannerLabel.alignment = .center
        bannerLabel.isHidden = !justUnlocked

        medalView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            medalView.widthAnchor.constraint(equalToConstant: 128),
            medalView.heightAnchor.constraint(equalToConstant: 128),
        ])

        rarityPill.usesCardBackground = false
        rarityPill.showsDropShadow = false
        rarityLabel.font = .systemFont(ofSize: 11, weight: .bold)
        rarityLabel.translatesAutoresizingMaskIntoConstraints = false
        rarityPill.addSubview(rarityLabel)
        NSLayoutConstraint.activate([
            rarityLabel.leadingAnchor.constraint(equalTo: rarityPill.leadingAnchor, constant: 10),
            rarityLabel.trailingAnchor.constraint(equalTo: rarityPill.trailingAnchor, constant: -10),
            rarityLabel.topAnchor.constraint(equalTo: rarityPill.topAnchor, constant: 4),
            rarityLabel.bottomAnchor.constraint(equalTo: rarityPill.bottomAnchor, constant: -4),
        ])

        titleLabel.font = .systemFont(ofSize: 18, weight: .bold)
        titleLabel.alignment = .center

        detailLabel.font = .systemFont(ofSize: 13)
        detailLabel.alignment = .center
        detailLabel.maximumNumberOfLines = 3

        dateLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        dateLabel.alignment = .center

        closeButton.fontSize = 12.5
        closeButton.minWidth = 108
        closeButton.buttonHeight = 32
        closeButton.target = self
        closeButton.action = #selector(dismissClicked)

        let stack = NSStackView(views: [bannerLabel, medalView, rarityPill, titleLabel, detailLabel, dateLabel, closeButton])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 10
        stack.setCustomSpacing(6, after: titleLabel)
        stack.setCustomSpacing(14, after: dateLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        cardPanel.addSubview(stack)

        NSLayoutConstraint.activate([
            cardPanel.centerXAnchor.constraint(equalTo: centerXAnchor),
            cardPanel.centerYAnchor.constraint(equalTo: centerYAnchor),
            cardPanel.widthAnchor.constraint(equalToConstant: 336),

            stack.leadingAnchor.constraint(equalTo: cardPanel.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: cardPanel.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: cardPanel.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: cardPanel.bottomAnchor, constant: -20),
            detailLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    func reloadLanguage() {
        bannerLabel.stringValue = L10n.tr("✨ 解锁新勋章！", en: "✨ New Medal Unlocked!", ja: "✨ 新しい勲章を獲得！")
        rarityLabel.stringValue = id.rarity.fullTitle
        titleLabel.stringValue = id.title
        detailLabel.stringValue = id.detail
        if state == .claimed, let unlockedDateText {
            dateLabel.stringValue = L10n.tr(
                "解锁于 \(unlockedDateText)",
                en: "Unlocked on \(unlockedDateText)",
                ja: "獲得日: \(unlockedDateText)"
            )
        } else {
            dateLabel.stringValue = L10n.tr("尚未解锁", en: "Locked", ja: "未獲得")
        }
        closeButton.title = justUnlocked
            ? L10n.tr("收下勋章", en: "Collect", ja: "受け取る")
            : L10n.tr("知道了", en: "Close", ja: "閉じる")
    }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        let accent = id.rarity.accentColor(isDark: p.isDark)
        bannerLabel.textColor = hex("F59E0B")
        rarityPill.customFill = id.rarity.badgeFillColor(isDark: p.isDark)
        rarityPill.customBorder = accent
        rarityLabel.textColor = p.textPrimary
        titleLabel.textColor = p.textPrimary
        detailLabel.textColor = p.textSecondary
        dateLabel.textColor = p.textMuted
        cardPanel.customBorder = justUnlocked ? hex("F5A623") : p.border
        cardPanel.needsDisplay = true
        rarityPill.needsDisplay = true

        switch state {
        case .locked:
            medalView.image = AchievementArtworkLibrary.shared.lockedImage(for: id, isDark: p.isDark)
        case .readyToClaim:
            medalView.image = AchievementArtworkLibrary.shared.readyToClaimImage(for: id, isDark: p.isDark)
        case .claimed:
            medalView.image = AchievementArtworkLibrary.shared.image(for: id)
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.52).setFill()
        dirtyRect.fill()
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if !cardPanel.frame.contains(pt) {
            onDismiss?()
        }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onDismiss?()
        } else {
            super.keyDown(with: event)
        }
    }

    @objc private func dismissClicked() {
        onDismiss?()
    }
}

private final class PixelMedalPreviewView: NSView {
    var image: NSImage? {
        didSet { needsDisplay = true }
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext,
              let cgImage = image?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        ctx.saveGState()
        ctx.setShouldAntialias(false)
        ctx.interpolationQuality = .none
        ctx.draw(cgImage, in: bounds)
        ctx.restoreGState()
    }
}
