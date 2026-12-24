#!/usr/bin/env bash
# Upload the six guardian silhouette GLBs as standard-R15 Model assets (group 5809182).
# Restartable: skips guardians that already have an entry in guardians/upload/manifest.json.
#   bash guardians/upload_guardians.sh [--only g1,g6]
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/guardians/upload"
LOG="$ROOT/guardians/upload.log"
ONLY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --only) ONLY="$2"; shift 2 ;;
    *) echo "unknown arg $1"; exit 1 ;;
  esac
done
mkdir -p "$OUT"
cd "$ROOT"
python3 - "$OUT" "$ONLY" <<'PY' > "$ROOT/guardians/upload_queue.txt"
import json, sys
out, only = sys.argv[1], sys.argv[2]
des = json.load(open("guardians/designs.json"))["guardians"]
want = set(x for x in only.split(",") if x)
done = set()
try:
    done = set(json.load(open(f"{out}/manifest.json")).get("units", {}).keys())
except Exception:
    pass
for g in des:
    if (not want or g["id"] in want) and g["id"] not in done:
        print(g["id"], g["scale"], g["name"].replace(" ", "_"))
PY
N=$(grep -c . "$ROOT/guardians/upload_queue.txt" || true)
echo "upload queue: $N guardian(s)"
i=0
while read -r gid scale name; do
  [ -z "$gid" ] && continue
  i=$((i+1))
  echo "== [$i/$N] $gid $name scale=$scale $(date -u +%H:%M:%S)"
  node tools/unitpipe/import_unit.mjs --r15 --kind guardian --scale "$scale" \
    --glb "guardians/models/$gid/$gid.glb" --clips "guardians/models/$gid/$gid.clips.json" \
    --name "$gid" --out "$OUT" --groupId 5809182 >> "$LOG" 2>&1 \
    || { echo "UPLOAD FAILED: $gid (see guardians/upload.log)"; tail -20 "$LOG"; exit 1; }
  grep -E "^DONE " "$LOG" | tail -1
done < "$ROOT/guardians/upload_queue.txt"
echo "UPLOAD QUEUE DONE: $i guardian(s)"
