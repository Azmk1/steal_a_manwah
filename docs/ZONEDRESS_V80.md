# Zone Sections Dressing Pass (V80) — Steal a Manhwa Pack 0.82.0

Design and models pass for the six speed-zone sections. **The live place is not edited by this pass.**
The publisher chat owns `Place1.rbxl`, `publish.mjs` and the live place. `devtools/zonedressv80/` holds
an idempotent apply script, its spec and its tests; nothing under `.github/`, `bin/` or `.env` is part
of this pass.

Checked against: `main` at `e33cf68` (0.81.0 UI Text and Voice, Roblox v76; rebased for sync onto
`f8314a0`, which only adds the separate 0.82.0 Model Scale Pass files under `devtools/scalev80/`,
`docs/SCALE_V80.md` and `promo/scale_v80/` and one `verify.mjs` line — `Place1.rbxl` is unchanged),
saved place 2,050
Workspace parts / 2,943 total / 2,932 draw-call proxies (`measure_v67`; `perfv44_tests` pins 2,944
and 2,933), `Workspace.MapAdditions.ZoneAtmos` (24 dormant glow hosts), `ZoneDeco_p1..p6` run walls,
`ReplicatedStorage.PerfLogic` budget 2,950 and `terrain_v78/textures/asset_ids.json` (17 uploaded
textures). Every anchor was resolved read-only against that place.

Locked rules kept: **standard R15 rigs only** (R15 = 5.4572 studs, 15 parts, feet at y = 0), **real
manhwa titles as plain text only**, **free packs only**, **no PvP**, **version labels in 0.0.0 form**
(this pass: `0.82.0`; the marker attribute and folder are `ZoneDressV80`; `GameConfig.Version` is the
publisher's edit).

## 1. Reference sheet first

One sheet, generated before the props were built and kept beside the character sheets:

- `refsheets/zonedress_v80_reference.png` (2,400 px wide) — built by
  `devtools/zonedressv80/compose_zonedress.py` from `devtools/zonedressv80/zonedress_v80.json`.

Its seven blocks are the contract the builder and tests check:

1. **Six zone themes** — one manhwa world per zone, one accent colour each, prop language, 6 new part names.
2. **Plot palette** — the five existing plot accents (`CYAN #00d4ff`, `BLUE #1e90ff`, `MINT #8cffd2`,
   `GOLD #ffbe3c`, `PURPLE #a855f7`), one per zone; **GOLD is the bookend** for p1 (entry market) and
   p6 (finale), so all five plot colours are used.
3. **Silhouette rules** — every new prop is drawn to scale next to a standard R15 figure.
4. **Prop language** — all 36 new parts: size W×H×D, height / R15 ratio, class, colour, tiled texture, shape.
5. **Do, don't and publisher checklist.**
6. **Texture set** — 13 of the 17 `terrain_v78` textures, 0 new uploads.

| Zone | Title | Manhwa (plain text) | Accent | Second | Zone hue | Theme |
| --- | --- | --- | --- | --- | --- | --- |
| p1 | Newsstand Alley | The Sound of Your Heart | GOLD `#ffbe3c` | `#FFD24A` | `#FF8A2B` | Warm paper-and-ink street market at dusk: newsstand kiosk, newsprint bales, post box, reading bench, headline board. |
| p2 | Bookstore Row | Lookism | CYAN `#00d4ff` | `#F2F7FF` | `#00D4FF` | Blue-hour book row: tall shelf, rolling book cart, stacked books, reading desk, return bin, rolling ladder. |
| p3 | Print House | Wind Breaker | MINT `#8cffd2` | `#FF6A3D` | `#C8F53A` | Fresh print works: press frame, upright paper roll, drying rack with sheets, ink barrel, type crate, paper stack. |
| p4 | Webtoon Studio | Noblesse | PURPLE `#a855f7` | `#E8C15A` | `#5B33D6` | Violet gallery studio: easel canvas, light box, ink shelf, panel stand, brush pot, palette table. |
| p5 | Archive Tower | Tower of God | BLUE `#1e90ff` | `#FFC94A` | `#14C7B0` | Deep-blue archive tower: archive shelf, scroll rack, index cabinet, orb plinth, tome stack, stone column. |
| p6 | Finale Spire | Solo Leveling | GOLD `#ffbe3c` | `#8B4DFF` | `#F0384B` | Obsidian spire finale: monolith, rune obelisk, gold sigil pillar, crown plinth, chain post, gold spire crystal. |

**Coherence rules (one set, six worlds):** the six zones share the same 12-prop recipe (6 new kerb
parts + 2 curb lanterns + 2 lane glyph plates + 2 wall banners), the same kerb bands and road level,
the same low-poly kit (Block and Cylinder Parts, SmoothPlastic bodies, Neon only for glow), the same
tiled-texture pool and the same R15 scale classes. They differ by accent, second colour, zone hue,
material palette, prop language and silhouette mix.

**Silhouette rules:**

- Scale unit: standard R15 rig, 15 parts, 5.4572 studs, feet at y = 0. Height classes: low ≤ 1.6 ·
  waist ≤ 2.6 · chest ≤ 3.4 · shoulder ≤ 4.6 · full 5.0–5.6 · hero 5.6–6.82 (1.25 × R15).
- Each zone has at least one low prop (≤ 1.6 studs) and one tall prop (≥ 4.0 studs); the tallest prop
  is at least 4.4 studs (0.8 × R15). Nothing exceeds 1.25 × R15 (6.82 studs).
- New parts stand on the road top (y = 16.25, so `pos.y = 16.25 + stand / 2`) in the two kerb bands:
  left x -200.4..-197.55, right x -169.45..-166.6 (kerb lines x = -199.2 and -167.8). They never touch
  the centre path (x -186.5..-180.5), the pack pedestal (gate-12) or the buried card (gate-21), and
  never overlap each other.
- Low poly: one Part per prop (Block, or Cylinder for rolls, barrels, columns and crystals, laid on
  their side), maximum one `Texture` child per part, placed on the lane-facing side or on Top.
- Decorative only: all 36 new parts are Anchored with CanCollide, CanTouch, CanQuery and CastShadow
  off. No new PointLights, GUIs, scripts or collidable parts.

## 2. Budget against the 3,000 cap

The brief's arithmetic does not close as written: live is 2,943 parts on `measure_v67` (2,944 on the
`perfv44` pin), so "about 20 new parts per zone" (120 parts) would reach 3,063 and pass the 3,000 cap
by 63. Draw-call proxies are tighter still: 2,932 live (2,933 on the `perfv44` pin). The pass keeps the
3,000 cap with **12 props per zone** built from three layers:

| Layer | Count | Parts | Draw-call proxies (perfv67 formula) |
| --- | ---: | ---: | ---: |
| New Part props (6 per zone) | 36 | +36 | +36 (visible) |
| Reskinned dormant ZoneAtmos hosts (4 per zone: 2 lanterns + 2 lane glyph plates) | 24 | +0 | +24 (were Transparency 1, now visible) |
| Wall banners, `Texture` children on existing ZoneDeco run walls (2 per zone) | 12 | +0 | +0 (no part, no Gui, no ImageLabel) |
| **Total props placed** | **72** | **+36** | **+60** |

| Measure | 0.81.0 before | 0.82.0 after | Cap | Margin |
| --- | ---: | ---: | ---: | ---: |
| Workspace parts | 2,050 | 2,086 | — | — |
| `measure_v67` parts total (Workspace 2,086 + runtime 893) | 2,943 | 2,979 | 3,000 | 21 |
| `perfv44` rendered parts (adds the Terrain object) | 2,944 | 2,980 | 3,000 | 20 |
| `measure_v67` draw-call proxies | 2,932 | 2,992 | 3,000 | 8 |
| `perfv44` draw calls | 2,933 | 2,993 | 3,000 | 7 |

Proxy formula (unchanged from `docs/PERF_V67.md`): visible Workspace parts 1,931 → 1,991, runtime 893,
SurfaceGui 63, BillboardGui 24, ImageLabels 12, fixed proxies 9 = 2,992. The `Texture` children are not
parts and not GUI image labels, so the 12 banners cost 0 proxies in that formula.

`apply_zonedressv80.luau` also raises the placed `ReplicatedStorage.PerfLogic` budget from
`parts = 2950, drawCalls = 2950` to `3000` with an exact-string edit (it refuses any other source and
is idempotent). The source copy `devtools/perfv44/PerfLogic.luau` and its test pins are publisher edits
(see section 6).

Why the other layers are safe:

- **ZoneAtmos reskins** reuse the 24 hosts that `atmosv78` left at `Transparency = 1` (two edge lights
  and two ground glows per zone, dormant in 0.81.0). Only Size, Shape, Color, Material, Transparency
  and (for glyphs) one Top `Texture` child change. Name, parent, CFrame, `AtmosGlow`/zone attributes and
  the existing `PointLight` stay, so `AtmosClient` keeps working and no light is added. Every changed
  host stores its old values in `ZDV80Old_Size`, `ZDV80Old_Colour`, `ZDV80Old_Material`,
  `ZDV80Old_Shape`, `ZDV80Old_Transparency` plus `ZDV80Touched = true`, `ZDV80Kind = "reskin"`,
  `ZDV80Role = "lantern" | "glyph"`.
- **Wall banners** add one `Texture` (`ZoneDressBanner`, zone weave `path_pN`) on 12 existing
  `ZoneDeco_pN.RunWall_*` parts. ZoneDeco counts, `ZoneDetailCatalog`, `SectionsV78`, Terrain and
  `ZoneDetail` are untouched; walls get the attribute `ZDV80Banner = <texture key>`.

## 3. The six zone kits (12 props each)

Layout: new parts sit on the kerbs at x = -199.2 (left) and x = -167.8 (right), at z offsets from the
zone gate: left -54, -116, -166; right -58, -120, -168. The whole kit lives under
`Workspace.MapAdditions.ZoneDressV80.Zone_p1..p6` (folder `ZoneDressV80`, attribute
`Workspace.MapAdditions.ZoneDressV80` = `"0.82.0"`).

### p1 — Newsstand Alley · The Sound of Your Heart · GOLD `#ffbe3c`

Warm paper-and-ink street market at dusk: newsstand kiosk, newsprint bales, post box, reading bench, headline board.

- **Prop language:** paper white + navy body + GOLD trims; woven comic-strip panels; boxy low silhouettes.
- **Second colour:** `#FFD24A` · **Zone hue:** `#FF8A2B` · **Mood:** warm dusk market, amber fog · **laneZ** 277 · **gateZ** 366

