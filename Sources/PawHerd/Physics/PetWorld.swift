import AppKit

enum StackAction { case none, playOnly, launchApp }
enum ActiveDesktopToy: Equatable { case laserPointer, hideAndSeek, petPinball, slingshotDefense }
enum NestRadialSubmenu: Equatable { case root, toyBox, pinballModes }
enum PinballSummaryAction: Equatable { case playAgain, switchMode, exit }

struct EdgeAttachment {
    let edge: PetEdge
    let position: CGFloat
    let facing: CGFloat
    let grip: WindowGrip?
}

struct SpatialGrid {
    private static let cellSize: CGFloat = 128
    private var buckets: [Int64: [Pet]] = [:]
    private var usedKeys: [Int64] = []

    mutating func rebuild(from pets: [Pet]) {
        for k in usedKeys {
            buckets[k]?.removeAll(keepingCapacity: true)
        }
        usedKeys.removeAll(keepingCapacity: true)
        for p in pets {
            let cx = Int32(floor(p.cx / Self.cellSize))
            let cy = Int32(floor(p.cy / Self.cellSize))
            let k = key(cx, cy)
            if buckets[k]?.isEmpty ?? true {
                usedKeys.append(k)
            }
            buckets[k, default: []].append(p)
        }
    }

    func query(minX: CGFloat, maxX: CGFloat, minY: CGFloat, maxY: CGFloat, body: (Pet) -> Bool) {
        let minCX = Int32(floor(minX / Self.cellSize))
        let maxCX = Int32(floor(maxX / Self.cellSize))
        let minCY = Int32(floor(minY / Self.cellSize))
        let maxCY = Int32(floor(maxY / Self.cellSize))
        guard minCX <= maxCX, minCY <= maxCY else { return }
        for cy in minCY...maxCY {
            for cx in minCX...maxCX {
                guard let list = buckets[key(cx, cy)], !list.isEmpty else { continue }
                for pet in list {
                    if !body(pet) { return }
                }
            }
        }
    }

    @inline(__always)
    private func key(_ x: Int32, _ y: Int32) -> Int64 {
        (Int64(x) << 32) | Int64(UInt32(bitPattern: y))
    }
}

struct SnowballPlaySession {
    enum Phase: Equatable {
        case charging
        case inFlight
        case impact
    }

    var participantIDs: [String]
    var throwerID: String
    var targetID: String
    var phase: Phase = .charging
    var successfulCounters = 0
    var throwsLaunched = 0
    var elapsed: Double = 0
    let throwLimit: Int
}

/// 跨显示器共享的物理与交互世界（全部采用 macOS 全局屏幕坐标系）。
final class PetWorld {
    typealias WindowFrames = [(id: Int, rect: CGRect)]

    var pets: [Pet] = []
    var visibleScreens: [CGRect] = []
    var screenFrames: [CGRect] = []
    var screenDockEdges: [BorderSurface?] = []
    var windows: [Int: WindowOutline] = [:]
    let windowFrames: (() -> WindowFrames?)?
    let windowQueryQueue = DispatchQueue(label: "pawherd.windows", qos: .userInitiated)
    struct WindowAccumulationState {
        var rect: CGRect
        var isStageCard: Bool
        var hasExposedTop: Bool
        var startTime: Double
        var lastMovedTime: Double?
    }

    var lastWindowQuery = -Double.infinity
    var windowSyncBurstUntil: Double = -Double.infinity
    var cachedWindowFrames: WindowFrames?
    var cachedStageManagerIDs: Set<Int> = []
    var transitioningWindowIDs: Set<Int> = []
    var screenLayoutRevision = 0
    var windowQueryInFlight = false
    var snowAccumulationProgress: CGFloat = 0
    var rainAccumulationProgress: CGFloat = 0
    var windAccumulationProgress: CGFloat = 0
    var atmosphereOutgoingWeather: ResolvedWeather?
    var atmosphereTransitionStartTime: Double?
    let atmosphereTransitionDuration = 0.9
    var windGustStrength: CGFloat = 0
    var windGustDirection: CGFloat = 1
    var windGustStartTime: Double = 0
    var windGustEndTime: Double = 0
    var nextWindGustAt: Double = .random(in: 5...9)
    var snowPlayCooldown: Double = .random(in: 14...22)
    var snowballPlaySession: SnowballPlaySession?
    var windowAccumulationStates: [Int: WindowAccumulationState] = [:]
    let behavior: PetBehavior
    var activeScratch: [Pet] = []
    var spatialGrid = SpatialGrid()
    var useSpatialGrid = false
    private var nextTimeDerivedRefresh: Double = 0
    var cachedHour: Int = Calendar.current.component(.hour, from: Date())
    private var nextHourRefresh: Double = 0

    var t: Double = 0

