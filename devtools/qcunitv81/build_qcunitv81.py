#!/usr/bin/env python3
"""build_qcunitv81.py - Unit Look QC pass V81 (design and models only).

Reads the 55 unit specs (blender/specs), the 6 guardian specs (blender/guardians/specs),
the R15 accessory registry (blender/r15_accessories_v78.json) and the built model facts
(blender/units_v76, blender/units_v77, guardians/out_v78). Writes:

  devtools/qcunitv81/audit_v81.json      all 61 characters, one row each (the audit table)
  devtools/qcunitv81/qcunit_v81.json     single source of truth for stage 1, stage 2 and stage 3
  devtools/qcunitv81/specs/<id>.json     the 10 stage 2 unit specs (new accessory meshes)
  devtools/qcunitv81/guardian_stage2/    the 2 stage 2 guardian specs + designs.json

No upload, no place edit, no version bump. This script only reads the repo and writes under
devtools/qcunitv81/.
"""
from __future__ import annotations

import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
SPECS = REPO / "blender" / "specs"
GSPECS = REPO / "blender" / "guardians" / "specs"

RARITY_HEX = {
    "Common": "#8E98A6",
    "Rare": "#4A8BE0",
    "Epic": "#9B5CF0",
    "Legendary": "#F2B93B",
    "Mythic": "#E0362F",
    "Guardian": "#FF8A2B",
}

TRI_CAP = 3000
BODY_TRI = 192

# ------------------------------------------------------------------------------- colour math


def h2r(h: str) -> tuple[int, int, int]:
    h = h.strip().lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def r2h(rgb: tuple[int, int, int]) -> str:
    return "#%02X%02X%02X" % tuple(max(0, min(255, int(round(c)))) for c in rgb)


def lum(h: str) -> float:
    r, g, b = [c / 255.0 for c in h2r(h)]

    def f(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)


def contrast(a: str, b: str) -> float:
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def norm_contrast(a: str, b: str) -> float:
    # WCAG contrast 1..21 mapped to 0..1 (13+ is a strong phone read).
    return max(0.0, min(1.0, (contrast(a, b) - 1.0) / 12.0))


def dist(a: str, b: str) -> float:
    ra, rb = h2r(a), h2r(b)
    return (sum((ra[i] - rb[i]) ** 2 for i in range(3))) ** 0.5


def multiply(a: str, b: str) -> str:
    ra, rb = h2r(a), h2r(b)
    return r2h(tuple(ra[i] * rb[i] / 255.0 for i in range(3)))


def lighten(h: str, f: float) -> str:
    r, g, b = h2r(h)
    return r2h(tuple(c + (255 - c) * f for c in (r, g, b)))


def darken(h: str, f: float) -> str:
    r, g, b = h2r(h)
    return r2h(tuple(c * (1.0 - f) for c in (r, g, b)))


def is_hex(s: object) -> bool:
    return isinstance(s, str) and len(s) == 7 and s[0] == "#" and all(c in "0123456789abcdefABCDEF" for c in s[1:])


def collect_hexes(obj, out: set[str]) -> None:
    if isinstance(obj, str):
        if is_hex(obj):
            out.add(obj.upper())
    elif isinstance(obj, dict):
        for v in obj.values():
            collect_hexes(v, out)
    elif isinstance(obj, list):
        for v in obj:
            collect_hexes(v, out)


# ------------------------------------------------------------------------------- geometry helpers


def load_build(cid: str, kind: str) -> dict:
    if kind == "unit":
        base = REPO / "blender" / ("units_v76" if cid.startswith("p1") else "units_v77")
        return json.loads((base / cid / "build.json").read_text(encoding="utf-8"))
    return json.loads((REPO / "guardians" / "out_v78" / cid / "build.json").read_text(encoding="utf-8"))


