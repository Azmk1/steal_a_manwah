# QC Stations & Signs V81 — audit, 3-stage plan and publisher kit

World-side stations and signs look pass for **Steal a Manhwa Pack** (repo `steal_a_manwah`, place
**135232626548054**, live **0.102.0**, target **Roblox v97**, pass version **0.103.0**, 2026-12-25).

- **Scope:** the helper stand, the treadmill plus its Speed ring, the rebirth altar and its sign, the
  upgrade board, the hatch pad on the plot, the plot fences and plot dividers, the six zone gates with
  their signs, and the spawn sign — tier-0 world furniture only.
- **Not touched:** units, helpers, guardians, terrain, animation clips, audio, HUD, movement, saves,
  `GameConfig.Version`, textured parts, asset ids, uploads and scripts.
- **This pass did not edit `Place1.rbxl` and did not publish.** Only the publisher chat
  "R15 Base Plus Accessories" touches the place, with the commands in part G.
- **Gameplay numbers are frozen:** hatch 30 s, pull 2.5 s at 7 studs, guardian wake 1.5 s / chase 12 /
  catch 2.5, treadmill 120 + 50 x (L+1)^2 with max 35, rebirth 1,000 Speed plus 25%, gates at
  0/100/200/300/400/500 Speed. None of them is read or written by this pass.

Owner verdict this pass answers: the world furniture *"looks super super super unrefined and looked
very ugly"* on a phone. Every station was built as raw stock Parts at slightly wrong heights; the
pass aligns every base to the real ground under it (stage 1) and then adds the navy-glass trim,
frames, glow lines and sign plates (stage 2).

---

## A. How the audit was made

| Tool | What it does |
| --- | --- |
| `devtools/qcstationsv81/audit_qcstationsv81.luau` | read-only walk of the place: 1,101 instances (622 parts + 479 GUI / model entries) in 8 families, writes `audit_v81.json` |
| `devtools/qcstationsv81/build_qcstationsv81.py` | turns the audit into the spec `qcstations_v81.json` (222 stage 1 edits, 131 stage 2 edits, 66 stage 2 adds, stage 3 plan) |
| `devtools/qcstationsv81/QcStationsV81.luau` | pure helper module: `stateOf`, `stage1Diff`, `stage2EditDiff`, `stage2AddDiff`, `partMatchesAdd`, `createAdd`, `snapshotPart`, `restorePart` (shared by apply and check) |
| `devtools/qcstationsv81/apply_qcstationsv81.luau` | dry run by default, `--apply`, `--stage all\|1\|2`, `--rollback <json> --apply`, `--place`, `--rollback-out`; anchored, idempotent, merges earlier manifests |
| `devtools/qcstationsv81/check_qcstationsv81.luau` | PASS/FAIL + applied state, 47 checks (20 pending / 27 applied), defect table (34 defects), contact invariants (308), budget guard, PropReplaced guard; `--place`, `--baseline`, `--spec`, `--report` |
| `devtools/qcstationsv81/export_station_scene.luau` + `render_qcstations_v81.py` | software box-proxy renders (Pillow, 520x420, phone aspect) before/after, 8 views, R15 proxy beside every station |
| `devtools/qcstationsv81/compose_qcstations_v81.py` | reference sheet `promo/qcstations_v81/reference_sheet.png` (+ `.md`), `README.md`, `render_metrics.json` |
| `devtools/tests/qcstationsv81_tests.luau`, `devtools/tests/qcstationsv81_s2_tests.luau` | failing-first Lune tests (18 + 13), registered in `devtools/verify.mjs` |

Measurements of record: **R15 character 5.4572 studs tall, standard 192-triangle R15 body** (15 body
parts). Ground tops: `PaveServicePlaza` / `PaveBoardPad` / `PaveSpawnPlaza` **16.16**, plot pad
**16.60** (`x c±20.45`, `z 684.35–725.65`, `c = -200, -152, -104, -56, -8`), `YardFloor` **16.10**
(plot front cluster: treadmill, Speed rings, helper station), gate road **16.22**, gate post base
**16.20**. Gate z: 366, 166, -34, -234, -434, -634. Palette lock: navy glass `#051428`–`#0a1932`
(`#051428` navy1, `#0A1932` navy2), trim navy3 `#142C56`, cyan `#00d4ff`, blue `#1e90ff`, one warm
accent gold `#f2b93b` (altar flame, board finial).

**Critical finding — `PropServer`:** `ServerScriptService.PropServer` replaces the Plot Treadmill,
RebirthAltar, UpgradeBoardModel and HelperStand with Prop assets **unless** the model has attribute
`PropReplaced = true`. All 10 models that carry `PropReplaced = true` in the place (8 station models +
`ManhwaStall_1/2`) already do, together with `StationsV80 = "0.80.0"`, so the place parts audited here
are the live stations. The pass keeps both attributes; `check_qcstationsv81.luau` fails if any station
loses `PropReplaced = true` or `StationsV80`. No change to `PropServer`.

---

## B. Audit by object (before the pass, live 0.102.0 place)

Columns: **Size vs R15** (5.4572 studs, 192-tri body) · **Anchor / surface** (floating, sunk,
z-fighting) · **Palette / material** · **Legibility at phone distance** · **Collide** (can the player
walk in or get stuck). Every finding below has a matching defect row in `check_qcstationsv81.luau`
(34 rows, PASS when present in pending state and gone in applied state).

### B1. Helper stand — `Workspace.MapAdditions.HelperStand`

