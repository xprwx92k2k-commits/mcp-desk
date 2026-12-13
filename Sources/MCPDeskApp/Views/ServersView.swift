import SwiftUI
import MCPDeskCore

struct ServersView: View {
    @Bindable var model: AppModel
    @State private var showAddSheet = false

    var body: some View {
        Group {
            if model.servers.isEmpty {
                emptyState
            } else {
                HSplitView {
                    serverList
                        .frame(minWidth: 240, idealWidth: 260, maxWidth: 320)
                    serverDetail
                        .frame(minWidth: 380)
                }
            }
        }
        .padding(Theme.Metrics.contentPadding)
        .sheet(isPresented: $showAddSheet) {
            AddServerSheet(model: model)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            Text("No MCP servers yet")
                .font(Theme.Typography.section)
                .foregroundStyle(Theme.ColorToken.textPrimary)
            Text("MCP Desk imports server definitions from Cursor, Claude Desktop, Claude Code and VS Code without touching those files — or you can add one by hand.")
                .font(Theme.Typography.secondary)
                .foregroundStyle(Theme.ColorToken.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)

            HStack(spacing: Theme.Metrics.spacingTight) {
                Button("Import from clients") {
                    model.importFromClients()
                }
                .buttonStyle(.bordered)

                Button("Add server") {
                    showAddSheet = true
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.ColorToken.accent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var serverList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Servers")
                    .font(Theme.Typography.title)
                    .foregroundStyle(Theme.ColorToken.textPrimary)
                Spacer()
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderless)
                .help("Add server manually")
                Button {
                    model.importFromClients()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Re-import from client configs")
            }
            .padding(.bottom, Theme.Metrics.spacing)

            List(selection: $model.selectedServerName) {
                ForEach(model.servers) { server in
                    ServerRow(server: server) {
                        model.toggle(server)
                    }
                    .tag(server.name)
                }
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
        }
    }

    @ViewBuilder
    private var serverDetail: some View {
        if let server = model.selectedServer {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Metrics.spacingLoose) {
                    header(server)
                    commandCard(server)
                    ToolBrowserView(model: model, server: server)
                    policyCard(server)
                }
                .padding(Theme.Metrics.spacing)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            EmptyStateView(
                title: "Select a server",
                message: "Pick a server on the left to see its command, environment and policy."
            )
        }
    }

    private func header(_ server: McpServer) -> some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
            HStack(spacing: Theme.Metrics.spacingTight) {
                Text(server.name)
                    .font(Theme.Typography.title)
                    .foregroundStyle(Theme.ColorToken.textPrimary)
                StatusDot(state: server.enabled ? .connected : .idle)
                Spacer()
                if let source = server.source {
                    Text(source)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.ColorToken.textTertiary)
                }
            }
            Text(server.enabled ? "Enabled" : "Disabled")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textSecondary)
        }
    }

    private func commandCard(_ server: McpServer) -> some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
            Text("Command")
                .font(Theme.Typography.section)
                .foregroundStyle(Theme.ColorToken.textPrimary)
            Text(server.commandLine)
                .font(Theme.Typography.mono)
                .foregroundStyle(server.commandExists ? Theme.ColorToken.textSecondary : Theme.ColorToken.danger)
                .textSelection(.enabled)
                .padding(Theme.Metrics.spacing)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.ColorToken.surface, in: .rect(cornerRadius: Theme.Metrics.cornerRadius))

            if !server.commandExists {
                Text("Command not found on PATH.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.danger)
            }

            if !server.env.isEmpty {
                Text("Environment")
                    .font(Theme.Typography.section)
                    .foregroundStyle(Theme.ColorToken.textPrimary)
                    .padding(.top, Theme.Metrics.spacingTight)
                ForEach(server.env.keys.sorted(), id: \.self) { key in
                    Text("\(key) = ••••")
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.ColorToken.textSecondary)
                }
            }
        }
    }

    private func policyCard(_ server: McpServer) -> some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacingTight) {
            Text("Policy")
                .font(Theme.Typography.section)
                .foregroundStyle(Theme.ColorToken.textPrimary)
            Text("Default decision: \(model.decision(server: server.name, tool: "*").rawValue)")
                .font(Theme.Typography.secondary)
                .foregroundStyle(Theme.ColorToken.textSecondary)
            Text("Edit ~/.mcp-desk/policy.toml to allow or deny specific tools.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textTertiary)
        }
    }
}

private struct ServerRow: View {
    let server: McpServer
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: Theme.Metrics.spacingTight) {
            StatusDot(state: server.enabled ? .connected : .idle)
            VStack(alignment: .leading, spacing: 2) {
                Text(server.name)
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.ColorToken.textPrimary)
                Text(server.transport == .http ? "http" : (server.command as NSString).lastPathComponent)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.textTertiary)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { server.enabled }, set: { _ in onToggle() }))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
        .padding(.vertical, 2)
    }
}