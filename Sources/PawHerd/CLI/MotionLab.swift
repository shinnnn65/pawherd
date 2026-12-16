import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Offscreen inspection of cached poses, independent of world physics.
enum MotionLab {
    static let sizes: [(String, HungerState)] = [("skinny", .skinny), ("normal", .normal), ("chubby", .chubby)]

    enum Action: String, CaseIterable {
        case walk, hang, held, sprint, skid
        case leftUp = "climb-left-up"
        case leftDown = "climb-left-down"
        case rightUp = "climb-right-up"
        case rightDown = "climb-right-down"

        var surface: BorderSurface {
            switch self {
            case .walk, .held, .sprint, .skid: return .floor
            case .hang: return .ceiling
            case .leftUp, .leftDown: return .leftWall
            case .rightUp, .rightDown: return .rightWall
            }
        }

        var usesWeatherPose: Bool { self == .sprint || self == .skid }

        var frameCount: Int {
            switch self {
            case .sprint: return PetLaserState.sprintFrameCount
            case .skid: return PetLaserState.skidFrameCount
            default: return SpriteMotionArtwork.frameCount(on: surface)
            }
        }

        var defaultFrameMS: Int {
            usesWeatherPose ? 70 : 120
        }

        func canvasWidth(for variant: SpriteVariant) -> Int {
            usesWeatherPose ? variant.width + 2 * variant.weatherInset + 2 * (variant.height / 4) : variant.width
        }

        var ascending: Bool { self != .leftDown && self != .rightDown }

        func climbCycle(_ variant: SpriteVariant) -> [PetRig.ClimbPose] {
            (0..<ClimbStep.clip.count).compactMap {
                variant.climbPose(on: surface, forward: ascending, frame: $0)
            }
        }

        func rows(_ variant: SpriteVariant, palette: [Character: NSColor]? = nil, frame: Int) -> [String] {
            if usesWeatherPose {
                let weatherFrame: WeatherFrame = self == .sprint ? .sprint(frame) : .skid(frame)
                let motion = weatherFrame.pose
                let source = variant.weatherRows(motion, false)
                let rows: [String]
                if let palette, let rig = FaceRig(rows: source, palette: palette) {
                    rows = rig.rows(weatherFrame.expression, mouthPose: nil, gaze: EyeOffset())
                } else {
                    rows = source
                }
                let padding = variant.height / 4
                return rows.enumerated().map { index, row in
                    let lean = Int((motion.lean * CGFloat(rows.count - 1 - index)).rounded())
                    let left = min(2 * padding, max(0, padding + lean))
                    return String(repeating: ".", count: left) + row
                        + String(repeating: ".", count: 2 * padding - left)
                }
            }
            if self == .held { return variant.heldRows(near: .floor, frame: frame) }
            return variant.rows(surface: surface, facing: ascending ? 1 : -1, frame: frame)
        }
    }

    static func fail(_ message: String) -> Never {
        fputs(message + "\n", stderr)
        exit(EXIT_FAILURE)
    }