| Part | Size vs R15 | Anchor / surface | Palette / material | Legibility | Collide |
| --- | --- | --- | --- | --- | --- |
| `Counter`, `CounterTop` | 8.0 × 2.4 × 2.6, top 18.81 = 1.10 m | Counter 16.16–18.56, top 18.56–18.81 sit on plaza 16.16 (OK) | Counter `#142C56`, top ice white `#EEF4FC` (off palette) | ok | Counter collide true, top collide true (players stand in front, no trap) |
| `BackPanel`, `BoothHood`, `PlateAnchor` | panel 3.2 × 2.4, hood 4.6 × 1.8 | 17.10–19.50, 19.50–21.30, anchor 21.30 (OK) | `#1E90FF` panel, navy1 hood | ok | collide false |
| `Board` | **7.40 × 4.20** (7.9–12.2 studs wide is a readable billboard; 0.77 R15 tall) | **floats 0.015 above `CounterTop` top 18.81** (bottom 18.825) | navy2 `#0A1932` | board is the helper's face; ok at 5 studs, small at 12+ | collide true |
| `HelperBeacon` | 7.4 × 0.7 × 0.5 at `(42, 23.36, 690.9)` | **floats above the Board (24.70–25.40 over a 23.01 top, 1.7 stud air gap)** | neon blue | tiny bar, reads as noise | collide false |
| whole stand | 8.6 × 7.9 (1.45× R15) | no roof, no posts, no board frame: the Board looks pasted on | plain SmoothPlastic only | flat navy block on navy floor | — |

**What a player sees:** a blue counter with a floating dark board and a stray light bar — no stand, no frame, no roof.

### B2. Treadmill + Speed ring — `Workspace.MapAdditions.PlotYard.Plot1..5.Treadmill` (+ `RingGlow`, `RingInner`, `SideStripL/R`)

| Part | Size vs R15 | Anchor / surface | Palette / material | Legibility | Collide |
| --- | --- | --- | --- | --- | --- |
| `TreadmillDeck` (yaw 90°, belt runs along world X `c+9.7..c+18.7`, `z 672.15–677.35`) | 8.9 × 0.6 × 5.2, top 16.70 | sits on YardFloor 16.10 (OK) | navy2 | deck reads as a slab | collide true |
| `SideStripL` / `SideStripR` (×10 per plot) | 8.4 × 0.10 × 0.08 | **buried 0.11 inside the deck top (y 16.49–16.59) and 0.04 outside the deck edge** → z-clips and hides | neon cyan / blue, trans 0.15 | invisible → no belt edge | false |
| `RingGlow` ×2 (dia 3.7, trans 0) + `RingInner` ×2 | 3.7 dia, 0.08 thick, 16.10–16.18 | **inner disc top 0.03 inside the ring glow top** (16.15 vs 16.18) → z-fight | neon cyan + blue | rings read, inner step flickers | false |
| `SpeedLines`, `Belt` | — | scroll at runtime in `TreadmillClient` (intentional) | — | — | — |
| runner text | — | no console / no Speed readout in world space; the only Speed number is on the HUD | — | player cannot see Speed at the machine | — |

**What a player sees:** a bare slab with flickering rings; the belt edge is invisible and there is nothing that looks like a machine console.

### B3. Rebirth altar + sign — `Workspace.MapAdditions.RebirthAltar`, `SectionsV78.Stations.AltarFlames`, `.../AltarSignAnchor/AltarSign`

| Part | Size vs R15 | Anchor / surface | Palette / material | Legibility | Collide |
| --- | --- | --- | --- | --- | --- |
| `DaisStep1` (Cylinder, axis vertical) | Size `(10, 0.6, 10)` with a vertical axis = **a 10-tall blade from 11.46 to 21.46** cutting through bowl and orb | **sunk 4.7 below the plaza and 5.7 above it** | navy2 Marble | black slab through the altar | true |
| `AltarBowl` (Cylinder, 3.2 dia) | 3.2 dia, 0.46 thick | **floats 2.55 above the dais top 16.76** (16.76–17.22 range was empty; bowl was at 19.54) | navy3 Marble | dish in mid-air | false |
| `CrystalOrb` (Ball 1.5) | 1.5 dia = 0.27× R15 | **floats 0.88 above the bowl** | neon cyan `#00D4FF`, trans 0.05 | orb reads well; good accent | false |
| `AltarFlame_L/R` | 0.9 × 1.1 × 0.9 | **float 9.5 studs above the ground** at y 17.31 beside the sign anchor, not on the bowl | gold `#FFBE3C` on Neon (off the exact gold) | two stray yellow chips | false |
| `AltarSignAnchor` | — | **bare at y 30.2** (no plate, no posts, no frame) | none | `AltarSign` billboard floats on nothing | — |

**What a player sees:** a black blade through a floating bowl, two loose flame chips and an unreadable sign held by nothing.

### B4. Upgrade board — `Workspace.MapAdditions.Yard.Props.UpgradeBoardModel`, `SectionsV78.Stations.BoardFinial/B…`, `.../BoardSign/Label`

| Part | Size vs R15 | Anchor / surface | Palette / material | Legibility | Collide |
| --- | --- | --- | --- | --- | --- |
| `BoardPost` | 1.2 × 7.0 × 1.2 | **sunk 0.06 into the board pad 16.16** | navy2 | ok | true |
| `BoardScreen` | 6.2 × 5.5 × 0.16 | **0.58 off-axis from the post (x -261.42 vs -262) and overlaps the post** | navy1 `#051428` | screen taller than its content | false |
| `BoardFinial` | 1.4 × 0.6 × 1.4 | **floats above the screen top** (28.70 over 27.60) | gold `#FFBE3C` Neon (off gold) | stray yellow cap | false |
| `BoardSign` / `Label` | billboard 300 × 60 px | **anchor floats at y 29.4** | — | 300 px text plate on a 6.2 × 4.2 stud board: title tiny at phone distance | — |
| whole board | 6.2 × 11.9 (2.2× R15) | no frame, screen is a bare slab | SmoothPlastic | no edge, no trim | — |

**What a player sees:** an off-centre dark plaque on a post with a floating gold chip and a small text line.

### B5. Hatch pad — `Workspace.MapAdditions.PlotYard.Plot1..5.HatchPadCore / HatchPadRing_1..16 / HatchPadMark`

| Part | Size vs R15 | Anchor / surface | Palette / material | Legibility | Collide |
| --- | --- | --- | --- | --- | --- |
| `HatchPadCore` (Cylinder 9.6 dia) | 9.6 dia = 1.76× R15 | **0.01 air gap under the pad** (bottom 16.61 on pad 16.60) | neon blue, trans 0.88 | glows, reads | false |
| `HatchPadRing_1..16` (×16 per plot) | 2.61 long × 0.55, on r 5.70 | **sunk 0.005 into the pad and overlapping neighbours** (2.61 vs 2.435 arc) | silver `#FFBE3C`/`#1E90FF` mix | ring looks like a wobbly chain | false |
| `HatchPadMark` | 16.625 | already correct (documented contact) | cyan | good | false |
| hatch timing | — | hatch 30 s and pull 2.5 s at 7 studs are untouched | — | no countdown in world space | — |

