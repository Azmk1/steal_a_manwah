#!/usr/bin/env python3
"""Write docs/UNIT_MODELS.md from units/designs.json (one source for docs and build)."""
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DES = ROOT / "units" / "designs.json"
OUT = ROOT / "docs" / "UNIT_MODELS.md"

BODY_DOC = {
    "small": ("Small frame (`slim` base)", "Narrow neck scarf with a hanging tail, thin cuff rings, one small hip pouch. No shoulder bulk, so the head shape and the tall prop own the outline."),
    "medium": ("Medium frame (`regular` base)", "Small rounded shoulder pads with an accent band, one diagonal chest strap, an accent belt, bracer rings and boot cuffs."),
    "heavy": ("Heavy frame (`chunky` base)", "Broad rounded pauldrons with accent bands, a chest plate with a glowing diamond, a thick gorget, hip plates, a back tasset, thick bracers and boot plates. The upper body reads about a third wider than the small frame."),
}
HEAD_DOC = {
    "cap": "Domed cap with a dark visor, accent band and round badge",
    "bun": "Tall top bun with an accent hairpin",
    "ears": "Two tall pointed ears with accent inner faces",
    "hood": "Deep hood with accent face rim and a pointed peak leaning back",
    "spikes": "Six tall swept spikes, the centre one in the accent colour",
    "twintails": "Two long side tails with accent tie bobbles",
    "halo": "Glowing eight-piece halo ring floating above the head",
    "tophat": "Tall dark top hat with an accent band and glowing buckle",
    "helm": "Rounded accent helmet with a dark visor slit, glowing eye line and top crest",
    "crown": "Five-point accent crown with a glowing front gem",
    "horns": "Two curved dark horns",
    "wizard": "Tall pointed wide-brim hat with an accent band and glowing gem",
    "mask": "Dark half-face mask under an accent brow bar with band tails",
}
PROP_DOC = {
    "brush": "Giant paintbrush over the right shoulder (wood handle, accent ferrule and bristles, glow tip)",
    "tome": "Thick glowing tome held in front of the chest (accent cover, paper pages, glow diamond)",
    "backpack": "Big explorer backpack with bedroll, accent strap and side pockets",
    "camera": "Large camera on the chest with accent lens ring and flash",
    "lantern": "Hanging lantern in the right hand with a glowing core and accent frame",
    "fan": "Open folding fan in the right hand with a glow rim",
    "orb": "Floating glow orb over the right hand with two accent orbit rings",
    "gauntlet": "Oversize right gauntlet with accent knuckle spikes and a glow plate",
    "hammer": "Long-handled war hammer over the right shoulder with a dark head and accent band",
    "spear": "Tall spear with a blade head, accent guard and glow tassel",
    "staff": "Tall orb staff that rises above the head (wood pole, accent ring, glow orb)",
    "scythe": "Tall scythe with a wide accent blade and glow joint",
    "banner": "Tall back banner with a waving accent flag and glow diamond",
    "katana": "Long katana held in the right hand, blade and glow edge rising past the head",
    "greatsword": "Oversize greatsword on the back (blade, glow fuller, accent guard and pommel)",
    "mic": "Stage microphone in the right hand with an accent head and glow ring",
    "shield": "Big round shield on the left arm (dark rim, accent face, glow boss)",
    "tablet": "Glowing tablet in the left hand with an accent top bar",
    "goboard": "Square go board on the back with grid lines, stones and an accent strap",
}


