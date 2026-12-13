import XCTest
@testable import MCPDeskCore

final class PolicyEngineTests: XCTestCase {

    private let sample = """
    # comment line
    [default]
    mode = "ask"

    [servers.filesystem]
    mode = "allow"
    deny = ["delete_*", "write_file"]

    [servers.shell]
    mode = "deny"
    allow = ["run_shortcut"]

    [servers.notes]
    allow = ["read_*"]
    """

    func testDefaultModeWhenServerUnknown() {
        let policy = Policy()
        XCTAssertEqual(policy.defaultMode, .ask)

        let parsed = PolicyEngine.parse(sample)
        XCTAssertEqual(PolicyEngine.decide(policy: parsed, server: "unknown", tool: "anything"), .ask)
    }

    func testDenyWinsOverAllow() {
        let policy = PolicyEngine.parse(sample)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "filesystem", tool: "delete_file"), .deny)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "filesystem", tool: "write_file"), .deny)
    }

    func testAllowModeFallsThroughToAllow() {
        let policy = PolicyEngine.parse(sample)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "filesystem", tool: "read_file"), .allow)
    }

    func testDenyModeRequiresExplicitAllow() {
        let policy = PolicyEngine.parse(sample)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "shell", tool: "run_shortcut"), .allow)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "shell", tool: "rm_rf"), .deny)
    }

    func testServerInheritsDefaultModeWithAllowList() {
        let policy = PolicyEngine.parse(sample)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "notes", tool: "read_note"), .allow)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "notes", tool: "write_note"), .ask)
    }

    func testGlobMatching() {
        XCTAssertTrue(Glob.matches(pattern: "delete_*", name: "delete_file"))
        XCTAssertFalse(Glob.matches(pattern: "delete_*", name: "file_delete"))
        XCTAssertTrue(Glob.matches(pattern: "*.json", name: "config.json"))
        XCTAssertFalse(Glob.matches(pattern: "*.json", name: "config.yaml"))
        XCTAssertTrue(Glob.matches(pattern: "*", name: "anything"))
        XCTAssertTrue(Glob.matches(pattern: "read_file", name: "read_file"))
        XCTAssertFalse(Glob.matches(pattern: "read_file", name: "read_file_extra"))
        XCTAssertTrue(Glob.matches(pattern: "get_*_config", name: "get_app_config"))
    }

    func testStarterPolicyParses() {
        let policy = PolicyEngine.parse(PolicyEngine.starterPolicyFile)
        XCTAssertEqual(policy.defaultMode, .ask)
        XCTAssertEqual(PolicyEngine.decide(policy: policy, server: "any", tool: "any"), .ask)
    }
}