    static func export(_ arguments: [String]) {
        guard arguments.count >= 3, let action = Action(rawValue: arguments[0]),
              arguments[2].lowercased().hasSuffix(".gif") else {
            fail("Usage: --preview-action <action> <pet-id> <output.gif> [all|skinny|normal|chubby] [--debug-rig] [--once] [--frame-ms 120,80,...]\nActions: "
                 + Action.allCases.map(\.rawValue).joined(separator: ", "))
        }
        let count = action.frameCount
        var options = arguments.dropFirst(3)
        var selection = "all"
        if let first = options.first, !first.hasPrefix("--") { selection = options.removeFirst() }
        var debugRig = false
        var repeats = true
        var delays = Array(repeating: action.defaultFrameMS, count: count)
        while let option = options.popFirst() {
            switch option {
            case "--debug-rig": debugRig = true
            case "--once": repeats = false
            case "--frame-ms":
                guard let value = options.popFirst() else { fail("Missing frame durations") }
                let fields = value.split(separator: ",", omittingEmptySubsequences: false)
                delays = fields.compactMap { Int($0) }
                guard fields.count == count, delays.count == count,
                      delays.allSatisfy({ (20...655350).contains($0) && $0.isMultiple(of: 10) }) else {
                    fail("Expected \(count) GIF delays in milliseconds (20...655350, multiples of 10)")
                }
            default: fail("Unknown preview option")
            }
        }
        let timing = MotionTiming(milliseconds: delays, repeats: repeats)
        if debugRig && !action.surface.isWall { fail("--debug-rig requires a climb action") }
        let selected = sizes.filter { selection == "all" || $0.0 == selection }
        guard !selected.isEmpty else { fail("Expected all, skinny, normal or chubby") }
        let id = arguments[1]
        guard let sprite = Catalog.all.first(where: { $0.id == id })?.sprite
                ?? CustomAppSprites.all.first(where: { $0.id == id })?.sprite else {
            fail("Unknown pet ID")
        }
        let variants = selected.map { sprite.variant($0.1) }
        let cycles = debugRig ? variants.map(action.climbCycle) : []
        let px = (debugRig ? 6 : 4) / sprite.pixelDensity
        let cellWidth = Int(ceil(CGFloat(variants.map { action.canvasWidth(for: $0) }.max()!) * px)) + 48
        let height = Int(ceil(CGFloat(variants.map(\.height).max()!) * px)) + 48
        let width = cellWidth * variants.count
        guard cycles.allSatisfy({ $0.count == count }) else { fail("Incomplete climb rig") }
        let data = NSMutableData()
        guard let gif = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, count, nil),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            fail("Could not allocate GIF canvas")
        }
        if timing.repeats {
            CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        }
        context.setShouldAntialias(false)
        for frame in 0..<count {
            context.setFillColor(hex("E9EDF2").cgColor)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            for (index, variant) in variants.enumerated() {
                let frameRows = action.rows(variant, palette: sprite.palette, frame: frame)
                let center = CGFloat(index * cellWidth) + CGFloat(cellWidth) / 2
                let span = CGFloat(frameRows.first?.count ?? variant.width) * px
                let x = (center - span / 2).rounded()
                let y: CGFloat = 24
                context.setFillColor(hex("64748B").cgColor)
                if action.surface.isWall {
                    let wall = action.surface == .leftWall ? x - 3 : (x + span).rounded()
                    context.fill(CGRect(x: wall, y: 8, width: 3, height: CGFloat(height - 16)))
                } else if action == .hang {
                    let grip = y + CGFloat(variant.height - variant.ceilingGripRow) * px
                    context.fill(CGRect(x: x - 8, y: grip, width: span + 16, height: 3))
                }
                ScreenOverlayView.drawGrid(frameRows, palette: sprite.palette,
                                           x: x, y: y, px: px, pixelBleed: 0, ctx: context)
                if debugRig {
                    context.saveGState()
                    context.translateBy(x: x, y: y + CGFloat(variant.height) * px)
                    context.scaleBy(x: px, y: -px)
                    drawRig(cycles[index], frame: frame, surface: action.surface, width: variant.width, in: context)
                    context.restoreGState()
                }
            }
            guard let image = context.makeImage() else { fail("Could not render motion frame") }
            let delay = Double(timing.milliseconds[frame]) / 1000
            let properties = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]]
            CGImageDestinationAddImage(gif, image, properties as CFDictionary)
        }
        guard CGImageDestinationFinalize(gif) else { fail("GIF encoding failed") }
        do {
            try data.write(to: URL(fileURLWithPath: arguments[2]), options: .atomic)
        } catch {
            fail("Could not write GIF. Check the output directory and permissions.")
        }
    }

    private static func drawRig(_ cycle: [PetRig.ClimbPose], frame: Int, surface: BorderSurface,
                                width: Int, in context: CGContext) {
        let pose = cycle[frame]
        let unit = CGFloat(pose.density)
        func center(_ point: PetRig.Point) -> CGPoint {
            let p = pose.project(point, on: surface, width: width)
            return CGPoint(x: CGFloat(p.x) + 0.5, y: CGFloat(p.y) + 0.5)
        }
        context.setShouldAntialias(true)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        func limb(_ points: [PetRig.Point], trail: [PetRig.Point], color: NSColor) {
            context.setStrokeColor(color.withAlphaComponent(0.55).cgColor)
            context.setLineWidth(0.6 * unit)
            context.addLines(between: trail.map(center))
            context.closePath()
            context.strokePath()
            let line = points.map(center)
            for (thickness, ink) in [(1.1, NSColor.white), (0.65, color)] {
                context.setLineWidth(thickness * unit)
                context.setStrokeColor(ink.cgColor)
                context.addLines(between: line)
                context.strokePath()
            }
            for point in line {
                let dot = CGRect(origin: point, size: .zero).insetBy(dx: -unit, dy: -unit)
                context.setFillColor(color.cgColor)
                context.fillEllipse(in: dot)
                context.setLineWidth(0.25 * unit)
                context.setStrokeColor(NSColor.white.cgColor)
                context.strokeEllipse(in: dot)
            }
        }
        limb([pose.arm, pose.elbow, pose.grip], trail: cycle.map(\.grip), color: hex("007D89"))
        limb([pose.leg, pose.knee, pose.shoe], trail: cycle.map(\.shoe), color: hex("C73F15"))
    }
}
