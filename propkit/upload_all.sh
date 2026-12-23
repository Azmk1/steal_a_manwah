#!/usr/bin/env bash
# Upload the 5 static props (1 Model each) and the 3 helper NPCs (1 Model + idle/walk Animations each)
# with tools/unitpipe/import_unit.mjs. Skips names that are already in out/upload/manifest.json, so it
# can be restarted. Needs ROBLOX_API_KEY + ROBLOX_UNIVERSE_ID (group 5809182 is read from the universe).
# Run from the repo root: bash propkit/upload_all.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OUT="$HERE/out"
UP="$OUT/upload"
mkdir -p "$UP"
cd "$ROOT"

has() {
  [ -f "$UP/manifest.json" ] && node -e "const m=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')); process.exit(m.units && m.units[process.argv[2]] ? 0 : 1)" "$UP/manifest.json" "$1"
}

for p in treadmill rebirth_altar upgrade_board lamp_post manhwa_stall; do
  if has "$p"; then echo "skip $p (already uploaded)"; continue; fi
  echo "=== prop $p ==="
  node tools/unitpipe/import_unit.mjs --glb "$OUT/$p/$p.glb" --clips "$OUT/$p/$p.clips.json" --name "$p" --out "$UP" --static
done

for h in helper_intern helper_editor helper_producer; do
  if has "$h"; then echo "skip $h (already uploaded)"; continue; fi
  echo "=== helper $h ==="
  node tools/unitpipe/import_unit.mjs --glb "$OUT/helpers/$h/$h.glb" --clips "$OUT/helpers/$h/$h.clips.json" --name "$h" --out "$UP"
done

echo "UPLOAD_ALL_DONE"
