import Foundation

struct EncounterRules {
    var encounterActiveSecondsThreshold: TimeInterval = 600   // 通用软件累计有效前台 >= 10 分钟
    var encounterShortToolMinSeconds: TimeInterval = 120      // 短开工具累计 >= 2 分钟且激活 >= 5 次
    var encounterShortToolMinActivations: Int = 5
    var encounterCooldownSeconds: TimeInterval = 7200         // 两次偶遇间隔 >= 2 小时
    var skipCooldownSeconds: TimeInterval = 48 * 3600         // 「跳过」本次后单个软件冷却 48 小时
    var maxEncountersPerDay: Int = 1
    var initialDayEncounterLimit: Int = 3
    var initialTwoDayEncounterLimit: Int = 5
    var maxWildQueueCount: Int = 3
    var encounterExpirationSeconds: TimeInterval = 8 * 3600
}

protocol PetContentProvider {
    static var additionalPets: [CustomAppSpriteEntry] { get }
    static var encounterRules: EncounterRules { get }
}

enum BaseContent: PetContentProvider {
    static let additionalPets: [CustomAppSpriteEntry] = []
    static let encounterRules = EncounterRules()
}

#if PAWHERD_OFFICIAL
typealias ActiveContent = OfficialContent
#else
typealias ActiveContent = BaseContent
#endif
