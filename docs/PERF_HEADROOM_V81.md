# Performance Headroom Pass V81 (0.87.0)

Models and design pass for **Steal a Manhwa Pack**. Pass label: **0.87.0**, the next free `0.0.0` label
after main's **0.86.0** (New Trees). Baseline place: `Place1.rbxl` on main when this pass was written.
This document, `devtools/perfv81/`, `devtools/tests/perfv81_tests.luau` and `promo/perfv81/` are the
whole pass. `Place1.rbxl`, `publish.mjs`, `bin/` and `.env` are not changed by this pass. The publisher
applies it.

Baseline note: the brief described the live build as 0.83.0 (Roblox v78). While this pass was written,
other chats moved main through 0.84.0 (Roblox v79, Economy Stations), which replaced the RebirthAltar
and UpgradeBoardModel fallbacks with smaller models, and 0.86.0 (New Trees), which replaced the old
Yard.Trees palms (and their PalmNut triples) with QC tree models. This pass is built and verified against
the current main place (0.86.0: 2,071 workspace parts, 2,964 partsTotal, 2,975 draw-call proxies,
118 asset ids) and uses the next free label, 0.87.0. Against the older 0.83.0 numbers the same diff
frees 178 parts / 180 proxies.

## Why this pass exists

The build is almost out of budget. At 0.86.0 on main (`Place1.rbxl`, read-only audit):

| Metric | Before (0.86.0) | Cap | Headroom now |
|---|---:|---:|---:|
| Workspace BaseParts | 2,071 | - | - |
| Runtime template parts (`PropServer`, `PerfV67` formula) | 893 | - | - |
| **partsTotal** | **2,964** | 3,000 | **36** |
| **drawCallProxies** | **2,975** | 3,000 | **25** |
| Worst guardian proxy | about 2,979 | 3,000 | about 21 |
| Unique asset ids (place + scripts) | 118 | - | - |

No more detail can ship until this frees room. The owner plays on a phone, so every saved part and every
saved proxy is also less per-frame work on a mobile GPU.

Result of stages 1 + 2 (applied to a copy of `Place1.rbxl` and checked):

| Metric | Before | After | Freed |
|---|---:|---:|---:|
| Workspace BaseParts | 2,071 | 1,908 | **163** |
| partsTotal | 2,964 | 2,801 | **163** (margin 199) |
| drawCallProxies | 2,975 | 2,812 | **163** (margin 188) |
| Asset ids | 118 | 118 | 0 added, 0 removed |

Target was at least 150 parts and 150 proxies. Delivered: **163 parts and 163 proxies**.
Asset ids: 0 added, 0 removed. Nothing moved (23/23 checks passed).

## Locked rules (this pass keeps all of them)

- Standard **R15** rigs only. No rig, `Humanoid`, `Animator`, or script is added, removed or edited.
- **Real manhwa titles as plain text** (`TextLabel`), no new image titles or logos.
- **Free packs only**. No new asset ids, no new uploads, no MeshPart/Texture/Decal/Image added.
- **No PvP** systems in this pass.
- Version labels in `0.0.0` form. Pass version **0.87.0**; the place stays at 0.86.0 until the publisher applies.
- **Navy glass palette unchanged**: no colour, material, transparency or light is changed on kept parts.
- **Never change a part a script or a touch handler points at by name.** All such names are listed and skipped.
- `Place1.rbxl`, `publish.mjs` and the live place are not touched. Stages 1 + 2 wait for the publisher.

## Audit (read-only)

Tooling: `devtools/perfv81/audit_parts.luau` (read only, no writes to the place).

```bash
lune run devtools/perfv81/audit_parts.luau
```

Outputs (checked in):

- `devtools/perfv81/audit_parts.txt`: one row per BasePart (2,071 rows + header + totals), sorted by draw-call
  cost, with `vis`, `gui`, `cost`, class, shape, material, colour, transparency, parent path, flags
  (`NAME-REF`, `CHILD`, `ANCHOR`, `RUNTIME-REPLACED`, merge/delete proposal) and the reason for any skip.
