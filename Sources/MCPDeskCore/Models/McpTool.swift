import Foundation

/// One row of the tool parameter table; renders a JSON Schema property as a readable row.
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

/// One tool exposed by a server.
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
    /// Builds the model from one tool entry returned by `tools/list`.
    ///
    /// Expected shape:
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
            // keep a stable order so rows do not jump around between renders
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