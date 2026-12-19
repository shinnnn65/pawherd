import AppKit

enum PetPinballPhaseState: Equatable {
    case idle
    case intro
    case playing
    case summary
}

enum PinballBumperMotion: Equatable {
    case stationary
    case horizontalDrift(ampX: CGFloat, ampY: CGFloat, speed: Double)
    case orbit(ampX: CGFloat, ampY: CGFloat, speed: Double, figureEight: Bool)
    case verticalBob(ampX: CGFloat, ampY: CGFloat, speed: Double)

    var angularSpeed: Double {
        switch self {
        case .stationary: return 0
        case .horizontalDrift(_, _, let s), .orbit(_, _, let s, _), .verticalBob(_, _, let s): return s
        }
    }

    func offset(at phase: Double) -> CGPoint {
        switch self {
        case .stationary:
            return .zero
        case .horizontalDrift(let ax, let ay, _):
            return CGPoint(x: CGFloat(sin(phase)) * ax, y: CGFloat(cos(phase * 1.4)) * ay)
        case .orbit(let ax, let ay, _, let figureEight):
            if figureEight {
                return CGPoint(x: CGFloat(sin(phase)) * ax, y: CGFloat(sin(phase * 2.0)) * ay)
            }
            return CGPoint(x: CGFloat(cos(phase)) * ax, y: CGFloat(sin(phase)) * ay)
        case .verticalBob(let ax, let ay, _):
            return CGPoint(x: CGFloat(sin(phase * 0.7)) * ax, y: CGFloat(sin(phase)) * ay)
        }
    }
}

struct PinballBumperBlueprint: Equatable, Identifiable {
    let id: String
    let kind: PinballBumperKind
    let rx: CGFloat
    let ry: CGFloat
    let radius: CGFloat
    let motion: PinballBumperMotion
    let initialPhase: Double
    let initialDirection: Double
}

struct PinballBumper: Equatable, Identifiable {
    let id: String
    let kind: PinballBumperKind
    var center: CGPoint
    var anchor: CGPoint
    var radius: CGFloat
    var motion: PinballBumperMotion
    var motionPhase: Double
    var motionDirection: Double
    var hitTimer: Double
    var hitDuration: Double
    var cooldown: Double

    init(
        id: String,
        kind: PinballBumperKind,
        center: CGPoint,
        radius: CGFloat,
        anchor: CGPoint? = nil,
        motion: PinballBumperMotion = .stationary,
        motionPhase: Double = 0,
        motionDirection: Double = 1,
        hitTimer: Double = 0,
        hitDuration: Double = 0.45,
        cooldown: Double = 0
    ) {
        self.id = id
        self.kind = kind
        self.center = center
        self.anchor = anchor ?? center
        self.radius = radius
        self.motion = motion
        self.motionPhase = motionPhase
        self.motionDirection = motionDirection
        self.hitTimer = hitTimer
        self.hitDuration = hitDuration
        self.cooldown = cooldown
    }

    func animationMetrics() -> (scaleX: CGFloat, scaleY: CGFloat, opacity: Float) {
        guard hitTimer > 0, hitDuration > 0 else {
            return (1, 1, 1)
        }
        let p = max(0, min(1, 1 - hitTimer / hitDuration)) // 0 at trigger -> 1 at settle
        switch kind {
        case .star:
            let pulse = CGFloat(sin(p * .pi))
            let s = 1 + 0.36 * pulse
            return (s, s, 1)
        case .mushroom:
            let damp = exp(-4.2 * p)
            let wave = sin(p * .pi * 2.5)
            let sx = 1 + 0.32 * CGFloat(damp * wave)
            let sy = 1 - 0.26 * CGFloat(damp * wave)
            return (max(0.70, sx), max(0.70, sy), 1)
        case .cloud:
            let puff = CGFloat(sin(p * .pi))
            return (1 + 0.24 * puff, 1 + 0.18 * puff, Float(1 - 0.28 * puff))
        }
    }
}

struct PinballEdgeFlash: Equatable {
    let start: CGPoint
    let end: CGPoint
    let isCornerCrit: Bool
    var life: Double
    let maxLife: Double
}

enum PinballSparkStyle: Equatable {
    case cyan
    case gold
    case coral
    case cloud
}

struct PinballSpark: Equatable {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var life: Double
    let maxLife: Double
    let style: PinballSparkStyle
}

struct PinballRingEffect: Equatable {
    let center: CGPoint
    let startRadius: CGFloat
    let endRadius: CGFloat
    let kind: PinballBumperKind
    var life: Double
    let maxLife: Double
}

struct PinballTelegraph: Equatable {
    let petID: String
    let origin: CGPoint
    let launchVelocity: CGVector
    var remaining: Double
    let duration: Double
    let fromLeft: Bool
}

struct PinballSpeedLine: Equatable {
    let start: CGPoint
    let end: CGPoint
    let isGold: Bool
    var life: Double
    let maxLife: Double
}

struct PinballDangerTarget: Equatable {
    let x: CGFloat
    let floorY: CGFloat
    let progress: CGFloat
}

/// Shared Pet Pinball snapshot consumed uniformly by `SpriteLayerOverlayView`, `PetView`, and `MetalOverlayView`.
struct PetPinballRenderSnapshot {
    struct TrailGhost {
        let petSnapshot: PetRenderSnapshot
        let center: CGPoint
        let scaleX: CGFloat
        let scaleY: CGFloat
        let opacity: Float
        let tint: PinballTrailTint

        var tintColor: NSColor? {
            PetPinballArtwork.trailTintColor(for: tint)
        }
    }

    let phase: PetPinballPhaseState
    let arenaScreen: CGRect
    let paddleRect: CGRect
    let paddleCompression: CGFloat
    let paddleClutchGlow: CGFloat
    let bumpers: [PinballBumper]
    let edgeFlashes: [PinballEdgeFlash]
    let sparks: [PinballSpark]
    let rings: [PinballRingEffect]
    let speedLines: [PinballSpeedLine]
    let dangerTargets: [PinballDangerTarget]
    let telegraph: PinballTelegraph?
    let trails: [TrailGhost]
    let hudText: String
    let hudRect: CGRect
    let hudHelpRect: CGRect
    let hudExitRect: CGRect
    let hudExitLabel: String
    let summaryCardRect: CGRect?
    let switchModeRect: CGRect?
    let switchModeLabel: String
    let playAgainRect: CGRect?
    let exitRect: CGRect?
    let summaryTitle: String
    let summaryDetail: String
    let summaryHighlightLine: String

