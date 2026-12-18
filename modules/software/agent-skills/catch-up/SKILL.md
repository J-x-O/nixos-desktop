---
name: catch-up
description: Trigger this if the user says 'catch up' or 'catch me up'. Gets the user back into an old thread or worker branch, or drops it if the work is no longer needed.
---

# Catch Up

Get the user back into flow on an old thread with minimal cognitive load, or
clear it out if the work is no longer needed.

The unit of work is the thread's **`wip/<topic>` branch and its worktree**.
The base is the **local default branch** (`main`, or what AGENTS.md names).
Most of the user's repos have no remote. If this one has a GitHub remote and
the thread has a PR, see "GitHub repos" at the end.

A "catch up" request authorizes: rebasing this thread's own branch locally,
archiving and deleting this thread's own branch and worktree on DROP,
stopping processes this task started, and settling the thread. It never
authorizes pushing, and never touches other branches or worktrees.

## 0. Gather (read-only, cheap)

Read these before judging anything. Do not start subagents or workers.

- The thread's branch and worktree: `git worktree list`, `git log --oneline main..wip/<topic>`,
  `git status --short` in the worktree (uncommitted edits?).
- The newest matching handoff in `.agent-memory/handoffs/`, if any.
- The decision log: `<worktree>/decisions.tsv` and `.audit/<topic>.tsv` in the
  main checkout. Read the last rows. A `stopped` row names the next step; `WIP:`
  commits mark interrupted work.
- `git log --oneline <merge-base>..main` for what landed on main since the branch forked.

Treat the handoff, the log and any worker's "done" report as claims, not proof.
Check them against the code and the commits.

## 1. Check if the work is still needed

- Is the branch already merged (`git branch --merged main`) or empty?
- Does the problem still exist on main (not fixed, removed, or made obsolete by
  newer architecture)?
- Did another `wip/` branch already land the same thing, or is one further along?
- Is it still significant enough to deserve the user's attention?

Choose **DROP** only when the evidence is clear. Choose **CONTINUE** when the
work is still needed or when dropping is a borderline call.

## 2A. DROP: archive, clean up, settle

1. **Archive:** If the branch has commits not on main, tag its head
   (`git tag archive/<topic>-<YYYY-MM-DD> wip/<topic>`) so nothing is lost.
2. **Remove:** If the worktree has uncommitted edits, stop and ask; never
   discard them. Otherwise `git worktree remove <path>` and
   `git branch -D wip/<topic>`.
3. **Clean up:** Stop task-started processes and resources (dev servers,
   game instances, watchers, temp databases) strictly by recorded handle
   (task ID, or a PID after checking its command line). Never by port,
   process name, or pattern. Leave shared data and anything you can't tie to
   this task untouched, and say so.
4. **Log:** If a decision log exists for this topic, append a row with phase
   `catch-up`, decision `dropped`, the reason, and the archive tag as evidence
   (`bash ~/.claude/skills/show-me-your-work/scripts/log.sh`).
5. **Settle:** In T3 Code, if every step succeeded, call `t3_thread_organize`
   with `settle` as your last tool call. Then post a brief receipt: why
   dropped, archive tag, what was cleaned up, anything left alone. On any
   failure, report the blocker and leave the thread unsettled.

## 2B. CONTINUE: modernize and ELI5

1. **Check drift:** Look at what landed on main since the fork for conceptual
   conflicts: changed APIs or invariants, deleted or moved paths, a second way
   of doing the same thing. A clean rebase does not prove the work still fits.
   If the goal still holds but the implementation no longer fits, stop before
   rebasing and describe the smallest credible rewrite in the ELI5.
2. **Rebase:** Otherwise rebase the branch onto main. Use a disposable
   worktree if the branch's worktree has uncommitted edits, and leave those
   edits untouched. Check intent with `git range-diff`.
3. **Check:** Run the project's check command from AGENTS.md for the touched
   area. Re-verify the claims from step 0 that matter (does the thing the log
   calls "done" actually work?).
4. **Log:** Append a `catch-up` row (rebased onto which main SHA, check result).
5. **Do not merge and do not start workers here.** If the branch is reviewed
   and green, the next step is "merge" (the user allows merging reviewed
   `wip/` branches). If work remains, the next step is a brief, routed via the
   `dispatch` skill.
6. **ELI5:** Leave the thread unsettled and summarize in plain words so the
   user can scan it in 15 seconds (no commit logs or diff play-by-play):
   - **What this is:** one sentence on the problem and why it still matters.
   - **Where it's at:** branch, what's built, rebase/rework status, check result.
   - **What's left:** 1–3 bullets on actual blockers or remaining work.
   - **Next step:** one concrete action or single decision, recommendation
     first, answerable with a short reply.

## GitHub repos

Only when the repo has a remote and the thread owns a PR:

- `git fetch origin` and use `origin/<default>` as the base.
- Check the PR's live state with `gh pr view` (needs an authenticated `gh`; if
  it isn't, say so and continue with local state only).
- DROP may close this thread's own PR with a one-line reason. Never close or
  comment on anyone else's PR.
- CONTINUE: rebase locally, but **ask before pushing** (`--force-with-lease`
  against the pre-rebase head SHA once approved).