def head_coverage(build: dict) -> dict:
    """Share of the 6 faces of the R15 head box touched by a head-hosted accessory box.

    A face counts when an accessory box on the Head host overlaps more than 15% of that face.
    """
    accs = build.get("accessories") or []
    rig = {p["name"]: p for p in (build.get("rig") or [])} if isinstance(build.get("rig"), list) else {}
    # rig part boxes are in the module, not build.json; use the canonical R15 head box scaled by build scale.
    scale = float(build.get("scale") or 1.0)
    # canonical R15 head size/centre (tools/unitpipe/lib/r15_rig.mjs, from docs/RIGS_V75.md)
    hw, hh, hd = 1.159 * scale, 1.182 * scale, 1.161 * scale
    cy = 4.866 * scale
    cx, cz = 0.0, 0.0
    hx0, hx1 = cx - hw / 2, cx + hw / 2
    hy0, hy1 = cy - hh / 2, cy + hh / 2
    hz0, hz1 = cz - hd / 2, cz + hd / 2
    faces = {
        "front": {"area": hw * hh, "hit": 0.0},
        "back": {"area": hw * hh, "hit": 0.0},
        "left": {"area": hd * hh, "hit": 0.0},
        "right": {"area": hd * hh, "hit": 0.0},
        "top": {"area": hw * hd, "hit": 0.0},
        "bottom": {"area": hw * hd, "hit": 0.0},
    }
    head_accs = []
    tris = 0
    for a in accs:
        if not isinstance(a, dict) or a.get("host") != "Head":
            continue
        name = a.get("name", "")
        size = a.get("size")
        center = a.get("center")
        head_accs.append(name)
        # head-host triangle count from part_tris (units) or accessories tri map
        pt = build.get("part_tris") or {}
        if name in pt:
            tris += int(pt[name])
        x, y, z = center
        sx, sy, sz = size
        ax0, ax1 = x - sx / 2, x + sx / 2
        ay0, ay1 = y - sy / 2, y + sy / 2
        az0, az1 = z - sz / 2, z + sz / 2
        # overlap fractions against each face (projection onto that face)
        def frac(a0, a1, b0, b1):
            return max(0.0, min(a1, b1) - max(a0, b0)) / (b1 - b0)

        if ay0 <= hy1 + 1e-6 and ay1 >= hy0 - 1e-6:
            if az0 <= hz0 + 0.06 * hd:
                faces["front"]["hit"] = max(faces["front"]["hit"], frac(ax0, ax1, hx0, hx1) * frac(ay0, ay1, hy0, hy1))
            if az1 >= hz1 - 0.06 * hd:
                faces["back"]["hit"] = max(faces["back"]["hit"], frac(ax0, ax1, hx0, hx1) * frac(ay0, ay1, hy0, hy1))
        if ay0 <= hy1 + 1e-6 and ay1 >= hy0 - 1e-6:
            if ax0 <= hx0 - 0.06 * hw:
                faces["left"]["hit"] = max(faces["left"]["hit"], frac(az0, az1, hz0, hz1) * frac(ay0, ay1, hy0, hy1))
            if ax1 >= hx1 + 0.06 * hw:
                faces["right"]["hit"] = max(faces["right"]["hit"], frac(az0, az1, hz0, hz1) * frac(ay0, ay1, hy0, hy1))
        if ax1 >= hx0 and ax0 <= hx1 and az1 >= hz0 and az0 <= hz1:
            if ay1 >= hy1 - 0.06 * hh:
                faces["top"]["hit"] = max(faces["top"]["hit"], frac(ax0, ax1, hx0, hx1) * frac(az0, az1, hz0, hz1))
            if ay0 <= hy0 + 0.06 * hh:
                faces["bottom"]["hit"] = max(faces["bottom"]["hit"], frac(ax0, ax1, hx0, hx1) * frac(az0, az1, hz0, hz1))
    covered = [k for k, v in faces.items() if v["hit"] >= 0.15]
    pct = round(100.0 * sum(faces[k]["hit"] for k in faces) / 6.0, 1)
    return {
        "pct": pct,
        "faces": len(covered),
        "faceList": covered,
        "headAccessoryTris": tris,
        "headAccessories": sorted(head_accs),
    }


# ------------------------------------------------------------------------------- spec accessors


def walk_spec(spec: dict, kind: str) -> dict:
    """Flatten the fields the audit and stage editors use."""
    if kind == "unit":
        o = spec["outfit"]
        ex = spec.get("extras") or {}
        hair = spec["hair"]
        face = spec.get("face") or {}
        palette = set()
        collect_hexes(spec, palette)
        clothing = []
        for k in ("top", "sleeves", "forearms", "shirt", "collar", "cuffs", "trim", "buttons", "pants", "belt", "socks", "shoes", "sole", "shoeAccent", "hands", "tie", "ribbon"):
            if o.get(k):
                clothing.append(k)
        for k in ("coat", "skirt", "headband", "glasses", "sword", "hairclip"):
            if k in ex:
                clothing.append(k)
        accent = o.get("trim") or (ex.get("glow") or {}).get("color") or spec["hair"].get("highlight")
        if ex.get("glow") and ex["glow"].get("color"):
            accent = ex["glow"]["color"]
        return {
            "id": spec["id"],
            "kind": "unit",
            "manhwa": spec["name"],
            "rarity": spec["rarity"],
            "title": spec.get("title", ""),
            "hairStyle": hair.get("style", "none"),
            "outfitStyle": o.get("style", "none"),
            "hair": hair.get("color", "#000000"),
            "hairHi": hair.get("highlight", hair.get("color", "#000000")),
            "skin": spec.get("skin", "#E0B090"),
            "top": o.get("top", "#000000"),
            "pants": o.get("pants", "#000000"),
            "shoes": o.get("shoes", "#000000"),
            "socks": o.get("socks", "#F4F4F6"),
            "trim": o.get("trim", accent),
            "accent": accent,
            "eye": face.get("eye", "#222222"),
            "extras": sorted(ex.keys()),
            "clothingPieces": clothing,
            "palette": sorted(palette),
            "glow": (ex.get("glow") or {}).get("color"),
            "spec": spec,
        }
    c = spec["colors"]
    palette = {v.upper() for v in c.values() if is_hex(v)}
    return {
        "id": spec["id"],
        "kind": "guardian",
        "manhwa": spec.get("manhwa", spec["name"]),
        "rarity": "Guardian",
        "title": spec.get("title", ""),
        "hairStyle": "guardian-" + str(spec.get("silhouette", {}).get("shape", spec.get("kind", "golem"))),
        "outfitStyle": "guardian-" + str(spec.get("kind", "golem")),
        "hair": c.get("hair", "#2B2433"),
        "hairHi": c.get("hair_hi", c.get("hair", "#2B2433")),
        "skin": c.get("skin", "#FFD9B0"),
        "top": c.get("body", "#FFC22E"),
        "pants": c.get("pants", "#27324A"),
        "shoes": c.get("shoes", "#F2453D"),
        "socks": c.get("sole", "#FFF7E0"),
        "trim": c.get("trim", c.get("accent", "#FF8A2B")),
        "accent": c.get("accent", c.get("glow", "#FF8A2B")),
        "eye": c.get("eye", "#FFFFFF"),
        "extras": ["silhouette", "glow", "look"],
        "clothingPieces": ["look", "extras", "silhouette"],
        "palette": sorted(palette),
        "glow": c.get("glow", c.get("accent")),
        "spec": spec,
    }


