---
name: handoff
description: Compact the current conversation into a handoff document for another agent to pick up.
argument-hint: "What will the next session be used for?"
disable-model-invocation: true
---

Write a handoff document summarising the current conversation so a fresh agent can continue the work. Save it to `.agent-memory/handoffs/<YYYY-MM-DD-HHMM>-<slug>.md` in the project root (the git root, else the working directory). Handoffs are working files, not memories: do not add them to `MEMORY.md`. Delete handoffs older than 14 days when you write a new one. Reply with the file path and a one-line prompt the operator can paste into the next agent (any harness: Claude Code, OpenCode, Codex).

Start the document with the date and time you wrote it, and tell the next agent that every claim was true then but may have moved on: check any state (branches, PRs, issues) before acting on it.

Include a "suggested skills" section in the document, naming which skills the next agent should call the Skill tool for.

Do not duplicate content already captured in other artifacts (specs, plans, ADRs, issues, commits, diffs). Reference them by path or URL instead.

Redact any sensitive information, such as API keys, passwords, or personally identifiable information.

If the user passed arguments, treat them as a description of what the next session will focus on and tailor the doc accordingly.