- `devtools/perfv81/audit_report.txt`: the summary below, the biggest 40, invisible classes, merge and delete
  proposals, skipped reasons, and the projection.

**Draw-call cost** = `1` for each visible BasePart (`Transparency < 1`, terrain excluded) plus `1` per GUI /
light / texture proxy on it. `audit_parts.luau` counts `SurfaceGui`, `BillboardGui`, `Decal`, `Texture`,
`PointLight`, `SpotLight` children as GUI cost.

Cost distribution: 1,990 parts at cost ≥ 1, 81 parts at cost 0 (invisible base), 54 GUI-bearing parts;
61 `SurfaceGui`, 24 `BillboardGui`, 12 images in Workspace. Visible parts by material: `SmoothPlastic`
1,176, `Neon` 720, `Slate` 63, `Marble` 17; 188 distinct colours; 1,792 Block, 114 Cylinder, 70 Ball;
540 with `Transparency > 0`.

### Biggest 40 by draw-call cost

Full detail with size, position and flags is in `audit_report.txt`. `NAME-REF` = a script or touch handler
names this part; it is never merged or deleted.

| # | Cost | Vis | GUI | Path | Note |
|---:|---:|---:|---:|---|---|
| 1-6 | 5 | 1 | 4 | `BuriedCards.BuriedCard_p1..p6` | 4 GUI proxies each; candidate stage 3 |
| 7-12 | 3 | 1 | 2 | `Gates.ZoneGate_1..6.Banner` | `NAME-REF`; stage 3 GUI trim only |
| 13 | 3 | 1 | 2 | `HelperStand.Board` | `NAME-REF`; kept |
| 14-18 | 3 | 1 | 2 | `PlotYard.Plot1..5.Board` | `NAME-REF`; kept |
| 19-20 | 3 | 1 | 2 | `SectionsV78.SafeZone.GuardianGantry_Header`, `SpawnFrame_Header` | stage 3 candidate |
| 21-22 | 2 | 1 | 1 | `LaneProps.ManhwaStall_1/2.BackPanel` | `NAME-REF`; skipped |
| 23-27 | 2 | 1 | 1 | `SectionsV78.PlotRow.PlotGates.PlotGate_1..5_ArchBeam` | stage 3 candidate |
| 28 | 2 | 1 | 1 | `PlotRowGantry_Header` | stage 3 candidate |
| 29 | 2 | 1 | 1 | `SocialBoardDress.SocialHeader` | stage 3 candidate |
| 30 | 2 | 1 | 1 | `ZoneGateway.ZoneGateway_Header` | stage 3 candidate |
| 31 | 2 | 1 | 1 | `Stations.ServicePortal.ServicePortal_Header` | stage 3 candidate |
| 32 | 2 | 1 | 1 | `Stations.SummonPads.SummonBoard` | stage 3 candidate |
| 33 | 2 | 1 | 1 | `Stations.TrailsStop.TrailsStop` | stage 3 candidate |
| 34 | 2 | 1 | 1 | `SocialBoard.BoardScreen` | `NAME-REF`; kept |
| 35-40 | 2 | 1 | 1 | `Yard.TitleBanners.TitleBanner_1..6` | stage 3 candidate |

Top part cost is 5, so no single part is a silver bullet: the headroom comes from many small static merges
(stage 1) and from parts the client never sees because the server replaces the model at start (stage 2).

### Invisible from every player angle

