#!/usr/bin/env bash
# Upload the six guardians (1 Model + 3 Animations each) and the six buried card packs (1 Model each)
# with the unitpipe importer. Skips names that are already in out/upload/manifest.json, so it can be restarted.
# Run from the repo root: bash blender/guardians/upload_all.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
OUT="$HERE/out"
UP="$OUT/upload"
mkdir -p "$UP"
cd "$ROOT"

has() {
  [ -f "$UP/manifest.json" ] && node -e "const m=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')); process.exit(m.units && m.units[process.argv[2]] ? 0 : 1)" "$UP/manifest.json" "$1"
}

for i in 1 2 3 4 5 6; do
  if has "g$i"; then echo "skip g$i (already uploaded)"; continue; fi
  echo "=== guardian g$i ==="
  node tools/unitpipe/import_unit.mjs --glb "$OUT/g$i/g$i.glb" --clips "$OUT/g$i/g$i.clips.json" --name "g$i" --out "$UP"
done

for i in 1 2 3 4 5 6; do
  if has "p$i"; then echo "skip p$i (already uploaded)"; continue; fi
  echo "=== pack p$i ==="
  node tools/unitpipe/import_unit.mjs --glb "$OUT/packs/p$i/p$i.glb" --clips "$OUT/packs/p$i/p$i.clips.json" --name "p$i" --out "$UP" --static
done

echo "UPLOAD_ALL_DONE"
