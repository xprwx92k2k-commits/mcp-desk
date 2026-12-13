import XCTest
@testable import MCPDeskCore

final class ConfigImporterTests: XCTestCase {

    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory.appending(path: "mcpdesk-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    private func writeConfig(_ json: String, name: String = "mcp.json") throws -> URL {
        let url = tempDir.appending(path: name)
        try json.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testImportsStdioServers() throws {
        let url = try writeConfig("""
        {
          "mcpServers": {
            "filesystem": {
              "command": "/usr/local/bin/mcp-server-filesystem",
              "args": ["/Users/me/docs"],
              "env": { "LOG": "debug" }
            }
          }
        }
        """)

        let servers = ConfigImporter(sources: []).importServers(from: .init(label: "test", url: url))
        XCTAssertEqual(servers.count, 1)
        let server = try XCTUnwrap(servers.first)
        XCTAssertEqual(server.name, "filesystem")
        XCTAssertEqual(server.args, ["/Users/me/docs"])
        XCTAssertEqual(server.env["LOG"], "debug")
        XCTAssertEqual(server.source, "test")
        XCTAssertTrue(server.enabled)
    }

    func testSkipsHttpTransport() throws {
        let url = try writeConfig("""
        {
          "mcpServers": {
            "remote": { "type": "http", "url": "https://example.com/mcp" }
          }
        }
        """)
        let servers = ConfigImporter(sources: []).importServers(from: .init(label: "test", url: url))
        let server = try XCTUnwrap(servers.first)
        XCTAssertEqual(server.transport, .http)
    }

    func testSkipsEntriesWithoutCommand() throws {
        let url = try writeConfig("""
        { "mcpServers": { "broken": { "args": ["x"] } } }
        """)
        let servers = ConfigImporter(sources: []).importServers(from: .init(label: "test", url: url))
        XCTAssertTrue(servers.isEmpty)
    }

    func testSupportsNestedMcpServers() throws {
        let url = try writeConfig("""
        { "mcp": { "servers": { "gh": { "command": "npx", "args": ["-y", "gh-mcp"] } } } }
        """)
        let servers = ConfigImporter(sources: []).importServers(from: .init(label: "test", url: url))
        XCTAssertEqual(servers.first?.name, "gh")
    }

    func testImportAllDeduplicatesByName() throws {
        let a = try writeConfig(#"{ "mcpServers": { "dup": { "command": "first" } } }"#, name: "a.json")
        let b = try writeConfig(#"{ "mcpServers": { "dup": { "command": "second" } } }"#, name: "b.json")
        let importer = ConfigImporter(sources: [
            .init(label: "a", url: a),
            .init(label: "b", url: b)
        ])
        let servers = importer.importAll()
        XCTAssertEqual(servers.count, 1)
        XCTAssertEqual(servers.first?.command, "first")
    }

    func testMissingFileReturnsEmpty() {
        let missing = tempDir.appending(path: "nope.json")
        let servers = ConfigImporter(sources: []).importServers(from: .init(label: "x", url: missing))
        XCTAssertTrue(servers.isEmpty)
    }
}