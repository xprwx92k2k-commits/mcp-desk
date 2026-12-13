import XCTest
@testable import MCPDeskCore

final class TomlLiteTests: XCTestCase {

    func testParsesSectionsAndScalars() {
        let doc = TomlLite.parse("""
        [default]
        mode = "ask"          # trailing comment

        [servers.shell]
        mode = "deny"
        allow = ["run_shortcut", "open_app"]
        """)

        XCTAssertEqual(doc["default"]?["mode"]?.stringValue, "ask")
        XCTAssertEqual(doc["servers.shell"]?["mode"]?.stringValue, "deny")
        XCTAssertEqual(doc["servers.shell"]?["allow"]?.arrayValue, ["run_shortcut", "open_app"])
    }

    func testIgnoresCommentsAndBlankLines() {
        let doc = TomlLite.parse("""
        # only a comment

        [default]
        mode = "allow"
        """)
        XCTAssertEqual(doc.sections.count, 2) // root section + default
        XCTAssertEqual(doc["default"]?["mode"]?.stringValue, "allow")
    }

    func testHashInsideStringIsPreserved() {
        let doc = TomlLite.parse("""
        [servers.x]
        mode = "deny"
        allow = ["#not-a-comment"]
        """)
        XCTAssertEqual(doc["servers.x"]?["allow"]?.arrayValue, ["#not-a-comment"])
    }

    func testEmptyArray() {
        let doc = TomlLite.parse("""
        [servers.x]
        deny = []
        """)
        XCTAssertEqual(doc["servers.x"]?["deny"]?.arrayValue, [])
    }
}