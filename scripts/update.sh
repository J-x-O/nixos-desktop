#!/usr/bin/env bash
# Updates every pin in this config:
#   - flake inputs (nixpkgs, home-manager, ... and the plain source repos) via `nix flake update`
#   - GitHub release AppImages, which can't be flake inputs (their file names carry the version):
#     the craft apps (modules/software/craft/sources.json) and bb (modules/software/bb.json)
# usage: scripts/update.sh [--switch]   (without --switch: review `git diff`, then rebuild yourself)
set -euo pipefail
root=$(realpath "$(dirname "$(readlink -f "$0")")/..")
cd "$root"

echo "== flake inputs"
nix flake update

echo "== craft apps"
modules/software/craft/update.sh

echo "== bb"
if pin=$(scripts/release-pin.sh get-bb/bb 'bb-{version}-x86_64.AppImage' desktop-v); then
  printf '%s\n' "$pin" > modules/software/bb.json
fi
jq -r .version modules/software/bb.json

echo "== changes"
git add -A   # flakes only see files git knows about
git diff --cached --stat

if [ "${1:-}" = --switch ]; then
  sudo nixos-rebuild switch --flake "$root#$(hostname)"
fi
