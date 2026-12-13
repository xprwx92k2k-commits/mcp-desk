import Foundation

/// Writes "always allow / always deny" back into policy.toml.
///
/// Deliberately a line-level text edit rather than a deserialize-and-rewrite pass:
/// The user's comments, grouping and layout all have to survive, or this feature would wreck a hand-written config.
public enum PolicyWriter {

    /// Appends one tool name to the allow/deny list of the given server.
    /// Returns nil when the current file shape cannot be edited safely (a multi-line array, say); the caller should ask the user to edit it by hand.
    public static func upsert(
        text: String,
        server: String,
        tool: String,
        allow: Bool
    ) -> String? {
        let key = allow ? "allow" : "deny"
        var lines = text.components(separatedBy: "\n")

        guard let sectionIndex = sectionIndex(of: server, in: lines) else {
            // no group for this server yet: append one at the end of the file, write the list only, and let mode keep inheriting the global default.
            var appended = lines
            while let last = appended.last, last.trimmingCharacters(in: .whitespaces).isEmpty {
                appended.removeLast()
            }
            appended.append("")
            appended.append("[servers.\(server)]")
            appended.append("\(key) = [\"\(tool)\"]")
            appended.append("")
            return appended.joined(separator: "\n")
        }

        let sectionEnd = sectionEnd(startingAt: sectionIndex, in: lines)

        for index in (sectionIndex + 1)..<sectionEnd {
            guard let parsed = parseKey(lines[index]) else { continue }
            guard parsed.key == key else { continue }

            // multi-line array or a non-array value: leave it alone and hand it back to the user.
            let value = parsed.value.trimmingCharacters(in: .whitespaces)
            guard value.hasPrefix("["), value.hasSuffix("]") else { return nil }

            var items = parseArrayItems(value)
            guard !items.contains(tool) else { return text }
            items.append(tool)

            let indent = String(lines[index].prefix { $0 == " " || $0 == "\t" })
            let rendered = items.map { "\"\($0)\"" }.joined(separator: ", ")
            lines[index] = "\(indent)\(key) = [\(rendered)]"
            return lines.joined(separator: "\n")
        }

        // the group exists but lacks this key: insert right after the header line.
        lines.insert("\(key) = [\"\(tool)\"]", at: sectionIndex + 1)
        return lines.joined(separator: "\n")
    }

    // MARK: - Parsing

    private static func sectionIndex(of server: String, in lines: [String]) -> Int? {
        let wanted = "[servers.\(server)]"
        for (index, line) in lines.enumerated() {
            let normalized = line
                .components(separatedBy: "#").first?
                .replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: "\t", with: "") ?? ""
            if normalized == wanted { return index }
        }
        return nil
    }

    private static func sectionEnd(startingAt sectionIndex: Int, in lines: [String]) -> Int {
        for index in (sectionIndex + 1)..<lines.count {
            let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") { return index }
        }
        return lines.count
    }

    private static func parseKey(_ line: String) -> (key: String, value: String)? {
        let content = line.components(separatedBy: "#").first ?? ""
        guard let equals = content.firstIndex(of: "=") else { return nil }
        let key = String(content[content.startIndex..<equals]).trimmingCharacters(in: .whitespaces)
        let value = String(content[content.index(after: equals)...])
        guard !key.isEmpty else { return nil }
        return (key, value)
    }

    private static func parseArrayItems(_ value: String) -> [String] {
        let inner = value.dropFirst().dropLast()
        return inner
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .map { item -> String in
                var cleaned = item
                if cleaned.hasPrefix("\"") { cleaned.removeFirst() }
                if cleaned.hasSuffix("\"") { cleaned.removeLast() }
                return cleaned
            }
            .filter { !$0.isEmpty }
    }
}