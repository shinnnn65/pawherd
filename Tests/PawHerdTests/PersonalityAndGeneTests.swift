import Foundation
import XCTest
@testable import PawHerd

final class PersonalityAndGeneTests: XCTestCase {
    func testDesktopArchetypeMappingAndMicroVariation() {
        let chrome = PetPersonality.resolve(id: "app:chrome", appName: "Chrome", category: .browser, bundleIDs: ["com.google.Chrome"])
        let arc = PetPersonality.resolve(id: "app:arc", appName: "Arc", category: .browser, bundleIDs: ["company.thebrowser.Browser"])
        let wechat = PetPersonality.resolve(id: "app:wechat", appName: "微信", category: .social, bundleIDs: ["com.tencent.xinWeChat"])
        let figma = PetPersonality.resolve(id: "app:figma", appName: "Figma", category: .design, bundleIDs: ["com.figma.Desktop"])
        let notion = PetPersonality.resolve(id: "app:notion", appName: "Notion", category: .productivity, bundleIDs: ["notion.id"])
        let spotify = PetPersonality.resolve(id: "app:spotify", appName: "Spotify", category: .media, bundleIDs: ["com.spotify.client"])
        let finder = PetPersonality.resolve(id: "app:finder", appName: "Finder", category: .utility, bundleIDs: ["com.apple.finder"])

        XCTAssertEqual(chrome.archetype, .explorer)
        XCTAssertEqual(arc.archetype, .explorer)
        XCTAssertEqual(wechat.archetype, .extrovert)
        XCTAssertEqual(figma.archetype, .artist)
        XCTAssertEqual(notion.archetype, .scholar)
        XCTAssertEqual(spotify.archetype, .chillDJ)
        XCTAssertEqual(finder.archetype, .butler)

        // 同原型不同软件有确定性个体微调
        XCTAssertNotEqual(chrome.traits, arc.traits)
        // 相同输入确定性一致
        let chromeAgain = PetPersonality.resolve(id: "app:chrome", appName: "Chrome", category: .browser, bundleIDs: ["com.google.Chrome"])
        XCTAssertEqual(chrome, chromeAgain)
        // 社交话痨的相遇冷却短于效率学霸
        XCTAssertLessThan(wechat.traits.meetCooldownSeconds, notion.traits.meetCooldownSeconds)
        // 佛系乐手的打盹倾向高于卷王极客
        let geek = PetPersonality.resolve(id: "claude", appName: "Claude", category: .coding, bundleIDs: ["com.anthropic.claudefordesktop"])
        XCTAssertGreaterThan(spotify.traits.sleepWeightMul, geek.traits.sleepWeightMul)
    }

    func testSynthesizedSpritesSatisfyAllMotionAndPaletteInvariants() {
        let samples: [(String, String, AppCategory, Bool)] = [
            ("org.mozilla.firefox", "Firefox", .browser, false),
            ("com.tinyspeck.slackmacgap", "Slack", .social, false),
            ("com.bohemiancoding.sketch3", "Sketch", .design, false),
            ("com.microsoft.VSCode", "VS Code", .coding, false),
            ("notion.id", "Notion", .productivity, false),
            ("com.spotify.client", "Spotify", .media, false),
            ("com.apple.ActivityMonitor", "Activity Monitor", .utility, false),
            ("company.thebrowser.Browser", "Arc", .browser, true),
        ]

        for (bid, name, cat, shiny) in samples {
            let rec = AppUsageRecord(bundleID: bid, appName: name, category: cat)
            let def = AgentDef.fromAppRecord(rec, isShinyOverride: shiny)
            let sprite = def.sprite

            XCTAssertNotNil(def.gene)
            XCTAssertEqual(def.gene?.isShiny, shiny)
            if shiny { XCTAssertEqual(def.gene?.headgear, .crown) }
            XCTAssertLessThan(sprite.skinny.width, sprite.chubby.width, bid)

            for variant in [sprite.normal, sprite.chubby, sprite.skinny] {
                for surface in BorderSurface.allCases {
                    for frame in 0..<SpriteMotionArtwork.frameCount(on: surface) {
                        for eyesClosed in [false, true] {
                            let rows = variant.rows(surface: surface, facing: 1, frame: frame, eyesClosed: eyesClosed)
                            XCTAssertEqual(rows.count, variant.height, bid)
                            XCTAssertTrue(rows.allSatisfy { $0.count == variant.width }, bid)
                            let chars = Set(rows.joined()).subtracting(["."])
                            XCTAssertTrue(chars.allSatisfy { sprite.palette[$0] != nil }, "Unmapped palette char in \(bid)")
                        }
                    }
                }
            }
        }
    }

