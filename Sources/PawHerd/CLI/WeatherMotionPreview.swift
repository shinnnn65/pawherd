import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Exercise the desktop menu, physics and renderer in an isolated world.
struct WeatherMotionPreview {
    let weather: ResolvedWeather

    static func export(petID: String, directory: String) {
        let definition: AgentDef
        if let agent = Catalog.all.first(where: { $0.id == petID }) {
            definition = agent
        } else if let entry = CustomAppSprites.all.first(where: { $0.id == petID }),
                  let id = entry.bundleIDs.first {
            let record = AppUsageRecord(bundleID: id, appName: entry.displayName, category: .infer(bundleID: id))
            definition = AgentDef.fromAppRecord(record, sprite: entry.sprite)
        } else {
            MotionLab.fail("Unknown pet ID")
        }
        let folder = URL(fileURLWithPath: directory, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Self.previewGaze(Pet(def: definition), to: folder.appendingPathComponent("gaze.gif"))
            try Self.previewTouch(Pet(def: definition), to: folder.appendingPathComponent("touch.gif"))
            for weather in [ResolvedWeather.rain, .wind, .sunny, .snow] {
                let scene = WeatherMotionPreview(weather: weather)
                if weather == .snow, let partner = Catalog.all.first(where: { $0.id != definition.id }) {
                    try scene.render(Pet(def: definition), partner: Pet(def: partner),
                                     to: folder.appendingPathComponent("snow-duel.gif"))
                }
                try scene.render(Pet(def: definition), to: folder.appendingPathComponent(weather.rawValue + ".gif"))
            }
        } catch {
            MotionLab.fail(error.localizedDescription)
        }
    }

    static func exportLaser(to outputPath: String) {
        let bounds = CGRect(x: 0, y: 0, width: 480, height: 220)
        let windowRect = CGRect(x: 220, y: 82, width: 165, height: 84)
        let world = PetWorld { [(101, windowRect)] }
        world.updateScreens([bounds])
        world.acceptWindowFrames([(101, windowRect)])
        world.nestPos = CGPoint(x: bounds.width - world.nestW - 22, y: 2)
        world.cabinEnv.desktopAtmosphereEnabled = false

        let now = Date()
        let configs: [(String, Date, CGFloat, CGFloat)] = [
            ("claude", now.addingTimeInterval(-60), 68, 1.05),
            ("codex", now.addingTimeInterval(-2 * 86400), 118, 0.88),
            ("antigravity", now.addingTimeInterval(-10 * 86400), 165, 1.24),
        ]
        for (idx, cfg) in configs.enumerated() {
            guard let def = Catalog.all.first(where: { $0.id == cfg.0 }) else { continue }
            let pet = Pet(def: def)
            pet.stats = AgentStats(sessions: idx == 2 ? 0 : 8, tokens: idx == 0 ? 500_000 : 0, lastActive: cfg.1)
            pet.level = 5
            pet.mode = .auto
            pet.state = .idle
            pet.x = cfg.2
            pet.y = 0
            pet.facing = 1
            world.pets.append(pet)
        }

        world.startLaserPointer()
        for (idx, pet) in world.pets.enumerated() {
            pet.laser.sessionID = world.laserSessionID
            pet.laser.interested = true
            pet.laser.speedScale = configs[idx].3
            pet.laser.cadencePhase = Double(idx * 2)
        }

        let url = URL(fileURLWithPath: outputPath)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let view = ScreenOverlayView(frame: bounds, world: world, screenOrigin: .zero)
            let count = 96
            let data = NSMutableData()
            guard let gif = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, count, nil),
                  let ctx = CGContext(data: nil, width: Int(bounds.width) * 2, height: Int(bounds.height + 12) * 2,
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { MotionLab.fail("Could not create laser preview") }
            CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            ctx.scaleBy(x: 2, y: 2)
            ctx.translateBy(x: 0, y: 12)
            ctx.interpolationQuality = .none
            ctx.setShouldAntialias(false)

            for frame in 0..<count {
                autoreleasepool {
                    let cursor: CGPoint
                    switch frame {
                    case 0..<32:
                        let u = CGFloat(frame) / 31
                        cursor = CGPoint(x: 190 + 185 * u, y: 36 + 18 * sin(u * .pi))
                    case 32..<58:
                        let u = CGFloat(frame - 32) / 25
                        cursor = CGPoint(x: 375 - 40 * u, y: 54 + 122 * u)
                    default:
                        let u = CGFloat(frame - 58) / 37
                        cursor = CGPoint(x: 335 - 260 * u, y: 176 - 144 * min(1, u * 1.4))
                    }
                    world.updateHover(globalMouse: cursor)
                    world.tick(1.0 / 25)

                    ctx.setFillColor(hex("223044").cgColor)
                    ctx.fill(bounds)
                    ctx.setFillColor(hex("475569").cgColor)
                    ctx.fill(CGRect(x: 0, y: -12, width: bounds.width, height: 12))

                    ctx.saveGState()
                    ctx.setFillColor(hex("334155").cgColor)
                    ctx.fill(windowRect)
                    ctx.setStrokeColor(hex("94A3B8").cgColor)
                    ctx.setLineWidth(1.5)
                    ctx.stroke(windowRect)
                    ctx.restoreGState()

                    guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else {
                        MotionLab.fail("Missing laser preview bitmap")
                    }
                    view.cacheDisplay(in: bounds, to: rep)
                    guard let image = rep.cgImage else { MotionLab.fail("Missing laser preview frame") }
                    ctx.draw(image, in: bounds)
                    guard let result = ctx.makeImage() else { MotionLab.fail("Missing composite") }
                    let delay = frame == count - 1 ? 0.45 : 0.04
                    CGImageDestinationAddImage(gif, result, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
                }
            }
            guard CGImageDestinationFinalize(gif) else { MotionLab.fail("Could not encode laser GIF") }
            try (data as Data).write(to: url, options: .atomic)
        } catch {
            MotionLab.fail(error.localizedDescription)
        }
    }

