# OpenCode V2 test fixture

`schema.sql` contains only the current V2 tables and columns consumed by
`OpenCodeAdaptor`: `session_v2`, `session_message`, and `session_part`.

`rows.json` is sanitized deterministic data. The test creates a temporary SQLite
database from these two files; no personal paths, prompts, tokens, or credentials
are included. It covers root/child sessions, active and idle states, failed and
interrupted outcomes, an explicit pending `question` tool, the 30-day boundary,
tool parts, token usage, and idle messages.

The fixture is intentionally minimal rather than a copy of a user's OpenCode
database.