1. **Runtime-replaced fallback models (stage 2 takes these).** `PropServer` destroys the authored model on
   server start and spawns a free pack model in its place, so a joining client never renders these authored
   parts. Full proof: `devtools/extracted/ServerScriptService.PropServer.luau`
   (`replaceAltar`, `replacePlotTreadmills`, `replaceUpgradeBoard`, `replaceHelperStand`, `placeLaneProps`).

   | Model | Authored parts | Delete | Keep (anchor / prompt / reference) |
   |---|---:|---:|---|
   | `RebirthAltar` | 22 | 18 | `DaisStep1`, `CrystalOrb`, `AltarSignAnchor`, `AltarBowl` |
   | Per-plot `Treadmill` (×5) | 90 | 40 | `TreadmillDeck`, `PlateAnchor`, `SideStripL/R`, `SpeedLine1..6`, prompts |
   | `Yard.Props.UpgradeBoardModel` | 11 | 8 | `BoardPost`, `BoardScreen`; skip `BoardSign` (GUI child) |
   | `HelperStand` | 13 | 10 | `Counter`, `Board`, `CounterTop` |

   Plot-Yard `PlotYard.PlotN` anchors and prompts are not touched.
2. **Invisible base (`Transparency >= 1`)**: 81 parts at cost 0 (part of the workspace count but not a
   proxy). Most carry a `Texture`, `SurfaceGui`, `BillboardGui`, `PointLight` or anchor role; they stay.
3. **Buried in another opaque part**: 2 parts, `Yard.Paths.SpawnPlazaBorder_N` (inside
   `ServicePlazaBorder_N`) and `ZoneDressV80.Zone_p5.TomeStack` (inside `RunWall_9`). Both stay: tiny saving
   (2 parts), and `zonedressv80` tests pin `TomeStack`.
4. **Runtime-replaced lane props that are skipped**: `LaneProps.LampPost_1..6` (30 parts, child names
   `LampArm`/`LampBase`/`LampHead_L`/`LampHead_R`/`Post` are named in `PropManifest`) and
   `LaneProps.ManhwaStall_1..2` (18 parts, `BackPanel`/`CounterBase`/`CounterTop`/`RoofRidge` named). The rule
   says skip anything named by a script, so these 48 parts stay until a follow-up proves the name match is
   only the pack model's own child names and not a reference to the authored fallback.

### Skipped because of name references or children (108 records, listed in `audit_parts.txt`)

- 48 runtime-replaced lane prop parts (30 lamp-post + 18 manhwa-stall) with child names that also appear in scripts.
- 27 kept anchors/prompts/reference parts.
- 32 parts whose name is referenced by a script.
- 1 part with a child instance (`BillboardGui:Label` on `UpgradeBoardModel.BoardSign`).

No merge or delete in stages 1 + 2 touches any of these names.

---

# Stage 1: merge static clusters into single parts (implemented)

**Goal.** Collapse groups of small, same-style static decorative parts that sit in one cluster (cloud lumps
of one cloud, the two stacked rails of every plot-yard fence side, the two crossing marks at each hatch-pad
point, the six floor spikes around each guardian nest) into one Part per cluster. Draw calls drop by one per
merged-away part.

**Paths (exact).** Applied by `devtools/perfv81/apply_perfv81.luau` through `PerfV81.luau` rules:

| Rule | Exact parent path | Clusters | Members each | Removed | New parts | Saved |
|---|---|---:|---:|---:|---:|---:|
| `Cloud` | `Workspace.MapAdditions.SkyClouds` (`Cloud_1..6_1..3`) | 6 | 3 | 18 | 6 | 12 |
| `FenceRail` | `Workspace.MapAdditions.PlotYard.Plot1..5` (`FenceRail_1..10`) | 25 | 2 | 50 | 25 | 25 |
| `HatchPadCross` | `Workspace.MapAdditions.PlotYard.Plot1..5` (`HatchPadMarkA_1..4` + `HatchPadMarkB_1..4`) | 20 | 2 | 40 | 20 | 20 |
| `GuardianNestSpike` | `Workspace.MapAdditions.Zones.ZoneDeco_p1..p6` (`GuardianNestSpike1..6`) | 6 | 6 | 36 | 6 | 30 |
| **Total** | | **57** | | **144** | **57** | **87** |

The `PalmNut` rule stays in the code (17 clusters, 34 saved on the 0.83.0–0.84.0 place) and now matches 0
parts because 0.86.0 New Trees replaced the old palms with QC tree models.

