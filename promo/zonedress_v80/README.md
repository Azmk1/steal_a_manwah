# promo/zonedress_v80 — Zone Sections Dressing Pass (V80), 0.82.0

Prototype renders for the six dressed speed zones, built by Blender 4.5.18 LTS (Cycles CPU, 16
samples) from `devtools/zonedressv80/render_dump.json` — a read-only dump of the 0.81.0 place (BEFORE)
— plus the V80 spec (AFTER: 36 new parts, 24 glow reskins, 12 wall banners), the 13 tiled textures and
the `atmosv78` zone profiles. **Not Roblox Studio screenshots**; the
repo `Place1.rbxl` is not edited by this pass.

Every render shows a standard R15 dummy (15-block stand-in, 5.4572 studs, feet on the road) in the lane
for scale.

| File | Size | What it shows |
| --- | --- | --- |
| `p1.png` | 390 × 844 | AFTER 0.82.0 — Newsstand Alley · The Sound of Your Heart · GOLD `#ffbe3c` |
| `p2.png` | 390 × 844 | AFTER 0.82.0 — Bookstore Row · Lookism · CYAN `#00d4ff` |
| `p3.png` | 390 × 844 | AFTER 0.82.0 — Print House · Wind Breaker · MINT `#8cffd2` |
| `p4.png` | 390 × 844 | AFTER 0.82.0 — Webtoon Studio · Noblesse · PURPLE `#a855f7` |
| `p5.png` | 390 × 844 | AFTER 0.82.0 — Archive Tower · Tower of God · BLUE `#1e90ff` |
| `p6.png` | 390 × 844 | AFTER 0.82.0 — Finale Spire · Solo Leveling · GOLD `#ffbe3c` |
| `overview_before_after.png` | 2378 × 686 | Two rows (BEFORE 0.81.0 / AFTER 0.82.0) × six zones, 380 × 210 cells, same camera and R15 dummy |
| `contact_sheet.png` | 1250 × 1904 | All six phone boards on one page |
| `render_metrics.json` | — | Cameras, R15 dummy poses, zone summary, budget, sizes and sha256 of every file |

The one-page design reference sheet is `refsheets/zonedress_v80_reference.png` (six zone themes, plot
accents, prop language, silhouette rules, texture set).

## What the renders show

- **Banners and glow reskins:** 12 tiled wall banners (`path_pN` weave) on the ZoneDeco run walls,
  12 curb lanterns (the `EdgeL`/`EdgeR` hosts), 12 lane glyph plates (the `GroundA`/`GroundB` hosts)
  in each zone's accent — GOLD p1/p6, CYAN p2, MINT p3, PURPLE p4, BLUE p5.
- **New kerb props (6 per zone):** small low-poly Parts on the kerbs at x = -199.2 and x = -167.8,
  z offsets from the gate: left -54, -116, -166; right -58, -120, -168. They read clearly in the
  overview cells; in the phone shots the nearest ones sit at the frame edge.
- **Before/after:** BEFORE cells are the same 0.81.0 zone geometry (dormant glow hosts still invisible,
  no banners, no kerb props); AFTER cells add the 60 visible additions.

## Cameras

- **Phone (390 × 844, FOV 82):** position `(-187.5, 20.8, gateZ - 18)`, target `(-180.0, 6.5, gateZ - 114)`,
  R15 dummy at `(-186.0, gateZ - 42)`, yaw 165°.
- **Overview (760 × 420, FOV 60):** position `(-183.5, 31.0, gateZ - 14)`, target `(-183.5, 15.5, gateZ - 88)`,
  R15 dummy at `(-189.8, gateZ - 40)`, yaw 195°. Overview cells are downscaled ×0.5 to 380 × 210.

Gate z: p1 366, p2 166, p3 -34, p4 -234, p5 -434, p6 -634.

## Rebuild

```bash
# from the repo root; the dump is read-only from the raw 0.81.0 place
cd devtools && lune run zonedressv80/export_render_dump.luau ../Place1.rbxl zonedressv80/render_dump.json && cd ..
../repo/blender/blender --background --factory-startup --python devtools/zonedressv80/render_zonedress.py -- --samples 16
#   -> raw renders in promo/zonedress_v80/_raw/ (phone_p1..6, overview_before_p1..6, overview_after_p1..6)
python3 devtools/zonedressv80/compose_zonedress.py
#   -> p1..p6.png, overview_before_after.png, contact_sheet.png, render_metrics.json, refsheets/zonedress_v80_reference.png
```

`_raw/` holds the 18 unlabelled render PNGs and is not part of the committed promo set.
