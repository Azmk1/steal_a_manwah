"""3/4 preview render for one guardian (Cycles CPU, one pose) for blender/guardians/previews/."""
import math
import time

import bpy
from mathutils import Vector

from guardian_anim import apply_pose, pose_for, rest_rotations


def _hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def _look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def _add_area(collection, name, loc, target, energy, size, color=(1.0, 1.0, 1.0)):
    light = bpy.data.lights.new(name, "AREA")
    light.energy = energy
    light.size = size
    light.color = color
    obj = bpy.data.objects.new(name, light)
    collection.objects.link(obj)
    obj.location = loc
    _look_at(obj, target)
    return obj


def _add_plane(collection, name, size, loc, rot, color, rough=0.92):
    mesh = bpy.data.meshes.new(name)
    h = size / 2.0
    mesh.from_pydata([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)], [], [(0, 1, 2, 3)])
    mesh.update()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    return obj


def render_guardian_preview(scene, rig, part_objs, k, out_path, samples=16, res=(640, 640),
                            floor_hex="#3A4658", backdrop_hex="#202B40", clip="idle", frame=8):
    """One 3/4 view render (camera on the character's front-left, looking slightly down)."""
    t0 = time.time()
    stage = bpy.data.collections.new("GuardianPreviewStage")
    scene.collection.children.link(stage)
    rest_rot = rest_rotations(rig)
    for o in [rig] + list(part_objs):
        o.hide_render = True
    # One posed copy of the rig and its parts.
    r2 = rig.copy()
    r2.data = rig.data
    r2.name = "pv_guardian_rig"
    r2.animation_data_clear()
    r2.location = (0.0, 0.0, 0.0)
    stage.objects.link(r2)
    for p in part_objs:
        c = p.copy()
        c.data = p.data
        c.name = f"pv_{p.name}"
        c.parent = r2
        c.matrix_parent_inverse = p.matrix_parent_inverse.copy()
        c.hide_render = False
        for m in c.modifiers:
            if m.type == "ARMATURE":
                m.object = r2
        stage.objects.link(c)
    apply_pose(r2, pose_for(clip, frame, k), rest_rot)

    # Character faces Blender +Y. Camera sits in front (+Y) and to the +X side = 3/4 view.
    _add_plane(stage, "pv_floor", 90.0 * k, (0.0, 3.0 * k, -0.016 * k), (0.0, 0.0, 0.0), _hex_rgb(floor_hex))
    _add_plane(stage, "pv_wall", 90.0 * k, (0.0, -10.0 * k, 14.0 * k), (math.radians(-90), 0.0, 0.0), _hex_rgb(backdrop_hex))

    _add_area(stage, "pv_key", (-6.5 * k, 9.0 * k, 10.5 * k), (0.0, 0.0, 3.5 * k), 1300.0 * k * k, 6.0 * k, (1.0, 0.96, 0.90))
    _add_area(stage, "pv_fill", (8.5 * k, 9.5 * k, 5.5 * k), (0.0, 0.0, 3.5 * k), 420.0 * k * k, 6.0 * k, (0.82, 0.90, 1.0))
    _add_area(stage, "pv_rim", (0.5 * k, -6.0 * k, 9.0 * k), (0.0, 0.0, 3.6 * k), 800.0 * k * k, 4.5 * k, (0.72, 0.84, 1.0))

    cam_data = bpy.data.cameras.new("pv_camera")
    cam_data.lens = 50.0
    cam = bpy.data.objects.new("pv_camera", cam_data)
    stage.objects.link(cam)
    cam.location = (7.2 * k, 13.4 * k, 5.6 * k)
    _look_at(cam, (0.0, 0.0, 3.45 * k))
    scene.camera = cam

    world = bpy.data.worlds.new("pv_world")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.16, 0.22, 0.36, 1.0)
    bg.inputs[1].default_value = 0.55
    scene.world = world

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.film_transparent = False
    for vt, look in (("AgX", "AgX - Medium High Contrast"), ("AgX", "Medium High Contrast"), ("Standard", "None")):
        try:
            scene.view_settings.view_transform = vt
            scene.view_settings.look = look
            break
        except Exception:
            continue
    scene.frame_set(0)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    return time.time() - t0
