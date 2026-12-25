#!/usr/bin/env python3
"""Refresh only the `guardians` section of blender/model_build_facts.json from
blender/guardians/out/<gid>/<gid>.blend (0.41.0 guardian silhouette pack).

Unit facts are kept as they are.

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python guardians/collect_guardian_facts.py
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
BLENDER = ROOT / "blender"
sys.path.insert(0, str(BLENDER / "tools"))
import collect_model_facts as cmf  # noqa: E402

FACTS = BLENDER / "model_build_facts.json"


def main():
    facts = json.loads(FACTS.read_text(encoding="utf-8"))
    guardians = {}
    for spec_path in sorted((BLENDER / "guardians" / "specs").glob("g*.json")):
        gid = json.loads(spec_path.read_text(encoding="utf-8"))["id"]
        blend = ROOT / "guardians" / "out_v78" / gid / f"{gid}.blend"
        if not blend.exists():
            raise RuntimeError(f"missing built model {blend}")
        guardians[gid] = cmf.collect_blend(blend)
    facts["guardians"] = guardians
    FACTS.write_text(json.dumps(facts, indent=2) + "\n", encoding="utf-8")
    print("GUARDIAN_FACTS_OK " + json.dumps({
        "units": len(facts.get("units", {})), "guardians": len(guardians),
        "tris": {gid: guardians[gid]["triangles"] for gid in sorted(guardians)},
    }))


if __name__ == "__main__":
    main()
