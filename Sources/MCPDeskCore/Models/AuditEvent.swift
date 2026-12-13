import Foundation
import CryptoKit

/// Outcome of a policy decision.
public enum PolicyDecision: String, Codable, Sendable, CaseIterable {
    case allow
    case ask
    case deny
}

/// Final outcome recorded for an audit event.
public enum AuditOutcome: String, Codable, Sendable, CaseIterable {
    /// Allowed by policy, or approved by the user in the sheet
    case allowed
    /// Denied by policy, or by the user in the sheet
    case denied
    /// Matched an allow rule and ran without bothering the user
    case autoAllowed
}

/// One audit event. Written to local SQLite and never sent anywhere.
public struct AuditEvent: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let server: String
    public let tool: String
    /// Argument digest (scrubbed and truncated); raw argument values are never stored.
    public let argumentsDigest: String
    public let outcome: AuditOutcome
    public let durationMs: Int?
    /// Optional identifier of the calling client.
    public let caller: String?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        server: String,
        tool: String,
        argumentsDigest: String,
        outcome: AuditOutcome,
        durationMs: Int? = nil,
        caller: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.server = server
        self.tool = tool
        self.argumentsDigest = argumentsDigest
        self.outcome = outcome
        self.durationMs = durationMs
        self.caller = caller
    }
}

public enum ArgumentsDigest {
    /// Arguments encoded as JSON. The caller encodes to Data first, which is what makes it Sendable across actors.
    public static func encode(_ arguments: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: arguments, options: [.withoutEscapingSlashes]))
            ?? Data("{}".utf8)
    }

    /// Keeps only argument key names plus each value's length/hash, so the audit log cannot leak secrets or file contents.
    public static func make(from arguments: [String: Any]) -> String {
        guard !arguments.isEmpty else { return "—" }
        let keys = arguments.keys.sorted()
        let parts = keys.map { key -> String in
            let value = String(describing: arguments[key] ?? "")
            let hash = sha256Prefix(value)
            return "\(key):\(value.count)c/\(hash)"
        }
        return parts.joined(separator: " ")
    }

    private static func sha256Prefix(_ value: String) -> String {
        let digest = SHA256.hash(data: Data(value.utf8))
        return digest.compactMap { String(format: "%02x", $0) }.joined().prefix(8).description
    }
}