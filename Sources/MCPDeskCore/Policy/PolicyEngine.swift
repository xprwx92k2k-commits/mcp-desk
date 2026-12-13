import Foundation

/// 单个 server 的规则。
public struct ServerPolicy: Equatable, Sendable {
    public var mode: PolicyDecision
    /// 精确工具名或通配模式，命中即按 mode 之外的显式允许处理。
    public var allow: [String]
    /// 命中即拒绝，优先级最高。
    public var deny: [String]

    public init(mode: PolicyDecision = .ask, allow: [String] = [], deny: [String] = []) {
        self.mode = mode
        self.allow = allow
        self.deny = deny
    }
}

/// 完整策略。来源为 ~/.mcp-desk/policy.toml。
public struct Policy: Equatable, Sendable {
    public var defaultMode: PolicyDecision
    public var servers: [String: ServerPolicy]

    public init(defaultMode: PolicyDecision = .ask, servers: [String: ServerPolicy] = [:]) {
        self.defaultMode = defaultMode
        self.servers = servers
    }

    /// 默认策略：所有调用都要用户确认。宁可多问，不可静默放行。
    public static let strict = Policy(defaultMode: .ask, servers: [:])
}

public enum PolicyEngine {
    /// 判定一次工具调用该走哪条路径。
    ///
    /// 优先级：deny 命中 > allow 命中 > server.mode > default.mode
    /// 其中 allow 命中且 server.mode 不是 deny 时直接放行。
    public static func decide(
        policy: Policy,
        server: String,
        tool: String
    ) -> PolicyDecision {
        guard let rules = policy.servers[server] else {
            // 未配置的 server 走全局默认，不默认放行。
            return policy.defaultMode
        }

        if rules.deny.contains(where: { Glob.matches(pattern: $0, name: tool) }) {
            return .deny
        }

        if rules.mode == .deny {
            // 显式 deny 模式下的白名单命中才放行。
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

    /// 从 policy.toml 文本解析策略。解析失败的部分回落到安全默认值。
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

    /// 默认 policy.toml 内容，首次启动时写入磁盘。
    public static let starterPolicyFile = """
    # MCP Desk policy
    # 优先级：deny 命中 > allow 命中 > server.mode > default.mode

    [default]
    mode = "ask"

    # 示例：shell 类 server 默认全禁，逐条放开
    # [servers.shell]
    # mode = "deny"
    # allow = ["run_shortcut"]

    """
}

/// 仅支持 `*` 的最简通配匹配，够用且好测。
public enum Glob {
    public static func matches(pattern: String, name: String) -> Bool {
        guard pattern.contains("*") else { return pattern == name }

        let parts = pattern.split(separator: "*", omittingEmptySubsequences: false).map(String.init)

        // 无星号的边界情况在上面已返回；这里逐一按顺序消耗。
        var remainder = Substring(name)

        for (index, part) in parts.enumerated() {
            if part.isEmpty { continue }

            if index == 0 {
                // 模式不以 * 开头，必须前缀匹配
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