# Changelog

All notable changes to this project are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- Server registry with automatic import from Cursor, Claude Desktop, Claude Code and VS Code configs (read-only, originals untouched)
- Policy engine: `allow` / `ask` / `deny` per `server.tool`, `*` glob support, deny-first precedence, fail-safe fallback to `ask`
- Minimal TOML parser (no third-party dependencies)
- Local SQLite audit store: insert, recent, keyword search, CSV export, argument values hashed and truncated instead of stored raw
- SwiftUI shell: menu bar extra with server summary, sidebar navigation, server list with enable toggles, command and policy detail, audit table with search, settings view
- Design system module (`Theme`) as the single source for colors, typography and metrics
- `.app` bundling script and CI workflow (build + test on macOS 15)