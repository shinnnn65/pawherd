import CoreGraphics
import Foundation

/// AI-agnostic movement, pose, and expression primitives shared by local rules and future AI directors.
enum PetDirective: Equatable {
    case wander
    case chaseProp(propID: String, urgency: CGFloat = 1.0)
    case approachPet(petID: String)
    case avoidPet(petID: String)
    case followCursor(offset: CGFloat = 0)
}

enum DesktopPropKind: String, Equatable {
    case laserDot
    case hideCover
}

/// Shared physical prop tracked in `PetWorld` across surfaces, windows, and render backends.
struct DesktopProp: Equatable {
    let id: String
    let kind: DesktopPropKind
    var position: CGPoint
    var velocity: CGVector = .zero
    var surface: BorderSurface = .floor
    var windowID: Int?
    var edgeSpan: ClosedRange<CGFloat>?
    var sourcePoint: CGPoint?
    var isActive: Bool = true
}

/// Sanitized interaction events recorded in a ring buffer for local memory and future AI narrative hooks.
enum WorldEvent: Equatable {
    case toyStarted(String)
    case toyEnded(String)
    case laserPileup(petIDs: [String])
    case petWallBonk(petID: String)
    case laserCaught(petID: String)
    case hideAndSeekStarted(difficulty: String)
    case hideAndSeekCaught(petID: String, flushed: Bool)
    case hideAndSeekEnded(cleared: Bool, found: Int, total: Int)
    case petPinballStarted(difficulty: String, total: Int)
    case petPinballEnded(survivalSeconds: Double, peakAirborne: Int, total: Int)
}

struct PetPinballBounceSample: Equatable {
    let time: Double
    let pos: CGPoint
}

enum PinballVisualMode: Int, Hashable {
    case none
    case tucking
    case ball
    case boostBall
    case parachute
    case danger
}

enum PinballTrailTint: Int, Hashable {
    case none
    case gold
    case coral
    case cyan
}

struct PetPinballTrailSample: Equatable {
    let center: CGPoint
    let scaleX: CGFloat
    let scaleY: CGFloat
    var age: Double
    var rollPhase: Int = 0
    var mode: PinballVisualMode = .ball
    var tint: PinballTrailTint = .none
}

enum PetPinballPetPhase: Equatable {
    case none
    case waiting
    case telegraph
    case airborne
    case dropped
}

/// Per-pet runtime state for the Pet Pinball survival mini-game.
struct PetPinballState {
    var sessionID: Int = 0
    var phase: PetPinballPetPhase = .none
    var visualMode: PinballVisualMode = .none
    var scaleX: CGFloat = 1
    var scaleY: CGFloat = 1
    var scaleVelX: CGFloat = 0
    var scaleVelY: CGFloat = 0
    var spinAngle: Double = 0
    var spinVelocity: Double = 0
    var rollPhase: Int = 0
    var tuckTimer: Double = 0
    var boostTimer: Double = 0
    var cushionTimer: Double = 0
    var dangerTimer: Double = 0
    var parachuteSwayPhase: Double = 0
    var trailTintToggle: Bool = false
    var dangerSweatCooldown: Double = 0
    var cushionPuffCooldown: Double = 0
    var airborneSeconds: Double = 0
    var windowHits: Int = 0
    var petCollisions: Int = 0
    var paddleSaves: Int = 0
    var isHotBall: Bool = false
    var dizzyTimer: Double = 0
    var happyTimer: Double = 0
    var paddleCooldown: Double = 0
    var windowIgnoreTimer: Double = 0
    var recentBounces: [PetPinballBounceSample] = []
    var trail: [PetPinballTrailSample] = []
    var trailSampleTimer: Double = 0

    mutating func reset() {
        sessionID = 0
        phase = .none
        visualMode = .none
        scaleX = 1
        scaleY = 1
        scaleVelX = 0
        scaleVelY = 0
        spinAngle = 0
        spinVelocity = 0
        rollPhase = 0
        tuckTimer = 0
        boostTimer = 0
        cushionTimer = 0
        dangerTimer = 0
        parachuteSwayPhase = 0
        trailTintToggle = false
        dangerSweatCooldown = 0
        cushionPuffCooldown = 0
        airborneSeconds = 0
        windowHits = 0
        petCollisions = 0
        paddleSaves = 0
        isHotBall = false
        dizzyTimer = 0
        happyTimer = 0
        paddleCooldown = 0
        windowIgnoreTimer = 0
        recentBounces.removeAll(keepingCapacity: true)
        trail.removeAll(keepingCapacity: true)
        trailSampleTimer = 0
    }
}

enum LaserRoute: CaseIterable {
    case directClimb
    case flankClimb
    case hopper
}

/// Per-pet runtime state for laser pointer chasing, individualized cadence, skids, and pileups.
struct PetLaserState {
    static let sprintFrameCount = 8
    static let skidFrameCount = 6
    static let skidDuration: Double = 0.34
    static let pileupDuration: Double = 0.75

