import Foundation
import SQLite3

/// Local audit storage. Everything stays in a SQLite file on this machine.
public final class AuditStore {

    public enum StoreError: Error, LocalizedError {
        case openFailed(String)
        case executeFailed(String)

        public var errorDescription: String? {
            switch self {
            case .openFailed(let message): return "Failed to open the audit database: \(message)"
            case .executeFailed(let message): return "SQL execution failed: \(message)"
            }
        }
    }

    private var db: OpaquePointer?

    /// - Parameter path: defaults to ~/.mcp-desk/audit.sqlite
    public init(path: String = AuditStore.defaultPath) throws {
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        guard sqlite3_open(path, &db) == SQLITE_OK else {
            let message = String(cString: sqlite3_errmsg(db))
            sqlite3_close(db)
            throw StoreError.openFailed(message)
        }

        try createTable()
    }

    deinit {
        sqlite3_close(db)
    }

    public static var defaultPath: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: ".mcp-desk/audit.sqlite")
            .path
    }

    private func createTable() throws {
        let sql = """
        CREATE TABLE IF NOT EXISTS audit_event (
            id TEXT PRIMARY KEY,
            timestamp REAL NOT NULL,
            server TEXT NOT NULL,
            tool TEXT NOT NULL,
            arguments_digest TEXT NOT NULL,
            outcome TEXT NOT NULL,
            duration_ms INTEGER,
            caller TEXT
        );
        CREATE INDEX IF NOT EXISTS idx_audit_timestamp ON audit_event(timestamp DESC);
        """
        try execute(sql)
    }

    private func execute(_ sql: String) throws {
        var errorPointer: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errorPointer) != SQLITE_OK {
            let message = errorPointer.map { String(cString: $0) } ?? "unknown"
            sqlite3_free(errorPointer)
            throw StoreError.executeFailed(message)
        }
    }

    public func insert(_ event: AuditEvent) throws {
        let sql = """
        INSERT INTO audit_event
        (id, timestamp, server, tool, arguments_digest, outcome, duration_ms, caller)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?);
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.executeFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }

        bind(statement, 1, event.id.uuidString)
        sqlite3_bind_double(statement, 2, event.timestamp.timeIntervalSince1970)
        bind(statement, 3, event.server)
        bind(statement, 4, event.tool)
        bind(statement, 5, event.argumentsDigest)
        bind(statement, 6, event.outcome.rawValue)
        if let duration = event.durationMs {
            sqlite3_bind_int(statement, 7, Int32(duration))
        } else {
            sqlite3_bind_null(statement, 7)
        }
        if let caller = event.caller {
            bind(statement, 8, caller)
        } else {
            sqlite3_bind_null(statement, 8)
        }

        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw StoreError.executeFailed(String(cString: sqlite3_errmsg(db)))
        }
    }

    /// Most recent events, newest first.
    public func recent(limit: Int = 200) throws -> [AuditEvent] {
        try query(
            sql: "SELECT id, timestamp, server, tool, arguments_digest, outcome, duration_ms, caller FROM audit_event ORDER BY timestamp DESC LIMIT ?;",
            bind: { statement in sqlite3_bind_int(statement, 1, Int32(limit)) }
        )
    }

    /// Keyword search across server, tool and argument digest.
    public func search(_ keyword: String, limit: Int = 200) throws -> [AuditEvent] {
        let pattern = "%\(keyword)%"
        return try query(
            sql: """
            SELECT id, timestamp, server, tool, arguments_digest, outcome, duration_ms, caller
            FROM audit_event
            WHERE server LIKE ? OR tool LIKE ? OR arguments_digest LIKE ?
            ORDER BY timestamp DESC LIMIT ?;
            """,
            bind: { statement in
                for index in 1...3 { self.bind(statement, Int32(index), pattern) }
                sqlite3_bind_int(statement, 4, Int32(limit))
            }
        )
    }

    public func count() throws -> Int {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM audit_event;", -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.executeFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
        return Int(sqlite3_column_int64(statement, 0))
    }

    /// Exports CSV.
    public func exportCSV(to url: URL) throws {
        let events = try recent(limit: 100_000)
        var csv = "timestamp,server,tool,outcome,duration_ms,arguments_digest\n"
        let formatter = ISO8601DateFormatter()
        for event in events {
            let fields = [
                formatter.string(from: event.timestamp),
                event.server,
                event.tool,
                event.outcome.rawValue,
                event.durationMs.map(String.init) ?? "",
                event.argumentsDigest
            ]
            csv += fields.map(Self.escapeCSV).joined(separator: ",") + "\n"
        }
        try csv.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func escapeCSV(_ field: String) -> String {
        guard field.contains(",") || field.contains("\"") || field.contains("\n") else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    // MARK: - Private implementation

    private func bind(_ statement: OpaquePointer?, _ index: Int32, _ value: String) {
        sqlite3_bind_text(statement, index, (value as NSString).utf8String, -1, nil)
    }

    private func query(
        sql: String,
        bind: (OpaquePointer?) -> Void
    ) throws -> [AuditEvent] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.executeFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }

        bind(statement)
        var events: [AuditEvent] = []

        while sqlite3_step(statement) == SQLITE_ROW {
            guard let event = Self.readRow(statement) else { continue }
            events.append(event)
        }
        return events
    }

    private static func readRow(_ statement: OpaquePointer?) -> AuditEvent? {
        func text(_ index: Int32) -> String {
            guard let pointer = sqlite3_column_text(statement, index) else { return "" }
            return String(cString: pointer)
        }

        guard let id = UUID(uuidString: text(0)) else { return nil }
        let duration = sqlite3_column_type(statement, 6) == SQLITE_NULL
            ? nil
            : Int(sqlite3_column_int(statement, 6))
        let caller = sqlite3_column_type(statement, 7) == SQLITE_NULL ? nil : text(7)

        return AuditEvent(
            id: id,
            timestamp: Date(timeIntervalSince1970: sqlite3_column_double(statement, 1)),
            server: text(2),
            tool: text(3),
            argumentsDigest: text(4),
            outcome: AuditOutcome(rawValue: text(5)) ?? .denied,
            durationMs: duration,
            caller: caller
        )
    }
}