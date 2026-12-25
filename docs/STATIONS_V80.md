# Economy Stations Look Pass - 0.80.0 (STATIONS_V80)

| Field | Value |
|---|---|
| Pass | Economy Stations Look Pass (`STATIONS_V80`) |
| Version label | `0.80.0` (marker attribute `StationsV80 = "0.80.0"` on `MapAdditions`, the new folder and every station home) |
| Base place | `Place1.rbxl` 0.83.0 (Roblox v78) - **not edited by this pass** |
| Scope | MODELS AND DESIGN ONLY: spec, builder, tests, renders, docs. No `Place1.rbxl` edit, no `publish.mjs`, no live place, no uploads, no new asset ids |
| Owner | This chat (stations look pass). `Place1.rbxl`, releases and the live place are owned by the publisher chat |
| Files | `devtools/stationsv80/` (builder, apply core, CLI, tests, dump, renderer, composer, spec JSON, before/after scene JSON), `docs/STATIONS_V80.md`, `promo/stations_v80/` (9 phone renders, overview, reference sheet, README) |
| Checks run | `stationsv80_tests` 16/16 (place and applied copy), `sectionsv78_tests` 19/19 on an applied copy, `plotmachinesv51_tests` 9/9 on an applied copy, `propinsert_tests` 31/31 and `perfv67_tests` 6/6 on the untouched place, `selene` clean, `stylua --check` clean |
| Budget | New parts 78 / removed 78 / edited 35 / net +0: parts total 2979 → 2979 (cap 3,000, headroom 21), draw-call proxies 2992 → 2990 (cap 3,000, headroom 10) |

![Economy Stations reference sheet](../promo/stations_v80/reference_sheet.png)

> Reference sheet PNG: [`promo/stations_v80/reference_sheet.png`](../promo/stations_v80/reference_sheet.png) (1680 × 1741, house style, Poppins, navy glass).

## 1. Reference sheet (written first)

The sheet is the source of truth for the look. It has six blocks:

1. **Header** - name, pass, version, base place 0.83.0, phone target 390 × 844, locked rules line.
2. **Views** - the nine phone renders (390 × 844) in family order, each with an R15 dummy (5.4572 studs, canonical R15 part sizes) beside the station for scale, plus new-part and after-part counts.
3. **Silhouette strip** - the nine families as solid black front elevations at one scale, projected from the applied part boxes in `stations_v80.json` / `scene_v80.json`, with the R15 body as a black bar beside each.
4. **Palette** - navy glass set (`#051428`, `#0a1932`, `#142c56`), cyan `#00d4ff`, blue `#1e90ff`, and the five tier colours.
5. **Hard numbers** - R15 body 5.4572 studs, eye line ~5.0, hand ~3.0; max new height ground + 11.71 (12 stud limit); kept 0.78 finial ground + 12.9; hand/eye/walk-under checks; parts and proxy budget.
6. **Do and don't** - three lines each; **Build checklist** - the six commands in section 12.

### Silhouette strip (what each station reads as from 20 studs)

| # | Family | Silhouette in one line |
|---|---|---|
| 01 | Rebirth Altar | Round stepped dais with cyan/blue rings, round bowl, floating orb, tall two-pillar navy gate with cyan strips and gold lanterns on the beam |
| 02 | Helper Stand | Wide flat navy roof on two thin posts, blue roof trim, navy awning, big lit assistant board behind the counter |
| 03 | Treadmill Deck | Low dark deck with two wide blue belt strips and cyan edge lines, navy handrails on two posts, console totem with a bright cyan screen at the east end |
| 04 | Helper Station | Small roofed alcove: glowing blue glass panel on a navy base under one chunky dark hood |
| 05 | Upgrade Board | Huge dark slab on two tall legs with a cyan-framed navy status window and cyan roof cap, gold finial on top |
| 06 | Trails Stop | Kiosk: two posts, thin dark roof with a cyan underside line, tall TRAILS board between them |
| 07 | Summon Pads | Three tier-coloured pads with three thin neon posts (blue, purple, gold) and a long cyan crown bar over the summon board |
| 08 | Manhwa Mart | Stall: dark roof with cyan front trim, lit counter face with cyan line, MANHWA MART board at the back, one blue pack box |
| 09 | Book Stall | Same stall kit turned 90°: BOOK STALL board, one blue book stack on the counter |

## 2. What changed in size, parts and triangles

Size is the world AABB of the station's visible parts (hidden anchors and transparency-1 parts excluded; companions included), using each part's real CFrame basis. Values come from `devtools/stationsv80/stations_v80.json`, recomputed by `build_stations_v80.py` from the 0.83.0 place.

| Family (places) | Ground | Before size x·y·z | After size x·y·z | Before → after parts | New / removed / edited | Net | Top before → after | Max height above ground |
|---|---|---|---|---|---|---|---|---|
| Rebirth Altar (1) | 16.16 | 14.94 × 15.97 × 14.94 | 10.72 × 11.24 × 10.72 | 50 → 24 | 16 / 42 / 2 | -26 | 27.40 → 27.40 | 11.24 (new parts 10.14) |
| Helper Stand (1) | 16.16 | 11.20 × 9.24 × 5.40 | 11.00 × 9.24 × 5.55 | 14 → 14 | 5 / 5 / 2 | +0 | 25.40 → 25.40 | 9.24 (new parts 8.81) |
| Treadmill Deck (5) | 16.10 | 9.10 × 2.50 × 5.45 | 9.00 × 4.85 × 5.94 | 18 → 18 | 6 / 6 / 4 | +0 each | 18.60 → 20.95 | 4.85 |
| Helper Station (5) | 16.10 | 3.80 × 3.40 × 1.80 | 4.60 × 5.20 × 1.90 | 2 → 3 | 1 / 0 / 0 | +1 each | 19.50 → 21.30 | 5.20 |
| Upgrade Board (1) | 16.10 | 2.60 × 12.90 × 13.40 | 2.60 × 12.90 × 13.40 | 9 → 12 | 4 / 1 / 3 | +3 | 29.00 → 29.00 | 12.90 kept 0.78 finial; new parts 11.71 |
| Trails Stop (1) | 16.16 | 0.50 × 6.80 × 4.60 | 1.98 × 7.70 × 6.20 | 1 → 5 | 4 / 0 / 0 | +4 | 22.90 → 23.80 | 7.64 |
| Summon Pads (1) | 16.16 | 11.55 × 5.40 × 18.60 | 11.88 × 5.90 × 18.60 | 4 → 8 | 4 / 0 / 0 | +4 | 21.50 → 22.00 | 5.84 |
| Manhwa Mart (1) | 16.10 | 4.86 × 4.30 × 3.13 | 7.40 × 8.28 × 5.70 | 4 → 9 | 5 / 0 / 4 | +5 | 20.40 → 24.38 | 8.28 (new parts 8.06) |
| Book Stall (1) | 16.10 | 3.13 × 4.30 × 4.86 | 5.70 × 8.28 × 7.40 | 4 → 9 | 5 / 0 / 4 | +5 | 20.40 → 24.38 | 8.28 (new parts 8.06) |
| **All 17 placements** | — | — | — | — | **78 / 78 / 35** | **+0** | — | cap 12.0 (kept 0.78 finial 12.9) |

