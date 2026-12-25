# sections_v78 - 0.78.0 Safe Zone and Plots Pass (models and design only)

Headless design pass for the safe zone and the 5-plot home row. `Place1.rbxl` is not edited by this
folder's scripts unless the publisher runs the apply script; see `docs/SECTIONS_V78.md` section 8 for
the handoff.

| File | What it is |
|---|---|
| `build_sections_v78.py` | Single source of truth: defines every new part, restyle, removal, sign and the budget math; validates clearances, locked anchors and sign text; writes `sections_v78.json`, `removed_v77.json`, `scene_v78.json` |
| `sections_v78.json` | Generated data read by the apply script and the tests (74 parts, 17 SurfaceGuis, 354 restyles, 58 removals, 92 locked anchors, sign items) |
| `apply_sections_v78.luau` | Idempotent Lune apply script: dry run by default, `--apply` writes, `--place <path>` / `--data <path>` options, marker `MapAdditions.SectionsV78 = "0.78.0"`, old values in `V78Old_<Property>` attributes, fails closed on a missing anchor |
| `sectionsv78_tests.luau` | 19 Lune tests (failing-first). Copy to `devtools/tests/sectionsv78_tests.luau` after applying the patch and add it to `TEST_FILES` in `devtools/verify.mjs` |
| `render_sections_v78.py` | Blender Cycles proxy renderer (reads `scene_v77.json` + `scene_v78.json`, writes `promo/sections_v78/`) |
| `compose_sections_v78.py` | Pillow boards, before/after panels and phone contact sheets |
| `dump_scene.luau` | Read-only BasePart snapshot: `lune run sections_v78/dump_scene.luau [place] [out json]` |
| `dump_place.luau` | Read-only text tree dump (wrote `place_dump.txt`) |
| `place_dump.txt` | Text tree of `MapAdditions` (depth 5, positions, sizes, colours, prompts) |
| `scene_v77.json` | Before scene: all Workspace BaseParts in the 0.76.0 place |
| `scene_v78.json` | After scene: before - 58 removals + 74 new parts + restyles + sign items |
| `removed_v77.json` | Rollback data for the 58 removed decorative ring parts |

## Commands

```bash
# from the repo root
python3 sections_v78/build_sections_v78.py                                  # rebuild data + validate
lune run sections_v78/apply_sections_v78.luau                               # dry run (writes nothing)
lune run sections_v78/apply_sections_v78.luau --apply                       # write Place1.rbxl
lune run sections_v78/apply_sections_v78.luau --apply --place /tmp/copy.rbxl  # safe test on a copy

# tests (from devtools/, after copying to devtools/tests/)
lune run tests/sectionsv78_tests.luau [path to place]

# renders
./blender/blender --background --factory-startup --python sections_v78/render_sections_v78.py -- --samples 14
python3 sections_v78/compose_sections_v78.py
```

Numbers: 74 new parts x 12 triangles = 888 triangles, 17 SurfaceGuis, 58 removals, 0 new asset ids;
parts 2,919 -> 2,935 (cap 3,000), draw-call proxies 2,949 -> 2,982 (cap 3,000), margin 65 / 18.
