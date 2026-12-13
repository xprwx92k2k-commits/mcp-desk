import SwiftUI
import MCPDeskCore

/// Tool browser: shows the `tools/list` result and renders each parameter schema as a readable table.
struct ToolBrowserView: View {
    @Bindable var model: AppModel
    let server: McpServer

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            header
            content
        }
    }

    private var header: some View {
        HStack(spacing: Theme.Metrics.spacingTight) {
            Text("Tools")
                .font(Theme.Typography.section)
                .foregroundStyle(Theme.ColorToken.textPrimary)

            switch model.connection {
            case .connected(let count):
                Text("\(count)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.textSecondary)
            case .connecting:
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.7)
            default:
                EmptyView()
            }

            Spacer()

            if !model.sessionDetail.isEmpty {
                Text(model.sessionDetail)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.textTertiary)
            }

            if case .connected = model.connection {
                Button("Disconnect") {
                    Task { await model.disconnect(server: server) }
                }
                .buttonStyle(.borderless)
                .font(Theme.Typography.caption)
            } else {
                Button("Load tools") {
                    Task { await model.loadTools(for: server) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(model.connection == .connecting)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.connection {
        case .idle:
            Text("Starts the server process and reads its tool list. Nothing is executed.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textTertiary)

        case .connecting:
            Text("Handshaking…")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textSecondary)

        case .connected:
            if model.tools.isEmpty {
                Text("This server exposes no tools.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.textTertiary)
            } else {
                VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
                    ForEach(model.tools) { tool in
                        ToolCard(
                            tool: tool,
                            decision: model.decision(server: tool.server, tool: tool.name)
                        ) {
                            Task { await model.run(tool) }
                        }
                    }

                    if let notice = model.policyNotice {
                        Text(notice)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.ColorToken.accent)
                            .textSelection(.enabled)
                    }

                    if let lastRun = model.lastRunText {
                        Text(lastRun)
                            .font(Theme.Typography.mono)
                            .foregroundStyle(Theme.ColorToken.textSecondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                    }
                }
            }

        case .failed(let message):
            HStack(alignment: .top, spacing: Theme.Metrics.spacingTight) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.ColorToken.danger)
                Text(message)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.danger)
                    .textSelection(.enabled)
            }
        }
    }
}

private struct ToolCard: View {
    let tool: McpTool
    let decision: PolicyDecision
    let onRun: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
            HStack(spacing: Theme.Metrics.spacingTight) {
                Text(tool.name)
                    .font(Theme.Typography.mono)
                    .foregroundStyle(Theme.ColorToken.textPrimary)
                DecisionBadge(decision: decision)
                Spacer()
                Button("Run", action: onRun)
                    .buttonStyle(.borderless)
                    .font(Theme.Typography.caption)
                    .help("Run with empty arguments — the gate decides whether you get a prompt")
            }

            if !tool.summary.isEmpty {
                Text(tool.summary)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !tool.parameters.isEmpty {
                VStack(spacing: 2) {
                    parameterHeader
                    ForEach(tool.parameters) { parameter in
                        parameterRow(parameter)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(Theme.Metrics.spacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ColorToken.surface, in: .rect(cornerRadius: Theme.Metrics.cornerRadius))
    }

    private var parameterHeader: some View {
        HStack(spacing: Theme.Metrics.spacingTight) {
            Text("PARAMETER")
                .frame(width: 118, alignment: .leading)
            Text("TYPE")
                .frame(width: 62, alignment: .leading)
            Text("REQUIRED")
                .frame(width: 56, alignment: .leading)
            Text("DESCRIPTION")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(Theme.Typography.caption)
        .foregroundStyle(Theme.ColorToken.textTertiary)
    }

    private func parameterRow(_ parameter: ToolParameter) -> some View {
        HStack(spacing: Theme.Metrics.spacingTight) {
            Text(parameter.name)
                .font(Theme.Typography.mono)
                .foregroundStyle(Theme.ColorToken.textPrimary)
                .frame(width: 118, alignment: .leading)
                .lineLimit(1)
            Text(parameter.type)
                .font(Theme.Typography.mono)
                .foregroundStyle(Theme.ColorToken.textSecondary)
                .frame(width: 62, alignment: .leading)
                .lineLimit(1)
            Text(parameter.required ? "yes" : "—")
                .font(Theme.Typography.caption)
                .foregroundStyle(parameter.required ? Theme.ColorToken.textSecondary : Theme.ColorToken.textTertiary)
                .frame(width: 56, alignment: .leading)
            Text(parameter.description)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct DecisionBadge: View {
    let decision: PolicyDecision

    var body: some View {
        Text(decision.rawValue)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(color.opacity(0.12), in: .capsule)
    }

    private var color: Color {
        switch decision {
        case .allow: return Theme.ColorToken.success
        case .ask: return Theme.ColorToken.warning
        case .deny: return Theme.ColorToken.danger
        }
    }
}