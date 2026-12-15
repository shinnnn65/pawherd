import Foundation

/// Each desktop pet keeps its own position in the cached locomotion cycle.
struct MotionPlayer {
    private(set) var frame = 0
    private var remainder: Double = 0

    /// Pass both amounts in seconds for timed poses or in points for travel.
    /// Fractional frames survive a speed change or a variable display tick.
    mutating func advance(by amount: Double, perFrame: Double, count: Int) {
        precondition(count > 0 && perFrame > 0)
        let progress = remainder + amount / perFrame
        let steps = Int(progress)
        remainder = progress - Double(steps)
        frame = (frame + steps) % count
    }
}