Replacement parts are named `PerfV81_<Rule>_<Cluster>` (`PerfV81_Cloud_1..6`, `PerfV81_FenceRail_Plot1..5_1..5`,
`PerfV81_HatchPadMark_1..4` under each `PlotYard.Plot1..5`, `PerfV81_GuardianNestSpike_1` under each
`ZoneDeco_p1..p6`), live under the same parent, carry attribute `PerfV81Merged = true`, use the union bounds
of the cluster as `Size`, the cluster centre as position (axis-aligned, no rotation), and the exact
colour/material/shape/transparency of the members. Bounds are checked by `check_perfv81.luau`.

Selection rule (`PerfV81.MergeRules`, checked in tests): same parent path, same colour, material, shape and
transparency, `Anchored = true`, no rotation, **no children**, and **no member name referenced by any script
or touch handler**. Non-matching groups are skipped and listed in `audit_report.txt`.

**Parts saved.** 87 parts and 87 draw-call proxies (57 clusters, 144 removed, 57 added).

**Risk.** Low to medium.
- Clouds become one sphere over the union bounds, so the silhouette is slightly rounder than the three-lump
  cluster (readable in `promo/perfv81/p1_before.png` vs `p1_after.png`); fence rails keep the same bounds
  (two stacked rails become one 1.90-high rail); all `CanCollide = false`, so no gameplay, collider or touch
  change.
- Hatch-pad marks: `HatchPadMarkA_n` (2.6 × 0.05 × 0.5 bar) and `HatchPadMarkB_n` (0.5 × 0.05 × 2.6 bar) at
  one point become one 2.6 × 0.05 × 2.6 square at `Transparency = 0.25`, so a `+` mark reads as a faint
  square of the same colour. Tiny and translucent; the safe-zone render shows it.
- Guardian nest spikes: six 0.4 × 1.2 × 0.4 Neon posts on a ring (radius about 3.4 studs) at `Transparency =
  0.1` become one 9.2 × 1.2 × 8.0 block of the same colour, centred on the nest. This is the medium-risk
  item: the six separate studs read as one faint translucent low block around the nest (visible when standing
  at the guardian nest). If the owner wants the six studs back, drop the `GuardianNestSpike` rule; the pass
  then frees 133 parts / 133 proxies, below target, so it would need another cluster rule first.
- Rollback restores every removed part, its properties and sibling order (verified: 0 fingerprint diffs).

**Pass check.**

- `check_perfv81.luau`: "all 144 merged-away parts are gone", "exactly 57 new parts added", "all 57 merge
  replacements match their cluster union bounds and style", "no unexpected new parts", and every remaining
  part keeps position, size, colour, material, shape and transparency.
- `perfv81_tests.luau`: 6 / 25 / 20 / 6 clusters split, 0 script-referenced members, 0 child members.

**Fail check.** Any merged-away part still present, any new part outside the 57, any cluster name that is
referenced by a script or has children, union bounds off by more than 0.05 studs, or any kept part moved by
more than 0.001 studs. Any failure stops the apply (baseline/target guard) and rolls back with the manifest.

---

# Stage 2: remove hidden and duplicate parts (implemented)

**Goal.** Delete the authored fallback parts of four models that `PropServer` destroys and replaces at server
start, so no player ever sees them. Keep every part that scripts, touch handlers, prompts or GUI children
point at, and keep the collision/stand anchors.

**Paths (exact).** `devtools/perfv81/PerfV81.luau` `DeleteRules`:

| Rule | Exact parent path | Parts in model | Delete | Kept parts | Saved |
|---|---|---:|---:|---|---:|
| `RebirthAltar` | `Workspace.MapAdditions.RebirthAltar` | 22 | 18 | `DaisStep1`, `CrystalOrb`, `AltarSignAnchor`, `AltarBowl` | 18 |
| `Treadmill` | `Workspace.MapAdditions.PlotYard.Plot1..5.Treadmill` | 90 (18 × 5) | 40 (8 × 5) | `TreadmillDeck`, `PlateAnchor`, `SideStripL/R`, `SpeedLine1..6`, prompts | 40 |
| `UpgradeBoard` | `Workspace.MapAdditions.Yard.Props.UpgradeBoardModel` | 11 | 8 | `BoardPost`, `BoardScreen`; skip `BoardSign` (GUI child) | 8 |
| `HelperStand` | `Workspace.MapAdditions.HelperStand` | 13 | 10 | `Counter`, `Board`, `CounterTop` | 10 |
| **Total** | | **136** | **76** | | **76** |

