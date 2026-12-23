#!/usr/bin/env bash
# Upload the 55 standard-R15 unit models and 6 standard-R15 guardian models (Model only: the official
# Roblox R15 animations play on them) to group 5809182 with the unitpipe importer.
#   bash blender/tools/upload_r15.sh
# Restartable: names already in out/r15_units/manifest.json (or out/r15_guardians/manifest.json) are skipped.
# Needs ROBLOX_API_KEY in the environment.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT" || exit 1
LOG=/tmp/r15_upload.log
UNITS="$ROOT/blender/out/r15_units"
GUARDS="$ROOT/blender/out/r15_guardians"
mkdir -p "$UNITS" "$GUARDS"
echo "=== R15 upload start $(date +%T) ===" >> "$LOG"

has() { # manifest name
  [ -f "$1/manifest.json" ] && node -e "const m=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')); process.exit(m.units && m.units[process.argv[2]] ? 0 : 1)" "$1/manifest.json" "$2"
}

upload_one() { # kind id glb clips outdir extra...
  local id="$1" glb="$2" clips="$3" out="$4"; shift 4
  if has "$out" "$id"; then echo "SKIP $id (already uploaded)" >> "$LOG"; return 0; fi
  local t0; t0=$(date +%s)
  if node tools/unitpipe/import_unit.mjs --r15 --groupId 5809182 --glb "$glb" --clips "$clips" --name "$id" --out "$out" "$@" > "/tmp/up_r15_$id.log" 2>&1; then
    local mid; mid=$(node -e "const m=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')); console.log(m.units[process.argv[2]].modelAssetId)" "$out/manifest.json" "$id")
    echo "OK $id model=$mid secs=$(( $(date +%s) - t0 )) $(date +%T)" >> "$LOG"
  else
    echo "FAIL $id secs=$(( $(date +%s) - t0 )) $(date +%T)" >> "$LOG"
    tail -8 "/tmp/up_r15_$id.log" >> "$LOG"
  fi
}

for spec in "$ROOT"/blender/specs/*.json; do
  id=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["id"])' "$spec")
  upload_one "$id" "$ROOT/blender/units/$id/$id.glb" "$ROOT/blender/units/$id/$id.clips.json" "$UNITS" --kind unit --scale 1
done
for i in 1 2 3 4 5 6; do
  upload_one "g$i" "$ROOT/blender/guardians/out/g$i/g$i.glb" "$ROOT/blender/guardians/out/g$i/g$i.clips.json" "$GUARDS" --kind guardian --scale 1.4
done
echo "UPLOAD_R15_DONE $(date +%T)" >> "$LOG"
