import Foundation

/// MCP Server 的传输方式。第一版只实现 stdio。
public enum Transport: String, Codable, Sendable {
    case stdio
    case http
}

/// 一个已注册的 MCP Server 条目。
public struct McpServer: Identifiable, Codable, Equatable, Sendable {
    public var id: String { name }

    /// 唯一标识，同时作为 policy.toml 中 `[servers.<name>]` 的键。
    public var name: String
    /// 可执行文件路径或命令名，例如 "npx"、"/usr/local/bin/mcp-server-fs"。
    public var command: String
    public var args: [String]
    public var env: [String: String]
    public var transport: Transport
    public var enabled: Bool
    /// 配置来源，例如 "cursor"、"claude"。手动添加时为 nil。
    public var source: String?

    public init(
        name: String,
        command: String,
        args: [String] = [],
        env: [String: String] = [:],
        transport: Transport = .stdio,
        enabled: Bool = true,
        source: String? = nil
    ) {
        self.name = name
        self.command = command
        self.args = args
        self.env = env
        self.transport = transport
        self.enabled = enabled
        self.source = source
    }

    /// 用于在 UI 中展示的一行命令文本。
    public var commandLine: String {
        ([command] + args).joined(separator: " ")
    }

    /// 命令是否存在于文件系统中（用于添加时的即时校验）。
    public var commandExists: Bool {
        if command.hasPrefix("/") {
            return FileManager.default.isExecutableFile(atPath: command)
        }
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        for dir in path.split(separator: ":") {
            let candidate = "\(dir)/\(command)"
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return true
            }
        }
        return false
    }
}