def rarity_fit(f: dict) -> dict:
    """How well the character's dominant colour and accent agree with its rarity colour.

    Every spec carries its rarity hex on the trim, so the useful question is visual: does the
    rarity colour read against the top, and does the dominant top belong to its own tier?
    """
    rar = RARITY_HEX[f["rarity"]]
    d = dist(rar, f["top"])
    other = min((dist(f["top"], v), k) for k, v in RARITY_HEX.items() if k != f["rarity"])
    accent_con = contrast(f["trim"], f["top"])
    other_clash = other[0] + 30.0 < d
    low_accent = accent_con < 1.6
    clash = bool(other_clash or low_accent)
    own_fit = max(0.0, min(1.0, 1.0 - (d - 40.0) / 200.0))
    accent_fit = max(0.0, min(1.0, (accent_con - 1.0) / 2.5))
    fit = 0.5 * own_fit + 0.5 * accent_fit
    return {
        "rarityHex": rar,
        "ownDist": round(d, 1),
        "nearestOtherTier": other[1],
        "nearestOtherDist": round(other[0], 1),
        "trimContrast": round(accent_con, 2),
        "fit": round(fit, 3),
        "clash": clash,
        "clashReason": ("dominant top closer to " + other[1] if other_clash else "") + (" + " if other_clash and low_accent else "") + (f"rarity trim contrast {accent_con:.2f}x < 1.6x" if low_accent else ""),
    }


def read_scores(f: dict, cov: dict, rf: dict) -> dict:
    k_hair_skin = norm_contrast(f["hair"], f["skin"])
    k_top_pants = norm_contrast(f["top"], f["pants"])
    accent_against = max(norm_contrast(f["accent"], f["top"]), norm_contrast(f["accent"], f["pants"]), norm_contrast(f["trim"], f["top"]))
    extras_sig = min(1.0, len(f["extras"]) / 4.0)
    colour_rich = min(1.0, (len(f["palette"]) - 4) / 12.0)
    head = cov["faces"] / 6.0
    read30 = 100.0 * (0.26 * k_hair_skin + 0.20 * k_top_pants + 0.16 * accent_against + 0.12 * extras_sig + 0.12 * colour_rich + 0.14 * head)
    read100 = 100.0 * (0.34 * k_hair_skin + 0.24 * k_top_pants + 0.20 * accent_against + 0.07 * extras_sig + 0.05 * colour_rich + 0.10 * head)
    read30 *= 0.92 + 0.08 * rf["fit"]
    read100 *= 0.85 + 0.15 * rf["fit"]
    def band(v: float) -> str:
        return "Strong" if v >= 55 else ("Fair" if v >= 38 else "Weak")
    read30, read100 = round(read30, 1), round(read100, 1)
    return {
        "read30": read30,
        "read100": read100,
        "band30": band(read30),
        "band100": band(read100),
        "readMean": round((read30 + read100) / 2.0, 1),
    }


# ------------------------------------------------------------------------------- audit


def build_audit() -> list[dict]:
    reg = json.loads((REPO / "blender" / "r15_accessories_v78.json").read_text(encoding="utf-8"))
    rows = []
    for sid in sorted(reg["units"]):
        spec = json.loads((SPECS / f"{sid}.json").read_text(encoding="utf-8"))
        f = walk_spec(spec, "unit")
        b = load_build(sid, "unit")
        cov = head_coverage(b)
        rf = rarity_fit(f)
        sc = read_scores(f, cov, rf)
        u = reg["units"][sid]
        rows.append({
            "id": sid,
            "kind": "unit",
            "manhwa": f["manhwa"],
            "rarity": f["rarity"],
            "accessoryCount": u["accessoryCount"],
            "accessoryTriangles": u["accessoryTriangles"],
            "bodyTriangles": u["bodyTriangles"],
            "withinBudget": u["accessoryTriangles"] <= TRI_CAP,
            "headCoveragePct": cov["pct"],
            "headFaces": cov["faces"],
            "headFaceList": cov["faceList"],
            "hairShape": f["hairStyle"],
            "outfitStyle": f["outfitStyle"],
            "clothingPieces": len(f["clothingPieces"]),
            "clothingPieceList": f["clothingPieces"],
            "colourCount": len(f["palette"]),
            "colourSet": f["palette"],
            "extras": f["extras"],
            "paletteKey": {"hair": f["hair"], "top": f["top"], "pants": f["pants"], "accent": f["accent"]},
            **sc,
            **rf,
        })
    for gid in sorted(reg["guardians"]):
        spec = json.loads((GSPECS / f"{gid}.json").read_text(encoding="utf-8"))
        f = walk_spec(spec, "guardian")
        b = load_build(gid, "guardian")
        cov = head_coverage(b)
        rf = rarity_fit(f)
        rf["rarityHex"] = spec["colors"].get("accent", RARITY_HEX["Guardian"])
        rf["clash"] = False
        rf["clashReason"] = ""
        rf["ownDist"] = round(dist(rf["rarityHex"], f["top"]), 1)
        rf["nearestOtherTier"] = ""
        rf["nearestOtherDist"] = 0.0
        rf["trimContrast"] = round(contrast(f["trim"], f["top"]), 2)
        # guardians are pinned to their own zone accent; fit comes from the accent contrast only
        rf["fit"] = round(max(0.0, min(1.0, (contrast(f["accent"], f["top"]) - 1.0) / 2.5)), 3)
        sc = read_scores(f, cov, rf)
        g = reg["guardians"][gid]
        rows.append({
            "id": gid,
            "kind": "guardian",
            "manhwa": f["manhwa"],
            "rarity": "Guardian",
            "accessoryCount": g["accessoryCount"],
            "accessoryTriangles": g["accessoryTriangles"],
            "bodyTriangles": g["bodyTriangles"],
            "withinBudget": g["accessoryTriangles"] <= TRI_CAP,
            "headCoveragePct": cov["pct"],
            "headFaces": cov["faces"],
            "headFaceList": cov["faceList"],
            "hairShape": f["hairStyle"],
            "outfitStyle": f["outfitStyle"],
            "clothingPieces": len(f["clothingPieces"]),
            "clothingPieceList": f["clothingPieces"],
            "colourCount": len(f["palette"]),
            "colourSet": f["palette"],
            "extras": f["extras"],
            "paletteKey": {"hair": f["hair"], "top": f["top"], "pants": f["pants"], "accent": f["accent"]},
            **sc,
            **rf,
        })
    return rows


