import Foundation

/// One tool call waiting for approval. Carries only what is needed, never raw argument values.
public struct ApprovalRequest: Equatable, Sendable {
    public let server: String
    public let tool: String
    /// Argument digest (key names + value length + hash prefix), safe to display
    public let argumentsDigest: String
    public let argumentCount: Int

    public init(server: String, tool: String, argumentsDigest: String, argumentCount: Int) {
        self.server = server
        self.tool = tool
        self.argumentsDigest = argumentsDigest
        self.argumentCount = argumentCount
    }
}

/// Implemented by the UI layer: present a confirmation and wait for the user.
@MainActor
public protocol ApprovalProvider {
    /// Returns true to allow, false to deny.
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

/// The only entry point for tool calls: decide the policy first, ask the user if needed, and only then send it to the server.
///
/// @MainActor because the approval flow is UI, and because it keeps the audit store off other threads.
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
                // failures have to be recorded too, or the audit trail would have a hole in it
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

    /// A failed audit write must not affect the call itself, but it must not vanish silently either; the write error is ignored for now.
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