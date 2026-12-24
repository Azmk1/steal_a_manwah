#!/usr/bin/env python3
"""Refresh only the `units` section of blender/model_build_facts.json from blender/units/<card>/<card>.blend.

Guardian facts are kept as they are (guardian .blend build outputs are not kept in the repo).

  blender/blender --background --factory-startup --python-exit-code 1 \
      --python units/collect_unit_facts.py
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
    units = {}
    for spec_path in sorted((BLENDER / "specs").glob("*.json")):
        card = json.loads(spec_path.read_text(encoding="utf-8"))["id"]
        blend = BLENDER / "units" / card / f"{card}.blend"
        if not blend.exists():
            raise RuntimeError(f"missing built model {blend}")
        units[card] = cmf.collect_blend(blend)
    facts["units"] = units
    FACTS.write_text(json.dumps(facts, indent=2) + "\n", encoding="utf-8")
    print("UNIT_FACTS_OK " + json.dumps({"units": len(units), "guardians": len(facts.get("guardians", {}))}))


if __name__ == "__main__":
    main()
