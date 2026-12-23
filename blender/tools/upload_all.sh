#!/usr/bin/env bash
# Upload every spec's GLB + clips JSON sequentially (one import at a time: manifest.json is
# read-modify-write). Units already present in game/tools/unitpipe/out/manifest.json are skipped,
# so the script can be restarted after a failure or a timeout.
#   bash blender/tools/upload_all.sh [spec.json ...]
# Needs ROBLOX_API_KEY and ROBLOX_UNIVERSE_ID in the environment.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT/game" || exit 1
LOG="$ROOT/upload.log"
: > "$LOG"
SPECS=("$@")
if [ "${#SPECS[@]}" -eq 0 ]; then SPECS=("$ROOT"/specs/*.json); fi
for f in "${SPECS[@]}"; do
  id=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("id") or "unit")' "$f")
  if python3 - "$id" <<'EOF' 2>/dev/null
import json, sys
m = json.load(open('tools/unitpipe/out/manifest.json'))
sys.exit(0 if sys.argv[1] in m.get('units', {}) else 1)
EOF
  then echo "SKIP $id (already in manifest) $(date +%T)" >> "$LOG"; continue; fi
  t0=$(date +%s)
  if node tools/unitpipe/import_unit.mjs --glb "$ROOT/units/$id/$id.glb" --clips "$ROOT/units/$id/$id.clips.json" --name "$id" > "/tmp/up_$id.log" 2>&1; then
    mid=$(python3 -c "import json; m=json.load(open('tools/unitpipe/out/manifest.json')); print(m['units']['$id']['modelAssetId'])")
    echo "OK $id model=$mid secs=$(( $(date +%s) - t0 )) $(date +%T)" >> "$LOG"
  else
    echo "FAIL $id secs=$(( $(date +%s) - t0 )) $(date +%T)" >> "$LOG"
    tail -6 "/tmp/up_$id.log" >> "$LOG"
  fi
done
echo "UPLOAD_LOOP_DONE $(date +%T)" >> "$LOG"
