import Foundation

/// 工具参数表中的一行，用于把 JSON Schema 渲染成可读表格。
public struct ToolParameter: Equatable, Sendable, Identifiable {
    public var id: String { name }
    public let name: String
    public let type: String
    public let required: Bool
    public let description: String

    public init(name: String, type: String, required: Bool, description: String) {
        self.name = name
        self.type = type
        self.required = required
        self.description = description
    }
}

/// 某个 server 暴露的一个工具。
public struct McpTool: Identifiable, Equatable, Sendable {
    public var id: String { "\(server).\(name)" }

    public let server: String
    public let name: String
    public let summary: String
    public let parameters: [ToolParameter]

    public init(server: String, name: String, summary: String, parameters: [ToolParameter] = []) {
        self.server = server
        self.name = name
        self.summary = summary
        self.parameters = parameters
    }
}

extension McpTool {
    /// 从 `tools/list` 返回的单个工具 JSON 构造模型。
    ///
    /// 期望结构：
    /// ```json
    /// { "name": "read_file", "description": "...",
    ///   "inputSchema": { "properties": { "path": { "type": "string", "description": "..." } },
    ///                    "required": ["path"] } }
    /// ```
    public static func fromJSON(_ json: [String: Any], server: String) -> McpTool? {
        guard let name = json["name"] as? String else { return nil }
        let summary = (json["description"] as? String) ?? ""
        var parameters: [ToolParameter] = []

        if let schema = json["inputSchema"] as? [String: Any],
           let properties = schema["properties"] as? [String: Any] {
            let required = Set((schema["required"] as? [String]) ?? [])
            // 保持稳定顺序，避免每次渲染顺序跳动。
            for key in properties.keys.sorted() {
                let prop = properties[key] as? [String: Any] ?? [:]
                parameters.append(
                    ToolParameter(
                        name: key,
                        type: (prop["type"] as? String) ?? "any",
                        required: required.contains(key),
                        description: (prop["description"] as? String) ?? ""
                    )
                )
            }
        }

        return McpTool(server: server, name: name, summary: summary, parameters: parameters)
    }
}