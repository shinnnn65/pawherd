import AppKit

/// Seamless continuous pixel-art border strips, HUD pills, and summary cards shared across all 3 desktop renderers.
enum HideAndSeekArtwork {
    static let borderPixel: CGFloat = 2.5
    static let tileLengthCols = 24
    static let floorDepthCols = 18
    static let edgeDepthCols = 16
    static let phasePeriod = 6

    static func segmentSize(surface: BorderSurface, cols: Int, depthCols: Int, pixel: CGFloat = borderPixel) -> CGSize {
        if surface.isWall {
            return CGSize(width: CGFloat(depthCols) * pixel, height: CGFloat(cols) * pixel)
        }
        return CGSize(width: CGFloat(cols) * pixel, height: CGFloat(depthCols) * pixel)
    }

    static func continuousBorderPalette(style: HidePatchStyle, isChristmas: Bool) -> [Character: NSColor] {
        if isChristmas {
            switch style {
            case .primary: // Snow pine hedge
                return [
                    "K": hex("102A22"), "W": hex("F8FAFC"), "H": hex("BAE6FD"),
                    "G": hex("1E6B45"), "L": hex("369E68"), "D": hex("13482E"),
                    "B": hex("0D3320"), "R": hex("EF4444"), "Y": hex("FDE047"),
                ]
            case .woodland: // Gift-embedded snowdrift
                return [
                    "K": hex("22182B"), "W": hex("F8FAFC"), "H": hex("CBD5E1"),
                    "G": hex("DC2626"), "L": hex("F87171"), "D": hex("94A3B8"),
                    "B": hex("64748B"), "R": hex("FACC15"), "Y": hex("FEF08A"),
                ]
            case .berry: // Holly snow bush
                return [
                    "K": hex("12261C"), "W": hex("F0FDFA"), "H": hex("A7F3D0"),
                    "G": hex("166534"), "L": hex("22C55E"), "D": hex("14532D"),
                    "B": hex("0B2E19"), "R": hex("E11D48"), "Y": hex("FCA5A5"),
                ]
            case .stone: // Frosted timber / ice hedge
                return [
                    "K": hex("1E293B"), "W": hex("F8FAFC"), "H": hex("E0F2FE"),
                    "G": hex("9A6B42"), "L": hex("C29263"), "D": hex("6D4625"),
                    "B": hex("4B2F18"), "R": hex("38BDF8"), "Y": hex("BAE6FD"),
                ]
            }
        }
        switch style {
        case .primary: // Meadow bush
            return [
                "K": hex("133420"), "H": hex("86EFAC"), "L": hex("4ADE80"),
                "G": hex("229A4E"), "D": hex("176B35"), "B": hex("124E28"),
                "F": hex("FDE047"), "R": hex("FB7185"),
            ]
        case .woodland: // Mossy log & mushroom patch
            return [
                "K": hex("241610"), "H": hex("65D275"), "L": hex("B47A48"),
                "G": hex("8E582C"), "D": hex("6B3F1D"), "B": hex("4E2C13"),
                "F": hex("E5484D"), "R": hex("FFF1DC"),
            ]
        case .berry: // Wild berry fern hedge
            return [
                "K": hex("112926"), "H": hex("5EEAD4"), "L": hex("2DD4BF"),
                "G": hex("0F766E"), "D": hex("115E59"), "B": hex("0C433F"),
                "F": hex("F43F5E"), "R": hex("A855F7"),
            ]
        case .stone: // Mossy stone mound
            return [
                "K": hex("1E242B"), "H": hex("86EFAC"), "L": hex("94A3B8"),
                "G": hex("64748B"), "D": hex("475569"), "B": hex("334155"),
                "F": hex("4ADE80"), "R": hex("FDE047"),
            ]
        }
    }