    func testBadgeArtworkAndDarkBodyAutoContrast() {
        for badge in BadgeGene.allCases where badge != .none {
            guard let art = badge.artwork else {
                XCTFail("Missing artwork for \(badge)")
                continue
            }
            let widths = Set(art.rows.map(\.count))
            XCTAssertEqual(widths.count, 1, "Non-uniform badge width for \(badge)")
            let chars = Set(art.rows.joined()).subtracting(["."])
            XCTAssertTrue(chars.allSatisfy { art.palette[$0] != nil }, "Unmapped badge char in \(badge)")
        }

        // 深色素体自动反白五官，浅色素体使用深色五官
        let darkGene = PixelGene(
            primaryHex: "274C3B", dualToneHex: nil, accentHex: "54E86C",
            headgear: .headphones, face: .sleepy, badge: .musicNotes, isShiny: false
        )
        let darkSprite = PixelGeneSynthesizer.synthesizeSprite(from: darkGene)
        let darkEyeV = (darkSprite.palette["E"]?.usingColorSpace(.sRGB)?.brightnessComponent) ?? 0
        XCTAssertGreaterThan(darkEyeV, 0.7)

        let lightGene = PixelGene(
            primaryHex: "EAD4B4", dualToneHex: nil, accentHex: "D99B52",
            headgear: .mortarboard, face: .focused, badge: .openBook, isShiny: false
        )
        let lightSprite = PixelGeneSynthesizer.synthesizeSprite(from: lightGene)
        let lightEyeV = (lightSprite.palette["E"]?.usingColorSpace(.sRGB)?.brightnessComponent) ?? 1
        XCTAssertLessThan(lightEyeV, 0.35)

        // 设计类支持双色渐变素体
        let figmaRec = AppUsageRecord(bundleID: "com.bohemiancoding.sketch3", appName: "Sketch", category: .design)
        let figmaDef = AgentDef.fromAppRecord(figmaRec)
        XCTAssertNotNil(figmaDef.gene?.dualToneHex)
    }

    func testFloatingBadgeLayoutVisibilityStates() {
        let rec = AppUsageRecord(bundleID: "com.spotify.client", appName: "Spotify", category: .media)
        let def = AgentDef.fromAppRecord(rec)
        let pet = Pet(def: def)
        pet.state = .idle
        pet.surface = .floor

        XCTAssertNotNil(PixelGeneSynthesizer.floatingBadgeLayout(for: pet, restScale: 1, time: 0))

        pet.state = .sleep
        XCTAssertNil(PixelGeneSynthesizer.floatingBadgeLayout(for: pet, restScale: 1, time: 0))

        pet.state = .drag
        XCTAssertNil(PixelGeneSynthesizer.floatingBadgeLayout(for: pet, restScale: 1, time: 0))

        pet.state = .idle
        pet.surface = .leftWall
        XCTAssertNil(PixelGeneSynthesizer.floatingBadgeLayout(for: pet, restScale: 1, time: 0))

        pet.surface = .floor
        pet.say("Listening", 2.0)
        XCTAssertNil(PixelGeneSynthesizer.floatingBadgeLayout(for: pet, restScale: 1, time: 0))
    }

