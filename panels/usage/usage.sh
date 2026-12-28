#!/usr/bin/env bash
# Claude usage as text, for Usage.qml: what /usage shows in Claude Code.
# Costs no tokens, saves no session, starts no MCP server.
cd "$HOME" || exit 1
exec timeout 30 claude -p "/usage" --no-session-persistence --strict-mcp-config < /dev/null
