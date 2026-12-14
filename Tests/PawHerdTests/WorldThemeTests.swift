import XCTest
@testable import PawHerd

final class WorldThemeTests: XCTestCase {
    func testLayoutsRoundTripWithIndependentFurniture() throws {
        for theme in WorldTheme.allCases {
            let data = try JSONEncoder().encode(theme.layout)
            let layout = try JSONDecoder().decode(RoomLayout.self, from: data)
            XCTAssertEqual(layout.theme, theme)
            XCTAssertEqual(Set(layout.items.map(\.id)).count, layout.items.count)
            for item in layout.items {
                let prop = try XCTUnwrap(RoomLayout.definitions[item.asset])
                XCTAssertNotNil(PixelPropLibrary.sprite(named: item.asset), item.asset)
                XCTAssertGreaterThan(prop.footprint.width, 0)
                XCTAssertTrue((0...1).contains(item.u) && (0...1).contains(item.v))
            }
        }
        let gifts = RoomLayout.christmas.items.filter { ["gift", "mintGift"].contains($0.asset) }
        XCTAssertEqual(Set(gifts.map(\.u)).count, 2)
    }

    func testChristmasLayersMatchInBothLightingModes() throws {
        for asset in ["christmasRoom"] + RoomLayout.christmas.items.map(\.asset) {
            let day = try XCTUnwrap(PixelPropLibrary.sprite(named: asset))
            let night = try XCTUnwrap(PixelPropLibrary.sprite(named: asset + "_night"))
            XCTAssertEqual(day.width, night.width)
            XCTAssertEqual(day.height, night.height)
        }
        let layout = RoomLayout.christmas
        let empty = RoomLayout(theme: .christmas, revision: layout.revision, items: [])
        let furnished = RoomScene.compose(width: 760, height: 730, isDark: false, layout: layout)
        let bare = RoomScene.compose(width: 760, height: 730, isDark: false, layout: empty)
        for (x, y) in [(565, 380), (495, 260), (95, 430), (143, 550), (196, 550),
                       (377, 480), (335, 600), (490, 590)] {
            let index = y * 760 + x
            XCTAssertNotEqual(furnished.pixels[index], bare.pixels[index], "\(x), \(y)")
        }
    }

    func testForestAndWinterBackgroundsCoverWideAndTallViews() throws {
        XCTAssertFalse(RoomLayout.classic.items.contains { $0.asset.hasPrefix("bowl_") })
        for theme in WorldTheme.allCases {
            for dark in [false, true] {
                let suffix = dark ? "_night" : ""
                let shell = try XCTUnwrap(PixelPropLibrary.sceneImage(named: theme.shell + suffix))
                XCTAssertEqual(shell.width, RoomScene.width)
                XCTAssertEqual(shell.height, RoomScene.height)
                for size in [CGSize(width: 1300, height: 450), CGSize(width: 780, height: 1100)] {
                    let m = RoomScene.metrics(for: size)
                    let scene = RoomScene.compose(width: m.gridW, height: m.gridH, isDark: dark, layout: theme.layout)
                    let corners = [0, m.gridW - 1, scene.pixels.count - m.gridW, scene.pixels.count - 1]
                    for index in corners {
                        XCTAssertNotEqual(scene.pixels[index], IsoPixelCanvas.pack(hex("28130D")))
                        XCTAssertEqual(scene.pixels[index] >> 24, 255)
                    }
                    XCTAssertEqual(m.cx, Double(m.gridW) / 2, accuracy: 0.5)
                    XCTAssertEqual(m.topY + 25, Double(m.gridH) / 2, accuracy: 0.5)
                }
            }
        }
    }

    func testCabinReachesScreenFloorAndUsesKnownColors() {
        for theme in WorldTheme.allCases {
            for weather in [ResolvedWeather.sunny, .snow, .rain, .wind] {
                let scene = CabinScene(.init(weather: weather, snowProgress: 1, rainProgress: 1, windProgress: 1), theme: theme)
                let grid = scene.artwork()
                let colors = scene.palette(hovered: false, glow: 0)
                XCTAssertEqual(grid.count, CabinScene.rows)
                XCTAssertTrue(grid.allSatisfy { $0.count == CabinScene.columns })
                XCTAssertTrue(grid.joined().allSatisfy { $0 == "." || colors[$0] != nil })
                XCTAssertFalse(grid.last!.contains("."))
            }
        }
        let origin = CabinScene.origin(CGPoint(x: 50, y: 2))
        XCTAssertLessThanOrEqual(origin.y, 0)
        XCTAssertEqual(origin.x + CabinScene.margin, 50, accuracy: 0.001)
    }
}