    func testMonochromeIconExtractionAndNeutralPalette() throws {
        func makeIconRep(bg: NSColor, fg: NSColor) -> NSBitmapImageRep {
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: 16, pixelsHigh: 16,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .calibratedRGB, bytesPerRow: 0, bitsPerPixel: 0
            )!
            NSGraphicsContext.saveGraphicsState()
            if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
                NSGraphicsContext.current = ctx
                bg.setFill()
                NSRect(x: 0, y: 0, width: 16, height: 16).fill()
                fg.setFill()
                NSRect(x: 5, y: 5, width: 6, height: 6).fill()
            }
            NSGraphicsContext.restoreGraphicsState()
            return rep
        }

        // 白底黑图案（如黑白浏览器/效率工具）应识别为奶白而非绿兜底，且高光保持低饱和中性色
        let whiteLogo = makeIconRep(bg: NSColor(srgbRed: 0.98, green: 0.98, blue: 0.98, alpha: 1),
                                    fg: NSColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1))
        let lightColors = try XCTUnwrap(AppIconColorExtractor.sampleColors(from: whiteLogo, category: .other))
        XCTAssertEqual(lightColors.primary, "EAECEF")

        let lightGene = PixelGene(primaryHex: lightColors.primary, dualToneHex: lightColors.dualTone,
                                  accentHex: lightColors.accent, headgear: .antenna, face: .cheerful,
                                  badge: .compass, isShiny: false)
        let lightSprite = PixelGeneSynthesizer.synthesizeSprite(from: lightGene)
        XCTAssertLessThan(lightSprite.palette["L"]?.usingColorSpace(.sRGB)?.saturationComponent ?? 1, 0.15)
        XCTAssertLessThan(lightSprite.palette["E"]?.usingColorSpace(.sRGB)?.brightnessComponent ?? 1, 0.35)

        // 黑底白图案应识别为深炭黑并自动反白五官
        let darkLogo = makeIconRep(bg: NSColor(srgbRed: 0.10, green: 0.10, blue: 0.12, alpha: 1),
                                   fg: NSColor(srgbRed: 0.96, green: 0.96, blue: 0.96, alpha: 1))
        let darkColors = try XCTUnwrap(AppIconColorExtractor.sampleColors(from: darkLogo, category: .other))
        XCTAssertEqual(darkColors.primary, "343844")

        let darkGene = PixelGene(primaryHex: darkColors.primary, dualToneHex: darkColors.dualTone,
                                 accentHex: darkColors.accent, headgear: .antenna, face: .dotEyes,
                                 badge: .compass, isShiny: false)
        let darkSprite = PixelGeneSynthesizer.synthesizeSprite(from: darkGene)
        XCTAssertGreaterThan(darkSprite.palette["E"]?.usingColorSpace(.sRGB)?.brightnessComponent ?? 0, 0.7)

        // 彩色图标仍走原有彩色主色提取
        let blueLogo = makeIconRep(bg: NSColor(srgbRed: 0.18, green: 0.52, blue: 0.94, alpha: 1),
                                   fg: NSColor(srgbRed: 0.98, green: 0.98, blue: 0.98, alpha: 1))
        let blueColors = try XCTUnwrap(AppIconColorExtractor.sampleColors(from: blueLogo, category: .browser))
        XCTAssertNotEqual(blueColors.primary, "EAECEF")
        XCTAssertNotEqual(blueColors.primary, "343844")
    }

    func testCustomAppSpritesSatisfyMotionPaletteAndBundleLookup() {
        for entry in CustomAppSprites.all {
            let bid = entry.bundleIDs[0]
            let cat = AppCategory.infer(bundleID: bid)
            let def = AgentDef.fromAppRecord(AppUsageRecord(bundleID: bid, appName: entry.displayName, category: cat))
            XCTAssertNil(def.gene, "Custom sprite \(entry.id) should not attach generic floating badge")

            let sprite = def.sprite
            for variant in [sprite.normal, sprite.chubby, sprite.skinny] {
                for surface in BorderSurface.allCases {
                    for frame in 0..<SpriteMotionArtwork.frameCount(on: surface) {
                        for eyesClosed in [false, true] {
                            let rows = variant.rows(surface: surface, facing: 1, frame: frame, eyesClosed: eyesClosed)
                            XCTAssertEqual(rows.count, variant.height, entry.id)
                            XCTAssertTrue(rows.allSatisfy { $0.count == variant.width }, entry.id)
                            let chars = Set(rows.joined()).subtracting(["."])
                            XCTAssertTrue(chars.allSatisfy { sprite.palette[$0] != nil }, "Unmapped palette char in \(entry.id)")
                        }
                    }
                }
            }
        }

        XCTAssertEqual(AppCategory.infer(bundleID: "com.tencent.webplusdevtools"), .coding)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.tencent.WeWorkMac"), .social)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.Notes"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.stocks"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.iCal"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.reminders"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.weather"), .utility)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.clock"), .utility)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.bytedance.feishu"), .social)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.google.gemini"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.deepseek.desktop"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.google.Chrome"), .browser)
        XCTAssertEqual(AppCategory.infer(bundleID: "md.obsidian"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.Safari"), .browser)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.Terminal"), .coding)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.Music"), .media)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.tencent.QQMusicMac"), .media)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.mail"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.Passwords"), .utility)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.figma.Desktop"), .design)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.iWork.Numbers"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.iWork.Pages"), .productivity)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.calculator"), .utility)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.apple.Maps"), .utility)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.tencent.meeting"), .social)
        XCTAssertEqual(AppCategory.infer(bundleID: "com.tencent.docs"), .productivity)
    }

    func testCompactAppLimbsStayBehindPaintedTorso() throws {
        for rig in [CustomAppSprites.calendarRig, CustomAppSprites.notesRig,
                    CustomAppSprites.remindersRig, CustomAppSprites.photosRig,
                    CustomAppSprites.safariRig, CustomAppSprites.terminalRig,
                    CustomAppSprites.appleMusicRig, CustomAppSprites.qqMusicRig,
                    CustomAppSprites.finderRig, CustomAppSprites.mailRig,
                    CustomAppSprites.passwordsRig, CustomAppSprites.figmaRig,
                    CustomAppSprites.numbersRig, CustomAppSprites.pagesRig,
                    CustomAppSprites.calculatorRig, CustomAppSprites.mapsRig,
                    CustomAppSprites.tencentMeetingRig, CustomAppSprites.tencentDocsRig] {
            XCTAssertEqual(rig.rows(.idle), rig.neutralRows)
            let torso = try XCTUnwrap(rig.parts.last)
            XCTAssertEqual(torso.role, .body)
            for action in [LayeredPetArtwork.Action.climb, .hang, .held] {
                let count = SpriteMotionArtwork.frameCount(on: action == .climb ? .rightWall : .floor)
                for frame in 0..<count {
                    let pose = rig.rows(action, frame: frame)
                    let grid = pose.map(Array.init)
                    // The entire painted torso may move toward the wall as one rigid piece.
                    let offsets = action == .climb ? -5...rig.width / 2 : 0...0
                    let top = try XCTUnwrap(torso.pixels.firstIndex { $0.contains { $0 != "." } })
                    let poseTop = try XCTUnwrap(grid.firstIndex { $0.contains { $0 != "." } })
                    let dy = poseTop - top
                    XCTAssertTrue((action == .climb ? -2...2 : 0...0).contains(dy))
                    XCTAssertTrue(offsets.contains { dx in
                        torso.pixels.enumerated().allSatisfy { y, row in
                            row.indices.allSatisfy { x in
                                if row[x] == "." { return true }
                                guard grid.indices.contains(y + dy), grid[y + dy].indices.contains(x + dx) else {
                                    return false
                                }
                                let actual = grid[y + dy][x + dx]
                                if actual == row[x] { return true }
                                // Only the outer seam under a joined paw may take its fill.
                                return action == .climb && row[x] == "K" && actual != "."
                                    && (!row.indices.contains(x + 1) || row[x + 1] == ".")
                                    && grid[y + dy].indices.contains(x + dx + 1)
                                    && grid[y + dy][x + dx + 1] == actual
                            }
                        }
                    })
                    if action == .climb {
                        XCTAssertTrue(pose.contains { $0.last != "." })
                        XCTAssertTrue(rig.rows(action, frame: frame, mirror: true).contains { $0.first != "." })
                    }
                }
            }
        }
    }

    func testBrandedAppCuesStayInNoArmTorso() {
        let wechatRows = CustomAppSprites.wechatWithoutArmsRows
        XCTAssertTrue(wechatRows.allSatisfy { $0.count == 42 })

        // WeChat's paired bubble colors and green skin survive removal of the arms.
        XCTAssertTrue(wechatRows.prefix(24).joined().contains("W"))
        XCTAssertTrue(wechatRows.prefix(24).joined().contains("H"))
        XCTAssertTrue(wechatRows.dropFirst(24).joined().contains("G"))

        let rig = FeishuArtwork.rig
        for role in [LayeredPetArtwork.Role.hand, .wing, .foot] {
            XCTAssertEqual(Set(rig.parts.filter { $0.role == role }.map { $0.side }), [-1, 1])
        }
        XCTAssertNotEqual(rig.rows(.held), rig.rows(.idle))
        XCTAssertNotEqual(rig.rows(.walk, frame: 1), rig.rows(.walk, frame: 3))
    }
}
