import Foundation

/// Rules for one server.
public struct ServerPolicy: Equatable, Sendable {
    public var mode: PolicyDecision
    /// An exact tool name or a glob pattern; a hit counts as an explicit allow regardless of mode.
    public var allow: [String]
    /// A hit denies the call; highest precedence.
    public var deny: [String]

    public init(mode: PolicyDecision = .ask, allow: [String] = [], deny: [String] = []) {
        self.mode = mode
        self.allow = allow
        self.deny = deny
    }
}

/// The whole policy. Sourced from ~/.mcp-desk/policy.toml.
public struct Policy: Equatable, Sendable {
    public var defaultMode: PolicyDecision
    public var servers: [String: ServerPolicy]

    public init(defaultMode: PolicyDecision = .ask, servers: [String: ServerPolicy] = [:]) {
        self.defaultMode = defaultMode
        self.servers = servers
    }

    /// Default policy: every call asks the user. Better to ask too often than to allow silently.
    public static let strict = Policy(defaultMode: .ask, servers: [:])
}

public enum PolicyEngine {
    /// Decides which path a tool call takes.
    ///
    /// Precedence: deny match > allow match > server.mode > default.mode
    /// An allow match wins here unless server.mode is deny.
    public static func decide(
        policy: Policy,
        server: String,
        tool: String
    ) -> PolicyDecision {
        guard let rules = policy.servers[server] else {
            // servers with no rules fall back to the global default, which never allows silently.
            return policy.defaultMode
        }

        if rules.deny.contains(where: { Glob.matches(pattern: $0, name: tool) }) {
            return .deny
        }

        if rules.mode == .deny {
            // under an explicit deny mode, only an allow-list hit gets through.
            if rules.allow.contains(where: { Glob.matches(pattern: $0, name: tool) }) {
                return .allow
            }
            return .deny
        }

        if rules.allow.contains(where: { Glob.matches(pattern: $0, name: tool) }) {
            return .allow
        }

        return rules.mode
    }

    /// Parses policy from policy.toml text. Anything that fails to parse falls back to the safe default.
    public static func parse(_ text: String) -> Policy {
        let doc = TomlLite.parse(text)
        var policy = Policy.strict

        if let defaultSection = doc["default"],
           let raw = defaultSection["mode"]?.stringValue,
           let mode = PolicyDecision(rawValue: raw) {
            policy.defaultMode = mode
        }

        for (section, entries) in doc.sections where section.hasPrefix("servers.") {
            let name = String(section.dropFirst("servers.".count))
            guard !name.isEmpty else { continue }

            var mode: PolicyDecision = policy.defaultMode
            if let raw = entries["mode"]?.stringValue,
               let parsed = PolicyDecision(rawValue: raw) {
                mode = parsed
            }

            policy.servers[name] = ServerPolicy(
                mode: mode,
                allow: entries["allow"]?.arrayValue ?? [],
                deny: entries["deny"]?.arrayValue ?? []
            )
        }

        return policy
    }

    /// Contents of the default policy.toml, written to disk on first launch.
    public static let starterPolicyFile = """
    # MCP Desk policy
    # Precedence: deny match > allow match > server.mode > default.mode

    [default]
    mode = "ask"

    # Example: deny a whole class of shell servers, then allow tools one at a time
    # [servers.shell]
    # mode = "deny"
    # allow = ["run_shortcut"]

    """
}

/// Minimal `*`-only glob matching: enough for this job and easy to test.
public enum Glob {
    public static func matches(pattern: String, name: String) -> Bool {
        guard pattern.contains("*") else { return pattern == name }

        let parts = pattern.split(separator: "*", omittingEmptySubsequences: false).map(String.init)

        // the no-asterisk edge case returned above; consume the rest in order here.
        var remainder = Substring(name)

        for (index, part) in parts.enumerated() {
            if part.isEmpty { continue }

            if index == 0 {
                // the pattern has no leading *, so it has to be a prefix match
                if !pattern.hasPrefix("*") {
                    guard remainder.hasPrefix(part) else { return false }
                    remainder = remainder.dropFirst(part.count)
                    continue
                }
            }

            guard let range = remainder.range(of: part) else { return false }
            remainder = remainder[range.upperBound...]
        }

        if pattern.hasSuffix("*") { return true }
        return remainder.isEmpty
    }
}