    init?(world: PetWorld, screen: CGRect, scale: CGFloat = 2) {
        guard world.isPetPinballActive, world.pinballPhase != .idle else { return nil }
        let arena = world.pinballArenaScreen
        guard !arena.isEmpty else { return nil }

        let isArenaScreen = screen.contains(CGPoint(x: arena.midX, y: arena.midY))
        guard isArenaScreen else { return nil }
        phase = world.pinballPhase
        arenaScreen = arena

        if isArenaScreen {
            let pW = world.pinballPaddleWidth
            paddleRect = CGRect(x: world.pinballPaddleX - pW / 2, y: arena.minY + 6, width: pW, height: 18)
            paddleCompression = world.pinballPaddleCompression
            paddleClutchGlow = CGFloat(min(1, max(0, world.pinballPaddleClutchGlow / 0.55)))
            bumpers = world.pinballBumpers.filter { screen.intersects(CGRect(x: $0.center.x - $0.radius - 16, y: $0.center.y - $0.radius - 16, width: ($0.radius + 16) * 2, height: ($0.radius + 16) * 2)) }
            edgeFlashes = world.pinballEdgeFlashes
            sparks = world.pinballSparks
            rings = world.pinballRings
            speedLines = world.pinballSpeedLines
            telegraph = world.pinballTelegraph
        } else {
            paddleRect = .zero
            paddleCompression = 0
            paddleClutchGlow = 0
            bumpers = []
            edgeFlashes = []
            sparks = []
            rings = []
            speedLines = []
            telegraph = nil
        }

        // Build fading chromatic trails & danger-drop landing reticles for airborne pets on this screen
        var builtTrails: [TrailGhost] = []
        var builtTargets: [PinballDangerTarget] = []
        let dangerThresholdY = arena.minY + arena.height * 0.30
        if isArenaScreen && (world.pinballPhase == .playing || world.pinballPhase == .intro) {
            for pet in world.pets where !pet.inNest && pet.pinball.sessionID == world.pinballSessionID && pet.pinball.phase == .airborne {
                if !pet.pinball.trail.isEmpty {
                    let baseSnap = PetRenderSnapshot(pet: pet, world: world, scale: scale)
                    for sample in pet.pinball.trail {
                        let maxAge = sample.tint == .cyan ? 0.16 : 0.18
                        let norm = max(0, min(1, 1 - sample.age / maxAge))
                        let baseAlpha: Double = (sample.tint == .gold || sample.tint == .coral) ? 0.44 : 0.30
                        let alpha = Float(baseAlpha * norm)
                        if alpha > 0.03 {
                            builtTrails.append(TrailGhost(
                                petSnapshot: baseSnap.withPinballTrail(mode: sample.mode, rollPhase: sample.rollPhase),
                                center: sample.center,
                                scaleX: sample.scaleX,
                                scaleY: sample.scaleY,
                                opacity: alpha,
                                tint: sample.tint
                            ))
                        }
                    }
                }
                if world.pinballPhase == .playing && pet.pinball.visualMode == .danger {
                    let frac = max(0, min(1, 1 - (pet.y - arena.minY) / max(1, dangerThresholdY - arena.minY)))
                    builtTargets.append(PinballDangerTarget(x: pet.cx, floorY: arena.minY + 4, progress: frac))
                }
            }
        }
        trails = builtTrails
        dangerTargets = builtTargets

        let participants = world.pets.filter { $0.pinball.sessionID == world.pinballSessionID && $0.pinball.phase != .none }
        let airborneCount = participants.count { $0.pinball.phase == .airborne }
        let droppedCount = participants.count { $0.pinball.phase == .dropped }
        let totalCount = max(participants.count, world.pinballParticipantIDs.count)

        switch world.pinballPhase {
        case .idle:
            return nil
        case .intro:
            hudText = L10n.tr(
                "\(world.pinballMode.label) · \(world.pinballDifficulty.label) · 准备起飞!",
                en: "\(world.pinballMode.label) · \(world.pinballDifficulty.label) · Get Ready!",
                ja: "\(world.pinballMode.label) · \(world.pinballDifficulty.label) · まもなく発射!"
            )
        case .playing:
            let comboText = world.pinballCombo >= 2
                ? L10n.tr(" · 连击 x\(world.pinballCombo)", en: " · Combo x\(world.pinballCombo)", ja: " · コンボ x\(world.pinballCombo)")
                : ""
            switch world.pinballMode {
            case .allHands:
                hudText = L10n.tr(
                    String(format: "%@ %.1fs · 在空 %d/%d · %@%@", world.pinballMode.label, world.pinballElapsed, airborneCount, totalCount, world.pinballDifficulty.label, comboText),
                    en: String(format: "%@ %.1fs · Air %d/%d · %@%@", world.pinballMode.label, world.pinballElapsed, airborneCount, totalCount, world.pinballDifficulty.label, comboText),
                    ja: String(format: "%@ %.1fs · 滞空 %d/%d · %@%@", world.pinballMode.label, world.pinballElapsed, airborneCount, totalCount, world.pinballDifficulty.label, comboText)
                )
            case .lastPaw:
                if droppedCount > 0 {
                    let reviveText = L10n.tr(
                        " · 复活 \(world.pinballReviveComboProgress)/\(PetWorld.pinballReviveComboTarget)",
                        en: " · Revive \(world.pinballReviveComboProgress)/\(PetWorld.pinballReviveComboTarget)",
                        ja: " · 復活 \(world.pinballReviveComboProgress)/\(PetWorld.pinballReviveComboTarget)"
                    )
                    hudText = L10n.tr(
                        String(format: "%@ %.1fs · 在空 %d · 落地 %d%@%@", world.pinballMode.label, world.pinballElapsed, airborneCount, droppedCount, comboText, reviveText),
                        en: String(format: "%@ %.1fs · Air %d · Out %d%@%@", world.pinballMode.label, world.pinballElapsed, airborneCount, droppedCount, comboText, reviveText),
                        ja: String(format: "%@ %.1fs · 滞空 %d · 着地 %d%@%@", world.pinballMode.label, world.pinballElapsed, airborneCount, droppedCount, comboText, reviveText)
                    )
                } else {
                    hudText = L10n.tr(
                        String(format: "%@ %.1fs · 在空 %d/%d%@", world.pinballMode.label, world.pinballElapsed, airborneCount, totalCount, comboText),
                        en: String(format: "%@ %.1fs · Air %d/%d%@", world.pinballMode.label, world.pinballElapsed, airborneCount, totalCount, comboText),
                        ja: String(format: "%@ %.1fs · 滞空 %d/%d%@", world.pinballMode.label, world.pinballElapsed, airborneCount, totalCount, comboText)
                    )
                }
            }
        case .summary:
            if let rec = world.pinballLastRecord {
                hudText = L10n.tr(
                    String(format: "%@ · 坚持 %.1fs · 最高同空 %d/%d · 评级 %@", rec.mode.label, rec.survivalSeconds, rec.peakAirbornePets, rec.totalPets, rec.grade.rawValue),
                    en: String(format: "%@ · Survived %.1fs · Peak %d/%d · Grade %@", rec.mode.label, rec.survivalSeconds, rec.peakAirbornePets, rec.totalPets, rec.grade.rawValue),
                    ja: String(format: "%@ · 記録 %.1fs · 同時 %d/%d · ランク %@", rec.mode.label, rec.survivalSeconds, rec.peakAirbornePets, rec.totalPets, rec.grade.rawValue)
                )
            } else {
                hudText = L10n.tr("弹珠结算", en: "Pinball Summary", ja: "ピンボール結果")
            }
        }

        let exitLbl = L10n.exitAction
        let exitBtnW: CGFloat = max(46, ceil((exitLbl as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 10.5, weight: .bold)]).width) + 18)
        let helpBtnW: CGFloat = 22
        let textW = ceil((hudText as NSString).size(withAttributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)]).width)
        let hudW = min(arena.width - 28, textW + exitBtnW + helpBtnW + 40)
        let hudH: CGFloat = 28
        let hRect = CGRect(
            x: (arena.midX - hudW / 2).rounded(),
            y: arena.maxY - hudH - 12,
            width: hudW,
            height: hudH
        )
        hudRect = hRect
        hudExitLabel = exitLbl
        hudExitRect = CGRect(
            x: hRect.maxX - exitBtnW - 6,
            y: hRect.minY + 4,
            width: exitBtnW,
            height: hudH - 8
        )
        hudHelpRect = CGRect(
            x: hudExitRect.minX - helpBtnW - 6,
            y: hRect.minY + 4,
            width: helpBtnW,
            height: hudH - 8
        )

        if isArenaScreen && world.pinballPhase == .summary {
            let card = PetPinballArtwork.summaryCardRect(in: arena)
            summaryCardRect = card
            switchModeRect = PetPinballArtwork.summarySwitchModeRect(card: card)
            let otherMode = world.pinballMode.otherMode
            switchModeLabel = L10n.tr(
                "换：\(otherMode.label) 再来一局",
                en: "Switch: Play \(otherMode.label)",
                ja: "切替：\(otherMode.label) で再戦"
            )
            playAgainRect = PetPinballArtwork.summaryPlayAgainRect(card: card)
            exitRect = PetPinballArtwork.summaryExitRect(card: card)
            if let rec = world.pinballLastRecord {
                let bestTag = rec.isNewBest ? " · NEW BEST!" : ""
                summaryTitle = L10n.tr(
                    String(format: "\(rec.mode.iconEmoji) \(rec.mode.label) · 坚持 %.1fs! [\(rec.grade.rawValue)级]\(bestTag)", rec.survivalSeconds),
                    en: String(format: "\(rec.mode.iconEmoji) \(rec.mode.label) · %.1fs! [Grade \(rec.grade.rawValue)]\(bestTag)", rec.survivalSeconds),
                    ja: String(format: "\(rec.mode.iconEmoji) \(rec.mode.label) · %.1fs! [ランク\(rec.grade.rawValue)]\(bestTag)", rec.survivalSeconds)
                )
                let mvpName = rec.mvpPetID.flatMap { id in
                    world.pets.first { $0.def.id == id }?.def.localizedName
                        ?? Catalog.all.first { $0.id == id }?.localizedName
                        ?? L10n.appDisplayName(id: id, fallback: id)
                }
                let mvpText = mvpName.map { " · MVP: \($0)" } ?? ""
                let reviveInfo = rec.revives > 0
                    ? L10n.tr(" · 复活 \(rec.revives)", en: " · Revives \(rec.revives)", ja: " · 復活 \(rec.revives)")
                    : ""
                summaryDetail = L10n.tr(
                    "同空 \(rec.peakAirbornePets)/\(rec.totalPets) · 连击 x\(rec.maxCombo) · 撞窗 \(rec.windowHits) · 互撞 \(rec.petCollisions)\(reviveInfo)\(mvpText)",
                    en: "Peak \(rec.peakAirbornePets)/\(rec.totalPets) · Combo x\(rec.maxCombo) · Windows \(rec.windowHits) · Bonks \(rec.petCollisions)\(reviveInfo)\(mvpText)",
                    ja: "同時 \(rec.peakAirbornePets)/\(rec.totalPets) · コンボ x\(rec.maxCombo) · 窓 \(rec.windowHits) · 衝突 \(rec.petCollisions)\(reviveInfo)\(mvpText)"
                )
            } else {
                summaryTitle = L10n.tr("团子弹珠台结算", en: "Pet Pinball Summary", ja: "ペットピンボール結果")
                summaryDetail = ""
            }
            if let streak = world.miniGameRecords?.petPinball.currentStreak, streak > 0 {
                let nextDiff = world.miniGameRecords?.petPinball.nextAutoDifficulty.label ?? world.pinballDifficulty.label
                summaryHighlightLine = L10n.tr(
                    "连续达标 \(streak) 局 · 下一局: \(nextDiff) · Enter 再玩 / Esc 退出",
                    en: "Streak \(streak) · Next: \(nextDiff) · Enter: Retry / Esc: Exit",
                    ja: "\(streak)連続達成 · 次回: \(nextDiff) · Enter 再戦 / Esc 終了"
                )
            } else {
                summaryHighlightLine = L10n.tr(
                    "Enter 再来一局 · Esc 退出",
                    en: "Enter: Play Again · Esc: Exit",
                    ja: "Enter もう一度 · Esc 終了"
                )
            }
        } else {
            summaryCardRect = nil
            switchModeRect = nil
            switchModeLabel = ""
            playAgainRect = nil
            exitRect = nil
            summaryTitle = ""
            summaryDetail = ""
            summaryHighlightLine = ""
        }
    }
}

struct PinballWindowObstacle {
    let id: Int
    let rawRect: CGRect
    let collisionRect: CGRect
    let sealedTop: Bool
    let sealedLeft: Bool
    let sealedRight: Bool
    let stageManagerTilt: StageManagerTilt?
}

extension PetWorld {

    static let pinballMaxParticipants = 8
    static let pinballSlitSealThreshold: CGFloat = 76
    static let pinballReviveComboTarget = 12

    var pinballEffectiveGravity: CGFloat {
        let h = max(360, pinballArenaScreen.height) * pinballDifficulty.targetBounceHeightFraction
        let tUp = max(0.75, pinballDifficulty.apexRiseSeconds)
        return (2 * h) / (tUp * tUp)
    }

    var pinballPaddleBounceVy: CGFloat {
        let h = max(360, pinballArenaScreen.height) * pinballDifficulty.targetBounceHeightFraction
        return sqrt(2 * pinballEffectiveGravity * h)
    }

    var pinballEffectiveMaxSpeed: CGFloat {
        max(pinballDifficulty.maxSpeed * 0.85, pinballPaddleBounceVy * pinballDifficulty.maxSpeedMultiplier)
    }

    var pinballPaddleTopY: CGFloat {
        pinballArenaScreen.minY + 24
    }

    var pinballPaddleRect: CGRect {
        CGRect(
            x: pinballPaddleX - pinballPaddleWidth / 2,
            y: pinballArenaScreen.minY + 6,
            width: pinballPaddleWidth,
            height: 18
        )
    }

    func togglePetPinball(modeOverride: PetPinballMode? = nil, difficultyOverride: PetPinballDifficulty? = nil, preferredPoint: CGPoint? = nil) {
        if isPetPinballActive {
            stopPetPinball()
        } else {
            startPetPinball(modeOverride: modeOverride, difficultyOverride: difficultyOverride, preferredPoint: preferredPoint)
        }
    }

    func startPetPinball(modeOverride: PetPinballMode? = nil, difficultyOverride: PetPinballDifficulty? = nil, preferredPoint: CGPoint? = nil) {
        if isLaserActive { stopLaserPointer() }
        if isHideAndSeekActive { stopHideAndSeek() }
        if isSlingshotDefenseActive { stopSlingshotDefense() }

        if activePets.isEmpty && !pets.isEmpty {
            let cap = maxDesktopPets ?? pets.count
            for p in pets.prefix(max(1, min(cap, pets.count))) {
                spawnOnDesktop(p, nearNest: false)
            }
        }
        guard !activePets.isEmpty else {
            showNestToast(L10n.tr(
                "先让几只伙伴出来溜达再玩弹珠台吧~",
                en: "Send a few pets out to play Pet Pinball~",
                ja: "先にお出かけ中のペットを増やしてから遊ぼう~"
            ), duration: 2.6)
            return
        }

        let anchor = preferredPoint ?? lastMousePos
        let arena = anchor.map { screenForPoint($0) } ?? screenContaining(nestPos)
        guard arena.width >= 240, arena.height >= 240 else { return }

        let chosenMode = modeOverride ?? miniGameRecords?.petPinball.preferredMode ?? .allHands
        activeToy = .petPinball
        pinballSessionID += 1
        pinballMode = chosenMode
        miniGameRecords?.setPetPinballPreferredMode(chosenMode)
        pinballDifficulty = difficultyOverride ?? miniGameRecords?.petPinball.nextAutoDifficulty ?? .standard
        pinballArenaScreen = arena
        pinballPhase = .intro
        pinballElapsed = 0
        pinballIntroTimer = 0.55
        pinballWaveTimer = 0
        pinballBouncesSinceWave = 0
        pinballCombo = 0
        pinballMaxCombo = 0
        pinballWindowHits = 0
        pinballPetCollisions = 0
        pinballClutchSaves = 0
        pinballPeakAirborne = 1
        pinballFullAirborneSeconds = 0
        pinballRevives = 0
        pinballReviveComboProgress = 0
        pinballLastStandingSeconds = 0
        pinballHadElimination = false
        pinballPaddleWidth = min(pinballDifficulty.paddleBaseWidth, max(120, arena.width * 0.28))
        let startMouseX = anchor.map { clamp($0.x, min: arena.minX + pinballPaddleWidth / 2 + 8, max: arena.maxX - pinballPaddleWidth / 2 - 8) } ?? arena.midX
        pinballPaddleX = startMouseX
        pinballPaddleVx = 0
        pinballPaddleCompression = 0
        pinballPaddleClutchGlow = 0
        pinballBumpers.removeAll(keepingCapacity: true)
        pinballBumperBlueprints = generateRandomizedPinballBumperBlueprints(for: arena)
        pinballEdgeFlashes.removeAll(keepingCapacity: true)
        pinballSparks.removeAll(keepingCapacity: true)
        pinballRings.removeAll(keepingCapacity: true)
        pinballSpeedLines.removeAll(keepingCapacity: true)
        pinballHitstopTimer = 0
        pinballTelegraph = nil
        pinballPairCooldowns.removeAll(keepingCapacity: true)
        pinballPropPetCooldowns.removeAll(keepingCapacity: true)
        pinballLastRecord = nil
        hoveredPinballHudExit = false
        pressedPinballHudExit = false
        hoveredPinballSummaryCard = false
        hoveredPinballSummaryAction = nil
        pressedPinballSummaryAction = nil
        hoveredExitToyButton = false
        pressedExitToyButton = false
        nestExpanded = false
        if radialMenuOpen { closeRadialMenu() }

        triggerWindowSyncBurst(duration: 1.5)
        refreshWindowGeometry(for: activePets)

        let onArena = activePets.filter { arena.contains(CGPoint(x: $0.cx, y: $0.cy)) }.shuffled()
        let offArena = activePets.filter { !arena.contains(CGPoint(x: $0.cx, y: $0.cy)) }.shuffled()
        let participants = Array((onArena + offArena).prefix(Self.pinballMaxParticipants))
        pinballParticipantIDs = participants.map(\.def.id)

        for p in pets {
            p.pinball.reset()
        }

        for (index, p) in participants.enumerated() {
            if index == 0 {
                p.resetPetting()
                endWeatherPlay(p)
                p.standingOn = nil
                p.windowGrip = nil
                p.edgeLeap = nil
                p.surface = .floor
                p.vx = 0
                p.vy = 0
            }
            p.pinball.sessionID = pinballSessionID
            p.pinball.phase = index == 0 ? .telegraph : .waiting
        }

        if let first = participants.first {
            let obstacles = pinballArenaObstacles(in: arena)
            let spawnOrigin = pinballSafeSpawnOrigin(for: first, preferLeft: nil, arena: arena, obstacles: obstacles)
            first.x = spawnOrigin.x - first.w / 2
            first.y = spawnOrigin.y - first.h / 2
            let vxSign: CGFloat = spawnOrigin.x < arena.midX ? 1 : -1
            let speed = max(pinballDifficulty.launchSpeed, pinballPaddleBounceVy * 0.62)
            let vel = CGVector(dx: vxSign * speed * 0.56, dy: speed * 0.58)
            pinballTelegraph = PinballTelegraph(
                petID: first.def.id,
                origin: spawnOrigin,
                launchVelocity: vel,
                remaining: pinballIntroTimer,
                duration: pinballIntroTimer,
                fromLeft: spawnOrigin.x < arena.midX
            )
            first.say(L10n.tr("我要起飞啦!", en: "Ready to bounce!", ja: "とぶよっ!"), 0.8)
        }

        isMiniGameGuidePaused = false
        hoveredPinballHudHelp = false
        pressedPinballHudHelp = false
        syncPinballBumpersIfNeeded(force: true)
        SoundEffectsManager.shared.play(.pinballStart)
        recordEvent(.petPinballStarted(difficulty: pinballDifficulty.rawValue, total: participants.count))
        recordEvent(.toyStarted("petPinball"))
        onActiveToyChanged?()
        maybeAutoShowMiniGameGuide(for: .petPinball)
    }

