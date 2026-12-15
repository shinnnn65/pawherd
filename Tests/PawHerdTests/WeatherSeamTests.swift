import XCTest
@testable import PawHerd

final class WeatherSeamTests: XCTestCase {
    func testRaisedArmsKeepBellyOutlineContinuous() {
        let pets = Catalog.all.map { ($0.id, $0.sprite) } + CustomAppSprites.all.map { ($0.id, $0.sprite) }
        for (id, sprite) in pets {
            for (size, hunger) in MotionLab.sizes {
                let variant = sprite.variant(hunger)
                let pose = WeatherPose(leftArm: 135, rightArm: 135)
                let rows = variant.weatherRows(pose, false)
                let band = rows.count * 2 / 3 ..< rows.count * 4 / 5
                let limit = Int(sprite.pixelDensity) * 2
                for y in band {
                    let previous = Array(rows[y - 1])
                    let current = Array(rows[y])
                    guard let left = current.firstIndex(where: { $0 != "." }),
                          let right = current.lastIndex(where: { $0 != "." }),
                          let priorLeft = previous.firstIndex(where: { $0 != "." }),
                          let priorRight = previous.lastIndex(where: { $0 != "." }) else { continue }
                    let expansion = min(priorLeft - left, right - priorRight)
                    XCTAssertLessThan(expansion, limit, "\(id) \(size) row \(y) \(rows[y - 1]) -> \(rows[y])")
                }
            }
        }
    }
}
