import AppKit
import XCTest
@testable import PawHerd

final class LaserToyTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 960, height: 600)

    private func makeWorld(windows: @escaping () -> PetWorld.WindowFrames = { [] }) -> PetWorld {
        let world = PetWorld { windows() }
        world.updateScreens([screen])
        world.nestPos = CGPoint(x: screen.maxX - world.nestW - 32, y: 2)
        return world
    }

    private func makePet(_ id: String, x: CGFloat, hungerDaysAgo: Double = 0) -> Pet {
        let def = Catalog.all.first { $0.id == id } ?? Catalog.all[0]
        let pet = Pet(def: def)
        pet.stats = AgentStats(
            sessions: hungerDaysAgo > 5 ? 0 : 10,
            tokens: hungerDaysAgo < 1 ? 100_000 : 0,
            lastActive: Date().addingTimeInterval(-hungerDaysAgo * 86400)
        )
        pet.level = 5
        pet.state = .idle
        pet.stateTimer = 10
        pet.x = x
        pet.y = 0
        pet.facing = 1
        return pet
    }

    func testLaserBeamProjectsToNearestReachableScreenAndWindowEdgeWithHysteresis() {
        let winRect = CGRect(x: 320, y: 180, width: 220, height: 140)
        let world = makeWorld { [(1, winRect)] }
        world.acceptWindowFrames([(1, winRect)])
        world.startLaserPointer()

        // Near bottom floor -> snaps to floor
        world.updateHover(globalMouse: CGPoint(x: 200, y: 40))
        world.updateLaserBeam(dt: 0.05)
        XCTAssertEqual(world.laserDotSurface, .floor)
        XCTAssertNil(world.laserDotWindowID)
        XCTAssertEqual(world.laserDotPos.y, 0, accuracy: 0.5)

        // Near window top -> snaps to window floor
        world.updateHover(globalMouse: CGPoint(x: 420, y: winRect.maxY + 20))
        world.updateLaserBeam(dt: 0.05)
        XCTAssertEqual(world.laserDotWindowID, 1)
        XCTAssertEqual(world.laserDotSurface, .floor)
        XCTAssertEqual(world.laserDotPos.y, winRect.maxY, accuracy: 0.5)

        // Move slightly closer to window left wall than top by <28pt: hysteresis keeps window top!
        world.updateHover(globalMouse: CGPoint(x: winRect.minX - 6, y: winRect.maxY - 12))
        world.updateLaserBeam(dt: 0.05)
        XCTAssertEqual(world.laserDotWindowID, 1)
        XCTAssertEqual(world.laserDotSurface, .floor)
    }

    func testLaserSprintSkidWallBonkAndPileupCollision() {
        let world = makeWorld()
        let lead = makePet("claude", x: 300, hungerDaysAgo: 0)
        let tail = makePet("codex", x: 180, hungerDaysAgo: 10)
        world.pets = [lead, tail]
        world.startLaserPointer()
        for p in world.pets {
            p.laser.sessionID = world.laserSessionID
            p.laser.interested = true
        }
        lead.laser.speedScale = 1.0
        tail.laser.speedScale = 1.35

        // Chase dot on the right
        world.updateHover(globalMouse: CGPoint(x: 780, y: 30))
        for _ in 0..<25 { world.tick(1.0 / 30) }
        XCTAssertTrue(lead.laser.isChasing || tail.laser.isChasing)
        XCTAssertNotEqual(lead.laser.cadencePhase, tail.laser.cadencePhase)
        XCTAssertEqual(PetRenderSnapshot(pet: lead, world: world, scale: 2).spriteKey.weather, WeatherFrame.laser(lead.laser))

        // Sudden reversal triggers skid on fast-moving pet
        world.updateHover(globalMouse: CGPoint(x: 80, y: 30))
        world.tick(1.0 / 30)
        XCTAssertTrue(lead.laser.skidTimer > 0 || tail.laser.skidTimer > 0)

        // Direct rear-end collision triggers pileup & WorldEvent
        let front = makePet("claude", x: 460, hungerDaysAgo: 0)
        let rusher = makePet("antigravity", x: 425, hungerDaysAgo: 10)
        world.pets = [front, rusher]
        front.laser.sessionID = world.laserSessionID
        front.laser.interested = true
        front.laser.skidTimer = 0.25
        rusher.laser.sessionID = world.laserSessionID
        rusher.laser.interested = true
        rusher.facing = 1
        rusher.laser.chaseSpeed = 210
        world.updateHover(globalMouse: CGPoint(x: 470, y: 20))
        world.tick(1.0 / 30)

        XCTAssertTrue(front.laser.pileupTimer > 0)
        XCTAssertTrue(rusher.laser.pileupTimer > 0)
        XCTAssertTrue(front.laser.pileupCooldown > 1.5)
        XCTAssertTrue(world.recentEvents.contains {
            if case .laserPileup = $0 { return true }
            return false
        })

        // Fast sprint into right wall triggers wall bonk event
        let bonker = makePet("cursor", x: screen.maxX - 38)
        world.pets = [bonker]
        bonker.laser.sessionID = world.laserSessionID
        bonker.laser.interested = true
        bonker.laser.speedScale = 1.2
        bonker.facing = 1
        world.updateHover(globalMouse: CGPoint(x: screen.maxX - 6, y: 20))
        for _ in 0..<8 { world.tick(1.0 / 30) }
        XCTAssertTrue(bonker.laser.pileupTimer > 0 || bonker.laser.bonkCooldown > 0)
        XCTAssertTrue(world.recentEvents.contains {
            if case .petWallBonk = $0 { return true }
            return false
        })
    }

    func testNestRadialToyBoxSubmenuAndPersistentExitButton() throws {
        let world = makeWorld()
        world.handleRightMouseDown(globalPt: CGPoint(x: world.nestPos.x + 12, y: world.nestPos.y + 12))
        for _ in 0..<10 { world.tick(1.0 / 30) }
        XCTAssertTrue(world.radialMenuNest)

        let rootButtons = world.nestRadialButtons()
        XCTAssertEqual(rootButtons.count, 4)
        XCTAssertEqual(rootButtons.first?.action, .toyBox)
        for i in 0..<rootButtons.count {
            for j in (i + 1)..<rootButtons.count {
                XCTAssertFalse(rootButtons[i].rect.intersects(rootButtons[j].rect),
                               "Buttons \(rootButtons[i].title) and \(rootButtons[j].title) overlapped")
            }
        }

        let toyBoxBtn = try XCTUnwrap(rootButtons.first)
        XCTAssertTrue(rootButtons.allSatisfy { $0.center.x >= toyBoxBtn.center.x - 1 })

        // Click Toy Box -> stays open and switches entire menu to toyBox submenu
        world.handleMouseDown(globalPt: toyBoxBtn.center)
        world.handleMouseUp(globalPt: toyBoxBtn.center)
        XCTAssertTrue(world.radialMenuNest)
        XCTAssertEqual(world.nestRadialSubmenu, .toyBox)

        let toyButtons = world.nestRadialButtons()
        XCTAssertEqual(toyButtons.map(\.action), [.radialBack, .laserPointer, .hideAndSeek, .petPinball, .slingshotDefense])

        for _ in 0..<8 { world.tick(1.0 / 30) }
        let laserBtn = try XCTUnwrap(world.nestRadialButtons().first { $0.action == .laserPointer })
        world.handleMouseDown(globalPt: laserBtn.center)
        world.handleMouseUp(globalPt: laserBtn.center)

        XCTAssertFalse(world.radialMenuNest)
        XCTAssertTrue(world.isLaserActive)

        // Persistent exit button appears and works in one click
        let exitBtn = try XCTUnwrap(world.activeToyExitButton())
        XCTAssertEqual(exitBtn.action, .exitToy)
        world.updateHover(globalMouse: exitBtn.center)
        XCTAssertTrue(world.shouldCaptureMouse)
        XCTAssertEqual(world.desiredDesktopCursor, .pointingHand)

        world.handleMouseDown(globalPt: exitBtn.center)
        world.handleMouseUp(globalPt: exitBtn.center)
        XCTAssertFalse(world.isLaserActive)
        XCTAssertNil(world.activeToyExitButton())
    }

    func testLaserRenderersProduceOutputWithoutCrash() {
        let world = makeWorld()
        world.pets = [makePet("claude", x: 180)]
        world.startLaserPointer()
        world.updateHover(globalMouse: CGPoint(x: 420, y: 60))
        world.tick(1.0 / 30)

        let overlay = SpriteLayerOverlayView(frame: screen, world: world, screenOrigin: .zero)
        overlay.renderFrame()
        XCTAssertGreaterThan(overlay.activeLayerCount, 0)

        let cgView = ScreenOverlayView(frame: screen, world: world, screenOrigin: .zero)
        let rep = cgView.bitmapImageRepForCachingDisplay(in: cgView.bounds)!
        cgView.cacheDisplay(in: cgView.bounds, to: rep)

        var batcher = DesktopSceneBatcher()
        let sig = batcher.buildFrame(world: world, screenOrigin: .zero, viewportSize: screen.size,
                                     backingScale: 2, atlas: .headlessMock())
        XCTAssertNotEqual(sig, 0)
        XCTAssertGreaterThan(batcher.spriteBatch.instances.count, 0)
        XCTAssertGreaterThan(batcher.uiBatch.instances.count, 0)
    }

    func testMenuBarPanelToyBoxTriggersLaserAction() {
        var received: MenuBarPetAction?
        let vc = MenuBarPetPanelViewController(hasResetAutoAction: false, isLaserActive: false, initialPage: .toyBox) {
            received = $0
        }
        vc.loadView()
        let buttons = vc.view.subviews.flatMap { $0.subviews }.compactMap { $0 as? PixelActionButton }
        let laserButton = buttons.first { $0.title == L10n.radialLaserPointer }
        XCTAssertNotNil(laserButton)
        _ = laserButton?.target?.perform(laserButton?.action, with: laserButton)
        XCTAssertEqual(received, .toggleLaserPointer)
    }

    func testLaserPetsBoardWindowWallAndTraverseToWindowTop() {
        let winRect = CGRect(x: 360, y: 0, width: 240, height: 260)
        let world = makeWorld { [(1, winRect)] }
        world.acceptWindowFrames([(1, winRect)])
        let climber = makePet("claude", x: 260, hungerDaysAgo: 0)
        world.pets = [climber]
        world.startLaserPointer()
        climber.laser.sessionID = world.laserSessionID
        climber.laser.interested = true
        climber.laser.route = .directClimb
        climber.laser.enthusiasm = 1.0
        climber.laser.speedScale = 1.1

        // Dot sits high on the window's left edge (`rightWall` of outside outline)
        world.updateHover(globalMouse: CGPoint(x: winRect.minX + 6, y: 180))
        for _ in 0..<70 { world.tick(1.0 / 30) }

        XCTAssertEqual(climber.windowGrip?.id, 1)
        XCTAssertEqual(climber.surface, .rightWall)
        XCTAssertGreaterThan(climber.y, 40)

        // Move dot onto the window's top edge: climber keeps climbing up and turns onto window top
        world.updateHover(globalMouse: CGPoint(x: winRect.minX + 80, y: winRect.maxY + 8))
        for _ in 0..<90 { world.tick(1.0 / 30) }

        XCTAssertEqual(climber.windowGrip?.id, 1)
        XCTAssertEqual(climber.surface, .floor)
        XCTAssertEqual(climber.y, winRect.maxY, accuracy: 2.0)
    }

    func testLaserEnthusiasmDecaysLeavingPersistentSlowChaserAndQuips() {
        let world = makeWorld()
        let quitter = makePet("claude", x: 160, hungerDaysAgo: 0)
        let persistent = makePet("codex", x: 240, hungerDaysAgo: 0)
        world.pets = [quitter, persistent]
        world.startLaserPointer()

        quitter.laser.sessionID = world.laserSessionID
        quitter.laser.interested = true
        quitter.laser.isPersistentChaser = false
        quitter.laser.enthusiasm = 0.60
        quitter.laser.enthusiasmDecayRate = 0.04
        quitter.laser.speedScale = 1.0

        persistent.laser.sessionID = world.laserSessionID
        persistent.laser.interested = true
        persistent.laser.isPersistentChaser = true
        persistent.laser.enthusiasm = 0.65
        persistent.laser.enthusiasmDecayRate = 0.03
        persistent.laser.speedScale = 1.0

        world.updateHover(globalMouse: CGPoint(x: 760, y: 20))
        for _ in 0..<360 { // 12 seconds
            world.tick(1.0 / 30)
        }

        XCTAssertFalse(quitter.laser.interested)
        XCTAssertTrue(quitter.laser.gaveUp)
        XCTAssertTrue(persistent.laser.interested)
        XCTAssertGreaterThanOrEqual(persistent.laser.enthusiasm, persistent.laser.persistentFloor - 0.001)
        XCTAssertFalse(persistent.laser.isSprinting)
        XCTAssertTrue(quitter.laser.tiredQuipDone)
    }

    func testLaserSweepReignitesLowEnthusiasmAndGaveUpPetsWithoutStationarySpam() {
        let world = makeWorld()
        let sleepy = makePet("claude", x: 380, hungerDaysAgo: 0)
        world.pets = [sleepy]
        world.updateHover(globalMouse: CGPoint(x: sleepy.cx, y: 12))
        world.startLaserPointer()

        // Mark gave-up while the dot sits stationary right above the pet
        sleepy.laser.sessionID = world.laserSessionID
        sleepy.laser.interested = false
        sleepy.laser.gaveUp = true
        sleepy.laser.enthusiasm = 0.22
        sleepy.laser.interestRerollTimer = 15.0
        sleepy.laser.reigniteCooldown = 0
        for _ in 0..<6 {
            world.tick(1.0 / 30)
        }
        XCTAssertFalse(sleepy.laser.interested, "Stationary laser dot should not spam-reignite a gave-up pet")

        // Sweep the cursor past the pet so dotSpeed rises near the pet
        world.updateHover(globalMouse: CGPoint(x: sleepy.cx - 50, y: 12))
        world.tick(1.0 / 30)
        world.updateHover(globalMouse: CGPoint(x: sleepy.cx + 10, y: 12))
        world.tick(1.0 / 30)

        XCTAssertTrue(sleepy.laser.interested)
        XCTAssertFalse(sleepy.laser.gaveUp)
        XCTAssertGreaterThan(sleepy.laser.enthusiasm, 0.55)
        XCTAssertGreaterThan(sleepy.laser.reigniteCooldown, 0)
        XCTAssertTrue(sleepy.particles.contains { $0.kind == .exclamation })
    }

    func testLaserCatchTriggersExcitementExpressionParticlesAndEvent() {
        let world = makeWorld()
        let chaser = makePet("codex", x: 420, hungerDaysAgo: 0)
        world.pets = [chaser]
        world.startLaserPointer()

        chaser.laser.sessionID = world.laserSessionID
        chaser.laser.interested = true
        chaser.laser.enthusiasm = 0.90
        chaser.laser.speedScale = 1.0
        chaser.laser.catchExciteCooldown = 0

        // Position dot right at the pet center on the same floor surface
        world.updateHover(globalMouse: CGPoint(x: chaser.cx, y: 4))
        for _ in 0..<2 {
            world.tick(1.0 / 30)
        }

        XCTAssertGreaterThan(chaser.laser.catchExciteTimer, 0)
        XCTAssertGreaterThan(chaser.laser.catchExciteCooldown, 0)
        XCTAssertTrue(chaser.particles.contains { $0.kind == .star })
        XCTAssertTrue(chaser.particles.contains { $0.kind == .heart })
        XCTAssertGreaterThan(chaser.petSquish, 0)
        XCTAssertTrue(world.recentEvents.contains(.laserCaught(petID: chaser.def.id)))

        // Verify catch expression phases (.happy -> optional .surprised near tail)
        chaser.laser.catchSurprisePhase = true
        chaser.laser.catchExciteTimer = 0.60
        XCTAssertEqual(chaser.expression(at: world.t, heldFor: nil, weatherFrame: nil), .happy)
        chaser.laser.catchExciteTimer = 0.18
        XCTAssertEqual(chaser.expression(at: world.t, heldFor: nil, weatherFrame: nil), .surprised)
    }
}
