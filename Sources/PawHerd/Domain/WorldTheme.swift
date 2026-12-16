import Foundation

enum WorldTheme: String, CaseIterable, Codable {
    case classic, christmas

    var shell: String { self == .classic ? "forestRoom" : "christmasRoom" }
    var landscape: String { self == .classic ? "forest" : "snowForest" }
    var title: String {
        self == .classic
            ? L10n.tr("森林木屋", en: "Forest Cabin", ja: "森のログハウス")
            : L10n.tr("冬日圣诞", en: "Winter Holiday", ja: "冬のクリスマス")
    }
    var layout: RoomLayout { self == .classic ? .classic : .christmas }
}

struct FurnitureDefinition {
    enum Surface { case floor, wall }
    enum Layer: Int { case ground, hanging, standing }
    let asset: String
    let footprint: CGSize
    let walkable: Bool
    let layer: Layer
    var surface: Surface {
        return layer == .hanging ? .wall : .floor
    }
    let shadowRows: Int
    let dx: Int
    let dy: Int
    let litRows: Int

    init(_ asset: String, _ width: Int, _ depth: Int, layer: Layer = .standing,
         walkable: Bool = false, shadow: Int = 0, dx: Int = 2, dy: Int = 1, lit: Int = 0) {
        self.asset = asset
        footprint = CGSize(width: width, height: depth)
        self.layer = layer
        self.walkable = walkable || layer != .standing
        shadowRows = shadow
        self.dx = dx
        self.dy = dy
        litRows = lit
    }
}

// Coordinates are normalized along the floor axes. Height is in room pixels.
struct PlacedFurniture: Codable, Identifiable {
    let id: String
    let asset: String
    let u: Double
    let v: Double
    let elevation: Double
    let quarterTurns: Int

    init(_ asset: String, _ u: Double, _ v: Double, z: Double = 0, id: String? = nil, quarterTurns: Int = 0) {
        self.id = id ?? asset
        self.asset = asset
        self.u = u
        self.v = v
        elevation = z
        self.quarterTurns = quarterTurns
    }
}

struct RoomLayout: Codable {
    let theme: WorldTheme
    let revision: Int
    let items: [PlacedFurniture]

    static let definitions = Dictionary(uniqueKeysWithValues: ([
        FurnitureDefinition("bookshelf", 2, 4, shadow: 18, dx: 3),
        FurnitureDefinition("plant", 3, 3, shadow: 14, dx: 3),
        FurnitureDefinition("fish_toy", 1, 1, walkable: true, shadow: 10, dx: 1),
        FurnitureDefinition("floor_lamp", 1, 1, shadow: 8, lit: 18),
        FurnitureDefinition("leafRug", 10, 10, layer: .ground),
        FurnitureDefinition("monstera", 3, 3),
        FurnitureDefinition("sageSeat", 2, 2, walkable: true),
        FurnitureDefinition("slateSeat", 2, 2, walkable: true),
        FurnitureDefinition("goldFish", 1, 1, walkable: true),
        FurnitureDefinition("fir", 3, 3),
        FurnitureDefinition("winterShelf", 4, 2),
        FurnitureDefinition("winterLamp", 1, 1),
        FurnitureDefinition("gift", 1, 1),
        FurnitureDefinition("mintGift", 1, 1),
        FurnitureDefinition("snowRug", 9, 9, layer: .ground)
    ] + ["purple", "green", "blue", "red", "holly", "berry"].map {
        FurnitureDefinition("cushion_" + $0, 2, 2, walkable: true, shadow: 16, dy: 2)
    }).map { ($0.asset, $0) })

    // Compact procedural room used when the artwork bundle is unavailable.
    static let compact = RoomLayout(theme: .classic, revision: 1, items: [
        .init("bookshelf", 0.09, 0.23), .init("plant", 0.14, 0.87),
        .init("cushion_green", 0.76, 0.42), .init("cushion_blue", 0.82, 0.60),
        .init("fish_toy", 0.42, 0.14), .init("floor_lamp", 0.88, 0.25)
    ])
    static let classic = RoomLayout(theme: .classic, revision: 2, items: [
        .init("leafRug", 0.7472, 0.7583),
        .init("winterLamp", 0.3917, 0.0694),
        .init("winterShelf", 0.5958, 0.0819),
        .init("monstera", 0.125, 0.9417),
        .init("sageSeat", 0.7333, 0.9889),
        .init("slateSeat", 0.9847, 0.7208),
        .init("goldFish", 0.9056, 0.3111)
    ])
    static let christmas = RoomLayout(theme: .christmas, revision: 2, items: [
        .init("snowRug", 0.6514, 0.6653),
        .init("winterLamp", 0.3917, 0.0694),
        .init("winterShelf", 0.5958, 0.0819),
        .init("fir", 0.2139, 0.9972),
        .init("gift", 0.3472, 0.9806),
        .init("mintGift", 0.4208, 0.9236),
        .init("cushion_holly", 0.7958, 0.9153),
        .init("cushion_berry", 0.9611, 0.6611)
    ])
}