**What a player sees:** a cyan disc with a broken silver ring; a pad, not a hatch.

### B6. Plot fences + dividers — `PlotYard.Plot1..5.PerfV81_FenceRail_PlotN_1..5 / FenceCap_*`, `PlotYard.DividerPath_1..4`

| Part | Size vs R15 | Anchor / surface | Palette / material | Legibility | Collide |
| --- | --- | --- | --- | --- | --- |
| `FenceRail` (×25) | 0.16 wide, 4.0 tall | **floats 0.73 above the pad top 16.60** | ice white `#F4F8FF` SmoothPlastic (off palette) | bright white rails on navy pad: loud, cheap | true |
| `FenceCap` (×25) | 0.28 | on rails after the rail move | `#00D4FF` SmoothPlastic (should glow) | caps read as paint | false |
| `BoardPost` / `BoardPostL` / `BoardPostR` / `BoardTop` (×5 plots) | board 9.5 × 4.2, board top 10.3 × 0.5 | **posts float 0.50 / 0.55 over the yard floor**; **`BoardTop` overlaps the board top edge by 0.05** (z-fight) | BoardTop blue `#1E90FF` on some plots, cyan on Plot 1 | board top flickers | true |
| `PlotDoormat` | 0.06 thick | on pad | off-palette grey | — | false |
| `DividerPath_1..4` (9 parts) | 0.30 wide | on pad | `#3D4E78` **off-palette** SmoothPlastic | grey-blue strips not in the palette | false |

**What a player sees:** white floating rails, posts hovering over the ground, a flickering board edge and grey dividers.

### B7. Zone gates + signs — `Workspace.MapAdditions.Gates.ZoneGate_1..6_*`, `Workspace.MapAdditions.Zones.ZoneLabel_p1..6` + `Signs.Label_ZoneLabel_p1..6`

| Part | Size vs R15 | Anchor / surface | Palette / material | Legibility | Collide |
| --- | --- | --- | --- | --- | --- |
| `PostL` / `PostR` (×12) | 3.0 × 26.0 | **sunk 0.10 in the gate road 16.20** | `#1C4A94` **off-palette** SmoothPlastic | ok | true |
| `TopBeam` (×6) | 168 × 1.8 × 2.8 | **overhangs the posts by 3.0 studs each side** (beam 168 vs post span 162) | navy1 `#051428` | ok | true |
| `Banner` (×6) | 160 × 11.0 × 1.4 at y 38.6 | **0.20 air gap under the beam** | navy1 | text on the banner readable at 20 studs, not at 60 | false |
| `GateXBeamGlow` (×6) | 156 × 0.35 × 0.50 at `z gz`, y 44.10 | **inside the beam solid** → invisible | neon cyan | no glow line | false |
| `SpeedReqAnchor` (×6) | anchor y 31 | **bare at y 31, no plate behind the Speed text** | — | 300 × 44 px Speed text floats in front of a 155.6-stud banner, tiny at phone distance | — |
| `ZoneLabel_p1..6` billboards | 27 × 10 studs at y 22 + 2.2 | **bare billboard: no plate, no posts, no frame**; sign 2.4× the R15 height floating at head height + 6 | white panel on nothing | long `NeedTag` text clips on a 0.53-wide text box | — |

**What a player sees:** dark gates whose banner and beam merge into the night sky, an invisible glow strip, floating Speed text and signs held up by air.

### B8. Spawn sign — `Workspace.MapAdditions.SectionsV78.SafeZone.SpawnFrame` (`SpawnFrame_PostNE/NW/SE/SW`, `BeamN/S`, `Header`, `V78SpanHeaderFront`)

| Part | Size vs R15 | Anchor / surface | Palette / material | Legibility | Collide |
| --- | --- | --- | --- | --- | --- |
| posts ×4, beams, `SpawnFrame_Header` | frame 14 × 9, header 14 × 1.8 at y 24.06 | **open on the east and west sides — the frame is two disconnected goal posts**; no trim | navy2 | header text gold `#FFBE3C` (off palette) | posts collide, beams don't |
| `SpawnFrame_BeamN/S` | 0.6 × 0.7 | on posts | navy2 | ok | false |

**What a player sees:** two goal posts with a loose board across the top; the spawn point has no readable frame.

---

## C. The three stages

### Stage 1 — proportion, anchor and surface alignment (zero parts added or removed)

**222 part edits, 0 adds, 0 removes, 0 script edits, 0 textures, 0 uploads.** Only `pos` (position with
rotation kept) and `size` are written. `check_qcstationsv81.luau` pins all 23 stage-1 defects and
verifies every base sits on its real ground.

| Family | Edits | What changes |
| --- | --- | --- |
| helper stand | 2 | `Board` seated on `CounterTop` (y 20.91, bottom 18.81); `HelperBeacon` pulled down onto the board (pos 42, 23.36, 690.9, size 7.4 × 0.7 × 0.5) |
| rebirth altar | 6 | `DaisStep1` becomes a flat 10-dia disc (size 0.60 × 10 × 10, 16.16–16.76); `AltarBowl` y 16.99 on dais top 16.76; `CrystalOrb` y 18.22 hovering 0.25 over bowl top 17.22; `AltarFlame_L/R` y 17.31 on the dais beside the bowl; `AltarSignAnchor` down from 30.2 to y 23.60 z 702.85 over the bowl |
| upgrade board | 4 | `BoardPost` bottom on pad 16.16 (y 19.66); `BoardScreen` centred on the post x -262, size 6.2 × 4.2 × 0.16, y 25.26 (bottom 23.16 on post top); `BoardFinial` y 27.83 on screen top 27.36; `BoardSign` anchor y 25.26, z 655.75 |
| plot yard (×5 plots) | 150 | `SideStripL/R` to y 16.75 inside the belt edge (z 677.27 / 672.23, x c+14.2, size 8.4 × 0.10 × 0.08); `RingInner` y 16.22 on 16.18 glow top; `FenceRail` y 17.55 bottom on pad 16.60; `BoardPost` y 20.35 on yard floor 16.10; `BoardPostL/R` y 19.20; `BoardTop` y 25.55 clear of the board; `HatchPadCore` y 16.62 on pad; `HatchPadRing_1..16` y 16.625, length 2.36 (no overlap, 0.07 joint) |
| gates (×6 gates) | 60 | posts y 29.20 bottom on road 16.20; caps y 42.70; orbs y 44.10; `TopBeam` 162 wide flush with posts; `Banner` 155.6 × 11 at y 38.80 touching the beam; `GateXBeamGlow` on the front face of the beam (pos -183.5, 44.36, gz+1.45, size 155.6 × 0.12 × 0.10); `SpeedReqAnchor` y 32.10 on the front of the gate at z gz+1.0 |