    // 鼠标悬停与拖拽状态（全局坐标）
    var hoveredPet: Pet?
    var hoveredNest = false
    var hoveredStackPet: Pet?
    var hoveredStackAction: StackAction = .none
    var radialMenuPet: Pet?
    var radialMenuNest = false
    var nestRadialSubmenu: NestRadialSubmenu = .root
    var radialProgress: CGFloat = 0
    var hoveredRadialAction: PetRadialAction?
    var pressedRadialAction: PetRadialAction?
    var hoveredExitToyButton = false
    var pressedExitToyButton = false
    var activeToy: ActiveDesktopToy?
    var isLaserActive: Bool { activeToy == .laserPointer }
    var isHideAndSeekActive: Bool { activeToy == .hideAndSeek }
    var isPetPinballActive: Bool { activeToy == .petPinball }
    var isSlingshotDefenseActive: Bool { activeToy == .slingshotDefense }
    var hasActiveToy: Bool { activeToy != nil }
    var desktopProps: [DesktopProp] = []
    var recentEvents: [WorldEvent] = []
    var miniGameRecords: MiniGameRecordStore?
    var miniGameGuideStore: MiniGameGuideStore?
    var isMiniGameGuidePaused = false
    var onRequestMiniGameGuide: ((MiniGameID, Bool) -> Void)?
    var hoveredHideHudHelp = false
    var pressedHideHudHelp = false
    var hoveredPinballHudHelp = false
    var pressedPinballHudHelp = false
    var hoveredSlingshotHudHelp = false
    var pressedSlingshotHudHelp = false
    var hideSeekSessionID = 0
    var hideSeekPhase: HideAndSeekPhase = .idle
    var hideSeekDifficulty: HideAndSeekDifficulty = .standard
    var hideSeekTimer: Double = 0
    var hideSeekSeekElapsed: Double = 0
    var hideSeekClicks = 0
    var hideSeekHits = 0
    var hideSeekCombo = 0
    var hideSeekMaxCombo = 0
    var hideSeekLastCatchElapsed: Double = -10
    var hideSeekWindowFlushCatches = 0
    var hideSeekDecoyRustleTimer: Double = 2.5
    var hideSeekCovers: [HideCoverProp] = []
    var hideSeekLastRecord: HideAndSeekRoundRecord?
    var hideSeekNewBadges: [HideAndSeekBadge] = []
    var hoveredHideCoverID: String?
    var hoveredHideSummaryCard = false
    var hoveredHideSummaryAction: HideSummaryAction?
    var pressedHideSummaryAction: HideSummaryAction?
    var onHideAndSeekRecordSaved: (() -> Void)?
    var onPetPinballRecordSaved: (() -> Void)?
    var onSlingshotDefenseRecordSaved: (() -> Void)?
    var onOpenGamesTab: (() -> Void)?
    var pinballSessionID = 0
    var pinballPhase: PetPinballPhaseState = .idle
    var pinballMode: PetPinballMode = .allHands
    var pinballDifficulty: PetPinballDifficulty = .standard
    var pinballArenaScreen: CGRect = .zero
    var pinballElapsed: Double = 0
    var pinballIntroTimer: Double = 0
    var pinballWaveTimer: Double = 0
    var pinballBouncesSinceWave: Int = 0
    var pinballCombo = 0
    var pinballMaxCombo = 0
    var pinballWindowHits = 0
    var pinballPetCollisions = 0
    var pinballClutchSaves = 0
    var pinballPeakAirborne = 0
    var pinballFullAirborneSeconds: Double = 0
    var pinballRevives = 0
    var pinballReviveComboProgress = 0
    var pinballLastStandingSeconds: Double = 0
    var pinballHadElimination = false
    var pinballPaddleX: CGFloat = 0
    var pinballPaddleVx: CGFloat = 0
    var pinballPaddleWidth: CGFloat = 138
    var pinballPaddleCompression: CGFloat = 0
    var pinballPaddleClutchGlow: Double = 0
    var pinballBumpers: [PinballBumper] = []
    var pinballBumperBlueprints: [PinballBumperBlueprint] = []
    var pinballEdgeFlashes: [PinballEdgeFlash] = []
    var pinballSparks: [PinballSpark] = []
    var pinballRings: [PinballRingEffect] = []
    var pinballSpeedLines: [PinballSpeedLine] = []
    var pinballHitstopTimer: Double = 0
    var pinballTelegraph: PinballTelegraph? = nil
    var pinballPairCooldowns: [String: Double] = [:]
    var pinballPropPetCooldowns: [String: Double] = [:]
    var pinballLastRecord: PetPinballRoundRecord?
    var pinballParticipantIDs: [String] = []
    var hoveredPinballHudExit = false
    var pressedPinballHudExit = false
    var hoveredPinballSummaryCard = false
    var hoveredPinballSummaryAction: PinballSummaryAction?
    var pressedPinballSummaryAction: PinballSummaryAction?
    var slingshotSessionID = 0
    var slingshotPhase: SlingshotDefensePhase = .idle
    var slingshotArenaScreen: CGRect = .zero
    var slingshotElapsed: Double = 0
    var slingshotIntroTimer: Double = 0
    var slingshotScore: Int = 0
    var slingshotKills: Int = 0
    var slingshotCombo: Int = 0
    var slingshotMaxCombo: Int = 0
    var slingshotSnacks: Int = 3
    var slingshotSpawnTimer: Double = 0
    var slingshotSupplyTimer: Double = 20
    var slingshotFrenzyTimer: Double = 0
    var slingshotHitstopTimer: Double = 0
    var slingshotCabinShakeTimer: Double = 0
    var slingshotReboundTimer: Double = 0
    var slingshotNextEntityID: Int = 1
    var slingshotAiming: Bool = false
    var slingshotAimStartPt: CGPoint = .zero
    var slingshotPullVector: CGVector = .zero
    var slingshotAimingPetID: String? = nil
    var slingshotBucketShatters: Int = 0
    var slingshotBalloonCrushes: Int = 0
    var slingshotSuppliesPopped: Int = 0
    var slingshotSpecialsUsed: Int = 0
    var slingshotDualSideRound: Bool = false
    var slingshotParticipantIDs: [String] = []
    var slingshotLastRecord: SlingshotDefenseRoundRecord? = nil
    var slingshotLastSummary: SlingshotRoundSummary? = nil
    var slingshotMonsters: [SlingshotMonster] = []
    var slingshotDebris: [SlingshotDebris] = []
    var slingshotWarnings: [SlingshotEdgeWarning] = []
    var slingshotMiniProjectiles: [SlingshotMiniProjectile] = []
    var slingshotLaunchPuffs: [SlingshotLaunchPuff] = []
    var slingshotPopRings: [SlingshotPopRing] = []
    var slingshotShockwaves: [SlingshotShockwave] = []
    var slingshotDustPuffs: [SlingshotDustPuff] = []
    var slingshotSpeedLines: [SlingshotSpeedLine] = []
    var slingshotFloatingTexts: [SlingshotFloatingText] = []
    var hoveredSlingshotAim = false
    var hoveredSlingshotHudExit = false
    var pressedSlingshotHudExit = false
    var hoveredSlingshotSummaryCard = false
    var hoveredSlingshotSummaryAction: SlingshotSummaryAction?
    var pressedSlingshotSummaryAction: SlingshotSummaryAction?
    var laserSessionID = 0
    var laserPersistentQuota = 1
    var laserElapsed: Double = 0
    var laserGlobalQuipCooldown: Double = 0
    var laserCursorPos: CGPoint?
    var laserLastDotSample: CGPoint?
    var laserPenPos: CGPoint = .zero
    var laserDotPos: CGPoint = .zero
    var laserDotSurface: BorderSurface = .floor
    var laserDotWindowID: Int?
    var laserDotSpan: ClosedRange<CGFloat> = 0...0
    var laserTrail: [CGPoint] = []
    var laserDotInitialized = false
    var onActiveToyChanged: (() -> Void)?
    var onModeChanged: (() -> Void)?
    var onNestArrival: (() -> Void)?
    var onOpenPetSpace: (() -> Void)?
    var onOpenPetDexEncounters: (() -> Void)?
    var onOpenAchievements: (() -> Void)?
    var onLetAllOut: (() -> Void)?
    var onSleepAllInNest: (() -> Void)?
    var onResetAllAuto: (() -> Void)?
    var radialMenuOpen: Bool { radialMenuPet != nil || radialMenuNest }
    var wildEncounterCount: Int = 0
    var wildEncounterAlertsEnabled: Bool = true
    var readyAchievementCount: Int = 0
    var maxDesktopPets: Int? = EncounterSettings.defaultMaxDesktopPets
    var reachedDesktopPetLimit: Int? {
        guard let limit = maxDesktopPets else { return nil }
        return pets.lazy.filter { !$0.inNest }.count >= limit ? limit : nil
    }
    var showsCabinEncounterAlert: Bool { wildEncounterCount > 0 && wildEncounterAlertsEnabled }
    var showsCabinAchievementAlert: Bool { readyAchievementCount > 0 }
    var dragPet: Pet?
    var grabStartedAt = 0.0
    var dragOffset = CGPoint.zero
    var dragFacing: CGFloat = 1
    var downPoint = CGPoint.zero
    var dragMoved = false
    var samples: [(CGPoint, Double)] = []
    var cursorMovedAt = -Double.infinity
    var lastMousePos: CGPoint?

    // 右下角宠物小窝状态
    var nestPos = CGPoint(x: 1000, y: 0)
    struct NestPlacement: Codable {
        let displayID: String
        let horizontalFraction: CGFloat

        static let key = "pawherd.nestPlacement"

        static func load(from defaults: UserDefaults) -> NestPlacement? {
            guard let data = defaults.data(forKey: key),
                  let placement = try? JSONDecoder().decode(Self.self, from: data),
                  (0...1).contains(placement.horizontalFraction) else { return nil }
            return placement
        }

        func save(to defaults: UserDefaults) {
            if let data = try? JSONEncoder().encode(self) {
                defaults.set(data, forKey: Self.key)
            }
        }
    }

    var nestPlacement: NestPlacement?
    var onNestPlaced: ((NestPlacement) -> Void)?
    private var displayIDs: [String] = []
    var nestUserMoved = false
    var draggingNest = false
    var nestDragOffset = CGPoint.zero
    var nestFallTargetY: CGFloat?
    var nestFallVelocity: CGFloat = 0
    var nestFalling: Bool { nestFallTargetY != nil }
    var nestExpanded = false
    var expandProgress: CGFloat = 0
    var nestToast: String?
    var nestToastTimer: Double = 0

    let stackCardW: CGFloat = 262
    let stackCardH: CGFloat = 56
    let stackGap: CGFloat = 6

    struct CabinEnvironment: Equatable {
        var weather: ResolvedWeather = .sunny
        var isNight: Bool = false
        var intensity: CGFloat = 1.0
        var desktopAtmosphereEnabled: Bool = false
        var coversWindows: Bool = false
        var snowProgress: CGFloat = 0
        var rainProgress: CGFloat = 0
        var windProgress: CGFloat = 0
        var weatherOpacity: CGFloat = 1
        var outgoingWeather: ResolvedWeather?
        var outgoingWeatherOpacity: CGFloat = 0

        var hasAccumulationToRender: Bool {
            snowProgress > 0 || rainProgress > 0 || windProgress > 0
        }

        var hasVisibleAtmosphere: Bool {
            desktopAtmosphereEnabled || hasAccumulationToRender || outgoingWeatherOpacity > 0.001
        }
    }

    var cabinEnv = CabinEnvironment()

