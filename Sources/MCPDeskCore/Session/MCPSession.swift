import Foundation

/// One stdio session with an MCP server.
///
/// Responsibilities: spawn the child process, JSON-RPC 2.0 framing, the `initialize` handshake, `tools/list` pagination and `tools/call`.
/// Deliberately makes no policy decision - that is PolicyEngine's job; a session only answers "does it run".
public actor MCPSession {

    public enum SessionError: Error, LocalizedError, Equatable {
        case alreadyConnected
        case launchFailed(String)
        case notConnected
        case timeout(String)
        case transportClosed
        case protocolError(String)
        case rpcError(code: Int, message: String)

        public var errorDescription: String? {
            switch self {
            case .alreadyConnected: return "Session already connected"
            case .launchFailed(let message): return "Failed to launch server: \(message)"
            case .notConnected: return "Session not connected"
            case .timeout(let method): return "Server did not answer \(method) in time"
            case .transportClosed: return "Server process exited"
            case .protocolError(let message): return "Protocol error: \(message)"
            case .rpcError(let code, let message): return "Server returned error \(code): \(message)"
            }
        }
    }

    /// Timeouts for connecting and for a single request.
    public static let requestTimeout: Duration = .seconds(20)

    /// Identity and protocol version the server reported during the handshake.
    public struct ServerInfo: Sendable, Equatable {
        public let name: String
        public let version: String
        public let protocolVersion: String
    }

    private let server: McpServer
    private var process: Process?
    private var stdinHandle: FileHandle?
    private var stdoutHandle: FileHandle?
    private var readBuffer = Data()
    private var pending: [Int: CheckedContinuation<[String: Any], Error>] = [:]
    private var nextRequestID = 1
    private var closed = false

    public private(set) var info: ServerInfo?

    public init(server: McpServer) {
        self.server = server
    }

    deinit {
        process?.terminate()
    }

    // MARK: - Lifecycle

    /// Launches the process, completes the handshake and returns the tools this server exposes.
    public func connect() async throws -> [McpTool] {
        guard process == nil else { throw SessionError.alreadyConnected }
        try startProcess()

        let result = try await request(
            method: "initialize",
            params: [
                "protocolVersion": "2025-06-18",
                "capabilities": [String: Any](),
                "clientInfo": ["name": "mcp-desk", "version": "0.1.0"]
            ]
        )

        let serverInfo = result["serverInfo"] as? [String: Any] ?? [:]
        info = ServerInfo(
            name: (serverInfo["name"] as? String) ?? server.name,
            version: (serverInfo["version"] as? String) ?? "",
            protocolVersion: (result["protocolVersion"] as? String) ?? ""
        )

        try send(["jsonrpc": "2.0", "method": "notifications/initialized"])

        return try await listTools()
    }

    public func disconnect() {
        closed = true
        stdoutHandle?.readabilityHandler = nil
        stdinHandle?.closeFile()
        process?.terminate()
        process = nil
        failAllPending(with: SessionError.transportClosed)
    }

    // MARK: - Protocol methods

    /// Fetches every tool, following `nextCursor` pagination automatically.
    public func listTools() async throws -> [McpTool] {
        var tools: [McpTool] = []
        var cursor: String?

        // defensive cap so a server returning a cyclic cursor cannot loop forever.
        for _ in 0..<50 {
            var params: [String: Any] = [:]
            if let cursor { params["cursor"] = cursor }

            let result = try await request(method: "tools/list", params: params)
            let rawTools = (result["tools"] as? [[String: Any]]) ?? []
            tools += rawTools.compactMap {
                McpTool.fromJSON($0, server: server.name)
            }

            guard let next = result["nextCursor"] as? String, !next.isEmpty else { break }
            cursor = next
        }

        return tools
    }

    /// Readable result of one tool call.
    public struct ToolResult: Sendable, Equatable {
        public let text: String
        public let isError: Bool

        public init(text: String, isError: Bool) {
            self.text = text
            self.isError = isError
        }
    }

    /// Arguments arrive as encoded JSON so the non-Sendable `[String: Any]` never crosses an actor boundary.
    public func callTool(name: String, argumentsJSON: Data) async throws -> ToolResult {
        let arguments = (try? JSONSerialization.jsonObject(with: argumentsJSON)) as? [String: Any] ?? [:]
        let result = try await request(
            method: "tools/call",
            params: ["name": name, "arguments": arguments]
        )

        let blocks = (result["content"] as? [[String: Any]]) ?? []
        let text = blocks.compactMap { $0["text"] as? String }.joined(separator: "\n")
        let isError = (result["isError"] as? Bool) ?? false
        return ToolResult(text: text, isError: isError)
    }

    // MARK: - Process and pipes

    private func startProcess() throws {
        let process = Process()
        let stdoutPipe = Pipe()
        let stdinPipe = Pipe()

        if server.command.hasPrefix("/") {
            process.executableURL = URL(fileURLWithPath: server.command)
            process.arguments = server.args
        } else {
            // resolved through PATH (npx, uvx, python3, ...)
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = [server.command] + server.args
        }

        var environment = ProcessInfo.processInfo.environment
        for (key, value) in server.env { environment[key] = value }
        process.environment = environment

        process.standardOutput = stdoutPipe
        process.standardError = FileHandle.nullDevice
        process.standardInput = stdinPipe

        stdoutPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else { return }
            Task { await self?.ingest(chunk) }
        }

        process.terminationHandler = { [weak self] _ in
            Task { await self?.handleTermination() }
        }

        do {
            try process.run()
        } catch {
            throw SessionError.launchFailed(error.localizedDescription)
        }

        self.process = process
        self.stdinHandle = stdinPipe.fileHandleForWriting
        self.stdoutHandle = stdoutPipe.fileHandleForReading
        self.closed = false
    }

    private func handleTermination() {
        stdoutHandle?.readabilityHandler = nil
        failAllPending(with: SessionError.transportClosed)
        process = nil
    }

    // MARK: - Framing

    private func send(_ object: [String: Any]) throws {
        guard let stdinHandle else { throw SessionError.notConnected }
        // slash escaping must stay off: the default emits "tools\/list" and many server-side implementations match that literal string, so they never answer.
        var payload = try JSONSerialization.data(withJSONObject: object, options: [.withoutEscapingSlashes])
        payload.append(0x0A)
        trace("SEND \(String(decoding: payload, as: UTF8.self))")
        try stdinHandle.write(contentsOf: payload)
    }

    /// Set MCPDESK_TRACE=<file path> to dump every frame to disk when debugging server compatibility.
    private func trace(_ line: String) {
        guard let path = ProcessInfo.processInfo.environment["MCPDESK_TRACE"] else { return }
        let text = line.hasSuffix("\n") ? line : line + "\n"
        guard let handle = FileHandle(forWritingAtPath: path) else { return }
        handle.seekToEndOfFile()
        handle.write(Data(text.utf8))
        try? handle.close()
    }

    private func request(method: String, params: [String: Any]) async throws -> [String: Any] {
        guard process != nil, !closed else { throw SessionError.notConnected }

        let id = nextRequestID
        nextRequestID += 1

        return try await withCheckedThrowingContinuation { continuation in
            pending[id] = continuation
            do {
                try send(["jsonrpc": "2.0", "id": id, "method": method, "params": params])
            } catch {
                pending.removeValue(forKey: id)
                continuation.resume(throwing: error)
                return
            }
            scheduleTimeout(id: id, method: method)
        }
    }

    private func scheduleTimeout(id: Int, method: String) {
        Task { [weak self] in
            try? await Task.sleep(for: MCPSession.requestTimeout)
            await self?.failRequest(id: id, error: SessionError.timeout(method))
        }
    }

    private func failRequest(id: Int, error: Error) {
        guard let continuation = pending.removeValue(forKey: id) else { return }
        continuation.resume(throwing: error)
    }

    private func failAllPending(with error: Error) {
        let continuations = pending
        pending.removeAll()
        for (_, continuation) in continuations {
            continuation.resume(throwing: error)
        }
    }

    // MARK: - Parsing

    private func ingest(_ chunk: Data) {
        readBuffer.append(chunk)

        while let newline = readBuffer.firstIndex(of: 0x0A) {
            let line = Data(readBuffer[readBuffer.startIndex..<newline])
            readBuffer = Data(readBuffer[readBuffer.index(after: newline)...])
            guard !line.isEmpty else { continue }
            handle(line: line)
        }
    }

    private func handle(line: Data) {
        trace("RECV \(String(decoding: line, as: UTF8.self))")
        guard
            let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
            let id = object["id"] as? Int
        else {
            // notifications (no id) and unparsable lines are ignored; they never stall the request queue.
            return
        }

        guard let continuation = pending.removeValue(forKey: id) else { return }

        if let error = object["error"] as? [String: Any] {
            let code = (error["code"] as? Int) ?? -1
            let message = (error["message"] as? String) ?? "unknown"
            continuation.resume(throwing: SessionError.rpcError(code: code, message: message))
            return
        }

        let result = (object["result"] as? [String: Any]) ?? [:]
        continuation.resume(returning: result)
    }
}