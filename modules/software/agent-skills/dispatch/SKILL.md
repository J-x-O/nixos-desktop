---
name: dispatch
description: Decide whether and where to start, resume or stop a worker agent under the Claude Pro usage window and the API budget. Use before spawning or resuming any subagent or worker, after a usage-limit stop, and when planning parallel work.
---

# Dispatch

The limit is the Claude Pro 5-hour window, plus a weekly window. Parallel Claude workers do not get more work done in a window. They use it up faster and then all stop at once with half-finished work. Pay-per-token models (OpenCode) have no window, only a cost.

So this skill does three things: route work by how it is paid for, start a Claude worker only when measured usage allows it, and make every worker safe to stop.

Project files (AGENTS.md, `.agent-memory/`) hold the specifics: pinned worker agents, launch commands, the check command. Follow them. This skill sets the policy around them.

## 1. Route by billing

| Work | Where |
|---|---|
| Orchestration, design decisions, briefs, review, merges | The Claude session the operator talks to |
| Hard work that needs Claude quality | One Claude worker at a time, pinned to Sonnet (Haiku for read-only audits). Never an unpinned subagent: it inherits the orchestrator's model. |
| Mechanical, scoped or parallel work | OpenCode workers on `deepseek/deepseek-flash`, each with a dollar cap in its brief (default $1) |

Run Claude workers in parallel only when the operator asks for speed over budget.

## 2. Gate every Claude start on measured usage

Before you start or resume a Claude worker, run:

```
bash ~/.claude/skills/dispatch/scripts/claude-usage.sh
```

It prints `5h=<used %> 5h_resets=<time> 7d=<used %> age=<minutes>`, or `unknown`.

Start the worker only if `5h + estimate + 15 <= 100` and `7d <= 90`. The 15 points are the reserve for the orchestrator to review, merge and write a handoff.

Starting estimates for one worker task, in points of the 5-hour window:

| Worker | Small task | Large task |
|---|---|---|
| Haiku | 3 | 8 |
| Sonnet | 10 | 25 |
| Opus | 25 | 60 |

Calibrate them. Log the usage before and after each worker as a `dispatch` row in the decision log. Keep the corrected numbers per project in `.agent-memory/dispatch-calibration.md`.

If the gate says no, send the task to an OpenCode worker, or queue it. To queue it, write the brief, and note "start after <5h_resets>". If the session can schedule a wakeup, schedule one for 5 minutes after the reset.

If the script prints `unknown`, or `age` is over 30, ask the operator for the numbers in `/usage`. Do not guess.

After a reset, resume queued workers one at a time. Re-run the gate between starts.

For OpenCode cost, run `bash ~/.claude/skills/dispatch/scripts/opencode-cost.sh` (today, this month, recent sessions) or `... opencode-cost.sh <title>` for one worker. Stop a worker that passes its cap. Stop dispatching to OpenCode when the month passes $25.

## 3. Make every worker safe to stop

Every brief, for any model or harness, contains these lines:

1. Work on branch `wip/<topic>` in your own worktree. Touch only these files: <allow-list>.
2. Split the task into units that each end in a state you can check. After each unit, run <check command>, commit, and add a row to `<worktree>/.audit/<topic>.tsv` (git-ignored) with `bash ~/.claude/skills/show-me-your-work/scripts/log.sh`.
3. If you hit a usage limit, rate limit or cost cap, commit what you have with the prefix `WIP:`. Then log a row with phase `stopped` and the next step in plain words. Never leave uncommitted work.
4. A compile error or lint failure is not a reason to stop. Fix it, or log it as `blocked` with the error.
5. When done, report which checks ran and their results. Report anything you did not verify as not verified.

To resume a stopped worker, give a new worker the same brief and add: "Read the last 10 rows of .audit/<topic>.tsv and `git log main..HEAD` first. Continue from the `stopped` row." Do not re-run units that are already committed.

## 4. Before the window runs out

When `5h` passes 85 and work is still open, stop starting workers. Merge what is green, then write a handoff with the `handoff` skill so OpenCode or Codex can continue.