    /// Generates discrete or multi-tile pixel-art cover segments (`stickerOutline: false`) with rich theme details.
    static func continuousBorderRows(
        surface: BorderSurface,
        style: HidePatchStyle,
        cols: Int,
        depthCols: Int,
        phaseOffset: Int,
        isChristmas: Bool,
        leftTaper: Bool,
        rightTaper: Bool
    ) -> [String] {
        let periodPx = phasePeriod * tileLengthCols
        let wrappedPhase = ((phaseOffset % phasePeriod) + phasePeriod) % phasePeriod
        let baseIndex = wrappedPhase * tileLengthCols
        let styleSeed = style.rawValue * 19

        func waveHeight(at index: Int, maxDepth: Int, localIdx: Int, count: Int) -> Int {
            let i = index + styleSeed
            let a1 = Double(i) * (2.0 * .pi / Double(periodPx)) * 6.0
            let a2 = Double(i) * (2.0 * .pi / Double(periodPx)) * 14.0 + 0.8
            let a3 = Double(i) * (2.0 * .pi / Double(periodPx)) * 28.0 + 1.7
            let baseMid: Double
            switch style {
            case .primary: baseMid = Double(maxDepth) * 0.65
            case .woodland: baseMid = Double(maxDepth) * 0.56
            case .berry: baseMid = Double(maxDepth) * 0.68
            case .stone: baseMid = Double(maxDepth) * 0.52
            }
            var raw = baseMid + Double(maxDepth) * 0.16 * sin(a1) + Double(maxDepth) * 0.09 * cos(a2) + 1.1 * sin(a3)
            if style == .stone {
                raw = Double(Int((raw / 2.0).rounded()) * 2) // Blockier stone silhouettes
            }
            if leftTaper && localIdx < 5 {
                raw *= Double(localIdx + 1) / 5.5
            }
            if rightTaper && localIdx >= count - 5 {
                raw *= Double(count - localIdx) / 5.5
            }
            return max(4, min(maxDepth - 1, Int(raw.rounded())))
        }

        func foliageChar(gx: Int, depthFromInside: Int, maxH: Int) -> Character {
            if depthFromInside == maxH - 1 {
                return "K"
            }
            let hash = ((gx + styleSeed) &* 73 &+ depthFromInside &* 139 &+ 17) & 0x7FFF
            if isChristmas {
                if style == .woodland && depthFromInside >= 2 && depthFromInside <= 5 && ((gx + 2) % 14 >= 2 && (gx + 2) % 14 <= 6) {
                    return (depthFromInside == 4 || (gx + 2) % 14 == 4) ? "R" : "G" // Pixel gift ribbon!
                }
                if depthFromInside == maxH - 2 {
                    return hash % 5 == 0 ? "H" : "W"
                }
                if depthFromInside == maxH - 3 {
                    return hash % 3 == 0 ? "L" : "W"
                }
                if depthFromInside >= 3 && hash % 25 == 0 {
                    return hash % 2 == 0 ? "R" : "Y"
                }
                if depthFromInside <= 2 {
                    return hash % 3 == 0 ? "B" : "D"
                }
                return hash % 4 == 0 ? "L" : (hash % 3 == 0 ? "D" : "G")
            } else {
                if style == .woodland && depthFromInside >= maxH - 4 && depthFromInside <= maxH - 2 && (gx % 13 == 4 || gx % 13 == 5) {
                    return depthFromInside == maxH - 2 ? "F" : "R" // Red-capped mushroom!
                }
                if style == .stone && depthFromInside >= maxH - 3 {
                    return hash % 3 == 0 ? "F" : "H" // Mossy cap over stone!
                }
                if depthFromInside == maxH - 2 {
                    return hash % 4 == 0 ? "L" : "H"
                }
                if depthFromInside == maxH - 3 && hash % 3 != 0 {
                    return "L"
                }
                let rareMod = style == .berry ? 17 : 34
                if depthFromInside >= 3 && depthFromInside <= maxH - 3 && hash % rareMod == 0 {
                    return hash % 2 == 0 ? "F" : "R"
                }
                if depthFromInside <= 2 {
                    return hash % 3 == 0 ? "B" : "D"
                }
                return hash % 5 == 0 ? "L" : (hash % 4 == 0 ? "D" : "G")
            }
        }

        switch surface {
        case .floor:
            // CGContext top row is ri = 0 (outermost top), bottom row ri = depthCols - 1 (screen floor edge)
            var heights = [Int](repeating: 0, count: cols)
            for c in 0..<cols {
                heights[c] = waveHeight(at: baseIndex + c, maxDepth: depthCols, localIdx: c, count: cols)
            }
            var grid: [String] = []
            grid.reserveCapacity(depthCols)
            for ri in 0..<depthCols {
                let yFromBottom = depthCols - 1 - ri
                var chars = [Character](repeating: ".", count: cols)
                for c in 0..<cols {
                    let h = heights[c]
                    if yFromBottom < h {
                        // Add continuous vertical border dark outline pixels if neighbor drops lower
                        let leftDrop = c > 0 && heights[c - 1] <= yFromBottom
                        let rightDrop = c + 1 < cols && heights[c + 1] <= yFromBottom
                        if leftDrop || rightDrop {
                            chars[c] = "K"
                        } else {
                            chars[c] = foliageChar(gx: baseIndex + c, depthFromInside: yFromBottom, maxH: h)
                        }
                    }
                }
                grid.append(String(chars))
            }
            return grid

        case .ceiling:
            // Top row ri = 0 hugs screen.maxY, wavy inner edge hangs downward
            var heights = [Int](repeating: 0, count: cols)
            for c in 0..<cols {
                heights[c] = waveHeight(at: baseIndex + c + 17, maxDepth: depthCols, localIdx: c, count: cols)
            }
            var grid: [String] = []
            grid.reserveCapacity(depthCols)
            for ri in 0..<depthCols {
                var chars = [Character](repeating: ".", count: cols)
                for c in 0..<cols {
                    let h = heights[c]
                    if ri < h {
                        let leftDrop = c > 0 && heights[c - 1] <= ri
                        let rightDrop = c + 1 < cols && heights[c + 1] <= ri
                        if leftDrop || rightDrop {
                            chars[c] = "K"
                        } else {
                            chars[c] = foliageChar(gx: baseIndex + c + 17, depthFromInside: ri, maxH: h)
                        }
                    }
                }
                grid.append(String(chars))
            }
            return grid

        case .leftWall, .rightWall:
            // Rows run vertically (`cols` rows tall), columns run horizontally (`depthCols` wide)
            var widths = [Int](repeating: 0, count: cols)
            for r in 0..<cols {
                widths[r] = waveHeight(at: baseIndex + r + 31, maxDepth: depthCols, localIdx: r, count: cols)
            }
            var grid: [String] = []
            grid.reserveCapacity(cols)
            for r in 0..<cols {
                let w = widths[r]
                var chars = [Character](repeating: ".", count: depthCols)
                for d in 0..<w {
                    let upDrop = r > 0 && widths[r - 1] <= d
                    let downDrop = r + 1 < cols && widths[r + 1] <= d
                    let ch: Character = (upDrop || downDrop)
                        ? "K"
                        : foliageChar(gx: baseIndex + r + 31, depthFromInside: d, maxH: w)
                    let col = (surface == .leftWall) ? d : (depthCols - 1 - d)
                    chars[col] = ch
                }
                grid.append(String(chars))
            }
            return grid
        }
    }

