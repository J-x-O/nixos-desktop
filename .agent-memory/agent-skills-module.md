---
name: agent-skills-module
description: Global agent skills + dispatch policy live in modules/software/agent-skills/ and agent-memory.nix; linked to ~/.claude/skills and ~/.agents/skills
type: project
---

On 2026-12-15 the operator picked 13 skills (mattpocock + pstack picks, plus an own `dispatch` skill) after an audit of their agent usage. They live in `modules/software/agent-skills/` (provenance in its README.md) and `agent-memory.nix` links each folder into `~/.claude/skills/` (Claude Code, opencode) and `~/.agents/skills/` (Codex), and writes the same global text to `~/.claude/CLAUDE.md`, `~/.config/opencode/AGENTS.md` and `~/.codex/AGENTS.md`.

**Why:** one declarative place for both PCs and all three harnesses; the `dispatch` skill replaced the per-project slot budget (usage-gated Claude starts, parallel work on deepseek-flash, stoppable workers).
**How to apply:** new skill folders must be `git add`ed before a rebuild (flakes ignore untracked files). Keep skills harness-neutral (no Cursor/Claude-only tool names).

**2026-12-15 memory rules added (operator):** rule 8 (worktrees use the main checkout's `.agent-memory/`), rule 9 (prune the index past 40 entries; delete memories a check enforces), and an "Operator preferences" list in the same global text (no push without asking, minimal image viewing, German design/legal copy, merge own reviewed wip/ branches). Agents never edit that list; they flag cross-project facts and the operator promotes them here.