Notes:
- Before sizes are from the 0.83.0 place (`scene_before.json`, 2086 parts). The net part change of the whole pass is zero: every station trades old decoration for the same count of new parts.
- Treadmill and Helper Station rows are Plot 1; Plot 2..5 are identical shifted +48 studs in X.
- Trails Stop and Summon Pads grew because their new parts live in the new Models `MapAdditions.StationsV80.TrailsStop` and `MapAdditions.StationsV80.SummonPads` (the 0.78 Folders stay untouched, so the 0.78 part counts and SurfaceGuis do not change).

### Part and triangle cost

| Item | Parts | Triangles (estimate) |
|---|---|---|
| New parts | 78 (73 `Block`, 5 `Cylinder`) | 1,336 (73 × 12 + 5 × 92) |
| Removed old parts | 78 (75 `Block`, 2 `Cylinder`, 1 `Ball`) | 1,564 (75 × 12 + 2 × 92 + 1 × 480) |
| Edited in place | 35 (no part added or removed) | 0 |
| **Net** | **+0** | **≈ -228** |

Triangle convention: Roblox plain Part meshes at default (Block 12, Part Cylinder 92, Part Ball 480). The repo parts budget counts parts, not triangles. Prompts, GUIs and attributes add no triangles.

## 3. Palette and materials

| Token | Hex | RGB | Where it goes |
|---|---|---|---|
| navy 1 | `#051428` | 5, 20, 40 | roof slabs and deep insets: `ShrineRoofBeam`, `HelpRoof`, `BoothHood`, `TrailRoof`, stall `RoofRidge`, `BoardScreen` |
| navy 2 | `#0a1932` | 10, 25, 50 | main frame: posts, pillars, stall bodies, sign boards, console, rail posts, legs, stem |
| navy 3 | `#142c56` | 20, 44, 86 | raised trim: marble dais and bowl, awning, handrails, counter tops |
| cyan | `#00d4ff` | 0, 212, 255 | edge glow, frame bar, pillar strips, roof lines, console screen, crown, counter glow, approach posts |
| blue | `#1e90ff` | 30, 144, 255 | secondary accent: roof trim, high dais ring, counter trim |
| ice | `#f5faff` | 245, 250, 255 | reference only (existing 0.78 parts; no new 0.80 part) |
| gold | `#f2b93b` | 242, 185, 59 | bowl rim, lantern seats (same as Legendary) |
| Common | `#8E98A6` | 142, 152, 166 | tier colour: tokens on the 0.78 signs only (no new 0.80 part) |
| Rare | `#4A8BE0` | 74, 139, 224 | treadmill belt strips, pad post 1, mart pack box, book stack |
| Epic | `#9B5CF0` | 155, 92, 240 | pad post 2 |
| Legendary | `#F2B93B` | 242, 185, 59 | pad post 3, gold seats, bowl rim |
| Mythic | `#E0362F` | 224, 54, 47 | tokens on the 0.78 sign chips only (no new 0.80 part) |


New-part materials: `SmoothPlastic` 52, `Neon` 24, `Marble` 2 (`AltarDaisHigh`, `AltarBowl`). Hard rules: navy glass for every body and screen (`#051428`..`#0a1932`), cyan `#00d4ff` for light and edge glow, blue `#1e90ff` for secondary trim, tier colours only on tier surfaces (tier orbs, pad posts, belt strips, goods). No new texture, decal, mesh or asset id.

## 4. R15 scale rules and interaction heights

Standard R15 only: body 5.4572 studs tall, eye line ~5.0, hand ~3.0. Hand surfaces sit at 2.6–3.3 studs, screens at eye line, everything new tops out at ground + 11.71 studs (limit 12). The only parts above 12 studs on any station are the kept 0.78 `BoardFinial` (29.00 = ground + 12.9) and the kept 0.78 `BoardTop` cap (28.40) on the Upgrade Board.