    private func render(_ pet: Pet, partner: Pet? = nil, to url: URL) throws {
        let bounds = CGRect(x: 0, y: 0, width: 320, height: 156)
        let world = PetWorld { [] }
        world.updateScreens([bounds])
        world.nestPos = CGPoint(x: -500, y: -500)
        world.cabinEnv = PetWorld.CabinEnvironment(weather: weather, desktopAtmosphereEnabled: true)
        pet.stats = AgentStats(sessions: 1, tokens: 1, lastActive: Date())
        pet.level = 5
        pet.mode = .auto
        pet.state = .idle
        pet.x = (weather == .wind || weather == .snow ? 68 : 160) - pet.w / 2
        pet.y = 0
        pet.facing = 1
        world.pets = [pet]
        if let partner {
            partner.state = .idle
            partner.stateTimer = 10
            partner.stats = pet.stats
            partner.level = pet.level
            partner.x = 252 - partner.w / 2
            partner.facing = -1
            world.pets.append(partner)
        }
        world.openRadialMenu(for: pet)
        for _ in 0..<6 { world.tick(1.0 / 25) }
        guard let button = world.radialButtons(for: pet).first else { MotionLab.fail("Missing weather action") }
        world.handleMouseDown(globalPt: button.center)
        world.handleMouseUp(globalPt: button.center)
        guard pet.weather.play != nil || pet.weather.snowballChargeTimer > 0 else { MotionLab.fail("Weather action failed to start") }
        let count: Int
        switch weather {
        case .snow: count = partner == nil ? 42 : 64
        case .sunny: count = 110
        case .wind, .rain: count = 72
        }
        try Self.record(world, bounds: bounds, count: count, sunny: weather == .sunny, to: url) { _ in }
    }

    private static func previewGaze(_ pet: Pet, to url: URL) throws {
        let bounds = CGRect(x: 0, y: 0, width: 340, height: 180)
        let world = PetWorld { [] }
        world.updateScreens([bounds])
        world.nestPos = CGPoint(x: -500, y: -500)
        world.cabinEnv.desktopAtmosphereEnabled = false
        pet.level = 12
        pet.stats = AgentStats(sessions: 1, tokens: 1, lastActive: Date())
        pet.refreshTimeDerived(now: Date())
        pet.mode = .auto
        pet.state = .idle
        pet.stateTimer = 10
        pet.blinkTimer = 2.2
        pet.x = bounds.midX - pet.w / 2
        world.pets = [pet]
        try record(world, bounds: bounds, count: 126, sunny: false, showCursor: true, to: url) { frame in
            let progress = Double(frame - 10) / 90
            guard (0...1).contains(progress) else {
                world.updateHover(globalMouse: CGPoint(x: -500, y: -500))
                return
            }
            let angle = progress * 2 * Double.pi
            world.updateHover(globalMouse: CGPoint(x: pet.cx + 120 * cos(angle),
                                                  y: pet.cy + 106 * abs(sin(angle))))
        }
    }