def lookalike_groups(rows: list[dict]) -> list[dict]:
    units = [r for r in rows if r["kind"] == "unit"]
    keyed: dict[tuple, list[str]] = {}
    for r in units:
        keyed.setdefault((r["hairShape"], r["outfitStyle"]), []).append(r["id"])
    groups = []
    for (hair, outfit), ids in keyed.items():
        if len(ids) >= 2:
            groups.append({"hair": hair, "outfit": outfit, "ids": ids, "count": len(ids)})
    groups.sort(key=lambda g: (-g["count"], g["ids"][0]))
    # same palette family (top colour within RGB distance 35) across different characters
    near = []
    for i in range(len(units)):
        for j in range(i + 1, len(units)):
            a, b = units[i], units[j]
            if dist(a["paletteKey"]["top"], b["paletteKey"]["top"]) <= 35 and dist(a["paletteKey"]["pants"], b["paletteKey"]["pants"]) <= 35:
                near.append([a["id"], b["id"]])
    return {"shapeGroups": groups, "paletteTwins": near}


# ------------------------------------------------------------------------------- stage 1 edits

PART_ROLE = [
    ("Acc_Head_Hair", "hair"),
    ("Acc_Head_Face", "face"),
    ("Acc_Head_Extras", "headExtra"),
    ("Acc_UpperTorso_Clothes", "top"),
    ("Acc_UpperTorso_Extras", "torsoExtra"),
    ("Acc_LowerTorso_Clothes", "pants"),
    ("Acc_LowerTorso_Extras", "skirt"),
    ("Acc_LeftUpperArm_Clothes", "sleeves"),
    ("Acc_LeftLowerArm_Clothes", "forearms"),
    ("Acc_LeftHand_Clothes", "hands"),
    ("Acc_LeftHand_Extras", "propL"),
    ("Acc_RightHand_Extras", "propR"),
    ("Acc_LeftUpperLeg_Clothes", "upperLeg"),
    ("Acc_LeftLowerLeg_Clothes", "socks"),
    ("Acc_LeftFoot_Clothes", "shoes"),
    ("Acc_RightFoot_Clothes", "shoes"),
]


def part_authored(spec: dict, part: str) -> tuple[str, str]:
    """Authored colour (from the spec) and default material role for one accessory part."""
    o = spec["outfit"]
    ex = spec.get("extras") or {}
    hair = spec["hair"]
    face = spec.get("face") or {}
    glow = (ex.get("glow") or {})
    if part == "Acc_Head_Hair":
        return hair["color"], "SmoothPlastic"
    if part == "Acc_Head_Face":
        return face.get("eye", "#222222"), "SmoothPlastic"
    if part == "Acc_Head_Extras":
        if ex.get("headband"):
            return ex["headband"].get("color", o.get("trim", "#D64545")), "SmoothPlastic"
        if ex.get("glasses"):
            return ex["glasses"].get("frame", "#16181D"), "SmoothPlastic"
        return o.get("trim", "#8E98A6"), "SmoothPlastic"
    if part == "Acc_UpperTorso_Clothes":
        return o.get("top", "#222222"), "SmoothPlastic"
    if part == "Acc_UpperTorso_Extras":
        if ex.get("coat"):
            return ex["coat"].get("color", o.get("top", "#222222")), "SmoothPlastic"
        if glow:
            return glow.get("color", "#35C8FF"), "Neon"
        return o.get("trim", "#8E98A6"), "SmoothPlastic"
    if part == "Acc_LowerTorso_Clothes":
        return o.get("pants", "#222222"), "SmoothPlastic"
    if part == "Acc_LowerTorso_Extras":
        if ex.get("skirt"):
            return ex["skirt"].get("color", o.get("pants", "#222222")), "SmoothPlastic"
        return o.get("belt", "#222222"), "SmoothPlastic"
    if part.endswith("UpperArm_Clothes"):
        return o.get("sleeves", o.get("top", "#222222")), "SmoothPlastic"
    if part.endswith("LowerArm_Clothes"):
        return o.get("forearms", o.get("sleeves", "#222222")), "SmoothPlastic"
    if part.endswith("Hand_Clothes"):
        return o.get("hands", spec.get("skin", "#E0B090")), "SmoothPlastic"
    if part.endswith("Hand_Extras"):
        return o.get("trim", "#8E98A6"), "SmoothPlastic"
    if part.endswith("UpperLeg_Clothes"):
        return o.get("pants", "#222222"), "SmoothPlastic"
    if part.endswith("LowerLeg_Clothes"):
        return o.get("socks", "#F4F4F6"), "SmoothPlastic"
    if part.endswith("Foot_Clothes"):
        return o.get("shoes", "#222222"), "SmoothPlastic"
    return o.get("trim", "#8E98A6"), "SmoothPlastic"