    static func summaryCardRect(in visibleScreen: CGRect) -> CGRect {
        let w: CGFloat = min(334, max(268, visibleScreen.width - 40))
        let h: CGFloat = 190
        return CGRect(
            x: (visibleScreen.midX - w / 2).rounded(),
            y: (visibleScreen.midY - h / 2 + 16).rounded(),
            width: w,
            height: h
        )
    }

    static func summaryPlayAgainRect(card: CGRect) -> CGRect {
        CGRect(x: card.minX + 18, y: card.minY + 14, width: floor((card.width - 46) / 2), height: 34)
    }

    static func summaryExitRect(card: CGRect) -> CGRect {
        let playRect = summaryPlayAgainRect(card: card)
        return CGRect(x: playRect.maxX + 10, y: card.minY + 14, width: playRect.width, height: 34)
    }

    static func hudPillRect(in visibleScreen: CGRect, width: CGFloat) -> CGRect {
        let w = min(max(210, width), visibleScreen.width - 28)
        return CGRect(
            x: (visibleScreen.midX - w / 2).rounded(),
            y: visibleScreen.maxY - 36,
            width: w,
            height: 26
        )
    }

    static func drawHudPill(
        ctx: CGContext,
        boxOrigin: CGPoint,
        hudRect: CGRect,
        helpRect: CGRect,
        hudText: String,
        helpHovered: Bool,
        helpPressed: Bool
    ) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

        let localHud = CGRect(origin: boxOrigin, size: hudRect.size)
        let outer = NSBezierPath(roundedRect: localHud.insetBy(dx: -1.5, dy: -1.5), xRadius: 8, yRadius: 8)
        NSColor.white.withAlphaComponent(0.9).setFill(); outer.fill()
        let bg = NSBezierPath(roundedRect: localHud, xRadius: 6, yRadius: 6)
        hex("0F172A").withAlphaComponent(0.94).setFill(); bg.fill()
        hex("A855F7").setStroke(); bg.lineWidth = 1.5; bg.stroke()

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

