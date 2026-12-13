import Foundation

/// Waypoints use the pet's horizontal center and the height of its feet.
struct NestRoute {
    let destination: CGPoint
    var waypoints: [CGPoint]

    init(from start: CGPoint, source: CGRect, to destination: CGPoint, target: CGRect, screens: [CGRect]) {
        self.destination = destination
        var points = [CGPoint(x: start.x, y: source.minY)]
        let displays = Self.displayPath(from: source, to: target, in: screens)
        for (current, next) in zip(displays, displays.dropFirst()) {
            let left = max(current.minX, next.minX)
            let right = min(current.maxX, next.maxX)
            if left >= right {
                let toRight = next.midX > current.midX
                let seamY = max(current.minY, next.minY)
                let exitX = toRight ? current.maxX : current.minX
                let entryX = toRight ? next.minX : next.maxX
                points.append(CGPoint(x: exitX, y: current.minY))
                points.append(CGPoint(x: exitX, y: min(seamY, current.maxY)))
                points.append(CGPoint(x: entryX, y: min(seamY, next.maxY)))
            } else {
                let seamX = min(max(destination.x, left), right)
                points.append(CGPoint(x: seamX, y: current.minY))
                if next.midY > current.midY {
                    points.append(CGPoint(x: seamX, y: current.maxY))
                }
                points.append(CGPoint(x: seamX, y: next.minY))
            }
            points.append(CGPoint(x: points[points.count - 1].x, y: next.minY))
        }
        points.append(destination)
        waypoints = points.reduce(into: []) { route, point in
            if (route.last ?? start) != point { route.append(point) }
        }
    }

    private static func displayPath(from source: CGRect, to target: CGRect, in screens: [CGRect]) -> [CGRect] {
        guard source != target else { return [source] }
        guard let start = screens.firstIndex(of: source), let end = screens.firstIndex(of: target) else {
            return [source, target]
        }
        var costs = [start: CGFloat.zero]
        var previous: [Int: Int] = [:]
        var unvisited = Set(screens.indices)
        while let current = unvisited.min(by: { costs[$0, default: .infinity] < costs[$1, default: .infinity] }) {
            if current == end { break }
            unvisited.remove(current)
            let a = screens[current]
            for neighbor in unvisited {
                let b = screens[neighbor]
                let dx = max(0, a.minX - b.maxX, b.minX - a.maxX)
                let dy = max(0, a.minY - b.maxY, b.minY - a.maxY)
                // Prefer connected displays. The small transition cost breaks ties.
                let cost = costs[current, default: .infinity] + hypot(dx, dy) + 1
                if cost < costs[neighbor, default: .infinity] {
                    costs[neighbor] = cost
                    previous[neighbor] = current
                }
            }
        }
        var path = [target]
        var current = end
        while let prior = previous[current] {
            path.append(screens[prior])
            current = prior
        }
        return path.reversed()
    }
}
