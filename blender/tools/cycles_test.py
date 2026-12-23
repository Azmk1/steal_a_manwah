"""Small CPU Cycles test: renders the default scene (cube, light, camera) to a PNG.

Run: ./blender --background --factory-startup --python tools/cycles_test.py -- out/cycles_test.png
"""
import sys
import time

import bpy

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "cycles_test.png"

scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 16
scene.cycles.use_denoising = True
scene.render.resolution_x = 200
scene.render.resolution_y = 150
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = out

t0 = time.time()
bpy.ops.render.render(write_still=True)
print(f"CYCLES_OK device={scene.cycles.device} samples={scene.cycles.samples} size=200x150 seconds={time.time() - t0:.2f}")