| # | Prop | Kind | Exact path | Size W×H×D (studs) | Pos (x, y, z) | H/R15 · class | Look |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 1 | `Kiosk_Newsstand` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p1.Kiosk_Newsstand` | 2.2 × 5.4 × 2.8 | -199.2, 18.95, 250 | 5.40 · 0.99 · full | Block `#16294D` SmoothPlastic, `hub_safe_band` on Right 0.5×1.35 /tile |
| 2 | `PaperBales` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p1.PaperBales` | 2 × 1.5 × 2.2 | -167.8, 17, 308 | 1.50 · 0.28 · low | Block `#EFE3C8` SmoothPlastic, `plot_pad` on Left 1.0×0.75 /tile tint `#F7E8C8` |
| 3 | `PostBox` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p1.PostBox` | 1.3 × 2.4 × 1.3 | -199.2, 17.45, 312 | 2.40 · 0.44 · waist | Block `#FFBE3C` SmoothPlastic, `hub_safe_band` on Right 0.65×0.6 /tile |
| 4 | `ReadingBench` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p1.ReadingBench` | 2 × 1.2 × 2.6 | -167.8, 16.85, 246 | 1.20 · 0.22 · low | Block `#1E355E` SmoothPlastic, `hub_avenue` on Top 1.0×1.3 /tile |
| 5 | `HeadlineBoard` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p1.HeadlineBoard` | 1.8 × 2.6 × 0.7 | -199.2, 17.55, 200 | 2.60 · 0.48 · waist | Block `#F4F8FF` SmoothPlastic, `plot_pad` on Right 0.9×1.3 /tile tint `#FFF6DC` |
| 6 | `ComicCrate` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p1.ComicCrate` | 1.6 × 1.4 × 2 | -167.8, 16.95, 198 | 1.40 · 0.26 · low | Block `#2A3B5E` SmoothPlastic, `slab_apron` on Left 0.8×0.7 /tile tint `#B8862F` |
| 7 | `Lantern_L` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p1.Atmos_p1_EdgeL` | 1.3 × 2 × 1.3 | kept host CFrame | — | Block `#ffbe3c` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 8 | `Lantern_R` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p1.Atmos_p1_EdgeR` | 1.3 × 2 × 1.3 | kept host CFrame | — | Block `#ffbe3c` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 9 | `Glyph_A` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p1.Atmos_p1_GroundA` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#ffbe3c` Neon t 0.18, `path_p1` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 10 | `Glyph_B` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p1.Atmos_p1_GroundB` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#ffbe3c` Neon t 0.18, `path_p1` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 11 | `Banner_W1` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p1.RunWall_1` (child `Texture` `ZoneDressBanner`) | wall 52×16 | wall at x -204.6, z 294 | — | face Right, `path_p1` tiled 13×8 /tile |
| 12 | `Banner_W3` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p1.RunWall_3` (child `Texture` `ZoneDressBanner`) | wall 52×16 | wall at x -162.4, z 288 | — | face Left, `path_p1` tiled 13×8 /tile |

### p2 — Bookstore Row · Lookism · CYAN `#00d4ff`

Blue-hour book row: tall shelf, rolling book cart, stacked books, reading desk, return bin, rolling ladder.

- **Prop language:** navy + cyan spine bands; white paper blocks; straight tall spines.
- **Second colour:** `#F2F7FF` · **Zone hue:** `#00D4FF` · **Mood:** blue hour book row, cyan fog · **laneZ** 77 · **gateZ** 166

| # | Prop | Kind | Exact path | Size W×H×D (studs) | Pos (x, y, z) | H/R15 · class | Look |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 1 | `Shelf_Bookstore` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p2.Shelf_Bookstore` | 2.2 × 5.4 × 2.8 | -199.2, 18.95, 50 | 5.40 · 0.99 · full | Block `#122A4E` SmoothPlastic, `hub_safe_band` on Right 0.55×1.35 /tile |
| 2 | `BookCart` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p2.BookCart` | 1.8 × 2.2 × 2.4 | -167.8, 17.35, 108 | 2.20 · 0.40 · waist | Block `#24406E` SmoothPlastic, `path_p2` on Left 0.9×1.1 /tile |
| 3 | `BookStack` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p2.BookStack` | 1.6 × 1.5 × 1.8 | -199.2, 17, 112 | 1.50 · 0.28 · low | Block `#F4F8FF` SmoothPlastic, `hub_safe_band` on Right 0.8×0.9 /tile |
| 4 | `ReadingDesk` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p2.ReadingDesk` | 2 × 2.4 × 2.6 | -167.8, 17.45, 46 | 2.40 · 0.44 · waist | Block `#1A3159` SmoothPlastic, `hub_avenue` on Top 1.0×1.3 /tile |
| 5 | `ReturnBin` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p2.ReturnBin` | 1.6 × 2.2 × 1.6 | -199.2, 17.35, 0 | 2.20 · 0.40 · waist | Block `#0E2242` SmoothPlastic, `drain_grate` on Right 1.6×1.1 /tile |
| 6 | `BookLadder` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p2.BookLadder` | 1.2 × 4.6 × 0.9 | -167.8, 18.55, -2 | 4.60 · 0.84 · shoulder | Block `#2D4C7C` SmoothPlastic, `hub_safe_band` on Left 0.6×1.15 /tile |
| 7 | `Lantern_L` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p2.Atmos_p2_EdgeL` | 1.3 × 2 × 1.3 | kept host CFrame | — | Ball `#00d4ff` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 8 | `Lantern_R` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p2.Atmos_p2_EdgeR` | 1.3 × 2 × 1.3 | kept host CFrame | — | Ball `#00d4ff` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 9 | `Glyph_A` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p2.Atmos_p2_GroundA` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#00d4ff` Neon t 0.18, `path_p2` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 10 | `Glyph_B` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p2.Atmos_p2_GroundB` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#00d4ff` Neon t 0.18, `path_p2` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 11 | `Banner_W2` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p2.RunWall_2` (child `Texture` `ZoneDressBanner`) | wall 32×16 | wall at x -204.6, z 72 | — | face Right, `path_p2` tiled 8×8 /tile |
| 12 | `Banner_W4` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p2.RunWall_4` (child `Texture` `ZoneDressBanner`) | wall 32×16 | wall at x -162.4, z 72 | — | face Left, `path_p2` tiled 8×8 /tile |

### p3 — Print House · Wind Breaker · MINT `#8cffd2`