    var sessionID: Int = 0
    var interested: Bool = false
    var route: LaserRoute = .directClimb
    var enthusiasm: CGFloat = 1.0
    var enthusiasmDecayRate: CGFloat = 0.015
    var isPersistentChaser: Bool = false
    var standoffOffsetX: CGFloat = 0
    var speedScale: CGFloat = 1.0
    var cadencePhase: Double = 0
    var chaseSpeed: CGFloat = 0
    var skidTimer: Double = 0
    var skidDirection: CGFloat = 1
    var skidSpeed: CGFloat = 0
    var pileupTimer: Double = 0
    var pileupCooldown: Double = 0
    var bonkCooldown: Double = 0
    var reachHopCooldown: Double = 0
    var interestRerollTimer: Double = 0
    var reigniteCooldown: Double = 0
    var persistentFloor: CGFloat = 0.35
    var catchExciteTimer: Double = 0
    var catchExciteCooldown: Double = 0
    var catchSurprisePhase: Bool = false
    var quipCooldown: Double = 0
    var interestQuipDone: Bool = false
    var tiredQuipDone: Bool = false
    var climbQuipDone: Bool = false
    var gaveUp: Bool = false

    var isChasing: Bool {
        interested && chaseSpeed > 25 && skidTimer <= 0 && pileupTimer <= 0
    }

    var isSprinting: Bool {
        isChasing && enthusiasm > 0.45 && chaseSpeed >= 120
    }

    mutating func reset() {
        sessionID = 0
        interested = false
        route = .directClimb
        enthusiasm = 1.0
        enthusiasmDecayRate = 0.015
        isPersistentChaser = false
        standoffOffsetX = 0
        speedScale = 1.0
        cadencePhase = 0
        chaseSpeed = 0
        skidTimer = 0
        skidDirection = 1
        skidSpeed = 0
        pileupTimer = 0
        pileupCooldown = 0
        bonkCooldown = 0
        reachHopCooldown = 0
        interestRerollTimer = 0
        reigniteCooldown = 0
        persistentFloor = 0.35
        catchExciteTimer = 0
        catchExciteCooldown = 0
        catchSurprisePhase = false
        quipCooldown = 0
        interestQuipDone = false
        tiredQuipDone = false
        climbQuipDone = false
        gaveUp = false
    }
}

enum HidePatchStyle: Int, Equatable, Hashable, CaseIterable {
    case primary
    case woodland
    case berry
    case stone
}

struct HideCoverProp: Equatable, Identifiable {
    let id: String
    let stripID: String
    let style: HidePatchStyle
    let surface: BorderSurface
    let screenIndex: Int
    let phaseOffset: Int
    let cols: Int
    let depthCols: Int
    let isChristmas: Bool
    let leftTaper: Bool
    let rightTaper: Bool
    let origin: CGPoint
    let size: CGSize
    let pixel: CGFloat
    var rustleTimer: Double = 0
    var emptyTagTimer: Double = 0
    var occupantPetID: String? = nil

    var rect: CGRect { CGRect(origin: origin, size: size) }
}

enum PetHidePhase: Equatable {
    case none
    case runningToSpot
    case hidden
    case peeking
    case flushedPanic
    case caught
    case escaped
}

enum HideSpotKind: Equatable {
    case windowBehind(windowID: Int, surface: BorderSurface, anchorCoord: CGFloat, tuckDepth: CGFloat)
    case coverProp(propID: String, surface: BorderSurface)
    case ceilingPendant(screenIndex: Int, x: CGFloat)
    case cabinBehind(side: CGFloat)
}

enum HideAndSeekPhase: Equatable {
    case idle
    case hiding
    case seeking
    case summary
}

enum HideSummaryAction: Equatable {
    case playAgain
    case exit
}

/// Per-pet runtime state for Window Hide-and-Seek rounds, occlusion clipping, peeking, and window flushes.
struct PetHideAndSeekState {
    var sessionID: Int = 0
    var phase: PetHidePhase = .none
    var spot: HideSpotKind?
    var screenIndex: Int = 0
    var targetPos: CGPoint = .zero
    var hiddenPos: CGPoint = .zero
    var peekOffset: CGPoint = .zero
    var peekProgress: CGFloat = 0
    var peekTimer: Double = 0
    var nextPeekIn: Double = 4.0
    var peekDuration: Double = 0.85
    var flushStunTimer: Double = 0
    var relocateCooldown: Double = 0
    var relocateCount: Int = 0
    var hiddenAtSeconds: Double = 0
    var caughtAtSeconds: Double?
    var crawlDirection: CGFloat = 0
    var crawlBounds: ClosedRange<CGFloat>?
    var isConcealed: Bool = false
    var stealthTeleportTimer: Double = 0
    var wasWindowFlushed: Bool = false
    var visibleClipRect: CGRect?

    mutating func reset() {
        sessionID = 0
        phase = .none
        spot = nil
        screenIndex = 0
        targetPos = .zero
        hiddenPos = .zero
        peekOffset = .zero
        peekProgress = 0
        peekTimer = 0
        nextPeekIn = 4.0
        peekDuration = 0.85
        flushStunTimer = 0
        relocateCooldown = 0
        relocateCount = 0
        hiddenAtSeconds = 0
        caughtAtSeconds = nil
        crawlDirection = 0
        crawlBounds = nil
        isConcealed = false
        stealthTeleportTimer = 0
        wasWindowFlushed = false
        visibleClipRect = nil
    }
}
