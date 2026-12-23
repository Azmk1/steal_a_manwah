"""Re-import a unit GLB into a fresh Blender scene and check it against its clips JSON.

Run: ./blender --background --factory-startup --python-exit-code 1 --python blender/tools/verify_glb.py -- \
         blender/units/p1-09/p1-09.glb blender/units/p1-09/p1-09.clips.json
"""
import json
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
glb_path, clips_path = argv[0], argv[1]
rest = json.loads(open(clips_path, encoding="utf-8").read())["rest"]
R15 = ["HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
       "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
       "RightUpperLeg", "RightLowerLeg", "RightFoot"]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb_path)
meshes = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
fails = []
if sorted(meshes) != sorted(R15):
    fails.append(f"mesh objects {sorted(meshes)} != R15 names")
total_tris = 0
total_verts = 0
rows = []
for name in R15:
    o = meshes.get(name)
    if o is None:
        continue
    me = o.data
    me.calc_loop_triangles()
    tris = len(me.loop_triangles)
    total_tris += tris
    total_verts += len(me.vertices)
    # world-space bounding box in Blender coords -> Roblox/glTF coords (x, z, -y)
    pts = [o.matrix_world @ v.co for v in me.vertices]
    rb = [Vector((p.x, p.z, -p.y)) for p in pts]
    mn = Vector((min(p.x for p in rb), min(p.y for p in rb), min(p.z for p in rb)))
    mx = Vector((max(p.x for p in rb), max(p.y for p in rb), max(p.z for p in rb)))
    center = (mn + mx) * 0.5
    size = mx - mn
    r = rest[name]
    dc = (center - Vector(r["position"])).length
    ds = max(abs(size[i] - r["size"][i]) for i in range(3))
    colors = len(me.color_attributes)
    if dc > 0.02 or ds > 0.02:
        fails.append(f"{name}: bbox mismatch center_err={dc:.4f} size_err={ds:.4f}")
    if colors < 1:
        fails.append(f"{name}: no vertex colour attribute after import")
    rows.append((name, tris, len(me.vertices), colors, round(dc, 4), round(ds, 4)))

print(f"GLB {glb_path}")
print(f"  meshes={len(meshes)} total_tris={total_tris} total_verts={total_verts} materials={len(bpy.data.materials)}")
for name, tris, verts, colors, dc, ds in rows:
    if name.startswith("  "):
        continue
    print(f"  {name:16s} tris={tris:5d} verts={verts:5d} color_attrs={colors} centre_err={dc} size_err={ds}")
# overall height in studs
all_pts = []
for o in meshes.values():
    all_pts += [o.matrix_world @ v.co for v in o.data.vertices]
zmin = min(p.z for p in all_pts)
zmax = max(p.z for p in all_pts)
print(f"  overall height = {zmax - zmin:.3f} studs = {(zmax - zmin) * 0.28:.3f} m (Roblox 1 stud = 0.28 m)")
if fails:
    print("GLB_REIMPORT_FAILED")
    for f in fails:
        print("  FAIL", f)
    sys.exit(1)
print("GLB_REIMPORT_OK")