def main():
    data = json.loads(DES.read_text(encoding="utf-8"))
    cards = data["cards"]
    bodies = Counter(c["body"] for c in cards)
    heads = Counter(c["head"] for c in cards)
    props = Counter(c["prop"] for c in cards)
    zones = Counter(c["zone"] for c in cards)
    lines = []
    a = lines.append
    a("# Unit models - silhouette pack 0.40.0 (Roblox v40)")
    a("")
    a("Every playable unit in **Steal a Manhwa Pack** gets a readable silhouette at phone size.")
    a("This file is the silhouette spec: for each card it lists the body mass, the head shape, one")
    a("readable prop, the locked accent colour and the reason the unit reads at 390 px tall.")
    a("`units/design_table.py` reads the real card list and writes `units/designs.json`; the Blender")
    a("builder (`units/build_units.py` + `units/unit_silhouette.py`) and this document both come from")
    a("that one table, so the spec and the models cannot drift.")
    a("")
    a("## The real unit list")
    a("")
    a(f"- Source of truth: `ReplicatedStorage.CardData` in `Place1.rbxl` (extracted copy `devtools/extracted/ReplicatedStorage.CardData.luau`).")
    a(f"- The live game has **{len(cards)} playable cards**, not 22: {', '.join(f'zone {z}: {zones[z]}' for z in sorted(zones))}.")
    a("  The task brief said 22; the code and data say 55, and the rule is \"do not invent units\", so")
    a("  this pack covers all 55 real cards and every one of them is built.")
    a("- Fields: `tier` = card rarity (Common, Rare, Epic, Legendary, Mythic), `zone` = pack zone 1-6, `name` = card title (plain text only, no cover art or likeness).")
    a("")
    a("## 3 base bodies cover all 55 units")
    a("")
    a("The 16 R15 body parts keep their exact Roblox standard sizes, rest centres and the 15 canonical")
    a("Motor6D joints, so the rig, collision footprint, height (5.4572 studs, feet at y = 0, HipHeight")
    a("2.1924) and the official idle/walk/run clips do not change. Body mass is carried by welded")
    a("`Acc_*` accessory geometry added on top of the existing outfit builder:")
    a("")
    a("| Body | Units | What adds the mass |")
    a("| --- | ---: | --- |")
    for key in ("small", "medium", "heavy"):
        label, desc = BODY_DOC[key]
        a(f"| {label} | {bodies[key]} | {desc} |")
    a("")
    a("## Head shapes (13)")
    a("")
    a("| Head shape | Units | Built as (on `Acc_Head`) |")
    a("| --- | ---: | --- |")
    for key, desc in HEAD_DOC.items():
        a(f"| `{key}` | {heads[key]} | {desc} |")
    a("")
    a("## Props (19) - one readable prop per unit")
    a("")
    a("| Prop | Units | Built as (on `Acc_RightHand`, `Acc_LeftHand`, `Acc_LeftLowerArm` or `Acc_UpperTorso`) |")
    a("| --- | ---: | --- |")
    for key, desc in PROP_DOC.items():
        a(f"| `{key}` | {props[key]} | {desc} |")
    a("")
    a("## Locked accent palette")
    a("")
    a("The accent colour comes from the card tier and matches `blender/tools/make_specs.py` and the")
    a("existing rarity rule. It is used on the head shape, body bands and prop details; the glow")
    a("material uses the same hex.")
    a("")
    a("| Tier | Accent hex | Role |")
    a("| --- | --- | --- |")
    for tier, hexv, role in [
        ("Common", "#8E98A6", "steel grey accent bands, badges and prop trim"),
        ("Rare", "#4A8BE0", "royal blue accent bands, badges and prop trim"),
        ("Epic", "#9B5CF0", "violet accent bands, badges and prop trim"),
        ("Legendary", "#F2B93B", "gold accent bands, badges and prop trim"),
        ("Mythic", "#E0362F", "crimson red accent bands, badges and prop trim"),
    ]:
        a(f"| {tier} | `{hexv}` | {role} |")
    a("")
    a("Extra prop materials: dark metal `#171A23`, wood `#6B4A2F`, paper `#F2EAD4`.")
    a("")
    a("## Silhouette spec: all 55 units")
    a("")
    a("All 55 (body, head, prop) triples are unique. Triangle budget: at most 3,000 per unit")
    a("(seam-locked polycut, measured range in `units/build_summary.json`).")
    a("")
    a("| Card | Zone | Tier | Name | Body mass | Head shape | Prop | Accent | Why it reads at 390 px |")
    a("| --- | ---: | --- | --- | --- | --- | --- | --- | --- |")
    for c in cards:
        a(f"| `{c['id']}` | {c['zone']} | {c['tier']} | {c['name']} | {c['body']} | {c['head']} (`{c['head_label'].lower()}`) | `{c['prop']}` ({c['prop_label'].lower()}) | `{c['accent']}` {c['accent_name']} | {c['reads']} |")
    a("")
    a("## Rules kept")
    a("")
    a("- **Standard Roblox R15 rigs.** 16 R15 parts (exact standard sizes and rest centres), 15 canonical")
    a("  Motor6D joints (`Root`, `Waist`, `Neck`, shoulders, elbows, wrists, hips, knees, ankles), `Humanoid`")
    a("  `RigType = R15`, `Animator`, and the official Roblox R15 clips `idle 507766666`, `walk 507777826`,")
    a("  `run 507767714`. The silhouette layer only adds `Acc_*` parts welded to their host R15 part.")
    a("- **Same ground footprint.** No silhouette piece changes the R15 body footprint, HipHeight,")
    a("  root height or plot layout numbers; only the model ids in `UnitManifest` change.")
    a("- **Triangle budget.** Every unit is at or under 3,000 triangles (seam-locked polycut, joint seams")
    a("  verified unmoved).")
    a("- **Plain-text titles only.** No cover art, no logos, no character likeness from any real series.")
    a("- **No paid items, no public setting.** This pack adds no Robux item and does not change the")
    a("  experience visibility.")
    a("")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(cards)} cards")


if __name__ == "__main__":
    main()