**34 audit defect rows** are checked: 21 by stage 1 (listed in stage 1 table), 13 by stage 2.

### Stage 2 — look: materials, colour, edge trim, glow, sign frames

**131 property edits + 66 added stock parts, 0 textures, 0 uploads, 0 asset ids, 0 scripts, +876
triangles.** Every added part is anchored, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`
and in the locked palette.

**Colour / material edits (131):** helper `Counter` → navy2, `CounterTop` → navy3; altar `AltarFlame_L/R`
→ gold `#F2B93B`; upgrade `BoardFinial` → gold; plot `FenceRail` → navy3 (25), `FenceCap` → Neon (25),
`BoardTop` → Neon on all plots (5), `PlotDoormat` → navy3 (5); `DividerPath_1..4` → navy3 (4); gate
`PostL/R` → navy3 (12).

**New parts (66):**

| Where | Count | Parts |
| --- | --- | --- |
| helper stand | 8 | 2 posts (0.4 × 7.55 from ground 16.16 to roof), roof 8.6 × 0.35 × 3.4 at 23.89, roof trim neon cyan 0.12, 4 board frame bars (`StandFrameL/R/Top/Bottom`, top bar Neon cyan) |
| rebirth altar | 5 | sign plate 8.8 × 5.0 at (72, 23.60, 703.35), 2 sign posts 0.4 × 4.94 to the dais, sign top frame 8.8 × 0.16 Neon cyan, plinth ring 11.0 dia × 0.10 Neon cyan at y 16.21 |
| upgrade board | 4 | screen frame bars L/R/Top/Bottom (`UpgradeFrame*`, top bar Neon cyan, 0.18 thick) |
| treadmill console (×5) | 10 | console post 0.45 × 2.4 × 0.9 at `[c+9.20, 17.30, 674.75]` on YardFloor 16.10, screen 0.08 × 0.5 × 0.78 Neon cyan at `[c+9.45, 18.00, 674.75]` |
| zone gate (×6) | 12 | Speed plate 15.0 × 2.4 × 0.30 navy2 at `[-183.5, 32.1, gz+0.75]`, top trim 155.6 × 0.12 × 0.10 Neon cyan at `[-183.5, 44.36, gz+1.45]` |
| zone signs (×6) | 24 | `QcS2_ZoneSignPlate_N` 27.4 × 10.4 × 0.4 navy2 at `[-183.5, 24.2, gateZ-75.65]`, `QcS2_ZoneSignPostL/R_N` 0.6 × 7.98 × 0.6 on the zone road 16.22, `QcS2_ZoneSignTopBar_N` 27.4 × 0.16 × 0.5 Neon cyan; all parented to `Workspace.MapAdditions.Zones` |
| spawn sign | 3 | `QcS2_SpawnRailE/W` 0.7 × 0.5 × 13.0 closing the east and west sides at y 23.41, `QcS2_SpawnHeaderGlow` 14.0 × 0.10 × 0.7 Neon cyan on the header top 25.01 |

Stage 2 property edits touch 6 families: plot_yard 110, gates 12, plot_dividers 4, helper_stand 2,
rebirth_altar 2, upgrade_board 1.

### Stage 3 — stretch goal (planned only, not built or applied by this pass)

`SPEC.stage3` (`qcstations_v81.json`) holds the plan: text and icon polish on the boards and signs,
then part merges that lower the count. Text edits planned: spawn header title + bar from gold
`#ffbe3c` to cyan `#00d4ff`; `UpgradeBoardModel/BoardSign/Label` billboard from 300 × 60 px to
`UDim2.fromScale(5.2, 0.95)` studs with TextSize/Tracking on the 6.2 × 4.2 screen;
`ZoneGate_*/SpeedReqAnchor/Label` 300 × 44 px to `UDim2.fromScale(13.0, 1.8)` matching the 15 × 2.4
plate; `Label_ZoneLabel_p*/Window/NeedTag` shortened to a `"100 SPEED"` style line (its box is 0.53
wide and clips long text at 27 studs); `AltarSignAnchor/AltarSign/Window/Sub` 0.92 × 0.36 → 0.92 × 0.30.
Merge candidates that lower the part count come from the same plan (frame bars merged into single
plates on the static signs). No script, no GUI asset and no texture is part of stage 3 either.

---

## D. Budget proof

| Measure | Before | After stage 1 | After stage 1+2 | Cap | Headroom left |
| --- | --- | --- | --- | --- | --- |
| Workspace parts | 1,926 | 1,926 (0 added, 0 removed) | **1,992** (+66) | 3,000 | 1,008 |
| Total parts (workspace + 893 runtime) | 2,819 | 2,819 | **2,885** | 3,000 | 115 |
| Draw-call proxies | 2,830 | 2,830 | **2,896** | 3,000 | **104** |
| Textures added | — | 0 | 0 | — | — |
| Asset ids added / removed | — | 0 | 0 | — | — |
| Uploads | — | 0 | 0 | — | — |
| Scripts changed | — | 0 | 0 | — | — |
| New triangles | — | 0 | +876 (1 Cylinder plate ring + 65 Blocks) | — | — |
| GUI draw calls | 61 SurfaceGui, 24 BillboardGui, 12 Image | unchanged | unchanged | — | — |

