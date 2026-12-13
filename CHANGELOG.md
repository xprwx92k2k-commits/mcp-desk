# Changelog

All notable changes to this project are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

## [0.1.1] - 2026-12-14

### Fixed
- Default window was too narrow for the three-column layout: the tool detail pane was clipped on first launch (820×560 → 1040×700 points)
- Parameter descriptions in the tool card were cut off with an ellipsis; the column now has room and wraps to two lines
- Every error surfaced in the UI (gate decisions, session failures, policy write-back, audit store) was in Chinese while the rest of the interface is English

### Added
- `--show-window` launch argument that presents the main window at startup, for screen recording and scripted demos
- README demo GIF and screenshots under `docs/screenshots/`

### Added
- Server registry with automatic import from Cursor, Claude Desktop, Claude Code and VS Code configs (read-only, originals untouched)
- Policy engine: `allow` / `ask` / `deny` per `server.tool`, `*` glob support, deny-first precedence, fail-safe fallback to `ask`
- Minimal TOML parser (no third-party dependencies)
- Local SQLite audit store: insert, recent, keyword search, CSV export, argument values hashed and truncated instead of stored raw
- SwiftUI shell: menu bar extra with server summary, sidebar navigation, server list with enable toggles, command and policy detail, audit table with search, settings view
- Design system module (`Theme`) as the single source for colors, typography and metrics
- `.app` bundling script and CI workflow (build + test on macOS 15)
- `MCPSession`: stdio JSON-RPC transport — process launch, `initialize` handshake, `tools/list` with `nextCursor` pagination, `tools/call`, per-request 20s timeout, clean failure on process exit
- Tool browser UI: per-tool card with summary, policy badge and parameter table (name / type / required / description), connection error surface
- Manual "Add server" sheet with duplicate-name and missing-command checks
- `MCPDESK_TRACE=<file>` diagnostic switch that logs every JSON-RPC frame
- 7 process-level integration tests running a real shell-based fake MCP server

- `ToolGate`: single choke point for every tool call — policy decision → optional approval → execution → audit, with fail-closed behaviour when no approver is present
- `ApprovalCenter` + native approval sheet: server/tool/digest display, Touch ID via `LAContext` with password fallback, dismiss means deny
- Run button on tool cards that exercises the full gate path
- 6 gate unit tests (deny, allow, ask-approve, ask-reject, no approver, digest leakage)

- `PolicyWriter`: rule write-back that edits only the target line — appends to an existing `allow`/`deny` array, inserts the key inside the right section, or creates the section; refuses multi-line arrays instead of mangling them
- "Remember this decision" checkbox in the approval sheet, writing the resulting rule into `policy.toml` and reloading policy immediately
- 9 write-back tests (append, insert, new section, dedupe, comment preservation, multi-line refusal, deny precedence after write)

### Fixed
- Outgoing JSON-RPC must not escape slashes (`tools\/list`); `JSONSerialization` now uses `.withoutEscapingSlashes`, otherwise servers doing literal string matching never respond