import Foundation

struct PetEdge {
    let surface: BorderSurface
    let line: CGFloat
    let span: ClosedRange<CGFloat>

    init(_ rect: CGRect, surface: BorderSurface, outside: Bool) {
        self.surface = surface
        switch surface {
        case .floor: line = outside ? rect.maxY : rect.minY
        case .ceiling: line = outside ? rect.minY : rect.maxY
        case .leftWall: line = outside ? rect.maxX : rect.minX
        case .rightWall: line = outside ? rect.minX : rect.maxX
        }
        span = surface.isWall ? rect.minY...rect.maxY : rect.minX...rect.maxX
    }

    func coordinate(of point: CGPoint) -> CGFloat {
        surface.isWall ? point.y : point.x
    }

    func center(at position: CGFloat, width: CGFloat, height: CGFloat) -> CGPoint {
        switch surface {
        case .floor: return CGPoint(x: position, y: line + height / 2)
        case .ceiling: return CGPoint(x: position, y: line - height / 2)
        case .leftWall: return CGPoint(x: line + width / 2, y: position)
        case .rightWall: return CGPoint(x: line - width / 2, y: position)
        }
    }

    func exposedSpans(screens: [CGRect], covering: [CGRect]) -> [ClosedRange<CGFloat>] {
        // Leave room for a sprite on the outside of the window.
        let probe = center(at: 0, width: 24, height: 24)
        let outsideLine = surface.isWall ? probe.x : probe.y
        let outwardBand = min(line, outsideLine)...max(line, outsideLine)
        let onScreen = screens.compactMap { screen -> ClosedRange<CGFloat>? in
            let crossSpan = surface.isWall ? screen.minX...screen.maxX : screen.minY...screen.maxY
            guard crossSpan.contains(line), crossSpan.contains(outsideLine) else { return nil }
            let screenStart = surface.isWall ? screen.minY : screen.minX
            let screenEnd = surface.isWall ? screen.maxY : screen.maxX
            let start = max(span.lowerBound, screenStart)
            let end = min(span.upperBound, screenEnd)
            return start < end ? start...end : nil
        }.sorted { $0.lowerBound < $1.lowerBound }
        var spans: [ClosedRange<CGFloat>] = []
        for segment in onScreen {
            if let previous = spans.last, segment.lowerBound <= previous.upperBound {
                spans[spans.count - 1] = previous.lowerBound...max(previous.upperBound, segment.upperBound)
            } else {
                spans.append(segment)
            }
        }

        for rect in covering {
            let crossStart = surface.isWall ? rect.minX : rect.minY
            let crossEnd = surface.isWall ? rect.maxX : rect.maxY
            guard crossStart < outwardBand.upperBound, crossEnd > outwardBand.lowerBound else { continue }
            let cutStart = surface.isWall ? rect.minY : rect.minX
            let cutEnd = surface.isWall ? rect.maxY : rect.maxX
            spans = spans.flatMap { segment -> [ClosedRange<CGFloat>] in
                guard cutStart < segment.upperBound, cutEnd > segment.lowerBound else { return [segment] }
                var remaining: [ClosedRange<CGFloat>] = []
                if cutStart > segment.lowerBound { remaining.append(segment.lowerBound...cutStart) }
                if cutEnd < segment.upperBound { remaining.append(cutEnd...segment.upperBound) }
                return remaining
            }
        }
        return spans
    }
}

struct WindowGrip {
    let id: Int
    let surface: BorderSurface
    var offset: CGFloat
}

struct StageManagerTilt: Equatable {
    let leftTopY: CGFloat
    let rightTopY: CGFloat
    let leftBottomY: CGFloat
    let rightBottomY: CGFloat

    static func estimate(for rect: CGRect, on screen: CGRect) -> StageManagerTilt {
        let horizonY = screen.midY
        let farScale: CGFloat = 0.90
        let nearOnLeft = rect.midX < screen.midX

        let nearTopY: CGFloat
        let farTopY: CGFloat
        if rect.maxY >= horizonY {
            nearTopY = rect.maxY
            farTopY = max(rect.minY + 4, horizonY + (nearTopY - horizonY) * farScale)
        } else {
            farTopY = rect.maxY
            nearTopY = max(rect.minY + 4, horizonY - (horizonY - farTopY) / farScale)
        }

        let nearBottomY: CGFloat
        let farBottomY: CGFloat
        if rect.minY <= horizonY {
            nearBottomY = rect.minY
            farBottomY = min(rect.maxY - 4, horizonY - (horizonY - nearBottomY) * farScale)
        } else {
            farBottomY = rect.minY
            nearBottomY = min(rect.maxY - 4, horizonY + (farBottomY - horizonY) / farScale)
        }

        return StageManagerTilt(
            leftTopY: nearOnLeft ? nearTopY : farTopY,
            rightTopY: nearOnLeft ? farTopY : nearTopY,
            leftBottomY: nearOnLeft ? nearBottomY : farBottomY,
            rightBottomY: nearOnLeft ? farBottomY : nearBottomY
        )
    }

    func topY(atX x: CGFloat, in rect: CGRect) -> CGFloat {
        guard rect.width > 0 else { return rect.maxY }
        let u = max(0, min(1, (x - rect.minX) / rect.width))
        return leftTopY + (rightTopY - leftTopY) * u
    }

    func bottomY(atX x: CGFloat, in rect: CGRect) -> CGFloat {
        guard rect.width > 0 else { return rect.minY }
        let u = max(0, min(1, (x - rect.minX) / rect.width))
        return leftBottomY + (rightBottomY - leftBottomY) * u
    }
}

struct WindowOutline {
    let id: Int
    let rect: CGRect
    let exposed: [BorderSurface: [ClosedRange<CGFloat>]]
    let stageManagerTilt: StageManagerTilt?

    init(id: Int, rect: CGRect, screens: [CGRect], covering: [CGRect], isStageManagerCard: Bool = false) {
        self.id = id
        self.rect = rect
        exposed = Dictionary(uniqueKeysWithValues: BorderSurface.allCases.map { surface in
            let edge = PetEdge(rect, surface: surface, outside: true)
            return (surface, edge.exposedSpans(screens: screens, covering: covering))
        })
        if isStageManagerCard,
           rect.width <= 260,
           let host = screens.first(where: { $0.intersects(rect) }) ?? screens.first,
           (rect.minX - host.minX <= 80 || host.maxX - rect.maxX <= 80) {
            stageManagerTilt = StageManagerTilt.estimate(for: rect, on: host)
        } else {
            stageManagerTilt = nil
        }
    }

    func coordinate(of grip: WindowGrip) -> CGFloat {
        let edge = PetEdge(rect, surface: grip.surface, outside: true)
        return edge.span.lowerBound + min(grip.offset, edge.span.upperBound - edge.span.lowerBound)
    }

    func topY(atX x: CGFloat) -> CGFloat {
        stageManagerTilt?.topY(atX: x, in: rect) ?? rect.maxY
    }
}

enum EdgeLeapTarget {
    case window(WindowGrip)
    case screen(CGRect, BorderSurface, CGFloat)
}

struct EdgeLeap {
    let target: EdgeLeapTarget
    let start: CGPoint
    let end: CGPoint
    let lift: CGFloat
    let duration: CGFloat
    var elapsed: CGFloat = 0

    func center(at progress: CGFloat) -> CGPoint {
        CGPoint(x: start.x + (end.x - start.x) * progress,
                y: start.y + (end.y - start.y) * progress + 4 * lift * progress * (1 - progress))
    }
}
