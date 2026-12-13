import XCTest
@testable import KloksSW

final class KloksSWTests: XCTestCase {
    func testSseParser() {
        let parser = SseParser()
        let payload = ": keepalive\nid: 42\nevent: worker.update\nretry: 1500\ndata: line1\ndata: line2\n\n"
        let events = parser.parse(payload)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].id, "42")
        XCTAssertEqual(events[0].event, "worker.update")
        XCTAssertEqual(events[0].data, "line1\nline2")
        XCTAssertEqual(events[0].retryMs, 1500)
    }

    func testAuthSessionManager() {
        let manager = AuthSessionManager(store: InMemoryKeyValueStore())
        manager.saveSession(AuthSession(token: "tok-123", accountId: "acc-1", expiresAtEpochMs: 1_000))
        XCTAssertNotNil(manager.currentSession(nowEpochMs: 500))
        XCTAssertTrue(manager.isAuthenticated(nowEpochMs: 999))
        XCTAssertNil(manager.currentSession(nowEpochMs: 1_000))
        XCTAssertFalse(manager.isAuthenticated(nowEpochMs: 1_500))
    }

    func testUpdateChecker() {
        let manifest = AppUpdateManifest(
            latestVersion: "2.0.0",
            minSupportedVersion: "1.5.0",
            downloadUrl: "https://updates.example.com/app.ipa"
        )
        XCTAssertEqual(UpdateChecker.check(currentVersion: "2.0.0", manifest: manifest), .upToDate)
        XCTAssertEqual(UpdateChecker.check(currentVersion: "1.6.0", manifest: manifest), .optionalUpdate(manifest))
        XCTAssertEqual(UpdateChecker.check(currentVersion: "1.4.9", manifest: manifest), .mandatoryUpdate(manifest))
    }
}