    private static func previewTouch(_ pet: Pet, to url: URL) throws {
        let bounds = CGRect(x: 0, y: 0, width: 320, height: 216)
        let world = PetWorld { [] }
        world.updateScreens([bounds])
        world.nestPos = CGPoint(x: -500, y: -500)
        world.cabinEnv.desktopAtmosphereEnabled = false
        pet.level = 12
        pet.stats = AgentStats(sessions: 1, tokens: 1, lastActive: Date())
        pet.mode = .auto
        pet.state = .idle
        pet.stateTimer = 10
        pet.x = 112 - pet.w / 2
        pet.y = 0
        pet.facing = 1
        pet.blinkTimer = 6
        world.pets = [pet]
        pet.refreshTimeDerived(now: Date())
        let center = CGPoint(x: pet.cx, y: pet.cy)
        try record(world, bounds: bounds, count: 112, sunny: false, to: url) { frame in
            switch frame {
            case 4...27:
                // Select the ordinary petting response and use small strokes to avoid tickling.
                pet.petRollResolved = true
                let offset = CGFloat((frame / 3) % 2 == 0 ? 4 : -4)
                world.updateHover(globalMouse: CGPoint(x: center.x + offset, y: center.y))
            case 28:
                world.updateHover(globalMouse: .zero)
            case 40:
                world.handleMouseDown(globalPt: CGPoint(x: pet.cx, y: pet.cy))
            case 41...64:
                let progress = CGFloat(frame - 40) / 24
                let point = CGPoint(x: center.x + 88 * progress, y: center.y + 76 * sin(progress * .pi / 2))
                world.handleMouseDragged(globalPt: point, timestamp: Double(frame) / 25)
            case 83:
                world.handleMouseUp(globalPt: CGPoint(x: center.x + 88, y: center.y + 76), timestamp: Double(frame) / 25)
            default: break
            }
        }
    }

    private static func record(_ world: PetWorld, bounds: CGRect, count: Int, sunny: Bool, showCursor: Bool = false,
                               to url: URL, input: (Int) -> Void) throws {
        let view = ScreenOverlayView(frame: bounds, world: world, screenOrigin: .zero)
        let data = NSMutableData()
        guard let gif = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, count, nil),
              let ctx = CGContext(data: nil, width: Int(bounds.width) * 2, height: Int(bounds.height + 12) * 2, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { MotionLab.fail("Could not create weather preview") }
        CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        ctx.scaleBy(x: 2, y: 2)
        ctx.translateBy(x: 0, y: 12)
        ctx.interpolationQuality = .none
        ctx.setShouldAntialias(false)
        for frame in 0..<count {
            autoreleasepool {
                input(frame)
                if frame > 0 { world.tick(1.0 / 25) }
                ctx.setFillColor(hex(sunny ? "645064" : "34475B").cgColor)
                ctx.fill(bounds)
                ctx.setFillColor(hex(sunny ? "A07B71" : "63788C").cgColor)
                ctx.fill(CGRect(x: 0, y: -12, width: bounds.width, height: 12))
                guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else { MotionLab.fail("Missing preview bitmap") }
                view.cacheDisplay(in: bounds, to: rep)
                guard let image = rep.cgImage else { MotionLab.fail("Missing preview frame") }
                ctx.draw(image, in: bounds)
                if showCursor, let point = world.lastMousePos, bounds.contains(point) {
                    let arrow = ["K.......", "KK......", "KWK.....", "KWWK....", "KWWWK...",
                                 "KWWWWK..", "KWWWWWK.", "KWWWKKKK", "KWKKWK..", "KK.KWK..", "....K..."]
                    ScreenOverlayView.drawGrid(arrow, palette: ["K": hex("172233"), "W": .white],
                                               x: point.x.rounded(), y: point.y.rounded() - 22,
                                               px: 2, pixelBleed: 0, ctx: ctx)
                }
                guard let result = ctx.makeImage() else { MotionLab.fail("Missing composite") }
                let delay = frame == count - 1 ? 0.45 : 0.04
                CGImageDestinationAddImage(gif, result, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
            }
        }
        guard CGImageDestinationFinalize(gif) else { MotionLab.fail("Could not encode weather GIF") }
        try (data as Data).write(to: url, options: .atomic)
    }
}