    func refreshCabinEnvironment() {
        let mgr = AppearanceManager.shared
        let isNight = mgr.isDark
        let lighting = RoomTimeLighting.current(isDark: isNight)
        let weather = lighting.weather.kind
        let enabled = mgr.desktopAtmosphereEnabled

        if cabinEnv.desktopAtmosphereEnabled,
           !enabled || weather != cabinEnv.weather {
            atmosphereOutgoingWeather = cabinEnv.weather
            atmosphereTransitionStartTime = t
        } else if enabled, !cabinEnv.desktopAtmosphereEnabled {
            atmosphereOutgoingWeather = nil
            atmosphereTransitionStartTime = t
        }

        if enabled {
            switch weather {
            case .snow:
                snowAccumulationProgress = max(snowAccumulationProgress, 0.06)
            case .rain:
                rainAccumulationProgress = max(rainAccumulationProgress, 0.06)
            case .wind:
                windAccumulationProgress = max(windAccumulationProgress, 0.06)
            case .sunny:
                break
            }
        }
        cabinEnv = CabinEnvironment(
            weather: weather,
            isNight: isNight,
            intensity: lighting.weather.intensity,
            desktopAtmosphereEnabled: enabled,
            coversWindows: mgr.desktopWeatherWindowMode == .coverWindows,
            snowProgress: snowAccumulationProgress,
            rainProgress: rainAccumulationProgress,
            windProgress: windAccumulationProgress,
            weatherOpacity: enabled ? 1 : 0,
            outgoingWeather: atmosphereOutgoingWeather,
            outgoingWeatherOpacity: atmosphereOutgoingWeather == nil ? 0 : 1
        )
        updateAtmosphereVisualTransition()
    }

    func triggerWindowSyncBurst(duration: Double = 0.8) {
        windowSyncBurstUntil = max(windowSyncBurstUntil, t + duration)
    }

    func syncWindowAccumulationStates() {
        let activeIDs = Set(windows.keys)
        for id in windowAccumulationStates.keys where !activeIDs.contains(id) {
            windowAccumulationStates.removeValue(forKey: id)
        }
        for (id, outline) in windows {
            let hasExposedTop = !(outline.exposed[.floor] ?? []).isEmpty
            let isStageCard = outline.stageManagerTilt != nil
            if var state = windowAccumulationStates[id] {
                let movedSmall = abs(state.rect.minX - outline.rect.minX) > 4
                    || abs(state.rect.maxY - outline.rect.maxY) > 4
                    || abs(state.rect.width - outline.rect.width) > 4
                    || abs(state.rect.height - outline.rect.height) > 4
                let movedLarge = abs(state.rect.minX - outline.rect.minX) > 20
                    || abs(state.rect.maxY - outline.rect.maxY) > 20
                    || abs(state.rect.width - outline.rect.width) > 24
                    || abs(state.rect.height - outline.rect.height) > 24
                    || state.isStageCard != isStageCard
                    || (!state.hasExposedTop && hasExposedTop)
                    || transitioningWindowIDs.contains(id)
                if movedSmall {
                    state.lastMovedTime = t
                }
                if movedLarge {
                    state.startTime = t
                }
                state.rect = outline.rect
                state.isStageCard = isStageCard
                state.hasExposedTop = hasExposedTop
                windowAccumulationStates[id] = state
            } else {
                windowAccumulationStates[id] = WindowAccumulationState(
                    rect: outline.rect,
                    isStageCard: isStageCard,
                    hasExposedTop: hasExposedTop,
                    startTime: t,
                    lastMovedTime: nil
                )
            }
        }
    }

    func isWindowSettling(_ windowID: Int) -> Bool {
        if transitioningWindowIDs.contains(windowID) { return true }
        guard let lastMoved = windowAccumulationStates[windowID]?.lastMovedTime else { return false }
        return (t - lastMoved) < 0.22
    }

    func windowSnowProgress(for windowID: Int) -> CGFloat {
        windowAccumulationProgress(for: windowID, baseProgress: cabinEnv.snowProgress)
    }

    func windowAccumulationProgress(for windowID: Int, baseProgress: CGFloat) -> CGFloat {
        guard let state = windowAccumulationStates[windowID] else {
            return baseProgress
        }
        if t == 0 && state.startTime == 0 && baseProgress >= 0.99 {
            return baseProgress
        }
        let age = max(0, t - state.startTime)
        return min(baseProgress, CGFloat(0.06 + age / 40.0))
    }

    var nestW: CGFloat { CGFloat(PortalArtwork.width) * PortalArtwork.pixel }
    var nestH: CGFloat { CGFloat(PortalArtwork.height) * PortalArtwork.pixel }
    var nestContentH: CGFloat { nestH }
    var nestHitRect: CGRect { CGRect(x: nestPos.x - 4, y: nestPos.y - 2, width: nestW + 8, height: nestContentH + ((showsCabinEncounterAlert || showsCabinAchievementAlert) ? 16 : 4)) }
    var nestDropRect: CGRect { CGRect(x: nestPos.x, y: nestPos.y, width: nestW, height: nestH + 12).insetBy(dx: -20, dy: -16) }

    let gravity: CGFloat = 1400
    var greetings: [String] {
        switch L10n.current {
        case .zhHans: return ["嗨!", "又是你!", "让一让~", "贴贴", "你 token 吃饱没?", "卷不动了"]
        case .en: return ["Hi!", "Oh, hey!", "Coming through~", "Boop!", "Got any tokens?", "Brain fried…"]
        case .ja: return ["やあ!", "また会ったね!", "通るよ~", "すりすり", "トークン足りてる?", "もう限界…"]
        }
    }
    var workLines: [String] {
        switch L10n.current {
        case .zhHans: return ["敲代码中…", "⌨️⌨️⌨️", "思考中…", "改 bug 中", "全力输出!"]
        case .en: return ["Coding…", "⌨️⌨️⌨️", "Thinking…", "Squashing bugs", "Full speed!"]
        case .ja: return ["コーディング中…", "⌨️⌨️⌨️", "思考中…", "バグ修正中", "フル稼働!"]
        }
    }
    var hungryLines: [String] {
        switch L10n.current {
        case .zhHans: return ["好饿…", "喂点 token 吧🥺", "饿扁了…", "好久没翻我牌子了"]
        case .en: return ["So hungry…", "Feed me tokens 🥺", "Starving…", "Long time no see"]
        case .ja: return ["お腹すいた…", "トークンちょうだい🥺", "ぺこぺこ…", "しばらく放置されてる"]
        }
    }
    var pettingLines: [String] {
        switch L10n.current {
        case .zhHans: return ["呼噜呼噜~", "好舒服!", "再摸一会儿~", "被揉扁啦♡", "电量+10%"]
        case .en: return ["Purr purr~", "So cozy!", "A bit more~", "Squished ♡", "Battery +10%"]
        case .ja: return ["ごろごろ~", "気持ちいい!", "もっとなでて~", "もちもち♡", "バッテリー+10%"]
        }
    }
    var angryLines: [String] {
        switch L10n.current {
        case .zhHans: return ["别摸啦! 要秃了!", "哼! 自己玩去!", "没空, 改 bug 呢!", "手拿开!"]
        case .en: return ["Stop! I'll go bald!", "Hmph! Play by yourself!", "Busy fixing bugs!", "Hands off!"]
        case .ja: return ["なですぎ! ハゲる!", "ふん! ひとりであそんで!", "今バグ直し中!", "手どけて!"]
        }
    }
    var tickleLines: [String] {
        switch L10n.current {
        case .zhHans: return ["哈哈哈好痒!", "停停停!", "别挠啦哈哈!"]
        case .en: return ["Haha that tickles!", "Stop stop stop!", "No more tickles!"]
        case .ja: return ["あははくすぐったい!", "ストップ!", "やめてってばw"]
        }
    }
    var sleepyPetLines: [String] {
        switch L10n.current {
        case .zhHans: return ["好舒服…睡着了…", "摸困了…zZz", "电量休眠中…"]
        case .en: return ["So comfy… zZz", "Got sleepy… zZz", "Low-power nap…"]
        case .ja: return ["気持ちよくて…寝そう…", "眠くなってきた…zZz", "省電力モード…"]
        }
    }
    var shyLines: [String] {
        switch L10n.current {
        case .zhHans: return ["突、突然摸头干嘛…", "笨蛋…", "才没有开心呢!"]
        case .en: return ["W-why the sudden pats…", "Dummy…", "I'm NOT happy or anything!"]
        case .ja: return ["きゅ、急になでないで…", "ばか…", "べ、別に嬉しくないし!"]
        }
    }
    var pokeHappyLines: [String] {
        switch L10n.current {
        case .zhHans: return ["嘿咻!", "干嘛呀~", "找我写代码?", "蹦跶!"]
        case .en: return ["Hop!", "What's up~", "Need some code?", "Boing!"]
        case .ja: return ["よっと!", "なあに~", "コード書く?", "ぴょん!"]
        }
    }
    var pokeStartleLines: [String] {
        switch L10n.current {
        case .zhHans: return ["哇! 吓我一跳!", "谁捅我?!", "吓死宝宝了!"]
        case .en: return ["Whoa! You startled me!", "Who poked me?!", "My heart jumped!"]
        case .ja: return ["わっ! びっくりした!", "誰がつついた?!", "心臓とまるかと思った!"]
        }
    }
    var pokeSpinLines: [String] {
        switch L10n.current {
        case .zhHans: return ["看我托马斯回旋!", "接招!", "转圈圈~"]
        case .en: return ["Watch my spin!", "Take this!", "Spinning around~"]
        case .ja: return ["華麗なスピン!", "くらえ!", "ぐるぐる~"]
        }
    }
    var pokeFaintLines: [String] {
        switch L10n.current {
        case .zhHans: return ["HP -1…", "我死了…除非给 token", "被点穴了…"]
        case .en: return ["HP -1…", "KO'd… send tokens", "Critical hit…"]
        case .ja: return ["HP -1…", "やられた…トークンで蘇生して", "ツボ押された…"]
        }
    }
    var pokeAngryLines: [String] {
        switch L10n.current {
        case .zhHans: return ["别戳啦! 要戳穿了!", "再戳收费了!", "哼! 别捅我!"]
        case .en: return ["Quit poking!", "One more poke and I charge!", "Hmph! Hands off!"]
        case .ja: return ["つつきすぎ! 穴あく!", "次は有料だよ!", "ふん! さわらないで!"]
        }
    }

