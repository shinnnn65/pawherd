import AppKit
import Darwin
import Foundation

enum BenchmarkRunner {
    private static let mb = 1024.0 * 1024.0

    static func run() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        print("=== PawHerd Benchmark ===")
        benchWorldTick(petCount: 10, ticks: 200)
        benchWorldTick(petCount: 50, ticks: 200)
        benchWorldTick(petCount: 200, ticks: 200)
        benchOverlayRender(petCount: 10, frames: 120)
        benchOverlayRender(petCount: 50, frames: 120)
        benchScanner()
        benchWindowOutlines()
        benchHexParsing()
        benchAtlasPacker()
        benchMetalBatcher(petCount: 50, frames: 120)
        benchMetalBatcher(petCount: 200, frames: 120)
        benchMetalBatcher(petCount: 1000, frames: 120)
        benchRoomUniformsAndBaseBuilder()
        benchMetalLiveGPUIfAvailable()
        print(String(format: "Process RSS: %.2f MB", currentRSSMB()))
        print("=== End Benchmark ===")
    }

    private static func benchWorldTick(petCount: Int, ticks: Int) {
        let screens = [
            CGRect(x: 0, y: 0, width: 1440, height: 900),
            CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        ]
        var windows: PetWorld.WindowFrames = []
        for i in 0..<12 {
            let sx: CGFloat = i < 6 ? 0 : 1440
            let rect = CGRect(
                x: sx + CGFloat((i % 6) * 180 + 80),
                y: CGFloat(160 + (i % 4) * 110),
                width: 420,
                height: 280
            )
            windows.append((id: i + 1, rect: rect))
        }
        let world = PetWorld { windows }
        world.updateScreens(screens)

        let now = Date()
        for i in 0..<petCount {
            let def = Catalog.all[i % Catalog.all.count]
            let p = Pet(def: def)
            p.stats = AgentStats(sessions: 20, tokens: 5_000_000, lastActive: now.addingTimeInterval(-30))
            p.level = 10
            let screen = screens[i % screens.count]
            p.x = screen.minX + 60 + CGFloat((i * 47) % Int(screen.width - 160))
            p.y = screen.minY + (i % 5 == 0 ? 350 : 0)
            p.state = (i % 5 == 0) ? .fall : .walk
            p.facing = (i % 2 == 0) ? 1 : -1
            p.stateTimer = 10
            p.emit(.heart, count: 5)
            world.pets.append(p)
        }

        // Warmup
        for _ in 0..<5 { world.tick(1.0 / 60.0) }

        var samples = [Double]()
        samples.reserveCapacity(ticks)
        let tTotal0 = CACurrentMediaTime()
        for step in 0..<ticks {
            if step % 20 == 0 {
                for p in world.pets where p.particles.count < 5 {
                    p.emit(.star, count: 2)
                }
            }
            let t0 = CACurrentMediaTime()
            world.tick(1.0 / 60.0)
            let dt = (CACurrentMediaTime() - t0) * 1000.0
            samples.append(dt)
        }
        let totalMs = (CACurrentMediaTime() - tTotal0) * 1000.0
        samples.sort()
        print(String(
            format: "WorldTick[%3d pets, %d ticks]: total=%.2f ms | P50=%.4f ms | P95=%.4f ms | P99=%.4f ms",
            petCount, ticks, totalMs,
            percentile(samples, 0.50),
            percentile(samples, 0.95),
            percentile(samples, 0.99)
        ))
    }

    private static func benchOverlayRender(petCount: Int, frames: Int) {
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let now = Date()
        for i in 0..<petCount {
            let def = Catalog.all[i % Catalog.all.count]
            let p = Pet(def: def)
            p.stats = AgentStats(sessions: 20, tokens: 5_000_000, lastActive: now)
            p.level = 8
            p.x = 40 + CGFloat((i * 73) % 1760)
            p.y = 4 + CGFloat((i % 4) * 120)
            p.state = .walk
            p.emit(.heart, count: 4)
            world.pets.append(p)
        }

        let overlay = ScreenOverlayView(
            frame: NSRect(origin: .zero, size: screen.size),
            world: world,
            screenOrigin: .zero,
            usesTiles: true
        )
        overlay.renderFrame()

        var samples = [Double]()
        samples.reserveCapacity(frames)
        for frameIdx in 0..<frames {
            for (idx, p) in world.pets.enumerated() {
                p.x = 40 + CGFloat((Int(p.x) + 7 + idx) % 1760)
                if frameIdx % 8 == 0 {
                    p.motionPlayer.advance(by: 1, perFrame: 1, count: SpriteMotionArtwork.frameCount(on: p.surface))
                }
            }
            let t0 = CACurrentMediaTime()
            overlay.renderFrame()
            samples.append((CACurrentMediaTime() - t0) * 1000.0)
        }
        samples.sort()
        print(String(
            format: "OverlayRender[%2d pets, %d frames]: P50=%.4f ms | P95=%.4f ms",
            petCount, frames, percentile(samples, 0.50), percentile(samples, 0.95)
        ))
    }

    private static func benchScanner() {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("pawherd-bench-\(UUID().uuidString)", isDirectory: true)
        let claudeDir = root.appendingPathComponent("claude", isDirectory: true)
        let codexDir = root.appendingPathComponent("codex", isDirectory: true)
        try? fm.createDirectory(at: claudeDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: codexDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let claudeFile = claudeDir.appendingPathComponent("session.jsonl")
        let codexFile = codexDir.appendingPathComponent("session.jsonl")

        // Generate ~10 MB Claude JSONL + ~10 MB Codex JSONL
        let claudeLine = #"{"type":"assistant","message":{"role":"assistant","content":"working on task payload padding for realistic line length in jsonl transcript logs","usage":{"input_tokens":1234,"cache_read_input_tokens":500,"output_tokens":567}}}"# + "\n"
        let claudeChunk = String(repeating: claudeLine, count: 100)
        var claudeData = Data()
        claudeData.reserveCapacity(10_500_000)
        let targetBytes = 10 * 1024 * 1024
        if let chunkData = claudeChunk.data(using: .utf8) {
            while claudeData.count < targetBytes { claudeData.append(chunkData) }
        }
        try? claudeData.write(to: claudeFile)

        let codexFiller = #"{"type":"event_msg","payload":{"type":"agent_reasoning","text":"analyzing codebase structure and checking modules with moderate padding length"}}"# + "\n"
        let codexTailLine = #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":500000,"cached_input_tokens":120000,"output_tokens":45000,"total_tokens":545000}}}}"# + "\n"
        var codexData = Data()
        codexData.reserveCapacity(10_500_000)
        if let fillerChunk = String(repeating: codexFiller, count: 100).data(using: .utf8) {
            while codexData.count < targetBytes - 4096 { codexData.append(fillerChunk) }
        }
        if let tailData = codexTailLine.data(using: .utf8) {
            codexData.append(tailData)
        }
        try? codexData.write(to: codexFile)

        let totalMB = Double(claudeData.count + codexData.count) / mb
        let scanner = AgentScanner(indexURL: nil)

        let tCold0 = CACurrentMediaTime()
        let c1 = scanner.scanAdditiveJSONL([claudeDir.path], keys: ByteTokenScanner.claudeKeys)
        let x1 = scanner.scanCodexJSONL([codexDir.path])
        let coldMs = (CACurrentMediaTime() - tCold0) * 1000.0
        let throughput = totalMB / max(0.0001, coldMs / 1000.0)

        let tWarm0 = CACurrentMediaTime()
        let c2 = scanner.scanAdditiveJSONL([claudeDir.path], keys: ByteTokenScanner.claudeKeys)
        let x2 = scanner.scanCodexJSONL([codexDir.path])
        let warmMs = (CACurrentMediaTime() - tWarm0) * 1000.0

        // Append 4 KB to Claude JSONL and rescan
        let appendData = Data(String(repeating: claudeLine, count: 20).utf8)
        if let fh = try? FileHandle(forUpdating: claudeFile) {
            _ = try? fh.seekToEnd()
            try? fh.write(contentsOf: appendData)
            try? fh.close()
        }

        let tAppend0 = CACurrentMediaTime()
        let c3 = scanner.scanAdditiveJSONL([claudeDir.path], keys: ByteTokenScanner.claudeKeys)
        let appendMs = (CACurrentMediaTime() - tAppend0) * 1000.0

        print(String(
            format: "Scanner[%.1f MB]: cold=%.2f ms (%.1f MB/s) | warm=%.4f ms | append4KB=%.2f ms | tokens=(%d,%d)->(%d,%d)->%d",
            totalMB, coldMs, throughput, warmMs, appendMs,
            c1.tokens, x1.tokens, c2.tokens, x2.tokens, c3.tokens
        ))
    }

    private static func benchWindowOutlines() {
        let screens = [
            CGRect(x: 0, y: 0, width: 1440, height: 900),
            CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        ]
        var frames: PetWorld.WindowFrames = []
        for i in 0..<30 {
            let sx: CGFloat = i < 15 ? 0 : 1440
            frames.append((
                id: i + 1,
                rect: CGRect(x: sx + CGFloat((i * 53) % 900), y: CGFloat((i * 41) % 600), width: 480, height: 360)
            ))
        }
        let iterations = 200
        let t0 = CACurrentMediaTime()
        var count = 0
        for _ in 0..<iterations {
            var covering: [CGRect] = []
            var outlines: [Int: WindowOutline] = [:]
            for (id, rect) in frames {
                outlines[id] = WindowOutline(id: id, rect: rect, screens: screens, covering: covering)
                covering.append(rect)
            }
            count += outlines.count
        }
        let avgMs = ((CACurrentMediaTime() - t0) * 1000.0) / Double(iterations)
        print(String(format: "WindowOutlines[30 windows, %d iters]: avg=%.4f ms (sink=%d)", iterations, avgMs, count))
    }

    private static func benchHexParsing() {
        let inputs = ["FF6B9A", "#1E293B", "FACC15", "#38BDF8", "93C5FD", "0F172A"]
        let count = 100_000
        let t0 = CACurrentMediaTime()
        var acc: CGFloat = 0
        for i in 0..<count {
            let c = hex(inputs[i % inputs.count])
            acc += c.redComponent
        }
        let totalMs = (CACurrentMediaTime() - t0) * 1000.0
        print(String(format: "HexParse[%d calls]: total=%.2f ms (sink=%.2f)", count, totalMs, acc))
    }

    private static func benchAtlasPacker() {
        var packer = ShelfAtlasPacker(width: 2048, height: 2048, gutter: 1)
        let t0 = CACurrentMediaTime()
        var packed = 0
        for i in 0..<500 {
            let w = 24 + (i % 5) * 8
            let h = 24 + (i % 4) * 6
            if packer.allocate(width: w, height: h) != nil { packed += 1 }
        }
        let ms = (CACurrentMediaTime() - t0) * 1000.0
        print(String(format: "AtlasPacker[2048x2048, %d/500 sprites]: total=%.4f ms | util=%.1f%%",
                     packed, ms, packer.utilization * 100.0))
    }

    private static func benchMetalBatcher(petCount: Int, frames: Int) {
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let now = Date()
        for i in 0..<petCount {
            let p = Pet(def: Catalog.all[i % Catalog.all.count])
            p.stats = AgentStats(sessions: 20, tokens: 5_000_000, lastActive: now)
            p.level = 12
            p.x = 40 + CGFloat((i * 73) % 1760)
            p.y = 4 + CGFloat((i % 4) * 120)
            p.state = .walk
            p.emit(.heart, count: 4)
            world.pets.append(p)
        }

        // Pre-warm a cached mock atlas lookup dictionary so batching speed reflects pure steady-state GPU prep.
        var cachedAtlas: [MetalEngine.AtlasPetKey: AtlasSpriteEntry] = [:]
        let provider = DesktopAtlasProvider(
            spriteLookup: { key, rows, _, outline, _, _, _, _ in
                if let hit = cachedAtlas[key] { return hit }
                let grid = rows()
                let cols = grid.map(\.count).max() ?? 28
                let pad: CGFloat = outline ? 1 : 0
                let entry = AtlasSpriteEntry(
                    uvRect: SIMD4<Float>(0, 0, 0.05, 0.05),
                    padding: pad,
                    logicalSize: CGSize(width: CGFloat(cols) + 2 * pad, height: CGFloat(max(1, grid.count)) + 2 * pad)
                )
                cachedAtlas[key] = entry
                return entry
            },
            uiLookup: { _, size, _, _ in
                AtlasSpriteEntry(uvRect: SIMD4<Float>(0, 0, 0.05, 0.05), padding: 0, logicalSize: size)
            }
        )

        var batcher = DesktopSceneBatcher()
        _ = batcher.buildFrame(world: world, screenOrigin: .zero, viewportSize: screen.size, backingScale: 2, atlas: provider)

        var samples = [Double]()
        samples.reserveCapacity(frames)
        var instanceSink = 0
        for frameIdx in 0..<frames {
            for (idx, p) in world.pets.enumerated() {
                p.x = 40 + CGFloat((Int(p.x) + 7 + idx) % 1760)
                if frameIdx % 8 == 0 {
                    p.motionPlayer.advance(by: 1, perFrame: 1, count: SpriteMotionArtwork.frameCount(on: p.surface))
                }
            }
            let t0 = CACurrentMediaTime()
            _ = batcher.buildFrame(
                world: world, screenOrigin: .zero, viewportSize: screen.size, backingScale: 2, atlas: provider
            )
            samples.append((CACurrentMediaTime() - t0) * 1000.0)
            instanceSink += batcher.spriteBatch.instances.count
        }
        samples.sort()
        print(String(
            format: "MetalBatcher[%4d pets, %d frames]: P50=%.4f ms | P95=%.4f ms (avgInstances=%d)",
            petCount, frames, percentile(samples, 0.50), percentile(samples, 0.95), instanceSink / frames
        ))
    }

    private static func benchRoomUniformsAndBaseBuilder() {
        let metrics = RoomStaticGeometryBuilder.Metrics(
            gridW: 384, gridH: 203, cx: 192, topY: 33.5, halfW: 192, isoSlope: 0.47
        )
        let tBase0 = CACurrentMediaTime()
        let bufs = RoomStaticGeometryBuilder.build(m: metrics, palette: .night, showFootprints: true)
        let baseMs = (CACurrentMediaTime() - tBase0) * 1000.0

        let tUni0 = CACurrentMediaTime()
        var acc: Float = 0
        for i in 0..<1000 {
            let hour = Double(i % 96) / 4.0
            let weather = WeatherState.resolve(mode: .rain, hour: hour)
            let lighting = RoomTimeLighting.forHour(hour, weather: weather)
            let u = RoomLightingUniforms(
                lighting: lighting, gridW: 384, gridH: 203, cx: 192, topY: 33.5,
                halfW: 192, isoSlope: 0.47, elapsed: Double(i) * 0.016, isDark: true, windowHovered: false
            )
            acc += u.floorPatch.w + u.skyTop.x
        }
        let uniMs = (CACurrentMediaTime() - tUni0) * 1000.0
        print(String(format: "RoomStaticBase[384x203]: build=%.2f ms (px=%d) | RoomUniforms[1000 updates]: total=%.2f ms (sink=%.1f)",
                     baseMs, bufs.basePixels.count, uniMs, acc))
    }

    private static func benchMetalLiveGPUIfAvailable() {
        guard let engine = MetalEngine.shared else {
            print("MetalGPU: unavailable in current sandbox environment (CPU fallback active)")
            return
        }
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let world = PetWorld { [] }
        world.updateScreens([screen])
        let now = Date()
        for i in 0..<1000 {
            let p = Pet(def: Catalog.all[i % Catalog.all.count])
            p.stats = AgentStats(sessions: 10, tokens: 1_000_000, lastActive: now)
            p.x = 40 + CGFloat((i * 37) % 1760)
            p.y = 4 + CGFloat((i % 8) * 110)
            p.state = .walk
            world.pets.append(p)
        }
        var batcher = DesktopSceneBatcher()
        let atlas = DesktopAtlasProvider.live(engine: engine)
        _ = batcher.buildFrame(world: world, screenOrigin: .zero, viewportSize: screen.size, backingScale: 1, atlas: atlas)
        let vp = ViewportUniforms(viewportSize: SIMD2<Float>(1920, 1080), backingScale: 1, time: 0)

        let t0 = CACurrentMediaTime()
        let img = engine.renderSpritesOffscreen(
            spriteInstances: batcher.spriteBatch.instances,
            uiInstances: batcher.uiBatch.instances,
            viewport: vp
        )
        let ms = (CACurrentMediaTime() - t0) * 1000.0
        print(String(format: "MetalGPU[1000 pets offscreen]: %.2f ms (image=%@)", ms, img != nil ? "ok" : "nil"))
    }

    private static func percentile(_ sorted: [Double], _ p: Double) -> Double {
        guard !sorted.isEmpty else { return 0 }
        let idx = min(sorted.count - 1, max(0, Int(Double(sorted.count - 1) * p)))
        return sorted[idx]
    }

    private static func currentRSSMB() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
        let kerr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        guard kerr == KERN_SUCCESS else { return 0 }
        return Double(info.resident_size) / mb
    }
}
