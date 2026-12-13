#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Pure-Swift concept art -> PawHerd 16-bit SpriteBody & palette converter (zero external dependencies).
// Usage:
//   swift scripts/import_pet_sprite.swift <image> --names a,b,c [--height 46] [--colors 10]
//     --height may exceed the standard sprite height for high-density artwork.
//     [--fixed-faces b] [--out-swift out.swift] [--preview-dir dir]

struct RGBPixel {
    var r: Double
    var g: Double
    var b: Double
    var a: Double

    func distSq(to other: RGBPixel) -> Double {
        let dr = r - other.r
        let dg = g - other.g
        let db = b - other.b
        return dr * dr + dg * dg + db * db
    }

    var brightness: Double { max(r, max(g, b)) / 255.0 }
    var saturation: Double {
        let mx = max(r, max(g, b))
        let mn = min(r, min(g, b))
        return mx > 0 ? (mx - mn) / mx : 0
    }
    var hex: String {
        String(
            format: "%02X%02X%02X",
            max(0, min(255, Int(r.rounded()))),
            max(0, min(255, Int(g.rounded()))),
            max(0, min(255, Int(b.rounded())))
        )
    }
}

struct Options {
    var inputPath = ""
    var names: [String] = []
    var targetHeight: Int? = nil
    var pitchOverride: Double? = nil
    var maxColors = 10
    var fixedFaces: Set<String> = []
    var outSwift: String?
    var previewDir: String?
}

func parseArgs() -> Options {
    var opts = Options()
    let args = Array(CommandLine.arguments.dropFirst())
    var i = 0
    while i < args.count {
        let arg = args[i]
        switch arg {
        case "--names":
            i += 1
            if i < args.count {
                opts.names = args[i].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            }
        case "--height":
            i += 1
            if i < args.count, let h = Int(args[i]), h >= 24, h <= 120 {
                opts.targetHeight = h
            }
        case "--pitch":
            i += 1
            if i < args.count, args[i].lowercased() != "auto", let p = Double(args[i]), p >= 2.0, p <= 32.0 {
                opts.pitchOverride = p
            }
        case "--colors":
            i += 1
            if i < args.count, let c = Int(args[i]), c >= 2, c <= 16 {
                opts.maxColors = c
            }
        case "--fixed-faces":
            i += 1
            if i < args.count {
                opts.fixedFaces = Set(args[i].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
            }
        case "--out-swift":
            i += 1
            if i < args.count { opts.outSwift = args[i] }
        case "--preview-dir":
            i += 1
            if i < args.count { opts.previewDir = args[i] }
        default:
            if opts.inputPath.isEmpty && !arg.hasPrefix("-") {
                opts.inputPath = arg
            }
        }
        i += 1
    }
    if opts.inputPath.isEmpty {
        fputs("Usage: swift scripts/import_pet_sprite.swift <image> [--names a,b,c] [--height 46] [--colors 10] [--fixed-faces b] [--out-swift path] [--preview-dir dir]\n", stderr)
        exit(1)
    }
    return opts
}

func loadBitmap(path: String) -> (width: Int, height: Int, pixels: [RGBPixel]) {
    guard let image = NSImage(contentsOfFile: path) else {
        fputs("Failed to load image at \(path)\n", stderr)
        exit(1)
    }
    let repRaw = image.representations.first
    let w = max(1, repRaw?.pixelsWide ?? Int(image.size.width))
    let h = max(1, repRaw?.pixelsHigh ?? Int(image.size.height))

    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: w,
        pixelsHigh: h,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: w * 4,
        bitsPerPixel: 32
    ) else {
        fputs("Failed to allocate NSBitmapImageRep\n", stderr)
        exit(1)
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: w, height: h), from: .zero, operation: .copy, fraction: 1.0)
    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.bitmapData else { exit(1) }
    var out: [RGBPixel] = []
    out.reserveCapacity(w * h)
    for idx in 0..<(w * h) {
        let base = idx * 4
        let a = Double(data[base + 3])
        let r = Double(data[base])
        let g = Double(data[base + 1])
        let b = Double(data[base + 2])
        if a > 0 && a < 255 {
            let s = 255.0 / a
            out.append(RGBPixel(r: min(255, r * s), g: min(255, g * s), b: min(255, b * s), a: a))
        } else {
            out.append(RGBPixel(r: r, g: g, b: b, a: a))
        }
    }
    return (w, h, out)
}