def stage1_edits(row: dict, spec: dict, reg_unit: dict, cov: dict) -> list[dict]:
    """4 exact edits per stage 1 character on distinct accessory parts.

    Live MeshPart.Color multiplies the authored vertex colour, so every edit is a tint and the
    after colour is the exact component-wise multiply (authored x tint). Candidate parts are
    ranked with the same read formula so each choice improves the character's read.
    """
    parts = {a["name"] for a in reg_unit["accessories"]}
    rarity_hex = row["rarityHex"]
    edits: list[dict] = []
    used: set[str] = set()

    def score(edits_so_far: list[dict]) -> float:
        return after_scores(row, spec, paint_table(edits_so_far), cov)["readMean"]

    # 1. rarity accent: pick the candidate part that gives the best modelled read.
    accent_cands = [c for c in ("Acc_UpperTorso_Extras", "Acc_LowerTorso_Extras", "Acc_LeftHand_Extras", "Acc_RightHand_Extras", "Acc_Head_Extras") if c in parts]
    best_accent = None
    best_score = -1.0
    for cand in accent_cands:
        before, _ = part_authored(spec, cand)
        after = multiply(before, rarity_hex)
        e = {
            "unit": row["id"],
            "kind": "recolor",
            "part": cand,
            "role": "rarity-accent",
            "before": {"color": before, "material": "asset"},
            "tint": rarity_hex,
            "after": {"color": after, "material": "Neon" if "Extras" in cand else "SmoothPlastic"},
            "why": f"tint {cand} with the {row['rarity']} colour {rarity_hex}: {before} -> {after}",
        }
        s = score([e])
        if s > best_score:
            best_score, best_accent = s, e
    if best_accent is not None:
        edits.append(best_accent)
        used.add(best_accent["part"])

    # 2. body contrast: darken the darker of top and pants so the two body blocks separate.
    top_part, pants_part = "Acc_UpperTorso_Clothes", "Acc_LowerTorso_Clothes"
    if top_part in parts and pants_part in parts and top_part not in used and pants_part not in used:
        top_c, _ = part_authored(spec, top_part)
        pants_c, _ = part_authored(spec, pants_part)
        before_con = contrast(top_c, pants_c)
        target_part = pants_part if lum(pants_c) <= lum(top_c) else top_part
        target_c = pants_c if target_part == pants_part else top_c
        other_c = top_c if target_part == pants_part else pants_c
        best = None
        for tint, label in (("#C8D0E0", "light-shade"), ("#9AA4BA", "slate"), ("#6E7890", "graphite"), ("#46506A", "deep-navy"), ("#2E3446", "ink")):
            after = multiply(target_c, tint)
            c = contrast(after, other_c)
            best = (c, tint, label, after)
            if c >= 3.0:
                break
        c, tint, label, after = best
        used.add(target_part)
        edits.append({
            "unit": row["id"],
            "kind": "recolor",
            "part": target_part,
            "role": "body-contrast",
            "before": {"color": target_c, "material": "asset"},
            "tint": tint,
            "after": {"color": after, "material": "SmoothPlastic"},
            "why": f"top/pants contrast {before_con:.2f}x -> {c:.2f}x ({label} tint on {target_part})",
        })

    # 3. hair material: explicit white tint (true authored colour) + matte SmoothPlastic.
    hairpart = "Acc_Head_Hair"
    if hairpart in parts and hairpart not in used:
        before, _ = part_authored(spec, hairpart)
        used.add(hairpart)
        edits.append({
            "unit": row["id"],
            "kind": "material",
            "part": hairpart,
            "role": "hair-material",
            "before": {"color": before, "material": "asset"},
            "tint": "#FFFFFF",
            "after": {"color": before, "material": "SmoothPlastic"},
            "why": "white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint",
        })

    # 4. swap two remaining accessory parts: A takes B's hue, B carries the rarity accent.
    pool = [p for p in ("Acc_Head_Extras", "Acc_LowerTorso_Extras", "Acc_LeftFoot_Clothes", "Acc_LeftLowerLeg_Clothes", "Acc_LeftLowerArm_Clothes", "Acc_RightHand_Extras", "Acc_LeftHand_Extras", "Acc_LeftUpperLeg_Clothes", "Acc_LeftUpperArm_Clothes", "Acc_RightUpperArm_Clothes", "Acc_RightFoot_Clothes") if p in parts and p not in used]
    best_pair_edit = None
    best_pair_score = -1.0
    for i in range(len(pool)):
        for j in range(i + 1, len(pool)):
            a, b = pool[i], pool[j]
            ca, ma = part_authored(spec, a)
            cb, mb = part_authored(spec, b)
            if dist(ca, cb) < 28.0:
                continue
            after_a = multiply(ca, cb)
            after_b = multiply(cb, rarity_hex)
            e = {
                "unit": row["id"],
                "kind": "swap",
                "part": a,
                "otherPart": b,
                "role": "part-swap",
                "before": {"color": ca, "material": "asset"},
                "otherBefore": {"color": cb, "material": "asset"},
                "tint": cb,
                "otherTint": rarity_hex,
                "after": {"color": after_a, "material": ma},
                "otherAfter": {"color": after_b, "material": "Neon" if "Extras" in b else mb},
                "why": f"swap role: {a} takes the hue of {b} ({ca} -> {after_a}); {b} carries the rarity accent ({cb} -> {after_b})",
            }
            s = score(edits + [e])
            if s > best_pair_score:
                best_pair_score, best_pair_edit = s, e
    if best_pair_edit is not None:
        edits.append(best_pair_edit)
    return edits


