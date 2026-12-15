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
        let view = ScreenOverlayView(frame: bounds, world: world, screenOrigin: .zero)
        let count: Int
        switch weather {
        case .snow: count = partner == nil ? 42 : 64
        case .sunny: count = 110
        case .wind, .rain: count = 72
        }
        let data = NSMutableData()
        guard let gif = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, count, nil),
              let ctx = CGContext(data: nil, width: 640, height: 336, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { MotionLab.fail("Could not create weather preview") }
        CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        ctx.scaleBy(x: 2, y: 2)
        ctx.translateBy(x: 0, y: 12)
        ctx.interpolationQuality = .none
        ctx.setShouldAntialias(false)
        for frame in 0..<count {
            autoreleasepool {
                if frame > 0 { world.tick(1.0 / 25) }
                ctx.setFillColor(hex(weather == .sunny ? "645064" : "34475B").cgColor)
                ctx.fill(bounds)
                ctx.setFillColor(hex(weather == .sunny ? "A07B71" : "63788C").cgColor)
                ctx.fill(CGRect(x: 0, y: -12, width: 320, height: 12))
                guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else { MotionLab.fail("Missing preview bitmap") }
                view.cacheDisplay(in: bounds, to: rep)
                guard let image = rep.cgImage else { MotionLab.fail("Missing preview frame") }
                ctx.draw(image, in: bounds)
                guard let result = ctx.makeImage() else { MotionLab.fail("Missing composite") }
                let delay = frame == count - 1 ? 0.45 : 0.04
                CGImageDestinationAddImage(gif, result, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
            }
        }
        guard CGImageDestinationFinalize(gif) else { MotionLab.fail("Could not encode weather GIF") }
        try (data as Data).write(to: url, options: .atomic)
    }
}
