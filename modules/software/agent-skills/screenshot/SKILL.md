---
name: screenshot
description: "Run or look at a GUI app without it appearing on the operator's screens. Use BEFORE starting any program that opens a window: screenshots, visual checks, driving an app from a script, checking that an app starts, games and nested compositors too. Covers agent-offscreen (hidden monitor) and when to use browser tools instead."
---

# Screenshot: run GUI apps out of sight

Never start a window on the operator's screens. That includes windows opened by a script, a test or `cargo run`, and runs where you need no picture at all.

```bash
agent-offscreen run --for 5m <cmd>         # start it hidden; killed after the time given (default 60s)
agent-offscreen windows                    # what is open there: address, class, title
agent-offscreen shot <file.png> [match]    # picture of one window, or of the whole monitor
agent-offscreen stop                       # when done; closes every window on it
```

1. If the app has its own way to make a picture or run without a window (`--screenshot`, `--headless`, an export), prefer that. If it still opens a window for it, run it through `agent-offscreen`.
2. Start every app through `run`, also a restart or a second copy. A program started from the shell directly lands on the operator's screens.
3. `run` prints no output of the command. Put output in a file from a small script, and poll that file with a time limit.
4. After the first `run`, check with `agent-offscreen windows` that the window is there. If it isn't, stop and find out why before you run anything again.
5. The hidden monitor is shared: `stop` also closes other agents' windows. If `windows` lists ones that aren't yours, let yours end by `--for` or close them from the app instead. Never use `remove`.
6. Do the check in as few runs as you can, and script several checks into one run.
7. Look at a picture only when text can't answer the question, and scale it down first.

Browser pages go through the preview or browser tools, not through this.
If `agent-offscreen` fails, stop and ask. Don't fall back to a visible window.