func buildForegroundMask(width: Int, height: Int, pixels: [RGBPixel]) -> [Bool] {
    let corners = [
        pixels[0],
        pixels[width - 1],
        pixels[(height - 1) * width],
        pixels[height * width - 1],
    ]
    let bg = RGBPixel(
        r: corners.map(\.r).reduce(0, +) / 4.0,
        g: corners.map(\.g).reduce(0, +) / 4.0,
        b: corners.map(\.b).reduce(0, +) / 4.0,
        a: 255
    )

    let toleranceSq = 34.0 * 34.0
    var visited = Array(repeating: false, count: width * height)
    var isBg = Array(repeating: false, count: width * height)
    var queue: [Int] = []
    queue.reserveCapacity(width * 4)

    func trySeed(_ x: Int, _ y: Int) {
        let idx = y * width + x
        guard !visited[idx] else { return }
        visited[idx] = true
        let px = pixels[idx]
        if px.a < 20 || px.distSq(to: bg) <= toleranceSq {
            isBg[idx] = true
            queue.append(idx)
        }
    }

    for x in 0..<width {
        trySeed(x, 0)
        trySeed(x, height - 1)
    }
    for y in 0..<height {
        trySeed(0, y)
        trySeed(width - 1, y)
    }

    var head = 0
    while head < queue.count {
        let idx = queue[head]
        head += 1
        let x = idx % width
        let y = idx / width
        let neighbors = [
            (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1),
        ]
        for (nx, ny) in neighbors where nx >= 0 && nx < width && ny >= 0 && ny < height {
            let nIdx = ny * width + nx
            guard !visited[nIdx] else { continue }
            visited[nIdx] = true
            let px = pixels[nIdx]
            if px.a < 20 || px.distSq(to: bg) <= toleranceSq {
                isBg[nIdx] = true
                queue.append(nIdx)
            }
        }
    }

    return isBg.map { !$0 }
}

struct ComponentBox {
    var minX: Int
    var maxX: Int
    var minY: Int
    var maxY: Int
}

func splitComponents(width: Int, height: Int, fg: [Bool], expectedCount: Int) -> [ComponentBox] {
    var colCounts = Array(repeating: 0, count: width)
    for x in 0..<width {
        var count = 0
        for y in 0..<height where fg[y * width + x] { count += 1 }
        colCounts[x] = count
    }

    let minColHeight = max(4, height / 60)
    var spans: [(Int, Int)] = []
    var start: Int?
    for x in 0..<width {
        if colCounts[x] >= minColHeight {
            if start == nil { start = x }
        } else if let s = start {
            spans.append((s, x - 1))
            start = nil
        }
    }
    if let s = start { spans.append((s, width - 1)) }

    // Filter tiny noise spans and merge tiny intra-character gaps if needed
    spans = spans.filter { ($0.1 - $0.0 + 1) >= max(8, width / 40) }
    var merged: [(Int, Int)] = []
    for sp in spans {
        if let last = merged.last, sp.0 - last.1 <= max(4, width / 80) {
            merged[merged.count - 1] = (last.0, sp.1)
        } else {
            merged.append(sp)
        }
    }
    if expectedCount > 0 && merged.count > expectedCount {
        merged.sort { ($0.1 - $0.0) > ($1.1 - $1.0) }
        merged = Array(merged.prefix(expectedCount)).sorted { $0.0 < $1.0 }
    }

    return merged.compactMap { (x0, x1) in
        var minY = height, maxY = -1, minX = x1, maxX = x0
        for y in 0..<height {
            for x in x0...x1 where fg[y * width + x] {
                if y < minY { minY = y }
                if y > maxY { maxY = y }
                if x < minX { minX = x }
                if x > maxX { maxX = x }
            }
        }
        guard maxY >= minY, maxX >= minX else { return nil }
        return ComponentBox(minX: minX, maxX: maxX, minY: minY, maxY: maxY)
    }
}

