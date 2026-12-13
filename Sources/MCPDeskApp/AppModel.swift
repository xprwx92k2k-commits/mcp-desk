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

    public enum ConnectionState: Equatable {
        case idle
        case connecting
        case connected(Int)
        case failed(String)
    }

    public var section: Section = .servers
    public var servers: [McpServer] = []
    public var selectedServerName: String? {
        didSet {
            // 切换选中项时清掉上一个 server 的工具与连接状态，避免串台。
            guard oldValue != selectedServerName else { return }
            connection = .idle
            tools = []
            sessionDetail = ""
            lastRunText = nil
        }
    }
    public var policy: Policy = .strict
    public var auditEvents: [AuditEvent] = []
    public var searchText: String = ""
    public var lastError: String?

    public var connection: ConnectionState = .idle
    public var tools: [McpTool] = []
    public var sessionDetail: String = ""
    /// 最近一次工具调用的结果或错误，展示在工具卡片下方。
    public var lastRunText: String?
    /// 最近一次策略写回的提示。
    public var policyNotice: String?

    public let approval = ApprovalCenter()

    private let importer = ConfigImporter()
    private var auditStore: AuditStore?
    private var sessions: [String: MCPSession] = [:]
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

    public func add(server: McpServer) {
        guard !servers.contains(where: { $0.name == server.name }) else { return }
        servers.append(server)
        selectedServerName = server.name
    }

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

    // MARK: - 会话

    /// 拉起 server 进程、完成握手并拉取工具清单。
    public func loadTools(for server: McpServer) async {
        connection = .connecting
        tools = []
        sessionDetail = ""

        let session = MCPSession(server: server)
        do {
            let list = try await session.connect()
            sessions[server.name] = session
            tools = list
            connection = .connected(list.count)

            if let info = await session.info {
                sessionDetail = "\(info.name) \(info.version) · MCP \(info.protocolVersion)"
            }
        } catch {
            await session.disconnect()
            connection = .failed(error.localizedDescription)
            lastError = error.localizedDescription
        }
    }

    /// 经由门禁执行一次工具调用：策略判定 → 必要时确认 → 执行 → 写审计。
    public func run(_ tool: McpTool) async {
        guard let server = selectedServer, let session = sessions[server.name] else {
            lastRunText = "Connect the server first."
            return
        }

        lastRunText = nil
        policyNotice = nil
        defer { applyRememberedDecision() }

        let gate = ToolGate(policy: policy, audit: auditStore, approver: approval)

        do {
            let result = try await gate.call(
                session: session,
                server: tool.server,
                tool: tool.name,
                arguments: [:]
            )
            lastRunText = result.text.isEmpty ? "(empty result)" : result.text
        } catch {
            lastRunText = error.localizedDescription
        }

        reloadAudit()
    }

    /// 用户勾了「记住这次决定」时，把规则写进 policy.toml。
    private func applyRememberedDecision() {
        guard let resolution = approval.lastResolution else { return }
        approval.clearLastResolution()
        guard resolution.remember else { return }

        rememberRule(
            server: resolution.request.server,
            tool: resolution.request.tool,
            allow: resolution.approved
        )
    }

    public func rememberRule(server: String, tool: String, allow: Bool) {
        guard let text = try? String(contentsOf: policyURL, encoding: .utf8) else {
            policyNotice = "policy.toml is missing, nothing to write"
            return
        }

        guard let updated = PolicyWriter.upsert(text: text, server: server, tool: tool, allow: allow) else {
            policyNotice = "policy.toml uses a shape that cannot be edited automatically (a multi-line array, for example) — edit it by hand"
            return
        }

        do {
            try updated.write(to: policyURL, atomically: true, encoding: .utf8)
            loadPolicy()
            policyNotice = "Wrote policy.toml: \(server).\(tool) → \(allow ? "allow" : "deny")"
        } catch {
            policyNotice = "Write failed: \(error.localizedDescription)"
        }
    }

    public func disconnect(server: McpServer) async {
        if let session = sessions.removeValue(forKey: server.name) {
            await session.disconnect()
        }
        connection = .idle
        tools = []
        sessionDetail = ""
    }

    public func revealPolicyFile() {
        NSWorkspace.shared.activateFileViewerSelecting([policyURL])
    }
}