Fresh print works: press frame, upright paper roll, drying rack with sheets, ink barrel, type crate, paper stack.

- **Prop language:** deep teal machines + mint trims + paper white; round cylinders for rolls and barrels.
- **Second colour:** `#FF6A3D` · **Zone hue:** `#C8F53A` · **Mood:** fresh morning print floor, lime mist · **laneZ** -123 · **gateZ** -34

| # | Prop | Kind | Exact path | Size W×H×D (studs) | Pos (x, y, z) | H/R15 · class | Look |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 1 | `PrintPress` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p3.PrintPress` | 2.4 × 4.4 × 3 | -199.2, 18.45, -150 | 4.40 · 0.81 · shoulder | Block `#143B39` SmoothPlastic, `drain_grate` on Right 2.0×1.6 /tile |
| 2 | `PaperRoll` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p3.PaperRoll` | 3.2 × 1.6 × 1.6 | -167.8, 17.85, -92 | 3.20 · 0.59 · chest | Cylinder `#F2EAD6` SmoothPlastic, flat colour |
| 3 | `DryingRack` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p3.DryingRack` | 2.2 × 4.2 × 0.8 | -199.2, 18.35, -88 | 4.20 · 0.77 · shoulder | Block `#1E4A46` SmoothPlastic, `plot_pad` on Right 1.1×1.4 /tile tint `#FBF4E6` |
| 4 | `InkBarrel` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p3.InkBarrel` | 2 × 1.5 × 1.5 | -167.8, 17.25, -154 | 2.00 · 0.37 · waist | Cylinder `#1C5B52` SmoothPlastic, flat colour |
| 5 | `PaperStack` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p3.PaperStack` | 2 × 1.2 × 2.4 | -199.2, 16.85, -200 | 1.20 · 0.22 · low | Block `#F2EAD6` SmoothPlastic, `plot_pad` on Right 1.0×0.6 /tile tint `#FFF6E4` |
| 6 | `TypeCrate` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p3.TypeCrate` | 1.6 × 1.4 × 2 | -167.8, 16.95, -202 | 1.40 · 0.26 · low | Block `#2C5B55` SmoothPlastic, `slab_apron` on Left 0.8×0.7 /tile tint `#6FD9C0` |
| 7 | `Lantern_L` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p3.Atmos_p3_EdgeL` | 1.3 × 2 × 1.3 | kept host CFrame | — | Block `#8cffd2` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 8 | `Lantern_R` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p3.Atmos_p3_EdgeR` | 1.3 × 2 × 1.3 | kept host CFrame | — | Block `#8cffd2` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 9 | `Glyph_A` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p3.Atmos_p3_GroundA` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#8cffd2` Neon t 0.18, `path_p3` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 10 | `Glyph_B` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p3.Atmos_p3_GroundB` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#8cffd2` Neon t 0.18, `path_p3` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 11 | `Banner_W1` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p3.RunWall_1` (child `Texture` `ZoneDressBanner`) | wall 27.9×16 | wall at x -214, z -93 | — | face Right, `path_p3` tiled 6.97×8 /tile |
| 12 | `Banner_W3` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p3.RunWall_3` (child `Texture` `ZoneDressBanner`) | wall 27.9×16 | wall at x -153, z -93 | — | face Left, `path_p3` tiled 6.97×8 /tile |

### p4 — Webtoon Studio · Noblesse · PURPLE `#a855f7`

Violet gallery studio: easel canvas, light box, ink shelf, panel stand, brush pot, palette table.

- **Prop language:** deep violet wood + gold trim + paper white; flat framed panels and one small bright pot.
- **Second colour:** `#E8C15A` · **Zone hue:** `#5B33D6` · **Mood:** night gallery, violet fog · **laneZ** -323 · **gateZ** -234