| Station | What the player touches | Anchor height | Above ground | R15 reference |
|---|---|---|---|---|
| Rebirth Altar | `RebirthAltarPrompt` on `CrystalOrb` (range 11) | y 21.40 | 5.24 | orb centre at eye line (~5.0); prompt reaches the orb |
| Helper Stand | `HelperStandPrompt` on `Counter` (range 9) and `Board` (range 11) | counter top 18.805, board bottom 18.82 | 2.65 / 2.66 | hand height (~3.0) |
| Treadmill Deck | `TreadmillUpgradePrompt` on `TreadmillDeck` (range 10); screen `ConsoleScreen` | screen 20.45; console top 20.95 | 4.35 / 4.85 | screen at eye line, console below head |
| Helper Station | feet pad `Base` top (no prompt); hood top 21.30 | 17.10 | 1.00 (hood +5.20) | helper stands on the pad; hood just under eye line |
| Upgrade Board | `UpgradeBoardPrompt` on `BoardPost` (range 14); `BoardScreen` bottom 22.10 | 22.10 | 6.00 | window above the head, readable from the lane |
| Trails Stop | `TrailsStop` board (0.78 prompt/panel) | board centre 19.50 | 3.34 | board at chest height |
| Summon Pads | `SummonPad_1..3` + `SummonBoard` (0.78) | pads top 16.20, board centre 18.80 | 0.04 / 2.64 | step-on pads, board at hand height |
| Manhwa Mart / Book Stall | counter (game logic, no prompt) | counter top 19.32 | 3.22 | hand height |
| Walk-under | `HelpAwning` bottom 23.07, `ShrineLintel` 25.31, `TrailRoof` 23.50, stall `RoofRidge` 24.00 | — | 6.91 / 9.15 / 7.34 / 7.90 | R15 is 5.4572 tall (+0.4 helmet) |


## 5. Design: every station, every part

All positions are world coordinates in the 0.83.0 place. `Roll 90°` on a `Cylinder` makes a flat disc with local X as height (the same convention as the existing place cylinders). Sizes are `x × y × z` in studs.

**Silhouette.** A navy glass shrine gate on a wide round dais: a low navy2 disc (10.6) and a marble navy3 high dais (7.4) with the reused cyan and blue step rings, a navy2 stem, a marble navy3 bowl (3.2) with a gold neon rim, and the locked `CrystalOrb` floating over the bowl at eye line (5.24 studs above ground). Two navy2 pillars rise straight from the upper dais (top 17.36) and carry a navy2 lintel, a navy1 roof beam, a cyan line under the beam and two gold lantern seats under the 0.78 flames. Two cyan neon posts flank the approach on the ground. Readable from 20 studs as: round step, round bowl, tall gate, two lights.

**Palette.** navy2 `#0a1932` pillars and stem; navy3 `#142c56` marble dais and bowl; navy1 `#051428` roof beam; cyan `#00d4ff` pillar strips, roof line and approach posts; blue `#1e90ff` high dais ring; gold `#f2b93b` bowl rim and lantern seats.

**Budget.** 16 new parts (max 60) and 42 old parts removed (twenty halos, four caps, eight rune strips, four rune pillars, three arch parts, the orb core and two purple rings): the zone drops from 50 to 24 parts and from 14.9 × 16.0 × 14.9 studs to 10.7 × 11.2 × 10.7 studs on the ground at 16.16. The two 0.78 `DaisTrimLow/High` poles are reused as the step rings; the prompt stays on `CrystalOrb` (range 11) and the sign stays on `AltarSignAnchor`.

**Edited in place (2).**

| Part edited (kept in place) | New position x, y, z | New size x · y · z | Rot | Colour | Material | Collide |
|---|---|---|---|---|---|---|
| `DaisTrimLow` | 72, 16.44, 700 | 0.1 × 10.72 × 10.72 | Z 90° | `#00d4ff` | Neon | no |
| `DaisTrimHigh` | 72, 17.31, 700 | 0.1 × 7.56 × 7.56 | Z 90° | `#1e90ff` | Neon | no |

**New parts (16).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `AltarDaisLow` | Cylinder | 72, 16.41, 700 | 0.5 × 10.6 × 10.6 | Z 90° | `#0a1932` | SmoothPlastic | 0 | yes |
| `AltarDaisHigh` | Cylinder | 72, 17.01, 700 | 0.7 × 7.4 × 7.4 | Z 90° | `#142c56` | Marble | 0 | yes |
| `AltarStem` | Cylinder | 72, 18.34, 700 | 1.95 × 2.2 × 2.2 | Z 90° | `#0a1932` | SmoothPlastic | 0 | yes |
| `AltarBowl` | Cylinder | 72, 19.54, 700 | 0.46 × 3.2 × 3.2 | Z 90° | `#142c56` | Marble | 0 | yes |
| `AltarBowlRim` | Cylinder | 72, 19.72, 700 | 0.09 × 3.34 × 3.34 | Z 90° | `#f2b93b` | Neon | 0 | no |
| `ShrinePillarL` | Block | 70.5, 21.34, 703.3 | 0.9 × 7.95 × 0.9 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `ShrinePillarR` | Block | 73.5, 21.34, 703.3 | 0.9 × 7.95 × 0.9 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `ShrinePillarGlowL` | Block | 70.5, 21.6, 702.8 | 0.22 × 4.6 × 0.1 | - | `#00d4ff` | Neon | 0 | no |
| `ShrinePillarGlowR` | Block | 73.5, 21.6, 702.8 | 0.22 × 4.6 × 0.1 | - | `#00d4ff` | Neon | 0 | no |
| `ShrineLintel` | Block | 72, 25.56, 703.3 | 5 × 0.5 × 0.86 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `ShrineRoofBeam` | Block | 72, 25.98, 703.3 | 6.9 × 0.34 × 1.4 | - | `#051428` | SmoothPlastic | 0 | yes |
| `ShrineRoofGlow` | Block | 72, 26, 702.56 | 6.3 × 0.1 × 0.1 | - | `#00d4ff` | Neon | 0 | no |
| `ShrineLanternSeatL` | Block | 70.5, 26.22, 703.3 | 1.15 × 0.16 × 1.15 | - | `#f2b93b` | Neon | 0 | no |
| `ShrineLanternSeatR` | Block | 73.5, 26.22, 703.3 | 1.15 × 0.16 × 1.15 | - | `#f2b93b` | Neon | 0 | no |
| `ApproachLanternL` | Block | 66.95, 17.26, 695 | 0.42 × 2.2 × 0.42 | - | `#00d4ff` | Neon | 0 | no |
| `ApproachLanternR` | Block | 77.05, 17.26, 695 | 0.42 × 2.2 × 0.42 | - | `#00d4ff` | Neon | 0 | no |

