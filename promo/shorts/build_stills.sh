#!/usr/bin/env bash
# Build the extra real-model stills used by the vertical shorts.
# The 20 stills already committed in promo/trailer/stills/ (built by
# `bash promo/trailer/build_stills.sh`) are reused as they are; this script only adds the
# 5 stills the shorts need beyond that set: three more guardians (g2, g4, g5) and the
# zone 5 / zone 2 heroes (p5-01, p5-09, p2-09 run).
# Run from the repo root after `bash blender/install_blender.sh`:
#   bash promo/shorts/build_stills.sh
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"
B=blender/blender
STILLS=promo/shorts/stills
mkdir -p "$STILLS"

# Make sure the shared trailer stills exist first (same pipeline, same render_still.py).
if [ ! -f promo/trailer/stills/pack_p6.png ] || [ ! -f promo/trailer/stills/g6_run.png ]; then
  bash promo/trailer/build_stills.sh
fi

for g in g2 g4 g5; do
  $B --background --factory-startup --python-exit-code 1 --python blender/guardians/build_guardian.py -- \
      --spec "blender/guardians/specs/$g.json" --no-render --previews /tmp/sam_short_previews >/dev/null
done
for u in p5-01 p5-09 p2-09; do
  $B --background --factory-startup --python-exit-code 1 --python blender/build_unit.py -- \
      --spec "blender/specs/$u.json" --no-render >/dev/null
done

still() {  # still <blend> <name> <clip> <frame>
  $B --background --factory-startup --python-exit-code 1 --python promo/trailer/render_still.py -- \
      --blend "$1" --out "$STILLS/$2.png" --clip "$3" --frame "$4" --res 800x800 --samples 24 >/dev/null
  echo "still $2"
}

still blender/guardians/out/g2/g2.blend g2_idle idle 8
still blender/guardians/out/g4/g4.blend g4_idle idle 8
still blender/guardians/out/g5/g5.blend g5_idle idle 8
still blender/units/p5-01/p5-01.blend p5-01_run run 4
still blender/units/p5-09/p5-09.blend p5-09_run run 4
still blender/units/p2-09/p2-09.blend p2-09_run run 4
echo "SHORT_STILLS_DONE"