        NSGraphicsContext.restoreGraphicsState()
    }

    static func emptyTagOrigin(for cover: HideCoverProp, tagSize: CGSize) -> CGPoint {
        switch cover.surface {
        case .floor:
            return CGPoint(x: (cover.rect.midX - tagSize.width / 2).rounded(), y: (cover.rect.maxY + 4).rounded())
        case .ceiling:
            return CGPoint(x: (cover.rect.midX - tagSize.width / 2).rounded(), y: (cover.rect.minY - tagSize.height - 4).rounded())
        case .leftWall:
            return CGPoint(x: (cover.rect.maxX + 4).rounded(), y: (cover.rect.midY - tagSize.height / 2).rounded())
        case .rightWall:
            return CGPoint(x: (cover.rect.minX - tagSize.width - 4).rounded(), y: (cover.rect.midY - tagSize.height / 2).rounded())
        }
    }
}

/// Shared Hide-and-Seek snapshot consumed uniformly by Metal, CALayer, and AppKit renderers.
struct HideAndSeekRenderSnapshot {
    let phase: HideAndSeekPhase
    let hudText: String
    let hudRect: CGRect
    let hudHelpRect: CGRect
    let covers: [HideCoverProp]
    let summaryScreen: CGRect?
    let summaryCardRect: CGRect?
    let playAgainRect: CGRect?
    let exitRect: CGRect?
    let summaryTitle: String
    let summaryDetail: String
    let summaryBadgeLine: String?

    init?(world: PetWorld, screen: CGRect) {
        guard world.isHideAndSeekActive else { return nil }
        phase = world.hideSeekPhase
        let participants = world.pets.filter {
            $0.hideSeek.sessionID == world.hideSeekSessionID && $0.hideSeek.phase != .none
        }
        let total = participants.count
        let found = participants.count { $0.hideSeek.phase == .caught }

        switch world.hideSeekPhase {
        case .idle:
            return nil
        case .hiding:
            hudText = L10n.tr(
                String(format: "捉迷藏 · %@ · 快藏好 %.1fs", world.hideSeekDifficulty.label, max(0, world.hideSeekTimer)),
                en: String(format: "Hide & Seek · %@ · Hiding %.1fs", world.hideSeekDifficulty.label, max(0, world.hideSeekTimer)),
                ja: String(format: "かくれんぼ · %@ · 隠れ中 %.1fs", world.hideSeekDifficulty.label, max(0, world.hideSeekTimer))
            )
        case .seeking:
            let comboText = world.hideSeekCombo >= 2
                ? L10n.tr(" · 连击 x\(world.hideSeekCombo)", en: " · Combo x\(world.hideSeekCombo)", ja: " · コンボ x\(world.hideSeekCombo)")
                : ""
            hudText = L10n.tr(
                String(format: "寻找 %d/%d · %.1fs · %@%@", found, total, max(0, world.hideSeekTimer), world.hideSeekDifficulty.label, comboText),
                en: String(format: "Find %d/%d · %.1fs · %@%@", found, total, max(0, world.hideSeekTimer), world.hideSeekDifficulty.label, comboText),
                ja: String(format: "探索 %d/%d · %.1fs · %@%@", found, total, max(0, world.hideSeekTimer), world.hideSeekDifficulty.label, comboText)
            )
        case .summary:
            if let rec = world.hideSeekLastRecord {
                hudText = rec.cleared
                    ? L10n.tr(
                        String(format: "全清 %d/%d · %.1fs · 评级 %@", rec.foundPets, rec.totalPets, rec.durationSeconds, rec.grade.rawValue),
                        en: String(format: "Cleared %d/%d · %.1fs · Grade %@", rec.foundPets, rec.totalPets, rec.durationSeconds, rec.grade.rawValue),
                        ja: String(format: "クリア %d/%d · %.1fs · ランク %@", rec.foundPets, rec.totalPets, rec.durationSeconds, rec.grade.rawValue)
                    )
                    : L10n.tr(
                        String(format: "时间到 · 找到 %d/%d", rec.foundPets, rec.totalPets),
                        en: String(format: "Time's up · Found %d/%d", rec.foundPets, rec.totalPets),
                        ja: String(format: "時間切れ · 発見 %d/%d", rec.foundPets, rec.totalPets)
                    )
            } else {
                hudText = L10n.tr("捕捉结算", en: "Round Summary", ja: "結果")
            }
        }

        // Resolve the corresponding visibleFrame so HUD never renders behind the macOS menu bar
        // and the summary card matches when overlay screen (`NSScreen.frame`) differs from `visibleFrame`.
        let visibleRect = world.visibleScreens.first {
            screen.contains(CGPoint(x: $0.midX, y: $0.midY)) || $0.intersects(screen)
        } ?? screen

        let helpBtnW: CGFloat = 22
        let estimatedW = ceil((hudText as NSString).size(withAttributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        ]).width) + helpBtnW + 40
        let hRect = HideAndSeekArtwork.hudPillRect(in: visibleRect, width: estimatedW)
        hudRect = hRect
        hudHelpRect = CGRect(
            x: hRect.maxX - helpBtnW - 6,
            y: hRect.minY + 4,
            width: helpBtnW,
            height: hRect.height - 8
        )
        covers = world.hideSeekCovers.filter { screen.intersects($0.rect.insetBy(dx: -24, dy: -24)) }

