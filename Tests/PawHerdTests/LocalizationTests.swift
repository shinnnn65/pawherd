import AppKit
import XCTest
@testable import PawHerd

final class LocalizationTests: XCTestCase {
    private var savedSelection: AppLanguage = .system
    private var savedProvider: (() -> [String]) = { Locale.preferredLanguages }

    override func setUp() {
        super.setUp()
        savedSelection = LocalizationManager.shared.selection
        savedProvider = LocalizationManager.shared.preferredLanguagesProvider
    }

    override func tearDown() {
        LocalizationManager.shared.preferredLanguagesProvider = savedProvider
        LocalizationManager.shared.setSelection(savedSelection, persist: false)
        super.tearDown()
    }

    func testResolveSystemLanguageHandlesSupportedAndFallbackTags() {
        XCTAssertEqual(LocalizationManager.resolveSystemLanguage(preferredLanguages: ["zh-Hans-CN"]), .zhHans)
        XCTAssertEqual(LocalizationManager.resolveSystemLanguage(preferredLanguages: ["zh-Hant-TW"]), .zhHans)
        XCTAssertEqual(LocalizationManager.resolveSystemLanguage(preferredLanguages: ["ja-JP"]), .ja)
        XCTAssertEqual(LocalizationManager.resolveSystemLanguage(preferredLanguages: ["en-US"]), .en)
        XCTAssertEqual(LocalizationManager.resolveSystemLanguage(preferredLanguages: ["fr-FR"]), .en)
        XCTAssertEqual(LocalizationManager.resolveSystemLanguage(preferredLanguages: []), .en)
        XCTAssertEqual(LocalizationManager.resolveSystemLanguage(preferredLanguages: ["fr-FR", "ja-JP"]), .ja)
    }

    func testAllThreeLanguagesReturnDistinctDomainAndUIStrings() {
        let mgr = LocalizationManager.shared

        var pageTitles: Set<String> = []
        var themeTitles: Set<String> = []
        var weatherTitles: Set<String> = []
        var categoryTitles: Set<String> = []
        var archetypeTitles: Set<String> = []
        var diffTitles: Set<String> = []
        var badgeTitles: Set<String> = []
        var notesNames: Set<String> = []
        var durations: Set<String> = []

        for lang in [AppLanguage.zhHans, .en, .ja] {
            mgr.setSelection(lang, persist: false)

            let p = MainWindowController.Page.pets.title
            let t = WorldTheme.classic.title
            let w = AppWeather.rain.title
            let c = AppCategory.coding.displayName
            let a = PetArchetype.geek.displayName
            let d = HideAndSeekDifficulty.standard.label
            let b = HideAndSeekBadge.eagleEye.title
            let n = L10n.appDisplayName(id: "app:com.apple.Notes", fallback: "Notes")
            let dur = fmtDuration(120)

            for s in [p, t, w, c, a, d, b, n, dur] {
                XCTAssertFalse(s.isEmpty)
            }

            pageTitles.insert(p)
            themeTitles.insert(t)
            weatherTitles.insert(w)
            categoryTitles.insert(c)
            archetypeTitles.insert(a)
            diffTitles.insert(d)
            badgeTitles.insert(b)
            notesNames.insert(n)
            durations.insert(dur)
        }

        XCTAssertEqual(pageTitles.count, 3)
        XCTAssertEqual(themeTitles.count, 3)
        XCTAssertEqual(weatherTitles.count, 3)
        XCTAssertEqual(categoryTitles.count, 3)
        XCTAssertEqual(archetypeTitles.count, 3)
        XCTAssertEqual(diffTitles.count, 3)
        XCTAssertEqual(badgeTitles.count, 3)
        XCTAssertEqual(notesNames.count, 3)
        XCTAssertEqual(durations.count, 2) // 2分 (zh/ja) vs 2m (en)
    }

    func testLiveLanguageReloadUpdatesControllersWithoutCrash() throws {
        _ = NSApplication.shared
        let mgr = LocalizationManager.shared
        mgr.setSelection(.zhHans, persist: false)

        let world = PetWorld { [] }
        world.pets = [Pet(def: Catalog.all[0])]
        let store = PetRosterStore(storageURL: nil)
        let controller = MainWindowController(world: world, rosterStore: store, useMetal: false) { done in done() }
        XCTAssertNotNil(controller.renderSnapshot(page: .settings))

        func findTabButton(title: String, in view: NSView) -> PixelTabButton? {
            if let btn = view as? PixelTabButton, btn.title == title { return btn }
            for sub in view.subviews {
                if let found = findTabButton(title: title, in: sub) { return found }
            }
            return nil
        }

        let contentView = try XCTUnwrap(controller.window?.contentView)
        XCTAssertNotNil(findTabButton(title: "设置", in: contentView))

        mgr.setSelection(.en, persist: false)
        controller.reloadLanguage()
        XCTAssertNotNil(findTabButton(title: "Settings", in: contentView))
        XCTAssertNotNil(controller.renderSnapshot(page: .games))

        mgr.setSelection(.ja, persist: false)
        controller.reloadLanguage()
        XCTAssertNotNil(findTabButton(title: "設定", in: contentView))
        XCTAssertNotNil(controller.renderSnapshot(page: .dex))
    }
}
