# Global agent instructions for Claude Code, opencode and Codex:
# - keep project memory inside the project (`.agent-memory/`), in one fixed layout;
# - run AI work under one dispatch policy (route by billing, gate Claude workers on measured usage);
# - install the shared skills from ./agent-skills (pstack + mattpocock picks, see README.md there).
# One text, written to all three tools' user-level instruction files.
{ vars, lib, ... }: let
  text = ''
    # Project memory (applies to every project)

    Keep persistent memory **inside the project you are working in**, so it syncs with the project.
    This replaces any built-in or default memory location (`~/.claude/projects/*/memory`,
    `~/.local/share/opencode`, ...). Do not write project memory there.

    Location: `<project root>/.agent-memory/`. The project root is the git root, or the working
    directory if there is no git repo. Create the folder on first use.

    Fixed layout:

    - `.agent-memory/MEMORY.md`: index only. One line per memory: `- [Title](file.md) — one-line hook`.
    - `.agent-memory/<kebab-case-slug>.md`: one fact per file.

    Memory file format:

    ```markdown
    ---
    name: <slug, same as the filename without .md>
    description: <one-line summary used to decide relevance>
    type: user | feedback | project | reference
    ---

    <the fact. For feedback and project, add **Why:** and **How to apply:** lines.>
    ```

    Rules:

    1. At the start of a task, read `.agent-memory/MEMORY.md` if it exists, then open only the memories that look relevant.
    2. Before writing, check for an existing memory on the topic and update it instead of duplicating.
    3. After adding, changing or deleting a memory, update `MEMORY.md` in the same step.
    4. Use absolute dates (YYYY-MM-DD), never "today" or "last week".
    5. Save only what the code and git history don't show: preferences, decisions and their reasons, pending TODOs, external references.
    6. Never store secrets, tokens or passwords.
    7. Personal facts about the user that apply across projects (`type: user`) go in the same folder; do not copy them into outward-facing text. When you save one, say in your reply that it looks cross-project, so the operator can add it to the Operator preferences below. That list is managed in the operator's NixOS config; never edit it yourself.
    8. In a git worktree, read and write memory in the main checkout, not the worktree: `$(git rev-parse --path-format=absolute --git-common-dir)/../.agent-memory/`. Worktrees lack uncommitted memory files, and anything written there is lost when the worktree is removed.
    9. Keep the index short. When `MEMORY.md` passes 40 entries, merge related memories and delete stale ones. Delete a memory once a check, lint or test enforces it.

    # Operator preferences (apply in every project)

    - Never push to a remote without asking first.
    - Keep image viewing to a minimum (screenshots, renders): images cost a lot of tokens. Look only when the task needs it.
    - Write design and legal copy in German, unless the project says otherwise.
    - You may merge your own reviewed `wip/` branches after the project's checks pass, without asking.
    - Never open a window on the operator's screens. Before starting anything with a GUI (screenshots, visual checks, driving an app from a script), follow the `screenshot` skill: `agent-offscreen run [--for 5m] <cmd>`, `agent-offscreen shot <file.png> [class-or-title]`, `agent-offscreen stop`. Every window goes through it, also second copies, restarts and runs without a picture. Browser pages go through the preview or browser tools instead. If `agent-offscreen` fails, stop and ask; don't fall back to a visible window.

    # How AI work is run (applies to every project)

    The binding limit is the Claude Pro 5-hour usage window. OpenCode models (deepseek/deepseek-flash, mistral) are pay-per-token, about $30 a month in total.

    1. Route by billing. Claude does orchestration, design, review and merges. Mechanical or parallel work goes to OpenCode workers. Run at most one Claude worker next to the orchestrator unless the operator asks for speed.
    2. Before starting or resuming any worker or subagent, follow the `dispatch` skill. It checks measured usage and decides where the work runs.
    3. Every worker must be safe to stop: its own `wip/` branch, a commit after each checked unit, a decision log row (`show-me-your-work`). Never leave uncommitted work.
    4. When switching harness or model mid-task, or when the window is nearly used up, write a handoff with the `handoff` skill.
    5. The project's AGENTS.md holds project specifics (pinned worker agents, launch and check commands) and wins over this section where they conflict.
  '';
  skillDir = ./agent-skills;
  skillNames = builtins.attrNames (lib.filterAttrs (_: type: type == "directory") (builtins.readDir skillDir));
  # Claude Code and opencode read ~/.claude/skills, Codex reads ~/.agents/skills.
  skillFiles = lib.listToAttrs (lib.concatMap (name: [
    { name = ".claude/skills/${name}"; value = { source = skillDir + "/${name}"; recursive = true; }; }
    { name = ".agents/skills/${name}"; value = { source = skillDir + "/${name}"; recursive = true; }; }
  ]) skillNames);
in {
  home-manager.users.${vars.username} = {
    home.file = skillFiles // {
      ".claude/CLAUDE.md".text = text;
      ".codex/AGENTS.md".text = text;
    };
    xdg.configFile."opencode/AGENTS.md".text = text;
  };
}