Removed (42): `AltarArchL`, `AltarArchR`, `AltarArchTop`, `OrbCore`, `PurpleGlowRing`, `PurpleRingMask`, `AltarHalo_1`, `AltarHalo_2`, `AltarHalo_3`, `AltarHalo_4`, `AltarHalo_5`, `AltarHalo_6`, `AltarHalo_7`, `AltarHalo_8`, `AltarHalo_9`, `AltarHalo_10`, `AltarHalo_11`, `AltarHalo_12`, `AltarHalo_13`, `AltarHalo_14`, `AltarHalo_15`, `AltarHalo_16`, `AltarHalo_17`, `AltarHalo_18`, `AltarHalo_19`, `AltarHalo_20`, `PillarCap` × 4, `PillarRuneHigh` × 4, `PillarRuneLow` × 4, `RunePillar` × 4.

Locked anchors kept: `DaisStep1`, `DaisStep2`, `CrystalOrb`, `AltarSignAnchor`, `AltarFlame_L`, `AltarFlame_R`.
**Silhouette.** A studio storefront: two 0.7-stud navy2 posts on the counter line carry an 11 × 4.8 navy1 roof with a blue neon front trim; below it a navy3 awning sits at y 23.14 so it clears the board title row. The locked 7.4 × 4.2 `Board` (two WindowGuis) and the navy3 counter stay as they are; the 0.78 counter trim strips are reused as a blue line and a cyan base line.

**Palette.** navy2 `#0a1932` posts; navy1 `#051428` roof; navy3 `#142c56` awning; blue `#1e90ff` roof trim and counter trim; cyan `#00d4ff` counter base line (plus the 0.78 beacon and tier orbs).

**Budget.** 5 new parts, 5 old parts removed (the old thin posts, roof, roof trim and pad): 14 → 14 parts, 11.2 × 9.2 × 5.4 → 11.0 × 9.2 × 5.5 studs. `Board`, `Counter`, `CounterTop`, the three tier orbs and both `HelperStandPrompt`s are untouched.

**Edited in place (2).**

| Part edited (kept in place) | New position x, y, z | New size x · y · z | Rot | Colour | Material | Collide |
|---|---|---|---|---|---|---|
| `CounterTrim` | 42, 18.44, 688.65 | 8.44 × 0.14 × 0.1 | - | `#1e90ff` | Neon | no |
| `CounterTrimLow` | 42, 16.28, 688.64 | 8 × 0.12 × 0.1 | - | `#00d4ff` | Neon | no |

**New parts (5).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `HelpPostL` | Block | 37.3, 20.38, 689 | 0.7 × 8.44 × 0.7 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `HelpPostR` | Block | 46.7, 20.38, 689 | 0.7 × 8.44 × 0.7 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `HelpRoof` | Block | 42, 24.72, 690 | 11 × 0.5 × 4.8 | - | `#051428` | SmoothPlastic | 0 | yes |
| `HelpRoofTrim` | Block | 42, 24.72, 687.57 | 11 × 0.18 × 0.14 | - | `#1e90ff` | Neon | 0 | no |
| `HelpAwning` | Block | 42, 23.14, 687.95 | 9.6 × 0.14 × 2.2 | - | `#142c56` | SmoothPlastic | 0 | yes |

Removed (5): `HelpPad`, `HelpPostL`, `HelpPostR`, `HelpRoof`, `HelpRoofTrim`.

Locked anchors kept: `Board`, `Counter`, `CounterTop`, `HelperBeacon`.
**Silhouette.** A gym treadmill: the locked deck (9.0 along X × 5.2 along Z, top 16.70) carries two wide Rare-blue belt strips, a plot-accent line just outside each Z edge, two navy3 handrail bars at 3.2 studs above ground on one navy2 post each, and a navy2 console totem standing on the deck's east end with a cyan neon screen on its west face (screen centre 4.35 studs above ground = R15 eye line; console top 4.85). The six 0.78 `SpeedLine1..6` parts are untouched and the client still moves them.

**Palette.** navy2 `#0a1932` console and rail posts; navy3 `#142c56` handrails; cyan `#00d4ff` console screen; Rare `#4a8be0` belt strips; plot accent (unchanged on `SideStripL/R`).

**Budget.** 6 new parts, 6 old parts removed, 4 edited in place: 18 → 18 parts, 9.1 × 2.5 × 5.5 → 9.0 × 4.8 × 5.9 studs (top 18.6 → 20.95). The same edit is applied to Plot 1..5 (x offset −200 / −152 / −104 / −56 / −8); values below are Plot 1, add +48 per plot. `TreadmillDeck`, `PlateAnchor`, `TreadmillUpgradePrompt`, `SpeedLine1..6` keep their names, and the console stays at the deck's east end with the screen facing west.

**Edited in place (4).**

| Part edited (kept in place) | New position x, y, z | New size x · y · z | Rot | Colour | Material | Collide |
|---|---|---|---|---|---|---|
| `SideStripL` | -185.8, 16.54, 677.39 | 8.4 × 0.1 × 0.08 | - | - | - | no |
| `SideStripR` | -185.8, 16.54, 672.11 | 8.4 × 0.1 × 0.08 | - | - | - | no |
| `RailL` | -185.8, 19.3, 677.6 | 8.6 × 0.24 × 0.24 | - | `#142c56` | SmoothPlastic | yes |
| `RailR` | -185.8, 19.3, 671.9 | 8.6 × 0.24 × 0.24 | - | `#142c56` | SmoothPlastic | yes |