func isOutlineCandidate(_ px: RGBPixel) -> Bool {
    px.brightness < 0.22 && px.saturation < 0.55
}

func quantizeColors(_ samples: [RGBPixel], maxK: Int) -> [RGBPixel] {
    guard !samples.isEmpty else { return [] }
    let k = min(maxK, samples.count)
    var centers: [RGBPixel] = []
    centers.append(samples[samples.count / 2])

    while centers.count < k {
        var bestIdx = 0
        var bestDist = -1.0
        for (i, s) in samples.enumerated() {
            let d = centers.map { s.distSq(to: $0) }.min() ?? 0
            if d > bestDist {
                bestDist = d
                bestIdx = i
            }
        }
        if bestDist < 18.0 * 18.0 { break }
        centers.append(samples[bestIdx])
    }

    for _ in 0..<12 {
        var sums = Array(repeating: (r: 0.0, g: 0.0, b: 0.0, n: 0), count: centers.count)
        for s in samples {
            var bestC = 0
            var bestD = Double.infinity
            for (ci, c) in centers.enumerated() {
                let d = s.distSq(to: c)
                if d < bestD { bestD = d; bestC = ci }
            }
            sums[bestC].r += s.r
            sums[bestC].g += s.g
            sums[bestC].b += s.b
            sums[bestC].n += 1
        }
        for ci in 0..<centers.count where sums[ci].n > 0 {
            let n = Double(sums[ci].n)
            centers[ci] = RGBPixel(r: sums[ci].r / n, g: sums[ci].g / n, b: sums[ci].b / n, a: 255)
        }
    }

    // Merge centers that ended up very close (< 22 RGB distance)
    var finalCenters: [RGBPixel] = []
    for c in centers {
        if !finalCenters.contains(where: { $0.distSq(to: c) < 22.0 * 22.0 }) {
            finalCenters.append(c)
        }
    }
    return finalCenters
}

struct ConvertedSprite {
    let name: String
    let width: Int
    let height: Int
    let standing: [String]
    let withoutArms: [String]
    let armRow: Int
    let footRows: Int
    let limbFill: Character
    let limbShadow: Character
    let fixedFace: Bool
    let eyeBackground: Character
    let palette: [(Character, String)]
}

/// Estimate native logical pixel pitch (step) & phase inside a character bounding box by maximizing
/// mean edge contrast on candidate grid lines while penalizing intra-cell color variance.
func detectNativePitch(
    box: ComponentBox,
    imgW: Int,
    imgH: Int,
    pixels: [RGBPixel],
    fg: [Bool]
) -> (stepX: Double, stepY: Double, phaseX: Double, phaseY: Double) {
    let compW = box.maxX - box.minX + 1
    let compH = box.maxY - box.minY + 1

    var gx = Array(repeating: 0.0, count: compW)
    var gy = Array(repeating: 0.0, count: compH)
    for dy in 1..<(compH - 1) {
        let y = box.minY + dy
        for dx in 1..<(compW - 1) {
            let x = box.minX + dx
            let idx = y * imgW + x
            let c = pixels[idx]
            let l = pixels[idx - 1]
            let u = pixels[idx - imgW]
            let dxVal = sqrt(c.distSq(to: l))
            let dyVal = sqrt(c.distSq(to: u))
            if dxVal > 26 { gx[dx] += dxVal }
            if dyVal > 26 { gy[dy] += dyVal }
        }
    }

    func bestAxisPitch(grad: [Double], totalSpan: Int) -> (step: Double, phase: Double) {
        var bestStep = max(4.0, Double(totalSpan) / 50.0)
        var bestPhase = 0.0
        var bestScore = -1.0

        // Search candidate logical grid dimensions targeting PawHerd's 42..58 range
        let minCells = 38
        let maxCells = 60
        for cells in minCells...maxCells {
            let step = Double(totalSpan) / Double(cells)
            guard step >= 4.0, step <= 16.0 else { continue }
            // Check 5 sub-pixel offsets around step
            let offCount = max(4, min(10, Int(step.rounded())))
            for oi in 0..<offCount {
                let phase = Double(oi) / Double(offCount) * step
                var lineSum = 0.0
                var midSum = 0.0
                var k = 0
                var lines = 0
                while true {
                    let pos = phase + Double(k) * step
                    let ix = Int(pos.rounded())
                    if ix >= totalSpan - 1 { break }
                    if ix > 0 {
                        // Allow +-1px around exact line for JPEG edge width
                        let peak = max(grad[ix], max(grad[ix - 1], grad[ix + 1]))
                        lineSum += peak
                        let mid = Int((pos + step * 0.5).rounded())
                        if mid > 0 && mid < totalSpan - 1 {
                            midSum += grad[mid]
                        }
                        lines += 1
                    }
                    k += 1
                }
                guard lines >= 10 else { continue }
                // Boundary mean minus interior midpoint mean captures sharp pixel periodicity without sub-harmonic bias
                let score = (lineSum - midSum * 0.85) / Double(lines)
                if score > bestScore {
                    bestScore = score
                    bestStep = step
                    bestPhase = phase
                }
            }
        }
        return (bestStep, bestPhase)
    }

    let ax = bestAxisPitch(grad: gx, totalSpan: compW)
    let ay = bestAxisPitch(grad: gy, totalSpan: compH)
    // Prefer isotropic square pixels by averaging both axes when close
    let isoStep = abs(ax.step - ay.step) <= 0.7 ? (ax.step + ay.step) * 0.5 : min(ax.step, ay.step)
    return (isoStep, isoStep, ax.phase, ay.phase)
}

