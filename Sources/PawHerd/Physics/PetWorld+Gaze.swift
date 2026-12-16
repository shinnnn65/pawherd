import Foundation

struct EyeOffset: Hashable {
    var x = 0
    var y = 0
}

struct PetGaze {
    private var position = CGPoint.zero
    private var turnStarted: Double?
    private(set) var offset = EyeOffset()
    private(set) var moving = false

    mutating func follow(_ target: CGPoint?, for pet: Pet, cursor: Bool, time: Double, dt: Double) {
        let dx = (target?.x ?? pet.cx) - pet.cx
        let dy = (target?.y ?? pet.cy) - pet.cy
        let radius = max(24, pet.w * 0.65)
        let distance = max(radius, hypot(dx, dy))
        let goal = CGPoint(x: 2 * dx / distance, y: -dy / distance)
        let blend = 1 - exp(-dt / 0.075)
        position.x += (goal.x - position.x) * blend
        position.y += (goal.y - position.y) * blend
        moving = hypot(goal.x - position.x, goal.y - position.y) > 0.08
        offset = EyeOffset(x: Int(position.x.rounded()), y: Int(position.y.rounded()))

        guard cursor, pet.state == .idle, pet.activity == .idle,
              time >= (pet.reaction?.until ?? 0),
              dx * pet.facing < -radius else {
            turnStarted = nil
            return
        }
        if let start = turnStarted {
            if time - start >= 0.32 {
                pet.facing = dx < 0 ? -1 : 1
                turnStarted = nil
            }
        } else {
            turnStarted = time
        }
        moving = true
    }
}

extension PetWorld {
    func updateGaze(_ active: [Pet], dt: Double) {
        var incoming: [String: CGPoint] = [:]
        for owner in active {
            for ball in owner.particles where ball.kind == .snowball && ball.life > 0 {
                if let id = ball.targetPetID { incoming[id] = CGPoint(x: ball.x, y: ball.y) }
            }
        }
        for (index, pet) in active.enumerated() {
            if isHideAndSeekActive && pet.hideSeek.phase == .peeking {
                let target = lastMousePos ?? CGPoint(x: pet.cx + pet.facing * 60, y: pet.cy)
                pet.gaze.follow(target, for: pet, cursor: lastMousePos != nil, time: t, dt: dt)
                continue
            }
            guard pet.surface == .floor, pet.grounded || pet.weather.play != nil,
                  pet.state != .sleep, pet !== dragPet, !pet.isBeingPetted, !pet.isFainting,
                  pet.pokeSpinTimer <= 0, pet.weather.snowballHitTimer <= 0 else {
                pet.gaze = PetGaze()
                continue
            }
            var target = incoming[pet.def.id] ?? pet.weather.play?.leafCenter(for: pet)
            if target == nil, pet.weather.snowballChargeTimer > 0 {
                if let opponent = active.first(where: { $0.def.id == pet.weather.snowballChargeTargetID }) {
                    target = CGPoint(x: opponent.cx, y: opponent.cy)
                } else {
                    target = pet.weather.snowballChargeTargetPoint
                }
            }
            if target == nil, isLaserActive, pet.laser.interested, laserDotInitialized {
                target = laserDotPos
            }
            var cursor = false
            if target == nil, pet.weather.play == nil, pet.weather.snowballChargeTimer <= 0 {
                if let mouse = lastMousePos, t - cursorMovedAt < 1.8,
                   hypot(mouse.x - pet.cx, mouse.y - pet.cy) < max(180, pet.w * 3) {
                    target = mouse
                    cursor = true
                } else if pet.state == .idle && (t + Double(index) * 0.73).truncatingRemainder(dividingBy: 4) < 1.2 {
                    var nearest = max(120, pet.w * 2)
                    for other in active where other !== pet {
                        let distance = hypot(other.cx - pet.cx, other.cy - pet.cy)
                        if distance < nearest {
                            nearest = distance
                            target = CGPoint(x: other.cx, y: other.cy)
                        }
                    }
                }
            }
            pet.gaze.follow(target, for: pet, cursor: cursor, time: t, dt: dt)
        }
    }
}
