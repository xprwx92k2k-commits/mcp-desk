import SwiftUI
import MCPDeskCore

/// Adds a server by hand. Minimal validation only: non-empty name, command that exists.
struct AddServerSheet: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var command = ""
    @State private var argumentsText = ""
    @State private var errorMessage: String?

    /// Splits a command line into arguments on spaces (quoted arguments containing spaces are not supported yet).
    private var parsedArguments: [String] {
        argumentsText
            .split(separator: " ")
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    private var draft: McpServer {
        McpServer(name: name, command: command, args: parsedArguments)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && !command.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            Text("Add MCP server")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.ColorToken.textPrimary)

            field("Name", placeholder: "filesystem", text: $name, mono: true)
            field("Command", placeholder: "npx", text: $command, mono: true)
            field("Arguments", placeholder: "-y @modelcontextprotocol/server-filesystem ~/Documents", text: $argumentsText, mono: true)

            if !command.isEmpty && !draft.commandExists {
                Text("Command not found on PATH.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.warning)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.ColorToken.danger)
            }

            Text("Saved servers are kept in MCP Desk only; your client configs are not modified.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
        }
        .padding(Theme.Metrics.contentPadding)
        .frame(width: 520)
    }

    private func field(_ label: String, placeholder: String, text: Binding<String>, mono: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.ColorToken.textSecondary)
            TextField(placeholder, text: text)
                .textFieldStyle(.roundedBorder)
                .font(mono ? Theme.Typography.mono : Theme.Typography.body)
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !model.servers.contains(where: { $0.name == trimmedName }) else {
            errorMessage = "A server named \"\(trimmedName)\" already exists."
            return
        }
        model.add(server: McpServer(name: trimmedName, command: command, args: parsedArguments))
        dismiss()
    }
}