func convertComponent(
    name: String,
    box: ComponentBox,
    imgW: Int,
    imgH: Int,
    pixels: [RGBPixel],
    fg: [Bool],
    targetHeightOverride: Int?,
    pitchOverride: Double?,
    maxColors: Int,
    fixedFace: Bool
) -> ConvertedSprite {
    let compW = Double(box.maxX - box.minX + 1)
    let compH = Double(box.maxY - box.minY + 1)
    let detected = detectNativePitch(box: box, imgW: imgW, imgH: imgH, pixels: pixels, fg: fg)
    let targetH: Int
    let targetW: Int
    if let hOverride = targetHeightOverride {
        targetH = hOverride
        var w = max(32, min(120, Int((compW / compH * Double(targetH)).rounded())))
        if w % 2 != 0 { w += 1 }
        targetW = w
    } else {
        let pitch = pitchOverride ?? detected.stepY
        targetH = max(36, min(60, Int((compH / pitch).rounded())))
        targetW = max(32, min(56, Int((compW / pitch).rounded())))
    }
    fputs("  [\(name)] box=\(Int(compW))x\(Int(compH)) detectedPitch=\(String(format: "%.2f", detected.stepY)) -> grid=\(targetW)x\(targetH)\n", stderr)

    var cellPixels = Array(repeating: Array(repeating: RGBPixel(r: 0, g: 0, b: 0, a: 0), count: targetW), count: targetH)
    var cellMask = Array(repeating: Array(repeating: false, count: targetW), count: targetH)
    var cellOutline = Array(repeating: Array(repeating: false, count: targetW), count: targetH)

    for gy in 0..<targetH {
        let y0f = Double(box.minY) + Double(gy) / Double(targetH) * compH
        let y1f = Double(box.minY) + Double(gy + 1) / Double(targetH) * compH
        for gx in 0..<targetW {
            let x0f = Double(box.minX) + Double(gx) / Double(targetW) * compW
            let x1f = Double(box.minX) + Double(gx + 1) / Double(targetW) * compW

            // Sample central 56% of each cell on a 4x4 grid to avoid JPEG blur edges
            var fgCount = 0
            var totalSamples = 0
            var outlineCount = 0
            var interiorSamples: [RGBPixel] = []
            for sy in 0..<4 {
                let py = min(box.maxY, max(box.minY, Int((y0f + (Double(sy) * 0.18 + 0.23) * (y1f - y0f)).rounded(.down))))
                for sx in 0..<4 {
                    let px = min(box.maxX, max(box.minX, Int((x0f + (Double(sx) * 0.18 + 0.23) * (x1f - x0f)).rounded(.down))))
                    totalSamples += 1
                    let idx = py * imgW + px
                    if fg[idx] {
                        fgCount += 1
                        let c = pixels[idx]
                        if isOutlineCandidate(c) {
                            outlineCount += 1
                        } else {
                            interiorSamples.append(c)
                        }
                    }
                }
            }

            guard Double(fgCount) / Double(totalSamples) >= 0.45 else { continue }
            cellMask[gy][gx] = true
            if outlineCount >= max(4, fgCount / 2) || interiorSamples.isEmpty {
                cellOutline[gy][gx] = true
            } else {
                let avgR = interiorSamples.map(\.r).reduce(0, +) / Double(interiorSamples.count)
                let avgG = interiorSamples.map(\.g).reduce(0, +) / Double(interiorSamples.count)
                let avgB = interiorSamples.map(\.b).reduce(0, +) / Double(interiorSamples.count)
                // Choose medoid to stay faithful to flat pixel fills
                let avg = RGBPixel(r: avgR, g: avgG, b: avgB, a: 255)
                let medoid = interiorSamples.min { $0.distSq(to: avg) < $1.distSq(to: avg) } ?? avg
                cellPixels[gy][gx] = medoid
            }
        }
    }

    // Remove isolated 1px speckles outside silhouette
    for gy in 0..<targetH {
        for gx in 0..<targetW where cellMask[gy][gx] {
            let n = [(gx-1, gy), (gx+1, gy), (gx, gy-1), (gx, gy+1)]
                .filter { $0.0 >= 0 && $0.0 < targetW && $0.1 >= 0 && $0.1 < targetH && cellMask[$0.1][$0.0] }
                .count
            if n == 0 {
                cellMask[gy][gx] = false
                cellOutline[gy][gx] = false
            }
        }
    }

    var allInterior: [RGBPixel] = []
    for gy in 0..<targetH {
        for gx in 0..<targetW where cellMask[gy][gx] && !cellOutline[gy][gx] {
            allInterior.append(cellPixels[gy][gx])
        }
    }
    let centers = quantizeColors(allInterior, maxK: maxColors)
    var counts = Array(repeating: 0, count: centers.count)
    var mappedIdx = Array(repeating: Array(repeating: -1, count: targetW), count: targetH)
    for gy in 0..<targetH {
        for gx in 0..<targetW where cellMask[gy][gx] && !cellOutline[gy][gx] {
            let px = cellPixels[gy][gx]
            let best = centers.indices.min { centers[$0].distSq(to: px) < centers[$1].distSq(to: px) } ?? 0
            mappedIdx[gy][gx] = best
            counts[best] += 1
        }
    }

    // Order color indices by frequency (most frequent = B), excluding E/m/K/.
    let sortedCenters = centers.indices.sorted { counts[$0] > counts[$1] }
    let keyPool: [Character] = ["B", "L", "H", "S", "D", "W", "A", "P", "G", "Y", "R", "O", "U", "C", "F", "M"]
    var centerToChar: [Int: Character] = [:]
    var palette: [(Character, String)] = [("K", "32221D")]
    for (rank, ci) in sortedCenters.enumerated() where counts[ci] > 0 {
        let ch = rank < keyPool.count ? keyPool[rank] : Character("Z")
        centerToChar[ci] = ch
        palette.append((ch, centers[ci].hex))
    }

    var grid = Array(repeating: Array(repeating: Character("."), count: targetW), count: targetH)
    for gy in 0..<targetH {
        for gx in 0..<targetW where cellMask[gy][gx] {
            if cellOutline[gy][gx] {
                grid[gy][gx] = "K"
            } else {
                grid[gy][gx] = centerToChar[mappedIdx[gy][gx]] ?? "B"
            }
        }
    }

    // Despeckle isolated 1px interior dots
    let beforeDespeckle = grid
    for gy in 1..<(targetH - 1) {
        for gx in 1..<(targetW - 1) {
            let c = beforeDespeckle[gy][gx]
            guard c != ".", c != "K" else { continue }
            let neighbors = [beforeDespeckle[gy-1][gx], beforeDespeckle[gy+1][gx], beforeDespeckle[gy][gx-1], beforeDespeckle[gy][gx+1]]
            if !neighbors.contains(c) {
                let interiorNeighbors = neighbors.filter { $0 != "." && $0 != "K" }
                if let dom = interiorNeighbors.max(by: { a, b in
                    interiorNeighbors.filter { $0 == a }.count < interiorNeighbors.filter { $0 == b }.count
                }) {
                    grid[gy][gx] = dom
                }
            }
        }
    }

    // Tag interior dark eye clusters ("E") & mouth ("m") when not fixedFace
    var eyeBackground: Character = "B"
    if !fixedFace {
        // Mark outer outline pixels connected within 2px of '.'
        var isPerimeter = Array(repeating: Array(repeating: false, count: targetW), count: targetH)
        for gy in 0..<targetH {
            for gx in 0..<targetW where grid[gy][gx] == "K" {
                let nearBg = (-1...1).contains { dy in
                    (-1...1).contains { dx in
                        let ny = gy + dy, nx = gx + dx
                        if ny < 0 || ny >= targetH || nx < 0 || nx >= targetW { return true }
                        return grid[ny][nx] == "."
                    }
                }
                if nearBg { isPerimeter[gy][gx] = true }
            }
        }
        // Flood from perimeter K
        var perimQueue: [(Int, Int)] = []
        for gy in 0..<targetH {
            for gx in 0..<targetW where isPerimeter[gy][gx] { perimQueue.append((gx, gy)) }
        }
        var pHead = 0
        while pHead < perimQueue.count {
            let (cx, cy) = perimQueue[pHead]; pHead += 1
            for dy in -1...1 {
                for dx in -1...1 {
                    let nx = cx + dx, ny = cy + dy
                    guard nx >= 0, nx < targetW, ny >= 0, ny < targetH else { continue }
                    if grid[ny][nx] == "K" && !isPerimeter[ny][nx] {
                        isPerimeter[ny][nx] = true
                        perimQueue.append((nx, ny))
                    }
                }
            }
        }

        // Collect disconnected interior K components inside face band
        let fy0 = Int(Double(targetH) * 0.34), fy1 = Int(Double(targetH) * 0.68)
        let fx0 = Int(Double(targetW) * 0.24), fx1 = Int(Double(targetW) * 0.76)
        var seen = Array(repeating: Array(repeating: false, count: targetW), count: targetH)
        var components: [[(Int, Int)]] = []
        for gy in fy0...fy1 {
            for gx in fx0...fx1 where grid[gy][gx] == "K" && !isPerimeter[gy][gx] && !seen[gy][gx] {
                var comp: [(Int, Int)] = []
                var q = [(gx, gy)]
                seen[gy][gx] = true
                var h = 0
                while h < q.count {
                    let (cx, cy) = q[h]; h += 1
                    comp.append((cx, cy))
                    for (nx, ny) in [(cx-1, cy), (cx+1, cy), (cx, cy-1), (cx, cy+1)] {
                        guard nx >= 0, nx < targetW, ny >= 0, ny < targetH else { continue }
                        if grid[ny][nx] == "K" && !isPerimeter[ny][nx] && !seen[ny][nx] {
                            seen[ny][nx] = true
                            q.append((nx, ny))
                        }
                    }
                }
                if comp.count <= 16 { components.append(comp) }
            }
        }

        let midX = Double(targetW) / 2.0
        let leftEye = components.filter {
            let avgX = Double($0.map(\.0).reduce(0, +)) / Double($0.count)
            return avgX < midX - 2.0
        }.min {
            let d0 = abs(Double($0.map(\.0).reduce(0, +)) / Double($0.count) - (midX - 5.5))
            let d1 = abs(Double($1.map(\.0).reduce(0, +)) / Double($1.count) - (midX - 5.5))
            return d0 < d1
        }
        let rightEye = components.filter {
            let avgX = Double($0.map(\.0).reduce(0, +)) / Double($0.count)
            return avgX > midX + 2.0
        }.min {
            let d0 = abs(Double($0.map(\.0).reduce(0, +)) / Double($0.count) - (midX + 5.5))
            let d1 = abs(Double($1.map(\.0).reduce(0, +)) / Double($1.count) - (midX + 5.5))
            return d0 < d1
        }

        var eyeNeighborCounts: [Character: Int] = [:]
        for eye in [leftEye, rightEye].compactMap({ $0 }) {
            for (ex, ey) in eye {
                grid[ey][ex] = "E"
                for (nx, ny) in [(ex-1, ey), (ex+1, ey), (ex, ey-1), (ex, ey+1)] where nx >= 0 && nx < targetW && ny >= 0 && ny < targetH {
                    let nc = grid[ny][nx]
                    if nc != "." && nc != "K" && nc != "E" {
                        eyeNeighborCounts[nc, default: 0] += 1
                    }
                }
            }
        }
        if let bgCh = eyeNeighborCounts.max(by: { $0.value < $1.value })?.key {
            eyeBackground = bgCh
            palette.append(("E", "2B1B17"))
        }

        if let mouth = components.first(where: {
            let avgX = Double($0.map(\.0).reduce(0, +)) / Double($0.count)
            return abs(avgX - midX) <= 2.5 && $0.count <= 6
        }) {
            for (mx, my) in mouth { grid[my][mx] = "m" }
            palette.append(("m", "2B1B17"))
        }
    }

    // Build withoutArms by trimming lateral arm protrusions in the arm band
    var withoutArms = grid
    var rowL = Array(repeating: targetW, count: targetH)
    var rowR = Array(repeating: -1, count: targetH)
    for y in 0..<targetH {
        if let l = grid[y].firstIndex(where: { $0 != "." }),
           let r = grid[y].lastIndex(where: { $0 != "." }) {
            rowL[y] = l
            rowR[y] = r
        }
    }

    let hipY = Int(Double(targetH) * 0.78)
    let shoulderY = Int(Double(targetH) * 0.50)
    let baseLeft = rowL[shoulderY] < targetW ? rowL[shoulderY] : rowL[hipY]
    let baseRight = rowR[shoulderY] >= 0 ? rowR[shoulderY] : rowR[hipY]

    let armStartY = Int(Double(targetH) * 0.52)
    let armEndY = Int(Double(targetH) * 0.76)
    var strippedRows: [Int] = []
    var armCharCounts: [Character: Int] = [:]

    for y in armStartY...min(targetH - 6, armEndY) {
        let t = Double(y - armStartY) / Double(max(1, armEndY - armStartY))
        let expL = Int((Double(baseLeft) * (1.0 - t) + Double(max(baseLeft, rowL[hipY]) - 1) * t).rounded())
        let expR = Int((Double(baseRight) * (1.0 - t) + Double(min(baseRight, rowR[hipY]) + 1) * t).rounded())
        if rowL[y] < expL - 1 {
            strippedRows.append(y)
            for x in rowL[y]..<expL {
                let ch = withoutArms[y][x]
                if ch != "." && ch != "K" { armCharCounts[ch, default: 0] += 1 }
                withoutArms[y][x] = "."
            }
            if expL < targetW { withoutArms[y][expL] = "K" }
        }
        if rowR[y] > expR + 1 {
            strippedRows.append(y)
            for x in (expR + 1)...rowR[y] {
                let ch = withoutArms[y][x]
                if ch != "." && ch != "K" { armCharCounts[ch, default: 0] += 1 }
                withoutArms[y][x] = "."
            }
            if expR >= 0 { withoutArms[y][expR] = "K" }
        }
    }

    let armRow = strippedRows.min() ?? Int(Double(targetH) * 0.58)
    let limbFill = armCharCounts.max(by: { $0.value < $1.value })?.key ?? "B"
    let limbShadow = (palette.first(where: { $0.0 == "S" })?.0) ?? limbFill

    return ConvertedSprite(
        name: name,
        width: targetW,
        height: targetH,
        standing: grid.map { String($0) },
        withoutArms: withoutArms.map { String($0) },
        armRow: armRow,
        footRows: 4,
        limbFill: limbFill,
        limbShadow: limbShadow,
        fixedFace: fixedFace,
        eyeBackground: eyeBackground,
        palette: palette
    )
}

