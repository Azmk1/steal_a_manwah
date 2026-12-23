#!/usr/bin/env bash
# Upload the six zone landmark models (1 static Model each) with tools/unitpipe/import_unit.mjs
# to group 5809182. Skips names that are already in out/upload/manifest.json, so it can be restarted.
# Needs ROBLOX_API_KEY (and ROBLOX_UNIVERSE_ID is not required when --groupId is passed).
# Run from the repo root: bash landmarks/upload_all.sh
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

for z in p1 p2 p3 p4 p5 p6; do
  name="landmark_${z}"
  if [ ! -f "$OUT/$z/$z.glb" ]; then echo "missing $OUT/$z/$z.glb - run landmarks/build_landmark.py first"; exit 1; fi
  if has "$name"; then echo "skip $name (already uploaded)"; continue; fi
  echo "=== landmark $z ($name) ==="
  node tools/unitpipe/import_unit.mjs --glb "$OUT/$z/$z.glb" --clips "$OUT/$z/$z.clips.json" \
      --name "$name" --out "$UP" --groupId "$GROUP" --static
done

echo "UPLOAD_ALL_DONE"
