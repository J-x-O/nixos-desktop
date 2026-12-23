# Shared agent skills

Linked into `~/.claude/skills/` (Claude Code, opencode) and `~/.agents/skills/` (Codex) by `../agent-memory.nix`.
Picked 2026-12-15 from an audit of the operator's agent usage (budget: Claude Pro + about $30/month API).

| Skill | Source | Changes |
|---|---|---|
| grilling, grill-me, handoff, diagnosing-bugs | mattpocock/skills @ 4cf254e (MIT, LICENSE-mattpocock) | handoff writes to `.agent-memory/handoffs/`; grill-me works without a Skill tool |
| correct, unslop, show-me-your-work, create-verification-skill, principle-guard-the-context-window, principle-prove-it-works, principle-sequence-verifiable-units, principle-make-operations-idempotent | cursor/plugins pstack @ f99500f (MIT, LICENSE-pstack) | Cursor paths and tools replaced; cross-model review runs on deepseek-flash; principles can be loaded by the model; unslop has a German section |
| dispatch | own | Replaces the slot budget: route by billing, gate Claude workers on measured usage, stoppable workers |
| catch-up | t3dotgg/tstack @ b4260d8 (MIT, LICENSE-tstack) | Works on local `wip/` branches and worktrees instead of GitHub PRs; reads handoffs and decision logs; DROP archives to a tag; never pushes without asking; GitHub path kept as fallback; no teammate comments |
| screenshot | own | Run GUI apps on the hidden monitor (`../agent-offscreen.nix`), never on the operator's screens |

To add a skill: put its folder here, `git add` it (flakes ignore untracked files), and rebuild.
