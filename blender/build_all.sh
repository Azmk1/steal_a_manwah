#!/usr/bin/env bash
# Build all unit specs (or the ones given). Add --upload to also run the Roblox importer.
#   bash blender/build_all.sh                      # all specs/*.json
#   bash blender/build_all.sh --upload             # build + upload each unit
#   bash blender/build_all.sh blender/specs/p4-09.json
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPLOAD=0
SPECS=()
for a in "$@"; do
  if [ "$a" = "--upload" ]; then UPLOAD=1; else SPECS+=("$a"); fi
done
if [ "${#SPECS[@]}" -eq 0 ]; then
  SPECS=("$ROOT"/specs/*.json)
fi
mkdir -p "$ROOT/units"
for spec in "${SPECS[@]}"; do
  id=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("id") or "unit")' "$spec")
  mkdir -p "$ROOT/units/$id"
  t0=$(date +%s)
  if ! "$ROOT/blender" --background --factory-startup --python-exit-code 1 \
      --python "$ROOT/build_unit.py" -- --spec "$spec" --out "$ROOT/units" \
      > "$ROOT/units/$id/build.log" 2>&1; then
    echo "BUILD FAILED: $id (see blender/units/$id/build.log)"
    tail -5 "$ROOT/units/$id/build.log"
    exit 1
  fi
  echo "built $id in $(( $(date +%s) - t0 ))s -> blender/units/$id/"
  if [ "$UPLOAD" = "1" ]; then
    ( cd "$ROOT/game" && node tools/unitpipe/import_unit.mjs \
        --glb "$ROOT/units/$id/$id.glb" --clips "$ROOT/units/$id/$id.clips.json" --name "$id" )
  fi
done