    var sleepingPets: [Pet] {
        pets.filter { $0.inNest }.sorted {
            if $0.level != $1.level { return $0.level > $1.level }
            return $0.def.id < $1.def.id
        }
    }

    var activePets: [Pet] { pets.filter { !$0.inNest } }

    enum DesktopAnimationTier: Int, Comparable {
        case idle = 0
        case low = 1
        case medium = 2
        case high = 3

        static func < (lhs: DesktopAnimationTier, rhs: DesktopAnimationTier) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    var desktopAnimationTier: DesktopAnimationTier {
        let radialAnimating = radialProgress > 0.001 && radialProgress < 0.999
        let expandAnimating = expandProgress > 0.001 && expandProgress < 0.999
        if isDragging || nestFalling || radialAnimating || expandAnimating || isLaserActive || isHideAndSeekActive || isPetPinballActive || isSlingshotDefenseActive {
            return .high
        }

        var hasAnyDesktopPet = false
        var hasMediumMotion = radialMenuOpen || nestExpanded || hoveredNest || draggingNest || nestToast != nil

        for p in pets where !p.inNest {
            hasAnyDesktopPet = true
            if p.weather.play != nil || p.state == .fall || p.state == .drag || p.edgeLeap != nil
                || p.petTickleShakeTimer > 0 || !p.particles.isEmpty
                || abs(p.petSquish) > 0.01 || p.compression > 0.01
                || p.weather.snowballChargeTimer > 0 || p.weather.snowballHitTimer > 0 {
                return .high
            }
            if p.gaze.moving || p.state == .walk || p.state == .climbWindow || p.state == .returningToNest || p.activity == .stretch {
                hasMediumMotion = true
            }
        }

        var tier: DesktopAnimationTier
        if hasMediumMotion {
            tier = .medium
        } else {
            tier = (hasAnyDesktopPet || showsCabinEncounterAlert || showsCabinAchievementAlert) ? .low : .idle
        }

        if cabinEnv.desktopAtmosphereEnabled {
            let atmosphereFloor: DesktopAnimationTier = cabinEnv.weather == .sunny ? .low : .medium
            if tier < atmosphereFloor { tier = atmosphereFloor }
        } else if cabinEnv.outgoingWeatherOpacity > 0.001 {
            if tier < .medium { tier = .medium }
        } else if cabinEnv.hasAccumulationToRender, tier < .low {
            tier = .low
        }
        return tier
    }

    var hasActiveDesktopAnimation: Bool {
        pets.contains(where: { !$0.inNest })
            || showsCabinEncounterAlert
            || showsCabinAchievementAlert
            || cabinEnv.hasVisibleAtmosphere
            || expandProgress > 0
            || radialProgress > 0
            || nestExpanded
            || radialMenuOpen
            || hoveredNest
            || draggingNest
            || nestFalling
            || nestToast != nil
            || isLaserActive
            || isHideAndSeekActive
            || isPetPinballActive
            || isSlingshotDefenseActive
    }

    func occludingWindowRects(intersecting screen: CGRect) -> [DesktopAtmosphere.WindowOccluder] {
        guard !windows.isEmpty else { return [] }
        return windows.values
            .sorted { $0.id < $1.id }
            .compactMap { window in
                let clipped = window.rect.intersection(screen)
                guard !clipped.isNull && clipped.width > 1 && clipped.height > 1 else { return nil }
                return DesktopAtmosphere.WindowOccluder(
                    bounds: clipped,
                    fullRect: window.rect,
                    tilt: window.stageManagerTilt
                )
            }
    }

    func atmosphereAccumulationSpans(
        intersecting screen: CGRect,
        coversWindows: Bool,
        maxWindowSpans: Int = 8
    ) -> [DesktopAtmosphere.AccumulationSpan] {
        var result: [DesktopAtmosphere.AccumulationSpan] = []
        let floorGrowthStep = DesktopAtmosphere.quantizedGrowthStep(cabinEnv.snowProgress)
        let floorRainGrowthStep = DesktopAtmosphere.quantizedGrowthStep(cabinEnv.rainProgress)
        let floorWindGrowthStep = DesktopAtmosphere.quantizedGrowthStep(cabinEnv.windProgress)

        // 1. 房屋所在的那一层（屏幕底部地面层，始终可积累；避让窗口模式下会扣除被窗口盖住的区间）
        let floorStart = screen.minX + 2
        let floorEnd = screen.maxX - 2
        if floorEnd - floorStart >= 24 {
            var floorSpans: [ClosedRange<CGFloat>] = [floorStart...floorEnd]
            if !coversWindows {
                let floorBandTop = screen.minY + 14
                for w in windows.values.sorted(by: { $0.id < $1.id }) {
                    guard w.rect.minY < floorBandTop && w.rect.maxY > screen.minY else { continue }
                    let cutLo = w.rect.minX
                    let cutHi = w.rect.maxX
                    floorSpans = floorSpans.flatMap { seg -> [ClosedRange<CGFloat>] in
                        guard cutLo < seg.upperBound && cutHi > seg.lowerBound else { return [seg] }
                        var next: [ClosedRange<CGFloat>] = []
                        if cutLo > seg.lowerBound { next.append(seg.lowerBound...cutLo) }
                        if cutHi < seg.upperBound { next.append(cutHi...seg.upperBound) }
                        return next
                    }
                }
            }
            for (idx, span) in floorSpans.enumerated() where span.upperBound - span.lowerBound >= 24 {
                result.append(DesktopAtmosphere.AccumulationSpan(
                    id: 10_000 + idx,
                    startY: screen.minY,
                    endY: screen.minY,
                    range: span,
                    isWindowTop: false,
                    growthStep: floorGrowthStep,
                    rainGrowthStep: floorRainGrowthStep,
                    windGrowthStep: floorWindGrowthStep
                ))
            }
        }

        // 2. 窗口顶部边缘：仅在「避让窗口（不路过窗口）」模式下作为积累层（支持台前调度斜边）
        guard !coversWindows, maxWindowSpans > 0, !windows.isEmpty else {
            return result
        }
        let minY = screen.minY + 24
        let maxY = screen.maxY - 12
        guard minY < maxY else { return result }

        var candidates: [DesktopAtmosphere.AccumulationSpan] = []
        for w in windows.values {
            guard !isWindowSettling(w.id) else { continue }
            guard let spans = w.exposed[.floor] else { continue }
            let growthStep = DesktopAtmosphere.quantizedGrowthStep(windowSnowProgress(for: w.id))
            let rainGrowthStep = DesktopAtmosphere.quantizedGrowthStep(
                windowAccumulationProgress(for: w.id, baseProgress: cabinEnv.rainProgress)
            )
            let windGrowthStep = DesktopAtmosphere.quantizedGrowthStep(
                windowAccumulationProgress(for: w.id, baseProgress: cabinEnv.windProgress)
            )
            for span in spans {
                let lo = max(span.lowerBound + 6, screen.minX + 6)
                let hi = min(span.upperBound - 6, screen.maxX - 6)
                guard hi - lo >= 48 else { continue }
                let startY = w.stageManagerTilt?.topY(atX: lo, in: w.rect) ?? w.rect.maxY
                let endY = w.stageManagerTilt?.topY(atX: hi, in: w.rect) ?? w.rect.maxY
                guard min(startY, endY) >= minY, max(startY, endY) <= maxY else { continue }
                candidates.append(DesktopAtmosphere.AccumulationSpan(
                    id: w.id,
                    startY: startY,
                    endY: endY,
                    range: lo...hi,
                    isWindowTop: true,
                    growthStep: growthStep,
                    rainGrowthStep: rainGrowthStep,
                    windGrowthStep: windGrowthStep
                ))
            }
        }
        candidates.sort {
            if $0.minY != $1.minY { return $0.minY > $1.minY }
            if $0.range.lowerBound != $1.range.lowerBound { return $0.range.lowerBound < $1.range.lowerBound }
            return $0.id < $1.id
        }
        result.append(contentsOf: candidates.prefix(maxWindowSpans))
        return result
    }