Deleted per treadmill: `Console`, `ConsoleScreen`, `RailL`, `RailR`, `RailPostL`, `RailPostR`, `Slat1..4`
(8 × 5 plots = 40). Deleted from `RebirthAltar` (18): `AltarBowlRim`, `AltarDaisHigh`, `AltarDaisLow`,
`AltarStem`, `ApproachLanternL/R`, `DaisStep2`, `DaisTrimHigh/Low`, `ShrineLanternSeatL/R`, `ShrineLintel`,
`ShrinePillarGlowL/R`, `ShrinePillarL/R`, `ShrineRoofBeam`, `ShrineRoofGlow`.
Deleted from `UpgradeBoardModel` (8): `BoardFrameTop`, `BoardGlow`, `BoardGlow2`, `BoardLegL`, `BoardLegR`,
`BoardSlab`, `BoardStep`, `BoardTop`.
Deleted from `HelperStand` (10): `CounterTrim`, `CounterTrimLow`, `HelpAwning`, `HelpPostL`, `HelpPostR`,
`HelpRoof`, `HelpRoofTrim`, `TierOrb1`, `TierOrb2`, `TierOrb3`.

Runtime replacement proof: `devtools/extracted/ServerScriptService.PropServer.luau` calls
`replaceAltar()`, `replacePlotTreadmills()`, `replaceUpgradeBoard()`, `replaceHelperStand()` on server start;
each destroys the authored model children and builds the free pack model. The kept parts are the anchors and
prompts that the scripts and touch handlers name; `PerfV81.collectReferencedNames` scans all scripts in
`ServerScriptService`, `StarterPlayerScripts`, `ReplicatedStorage` and `StarterGui` (plus `Name = "..."` touch
bindings) and the plan refuses to touch any match.

**Parts saved.** 76 parts and 76 draw-call proxies. Combined with stage 1: 163 parts, 163 proxies,
partsTotal 2,964 → 2,801 (margin 199), drawCallProxies 2,975 → 2,812 (margin 188). Worst guardian proxy
headroom goes from about 21 to about 184.

**Risk.** Medium-low, one owner-visible failure mode: if a published place deletes the fallback parts and
`PropServer` does not replace a model for any reason (for example a pack asset fails to load), the authored
fallback is gone and the plot shows an empty slot or no fallback. The replacement path is existing live
behaviour (the models are already destroyed on every server start today); the delete only removes the
never-rendered authored copy. The kept `DaisStep1`/`CrystalOrb`/`AltarSignAnchor`/`AltarBowl`, plot
`TreadmillDeck` + prompts, `BoardPost` + `BoardScreen` and `HelperStand` `Counter`/`Board`/`CounterTop` keep
every script-visible anchor, so prompts and touch flows still resolve. No collision or physics in the deleted
parts is used at runtime because the whole parent model is destroyed by `PropServer` before any player joins.
Rollback restores all 76.

**Pass check.**

- `check_perfv81.luau`: "all 76 planned runtime-replaced deleted parts are gone", "every skipped/kept part
  is still present (108 present, 0 missing)", "no part named in a script was merged or deleted", "no new
  GUIs, lights, scripts, rigs or other instances; only Parts changed", "R15 rigs unchanged", "after budgets
  are under the 3000 cap".
- `perfv81_tests.luau`: 18 / 40 / 8 / 10 counts, each deleted part childless + anchored + unreferenced,
  runtime-replaced parent path, kept anchors present in the place (58 anchor paths).
- `perfv67`/`terrain_v78`/`sectionsv78`/`zonedressv80` counts: see "Pins to move" below.