    func stopPetPinball() {
        guard isPetPinballActive else { return }
        activeToy = nil
        isMiniGameGuidePaused = false
        pinballPhase = .idle
        pinballElapsed = 0
        pinballIntroTimer = 0
        pinballWaveTimer = 0
        pinballBouncesSinceWave = 0
        pinballCombo = 0
        pinballRevives = 0
        pinballReviveComboProgress = 0
        pinballLastStandingSeconds = 0
        pinballHadElimination = false
        pinballBumpers.removeAll(keepingCapacity: true)
        pinballBumperBlueprints.removeAll(keepingCapacity: true)
        pinballEdgeFlashes.removeAll(keepingCapacity: true)
        pinballSparks.removeAll(keepingCapacity: true)
        pinballRings.removeAll(keepingCapacity: true)
        pinballSpeedLines.removeAll(keepingCapacity: true)
        pinballHitstopTimer = 0
        pinballTelegraph = nil
        pinballPairCooldowns.removeAll(keepingCapacity: true)
        pinballPropPetCooldowns.removeAll(keepingCapacity: true)
        pinballLastRecord = nil
        pinballParticipantIDs.removeAll(keepingCapacity: true)
        hoveredPinballHudExit = false
        pressedPinballHudExit = false
        hoveredPinballHudHelp = false
        pressedPinballHudHelp = false
        hoveredPinballSummaryCard = false
        hoveredPinballSummaryAction = nil
        pressedPinballSummaryAction = nil
        hoveredExitToyButton = false
        pressedExitToyButton = false

        for p in pets {
            let phase = p.pinball.phase
            let wasInArena = (phase == .airborne || phase == .telegraph || phase == .dropped) && !p.inNest
            p.pinball.reset()
            if wasInArena {
                let s = screenContaining(CGPoint(x: p.cx, y: p.cy))
                p.windowGrip = nil
                p.edgeLeap = nil
                p.surface = .floor
                p.x = clamp(p.x, min: s.minX + 4, max: s.maxX - p.w - 4)
                if p.y <= s.minY + 4 {
                    p.y = s.minY
                    p.vx = 0
                    p.vy = 0
                    p.state = .idle
                    p.activity = .idle
                    p.stateTimer = .random(in: 0.6...1.4)
                } else {
                    p.vx *= 0.25
                    p.vy = min(p.vy, 100)
                    startFall(p)
                }
            }
        }

        recordEvent(.toyEnded("petPinball"))
        onActiveToyChanged?()
    }

    // MARK: - Physics & Update Loop

    func updatePetPinball(dt: Double, active: [Pet]) {
        guard isPetPinballActive, pinballPhase != .idle else { return }
        let arena = pinballArenaScreen
        guard !arena.isEmpty else { return }

        // Update visual effects in all non-idle phases
        updatePinballEffects(dt: dt, active: active)
        updatePinballPaddle(dt: dt, arena: arena)

        let participants = active.filter { $0.pinball.sessionID == pinballSessionID && $0.pinball.phase != .none }
        guard !participants.isEmpty else { return }

        switch pinballPhase {
        case .idle, .summary:
            return

        case .intro:
            updatePinballBumpers(dt: dt, arena: arena)
            pinballIntroTimer = max(0, pinballIntroTimer - dt)
            if var tele = pinballTelegraph {
                tele.remaining = pinballIntroTimer
                pinballTelegraph = tele
            }
            if pinballIntroTimer <= 0 {
                if let first = participants.first(where: { $0.pinball.phase == .telegraph }),
                   let tele = pinballTelegraph {
                    launchPinballPet(first, from: tele)
                }
                pinballTelegraph = nil
                pinballPhase = .playing
            }

        case .playing:
            pinballElapsed += dt
            pinballWaveTimer += dt
            syncPinballBumpersIfNeeded(force: false)
            updatePinballBumpers(dt: dt, arena: arena)

            let airborneCount = participants.count { $0.pinball.phase == .airborne }
            pinballPeakAirborne = max(pinballPeakAirborne, airborneCount)
            if airborneCount == participants.count && participants.count > 1 {
                pinballFullAirborneSeconds += dt
            }
            if pinballMode == .lastPaw && pinballHadElimination {
                let inPlayCount = participants.count { $0.pinball.phase == .airborne || $0.pinball.phase == .telegraph }
                if inPlayCount == 1 {
                    pinballLastStandingSeconds += dt
                }
            }

            // Time-based gradual paddle shrink from long starting width down to minimum width
            let startWidth = min(pinballDifficulty.paddleBaseWidth, max(120, arena.width * 0.28))
            let minWidth = min(startWidth, pinballDifficulty.paddleMinWidth)
            let shrinkProgress = min(1, CGFloat(pinballElapsed / max(1, pinballDifficulty.paddleShrinkDuration)))
            let targetWidth = startWidth - (startWidth - minWidth) * shrinkProgress
            pinballPaddleWidth += (targetWidth - pinballPaddleWidth) * min(1, CGFloat(dt) * 4.0)

            // Handle wave-in telegraph countdown or spawn next pet
            if var tele = pinballTelegraph {
                tele.remaining -= dt
                if tele.remaining <= 0 {
                    if let nextPet = participants.first(where: { $0.def.id == tele.petID && $0.pinball.phase == .telegraph }) {
                        launchPinballPet(nextPet, from: tele)
                    }
                    pinballTelegraph = nil
                    pinballWaveTimer = 0
                    pinballBouncesSinceWave = 0
                } else {
                    pinballTelegraph = tele
                }
            } else if let nextWaiting = participants.first(where: { $0.pinball.phase == .waiting }),
                      (pinballWaveTimer >= pinballDifficulty.waveInterval || pinballBouncesSinceWave >= pinballDifficulty.waveBounceThreshold) {
                beginPinballWaveTelegraph(for: nextWaiting, arena: arena)
            }

            let airbornePets = participants.filter { $0.pinball.phase == .airborne }
            for p in airbornePets {
                p.pinball.airborneSeconds += dt
                p.pinball.paddleCooldown = max(0, p.pinball.paddleCooldown - dt)
                p.pinball.windowIgnoreTimer = max(0, p.pinball.windowIgnoreTimer - dt)
                p.pinball.dizzyTimer = max(0, p.pinball.dizzyTimer - dt)
                p.pinball.happyTimer = max(0, p.pinball.happyTimer - dt)
                p.pinball.tuckTimer = max(0, p.pinball.tuckTimer - dt)
                p.pinball.boostTimer = max(0, p.pinball.boostTimer - dt)
                p.pinball.cushionTimer = max(0, p.pinball.cushionTimer - dt)
                p.pinball.dangerTimer = max(0, p.pinball.dangerTimer - dt)
                p.pinball.dangerSweatCooldown = max(0, p.pinball.dangerSweatCooldown - dt)
                p.pinball.cushionPuffCooldown = max(0, p.pinball.cushionPuffCooldown - dt)
            }

            // Brief hitstop freeze-frame on Star Boost & Corner Crit impacts
            var simDt = dt
            if pinballHitstopTimer > 0 {
                let consumed = min(simDt, pinballHitstopTimer)
                pinballHitstopTimer = max(0, pinballHitstopTimer - consumed)
                simDt -= consumed
            }

            if simDt > 0.0001 {
                // Sub-stepped physics integration so high-speed pets never tunnel through paddle or edges
                let steps = max(1, min(14, Int(ceil(pinballEffectiveMaxSpeed * simDt / 10.0))))
                let subDt = simDt / Double(steps)
                let arenaObstacles = pinballArenaObstacles(in: arena)

                for _ in 0..<steps {
                    guard pinballPhase == .playing else { break }
                    for p in airbornePets {
                        guard p.pinball.phase == .airborne else { continue }
                        stepPinballPet(p, subDt: subDt, arena: arena, obstacles: arenaObstacles)
                        if pinballPhase != .playing { break }
                    }
                    if pinballPhase != .playing { break }
                    resolvePinballPetCollisions(airbornePets.filter { $0.pinball.phase == .airborne })
                }
            }

            if pinballPhase == .playing {
                updatePinballHotBallAndTrails(airbornePets, dt: dt, arena: arena)
            }
        }
    }

    private func updatePinballEffects(dt: Double, active: [Pet]) {
        let fdt = CGFloat(dt)
        if pinballPaddleCompression > 0 {
            pinballPaddleCompression = max(0, pinballPaddleCompression - fdt * 5.2)
        }
        if pinballPaddleClutchGlow > 0 {
            pinballPaddleClutchGlow = max(0, pinballPaddleClutchGlow - dt)
        }
        for i in pinballBumpers.indices {
            if pinballBumpers[i].hitTimer > 0 { pinballBumpers[i].hitTimer = max(0, pinballBumpers[i].hitTimer - dt) }
            if pinballBumpers[i].cooldown > 0 { pinballBumpers[i].cooldown = max(0, pinballBumpers[i].cooldown - dt) }
        }
        pinballEdgeFlashes.removeAll { $0.life <= dt }
        for i in pinballEdgeFlashes.indices {
            pinballEdgeFlashes[i].life -= dt
        }
        pinballSparks.removeAll { $0.life <= dt }
        for i in pinballSparks.indices {
            pinballSparks[i].x += pinballSparks[i].vx * fdt
            pinballSparks[i].y += pinballSparks[i].vy * fdt
            pinballSparks[i].vy -= 280 * fdt
            pinballSparks[i].life -= dt
        }
        pinballRings.removeAll { $0.life <= dt }
        for i in pinballRings.indices {
            pinballRings[i].life -= dt
        }
        pinballSpeedLines.removeAll { $0.life <= dt }
        for i in pinballSpeedLines.indices {
            pinballSpeedLines[i].life -= dt
        }
        for (k, v) in pinballPairCooldowns {
            if v <= dt { pinballPairCooldowns.removeValue(forKey: k) }
            else { pinballPairCooldowns[k] = v - dt }
        }
        for (k, v) in pinballPropPetCooldowns {
            if v <= dt { pinballPropPetCooldowns.removeValue(forKey: k) }
            else { pinballPropPetCooldowns[k] = v - dt }
        }

        // Spring-damped scale recovery for all pinball pets
        for p in active where p.pinball.sessionID == pinballSessionID {
            let stiffness: CGFloat = 170
            let damping: CGFloat = 16
            let ax = (1 - p.pinball.scaleX) * stiffness - p.pinball.scaleVelX * damping
            let ay = (1 - p.pinball.scaleY) * stiffness - p.pinball.scaleVelY * damping
            p.pinball.scaleVelX += ax * fdt
            p.pinball.scaleVelY += ay * fdt
            p.pinball.scaleX = clamp(p.pinball.scaleX + p.pinball.scaleVelX * fdt, min: 0.62, max: 1.42)
            p.pinball.scaleY = clamp(p.pinball.scaleY + p.pinball.scaleVelY * fdt, min: 0.62, max: 1.42)

            if !p.pinball.trail.isEmpty {
                for idx in p.pinball.trail.indices {
                    p.pinball.trail[idx].age += dt
                }
                p.pinball.trail.removeAll { $0.age > 0.18 }
            }
        }
    }