| # | Prop | Kind | Exact path | Size W×H×D (studs) | Pos (x, y, z) | H/R15 · class | Look |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 1 | `Easel_Canvas` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p4.Easel_Canvas` | 2 × 5 × 1.4 | -199.2, 18.75, -350 | 5.00 · 0.92 · shoulder | Block `#4B2AA8` SmoothPlastic, `plot_pad` on Right 1.0×1.25 /tile tint `#F5EEFF` |
| 2 | `LightBox` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p4.LightBox` | 1.6 × 3.4 × 2.2 | -167.8, 17.95, -292 | 3.40 · 0.62 · chest | Block `#2A1B5E` SmoothPlastic, `path_p4` on Left 0.8×1.13 /tile |
| 3 | `InkShelf` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p4.InkShelf` | 2.2 × 3 × 2.2 | -199.2, 17.75, -288 | 3.00 · 0.55 · chest | Block `#241650` SmoothPlastic, `hub_safe_band` on Right 0.6×0.75 /tile |
| 4 | `PanelStand` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p4.PanelStand` | 1.6 × 4 × 0.8 | -167.8, 18.25, -354 | 4.00 · 0.73 · shoulder | Block `#3A2280` SmoothPlastic, `hub_safe_band` on Left 0.55×1.0 /tile |
| 5 | `BrushPot` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p4.BrushPot` | 1.6 × 1 × 1 | -199.2, 17.05, -400 | 1.60 · 0.29 · low | Cylinder `#A855F7` SmoothPlastic, flat colour |
| 6 | `PaletteTable` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p4.PaletteTable` | 2 × 1.1 × 2.6 | -167.8, 16.8, -402 | 1.10 · 0.20 · low | Block `#2A1B5E` SmoothPlastic, `hub_avenue` on Top 1.0×1.3 /tile |
| 7 | `Lantern_L` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p4.Atmos_p4_EdgeL` | 1.3 × 2 × 1.3 | kept host CFrame | — | Ball `#a855f7` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 8 | `Lantern_R` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p4.Atmos_p4_EdgeR` | 1.3 × 2 × 1.3 | kept host CFrame | — | Ball `#a855f7` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 9 | `Glyph_A` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p4.Atmos_p4_GroundA` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#a855f7` Neon t 0.18, `path_p4` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 10 | `Glyph_B` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p4.Atmos_p4_GroundB` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#a855f7` Neon t 0.18, `path_p4` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 11 | `Banner_W2` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p4.RunWall_2` (child `Texture` `ZoneDressBanner`) | wall 24×16 | wall at x -204.6, z -322 | — | face Right, `path_p4` tiled 6×8 /tile |
| 12 | `Banner_W4` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p4.RunWall_4` (child `Texture` `ZoneDressBanner`) | wall 26×15 | wall at x -162.4, z -301 | — | face Left, `path_p4` tiled 6.5×7.5 /tile |

### p5 — Archive Tower · Tower of God · BLUE `#1e90ff`

Deep-blue archive tower: archive shelf, scroll rack, index cabinet, orb plinth, tome stack, stone column.

- **Prop language:** midnight blue + BLUE trims + grey-blue stone; banded rows and one round stone column.
- **Second colour:** `#FFC94A` · **Zone hue:** `#14C7B0` · **Mood:** cool archive dusk, teal-blue fog · **laneZ** -523 · **gateZ** -434

| # | Prop | Kind | Exact path | Size W×H×D (studs) | Pos (x, y, z) | H/R15 · class | Look |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 1 | `Shelf_Archive` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p5.Shelf_Archive` | 2.2 × 5.6 × 2.8 | -199.2, 19.05, -550 | 5.60 · 1.03 · hero | Block `#0F2C55` SmoothPlastic, `hub_safe_band` on Right 0.55×1.4 /tile |
| 2 | `ScrollRack` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p5.ScrollRack` | 1.8 × 3.2 × 2.4 | -167.8, 17.85, -492 | 3.20 · 0.59 · chest | Block `#16407A` SmoothPlastic, `path_p5` on Left 0.9×1.2 /tile |
| 3 | `IndexCabinet` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p5.IndexCabinet` | 2 × 2.6 × 2 | -199.2, 17.55, -488 | 2.60 · 0.48 · waist | Block `#0C2347` SmoothPlastic, `drain_grate` on Right 1.8×1.2 /tile |
| 4 | `OrbPlinth` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p5.OrbPlinth` | 1.6 × 3.4 × 1.6 | -167.8, 17.95, -554 | 3.40 · 0.62 · chest | Block `#5F86C9` SmoothPlastic, `curb_stone` on Left 0.8×1.7 /tile |
| 5 | `TomeStack` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p5.TomeStack` | 2 × 1.4 × 2.2 | -199.2, 16.95, -600 | 1.40 · 0.26 · low | Block `#16407A` SmoothPlastic, `hub_safe_band` on Right 0.8×0.7 /tile |
| 6 | `StoneColumn` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p5.StoneColumn` | 4.2 × 1.4 × 1.4 | -167.8, 18.35, -602 | 4.20 · 0.77 · shoulder | Cylinder `#4E76B8` SmoothPlastic, flat colour |
| 7 | `Lantern_L` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p5.Atmos_p5_EdgeL` | 1.3 × 2 × 1.3 | kept host CFrame | — | Ball `#1e90ff` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 8 | `Lantern_R` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p5.Atmos_p5_EdgeR` | 1.3 × 2 × 1.3 | kept host CFrame | — | Ball `#1e90ff` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 9 | `Glyph_A` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p5.Atmos_p5_GroundA` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#1e90ff` Neon t 0.18, `path_p5` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 10 | `Glyph_B` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p5.Atmos_p5_GroundB` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#1e90ff` Neon t 0.18, `path_p5` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 11 | `Banner_W2` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p5.RunWall_2` (child `Texture` `ZoneDressBanner`) | wall 22×16 | wall at x -204.6, z -523 | — | face Right, `path_p5` tiled 5.5×8 /tile |
| 12 | `Banner_W4` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p5.RunWall_4` (child `Texture` `ZoneDressBanner`) | wall 22×16 | wall at x -162.4, z -523 | — | face Left, `path_p5` tiled 5.5×8 /tile |

### p6 — Finale Spire · Solo Leveling · GOLD `#ffbe3c`