def paint_table(edits: list[dict]) -> dict:
    """Collapse edits into one unique paint row per accessory part (module data table)."""
    paint: dict[str, dict] = {}
    for e in edits:
        paint[e["part"]] = {"tint": e["tint"], "color": e["after"]["color"], "material": e["after"]["material"], "before": e["before"]["color"]}
        if e["kind"] == "swap":
            paint[e["otherPart"]] = {"tint": e["otherTint"], "color": e["otherAfter"]["color"], "material": e["otherAfter"]["material"], "before": e["otherBefore"]["color"]}
    return paint


def after_scores(row: dict, spec: dict, paint: dict, cov: dict) -> dict:
    """Model the same read formula on the after palette (top, pants, accent, hair from paint)."""
    f = walk_spec(spec, "unit")
    if "Acc_UpperTorso_Clothes" in paint:
        f["top"] = paint["Acc_UpperTorso_Clothes"]["color"]
    if "Acc_LowerTorso_Clothes" in paint:
        f["pants"] = paint["Acc_LowerTorso_Clothes"]["color"]
    if "Acc_Head_Hair" in paint:
        f["hair"] = paint["Acc_Head_Hair"]["color"]
    for p in ("Acc_UpperTorso_Extras", "Acc_LowerTorso_Extras", "Acc_LeftHand_Extras", "Acc_RightHand_Extras", "Acc_Head_Extras"):
        if p in paint:
            f["accent"] = paint[p]["color"]
            break
    if "Acc_LowerTorso_Extras" in paint and "Acc_UpperTorso_Extras" not in paint:
        f["accent"] = paint["Acc_LowerTorso_Extras"]["color"]
    rf = rarity_fit(f)
    sc = read_scores(f, cov, rf)
    return {**sc, "rarityClashAfter": rf["clash"], "trimContrastAfter": rf["trimContrast"]}


# ------------------------------------------------------------------------------- stage 2 edits

STAGE2_UNIT_PLAN = [
    # id: (new hair, new outfit, extras to add/keep, palette accent note)
    ("p3-02", {"hair": "short", "outfit": "school_gakuran", "add": ["headband", "glow"], "tone": "cool"}),
    ("p4-01", {"hair": "ponytail", "outfit": "school_blazer", "add": ["hairclip", "glow"], "tone": "warm"}),
    ("p5-03", {"hair": "twin", "outfit": "preppy_girl", "add": ["skirt", "hairclip", "glow"], "tone": "cool"}),
    ("p5-02", {"hair": "spiky", "outfit": "casual", "add": ["headband", "glow"], "tone": "warm"}),
    ("p3-03", {"hair": "bob", "outfit": "preppy_girl", "add": ["skirt", "hairclip", "glow"], "tone": "cool"}),
    ("p4-03", {"hair": "ponytail", "outfit": "preppy_girl", "add": ["hairclip", "glow"], "tone": "warm"}),
    ("p6-07", {"hair": "spiky", "outfit": "long_coat", "add": ["coat", "glow"], "tone": "cool"}),
    ("p6-06", {"hair": "bob", "outfit": "school_blazer", "add": ["hairclip", "glow"], "tone": "warm"}),
    ("p6-08", {"hair": "short", "outfit": "long_coat", "add": ["coat", "glow"], "tone": "cool"}),
    ("p1-01", {"hair": "messy", "outfit": "casual", "add": ["headband", "glow"], "tone": "warm"}),
]

STAGE2_GUARDIAN_PLAN = {
    # 2 weakest guardians get new accent pieces in their own zone colour (built by guardian_stage2 wrapper)
    "g2": {"extra": "shoulder lockers", "accent": "#00D4FF"},
    "g1": {"extra": "newsprint crown fins", "accent": "#FF8A2B"},
}