func renderPreviewPNG(rows: [String], palette: [Character: String], scale: Int, to url: URL) {
    let h = rows.count
    let w = rows.first?.count ?? 1
    let pw = w * scale
    let ph = h * scale
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pw,
        pixelsHigh: ph,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return }

    var colors: [Character: NSColor] = [:]
    for (ch, hx) in palette {
        let v = UInt32(hx, radix: 16) ?? 0
        colors[ch] = NSColor(
            srgbRed: CGFloat((v >> 16) & 0xFF) / 255.0,
            green: CGFloat((v >> 8) & 0xFF) / 255.0,
            blue: CGFloat(v & 0xFF) / 255.0,
            alpha: 1.0
        )
    }

    NSGraphicsContext.saveGraphicsState()
    if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
        NSGraphicsContext.current = ctx
        NSColor(srgbRed: 0.92, green: 0.90, blue: 0.86, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: pw, height: ph).fill()
        for (ry, row) in rows.enumerated() {
            let y = (h - 1 - ry) * scale
            for (rx, ch) in row.enumerated() where ch != "." {
                guard let color = colors[ch] else { continue }
                color.setFill()
                NSRect(x: rx * scale, y: y, width: scale, height: scale).fill()
            }
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    try? rep.representation(using: .png, properties: [:])?.write(to: url)
}

