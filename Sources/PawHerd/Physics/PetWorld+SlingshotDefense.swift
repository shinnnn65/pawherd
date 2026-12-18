import AppKit

enum SlingshotDefensePhase: Equatable {
    case idle
    case intro
    case playing
    case summary
}

enum SlingshotSummaryAction: Equatable {
    case playAgain
    case exit
}

enum SlingshotPetPhase: Equatable {
    case none
    case queued
    case loaded
    case aiming
    case flying
    case dizzy
    case returning
}

struct PetSlingshotState {
    var sessionID: Int = 0
    var phase: SlingshotPetPhase = .none
    var specialUsed: Bool = false
    var isSlamming: Bool = false
    var pierceRemaining: Int = 0
    var hitMonsterIDs: Set<Int> = []
    var rollPhase: Int = 0
    var spinAngle: Double = 0
    var spinVelocity: CGFloat = 0
    var scaleX: CGFloat = 1
    var scaleY: CGFloat = 1
    var scaleVelX: CGFloat = 0
    var scaleVelY: CGFloat = 0
    var dizzyTimer: Double = 0
    var dustTimer: Double = 0
    var isFullCharge: Bool = false
    var boostTimer: Double = 0
    var bounceCount: Int = 0
    var launches: Int = 0
    var hits: Int = 0
    var kills: Int = 0
    var specialsUsed: Int = 0
    var armorShatters: Int = 0

    mutating func advanceRoll(dt: Double, speed: CGFloat) {
        spinAngle += speed * dt
        rollPhase = Int(floor(spinAngle / (.pi / 2))) & 3
    }

    mutating func reset() {
        sessionID = 0
        phase = .none
        specialUsed = false
        isSlamming = false
        pierceRemaining = 0
        hitMonsterIDs.removeAll(keepingCapacity: true)
        rollPhase = 0
        spinAngle = 0
        spinVelocity = 0
        scaleX = 1
        scaleY = 1
        scaleVelX = 0
        scaleVelY = 0
        dizzyTimer = 0
        dustTimer = 0
        isFullCharge = false
        boostTimer = 0
        bounceCount = 0
        launches = 0
        hits = 0
        kills = 0
        specialsUsed = 0
        armorShatters = 0
    }
}

struct SlingshotMonster: Identifiable {
    let id: Int
    let kind: SlingshotMonsterKind
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var width: CGFloat
    var height: CGFloat
    var hp: Int
    var maxHp: Int
    var armorHp: Int
    var fromLeft: Bool
    var animTimer: Double = 0
    var hitFlashTimer: Double = 0
    var isGliding: Bool = false
    var isFalling: Bool = false
    var isKnockedOut: Bool = false
    var knockoutSpin: Double = 0
    var hasStolenSnack: Bool = false
    var bobPhase: Double = 0
    var targetY: CGFloat = 0

    var cx: CGFloat { x + width * 0.5 }
    var cy: CGFloat { y + height * 0.5 }
    var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
    var radius: CGFloat { max(width, height) * 0.44 }

    var animState: SlingshotMonsterAnimState {
        if isKnockedOut { return .knockout }
        let frame = Int(floor(animTimer * 6.5)) % 2
        switch kind {
        case .grunt:
            return .walk(frame: frame)
        case .bucket:
            if armorHp >= 2 { return .walk(frame: frame) }
            if armorHp == 1 { return .cracked(frame: frame) }
            return .exposed(frame: frame)
        case .balloon:
            return isFalling ? .fall(frame: frame) : .walk(frame: frame)
        case .runner:
            return isGliding ? .glide(frame: frame) : .walk(frame: frame)
        case .supply:
            return .walk(frame: frame)
        }
    }

    /// Faces right when moving right (`vx > 0`), left when moving left.
    var facingRight: Bool {
        if abs(vx) > 2 { return vx > 0 }
        return fromLeft
    }
}

struct SlingshotDebris: Identifiable {
    let id: Int
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var rotPhase: Int = 0
    var rotTimer: Double = 0
    var life: Double
    let maxLife: Double
}

struct SlingshotEdgeWarning: Identifiable {
    let id: Int
    let fromLeft: Bool
    let y: CGFloat
    let kind: SlingshotMonsterKind
    var remaining: Double
    let duration: Double
    let spawnFromWindowTop: CGPoint?
}

struct SlingshotMiniProjectile: Identifiable {
    let id: Int
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var life: Double
    let fromFallback: Bool
    let isFrenzyPowered: Bool
    var ownerPetID: String? = nil
    var hitMonsterIDs: Set<Int> = []
}

struct SlingshotLaunchPuff {
    let x: CGFloat
    let y: CGFloat
    var elapsed: Double = 0
    let duration: Double = 0.24
}

struct SlingshotPopRing {
    let x: CGFloat
    let y: CGFloat
    var elapsed: Double = 0
    let duration: Double = 0.26
}

struct SlingshotShockwave {
    let x: CGFloat
    let y: CGFloat
    var elapsed: Double = 0
    let duration: Double = 0.36
}

struct SlingshotDustPuff {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var life: Double
    let maxLife: Double
}

struct SlingshotSpeedLine {
    let start: CGPoint
    let end: CGPoint
    let isGold: Bool
    var life: Double
    let maxLife: Double
}

struct SlingshotFloatingText {
    var x: CGFloat
    var y: CGFloat
    var vy: CGFloat
    let text: String
    let colorHex: String
    var life: Double
    let maxLife: Double
}

struct SlingshotRoundSummary {
    let score: Int
    let kills: Int
    let maxCombo: Int
    let survivedSeconds: Double
    let bestScore: Int
    let isNewBest: Bool
    let grade: String
}

/// Shared render snapshot for Slingshot Defense consumed by desktop overlay renderers.
struct SlingshotDefenseRenderSnapshot {
    let phase: SlingshotDefensePhase
    let theme: SlingshotTheme
    let arenaScreen: CGRect
    let cabinShakeOffsetX: CGFloat
    let slingshotOrigin: CGPoint
    let pullDirectionX: CGFloat
    let leftForkGlobal: CGPoint
    let rightForkGlobal: CGPoint
    let pouchGlobal: CGPoint?
    let chargeRatio: CGFloat
    let reboundPhase: CGFloat?
    let trajectoryPoints: [CGPoint]
    let monsters: [SlingshotMonster]
    let debris: [SlingshotDebris]
    let warnings: [SlingshotEdgeWarning]
    let miniProjectiles: [SlingshotMiniProjectile]
    let launchPuffs: [SlingshotLaunchPuff]
    let popRings: [SlingshotPopRing]
    let shockwaves: [SlingshotShockwave]
    let dustPuffs: [SlingshotDustPuff]
    let speedLines: [SlingshotSpeedLine]
    let floatingTexts: [SlingshotFloatingText]
    let dizzyPetPoints: [CGPoint]
    let snacksRemaining: Int
    let maxSnacks: Int
    let snackHudOrigin: CGPoint
    let frenzyActive: Bool
    let hudText: String
    let hudRect: CGRect
    let hudHelpRect: CGRect
    let hudExitRect: CGRect
    let hudExitLabel: String
    let summaryCardRect: CGRect?
    let playAgainRect: CGRect?
    let exitRect: CGRect?
    let summaryTitle: String
    let summaryDetail: String
    let summaryHighlightLine: String