**New parts (6).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `Slat1` | Block | -187.17, 16.73, 674.75 | 3.7 × 0.06 × 1.55 | Y 90° | `#4a8be0` | SmoothPlastic | 0 | no |
| `Slat2` | Block | -184.43, 16.73, 674.75 | 3.7 × 0.06 × 1.55 | Y 90° | `#4a8be0` | SmoothPlastic | 0 | no |
| `RailPostL` | Block | -185.8, 17.64, 677.6 | 0.24 × 3.08 × 0.24 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `RailPostR` | Block | -185.8, 17.64, 671.9 | 0.24 × 3.08 × 0.24 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `Console` | Block | -181.8, 18.82, 674.75 | 0.62 × 4.25 × 2.7 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `ConsoleScreen` | Block | -182.12, 20.45, 674.75 | 0.08 × 0.82 × 2.3 | - | `#00d4ff` | Neon | 0 | no |

Removed (6): `Console`, `ConsoleScreen`, `Slat1`, `Slat2`, `Slat3`, `Slat4`.

Locked anchors kept: `TreadmillDeck`.
**Silhouette.** A roofed alcove: one navy1 hood (`BoothHood`, 4.60 × 1.80 × 1.80) sits exactly on the locked `BackPanel` top (19.50), so the base, the glowing blue glass panel and the dark hood stack into one small shrine-like niche. Top 21.30 = 5.20 studs above ground, just under the R15 eye line. No prompt lives here: the helper still stands on the locked `Base` (top 17.10).

**Palette.** navy1 `#051428` hood; the 0.78 blue `BackPanel` and cyan rings are untouched.

**Budget.** 1 new part: 2 → 3 parts, 3.8 × 3.4 × 1.8 → 4.6 × 5.2 × 1.9 studs. Same edit for Plot 1..5 (x offset −200 / −152 / −104 / −56 / −8); values below are Plot 1.

**New parts (1).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `BoothHood` | Block | -183.1, 20.4, 683.5 | 4.6 × 1.8 × 1.8 | - | `#051428` | SmoothPlastic | 0 | yes |

Locked anchors kept: `Base`, `BackPanel`.
**Silhouette.** A manhwa status window: the locked 1 × 6.5 × 12 slab becomes a dark navy glass screen `BoardScreen` 6.20 × 5.50 studs with a cyan neon bar across the top and the two reused 0.78 `BoardGlow` bars as cyan side frames; two tall navy2 legs (top 23.25) flank the screen, the cyan neon roof (`BoardTop`) and the 0.78 gold `BoardFinial` stay on top. Screen bottom 22.10 (6.0 studs above ground), front faces east (+X) toward the lane so the runtime `BoardScreenGui` (640 × 568 px fixed canvas) maps 1:1 with no stretched text.

**Palette.** navy1 `#051428` screen; navy2 `#0a1932` legs; cyan `#00d4ff` top bar, side glow bars and roof cap; 0.78 gold finial kept.

**Budget.** 4 new parts, 1 old part removed (`BoardFace`), 3 edited: 9 → 12 parts. Size stays 2.6 × 12.9 × 13.4 studs because the locked slab, post, step, sign and finial are unchanged. 0.80 parts top out at 27.81 (ground + 11.71); the kept 0.78 `BoardTop` (28.40) and `BoardFinial` (29.00 = ground + 12.9) stay as they were. `UpgradeBoardPrompt` stays on `BoardPost`, the `Label` billboard stays on `BoardSign`.

**Edited in place (3).**

| Part edited (kept in place) | New position x, y, z | New size x · y · z | Rot | Colour | Material | Collide |
|---|---|---|---|---|---|---|
| `BoardTop` | - | - | - | `#00d4ff` | Neon | no |
| `BoardGlow` | -261.4, 24.85, 652.8 | 0.2 × 5.72 × 0.22 | - | `#00d4ff` | Neon | no |
| `BoardGlow2` | -261.4, 24.85, 659.2 | 0.2 × 5.72 × 0.22 | - | `#00d4ff` | Neon | no |

**New parts (4).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `BoardScreen` | Block | -261.42, 24.85, 656 | 6.2 × 5.5 × 0.16 | Y -90° | `#051428` | SmoothPlastic | 0 | no |
| `BoardFrameTop` | Block | -261.4, 27.7, 656 | 0.2 × 0.22 × 6.44 | - | `#00d4ff` | Neon | 0 | no |
| `BoardLegL` | Block | -262, 19.68, 650.9 | 1.1 × 7.15 × 1 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `BoardLegR` | Block | -262, 19.68, 661.1 | 1.1 × 7.15 × 1 | - | `#0a1932` | SmoothPlastic | 0 | yes |

Removed (1): `BoardFace`.

Locked anchors kept: `BoardPost`, `BoardSign`, `BoardSlab`, `BoardStep`, `BoardFinial`.
**Silhouette.** A trail board kiosk: two navy2 posts hold a navy1 roof with a cyan neon line under its front edge; the locked 0.78 `TrailsStop` board (TRAILS + 5 trail names, `V78TrailsStop` SurfaceGui) sits between the posts. The new parts live in a new Model `MapAdditions.StationsV80.TrailsStop`; the 0.78 Folder stays untouched so the 0.78 part count is unchanged.

**Palette.** navy2 `#0a1932` posts; navy1 `#051428` roof; cyan `#00d4ff` roof line; board sign unchanged.

**Budget.** 4 new parts: 1 → 5 parts, 0.5 × 6.8 × 4.6 → 2.0 × 7.7 × 6.2 studs (top 22.9 → 23.8, ground 16.16). Roof underside 7.34 studs above ground.

**New parts (4).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `TrailPostL` | Block | -203.42, 19.83, 537.5 | 0.3 × 7.34 × 0.3 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `TrailPostR` | Block | -203.42, 19.83, 542.5 | 0.3 × 7.34 × 0.3 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `TrailRoof` | Block | -203.3, 23.65, 540 | 1.9 × 0.3 × 6.2 | - | `#051428` | SmoothPlastic | 0 | yes |
| `TrailRoofGlow` | Block | -202.32, 23.52, 540 | 0.1 × 0.1 × 5.6 | - | `#00d4ff` | Neon | 0 | no |

