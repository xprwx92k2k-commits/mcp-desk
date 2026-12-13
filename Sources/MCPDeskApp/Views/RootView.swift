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
        .sheet(isPresented: approvalBinding) {
            ApprovalSheet(center: model.approval)
        }
    }

    /// 弹窗关闭即视为拒绝，避免出现「关掉弹窗却被放行」。
    private var approvalBinding: Binding<Bool> {
        Binding(
            get: { model.approval.pending != nil },
            set: { presented in
                if !presented, model.approval.pending != nil {
                    model.approval.resolve(false)
                }
            }
        )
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