    init?(world: PetWorld, screen: CGRect) {
        guard world.isSlingshotDefenseActive, world.slingshotPhase != .idle else { return nil }
        let arena = world.slingshotArenaScreen
        guard !arena.isEmpty else { return nil }
        guard screen.contains(CGPoint(x: arena.midX, y: arena.midY)) else { return nil }

        phase = world.slingshotPhase
        theme = world.slingshotTheme
        arenaScreen = arena

        if world.slingshotCabinShakeTimer > 0 {
            let phaseOsc = sin(world.t * 90.0)
            cabinShakeOffsetX = (phaseOsc >= 0 ? 2.0 : -2.0)
        } else {
            cabinShakeOffsetX = 0
        }

        let mount = world.slingshotMountOrigin
        let ssSize = SlingshotDefenseArtwork.spriteSize(for: SlingshotDefenseArtwork.slingshotRestRows)
        slingshotOrigin = CGPoint(x: (mount.x - ssSize.width * 0.5 + cabinShakeOffsetX).rounded(), y: mount.y.rounded())

        let pullVec = world.slingshotAiming ? world.slingshotPullVector : .zero
        pullDirectionX = pullVec.dx / max(1, PetWorld.slingshotMaxPull)
        let forks = SlingshotDefenseArtwork.slingshotForkAnchors(pullDirectionX: pullDirectionX)
        let px = SlingshotDefenseArtwork.spritePixel
        let rowsH = CGFloat(SlingshotDefenseArtwork.slingshotRestRows.count)
        leftForkGlobal = CGPoint(
            x: slingshotOrigin.x + forks.left.x * px,
            y: slingshotOrigin.y + (rowsH - forks.left.y) * px
        )
        rightForkGlobal = CGPoint(
            x: slingshotOrigin.x + forks.right.x * px,
            y: slingshotOrigin.y + (rowsH - forks.right.y) * px
        )

        if world.slingshotAiming {
            pouchGlobal = world.slingshotPouchCenter
            chargeRatio = min(1, hypot(pullVec.dx, pullVec.dy) / PetWorld.slingshotMaxPull)
            reboundPhase = nil
            trajectoryPoints = world.computeSlingshotTrajectoryPoints(from: world.slingshotPouchCenter, pullVector: pullVec)
        } else {
            pouchGlobal = nil
            chargeRatio = 0
            if world.slingshotReboundTimer > 0 {
                reboundPhase = CGFloat(1.0 - world.slingshotReboundTimer / PetWorld.slingshotReboundDuration)
            } else {
                reboundPhase = nil
            }
            trajectoryPoints = []
        }

        monsters = world.slingshotMonsters
        debris = world.slingshotDebris
        warnings = world.slingshotWarnings
        miniProjectiles = world.slingshotMiniProjectiles
        launchPuffs = world.slingshotLaunchPuffs
        popRings = world.slingshotPopRings
        shockwaves = world.slingshotShockwaves
        dustPuffs = world.slingshotDustPuffs
        speedLines = world.slingshotSpeedLines
        floatingTexts = world.slingshotFloatingTexts
        dizzyPetPoints = world.pets.compactMap { p in
            guard !p.inNest, p.slingshot.sessionID == world.slingshotSessionID, p.slingshot.phase == .dizzy else { return nil }
            return CGPoint(x: p.cx, y: p.top + 8)
        }

        snacksRemaining = world.slingshotSnacks
        maxSnacks = PetWorld.slingshotMaxSnacks
        snackHudOrigin = CGPoint(x: (world.nestPos.x + world.nestW * 0.5 + cabinShakeOffsetX).rounded(), y: (world.nestPos.y + world.nestH + ssSize.height + 22).rounded())
        frenzyActive = world.slingshotFrenzyTimer > 0

        switch world.slingshotPhase {
        case .idle:
            return nil
        case .intro:
            let sideTag = L10n.tr("拖动团子 · ⌥ 任意处拖拽 / 单击特技", en: "Drag the pet · ⌥ Drag anywhere / Click for special", ja: "ペットを引く · ⌥ どこでもドラッグ / クリックで特技")
            hudText = L10n.tr(
                "🎯 弹弓守卫 · \(sideTag)",
                en: "🎯 Slingshot Defense · \(sideTag)",
                ja: "🎯 パチンコ防衛 · \(sideTag)"
            )
        case .playing:
            let comboText = world.slingshotCombo >= 2
                ? L10n.tr(" · 连击 x\(world.slingshotCombo)", en: " · Combo x\(world.slingshotCombo)", ja: " · コンボ x\(world.slingshotCombo)")
                : ""
            let frenzyText = frenzyActive
                ? L10n.tr(String(format: " · 🔥狂热 %.1fs", world.slingshotFrenzyTimer), en: String(format: " · 🔥Frenzy %.1fs", world.slingshotFrenzyTimer), ja: String(format: " · 🔥フィーバー %.1fs", world.slingshotFrenzyTimer))
                : ""
            hudText = L10n.tr(
                "🎯 \(world.slingshotScore)分 · 击退 \(world.slingshotKills) · 零食 \(world.slingshotSnacks)/\(PetWorld.slingshotMaxSnacks)\(comboText)\(frenzyText)",
                en: "🎯 \(world.slingshotScore) pts · KO \(world.slingshotKills) · Snacks \(world.slingshotSnacks)/\(PetWorld.slingshotMaxSnacks)\(comboText)\(frenzyText)",
                ja: "🎯 \(world.slingshotScore)点 · 撃退 \(world.slingshotKills) · おやつ \(world.slingshotSnacks)/\(PetWorld.slingshotMaxSnacks)\(comboText)\(frenzyText)"
            )
        case .summary:
            if let rec = world.slingshotLastSummary {
                hudText = L10n.tr(
                    "🎯 弹弓守卫结算 · \(rec.score)分 · 击退 \(rec.kills) · 评级 \(rec.grade)",
                    en: "🎯 Slingshot Summary · \(rec.score) pts · KO \(rec.kills) · Grade \(rec.grade)",
                    ja: "🎯 パチンコ防衛結果 · \(rec.score)点 · 撃退 \(rec.kills) · ランク \(rec.grade)"
                )
            } else {
                hudText = L10n.tr("🎯 弹弓守卫结算", en: "🎯 Slingshot Summary", ja: "🎯 パチンコ防衛結果")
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

        if world.slingshotPhase == .summary {
            let card = SlingshotDefenseArtwork.summaryCardRect(in: arena)
            summaryCardRect = card
            playAgainRect = SlingshotDefenseArtwork.summaryPlayAgainRect(card: card)
            exitRect = SlingshotDefenseArtwork.summaryExitRect(card: card)
            if let rec = world.slingshotLastSummary {
                let bestTag = rec.isNewBest ? " · NEW BEST!" : ""
                summaryTitle = L10n.tr(
                    "🎯 守卫结束 · \(rec.score)分 [\(rec.grade)级]\(bestTag)",
                    en: "🎯 Defense Over · \(rec.score) pts [Grade \(rec.grade)]\(bestTag)",
                    ja: "🎯 防衛終了 · \(rec.score)点 [ランク\(rec.grade)]\(bestTag)"
                )
                summaryDetail = L10n.tr(
                    String(format: "击退 %d 只 · 最高连击 x%d · 坚持 %.1fs · 最高分 %d", rec.kills, rec.maxCombo, rec.survivedSeconds, rec.bestScore),
                    en: String(format: "KO %d · Max Combo x%d · Time %.1fs · Best %d", rec.kills, rec.maxCombo, rec.survivedSeconds, rec.bestScore),
                    ja: String(format: "撃退 %d · 最大コンボ x%d · 時間 %.1fs · 最高 %d", rec.kills, rec.maxCombo, rec.survivedSeconds, rec.bestScore)
                )
            } else {
                summaryTitle = L10n.tr("🎯 弹弓守卫结算", en: "🎯 Slingshot Summary", ja: "🎯 パチンコ防衛結果")
                summaryDetail = ""
            }
            summaryHighlightLine = L10n.tr(
                "⌥ + 单击触发空中特技 · Enter 再玩 / Esc 退出",
                en: "⌥ + Click for mid-air special · Enter: Retry / Esc: Exit",
                ja: "⌥ + クリックで空中特技 · Enter 再戦 / Esc 終了"
            )
        } else {
            summaryCardRect = nil
            playAgainRect = nil
            exitRect = nil
            summaryTitle = ""
            summaryDetail = ""
            summaryHighlightLine = ""
        }
    }
}

extension PetWorld {

    static let slingshotMaxSnacks = 3
    static let slingshotMaxPull: CGFloat = 64
    static let slingshotMinPull: CGFloat = 7
    static let slingshotGravity: CGFloat = 1180
    static let slingshotReboundDuration: Double = 0.12
    static let slingshotBestScoreKey = "pawherd.slingshot.bestScore"

    var slingshotTheme: SlingshotTheme {
        AppearanceManager.shared.worldTheme == .christmas ? .snow : .sunny
    }

    var slingshotMountOrigin: CGPoint {
        CGPoint(x: nestPos.x + nestW * 0.5, y: nestPos.y + nestH - 4)
    }

    var slingshotForkCenter: CGPoint {
        let ssSize = SlingshotDefenseArtwork.spriteSize(for: SlingshotDefenseArtwork.slingshotRestRows)
        return CGPoint(x: slingshotMountOrigin.x, y: slingshotMountOrigin.y + ssSize.height - 6)
    }

    /// Adaptive spawning sides based on cabin horizontal position within the arena screen.
    func slingshotSpawnSides(cabinCenterX: CGFloat, arena: CGRect) -> (left: Bool, right: Bool) {
        let ratio = (cabinCenterX - arena.minX) / max(1, arena.width)
        if ratio > 0.68 {
            return (true, false)
        } else if ratio < 0.32 {
            return (false, true)
        }
        return (true, true)
    }

    func toggleSlingshotDefense() {
        if isSlingshotDefenseActive {
            stopSlingshotDefense()
        } else {
            startSlingshotDefense()
        }
    }

    func startSlingshotDefense() {
        if isLaserActive { stopLaserPointer() }
        if isHideAndSeekActive { stopHideAndSeek() }
        if isPetPinballActive { stopPetPinball() }

        if activePets.isEmpty && !pets.isEmpty {
            let cap = maxDesktopPets ?? pets.count
            for p in pets.prefix(max(1, min(cap, pets.count))) {
                spawnOnDesktop(p, nearNest: false)
            }
        }
        guard !activePets.isEmpty else {
            showNestToast(L10n.tr(
                "先让几只伙伴出来溜达再玩弹弓守卫吧~",
                en: "Send a few pets out to play Slingshot Defense~",
                ja: "先にお出かけ中のペットを増やしてから遊ぼう~"
            ), duration: 2.6)
            return
        }

        let arena = screenContaining(nestPos)
        guard arena.width >= 320, arena.height >= 240 else { return }

        activeToy = .slingshotDefense
        isMiniGameGuidePaused = false
        hoveredSlingshotHudHelp = false
        pressedSlingshotHudHelp = false
        slingshotSessionID += 1
        slingshotArenaScreen = arena
        slingshotPhase = .intro
        slingshotElapsed = 0
        slingshotIntroTimer = 0.75
        slingshotScore = 0
        slingshotKills = 0
        slingshotCombo = 0
        slingshotMaxCombo = 0
        slingshotSnacks = Self.slingshotMaxSnacks
        slingshotSpawnTimer = 0.6
        slingshotSupplyTimer = 20.0
        slingshotFrenzyTimer = 0
        slingshotHitstopTimer = 0
        slingshotCabinShakeTimer = 0
        slingshotReboundTimer = 0
        slingshotNextEntityID = 1
        slingshotAiming = false
        slingshotAimStartPt = .zero
        slingshotPullVector = .zero
        slingshotAimingPetID = nil
        slingshotBucketShatters = 0
        slingshotBalloonCrushes = 0
        slingshotSuppliesPopped = 0
        slingshotSpecialsUsed = 0
        let initialSides = slingshotSpawnSides(cabinCenterX: nestPos.x + nestW * 0.5, arena: arena)
        slingshotDualSideRound = initialSides.left && initialSides.right
        slingshotLastRecord = nil
        slingshotLastSummary = nil
        slingshotMonsters.removeAll(keepingCapacity: true)
        slingshotDebris.removeAll(keepingCapacity: true)
        slingshotWarnings.removeAll(keepingCapacity: true)
        slingshotMiniProjectiles.removeAll(keepingCapacity: true)
        slingshotLaunchPuffs.removeAll(keepingCapacity: true)
        slingshotPopRings.removeAll(keepingCapacity: true)
        slingshotShockwaves.removeAll(keepingCapacity: true)
        slingshotDustPuffs.removeAll(keepingCapacity: true)
        slingshotSpeedLines.removeAll(keepingCapacity: true)
        slingshotFloatingTexts.removeAll(keepingCapacity: true)
        hoveredSlingshotAim = false
        hoveredSlingshotHudExit = false
        pressedSlingshotHudExit = false
        hoveredSlingshotSummaryCard = false
        hoveredSlingshotSummaryAction = nil
        pressedSlingshotSummaryAction = nil
        hoveredExitToyButton = false
        pressedExitToyButton = false
        nestExpanded = false
        if radialMenuOpen { closeRadialMenu() }

        triggerWindowSyncBurst(duration: 1.5)
        refreshWindowGeometry(for: activePets)

        for p in pets {
            p.slingshot.reset()
        }

        let participants = Array(activePets.prefix(6))
        slingshotParticipantIDs = participants.map(\.def.id)
        for (idx, p) in participants.enumerated() {
            p.resetPetting()
            endWeatherPlay(p)
            p.standingOn = nil
            p.windowGrip = nil
            p.edgeLeap = nil
            p.surface = .floor
            p.vx = 0
            p.vy = 0
            p.slingshot.sessionID = slingshotSessionID
            placeQueuedSlingshotPet(p, queueIndex: idx)
        }

        SoundEffectsManager.shared.play(.pinballStart)
        recordEvent(.toyStarted("slingshotDefense"))
        onActiveToyChanged?()
        maybeAutoShowMiniGameGuide(for: .slingshotDefense)
    }

    func stopSlingshotDefense() {
        guard isSlingshotDefenseActive else { return }
        activeToy = nil
        isMiniGameGuidePaused = false
        hoveredSlingshotHudHelp = false
        pressedSlingshotHudHelp = false
        slingshotPhase = .idle
        slingshotAiming = false
        slingshotAimingPetID = nil
        slingshotPullVector = .zero
        slingshotMonsters.removeAll(keepingCapacity: true)
        slingshotDebris.removeAll(keepingCapacity: true)
        slingshotWarnings.removeAll(keepingCapacity: true)
        slingshotMiniProjectiles.removeAll(keepingCapacity: true)
        slingshotLaunchPuffs.removeAll(keepingCapacity: true)
        slingshotPopRings.removeAll(keepingCapacity: true)
        slingshotShockwaves.removeAll(keepingCapacity: true)
        slingshotDustPuffs.removeAll(keepingCapacity: true)
        slingshotSpeedLines.removeAll(keepingCapacity: true)
        slingshotFloatingTexts.removeAll(keepingCapacity: true)
        slingshotLastSummary = nil
        hoveredSlingshotAim = false
        hoveredSlingshotHudExit = false
        pressedSlingshotHudExit = false
        hoveredSlingshotSummaryCard = false
        hoveredSlingshotSummaryAction = nil
        pressedSlingshotSummaryAction = nil
        hoveredExitToyButton = false
        pressedExitToyButton = false

        for p in pets {
            let wasParticipating = p.slingshot.phase != .none && !p.inNest
            p.slingshot.reset()
            if wasParticipating {
                let s = screenContaining(CGPoint(x: p.cx, y: p.cy))
                p.windowGrip = nil
                p.edgeLeap = nil
                p.surface = .floor
                p.x = min(max(s.minX + 6, p.x), s.maxX - p.w - 6)
                if p.y <= s.minY + 4 {
                    p.y = s.minY
                    p.vx = 0
                    p.vy = 0
                    p.state = .idle
                    p.activity = .idle
                    p.stateTimer = .random(in: 0.6...1.4)
                } else {
                    p.vx *= 0.25
                    p.vy = min(p.vy, 80)
                    startFall(p)
                }
            }
        }

        recordEvent(.toyEnded("slingshotDefense"))
        onActiveToyChanged?()
    }

    // MARK: - Queue Placement & Ballistic Trajectory

    private func placeQueuedSlingshotPet(_ p: Pet, queueIndex: Int) {
        let fork = slingshotForkCenter
        p.slingshot.phase = queueIndex == 0 ? .loaded : .queued
        if queueIndex == 0 {
            p.x = fork.x - p.w * 0.5
            p.y = fork.y - p.h * 0.5
        } else {
            let side: CGFloat = (nestPos.x + nestW * 0.5) > slingshotArenaScreen.midX ? 1 : -1
            let offsetX = side * (CGFloat(queueIndex) * 26.0 + 18.0)
            p.x = min(max(slingshotArenaScreen.minX + 6, nestPos.x + nestW * 0.5 + offsetX - p.w * 0.5), slingshotArenaScreen.maxX - p.w - 6)
            p.y = slingshotArenaScreen.minY
        }
        p.facing = (nestPos.x + nestW * 0.5) > slingshotArenaScreen.midX ? -1 : 1
        p.state = .idle
        p.activity = .idle
    }

    // Keep the pouch on screen even when a drag starts far from the cabin.
    var slingshotPouchCenter: CGPoint {
        let bounds = slingshotArenaScreen.insetBy(dx: 32, dy: 32)
        let fork = slingshotForkCenter
        return CGPoint(
            x: min(bounds.maxX, max(bounds.minX, fork.x + slingshotPullVector.dx * 0.65)),
            y: min(bounds.maxY, max(bounds.minY, fork.y + slingshotPullVector.dy * 0.65))
        )
    }

    func computeSlingshotLaunchVelocity(pullVector: CGVector) -> CGVector {
        // A vertical shot peaks near the ceiling. Scale horizontal travel independently
        // so even a steep shot can reach distant airborne targets on ultrawide screens.
        let rise = max(1, slingshotArenaScreen.maxY - 36 - slingshotPouchCenter.y)
        let peakSpeed = sqrt(2 * Self.slingshotGravity * rise)
        let timeToPeak = peakSpeed / Self.slingshotGravity
        let power = (slingshotFrenzyTimer > 0 ? 1.20 : 1.0) / Self.slingshotMaxPull
        return CGVector(
            dx: -pullVector.dx * power * 1.85 * slingshotArenaScreen.width / timeToPeak,
            dy: min(1, -pullVector.dy * power) * peakSpeed
        )
    }

    func computeSlingshotTrajectoryPoints(from start: CGPoint, pullVector: CGVector) -> [CGPoint] {
        guard hypot(pullVector.dx, pullVector.dy) >= Self.slingshotMinPull else { return [] }
        let velocity = computeSlingshotLaunchVelocity(pullVector: pullVector)
        let arena = slingshotArenaScreen
        let pet = pets.first { $0.slingshot.phase == .aiming }
        let drop = max(0, start.y - arena.minY - (pet?.h ?? 0) / 2)
        let gravity = Self.slingshotGravity
        let landing = (velocity.dy + sqrt(velocity.dy * velocity.dy + 2 * gravity * drop)) / gravity
        let edge = velocity.dx > 0 ? arena.maxX : arena.minX
        let duration = velocity.dx == 0 ? landing : min(landing, (edge - start.x) / velocity.dx)
        let distance = hypot(velocity.dx, velocity.dy) * duration
        let count = min(64, max(4, Int(distance / 32)))
        return (1...count).map { index in
            let time = duration * CGFloat(index) / CGFloat(count)
            return CGPoint(x: start.x + velocity.dx * time,
                           y: start.y + (velocity.dy - 0.5 * gravity * time) * time)
        }
    }

    // MARK: - Input Handling (Drag Aim, Mid-Air Special, HUD & Summary)

    func canAimSlingshot(at point: CGPoint, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard isSlingshotDefenseActive, !isMiniGameGuidePaused,
              slingshotPhase == .intro || slingshotPhase == .playing,
              slingshotArenaScreen.contains(point) else { return false }
        let keys = modifiers.intersection([.command, .control, .option, .shift])
        if keys == .option { return true }
        let fork = slingshotForkCenter
        let mount = CGRect(x: fork.x - 34, y: nestPos.y, width: 68, height: fork.y - nestPos.y + 34)
        return mount.contains(point) || nestHitRect.contains(point)
    }

    func updateSlingshotDefenseHover(at pt: CGPoint) -> Bool {
        guard isSlingshotDefenseActive else { return false }
        let arena = slingshotArenaScreen
        guard !arena.isEmpty, let snap = SlingshotDefenseRenderSnapshot(world: self, screen: arena) else { return false }

        if snap.hudExitRect.insetBy(dx: -4, dy: -4).contains(pt) {
            hoveredSlingshotHudExit = true
            return true
        }
        if snap.hudHelpRect.insetBy(dx: -4, dy: -4).contains(pt) {
            hoveredSlingshotHudHelp = true
            return true
        }
        if slingshotPhase == .summary {
            hoveredSlingshotSummaryCard = snap.summaryCardRect?.contains(pt) ?? false
            if let r = snap.playAgainRect, r.contains(pt) {
                hoveredSlingshotSummaryAction = .playAgain
                return true
            }
            if let r = snap.exitRect, r.contains(pt) {
                hoveredSlingshotSummaryAction = .exit
                return true
            }
            return hoveredSlingshotSummaryCard
        }
        return hoveredSlingshotAim
    }

    func handleSlingshotMouseDown(at pt: CGPoint) -> Bool {
        guard isSlingshotDefenseActive else { return false }
        if hoveredSlingshotHudExit {
            pressedSlingshotHudExit = true
            return true
        }
        if hoveredSlingshotHudHelp {
            pressedSlingshotHudHelp = true
            return true
        }
        if let action = hoveredSlingshotSummaryAction {
            pressedSlingshotSummaryAction = action
            return true
        }
        guard slingshotPhase == .playing || slingshotPhase == .intro else {
            return hoveredSlingshotSummaryCard
        }
        guard hoveredSlingshotAim else { return false }

        // Decide between a click and a new shot on release, so dragging always aims.
        slingshotAiming = true
        slingshotAimStartPt = pt
        slingshotPullVector = .zero

        if let nextPet = pets.first(where: {
            !$0.inNest && $0.slingshot.sessionID == slingshotSessionID && $0.slingshot.phase == .loaded
        }) {
            nextPet.slingshot.phase = .aiming
            nextPet.slingshot.isFullCharge = false
            nextPet.slingshot.scaleX = 1
            nextPet.slingshot.scaleY = 1
            slingshotAimingPetID = nextPet.def.id
            let fork = slingshotForkCenter
            nextPet.x = fork.x - nextPet.w * 0.5
            nextPet.y = fork.y - nextPet.h * 0.5
        } else {
            slingshotAimingPetID = nil // Fallback snowball / paper ball
        }
        return true
    }

    func handleSlingshotMouseDragged(at pt: CGPoint) -> Bool {
        guard isSlingshotDefenseActive else { return false }
        if pressedSlingshotHudExit || pressedSlingshotHudHelp || pressedSlingshotSummaryAction != nil {
            updateHover(globalMouse: pt)
            return true
        }
        guard slingshotAiming else { return false }

        // Shorten both axes equally near the bottom and outside edge to preserve angles.
        let arena = slingshotArenaScreen
        let horizontalRoom = min(slingshotAimStartPt.x - arena.minX, arena.maxX - slingshotAimStartPt.x)
        let room = min(horizontalRoom, slingshotAimStartPt.y - arena.minY)
        let fullPull = min(Self.slingshotMaxPull, max(24, room * 0.85))
        let rawX = pt.x - slingshotAimStartPt.x
        let rawY = min(26, pt.y - slingshotAimStartPt.y)
        let gain = Self.slingshotMaxPull / max(fullPull, hypot(rawX, rawY))
        let dx = rawX * gain
        let dy = rawY * gain
        slingshotPullVector = CGVector(dx: dx, dy: dy)
        let charge = min(1, hypot(dx, dy) / Self.slingshotMaxPull)

        if let aimID = slingshotAimingPetID,
           let p = pets.first(where: { $0.def.id == aimID && $0.slingshot.phase == .aiming }) {
            let pouch = slingshotPouchCenter
            p.x = pouch.x - p.w * 0.5
            p.y = pouch.y - p.h * 0.5
            p.facing = dx <= 0 ? 1 : -1
            p.slingshot.isFullCharge = charge >= 0.85
            p.slingshot.scaleX = 1.0 + charge * 0.14
            p.slingshot.scaleY = 1.0 - charge * 0.14
        }
        return true
    }

    func handleSlingshotMouseUp(at pt: CGPoint) -> Bool {
        guard isSlingshotDefenseActive else { return false }
        if pressedSlingshotHudExit {
            pressedSlingshotHudExit = false
            updateHover(globalMouse: pt)
            if hoveredSlingshotHudExit {
                stopSlingshotDefense()
            }
            return true
        }
        if pressedSlingshotHudHelp {
            pressedSlingshotHudHelp = false
            updateHover(globalMouse: pt)
            if hoveredSlingshotHudHelp {
                requestMiniGameGuide(for: .slingshotDefense, isFirstLaunch: false)
            }
            return true
        }
        if let action = pressedSlingshotSummaryAction {
            pressedSlingshotSummaryAction = nil
            updateHover(globalMouse: pt)
            if hoveredSlingshotSummaryAction == action {
                switch action {
                case .playAgain: startSlingshotDefense()
                case .exit: stopSlingshotDefense()
                }
            }
            return true
        }
        guard slingshotAiming else { return false }
        _ = handleSlingshotMouseDragged(at: pt)
        slingshotAiming = false

        let pullMag = hypot(slingshotPullVector.dx, slingshotPullVector.dy)
        let fork = slingshotForkCenter

        if pullMag < Self.slingshotMinPull {
            if slingshotPhase == .playing,
               let flying = pets.first(where: {
                   !$0.inNest && $0.slingshot.sessionID == slingshotSessionID
                       && $0.slingshot.phase == .flying && !$0.slingshot.specialUsed
               }) {
                triggerSlingshotMidAirSpecial(for: flying)
            }
            if let aimID = slingshotAimingPetID,
               let p = pets.first(where: { $0.def.id == aimID && $0.slingshot.phase == .aiming }) {
                p.slingshot.phase = .queued
                p.slingshot.isFullCharge = false
                p.slingshot.scaleX = 1
                p.slingshot.scaleY = 1
            }
            realignQueuedSlingshotPets()
            slingshotAimingPetID = nil
            slingshotPullVector = .zero
            return true
        }

        if slingshotPhase == .intro { slingshotPhase = .playing }
        let vel = computeSlingshotLaunchVelocity(pullVector: slingshotPullVector)
        let launchOrigin = slingshotPouchCenter
        slingshotReboundTimer = Self.slingshotReboundDuration
        slingshotLaunchPuffs.append(SlingshotLaunchPuff(x: fork.x, y: fork.y))

        if let aimID = slingshotAimingPetID,
           let p = pets.first(where: { $0.def.id == aimID && $0.slingshot.phase == .aiming }) {
            p.slingshot.phase = .flying
            p.slingshot.launches += 1
            p.slingshot.specialUsed = false
            p.slingshot.isSlamming = false
            p.slingshot.pierceRemaining = 0
            p.slingshot.bounceCount = 0
            p.slingshot.hitMonsterIDs.removeAll(keepingCapacity: true)
            p.slingshot.isFullCharge = false
            p.slingshot.boostTimer = pullMag >= Self.slingshotMaxPull * 0.85 ? 0.45 : 0
            p.x = launchOrigin.x - p.w * 0.5
            p.y = launchOrigin.y - p.h * 0.5
            p.vx = vel.dx
            p.vy = vel.dy
            p.facing = vel.dx >= 0 ? 1 : -1
            p.slingshot.scaleX = 0.82
            p.slingshot.scaleY = 1.24
            p.slingshot.spinVelocity = (vel.dx >= 0 ? 1 : -1) * max(12.0, hypot(vel.dx, vel.dy) / 36.0)
            SoundEffectsManager.shared.play(.pinballPaddleCatch)
        } else {
            // Free fallback snowball / paper ball when all pets are out running back
            let id = nextSlingshotEntityID()
            slingshotMiniProjectiles.append(SlingshotMiniProjectile(
                id: id,
                x: launchOrigin.x,
                y: launchOrigin.y,
                vx: vel.dx,
                vy: vel.dy,
                life: 4.0,
                fromFallback: true,
                isFrenzyPowered: slingshotFrenzyTimer > 0
            ))
            SoundEffectsManager.shared.play(.pinballWaveIn)
        }

        slingshotAimingPetID = nil
        slingshotPullVector = .zero
        realignQueuedSlingshotPets()
        return true
    }

    // MARK: - Three Body-Type Mid-Air Specials

    func triggerSlingshotMidAirSpecial(for p: Pet) {
        guard p.slingshot.phase == .flying, !p.slingshot.specialUsed else { return }
        p.slingshot.specialUsed = true
        p.slingshot.specialsUsed += 1
        slingshotSpecialsUsed += 1
        slingshotHitstopTimer = max(slingshotHitstopTimer, 0.045)

        switch p.hunger {
        case .skinny:
            let dir: CGFloat = p.vx >= 0 ? 1 : -1
            p.vx = dir * max(abs(p.vx) * 1.45, 1080)
            p.vy = 0
            p.facing = dir
            p.slingshot.pierceRemaining = 3
            p.slingshot.boostTimer = 0.65
            p.slingshot.scaleX = 1.32
            p.slingshot.scaleY = 0.72
            spawnSlingshotSpeedLines(for: p, count: 6, isGold: true)
            p.say(L10n.tr("光速穿刺!!", en: "Sonic Pierce!!", ja: "音速貫通!!"), 0.9)
            SoundEffectsManager.shared.play(.pinballStarBoost)

        case .normal:
            slingshotLaunchPuffs.append(SlingshotLaunchPuff(x: p.cx, y: p.cy))
            let speed = max(480, hypot(p.vx, p.vy))
            let baseAngle = atan2(p.vy, p.vx)
            let spread: CGFloat = 18.0 * .pi / 180.0
            for delta in [-spread, spread] {
                let ang = baseAngle + delta
                slingshotMiniProjectiles.append(SlingshotMiniProjectile(
                    id: nextSlingshotEntityID(),
                    x: p.cx,
                    y: p.cy,
                    vx: cos(ang) * speed,
                    vy: sin(ang) * speed,
                    life: 3.0,
                    fromFallback: false,
                    isFrenzyPowered: slingshotFrenzyTimer > 0,
                    ownerPetID: p.def.id
                ))
            }
            p.slingshot.boostTimer = 0.35
            p.say(L10n.tr("三连分裂!!", en: "Triple Split!!", ja: "3連スプリット!!"), 0.9)
            SoundEffectsManager.shared.play(.pinballClutchSave)

        case .chubby:
            p.vx *= 0.15
            p.vy = -980
            p.slingshot.isSlamming = true
            p.slingshot.boostTimer = 0.75
            p.slingshot.scaleX = 0.78
            p.slingshot.scaleY = 1.30
            spawnSlingshotSpeedLines(for: p, count: 5, isGold: true)
            p.say(L10n.tr("泰山压顶!!", en: "Meteor Slam!!", ja: "メテオプレス!!"), 0.9)
            SoundEffectsManager.shared.play(.pinballCornerCrit)
        }
    }

    // MARK: - Main Update Loop

    func updateSlingshotDefense(dt: Double, active: [Pet]) {
        guard isSlingshotDefenseActive, slingshotPhase != .idle else { return }
        let arena = slingshotArenaScreen
        guard !arena.isEmpty else { return }

        updateSlingshotVFX(dt: dt, active: active)

        switch slingshotPhase {
        case .idle, .summary:
            return

        case .intro:
            slingshotIntroTimer = max(0, slingshotIntroTimer - dt)
            realignQueuedSlingshotPets()
            if slingshotIntroTimer <= 0 {
                slingshotPhase = .playing
            }

        case .playing:
            slingshotElapsed += dt
            if slingshotFrenzyTimer > 0 {
                slingshotFrenzyTimer = max(0, slingshotFrenzyTimer - dt)
            }

            // Hitstop freeze frame (35ms on impact, 45ms on mid-air special)
            var simDt = dt
            if slingshotHitstopTimer > 0 {
                let consumed = min(simDt, slingshotHitstopTimer)
                slingshotHitstopTimer = max(0, slingshotHitstopTimer - consumed)
                simDt -= consumed
            }
            guard simDt > 0.0001 else { return }

            updateSlingshotSpawning(dt: simDt, arena: arena)
            updateSlingshotWarnings(dt: simDt, arena: arena)
            // Limit travel between collision checks for fast widescreen shots.
            let petSpeed = active.filter { $0.slingshot.phase == .flying }.map { hypot($0.vx, $0.vy) }.max() ?? 0
            let miniSpeed = slingshotMiniProjectiles.map { hypot($0.vx, $0.vy) }.max() ?? 0
            let steps = max(1, Int(ceil(max(petSpeed, miniSpeed) * simDt / 18)))
            let step = simDt / Double(steps)
            for _ in 0..<steps {
                updateSlingshotPets(dt: step, active: active, arena: arena)
                updateSlingshotMiniProjectiles(dt: step, arena: arena)
            }
            updateSlingshotMonsters(dt: simDt, arena: arena)
        }
    }

    private func updateSlingshotVFX(dt: Double, active: [Pet]) {
        let fdt = CGFloat(dt)
        if slingshotCabinShakeTimer > 0 {
            slingshotCabinShakeTimer = max(0, slingshotCabinShakeTimer - dt)
        }
        if slingshotReboundTimer > 0 {
            slingshotReboundTimer = max(0, slingshotReboundTimer - dt)
        }

        // Detached bucket debris
        slingshotDebris.removeAll { $0.life <= dt }
        for i in slingshotDebris.indices {
            slingshotDebris[i].vy -= Self.slingshotGravity * 0.85 * fdt
            slingshotDebris[i].x += slingshotDebris[i].vx * fdt
            slingshotDebris[i].y += slingshotDebris[i].vy * fdt
            slingshotDebris[i].rotTimer += dt
            if slingshotDebris[i].rotTimer >= 0.075 {
                slingshotDebris[i].rotTimer = 0
                slingshotDebris[i].rotPhase = (slingshotDebris[i].rotPhase + 1) % 4
            }
            slingshotDebris[i].life -= dt
        }

        slingshotLaunchPuffs.removeAll { $0.elapsed + dt >= $0.duration }
        for i in slingshotLaunchPuffs.indices { slingshotLaunchPuffs[i].elapsed += dt }

        slingshotPopRings.removeAll { $0.elapsed + dt >= $0.duration }
        for i in slingshotPopRings.indices { slingshotPopRings[i].elapsed += dt }

        slingshotShockwaves.removeAll { $0.elapsed + dt >= $0.duration }
        for i in slingshotShockwaves.indices { slingshotShockwaves[i].elapsed += dt }

        slingshotDustPuffs.removeAll { $0.life <= dt }
        for i in slingshotDustPuffs.indices {
            slingshotDustPuffs[i].x += slingshotDustPuffs[i].vx * fdt
            slingshotDustPuffs[i].y += slingshotDustPuffs[i].vy * fdt
            slingshotDustPuffs[i].life -= dt
        }

        slingshotSpeedLines.removeAll { $0.life <= dt }
        for i in slingshotSpeedLines.indices { slingshotSpeedLines[i].life -= dt }

        slingshotFloatingTexts.removeAll { $0.life <= dt }
        for i in slingshotFloatingTexts.indices {
            slingshotFloatingTexts[i].y += slingshotFloatingTexts[i].vy * fdt
            slingshotFloatingTexts[i].life -= dt
        }

        // Spring scale recovery for slingshot pets
        for p in active where p.slingshot.sessionID == slingshotSessionID {
            if p.slingshot.phase == .loaded || p.slingshot.phase == .aiming {
                let charge = hypot(slingshotPullVector.dx, slingshotPullVector.dy) / Self.slingshotMaxPull
                p.slingshot.advanceRoll(dt: dt, speed: p.facing * (5 + 14 * charge))
            }
            if p.slingshot.boostTimer > 0 {
                p.slingshot.boostTimer = max(0, p.slingshot.boostTimer - dt)
            }
            if p.slingshot.phase != .aiming {
                let stiffness: CGFloat = 170
                let damping: CGFloat = 16
                let ax = (1 - p.slingshot.scaleX) * stiffness - p.slingshot.scaleVelX * damping
                let ay = (1 - p.slingshot.scaleY) * stiffness - p.slingshot.scaleVelY * damping
                p.slingshot.scaleVelX += ax * fdt
                p.slingshot.scaleVelY += ay * fdt
                p.slingshot.scaleX = min(1.42, max(0.65, p.slingshot.scaleX + p.slingshot.scaleVelX * fdt))
                p.slingshot.scaleY = min(1.42, max(0.65, p.slingshot.scaleY + p.slingshot.scaleVelY * fdt))
            }
        }
    }

    // MARK: - Wave Spawning & Cabin-Position Adaptation

    private func updateSlingshotSpawning(dt: Double, arena: CGRect) {
        // Periodic hot-cocoa supply balloon (~22s)
        slingshotSupplyTimer -= dt
        if slingshotSupplyTimer <= 0 {
            slingshotSupplyTimer = Double.random(in: 20.0...25.0)
            spawnSlingshotSupplyBalloon(in: arena)
        }

        slingshotSpawnTimer -= dt
        guard slingshotSpawnTimer <= 0 else { return }

        // Smooth endless arcade ramp (starts gentle at 2.8s, ramps down to ~1.15s)
        let ramp = min(1.0, slingshotElapsed / 95.0)
        let baseInterval = 2.85 - ramp * 1.65
        slingshotSpawnTimer = baseInterval * Double.random(in: 0.82...1.18)

        let cabinCenterX = nestPos.x + nestW * 0.5
        let sides = slingshotSpawnSides(cabinCenterX: cabinCenterX, arena: arena)
        let fromLeft = sides.left && (!sides.right || Bool.random())
        let roll = Double.random(in: 0..<1)
        let kind: SlingshotMonsterKind
        if roll < 0.34 { kind = .grunt }
        else if roll < 0.58 { kind = .bucket }
        else if roll < 0.78 { kind = .balloon }
        else { kind = .runner }

        let needsWarning = (kind == .runner) || (sides.left && sides.right)
        if needsWarning {
            let winTopPt = (kind == .runner) ? findSlingshotWindowTopSpawn(fromLeft: fromLeft, cabinCenterX: cabinCenterX, arena: arena) : nil
            let warnY: CGFloat
            if let wp = winTopPt {
                warnY = wp.y
            } else if kind == .balloon {
                warnY = arena.minY + arena.height * CGFloat.random(in: 0.50...0.68)
            } else {
                warnY = arena.minY + 26
            }
            slingshotWarnings.append(SlingshotEdgeWarning(
                id: nextSlingshotEntityID(),
                fromLeft: fromLeft,
                y: warnY,
                kind: kind,
                remaining: 1.2,
                duration: 1.2,
                spawnFromWindowTop: winTopPt
            ))
        } else {
            spawnSlingshotMonster(kind: kind, fromLeft: fromLeft, arena: arena, customStart: nil)
        }
    }

    private func updateSlingshotWarnings(dt: Double, arena: CGRect) {
        var ready: [SlingshotEdgeWarning] = []
        for i in slingshotWarnings.indices {
            slingshotWarnings[i].remaining -= dt
            if slingshotWarnings[i].remaining <= 0 {
                ready.append(slingshotWarnings[i])
            }
        }
        slingshotWarnings.removeAll { $0.remaining <= 0 }
        for w in ready {
            spawnSlingshotMonster(kind: w.kind, fromLeft: w.fromLeft, arena: arena, customStart: w.spawnFromWindowTop, balloonY: w.y)
        }
    }

    private func findSlingshotWindowTopSpawn(fromLeft: Bool, cabinCenterX: CGFloat, arena: CGRect) -> CGPoint? {
        for win in windows.values {
            let r = win.rect
            guard arena.contains(CGPoint(x: r.midX, y: r.maxY)), r.width >= 120, r.maxY > arena.minY + 120, r.maxY < arena.maxY - 60 else { continue }
            let onCorrectSide = fromLeft ? (r.midX < cabinCenterX - 110) : (r.midX > cabinCenterX + 110)
            guard onCorrectSide else { continue }
            return CGPoint(x: r.midX, y: r.maxY)
        }
        return nil
    }

    @discardableResult
    func spawnSlingshotMonster(
        kind: SlingshotMonsterKind,
        fromLeft: Bool,
        arena: CGRect,
        customStart: CGPoint?,
        balloonY: CGFloat? = nil
    ) -> SlingshotMonster {
        let cabinCenterX = nestPos.x + nestW * 0.5
        let laneWidth = fromLeft ? max(160, cabinCenterX - arena.minX) : max(160, arena.maxX - cabinCenterX)
        let speedComp = max(0.68, min(1.15, laneWidth / max(1, arena.width * 0.72)))
        let rampMul = CGFloat(1.0 + min(0.42, slingshotElapsed / 140.0))

        let rows = SlingshotDefenseArtwork.monsterRows(for: kind, state: .walk(frame: 0))
        let sz = SlingshotDefenseArtwork.spriteSize(for: rows)
        let dir: CGFloat = fromLeft ? 1 : -1

        let baseSpeed: CGFloat
        let hp: Int
        let armorHp: Int
        var startX: CGFloat = fromLeft ? (arena.minX - sz.width * 0.4) : (arena.maxX - sz.width * 0.6)
        var startY: CGFloat = arena.minY
        var isGliding = false

        switch kind {
        case .grunt:
            baseSpeed = 62
            hp = 1
            armorHp = 0
        case .bucket:
            baseSpeed = 42
            hp = 3
            armorHp = 2
        case .balloon:
            baseSpeed = 54
            hp = 1
            armorHp = 0
            startY = balloonY ?? (arena.minY + arena.height * CGFloat.random(in: 0.48...0.68))
        case .runner:
            baseSpeed = 96
            hp = 1
            armorHp = 0
            if let wp = customStart {
                startX = wp.x - sz.width * 0.5
                startY = wp.y
                isGliding = true
            }
        case .supply:
            baseSpeed = 52
            hp = 1
            armorHp = 0
            startY = arena.minY + arena.height * CGFloat.random(in: 0.56...0.74)
        }

        let monster = SlingshotMonster(
            id: nextSlingshotEntityID(),
            kind: kind,
            x: startX,
            y: startY,
            vx: dir * baseSpeed * speedComp * rampMul,
            vy: isGliding ? -46 : 0,
            width: sz.width,
            height: sz.height,
            hp: hp,
            maxHp: hp,
            armorHp: armorHp,
            fromLeft: fromLeft,
            isGliding: isGliding,
            bobPhase: Double.random(in: 0..<(2 * .pi)),
            targetY: startY
        )
        slingshotMonsters.append(monster)
        return monster
    }

    private func spawnSlingshotSupplyBalloon(in arena: CGRect) {
        // Avoid duplicating if a supply balloon is already floating
        guard !slingshotMonsters.contains(where: { $0.kind == .supply && !$0.isKnockedOut }) else { return }
        let fromLeft = Bool.random()
        spawnSlingshotMonster(kind: .supply, fromLeft: fromLeft, arena: arena, customStart: nil)
    }

    // MARK: - Pet Flight, Dizzy Recovery & Sprint-Back

    private func updateSlingshotPets(dt: Double, active: [Pet], arena: CGRect) {
        let fdt = CGFloat(dt)
        let cabinCenterX = nestPos.x + nestW * 0.5

        for p in active where p.slingshot.sessionID == slingshotSessionID {
            switch p.slingshot.phase {
            case .none, .queued, .loaded, .aiming:
                continue

            case .flying:
                let gravScale: CGFloat = (p.slingshot.pierceRemaining > 0 && p.hunger == .skinny && p.slingshot.specialUsed) ? 0.15 : 1.0
                let deltaV = Self.slingshotGravity * gravScale * fdt
                p.x += p.vx * fdt
                p.y += (p.vy - deltaV / 2) * fdt
                p.vy -= deltaV
                p.slingshot.advanceRoll(dt: dt, speed: p.slingshot.spinVelocity)

                // Monster collisions
                checkSlingshotPetMonsterCollisions(p, arena: arena)

                // Off-screen left/right wrap-return
                if p.x + p.w < arena.minX - 24 || p.x > arena.maxX + 24 {
                    p.x = min(max(arena.minX + 6, p.x), arena.maxX - p.w - 6)
                    p.y = arena.minY
                    beginSlingshotPetReturn(p)
                    continue
                }

                // Floor impact
                if p.y <= arena.minY {
                    p.y = arena.minY
                    if p.slingshot.isSlamming {
                        p.slingshot.isSlamming = false
                        triggerChubbyShockwave(at: CGPoint(x: p.cx, y: arena.minY), arena: arena, attackerPetID: p.def.id)
                        enterSlingshotPetDizzy(p)
                    } else if abs(p.vy) > 220 && p.slingshot.bounceCount < 1 {
                        p.slingshot.bounceCount += 1
                        p.vy = abs(p.vy) * 0.36
                        p.vx *= 0.62
                        p.slingshot.scaleX = 1.24
                        p.slingshot.scaleY = 0.78
                    } else {
                        enterSlingshotPetDizzy(p)
                    }
                }

            case .dizzy:
                p.slingshot.dizzyTimer -= dt
                p.vx *= max(0, 1 - fdt * 10)
                p.x = min(max(arena.minX + 4, p.x + p.vx * fdt), arena.maxX - p.w - 4)
                p.y = arena.minY
                if p.slingshot.dizzyTimer <= 0 {
                    beginSlingshotPetReturn(p)
                }

            case .returning:
                let dx = cabinCenterX - p.cx
                let runSpeed: CGFloat = 290 * (slingshotFrenzyTimer > 0 ? 1.35 : 1.0)
                p.surface = .floor
                p.state = .walk
                p.activity = .walk
                p.facing = dx >= 0 ? 1 : -1
                p.motionPlayer.advance(by: fdt, perFrame: 0.08, count: SpriteMotionArtwork.frameCount)

                p.slingshot.dustTimer -= dt
                if p.slingshot.dustTimer <= 0 {
                    p.slingshot.dustTimer = 0.14
                    slingshotDustPuffs.append(SlingshotDustPuff(
                        x: p.cx - p.facing * 12,
                        y: arena.minY + 4,
                        vx: -p.facing * 24,
                        vy: CGFloat.random(in: 12...26),
                        life: 0.28,
                        maxLife: 0.28
                    ))
                }

                if abs(dx) <= runSpeed * fdt + 18 {
                    p.slingshot.phase = .queued
                    p.slingshot.specialUsed = false
                    p.slingshot.isSlamming = false
                    p.slingshot.pierceRemaining = 0
                    p.vx = 0
                    p.vy = 0
                    realignQueuedSlingshotPets()
                } else {
                    p.x += (dx >= 0 ? 1 : -1) * runSpeed * fdt
                    p.y = arena.minY
                }
            }
        }
    }

    private func enterSlingshotPetDizzy(_ p: Pet) {
        p.slingshot.phase = .dizzy
        p.slingshot.dizzyTimer = 0.15
        p.slingshot.rollPhase = 0
        p.slingshot.scaleX = 1.20
        p.slingshot.scaleY = 0.82
        p.vy = 0
    }

    private func beginSlingshotPetReturn(_ p: Pet) {
        p.slingshot.phase = .returning
        p.slingshot.dustTimer = 0.02
        p.slingshot.rollPhase = 0
        p.vx = 0
        p.vy = 0
        if p.bubble == nil && Double.random(in: 0..<1) < 0.45 {
            let lines: [String] = {
                switch L10n.current {
                case .zhHans: return ["马上回防!", "再来一发!", "冲回屋顶~"]
                case .en: return ["Running back!", "Reloading!", "Back to roof~"]
                case .ja: return ["すぐ戻るよ!", "もう一発!", "屋根へダッシュ~"]
                }
            }()
            p.say(pickRandom(lines), 1.0)
        }
    }

    private func realignQueuedSlingshotPets() {
        let queued = pets.filter {
            !$0.inNest && $0.slingshot.sessionID == slingshotSessionID && ($0.slingshot.phase == .queued || $0.slingshot.phase == .loaded)
        }
        for (idx, p) in queued.enumerated() {
            placeQueuedSlingshotPet(p, queueIndex: slingshotAiming ? (idx + 1) : idx)
        }
    }

    // MARK: - Mini Projectiles & Collisions

    private func updateSlingshotMiniProjectiles(dt: Double, arena: CGRect) {
        let fdt = CGFloat(dt)
        var expired: Set<Int> = []

        for i in slingshotMiniProjectiles.indices {
            slingshotMiniProjectiles[i].x += slingshotMiniProjectiles[i].vx * fdt
            slingshotMiniProjectiles[i].y += (slingshotMiniProjectiles[i].vy - Self.slingshotGravity * fdt / 2) * fdt
            slingshotMiniProjectiles[i].vy -= Self.slingshotGravity * fdt
            slingshotMiniProjectiles[i].life -= dt

            let proj = slingshotMiniProjectiles[i]
            if proj.life <= 0 || proj.y < arena.minY - 8 || proj.x < arena.minX - 40 || proj.x > arena.maxX + 40 {
                expired.insert(proj.id)
                continue
            }

            let projPos = CGPoint(x: proj.x, y: proj.y)
            for mIdx in slingshotMonsters.indices {
                let m = slingshotMonsters[mIdx]
                guard !m.isKnockedOut, !m.hasStolenSnack, !proj.hitMonsterIDs.contains(m.id) else { continue }
                let dist = hypot(projPos.x - m.cx, projPos.y - m.cy)
                if dist <= m.radius + 14 {
                    slingshotMiniProjectiles[i].hitMonsterIDs.insert(m.id)
                    let dmg = proj.isFrenzyPowered ? 2 : 1
                    hitSlingshotMonster(at: mIdx, damage: dmg, impactVx: proj.vx, shattersArmor: proj.isFrenzyPowered, arena: arena, attackerPetID: proj.ownerPetID)
                    expired.insert(proj.id)
                    break
                }
            }
        }
        slingshotMiniProjectiles.removeAll { expired.contains($0.id) }
    }

    private func checkSlingshotPetMonsterCollisions(_ p: Pet, arena: CGRect) {
        let petR = max(14, min(p.w, p.h) * 0.48)
        for mIdx in slingshotMonsters.indices {
            let m = slingshotMonsters[mIdx]
            guard !m.isKnockedOut, !m.hasStolenSnack, !p.slingshot.hitMonsterIDs.contains(m.id) else { continue }
            let dist = hypot(p.cx - m.cx, p.cy - m.cy)
            guard dist <= petR + m.radius else { continue }

            p.slingshot.hitMonsterIDs.insert(m.id)
            let isPiercing = p.slingshot.pierceRemaining > 0
            let shattersArmor = p.slingshot.isSlamming || isPiercing
            let damage = p.slingshot.isSlamming ? 3 : (isPiercing ? 2 : 1)
            hitSlingshotMonster(at: mIdx, damage: damage, impactVx: p.vx, shattersArmor: shattersArmor, arena: arena, attackerPetID: p.def.id)

            if isPiercing {
                p.slingshot.pierceRemaining -= 1
                spawnSlingshotSpeedLines(for: p, count: 3, isGold: true)
            } else if !p.slingshot.isSlamming {
                // Soft playful bounce off enemy
                p.vx *= 0.52
                p.vy = max(180, abs(p.vy) * 0.45)
                p.slingshot.scaleX = 0.78
                p.slingshot.scaleY = 1.24
            }
        }
    }

    func triggerChubbyShockwave(at center: CGPoint, arena: CGRect, attackerPetID: String? = nil) {
        let radius: CGFloat = 110
        slingshotShockwaves.append(SlingshotShockwave(x: center.x, y: center.y + 8))
        slingshotHitstopTimer = max(slingshotHitstopTimer, 0.04)
        SoundEffectsManager.shared.play(.pinballCornerCrit)

        for i in slingshotMonsters.indices {
            let m = slingshotMonsters[i]
            guard !m.isKnockedOut, !m.hasStolenSnack else { continue }
            let dx = m.cx - center.x
            let dy = m.cy - center.y
            guard hypot(dx, dy) <= radius + m.radius else { continue }
            let pushDir: CGFloat = dx >= 0 ? 1 : -1
            hitSlingshotMonster(at: i, damage: 2, impactVx: pushDir * 360, shattersArmor: true, arena: arena, attackerPetID: attackerPetID)
        }
    }

    func hitSlingshotMonster(
        at index: Int,
        damage: Int,
        impactVx: CGFloat,
        shattersArmor: Bool,
        arena: CGRect,
        attackerPetID: String? = nil
    ) {
        guard slingshotMonsters.indices.contains(index) else { return }
        var m = slingshotMonsters[index]
        guard !m.isKnockedOut else { return }

        m.hitFlashTimer = 0.09
        slingshotHitstopTimer = max(slingshotHitstopTimer, 0.035)
        if let attackerPetID, let attacker = pets.first(where: { $0.def.id == attackerPetID }) {
            attacker.slingshot.hits += 1
        }

        // Supply balloon reward
        if m.kind == .supply {
            m.isKnockedOut = true
            m.vx = impactVx >= 0 ? 140 : -140
            m.vy = 180
            slingshotMonsters[index] = m
            slingshotPopRings.append(SlingshotPopRing(x: m.cx, y: m.cy))
            slingshotSuppliesPopped += 1
            slingshotScore += 150
            if slingshotSnacks < Self.slingshotMaxSnacks {
                slingshotSnacks += 1
                spawnFloatingText(at: CGPoint(x: m.cx, y: m.cy + 16), text: L10n.tr("🍪 +1 零食!", en: "🍪 +1 Snack!", ja: "🍪 おやつ +1!"), colorHex: "FDE047")
            } else {
                slingshotFrenzyTimer = 6.0
                spawnFloatingText(at: CGPoint(x: m.cx, y: m.cy + 16), text: L10n.tr("🔥 6秒连发狂热!", en: "🔥 6s Rapid Frenzy!", ja: "🔥 6秒連射フィーバー!"), colorHex: "FB923C")
            }
            SoundEffectsManager.shared.play(.pinballStarBoost)
            return
        }

        // Balloon pop → plummets and crushes ground enemies on landing
        if m.kind == .balloon && !m.isFalling {
            m.isFalling = true
            m.vx *= 0.25
            m.vy = -120
            slingshotMonsters[index] = m
            slingshotPopRings.append(SlingshotPopRing(x: m.cx, y: m.y + m.height * 0.8))
            SoundEffectsManager.shared.play(.pinballCloudSlow)
            return
        }

        // Bucket armor handling
        if m.kind == .bucket && m.armorHp > 0 {
            if shattersArmor {
                m.armorHp = 0
                m.hp = min(m.hp, 1)
                slingshotBucketShatters += 1
                if let attackerPetID, let attacker = pets.first(where: { $0.def.id == attackerPetID }) {
                    attacker.slingshot.armorShatters += 1
                }
                spawnBucketDebris(from: m, impactVx: impactVx)
                spawnFloatingText(at: CGPoint(x: m.cx, y: m.y + m.height + 6), text: L10n.tr("破盾!", en: "SHATTER!", ja: "シールド破壊!"), colorHex: "38BDF8")
                if damage >= 3 {
                    knockoutMonster(at: index, impactVx: impactVx, attackerPetID: attackerPetID)
                    return
                }
                slingshotMonsters[index] = m
                SoundEffectsManager.shared.play(.pinballPetBonk)
                return
            } else {
                let absorbed = min(m.armorHp, damage)
                m.armorHp -= absorbed
                m.hp = max(1, m.hp - absorbed)
                let knockDir: CGFloat = impactVx >= 0 ? 1 : -1
                m.x += knockDir * 14
                if m.armorHp == 0 {
                    slingshotBucketShatters += 1
                    if let attackerPetID, let attacker = pets.first(where: { $0.def.id == attackerPetID }) {
                        attacker.slingshot.armorShatters += 1
                    }
                    spawnBucketDebris(from: m, impactVx: impactVx)
                }
                slingshotMonsters[index] = m
                SoundEffectsManager.shared.play(.pinballPetBonk)
                return
            }
        }

        m.hp -= damage
        if m.hp <= 0 {
            slingshotMonsters[index] = m
            knockoutMonster(at: index, impactVx: impactVx, attackerPetID: attackerPetID)
        } else {
            slingshotMonsters[index] = m
            SoundEffectsManager.shared.play(.pinballBounce(combo: slingshotCombo))
        }
    }

    private func spawnBucketDebris(from m: SlingshotMonster, impactVx: CGFloat) {
        let dir: CGFloat = impactVx >= 0 ? 1 : -1
        slingshotDebris.append(SlingshotDebris(
            id: nextSlingshotEntityID(),
            x: m.cx,
            y: m.y + m.height * 0.72,
            vx: dir * CGFloat.random(in: 140...230),
            vy: CGFloat.random(in: 300...420),
            life: 1.2,
            maxLife: 1.2
        ))
    }

    private func knockoutMonster(at index: Int, impactVx: CGFloat, attackerPetID: String? = nil) {
        guard slingshotMonsters.indices.contains(index) else { return }
        slingshotMonsters[index].isKnockedOut = true
        let dir: CGFloat = impactVx >= 0 ? 1 : -1
        slingshotMonsters[index].vx = dir * CGFloat.random(in: 240...360)
        slingshotMonsters[index].vy = CGFloat.random(in: 280...390)

        slingshotKills += 1
        if let attackerPetID, let attacker = pets.first(where: { $0.def.id == attackerPetID }) {
            attacker.slingshot.kills += 1
        }
        slingshotCombo += 1
        slingshotMaxCombo = max(slingshotMaxCombo, slingshotCombo)
        let basePts: Int = {
            switch slingshotMonsters[index].kind {
            case .grunt: return 50
            case .bucket: return 120
            case .balloon: return 90
            case .runner: return 100
            case .supply: return 150
            }
        }()
        let pts = basePts + min(5, slingshotCombo - 1) * 15
        slingshotScore += pts

        let pt = CGPoint(x: slingshotMonsters[index].cx, y: slingshotMonsters[index].y + slingshotMonsters[index].height + 4)
        let label = slingshotCombo >= 2 ? "+\(pts) x\(slingshotCombo)!" : "+\(pts)"
        spawnFloatingText(at: pt, text: label, colorHex: slingshotCombo >= 3 ? "FDE047" : "FFFFFF")
        SoundEffectsManager.shared.play(SoundEffect.pinballBounce(combo: slingshotCombo))

        // 3-combo bonus: spawn a hot cocoa supply balloon!
        if slingshotCombo > 0 && slingshotCombo % 3 == 0 {
            spawnSlingshotSupplyBalloon(in: slingshotArenaScreen)
        }
    }

    // MARK: - Monster AI & Cabin Defense

    private func updateSlingshotMonsters(dt: Double, arena: CGRect) {
        let fdt = CGFloat(dt)
        let cabinCenterX = nestPos.x + nestW * 0.5
        var removeIDs: Set<Int> = []

        for i in slingshotMonsters.indices {
            slingshotMonsters[i].animTimer += dt
            if slingshotMonsters[i].hitFlashTimer > 0 {
                slingshotMonsters[i].hitFlashTimer = max(0, slingshotMonsters[i].hitFlashTimer - dt)
            }

            // Knocked-out tumble ball flying off-screen
            if slingshotMonsters[i].isKnockedOut {
                slingshotMonsters[i].vy -= Self.slingshotGravity * 0.9 * fdt
                slingshotMonsters[i].x += slingshotMonsters[i].vx * fdt
                slingshotMonsters[i].y += slingshotMonsters[i].vy * fdt
                slingshotMonsters[i].knockoutSpin += dt * 16.0
                if slingshotMonsters[i].y < arena.minY - 80 || slingshotMonsters[i].x < arena.minX - 120 || slingshotMonsters[i].x > arena.maxX + 120 {
                    removeIDs.insert(slingshotMonsters[i].id)
                }
                continue
            }

            // Thief running off-screen holding stolen snack overhead
            if slingshotMonsters[i].hasStolenSnack {
                slingshotMonsters[i].x += slingshotMonsters[i].vx * fdt
                if slingshotMonsters[i].x < arena.minX - 80 || slingshotMonsters[i].x > arena.maxX + 80 {
                    removeIDs.insert(slingshotMonsters[i].id)
                }
                continue
            }

            let kind = slingshotMonsters[i].kind
            switch kind {
            case .supply:
                slingshotMonsters[i].bobPhase += dt * 2.8
                slingshotMonsters[i].x += slingshotMonsters[i].vx * fdt
                slingshotMonsters[i].y = slingshotMonsters[i].targetY + CGFloat(sin(slingshotMonsters[i].bobPhase) * 10.0)
                if slingshotMonsters[i].x < arena.minX - 90 || slingshotMonsters[i].x > arena.maxX + 90 {
                    removeIDs.insert(slingshotMonsters[i].id)
                }
                continue

            case .balloon:
                if slingshotMonsters[i].isFalling {
                    slingshotMonsters[i].vy -= Self.slingshotGravity * 0.85 * fdt
                    slingshotMonsters[i].x += slingshotMonsters[i].vx * fdt
                    slingshotMonsters[i].y += slingshotMonsters[i].vy * fdt
                    if slingshotMonsters[i].y <= arena.minY {
                        slingshotMonsters[i].y = arena.minY
                        // Crush nearby ground monsters on impact!
                        let landingX = slingshotMonsters[i].cx
                        for otherIdx in slingshotMonsters.indices where otherIdx != i {
                            let other = slingshotMonsters[otherIdx]
                            guard !other.isKnockedOut, !other.hasStolenSnack, other.y <= arena.minY + 24 else { continue }
                            if abs(other.cx - landingX) <= 58 {
                                slingshotBalloonCrushes += 1
                                hitSlingshotMonster(at: otherIdx, damage: 2, impactVx: (other.cx >= landingX ? 1 : -1) * 240, shattersArmor: false, arena: arena)
                            }
                        }
                        knockoutMonster(at: i, impactVx: slingshotMonsters[i].vx)
                    }
                    continue
                } else {
                    var balloon = slingshotMonsters[i]
                    balloon.bobPhase += dt * 3
                    let remaining = abs(cabinCenterX - balloon.cx)
                    let approach = min(arena.width * 0.30, max(120, balloon.targetY - arena.minY))
                    let travel = min(remaining, abs(balloon.vx) * fdt)
                    balloon.x += balloon.cx < cabinCenterX ? travel : -travel
                    let fraction = min(1, (remaining - travel) / approach)
                    let altitude = balloon.targetY - arena.minY + sin(balloon.bobPhase) * 8
                    balloon.y = arena.minY + altitude * fraction
                    slingshotMonsters[i] = balloon
                }

            case .runner:
                var runner = slingshotMonsters[i]
                let remaining = abs(cabinCenterX - runner.cx)
                let speed = abs(runner.vx) * (runner.isGliding ? 0.65 : 1)
                let travel = min(remaining, speed * fdt)
                runner.x += runner.cx < cabinCenterX ? travel : -travel
                if runner.isGliding {
                    // Reach the ground by the doorway, even from a nearby tall window.
                    let descent = (runner.y - arena.minY) * travel / max(1, remaining)
                    runner.y = max(arena.minY, runner.y - max(descent, -runner.vy * fdt))
                    if runner.y <= arena.minY {
                        runner.vy = 0
                        runner.isGliding = false
                    }
                }
                slingshotMonsters[i] = runner

            case .grunt, .bucket:
                slingshotMonsters[i].x += slingshotMonsters[i].vx * fdt
                slingshotMonsters[i].y = arena.minY
            }

            // Check if monster reached cabin doorway
            let reachedX = abs(slingshotMonsters[i].cx - cabinCenterX) <= (nestW * 0.42 + slingshotMonsters[i].width * 0.3)
            let reachedY = slingshotMonsters[i].y <= arena.minY + nestH * 0.65
            if reachedX && reachedY {
                handleMonsterStealSnack(at: i)
            }
        }

        if !removeIDs.isEmpty {
            slingshotMonsters.removeAll { removeIDs.contains($0.id) }
        }
    }

    private func handleMonsterStealSnack(at index: Int) {
        guard slingshotMonsters.indices.contains(index), slingshotPhase == .playing else { return }
        slingshotSnacks = max(0, slingshotSnacks - 1)
        slingshotCombo = 0
        slingshotCabinShakeTimer = 0.25

        // Monster turns around and sprints off-screen holding stolen snack overhead
        let escapeDir: CGFloat = slingshotMonsters[index].fromLeft ? -1 : 1
        slingshotMonsters[index].hasStolenSnack = true
        slingshotMonsters[index].isGliding = false
        slingshotMonsters[index].isFalling = false
        slingshotMonsters[index].y = slingshotArenaScreen.minY
        slingshotMonsters[index].vx = escapeDir * 145
        slingshotMonsters[index].vy = 0

        spawnFloatingText(
            at: CGPoint(x: nestPos.x + nestW * 0.5, y: nestPos.y + nestH + 34),
            text: L10n.tr("零食被偷了!!", en: "Snack stolen!!", ja: "おやつ奪われた!!"),
            colorHex: "FB7185"
        )
        SoundEffectsManager.shared.play(.hideSeekMiss)

        if slingshotSnacks <= 0 {
            finishSlingshotDefenseRound()
        }
    }

    func finishSlingshotDefenseRound() {
        guard slingshotPhase == .playing else { return }
        slingshotPhase = .summary
        hoveredSlingshotAim = false
        slingshotAiming = false
        slingshotAimingPetID = nil
        slingshotPullVector = .zero
        SoundEffectsManager.shared.play(.pinballGameOver)

        let participations: [SlingshotDefensePetParticipation] = slingshotParticipantIDs.compactMap { pid in
            guard let pet = pets.first(where: { $0.def.id == pid }) else { return nil }
            return SlingshotDefensePetParticipation(
                petID: pid,
                launches: pet.slingshot.launches,
                hits: pet.slingshot.hits,
                kills: pet.slingshot.kills,
                specialsUsed: pet.slingshot.specialsUsed,
                armorShatters: pet.slingshot.armorShatters
            )
        }

        let themeTag = (slingshotTheme == .snow) ? "snow" : "sunny"
        let savedBest: Int
        let isNewBest: Bool
        let gradeText: String
        if let store = miniGameRecords {
            let record = store.recordSlingshotDefenseRound(
                theme: themeTag,
                dualSide: slingshotDualSideRound,
                totalPets: max(1, participations.count),
                score: slingshotScore,
                kills: slingshotKills,
                maxCombo: slingshotMaxCombo,
                survivedSeconds: slingshotElapsed,
                bucketShatters: slingshotBucketShatters,
                balloonCrushes: slingshotBalloonCrushes,
                suppliesPopped: slingshotSuppliesPopped,
                specialsUsed: slingshotSpecialsUsed,
                participations: participations
            )
            slingshotLastRecord = record
            savedBest = max(store.slingshotDefense.bestScore, slingshotScore)
            isNewBest = record.isNewBest
            gradeText = record.grade.rawValue
            UserDefaults.standard.set(savedBest, forKey: Self.slingshotBestScoreKey)
            onSlingshotDefenseRecordSaved?()
        } else {
            let prevBest = UserDefaults.standard.integer(forKey: Self.slingshotBestScoreKey)
            isNewBest = slingshotScore > prevBest && slingshotScore > 0
            savedBest = max(prevBest, slingshotScore)
            if isNewBest {
                UserDefaults.standard.set(savedBest, forKey: Self.slingshotBestScoreKey)
            }
            if slingshotScore >= 1800 { gradeText = "S" }
            else if slingshotScore >= 1000 { gradeText = "A" }
            else if slingshotScore >= 450 { gradeText = "B" }
            else { gradeText = "C" }
        }

        slingshotLastSummary = SlingshotRoundSummary(
            score: slingshotScore,
            kills: slingshotKills,
            maxCombo: slingshotMaxCombo,
            survivedSeconds: slingshotElapsed,
            bestScore: savedBest,
            isNewBest: isNewBest,
            grade: gradeText
        )
    }

    // MARK: - Helpers

    private func nextSlingshotEntityID() -> Int {
        let id = slingshotNextEntityID
        slingshotNextEntityID += 1
        return id
    }

    private func spawnSlingshotSpeedLines(for p: Pet, count: Int, isGold: Bool) {
        let mag = max(1, hypot(p.vx, p.vy))
        let ux = p.vx / mag
        let uy = p.vy / mag
        let px = -uy
        let py = ux
        for _ in 0..<count {
            let lateral = CGFloat.random(in: -16...16)
            let back = CGFloat.random(in: 8...24)
            let len = CGFloat.random(in: 20...42)
            let sx = p.cx - ux * back + px * lateral
            let sy = p.cy - uy * back + py * lateral
            let life = Double.random(in: 0.14...0.24)
            slingshotSpeedLines.append(SlingshotSpeedLine(
                start: CGPoint(x: sx, y: sy),
                end: CGPoint(x: sx - ux * len, y: sy - uy * len),
                isGold: isGold,
                life: life,
                maxLife: life
            ))
        }
    }

    private func spawnFloatingText(at pt: CGPoint, text: String, colorHex: String) {
        slingshotFloatingTexts.append(SlingshotFloatingText(
            x: pt.x,
            y: pt.y,
            vy: 34,
            text: text,
            colorHex: colorHex,
            life: 0.95,
            maxLife: 0.95
        ))
    }
}
