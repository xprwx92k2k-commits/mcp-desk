import XCTest
@testable import MCPDeskCore

/// 用假的 stdio server 做真实进程集成测试：起 /bin/sh，跑一遍握手与 tools/list。
final class MCPSessionTests: XCTestCase {

    private func fixtureServer() throws -> McpServer {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "fake-server", withExtension: "sh", subdirectory: "Fixtures"),
            "找不到 fake-server.sh 测试夹具"
        )
        return McpServer(name: "fake", command: "/bin/sh", args: [url.path])
    }

    func testHandshakeAndToolsListWithPagination() async throws {
        let session = MCPSession(server: try fixtureServer())
        let tools = try await session.connect()
        await session.disconnect()

        XCTAssertEqual(tools.map(\.name).sorted(), ["read_file", "second_tool"])

        let readFile = try XCTUnwrap(tools.first { $0.name == "read_file" })
        XCTAssertEqual(readFile.summary, "Read a file from disk")
        XCTAssertEqual(readFile.parameters.map(\.name), ["encoding", "limit", "path"])

        let path = try XCTUnwrap(readFile.parameters.first { $0.name == "path" })
        XCTAssertTrue(path.required)
        XCTAssertEqual(path.type, "string")

        let limit = try XCTUnwrap(readFile.parameters.first { $0.name == "limit" })
        XCTAssertFalse(limit.required)
        XCTAssertEqual(limit.type, "integer")
    }

    func testServerInfoAndProtocolVersionAreCaptured() async throws {
        let session = MCPSession(server: try fixtureServer())
        _ = try await session.connect()
        let info = await session.info
        await session.disconnect()

        XCTAssertEqual(info?.name, "fake-server")
        XCTAssertEqual(info?.version, "1.0.0")
        XCTAssertEqual(info?.protocolVersion, "2025-06-18")
    }

    func testCallToolReturnsResult() async throws {
        let session = MCPSession(server: try fixtureServer())
        _ = try await session.connect()
        let result = try await session.callTool(name: "read_file", argumentsJSON: ArgumentsDigest.encode(["path": "/tmp/x"]))
        await session.disconnect()

        XCTAssertEqual(result.text, "ok")
        XCTAssertFalse(result.isError)
    }

    func testRPCErrorIsSurfaced() async throws {
        let session = MCPSession(server: try fixtureServer())
        _ = try await session.connect()
        do {
            _ = try await session.callTool(name: "boom", argumentsJSON: ArgumentsDigest.encode([:]))
            XCTFail("应当抛出 rpcError")
        } catch let error as MCPSession.SessionError {
            guard case .rpcError(let code, let message) = error else {
                return XCTFail("期望 rpcError，实际 \(error)")
            }
            XCTAssertEqual(code, -32601)
            XCTAssertEqual(message, "method not found")
        }
        await session.disconnect()
    }

    func testConnectTwiceThrows() async throws {
        let session = MCPSession(server: try fixtureServer())
        _ = try await session.connect()
        do {
            _ = try await session.connect()
            XCTFail("重复 connect 应当抛错")
        } catch let error as MCPSession.SessionError {
            XCTAssertEqual(error, .alreadyConnected)
        }
        await session.disconnect()
    }

    func testMissingCommandReportsLaunchFailure() async throws {
        let server = McpServer(name: "ghost", command: "/nonexistent/definitely-not-here")
        let session = MCPSession(server: server)
        do {
            _ = try await session.connect()
            XCTFail("不存在的命令应当抛错")
        } catch let error as MCPSession.SessionError {
            guard case .launchFailed = error else {
                return XCTFail("期望 launchFailed，实际 \(error)")
            }
        }
    }

    func testDisconnectWhileConnectedTerminatesCleanly() async throws {
        let session = MCPSession(server: try fixtureServer())
        _ = try await session.connect()
        await session.disconnect()
        do {
            _ = try await session.listTools()
            XCTFail("断开后调用应当抛错")
        } catch let error as MCPSession.SessionError {
            XCTAssertEqual(error, .notConnected)
        }
    }
}