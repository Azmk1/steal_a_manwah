#!/usr/bin/env python3
"""Single design table for the unit silhouette pack (0.40.0 / Roblox v40).

Reads the real 55-card list (tier, zone, name) from devtools/extracted/ReplicatedStorage.CardData.luau
and writes units/designs.json: one row per card with body mass, head shape, one readable prop and the
locked rarity accent colour. Run: python3 units/design_table.py
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CARD_DATA = ROOT / "devtools" / "extracted" / "ReplicatedStorage.CardData.luau"
OUT = ROOT / "units" / "designs.json"

# Locked rarity accent palette (same values as blender/tools/make_specs.py ACCENTS).
ACCENTS = {
    "Common": {"hex": "#8E98A6", "name": "steel grey"},
    "Rare": {"hex": "#4A8BE0", "name": "royal blue"},
    "Epic": {"hex": "#9B5CF0", "name": "violet"},
    "Legendary": {"hex": "#F2B93B", "name": "gold"},
    "Mythic": {"hex": "#E0362F", "name": "crimson red"},
}

# card id -> (body mass, head shape, prop)
DESIGNS = {
    "p1-01": ("small", "cap", "brush"),
    "p1-02": ("small", "bun", "tome"),
    "p1-03": ("medium", "ears", "backpack"),
    "p1-04": ("small", "hood", "brush"),
    "p1-05": ("medium", "spikes", "camera"),
    "p1-06": ("medium", "halo", "lantern"),
    "p1-07": ("small", "twintails", "fan"),
    "p1-08": ("medium", "tophat", "orb"),
    "p1-09": ("heavy", "spikes", "gauntlet"),
    "p2-01": ("medium", "bun", "backpack"),
    "p2-02": ("heavy", "hood", "hammer"),
    "p2-03": ("medium", "helm", "lantern"),
    "p2-04": ("heavy", "crown", "spear"),
    "p2-05": ("small", "halo", "staff"),
    "p2-06": ("small", "crown", "fan"),
    "p2-07": ("medium", "horns", "scythe"),
    "p2-08": ("medium", "crown", "banner"),
    "p2-09": ("heavy", "hood", "scythe"),
    "p3-01": ("small", "twintails", "orb"),
    "p3-02": ("small", "spikes", "katana"),
    "p3-03": ("small", "ears", "brush"),
    "p3-04": ("heavy", "cap", "shield"),
    "p3-05": ("medium", "horns", "gauntlet"),
    "p3-06": ("medium", "hood", "staff"),
    "p3-07": ("medium", "spikes", "greatsword"),
    "p3-08": ("heavy", "helm", "katana"),
    "p3-09": ("heavy", "spikes", "spear"),
    "p4-01": ("medium", "tophat", "mic"),
    "p4-02": ("small", "twintails", "tome"),
    "p4-03": ("small", "bun", "backpack"),
    "p4-04": ("medium", "cap", "camera"),
    "p4-05": ("small", "ears", "mic"),
    "p4-06": ("medium", "bun", "tablet"),
    "p4-07": ("medium", "cap", "goboard"),
    "p4-08": ("heavy", "tophat", "orb"),
    "p4-09": ("small", "twintails", "lantern"),
    "p5-01": ("small", "wizard", "lantern"),
    "p5-02": ("heavy", "ears", "gauntlet"),
    "p5-03": ("medium", "twintails", "tome"),
    "p5-04": ("medium", "cap", "tome"),
    "p5-05": ("small", "ears", "fan"),
    "p5-06": ("medium", "halo", "gauntlet"),
    "p5-07": ("medium", "cap", "katana"),
    "p5-08": ("heavy", "horns", "hammer"),
    "p5-09": ("heavy", "crown", "scythe"),
    "p6-01": ("heavy", "cap", "hammer"),
    "p6-02": ("medium", "helm", "katana"),
    "p6-03": ("medium", "bun", "katana"),
    "p6-04": ("medium", "crown", "gauntlet"),
    "p6-05": ("medium", "spikes", "staff"),
    "p6-06": ("medium", "mask", "tablet"),
    "p6-07": ("small", "ears", "gauntlet"),
    "p6-08": ("small", "cap", "shield"),
    "p6-09": ("heavy", "spikes", "greatsword"),
    "p6-10": ("medium", "horns", "orb"),
}

BODY = {
    "small": {"label": "Small frame", "build": "slim"},
    "medium": {"label": "Medium frame", "build": "regular"},
    "heavy": {"label": "Heavy frame", "build": "chunky"},
}
HEAD = {
    "cap": "Peaked cap with visor and badge",
    "bun": "Tall top bun with a hairpin",
    "ears": "Two pointed animal ears",
    "hood": "Deep pointed hood with accent rim",
    "spikes": "Tall swept spike crown",
    "twintails": "Two long side tails with accent ties",
    "halo": "Floating glowing halo ring",
    "tophat": "Tall top hat with accent band",
    "helm": "Rounded crested helmet with visor",
    "crown": "Five-point crown with front gem",
    "horns": "Two curved horns",
    "wizard": "Tall pointed wide-brim hat",
    "mask": "Half-face mask with brow band",
}
PROP = {
    "brush": "Giant paintbrush over the right shoulder",
    "tome": "Thick glowing tome held at the chest",
    "backpack": "Big explorer backpack with bedroll",
    "camera": "Large camera slung on the chest",
    "lantern": "Hanging glowing lantern in the right hand",
    "fan": "Open folding fan in the right hand",
    "orb": "Floating glowing orb over the right hand",
    "gauntlet": "Oversize glowing right gauntlet",
    "hammer": "Long-handled war hammer over the right shoulder",
    "spear": "Tall spear with accent tassel",
    "staff": "Tall orb staff above the head",
    "scythe": "Tall scythe with a wide accent blade",
    "banner": "Tall back banner with a waving flag",
    "katana": "Long held katana rising past the head",
    "greatsword": "Oversize greatsword on the back",
    "mic": "Stage microphone in the right hand",
    "shield": "Big round shield on the left arm",
    "tablet": "Glowing tablet in the left hand",
    "goboard": "Square go board carried under the left arm",
}
READ = {
    "small": "narrow frame, big headgear reads tall and light",
    "medium": "balanced frame, shoulder pads and chest strap mark the middle mass",
    "heavy": "broad pauldrons, chest plate, bracers and boots widen the silhouette by a third",
}


def main():
    src = CARD_DATA.read_text(encoding="utf-8")
    cards = re.findall(
        r'\{ id = "(p\d-\d+)", name = "([^"]+)", rarity = "(\w+)", income = ([\d.]+), genre = "([^"]+)" \}',
        src,
    )
    packs = {}
    for m in re.finditer(r'id = "(p\d)",\s*name = "([^"]+)",\s*zone = (\d+)', src):
        packs[m.group(1)] = (int(m.group(3)), m.group(2))
    rows = []
    seen = set()
    for cid, name, rarity, income, genre in cards:
        if cid not in DESIGNS:
            raise SystemExit(f"missing design for {cid}")
        body, head, prop = DESIGNS[cid]
        zone, pack = packs[cid.split("-")[0]]
        acc = ACCENTS[rarity]
        triple = (body, head, prop)
        if triple in seen:
            raise SystemExit(f"duplicate silhouette triple {triple} at {cid}")
        seen.add(triple)
        rows.append({
            "id": cid, "name": name, "tier": rarity, "zone": zone, "pack": pack,
            "genre": genre, "income": float(income),
            "body": body, "build": BODY[body]["build"], "body_label": BODY[body]["label"],
            "head": head, "head_label": HEAD[head], "prop": prop, "prop_label": PROP[prop],
            "accent": acc["hex"], "accent_name": acc["name"],
            "reads": f"{BODY[body]['label']}: {READ[body]}; {HEAD[head].lower()}; {PROP[prop].lower()} stands clear of the body line.",
        })
    OUT.write_text(json.dumps({"version": "0.40.0", "count": len(rows), "cards": rows}, indent=1) + "\n", encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(rows)} cards, {len(set((r['body'], r['head'], r['prop']) for r in rows))} unique triples")


if __name__ == "__main__":
    main()
