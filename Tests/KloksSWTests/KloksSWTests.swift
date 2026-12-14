import XCTest
import KrnlSW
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
        let telemetry = TelemetryController(initialLevel: .detailed)
        let manager = AuthSessionManager(store: InMemoryKeyValueStore(), telemetry: telemetry)
        XCTAssertTrue(manager.saveSessionChecked(AuthSession(token: "", accountId: "acc-1", expiresAtEpochMs: 1_000)).isErr)
        XCTAssertTrue(manager.saveSessionChecked(AuthSession(token: "tok-123", accountId: "acc-1", expiresAtEpochMs: 1_000)).isOk)
        XCTAssertNotNil(manager.currentSession(nowEpochMs: 500))
        XCTAssertTrue(manager.isAuthenticated(nowEpochMs: 999))
        XCTAssertNil(manager.currentSession(nowEpochMs: 1_000))
        XCTAssertFalse(manager.isAuthenticated(nowEpochMs: 1_500))
        manager.clearSession()

        let events = telemetry.records().map { $0.event }
        XCTAssertTrue(events.contains("kloks.auth.saved"))
        XCTAssertTrue(events.contains("kloks.auth.expired"))
        XCTAssertTrue(events.contains("kloks.auth.cleared"))
    }

    func testUpdateChecker() {
        let telemetry = TelemetryController(initialLevel: .detailed)
        let manifest = AppUpdateManifest(
            latestVersion: "2.0.0",
            minSupportedVersion: "1.5.0",
            downloadUrl: "https://updates.example.com/app.ipa"
        )
        XCTAssertEqual(UpdateChecker.check(currentVersion: "2.0.0", manifest: manifest, telemetry: telemetry), .upToDate)
        XCTAssertEqual(UpdateChecker.check(currentVersion: "2.0.0-rc.1", manifest: manifest), .optionalUpdate(manifest))
        XCTAssertEqual(UpdateChecker.check(currentVersion: "1.6.0", manifest: manifest), .optionalUpdate(manifest))
        XCTAssertEqual(UpdateChecker.check(currentVersion: "1.4.9", manifest: manifest), .mandatoryUpdate(manifest))

        let insecure = AppUpdateManifest(
            latestVersion: "2.0.0",
            minSupportedVersion: "1.5.0",
            downloadUrl: "http://updates.example.com/app.ipa"
        )
        if case .invalidManifest = UpdateChecker.check(currentVersion: "2.0.0", manifest: insecure) {
            // expected
        } else {
            XCTFail("Expected invalidManifest for http:// URL")
        }
        XCTAssertTrue(telemetry.records().contains { $0.event == "kloks.update.checked" })
    }
}
