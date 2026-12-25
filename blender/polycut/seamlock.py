"""Seam-locked triangle reduction for the R15 character part meshes.

Why this exists
---------------
A previous low-poly pass decimated every part with no memory of the R15 joints
and removed the round joint caps.  The end faces of the limbs shrank and the
elbow / knee gaps opened when the rig bent.

This module fixes that at the root:
  1. Before any decimation it finds the seam vertices of every part: the vertex
     rings on the joint end faces (elbow, knee, shoulder, wrist, ankle, waist,
     neck and hip seams) plus the shoulder side bands of the upper torso and
     the matching joint planes of any Acc_* accessory welded to that host.
  2. Those seam vertices go in a lock set and are excluded from the decimation
     vertex group.  The Collapse Decimate modifier only touches vertices in
     the "pc_decimatable" group, so a locked seam vertex can never move.
  3. The round joint caps (the spheres at the ends of the arm / leg boxes that
     fill the joint when it bends) sit on those end planes; their poles are on
     the seam plane and are locked with it, and the cap shells stay inside the
     protected end bands.
  4. After decimation every locked vertex is checked against the original
     coordinates.  A seam that moved is reported as a failure.

Priority
--------
Faces + hair (Head, Acc_Head), hands (Hand, Acc_Hand) and feet (Foot, Acc_Foot)
are "protected": they keep the highest ratio in the budget solver.  Main body
forms are "body", accessories and small details are "acc", the hidden
HumanoidRootPart is "root".

All coordinates below are studs (Blender units); guardians are built at scale
1.4 and every distance is multiplied by that scale.
"""
from __future__ import annotations

from collections import OrderedDict

import bpy

# R15 body parts that lock top / bottom / shoulder seam planes.
# top = +Z in Blender local space = R15 +Y (up).
PART_ENDS = {
    "Head": ("bottom",),
    "UpperTorso": ("top", "bottom", "shoulders"),
    "LowerTorso": ("top", "bottom"),
    "LeftUpperArm": ("top", "bottom"),
    "LeftLowerArm": ("top", "bottom"),
    "LeftHand": ("top",),
    "RightUpperArm": ("top", "bottom"),
    "RightLowerArm": ("top", "bottom"),
    "RightHand": ("top",),
    "LeftUpperLeg": ("top", "bottom"),
    "LeftLowerLeg": ("top", "bottom"),
    "LeftFoot": ("top",),
    "RightUpperLeg": ("top", "bottom"),
    "RightLowerLeg": ("top", "bottom"),
    "RightFoot": ("top",),
    "HumanoidRootPart": (),
}

PROTECTED_HOSTS = {"Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"}
BODY_MAIN = {
    "UpperTorso", "LowerTorso",
    "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
    "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
}
R15_PARTS = set(PART_ENDS)

# Seam band thickness in studs (before x scale): the flat end face ring that
# meets the neighbouring part at the joint (plus the pole ring of the joint cap
# sphere touching that plane).  Kept thin so the bevel behind the seam can still
# be simplified without moving any seam vertex.
SEAM_BAND = 0.035
# Shoulder lock zone on the upper torso: side faces in the top part of the box.
SHOULDER_SIDE_Z = 0.15

# Budget solver: ratio(category, m) = clamp(floor, CAP, BASE + m * WEIGHT).
CAP = 1.0
BASE = {"protected": 0.78, "body": 0.36, "acc": 0.22, "root": 0.30}
WEIGHT = {"protected": 0.60, "body": 0.30, "acc": 0.15, "root": 0.10}
# Hard floors: faces / hair / hands / feet never drop below 54% of their LOD
# geometry; small shells (flat details, buttons, cuffs) are left untouched so
# they cannot collapse into slivers.
FLOOR = {"protected": 0.54, "body": 0.26, "acc": 0.16, "root": 0.25}
MIN_TRIS = {"protected": 128, "body": 48, "acc": 28, "root": 12}
SMALL_PART_TRIS = 48
# Small closed shells inside a part (flat decal boxes, buttons, trim strips) are
# locked whole: collapse decimation turns a 12-triangle flat box into a sliver.
SMALL_COMPONENT_TRIS = 36
# Small flat one-segment boxes (37-48 tris: collar flaps, ribbon ties, pocket
# strips, cuffs) are locked too: collapse flattens them into jagged slivers.
# Only compact shells count (max span <= 0.65 studs x scale), so long coat and
# cape panels are still decimated.
SMALL_BOX_TRIS = 48
SMALL_BOX_SPAN = 0.65
SMALL_BOX_ASPECT = 0.30


