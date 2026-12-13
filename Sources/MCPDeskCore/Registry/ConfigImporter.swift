import Foundation

/// Imports server definitions from existing MCP client configs.
///
/// Read-only: never cleans up or rewrites the user's original config files.
public struct ConfigImporter: Sendable {

    public struct Source: Sendable {
        public let label: String
        public let url: URL

        public init(label: String, url: URL) {
            self.label = label
            self.url = url
        }
    }

    private let sources: [Source]

    public init(sources: [Source] = ConfigImporter.defaultSources()) {
        self.sources = sources
    }

    public var availableSources: [Source] { sources.filter { FileManager.default.fileExists(atPath: $0.url.path) } }

    /// Scans every known source and merges the results. On a name clash the first one wins.
    public func importAll() -> [McpServer] {
        var seen = Set<String>()
        var result: [McpServer] = []

        for source in availableSources {
            for server in importServers(from: source) where !seen.contains(server.name) {
                seen.insert(server.name)
                result.append(server)
            }
        }
        return result
    }

    /// Parses one config file.
    public func importServers(from source: Source) -> [McpServer] {
        guard let data = try? Data(contentsOf: source.url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        // accepts both common shapes: a top-level mcpServers, or mcp.servers
        let rawServers =
            (root["mcpServers"] as? [String: Any])
            ?? ((root["mcp"] as? [String: Any])?["servers"] as? [String: Any])
            ?? [:]

        return rawServers.keys.sorted().compactMap { name in
            guard let entry = rawServers[name] as? [String: Any] else { return nil }
            return Self.makeServer(name: name, entry: entry, source: source.label)
        }
    }

    static func makeServer(name: String, entry: [String: Any], source: String) -> McpServer? {
        // http / sse entries carry no command; the first version skips them and leaves the original config untouched.
        if let type = entry["type"] as? String, type == "http" || type == "sse" {
            return McpServer(
                name: name,
                command: (entry["url"] as? String) ?? "",
                transport: .http,
                enabled: true,
                source: source
            )
        }

        guard let command = entry["command"] as? String, !command.isEmpty else { return nil }

        let args = (entry["args"] as? [Any])?.compactMap { $0 as? String } ?? []
        let env = (entry["env"] as? [String: Any])?.compactMapValues { $0 as? String } ?? [:]

        return McpServer(
            name: name,
            command: command,
            args: args,
            env: env,
            transport: .stdio,
            enabled: true,
            source: source
        )
    }

    public static func defaultSources() -> [Source] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [
            Source(label: "cursor", url: home.appending(path: ".cursor/mcp.json")),
            Source(
                label: "claude",
                url: home.appending(path: "Library/Application Support/Claude/claude_desktop_config.json")
            ),
            Source(label: "claude-code", url: home.appending(path: ".claude.json")),
            Source(label: "vscode", url: home.appending(path: "Library/Application Support/Code/User/mcp.json"))
        ]
    }
}