def make_stage2_spec(sid: str, plan: dict) -> dict:
    spec = json.loads((SPECS / f"{sid}.json").read_text(encoding="utf-8"))
    ex = dict(spec.get("extras") or {})
    o = dict(spec["outfit"])
    # new outfit/hair geometry comes from the existing spec builders (new accessory meshes).
    if plan["hair"] != spec["hair"]["style"]:
        # the mesh builder only reads hair.style/color/highlight; keep the colour, change the shape.
        spec["hair"]["style"] = plan["hair"]
    o["style"] = plan["outfit"]
    # stronger two-tone body so the silhouette reads at 100 studs.
    if plan["tone"] == "warm":
        o["top"] = "#E8743B"
        o["sleeves"] = "#E8743B"
        o["forearms"] = "#F0E2CC"
        o["pants"] = "#2C3550"
        o["trim"] = "#FFD447"
        o["collar"] = "#F5EEE0"
        o["cuffs"] = "#F5EEE0"
        spec["hair"]["highlight"] = lighten(spec["hair"]["color"], 0.35)
    else:
        o["top"] = "#2C5FA8"
        o["sleeves"] = "#2C5FA8"
        o["forearms"] = "#DCE6F5"
        o["pants"] = "#20283A"
        o["trim"] = "#7FE3FF"
        o["collar"] = "#F1F5FB"
        o["cuffs"] = "#F1F5FB"
        spec["hair"]["highlight"] = lighten(spec["hair"]["color"], 0.35)
    # add the new extras as accessory geometry.
    add = list(dict.fromkeys(list(plan["add"]) + list(ex.keys())))
    for k in add:
        if k in ex:
            continue
        if k == "headband":
            ex["headband"] = {"color": o["trim"], "bow": False, "trim": "#F5EEE0"}
        elif k == "glow":
            ex["glow"] = {"color": o["trim"], "strength": 3.0, "chest": True, "cuffs": True, "buckle": True}
        elif k == "skirt":
            ex["skirt"] = {"color": o["pants"], "length": 0.72, "trim": o["trim"]}
        elif k == "hairclip":
            ex["hairclip"] = True
        elif k == "coat":
            ex["coat"] = {"length": "long", "color": o["pants"], "inner": o["trim"]}
        elif k == "glasses":
            ex["glasses"] = {"frame": "#16181D", "lens": "#9FC3D9", "shape": "round"}
    # keep face present
    spec["face"] = spec.get("face") or {"expression": "calm", "eye": "#2A1C14"}
    spec["outfit"] = o
    spec["extras"] = ex
    return spec


# ------------------------------------------------------------------------------- main