def host_name(name: str) -> str:
    """R15 host part of a body part or accessory name (Acc_<Host> or Acc_<Host>_<Kind>)."""
    if not name.startswith("Acc_"):
        return name
    rest = name[4:]
    if rest in PART_ENDS:
        return rest
    return rest.split("_")[0]


def part_category(name: str) -> str:
    if name == "HumanoidRootPart":
        return "root"
    host = host_name(name)
    if host in PROTECTED_HOSTS:
        return "protected"
    if host in BODY_MAIN:
        return "body"
    return "acc"


def mesh_tris(mesh) -> int:
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


def _world_bounds(obj):
    mw = obj.matrix_world
    pts = [mw @ v.co for v in obj.data.vertices]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    return (min(xs), max(xs), min(ys), max(ys), min(zs), max(zs))


def seam_lock_set(obj, host_obj, scale: float):
    """Return (locked vertex indices of obj, list of lock reasons by name).

    host_obj is the R15 body part that owns the joints (obj itself for a body
    part, the welded host for an Acc_* accessory)."""
    host = host_obj.name
    ends = PART_ENDS.get(host, ())
    if not ends:
        return set(), []
    if obj.data is host_obj.data:
        bounds = _world_bounds(host_obj)
    else:
        bounds = _world_bounds(host_obj)
    hx0, hx1, _hy0, _hy1, hz0, hz1 = bounds
    hcx = (hx0 + hx1) * 0.5
    hcz = (hz0 + hz1) * 0.5
    half_x = (hx1 - hx0) * 0.5
    band = SEAM_BAND * scale
    mw = obj.matrix_world
    locked = set()
    reasons = []
    for v in obj.data.vertices:
        p = mw @ v.co
        hit = None
        if "bottom" in ends and p.z <= hz0 + band:
            hit = "bottom"
        elif "top" in ends and p.z >= hz1 - band:
            hit = "top"
        elif (
            "shoulders" in ends
            and abs(p.x - hcx) >= half_x - band
            and p.z >= hcz + SHOULDER_SIDE_Z * scale
        ):
            hit = "shoulder"
        if hit is not None:
            locked.add(v.index)
    if locked:
        reasons = sorted(set(
            e for e in ends
        ))
    return locked, reasons