    func fillSortedActivePets(into buffer: inout [Pet]) {
        buffer.removeAll(keepingCapacity: true)
        for p in pets where !p.inNest {
            buffer.append(p)
        }
        if buffer.count > 1 {
            buffer.sort { $0.depth < $1.depth }
        }
    }

    func pickRandom(_ lines: [String]) -> String {
        lines.randomElement() ?? ""
    }

    init(behavior: PetBehavior = PetBehavior(),
         windowFrames: (() -> WindowFrames?)? = nil) {
        self.behavior = behavior
        self.windowFrames = windowFrames
    }

    // MARK: - 屏幕布局同步

    func updateScreens(_ screens: [CGRect], screenFrames: [CGRect]? = nil, dockEdges: [BorderSurface?]? = nil,
                       displayIDs: [String] = []) {
        self.displayIDs = displayIDs.count == screens.count ? displayIDs : []
        visibleScreens = screens.isEmpty ? [CGRect(x: 0, y: 0, width: 1440, height: 900)] : screens
        if let screenFrames, screenFrames.count == visibleScreens.count {
            self.screenFrames = screenFrames
        } else {
            self.screenFrames = visibleScreens
        }
        if let dockEdges, dockEdges.count == visibleScreens.count {
            screenDockEdges = dockEdges
        } else {
            screenDockEdges = Array(repeating: nil, count: visibleScreens.count)
        }
        screenLayoutRevision += 1
        cachedWindowFrames = nil
        lastWindowQuery = -.infinity
        if let placement = nestPlacement, let index = self.displayIDs.firstIndex(of: placement.displayID) {
            let screen = visibleScreens[index]
            let x = screen.minX + placement.horizontalFraction * max(0, screen.width - nestW)
            placeNestAtBottom(proposedX: x, on: screen)
        } else if !nestUserMoved || nestPlacement != nil, let primary = visibleScreens.first {
            placeNestAtBottom(proposedX: primary.maxX - nestW - 28, on: primary)
        } else {
            let frame = CGRect(origin: nestPos, size: CGSize(width: nestW, height: nestH))
            let center = CGPoint(x: frame.midX, y: frame.midY)
            let screen = screenForNestDrop(cursor: center, nestFrame: frame)
            placeNestAtBottom(proposedX: nestPos.x, on: screen)
        }
        if isPetPinballActive && !pinballArenaScreen.isEmpty {
            let updatedArena = screenContaining(CGPoint(x: pinballArenaScreen.midX, y: pinballArenaScreen.midY))
            pinballArenaScreen = updatedArena
            let halfW = pinballPaddleWidth / 2
            pinballPaddleX = min(max(updatedArena.minX + halfW + 4, pinballPaddleX), updatedArena.maxX - halfW - 4)
            for p in activePets where p.pinball.sessionID == pinballSessionID && (p.pinball.phase == .airborne || p.pinball.phase == .telegraph) {
                p.x = min(max(updatedArena.minX + 2, p.x), updatedArena.maxX - p.w - 2)
                p.y = min(max(pinballPaddleTopY + 4, p.y), updatedArena.maxY - p.h - 2)
            }
            syncPinballBumpersIfNeeded(force: true)
        }
        if isSlingshotDefenseActive {
            slingshotArenaScreen = screenContaining(nestPos)
        }
        // 防止显示器拔插后宠物悬在屏幕外
        for p in activePets where p.state != .drag {
            let anyContains = visibleScreens.contains { $0.insetBy(dx: -40, dy: -40).contains(CGPoint(x: p.cx, y: p.cy)) }
            let returning = p.state == .returningToNest
            if !anyContains {
                spawnOnDesktop(p, nearNest: returning)
                if returning { sendToNest(p, immediate: false) }
            } else if returning {
                p.nestRoute = nil
            }
        }
    }

    /// Maps a global point (including Menu Bar / Dock regions outside `visibleFrame`) to its display's `visibleFrame`.
    func screenForPoint(_ pt: CGPoint) -> CGRect {
        if let idx = screenFrames.firstIndex(where: { $0.contains(pt) }), idx < visibleScreens.count {
            return visibleScreens[idx]
        }
        return screenContaining(pt)
    }

