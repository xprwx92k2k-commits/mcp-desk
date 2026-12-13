import SwiftUI
import MCPDeskCore

/// The native approval sheet: it says who is asking and for what, and nothing runs without an explicit approval.
struct ApprovalSheet: View {
    @Bindable var center: ApprovalCenter
    @State private var isAuthenticating = false
    @State private var remember = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            HStack(spacing: Theme.Metrics.spacingTight) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.ColorToken.accent)
                Text("Approve tool call?")
                    .font(Theme.Typography.title)
                    .foregroundStyle(Theme.ColorToken.textPrimary)
            }

            if let request = center.pending {
                VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
                    Text("\(request.server).\(request.tool)")
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.ColorToken.textPrimary)
                        .textSelection(.enabled)

                    if request.argumentCount > 0 {
                        Text(request.argumentsDigest)
                            .font(Theme.Typography.mono)
                            .foregroundStyle(Theme.ColorToken.textTertiary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Theme.Metrics.spacing)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.ColorToken.surface, in: .rect(cornerRadius: Theme.Metrics.cornerRadius))
            }

            Toggle("Remember this decision for this tool", isOn: $remember)
                .toggleStyle(.checkbox)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textSecondary)

            Text(remember
                 ? "Writes the rule into ~/.mcp-desk/policy.toml and keeps your comments."
                 : "This call will run on your machine and be recorded in the local audit log.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            if let error = center.authError {
                Text(error)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.warning)
            }

            HStack {
                Spacer()
                Button("Deny") {
                    center.resolve(false, remember: remember)
                }
                .keyboardShortcut(.cancelAction)

                Button {
                    Task {
                        isAuthenticating = true
                        let approved = await center.confirmWithBiometrics()
                        isAuthenticating = false
                        center.resolve(approved, remember: remember)
                    }
                } label: {
                    if isAuthenticating {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("Allow")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.ColorToken.accent)
                .keyboardShortcut(.defaultAction)
                .disabled(isAuthenticating)
            }
        }
        .padding(Theme.Metrics.contentPadding)
        .frame(width: 460)
        .interactiveDismissDisabled()
    }
}