def small_component_vertices(mesh, scale: float = 1.0, max_tris: int = SMALL_COMPONENT_TRIS) -> set:
    """Vertices of every connected shell in the mesh with at most max_tris triangles."""
    parent = list(range(len(mesh.vertices)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    def union(a, b):
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[rb] = ra

    for e in mesh.edges:
        union(e.vertices[0], e.vertices[1])
    tris = {}
    for p in mesh.polygons:
        root = find(p.vertices[0])
        tris[root] = tris.get(root, 0) + (len(p.vertices) - 2)
    ext = {}
    for v in mesh.vertices:
        root = find(v.index)
        if root not in ext:
            ext[root] = [list(v.co), list(v.co)]
        else:
            for i in range(3):
                ext[root][0][i] = min(ext[root][0][i], v.co[i])
                ext[root][1][i] = max(ext[root][1][i], v.co[i])
    lock_roots = set()
    for root, t in tris.items():
        if t <= max_tris:
            lock_roots.add(root)
            continue
        if t <= SMALL_BOX_TRIS:
            mn, mx = ext[root]
            dims = [mx[i] - mn[i] for i in range(3)]
            if (max(dims) > 1e-6 and max(dims) <= SMALL_BOX_SPAN * scale
                    and min(dims) / max(dims) <= SMALL_BOX_ASPECT):
                lock_roots.add(root)
    locked = set()
    for v in mesh.vertices:
        if find(v.index) in lock_roots:
            locked.add(v.index)
    return locked


def _set_rigid_weights(obj, bone_name: str):
    """Re-assert the rigid R15 binding: one bone, weight 1.0 on every vertex."""
    obj.vertex_groups.clear()
    vg = obj.vertex_groups.new(name=bone_name)
    vg.add([v.index for v in obj.data.vertices], 1.0, "REPLACE")


def _apply_decimate(obj, ratio: float, locked: set) -> None:
    me = obj.data
    vg = obj.vertex_groups.new(name="pc_decimatable")
    unlocked = [v.index for v in me.vertices if v.index not in locked]
    if unlocked:
        vg.add(unlocked, 1.0, "REPLACE")
    mod = obj.modifiers.new(name="pc_decimate", type="DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = max(0.01, min(1.0, ratio))
    mod.vertex_group = vg.name
    mod.invert_vertex_group = False
    mod.use_collapse_triangulate = True
    mod.use_symmetry = False
    bpy.context.view_layer.objects.active = obj
    with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj],
                                   selected_editable_objects=[obj]):
        # Decimate the rest mesh first, then let the armature modifier stay on top.
        bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if "pc_decimatable" in obj.vertex_groups:
        obj.vertex_groups.remove(obj.vertex_groups["pc_decimatable"])


def _ratio_schedule(parts, budget: int, m: float):
    """parts: list of (name, before_tris). Returns dict name -> ratio."""
    out = {}
    for name, tris in parts:
        cat = part_category(name)
        floor = max(FLOOR[cat], min(1.0, MIN_TRIS[cat] / max(tris, 1)))
        if tris <= SMALL_PART_TRIS:
            floor = 1.0
        r = BASE[cat] + m * WEIGHT[cat]
        out[name] = max(floor, min(CAP, r))
    return out


def _solve_m(parts, budget: int) -> float:
    lo, hi = -1.5, 2.0
    for _ in range(40):
        mid = (lo + hi) * 0.5
        sched = _ratio_schedule(parts, budget, mid)
        total = sum(tris * sched[name] for name, tris in parts)
        if total > budget:
            hi = mid
        else:
            lo = mid
    return (lo + hi) * 0.5


def decimate_character(part_objs, scale: float = 1.0, budget: int = 3000,
                       max_passes: int = 6, margin: float = 0.985) -> dict:
    """Seam-locked decimation of one character's part objects (in place).

    part_objs: list of Blender mesh objects (16 R15 body parts + Acc_*).
    Every locked seam vertex keeps its exact rest-pose position.
    Returns a report dict with before/after per part and seam checks.
    """
    by_name = {o.name: o for o in part_objs}
    names = sorted(by_name)
    before_tris = {n: mesh_tris(by_name[n].data) for n in names}
    total_before = sum(before_tris.values())

    # Back up the original mesh datablocks and record locked seams.
    backups = {}
    locks = {}
    seam_world = {}
    for n in names:
        o = by_name[n]
        host = by_name.get(host_name(n), o)
        backups[n] = o.data.copy()
        seam_locked, reasons = seam_lock_set(o, host, scale)
        detail_locked = small_component_vertices(o.data, scale=scale)
        locked = seam_locked | detail_locked
        locks[n] = (locked, reasons, seam_locked, detail_locked)
        mw = o.matrix_world.copy()
        seam_world[n] = {
            i: (mw @ o.data.vertices[i].co).copy() for i in seam_locked
        }

    parts_list = [(n, before_tris[n]) for n in names]
    # Start at a target just under the budget and tighten if the real collapse
    # ratio lands above it (decimation is not perfectly linear on tiny shells).
    target = budget * margin
    best = None
    attempts = []
    for attempt in range(max_passes):
        # restore originals
        for n in names:
            o = by_name[n]
            o.data = backups[n].copy()
        m = _solve_m(parts_list, target)
        sched = _ratio_schedule(parts_list, target, m)
        for n in names:
            o = by_name[n]
            locked = locks[n][0]
            ratio = sched[n]
            if ratio < 0.999 and len(o.data.vertices) > len(locked):
                _apply_decimate(o, ratio, locked)
            _set_rigid_weights(o, host_name(n))
        after_tris = {n: mesh_tris(by_name[n].data) for n in names}
        total_after = sum(after_tris.values())
        attempts.append({"target": round(target, 1), "m": round(m, 4),
                         "total_after": total_after})
        if best is None or total_after < best[0]:
            best = (total_after, after_tris, m, sched, attempt)
        if total_after <= budget:
            best = (total_after, after_tris, m, sched, attempt)
            break
        # scale the next target down in proportion to the overshoot
        target = max(budget * 0.55, target * (budget / max(total_after, 1)) * margin)

    total_after, after_tris, m_used, sched_used, attempts_used = best
    # Re-apply the winning schedule if the last attempt was not the best one.
    if total_after != sum(mesh_tris(o.data) for o in part_objs):
        for n in names:
            o = by_name[n]
            o.data = backups[n].copy()
        for n in names:
            o = by_name[n]
            _apply_decimate(o, sched_used[n], locks[n][0])
            _set_rigid_weights(o, host_name(n))
        after_tris = {n: mesh_tris(by_name[n].data) for n in names}
        total_after = sum(after_tris.values())

    # Verify every locked seam vertex survived at its exact rest position.
    seam_report = {}
    seams_ok = True
    for n in names:
        o = by_name[n]
        mw = o.matrix_world
        after_coords = [mw @ v.co for v in o.data.vertices]
        missing = 0
        worst = 0.0
        for p in seam_world[n].values():
            d = min(((p - q).length for q in after_coords), default=1e9)
            worst = max(worst, d)
            if d > 1e-4 * max(scale, 1.0):
                missing += 1
        if missing:
            seams_ok = False
        seam_report[n] = {
            "seam_vertices": len(locks[n][2]),
            "detail_locked_vertices": len(locks[n][3]),
            "locked_vertices": len(locks[n][0]),
            "seam_rings": locks[n][1],
            "missing": missing,
            "max_move": round(worst, 6),
        }

    mats_before = {n: [m.name for m in backups[n].materials] for n in names}
    mats_after = {n: [m.name for m in by_name[n].data.materials] for n in names}
    colors_ok = all(
        len([a for a in by_name[n].data.color_attributes]) > 0 for n in names
    )
    per_part = {}
    for n in names:
        locked, reasons, seam_locked, detail_locked = locks[n]
        per_part[n] = {
            "category": part_category(n),
            "before": before_tris[n],
            "after": after_tris[n],
            "ratio_requested": round(sched_used[n], 4),
            "ratio_actual": round(after_tris[n] / before_tris[n], 4) if before_tris[n] else 0.0,
            "seam_vertices": len(seam_locked),
            "detail_locked_vertices": len(detail_locked),
            "locked_vertices": len(locked),
            "locked_total_vertices": len(backups[n].vertices),
            "seam_rings": reasons,
            "seam_missing": seam_report[n]["missing"],
        }

    # Free the backup datablocks.
    for n in names:
        bpy.data.meshes.remove(backups[n])

    return {
        "budget": budget,
        "triangles_before": total_before,
        "triangles_after": total_after,
        "within_budget": total_after <= budget,
        "saved": total_before - total_after,
        "saved_pct": round(100.0 * (total_before - total_after) / max(total_before, 1), 2),
        "seams_preserved": seams_ok,
        "colors_preserved": colors_ok,
        "materials_same": mats_before == mats_after,
        "materials_before": mats_before,
        "materials_after": mats_after,
        "solver_m": round(m_used, 4),
        "attempts": attempts,
        "parts": per_part,
        "seam_check": seam_report,
    }
