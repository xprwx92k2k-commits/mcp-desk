import XCTest
@testable import MCPDeskCore

final class AuditStoreTests: XCTestCase {

    private var dbPath: String!

    override func setUp() {
        super.setUp()
        dbPath = FileManager.default.temporaryDirectory
            .appending(path: "mcpdesk-audit-\(UUID().uuidString).sqlite")
            .path
    }

    override func tearDown() {
        try? FileManager.default.removeItem(atPath: dbPath)
        super.tearDown()
    }

    func testInsertAndReadBack() throws {
        let store = try AuditStore(path: dbPath)
        let event = AuditEvent(
            server: "filesystem",
            tool: "read_file",
            argumentsDigest: "path:24c/abc12345",
            outcome: .allowed,
            durationMs: 12,
            caller: "claude-code"
        )
        try store.insert(event)

        let events = try store.recent(limit: 10)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.tool, "read_file")
        XCTAssertEqual(events.first?.outcome, .allowed)
        XCTAssertEqual(events.first?.durationMs, 12)
        XCTAssertEqual(events.first?.caller, "claude-code")
        XCTAssertEqual(try store.count(), 1)
    }

    func testNilOptionalsRoundTrip() throws {
        let store = try AuditStore(path: dbPath)
        try store.insert(
            AuditEvent(server: "s", tool: "t", argumentsDigest: "—", outcome: .denied)
        )
        let event = try XCTUnwrap(try store.recent(limit: 1).first)
        XCTAssertNil(event.durationMs)
        XCTAssertNil(event.caller)
    }

    func testRecentIsNewestFirst() throws {
        let store = try AuditStore(path: dbPath)
        let old = AuditEvent(timestamp: Date(timeIntervalSince1970: 1_000), server: "s", tool: "old", argumentsDigest: "—", outcome: .allowed)
        let new = AuditEvent(timestamp: Date(timeIntervalSince1970: 2_000), server: "s", tool: "new", argumentsDigest: "—", outcome: .allowed)
        try store.insert(old)
        try store.insert(new)

        let events = try store.recent(limit: 10)
        XCTAssertEqual(events.map(\.tool), ["new", "old"])
    }

    func testSearchMatchesServerToolAndDigest() throws {
        let store = try AuditStore(path: dbPath)
        try store.insert(AuditEvent(server: "filesystem", tool: "read_file", argumentsDigest: "path:1c/a", outcome: .allowed))
        try store.insert(AuditEvent(server: "shell", tool: "run_shortcut", argumentsDigest: "name:1c/b", outcome: .denied))

        XCTAssertEqual(try store.search("read").count, 1)
        XCTAssertEqual(try store.search("shell").count, 1)
        XCTAssertEqual(try store.search("nothing").count, 0)
    }

    func testExportCSVEscapesQuotesAndCommas() throws {
        let store = try AuditStore(path: dbPath)
        try store.insert(
            AuditEvent(server: "a,b", tool: "say\"hi\"", argumentsDigest: "—", outcome: .allowed)
        )
        let csvURL = FileManager.default.temporaryDirectory.appending(path: "out-\(UUID().uuidString).csv")
        try store.exportCSV(to: csvURL)
        let csv = try String(contentsOf: csvURL, encoding: .utf8)
        XCTAssertTrue(csv.contains("\"a,b\""))
        XCTAssertTrue(csv.contains("\"say\"\"hi\"\"\""))
        try? FileManager.default.removeItem(at: csvURL)
    }

    func testDigestHidesRawValues() {
        let digest = ArgumentsDigest.make(from: ["token": "super-secret-value", "path": "/Users/me/x"])
        XCTAssertFalse(digest.contains("super-secret-value"))
        XCTAssertTrue(digest.contains("token:"))
        XCTAssertTrue(digest.contains("path:"))
    }
}