        let targetSummaryScreen = world.primaryHideSummaryScreen()
        let showSummaryHere = world.hideSeekPhase == .summary
            && (screen.contains(CGPoint(x: targetSummaryScreen.midX, y: targetSummaryScreen.midY))
                || targetSummaryScreen.intersects(screen))

        if showSummaryHere {
            let card = HideAndSeekArtwork.summaryCardRect(in: targetSummaryScreen)
            summaryScreen = targetSummaryScreen
            summaryCardRect = card
            playAgainRect = HideAndSeekArtwork.summaryPlayAgainRect(card: card)
            exitRect = HideAndSeekArtwork.summaryExitRect(card: card)
            if let rec = world.hideSeekLastRecord {
                let bestTag = rec.isNewBest ? " · NEW BEST!" : ""
                summaryTitle = rec.cleared
                    ? L10n.tr(
                        "🎉 全部抓到啦! [\(rec.grade.rawValue)级]\(bestTag)",
                        en: "🎉 Found them all! [Grade \(rec.grade.rawValue)]\(bestTag)",
                        ja: "🎉 全員見つけた! [ランク\(rec.grade.rawValue)]\(bestTag)"
                    )
                    : L10n.tr(
                        "⏰ 时间到! 还有 \(rec.totalPets - rec.foundPets) 只没找到",
                        en: "⏰ Time's up! \(rec.totalPets - rec.foundPets) still hiding",
                        ja: "⏰ 時間切れ! あと \(rec.totalPets - rec.foundPets) 匹見つからず"
                    )
                let mvpName = rec.mvpPetID.flatMap { id in
                    world.pets.first { $0.def.id == id }?.def.localizedName
                        ?? Catalog.all.first { $0.id == id }?.localizedName
                        ?? L10n.appDisplayName(id: id, fallback: id)
                }
                let mvpText = mvpName.map { " · MVP: \($0)" } ?? ""
                summaryDetail = L10n.tr(
                    String(format: "用时 %.1fs · 命中 %.0f%% · 连击 x%d · 掀窗 %d%@",
                           rec.durationSeconds, rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches, mvpText),
                    en: String(format: "Time %.1fs · Acc %.0f%% · Combo x%d · Flushed %d%@",
                               rec.durationSeconds, rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches, mvpText),
                    ja: String(format: "タイム %.1fs · 命中 %.0f%% · コンボ x%d · めくり %d%@",
                               rec.durationSeconds, rec.accuracy * 100, rec.maxCombo, rec.windowFlushCatches, mvpText)
                )
            } else {
                summaryTitle = L10n.tr("窗口捉迷藏结算", en: "Hide & Seek Summary", ja: "ウィンドウかくれんぼ結果")
                summaryDetail = ""
            }
            if !world.hideSeekNewBadges.isEmpty {
                let sep = L10n.tr("、", en: ", ", ja: "・")
                summaryBadgeLine = L10n.tr("🏅 新成就: ", en: "🏅 New Badge: ", ja: "🏅 新実績: ")
                    + world.hideSeekNewBadges.map(\.title).joined(separator: sep)
            } else if let streak = world.miniGameRecords?.hideAndSeek.currentStreak, streak > 0 {
                let nextDiff = world.miniGameRecords?.hideAndSeek.nextAutoDifficulty.label ?? world.hideSeekDifficulty.label
                summaryBadgeLine = L10n.tr(
                    "连胜 \(streak) · 下一局: \(nextDiff) · Enter 再玩 / Esc 退出",
                    en: "Streak \(streak) · Next: \(nextDiff) · Enter: Retry / Esc: Exit",
                    ja: "\(streak)連勝 · 次回: \(nextDiff) · Enter 再戦 / Esc 終了"
                )
            } else {
                summaryBadgeLine = L10n.tr(
                    "Enter 再来一局 · Esc 退出",
                    en: "Enter: Play Again · Esc: Exit",
                    ja: "Enter もう一度 · Esc 終了"
                )
            }
        } else {
            summaryScreen = nil
            summaryCardRect = nil
            playAgainRect = nil
            exitRect = nil
            summaryTitle = ""
            summaryDetail = ""
            summaryBadgeLine = nil
        }
    }
}
