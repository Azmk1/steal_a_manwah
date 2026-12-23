# Blender 4.5.18 LTS headless Cycles (own blender/install_blender.sh + render_still.py)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/blender
- Licence: Blender is GPL-3.0-or-later; own scripts are internal (no public licence file).
- What it does: Installs Blender 4.5.18 LTS without root and renders CPU Cycles previews and transparent 800x800 character stills used by the trailer and shorts.
- Verdict: untested - needs PC
- Tested: 2026-12-23 - `promo/trailer/render_still.py` compiles with the other repo Python files; not run because this chat has no Blender install (`bash blender/install_blender.sh` downloads 361 MB and is a long install).
- Use: `bash blender/install_blender.sh` then `./blender/blender --background --factory-startup --python blender/tools/cycles_test.py -- blender/out/cycles_test.png`
- Reach for it when: You need transparent renders of built models for sheets, trailers or thumbnails on a cloud Linux box.
