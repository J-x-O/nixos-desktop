#!/usr/bin/env bash
# Regenerates sources.json from the latest GitHub release of every craft app.
# usage: ./update.sh   (then rebuild)
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

repos=(
  storytold/photocraft storytold/vectorcraft storytold/filmcraft storytold/lightcraft
  storytold/pdfcraft storytold/effectcraft storytold/designcraft storytold/figcraft
  storytold/wordcraft storytold/soundcraft storytold/deckcraft storytold/cadcraft
  storytold/gridcraft tangency-labs/solidcraft tangency-labs/fieldcraft tangency-labs/pcbcraft
)

for repo in "${repos[@]}"; do
  name="${repo#*/}"
  if ! release_json=$(curl -sSL ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
    "https://api.github.com/repos/$repo/releases/latest"); then
    echo "WARN: curl failed for $repo" >&2
    continue
  fi

  entry=$(printf '%s\n' "$release_json" | jq -c --arg name "$name" '
    if .tag_name == null then
      empty
    else
      (.tag_name | ltrimstr("v")) as $version
      | ([.assets[] | select(.name == "\($name)-\($version)-linux-x86_64.AppImage")] | first) as $asset
      | if $asset == null then
          empty
        else
          {
            ($name): {
              version: $version,
              url: $asset.browser_download_url,
              digest: ($asset.digest // "")
            }
          }
        end
    end')

  if [ -z "$entry" ]; then
    echo "WARN: no matching asset/release for $repo" >&2
    continue
  fi

  printf '%s\n' "$entry"
done | jq -s 'if length == 0 then {} else add end' > sources.json.tmp

# github publishes hex sha256 digests, nix wants SRI
jq -r 'to_entries[] | "\(.key) \(.value.digest | ltrimstr("sha256:"))"' sources.json.tmp |
  while read -r name hex; do
    printf '%s %s\n' "$name" "$(nix hash convert --hash-algo sha256 --to sri "$hex")"
  done | jq -R -s 'split("\n") | map(select(. != "") | split(" ") | { (.[0]): .[1] }) | add' > hashes.json.tmp

jq --slurpfile h hashes.json.tmp '
  with_entries(.value = { version: .value.version, url: .value.url, hash: $h[0][.key] })' \
  sources.json.tmp > sources.json
rm sources.json.tmp hashes.json.tmp

jq -r 'to_entries[] | "\(.key)\t\(.value.version)"' sources.json | column -t
