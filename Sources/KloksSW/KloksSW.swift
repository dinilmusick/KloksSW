import Foundation

public protocol KeyValueStore {
    func get(_ key: String) -> String?
    func put(_ key: String, value: String)
    func remove(_ key: String)
    func clear()
}

public final class InMemoryKeyValueStore: KeyValueStore {
    private var storage: [String: String] = [:]

    public init() {}

    public func get(_ key: String) -> String? { storage[key] }
    public func put(_ key: String, value: String) { storage[key] = value }
    public func remove(_ key: String) { storage.removeValue(forKey: key) }
    public func clear() { storage.removeAll() }
}

public struct SseEvent: Equatable, Sendable {
    public let id: String?
    public let event: String
    public let data: String
    public let retryMs: Int64?

    public init(id: String? = nil, event: String = "message", data: String, retryMs: Int64? = nil) {
        self.id = id
        self.event = event
        self.data = data
        self.retryMs = retryMs
    }
}

public final class SseParser {
    private var currentId: String?
    private var currentEvent: String?
    private var dataLines: [String] = []
    private var currentRetryMs: Int64?

    public init() {}

    public func parse(_ chunk: String, flushTrailing: Bool = false) -> [SseEvent] {
        let normalized = chunk
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var events: [SseEvent] = []

        for line in normalized.components(separatedBy: "\n") {
            if line.isEmpty {
                if let event = dispatch() {
                    events.append(event)
                }
                continue
            }
            if line.hasPrefix(":") {
                continue
            }
            let field: String
            let rawValue: String
            if let colonIndex = line.firstIndex(of: ":") {
                field = String(line[..<colonIndex])
                let afterColon = String(line[line.index(after: colonIndex)...])
                rawValue = afterColon.hasPrefix(" ") ? String(afterColon.dropFirst()) : afterColon
            } else {
                field = line
                rawValue = ""
            }
            switch field {
            case "id": currentId = rawValue
            case "event": currentEvent = rawValue
            case "data": dataLines.append(rawValue)
            case "retry":
                if let retry = Int64(rawValue), retry >= 0 {
                    currentRetryMs = retry
                }
            default: break
            }
        }

        if flushTrailing, let event = dispatch() {
            events.append(event)
        }
        return events
    }

    public func flush() -> SseEvent? { dispatch() }

    private func dispatch() -> SseEvent? {
        guard !dataLines.isEmpty else {
            currentEvent = nil
            currentRetryMs = nil
            return nil
        }
        let eventName: String
        if let e = currentEvent, !e.trimmingCharacters(in: .whitespaces).isEmpty {
            eventName = e
        } else {
            eventName = "message"
        }
        let dispatched = SseEvent(
            id: currentId,
            event: eventName,
            data: dataLines.joined(separator: "\n"),
            retryMs: currentRetryMs
        )
        currentEvent = nil
        dataLines.removeAll()
        currentRetryMs = nil
        return dispatched
    }
}

public struct AuthSession: Equatable, Sendable {
    public let token: String
    public let accountId: String
    public let expiresAtEpochMs: Int64

    public init(token: String, accountId: String, expiresAtEpochMs: Int64) {
        self.token = token
        self.accountId = accountId
        self.expiresAtEpochMs = expiresAtEpochMs
    }

    public func isExpired(nowEpochMs: Int64) -> Bool {
        nowEpochMs >= expiresAtEpochMs
    }
}

public final class AuthSessionManager {
    private let store: KeyValueStore
    private static let keyToken = "kloks.auth.token"
    private static let keyAccountId = "kloks.auth.account_id"
    private static let keyExpiresAt = "kloks.auth.expires_at"

    public init(store: KeyValueStore) {
        self.store = store
    }

    public func saveSession(_ session: AuthSession) {
        store.put(Self.keyToken, value: session.token)
        store.put(Self.keyAccountId, value: session.accountId)
        store.put(Self.keyExpiresAt, value: String(session.expiresAtEpochMs))
    }

    public func currentSession(nowEpochMs: Int64) -> AuthSession? {
        guard let token = store.get(Self.keyToken),
              let accountId = store.get(Self.keyAccountId),
              let expiresStr = store.get(Self.keyExpiresAt),
              let expiresAt = Int64(expiresStr) else {
            return nil
        }
        let session = AuthSession(token: token, accountId: accountId, expiresAtEpochMs: expiresAt)
        return session.isExpired(nowEpochMs: nowEpochMs) ? nil : session
    }

    public func isAuthenticated(nowEpochMs: Int64) -> Bool {
        currentSession(nowEpochMs: nowEpochMs) != nil
    }

    public func clearSession() {
        store.remove(Self.keyToken)
        store.remove(Self.keyAccountId)
        store.remove(Self.keyExpiresAt)
    }
}

public struct AppUpdateManifest: Equatable, Sendable {
    public let latestVersion: String
    public let minSupportedVersion: String
    public let downloadUrl: String
    public let releaseNotes: String

    public init(latestVersion: String, minSupportedVersion: String, downloadUrl: String, releaseNotes: String = "") {
        self.latestVersion = latestVersion
        self.minSupportedVersion = minSupportedVersion
        self.downloadUrl = downloadUrl
        self.releaseNotes = releaseNotes
    }
}

public enum UpdateCheckResult: Equatable, Sendable {
    case upToDate
    case optionalUpdate(AppUpdateManifest)
    case mandatoryUpdate(AppUpdateManifest)
    case invalidManifest(String)
}

public enum UpdateChecker {
    public static func check(currentVersion: String, manifest: AppUpdateManifest) -> UpdateCheckResult {
        guard manifest.downloadUrl.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasPrefix("https://") else {
            return .invalidManifest("downloadUrl must use https://")
        }
        guard let current = parseTriple(currentVersion) else {
            return .invalidManifest("Invalid currentVersion: \(currentVersion)")
        }
        guard let latest = parseTriple(manifest.latestVersion) else {
            return .invalidManifest("Invalid latestVersion: \(manifest.latestVersion)")
        }
        guard let minSupported = parseTriple(manifest.minSupportedVersion) else {
            return .invalidManifest("Invalid minSupportedVersion: \(manifest.minSupportedVersion)")
        }

        if compareTriples(current, minSupported) < 0 {
            return .mandatoryUpdate(manifest)
        }
        if compareTriples(current, latest) < 0 {
            return .optionalUpdate(manifest)
        }
        return .upToDate
    }

    private static func parseTriple(_ raw: String) -> (Int, Int, Int)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let stripped = trimmed.hasPrefix("v") ? String(trimmed.dropFirst()) : trimmed
        let parts = stripped.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let a = Int(parts[0]),
              let b = Int(parts[1]),
              let c = Int(parts[2]) else {
            return nil
        }
        return (a, b, c)
    }

    private static func compareTriples(_ lhs: (Int, Int, Int), _ rhs: (Int, Int, Int)) -> Int {
        if lhs.0 != rhs.0 { return lhs.0 < rhs.0 ? -1 : 1 }
        if lhs.1 != rhs.1 { return lhs.1 < rhs.1 ? -1 : 1 }
        if lhs.2 != rhs.2 { return lhs.2 < rhs.2 ? -1 : 1 }
        return 0
    }
}