Obsidian spire finale: monolith, rune obelisk, gold sigil pillar, crown plinth, chain post, gold spire crystal.

- **Prop language:** obsidian + violet dark bodies + GOLD rune glows; the tallest hero prop (1.25 x R15).
- **Second colour:** `#8B4DFF` · **Zone hue:** `#F0384B` · **Mood:** crimson-violet finale, obsidian fog · **laneZ** -723 · **gateZ** -634

| # | Prop | Kind | Exact path | Size W×H×D (studs) | Pos (x, y, z) | H/R15 · class | Look |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 1 | `Monolith` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p6.Monolith` | 2.2 × 6.8 × 1.8 | -199.2, 19.65, -750 | 6.80 · 1.25 · hero | Block `#1A1030` SmoothPlastic, `path_p6` on Right 1.1×2.27 /tile |
| 2 | `RuneObelisk` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p6.RuneObelisk` | 1.4 × 4.6 × 1.4 | -167.8, 18.55, -692 | 4.60 · 0.84 · shoulder | Block `#2A1748` SmoothPlastic, `curb_stone` on Left 0.7×1.3 /tile |
| 3 | `SigilPillar` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p6.SigilPillar` | 3.4 × 1.2 × 1.2 | -199.2, 17.95, -688 | 3.40 · 0.62 · chest | Cylinder `#FFBE3C` Neon, flat colour |
| 4 | `CrownPlinth` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p6.CrownPlinth` | 2 × 2.4 × 2 | -167.8, 17.45, -754 | 2.40 · 0.44 · waist | Block `#24123E` SmoothPlastic, `slab_apron` on Left 0.9×0.9 /tile tint `#6A3FC0` |
| 5 | `ChainPost` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p6.ChainPost` | 0.9 × 1.6 × 0.9 | -199.2, 17.05, -800 | 1.60 · 0.29 · low | Block `#4B2E7A` SmoothPlastic, `manhole_cover` on Right 0.5×0.5 /tile |
| 6 | `SpireCrystal` | new Part | `Workspace.MapAdditions.ZoneDressV80.Zone_p6.SpireCrystal` | 1 × 3.2 × 1 | -167.8, 17.85, -802 | 3.20 · 0.59 · chest | Block `#FFBE3C` Neon, flat colour |
| 7 | `Lantern_L` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p6.Atmos_p6_EdgeL` | 1.3 × 2 × 1.3 | kept host CFrame | — | Block `#ffbe3c` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 8 | `Lantern_R` | reskin (curb lantern) | `Workspace.MapAdditions.ZoneAtmos.p6.Atmos_p6_EdgeR` | 1.3 × 2 × 1.3 | kept host CFrame | — | Block `#ffbe3c` Neon t 0.08, no texture; keeps PointLight, old values in `ZDV80Old_*` |
| 9 | `Glyph_A` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p6.Atmos_p6_GroundA` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#ffbe3c` Neon t 0.18, `path_p6` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 10 | `Glyph_B` | reskin (lane glyph plate) | `Workspace.MapAdditions.ZoneAtmos.p6.Atmos_p6_GroundB` | 2.2 × 0.12 × 4.4 | kept host CFrame | — | Block `#ffbe3c` Neon t 0.18, `path_p6` Top 1.1×2.2 /tile; keeps PointLight, old values in `ZDV80Old_*` |
| 11 | `Banner_W2` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p6.RunWall_2` (child `Texture` `ZoneDressBanner`) | wall 38×18 | wall at x -206.4, z -739 | — | face Right, `path_p6` tiled 9.5×9 /tile |
| 12 | `Banner_W4` | wall banner | `Workspace.MapAdditions.Zones.ZoneDeco_p6.RunWall_4` (child `Texture` `ZoneDressBanner`) | wall 38×18 | wall at x -160.6, z -739 | — | face Left, `path_p6` tiled 9.5×9 /tile |


Texture tiling notes: `Texture.StudsPerTileU/V` is chosen so the weave / band shows 1–2 repeats across
each face (see `zonedress_v80.json`). Tinted keys are `plot_pad`, `slab_apron`, `hub_avenue` and
`hub_safe_band` (tint in `Texture.Color3`); untinted keys stay `#FFFFFF`. Asset ids come only from
`terrain_v78/textures/asset_ids.json`; nothing is uploaded.

## 4. Builder and apply script

