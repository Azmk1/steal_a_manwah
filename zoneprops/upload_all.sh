#!/usr/bin/env bash
# Upload the zone prop models (1 static Model each) with tools/unitpipe/import_unit.mjs to group 5809182.
# Skips names already in out/upload/manifest.json, so it can be restarted. Needs ROBLOX_API_KEY.
# Run from the repo root:
#   bash zoneprops/upload_all.sh                 # all 27 models
#   bash zoneprops/upload_all.sh bin_p1 ...      # only the named models
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OUT="$HERE/out"
UP="$OUT/upload"
GROUP="5809182"
mkdir -p "$UP"
cd "$ROOT"

has() {
  [ -f "$UP/manifest.json" ] && node -e "const m=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')); process.exit(m.units && m.units[process.argv[2]] ? 0 : 1)" "$UP/manifest.json" "$1"
}

if [ "$#" -gt 0 ]; then
  IDS=("$@")
else
  IDS=()
  for f in "$HERE"/specs/*.json; do IDS+=("$(basename "$f" .json)"); done
fi

for id in "${IDS[@]}"; do
  if [ ! -f "$OUT/$id/$id.glb" ]; then echo "missing $OUT/$id/$id.glb - run zoneprops/build_zoneprop.py first"; exit 1; fi
  if has "$id"; then echo "skip $id (already uploaded)"; continue; fi
  echo "=== zoneprop $id ==="
  node tools/unitpipe/import_unit.mjs --glb "$OUT/$id/$id.glb" --clips "$OUT/$id/$id.clips.json" \
      --name "$id" --out "$UP" --groupId "$GROUP" --static
done

echo "UPLOAD_ALL_DONE"
