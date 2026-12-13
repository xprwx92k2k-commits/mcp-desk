import XCTest
@testable import MCPDeskCore

final class PolicyWriterTests: XCTestCase {

    private let base = """
    # MCP Desk policy
    [default]
    mode = "ask"

    # shell 默认全禁
    [servers.shell]
    mode = "deny"
    allow = ["run_shortcut"]
    """

    func testAppendsToExistingSection() throws {
        let updated = try XCTUnwrap(
            PolicyWriter.upsert(text: base, server: "shell", tool: "open_app", allow: true)
        )
        XCTAssertTrue(updated.contains("allow = [\"run_shortcut\", \"open_app\"]"))
        // 注释必须保留
        XCTAssertTrue(updated.contains("# shell 默认全禁"))
    }

    func testAddsDenyListWhenKeyMissing() throws {
        let updated = try XCTUnwrap(
            PolicyWriter.upsert(text: base, server: "shell", tool: "rm_rf", allow: false)
        )
        XCTAssertTrue(updated.contains("deny = [\"rm_rf\"]"))
        XCTAssertTrue(updated.contains("allow = [\"run_shortcut\"]"))
    }

    func testCreatesSectionWhenServerAbsent() throws {
        let updated = try XCTUnwrap(
            PolicyWriter.upsert(text: base, server: "filesystem", tool: "read_file", allow: true)
        )
        XCTAssertTrue(updated.contains("[servers.filesystem]"))
        XCTAssertTrue(updated.contains("allow = [\"read_file\"]"))

        let policy = PolicyEngine.parse(updated)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "filesystem", tool: "read_file"), .allow)
    }

    func testDeduplicatesExistingRule() throws {
        let updated = try XCTUnwrap(
            PolicyWriter.upsert(text: base, server: "shell", tool: "run_shortcut", allow: true)
        )
        XCTAssertEqual(updated, base)
    }

    func testResultIsParseableAndRuleTakesEffect() throws {
        let updated = try XCTUnwrap(
            PolicyWriter.upsert(text: base, server: "shell", tool: "open_app", allow: true)
        )
        let policy = PolicyEngine.parse(updated)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "shell", tool: "open_app"), .allow)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "shell", tool: "other"), .deny)
    }

    func testDenyRuleWinsAfterWriteBack() throws {
        let text = """
        [default]
        mode = "allow"

        [servers.shell]
        mode = "allow"
        """
        let updated = try XCTUnwrap(
            PolicyWriter.upsert(text: text, server: "shell", tool: "doom", allow: false)
        )
        let policy = PolicyEngine.parse(updated)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "shell", tool: "doom"), .deny)
    }

    func testRefusesMultilineArray() {
        let text = """
        [servers.shell]
        allow = [
            "run_shortcut"
        ]
        """
        XCTAssertNil(PolicyWriter.upsert(text: text, server: "shell", tool: "x", allow: true))
    }

    func testHandlesFileWithoutTrailingNewline() throws {
        let text = "[servers.shell]\nmode = \"deny\""
        let updated = try XCTUnwrap(
            PolicyWriter.upsert(text: text, server: "shell", tool: "x", allow: true)
        )
        XCTAssertTrue(updated.contains("allow = [\"x\"]"))
        XCTAssertEqual(PolicyEngine.decide(policy: PolicyEngine.parse(updated), server: "shell", tool: "x"), .allow)
    }

    func testInsertedKeyLandsInsideSectionNotAfterNextHeader() throws {
        let text = """
        [servers.shell]
        mode = "deny"

        [servers.other]
        mode = "allow"
        """
        let updated = try XCTUnwrap(PolicyWriter.upsert(text: text, server: "shell", tool: "x", allow: false))
        let policy = PolicyEngine.parse(updated)
        XCTAssertEqual(policy.servers["shell"]?.deny, ["x"])
        // other 分组不该被连带写入（解析器对未声明的键返回空数组）
        XCTAssertEqual(policy.servers["other"]?.deny, [])
    }
}