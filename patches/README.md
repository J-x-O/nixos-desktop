# patches

Everything we change in illogical-impulse lives here as plain `git format-patch` files,
applied at build time by `modules/software/hyprland.nix` (`applyPatches`). No fork.

| dir | applied to | flake input |
| --- | --- | --- |
| `illogical-flake/` | soymou's home-manager module (the nix glue) | `illogical-flake`, pinned (upstream is unmaintained) |
| `dots-hyprland/NN-*/` | end-4's dotfiles (QML, Lua, scripts) | `dots-hyprland`, moves with `nix flake update` |

Order: every `*.patch` below a dir, sorted by path, so `01-fixes/0001-…` comes before
`02-…/0001-…`. Each commit message says what broke, and **Drop when:** names the upstream
change that makes the patch obsolete.

`dots-hyprland/01-fixes` and `02-end4pc-fixes` are taken from
[LeeKrane/nixos-dotfiles](https://github.com/LeeKrane/nixos-dotfiles) (`patches/ii/`),
partly backports of [pctrade/end4-pC](https://github.com/pctrade/end4-pC). GPL-3 like
dots-hyprland itself (`dots-hyprland/LICENSE`). `03-ours` is ours.

## Change a series

The patch files are the source of truth; a clone is a throwaway workspace.

```sh
# dots-hyprland (for illogical-flake: soymou/illogical-flake at the pinned rev, patches/illogical-flake/)
rev=$(jq -r '.nodes."dots-hyprland".locked.rev' /etc/nixos/flake.lock)
git clone https://github.com/end-4/dots-hyprland /tmp/dots && cd /tmp/dots
git switch -c work "$rev"
for d in /etc/nixos/patches/dots-hyprland/*/; do git am -3 "$d"*.patch || break; done
# fix conflicts (git am --continue), add/edit/drop commits, then re-export one series, e.g. 03-ours:
rm /etc/nixos/patches/dots-hyprland/03-ours/*.patch
git format-patch --zero-commit --no-signature -o /etc/nixos/patches/dots-hyprland/03-ours <last commit of 02>..HEAD
```

A new series is a new `NN-name/` dir; nothing in nix changes. `git add patches` before a
rebuild: the flake only sees files git knows about.

After `nix flake update` moves `dots-hyprland`, a patch that no longer applies fails the
build and names the file: replay the series as above, or delete the patch if its
**Drop when** has happened.
