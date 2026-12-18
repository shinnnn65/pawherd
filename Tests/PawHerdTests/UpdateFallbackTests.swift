import Foundation
import XCTest
@testable import PawHerd

final class UpdateFallbackTests: XCTestCase {
    private final class RateLimitedGitHub: URLProtocol {
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func stopLoading() {}

        override func startLoading() {
            let url = request.url!
            let api = url.host == "api.github.com"
            if !api {
                XCTAssertEqual(url.absoluteString, "https://github.com/shinnnn65/pawherd/releases/latest/download/latest.json")
            }
            let response = HTTPURLResponse(url: url, statusCode: api ? 403 : 200, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            if !api {
                let hash = String(repeating: "a", count: 64)
                client?.urlProtocol(self, didLoad: Data(#"{"tag":"v1.2.3","notes":"更新","sha256":"\#(hash)"}"#.utf8))
            }
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    func testRateLimitedAPIUsesVersionedDownload() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [RateLimitedGitHub.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let release = try await AutoUpdater.fetchLatest(session: session)
        XCTAssertEqual(release.body, "更新")
        XCTAssertEqual(release.assets.first?.browser_download_url,
                       "https://github.com/shinnnn65/pawherd/releases/download/v1.2.3/PawHerd-macos.zip")
        XCTAssertEqual(release.assets.first?.digest, "sha256:" + String(repeating: "a", count: 64))
    }

    func testAutomaticCheckSchedule() {
        let now = Date(timeIntervalSince1970: 100000)
        func delay(launch: Bool = false, daily: Bool = true, elapsed: Double? = nil) -> TimeInterval? {
            AutoUpdater.nextCheckDelay(launch: launch, daily: daily,
                                       lastDaily: elapsed.map { now.addingTimeInterval(-$0) }, now: now)
        }
        XCTAssertEqual(AutoUpdater.periodicCheckInterval, 28800)
        XCTAssertNil(delay(daily: false))
        XCTAssertEqual(delay(launch: true, daily: false), 5)
        XCTAssertEqual(delay(), 5)
        XCTAssertEqual(delay(elapsed: 3600), 25200)
        XCTAssertEqual(delay(launch: true, elapsed: 3600), 5)
        XCTAssertEqual(delay(elapsed: 30000), 5)
        XCTAssertEqual(delay(elapsed: -60), 5)
    }

    func testAutoUpdateChecksDefaultToEnabled() {
        let defaults = UserDefaults.standard
        let autoKey = "pawherd.autoCheckUpdates"
        let dailyKey = "pawherd.dailyUpdateChecks"
        let prevAuto = defaults.object(forKey: autoKey)
        let prevDaily = defaults.object(forKey: dailyKey)
        defer {
            if let prevAuto { defaults.set(prevAuto, forKey: autoKey) } else { defaults.removeObject(forKey: autoKey) }
            if let prevDaily { defaults.set(prevDaily, forKey: dailyKey) } else { defaults.removeObject(forKey: dailyKey) }
        }

        defaults.removeObject(forKey: autoKey)
        defaults.removeObject(forKey: dailyKey)
        XCTAssertTrue(AutoUpdater.shared.autoCheckEnabled)
        XCTAssertTrue(AutoUpdater.shared.dailyCheckEnabled)

        AutoUpdater.shared.autoCheckEnabled = false
        AutoUpdater.shared.dailyCheckEnabled = false
        XCTAssertFalse(AutoUpdater.shared.autoCheckEnabled)
        XCTAssertFalse(AutoUpdater.shared.dailyCheckEnabled)
    }

    func testAutomaticCheckOnlyOffersStableReleases() {
        let releases = [
            AutoUpdater.ReleaseInfo(tag_name: "v1.2.3", html_url: "", body: nil, prerelease: false, assets: []),
            AutoUpdater.ReleaseInfo(tag_name: "v1.3.0-beta", html_url: "", body: nil, prerelease: false, assets: []),
            AutoUpdater.ReleaseInfo(tag_name: "v2.0.0", html_url: "", body: nil, prerelease: true, assets: [])
        ]
        XCTAssertEqual(AutoUpdater.newest(releases, stableOnly: true)?.tag_name, "v1.2.3")
        XCTAssertEqual(AutoUpdater.newest(releases)?.tag_name, "v2.0.0")
    }

    func testRejectsInvalidManifest() throws {
        for (tag, digest) in [("v1.0.1", "short"), ("v1.0.1/other", String(repeating: "a", count: 64))] {
            let data = try JSONEncoder().encode(["tag": tag, "sha256": digest, "notes": ""])
            XCTAssertNil(AutoUpdater.manifestRelease(data))
        }
    }
}
