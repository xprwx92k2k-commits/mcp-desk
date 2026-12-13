import SwiftUI

struct RootView: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationSplitView {
            List(AppModel.Section.allCases, selection: $model.section) { section in
                Label(section.rawValue, systemImage: section.symbol)
                    .font(Theme.Typography.body)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(Theme.Metrics.sidebarWidth)
            .listStyle(.sidebar)
        } detail: {
            detail
                .background(Theme.ColorToken.background)
        }
        .frame(minWidth: Theme.Metrics.windowWidth, minHeight: Theme.Metrics.windowHeight)
    }

    @ViewBuilder
    private var detail: some View {
        switch model.section {
        case .servers:
            ServersView(model: model)
        case .audit:
            AuditView(model: model)
        case .settings:
            SettingsView(model: model)
        }
    }
}