The check proves it on the applied place: proxies 2,896 of 3,000, parts 1,992 workspace / 2,885 total,
`only class change is Part +66`, `0 asset id added or removed`, `0 new textures`, `0 script sources
changed`, `PlotMachineLogic.Layout unchanged`, `GameConfig source and Version 0.102.0 unchanged`.
The 170 proxies the brief granted minus 66 = **104 proxies left**. No textured part is added, so no
proxy is spent on textures.

If the 66 adds are not wanted: `apply_qcstationsv81.luau --stage 1 --apply` alone leaves the place at
**1,926 / 2,819 / 2,830** with zero new parts and all 23 stage-1 alignment fixes in.

---

## E. Commands, change count, rollback manifest

**Change count: 419** = 222 stage 1 part edits + 131 stage 2 property edits + 66 stage 2 new parts.
Dry run prints `changes      : 419 (222 stage 1 part edits, 131 stage 2 property edits, 66 new parts)`
and writes nothing. A second `--apply` prints `already applied (V81-QC-S2): markers ... No changes
written` and the file bytes do not change.

**Rollback manifest: `devtools/qcstationsv81/rollback_qcstationsv81.json`** — format
`{version: "V81-QC-S2", marker: "QcStationsV81", markerS2: "QcStationsV81S2",
gameConfigVersionAtApply: "0.102.0", parts: [308 snapshots], scripts: {}, adds: [66 paths]}`. The apply
script writes the same manifest to `<place dir>/<place>.rollback_qcstationsv81.json` (default
`devtools/qcstationsv81/rollback_qcstationsv81.json` for `Place1.rbxl`) and merges earlier manifests,
so a separate stage 1 apply followed by a stage 2 apply rolls back in one command. Rollback restores
every snapshot field, removes the 66 added parts, clears both markers and returns the workspace to
1,926 parts; stage 1 positions come back within 0.01 stud (stored float32 rounding, see F).

### Publisher commands (run from the repo root, after pulling `main`)

```bash
# 0. dry run - prints 419 changes, writes nothing
lune run devtools/qcstationsv81/apply_qcstationsv81.luau

# 1. apply on the place (writes Place1.rbxl and the rollback manifest)
lune run devtools/qcstationsv81/apply_qcstationsv81.luau --apply

# 2. check - must end with PASS (27 passed, 0 failed, state=applied)
lune run devtools/qcstationsv81/check_qcstationsv81.luau
lune run devtools/qcstationsv81/check_qcstationsv81.luau --report devtools/qcstationsv81/check_report.txt

# 3. rollback if needed (restores 1,926 parts, clears both markers)
lune run devtools/qcstationsv81/apply_qcstationsv81.luau --rollback devtools/qcstationsv81/rollback_qcstationsv81.json --apply

# optional review path: stage 1 alone, look, then stage 2
lune run devtools/qcstationsv81/apply_qcstationsv81.luau --stage 1 --apply
lune run devtools/qcstationsv81/check_qcstationsv81.luau --report devtools/qcstationsv81/check_report.txt   # PASS, state=stage1
lune run devtools/qcstationsv81/apply_qcstationsv81.luau --stage 2 --apply
lune run devtools/qcstationsv81/check_qcstationsv81.luau --report devtools/qcstationsv81/check_report.txt   # PASS (27/0, state=applied)

# a custom place file: add --place <path> to every command above
```

### After the publisher applies — pins to move (publisher chat only)

The repo place is pending, so all existing tests pin the pre-pass numbers. After `--apply` the
publisher must move these pins to the applied numbers (workspace **1,992**, total **2,885**, proxies
**2,896**) and re-extract the place:

| File | Line | Pin now | Pin after |
| --- | --- | --- | --- |
| `devtools/tests/terrain_v78_tests.luau` | 18, 90, 595 | `WORKSPACE_AFTER = 1926`, title `Workspace 1926 parts, total 2819` | 1992 / 2885 |
| `devtools/tests/sectionsv78_tests.luau` | 719–721 | 1926 / 2819 / 2830 | 1992 / 2885 / 2896 |
| `devtools/tests/zonedressv80_tests.luau` | 500–502 | 1926 / 2819 / 2830 | 1992 / 2885 / 2896 |
| `devtools/tests/qcterrainv81s2_tests.luau` | 403–407 | 1926 / 2819 / 2830 (+9 worst case) | 1992 / 2885 / 2896 (+9 = 2905) |
| `devtools/tests/qcstationsv81_tests.luau` | 110–118 | `budget.before` 1926 / 2819 / 2830 and `stage1Diff` pending 222 (branches on place state) | already branches on pending / applied |
| `devtools/tests/qcstationsv81_s2_tests.luau` | 380 | repo-place colour check only when the repo place is pending | already branches |

`docs/PERF_HEADROOM_V81.md` and other docs quoting 1,926 / 2,819 / 2,830 also need the new numbers if
the publisher re-baselines the budget docs. This pass updates no existing test or doc.

### Proof this pass ran

- `cd devtools && ./verify.sh` on the branch: **OVERALL PASS**, every existing Lune test green and the
  two new files (`qcstationsv81_tests.luau` 18 passed, `qcstationsv81_s2_tests.luau` 13 passed) green.
- Failing-first: both new files fail on the base commit (missing spec, tools, docs, renders, pins);
  the defect rows in the check fail on the pending place and pass after `--apply`.
- Cycle proven in the tests on `/tmp` copies: pending check **PASS (20 passed, 0 failed, state=pending)**
  → dry run 419 changes, sha256 unchanged → `--apply` 1,926 → 1,992 parts, manifest 308 snapshots / 66
  adds / 0 scripts → applied check **PASS (27 passed, 0 failed, state=applied)**, contacts 308/308 →
  second `--apply` "No changes written", sha256 unchanged → `--rollback` back to 1,926, both markers
  cleared, pending check PASS 20/0 again.
- Split path proven: `--stage 1 --apply` = 222 changes, 1,926 parts, check PASS state=stage1 →
  `--stage 2 --apply` = 197 changes (131 + 66), 1,992 parts, check PASS 27/0 applied.