    private func updatePinballPaddle(dt: Double, arena: CGRect) {
        let halfW = pinballPaddleWidth / 2
        let minX = arena.minX + halfW + 4
        let maxX = arena.maxX - halfW - 4
        guard minX <= maxX else { return }

        let targetX = clamp(lastMousePos?.x ?? pinballPaddleX, min: minX, max: maxX)
        let prevX = pinballPaddleX
        let followAlpha = min(1, CGFloat(dt) * 28.0)
        pinballPaddleX = clamp(pinballPaddleX + (targetX - pinballPaddleX) * followAlpha, min: minX, max: maxX)
        if dt > 0.0001 {
            let instVx = (pinballPaddleX - prevX) / CGFloat(dt)
            pinballPaddleVx = clamp(pinballPaddleVx * 0.45 + instVx * 0.55, min: -1400, max: 1400)
        }
    }

    private func beginPinballWaveTelegraph(for pet: Pet, arena: CGRect) {
        pet.resetPetting()
        endWeatherPlay(pet)
        pet.standingOn = nil
        pet.windowGrip = nil
        pet.edgeLeap = nil
        pet.surface = .floor
        pet.pinball.phase = .telegraph

        let preferLeft = Bool.random()
        let obstacles = pinballArenaObstacles(in: arena)
        let origin = pinballSafeSpawnOrigin(for: pet, preferLeft: preferLeft, arena: arena, obstacles: obstacles)
        let speed = max(pinballDifficulty.launchSpeed, pinballPaddleBounceVy * 0.62)
        let dirX: CGFloat = origin.x < arena.midX ? 1 : -1
        let vel = CGVector(dx: dirX * speed * CGFloat.random(in: 0.52...0.74), dy: speed * CGFloat.random(in: 0.45...0.70))

        pet.x = origin.x - pet.w / 2
        pet.y = origin.y - pet.h / 2
        pet.vx = 0
        pet.vy = 0
        pet.facing = dirX
        pet.say(L10n.tr("新伙伴加入!", en: "New buddy in!", ja: "新メンバー参戦!"), 1.1)

        pinballTelegraph = PinballTelegraph(
            petID: pet.def.id,
            origin: origin,
            launchVelocity: vel,
            remaining: 1.0,
            duration: 1.0,
            fromLeft: origin.x < arena.midX
        )
        SoundEffectsManager.shared.play(.pinballWaveIn)
    }

    private func pinballSafeSpawnOrigin(
        for pet: Pet,
        preferLeft: Bool?,
        arena: CGRect,
        obstacles: [PinballWindowObstacle]
    ) -> CGPoint {
        let padX = max(42, pet.w * 0.75)
        let padY = max(42, pet.h * 0.75)
        let leftX = min(arena.maxX - padX, arena.minX + padX)
        let rightX = max(arena.minX + padX, arena.maxX - padX)
        let highY = max(pinballPaddleTopY + 80, arena.maxY - max(64, pet.h + 24))
        let midHighY = max(pinballPaddleTopY + 70, arena.minY + arena.height * 0.68)
        let lowMidY = max(pinballPaddleTopY + 60, arena.minY + arena.height * 0.48)

        var candidates: [CGPoint] = []
        if let preferLeft {
            let firstX = preferLeft ? leftX : rightX
            let secondX = preferLeft ? rightX : leftX
            candidates = [
                CGPoint(x: firstX, y: highY),
                CGPoint(x: firstX, y: midHighY),
                CGPoint(x: arena.midX, y: highY),
                CGPoint(x: secondX, y: highY),
                CGPoint(x: secondX, y: midHighY),
                CGPoint(x: arena.midX, y: midHighY),
                CGPoint(x: firstX, y: lowMidY),
                CGPoint(x: secondX, y: lowMidY),
            ]
        } else {
            let jitterX = clamp(arena.midX + .random(in: -80...80), min: leftX, max: rightX)
            candidates = [
                CGPoint(x: jitterX, y: highY),
                CGPoint(x: arena.midX, y: midHighY),
                CGPoint(x: leftX, y: highY),
                CGPoint(x: rightX, y: highY),
                CGPoint(x: leftX, y: midHighY),
                CGPoint(x: rightX, y: midHighY),
                CGPoint(x: arena.midX, y: lowMidY),
            ]
        }

        for cand in candidates {
            let blocked = obstacles.contains { $0.collisionRect.insetBy(dx: -padX * 0.5, dy: -padY * 0.5).contains(cand) }
            if !blocked {
                return cand
            }
        }
        return CGPoint(x: arena.midX, y: lowMidY)
    }

    private func launchPinballPet(_ pet: Pet, from tele: PinballTelegraph) {
        pet.pinball.phase = .airborne
        pet.x = tele.origin.x - pet.w / 2
        pet.y = tele.origin.y - pet.h / 2
        pet.vx = tele.launchVelocity.dx
        pet.vy = tele.launchVelocity.dy
        pet.facing = pet.vx >= 0 ? 1 : -1
        pet.pinball.scaleX = 0.80
        pet.pinball.scaleY = 1.24
        pet.pinball.happyTimer = 0.65
        pet.pinball.tuckTimer = 0.14
        pet.pinball.visualMode = .tucking
        pet.pinball.spinAngle = 0
        pet.pinball.rollPhase = 0
        let spd = hypot(pet.vx, pet.vy)
        pet.pinball.spinVelocity = (pet.vx >= 0 ? 1 : -1) * max(11.0, spd / 34.0)
        spawnPinballSparks(at: tele.origin, count: 6, style: .gold)
    }

    private func stepPinballPet(_ p: Pet, subDt: Double, arena: CGRect, obstacles: [PinballWindowObstacle]) {
        let fdt = CGFloat(subDt)
        let prevBottom = p.y
        let gravScale: CGFloat = p.pinball.cushionTimer > 0 ? 0.48 : 1.0
        p.vy -= pinballEffectiveGravity * gravScale * fdt
        if p.pinball.cushionTimer > 0 && p.vy < -240 {
            p.vy = -240
        }
        let nextX = p.x + p.vx * fdt
        let nextY = p.y + p.vy * fdt
        p.x = nextX
        p.y = nextY

        // 1. Arena left/right walls
        if p.x <= arena.minX {
            p.x = arena.minX
            if p.vx < 0 {
                p.vx = -p.vx
                p.facing = 1
                applyPinballSquish(p, sx: 0.78, sy: 1.24)
                kickPinballSpin(p, impulse: (p.vy >= 0 ? 1 : -1) * max(7.0, abs(p.vy) / 42.0))
                let contact = CGPoint(x: arena.minX + 2, y: p.cy)
                spawnPinballSparks(at: contact, count: 3, style: .cyan)
                recordPinballBounceAndEscapeIfStuck(p, at: contact, arena: arena, obstacles: obstacles)
            }
        } else if p.x + p.w >= arena.maxX {
            p.x = arena.maxX - p.w
            if p.vx > 0 {
                p.vx = -p.vx
                p.facing = -1
                applyPinballSquish(p, sx: 0.78, sy: 1.24)
                kickPinballSpin(p, impulse: (p.vy >= 0 ? -1 : 1) * max(7.0, abs(p.vy) / 42.0))
                let contact = CGPoint(x: arena.maxX - 2, y: p.cy)
                spawnPinballSparks(at: contact, count: 3, style: .cyan)
                recordPinballBounceAndEscapeIfStuck(p, at: contact, arena: arena, obstacles: obstacles)
            }
        }

        // 2. Arena top ceiling
        if p.y + p.h >= arena.maxY {
            p.y = arena.maxY - p.h
            if p.vy > 0 {
                p.vy = -p.vy
                applyPinballSquish(p, sx: 1.24, sy: 0.78)
                kickPinballSpin(p, impulse: (p.vx >= 0 ? 1 : -1) * max(7.0, abs(p.vx) / 42.0))
                let contact = CGPoint(x: p.cx, y: arena.maxY - 2)
                spawnPinballSparks(at: contact, count: 4, style: .cyan)
                recordPinballBounceAndEscapeIfStuck(p, at: contact, arena: arena, obstacles: obstacles)
            }
        }

        // 3. Trampoline paddle catch & outer-15% clutch save
        let topY = pinballPaddleTopY
        if p.vy < 0 && p.pinball.paddleCooldown <= 0 {
            let halfW = pinballPaddleWidth / 2
            let dx = p.cx - pinballPaddleX
            let u = halfW > 1 ? dx / halfW : 0
            let isClutchZone = abs(u) > 0.70 && abs(u) <= 1.12
            let isCoreZone = abs(u) <= 0.70
            let forgivenessY: CGFloat = isClutchZone ? 8 : 3
            let crossedDeck = prevBottom >= topY - forgivenessY && p.y <= topY + 2
            let withinVerticalBand = p.y <= topY + 2 && p.y >= arena.minY - 2 && isClutchZone

            if (isCoreZone && crossedDeck) || (isClutchZone && (crossedDeck || withinVerticalBand)) {
                let wasUnrolled = (p.pinball.visualMode == .parachute || p.pinball.visualMode == .danger)
                p.y = topY
                p.pinball.paddleCooldown = 0.14
                p.pinball.paddleSaves += 1
                p.pinball.cushionTimer = 0
                p.pinball.dangerTimer = 0
                p.pinball.recentBounces.removeAll(keepingCapacity: true)
                pinballBouncesSinceWave += 1
                pinballPaddleCompression = 1.0

                let maxSpd = pinballEffectiveMaxSpeed
                let baseUpVy = pinballPaddleBounceVy * (isClutchZone ? 1.10 : 1.0)
                let clampedU = clamp(u, min: -1, max: 1)
                let flickVx = clamp(pinballPaddleVx * 0.22, min: -200, max: 200)
                let targetVx = clamp(p.vx * 0.28 + clampedU * max(200, arena.width * 0.22) + flickVx, min: -maxSpd * 0.58, max: maxSpd * 0.58)
                var newVx = targetVx
                var newVy = clamp(max(baseUpVy, abs(p.vy) * 0.94), min: baseUpVy, max: maxSpd * 0.92)

                let mag = hypot(newVx, newVy)
                if mag > maxSpd && mag > 1 {
                    newVx = newVx / mag * maxSpd
                    newVy = max(baseUpVy * 0.94, newVy / mag * maxSpd)
                }

                p.vx = newVx
                p.vy = newVy
                p.facing = p.vx >= 0 ? 1 : -1
                applyPinballSquish(p, sx: 1.28, sy: 0.74)

                if isClutchZone {
                    pinballClutchSaves += 1
                    pinballPaddleClutchGlow = 0.55
                    p.pinball.happyTimer = 0.75
                    p.pinball.tuckTimer = 0.08
                    p.pinball.boostTimer = max(p.pinball.boostTimer, 0.45)
                    kickPinballSpin(p, impulse: (newVx >= 0 ? 1 : -1) * 20.0)
                    p.say(L10n.tr("好险!!", en: "Clutch!!", ja: "ギリギリ!!"), 1.0)
                    spawnPinballSparks(at: CGPoint(x: p.cx, y: topY), count: 8, style: .gold)
                    SoundEffectsManager.shared.play(.pinballClutchSave)
                } else {
                    p.pinball.happyTimer = 0.5
                    if wasUnrolled {
                        p.pinball.tuckTimer = 0.08
                    }
                    kickPinballSpin(p, impulse: clampedU * 10.0 + pinballPaddleVx * 0.018)
                    spawnPinballSparks(at: CGPoint(x: p.cx, y: topY), count: 4, style: .cyan)
                    SoundEffectsManager.shared.play(.pinballPaddleCatch)
                }
                return
            }
        }

        // 4. Desktop windows & Stage Manager sloped edges
        if p.pinball.windowIgnoreTimer <= 0 {
            resolvePinballWindowCollisions(for: p, arena: arena, obstacles: obstacles)
        }

        // 5. Empty-desktop bumpers
        resolvePinballBumperCollisions(for: p, arena: arena, obstacles: obstacles)

        // 6. Floor miss -> mode-dependent handling (All-Hands ends immediately; Last Paw eliminates or ends if last survivor)
        if p.y < arena.minY - 6 {
            handlePinballPetFloorDrop(p, arena: arena)
        }
    }

