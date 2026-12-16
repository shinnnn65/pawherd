import AppKit

/// Shared 16-bit pixel artwork for the desktop laser pointer, beam dots, and projected red dot.
enum DesktopLaserArtwork {
    static let penPixel: CGFloat = 1.8
    static let dotPixel: CGFloat = 2.0
    static let beamPixel: CGFloat = 1.6

    /// Diagonal laser pointer sprite facing right-down toward its emitter tip.
    static let penRows: [String] = [
        "KK..........",
        "KMK.........",
        ".KMK........",
        "..KMMK......",
        "...KMBRK....",
        "....KMMMK...",
        ".....KMMMK..",
        "......KMMMK.",
        ".......KMMRK",
        "........KRRK",
        ".........KK.",
    ]

    static let penPalette: [Character: NSColor] = [
        "K": hex("172033"),
        "M": hex("94A3B8"),
        "B": hex("CBD5E1"),
        "R": hex("FF3B5C"),
    ]

    static let dotRows: [String] = [
        ".RRR.",
        "RWWWR",
        "RWWWR",
        "RWWWR",
        ".RRR.",
    ]

    static let dotPalette: [Character: NSColor] = [
        "R": hex("FF2E54"),
        "W": hex("FFF1F2"),
    ]

    static let beamRows: [String] = [
        "RR",
        "RR",
    ]

    static let beamPalette: [Character: NSColor] = [
        "R": hex("FF4D6D"),
    ]

    static func penRows(facingLeft: Bool, pointingUp: Bool = false) -> [String] {
        let vertical = pointingUp ? Array(penRows.reversed()) : penRows
        return facingLeft ? vertical.map { String($0.reversed()) } : vertical
    }
}

/// Read-only render snapshot for the desktop laser pen, beam, and glowing dot across all three renderers.
struct DesktopLaserRenderSnapshot {
    struct BeamSample {
        let origin: CGPoint
        let opacity: Float
    }

    let penOrigin: CGPoint
    let penFacingLeft: Bool
    let penPointingUp: Bool
    let dotOrigin: CGPoint
    let dotSize: CGSize
    let trailOrigins: [(origin: CGPoint, opacity: Float)]
    let beamSamples: [BeamSample]
    let beamSize: CGSize

    init?(world: PetWorld, screen: CGRect) {
        guard world.isLaserActive, world.laserDotInitialized else { return nil }
        let pen = world.laserPenPos
        let dot = world.laserDotPos

        let penW = CGFloat(DesktopLaserArtwork.penRows[0].count) * DesktopLaserArtwork.penPixel
        let penH = CGFloat(DesktopLaserArtwork.penRows.count) * DesktopLaserArtwork.penPixel
        let dotGridW = CGFloat(DesktopLaserArtwork.dotRows[0].count) * DesktopLaserArtwork.dotPixel
        let dotGridH = CGFloat(DesktopLaserArtwork.dotRows.count) * DesktopLaserArtwork.dotPixel
        let beamGridW = CGFloat(DesktopLaserArtwork.beamRows[0].count) * DesktopLaserArtwork.beamPixel
        let beamGridH = CGFloat(DesktopLaserArtwork.beamRows.count) * DesktopLaserArtwork.beamPixel

        let facingLeft = dot.x < pen.x
        let pointingUp = dot.y > pen.y + 6
        let emitter = pen
        let penOrigin = CGPoint(
            x: facingLeft ? emitter.x : emitter.x - penW,
            y: pointingUp ? emitter.y - penH : emitter.y
        )

        let penBounds = CGRect(origin: penOrigin, size: CGSize(width: penW, height: penH)).insetBy(dx: -8, dy: -8)
        let dotBounds = CGRect(x: dot.x - dotGridW / 2, y: dot.y - dotGridH / 2, width: dotGridW, height: dotGridH)
            .insetBy(dx: -16, dy: -16)
        guard screen.intersects(penBounds) || screen.intersects(dotBounds) else { return nil }

        let distance = hypot(dot.x - emitter.x, dot.y - emitter.y)
        let stepCount = min(44, max(8, Int((distance / 18).rounded())))
        var samples: [BeamSample] = []
        if distance > 8 {
            samples.reserveCapacity(stepCount)
            for idx in 1..<stepCount {
                let u = CGFloat(idx) / CGFloat(stepCount)
                let bx = emitter.x + (dot.x - emitter.x) * u - beamGridW / 2
                let by = emitter.y + (dot.y - emitter.y) * u - beamGridH / 2
                let pt = CGPoint(x: bx, y: by)
                if screen.insetBy(dx: -8, dy: -8).contains(pt) {
                    let pulse = 0.34 + 0.16 * sin(world.t * 18 - Double(idx) * 0.45)
                    samples.append(BeamSample(origin: pt, opacity: Float(pulse)))
                }
            }
        }

        var trails: [(origin: CGPoint, opacity: Float)] = []
        let trailCount = world.laserTrail.count
        for (idx, pt) in world.laserTrail.enumerated() {
            let ratio = Float(idx + 1) / Float(max(1, trailCount + 1))
            trails.append((
                origin: CGPoint(x: pt.x - dotGridW / 2, y: pt.y - dotGridH / 2),
                opacity: 0.42 * ratio
            ))
        }

        self.penOrigin = penOrigin
        self.penFacingLeft = facingLeft
        self.penPointingUp = pointingUp
        self.dotOrigin = CGPoint(x: dot.x - dotGridW / 2, y: dot.y - dotGridH / 2)
        self.dotSize = CGSize(width: dotGridW, height: dotGridH)
        self.trailOrigins = trails
        self.beamSamples = samples
        self.beamSize = CGSize(width: beamGridW, height: beamGridH)
    }
}