Locked anchors kept: `TrailsStop`.
**Silhouette.** A summon row: a long cyan neon crown bar runs above the 0.78 `SummonBoard` (top 22.00, ground + 5.84), and each of the three locked pads gets one slim 1.0-stud neon post on its west edge in its tier colour: Rare `#4a8be0`, Epic `#9b5cf0`, Legendary `#f2b93b`. The new parts live in a new Model `MapAdditions.StationsV80.SummonPads`; the 0.78 Folder with `SummonBoard` and `SummonPad_1..3` stays untouched.

**Palette.** cyan `#00d4ff` crown; tier colours Rare `#4a8be0`, Epic `#9b5cf0`, Legendary `#f2b93b` posts.

**Budget.** 4 new parts: 4 → 8 parts, 11.6 × 5.4 × 18.6 → 11.9 × 5.9 × 18.6 studs (top 21.5 → 22.0, ground 16.16).

**New parts (4).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `PadPost1` | Block | -315.95, 16.72, 559.2 | 0.34 × 1 × 0.34 | - | `#4a8be0` | Neon | 0 | no |
| `PadPost2` | Block | -315.95, 16.72, 566 | 0.34 × 1 × 0.34 | - | `#9b5cf0` | Neon | 0 | no |
| `PadPost3` | Block | -315.95, 16.72, 572.8 | 0.34 × 1 × 0.34 | - | `#f2b93b` | Neon | 0 | no |
| `SummonCrown` | Block | -322, 21.75, 566 | 1.15 × 0.5 × 10.8 | - | `#00d4ff` | Neon | 0 | no |

Locked anchors kept: `SummonBoard`, `SummonPad_1`, `SummonPad_2`, `SummonPad_3`.
**Silhouette.** A manhwa mart stall: two navy2 front corner posts (ground to 24.0) hold the navy1 roof ridge with a cyan neon front trim; the 0.78 back panel (MANHWA MART / STORY STALL, `V78MartSign`) is widened to 5.4 × 2.1 and sits on the navy2 counter base under a navy3 counter top with a cyan `CounterGlow` strip on the customer face; one Rare-blue pack box sits on the counter.

**Palette.** navy2 `#0a1932` posts, counter base and back panel; navy1 `#051428` roof; navy3 `#142c56` counter top; cyan `#00d4ff` roof trim and counter glow; Rare `#4a8be0` pack box.

**Budget.** 5 new parts, 4 edited (`BackPanel`, `CounterBase`, `CounterTop`, `RoofRidge`), 0 removed: 4 → 9 parts, 4.9 × 4.3 × 3.1 → 7.4 × 8.3 × 5.7 studs (top 20.4 → 24.38, ground 16.10). Roof underside 7.90 studs above ground; the roof is carried by the two front posts and the back panel.

**Edited in place (4).**

| Part edited (kept in place) | New position x, y, z | New size x · y · z | Rot | Colour | Material | Collide |
|---|---|---|---|---|---|---|
| `BackPanel` | -120, 22.85, 466.65 | 5.4 × 2.1 × 0.16 | - | `#0a1932` | SmoothPlastic | no |
| `CounterBase` | -120, 17.6, 462.6 | 5.9 × 3 × 1.5 | - | `#0a1932` | SmoothPlastic | yes |
| `CounterTop` | -120, 19.21, 462.6 | 6.3 × 0.22 × 1.85 | - | `#142c56` | SmoothPlastic | yes |
| `RoofRidge` | -120, 24.19, 464.2 | 7.4 × 0.38 × 5.7 | - | `#051428` | SmoothPlastic | yes |

**New parts (5).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `CounterGlow` | Block | -120, 19.1, 461.71 | 5.9 × 0.12 × 0.08 | - | `#00d4ff` | Neon | 0 | no |
| `PostFL` | Block | -122.83, 20.05, 461.67 | 0.34 × 7.9 × 0.34 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `PostFR` | Block | -117.17, 20.05, 461.67 | 0.34 × 7.9 × 0.34 | - | `#0a1932` | SmoothPlastic | 0 | yes |
| `RoofTrimFront` | Block | -120, 24.08, 461.46 | 7 × 0.16 × 0.16 | - | `#00d4ff` | Neon | 0 | no |
| `PackBoxA` | Block | -121.5, 19.6, 462.6 | 0.85 × 0.55 × 0.5 | - | `#4a8be0` | SmoothPlastic | 0 | no |

Locked anchors kept: none.
**Silhouette.** A manhwa book stall, the same stall kit turned −90 (front faces east): two navy2 front posts, navy1 roof with cyan front trim, navy2 counter base, navy3 counter top with a cyan glow strip, the 0.78 back panel (BOOK STALL / STORY STALL, `V78BookSign`) and one Rare-blue book stack on the counter.

**Palette.** navy2 `#0a1932` posts, counter base and back panel; navy1 `#051428` roof; navy3 `#142c56` counter top; cyan `#00d4ff` roof trim and counter glow; Rare `#4a8be0` book stack.

**Budget.** 5 new parts, 4 edited, 0 removed: 4 → 9 parts, 3.1 × 4.3 × 4.9 → 5.7 × 8.3 × 7.4 studs (top 20.4 → 24.38, ground 16.10).

**Edited in place (4).**

| Part edited (kept in place) | New position x, y, z | New size x · y · z | Rot | Colour | Material | Collide |
|---|---|---|---|---|---|---|
| `BackPanel` | -214.45, 22.85, 512 | 5.4 × 2.1 × 0.16 | Y -90° | `#0a1932` | SmoothPlastic | no |
| `CounterBase` | -210.4, 17.6, 512 | 5.9 × 3 × 1.5 | Y -90° | `#0a1932` | SmoothPlastic | yes |
| `CounterTop` | -210.4, 19.21, 512 | 6.3 × 0.22 × 1.85 | Y -90° | `#142c56` | SmoothPlastic | yes |
| `RoofRidge` | -212, 24.19, 512 | 7.4 × 0.38 × 5.7 | Y -90° | `#051428` | SmoothPlastic | yes |

**New parts (5).**