    func pinballArenaObstacles(in arena: CGRect) -> [PinballWindowObstacle] {
        let floorCutoff = pinballPaddleTopY + 26
        let arenaArea = max(1, arena.width * arena.height)
        let slit = Self.pinballSlitSealThreshold

        return windows.values.compactMap { win -> PinballWindowObstacle? in
            let r = win.rect
            guard r.intersects(arena), r.maxY > floorCutoff, r.width >= 90, r.height >= 48 else { return nil }
            guard win.exposed.values.contains(where: { !$0.isEmpty }) else { return nil }

            let inter = r.intersection(arena)
            guard !inter.isNull else { return nil }
            // Skip maximized or nearly full-screen backdrop windows so they don't eat the whole arena
            if (inter.width * inter.height) / arenaArea >= 0.72 {
                return nil
            }

            let sealedTop = r.maxY >= arena.maxY - slit
            let sealedLeft = r.minX <= arena.minX + slit
            let sealedRight = r.maxX >= arena.maxX - slit

            let colMinX = sealedLeft ? arena.minX : r.minX
            let colMaxX = sealedRight ? arena.maxX : r.maxX
            let colMaxY = sealedTop ? arena.maxY : r.maxY
            let colRect = CGRect(x: colMinX, y: r.minY, width: max(1, colMaxX - colMinX), height: max(1, colMaxY - r.minY))

            return PinballWindowObstacle(
                id: win.id,
                rawRect: r,
                collisionRect: colRect,
                sealedTop: sealedTop,
                sealedLeft: sealedLeft,
                sealedRight: sealedRight,
                stageManagerTilt: (sealedTop || sealedLeft || sealedRight) ? nil : win.stageManagerTilt
            )
        }
    }

    private func resolvePinballWindowCollisions(for p: Pet, arena: CGRect, obstacles: [PinballWindowObstacle]) {
        let radius = max(10, min(p.w, p.h) * 0.44)
        for obs in obstacles {
            let r = obs.collisionRect
            let raw = obs.rawRect
            // Quick AABB broadphase
            guard p.x + p.w > r.minX - 6, p.x < r.maxX + 6,
                  p.y + p.h > r.minY - 6, p.y < r.maxY + 6 else { continue }

            let center = CGPoint(x: p.cx, y: p.cy)

            // Anti-window-swallow extrusion: push out ONLY through an unsealed open face
            if r.contains(center) {
                var candidates: [(dist: CGFloat, face: BorderSurface)] = [
                    (abs(center.y - r.minY), .ceiling), // bottom face pushes downward
                ]
                if !obs.sealedTop {
                    candidates.append((abs(r.maxY - center.y), .floor)) // top face pushes upward
                }
                if !obs.sealedLeft {
                    candidates.append((abs(center.x - r.minX), .rightWall)) // left face pushes left
                }
                if !obs.sealedRight {
                    candidates.append((abs(r.maxX - center.x), .leftWall)) // right face pushes right
                }

                let best = candidates.min(by: { $0.dist < $1.dist })?.face ?? .ceiling
                switch best {
                case .floor:
                    p.y = r.maxY + 2
                    p.vy = max(abs(p.vy), 280)
                case .ceiling:
                    p.y = r.minY - p.h - 2
                    p.vy = -max(abs(p.vy), 260)
                case .rightWall:
                    p.x = r.minX - p.w - 2
                    p.vx = -max(abs(p.vx), 240)
                    p.vy = min(p.vy, -120)
                case .leftWall:
                    p.x = r.maxX + 2
                    p.vx = max(abs(p.vx), 240)
                    p.vy = min(p.vy, -120)
                }
                p.pinball.windowIgnoreTimer = 0.06
                spawnPinballSparks(at: CGPoint(x: p.cx, y: p.cy), count: 4, style: .cyan)
                return
            }

            // Stage Manager tilted top/bottom boundary handling
            let topEdgeY = obs.stageManagerTilt?.topY(atX: center.x, in: r) ?? r.maxY
            let bottomEdgeY = obs.stageManagerTilt?.bottomY(atX: center.x, in: r) ?? r.minY
            let clampedX = clamp(center.x, min: r.minX, max: r.maxX)
            let clampedY = clamp(center.y, min: bottomEdgeY, max: topEdgeY)
            let dx = center.x - clampedX
            let dy = center.y - clampedY
            let dist = hypot(dx, dy)
            guard dist < radius else { continue }

            // Compute collision normal (respecting Stage Manager slope when hitting top/bottom face)
            var nx: CGFloat
            var ny: CGFloat
            if dist > 0.001 {
                if let tilt = obs.stageManagerTilt, abs(dx) < 2 {
                    if dy > 0 {
                        let slope = (tilt.rightTopY - tilt.leftTopY) / max(1, r.width)
                        let len = hypot(-slope, 1)
                        nx = -slope / len
                        ny = 1 / len
                    } else {
                        let slope = (tilt.rightBottomY - tilt.leftBottomY) / max(1, r.width)
                        let len = hypot(slope, -1)
                        nx = slope / len
                        ny = -1 / len
                    }
                } else {
                    nx = dx / dist
                    ny = dy / dist
                }
            } else {
                nx = 0
                ny = 1
            }

            // Push pet outside collision radius
            let push = radius - dist + 1.5
            p.x += nx * push
            p.y += ny * push

            let dot = p.vx * nx + p.vy * ny
            if dot < 0 {
                p.vx -= 2 * dot * nx
                p.vy -= 2 * dot * ny
            }

            // Check corner crit (within 14pt of any unsealed rectangle corner)
            var corners: [CGPoint] = []
            if !obs.sealedTop && !obs.sealedLeft { corners.append(CGPoint(x: r.minX, y: topEdgeY)) }
            if !obs.sealedTop && !obs.sealedRight { corners.append(CGPoint(x: r.maxX, y: topEdgeY)) }
            if !obs.sealedLeft { corners.append(CGPoint(x: r.minX, y: bottomEdgeY)) }
            if !obs.sealedRight { corners.append(CGPoint(x: r.maxX, y: bottomEdgeY)) }
            let isCornerCrit = corners.contains { hypot($0.x - clampedX, $0.y - clampedY) <= 14 }
            let boost = isCornerCrit ? pinballDifficulty.cornerBoost : pinballDifficulty.windowBoost
            let newSpeed = min(pinballEffectiveMaxSpeed, max(pinballDifficulty.launchSpeed * 0.88, hypot(p.vx, p.vy) * boost))
            let curMag = max(1, hypot(p.vx, p.vy))
            p.vx = p.vx / curMag * newSpeed
            p.vy = p.vy / curMag * newSpeed

            let verticalFaceHit = abs(nx) > abs(ny)
            if verticalFaceHit {
                // Never inject artificial upward vy on side-wall hits (prevents levitating in side corridors)
                if p.pinball.recentBounces.count >= 2 && p.vy > -120 {
                    p.vy = min(p.vy, -160)
                }
            } else if abs(p.vy) < 165 {
                let sign: CGFloat = p.vy > 20 ? 1 : -1
                p.vy = sign * 165
            }

            p.facing = p.vx >= 0 ? 1 : -1
            p.pinball.windowHits += 1
            pinballWindowHits += 1
            pinballBouncesSinceWave += 1
            addPinballCombo(isCornerCrit ? 2 : 1)

            if verticalFaceHit {
                applyPinballSquish(p, sx: 0.74, sy: 1.28)
            } else {
                applyPinballSquish(p, sx: 1.28, sy: 0.74)
            }

            // Edge impact flash drawn along the visible window border
            let contactPt = CGPoint(x: clampedX, y: clampedY)
            if verticalFaceHit {
                let edgeX = nx > 0 ? raw.maxX : raw.minX
                let y0 = clamp(clampedY - 26, min: raw.minY, max: raw.maxY)
                let y1 = clamp(clampedY + 26, min: raw.minY, max: raw.maxY)
                pinballEdgeFlashes.append(PinballEdgeFlash(start: CGPoint(x: edgeX, y: y0), end: CGPoint(x: edgeX, y: y1), isCornerCrit: isCornerCrit, life: 0.24, maxLife: 0.24))
            } else {
                let edgeY = ny > 0 ? raw.maxY : raw.minY
                let x0 = clamp(clampedX - 28, min: raw.minX, max: raw.maxX)
                let x1 = clamp(clampedX + 28, min: raw.minX, max: raw.maxX)
                pinballEdgeFlashes.append(PinballEdgeFlash(start: CGPoint(x: x0, y: edgeY), end: CGPoint(x: x1, y: edgeY), isCornerCrit: isCornerCrit, life: 0.24, maxLife: 0.24))
            }

            if isCornerCrit {
                p.pinball.dizzyTimer = 0.65
                p.pinball.boostTimer = max(p.pinball.boostTimer, 0.75)
                p.pinball.cushionTimer = 0
                pinballHitstopTimer = max(pinballHitstopTimer, 0.025)
                kickPinballSpin(p, impulse: (p.vx >= 0 ? 1 : -1) * 24.0)
                spawnPinballSpeedLines(for: p, count: 4, isGold: true)
                p.say(Bool.random()
                      ? L10n.tr("暴击弹射!", en: "Corner crit!", ja: "コーナー会心!")
                      : L10n.tr("转晕啦!!", en: "Dizzy spin!!", ja: "目が回る!!"), 1.0)
                spawnPinballSparks(at: contactPt, count: 7, style: .gold)
                SoundEffectsManager.shared.play(.pinballCornerCrit)
            } else {
                kickPinballSpin(p, impulse: (p.vx >= 0 ? 1 : -1) * max(8.0, newSpeed / 48.0))
                spawnPinballSparks(at: contactPt, count: 4, style: .cyan)
                SoundEffectsManager.shared.play(SoundEffect.pinballBounce(combo: pinballCombo))
            }

            p.pinball.windowIgnoreTimer = 0.03
            recordPinballBounceAndEscapeIfStuck(p, at: contactPt, arena: arena, obstacles: obstacles)
            return
        }
    }

    private func recordPinballBounceAndEscapeIfStuck(
        _ p: Pet,
        at pt: CGPoint,
        arena: CGRect,
        obstacles: [PinballWindowObstacle]
    ) {
        p.pinball.recentBounces.append(PetPinballBounceSample(time: pinballElapsed, pos: pt))
        p.pinball.recentBounces.removeAll { pinballElapsed - $0.time > 0.65 }
        guard p.pinball.recentBounces.count >= 4 else { return }

        let xs = p.pinball.recentBounces.map(\.pos.x)
        let ys = p.pinball.recentBounces.map(\.pos.y)
        let spanW = (xs.max() ?? 0) - (xs.min() ?? 0)
        let spanH = (ys.max() ?? 0) - (ys.min() ?? 0)
        guard (spanW < 220 && spanH < 220) || p.pinball.recentBounces.count >= 6 else { return }

        p.pinball.recentBounces.removeAll(keepingCapacity: true)
        p.pinball.windowIgnoreTimer = 0.06

        let leftProbe = CGPoint(x: p.cx - 80, y: max(pinballPaddleTopY + 40, p.cy - 60))
        let rightProbe = CGPoint(x: p.cx + 80, y: max(pinballPaddleTopY + 40, p.cy - 60))
        let leftOpen = leftProbe.x > arena.minX + 16 && !obstacles.contains { $0.collisionRect.contains(leftProbe) }
        let rightOpen = rightProbe.x < arena.maxX - 16 && !obstacles.contains { $0.collisionRect.contains(rightProbe) }
        let escapeDir: CGFloat
        if leftOpen && !rightOpen {
            escapeDir = -1
        } else if rightOpen && !leftOpen {
            escapeDir = 1
        } else {
            escapeDir = pinballPaddleX >= p.cx ? 1 : -1
        }

        p.vx = escapeDir * 220
        p.vy = -max(320, min(480, pinballDifficulty.launchSpeed * 0.85))
        p.facing = escapeDir
        spawnPinballSparks(at: CGPoint(x: p.cx, y: p.cy), count: 8, style: .gold)
    }