    func screenContaining(_ pt: CGPoint) -> CGRect {
        if let s = visibleScreens.first(where: { $0.contains(pt) }) { return s }
        return visibleScreens.min(by: { distToRect(pt, $0) < distToRect(pt, $1) })
            ?? visibleScreens.first
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    func screenForNestDrop(cursor: CGPoint, nestFrame: CGRect) -> CGRect {
        if let screen = visibleScreens.first(where: { $0.contains(cursor) }) {
            return screen
        }

        let overlaps = visibleScreens.map { screen -> (screen: CGRect, area: CGFloat) in
            let intersection = screen.intersection(nestFrame)
            return (screen, intersection.isNull ? 0 : max(0, intersection.width) * max(0, intersection.height))
        }
        if let greatestOverlap = overlaps.map(\.area).max(), greatestOverlap > 0 {
            let candidates = overlaps.filter { $0.area == greatestOverlap }
            return candidates.min { distToRect(cursor, $0.screen) < distToRect(cursor, $1.screen) }?.screen
                ?? screenContaining(cursor)
        }

        return screenContaining(cursor)
    }

    func placeNestAtBottom(proposedX: CGFloat, on screen: CGRect) {
        nestFallTargetY = nil
        nestFallVelocity = 0
        nestPos = CGPoint(x: clampedNestX(proposedX, on: screen), y: screen.minY + 2)
    }

    func beginNestFall(from origin: CGPoint, on screen: CGRect) {
        let floorY = screen.minY + 2
        nestPos.x = clampedNestX(origin.x, on: screen)
        // The destination is final at mouse-up, even if the app quits mid-fall.
        if let index = visibleScreens.firstIndex(of: screen), displayIDs.indices.contains(index) {
            let travel = screen.width - nestW
            let fraction = travel > 0 ? (nestPos.x - screen.minX) / travel : 0.5
            let placement = NestPlacement(displayID: displayIDs[index], horizontalFraction: fraction)
            nestPlacement = placement
            onNestPlaced?(placement)
        }
        nestFallVelocity = 0
        if origin.y > floorY {
            nestPos.y = origin.y
            nestFallTargetY = floorY
        } else {
            nestPos.y = floorY
            nestFallTargetY = nil
        }
    }

    private func clampedNestX(_ proposedX: CGFloat, on screen: CGRect) -> CGFloat {
        let minX = screen.minX + 12
        let maxX = screen.maxX - nestW - 12
        guard maxX >= minX else { return screen.midX - nestW / 2 }
        return min(max(proposedX, minX), maxX)
    }

    private func updateNestFall(dt: Double) {
        guard !draggingNest, let targetY = nestFallTargetY else { return }
        let step = CGFloat(min(max(dt, 0), 1.0 / 30.0))
        guard step > 0 else { return }

        nestFallVelocity = min(1_600, nestFallVelocity + gravity * step)
        let nextY = nestPos.y - nestFallVelocity * step
        if nextY <= targetY {
            nestPos.y = targetY
            nestFallTargetY = nil
            nestFallVelocity = 0
        } else {
            nestPos.y = nextY
        }
    }

    private func distToRect(_ pt: CGPoint, _ r: CGRect) -> CGFloat {
        let dx = max(r.minX - pt.x, 0, pt.x - r.maxX)
        let dy = max(r.minY - pt.y, 0, pt.y - r.maxY)
        return hypot(dx, dy)
    }

    // MARK: - 出窝与回窝生命周期

    func spawnOnDesktop(_ p: Pet, nearNest: Bool = false) {
        if dragPet === p { dragPet = nil }
        p.inNest = false
        p.surface = .floor
        p.standingOn = nil
        p.windowGrip = nil
        p.edgeLeap = nil
        p.fallCanGrabWall = false
        p.compression = 0
        p.petSquish = 0
        p.petSquishVel = 0
        p.resetPetting()
        p.laser.reset()
        let fallbackScreen = visibleScreens.first ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let targetScreen = nearNest ? screenContaining(nestPos) : (visibleScreens.randomElement() ?? fallbackScreen)
        if nearNest {
            p.x = min(max(targetScreen.minX + 40, nestPos.x - .random(in: 60...320)), targetScreen.maxX - p.w - 40)
            p.y = targetScreen.maxY - p.h - .random(in: 20...140)
        } else {
            p.x = .random(in: (targetScreen.minX + 40)...max(targetScreen.minX + 41, targetScreen.maxX - p.w - 40))
            p.y = targetScreen.maxY - p.h - .random(in: 10...140)
        }
        p.vx = 0; p.vy = 0
        p.state = .fall
        p.facing = Bool.random() ? 1 : -1
    }

    func sendToNest(_ p: Pet, immediate: Bool) {
        guard !p.inNest, immediate || p.state != .returningToNest else { return }
        if dragPet === p { dragPet = nil }
        if radialMenuPet === p { closeRadialMenu() }
        p.petSquish = 0
        p.petSquishVel = 0
        p.resetPetting()
        p.laser.reset()
        endWeatherPlay(p)
        p.standingOn = nil
        p.windowGrip = nil
        p.edgeLeap = nil
        // Release anyone standing on top of p
        for o in activePets where o.standingOn === p {
            startFall(o)
        }
        if immediate {
            p.inNest = true
            p.state = .sleep
            p.bubble = nil
            return
        }
        p.surface = .floor
        p.vx = 0
        p.vy = 0
        p.state = .returningToNest
        p.say(L10n.tr("下班回窝咯~", en: "Clocking out, heading home~", ja: "おつかれさま、おうち帰る~"), 2.2)
    }

    func cancelNestReturn(_ p: Pet) {
        guard p.state == .returningToNest else { return }
        startFall(p)
        p.bubble = nil
    }

    private func updateNestReturn(_ p: Pet, _ dt: CGFloat) {
        let target = screenContaining(nestPos)
        let destination = CGPoint(x: nestPos.x + nestW / 2, y: target.minY)
        let position = CGPoint(x: p.cx, y: p.y)
        if p.nestRoute?.destination != destination {
            let source = screenContaining(CGPoint(x: p.cx, y: p.cy))
            p.nestRoute = NestRoute(from: position, source: source, to: destination,
                                    target: target, screens: visibleScreens)
            p.vy = 0
        }
        guard let waypoint = p.nestRoute?.waypoints.first else {
            p.vx = 0
            p.vy = 0
            p.inNest = true
            p.state = .sleep
            p.bubble = nil
            onNestArrival?()
            return
        }

        let dx = waypoint.x - position.x
        let dy = waypoint.y - position.y
        let distance = hypot(dx, dy)
        let speed: CGFloat
        if dx == 0 && dy < 0 {
            speed = min(max(0, -p.vy) + gravity * p.def.gravity * dt, 850)
        } else {
            speed = 180
        }
        if distance <= speed * dt {
            p.x = waypoint.x - p.w / 2
            p.y = waypoint.y
            p.nestRoute?.waypoints.removeFirst()
            // Clear the previous leg's velocity when the next leg begins.
            p.vy = 0
        } else {
            p.vy = dy / distance * speed
            p.x += dx / distance * speed * dt
            p.y += p.vy * dt
        }
        p.vx = dy == 0 && distance > 0 ? dx / distance * speed : 0
        if dx != 0 { p.facing = dx < 0 ? -1 : 1 }
    }

    func showNestToast(_ message: String, duration: Double = 3.2) {
        nestToast = message
        nestToastTimer = duration
    }

    /// 仅把宠物从窝里叫出来在桌面溜达，不启动对应软件（遵守手动桌面出行上限，不做自动轮换）
    @discardableResult
    func letOutToPlay(_ p: Pet, from origin: CGPoint) -> Bool {
        if p.inNest, let limit = reachedDesktopPetLimit {
            nestExpanded = false
            showNestToast(L10n.tr(
                "桌面出行已达上限（\(limit) 只），请先安排宠物回家",
                en: "Desktop limit reached (\(limit)). Send one home first.",
                ja: "お出かけ上限（\(limit) 匹）です。先に誰かをおうちに戻してね"
            ), duration: 3.4)
            return false
        }
        p.setMode(p.appRunning ? .auto : .forceOut)
        p.inNest = false
        p.surface = .floor
        p.standingOn = nil
        p.compression = 0
        p.x = origin.x
        p.y = origin.y
        p.facing = -1
        p.vx = .random(in: -210 ... -90)
        p.vy = 400
        p.state = .fall
        p.hearts(3)
        p.say(L10n.tr("出来放风咯~（未启动软件）", en: "Out for fresh air~ (app closed)", ja: "おさんぽタイム~（アプリ未起動）"), 2.8)
        nestExpanded = false
        onModeChanged?()
        return true
    }

    /// 唤醒宠物并同时启动对应软件
    func wakeAndLaunch(_ p: Pet, from origin: CGPoint? = nil) {
        p.setMode(.auto)
        p.wakeGraceUntil = Date().addingTimeInterval(35)
        AgentRuntime.launch(p.def)
        guard p.inNest else {
            p.say(L10n.tr("正在启动 \(p.def.localizedName)~", en: "Launching \(p.def.localizedName)~", ja: "\(p.def.localizedName) を起動中~"), 3.0)
            onModeChanged?()
            return
        }
        if let limit = reachedDesktopPetLimit {
            nestExpanded = false
            showNestToast(L10n.tr(
                "正在启动 \(p.def.localizedName)，桌面出行已达上限（\(limit) 只）",
                en: "Launching \(p.def.localizedName) (desktop limit: \(limit))",
                ja: "\(p.def.localizedName) を起動中（お出かけ上限: \(limit) 匹）"
            ), duration: 3.4)
            onModeChanged?()
            return
        }
        let origin = origin ?? CGPoint(x: nestPos.x, y: nestPos.y + 30)
        p.inNest = false
        p.appRunning = true
        p.surface = .floor
        p.standingOn = nil
        p.compression = 0
        p.x = origin.x
        p.y = origin.y
        p.facing = -1
        p.vx = .random(in: -230 ... -100)
        p.vy = 430
        p.state = .fall
        p.hearts(5)
        p.say(L10n.tr("醒啦！正在启动 \(p.def.localizedName)~", en: "Awake! Launching \(p.def.localizedName)~", ja: "起きたよ！\(p.def.localizedName) を起動中~"), 3.5)
        nestExpanded = false
        onModeChanged?()
    }

    /// 强制让桌面上的宠物回窝睡觉（不影响正在运行的软件）
    func forceBackToNest(_ p: Pet, immediate: Bool = false) {
        p.setMode(p.appRunning ? .forceSleep : .auto)
        p.wakeGraceUntil = .distantPast
        sendToNest(p, immediate: immediate)
        if !immediate {
            p.say(L10n.tr("那我先回窝补觉啦~💤", en: "Heading back for a nap~ 💤", ja: "おうちでひと眠りするね~💤"), 2.0)
        }
        onModeChanged?()
    }

    func restoreAutomaticPresence(_ p: Pet) {
        p.setMode(.auto)
        onModeChanged?()
    }

    // MARK: - 每帧更新

    func tick(_ dt: Double) {
        t += dt
        updateNestFall(dt: dt)
        updateAtmosphereVisualTransition()
        updateWeatherCycle()
        updateWeatherAccumulations(dt: dt)
        if t >= nextTimeDerivedRefresh {
            nextTimeDerivedRefresh = t + 1.0
            let now = Date()
            for p in pets { p.refreshTimeDerived(now: now) }
            if t >= nextHourRefresh {
                nextHourRefresh = t + 60.0
                cachedHour = Calendar.current.component(.hour, from: now)
            }
        }

        fillSortedActivePets(into: &activeScratch)
        let active = activeScratch
        refreshWindowGeometry(for: active)

        // 小窝展开过渡动画
        let hasSleepers = nestExpanded && pets.contains(where: { $0.inNest })
        if nestExpanded && !hasSleepers { nestExpanded = false }
        let targetExpand: CGFloat = hasSleepers ? 1 : 0
        expandProgress += (targetExpand - expandProgress) * min(1, CGFloat(dt) * 10)
        if abs(expandProgress - targetExpand) < 0.004 { expandProgress = targetExpand }

        // 右键像素环形菜单展开动画
        if let menuPet = radialMenuPet, menuPet.inNest || menuPet.state == .returningToNest {
            closeRadialMenu()
        }
        let targetRadial: CGFloat = radialMenuOpen ? 1 : 0
        radialProgress += (targetRadial - radialProgress) * min(1, CGFloat(dt) * 18)
        if abs(radialProgress - targetRadial) < 0.004 { radialProgress = targetRadial }

        if nestToastTimer > 0 {
            nestToastTimer -= dt
            if nestToastTimer <= 0 { nestToast = nil }
        }

        for p in active { p.stackLoad = 0 }
        for p in active where p.standingOn != nil {
            let weight = p.stackWeight
            var base = p.standingOn
            while let support = base, !support.inNest, support.grounded {
                support.stackLoad += weight
                base = support.standingOn
            }
        }

        useSpatialGrid = active.count >= 12
        if useSpatialGrid {
            spatialGrid.rebuild(from: active)
        }
        updateSnowballPlay(dt: dt, active: active)
        updateLaserPointer(dt: dt, active: active)
        if !isMiniGameGuidePaused {
            updateHideAndSeek(dt: dt, active: active)
            updatePetPinball(dt: dt, active: active)
            updateSlingshotDefense(dt: dt, active: active)
        }

        let fdt = CGFloat(dt)
        for p in active {
            let previousCenterX = p.cx
            updateStackCompression(p, fdt)
            updatePetSquish(p, fdt)
            update(p, fdt, active: active)
            p.dx = p.cx - previousCenterX
        }
        updateGaze(active, dt: dt)
    }

    func requestMiniGameGuide(for game: MiniGameID, isFirstLaunch: Bool) {
        isMiniGameGuidePaused = true
        slingshotAiming = false
        slingshotPullVector = .zero
        hoveredSlingshotAim = false
        dragPet = nil
        draggingNest = false
        onRequestMiniGameGuide?(game, isFirstLaunch)
    }

    func maybeAutoShowMiniGameGuide(for game: MiniGameID) {
        guard miniGameGuideStore?.shouldAutoShowIntro(for: game) == true else { return }
        requestMiniGameGuide(for: game, isFirstLaunch: true)
    }

    func resumeFromMiniGameGuide() {
        isMiniGameGuidePaused = false
    }

    private func updateStackCompression(_ p: Pet, _ dt: CGFloat) {
        // 逐层递减形变增量，让高塔底部仍能看清五官。
        let target = min(Pet.maxStackCompression, 0.68 * p.stackLoad / (1.3 + p.stackLoad))
        guard p.compression != target else { return }
        let centerX = p.cx
        let step = dt * (target > p.compression ? 2.1 : 1.6)
        p.compression += max(-step, min(step, target - p.compression))
        p.x = centerX - p.w / 2
    }

    private func updatePetSquish(_ p: Pet, _ dt: CGFloat) {
        if p.pettingTimer > 0 {
            p.pettingTimer = max(0, p.pettingTimer - Double(dt))
            p.petHoldDuration += Double(dt)
            if p.pettingTimer == 0 {
                p.petHoldDuration = 0
                p.petRollResolved = false
            }
        }
        if p.petCooldown > 0 { p.petCooldown = max(0, p.petCooldown - Double(dt)) }
        if p.petTickleShakeTimer > 0 { p.petTickleShakeTimer = max(0, p.petTickleShakeTimer - Double(dt)) }
        if p.petHeartCooldown > 0 { p.petHeartCooldown = max(0, p.petHeartCooldown - Double(dt)) }
        if p.petQuipCooldown > 0 { p.petQuipCooldown = max(0, p.petQuipCooldown - Double(dt)) }
        if p.petSprintTimer > 0 {
            p.petSprintTimer = max(0, p.petSprintTimer - Double(dt))
            if p.petSprintTimer == 0 {
                p.petSprintSpeedMul = 1
                if p.petShyLookBack {
                    p.petShyLookBack = false
                    p.facing *= -1
                    p.state = .idle
                    p.stateTimer = 1.6
                }
            }
        }
        if !p.isBeingPetted && p.petRubAccum > 0 {
            p.petRubAccum = max(0, p.petRubAccum - 45 * dt)
        }
        if !p.grounded || dragPet === p || radialMenuPet === p {
            p.resetPetting()
        }

        if p.pokeFaintTimer > 0 {
            p.pokeFaintTimer = max(0, p.pokeFaintTimer - Double(dt))
        }
        if p.pokeSpinTimer > 0 {
            p.pokeSpinTimer = max(0, p.pokeSpinTimer - Double(dt))
            p.pokeSpinFlipTimer -= Double(dt)
            if p.pokeSpinFlipTimer <= 0 {
                p.facing *= -1
                p.pokeSpinFlipTimer = 0.11
            }
        }

        let target: CGFloat = (p.isFainting || p.laser.pileupTimer > PetLaserState.pileupDuration - 0.25)
            ? 0.32
            : (p.isBeingPetted ? (0.26 + 0.03 * CGFloat(sin(t * 14))) : p.weather.snowballSquish)
        guard abs(p.petSquish - target) > 0.0005 || abs(p.petSquishVel) > 0.0005 else {
            p.petSquish = target
            p.petSquishVel = 0
            return
        }
        let centerX = p.cx
        let stiffness: CGFloat = p.isBeingPetted ? 180 : 210
        let damping: CGFloat = p.isBeingPetted ? 18 : 13.5
        let acc = (target - p.petSquish) * stiffness - p.petSquishVel * damping
        p.petSquishVel += acc * dt
        p.petSquish = min(0.34, max(-0.08, p.petSquish + p.petSquishVel * dt))
        p.x = centerX - p.w / 2
    }

    private func update(_ p: Pet, _ dt: CGFloat, active: [Pet]) {
        if p.state.usesLocomotionFrames {
            if p.surface.isWall {
                let stride = ClimbStep.stride * p.px * p.def.sprite.pixelDensity
                let distance = abs(edgeStep(p, dt))
                p.motionPlayer.advance(by: distance, perFrame: stride, count: ClimbStep.clip.count)
            } else {
                let interval: Double
                if p.state == .returningToNest {
                    interval = 0.09
                } else if p.state == .climbWindow {
                    interval = 0.06
                } else if p.surface == .ceiling {
                    interval = p.hunger == .skinny ? 0.22 : 0.17
                } else {
                    interval = p.working ? 0.1 : (p.hunger == .skinny ? 0.22 : 0.16)
                }
                p.motionPlayer.advance(by: dt, perFrame: interval, count: SpriteMotionArtwork.frameCount)
            }
        }

        p.blinkTimer -= Double(dt)
        if p.blinkTimer <= 0 {
            p.blinking.toggle()
            p.blinkTimer = p.blinking ? 0.12 : .random(in: 2.2...5.5)
        }
        if p.bubbleTimer > 0 {
            p.bubbleTimer -= Double(dt)
            if p.bubbleTimer <= 0 { p.bubble = nil }
        }
        p.meetCooldown -= Double(dt)
        p.updateParticles(dt)
        resolveSnowballHits(for: p, active: active)
        updateWeatherPet(p, dt: Double(dt), active: active)

        if p.weather.snowballChargeTimer > 0 || p.weather.snowballHitTimer > 0 {
            return
        }
        if isSnowballSessionParticipant(p) {
            p.state = .idle
            p.activity = .idle
            p.activityDuration = 0
            p.stateTimer = 0
            return
        }

        let hasStackPassenger = p.stackLoad > 0
        if radialMenuPet === p, !hasStackPassenger { return }
        if (p.isBeingPetted || p.isFainting), !hasStackPassenger { return }
        if dragPet === p, !dragMoved, !hasStackPassenger { return }
        if p.laser.pileupTimer > 0 && p.state != .fall { return }
        if isHideAndSeekActive && p.hideSeek.phase != .none && p.hideSeek.phase != .caught && p.hideSeek.phase != .escaped {
            return
        }
        if isPetPinballActive && p.pinball.sessionID == pinballSessionID
            && (p.pinball.phase == .waiting || p.pinball.phase == .telegraph || p.pinball.phase == .airborne) {
            return
        }
        if isSlingshotDefenseActive && p.slingshot.sessionID == slingshotSessionID && p.slingshot.phase != .none {
            return
        }

        switch p.state {
        case .drag:
            updateDragPose(p, center: CGPoint(x: p.cx, y: p.cy))
            return

        case .returningToNest:
            updateNestReturn(p, dt)
            return

        case .climbWindow:
            // 窗口上移时的丝滑爬升效果
            let sAbove = support(for: p, minY: p.y - 8, maxY: p.y + 130, active: active)
            if sAbove.hasSupport {
                p.climbTargetY = sAbove.y
            }
            let step = 420 * dt
            if p.y + step >= p.climbTargetY {
                p.y = p.climbTargetY
                p.state = .idle
                p.stateTimer = .random(in: 0.6...1.6)
            } else {
                p.y += step
                // 检查窗口是否中途被拖走了
                if !sAbove.hasSupport && p.y > screenContaining(CGPoint(x: p.cx, y: p.cy)).minY + 4 {
                    startFall(p)
                }
            }
            return

        case .fall:
            if p.edgeLeap != nil {
                updateEdgeLeap(p, dt)
                return
            }
            p.surface = .floor
            let prevY = p.y
            let start = CGPoint(x: p.cx, y: p.cy)
            let fallGravity = p.weather.floatTimer > 0 ? gravity * 0.28 : gravity
            p.vy = max(p.vy - fallGravity * p.def.gravity * dt, -1650)
            p.y += p.vy * dt
            p.x += p.vx * dt
            if p.fallCanGrabWall, let target = thrownWallContact(for: p, from: start) {
                attachPet(p, to: target)
                return
            }
            clampHorizontalAcrossScreens(p, bounce: true)

            let cur = screenContaining(CGPoint(x: p.cx, y: p.cy))
            if p.top > cur.maxY {
                p.y = cur.maxY - p.h
                p.vy = min(p.vy, 0)
            }
            if p.vy <= 0 {
                let s = support(for: p, minY: cur.minY - 10, maxY: prevY + 4, active: active)
                if p.y <= s.y {
                    land(p, y: s.y, onPet: s.pet, window: s.window, impact: p.vy)
                }
            }
            return

        default:
            break
        }

        if let grip = p.windowGrip {
            updateWindowWalk(p, grip, dt, active: active)
            return
        }

        // MARK: 四条屏幕边框攀爬（左墙 / 右墙 / 顶边倒挂）
        if p.surface != .floor {
            updateBorderClimb(p, dt)
            return
        }

        // MARK: 地面或窗口顶边行走
        if let base = p.standingOn {
            if !base.inNest && base.grounded && p.cx >= base.x - base.dx - 2 && p.cx <= base.x + base.w - base.dx + 2 {
                p.x += base.dx
                p.y = base.top
            } else {
                p.standingOn = nil
                startFall(p)
                return
            }
        } else {
            let cur = screenContaining(CGPoint(x: p.cx, y: p.y + 4))
            // 1) 若窗口往上移动顶到了宠物（高度差在 2..120pt 之间），触发爬升动作而非瞬移卡顿！
            let rising = support(for: p, minY: p.y + 2, maxY: p.y + 120, active: active)
            if rising.hasSupport && rising.pet == nil && p.stackLoad == 0 {
                p.climbTargetY = rising.y
                p.state = .climbWindow
                if p.bubble == nil && chance(0.45, dt: 1) {
                    let lines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["爬上去!", "等等我~", "嘿咻!"]
                        case .en: return ["Climbing up!", "Wait for me~", "Heave-ho!"]
                        case .ja: return ["よじ登る!", "待って~", "よいしょ!"]
                        }
                    }()
                    p.say(pickRandom(lines), 1.4)
                }
                return
            }
            // 2) 若窗口往下移动或横向抽走，触发丝滑重力下坠！
            let below = support(for: p, minY: cur.minY - 10, maxY: p.y + 3, active: active)
            if below.y < p.y - 2 {
                startFall(p)
                if p.bubble == nil && below.y < p.y - 30 && chance(0.35, dt: 1) {
                    let lines: [String] = {
                        switch L10n.current {
                        case .zhHans: return ["诶诶诶?!", "窗口跑了!", "哇~"]
                        case .en: return ["Whoa?!", "The window moved!", "Waa~"]
                        case .ja: return ["えっ?!", "ウィンドウ逃げた!", "わあ~"]
                        }
                    }()
                    p.say(pickRandom(lines), 1.3)
                }
                return
            }
            p.y = below.y
            p.windowGrip = below.window
            if let newPet = below.pet, p.standingOn == nil { p.standingOn = newPet }
        }

