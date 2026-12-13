import Foundation

/// A minimal TOML subset parser.
///
/// Only the syntax this project's policy.toml needs; deliberately no third-party dependency:
/// - `[section]` and `[section.child]`
/// - `key = "string"`
/// - `key = ["a", "b"]`
/// - `key = true / false`
/// - `#` comments
public enum TomlValue: Equatable, Sendable {
    case string(String)
    case array([String])
    case bool(Bool)

    public var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    public var arrayValue: [String]? {
        if case .array(let value) = self { return value }
        return nil
    }

    public var boolValue: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }
}

public struct TomlDocument: Equatable, Sendable {
    /// section name -> (key -> value). Root-level keys go into the empty-string section.
    public var sections: [String: [String: TomlValue]]

    public init(sections: [String: [String: TomlValue]] = [:]) {
        self.sections = sections
    }

    public subscript(section: String) -> [String: TomlValue]? {
        sections[section]
    }
}

public enum TomlLite {
    public static func parse(_ text: String) -> TomlDocument {
        var sections: [String: [String: TomlValue]] = ["": [:]]
        var current = ""

        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = stripComment(String(rawLine)).trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            if line.hasPrefix("[") && line.hasSuffix("]") {
                current = String(line.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                if sections[current] == nil { sections[current] = [:] }
                continue
            }

            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = String(line[line.startIndex..<eq]).trimmingCharacters(in: .whitespaces)
            let rawValue = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty, let value = parseValue(rawValue) else { continue }

            sections[current, default: [:]][key] = value
        }

        return TomlDocument(sections: sections)
    }

    private static func stripComment(_ line: String) -> String {
        var inQuote = false
        for (index, char) in line.enumerated() {
            if char == "\"" { inQuote.toggle() }
            if char == "#" && !inQuote {
                return String(line.prefix(index))
            }
        }
        return line
    }

    private static func parseValue(_ raw: String) -> TomlValue? {
        if raw.hasPrefix("[") && raw.hasSuffix("]") {
            let inner = String(raw.dropFirst().dropLast())
            let items = inner
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .map { unquote($0) }
                .filter { !$0.isEmpty }
            return .array(items)
        }
        if raw == "true" { return .bool(true) }
        if raw == "false" { return .bool(false) }
        let unquoted = unquote(raw)
        return unquoted.isEmpty ? nil : .string(unquoted)
    }

    private static func unquote(_ value: String) -> String {
        var result = value
        if result.hasPrefix("\"") { result.removeFirst() }
        if result.hasSuffix("\"") { result.removeLast() }
        return result.trimmingCharacters(in: .whitespaces)
    }
}