| File | What it is |
| --- | --- |
| `devtools/zonedressv80/build_zonedress.py` | Design table and single source of truth. Validates every rule above and writes `zonedress_v80.json`. Run: `python3 devtools/zonedressv80/build_zonedress.py` |
| `devtools/zonedressv80/zonedress_v80.json` | Built spec: 6 zones, 72 props (36 parts, 24 reskins, 12 banners), 13 textures, budget, constraints. |
| `devtools/zonedressv80/apply_zonedressv80.luau` | Idempotent, fail-closed apply (Lune, `--!strict`, no network, no keys). |
| `devtools/zonedressv80/export_render_dump.luau` | Read-only export of the applied test place to `render_dump.json` for the renderer. |
| `devtools/zonedressv80/render_zonedress.py` | Blender 4.5 Cycles prototype renderer (phone 390×844 + overview 760×420 before/after, R15 dummy in every shot). |
| `devtools/zonedressv80/compose_zonedress.py` | Pillow boards: `p1..p6.png`, `overview_before_after.png`, `contact_sheet.png`, `render_metrics.json`, reference sheet. |
| `devtools/tests/zonedressv80_tests.luau` | 14 Lune tests (pending and applied states); registered in `devtools/verify.mjs` `TEST_FILES`. |

Apply script behaviour:

- Reads `zonedress_v80.json`; defaults `--place Place1.rbxl`, `--data devtools/zonedressv80/zonedress_v80.json`.
- **Dry run (no `--apply`)**: checks every anchor (24 reskin hosts with their PointLights, 12 banner
  walls, 36 free prop paths, PerfLogic budget source, 0.81.0 baseline 2,050 Workspace parts) and writes nothing.
- **First run with `--apply`**: creates `MapAdditions.ZoneDressV80.Zone_p1..p6` (36 Parts with exact
  paths and optional `ZoneDressTex` child), reskins the 24 hosts, adds the 12 banner `Texture`
  children, bumps the PerfLogic budget 2950 → 3000, sets `Workspace.MapAdditions:SetAttribute("ZoneDressV80", "0.82.0")`.
- **Second run**: finds the marker and prints `already applied ... No changes written` (exit 0).
- **Fails closed** (exit 1, nothing written) on a missing/renamed anchor, an occupied prop path, a
  duplicate anchor, a baseline other than 2,050 Workspace parts, or unexpected PerfLogic source.

```bash
# from the repo root
lune run devtools/zonedressv80/apply_zonedressv80.luau                                  # dry run
lune run devtools/zonedressv80/apply_zonedressv80.luau --apply --place /tmp/Place_v80_test.rbxl   # safe test copy
lune run devtools/zonedressv80/apply_zonedressv80.luau --apply                          # THE APPLY COMMAND (Place1.rbxl)
```

## 5. Tests and the gate

`devtools/tests/zonedressv80_tests.luau` has **14 tests** and passes in both place states:

```bash
cd devtools
lune run tests/zonedressv80_tests.luau                      # pending 0.81.0 repo Place1.rbxl
lune run tests/zonedressv80_tests.luau /tmp/Place_v80_test.rbxl   # applied copy (0.82.0)
```

- Pending state (repo `Place1.rbxl` is 0.81.0, marker absent): spec, reference rules, 72 prop paths,
  R15 sizing, footprint clearances (path, pedestal, buried card, no overlaps), texture ids/tints,
  reskin and banner rules, budget math, locked rules, all 24 reskin anchors + 12 banner walls in the
  place, apply-script guards, and pending counts (2,050 / 2,943 / 2,932).
- Applied state (marker `ZoneDressV80 = "0.82.0"`): the same plus all 36 Parts (class, flags, size,
  position, colour, material, shape, texture id/face/tiling/tint), 24 reskins (attributes, old values,
  look, PointLight kept), 12 banners (attributes, child texture), PerfLogic budget 3000, and counts
  2,086 / 2,979 / 2,992 with both margins against the 3,000 cap.

The full gate (`cd devtools && ./verify.sh`) still passes on the untouched 0.81.0 place: the test is
registered in `TEST_FILES`, and every existing pin (`terrain_v78_tests`, `perfv44_tests`, perf budget,
inspect, types/lint on `extracted/`) is untouched by this pass.

## 6. Publisher handoff (after merge)

The publisher chat applies, re-extracts, moves the pins, runs the gate and publishes. Order:

1. **Apply to the place**: `lune run devtools/zonedressv80/apply_zonedressv80.luau --apply`
   (dry run first if you like; a second run is a no-op).
2. **Re-extract** the place scripts: `cd devtools && lune run extract_scripts.luau` (the placed
   `PerfLogic` source changed 2950 → 3000).
3. **Move the pins** (not changed by this design pass, because `Place1.rbxl` is not edited here):
   - `devtools/tests/terrain_v78_tests.luau`: `WORKSPACE_AFTER = 2050` → `2086` (line 90); header
     comment line 18 "part budget: Workspace 2050 ... total 2943 / 3000" → "Workspace 2086 after V80
     ZoneDress (+36) ... total 2979 / 3000"; formula line 549
     `eq(2026 - 140 + 120 + 74 - 58 + 28, WORKSPACE_AFTER, "2026 - 140 + 120 terrain, +74 -58 sections, +28 ZoneAtmos")`
     → `eq(2026 - 140 + 120 + 74 - 58 + 28 + 36, WORKSPACE_AFTER, "2026 - 140 + 120 terrain, +74 -58 sections, +28 ZoneAtmos, +36 ZoneDressV80")`.
   - `devtools/tests/perfv44_tests.luau`: `measured.parts` 2944 → 2980 ("saved 2,086 + runtime 893"),
     `measured.drawCalls` 2933 → 2993, `PerfLogic.Budget.parts` 2950 → 3000,
     `PerfLogic.Budget.drawCalls` 2950 → 3000.
   - `devtools/perfv44/PerfLogic.luau`: `parts = 2950` → `3000`, `drawCalls = 2950` → `3000`
     (matches the placed module after apply).
