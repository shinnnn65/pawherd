import Foundation

/// A repeating sequence of discrete poses. Both directions can share one set of frames.
struct MotionClip<Keyframe> {
    private let keyframes: [Keyframe]

    init(_ keyframes: [Keyframe]) {
        precondition(!keyframes.isEmpty)
        self.keyframes = keyframes
    }

    var count: Int { keyframes.count }

    subscript(frame: Int, reversed reversed: Bool = false) -> Keyframe {
        let phase = (frame % count + count) % count
        return keyframes[reversed ? count - 1 - phase : phase]
    }
}

/// Target paw and torso offsets in logical pixels before fitting to the pet.
struct ClimbStep {
    let hand, foot, lean, lift, tuck: Int

    static let stride: CGFloat = 2
    static let clip = MotionClip([
        ClimbStep(hand:  0, foot: 3, lean: 0, lift: 0, tuck: 0),
        ClimbStep(hand: -2, foot: 4, lean: 1, lift: 0, tuck: 1),
        ClimbStep(hand: -3, foot: 4, lean: 2, lift: 0, tuck: 2),
        ClimbStep(hand: -1, foot: 3, lean: 2, lift: 1, tuck: 2),
        ClimbStep(hand:  1, foot: 2, lean: 1, lift: 2, tuck: 1),
        ClimbStep(hand:  1, foot: 1, lean: 0, lift: 2, tuck: 0),
        ClimbStep(hand:  1, foot: 1, lean: 0, lift: 1, tuck: 0),
        ClimbStep(hand:  1, foot: 2, lean: 0, lift: 0, tuck: 0),
    ])
}

/// A time schedule for discrete frames. Travel-based clips keep using their stride.
struct MotionTiming {
    let milliseconds: [Int]
    let repeats: Bool
    private let duration: Int

    init(milliseconds: [Int], repeats: Bool) {
        precondition(!milliseconds.isEmpty && milliseconds.allSatisfy { $0 > 0 })
        self.milliseconds = milliseconds
        self.repeats = repeats
        duration = milliseconds.reduce(0, +)
    }

    func sample(at elapsedMS: Int) -> (frame: Int, finished: Bool) {
        if !repeats && elapsedMS >= duration { return (milliseconds.count - 1, true) }
        var position = max(0, elapsedMS) % duration
        for (index, delay) in milliseconds.enumerated() {
            if position < delay { return (index, false) }
            position -= delay
        }
        preconditionFailure("Invalid motion timing")
    }
}
