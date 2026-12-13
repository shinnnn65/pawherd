import Foundation

enum PetActivity: CaseIterable {
    case idle, lookAround, stretch, work, walk, nap, jump, edgeLeap
}

struct PetActivityRule {
    let duration: ClosedRange<Double>
    let weight: Double
}

/// User-facing preferences can supply only the rules they want to override.
struct PetBehavior {
    private let rules: [PetActivity: PetActivityRule]
    private let petOverrides: [String: [PetActivity: PetActivityRule]]

    init(globalOverrides: [PetActivity: PetActivityRule] = [:],
         petOverrides: [String: [PetActivity: PetActivityRule]] = [:]) {
        let defaults: [PetActivity: PetActivityRule] = [
            .idle: .init(duration: 4...8, weight: 32),
            .lookAround: .init(duration: 2.5...4, weight: 24),
            .stretch: .init(duration: 0.9...1.3, weight: 4),
            .work: .init(duration: 4...8, weight: 32),
            .walk: .init(duration: 2...4, weight: 30),
            .nap: .init(duration: 18...30, weight: 13),
            .jump: .init(duration: 0...0, weight: 4),
            .edgeLeap: .init(duration: 0...0, weight: 7),
        ]
        rules = defaults.merging(globalOverrides) { _, override in override }
        self.petOverrides = petOverrides
    }

    func rule(for activity: PetActivity, petID: String) -> PetActivityRule {
        petOverrides[petID]?[activity] ?? rules[activity] ?? PetActivityRule(duration: 2...4, weight: 0)
    }

    func choose(petID: String, after previous: PetActivity, surface: BorderSurface,
                working: Bool, sleepy: Bool, standingOnPet: Bool, canTryEdgeLeap: Bool,
                roll: Double, personality: PetPersonality? = nil) -> PetActivity {
        if previous == .nap && surface == .floor && !standingOnPet
            && rule(for: .stretch, petID: petID).weight > 0 { return .stretch }

        let candidates = PetActivity.allCases.compactMap { activity -> (PetActivity, Double)? in
            let baseWeight = rule(for: activity, petID: petID).weight
            guard baseWeight > 0 else { return nil }
            let weight = baseWeight * (personality?.traits.weightMultiplier(for: activity) ?? 1.0)
            switch activity {
            case .idle, .lookAround: return (activity, weight)
            case .stretch:
                return surface == .floor && !standingOnPet ? (activity, weight) : nil
            case .work:
                return working ? (activity, weight) : nil
            case .walk, .jump:
                return previous != .walk ? (activity, weight) : nil
            case .nap:
                guard previous != .nap, surface == .floor, !standingOnPet, !working else { return nil }
                return (activity, sleepy ? weight * 1.8 : weight)
            case .edgeLeap:
                return previous != .walk && !standingOnPet && canTryEdgeLeap ? (activity, weight) : nil
            }
        }
        var remaining = roll * candidates.reduce(0) { $0 + $1.1 }
        for (activity, weight) in candidates {
            remaining -= weight
            if remaining < 0 { return activity }
        }
        return .idle
    }
}