- Rollback byte note: the rolled-back place is not byte-identical to the original because stored
  float32 `Size` values re-serialise with 1e-5 rounding; every semantic field matches and positions
  are within 0.01 stud (tests use tolerance, not sha256).
- Renders: `promo/qcstations_v81/` (software renders, before/after, contact sheet, reference sheet).
  Reference sheet: `promo/qcstations_v81/reference_sheet.png` + `.md`. Renders are software box
  proxies, not Roblox Studio screenshots.

---

## F. Phone check list (after the publisher applies and the build is live)

Do this on the phone in one session. Walk up to each station, stand about two R15 heights (11 studs)
away, and look at what is named. Nothing here needs Studio.

| # | Stand next to | Look for | Likely wrong if |
| --- | --- | --- | --- |
| 1 | Helper stand counter (south side, faces the plot) | Board sits on the counter top, roof above, frame lines around the Board, cyan roof line, no loose light bar | Board edge still shows a 1-pixel gap or the beacon bar floats above the roof |
| 2 | Treadmill, side view | Belt edge strip is visible **on top of** the deck along both long sides, not under it; two Speed rings read as rings with the inner disc below the glow (no flicker); a small console post with a cyan screen at the belt head | strip still hidden, rings flicker, console post sits on the wrong side or in the belt |
| 3 | Plot 1 treadmill, stand in the ring | Ring is centred on the ring pad; the machine reads as treadmill + console, not a slab | console screen faces away from the runner |
| 4 | Rebirth altar + sign | Flat round dais on the plaza (no blade), bowl on the dais, orb floating just above the bowl, two gold flames on the dais, sign plate on two posts with a cyan top frame | bowl hovers, orb sits inside the bowl, or the sign plate hides the `AltarSign` text |
| 5 | Upgrade board | Screen centred on the post, frame bars around it, gold finial touching the screen top, text plate inside the screen | text plate spills outside the frame or the screen still hangs off-axis |
| 6 | Hatch pad | Solid cyan disc, ring segments form a clean ring with small even joints, no silver overlap | ring segments zig-zag or sink into the pad |
| 7 | Plot fence corner + divider path | Rails stand on the pad (no air under them), caps glow cyan, board posts reach the ground, board top edge does not flicker, dividers are the same navy as the rails | white or grey rails remain, board top flickers while moving |
| 8 | Zone 1 gate (from 20 studs back, then 5) | Posts stand on the road, beam ends flush with the outer post faces, banner touches the beam, a cyan line runs along the front of the beam, Speed text sits on a small plate under the banner | beam still pokes out past the posts, glow line is invisible, Speed text floats on the banner |
| 9 | Zone 1 sign (at the road before the gate) | Billboards sit on a navy plate with two posts to the road and a cyan top bar; zone name, manhwa title and Speed need are inside the plate | text spills over the plate edge or the plate hides the text |
| 10 | Spawn point, from the plaza side | Four posts, closed east and west sides, header bar with cyan glow line across the top, spawn title readable | the frame still reads as two open goal posts |

**The one thing most likely to still read wrong at phone distance:** the **zone sign and gate text
sizes**. Stage 1+2 give the signs a proper plate, frame, posts and glow, but the billboard text sizes
(`Label_ZoneLabel_pN` 27 × 10 studs with the long `NeedTag`, the 300 × 44 px Speed text, the 300 × 60
px upgrade-board label) are **not** changed by this pass — they are stage 3 text polish. At phone
distance the zone signs will look clean but the Speed-need line on them and the Speed text at the gate
can still clip or read small. Everything else in this list is geometry and colour and should read
right at 10–20 studs.

If one item fails on the phone, note the station number and send it back; stages 1 and 2 can be rolled
back with one command and re-applied after a fix.

---

## G. Files delivered

| Path | What it is |
| --- | --- |
| `docs/QC_STATIONS_V81.md` | this audit, plan and publisher kit |
| `devtools/qcstationsv81/audit_qcstationsv81.luau`, `audit_v81.json` | read-only audit dump |
| `devtools/qcstationsv81/build_qcstationsv81.py`, `qcstations_v81.json` | spec builder + spec (stage 1: 222 edits; stage 2: 131 edits + 66 adds; stage 3 plan) |
| `devtools/qcstationsv81/QcStationsV81.luau` | pure module shared by apply and check |
| `devtools/qcstationsv81/apply_qcstationsv81.luau` | dry run / `--apply` / `--stage` / `--rollback` |
| `devtools/qcstationsv81/check_qcstationsv81.luau`, `check_report.txt` | PASS/FAIL check (applied report: 27 passed, 0 failed) |
| `devtools/qcstationsv81/rollback_qcstationsv81.json` | rollback manifest (308 snapshots, 66 adds, 0 scripts) |
| `devtools/qcstationsv81/export_station_scene.luau`, `render_qcstations_v81.py`, `compose_qcstations_v81.py`, `scene_before.json`, `scene_after.json`, `render_metrics.json`, `render_report.json` | render pipeline |
| `devtools/tests/qcstationsv81_tests.luau`, `devtools/tests/qcstationsv81_s2_tests.luau` | failing-first Lune tests (18 + 13) |
| `promo/qcstations_v81/` | reference sheet, contact sheet, 16 before/after frames, README |
| `devtools/verify.mjs` | both new test files registered after `qchelpersv81_s2_tests.luau` |

No `.github` file is added. No `.env`, `bin/`, `publish.mjs`, `Place1.rbxl` backup or `node_modules`
is part of the change.

---

## H. Stage 3 - sign and board text size polish + anchor absorption (built, ready, NOT applied)

Stage 3 is designed on top of **0.103.0 (Roblox v98)**, stages 1 + 2 applied. It is **not** applied to
`Place1.rbxl` here and nothing is published: the publisher chat applies it with `--stage 3`.
Marker: `QcStationsV81S3 = "V81-QC-S3"` on `ReplicatedStorage`.

### H.1 Phone legibility model (one model, three places)

`stage3_v81.py`, `QcStationsV81.luau` and `check_qcstationsv81.luau` compute the same numbers:

| Constant | Value | Why |
| --- | --- | --- |
| stand | **11 studs** in front of the sign face | two R15 heights away, the phone check distance |
| eye | ground + 5.0 studs | R15 eye height |
| viewport | 390 pt tall landscape phone, DPR 3 | offset pixels are device pixels: 1 pt = 3 px |
| FOV | 70 deg vertical | Roblox default camera |
| cap height | 0.70 em | Montserrat SemiBold caps |
| advance | 0.70 em per char (space included) | conservative uppercase width |
| line height | 1.05 em | Roblox single-line box |
| thresholds | 16 pt primary (titles, zone names, speed need), 12 pt secondary (tags, sub lines, rows, footer) | readable on a phone without leaning in |
| margins | billboard >= 0.20 studs inside its plate; every text box >= 0.10 studs inside its plate / face | no text runs off its plate |

Runtime note: PropClient V82 `decorateSigns` adds a chip tile to every zone sign Window and gate
banner Window and moves `ZoneTag` to x 0.17 / width 0.34; the gate speed prompt chip moves the label
28 px left and shrinks it 40 px. Stage 3 lays the saved `ZoneTag` boxes at 0.17 / 0.34 and the model
charges the gate speed label the same trim, so the phone numbers match what the runtime shows.

### H.2 What stage 3 changes: 147 edits

- **32 part edits** (position / size only): gate speed plates 15.0 -> 17.6 wide; zone sign plates
  27.4 x 10.4 -> 29.0 x 11.2 + top bars follow; altar sign plate 8.8 x 5.0 -> 11.2 x 6.0 + frame
  top follows; spawn header 14.0 x 1.8 -> 14.0 x 2.6 + glow follows; helper board 7.4 x 4.2 ->
  12.6 x 5.4 with beacon, roof, roof trim, posts (8.75 tall from the plaza to the roof), frame legs
  (8.05 tall to the ground) and frame bars following.
- **103 GUI edits** (Size, Position, StudsOffset, StudsOffsetWorldSpace, Adornee, Parent,
  TextWrapped, TextColor3, BackgroundColor3): 6 gate speed billboards 300 x 44 px -> 16.4 x 2.0
  studs (parent + adornee moved to the plate); 6 gate banners tag rows; 6 zone billboards
  27 x 10 -> 28.0 x 10.4 studs with 4 rows each; altar billboard 8.0 x 4.2 -> 10.4 x 5.2 studs and
  the sub line wraps to two lines; upgrade label 300 x 60 px -> 5.6 x 2.8 studs; spawn header
  SAFE ZONE and SPAWN PLAZA stacked (upper / lower line), bar + SAFE ZONE recoloured from
  off-palette gold `#ffbe3c` to cyan `#00d4ff`; helper board title / rows / footer laid out for the
  12.6 x 5.4 board, footer wraps to two lines. Front and Back faces always edited as a pair.
- **12 anchor parts removed**: 6 `Gates.*.SpeedReqAnchor` and 6 `Zones.ZoneLabel_pN` invisible
  1 x 1 x 1 billboard anchors, after their billboards hang off the plates. `AltarSignAnchor` stays
  (PropServer reads it) and `BoardSign` stays (it holds the upgrade label).
- **0 parts added, 0 textures, 0 asset ids, 0 scripts, 0 mesh uploads, 0 Text changes.** The
  words are locked: the check compares all 265 `TextLabel` / `TextButton` strings against the
  pre-pass baseline.

### H.3 Legibility before -> after (64 measured lines: 21 below before, 0 after)

| Where | Lines | Below before | Below after | Example (before -> after pt) |
| --- | --- | --- | --- | --- |
| 6 zone gates (speed + banner) | 24 | 6 (speed) | 0 | `NEEDS 100 SPEED` 5.8 -> 18.8; `Open to all` 7.9 -> 24.0; banner title 59.7, banner rows 27.6 |
| 6 zone signs | 24 | 0 | 0 | title 26.4 -> 27.3; need tag 32.9 -> 27.6 (now clear of the runtime chip); sub 32.1 -> 21.0 (title stays the largest line); zone tag 33.7 -> 40.0 |
| Rebirth altar sign | 2 | 2 | 0 | `REBIRTH ALTAR` 14.2 -> 18.3; sub 5.4 -> 13.3 (2 lines) |
| Upgrade board | 1 | 1 | 0 | `UPGRADE BOARD` 7.7 -> 22.1 (2 lines) |
| Spawn sign header | 2 | 1 | 0 | `SAFE ZONE` 16.0 -> 17.9 (was below 16 on the shared row width); `SPAWN PLAZA` 15.0 -> 16.5 (stacked, both cyan) |
| Helper stand board | 11 | 11 | 0 | title 10.0 -> 17.1; rows 6.4-10.3 -> 12.3-12.8; footer 4.4 -> 12.3 (2 lines) |

The full 64-row table is in `promo/qcstations_v81/stage3/README.md`. The check rebuilds a 0.103.0
copy from the stage 3 rollback manifest and shows 21 of 64 lines below threshold there against 0 on
the applied place (`phone legibility 64/64 ... 0 below; weakest helper.Footer at 12.3 pt vs need 12`).

### H.4 Budget and part merges

| | workspace parts | total parts | draw-call proxies of 3,000 |
| --- | --- | --- | --- |
| stage 2 (0.103.0, live) | 1,992 | 2,885 | 2,896 |
| after stage 3 | **1,980** (-12) | **2,873** (-12) | **2,896** (unchanged) |

Current place pins after Guardian Nests Stage 3 (0.107.0): stage 2 base workspace 1,987, total 2,880, proxies 2,892; stage 3 applied workspace 1,975, total 2,868, proxies 2,892 (the Guardian pass hands back 5 workspace parts, one per zone, and adds the safe-room board).

Stage 3 never grows the count. The 12 removed anchors are invisible (`Transparency = 1`), so they
were never counted as draw-call proxies; the proxy count stays at 2,896 of 3,000 (104 left) and
the part room grows to 1,015 + 12.

Stock-part merge scan: **0** stock Box merges found in the station / sign families. A stock `Part`
merge is only invisible when two Block parts share the same cross-section and touch face-to-face
with the same colour, material and transparency; no such pair exists. The 14 transparent anchor
parts were the only remaining mergeable stock parts: 12 are absorbed here, 2 are kept (see H.2).