| New part | Shape | Position x, y, z | Size x · y · z | Rot | Colour | Material | Transp. | Collide |
|---|---|---|---|---|---|---|---|---|
| `CounterGlow` | Block | -209.51, 19.1, 512 | 5.9 × 0.12 × 0.08 | Y -90° | `#00d4ff` | Neon | 0 | no |
| `PostFL` | Block | -209.47, 20.05, 509.17 | 0.34 × 7.9 × 0.34 | Y -90° | `#0a1932` | SmoothPlastic | 0 | yes |
| `PostFR` | Block | -209.47, 20.05, 514.83 | 0.34 × 7.9 × 0.34 | Y -90° | `#0a1932` | SmoothPlastic | 0 | yes |
| `RoofTrimFront` | Block | -209.26, 24.08, 512 | 7 × 0.16 × 0.16 | Y -90° | `#00d4ff` | Neon | 0 | no |
| `BookStackA` | Block | -210.4, 19.43, 510.5 | 1.05 × 0.22 × 0.72 | Y -90° | `#4a8be0` | SmoothPlastic | 0 | no |

Locked anchors kept: none.
## 6. Budget (3,000 part cap, 3,000 draw-call proxy cap)

Baseline: official 0.83.0 numbers from `devtools/perfv67/measure_v67.luau --json` (parts 2979, proxies 2992; workspace SurfaceGui 63 across the game / 61 inside Workspace, BillboardGui 24, images 12, runtime parts 893).

| Metric | Before | After | Cap | Headroom |
|---|---|---|---|---|
| Workspace parts | 2086 | 2086 | 3,000 | 914 |
| Runtime parts (constant) | 893 | 893 | — | — |
| **Parts total** | **2979** | **2979** | **3,000** | **21** |
| Workspace visible parts | 1993 | 1991 | — | — |
| Draw-call proxies (perf gate formula) | 2992 | 2990 | 3,000 | 10 |
| Draw calls, workspace-only formula (wsVisible + 893 + SurfaceGui 61 + BillboardGui 24 + images 12 + 9) | 2992 | 2990 | 3,000 | 10 |
| New SurfaceGui / BillboardGui / asset ids | — | 0 / 0 / 0 | — | — |

Per-station new-part budget (limit 60): altar 16, helper stand 5, treadmill 6 each, helper station 1 each, upgrade board 4, trails stop 4, summon pads 4, market mart 5, book stall 5. The pass is part-neutral (78 new, 78 removed) and removes 2 net visible parts (the removed old altar parts include transparent decoration), so both caps gain headroom: 21 parts and 10 proxies. `stationsv80_tests.luau` recomputes wsParts = 2086, wsVisible = 1991, partsTotal = 2979 and proxies = 2990 on the applied copy and fails if SurfaceGui (61), BillboardGui (24) or image (12) counts change. The zonedressv80 applied proxy pin and the perfv44 draw-call pin moved by 2 (2,992 to 2,990 and 2,993 to 2,991) to match. New parts carry no children at all (no prompt, no GUI).

## 7. PropReplaced (PropServer keeps the new stations)

`ServerScriptService.PropServer` swaps the plain-part stations for uploaded models unless the model carries attribute `PropReplaced = true`. This pass sets `PropReplaced = true` on:

- `MapAdditions/RebirthAltar`
- `MapAdditions/HelperStand`
- `MapAdditions/PlotYard/Plot{1..5}/Treadmill`
- `MapAdditions/Yard/Props/UpgradeBoardModel`
- `MapAdditions/LaneProps/ManhwaStall_1` and `ManhwaStall_2`

`HelperStation` (never swapped), `TrailsStop` and `SummonPads` (0.78 parts, not in the PropServer swap list) do not get the attribute. **Revert:** the publisher can drop the attribute (`:SetAttribute("PropReplaced", nil)`) or restore `Place1.rbxl` from git. The `StationsV80` marker makes `apply_stations_v80.luau` refuse a partial state: a marked station with a missing part stops the run with the exact part name.

## 8. Script and 0.78 contracts kept (verified by tests)

- `RebirthAltar/CrystalOrb` keeps `RebirthAltarPrompt` (range 11, PointLight `OrbGlow`); `AltarSignAnchor` keeps the `AltarSign` BillboardGui; `DaisStep1` and `DaisStep2` are enclosed, not moved.
- `HelperStand/Board` keeps `HelperStandPrompt` (range 11) and both `WindowGui` SurfaceGuis; `Counter` keeps `HelperStandPrompt` (range 9); `CounterTop`, the three tier orbs and the beacon are unchanged.
- `PlotN/Treadmill`: `TreadmillDeck` + `TreadmillUpgradePrompt`, `PlateAnchor`, `SpeedLine1..6` (untouched, `V78Touched` kept), `SideStripL/R` (plot accent kept, `V78Touched` kept), `Console` at the deck's east end with `ConsoleScreen` facing west (the plotmachine test expects this), `Console` standing on the deck top.
- `PlotN/HelperStation`: locked `Base` (top 17.10) and `BackPanel` untouched; the helper still stands on `Base`; the plotmachine cluster stays inside the plot pocket (the hood ends at z 684.40, inside the lane limit).
- `UpgradeBoardModel`: `BoardPost` + `UpgradeBoardPrompt` (range 14), `BoardSign` + `Label`, new `BoardScreen` (Front faces east, no children: `PropClient` adds `BoardScreenGui` 640 × 568 on it at runtime; the 6.20 × 5.50 screen matches that canvas ratio 1:1).
- `SectionsV78/Stations/TrailsStop/TrailsStop` keeps `V78TrailsStop`; `SectionsV78/Stations/SummonPads/SummonBoard` keeps `V78SummonBoard`; `SummonPad_1..3` unchanged.
- `ManhwaStall_1/2/BackPanel` keep `V78MartSign` / `V78BookSign`; every 0.78 restyled part (`V78Touched`) is edited in place, never recreated.
- 0.78 locked anchors (all paths in the spec): position and size identical to `scene_before.json`, and they carry no `StationsV80` attribute. `SectionsV78` still has exactly 74 BaseParts.

