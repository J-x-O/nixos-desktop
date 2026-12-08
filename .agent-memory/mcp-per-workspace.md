---
name: mcp-per-workspace
description: MCP servers are never registered globally; enabled per workspace with mcp-ws (token cost)
type: feedback
---

All MCP servers (craft apps, aseprite, future ones) go into `myHome.mcp.servers` (modules/software/mcp.nix) and are off by default. They are turned on per workspace with `mcp-ws on <name>` (Claude Code local scope + project opencode.json).

**Why:** decided 2026-12-07. Every enabled server's tool list and instructions go into every session's and every subagent's prompt (~10k tokens for all of them), and the user wants to save those tokens.

**How to apply:** new MCP servers get a `myHome.mcp.servers.<name>` entry, never a user-scope `~/.claude.json` entry or a global `programs.opencode.settings.mcp` entry.
