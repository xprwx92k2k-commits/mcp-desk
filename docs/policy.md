# Policy reference

MCP Desk decides whether a tool call may run before it reaches the server.
The policy is a small TOML file at `~/.mcp-desk/policy.toml`.

## Structure

```toml
[default]
mode = "ask"

[servers.<name>]
mode = "ask"
allow = ["read_file", "list_*"]
deny = ["delete_*"]
```

`<name>` must match the server name shown in the registry (the key used by your
MCP client config, e.g. `filesystem`, `github`).

## Modes

| Mode | Behaviour |
| --- | --- |
| `allow` | Run without asking, unless a `deny` rule matches |
| `ask` | Show a native approval prompt before running |
| `deny` | Never run, unless an `allow` rule matches |

## Precedence

1. `deny` match → **deny** (always wins)
2. server `mode = "deny"` and `allow` match → **allow**
3. `allow` match → **allow**
4. server `mode`
5. `default.mode` (servers with no section use this)

Unconfigured servers therefore never run silently: with the shipped default of
`mode = "ask"`, they prompt.

## Patterns

Only `*` is supported, matching any run of characters:

- `delete_*` matches `delete_file`, `delete_directory`
- `*_config` matches `get_config`, `set_config`
- `*` matches everything

Anything else is compared literally. There is no regex, no character class.

## Fail-safe behaviour

If the file is missing, unreadable, or a value is invalid, MCP Desk falls back to
`mode = "ask"` for everything. Malformed policy never silently grants access.