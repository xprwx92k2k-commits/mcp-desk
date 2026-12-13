import Foundation

/// 一次待确认的工具调用。只带必要信息，不携带参数原值。
public struct ApprovalRequest: Equatable, Sendable {
    public let server: String
    public let tool: String
    /// 参数摘要（键名 + 长度 + 哈希前缀），可安全展示
    public let argumentsDigest: String
    public let argumentCount: Int

    public init(server: String, tool: String, argumentsDigest: String, argumentCount: Int) {
        self.server = server
        self.tool = tool
        self.argumentsDigest = argumentsDigest
        self.argumentCount = argumentCount
    }
}

/// 由 UI 层实现：弹出确认并等待用户决定。
@MainActor
public protocol ApprovalProvider {
    /// 返回 true 表示放行，false 表示拒绝。
    func approve(_ request: ApprovalRequest) async -> Bool
}

public enum ToolGateError: Error, LocalizedError, Equatable {
    case deniedByPolicy(server: String, tool: String)
    case deniedByUser(server: String, tool: String)
    case noApprover(server: String, tool: String)

    public var errorDescription: String? {
        switch self {
        case .deniedByPolicy(let server, let tool):
            return "Blocked by policy: \(server).\(tool)"
        case .deniedByUser(let server, let tool):
            return "Denied: \(server).\(tool)"
        case .noApprover(let server, let tool):
            return "Needs approval but no approval UI is attached: \(server).\(tool)"
        }
    }
}

/// 所有工具调用的唯一入口：先判策略，再（必要时）要用户确认，最后才真正发给 server。
///
/// 之所以放在 @MainActor：确认流程本身是 UI，且避免审计库跨线程共享。
@MainActor
public final class ToolGate {

    private let policy: Policy
    private let audit: AuditStore?
    private let approver: (any ApprovalProvider)?

    public init(policy: Policy, audit: AuditStore?, approver: (any ApprovalProvider)?) {
        self.policy = policy
        self.audit = audit
        self.approver = approver
    }

    public func call(
        session: MCPSession,
        server: String,
        tool: String,
        arguments: [String: Any]
    ) async throws -> MCPSession.ToolResult {
        let digest = ArgumentsDigest.make(from: arguments)
        let argumentsJSON = ArgumentsDigest.encode(arguments)
        let decision = PolicyEngine.decide(policy: policy, server: server, tool: tool)

        switch decision {
        case .deny:
            record(server: server, tool: tool, digest: digest, outcome: .denied, duration: nil)
            throw ToolGateError.deniedByPolicy(server: server, tool: tool)

        case .allow:
            let start = Date()
            do {
                let result = try await session.callTool(name: tool, argumentsJSON: argumentsJSON)
                record(server: server, tool: tool, digest: digest, outcome: .autoAllowed, duration: elapsed(since: start))
                return result
            } catch {
                // 执行失败也要留痕，否则审计里会缺一段。
                record(server: server, tool: tool, digest: digest, outcome: .autoAllowed, duration: elapsed(since: start))
                throw error
            }

        case .ask:
            guard let approver else {
                record(server: server, tool: tool, digest: digest, outcome: .denied, duration: nil)
                throw ToolGateError.noApprover(server: server, tool: tool)
            }

            let approved = await approver.approve(
                ApprovalRequest(
                    server: server,
                    tool: tool,
                    argumentsDigest: digest,
                    argumentCount: arguments.count
                )
            )

            guard approved else {
                record(server: server, tool: tool, digest: digest, outcome: .denied, duration: nil)
                throw ToolGateError.deniedByUser(server: server, tool: tool)
            }

            let start = Date()
            do {
                let result = try await session.callTool(name: tool, argumentsJSON: argumentsJSON)
                record(server: server, tool: tool, digest: digest, outcome: .allowed, duration: elapsed(since: start))
                return result
            } catch {
                record(server: server, tool: tool, digest: digest, outcome: .allowed, duration: elapsed(since: start))
                throw error
            }
        }
    }

    private func elapsed(since start: Date) -> Int {
        Int(Date().timeIntervalSince(start) * 1000)
    }

    /// 审计写入失败不应影响调用本身，但也不能静默丢失——暂时忽略写错误。
    private func record(
        server: String,
        tool: String,
        digest: String,
        outcome: AuditOutcome,
        duration: Int?
    ) {
        try? audit?.insert(
            AuditEvent(
                server: server,
                tool: tool,
                argumentsDigest: digest,
                outcome: outcome,
                durationMs: duration
            )
        )
    }
}