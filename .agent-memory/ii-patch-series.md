---
name: ii-patch-series
description: illogical-impulse is patched from /etc/nixos/patches (no fork); origin of the patches and open follow-ups
type: project
---

Since 2026-12-18 illogical-impulse = soymou/illogical-flake (pinned, unmaintained, flake=false) + end-4/dots-hyprland (moves with flake update), both patched at build time from `patches/` (see patches/README.md). The fork J-x-O/illogical-flake (branch better_dev, 45ce39b) is obsolete and can be archived.

**Why:** the user lost track of the fork's 11 commits; one patch file per fix with a "Drop when" line keeps the delta small and visible. Model: LeeKrane/nixos-dotfiles (patches/ii, docs/II-INTEGRATION.md); dots-hyprland/01-fixes and 02-end4pc-fixes are copied from there (GPL-3).

**How to apply:** change illogical-impulse only by adding/editing patches, never by sed in nix or a fork. Not taken from LeeKrane: their 02-end4pc 0002 (GPU lspci) and 0007 (thumbnail dir), which need their settings series.

Follow-ups the user liked (2026-12-18): weekly update PR via GitHub Actions + eval CI; ~/.config/illogical-impulse symlinked into hosts/<host>/ so settings are versioned; maybe patch out the left sidebar (unused) or hook it to T3 Code (low priority).