        if p.laser.skidTimer > 0 && p.surface == .floor && p.windowGrip == nil {
            p.x += p.laser.skidDirection * p.laser.skidSpeed * dt
            handleFloorLaserSkidBounds(p)
            return
        }

        if p.laser.isChasing && p.surface == .floor && p.windowGrip == nil && p.standingOn == nil {
            let step = p.facing * p.laser.chaseSpeed * dt
            p.x += step
            p.laser.cadencePhase += Double(abs(step)) / Double(max(1, 9.5 * p.px * p.def.sprite.pixelDensity))
            handleFloorHorizontalBounds(p)
            return
        }

        updateActivity(p, dt)
        if p.weather.snowChaseTimer > 0,
           p.surface == .floor,
           p.state == .idle || p.state == .walk {
            p.state = .walk
            p.activity = .walk
        }

        if p.petTickleJumps > 0 && p.grounded && !hasStackPassenger {
            p.petTickleJumps -= 1
            jump(p, 260)
            p.emit(.star, count: 2)
            return
        }

        let speedMul: CGFloat = (p.hunger == .skinny ? 0.65 : 1.0) * (p.petSprintTimer > 0 ? p.petSprintSpeedMul : 1.0)
        if let play = p.weather.play {
            p.x += play.direction * play.speed * dt
            clampHorizontalAcrossScreens(p, bounce: false)
        } else if p.state == .walk {
            p.x += p.facing * p.walkSpeed * speedMul * weatherMovementMultiplier(for: p) * dt
            p.x += weatherGroundDrift(for: p) * dt
            handleFloorHorizontalBounds(p)
            if p.petSprintTimer <= 0 && !p.laser.isChasing && p.laser.skidTimer <= 0 {
                checkMeet(p, active: active)
            }
        } else {
            updateGroundedAnimations(p, dt)
        }
    }

