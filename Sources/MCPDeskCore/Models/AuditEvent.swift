import Foundation
import CryptoKit

/// 策略判定结果。
public enum PolicyDecision: String, Codable, Sendable, CaseIterable {
    case allow
    case ask
    case deny
}

/// 审计记录的最终结果。
public enum AuditOutcome: String, Codable, Sendable, CaseIterable {
    /// 策略允许，或用户在弹窗中批准
    case allowed
    /// 策略拒绝，或用户在弹窗中拒绝
    case denied
    /// 命中 allow 规则自动放行，未打扰用户
    case autoAllowed
}

/// 一条审计记录。写入本地 SQLite，不外传。
public struct AuditEvent: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let server: String
    public let tool: String
    /// 参数摘要（脱敏 + 截断），不存原始参数值。
    public let argumentsDigest: String
    public let outcome: AuditOutcome
    public let durationMs: Int?
    /// 调用来源客户端标识，可为空。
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
    /// 参数编码为 JSON。调用方先编码成 Data，跨 actor 传递时才是 Sendable。
    public static func encode(_ arguments: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: arguments, options: [.withoutEscapingSlashes]))
            ?? Data("{}".utf8)
    }

    /// 只保留参数的键名与值的长度/哈希，避免审计日志泄露密钥、文件内容。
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