#!/usr/bin/env python3
"""build_qctrees_s3.py: build devtools/qctreesv80/qctrees_stage3_v80.json (QC Trees & Nature V80, stage 3).

Stage 3 is the zone verge layer. It reads the saved place dump (zone_scene.json), the stage 1+2 spec
(qctrees_v80.json), the audit (audit_v80.json), the texture ledger (terrain_v78/textures/asset_ids.json)
and the zone gates (zonedress_v80.json), then writes ONE spec that the apply script, the tests and the
renderers all read.

Design (fixed by the 2,995 draw-call ceiling):
  * 18 new Parts = 6 zones x 3 (QCGrass_pN lawn strip, QCBush_pN shrub block, QCRock_pN rock slab).
  * Every part is a single Block with Texture children from the existing terrain_v78 pool (no uploads).
  * No removals. No yard parts: 0 palm anchors restored (see "palms" in the spec for the numbers).

Run: python3 devtools/qctreesv80/build_qctrees_s3.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / "devtools/qctreesv80"
SCENE = json.loads((DIR / "zone_scene.json").read_text())
S2 = json.loads((DIR / "qctrees_v80.json").read_text())
AUDIT = json.loads((DIR / "audit_v80.json").read_text())
ASSETS = json.loads((ROOT / "terrain_v78/textures/asset_ids.json").read_text())["textures"]
DRES = json.loads((ROOT / "devtools/zonedressv80/zonedress_v80.json").read_text())
GATES = {z["id"]: z["gateZ"] for z in DRES["zones"]}

PASS = "QC Trees & Nature V80"
VERSION = "0.82.0"
STAGE = 3
MARKER = "QCTreesS3"
PREREQ_PATH = "Workspace/MapAdditions/Yard/Trees"
PREREQ_MARKER = "QCTreesV80"
PREREQ_VALUE = "0.82.0"
FOLDER = "Workspace.MapAdditions.ZoneNatureV80"

GROUND_TOP = 16.20          # Ground_pN_Base top
KERB_X0 = -201.65           # Ground_pN_CurbL left face (left apron outer edge)
WALL_MARGIN = 0.04          # gap between wall face and lawn strip
KERB_MARGIN = 0.04          # gap between lawn strip and kerb
STRIP_MAX_W = 6.0           # cap the lawn strip width
STRIP_T = 0.26              # lawn strip thickness
STRIP_SINK = 0.03           # lawn strip sinks this much into the ground
BUSH_X_MAX = 1.55
BUSH_Z = 1.55
BUSH_H = 1.55
BUSH_END = 2.3              # bush centre distance from the gate-side strip end
ROCK_X_MAX = 1.50
ROCK_Z = 1.90
ROCK_H = 0.95
ROCK_END = 2.3              # rock centre distance from the far strip end
ROCK_SINK = 0.05
GRASS_TILE = 8.0
BUSH_TILE = 2.2
ROCK_TILE = 1.8

# Per zone: the free z run on the left apron (wall to kerb) chosen from zone_scene.json.
# Verified below: a near wall run covers the whole range and nothing else stands there.
STRIP_LEN = 24.0
STRIPS = {
    "p1": (214.0, 214.0 + STRIP_LEN),
    "p2": (59.0, 59.0 + STRIP_LEN),
    "p3": (-88.0, -88.0 + STRIP_LEN),
    "p4": (-366.0, -366.0 + STRIP_LEN),
    "p5": (-504.0, -504.0 + STRIP_LEN),
    "p6": (-756.0, -756.0 + STRIP_LEN),
}

RUNTIME_PARTS = 893
WS_PARTS_OFFSET = 1        # saved Terrain counts as a rendered part in perfv44
GUI_PANELS = 97
RUNTIME_PANELS = 9
DRAW_CALL_EXTRA = 11       # drawCalls = (saved + runtime) + 11 (measured on 0.84.0)
CAP = 3000
PROXY_CEILING = 2995


def r2(v):
    return round(v + 0.0, 2)


def r3(v):
    return round(v + 0.0, 3)


def aabb(p):
    """World AABB of a part: rot is the 3x3 rotation matrix (rows) from the dump, world = R * local + pos."""
    x, y, z = p["pos"]
    sx, sy, sz = p["size"]
    r = p["rot"]
    R = ((r[0], r[1], r[2]), (r[3], r[4], r[5]), (r[6], r[7], r[8]))
    mn = [1e9, 1e9, 1e9]
    mx = [-1e9, -1e9, -1e9]
    for a in (-1, 1):
        for b in (-1, 1):
            for c in (-1, 1):
                v = (a * sx / 2, b * sy / 2, c * sz / 2)
                for i in range(3):
                    w = (x, y, z)[i] + R[i][0] * v[0] + R[i][1] * v[1] + R[i][2] * v[2]
                    mn[i] = min(mn[i], w)
                    mx[i] = max(mx[i], w)
    return (mn[0], mx[0], mn[1], mx[1], mn[2], mx[2])


def yaw_of(p):
    import math
    r = p["rot"]
    return abs(math.degrees(math.atan2(-r[2], r[0])))


def rotated_aabb(pos, size, yaw_deg):
    """World AABB of a Block with size (x, y, z) at pos, yawed about Y."""
    import math
    c, s = abs(math.cos(math.radians(yaw_deg))), abs(math.sin(math.radians(yaw_deg)))
    hx = size[0] * c / 2 + size[2] * s / 2
    hz = size[0] * s / 2 + size[2] * c / 2
    return (pos[0] - hx, pos[0] + hx, pos[1] - size[1] / 2, pos[1] + size[1] / 2, pos[2] - hz, pos[2] + hz)


def overlaps(a, b, eps=1e-6):
    return a[0] < b[1] - eps and b[0] < a[1] - eps and a[2] < b[3] - eps and b[2] < a[3] - eps and a[4] < b[5] - eps and b[4] < a[5] - eps


def tex(key, face, tint, tile):
    meta = ASSETS[key]
    assert meta.get("assetId"), key
    return {
        "key": key,
        "face": face,
        "tint": tint,
        "tinted": tint.upper() != "#FFFFFF",
        "tileU": tile,
        "tileV": tile,
        "assetId": "rbxassetid://" + str(meta["assetId"]),
    }


zones_out = []
props_out = []
for zi, z in enumerate(S2["zones"]):
    zid = z["id"]
    skin = z["skin"]
    gate = GATES[zid]
    scene = SCENE["zones"][zid]
    parts = scene["parts"]
    zs0, zs1 = STRIPS[zid]

    # Base ground + kerb from the dump.
    base = [p for p in parts if p["name"] == f"Ground_{zid}_Base"]
    assert len(base) == 1, f"{zid}: base ground not found"
    bb = aabb(base[0])
    assert abs(bb[3] - GROUND_TOP) < 0.01, f"{zid}: base top {bb[3]}"
    assert bb[4] + 2.0 <= zs0 and zs1 <= bb[5] - 2.0, f"{zid}: strip z outside base ground"
    kerbs = [p for p in parts if p["name"] == f"Ground_{zid}_CurbL"]
    assert len(kerbs) == 1, f"{zid}: left kerb not found"
    kerb_x0 = aabb(kerbs[0])[0]
    assert abs(kerb_x0 - KERB_X0) < 0.01, f"{zid}: kerb x0 {kerb_x0}"

    # Left near-wall runs (RunWall_*, not Glow/Cap): the wall inner face must cover the strip z range.
    walls = []
    for p in parts:
        n = p["name"]
        if not n.startswith("RunWall_") or "Glow" in n or "Cap" in n:
            continue
        a = aabb(p)
        if a[1] < -202.0 and a[0] < -202.0 and (a[3] - a[2]) >= 9.0 and yaw_of(p) < 0.5:
            walls.append((a[4], a[5], a[1], n))
    cover = [w for w in walls if w[0] <= zs0 + 1e-6 and w[1] >= zs1 - 1e-6]
    if cover:
        wall_inner = max(w[2] for w in cover)
        assert -215.5 <= wall_inner <= -202.0, f"{zid}: wall inner {wall_inner}"
        anchor = "wall"
        sx0 = wall_inner + WALL_MARGIN
        sx1 = min(kerb_x0 - KERB_MARGIN, sx0 + STRIP_MAX_W)
    else:
        # No near wall run along this stretch (open frontage): hug the kerb instead.
        anchor = "kerb"
        wall_inner = None
        sx1 = kerb_x0 - KERB_MARGIN
        sx0 = sx1 - STRIP_MAX_W
    sw = sx1 - sx0
    assert sw >= 1.5, f"{zid}: strip width {sw}"
    cx = (sx0 + sx1) / 2
    scx = (zs0 + zs1) / 2
    strip_y0 = GROUND_TOP - STRIP_SINK
    strip_y1 = strip_y0 + STRIP_T
    assert abs(strip_y1 - (GROUND_TOP - STRIP_SINK + STRIP_T)) < 1e-9
    strip_top = strip_y1

    odd = (zi % 2 == 0)
    bush_yaw = 5.0 if odd else -5.0
    rock_yaw = -8.0 if odd else 8.0

    grass_pos = [r3(cx), r3(strip_y0 + STRIP_T / 2), r3(scx)]
    grass_size = [r3(sw), STRIP_T, r3(zs1 - zs0)]
    bush_w = r3(min(BUSH_X_MAX, sw - 0.30))
    bush_pos = [r3(cx), r3(strip_top + BUSH_H / 2), r3(zs1 - BUSH_END)]
    bush_size = [bush_w, BUSH_H, BUSH_Z]
    rock_w = r3(min(ROCK_X_MAX, sw - 0.42))
    rock_pos = [r3(cx), r3(strip_top - ROCK_SINK + ROCK_H / 2), r3(zs0 + ROCK_END)]
    rock_size = [rock_w, ROCK_H, ROCK_Z]

    rock_top_tint = "#FFFFFF" if skin["stoneTex"] == "curb_stone" else skin["stone"]
    rock_front_tint = "#FFFFFF" if skin["stoneTex"] == "curb_stone" else skin["stoneDark"]

    zprops = [
        {
            "name": f"QCGrass_{zid}",
            "kind": "lawn",
            "role": "verge",
            "zone": zid,
            "skin": zid,
            "shape": "Block",
            "size": grass_size,
            "pos": grass_pos,
            "yaw": 0.0,
            "pitch": 0.0,
            "roll": 0.0,
            "colour": skin["leafDark"],
            "material": "SmoothPlastic",
            "solid": False,
            "tris": 12,
            "textures": [tex("hub_lawn", "Top", "#FFFFFF", GRASS_TILE)],
            "variantName": "Verge Lawn Strip",
            "note": "one Block lawn strip along the left wall base; hub_lawn is untinted (full colour)",
        },
        {
            "name": f"QCBush_{zid}",
            "kind": "bush",
            "role": "shrub",
            "zone": zid,
            "skin": zid,
            "shape": "Block",
            "size": bush_size,
            "pos": bush_pos,
            "yaw": bush_yaw,
            "pitch": 0.0,
            "roll": 0.0,
            "colour": skin["leafMid"],
            "material": "SmoothPlastic",
            "solid": False,
            "tris": 12,
            "textures": [tex("asphalt_road", "Top", skin["leafLight"], BUSH_TILE)],
            "variantName": "Verge Shrub Block",
            "note": "one Block shrub standing on the lawn strip near the gate-side end",
        },
        {
            "name": f"QCRock_{zid}",
            "kind": "rock",
            "role": "stone",
            "zone": zid,
            "skin": zid,
            "shape": "Block",
            "size": rock_size,
            "pos": rock_pos,
            "yaw": rock_yaw,
            "pitch": 0.0,
            "roll": 0.0,
            "colour": skin["stone"],
            "material": "Slate",
            "solid": False,
            "tris": 12,
            "textures": [
                tex(skin["stoneTex"], "Top", rock_top_tint, ROCK_TILE),
                tex(skin["stoneTex"], "Front", rock_front_tint, ROCK_TILE),
            ],
            "variantName": "Verge Rock Slab",
            "note": "one Block rock slab on the lawn strip near the far end; slab_apron tinted stone/stoneDark (p5: curb_stone untinted)",
        },
    ]

    # Validation against the saved place: each prop stays inside the strip footprint, and its AABB
    # must not overlap any existing part near the lane (except the terrain object and the base ground).
    strip_box = (sx0, sx1, strip_y0, strip_y1, zs0, zs1)
    for p in parts:
        n = p["name"]
        if n == "Terrain" or n == f"Ground_{zid}_Base":
            continue
        if overlaps(strip_box, aabb(p), 1e-3):
            raise AssertionError(f"{zid}: lawn strip overlaps {n}: strip {tuple(round(v, 2) for v in strip_box)} vs {tuple(round(v, 2) for v in aabb(p))}")
    for pr in zprops:
        a = rotated_aabb(pr["pos"], pr["size"], pr["yaw"])
        assert a[0] >= sx0 - 1e-3 and a[1] <= sx1 + 1e-3, f"{pr['name']}: x footprint {a[0]:.2f}..{a[1]:.2f} outside strip {sx0:.2f}..{sx1:.2f}"
        assert a[4] >= zs0 - 1e-3 and a[5] <= zs1 + 1e-3, f"{pr['name']}: z footprint outside strip"
        assert a[2] >= GROUND_TOP - 0.1, f"{pr['name']}: sinks too deep"
        for p in parts:
            n = p["name"]
            if n == "Terrain" or n == f"Ground_{zid}_Base" or n == f"Ground_{zid}_Road" or n == f"Ground_{zid}_CurbL":
                continue
            pa = aabb(p)
            if overlaps(a, pa, 1e-3):
                raise AssertionError(f"{pr['name']} overlaps {n}: {a} vs {pa}")
        pr["bounds"] = {
            "minX": r3(a[0]), "maxX": r3(a[1]), "minY": r3(a[2]), "maxY": r3(a[3]), "minZ": r3(a[4]), "maxZ": r3(a[5]),
        }
        pr["folder"] = f"{FOLDER}.{zid}"
        pr["path"] = f"{FOLDER}.{zid}.{pr['name']}"
        props_out.append(pr)

    zones_out.append({
        "id": zid,
        "gateZ": gate,
        "title": z["title"],
        "manhwa": z["manhwa"],
        "skin": zid,
        "anchor": anchor,
        "wallInnerX": (r2(wall_inner) if wall_inner is not None else None),
        "kerbX0": r2(kerb_x0),
        "strip": {
            "x0": r2(sx0), "x1": r2(sx1), "y0": r3(strip_y0), "y1": r3(strip_y1),
            "z0": zs0, "z1": zs1, "width": r2(sw), "length": r2(zs1 - zs0),
        },
        "props": [pr["name"] for pr in zprops],
        "parts": len(zprops),
        "triangles": sum(pr["tris"] for pr in zprops),
        "textureChildren": sum(len(pr["textures"]) for pr in zprops),
    })

n_parts = len(props_out)
n_tris = sum(p["tris"] for p in props_out)
tex_uses = [t for p in props_out for t in p["textures"]]
uniq_tex = sorted({t["key"] for t in tex_uses})
assert n_parts == 18, n_parts
assert n_tris == 216, n_tris
assert len(tex_uses) == 24, len(tex_uses)

# Palms: numbers for the report and the doc. Frond Palm = variant D (15 parts, 432 triangles).
palm_v = [v for v in S2["variants"] if v["name"] == "Frond Palm"][0]
removed_palms = [u for u in AUDIT["yardTrees"]["units"] if u.get("family") == "Palm" and u["key"] in S2["budget"]["removedPalmAnchors"]]
assert len(removed_palms) == 14, len(removed_palms)
palm_anchors = sorted([
    {"anchor": u["key"], "x": r2(u["centreX"]), "z": r2(u["centreZ"]), "oldParts": u["partCount"]}
    for u in removed_palms
], key=lambda a: int(a["anchor"].split("_")[1]))
palm_part_cost = palm_v["parts"]
palm_9_parts = palm_part_cost * 9

# Budget: stage 1+2 live numbers from the stage-1+2 spec, then +18 parts.
b2 = S2["budget"]
ws_before_live = b2["workspacePartsAfterLive"]          # 2071 non-terrain saved parts
ws_before_repo = b2["workspacePartsAfterRepo"]          # 2035
ws_after_live = ws_before_live + n_parts
ws_after_repo = ws_before_repo + n_parts
total_before = b2["partsTotalAfterLive"]                # 2964
total_after = ws_after_live + RUNTIME_PARTS             # +893
perfv_before = b2["perfv44AfterLive"]                   # 2965
perfv_after = ws_after_live + WS_PARTS_OFFSET + RUNTIME_PARTS
draw_before = total_before + DRAW_CALL_EXTRA            # 2975? measured 2976
# measured draw calls after stage 1+2 (live): saved 2,072 + runtime 893 + gui 97 + 9 - 95 hidden = 2,976
draw_before = (ws_before_live + WS_PARTS_OFFSET) + RUNTIME_PARTS + GUI_PANELS + RUNTIME_PANELS - 95
draw_after = draw_before + n_parts
assert total_after == 2982, total_after
assert perfv_after == 2983, perfv_after
assert draw_after == 2994, draw_after
assert total_after <= PROXY_CEILING and draw_after <= PROXY_CEILING and perfv_after <= CAP and draw_after <= CAP

spec = {
    "schema": "qctrees-stage3-v80/1",
    "pass": PASS,
    "stage": STAGE,
    "version": VERSION,
    "marker": MARKER,
    "folder": FOLDER,
    "modifiesPlace": False,
    "scope": "zone verge layer: 6 zones x 3 Block props (lawn strip, shrub block, rock slab); no yard parts, no removals",
    "prereq": {
        "path": PREREQ_PATH,
        "marker": PREREQ_MARKER,
        "value": PREREQ_VALUE,
        "note": "stage 3 fails closed unless stage 1+2 is applied (QCTreesV80 = 0.82.0 on Yard.Trees)",
    },
    "rules": S2["rules"],
    "limits": {
        "shapesAllowed": ["Block"],
        "partsPerZone": 3,
        "zones": 6,
        "newParts": 18,
        "noRemovals": True,
        "noYardParts": True,
        "noBallParts": True,
        "noUploads": True,
        "textureKeys": uniq_tex,
        "proxyCeiling": PROXY_CEILING,
        "cap": CAP,
    },
    "placements": {
        "kind": "zoneVerge",
        "rule": "left apron between the near left wall (unrotated RunWall_* inner face) and Ground_pN_CurbL; a 24-stud free z run with no other part in the strip box, 0.04 stud margin to wall and kerb, strip width capped at 6.0; where no near wall run exists (p3, open frontage) the strip hugs the kerb",
        "rowA": "QCBush_pN near the gate-side strip end (z1 - 2.3)",
        "rowB": "QCRock_pN near the far strip end (z0 + 2.3)",
        "yaw": "+5/-5 deg bush, -8/+8 deg rock, alternating by zone",
        "groundTop": GROUND_TOP,
    },
    "zones": zones_out,
    "props": props_out,
    "palms": {
        "asked": 9,
        "restored": 0,
        "removedAnchors": len(palm_anchors),
        "anchors": palm_anchors,
        "frondPalmVariant": palm_v["id"],
        "frondPalmName": palm_v["name"],
        "frondPalmParts": palm_part_cost,
        "frondPalmTriangles": palm_v["triangles"],
        "partsFor9": palm_9_parts,
        "partsAvailable": n_parts,
        "shortfall": palm_9_parts - n_parts,
        "blockedBy": [
            "draw-call proxy ceiling 2,995: stage 1+2 leaves 18 new parts (2,982 parts / 2,994 draw calls); 25 parts would give 3,001 draw calls",
            "Frond Palm variant D is 15 Parts (432 triangles): 9 restores = 135 parts",
            "the place has 0 MeshPart/SpecialMesh and the texture ledger has no palm mesh; new meshes need a Roblox upload (ROBLOX_API_KEY, forbidden by the no-new-uploads rule)",
        ],
        "options": [
            "allow a mesh upload and rebuild the Frond Palm as a 1-part MeshPart (9 palms = 9 parts, draw calls after: 2,985)",
            "free about 117 more parts in a later pass, then place 9 Frond Palms at the recorded anchors (135 parts)",
            "accept 1 restored palm per 15 parts: only 1 palm fits today (18 - 15 = 3 parts left, no zone layer)",
        ],
    },
    "removals": [],
    "uniqueTextures": uniq_tex,
    "textureChildren": len(tex_uses),
    "newTextures": ["hub_lawn"],
    "budget": {
        "newParts": n_parts,
        "newTriangles": n_tris,
        "removedParts": 0,
        "netParts": n_parts,
        "textureChildren": len(tex_uses),
        "uniqueTextureKeys": len(uniq_tex),
        "zones": len(zones_out),
        "partsPerZone": 3,
        "palmsRestored": 0,
        "rocksPerZone": 1,
        "bushesPerZone": 1,
        "lawnsPerZone": 1,
        "runtimeParts": RUNTIME_PARTS,
        "wsPartsOffset": WS_PARTS_OFFSET,
        "drawCallExtra": DRAW_CALL_EXTRA,
        "workspacePartsS2Repo": ws_before_repo,
        "workspacePartsS2Live": ws_before_live,
        "workspacePartsS3Repo": ws_after_repo,
        "workspacePartsS3Live": ws_after_live,
        "savedPartsAfterLive": ws_after_live + WS_PARTS_OFFSET,
        "partsTotalBeforeLive": total_before,
        "partsTotalAfterLive": total_after,
        "perfv44BeforeLive": perfv_before,
        "perfv44AfterLive": perfv_after,
        "drawCallsBeforeLive": draw_before,
        "drawCallsAfterLive": draw_after,
        "cap": CAP,
        "proxyCeiling": PROXY_CEILING,
        "marginParts": CAP - total_after,
        "marginDrawCalls": CAP - draw_after,
        "marginProxy": PROXY_CEILING - max(total_after, draw_after),
        "frondPalmParts": palm_part_cost,
        "palmsRestored": 0,
    },
    "rollback": {
        "command": "lune run devtools/qctreesv80/apply_qctrees_s3.luau --rollback --place <place>",
        "scope": "removes Workspace.MapAdditions.ZoneNatureV80 only; Yard.Trees (stage 1+2) stays",
        "markerCheck": "rollback refuses unless ZoneNatureV80.QCTreesS3 == 0.82.0",
    },
}

out = DIR / "qctrees_stage3_v80.json"
out.write_text(json.dumps(spec, indent=1) + "\n")
print(f"WROTE {out.relative_to(ROOT)}: {n_parts} parts, {n_tris} tris, {len(tex_uses)} textures ({','.join(uniq_tex)})")
for z in zones_out:
    s = z["strip"]
    print(f"  {z['id']}: anchor {z['anchor']} wall {z['wallInnerX']} strip x {s['x0']}..{s['x1']} ({s['width']}) z {s['z0']}..{s['z1']} ({s['length']}) gateZ {z['gateZ']}")
print(f"  palms: {spec['palms']['restored']}/{spec['palms']['asked']} restored, 9 Frond Palms = {palm_9_parts} parts, {spec['palms']['shortfall']} parts short")
print(f"  budget: parts {total_before} -> {total_after} (cap {CAP}), perfv44 {perfv_before} -> {perfv_after}, drawCalls {draw_before} -> {draw_after} (ceiling {PROXY_CEILING})")