## 9. Builder, CLI and tests

Files in `devtools/stationsv80/`:

| File | What it is |
|---|---|
| `build_stations_v80.py` | Spec builder: station definitions, palette, validators, bounds/budget math -> writes `stations_v80.json` |
| `stations_v80.json` | Generated spec: 17 station placements, 9 families, palette, budget, `newContainers`, before/after bounds, locked lists |
| `StationsV80Apply.luau` | Shared apply core: pre-flight every anchor, fail closed, dry run mutates nothing, idempotent marker, `V78*` attributes carried over |
| `apply_stations_v80.luau` | CLI: dry run by default, `--apply` writes, `--place <path>`, `--data <path>` |
| `stationsv80_tests.luau` | 16 Lune tests, read-only on `../Place1.rbxl` (in-memory apply) |
| `dump_scene.luau`, `scene_before.json`, `scene_v80.json` | Read-only scene snapshots (before 0.83.0, after applied) |
| `render_stations_v80.py`, `compose_stations_v80.py` | Headless Blender proxy renderer + Pillow reference-sheet composer |

CLI behaviour: prints one line per station (`planned parts +N -N ~N attrs N`) and `DRY RUN: 225 changes planned (78 new parts, 78 removed, 35 edited, 31 attrs, 3 new containers across 17 stations)`. With `--apply` it writes the place and prints `APPLIED ... 225 changes`. A second run prints `already applied (0.80.0): all 17 stations marked, no changes written.` Any missing or duplicated anchor, wrong class, missing companion, wrong version marker or marked station with a missing part stops the run before anything is written and exits 1 with the exact path.

`stationsv80_tests.luau` (16 tests): spec invariants (palette, ≤ 60 new parts per station, count formulas), budget arithmetic on the 0.83.0 baseline, dry run leaves the place untouched, apply is exact and idempotent, every station at its exact path with spec parts, new parts match spec (size, position, colour, material, shape, collide, no children), bounding size and part count per station, height ≤ ground + 12 (kept 0.78 finial/top excepted), R15 hand/eye/walk-under clearances, script contracts, 0.78 locked anchors unchanged, S78 counts and marker scope, recomputed budget under cap, missing anchor fails loudly, missing companion / missing home / wrong version fail loudly, PropReplaced set only where PropServer swaps.

## 10. Renders

All in `promo/stations_v80/` (see its `README.md`):

| File | Size | Content |
|---|---|---|
| `01_rebirth_altar.png` | 390 × 844 | Rebirth Altar with R15 dummy (front-left) |
| `02_helper_stand.png` | 390 × 844 | Helper Stand, board text readable, dummy right |
| `03_treadmill_deck.png` | 390 × 844 | Treadmill Deck Plot 2, dummy left |
| `04_helper_station.png` | 390 × 844 | Helper Station Plot 3, dummy right |
| `05_upgrade_board.png` | 390 × 844 | Upgrade Board with the runtime status-window preview, dummy left |
| `06_trails_stop.png` | 390 × 844 | Trails Stop, dummy right |
| `07_summon_pads.png` | 390 × 844 | Summon Pads, dummy right |
| `08_market_mart.png` | 390 × 844 | Manhwa Mart, dummy right |
| `09_market_books.png` | 390 × 844 | Book Stall, dummy left |
| `overview.png` | 1280 × 720 | Wide overview of the map with a dummy by the Helper Stand |
| `reference_sheet.png` | 1680 × 1741 | The reference sheet (section 1) |

Proxy renders: Cycles CPU 16 samples from the placed coordinates, full CFrame basis and sign item data (0.78 signs plus the helper board WindowGui and the `BoardScreenGui` layout) - not in-engine screenshots. The 0.80 pass has no in-engine look check; the publisher should confirm the live look after applying.

Regenerate: `lune run stationsv80/dump_scene.luau ../Place1.rbxl stationsv80/scene_before.json`, `lune run stationsv80/dump_scene.luau /tmp/applied.rbxl stationsv80/scene_v80.json`, then `../repo/blender/blender --background --factory-startup --python devtools/stationsv80/render_stations_v80.py`, then `python3 devtools/stationsv80/compose_stations_v80.py`.

## 11. Locked rules

- Standard R15 rigs only: the dummy in the renders is the canonical R15 part set scaled to 5.4572 studs; no custom rig, no new character.
- Real manhwa titles as plain text only: signs are plain text (0.78 boards unchanged); no cover art, no images, no new asset ids.
- Free packs only: nothing uploaded or purchased; every new part is a plain Part.
- No PvP: no combat or player-versus-player element is added or touched.
- Version labels `0.0.0`: no in-world version label is added; the only version strings are the doc header, the spec JSON and the tooling marker attribute `StationsV80 = "0.80.0"`.
- Text stays short and readable on a small phone: the pass adds no new text; the boards it frames keep the 0.78 copy, and `BoardScreen` matches the client canvas so its text is not stretched.

## 12. Publisher handoff

The design pass does not touch `Place1.rbxl`. The publisher merges the pass and applies it with:

```bash
cd devtools
lune run stationsv80/apply_stations_v80.luau                                             # dry run: expect 225 changes, nothing written
lune run stationsv80/apply_stations_v80.luau --apply                                     # writes ../Place1.rbxl
lune run stationsv80/stationsv80_tests.luau                                              # expect 16 passed, 0 failed
lune run tests/sectionsv78_tests.luau                                                    # expect 19 passed, 0 failed
lune run tests/plotmachinesv51_tests.luau                                                # expect 9 passed, 0 failed
node perfv67/check_budget.mjs                                                            # expect 8/8, parts 2979, proxies 2990
```

If the live place has moved on and an anchor is missing, the dry run exits 1 with the exact path and writes nothing. To try it on a copy first: `lune run stationsv80/apply_stations_v80.luau --place /tmp/copy.rbxl --apply`.
