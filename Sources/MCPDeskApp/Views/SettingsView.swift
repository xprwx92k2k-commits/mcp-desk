import SwiftUI
import MCPDeskCore

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Metrics.spacingLoose) {
                VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
                    Text("Policy")
                        .font(Theme.Typography.title)
                        .foregroundStyle(Theme.ColorToken.textPrimary)
                    Text("Default decision for servers without explicit rules")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.ColorToken.textTertiary)
                    Text(model.policy.defaultMode.rawValue)
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.ColorToken.textSecondary)
                }

                VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
                    Text("Files")
                        .font(Theme.Typography.section)
                        .foregroundStyle(Theme.ColorToken.textPrimary)
                    Text("~/.mcp-desk/policy.toml")
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.ColorToken.textSecondary)
                        .textSelection(.enabled)
                    Text("~/.mcp-desk/audit.sqlite")
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.ColorToken.textSecondary)
                        .textSelection(.enabled)
                    Button("Reveal policy file in Finder") {
                        model.revealPolicyFile()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }

                if let error = model.lastError {
                    VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
                        Text("Last error")
                            .font(Theme.Typography.section)
                            .foregroundStyle(Theme.ColorToken.textPrimary)
                        Text(error)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.ColorToken.danger)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Metrics.contentPadding)
        }
    }
}