def main() -> None:
    rows = build_audit()
    units = [r for r in rows if r["kind"] == "unit"]
    guards = [r for r in rows if r["kind"] == "guardian"]
    units_sorted = sorted(units, key=lambda r: (r["readMean"], r["read30"], r["id"]))
    guards_sorted = sorted(guards, key=lambda r: (r["readMean"], r["read30"], r["id"]))
    rank = {r["id"]: i + 1 for i, r in enumerate(units_sorted)}
    for r in rows:
        r["readRank"] = rank.get(r["id"], None)
        r["plain"] = (r["readMean"] < 40.0) and (len(r["extras"]) <= 1 or r["colourCount"] <= 9)
    looks = lookalike_groups(rows)

    stage1_ids = [r["id"] for r in units_sorted[:15]]
    stage2_ids = [r["id"] for r in units_sorted[15:25]]
    stage2_guards = [r["id"] for r in guards_sorted[:2]]
    reg = json.loads((REPO / "blender" / "r15_accessories_v78.json").read_text(encoding="utf-8"))

    stage1 = []
    for sid in stage1_ids:
        row = next(r for r in rows if r["id"] == sid)
        spec = json.loads((SPECS / f"{sid}.json").read_text(encoding="utf-8"))
        build_facts = load_build(sid, "unit")
        cov = head_coverage(build_facts)
        edits = stage1_edits(row, spec, reg["units"][sid], cov)
        paint = paint_table(edits)
        aft = after_scores(row, spec, paint, cov)
        stage1.append({
            "unit": sid,
            "module": reg["units"][sid]["module"],
            "modelAssetId": reg["units"][sid]["modelAssetId"],
            "manhwa": row["manhwa"],
            "rarity": row["rarity"],
            "readRank": row["readRank"],
            "rarityHex": row["rarityHex"],
            "read30Before": row["read30"],
            "read100Before": row["read100"],
            "read30After": aft["read30"],
            "read100After": aft["read100"],
            "rarityClashBefore": row["clash"],
            "rarityClashAfter": aft["rarityClashAfter"],
            "accessoryCount": row["accessoryCount"],
            "accessoryTriangles": row["accessoryTriangles"],
            "paint": paint,
            "edits": edits,
        })

    # Stage 2 unit specs
    specs_dir = HERE / "specs"
    specs_dir.mkdir(parents=True, exist_ok=True)
    plan_by_id = {p[0]: p[1] for p in STAGE2_UNIT_PLAN}
    stage2_units = []
    for sid in stage2_ids:
        plan = plan_by_id.get(sid)
        if plan is None:
            # deterministic fallback plan for any id not listed above
            plan = {"hair": "spiky", "outfit": "long_coat", "add": ["glow", "coat"], "tone": "cool"}
        new_spec = make_stage2_spec(sid, plan)
        (specs_dir / f"{sid}.json").write_text(json.dumps(new_spec, indent=1) + "\n", encoding="utf-8")
        row = next(r for r in rows if r["id"] == sid)
        stage2_units.append({
            "unit": sid,
            "manhwa": row["manhwa"],
            "rarity": row["rarity"],
            "readRank": row["readRank"],
            "spec": f"devtools/qcunitv81/specs/{sid}.json",
            "changes": {
                "hair": f"{row['hairShape']} -> {plan['hair']}",
                "outfit": f"{row['outfitStyle']} -> {plan['outfit']}",
                "extrasAdded": [k for k in plan["add"] if k not in row["extras"]],
                "tone": plan["tone"],
            },
            "budget": TRI_CAP,
        })

    # Stage 2 guardian staging: modified specs and designs for the 2 weakest guardians
    gdir = HERE / "guardian_stage2"
    (gdir / "guardians" / "specs").mkdir(parents=True, exist_ok=True)
    src_designs = json.loads((REPO / "guardians" / "designs.json").read_text(encoding="utf-8"))
    gdesigns = {"guardians": []}
    stage2_guards_out = []
    for gid in stage2_guards:
        spec = json.loads((GSPECS / f"{gid}.json").read_text(encoding="utf-8"))
        plan = STAGE2_GUARDIAN_PLAN.get(gid, {"extra": "accent fins", "accent": spec["colors"].get("accent", "#FF8A2B")})
        # stronger accent contrast: trim and glow use the zone accent, body gets a lighter face panel
        c = dict(spec["colors"])
        c["accent"] = plan["accent"]
        c["glow"] = plan["accent"]
        c["trim_dark"] = darken(c.get("trim", plan["accent"]), 0.35)
        spec["colors"] = c
        spec["title"] = spec.get("title", "") + f" + V81 {plan['extra']}"
        (gdir / "guardians" / "specs" / f"{gid}.json").write_text(json.dumps(spec, indent=1) + "\n", encoding="utf-8")
        for d in src_designs["guardians"]:
            if d["id"] == gid:
                nd = dict(d)
                nd["accent"] = plan["accent"]
                gdesigns["guardians"].append(nd)
        grow = next(r for r in rows if r["id"] == gid)
        stage2_guards_out.append({
            "guardian": gid,
            "manhwa": grow["manhwa"],
            "name": spec["name"],
            "readRank": sorted(guards_sorted, key=lambda r: r["id"]).index(grow) + 1,
            "shape": spec.get("silhouette", {}).get("shape"),
            "spec": f"devtools/qcunitv81/guardian_stage2/guardians/specs/{gid}.json",
            "extra": plan["extra"],
            "accent": plan["accent"],
            "budget": TRI_CAP,
        })
    (gdir / "designs.json").write_text(json.dumps(gdesigns, indent=1) + "\n", encoding="utf-8")

    stage3 = {
        "unitsRemaining": 55 - 25,
        "guardiansRemaining": 6 - 2,
        "reuseStage1Edits": 55 - 15,
        "fullRebuildNewMeshes": 55,
        "timeMinutes": {"stage1PerUnit": 4, "stage2PerUnit": 25, "renderPerCharacter": 1.5},
        "costUsd": {"blender": 0, "uploads": 0, "total": 0},
        "note": "Blender and local tooling are free; uploads go to the existing group asset budget. Stage 3 is plan only.",
    }

    data = {
        "schema": 1,
        "pass": "QC Unit Look V81",
        "marker": "QcUnitV81",
        "markerValue": "V81-QC",
        "versionRule": "GameConfig.Version is never touched by this pass",
        "triCap": TRI_CAP,
        "bodyTriangles": BODY_TRI,
        "rarityHex": RARITY_HEX,
        "rules": {
            "r15BodyUntouched": True,
            "standardR15Only": True,
            "accessoryTrianglesOnly": True,
            "accessoryBudget": TRI_CAP,
            "noPaidItems": True,
            "neverPublic": True,
            "navyGlassPaletteUntouched": True,
            "titlesPlainTextOnly": True,
            "freePacksOnly": True,
            "noPvp": True,
            "placeNotEditedByThisPass": True,
            "noUploadsByThisPass": True,
            "gameConfigVersionUntouched": True,
        },
        "stage1Units": stage1,
        "stage1ChangeCount": sum(len(s["edits"]) for s in stage1),
        "stage2Units": stage2_units,
        "stage2Guardians": stage2_guards_out,
        "stage3": stage3,
    }
    (HERE / "qcunit_v81.json").write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8")
    audit = {
        "schema": 1,
        "pass": "QC Unit Look V81",
        "count": len(rows),
        "units": len(units),
        "guardians": len(guards),
        "rows": rows,
        "rankedUnitIds": [r["id"] for r in units_sorted],
        "rankedGuardianIds": [r["id"] for r in guards_sorted],
        "lookalikes": looks,
        "plain": [r["id"] for r in rows if r["plain"]],
        "rarityClash": [r["id"] for r in rows if r["clash"]],
        "stage1Ids": stage1_ids,
        "stage2Ids": stage2_ids,
        "stage2GuardianIds": stage2_guards,
        "budget": {
            "allWithin3000": all(r["withinBudget"] for r in rows),
            "maxAccessoryTriangles": max(r["accessoryTriangles"] for r in rows),
            "minAccessoryTriangles": min(r["accessoryTriangles"] for r in rows),
            "totalAccessoryTriangles": sum(r["accessoryTriangles"] for r in rows),
            "allBody192": all(r["bodyTriangles"] == BODY_TRI for r in rows),
        },
    }
    (HERE / "audit_v81.json").write_text(json.dumps(audit, indent=1) + "\n", encoding="utf-8")

    print(f"rows={len(rows)} stage1={len(stage1)} edits={data['stage1ChangeCount']} stage2Units={len(stage2_units)} stage2Guardians={len(stage2_guards_out)}")
    print("weakest 15:", ", ".join(stage1_ids))
    print("plain:", ", ".join(audit["plain"]))
    print("clash:", ", ".join(audit["rarityClash"]))
    print("stage2:", ", ".join(stage2_ids), "| guardians:", ", ".join(stage2_guards))
    for r in units_sorted[:25]:
        print(f"  {r['readRank']:2} {r['id']} mean={r['readMean']:5.1f} r30={r['read30']:5.1f} r100={r['read100']:5.1f} clash={r['clash']} cov={r['headFaces']}/6 cols={r['colourCount']} extras={len(r['extras'])} {r['manhwa']}")


if __name__ == "__main__":
    main()
