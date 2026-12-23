"""Pose the R15 joints on built characters and render a before/after pose card.

Used to prove the seam-locked decimation did not open joints:
  blender --background --factory-startup --python-exit-code 1 --python joint_check.py -- \
      --blend <char>.blend --out <dir> --stem <name> --kind unit --height 5.0
  python3 joint_check.py --combine <before.png> <after.png> <out.png>

The pose lifts the arms 60 degrees, bends both elbows 80 degrees, bends the left
knee 70 and the right knee 75 degrees and tilts the head 15 degrees.  The camera
and lights use the house reference-sheet setup (refsheets/refsheet_views.py).
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BLENDER_DIR = HERE.parent
REPO = BLENDER_DIR.parent
sys.path.insert(0, str(REPO / "refsheets"))

POSE = {
    "LeftUpperArm": ("z", 60), "RightUpperArm": ("z", -60),
    "LeftLowerArm": ("x", 80), "RightLowerArm": ("x", 80),
    "LeftUpperLeg": ("x", -35), "RightUpperLeg": ("x", 30),
    "LeftLowerLeg": ("x", 70), "RightLowerLeg": ("x", 75),
    "Head": ("x", 15),
}


def combine(a: str, b: str, out: str) -> None:
    from PIL import Image

    ia = Image.open(a).convert("RGBA")
    ib = Image.open(b).convert("RGBA")
    w, h = ia.size
    card = Image.new("RGBA", (w * 2 + 30, h + 20), (10, 17, 32, 255))
    for i, im in enumerate((ia, ib)):
        bg = Image.new("RGBA", im.size, (10, 17, 32, 255))
        bg.alpha_composite(im)
        card.paste(bg, (10 + i * (w + 10), 10))
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    card.convert("RGB").save(out)


def render(args) -> None:
    import bpy
    from mathutils import Matrix, Vector
    import refsheet_views as rv

    size = tuple(int(x) for x in args.size.lower().split("x"))
    k = args.height / 5.0
    bpy.ops.wm.open_mainfile(filepath=str(Path(args.blend).resolve()))
    scene = bpy.context.scene
    rig = bpy.data.objects["UnitRig"]
    rig.animation_data_clear()
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    scene.frame_set(0)
    bpy.context.view_layer.update()

    for name, (axis, deg) in POSE.items():
        pb = rig.pose.bones[name]
        pb.rotation_mode = "XYZ"
        setattr(pb.rotation_euler, axis, math.radians(deg))
    bpy.context.view_layer.update()
    bpy.context.evaluated_depsgraph_get()

    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
    pts = [p for o in meshes for p in (o.matrix_world @ Vector(c) for c in o.bound_box)]
    zs = [p.z for p in pts]

    class SceneArgs:
        samples = args.samples
        ortho_span = rv.ORTHO_SPAN[args.kind]

    sa = SceneArgs()
    sa.size = size
    cam, lights, target_z, distance = rv.setup_scene(scene, sa, k, min(zs), max(zs))
    cam.location = rv.payload_dir(args.azimuth, distance, 0.0, target_z)
    rv.look_at(cam, (0.0, 0.0, target_z))
    rv.aim_lights(lights, args.azimuth, k, target_z)

    out = Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(out / f"{args.stem}_posed.png")
    bpy.ops.render.render(write_still=True)
    print("JOINT_POSE_OK " + scene.render.filepath)


def main() -> None:
    ap = argparse.ArgumentParser(description="Posed joint proof render for a built character .blend")
    ap.add_argument("--blend")
    ap.add_argument("--out")
    ap.add_argument("--stem", default=None, help="output file stem (default: blend stem)")
    ap.add_argument("--kind", choices=["unit", "guardian"], default="unit")
    ap.add_argument("--height", type=float, default=5.0)
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--size", default="560x700")
    ap.add_argument("--azimuth", type=float, default=35.0)
    ap.add_argument("--combine", nargs=3, metavar=("BEFORE_PNG", "AFTER_PNG", "OUT_PNG"))
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    args = ap.parse_args(argv)
    if args.combine:
        combine(*args.combine)
        return
    if not args.blend or not args.out:
        ap.error("--blend and --out are required (or use --combine)")
    if args.stem is None:
        args.stem = Path(args.blend).stem
    render(args)


if __name__ == "__main__":
    main()
