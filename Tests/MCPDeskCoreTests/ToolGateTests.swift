import XCTest
@testable import MCPDeskCore

@MainActor
final class ToolGateTests: XCTestCase {

    private var dbPath: String!
    private var audit: AuditStore!

    // Not calling super here: on the Swift 6.0 toolchain in CI, passing the
    // non-Sendable XCTestCase across the isolation boundary trips
    // "sending value of non-Sendable type 'XCTestCase' risks causing data races".
    override func setUp() async throws {
        dbPath = FileManager.default.temporaryDirectory
            .appending(path: "gate-\(UUID().uuidString).sqlite")
            .path
        audit = try AuditStore(path: dbPath)
    }

    override func tearDown() async throws {
        audit = nil
        try? FileManager.default.removeItem(atPath: dbPath)
    }

    private func fixtureServer() throws -> McpServer {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "fake-server", withExtension: "sh", subdirectory: "Fixtures")
        )
        return McpServer(name: "fake", command: "/bin/sh", args: [url.path])
    }

    private func connectedSession() async throws -> MCPSession {
        let session = MCPSession(server: try fixtureServer())
        _ = try await session.connect()
        return session
    }

    private func policy(mode: String) -> Policy {
        PolicyEngine.parse("""
        [default]
        mode = "deny"

        [servers.fake]
        mode = "\(mode)"
        """)
    }

    func testDenyPolicyBlocksWithoutCallingServer() async throws {
        let session = try await connectedSession()
        let gate = ToolGate(policy: policy(mode: "deny"), audit: audit, approver: StubApprover(result: true))

        do {
            _ = try await gate.call(session: session, server: "fake", tool: "read_file", arguments: [:])
            XCTFail("must be blocked by policy")
        } catch let error as ToolGateError {
            XCTAssertEqual(error, .deniedByPolicy(server: "fake", tool: "read_file"))
        }

        let events = try audit.recent()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.outcome, .denied)
        await session.disconnect()
    }

    func testAllowPolicyRunsWithoutPrompt() async throws {
        let session = try await connectedSession()
        let approver = StubApprover(result: false) // never asked, so it would deny and it would not matter
        let gate = ToolGate(policy: policy(mode: "allow"), audit: audit, approver: approver)

        let result = try await gate.call(session: session, server: "fake", tool: "read_file", arguments: ["path": "/tmp/a"])
        XCTAssertEqual(result.text, "ok")
        XCTAssertEqual(approver.calls.count, 0, "an allow rule must not prompt")

        let events = try audit.recent()
        XCTAssertEqual(events.first?.outcome, .autoAllowed)
        XCTAssertNotNil(events.first?.durationMs)
        await session.disconnect()
    }

    func testAskPolicyRunsAfterApproval() async throws {
        let session = try await connectedSession()
        let approver = StubApprover(result: true)
        let gate = ToolGate(policy: policy(mode: "ask"), audit: audit, approver: approver)

        let result = try await gate.call(session: session, server: "fake", tool: "read_file", arguments: ["path": "/tmp/a"])
        XCTAssertEqual(result.text, "ok")
        XCTAssertEqual(approver.calls.count, 1)
        XCTAssertEqual(approver.calls.first?.tool, "read_file")
        XCTAssertEqual(approver.calls.first?.argumentCount, 1)

        let events = try audit.recent()
        XCTAssertEqual(events.first?.outcome, .allowed)
        await session.disconnect()
    }

    func testAskPolicyBlocksAfterRejection() async throws {
        let session = try await connectedSession()
        let gate = ToolGate(policy: policy(mode: "ask"), audit: audit, approver: StubApprover(result: false))

        do {
            _ = try await gate.call(session: session, server: "fake", tool: "read_file", arguments: [:])
            XCTFail("nothing should run after the user denies it")
        } catch let error as ToolGateError {
            XCTAssertEqual(error, .deniedByUser(server: "fake", tool: "read_file"))
        }

        XCTAssertEqual(try audit.recent().first?.outcome, .denied)
        await session.disconnect()
    }

    func testAskPolicyWithoutApproverFailsClosed() async throws {
        let session = try await connectedSession()
        let gate = ToolGate(policy: policy(mode: "ask"), audit: audit, approver: nil)

        do {
            _ = try await gate.call(session: session, server: "fake", tool: "read_file", arguments: [:])
            XCTFail("must deny when there is no approval UI")
        } catch let error as ToolGateError {
            XCTAssertEqual(error, .noApprover(server: "fake", tool: "read_file"))
        }

        XCTAssertEqual(try audit.recent().first?.outcome, .denied)
        await session.disconnect()
    }

    func testAuditDigestDoesNotLeakArguments() async throws {
        let session = try await connectedSession()
        let gate = ToolGate(policy: policy(mode: "allow"), audit: audit, approver: nil)
        _ = try await gate.call(
            session: session,
            server: "fake",
            tool: "read_file",
            arguments: ["token": "sk-super-secret"]
        )

        let event = try XCTUnwrap(try audit.recent().first)
        XCTAssertFalse(event.argumentsDigest.contains("sk-super-secret"))
        XCTAssertTrue(event.argumentsDigest.contains("token:"))
        await session.disconnect()
    }
}

@MainActor
final class StubApprover: ApprovalProvider {
    private let result: Bool
    private(set) var calls: [ApprovalRequest] = []

    init(result: Bool) {
        self.result = result
    }

    func approve(_ request: ApprovalRequest) async -> Bool {
        calls.append(request)
        return result
    }
}