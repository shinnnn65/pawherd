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

    func testRejectsInvalidManifest() throws {
        for (tag, digest) in [("v1.0.1", "short"), ("v1.0.1/other", String(repeating: "a", count: 64))] {
            let data = try JSONEncoder().encode(["tag": tag, "sha256": digest, "notes": ""])
            XCTAssertNil(AutoUpdater.manifestRelease(data))
        }
    }
}
