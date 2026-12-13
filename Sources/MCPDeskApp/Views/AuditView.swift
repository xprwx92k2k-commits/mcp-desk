import SwiftUI
import MCPDeskCore

struct AuditView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            HStack {
                Text("Audit")
                    .font(Theme.Typography.title)
                    .foregroundStyle(Theme.ColorToken.textPrimary)
                Spacer()
                TextField("Search server, tool or arguments", text: $model.searchText)
                    .textFieldStyle(.roundedBorder)
                    .font(Theme.Typography.body)
                    .frame(width: 260)
                Button {
                    model.reloadAudit()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Reload from local database")
            }

            if model.filteredAudit.isEmpty {
                EmptyStateView(
                    title: model.searchText.isEmpty ? "No calls recorded yet" : "No matches",
                    message: model.searchText.isEmpty
                        ? "Every tool call MCP Desk sees is written here. Nothing leaves your machine."
                        : "Try a different server or tool name."
                )
            } else {
                List(model.filteredAudit) { event in
                    AuditRow(event: event)
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }
        }
        .padding(Theme.Metrics.contentPadding)
    }
}

private struct AuditRow: View {
    let event: AuditEvent

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm:ss"
        return formatter
    }()

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Metrics.spacing) {
            Text(Self.timeFormatter.string(from: event.timestamp))
                .font(Theme.Typography.mono)
                .foregroundStyle(Theme.ColorToken.textTertiary)
                .frame(width: 100, alignment: .leading)

            Text("\(event.server).\(event.tool)")
                .font(Theme.Typography.mono)
                .foregroundStyle(Theme.ColorToken.textPrimary)
                .frame(width: 200, alignment: .leading)
                .lineLimit(1)

            Text(event.outcome.rawValue)
                .font(Theme.Typography.caption)
                .foregroundStyle(color(for: event.outcome))
                .frame(width: 90, alignment: .leading)

            Text(event.argumentsDigest)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textTertiary)
                .lineLimit(1)
        }
        .padding(.vertical, 2)
    }

    private func color(for outcome: AuditOutcome) -> Color {
        switch outcome {
        case .allowed: return Theme.ColorToken.accent
        case .denied: return Theme.ColorToken.danger
        case .autoAllowed: return Theme.ColorToken.textSecondary
        }
    }
}