    func updateGroundedAnimations(_ p: Pet, _ dt: CGFloat) {
        switch p.state {
        case .sleep:
            p.sleepZzzTimer -= Double(dt)
            if p.sleepZzzTimer <= 0 {
                p.emit(.zzz, count: 1)
                p.sleepZzzTimer = .random(in: 0.9...1.5)
            }
        case .idle:
            let hideSilenced = isHideAndSeekActive && p.hideSeek.sessionID == hideSeekSessionID
                && p.hideSeek.phase != .none && p.hideSeek.phase != .caught && p.hideSeek.phase != .escaped
            let pinballSilenced = isPetPinballActive && p.pinball.sessionID == pinballSessionID && p.pinball.phase != .none
            let slingshotSilenced = isSlingshotDefenseActive && p.slingshot.sessionID == slingshotSessionID && p.slingshot.phase != .none
            if p.bubble == nil && !(isLaserActive && p.laser.interested) && !hideSilenced && !pinballSilenced && !slingshotSilenced {
                if p.activity == .work && chance(0.16, dt: dt) {
                    p.say(pickRandom(workLines))
                } else if p.hunger == .skinny && chance(0.06, dt: dt) {
                    p.say(pickRandom(hungryLines), 3.0)
                } else if abs(p.cx - (nestPos.x + nestW / 2)) < 90 && abs(p.y - nestPos.y) < 25
                            && pets.contains(where: { $0.inNest }) && chance(0.08, dt: dt) {
                    p.say(L10n.tr("羡慕窝里睡觉的…", en: "Jealous of the ones napping inside…", ja: "小屋で寝てる子がうらやましい…"), 2.5)
                } else if chance(0.02, dt: dt) {
                    p.say(pickRandom(p.def.localizedQuips), 3.0)
                }
            }
        default:
            break
        }
    }
}