    private func resolvePinballBumperCollisions(for p: Pet, arena: CGRect, obstacles: [PinballWindowObstacle]) {
        guard !pinballBumpers.isEmpty else { return }
        let petR = max(10, min(p.w, p.h) * 0.44)
        for i in pinballBumpers.indices {
            let bumper = pinballBumpers[i]
            let dx = p.cx - bumper.center.x
            let dy = p.cy - bumper.center.y
            let minDist = petR + bumper.radius
            let dist = hypot(dx, dy)
            guard dist < minDist else { continue }

            switch bumper.kind {
            case .star:
                // Pass-through speed boost (does NOT reverse velocity!)
                let key = "\(bumper.id)|\(p.def.id)"
                guard pinballPropPetCooldowns[key] == nil else { continue }
                pinballPropPetCooldowns[key] = 0.55

                let curSpeed = max(pinballDifficulty.launchSpeed * 0.85, hypot(p.vx, p.vy))
                let boosted = min(pinballEffectiveMaxSpeed, curSpeed * pinballDifficulty.starBoost)
                let mag = max(1, hypot(p.vx, p.vy))
                p.vx = p.vx / mag * boosted
                p.vy = p.vy / mag * boosted
                if p.vy >= -40 {
                    p.vy = min(pinballEffectiveMaxSpeed * 0.90, p.vy + 60)
                }
                p.facing = p.vx >= 0 ? 1 : -1

                pinballBumpers[i].hitDuration = 0.45
                pinballBumpers[i].hitTimer = 0.45
                addPinballCombo(2)
                pinballBouncesSinceWave += 1
                p.pinball.happyTimer = 0.65
                p.pinball.boostTimer = max(p.pinball.boostTimer, 0.90)
                p.pinball.cushionTimer = 0
                p.pinball.dangerTimer = 0
                pinballHitstopTimer = max(pinballHitstopTimer, 0.025)
                kickPinballSpin(p, impulse: (p.vx >= 0 ? 1 : -1) * 26.0)
                spawnPinballSpeedLines(for: p, count: 5, isGold: true)
                applyPinballSquish(p, sx: 1.18, sy: 0.86)
                pinballRings.append(PinballRingEffect(
                    center: bumper.center,
                    startRadius: bumper.radius * 0.7,
                    endRadius: bumper.radius * 2.2,
                    kind: .star,
                    life: 0.36,
                    maxLife: 0.36
                ))
                spawnPinballSparks(at: bumper.center, count: 10, style: .gold)
                if Bool.random() {
                    p.say(L10n.tr("星星加速!!", en: "Star boost!!", ja: "スター加速!!"), 0.9)
                }
                SoundEffectsManager.shared.play(.pinballStarBoost)
                return

            case .cloud:
                // Pass-through soft deceleration cushion (does NOT bounce!)
                let key = "\(bumper.id)|\(p.def.id)"
                guard pinballPropPetCooldowns[key] == nil else { continue }
                pinballPropPetCooldowns[key] = 0.55

                let curSpeed = hypot(p.vx, p.vy)
                let minSafeSpeed = max(210, pinballPaddleBounceVy * 0.42)
                let slowed = max(minSafeSpeed, curSpeed * pinballDifficulty.cloudSlowFactor)
                let mag = max(1, curSpeed)
                p.vx = p.vx / mag * slowed
                p.vy = p.vy / mag * slowed
                if p.vy < -220 {
                    p.vy *= 0.85
                }
                p.facing = p.vx >= 0 ? 1 : -1

                pinballBumpers[i].hitDuration = 0.50
                pinballBumpers[i].hitTimer = 0.50
                addPinballCombo(1)
                p.pinball.happyTimer = 0.55
                p.pinball.cushionTimer = max(p.pinball.cushionTimer, 0.85)
                p.pinball.boostTimer = 0
                p.pinball.dangerTimer = 0
                p.pinball.spinVelocity *= 0.25
                p.pinball.rollPhase = 0
                applyPinballSquish(p, sx: 1.14, sy: 0.88)
                pinballRings.append(PinballRingEffect(
                    center: bumper.center,
                    startRadius: bumper.radius * 0.8,
                    endRadius: bumper.radius * 2.1,
                    kind: .cloud,
                    life: 0.42,
                    maxLife: 0.42
                ))
                spawnPinballSparks(at: bumper.center, count: 8, style: .cloud)
                if Bool.random() {
                    p.say(L10n.tr("云朵减速~", en: "Cloud cushion~", ja: "ふわっと減速~"), 0.9)
                }
                SoundEffectsManager.shared.play(.pinballCloudSlow)
                return

            case .mushroom:
                // Solid springy elastic bounce!
                guard bumper.cooldown <= 0 else { continue }
                let nx = dist > 0.001 ? dx / dist : 0
                let ny = dist > 0.001 ? dy / dist : 1
                let overlap = minDist - dist + 1.5
                p.x += nx * overlap
                p.y += ny * overlap

                let dot = p.vx * nx + p.vy * ny
                if dot < 0 {
                    p.vx -= 2 * dot * nx
                    p.vy -= 2 * dot * ny
                }
                let boosted = min(pinballEffectiveMaxSpeed, max(pinballPaddleBounceVy * 0.68, hypot(p.vx, p.vy) * (pinballDifficulty.windowBoost + 0.05)))
                let mag = max(1, hypot(p.vx, p.vy))
                p.vx = p.vx / mag * boosted
                p.vy = p.vy / mag * boosted
                if abs(p.vy) < 170 {
                    p.vy = (p.vy >= 0 ? 1 : -1) * 170
                }

                p.facing = p.vx >= 0 ? 1 : -1
                p.pinball.cushionTimer = 0
                kickPinballSpin(p, impulse: (p.vx >= 0 ? 1 : -1) * max(12.0, boosted / 40.0))
                pinballBumpers[i].hitDuration = 0.42
                pinballBumpers[i].hitTimer = 0.42
                pinballBumpers[i].cooldown = 0.12
                addPinballCombo(1)
                pinballBouncesSinceWave += 1
                applyPinballSquish(p, sx: 1.24, sy: 0.78)
                pinballRings.append(PinballRingEffect(
                    center: bumper.center,
                    startRadius: bumper.radius * 0.7,
                    endRadius: bumper.radius * 1.9,
                    kind: .mushroom,
                    life: 0.34,
                    maxLife: 0.34
                ))
                spawnPinballSparks(at: bumper.center, count: 7, style: .coral)
                SoundEffectsManager.shared.play(SoundEffect.pinballBounce(combo: pinballCombo))
                recordPinballBounceAndEscapeIfStuck(p, at: bumper.center, arena: arena, obstacles: obstacles)
                return
            }
        }
    }

