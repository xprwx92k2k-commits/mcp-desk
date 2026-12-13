import SwiftUI
import MCPDeskCore

@main
struct MCPDeskApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(model: model)
        } label: {
            Image(systemName: "shield.lefthalf.filled")
        }

        Window("MCP Desk", id: "main") {
            RootView(model: model)
                .frame(
                    minWidth: Theme.Metrics.windowWidth,
                    minHeight: Theme.Metrics.windowHeight
                )
        }
        .defaultSize(
            width: Theme.Metrics.windowWidth,
            height: Theme.Metrics.windowHeight
        )
        .defaultLaunchBehavior(
            ProcessInfo.processInfo.arguments.contains("--show-window")
                ? .presented
                : .suppressed
        )
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Import Server Configs") {
                    model.importFromClients()
                }
                .keyboardShortcut("i", modifiers: [.command, .shift])
            }
        }
    }
}

struct MenuBarContent: View {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Metrics.spacingTight) {
                StatusDot(state: model.servers.contains { $0.enabled } ? .connected : .idle)
                Text(summary)
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Theme.ColorToken.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            Button("Open MCP Desk") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut("o")

            Button("Import Server Configs") {
                model.importFromClients()
            }

            Divider()

            Button("Quit MCP Desk") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .padding(.vertical, 4)
    }

    private var summary: String {
        let enabled = model.servers.filter(\.enabled).count
        return "\(enabled) of \(model.servers.count) servers enabled"
    }
}