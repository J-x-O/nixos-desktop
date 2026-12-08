#!/usr/bin/env bash
# Pins the newest GitHub release asset of a repo for fetchurl.
# usage: release-pin.sh <owner/repo> <asset template> [tag prefix]
#   template: {name} = lowercased repo name, {version} = tag without the prefix (default "v")
#   prints {"version": ..., "url": ..., "hash": "sha256-..."}; exits 1 if there's no such asset
set -euo pipefail
repo=$1 tpl=$2 prefix=${3:-v}
name=${repo#*/}; name=${name,,}

json=$(curl -fsSL ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
  "https://api.github.com/repos/$repo/releases/latest") || { echo "WARN: $repo: api request failed" >&2; exit 1; }

pin=$(jq -ce --arg name "$name" --arg tpl "$tpl" --arg prefix "$prefix" '
  (.tag_name // "" | ltrimstr($prefix)) as $version
  | ($tpl | gsub("\\{name\\}"; $name) | gsub("\\{version\\}"; $version)) as $file
  | [.assets[]? | select(.name == $file)] | first
  | select(. != null)
  | {version: $version, url: .browser_download_url, digest: (.digest // "")}
' <<<"$json") || { echo "WARN: $repo: no asset matching $tpl in the latest release" >&2; exit 1; }

# github publishes hex sha256 digests, nix wants SRI; older releases have none, so download then
hex=$(jq -r '.digest | ltrimstr("sha256:")' <<<"$pin")
if [ -n "$hex" ]; then
  hash=$(nix hash convert --hash-algo sha256 --to sri "$hex")
else
  hash=$(nix store prefetch-file --json "$(jq -r .url <<<"$pin")" | jq -r .hash)
fi
jq --arg hash "$hash" '{version, url, hash: $hash}' <<<"$pin"
