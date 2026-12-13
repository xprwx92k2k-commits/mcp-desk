# MCP Desk

**A native macOS control panel for your MCP servers.**
Stop editing JSON. See your tools, approve what runs, audit everything.

> Status: early development (v0.1.0 in progress). Server registry, policy engine, audit
> log and the stdio tool browser work today; the approval prompt lands next.

## Why

Every MCP client today asks you to hand-edit a JSON file, then runs tools with no
visibility and no consent step. MCP Desk is a native Swift menu bar app that manages
all your servers — Node, Python or Swift — from one place:

- **Server registry** — imports your existing Cursor / Claude Desktop / Claude Code configs automatically, without touching those files, or add one by hand
- **Tool browser** — starts the server over stdio, completes the `initialize` handshake and renders every tool's parameter schema as a table
- **Permission gates** — `allow` / `ask` / `deny` per `server.tool`, evaluated by a small policy engine with glob support
- **Local audit log** — every decision recorded in SQLite, searchable and exportable, with argument values hashed instead of stored

No cloud. No account. Nothing leaves the machine.

## Install

Build from source for now (Homebrew tap comes with the first release):

```bash
git clone https://github.com/<you>/mcp-desk.git
cd mcp-desk
swift build -c release
./scripts/bundle.sh          # produces build/MCPDesk.app
open build/MCPDesk.app
```

Requires macOS 15+ and Swift 6. Apple Silicon only; Intel and Windows are out of scope.

## Configuration

Policy lives in `~/.mcp-desk/policy.toml`, created with a safe default on first launch:

```toml
[default]
mode = "ask"          # allow | ask | deny

[servers.shell]
mode = "deny"         # deny everything, then allow specific tools
allow = ["run_shortcut"]

[servers.filesystem]
deny = ["delete_*", "write_file"]
```

Precedence: `deny` match → `allow` match → server `mode` → `default.mode`.
Anything not explicitly allowed falls back to asking you.

Audit data is stored in `~/.mcp-desk/audit.sqlite`. Delete the file to clear history.

## Development

```bash
swift build          # compile
swift test           # 23 unit tests, no network
```

| Target | Purpose |
| --- | --- |
| `MCPDeskCore` | Models, config import, policy engine, audit store. No UI, fully testable. |
| `MCPDeskApp` | SwiftUI menu bar app + windows. |
| `MCPDeskCoreTests` | Unit tests for core. |

## Roadmap

- [x] Server registry with config auto-import and manual add
- [x] Policy engine (`allow` / `ask` / `deny` + globs)
- [x] Local SQLite audit log with search and CSV export
- [x] stdio session: `initialize` + `tools/list` (with cursor pagination) + tool browser
- [ ] Native approval prompt with Touch ID
- [ ] Menu bar badge for pending approvals
- [ ] Homebrew cask release

## License

MIT