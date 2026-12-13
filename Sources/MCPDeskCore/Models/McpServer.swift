import Foundation

/// Transport for an MCP server. The first version implements stdio only.
public enum Transport: String, Codable, Sendable {
    case stdio
    case http
}

/// One registered MCP server entry.
public struct McpServer: Identifiable, Codable, Equatable, Sendable {
    public var id: String { name }

    /// Unique identifier, also used as the `[servers.<name>]` key in policy.toml.
    public var name: String
    /// Executable path or command name, e.g. "npx" or "/usr/local/bin/mcp-server-fs".
    public var command: String
    public var args: [String]
    public var env: [String: String]
    public var transport: Transport
    public var enabled: Bool
    /// Where the entry came from, e.g. "cursor" or "claude". nil when added by hand.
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

    /// One command line, rendered in the UI.
    public var commandLine: String {
        ([command] + args).joined(separator: " ")
    }

    /// Whether the command exists on disk (used for instant validation while adding a server).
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