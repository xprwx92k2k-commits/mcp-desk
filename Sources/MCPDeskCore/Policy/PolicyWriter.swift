import Foundation

/// 把「永远允许 / 永远拒绝」写回 policy.toml。
///
/// 刻意采用「只改目标行」的文本编辑，而不是整体反序列化再重写：
/// 用户的注释、分组和排版都要保留，否则这个功能会毁掉他们手写的配置。
public enum PolicyWriter {

    /// 往指定 server 的 allow/deny 列表里加一个工具名。
    /// 返回 nil 表示当前文件结构不支持安全自动修改（例如多行数组），调用方应提示用户手动编辑。
    public static func upsert(
        text: String,
        server: String,
        tool: String,
        allow: Bool
    ) -> String? {
        let key = allow ? "allow" : "deny"
        var lines = text.components(separatedBy: "\n")

        guard let sectionIndex = sectionIndex(of: server, in: lines) else {
            // 没有该 server 的分组：在文件末尾补一段，只写列表，mode 继续继承全局默认。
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

            // 多行数组或非数组值：不动，交回用户。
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

        // 分组存在但没有这个键：紧跟标题行插入。
        lines.insert("\(key) = [\"\(tool)\"]", at: sectionIndex + 1)
        return lines.joined(separator: "\n")
    }

    // MARK: - 解析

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