    private func resolvePinballPetCollisions(_ airborne: [Pet]) {
        guard airborne.count >= 2 else { return }
        for i in 0..<(airborne.count - 1) {
            for j in (i + 1)..<airborne.count {
                let a = airborne[i]
                let b = airborne[j]
                let pairKey = a.def.id < b.def.id ? "\(a.def.id)|\(b.def.id)" : "\(b.def.id)|\(a.def.id)"
                if pinballPairCooldowns[pairKey] != nil { continue }

                let ra = max(10, min(a.w, a.h) * 0.44)
                let rb = max(10, min(b.w, b.h) * 0.44)
                let dx = b.cx - a.cx
                let dy = b.cy - a.cy
                let dist = hypot(dx, dy)
                let minDist = ra + rb
                guard dist < minDist else { continue }

                let nx = dist > 0.001 ? dx / dist : 1
                let ny = dist > 0.001 ? dy / dist : 0
                let overlap = (minDist - dist) * 0.5 + 1.5
                a.x -= nx * overlap
                a.y -= ny * overlap
                b.x += nx * overlap
                b.y += ny * overlap

                let ma = pinballMass(for: a)
                let mb = pinballMass(for: b)
                let rvx = b.vx - a.vx
                let rvy = b.vy - a.vy
                let velAlongNormal = rvx * nx + rvy * ny

                if velAlongNormal < 0 {
                    let restitution: CGFloat = 1.0
                    let impulse = -(1 + restitution) * velAlongNormal / (1 / ma + 1 / mb)
                    a.vx -= (impulse / ma) * nx
                    a.vy -= (impulse / ma) * ny
                    b.vx += (impulse / mb) * nx
                    b.vy += (impulse / mb) * ny
                }

                // Apply collision boost to both pets
                let highSpeedThreshold = pinballEffectiveMaxSpeed * 0.72
                for p in [a, b] {
                    let boosted = min(pinballEffectiveMaxSpeed, max(pinballDifficulty.launchSpeed * 0.88, hypot(p.vx, p.vy) * pinballDifficulty.petCollisionBoost))
                    let mag = max(1, hypot(p.vx, p.vy))
                    p.vx = p.vx / mag * boosted
                    p.vy = p.vy / mag * boosted
                    if abs(p.vy) < 165 {
                        p.vy = (p.vy >= 0 ? 1 : -1) * 165
                    }
                    p.facing = p.vx >= 0 ? 1 : -1
                    p.pinball.petCollisions += 1
                    kickPinballSpin(p, impulse: (p.vx >= 0 ? 1 : -1) * max(10.0, boosted / 42.0))
                    if boosted >= highSpeedThreshold {
                        p.pinball.boostTimer = max(p.pinball.boostTimer, 0.55)
                        p.pinball.cushionTimer = 0
                        spawnPinballSpeedLines(for: p, count: 3, isGold: true)
                    }
                    applyPinballSquish(p, sx: abs(nx) > abs(ny) ? 0.72 : 1.26, sy: abs(nx) > abs(ny) ? 1.26 : 0.72)
                }

                pinballPairCooldowns[pairKey] = 0.12
                pinballPetCollisions += 1
                pinballBouncesSinceWave += 1
                addPinballCombo(1)

                let mid = CGPoint(x: (a.cx + b.cx) * 0.5, y: (a.cy + b.cy) * 0.5)
                spawnPinballSparks(at: mid, count: 7, style: .gold)
                if Bool.random() {
                    let bonkLines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["别撞我肚皮!", "起飞咯!!", "追尾啦!"]
                        case .en: return ["Watch my belly!", "Liftoff!!", "Fender bender!"]
                        case .ja: return ["おなかに当たった!", "とんだー!!", "追突注意!"]
                        }
                    }()
                    a.say(pickRandom(bonkLines), 1.0)
                }
                SoundEffectsManager.shared.play(.pinballPetBonk)
            }
        }
    }

    private func pinballMass(for pet: Pet) -> CGFloat {
        switch pet.hunger {
        case .chubby: return 1.35
        case .normal: return 1.00
        case .skinny: return 0.78
        }
    }

    private func applyPinballSquish(_ p: Pet, sx: CGFloat, sy: CGFloat) {
        p.pinball.scaleX = sx
        p.pinball.scaleY = sy
        p.pinball.scaleVelX = 0
        p.pinball.scaleVelY = 0
    }

    private func kickPinballSpin(_ p: Pet, impulse: CGFloat) {
        p.pinball.spinVelocity = clamp(p.pinball.spinVelocity * 0.35 + impulse, min: -42.0, max: 42.0)
    }

    private func spawnPinballSpeedLines(for p: Pet, count: Int, isGold: Bool) {
        let mag = hypot(p.vx, p.vy)
        guard mag > 1 else { return }
        let ux = p.vx / mag
        let uy = p.vy / mag
        let px = -uy
        let py = ux
        for _ in 0..<count {
            let lateral = CGFloat.random(in: -16...16)
            let backOffset = CGFloat.random(in: 8...22)
            let length = CGFloat.random(in: 16...34)
            let sx = p.cx - ux * backOffset + px * lateral
            let sy = p.cy - uy * backOffset + py * lateral
            let ex = sx - ux * length
            let ey = sy - uy * length
            let life = Double.random(in: 0.14...0.22)
            pinballSpeedLines.append(PinballSpeedLine(
                start: CGPoint(x: sx, y: sy),
                end: CGPoint(x: ex, y: ey),
                isGold: isGold,
                life: life,
                maxLife: life
            ))
        }
    }

    private func updatePinballHotBallAndTrails(_ airborne: [Pet], dt: Double, arena: CGRect) {
        let hotThreshold = pinballEffectiveMaxSpeed * 0.80
        let dangerThresholdY = arena.minY + arena.height * 0.30
        for p in airborne {
            let speed = hypot(p.vx, p.vy)
            let isHot = speed >= hotThreshold
            let wasParachute = (p.pinball.visualMode == .parachute)
            let isDanger = (p.y < dangerThresholdY && p.vy < -60 && p.pinball.cushionTimer <= 0)

            if p.pinball.cushionTimer > 0 {
                p.pinball.visualMode = .parachute
                p.pinball.parachuteSwayPhase += dt * 7.5
                p.pinball.spinVelocity *= max(0, 1 - CGFloat(dt) * 8.0)
                p.pinball.rollPhase = 0
                if p.pinball.cushionPuffCooldown <= 0 {
                    p.pinball.cushionPuffCooldown = 0.18
                    spawnPinballSparks(at: CGPoint(x: p.cx, y: p.cy - 6), count: 2, style: .cloud)
                }
            } else if isDanger {
                p.pinball.visualMode = .danger
                p.pinball.dangerTimer = max(p.pinball.dangerTimer, 0.15)
                p.pinball.spinVelocity = 0
                p.pinball.rollPhase = 0
                if p.pinball.dangerSweatCooldown <= 0 {
                    p.pinball.dangerSweatCooldown = 0.26
                    p.emit(.sweat, count: 1)
                }
            } else if p.pinball.tuckTimer > 0 {
                p.pinball.visualMode = .tucking
                p.pinball.rollPhase = 0
            } else if wasParachute {
                p.pinball.tuckTimer = 0.08
                p.pinball.visualMode = .tucking
                p.pinball.rollPhase = 0
            } else if p.pinball.boostTimer > 0 || isHot {
                p.pinball.visualMode = .boostBall
            } else {
                p.pinball.visualMode = .ball
            }

            // Discrete 4-phase 90° integer roll driven by angular velocity
            if p.pinball.visualMode == .ball || p.pinball.visualMode == .boostBall {
                let dir: CGFloat = p.vx >= 0 ? 1 : -1
                let mult: CGFloat = p.pinball.visualMode == .boostBall ? 2.5 : 1.0
                let targetSpin = dir * max(6.0, speed / 40.0) * mult
                p.pinball.spinVelocity += (targetSpin - p.pinball.spinVelocity) * min(1, CGFloat(dt) * 5.0)
                p.pinball.spinAngle += Double(p.pinball.spinVelocity) * dt
                let step = Int(floor(p.pinball.spinAngle / (.pi / 2)))
                p.pinball.rollPhase = ((step % 4) + 4) % 4
            }

            p.pinball.isHotBall = (p.pinball.visualMode == .boostBall)
            if p.pinball.visualMode == .boostBall {
                if abs(p.vx) > abs(p.vy) * 1.15 {
                    p.pinball.scaleX = max(p.pinball.scaleX, 1.12)
                    p.pinball.scaleY = min(p.pinball.scaleY, 0.90)
                } else if abs(p.vy) > abs(p.vx) * 1.15 {
                    p.pinball.scaleX = min(p.pinball.scaleX, 0.90)
                    p.pinball.scaleY = max(p.pinball.scaleY, 1.12)
                }
                p.pinball.trailSampleTimer -= dt
                if p.pinball.trailSampleTimer <= 0 {
                    p.pinball.trailSampleTimer = 0.028
                    p.pinball.trailTintToggle.toggle()
                    let tint: PinballTrailTint = p.pinball.trailTintToggle ? .gold : .coral
                    p.pinball.trail.append(PetPinballTrailSample(
                        center: CGPoint(x: p.cx, y: p.cy),
                        scaleX: p.pinball.scaleX,
                        scaleY: p.pinball.scaleY,
                        age: 0,
                        rollPhase: p.pinball.rollPhase,
                        mode: .boostBall,
                        tint: tint
                    ))
                    if p.pinball.trail.count > 4 {
                        p.pinball.trail.removeFirst(p.pinball.trail.count - 4)
                    }
                    if p.pinball.boostTimer > 0 {
                        spawnPinballSpeedLines(for: p, count: 1, isGold: p.pinball.trailTintToggle)
                    }
                }
            } else if p.pinball.visualMode == .parachute {
                p.pinball.trailSampleTimer -= dt
                if p.pinball.trailSampleTimer <= 0 {
                    p.pinball.trailSampleTimer = 0.055
                    p.pinball.trail.append(PetPinballTrailSample(
                        center: CGPoint(x: p.cx, y: p.cy),
                        scaleX: p.pinball.scaleX,
                        scaleY: p.pinball.scaleY,
                        age: 0,
                        rollPhase: 0,
                        mode: .parachute,
                        tint: .cyan
                    ))
                    if p.pinball.trail.count > 2 {
                        p.pinball.trail.removeFirst(p.pinball.trail.count - 2)
                    }
                }
            }
        }
    }

    func generateRandomizedPinballBumperBlueprints(for arena: CGRect) -> [PinballBumperBlueprint] {
        let targetCount = arena.width >= 1180 ? 10 : 8
        var kinds: [PinballBumperKind] = [.star, .star, .mushroom, .mushroom, .cloud, .cloud]
        while kinds.count < targetCount {
            kinds.append(PinballBumperKind.allCases.randomElement() ?? .cloud)
        }
        kinds.shuffle()

        // Difficulty-adaptive map mobility:
        // - Standard: mostly stationary map with only 1-2 gentle movers (clouds/stars first; mushrooms stay anchored)
        // - Tricky: balanced mixed map (~50% mobile, ~50% stationary landmarks)
        // - Master: high-dynamics map (~70-75% mobile, keeping 2-3 stationary anchors)
        let mobileQuota: Int = {
            switch pinballDifficulty {
            case .standard: return targetCount >= 10 ? 2 : 1
            case .tricky: return targetCount >= 10 ? 5 : 4
            case .master: return targetCount >= 10 ? 7 : 6
            }
        }()
        let ampScale: CGFloat = {
            switch pinballDifficulty {
            case .standard: return 0.75
            case .tricky: return 1.0
            case .master: return 1.15
            }
        }()

        // Prioritize clouds & stars for mobility on Standard; mix all kinds on Tricky/Master
        let preferredIndices: [Int] = {
            let cloudStar = kinds.indices.filter { kinds[$0] == .cloud || kinds[$0] == .star }.shuffled()
            let mushrooms = kinds.indices.filter { kinds[$0] == .mushroom }.shuffled()
            switch pinballDifficulty {
            case .standard:
                return cloudStar + mushrooms
            case .tricky, .master:
                return Array(kinds.indices).shuffled()
            }
        }()
        let mobileIndices = Set(preferredIndices.prefix(mobileQuota))

        let minSepX: CGFloat = arena.width >= 1180 ? 0.13 : 0.15
        let minSepY: CGFloat = 0.14
        var placed: [(rx: CGFloat, ry: CGFloat)] = []
        var blueprints: [PinballBumperBlueprint] = []

        for (idx, kind) in kinds.enumerated() {
            let radius: CGFloat = kind == .star ? 24 : 26
            var chosenRx = CGFloat.random(in: 0.14...0.86)
            var chosenRy = CGFloat.random(in: 0.36...0.84)

            for attempt in 0..<28 {
                let candRx = CGFloat.random(in: 0.13...0.87)
                let candRy: CGFloat = {
                    switch kind {
                    case .star: return CGFloat.random(in: 0.44...0.84)
                    case .mushroom: return CGFloat.random(in: 0.40...0.78)
                    case .cloud: return CGFloat.random(in: 0.36...0.82)
                    }
                }()
                let scale: CGFloat = attempt < 18 ? 1.0 : 0.72
                let tooClose = placed.contains { existing in
                    let dx = (candRx - existing.rx) / (minSepX * scale)
                    let dy = (candRy - existing.ry) / (minSepY * scale)
                    return hypot(dx, dy) < 1.0
                }
                if !tooClose {
                    chosenRx = candRx
                    chosenRy = candRy
                    break
                }
            }
            placed.append((chosenRx, chosenRy))

            let motion: PinballBumperMotion = {
                guard mobileIndices.contains(idx) else { return .stationary }
                switch kind {
                case .cloud:
                    return .horizontalDrift(
                        ampX: CGFloat.random(in: 42...88) * ampScale,
                        ampY: CGFloat.random(in: 6...12) * ampScale,
                        speed: Double.random(in: 0.55...0.95)
                    )
                case .star:
                    return .orbit(
                        ampX: CGFloat.random(in: 28...56) * ampScale,
                        ampY: CGFloat.random(in: 20...42) * ampScale,
                        speed: Double.random(in: 0.85...1.30),
                        figureEight: pinballDifficulty != .standard && Bool.random()
                    )
                case .mushroom:
                    return .verticalBob(
                        ampX: CGFloat.random(in: 0...36) * ampScale,
                        ampY: CGFloat.random(in: 18...40) * ampScale,
                        speed: Double.random(in: 0.70...1.15)
                    )
                }
            }()

            blueprints.append(PinballBumperBlueprint(
                id: "bumper_\(pinballSessionID)_\(idx)",
                kind: kind,
                rx: chosenRx,
                ry: chosenRy,
                radius: radius,
                motion: motion,
                initialPhase: Double.random(in: 0..<(2 * .pi)),
                initialDirection: Bool.random() ? 1 : -1
            ))
        }
        return blueprints
    }

    func syncPinballBumpersIfNeeded(force: Bool) {
        let arena = pinballArenaScreen
        guard !arena.isEmpty else { return }
        if force && pinballBumperBlueprints.isEmpty {
            pinballBumperBlueprints = generateRandomizedPinballBumperBlueprints(for: arena)
        }
        guard !pinballBumperBlueprints.isEmpty else { return }
        let obstacles = pinballArenaObstacles(in: arena)
        let prevByID = Dictionary(uniqueKeysWithValues: pinballBumpers.map { ($0.id, $0) })
        let clearance: CGFloat = 46
        let minX = arena.minX + 46
        let maxX = max(minX, arena.maxX - 46)
        let minY = pinballPaddleTopY + 72
        let maxY = max(minY, arena.maxY - 46)

        var nextBumpers: [PinballBumper] = []
        for spec in pinballBumperBlueprints {
            let anchor = CGPoint(
                x: clamp(arena.minX + arena.width * spec.rx, min: minX, max: maxX),
                y: clamp(arena.minY + arena.height * spec.ry, min: minY, max: maxY)
            )
            if !force, var existing = prevByID[spec.id] {
                existing.anchor = anchor
                let blocked = obstacles.contains { obs in
                    obs.collisionRect.insetBy(dx: -clearance, dy: -clearance).contains(existing.center)
                }
                if !blocked {
                    nextBumpers.append(existing)
                }
                continue
            }

            let offset = spec.motion.offset(at: spec.initialPhase)
            let startCenter = CGPoint(
                x: clamp(anchor.x + offset.x, min: arena.minX + spec.radius + 20, max: arena.maxX - spec.radius - 20),
                y: clamp(anchor.y + offset.y, min: minY, max: arena.maxY - spec.radius - 20)
            )
            let blockedByWindow = obstacles.contains { obs in
                obs.collisionRect.insetBy(dx: -clearance, dy: -clearance).contains(startCenter)
            }
            guard !blockedByWindow else { continue }
            nextBumpers.append(PinballBumper(
                id: spec.id,
                kind: spec.kind,
                center: startCenter,
                radius: spec.radius,
                anchor: anchor,
                motion: spec.motion,
                motionPhase: spec.initialPhase,
                motionDirection: spec.initialDirection
            ))
        }
        pinballBumpers = nextBumpers
    }

    private func updatePinballBumpers(dt: Double, arena: CGRect) {
        guard !pinballBumpers.isEmpty, dt > 0 else { return }
        let obstacles = pinballArenaObstacles(in: arena)
        let speedMul: Double = {
            switch pinballDifficulty {
            case .standard: return 1.0
            case .tricky: return 1.15
            case .master: return 1.30
            }
        }()
        let floorLimit = pinballPaddleTopY + 72

        for i in pinballBumpers.indices {
            let motion = pinballBumpers[i].motion
            let baseSpeed = motion.angularSpeed
            guard baseSpeed > 0 else { continue }

            let r = pinballBumpers[i].radius
            let nextPhase = pinballBumpers[i].motionPhase + baseSpeed * pinballBumpers[i].motionDirection * speedMul * dt
            let offset = motion.offset(at: nextPhase)
            let rawNext = CGPoint(x: pinballBumpers[i].anchor.x + offset.x, y: pinballBumpers[i].anchor.y + offset.y)
            let clampedNext = CGPoint(
                x: clamp(rawNext.x, min: arena.minX + r + 20, max: arena.maxX - r - 20),
                y: clamp(rawNext.y, min: floorLimit, max: arena.maxY - r - 20)
            )

            let hitsWindow = obstacles.contains { obs in
                obs.collisionRect.insetBy(dx: -(r + 12), dy: -(r + 12)).contains(clampedNext)
            }
            var hitsOtherBumper = false
            if !hitsWindow {
                for j in pinballBumpers.indices where j != i {
                    let other = pinballBumpers[j]
                    if hypot(clampedNext.x - other.center.x, clampedNext.y - other.center.y) < r + other.radius + 14 {
                        hitsOtherBumper = true
                        break
                    }
                }
            }

            if hitsWindow || hitsOtherBumper {
                pinballBumpers[i].motionDirection *= -1
            } else {
                pinballBumpers[i].motionPhase = nextPhase
                pinballBumpers[i].center = clampedNext
            }
        }
    }

    private func spawnPinballSparks(at pt: CGPoint, count: Int, style: PinballSparkStyle) {
        for _ in 0..<count {
            let angle = CGFloat.random(in: 0..<(2 * .pi))
            let spd = style == .cloud ? CGFloat.random(in: 45...135) : CGFloat.random(in: 90...240)
            let life = style == .cloud ? 0.44 : 0.34
            pinballSparks.append(PinballSpark(
                x: pt.x,
                y: pt.y,
                vx: cos(angle) * spd,
                vy: sin(angle) * spd + (style == .cloud ? 18 : 40),
                life: life,
                maxLife: life,
                style: style
            ))
        }
    }

    private func addPinballCombo(_ delta: Int) {
        guard delta > 0 else { return }
        pinballCombo += delta
        pinballMaxCombo = max(pinballMaxCombo, pinballCombo)
        guard pinballMode == .lastPaw, pinballPhase == .playing else { return }
        let hasDropped = pets.contains { $0.pinball.sessionID == pinballSessionID && $0.pinball.phase == .dropped }
        guard hasDropped else {
            pinballReviveComboProgress = 0
            return
        }
        pinballReviveComboProgress += delta
        while pinballReviveComboProgress >= Self.pinballReviveComboTarget {
            if reviveDroppedPinballPet(in: pinballArenaScreen) {
                pinballReviveComboProgress -= Self.pinballReviveComboTarget
            } else {
                pinballReviveComboProgress = 0
                break
            }
        }
    }

    @discardableResult
    func reviveDroppedPinballPet(in arena: CGRect) -> Bool {
        guard !arena.isEmpty,
              let target = pets.first(where: { $0.pinball.sessionID == pinballSessionID && $0.pinball.phase == .dropped }) else {
            return false
        }
        target.pinball.phase = .airborne
        target.pinball.paddleCooldown = 0.20
        target.pinball.windowIgnoreTimer = 0.08
        target.pinball.cushionTimer = 0
        target.pinball.dangerTimer = 0
        target.pinball.happyTimer = 0.9
        target.pinball.tuckTimer = 0.14
        target.pinball.boostTimer = 0.45
        target.pinball.visualMode = .tucking
        target.pinball.recentBounces.removeAll(keepingCapacity: true)
        target.surface = .floor
        target.standingOn = nil
        target.windowGrip = nil
        target.edgeLeap = nil
        target.x = clamp(target.x, min: arena.minX + 12, max: arena.maxX - target.w - 12)
        target.y = pinballPaddleTopY + 12
        let dirX: CGFloat = target.cx < arena.midX ? 1 : -1
        let launchVy = max(pinballPaddleBounceVy * 0.96, pinballDifficulty.launchSpeed * 1.15)
        target.vx = dirX * max(170, arena.width * 0.16)
        target.vy = launchVy
        target.facing = dirX
        target.pinball.scaleX = 0.78
        target.pinball.scaleY = 1.28
        target.pinball.spinVelocity = dirX * 22.0
        target.hearts(3)
        target.say(L10n.tr("满血复活!!", en: "Revived!!", ja: "復活したよ!!"), 1.6)
        spawnPinballSparks(at: CGPoint(x: target.cx, y: target.cy), count: 10, style: .gold)
        SoundEffectsManager.shared.play(.pinballWaveIn)
        pinballRevives += 1
        return true
    }

    private func handlePinballPetFloorDrop(_ p: Pet, arena: CGRect) {
        guard pinballPhase == .playing else { return }
        if pinballMode == .allHands {
            finishPetPinballRound(droppedPet: p)
            return
        }

        // Last Paw Standing: drop this pet onto the floor; continue if any participant is still alive
        p.pinball.phase = .dropped
        p.pinball.trail.removeAll(keepingCapacity: true)
        p.pinball.isHotBall = false
        p.pinball.scaleX = 1
        p.pinball.scaleY = 1
        p.surface = .floor
        p.x = clamp(p.x, min: arena.minX + 6, max: arena.maxX - p.w - 6)
        p.y = arena.minY
        p.vx = 0
        p.vy = 0
        p.state = .idle
        p.activity = .idle
        p.stateTimer = 2.0
        p.petSquish = 0.42
        p.petSquishVel = 2.2
        p.emit(.sweat, count: 3)
        pinballHadElimination = true

        let remainingInPlay = pets.filter {
            $0.pinball.sessionID == pinballSessionID
                && ($0.pinball.phase == .airborne || $0.pinball.phase == .telegraph)
        }
        if remainingInPlay.isEmpty {
            finishPetPinballRound(droppedPet: p)
        } else {
            p.say(L10n.tr("先着陆啦，等连击救我~", en: "Landed! Revive me with combos~", ja: "着地しちゃった、コンボで助けて~"), 2.0)
            SoundEffectsManager.shared.play(.pinballCloudSlow)
        }
    }

    func finishPetPinballRound(droppedPet: Pet) {
        guard pinballPhase == .playing else { return }
        pinballPhase = .summary
        pinballTelegraph = nil
        SoundEffectsManager.shared.play(.pinballGameOver)

        let arena = pinballArenaScreen
        let participants = pets.filter { $0.pinball.sessionID == pinballSessionID && $0.pinball.phase != .none }
        var participations: [PetPinballPetParticipation] = []

        for p in participants {
            let phase = p.pinball.phase
            let isFinalDrop = (p === droppedPet)
            let isDropped = isFinalDrop || phase == .dropped
            participations.append(PetPinballPetParticipation(
                petID: p.def.id,
                airborneSeconds: p.pinball.airborneSeconds,
                windowHits: p.pinball.windowHits,
                petCollisions: p.pinball.petCollisions,
                paddleSaves: p.pinball.paddleSaves,
                dropped: isDropped
            ))
            p.pinball.trail.removeAll(keepingCapacity: true)
            p.pinball.isHotBall = false
            p.pinball.scaleX = 1
            p.pinball.scaleY = 1
            if isFinalDrop {
                p.pinball.phase = .dropped
                p.surface = .floor
                p.x = clamp(p.x, min: arena.minX + 6, max: arena.maxX - p.w - 6)
                p.y = arena.minY
                p.vx = 0
                p.vy = 0
                p.state = .idle
                p.activity = .idle
                p.stateTimer = 2.0
                p.petSquish = 0.42
                p.petSquishVel = 2.2
                p.emit(.sweat, count: 3)
                p.say(L10n.tr("哎哟着陆了~", en: "Oops, landed~", ja: "あいたた着地~"), 2.4)
            } else if phase == .airborne || phase == .telegraph {
                p.pinball.phase = .none
                p.surface = .floor
                p.x = clamp(p.x, min: arena.minX + 6, max: arena.maxX - p.w - 6)
                p.vx *= 0.28
                p.vy = min(p.vy, 110)
                if p.y > arena.minY + 4 {
                    startFall(p)
                } else {
                    p.y = arena.minY
                    p.state = .idle
                    p.activity = .idle
                    p.stateTimer = 1.6
                }
            } else if phase == .dropped {
                p.surface = .floor
                p.y = arena.minY
            } else {
                p.pinball.reset()
            }
        }

        let survival = max(0.1, pinballElapsed)
        if let store = miniGameRecords {
            pinballLastRecord = store.recordPetPinballRound(
                mode: pinballMode,
                difficulty: pinballDifficulty,
                totalPets: participants.count,
                peakAirbornePets: max(1, pinballPeakAirborne),
                fullAirborneSeconds: pinballFullAirborneSeconds,
                survivalSeconds: survival,
                maxCombo: pinballMaxCombo,
                windowHits: pinballWindowHits,
                petCollisions: pinballPetCollisions,
                clutchSaves: pinballClutchSaves,
                revives: pinballRevives,
                lastStandingSeconds: pinballLastStandingSeconds,
                droppedPetID: droppedPet.def.id,
                participations: participations
            )
            onPetPinballRecordSaved?()
        } else {
            pinballLastRecord = PetPinballRoundRecord(
                id: UUID(),
                playedAt: Date(),
                mode: pinballMode,
                difficulty: pinballDifficulty,
                totalPets: participants.count,
                peakAirbornePets: max(1, pinballPeakAirborne),
                survivalSeconds: survival,
                maxCombo: pinballMaxCombo,
                windowHits: pinballWindowHits,
                petCollisions: pinballPetCollisions,
                clutchSaves: pinballClutchSaves,
                revives: pinballRevives,
                lastStandingSeconds: pinballLastStandingSeconds,
                grade: survival >= 45 ? .s : (survival >= 28 ? .a : (survival >= 15 ? .b : .c)),
                mvpPetID: nil,
                droppedPetID: droppedPet.def.id,
                isNewBest: false
            )
        }

        recordEvent(.petPinballEnded(survivalSeconds: survival, peakAirborne: pinballPeakAirborne, total: participants.count))
    }

    // MARK: - HUD & Summary Interaction

    func updatePetPinballHover(at pt: CGPoint) -> Bool {
        guard isPetPinballActive else { return false }
        let arena = pinballArenaScreen
        guard !arena.isEmpty, let snap = PetPinballRenderSnapshot(world: self, screen: arena) else { return false }

        if snap.hudExitRect.insetBy(dx: -4, dy: -4).contains(pt) {
            hoveredPinballHudExit = true
            return true
        }
        if snap.hudHelpRect.insetBy(dx: -4, dy: -4).contains(pt) {
            hoveredPinballHudHelp = true
            return true
        }
        if pinballPhase == .summary {
            hoveredPinballSummaryCard = snap.summaryCardRect?.contains(pt) ?? false
            if let r = snap.switchModeRect, r.contains(pt) {
                hoveredPinballSummaryAction = .switchMode
                return true
            }
            if let r = snap.playAgainRect, r.contains(pt) {
                hoveredPinballSummaryAction = .playAgain
                return true
            }
            if let r = snap.exitRect, r.contains(pt) {
                hoveredPinballSummaryAction = .exit
                return true
            }
            return hoveredPinballSummaryCard
        }
        return false
    }

    private func clamp(_ value: CGFloat, min minVal: CGFloat, max maxVal: CGFloat) -> CGFloat {
        Swift.max(minVal, Swift.min(maxVal, value))
    }
}