**Fail check.** Any deleted part name flagged `NAME-REF`, any deleted part with children, any kept anchor
missing after apply, any non-Part instance added, any new material type, or budgets above 3,000. Any failure
fails `check_perfv81.luau` and the apply is rolled back from the manifest.

---

# Stage 3: texture and material consolidation (design only, not built)

**Goal.** Cut the per-frame GPU cost that remains after stages 1 + 2, without adding asset ids or changing
the navy glass palette: fewer unique textures bound per frame, fewer GUI redraw proxies, and fewer material
switches. Stage 3 does not delete gameplay parts and does not change part names.

**Paths (exact, candidates from the audit).**

1. **GUI / texture proxy trim (no parts saved, proxies only).** The 54 GUI-bearing parts carry about 85 GUI
   proxies. Start with the six `Workspace.MapAdditions.BuriedCards.BuriedCard_p1..p6` (cost 5 each: 1 part
   + 4 GUI proxies each = 24 proxies) and the six `Workspace.MapAdditions.Gates.ZoneGate_1..6.Banner`
   (cost 3 each = 18 proxies). Each banner is `NAME-REF` and must stay. Trim by sharing one texture atlas /
   one `ImageLabel` per card and turning off `AlwaysOnTop`/far billboards on the `SectionsV78` headers
   (`GuardianGantry_Header`, `SpawnFrame_Header`, `PlotGate_1..5_ArchBeam`, `PlotRowGantry_Header`,
   `SocialHeader`, `ZoneGateway_Header`, `ServicePortal_Header`, `SummonBoard`, `TrailsStop`,
   `TitleBanner_1..6`) where the GUI is only readable up close. 12 `ImageLabel`/`ImageButton` images exist in
   Workspace; reuse the same image ids (0 new asset ids) and one atlas id at most if the publisher approves it.
2. **Material consolidation (no parts saved, draw-call cost on the GPU).** The visible scene uses 4 materials
   (`SmoothPlastic` 1,176, `Neon` 720, `Slate` 63, `Marble` 17) and 188 distinct colours. Keep the 4
   materials (no new material types) and the existing colours; batch the 720 `Neon` strips (`SectionsV78`,
   `ZoneDressV80`, gate trims) into fewer, longer Neon parts where they share an axis and colour. Same rule
   as stage 1: any part name referenced by a script, prompt, or touch handler is skipped and listed.
3. **Transparency overdraw.** 540 visible parts have `Transparency > 0` (glass, fog, water, rings). Keep the
   navy glass palette exactly; merge only adjacent same-colour glass panes that share a plane and parent,
   which removes overlapping blend passes on the phone GPU.
4. **QC tree textures.** 0.86.0 New Trees gave each QC tree leaf/bush part a `Texture` child (same
   `QCTex_Top` id family). Sharing fewer texture instances across trees is safe for the palette if the same
   id is reused (0 new assets), and is the next place to look on the phone GPU after Neon strips.

**Parts saved.** Expected 0 BaseParts from stage 3 itself (GUI children are not parts); expected
**20-40 draw-call proxy equivalents** from the GUI/billboard trim and fewer Neon strips, to be measured with
the audit tool before anything is applied. Do not count stage 3 savings against the 150 / 150 target: that
target is already met by stages 1 + 2.

**Risk.** Medium. GUI changes are player-visible (text readability, billboard distance), and colour or
material changes would break the locked navy glass rule. Stage 3 needs an owner-approved visual pass in
Studio on a phone aspect (390 × 844) before any apply. It should be built as a separate
`devtools/perfv82/`-style pass with its own rollback, not mixed into this one.

**Pass check.** Audit and compare before/after on a copy: unique material count stays 4, unique image ids
stay 12 (or fewer), visible GUI proxies drop by at least 20, total visible parts does not grow, navy glass
colour list is identical (diff = 0), and a 390 × 844 Studio screenshot per zone shows no unreadable text.