Optional mesh-upload follow-ups (listed separately, **not applied**; each needs a mesh upload):

| ID | Merge | Parts | Saves | Triangles (before -> after) | Upload |
| --- | --- | --- | --- | --- | --- |
| M1 | Plot hatch pad ring: 16 rotated segments per plot -> 1 ring MeshPart (5 plots) | 80 -> 5 | 75 | 960 -> 1,920 (**384 tris** per plot, 48 segments x 4 faces x 2) | 1 ring mesh |
| M2 | Plot floor grid lines: 14 strips per plot -> 1 grid MeshPart (5 plots) | 70 -> 5 | 65 | 840 -> 840 (168 tris per plot) | 1 grid mesh |
| M3 | Zone sign backing: plate + 2 posts -> 1 plate-with-legs MeshPart (6 signs) | 18 -> 6 | 12 | 216 -> 192 (~32 tris each) | 1 mesh |
| M4 | Spawn frame: 9 navy parts -> 1 frame MeshPart | 9 -> 1 | 8 | 108 -> 64 | 1 mesh |
| M5 | Zone gate navy shell: Banner + TopBeam + 2 caps -> 1 shell MeshPart (6 gates) | 24 -> 6 | 18 | 288 -> 216 (~36 tris each) | 1 mesh |

Total optional saving: 178 parts if all five are done later. M4 and M5 must keep `CanCollide` on
the parts that have it today (posts, beams, banner).

### H.5 Publisher commands (stage 3)

Stage 3 is opt in: `--stage all` stays stages 1 + 2 so the 0.103.0 tests keep their meaning.

```bash
# 1. dry run (after stages 1 + 2 are applied): expects 147 changes
cd devtools && lune run qcstationsv81/apply_qcstationsv81.luau --stage 3

# 2. apply: writes Place1.rbxl + rollback_stage3_qcstationsv81.json (32 part snapshots, 103 GUI anchors, 12 removed anchors)
cd devtools && lune run qcstationsv81/apply_qcstationsv81.luau --stage 3 --apply

# 3. check: expects PASS (33 passed, 0 failed, state=stage3)
cd devtools && lune run qcstationsv81/check_qcstationsv81.luau

# 4. rollback stage 3 only (back to state=applied, 1,992 parts, 0.103.0 check 27/0)
cd devtools && lune run qcstationsv81/apply_qcstationsv81.luau --rollback devtools/qcstationsv81/rollback_stage3_qcstationsv81.json --apply
```

The stage 3 manifest is separate: rolling back stage 3 never touches stages 1 + 2 and clears only
`QcStationsV81S3`. While stage 3 is applied the old `rollback_qcstationsv81.json` is refused
("stage 3 is applied: roll back with rollback_stage3_qcstationsv81.json first"). Stage 3 needs
`state = applied`; on a pending or stage-1 place it refuses to run. `GameConfig.Version` stays
**0.103.0**; no release bump is made by these tools.

After the publisher applies stage 3 to `Place1.rbxl` and re-syncs the repo place, move these pins:
`qcstationsv81_tests` and `qcstationsv81_s2_tests` roll their copies back with the stage 1+2
manifest before re-applying (roll back stage 3 first on the copy), `check_report.txt` should become
the `state=stage3` report, and `stage3.status` wording can drop "planned only".

### H.6 Renders (phone camera height and distance)

`promo/qcstations_v81/stage3/`: 8 views x before / after (gate 1 and gate 2 speed plates, zone 1
and zone 2 signs, altar sign, upgrade board, spawn header, helper board), `contact_sheet.png` and
`README.md`. Camera for every frame: eye at ground + 5.0 studs, 11 studs horizontally in front of
the sign face, FOV 70, 390 pt phone viewport; both frames of a pair use the same camera and the
real place geometry from `export_stage3_scene.luau`; text is drawn at the projected phone size.
Software renders (Pillow), not Roblox Studio screenshots.

### H.7 Phone list for the sign text (stage 3)

Stand 11 studs back on the phone and read each line; nothing should clip or touch a plate edge.

1. Zone gate 1 and 2 speed plates: `Open to all` / `NEEDS 100 SPEED` - big white caps on the navy
   plate under the banner, no longer a thin strip.
2. Zone gate banner: zone name and `OPEN TO ALL` / `NEEDS 100 SPEED` tags clear the runtime chip.
3. Zone 1-6 signs: zone tag top-left, need tag top-right, title and sub inside the larger plate.
4. Rebirth altar sign: `REBIRTH ALTAR` with the two-line `NEEDS 1,000 SPEED / +25% INCOME` sub.
5. Upgrade board: `UPGRADE / BOARD` on two lines inside the screen.
6. Spawn header: `SAFE ZONE` over `SPAWN PLAZA`, both cyan.
7. Helper stand board: `STUDIO ASSISTANTS`, three rows with name / price / income columns, and the
   two-line `Walk up and press E to / hire or upgrade.` footer.

### H.8 Files added for stage 3

| Path | What it is |
| --- | --- |
| `devtools/qcstationsv81/audit_v81_s3.json` | read-only dump of the 0.103.0 place (177 parts, 30 GUI roots) for stage 3 |
| `devtools/qcstationsv81/stage3_v81.py` | stage 3 plan builder (imported by `build_qcstationsv81.py`) |
| `devtools/qcstationsv81/rollback_stage3_qcstationsv81.json` | stage 3 rollback manifest (32 parts, 103 GUI anchors, 12 removed anchors, 0 adds, 0 scripts) |
| `devtools/qcstationsv81/check_report_stage3.txt` | stage 3 check report (`PASS (33 passed, 0 failed, state=stage3)`) |
| `devtools/qcstationsv81/export_stage3_scene.luau`, `render_stage3_v81.py`, `stage3_scene_before.json`, `stage3_scene_after.json`, `render_report_stage3.json` | stage 3 render pipeline |
| `devtools/tests/qcstationsv81_s3_tests.luau` | failing-first stage 3 tests (14 tests), registered in `devtools/verify.mjs` |
| `promo/qcstations_v81/stage3/` | 16 frames, `contact_sheet.png`, `README.md` |
