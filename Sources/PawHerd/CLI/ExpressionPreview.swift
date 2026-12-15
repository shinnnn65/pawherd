import AppKit
import ImageIO
import UniformTypeIdentifiers

extension MotionLab {
    static func exportExpressions(to directory: URL) {
        let samples = [
            ("Claude", Sprites.claude), ("Codex", Sprites.codex),
            ("DeepSeek", CustomAppSprites.deepseekSprite), ("微信", CustomAppSprites.wechatSprite),
            ("Chrome", CustomAppSprites.chromeSprite), ("Finder", CustomAppSprites.finderSprite)
        ]
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch { fail("Could not create expression preview directory") }
        for (size, hunger) in sizes {
            let rigs = samples.map { name, sprite in
                guard let rig = FaceRig(rows: sprite.variant(hunger).standing, palette: sprite.palette) else {
                    fail("Missing facial landmarks for \(name) (\(size))")
                }
                return rig
            }
            let expressions = PetExpression.allCases
            let sheet = canvas(width: 1032, height: 65 + expressions.count * 156)
            for (index, sample) in samples.enumerated() {
                label(sample.0, x: 174 + index * 156, y: sheet.height - 35, in: sheet)
            }
            for (row, expression) in expressions.enumerated() {
                let y = sheet.height - 143 - row * 156
                label(expression.rawValue, x: 48, y: y, in: sheet)
                for (index, rig) in rigs.enumerated() {
                    draw(rig.rows(expression), sprite: samples[index].1,
                         x: 174 + index * 156, y: y, scale: 3, in: sheet)
                }
            }
            let url = directory.appendingPathComponent("faces-\(size).png")
            guard let image = sheet.makeImage(),
                  let png = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
            else { fail("Could not create expression sheet") }
            CGImageDestinationAddImage(png, image, nil)
            guard CGImageDestinationFinalize(png) else { fail("Could not write expression sheet") }

            // The eyes react first, followed by the mouth. Hold the last pose before looping.
            typealias Beat = (pose: PetExpression, mouth: PetExpression?, blink: Bool, duration: Double)
            let beats: [Beat] = [
                (.neutral, nil, false, 0.75), (.neutral, nil, true, 0.10), (.neutral, nil, false, 0.28),
                (.happy, .sleeping, false, 0.14), (.happy, nil, false, 0.72),
                (.happy, .sleeping, false, 0.18), (.content, nil, false, 0.9),
                (.surprised, .focused, false, 0.10), (.surprised, nil, false, 0.75),
                (.nervous, .surprised, false, 0.16), (.nervous, nil, false, 0.7),
                (.focused, nil, false, 0.8), (.effort, .focused, false, 0.12), (.effort, nil, false, 0.68),
                (.angry, nil, false, 0.8), (.angry, nil, true, 0.09), (.dizzy, nil, false, 0.88),
                (.sad, .dizzy, false, 0.12), (.sad, nil, false, 0.9),
                (.sleepy, .focused, false, 0.35), (.sleepy, nil, false, 0.72),
                (.sleeping, .sleepy, false, 0.2), (.sleeping, nil, false, 1.1)
            ]
            let output = directory.appendingPathComponent("faces-\(size).gif")
            guard let gif = CGImageDestinationCreateWithURL(output as CFURL, UTType.gif.identifier as CFString,
                                                           beats.count, nil)
            else { fail("Could not create expression GIF") }
            CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            for beat in beats {
                let frame = canvas(width: 780, height: 568)
                label(beat.pose.rawValue, x: 390, y: 538, in: frame)
                for (index, rig) in rigs.enumerated() {
                    let rows = rig.rows(beat.pose, blinking: beat.blink, mouthPose: beat.mouth)
                    draw(rows, sprite: samples[index].1, x: 130 + index % 3 * 260,
                         y: 386 - index / 3 * 252, scale: 5, in: frame)
                }
                guard let image = frame.makeImage() else { fail("Could not render expression") }
                let properties = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: beat.duration]]
                CGImageDestinationAddImage(gif, image, properties as CFDictionary)
            }
            guard CGImageDestinationFinalize(gif) else { fail("Could not write expression GIF") }
        }
    }

    private static func canvas(width: Int, height: Int) -> CGContext {
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { fail("Could not allocate expression canvas") }
        context.setFillColor(hex("FFF5E3").cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context
    }

    private static func label(_ text: String, x: Int, y: Int, in context: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 20),
                                                        .foregroundColor: hex("523729")]
        let size = text.size(withAttributes: attributes)
        text.draw(at: CGPoint(x: CGFloat(x) - size.width / 2, y: CGFloat(y) - size.height / 2),
                  withAttributes: attributes)
    }

    private static func draw(_ rows: [String], sprite: Sprite, x: Int, y: Int, scale: Int, in context: CGContext) {
        let px = CGFloat(scale) / sprite.pixelDensity
        ScreenOverlayView.drawGrid(rows, palette: sprite.palette,
            x: (CGFloat(x) - CGFloat(rows.first?.count ?? 0) * px / 2).rounded(),
            y: (CGFloat(y) - CGFloat(rows.count) * px / 2).rounded(), px: px, pixelBleed: 0, ctx: context)
    }
}
