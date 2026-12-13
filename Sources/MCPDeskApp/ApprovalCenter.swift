import Foundation
import LocalAuthentication
import Observation
import MCPDeskCore

/// Approval center: turns Core's "needs confirmation" into a native sheet that can be awaited,
/// and layers Touch ID / system password on top when available.
@MainActor
@Observable
public final class ApprovalCenter: ApprovalProvider {

    /// Outcome of one approval, so the caller can decide whether to write the rule back.
    public struct Resolution: Equatable, Sendable {
        public let request: ApprovalRequest
        public let approved: Bool
        public let remember: Bool
    }

    public private(set) var pending: ApprovalRequest?
    public private(set) var lastResolution: Resolution?
    /// Why the last system authentication failed. Displayed in the UI only; it never decides the outcome.
    public private(set) var authError: String?

    private var continuation: CheckedContinuation<Bool, Never>?

    public init() {}

    // MARK: - ApprovalProvider

    public func approve(_ request: ApprovalRequest) async -> Bool {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            self.pending = request
            self.authError = nil
        }
    }

    // MARK: - User actions

    public func resolve(_ approved: Bool, remember: Bool = false) {
        if let request = pending {
            lastResolution = Resolution(request: request, approved: approved, remember: remember)
        }
        let pendingContinuation = continuation
        continuation = nil
        pending = nil
        pendingContinuation?.resume(returning: approved)
    }

    public func clearLastResolution() {
        lastResolution = nil
    }

    /// Runs system authentication. Without a usable Touch ID / password it degrades to an explicit click in the sheet -
    /// The sheet itself already is the act of consent, so a device without a fingerprint must not deadlock every ask policy.
    public func confirmWithBiometrics() async -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = "Deny"
        context.localizedFallbackTitle = "Use Password"

        var evaluationError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &evaluationError) else {
            authError = evaluationError?.localizedDescription
            return true
        }

        let reason = "Approve \(pending?.server ?? "MCP").\(pending?.tool ?? "tool")"
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            authError = error.localizedDescription
            return false
        }
    }
}