#!/usr/bin/env python3
"""Build the QC Helpers V81 data: QcHelpersV81.luau, audit_v81.json, render_scene.json and docs/QC_HELPERS_V81.md.

Reads the real live geometry from the three helper rig tables in
devtools/extracted/ServerStorage.Unit_<id>.luau (what the game actually spawns),
the standard R15 rig numbers from tools/unitpipe/lib/r15_rig.mjs (same numbers as
blender/r15_spec.py) and the helper triangle totals from asset_ids.json.

Run from the repo root:
    python3 devtools/qchelpersv81/build_qchelpersv81.py
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "devtools" / "qchelpersv81"

# Kept in step with tools/unitpipe/lib/r15_rig.mjs and blender/r15_spec.py.
R15_JOINTS = [
    ("Root", "HumanoidRootPart", "LowerTorso", (0, -1, 0), (0, -0.2, 0)),
    ("Waist", "LowerTorso", "UpperTorso", (0, 0.2, 0), (0, -0.849, 0)),
    ("Neck", "UpperTorso", "Head", (0, 0.849, 0), (0, -0.5758, 0)),
    ("LeftShoulder", "UpperTorso", "LeftUpperArm", (-0.9716, 0.5975, 0), (0.5005, 0.4189, 0)),
    ("LeftElbow", "LeftUpperArm", "LeftLowerArm", (0.0005, -0.3549, 0), (0.0005, 0.2748, 0)),
    ("LeftWrist", "LeftLowerArm", "LeftHand", (0.0005, -0.5322, 0), (0.0005, 0.1316, 0)),
    ("RightShoulder", "UpperTorso", "RightUpperArm", (0.9716, 0.5975, 0), (-0.5005, 0.4189, 0)),
    ("RightElbow", "RightUpperArm", "RightLowerArm", (0, -0.355, 0), (0, 0.2747, 0)),
    ("RightWrist", "RightLowerArm", "RightHand", (0, -0.5322, 0), (0, 0.1316, 0)),
    ("LeftHip", "LowerTorso", "LeftUpperLeg", (-0.5, -0.2, 0), (0, 0.4714, 0)),
    ("LeftKnee", "LeftUpperLeg", "LeftLowerLeg", (0, -0.4493, 0), (0, 0.4132, 0)),
    ("LeftAnkle", "LeftLowerLeg", "LeftFoot", (0, -0.5965, 0), (0, 0.106, 0)),
    ("RightHip", "LowerTorso", "RightUpperLeg", (0.5, -0.2, 0), (0, 0.4714, 0)),
    ("RightKnee", "RightUpperLeg", "RightLowerLeg", (0, -0.4492, 0), (0, 0.4134, 0)),
    ("RightAnkle", "RightLowerLeg", "RightFoot", (0, -0.5965, 0), (0, 0.106, 0)),
]
R15_SIZES = {
    "HumanoidRootPart": (2.0, 2.0, 1.0),
    "LowerTorso": (1.9914, 0.4007, 1.004),
    "UpperTorso": (1.9432, 1.698, 1.004),
    "Head": (1.159, 1.182, 1.1606),
    "LeftUpperArm": (1.0011, 1.2416, 1.0019),
    "LeftLowerArm": (1.0011, 1.1175, 1.0019),
    "LeftHand": (0.9843, 0.3158, 1.0283),
    "RightUpperArm": (1.0011, 1.2416, 1.0019),
    "RightLowerArm": (1.0011, 1.1175, 1.0019),
    "RightHand": (0.9843, 0.3158, 1.0283),
    "LeftUpperLeg": (0.9928, 1.3629, 0.9727),
    "LeftLowerLeg": (0.9928, 1.3007, 0.9728),
    "LeftFoot": (1.0089, 0.312, 1.0011),
    "RightUpperLeg": (0.9928, 1.3629, 0.9727),
    "RightLowerLeg": (0.9928, 1.3007, 0.9728),
    "RightFoot": (1.0089, 0.312, 1.0011),
}
R15_PARTS = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]
R15_ROOT_HEIGHT = 3.1924
R15_HIP_HEIGHT = 2.1924


def r4(x):
    v = round(float(x), 4)
    return 0.0 if v == 0 else v


def derive_r15():
    centers = {"HumanoidRootPart": (0.0, R15_ROOT_HEIGHT, 0.0)}
    pivots = {"HumanoidRootPart": (0.0, R15_ROOT_HEIGHT, 0.0)}
    parent = {"HumanoidRootPart": None}
    joint = {"HumanoidRootPart": None}
    for name, p0, p1, c0, c1 in R15_JOINTS:
        pv = tuple(r4(centers[p0][i] + c0[i]) for i in range(3))
        ct = tuple(r4(pv[i] - c1[i]) for i in range(3))
        pivots[p1] = pv
        centers[p1] = ct
        parent[p1] = p0
        joint[p1] = name
    rows = []
    for name in R15_PARTS:
        rows.append({
            "name": name, "parent": parent[name], "joint": joint[name],
            "size": [r4(v) for v in R15_SIZES[name]],
            "center": [r4(v) for v in centers[name]],
            "pivot": [r4(v) for v in pivots[name]],
        })
    return rows


R15_RIG = derive_r15()
R15_ROW = {r["name"]: r for r in R15_RIG}


def r15_metrics():
    return {
        "Height": 5.4572,
        "Head": [1.159, 1.182, 1.1606],
        "HeadRatio": round(1.182 / 5.4572, 4),
        "RootHeight": R15_ROOT_HEIGHT,
        "HipHeight": R15_HIP_HEIGHT,
        "HeadCenter": R15_ROW["Head"]["center"],
        "HeadPivot": R15_ROW["Head"]["pivot"],
        "NeckOffset": r4(R15_ROW["Head"]["pivot"][1] - R15_ROW["UpperTorso"]["center"][1]),
        "UpperTorsoTop": r4(R15_ROW["UpperTorso"]["center"][1] + R15_ROW["UpperTorso"]["size"][1] / 2),
        "ShoulderPivot": R15_ROW["LeftUpperArm"]["pivot"],
        "HipPivot": R15_ROW["LeftUpperLeg"]["pivot"],
        "ArmThickness": R15_ROW["LeftUpperArm"]["size"],
        "LowerArmThickness": R15_ROW["LeftLowerArm"]["size"],
        "FootSize": R15_ROW["LeftFoot"]["size"],
        "LegLength": r4(R15_ROW["LeftUpperLeg"]["pivot"][1]),
        "TorsoSize": R15_ROW["UpperTorso"]["size"],
        "LowerTorsoSize": R15_ROW["LowerTorso"]["size"],
    }


R15_METRICS = r15_metrics()

HELPERS = [
    {
        "id": "helper_intern", "name": "Intern", "tier": 1,
        "modelAssetId": "131820464673726", "moduleName": "Unit_131820464673726",
        "headScale": 1.05,
        "proposedAccessories": 2400,
        "design": "teal hoodie, lanyard + ID badge, notepad + pencil, brown tousled hair, white sneakers",
        "reason": "tousled hair and hoodie collar need 5% over the R15 head; face and hair stay readable",
    },
    {
        "id": "helper_editor", "name": "Editor", "tier": 2,
        "modelAssetId": "72667551717722", "moduleName": "Unit_72667551717722",
        "headScale": 1.08,
        "proposedAccessories": 2600,
        "design": "blue blazer, gold trim, gold glasses, navy bob, red pen, navy pencil skirt, dark tights",
        "reason": "navy bob, glasses and the pen behind the ear sit on the head part; 8% keeps them readable",
    },
    {
        "id": "helper_producer", "name": "Producer", "tier": 3,
        "modelAssetId": "126150266012387", "moduleName": "Unit_126150266012387",
        "headScale": 1.06,
        "proposedAccessories": 2800,
        "design": "purple suit, gold accents, slick hair, gold watch, gold-topped cane, patent-dark shoes",
        "reason": "slick hair and suit collar need 6% over the R15 head; cane and watch are the biggest extras",
    },
]


def parse_module(asset_id):
    src = (ROOT / "devtools" / "extracted" / f"ServerStorage.Unit_{asset_id}.luau").read_text(encoding="utf-8")
    rows = []
    for line in src.splitlines():
        m = re.match(
            r'\s*\{ name = "(\w+)", parent = (nil|"\w+"), joint = (nil|"\w+"), '
            r'size = \{ ([^}]+) \}, center = \{ ([^}]+) \}, pivot = \{ ([^}]+) \} \},?$',
            line,
        )
        if not m:
            continue
        v = lambda s: [r4(x) for x in s.split(",")]
        rows.append({
            "name": m.group(1),
            "parent": None if m.group(2) == "nil" else m.group(2).strip('"'),
            "joint": None if m.group(3) == "nil" else m.group(3).strip('"'),
            "size": v(m.group(4)), "center": v(m.group(5)), "pivot": v(m.group(6)),
        })
    root_height = float(re.search(r"Unit\.rootHeight = ([\d.]+)", src).group(1))
    hip_height = float(re.search(r"humanoid\.HipHeight = ([\d.]+)", src).group(1))
    if len(rows) != 16:
        raise SystemExit(f"helper {asset_id}: expected 16 rig rows, found {len(rows)}")
    return {"source": src, "rig": rows, "rootHeight": root_height, "hipHeight": hip_height}


def row_named(rig, name):
    for row in rig:
        if row["name"] == name:
            return row
    raise KeyError(name)


def metrics(rig):
    top = max(r["center"][1] + r["size"][1] / 2 for r in rig)
    bottom = min(r["center"][1] - r["size"][1] / 2 for r in rig)
    head = row_named(rig, "Head")
    ut = row_named(rig, "UpperTorso")
    lt = row_named(rig, "LowerTorso")
    lua = row_named(rig, "LeftUpperArm")
    lla = row_named(rig, "LeftLowerArm")
    lh = row_named(rig, "LeftHand")
    lul = row_named(rig, "LeftUpperLeg")
    lll = row_named(rig, "LeftLowerLeg")
    lf = row_named(rig, "LeftFoot")
    rul = row_named(rig, "RightUpperLeg")
    rf = row_named(rig, "RightFoot")
    return {
        "totalHeight": r4(top - bottom),
        "feetY": r4(bottom),
        "headTop": r4(top),
        "headBottom": r4(head["center"][1] - head["size"][1] / 2),
        "headCenterY": head["center"][1],
        "headScaleX": r4(head["size"][0] / R15_METRICS["Head"][0]),
        "headScaleY": r4(head["size"][1] / R15_METRICS["Head"][1]),
        "headScaleZ": r4(head["size"][2] / R15_METRICS["Head"][2]),
        "headRatio": r4(head["size"][1] / R15_METRICS["Head"][1]),
        "headSize": head["size"],
        "headCenter": head["center"],
        "headPivot": head["pivot"],
        "neckOffset": r4(head["pivot"][1] - ut["center"][1]),
        "headAboveNeckPivot": r4(head["center"][1] - head["pivot"][1]),
        "shoulderHeight": lua["pivot"][1],
        "shoulderHalfSpan": abs(lua["pivot"][0]),
        "shoulderWidth": r4(abs(lua["pivot"][0]) * 2),
        "hipHeight": lul["pivot"][1],
        "hipHalfSpan": abs(lul["pivot"][0]),
        "hipWidth": r4(abs(lul["pivot"][0]) * 2),
        "legLength": r4(lul["pivot"][1] - bottom),
        "armThicknessX": lua["size"][0],
        "armThicknessY": lua["size"][1],
        "armThicknessZ": lua["size"][2],
        "lowerArmThicknessX": lla["size"][0],
        "handSize": lh["size"],
        "rightHandSize": row_named(rig, "RightHand")["size"],
        "footSize": lf["size"],
        "footCenter": lf["center"],
        "upperTorsoSize": ut["size"],
        "lowerTorsoSize": lt["size"],
        "upperTorsoZ": ut["center"][2],
        "rootHeight": None,
        "hipHeightSetting": None,
    }


def make_after_rig(head_scale):
    rig = []
    for row in R15_RIG:
        copy = {
            "name": row["name"], "parent": row["parent"], "joint": row["joint"],
            "size": list(row["size"]), "center": list(row["center"]), "pivot": list(row["pivot"]),
        }
        if row["name"] == "Head":
            copy["size"] = [r4(v * head_scale) for v in R15_SIZES["Head"]]
            # keep the R15 head bottom line (4.2752); the centre rises with the head scale
            copy["center"][1] = r4(row["center"][1] + (head_scale - 1) * (R15_SIZES["Head"][1] / 2))
        rig.append(copy)
    return rig


def check_target(rig, head_scale):
    m = metrics(rig)
    issues = []
    if not (1.0 - 1e-6 <= head_scale <= 1.1 + 1e-6):
        issues.append(f"head scale {head_scale} outside 1.0..1.1")
    if abs(m["headRatio"] - head_scale) > 0.001:
        issues.append(f"head ratio {m['headRatio']} != {head_scale}")
    if abs(m["totalHeight"] / R15_METRICS["Height"] - 1) > 0.02:
        issues.append(f"total height {m['totalHeight']} not within 2% of R15")
    if abs(m["shoulderHeight"] - R15_METRICS["ShoulderPivot"][1]) > 0.0006:
        issues.append("shoulder height")
    if abs(m["shoulderHalfSpan"] - abs(R15_METRICS["ShoulderPivot"][0])) > 0.0006:
        issues.append("shoulder span")
    if abs(m["hipHeight"] - R15_METRICS["HipPivot"][1]) > 0.0006:
        issues.append("hip height")
    if abs(m["hipHalfSpan"] - abs(R15_METRICS["HipPivot"][0])) > 0.0006:
        issues.append("hip span")
    if abs(m["neckOffset"] - R15_METRICS["NeckOffset"]) > 0.0006:
        issues.append("neck offset")
    if abs(m["legLength"] - R15_METRICS["LegLength"]) > 0.001:
        issues.append("leg length")
    if abs(m["feetY"]) > 0.0006:
        issues.append("feet not at y=0")
    if m["armThicknessX"] != R15_METRICS["ArmThickness"][0] or m["armThicknessZ"] != R15_METRICS["ArmThickness"][2]:
        issues.append("arm thickness")
    if m["footSize"] != R15_METRICS["FootSize"]:
        issues.append("foot size")
    return issues


def fmt_num(x):
    v = round(float(x), 4)
    if v == 0:
        return "0"
    s = f"{v:.4f}".rstrip("0").rstrip(".")
    return s


def luau_value(v, indent=0):
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        if isinstance(v, float):
            return fmt_num(v)
        return str(v)
    if isinstance(v, str):
        return json.dumps(v)
    if isinstance(v, (list, tuple)):
        if all(isinstance(x, (int, float)) for x in v) and len(v) == 3:
            return "{ " + ", ".join(fmt_num(x) if isinstance(x, float) else str(x) for x in v) + " }"
        items = [luau_value(x, indent + 1) for x in v]
        if all("\n" not in x for x in items):
            return "{ " + ", ".join(items) + " }"
        pad = "\t" * (indent + 1)
        return "{\n" + "".join(pad + x + ",\n" for x in items) + "\t" * indent + "}"
    if isinstance(v, dict):
        pad = "\t" * (indent + 1)
        lines = []
        for k, val in v.items():
            key = k if re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", str(k)) else f"[{json.dumps(str(k))}]"
            lines.append(pad + key + " = " + luau_value(val, indent + 1) + ",")
        return "{\n" + "\n".join(lines) + "\n" + "\t" * indent + "}"
    raise TypeError(type(v))


def rig_luau(rig, indent=1):
    pad = "\t" * indent
    inner = "\t" * (indent + 1)
    lines = []
    for r in rig:
        parent = "nil" if r["parent"] is None else json.dumps(r["parent"])
        joint = "nil" if r["joint"] is None else json.dumps(r["joint"])
        size = ", ".join(fmt_num(x) for x in r["size"])
        center = ", ".join(fmt_num(x) for x in r["center"])
        pivot = ", ".join(fmt_num(x) for x in r["pivot"])
        lines.append(
            f"{inner}{{ name = {json.dumps(r['name'])}, parent = {parent}, joint = {joint}, "
            f"size = {{ {size} }}, center = {{ {center} }}, pivot = {{ {pivot} }} }},"
        )
    return "{\n" + "\n".join(lines) + "\n" + pad + "}"


def build():
    audit_rows = []
    helpers_data = {}
    order = []
    for spec in HELPERS:
        parsed = parse_module(spec["modelAssetId"])
        before = parsed["rig"]
        after = make_after_rig(spec["headScale"])
        m_before = metrics(before)
        m_before["rootHeight"] = parsed["rootHeight"]
        m_before["hipHeightSetting"] = parsed["hipHeight"]
        m_after = metrics(after)
        m_after["rootHeight"] = R15_ROOT_HEIGHT
        m_after["hipHeightSetting"] = R15_HIP_HEIGHT
        issues = check_target(after, spec["headScale"])
        if issues:
            raise SystemExit(f"target invalid for {spec['id']}: {issues}")
        asset = json.loads((ROOT / "asset_ids.json").read_text(encoding="utf-8"))["helpers"][spec["id"]]
        total_tris = int(asset["triangles"])
        accessories = total_tris - 192
        tri = {
            "total": total_tris,
            "body": 192,
            "accessories": accessories,
            "cap": 3000,
            "over": accessories - 3000,
            "currentWithinCap": accessories <= 3000,
            "proposedAccessories": spec["proposedAccessories"],
            "proposedTotal": spec["proposedAccessories"] + 192,
            "withinCapAfterRebuild": spec["proposedAccessories"] <= 3000,
            "changeThisPass": 0,
        }
        audit_rows.append({
            "id": spec["id"], "name": spec["name"], "tier": spec["tier"],
            "modelAssetId": spec["modelAssetId"], "moduleName": spec["moduleName"],
            "headScaleTarget": spec["headScale"], "before": m_before, "after": m_after,
            "beforeRig": before, "afterRig": after,
            "beforeRootHeight": parsed["rootHeight"], "beforeHipHeight": parsed["hipHeight"],
            "triangles": tri,
        })
        helpers_data[spec["id"]] = {
            "id": spec["id"], "name": spec["name"], "tier": spec["tier"],
            "modelAssetId": spec["modelAssetId"], "moduleName": spec["moduleName"],
            "headScale": spec["headScale"], "reason": spec["reason"], "design": spec["design"],
            "oldRootHeight": parsed["rootHeight"], "newRootHeight": R15_ROOT_HEIGHT,
            "oldHipHeight": parsed["hipHeight"], "newHipHeight": R15_HIP_HEIGHT,
            "beforeRig": before, "afterRig": after,
            "triangles": tri,
            "editCount": 18,
        }
        order.append(spec["id"])

    faults = [
        {"id": "H1", "title": "Head too tall", "helpers": "all 3", "value": "head height 1.3750-1.4893x R15 head (1.49 Intern, 1.38 Editor, 1.46 Producer)", "target": "1.00-1.10x", "severity": "high"},
        {"id": "H2", "title": "Head too wide and deep", "helpers": "all 3", "value": "head width 1.2855-1.3797x, depth 1.1835-1.3258x R15 head", "target": "1.00-1.10x", "severity": "high"},
        {"id": "H3", "title": "Head sits too low against the R15 torso", "helpers": "all 3", "value": "head bottom 3.6968 / 3.8318 / 3.7360 vs R15 torso top 4.2904; head centre 0.2217-0.2892 below R15 head centre", "target": "head bottom on R15 head bottom line 4.2752; head centre = R15 centre + (scale-1) x half R15 head height", "severity": "high"},
        {"id": "H4", "title": "Neck joint too low", "helpers": "all 3", "value": "Neck pivot 3.6328 / 3.7669 / 3.6724 vs 4.2904; offset from UpperTorso centre 0.4187-0.4344 vs 0.849", "target": "Neck pivot 4.2904, offset 0.849", "severity": "high"},
        {"id": "H5", "title": "Shoulders too narrow", "helpers": "all 3", "value": "shoulder pivot x 0.7592 / 0.8580 / 0.8373 vs 0.9716 (0.78x / 0.88x / 0.86x R15 span)", "target": "x 0.9716, span 1.9432", "severity": "high"},
        {"id": "H6", "title": "Shoulders and arms sit too low", "helpers": "all 3", "value": "shoulder pivot y 3.3398 / 3.4635 / 3.3756 vs 4.0389 (-0.5754 to -0.6991)", "target": "4.0389", "severity": "high"},
        {"id": "H7", "title": "Torso walls do not match R15", "helpers": "all 3", "value": "UpperTorso height 1.2574 / 1.3044 / 1.2708 vs 1.698; LowerTorso height 0.6204 / 0.9944 / 1.1118 vs 0.4007; torso z centre -0.03 to -0.04", "target": "R15 UpperTorso 1.9432 x 1.698 x 1.004, LowerTorso 1.9914 x 0.4007 x 1.004", "severity": "high"},
        {"id": "H8", "title": "Hip joints too low and too narrow", "helpers": "all 3", "value": "hip pivot y 1.9567 / 2.0292 / 1.9777 vs 2.1924; x 0.4164 / 0.4454 / 0.4345 vs 0.5", "target": "y 2.1924, x 0.5", "severity": "high"},
        {"id": "H9", "title": "Legs too short", "helpers": "all 3", "value": "hip pivot to feet 1.9567 / 2.0292 / 1.9777 vs 2.1924 (0.89x-0.93x)", "target": "2.1924", "severity": "medium"},
        {"id": "H10", "title": "Arms too thin", "helpers": "all 3", "value": "upper arm z 0.5670 / 0.7171 / 0.6995 vs 1.0019; lower arm x 0.5065 / 0.6135 / 0.5988 vs 1.0011", "target": "upper arm 1.0011 x 1.2416 x 1.0019, lower arm 1.0011 x 1.1175 x 1.0019", "severity": "medium"},
        {"id": "H11", "title": "Hands and held props off the R15 hand box", "helpers": "all 3", "value": "hands 0.548-0.568 wide vs 0.9843; Producer right hand 1.9968 tall holds the cane; notepad/pencil in Intern hands", "target": "R15 hand 0.9843 x 0.3158 x 1.0283; props ride the standard hand part", "severity": "medium"},
        {"id": "H12", "title": "Feet too narrow, tall and long, shifted forward", "helpers": "all 3", "value": "foot 0.6963-0.8263 x 0.5160-0.5349 x 1.1945-1.2389 vs 1.0089 x 0.312 x 1.0011; z centre -0.23 to -0.24 vs 0", "target": "1.0089 x 0.312 x 1.0011, z centre 0", "severity": "medium"},
        {"id": "H13", "title": "Rig height settings not R15", "helpers": "all 3", "value": "rootHeight 2.2497 / 2.3326 / 2.2745 vs 3.1924; HipHeight 2.0717 / 2.1481 / 2.0943 vs 2.1924", "target": "rootHeight 3.1924, HipHeight 2.1924", "severity": "high"},
        {"id": "H14", "title": "Helper bodies are a hand-built chibi kit, not standard R15 body plus accessories", "helpers": "all 3", "value": "propkit/build_helper.py models every body part from scratch (16 custom-proportion R15 parts, 15,412-15,888 triangles)", "target": "standard R15 body (192 triangles) plus accessories only; this pass scales the R15-sized hosts and attachment points without modelling a new body", "severity": "high"},
        {"id": "H15", "title": "Accessory triangle cost far over the 3,000 cap", "helpers": "all 3", "value": "accessory triangles 15,452 / 15,220 / 15,696 (x5.07-x5.23 the 3,000 cap)", "target": "<= 3,000 accessories per helper (proposed rebuild 2,400 / 2,600 / 2,800)", "severity": "high"},
        {"id": "H16", "title": "Helper total height is only right because of the 0.82.0 uniform scale", "helpers": "all 3", "value": "total height 5.4572 = 1.000x R15 (pass), but proportion is 4.6 / 5.0 / 5.15 chibi kit x 1.18 / 1.09 / 1.06", "target": "5.4572 +/- 2% with standard R15 proportions", "severity": "info"},
    ]

    data = {
        "pass": "QC Helpers V81",
        "id": "qc_helpers_v81",
        "marker": "QcHelpersV81",
        "markerValue": "V81-QC-H",
        "triCap": 3000,
        "bodyTriangles": 192,
        "headScaleMin": 1.0,
        "headScaleMax": 1.1,
        "heightTolerance": 0.02,
        "versionRule": "GameConfig.Version is never touched by this pass",
        "realHelperCount": 3,
        "briefHelperCount": 6,
        "countNote": "The brief names six helpers; the repo and Place1.rbxl contain three helper characters (Intern, Editor, Producer): 3 specs, 3 ServerStorage modules, 3 PropManifest entries. All three real rigs are audited.",
        "place": {"workspaceParts": 1926, "baseParts": 1927, "instances": 4198, "instancesApplied": 4199, "partsTotal": 2819, "drawCallProxies": 2830},
        "rules": {
            "standardR15Only": True, "accessoriesScaledNotRemodelled": True,
            "placeNotEditedByThisPass": True, "gameConfigVersionUntouched": True,
            "noGameplayChanges": True, "noPublishByThisPass": True, "noUploadsByThisPass": True,
            "noAssetsAdded": True, "noPartsAdded": True, "noProxiesAdded": True,
        },
        "r15": R15_METRICS,
        "r15Rig": R15_RIG,
        "order": order,
        "helpers": helpers_data,
        "faults": faults,
        "auditRows": audit_rows,
    }
    (OUT / "audit_v81.json").write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8")

    # ---------- QcHelpersV81.luau (pure module: data + pure string/math functions) ----------
    luau_lines = []
    luau_lines.append("--!strict")
    luau_lines.append("-- QcHelpersV81: pure data and pure functions for the Helper and NPC Proportion QC pass (QC Helpers V81).")
    luau_lines.append("-- No Roblox APIs here (no services, no Instance, no task, no require). Loaded by")
    luau_lines.append("-- apply_qchelpersv81.luau, check_qchelpersv81.luau, qchelpersv81_tests.luau and inserted into")
    luau_lines.append("-- ReplicatedStorage by the apply script as the edit list marker (attribute QcHelpersV81 = V81-QC-H).")
    luau_lines.append("--")
    luau_lines.append("-- The repo and Place1.rbxl contain 3 helper characters (Intern, Editor, Producer), not 6.")
    luau_lines.append("-- Each helper gets 18 source edits: 16 R15 rig rows + Unit.rootHeight + humanoid.HipHeight.")
    luau_lines.append("-- Head is the only part allowed off the R15 box: 1.05 / 1.08 / 1.06 x R15 head (1.0..1.1 band).")
    luau_lines.append("-- Body rows, joint attachment points (pivots), rootHeight and HipHeight are the standard R15 values.")
    luau_lines.append("")
    luau_lines.append("local QcHelpersV81: any = {}")
    luau_lines.append("")
    scalars = [
        ("Pass", data["pass"]), ("Id", data["id"]), ("Marker", data["marker"]),
        ("MarkerValue", data["markerValue"]), ("TriBudget", data["triCap"]),
        ("BodyTriangles", data["bodyTriangles"]), ("HeadScaleMin", data["headScaleMin"]),
        ("HeadScaleMax", data["headScaleMax"]), ("HeightTolerance", data["heightTolerance"]),
        ("HeightTolerancePct", 2), ("Tolerance", 0.0005), ("RealHelperCount", data["realHelperCount"]),
        ("BriefHelperCount", data["briefHelperCount"]), ("CountNote", data["countNote"]),
        ("VersionRule", data["versionRule"]),
    ]
    for k, v in scalars:
        luau_lines.append(f"QcHelpersV81.{k} = {luau_value(v)}")
    luau_lines.append("")
    luau_lines.append("QcHelpersV81.Place = " + luau_value(data["place"]))
    luau_lines.append("")
    luau_lines.append("QcHelpersV81.Rules = " + luau_value(data["rules"]))
    luau_lines.append("")
    luau_lines.append("QcHelpersV81.R15 = " + luau_value(data["r15"]))
    luau_lines.append("")
    luau_lines.append("QcHelpersV81.R15Rig = " + rig_luau(R15_RIG, 0))
    luau_lines.append("")
    luau_lines.append("QcHelpersV81.Order = " + luau_value(data["order"]))
    luau_lines.append("")
    luau_lines.append("QcHelpersV81.Helpers = {")
    for hid in order:
        h = helpers_data[hid]
        luau_lines.append(f"\t{hid} = {{")
        for key in ("id", "name", "tier", "modelAssetId", "moduleName", "headScale", "reason", "design", "oldRootHeight", "newRootHeight", "oldHipHeight", "newHipHeight", "editCount"):
            luau_lines.append(f"\t\t{key} = {luau_value(h[key])},")
        luau_lines.append("\t\ttriangles = " + luau_value(h["triangles"], 2).replace("\n", "\n") + ",")
        luau_lines.append("\t\tbeforeRig = " + rig_luau(h["beforeRig"], 2) + ",")
        luau_lines.append("\t\tafterRig = " + rig_luau(h["afterRig"], 2) + ",")
        luau_lines.append("\t},")
    luau_lines.append("}")
    luau_lines.append("")
    luau_lines.append("QcHelpersV81.Faults = {")
    for f in faults:
        luau_lines.append("\t{ " + ", ".join(f"{k} = {luau_value(v)}" for k, v in f.items()) + " },")
    luau_lines.append("}")
    luau_lines.append("")
    luau_lines.append("QcHelpersV81.Audit = {")
    for row in audit_rows:
        luau_lines.append(f"\t{row['id']} = {{")
        luau_lines.append(f"\t\tbefore = {luau_value(row['before'])},")
        luau_lines.append(f"\t\tafter = {luau_value(row['after'])},")
        luau_lines.append(f"\t\ttriangles = {luau_value(row['triangles'])},")
        luau_lines.append("\t},")
    luau_lines.append("}")
    luau_lines.append("")
    luau_lines.append(r'''local function fmtNum(x: number): string
	local r = math.floor(x * 10000 + 0.5) / 10000
	if r == 0 then
		return "0"
	end
	local s = string.format("%.4f", r)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

local function fmtVec(v: { number }): string
	return "{ " .. fmtNum(v[1]) .. ", " .. fmtNum(v[2]) .. ", " .. fmtNum(v[3]) .. " }"
end

function QcHelpersV81.rowNamed(rig: { any }, name: string): any
	for _, row in ipairs(rig) do
		if row.name == name then
			return row
		end
	end
	return nil
end

-- One rig table row in the exact format of the live helper modules.
function QcHelpersV81.rigLine(row: any): string
	local parent = if row.parent == nil then "nil" else '"' .. tostring(row.parent) .. '"'
	local joint = if row.joint == nil then "nil" else '"' .. tostring(row.joint) .. '"'
	return string.format(
		'\t\t{ name = "%s", parent = %s, joint = %s, size = %s, center = %s, pivot = %s },',
		row.name,
		parent,
		joint,
		fmtVec(row.size),
		fmtVec(row.center),
		fmtVec(row.pivot)
	)
end

function QcHelpersV81.rigBlock(rig: { any }): string
	local lines: { string } = {}
	for _, row in ipairs(rig) do
		table.insert(lines, QcHelpersV81.rigLine(row))
	end
	return table.concat(lines, "\n")
end

local function countOccurrences(hay: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local i = string.find(hay, needle, pos, true)
		if i == nil then
			break
		end
		n += 1
		pos = i + #needle
	end
	return n
end

QcHelpersV81.countOccurrences = countOccurrences

local function replaceOnce(src: string, needle: string, repl: string, label: string): (string?, string?)
	local n = countOccurrences(src, needle)
	if n == 0 then
		return nil, "anchor missing: " .. label
	end
	if n > 1 then
		return nil, "anchor found more than once: " .. label
	end
	local i = string.find(src, needle, 1, true) :: number
	return string.sub(src, 1, i - 1) .. repl .. string.sub(src, i + #needle), nil
end

-- Patch one live helper module source from its beforeRig to its afterRig. Returns (newSource, nil) or (nil, error).
function QcHelpersV81.patchSource(src: string, helperId: string): (string?, string?)
	local h = QcHelpersV81.Helpers[helperId]
	if h == nil then
		return nil, "unknown helper " .. tostring(helperId)
	end
	local oldBlock = QcHelpersV81.rigBlock(h.beforeRig)
	local newBlock = QcHelpersV81.rigBlock(h.afterRig)
	local out, err = replaceOnce(src, oldBlock, newBlock, helperId .. " rig block")
	if out == nil then
		return nil, err
	end
	local oldRoot = "Unit.rootHeight = " .. fmtNum(h.oldRootHeight)
	local newRoot = "Unit.rootHeight = " .. fmtNum(h.newRootHeight)
	out, err = replaceOnce(out, oldRoot, newRoot, helperId .. " rootHeight")
	if out == nil then
		return nil, err
	end
	local oldHip = "humanoid.HipHeight = " .. fmtNum(h.oldHipHeight)
	local newHip = "humanoid.HipHeight = " .. fmtNum(h.newHipHeight)
	out, err = replaceOnce(out, oldHip, newHip, helperId .. " HipHeight")
	if out == nil then
		return nil, err
	end
	return out, nil
end

-- True when the source carries the patched rig, rootHeight and HipHeight exactly once and none of the old values.
function QcHelpersV81.sourceIsApplied(src: string, helperId: string): boolean
	local h = QcHelpersV81.Helpers[helperId]
	if h == nil then
		return false
	end
	if countOccurrences(src, QcHelpersV81.rigBlock(h.afterRig)) ~= 1 then
		return false
	end
	if countOccurrences(src, QcHelpersV81.rigBlock(h.beforeRig)) ~= 0 then
		return false
	end
	if countOccurrences(src, "Unit.rootHeight = " .. fmtNum(h.newRootHeight)) ~= 1 then
		return false
	end
	if countOccurrences(src, "Unit.rootHeight = " .. fmtNum(h.oldRootHeight)) ~= 0 then
		return false
	end
	if countOccurrences(src, "humanoid.HipHeight = " .. fmtNum(h.newHipHeight)) ~= 1 then
		return false
	end
	if countOccurrences(src, "humanoid.HipHeight = " .. fmtNum(h.oldHipHeight)) ~= 0 then
		return false
	end
	return true
end

function QcHelpersV81.sourceIsBefore(src: string, helperId: string): boolean
	local h = QcHelpersV81.Helpers[helperId]
	if h == nil then
		return false
	end
	if countOccurrences(src, QcHelpersV81.rigBlock(h.beforeRig)) ~= 1 then
		return false
	end
	if countOccurrences(src, QcHelpersV81.rigBlock(h.afterRig)) ~= 0 then
		return false
	end
	if countOccurrences(src, "Unit.rootHeight = " .. fmtNum(h.oldRootHeight)) ~= 1 then
		return false
	end
	if countOccurrences(src, "humanoid.HipHeight = " .. fmtNum(h.oldHipHeight)) ~= 1 then
		return false
	end
	return true
end

-- Parse the 16 rig rows out of a helper module source (same columns the module writes).
function QcHelpersV81.parseRig(src: string): { any }
	local rows: { any } = {}
	for line in string.gmatch(src, "[^\n]+") do
		if string.find(line, "{ name = ", 1, true) and string.find(line, "size = {", 1, true) then
			local names = string.match(line, 'name = "(%w+)"')
			local parent = string.match(line, 'parent = "(%w+)"') or (string.find(line, "parent = nil", 1, true) and nil) or false
			local joint = string.match(line, 'joint = "(%w+)"') or (string.find(line, "joint = nil", 1, true) and nil) or false
			local size = string.match(line, "size = { ([^}]+) }")
			local center = string.match(line, "center = { ([^}]+) }")
			local pivot = string.match(line, "pivot = { ([^}]+) }")
			if names and size and center and pivot then
				local function vec(s: string): { number }
					local t: { number } = {}
					for part in string.gmatch(s, "[^,]+") do
						table.insert(t, tonumber(part) :: number)
					end
					return t
				end
				table.insert(rows, {
					name = names,
					parent = if parent == false then nil else parent,
					joint = if joint == false then nil else joint,
					size = vec(size),
					center = vec(center),
					pivot = vec(pivot),
				})
			end
		end
	end
	return rows
end

-- Measure a rig table: head, neck, shoulders, hips, height, legs, arms, feet.
function QcHelpersV81.metrics(rig: { any }): any
	local byName: { [string]: any } = {}
	local top, bottom = -1e9, 1e9
	for _, row in ipairs(rig) do
		byName[row.name] = row
		local lo = row.center[2] - row.size[2] / 2
		local hi = row.center[2] + row.size[2] / 2
		if hi > top then
			top = hi
		end
		if lo < bottom then
			bottom = lo
		end
	end
	local r15 = QcHelpersV81.R15
	local head = byName.Head
	local ut = byName.UpperTorso
	local lt = byName.LowerTorso
	local lua = byName.LeftUpperArm
	local lla = byName.LeftLowerArm
	local lh = byName.LeftHand
	local lul = byName.LeftUpperLeg
	local lf = byName.LeftFoot
	return {
		rowCount = #rig,
		totalHeight = top - bottom,
		feetY = bottom,
		headTop = top,
		headBottom = head.center[2] - head.size[2] / 2,
		headCenterY = head.center[2],
		headScaleX = head.size[1] / r15.Head[1],
		headScaleY = head.size[2] / r15.Head[2],
		headScaleZ = head.size[3] / r15.Head[3],
		headRatio = head.size[2] / r15.Head[2],
		neckOffset = head.pivot[2] - ut.center[2],
		headAboveNeckPivot = head.center[2] - head.pivot[2],
		shoulderHeight = lua.pivot[2],
		shoulderHalfSpan = math.abs(lua.pivot[1]),
		hipHeight = lul.pivot[2],
		hipHalfSpan = math.abs(lul.pivot[1]),
		legLength = lul.pivot[2] - bottom,
		armThicknessX = lua.size[1],
		armThicknessY = lua.size[2],
		armThicknessZ = lua.size[3],
		lowerArmThicknessX = lla.size[1],
		handSize = lh.size,
		footSize = lf.size,
		footCenter = lf.center,
		upperTorsoSize = ut.size,
		lowerTorsoSize = lt.size,
	}
end

local function near(a: number, b: number, tol: number): boolean
	return math.abs(a - b) <= tol
end

function QcHelpersV81.vecNear(a: { number }, b: { number }, tol: number): boolean
	if type(a) ~= "table" or type(b) ~= "table" or #a < 3 or #b < 3 then
		return false
	end
	return near(a[1], b[1], tol) and near(a[2], b[2], tol) and near(a[3], b[3], tol)
end

-- Check one applied rig against the pass rules. Returns (ok, issues list).
function QcHelpersV81.checkRig(rig: { any }, headScale: number): (boolean, { string })
	local issues: { string } = {}
	local tol = QcHelpersV81.Tolerance
	local r15 = QcHelpersV81.R15
	if #rig ~= 16 then
		table.insert(issues, "rig row count " .. tostring(#rig) .. " ~= 16")
		return false, issues
	end
	local byName: { [string]: any } = {}
	for _, row in ipairs(rig) do
		byName[row.name] = row
	end
	for _, ref in ipairs(QcHelpersV81.R15Rig) do
		local row = byName[ref.name]
		if row == nil then
			table.insert(issues, "missing part " .. ref.name)
		else
			if row.parent ~= ref.parent then
				table.insert(issues, ref.name .. " parent " .. tostring(row.parent) .. " ~= " .. tostring(ref.parent))
			end
			if row.joint ~= ref.joint then
				table.insert(issues, ref.name .. " joint " .. tostring(row.joint) .. " ~= " .. tostring(ref.joint))
			end
			if ref.name == "Head" then
				local wantSize = { r15.Head[1] * headScale, r15.Head[2] * headScale, r15.Head[3] * headScale }
				local wantCenter = { ref.center[1], ref.center[2] + (headScale - 1) * (r15.Head[2] / 2), ref.center[3] }
				if not QcHelpersV81.vecNear(row.size, wantSize, tol + 0.0001) then
					table.insert(issues, "Head size not " .. fmtNum(headScale) .. "x R15 head")
				end
				if not QcHelpersV81.vecNear(row.center, wantCenter, tol + 0.0001) then
					table.insert(issues, "Head center not on the R15 head bottom line")
				end
			else
				if not QcHelpersV81.vecNear(row.size, ref.size, tol) then
					table.insert(issues, ref.name .. " size not standard R15")
				end
				if not QcHelpersV81.vecNear(row.center, ref.center, tol) then
					table.insert(issues, ref.name .. " center not standard R15")
				end
			end
			if not QcHelpersV81.vecNear(row.pivot, ref.pivot, tol) then
				table.insert(issues, ref.name .. " pivot not standard R15")
			end
		end
	end
	if headScale < QcHelpersV81.HeadScaleMin - 1e-6 or headScale > QcHelpersV81.HeadScaleMax + 1e-6 then
		table.insert(issues, "head scale " .. fmtNum(headScale) .. " outside 1.0..1.1")
	end
	local m = QcHelpersV81.metrics(rig)
	if m.headRatio < QcHelpersV81.HeadScaleMin - 0.001 or m.headRatio > QcHelpersV81.HeadScaleMax + 0.001 then
		table.insert(issues, "head ratio " .. fmtNum(m.headRatio) .. " outside 1.0..1.1")
	end
	if math.abs(m.totalHeight / r15.Height - 1) > QcHelpersV81.HeightTolerance then
		table.insert(issues, "total height " .. fmtNum(m.totalHeight) .. " not within 2% of R15")
	end
	if not near(m.shoulderHeight, r15.ShoulderPivot[2], tol + 0.0001) then
		table.insert(issues, "shoulder height " .. fmtNum(m.shoulderHeight))
	end
	if not near(m.shoulderHalfSpan, math.abs(r15.ShoulderPivot[1]), tol + 0.0001) then
		table.insert(issues, "shoulder span " .. fmtNum(m.shoulderHalfSpan))
	end
	if not near(m.hipHeight, r15.HipPivot[2], tol + 0.0001) then
		table.insert(issues, "hip height " .. fmtNum(m.hipHeight))
	end
	if not near(m.hipHalfSpan, math.abs(r15.HipPivot[1]), tol + 0.0001) then
		table.insert(issues, "hip span " .. fmtNum(m.hipHalfSpan))
	end
	if not near(m.neckOffset, r15.NeckOffset, tol + 0.0001) then
		table.insert(issues, "neck offset " .. fmtNum(m.neckOffset))
	end
	if not near(m.legLength, r15.LegLength, tol + 0.001) then
		table.insert(issues, "leg length " .. fmtNum(m.legLength))
	end
	if not near(m.feetY, 0, tol + 0.0001) then
		table.insert(issues, "feet y " .. fmtNum(m.feetY))
	end
	if not near(m.armThicknessX, r15.ArmThickness[1], tol) or not near(m.armThicknessZ, r15.ArmThickness[3], tol) then
		table.insert(issues, "arm thickness")
	end
	if not QcHelpersV81.vecNear(m.footSize, r15.FootSize, tol) then
		table.insert(issues, "foot size")
	end
	return #issues == 0, issues
end

function QcHelpersV81.expectedPatchedSource(src: string, helperId: string): (string?, string?)
	return QcHelpersV81.patchSource(src, helperId)
end

return QcHelpersV81''')

    luau = "\n".join(luau_lines) + "\n"
    (OUT / "QcHelpersV81.luau").write_text(luau, encoding="utf-8")

    # ---------- render_scene.json ----------
    spec_colors = {}
    for spec in HELPERS:
        s = json.loads((ROOT / "propkit" / "specs" / f"{spec['id']}.json").read_text(encoding="utf-8"))
        palette = s.get("colors", {})
        spec_colors[spec["id"]] = {
            "body": palette.get("body", "#2878EB"),
            "pants": palette.get("pants", "#1D2A44"),
            "shoes": palette.get("shoes", "#161A24"),
            "skin": palette.get("skin", "#F4C9A4"),
            "hair": palette.get("hair", "#26243F"),
            "trim": palette.get("trim", "#FFC83C"),
        }
    scene = {"r15Rig": R15_RIG, "r15Colors": {"body": "#B8C4D6", "pants": "#7C8AA0", "shoes": "#4A5568", "skin": "#C8D2E2", "hair": "#6B778C", "trim": "#9AA8BE"}, "helpers": []}
    for row in audit_rows:
        scene["helpers"].append({
            "id": row["id"], "name": row["name"], "headScale": row["headScaleTarget"],
            "before": row["beforeRig"], "after": row["afterRig"], "colors": spec_colors[row["id"]],
        })
    (OUT / "render_scene.json").write_text(json.dumps(scene, indent=1) + "\n", encoding="utf-8")

    # ---------- docs/QC_HELPERS_V81.md ----------
    def mrow(label, b, a, target):
        return f"| {label} | {b} | {a} | {target} |"

    doc = []
    doc.append("# Helper and NPC Proportion QC Pass — V81 (design and tooling only)")
    doc.append("")
    doc.append("Scope: audit and fix the Studio Assistant helper NPCs so they stand next to standard R15 bodies without reading as chibi toys. **This pass does not edit `Place1.rbxl`, does not run `publish.mjs`, does not touch `.env` or `bin/`, does not bump `GameConfig.Version`, does not add a part to the live place and does not upload asset ids.** The publisher applies the edit list with `devtools/qchelpersv81/apply_qchelpersv81.luau`.")
    doc.append("")
    doc.append("## 0. Helper count: brief vs repo")
    doc.append("")
    doc.append("The brief says six helpers. The repo and `Place1.rbxl` contain **three** helper characters: Intern (`helper_intern`), Editor (`helper_editor`) and Producer (`helper_producer`). There are 3 propkit specs (`propkit/specs/helper_*.json`), 3 `PropManifest` helper entries and 3 `ServerStorage.Unit_<id>` modules (no other helper models exist in the place). This pass audits and fixes all three real rigs and does not invent three more. At runtime the stand shows those three models and each hired helper clones one of them, so every helper a player sees uses one of these three rigs.")
    doc.append("")
    doc.append("- Pass marker: `ReplicatedStorage.QcHelpersV81 = \"V81-QC-H\"` (an attribute and an inserted pure ModuleScript, **not** a game version).")
    doc.append("- Game version: unchanged (`GameConfig.Version` stays `0.100.0`; the publisher bumps it on publish).")
    doc.append("- Place after apply: 0 BaseParts added or removed (1,926 Workspace parts, 1,927 BaseParts total), 1 new ModuleScript (`ReplicatedStorage.QcHelpersV81`), total 2,819 / 3,000 parts, draw-call proxies 2,830 / 3,000.")
    doc.append("")
    doc.append("## 1. Reference body: standard R15 (R15 dummy, scale 1)")
    doc.append("")
    doc.append("Reference numbers are read from the repo's own standard R15 rig (`tools/unitpipe/lib/r15_rig.mjs`, same numbers as `blender/r15_spec.py` and `devtools/r15/R15Catalog.luau`). Units 5, 15 and 16 blind all checks with this table.")
    doc.append("")
    doc.append("| Measure | Value (studs) |")
    doc.append("| --- | --- |")
    doc.append(f"| Total height | {R15_METRICS['Height']} |")
    doc.append(f"| Head size (X x Y x Z) | {R15_METRICS['Head'][0]} x {R15_METRICS['Head'][1]} x {R15_METRICS['Head'][2]} |")
    doc.append(f"| Head height / total height | {R15_METRICS['HeadRatio']} |")
    doc.append(f"| Head centre / neck pivot Y | {R15_METRICS['HeadCenter'][1]} / {R15_METRICS['HeadPivot'][1]} |")
    doc.append(f"| Neck offset from UpperTorso centre | {R15_METRICS['NeckOffset']} |")
    doc.append(f"| Shoulder pivot | ({R15_METRICS['ShoulderPivot'][0]}, {R15_METRICS['ShoulderPivot'][1]}, 0), span 1.9432 |")
    doc.append(f"| Hip pivot | ({R15_METRICS['HipPivot'][0]}, {R15_METRICS['HipPivot'][1]}, 0), span 1.0 |")
    doc.append(f"| Leg length (hip pivot to feet) | {R15_METRICS['LegLength']} |")
    doc.append(f"| Upper arm size | {R15_METRICS['ArmThickness'][0]} x {R15_METRICS['ArmThickness'][1]} x {R15_METRICS['ArmThickness'][2]} |")
    doc.append(f"| Foot size | {R15_METRICS['FootSize'][0]} x {R15_METRICS['FootSize'][1]} x {R15_METRICS['FootSize'][2]} |")
    doc.append(f"| rootHeight / HipHeight | {R15_METRICS['RootHeight']} / {R15_METRICS['HipHeight']} |")
    doc.append(f"| UpperTorso size | {R15_METRICS['TorsoSize'][0]} x {R15_METRICS['TorsoSize'][1]} x {R15_METRICS['TorsoSize'][2]} |")
    doc.append(f"| LowerTorso size | {R15_METRICS['LowerTorsoSize'][0]} x {R15_METRICS['LowerTorsoSize'][1]} x {R15_METRICS['LowerTorsoSize'][2]} |")
    doc.append("")
    doc.append("## 2. Audit of the real helper geometry (before)")
    doc.append("")
    doc.append("Source of truth: the 16-row `rig` table in each live `ServerStorage.Unit_<id>` module (`devtools/extracted/ServerStorage.Unit_131820464673726.luau`, `Unit_72667551717722.luau`, `Unit_126150266012387.luau`). The module writes each loaded mesh part's `Size`, `CFrame`, `HipHeight` and each Motor6D pivot from this table, so these numbers are what the player actually sees. Helper triangle totals come from `asset_ids.json` (`helpers.*.triangles`). The 0.82.0 ScaleV80 pass already made every helper 5.4572 tall with feet on the floor; it could not change proportions.")
    doc.append("")
    for row in audit_rows:
        b = row["before"]
        a = row["after"]
        doc.append(f"### 2.{order.index(row['id']) + 1} {row['name']} (`{row['id']}`, `{row['modelAssetId']}`)")
        doc.append("")
        doc.append("| Measure | Before (measured) | After (target) | Rule |")
        doc.append("| --- | --- | --- | --- |")
        doc.append(mrow("Head size (X x Y x Z)", f"{b['headSize'][0]} x {b['headSize'][1]} x {b['headSize'][2]}", f"{a['headSize'][0]} x {a['headSize'][1]} x {a['headSize'][2]}", "1.0-1.1x R15 head"))
        doc.append(mrow("Head scale vs R15 (X / Y / Z)", f"{b['headScaleX']} / {b['headScaleY']} / {b['headScaleZ']}", f"{a['headScaleX']} / {a['headScaleY']} / {a['headScaleZ']}", "1.00-1.10"))
        doc.append(mrow("Head height / total height", f"{b['headRatio']}", f"{a['headRatio']}", "R15 0.2166, ratio 1.0-1.1x"))
        doc.append(mrow("Head centre Y / head bottom Y", f"{b['headCenterY']} / {b['headBottom']}", f"{a['headCenterY']} / {a['headBottom']}", f"R15 centre 4.8662, bottom 4.2752 (torso top 4.2904)"))
        doc.append(mrow("Head pivot (neck) Y / neck offset", f"{b['headPivot'][1]} / {b['neckOffset']}", f"{a['headPivot'][1]} / {a['neckOffset']}", "4.2904 / 0.849"))
        doc.append(mrow("Shoulder pivot Y / half span", f"{b['shoulderHeight']} / {b['shoulderHalfSpan']}", f"{a['shoulderHeight']} / {a['shoulderHalfSpan']}", "4.0389 / 0.9716"))
        doc.append(mrow("Hip pivot Y / half span", f"{b['hipHeight']} / {b['hipHalfSpan']}", f"{a['hipHeight']} / {a['hipHalfSpan']}", "2.1924 / 0.5"))
        doc.append(mrow("Total height (feet to head top)", f"{b['totalHeight']} (feet {b['feetY']})", f"{a['totalHeight']} (feet {a['feetY']})", "5.4572 +/- 2% (5.3481..5.5663)"))
        doc.append(mrow("Leg length (hip pivot to feet)", f"{b['legLength']}", f"{a['legLength']}", "2.1924"))
        doc.append(mrow("Arm thickness upper (X x Y x Z)", f"{b['armThicknessX']} x {b['armThicknessY']} x {b['armThicknessZ']}", f"{a['armThicknessX']} x {a['armThicknessY']} x {a['armThicknessZ']}", "1.0011 x 1.2416 x 1.0019"))
        doc.append(mrow("Lower arm thickness X", f"{b['lowerArmThicknessX']}", f"{a['lowerArmThicknessX']}", "1.0011"))
        doc.append(mrow("Hand size (L / R)", f"{b['handSize'][0]} x {b['handSize'][1]} x {b['handSize'][2]} / {b['rightHandSize'][0]} x {b['rightHandSize'][1]} x {b['rightHandSize'][2]}", f"{a['handSize'][0]} x {a['handSize'][1]} x {a['handSize'][2]} / {a['rightHandSize'][0]} x {a['rightHandSize'][1]} x {a['rightHandSize'][2]}", "0.9843 x 0.3158 x 1.0283"))
        doc.append(mrow("Foot size (X x Y x Z)", f"{b['footSize'][0]} x {b['footSize'][1]} x {b['footSize'][2]}", f"{a['footSize'][0]} x {a['footSize'][1]} x {a['footSize'][2]}", "1.0089 x 0.312 x 1.0011"))
        doc.append(mrow("Foot centre Z", f"{b['footCenter'][2]}", f"{a['footCenter'][2]}", "0"))
        doc.append(mrow("UpperTorso size", f"{b['upperTorsoSize'][0]} x {b['upperTorsoSize'][1]} x {b['upperTorsoSize'][2]}", f"{a['upperTorsoSize'][0]} x {a['upperTorsoSize'][1]} x {a['upperTorsoSize'][2]}", "1.9432 x 1.698 x 1.004"))
        doc.append(mrow("LowerTorso size", f"{b['lowerTorsoSize'][0]} x {b['lowerTorsoSize'][1]} x {b['lowerTorsoSize'][2]}", f"{a['lowerTorsoSize'][0]} x {a['lowerTorsoSize'][1]} x {a['lowerTorsoSize'][2]}", "1.9914 x 0.4007 x 1.004"))
        doc.append(mrow("rootHeight / HipHeight", f"{b['rootHeight']} / {b['hipHeightSetting']}", f"{a['rootHeight']} / {a['hipHeightSetting']}", "3.1924 / 2.1924"))
        doc.append("")
        doc.append(f"Head against R15: before the head bottom sits at {b['headBottom']} versus the R15 torso top {R15_METRICS['UpperTorsoTop']} (it sinks {round(R15_METRICS['UpperTorsoTop'] - b['headBottom'], 4)} studs into the chest) and the head centre is {round(b['headCenterY'] - R15_METRICS['HeadCenter'][1], 4)} studs below the R15 head centre. After, the head bottom stays on the R15 line {a['headBottom']} and the head centre is {a['headCenterY']}; the head is {row['headScaleTarget']}x the R15 head ({row['after']['headScaleY']}x height) so the hair and face stay readable. The neck pivot stays at 4.2904.")
        doc.append("")
    doc.append("## 3. Fault table (numbered H1 to H16)")
    doc.append("")
    doc.append("| Fault | Title | Helpers | Measured (before) | Target | Severity |")
    doc.append("| --- | --- | --- | --- | --- | --- |")
    for f in faults:
        doc.append(f"| {f['id']} | {f['title']} | {f['helpers']} | {f['value']} | {f['target']} | {f['severity']} |")
    doc.append("")
    doc.append("Pass row (not a fault): total height before is 5.4572 = 1.000x R15 on all three, feet at y = 0, 16 R15 part names and 15 canonical joint names, `Humanoid.RigType = R15`. The 0.82.0 uniform scale got the height right; H1-H16 are the proportion, attachment and budget faults left.")
    doc.append("")
    doc.append("## 4. Proposed fix per helper (standard R15 body + scaled accessories)")
    doc.append("")
    doc.append("Rule from AGENTS.md (0.78.0): the body is always Roblox's standard R15 rig as-is; we never model the body rig from scratch. The fix keeps the standard R15 body rows (`devtools/qchelpersv81/QcHelpersV81.luau` `R15Rig`, 16 parts, 15 canonical joints, 192 body triangles) and only scales the helper's accessory-bearing parts and their attachment points:")
    doc.append("")
    doc.append("- **Body rows**: LowerTorso, UpperTorso, both arms, both hands, both legs and both feet take the exact R15 sizes, rest centres and joint pivots (shoulders at +/-0.9716, y 4.0389; hips at +/-0.5, y 2.1924; feet at y 0; arm thickness 1.0011 x 1.2416 x 1.0019; foot 1.0089 x 0.312 x 1.0011).")
    doc.append("- **Accessory hosts / scaled parts**: Head is the one part off the R15 box because hair, face, glasses and head extras ride on it. It is scaled about the standard R15 head bottom line (4.2752), keeping the standard neck pivot (0, 4.2904, 0) and head x/z centre 0: Intern x1.05, Editor x1.08, Producer x1.06. That keeps the head in the 1.0-1.1x band and the total height inside 2% of R15 (see table below).")
    doc.append("- **Attachment points**: every joint pivot (neck, shoulders, elbows, wrists, hips, knees, ankles) is the standard R15 pivot. `Unit.rootHeight` becomes 3.1924 and `humanoid.HipHeight` becomes 2.1924 on all three.")
    doc.append("- **Held items and clothes**: hoodie, blazer, skirt, suit, lanyard, badge, glasses, watch, notepad, pencil and cane ride their host part boxes (hands, torso, head, legs, feet) and scale with them. No new mesh is modelled in this pass; the loaded helper mesh parts are re-sized and re-attached by the module's own rig table.")
    doc.append("")
    doc.append("| Helper | Head scale | New head size (X x Y x Z) | New total height | vs R15 | Why this factor |")
    doc.append("| --- | ---: | --- | ---: | ---: | --- |")
    for row in audit_rows:
        h = next(x for x in HELPERS if x["id"] == row["id"])
        a = row["after"]
        doc.append(f"| {row['name']} | x{h['headScale']} | {a['headSize'][0]} x {a['headSize'][1]} x {a['headSize'][2]} | {a['totalHeight']} | +{round((a['totalHeight'] / R15_METRICS['Height'] - 1) * 100, 2)}% | {h['reason']} |")
    doc.append("")
    doc.append("### 4.1 Triangle budget (3,000 accessory triangles, body 192)")
    doc.append("")
    doc.append("Live helper assets are full chibi models, so their whole mesh is the body plus clothes/hair/props. Recost against the R15 Base Plus Accessories rule (body 192 triangles, accessories <= 3,000):")
    doc.append("")
    doc.append("| Helper | Live total tris | R15 body | Live accessory tris | Over 3,000 cap | Change by this pass | Proposed rebuild accessory cap | Proposed total |")
    doc.append("| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
    for row in audit_rows:
        t = row["triangles"]
        doc.append(f"| {row['name']} | {t['total']:,} | {t['body']} | {t['accessories']:,} | +{t['over']:,} | 0 (rig table only, no mesh edit) | {t['proposedAccessories']:,} | {t['proposedTotal']:,} |")
    doc.append("")
    doc.append("- **Stage 1 (this apply)**: 0 triangles added or removed. The mesh is not edited; the 54 source edits only change rig sizes, centres, pivots, rootHeight and HipHeight. The helper stays over the 3,000 accessory cap until stage 2.")
    doc.append("- **Stage 2 (proposal, not uploaded by this pass)**: rebuild each helper as the standard R15 body (192 tris) plus accessories only, with accessory caps 2,400 (Intern) / 2,600 (Editor) / 2,800 (Producer), all at or under 3,000 (x5.07-x5.23 cut from today). The existing `blender/build_unit_accessories.py` pipeline with a 3,000 polycut budget is the target builder; this pass does not upload anything and does not invent asset ids.")
    doc.append("")
    doc.append("## 5. Apply tooling (`devtools/qchelpersv81/`)")
    doc.append("")
    doc.append("| File | Purpose |")
    doc.append("| --- | --- |")
    doc.append("| `build_qchelpersv81.py` | Builds the audit, pure module, render scene and this doc from the live rig tables |")
    doc.append("| `QcHelpersV81.luau` | Pure module: R15 reference, per-helper edit list (beforeRig/afterRig, rootHeight, HipHeight, triangle cost), faults, pure `patchSource` / `metrics` / `checkRig` functions; inserted into `ReplicatedStorage` |")
    doc.append("| `apply_qchelpersv81.luau` | Dry run by default; `--apply` writes `Place1.rbxl` + rollback JSON; marker `QcHelpersV81 = V81-QC-H`; second run is a no-op; `--rollback <json> --apply` restores byte-identical file |")
    doc.append("| `check_qchelpersv81.luau` | Read-only place check, PASS or FAIL per case, writes `check_report.txt` |")
    doc.append("| `check_report.txt` | Captured pending check, dry run, temp apply, applied check, second apply, rollback + `cmp` |")
    doc.append("| `render_qchelpers_v81.py` | Blender Cycles CPU software renderer (800x800, helper next to standard R15 dummy, front + side) |")
    doc.append("| `compose_qchelpers_v81.py` | Labels, contact sheet, `promo/qchelpers_v81/README.md`, `render_report.json` |")
    doc.append("| `audit_v81.json`, `render_scene.json` | Machine-readable audit and scene data |")
    doc.append("| `devtools/tests/qchelpersv81_tests.luau` | Failing-first Lune tests, registered in `devtools/verify.mjs` |")
    doc.append("")
    doc.append("### 5.1 Edits in the apply list")
    doc.append("")
    doc.append("- 3 helper modules x 18 edits = 54 source edits: 16 rig rows each (beforeRig -> afterRig) + `Unit.rootHeight` + `humanoid.HipHeight`.")
    doc.append("- 1 new ModuleScript `ReplicatedStorage.QcHelpersV81` (source = `devtools/qchelpersv81/QcHelpersV81.luau`) with attribute `QcHelpersV81 = V81-QC-H`.")
    doc.append("- 1 attribute on `ReplicatedStorage`: `QcHelpersV81 = V81-QC-H`; the same attribute on each of the 3 patched helper modules.")
    doc.append("- Total change records: 54 source edits + 1 insert + 4 markers = 59. Second `--apply` prints `already applied (V81-QC-H)` and writes nothing. Partial state fails closed.")
    doc.append("- Untouched: helper `modelAssetId`s and animation ids, `PropManifest`, `GameConfig`, save fields, prices, income, units, guardians, movement, audio, UI, VFX, terrain, other scripts.")
    doc.append("- Parts and proxies: 0 BaseParts added or removed (1,926 Workspace parts, 1,927 BaseParts total), 0 GUI/light/texture proxies added, 1 ModuleScript added (instances 4,198 -> 4,199). Totals stay 2,819 / 3,000 parts and 2,830 / 3,000 draw-call proxies.")
    doc.append("")
    doc.append("### 5.2 Publisher commands (from the repo root or `devtools/`)")
    doc.append("")
    doc.append("```bash")
    doc.append("cp Place1.rbxl /tmp/place_qchelpers_v81_baseline.rbxl")
    doc.append("lune run devtools/qchelpersv81/apply_qchelpersv81.luau                                      # dry run, writes nothing")
    doc.append("lune run devtools/qchelpersv81/apply_qchelpersv81.luau --apply                              # writes Place1.rbxl + devtools/qchelpersv81/rollback_qchelpersv81.json")
    doc.append("lune run devtools/qchelpersv81/check_qchelpersv81.luau --place Place1.rbxl                 # applied proof, writes check_report.txt")
    doc.append("lune run devtools/qchelpersv81/apply_qchelpersv81.luau --rollback devtools/qchelpersv81/rollback_qchelpersv81.json --apply")
    doc.append("# from devtools/ the same commands with qchelpersv81/... paths and ../Place1.rbxl")
    doc.append("```")
    doc.append("")
    doc.append("## 6. Renders (software, not Studio)")
    doc.append("")
    doc.append("`promo/qchelpers_v81/` holds 12 frames: for each of the 3 real helpers, a before and an after frame, from the front and from the side, with a standard R15 dummy standing beside the helper at the same camera distance (800x800, Blender Cycles CPU). `ref_helper_*.png` are the existing propkit preview reference sheets used first; the before/after frames are our own renders. `contact_sheet.png` puts every pair together, `render_report.json` records the frames and the fact they are not Studio screenshots.")
    doc.append("")
    doc.append("## 7. Verification")
    doc.append("")
    doc.append("- `devtools/tests/qchelpersv81_tests.luau` (registered in `devtools/verify.mjs`): at least 12 failing-first tests (audit, targets, triangle recost, apply dry run/idempotent/rollback, tamper detection, partial-state fail-closed, check report, renders, doc, registration).")
    doc.append("- `cd devtools && ./verify.sh` must print `OVERALL: PASS (19/19 checks ...)` and all Lune tests pass.")
    doc.append("- `check_report.txt` records the real runs: pending repo check, dry run, temp-copy apply, applied check, second apply no-op, rollback byte compare, and repo `Place1.rbxl` sha256 unchanged.")
    doc.append("")
    doc.append("## 8. What a player sees (plain words)")
    doc.append("")
    doc.append("After the publisher applies and publishes, the helpers at the stand and in plots look like normal adults next to the standard R15 players and units: no more giant chibi heads, arms and shoulders sit at human height, hips and legs match, and the feet are standard R15 feet. Heads stay a little bigger than R15 (5-8%) so hair and face still read at phone distance. Their held items (cane, notepad, pencil, glasses, watch) ride the standard hand and head boxes, so they look more compact than before. Prices, income, helper tiers, idle/walk clips, the helper stand, units, guardians, terrain, HUD and audio do not change, and parts and draw calls do not grow. Until you apply and publish, players see no change at all.")
    doc.append("")
    doc.append("## 9. Not verified")
    doc.append("")
    doc.append("- No Roblox Studio run and no live publish. Mesh behaviour on the real uploaded helper assets (how MeshParts look when re-sized from the rig table to the R15 rows) is checked headless from module source, not viewed in Studio. Exact manual check: publish, stand at the helper stand and next to a plot helper, compare with your avatar; look for stretched accessories such as the Producer cane or Intern notepad, which ride the standard hand box.")
    doc.append("- Renders are box proxies built from the real rig rows and spec colours, not the uploaded mesh and not Studio screenshots.")
    doc.append("- The 3,000 accessory triangle cap is not met by the live helper meshes (H15); stage 2 rebuild and upload are the fix.")
    doc.append("")
    (ROOT / "docs" / "QC_HELPERS_V81.md").write_text("\n".join(doc) + "\n", encoding="utf-8")
    print("built QcHelpersV81.luau, audit_v81.json, render_scene.json, docs/QC_HELPERS_V81.md")
    print("helpers:", ", ".join(order), "| faults:", len(faults))
    for row in audit_rows:
        b = row["before"]
        print(f"  {row['id']}: head ratio {b['headRatio']} -> {row['after']['headRatio']}, height {row['before']['totalHeight']} -> {row['after']['totalHeight']}, tris acc {row['triangles']['accessories']} -> proposed {row['triangles']['proposedAccessories']}")


if __name__ == "__main__":
    build()
