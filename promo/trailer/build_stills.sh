#!/usr/bin/env bash
# Build the models used in the trailer with the existing unit / guardian / pack builders (no upload,
# no place changes) and render transparent 800x800 stills into promo/trailer/stills/.
# Run from the repo root after `bash blender/install_blender.sh`:
#   bash promo/trailer/build_stills.sh
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"
B=blender/blender
STILLS=promo/trailer/stills
mkdir -p "$STILLS"

UNITS="p6-09 p2-09 p1-01 p1-04 p1-06 p1-08 p1-09 p2-04 p2-08 p3-01 p3-07 p3-09 p4-09 p6-02"
GUARDIANS="g1 g3 g6"

for u in $UNITS; do
  $B --background --factory-startup --python-exit-code 1 --python blender/build_unit.py -- \
      --spec "blender/specs/$u.json" --no-render >/dev/null
done
for g in $GUARDIANS; do
  $B --background --factory-startup --python-exit-code 1 --python blender/guardians/build_guardian.py -- \
      --spec "blender/guardians/specs/$g.json" --no-render --previews /tmp/sam_trailer_previews >/dev/null
done
$B --background --factory-startup --python-exit-code 1 --python blender/guardians/build_pack.py -- \
    --spec blender/guardians/pack_specs/p6.json --no-render >/dev/null

still() {  # still <blend> <name> <clip> <frame>
  $B --background --factory-startup --python-exit-code 1 --python promo/trailer/render_still.py -- \
      --blend "$1" --out "$STILLS/$2.png" --clip "$3" --frame "$4" --res 800x800 --samples 24 >/dev/null
  echo "still $2"
}

still blender/guardians/out/packs/p6/p6.blend pack_p6 idle 0
still blender/units/p6-09/p6-09.blend p6-09_run run 4
still blender/units/p6-09/p6-09.blend p6-09_idle idle 8
still blender/units/p2-09/p2-09.blend p2-09_idle idle 8
still blender/guardians/out/g6/g6.blend g6_run run 4
still blender/guardians/out/g6/g6.blend g6_idle idle 8
still blender/guardians/out/g1/g1.blend g1_idle idle 8
still blender/guardians/out/g3/g3.blend g3_idle idle 8
for u in p1-01 p1-04 p1-06 p1-08 p1-09 p2-04 p2-08 p3-01 p3-07 p3-09 p4-09 p6-02; do
  still "blender/units/$u/$u.blend" "${u}_run" run 4
done
echo "ALL_STILLS_DONE"