4. **Bump the version** where the publisher does it: `ReplicatedStorage.GameConfig.Version = "0.82.0"`
   (or the publish script's own bump), then run `cd devtools && ./verify.sh` (must end
   `OVERALL: PASS`) and publish 0.82.0 as the next Roblox version (v77 if v76 → v77 continues).
5. **Do not re-run `devtools/atmosv78/apply_atmosv78.luau`** (or any older `sync` of ZoneAtmos) after
   this pass: it rebuilds the ZoneAtmos hosts and would lose the 24 glow reskins. To change the
   ZoneAtmos look, edit `apply_zonedressv80.luau` / the spec instead.
6. `pubState`/rollback: old host values are in `ZDV80Old_*`; the new folder is
   `Workspace.MapAdditions.ZoneDressV80` and the marker attribute is `ZoneDressV80` on
   `Workspace.MapAdditions`. Remove the folder, the 12 `ZoneDressBanner` children, the `ZDV80*`
   attributes, and set the 24 hosts back from their `ZDV80Old_*` attributes to roll back. Publish
   from a fresh clone if needed (this pass never rewrites history).

## 7. Renders (prototypes, not Studio screenshots)

`promo/zonedress_v80/`:

| File | Size | What it shows |
| --- | --- | --- |
| `p1.png` .. `p6.png` | 390 × 844 each | Phone boards, one per zone, AFTER 0.82.0, with the zone label, accent chip, R15 dummy in the lane |
| `overview_before_after.png` | 2,378 × 686 | Two rows (BEFORE 0.81.0 / AFTER 0.82.0) × 6 zones, 380 × 210 cells, same camera and same R15 dummy |
| `contact_sheet.png` | 1,250 × 1,904 | All six phone boards on one page |
| `render_metrics.json` | — | Cameras, dummy poses, file sizes/sha256, zone summary, budget |
| `README.md` | — | Rebuild steps and table of files |

`refsheets/zonedress_v80_reference.png` is the one reference sheet (section 1 above).

Renderer: Blender 4.5.18 LTS, Cycles CPU, 16 samples, factory startup, built from
`render_dump.json` (a read-only dump of the raw 0.81.0 place, used for BEFORE) plus the V80 spec (AFTER),
the 13 terrain textures and the `atmosv78` zone profiles. Cameras:
phone at `(-187.5, 20.8, gateZ - 18)` looking at `(-180.0, 6.5, gateZ - 114)`, FOV 82; overview at
`(-183.5, 31.0, gateZ - 14)` looking at `(-183.5, 15.5, gateZ - 88)`, FOV 60. The R15 dummy is a
15-block stand-in 5.4572 studs tall (standard R15 proportions, yaw 165° phone / 195° overview) at
`(-186.0, gateZ - 42)` phone and `(-189.8, gateZ - 40)` overview.

```bash
(cd devtools && lune run zonedressv80/export_render_dump.luau ../Place1.rbxl zonedressv80/render_dump.json)
../repo/blender/blender --background --factory-startup --python devtools/zonedressv80/render_zonedress.py -- --samples 16
python3 devtools/zonedressv80/compose_zonedress.py
```

## 8. Not verified / open

- **Version label:** this pass uses `0.82.0`. `main` also carries the separate 0.82.0 Model Scale Pass
  (models and design only, `docs/SCALE_V80.md`); the publisher picks the final version label at
  publish time. The marker `ZoneDressV80`, folder `ZoneDressV80` and test pins in this pass use `0.82.0`.
- **Not tested in Studio.** No Studio, no live place, no `publish.mjs`. All checks are Lune tests on
  the saved `.rbxl` (pending and applied copies), the headless gate, and Blender/Pillow prototypes.
- Not checked in Roblox: how the Neon lanterns and glyph plates bloom under the real Atmosphere, how
  the banners read at player distance, and actual draw-call counts on device. The proxy numbers follow
  the `perfv67` formula; `perfv44_tests` pins move on the publisher side.
- The pass leaves 8 proxies of headroom (21 parts); a future pass should claim them deliberately.
- `atmosv78` is not re-run after apply (see section 6).

## 9. Locked-rules checklist

- Standard R15 rigs only: yes — scale unit is R15 5.4572 studs; no new rigs, no custom rigs.
- Real manhwa titles as plain text: yes — six titles appear in the spec, sheet, renders and docs only;
  no logos, covers, official art or character likeness.
- Free packs only: yes — no paid pack text or art.
- No PvP: yes — no combat props, arenas or PvP text.
- Version labels 0.0.0: yes — `0.82.0`; pre-launch, below 1.0.0.
- No uploads: yes — 13 existing textures from `terrain_v78/textures/asset_ids.json`, 0 new asset ids.
- No edit to `Place1.rbxl`, no `publish.mjs`, no live place: yes — the repo place sha256 is unchanged
  by this pass; apply is the publisher's step.
