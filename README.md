# MCP Desk

**A native macOS control panel for your MCP servers.**
Stop editing JSON. See your tools, approve what runs, audit everything.

> Status: **v0.1.1**. Server registry, stdio tool browser, policy engine, Touch ID
> approval gate and the local audit log all work today. See the roadmap for what's next.

![Adding a server, loading its tools, running a policy-approved call and checking the audit log](docs/screenshots/demo.gif)

## Why

Every MCP client today asks you to hand-edit a JSON file, then runs tools with no
visibility and no consent step. MCP Desk is a native Swift menu bar app that manages
all your servers — Node, Python or Swift — from one place:

- **Server registry** — imports your existing Cursor / Claude Desktop / Claude Code configs automatically, without touching those files, or add one by hand
- **Tool browser** — starts the server over stdio, completes the `initialize` handshake and renders every tool's parameter schema as a table
- **Permission gates** — `allow` / `ask` / `deny` per `server.tool`; on `ask` a native sheet names the server and tool, then Touch ID (or your password) has to confirm before anything runs
- **Remember a decision** — tick one box and the rule is written into `policy.toml` as a one-line change, keeping your comments and layout intact
- **Local audit log** — every decision recorded in SQLite, searchable and exportable, with argument values hashed instead of stored

No cloud. No account. Nothing leaves the machine.

## Install

Homebrew:

```bash
brew tap xprwx92k2k-commits/mcp-desk
brew install --cask mcp-desk
```

Recent Homebrew versions ask you to trust a third-party tap first — if it refuses, run
`brew trust xprwx92k2k-commits/mcp-desk` and try again.

The build is ad-hoc signed rather than notarized, so the first launch is blocked by
Gatekeeper: right-click the app → **Open**, or run
`xattr -dr com.apple.quarantine /Applications/MCPDesk.app`. After that it opens normally.

From source, if you want to poke at it:

```bash
git clone https://github.com/xprwx92k2k-commits/mcp-desk.git
cd mcp-desk
swift build -c release
./scripts/bundle.sh          # produces build/MCPDesk.app
open build/MCPDesk.app
```

Requires macOS 15+ and Swift 6. Apple Silicon only; Intel and Windows are out of scope.

## Screenshots

Every tool the server exposes, with the policy decision for that tool printed right on its card:

![Tool browser](docs/screenshots/hero.png)

A call that is not pre-approved stops at a native sheet. Touch ID or your password — or nothing runs:

![Approval sheet](docs/screenshots/approval.png)

Every outcome lands in the local SQLite log, including the ones you denied:

![Audit log](docs/screenshots/audit.png)

## How a call is gated

1. `PolicyEngine` decides from `policy.toml`: `deny` match → blocked, `allow` → runs, otherwise `ask`
2. `ToolGate` is the only path to a server: on `ask` it suspends the call and shows a native sheet with the server, tool and an argument digest
3. Approval goes through `LAContext` (Touch ID, falling back to your password); dismissing the sheet counts as a denial
4. Tick **Remember** and the decision becomes a rule in `policy.toml` — edited line by line so comments survive; if the file is too unusual to edit safely, MCP Desk refuses and asks you to do it by hand
5. Every outcome — `allowed`, `autoAllowed`, `denied` — lands in the local audit log with duration, and argument values are hashed, never stored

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

## Releasing

```bash
./scripts/release.sh 0.1.0          # build, zip, sha256, patch the cask
gh release create v0.1.0 "build/MCPDesk-0.1.0.zip" --generate-notes
```

The cask lives in `Formula/mcp-desk.rb`. Pass `GITHUB_USER=yourname` to the release
script to fill in the URLs automatically.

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
- [x] Native approval prompt with Touch ID / system password
- [ ] Menu bar badge for pending approvals
- [ ] Homebrew cask release

## License

MIT