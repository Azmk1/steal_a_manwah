"""Check a built unit .blend: 15-bone R15 armature, rigid weights, 3 actions, clean deformation.

Run: ./blender --background units/p1-09/p1-09.blend --python-exit-code 1 --python blender/tools/verify_rig.py
"""
import sys

import bpy
from mathutils import Matrix, Vector

BONES = ["LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
         "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
         "RightUpperLeg", "RightLowerLeg", "RightFoot"]
CLIPS = {"idle": 30, "walk": 27, "run": 18}
fails = []
rig = bpy.data.objects.get("UnitRig")
if rig is None or rig.type != "ARMATURE":
    print("RIG_CHECK_FAILED: UnitRig armature missing")
    sys.exit(1)
bones = [b.name for b in rig.data.bones]
if sorted(bones) != sorted(BONES):
    fails.append(f"bones mismatch: {sorted(bones)}")
print(f"RIG bones={len(bones)} root={[b.name for b in rig.data.bones if b.parent is None]}")

parts = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
print(f"RIG parts={len(parts)}")
for o in parts:
    mods = [m for m in o.modifiers if m.type == "ARMATURE" and m.object == rig]
    if not mods:
        fails.append(f"{o.name}: no Armature modifier bound to UnitRig")
    if o.name == "HumanoidRootPart":
        if o.vertex_groups:
            fails.append("HumanoidRootPart should have no weights")
        continue
    groups = [g.name for g in o.vertex_groups]
    if groups != [o.name]:
        fails.append(f"{o.name}: vertex groups {groups} != [{o.name}]")
        continue
    gi = o.vertex_groups[o.name].index
    bad = 0
    for v in o.data.vertices:
        w = [g.weight for g in v.groups if g.group == gi]
        if len(v.groups) != 1 or not w or abs(w[0] - 1.0) > 1e-6:
            bad += 1
    if bad:
        fails.append(f"{o.name}: {bad} vertices are not rigidly weighted (weight 1.0 to own bone)")

# actions exist with the right frame ranges
for name, n in CLIPS.items():
    act = bpy.data.actions.get(name)
    if act is None:
        fails.append(f"action {name} missing")
        continue
    fr = tuple(round(x, 2) for x in act.frame_range)
    print(f"RIG action {name}: frames {fr} ({n} frames at 30 fps = {n / 30:.3f} s), fcurves={len(act.fcurves) if hasattr(act, 'fcurves') else 'slotted'}")
    if abs(fr[0]) > 1e-6 or abs(fr[1] - n) > 1e-6:
        fails.append(f"action {name}: frame range {fr} != (0, {n})")

# rest state of each mesh for a rigid-deformation check
rest_edges = {}
rest_pos = {}
for o in parts:
    mw = o.matrix_world.copy()
    me = o.data
    rest_edges[o.name] = [(e.vertices[0], e.vertices[1],
                           ((mw @ me.vertices[e.vertices[0]].co) - (mw @ me.vertices[e.vertices[1]].co)).length)
                          for e in me.edges]
    rest_pos[o.name] = [mw @ v.co for v in me.vertices]


def assign(act):
    if rig.animation_data is None:
        rig.animation_data_create()
    rig.animation_data.action = act
    try:
        if len(act.slots) > 0:
            rig.animation_data.action_slot = act.slots[0]
    except Exception:
        pass


for clip, n in CLIPS.items():
    act = bpy.data.actions.get(clip)
    if act is None:
        continue
    assign(act)
    for frame in (n // 4, n // 2, (3 * n) // 4, n):
        bpy.context.scene.frame_set(frame)
        dg = bpy.context.evaluated_depsgraph_get()
        worst = 0.0
        max_move = 0.0
        for o in parts:
            ev = o.evaluated_get(dg)
            me = ev.data
            mw = ev.matrix_world
            # edge length preservation = rigid deformation, no stretching or tearing
            edges = rest_edges[o.name]
            for (a, b, L0) in edges:
                L1 = ((mw @ me.vertices[a].co) - (mw @ me.vertices[b].co)).length
                worst = max(worst, abs(L1 - L0))
            mv = max(((mw @ me.vertices[i].co) - rest_pos[o.name][i]).length for i in range(0, len(me.vertices), max(1, len(me.vertices) // 12)))
            max_move = max(max_move, mv)
        if worst > 1e-4:
            fails.append(f"{clip}@{frame}: edge length changed by {worst:.5f} (not rigid)")
        if clip != "idle" and max_move < 0.05:
            fails.append(f"{clip}@{frame}: parts barely move (max {max_move:.4f})")
        print(f"RIG pose {clip}@{frame:2d}: max_edge_change={worst:.7f} max_vertex_move={max_move:.3f} studs")

# joint bend check at walk mid-stride
assign(bpy.data.actions["walk"])
bpy.context.scene.frame_set(7)
bpy.context.view_layer.update()
hip = rig.pose.bones["LeftUpperLeg"]
knee = rig.pose.bones["LeftLowerLeg"]
elbow = rig.pose.bones["LeftLowerArm"]
for pb in (hip, knee, elbow):
    ang = pb.rotation_quaternion.angle
    print(f"RIG bend walk@7 {pb.name}: local rotation {ang * 57.2958:.1f} deg")
    if ang * 57.2958 < 3.0:
        fails.append(f"joint {pb.name} does not bend at walk@7")

print(f"RIG_CHECKS {'OK' if not fails else 'FAILED'}")
for f in fails:
    print("  FAIL", f)
if fails:
    sys.exit(1)
