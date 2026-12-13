import Foundation
import LocalAuthentication
import Observation
import MCPDeskCore

/// 审批中心：把 Core 的「需要确认」变成一个可等待的原生弹窗，
/// 并在可用时叠加 Touch ID / 系统密码验证。
@MainActor
@Observable
public final class ApprovalCenter: ApprovalProvider {

    /// 一次确认的最终结果，供上层决定是否写回策略文件。
    public struct Resolution: Equatable, Sendable {
        public let request: ApprovalRequest
        public let approved: Bool
        public let remember: Bool
    }

    public private(set) var pending: ApprovalRequest?
    public private(set) var lastResolution: Resolution?
    /// 最近一次系统验证的失败原因，仅供界面提示，不参与放行判断。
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

    // MARK: - 用户动作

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

    /// 走系统身份验证。没有可用的 Touch ID / 密码时，退化为弹窗内的显式点击——
    /// 弹窗本身已经是同意动作，不能因为设备没有指纹就永久卡住所有 ask 策略。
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