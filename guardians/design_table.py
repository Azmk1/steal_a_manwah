#!/usr/bin/env python3
"""Single design table for the guardian silhouette pack (0.41.0 / Roblox v41).

Writes guardians/designs.json: one row per zone guardian with its locked accent colour,
rig scale (height = 1.9x .. 2.4x the 5.4572-stud R15 unit), one huge readable shape, the head
treatment, the accent glow, why it reads from 60 studs on a phone, and its roar / chase /
carry animation choice and playback speed (existing animation ids only).

Run: python3 guardians/design_table.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "guardians" / "designs.json"

UNIT_HEIGHT = 5.4572
R15_HIP = 2.1924
R15_ROOT = 3.1924

# Official R15 clips (existing ids, played through the Animator).
CLIPS = {
    "idle": {"id": "507766666", "speed": 1.0},
    "walk": {"id": "507777826", "speed": 1.0},
    "run": {"id": "507767714", "speed": 1.0},
}
# The two guardian animations that already exist in the project (no new uploads).
GUARDIAN_ANIMS = {
    "guardian_roar": "90714723852628",
    "guardian_carry": "126810751240787",
    "run_fast": "101417677827103",
}

# Locked zone accents. Do not change.
ROWS = [
    {
        "id": "g1", "pack": "p1", "zone": 1, "kind": "newsstand",
        "name": "Newsstand Golem", "manhwa": "The Sound of Your Heart",
        "zoneName": "Newsstand Alley",
        "accent": "#FF8A2B", "accentName": "tangerine orange",
        "scale": 2.1,
        "shape": "broadsheet",
        "shapeLabel": "Twin giant newspaper pages flared like wings past the head",
        "head": "newsprint cap: wide folded-paper brim and an orange eye visor",
        "glow": "orange headline bars, page spines and a chest sun diamond",
        "reads": "Two huge flat pages rise past the head on both sides; flat rectangles with bright orange bars read as paper at 60 studs and match no unit prop.",
        "anims": {"roar": "guardian_roar", "roarSpeed": 0.82, "chase": "run_fast", "chaseSpeed": 0.92,
                  "carry": "guardian_carry", "carrySpeed": 0.95},
    },
    {
        "id": "g2", "pack": "p2", "zone": 2, "kind": "hallway",
        "name": "Hallway Tyrant", "manhwa": "Lookism",
        "zoneName": "Bookstore Row",
        "accent": "#00D4FF", "accentName": "cyan",
        "scale": 2.0,
        "shape": "locker",
        "shapeLabel": "Giant school locker slab on the back, offset right and taller than the head",
        "head": "tall swept pompadour crest and a wide cyan sunglasses bar",
        "glow": "cyan locker vent slats, door handle and visor bar",
        "reads": "One tall dark slab breaks the right shoulder line and rises above the head; bright cyan vents flash on the slab at 60 studs.",
        "anims": {"roar": "guardian_roar", "roarSpeed": 1.12, "chase": "run_fast", "chaseSpeed": 1.08,
                  "carry": "guardian_carry", "carrySpeed": 1.05},
    },
    {
        "id": "g3", "pack": "p3", "zone": 3, "kind": "courier",
        "name": "Courier Cyclone", "manhwa": "Wind Breaker",
        "zoneName": "Print House",
        "accent": "#C8F53A", "accentName": "lime",
        "scale": 1.9,
        "shape": "wheel",
        "shapeLabel": "Giant monowheel courier ring behind the back, wider than the torso",
        "head": "long swept-back aero helmet tail and a wide lime visor",
        "glow": "lime rim ring, glowing hub and shin/visor bars",
        "reads": "A big lime-rimmed wheel ring frames the whole torso; no unit has a large ring, so the circle reads at 60 studs even on a small phone.",
        "anims": {"roar": "guardian_carry", "roarSpeed": 1.35, "chase": "run_fast", "chaseSpeed": 1.16,
                  "carry": "guardian_carry", "carrySpeed": 1.20},
    },
    {
        "id": "g4", "pack": "p4", "zone": 4, "kind": "noble",
        "name": "Midnight Regent", "manhwa": "Noblesse",
        "zoneName": "Webtoon Studio",
        "accent": "#5B33D6", "accentName": "indigo violet",
        "scale": 2.0,
        "shape": "crescent",
        "shapeLabel": "Giant violet crescent moon halo arching over the shoulders",
        "head": "tall swept silver crest under a floating violet crown ring",
        "glow": "violet crescent inner edge, crown and collar gem",
        "reads": "A tall crescent arc stands above both shoulders with a glowing violet inner edge; the open curve is unlike any unit block or blade at 60 studs.",
        "anims": {"roar": "guardian_roar", "roarSpeed": 0.78, "chase": "guardian_carry", "chaseSpeed": 1.00,
                  "carry": "guardian_carry", "carrySpeed": 0.90},
    },
    {
        "id": "g5", "pack": "p5", "zone": 5, "kind": "warden",
        "name": "Tower Warden", "manhwa": "Tower of God",
        "zoneName": "Tower Gate",
        "accent": "#14C7B0", "accentName": "jade teal",
        "scale": 1.9,
        "shape": "spire",
        "shapeLabel": "Wide stone tower on the back rising to a teal beacon (0.43.0 widened shaft, low crown)",
        "head": "low small crenellated band with twin glowing teal eye bars",
        "glow": "teal beacon tip, tower slits and chest core",
        "reads": "A wide stone tower (2.6 pre-scale, wider than the head) with three teal bands, a broad pointed roof and a glowing teal beacon; at 60 studs it reads as a tower, not a thin spire.",
        "anims": {"roar": "guardian_carry", "roarSpeed": 0.85, "chase": "guardian_carry", "chaseSpeed": 0.90,
                  "carry": "guardian_carry", "carrySpeed": 0.88},
    },
    {
        "id": "g6", "pack": "p6", "zone": 6, "kind": "shadow",
        "name": "Shadow Gatekeeper", "manhwa": "Solo Leveling",
        "zoneName": "Shadow Gate",
        "accent": "#F0384B", "accentName": "crimson red",
        "scale": 2.1,
        "shape": "wings",
        "shapeLabel": "Huge wide jagged shadow wings spreading far past both shoulders",
        "head": "long swept-back obsidian horns and a crimson visor slit",
        "glow": "crimson wing edge strips and back core diamond",
        "reads": "The widest shape in the game: two jagged wings reach far past both shoulders with red glow edges, so it fills the phone width at 60 studs.",
        "anims": {"roar": "guardian_roar", "roarSpeed": 1.05, "chase": "run_fast", "chaseSpeed": 1.12,
                  "carry": "guardian_carry", "carrySpeed": 1.00},
    },
]


def main():
    rows = []
    for r in ROWS:
        scale = r["scale"]
        height = round(UNIT_HEIGHT * scale, 4)
        assert 1.8 <= scale <= 2.4, f"{r['id']} height ratio out of range"
        anims = r["anims"]
        for key in ("roar", "chase", "carry"):
            assert anims[key] in GUARDIAN_ANIMS, f"{r['id']} {key} is not an existing guardian anim"
        rows.append({
            **r,
            "heightStuds": height,
            "heightRatio": round(scale, 2),
            "hipHeight": round(R15_HIP * scale, 4),
            "rootHeight": round(R15_ROOT * scale, 4),
            "feetY": 0.0,
            "idleClip": "idle", "walkClip": "walk", "runClip": "run",
            "animIds": {
                "idle": CLIPS["idle"]["id"], "walk": CLIPS["walk"]["id"], "run": CLIPS["run"]["id"],
                "roar": GUARDIAN_ANIMS[anims["roar"]], "chase": GUARDIAN_ANIMS[anims["chase"]],
                "carry": GUARDIAN_ANIMS[anims["carry"]],
            },
        })
    shapes = [r["shape"] for r in rows]
    assert len(set(shapes)) == 6, "every guardian needs its own huge shape"
    OUT.write_text(json.dumps({"version": "0.41.0", "count": len(rows), "guardians": rows}, indent=1) + "\n", encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(rows)} guardians, heights "
          f"{min(r['heightStuds'] for r in rows)}..{max(r['heightStuds'] for r in rows)} studs, "
          f"shapes {', '.join(shapes)}")


if __name__ == "__main__":
    main()