**Fail check.** Any new asset id, any colour or material change on a kept part, any banner/board text below
phone-readable size, any new part, or any proxy count that does not drop. Then discard the stage 3 branch.

---

## Implementation in `devtools/perfv81/`

| File | Role |
|---|---|
| `PerfV81.luau` | Pure plan: `Version = "0.87.0"`, `Marker = "PerfV81"`, targets 150 / 150, baseline pins (2,071 / 2,964 / 2,975), `MergeRules`, `DeleteRules`, `SkippedRuntimeModels`, reference scanner, cost formula, cluster bounds, `plan()`, `afterBudget()`, fingerprints. No Roblox API, fully unit-testable. |
| `PlaceV81.luau` | Read helpers: place loader, record builder (`key = fullPath#occurrence` because sibling names repeat), budget formula, asset id set, part snapshot (CFrame `GetComponents()` 12 numbers). |
| `audit_parts.luau` | Read-only audit; writes `audit_parts.txt` and `audit_report.txt`. |
| `apply_perfv81.luau` | Dry run by default; `--apply`, `--place <path>`, `--rollback <json> --apply`. Guards baseline (2,071 / 2,964 / 2,975), target and cap; refuses a second apply ("already applied ... No changes written"); writes `rollback_v81.json` (for default place) or `<place>.rollback_v81.json` for a copy; rollback restores removed parts, their properties, their sibling order and deletes the 57 replacements. |
| `check_perfv81.luau` | 23-check proof on an applied copy: marker, plan, every remaining part keeps position/size/colour/material/shape/transparency (1,851 parts, 0 moved, 0 missing), 144 merged-away gone, 76 deleted gone, 108 skipped present, 57 replacements = union bounds, 0 unexpected parts, 0 asset ids added/removed, budgets, no new GUIs/lights/scripts/rigs, R15 unchanged, no new material, no script-named part touched. Writes `check_report.txt`. |
| `export_render_scene.luau` | Read-only visible-part dump for the renders. |
| `render_phone.py` | Software box-proxy phone renderer (Pillow), 390 × 844, same cameras for before and after. |
| `ledger_v81.json` | Machine-readable summary (baseline, before/after counts, freed parts/proxies, 0 assets). |
| `render_before.json`, `render_after.json` | Scene dumps for the baseline and the applied copy (for the renders). |
| `devtools/tests/perfv81_tests.luau` | Lune tests (pending place and applied copy). Registered in `devtools/verify.mjs`. |
| `promo/perfv81/` | `safe_zone`, `p1`, `p5` before/after PNGs at 390 × 844 plus `contact_sheet.png`. |

### Publisher commands

Run from the repo root with the project Lune. Nothing here writes `Place1.rbxl` until the publisher runs
`--apply` on the real place.

```bash
# 0. keep a pristine baseline copy outside the repo
cp Place1.rbxl /tmp/place_v81_baseline.rbxl

# 1. read-only audit (writes audit_parts.txt and audit_report.txt only)
lune run devtools/perfv81/audit_parts.luau

# 2. dry run on the real place: prints the plan and the projection, writes no file
lune run devtools/perfv81/apply_perfv81.luau

# 3. apply (writes rollback_v81.json next to the tool; idempotent: a second run writes nothing)
lune run devtools/perfv81/apply_perfv81.luau --apply

# 4. proof on the applied place (23 checks)
lune run devtools/perfv81/check_perfv81.luau --baseline /tmp/place_v81_baseline.rbxl

# 5. tests on the applied place
lune run devtools/tests/perfv81_tests.luau

# rollback if anything is wrong
lune run devtools/perfv81/apply_perfv81.luau --rollback devtools/perfv81/rollback_v81.json --apply
```

Test the whole cycle on a copy without touching the real place:

```bash
cp Place1.rbxl /tmp/Place_v81_test.rbxl
lune run devtools/perfv81/apply_perfv81.luau --apply --place /tmp/Place_v81_test.rbxl
lune run devtools/perfv81/check_perfv81.luau --baseline Place1.rbxl --place /tmp/Place_v81_test.rbxl --rollback-file /tmp/Place_v81_test.rbxl.rollback_v81.json
lune run devtools/tests/perfv81_tests.luau /tmp/Place_v81_test.rbxl
lune run devtools/perfv81/apply_perfv81.luau --rollback /tmp/Place_v81_test.rbxl.rollback_v81.json --apply --place /tmp/Place_v81_test.rbxl
```

Verified on a copy of the shipped `Place1.rbxl`: apply → check (22/22 passed without the manifest flag;
23/23 with `--rollback-file` as above) → rollback (2,071 parts back, 0 fingerprint diffs vs baseline,
0 differences in position/size/colour). Apply a second time writes nothing.

### Renders

`promo/perfv81/` (390 × 844 each), regenerated from the 0.86.0 `Place1.rbxl` on main:

- `safe_zone_before.png` / `safe_zone_after.png`: plot yard, helper stand, altar and upgrade board area from
  `(-100, 26, 646)` looking at `(-55, 24, 705)`, FOV 74°. Fence rails, hatch-pad marks and the
  runtime-replaced treadmill console are visible in the same frame.
- `p1_before.png` / `p1_after.png`: p1 Newsstand Alley lane, camera `(-183.5, 21.5, 344)` looking to
  `(-183.5, 21, 235)`. The cloud merge is visible above the gate (`Cloud_1` three lumps → one ball).
- `p5_before.png` / `p5_after.png`: p5 Archive Tower, camera `(-183.5, 21.5, -392)` looking to
  `(-183.5, 21, -520)`.
- `contact_sheet.png`: all six frames at half size.

These are software box-proxy renders (Pillow) made from exported part geometry, not Roblox Studio
screenshots. They prove geometry and silhouette change between before and after under the same camera; they
do not prove lighting, textures or UI read in the engine. A Studio screenshot on a 390 × 844 viewport per
zone is still the publisher's check before release.

### Pins to move when the publisher applies 0.87.0

Existing tests and budgets pin the pre-V81 exact counts on main (0.86.0). The publisher must move these in
the same change that applies the place (do not edit them in this branch; they must stay green against the
current `Place1.rbxl`):

| File | Pin | Before | After |
|---|---|---:|---:|
| `devtools/tests/terrain_v78_tests.luau` | `WORKSPACE_AFTER` | 2071 | 1908 |
| `devtools/tests/sectionsv78_tests.luau` | budget block / workspace pins | 2071 / 2964 / 2975 | 1908 / 2801 / 2812 (or read `PerfV81` constants) |
| `devtools/tests/perfv44_tests.luau` | 2944 / 2933 pins | current | add the 163 delta or derive from ledger |
| `devtools/tests/zonedressv80_tests.luau` | pending pins and marker absent | current main pins | applied: 1908 / 2801 / 2812, marker `PerfV81 = 0.87.0`; keep the pending-path guard |
| `devtools/perfv44/PerfLogic.luau` | placed budget 3000 / 3000 | 3000 / 3000 | unchanged cap; filled 2801 / 2812 |
| `devtools/perfv67/check_budget.mjs` | budget check | 2964 / 2975 | 2801 / 2812 after apply |

`sectionsv78` locked anchors must stay present after apply (`HelperStand/Board`, `HelperStand/Counter`,
`RebirthAltar/CrystalOrb`, `UpgradeBoardModel/BoardPost`, plot `TreadmillDeck` + prompts); the stage 2
keep-lists were chosen for that. `terrain_v78` requires all 120 terrain parts: no Manhole/Puddle/Drain part
is deleted. `zonedressv80` pins `Zone_p5.TomeStack`: it stays.

### Not verified in this pass

- No Roblox Studio run, no phone run, no live-place run (locked out of this pass by design).
- Renders are software box-proxy images, not Studio captures.
- Stage 3 is design only.
- Scripts and touch handlers were not executed under the applied copy in Studio; the reference guard is
  static (name scan of all extracted scripts plus the audit flags) and the runtime replacements are proven
  by reading `PropServer.luau`.
