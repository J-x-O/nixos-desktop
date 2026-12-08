#!/usr/bin/env bash
# Regenerates sources.json from the latest GitHub release of every craft app.
# usage: ./update.sh   (or scripts/update.sh for everything); apps without a matching release keep their pin
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
pin=../../../scripts/release-pin.sh

# owner/repo[:asset template]; see release-pin.sh for {name} / {version}
default_asset='{name}-{version}-linux-x86_64.AppImage'
repos=(
  storytold/photocraft storytold/vectorcraft storytold/filmcraft storytold/lightcraft
  storytold/pdfcraft storytold/effectcraft storytold/designcraft storytold/figcraft
  storytold/wordcraft storytold/soundcraft storytold/deckcraft storytold/cadcraft
  storytold/gridcraft tangency-labs/solidcraft tangency-labs/fieldcraft tangency-labs/pcbcraft
  UCSLabs/mailcraft
  'Jorgen-VikingGod/MergeCraft:{name}_{version}_x86_64.AppImage'
)

new=$(cat sources.json)
for spec in "${repos[@]}"; do
  repo=${spec%%:*}
  asset=$default_asset
  [[ $spec == *:* ]] && asset=${spec#*:}
  name=${repo#*/}; name=${name,,}
  if entry=$("$pin" "$repo" "$asset"); then
    new=$(jq --arg n "$name" --argjson e "$entry" '.[$n] = $e' <<<"$new")
  fi
done
printf '%s\n' "$new" > sources.json

jq -r 'to_entries[] | "\(.key)\t\(.value.version)"' sources.json | column -t
