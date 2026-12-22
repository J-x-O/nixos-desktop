---
name: claude-proxy
description: `claude` goes through CLIProxyAPI on the homeserver (modules/software/claude-proxy.nix); what that costs and what goes stale
type: project
---

Since 2026-12-23 `claude` (terminal and T3 Code) is a wrapper that sends requests to CLIProxyAPI at llm.home.jesco.dev, with its key in the vault (see [[vault-keyring]]). `claude-direct` is the plain CLI.

**Why:** the operator wants several Claude subscriptions pooled behind one address.

**How to apply:**
- claude.ai connectors (Notion, Drive, Docs) are off in proxied sessions; use `claude-direct` for them.
- Two proxied test runs on 2026-12-23 emitted no rate-limit events, so the dispatch skill's `claude-usage.sh` probably goes stale. Its `age` rises; ask the operator for the numbers then.
- Never let background `claude` starts open the vault dialog: T3 Code probes with `--no-session-persistence`.