func formatSwift(_ list: [ConvertedSprite]) -> String {
    var out = "// Generated by scripts/import_pet_sprite.swift — review eye ('E'/'m') & withoutArms before committing\n"
    for s in list {
        out += "\nstatic let \(s.name): [String] = [\n"
        for row in s.standing { out += "    \"\(row)\",\n" }
        out += "]\n\n"
        out += "static let \(s.name)WithoutArms: [String] = [\n"
        for row in s.withoutArms { out += "    \"\(row)\",\n" }
        out += "]\n\n"
        out += "static let \(s.name)Sprite = Sprite(\n"
        out += "    SpriteBody(\n"
        out += "        standing: \(s.name),\n"
        out += "        withoutArms: \(s.name)WithoutArms,\n"
        out += "        armRow: \(s.armRow),\n"
        out += "        footRows: \(s.footRows),\n"
        out += "        limbFill: \"\(s.limbFill)\",\n"
        out += "        limbShadow: \"\(s.limbShadow)\"\n"
        out += "    ),\n"
        out += "    palette: [\n"
        for (ch, hx) in s.palette {
            out += "        \"\(ch)\": \"\(hx)\",\n"
        }
        out += "    ],\n"
        out += "    fixedFace: \(s.fixedFace),\n"
        out += "    eyeBackground: \"\(s.eyeBackground)\"\n"
        out += ")\n"
    }
    return out
}

