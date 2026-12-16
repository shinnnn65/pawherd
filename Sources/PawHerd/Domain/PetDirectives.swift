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
