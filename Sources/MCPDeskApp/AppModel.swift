import AppKit
import Foundation
import Observation
import MCPDeskCore

/// UI 层的单一状态源。所有磁盘与策略读写都经这里，视图不直接碰文件系统。
@MainActor
@Observable
public final class AppModel {

    public enum Section: String, CaseIterable, Identifiable {
        case servers = "Servers"
        case audit = "Audit"
        case settings = "Settings"

        public var id: String { rawValue }

        var symbol: String {
            switch self {
            case .servers: return "square.stack.3d.up"
            case .audit: return "list.bullet.rectangle"
            case .settings: return "gearshape"
            }
        }
    }

    public var section: Section = .servers
    public var servers: [McpServer] = []
    public var selectedServerName: String?
    public var policy: Policy = .strict
    public var auditEvents: [AuditEvent] = []
    public var searchText: String = ""
    public var lastError: String?

    private let importer = ConfigImporter()
    private var auditStore: AuditStore?
    private let policyURL: URL

    public init(
        policyURL: URL = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".mcp-desk/policy.toml")
    ) {
        self.policyURL = policyURL
        bootstrap()
    }

    public var selectedServer: McpServer? {
        servers.first { $0.name == selectedServerName }
    }

    public var filteredAudit: [AuditEvent] {
        guard !searchText.isEmpty else { return auditEvents }
        let keyword = searchText.lowercased()
        return auditEvents.filter {
            $0.server.lowercased().contains(keyword)
                || $0.tool.lowercased().contains(keyword)
                || $0.argumentsDigest.lowercased().contains(keyword)
        }
    }

    // MARK: - 生命周期

    private func bootstrap() {
        loadPolicy()
        importFromClients()
        openAuditStore()
        reloadAudit()
    }

    public func loadPolicy() {
        if let text = try? String(contentsOf: policyURL, encoding: .utf8) {
            policy = PolicyEngine.parse(text)
        } else {
            policy = .strict
            writeStarterPolicy()
        }
    }

    private func writeStarterPolicy() {
        do {
            try FileManager.default.createDirectory(
                at: policyURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try PolicyEngine.starterPolicyFile.write(to: policyURL, atomically: true, encoding: .utf8)
        } catch {
            lastError = error.localizedDescription
        }
    }

    public func importFromClients() {
        let imported = importer.importAll()
        // 保留用户手动添加、但配置里没有的条目
        let importedNames = Set(imported.map(\.name))
        let manual = servers.filter { $0.source == nil && !importedNames.contains($0.name) }
        servers = imported + manual

        if selectedServerName == nil {
            selectedServerName = servers.first?.name
        }
    }

    private func openAuditStore() {
        do {
            auditStore = try AuditStore()
        } catch {
            lastError = error.localizedDescription
        }
    }

    public func reloadAudit() {
        do {
            auditEvents = try auditStore?.recent(limit: 300) ?? []
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - 操作

    public func toggle(_ server: McpServer) {
        guard let index = servers.firstIndex(where: { $0.name == server.name }) else { return }
        servers[index].enabled.toggle()
    }

    public func remove(_ server: McpServer) {
        servers.removeAll { $0.name == server.name }
        if selectedServerName == server.name {
            selectedServerName = servers.first?.name
        }
    }

    public func decision(server: String, tool: String) -> PolicyDecision {
        PolicyEngine.decide(policy: policy, server: server, tool: tool)
    }

    public func revealPolicyFile() {
        NSWorkspace.shared.activateFileViewerSelecting([policyURL])
    }
}