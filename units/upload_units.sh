#!/usr/bin/env bash
# Upload the silhouette pack GLBs as R15 Model assets (group 5809182) with the repo importer.
# Restartable: skips cards that already have an entry in units/upload/manifest.json.
#   bash units/upload_units.sh [--only p1-09,p6-09] [--limit N]
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/units/upload"
LOG="$ROOT/units/upload.log"
ONLY=""
LIMIT=0
while [ $# -gt 0 ]; do
  case "$1" in
    --only) ONLY="$2"; shift 2 ;;
    --limit) LIMIT="$2"; shift 2 ;;
    *) echo "unknown arg $1"; exit 1 ;;
  esac
done
mkdir -p "$OUT"
cd "$ROOT"
python3 - "$OUT" "$ONLY" "$LIMIT" <<'PY' > "$ROOT/units/upload_queue.txt"
import json, sys
out, only, limit = sys.argv[1], sys.argv[2], int(sys.argv[3])
des = json.load(open("units/designs.json"))["cards"]
want = set(x for x in only.split(",") if x)
done = set()
try:
    done = set(json.load(open(f"{out}/manifest.json")).get("units", {}).keys())
except Exception:
    pass
queue = [c["id"] for c in des if (not want or c["id"] in want) and c["id"] not in done]
if limit:
    queue = queue[:limit]
print("\n".join(queue))
PY
N=$(grep -c . "$ROOT/units/upload_queue.txt" || true)
echo "upload queue: $N card(s)"
i=0
while read -r card; do
  [ -z "$card" ] && continue
  i=$((i+1))
  echo "== [$i/$N] $card $(date -u +%H:%M:%S)"
  node tools/unitpipe/import_unit.mjs --r15 --glb "units/models/$card/$card.glb" \
    --clips "units/models/$card/$card.clips.json" --name "$card" --out "$OUT" --groupId 5809182 \
    >> "$LOG" 2>&1 || { echo "UPLOAD FAILED: $card (see units/upload.log)"; exit 1; }
  grep -E "^DONE " "$LOG" | tail -1
done < "$ROOT/units/upload_queue.txt"
echo "UPLOAD QUEUE DONE: $i card(s)"