let opts = parseArgs()
let (w, h, px) = loadBitmap(path: opts.inputPath)
let fg = buildForegroundMask(width: w, height: h, pixels: px)
let boxes = splitComponents(width: w, height: h, fg: fg, expectedCount: opts.names.count)

var converted: [ConvertedSprite] = []
for (idx, box) in boxes.enumerated() {
    let name = idx < opts.names.count ? opts.names[idx] : "pet\(idx + 1)"
    let item = convertComponent(
        name: name,
        box: box,
        imgW: w,
        imgH: h,
        pixels: px,
        fg: fg,
        targetHeightOverride: opts.targetHeight,
        pitchOverride: opts.pitchOverride,
        maxColors: opts.maxColors,
        fixedFace: opts.fixedFaces.contains(name)
    )
    converted.append(item)
}

if let dir = opts.previewDir {
    let dirURL = URL(fileURLWithPath: dir, isDirectory: true)
    try? FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
    for s in converted {
        let palDict = Dictionary(uniqueKeysWithValues: s.palette)
        renderPreviewPNG(rows: s.standing, palette: palDict, scale: 6, to: dirURL.appendingPathComponent("\(s.name)-standing.png"))
        renderPreviewPNG(rows: s.withoutArms, palette: palDict, scale: 6, to: dirURL.appendingPathComponent("\(s.name)-without-arms.png"))
    }
}

let swiftText = formatSwift(converted)
if let outPath = opts.outSwift {
    try? swiftText.write(toFile: outPath, atomically: true, encoding: .utf8)
} else {
    print(swiftText)
}
print("Converted \(converted.count) sprites from \(w)x\(h) image.")
