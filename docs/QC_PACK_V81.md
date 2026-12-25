# QC Pack V81 — pack loop furniture (podiums, markers, pickup, hatch pads)

Pass: `QCPACK_V81`. Status: applied to `Place1.rbxl` in **0.105.0 (Roblox v100)** with
`devtools/qcppackv81/apply_qcppackv81.luau --apply` (markers `QcPackV81`, `QcPackV81S2`,
`QcPackV81S3`; rollback `devtools/qcppackv81/rollback_qcppackv81.json`). The design baseline was
the **0.104.0** place (Roblox v99), which this pass did not edit while it was design and tooling
only. No asset was uploaded, the game stays Private, all characters/NPCs stay the standard Roblox
R15 rig (5.4572 studs) and no body rig was modelled. Gameplay numbers and locked wording are
untouched.

The pack loop's physical furniture had no earlier QC pass. This pass audits the 6 pack podiums
(one per zone), their dais glow markers, the pack pickup interaction (proximity prompt, text,
pickup SFX/VFX, carry state, hand-off at the plot) and the hatch pad on the 5 plots, then stages
the fixes as three scripted, idempotent, reversible stages.

## 1. Audit (read-only, `devtools/qcppackv81/audit_v81.json`)

Measured from the saved 0.104.0 place plus the `GameServer` source (`devtools/extracted/`). Script
runtime state is estimated from source, not run in Studio.

| Area | Saved in place | Runtime (GameServer) |
|---|---|---|
| Podiums | `Workspace.MapAdditions.PackPedestals.Pedestal_p1..p6`: 5 × 1 × 5, centre y 16.70, attr PackId / PackName | resized to 7 × 1 × 7; creates `PackVisual` box above, decor, `ProximityPrompt` (`ActionText "Take Pack"`, `ObjectText = pack.name`, HoldDuration 0, MaxActivationDistance 12, RequiresLineOfSight false) |
| Dais markers | per zone: `PedestalDais` (12 dia, 0.12 thick, top 16.32) + 8 `PedestalDaisRing_1,3..15` | none |
| Packs | CardData: p1 Newsstand, p2 Bookstore, p3 Print Run, p4 Studio, p5 Archive (9 cards each), p6 Finale (10 cards) | restock 5 s, reach 30 studs (frozen) |
| Pickup feedback | — | `takePack()` calls no audio cue and no VFX cue; `AudioLogic` has no pack-take cue; `VfxV81Catalog` has no take_pack entry |
| Carry state | — | `CarryingPackId` written 5 times, read 0 times by HatchClient/HudClient; no carried-pack model in any script (0 client refs) |
| Hatch pad | plots 1..5: `Pad` (top 16.60), `HatchPadCore` (0.04 film, y 16.62), `HatchPadRing_1..16`, 4 `PerfV81_HatchPadMark_*` | 0 script references to HatchPadCore / HatchPadRing_ / HatchPadMark_; hatch lands where the player taps (clamp ±16); plot hatch palette is the locked ZONEDRESS_V80 palette (cyan/blue/mint/gold/purple) |
| Ground | corridor road 16.22 | — |

Locked zone accents (ZONEDRESS_V80): p1 gold `#ffbe3c`, p2 cyan `#00d4ff`, p3 mint `#8cffd2`,
p4 purple `#a855f7`, p5 blue `#1e90ff`, p6 gold `#ffbe3c`. Plot hatch pads are **not** recoloured.

Baseline counts: 1,980 workspace parts, 893 runtime parts, total 2,873 parts, 2,896 draw-call
proxies of the 3,000 cap; 0 asset ids added by this pass (asset id count unchanged).

## 2. Defects (15)

Numbered D1–D12 are fixed by stages 1–3. D13–D15 are open follow-ups (they need an audio id /
VFX clip, a client gameplay change, or a gameplay/UX decision), so this pass does not change them.

| # | Stage | Defect |
|---|---|---|
| D1 | 1 | `Pedestal_p1..p6` are saved 5 × 1 × 5 while `GameServer` resizes them to 7 × 1 × 7 at join (footprint understated by 2 studs each side). |
| D2 | 1 | Pedestals sit flush with the dais bottom (y 16.70, bottom 16.20) and pass 0.12 stud through the dais top 16.32 instead of standing on it. |
| D3 | 1 | 48 `PedestalDaisRing` glow segments float 0.02 stud above the dais top (bottom 16.34 vs 16.32). |
| D4 | 1 | 48 ring segments overlap their neighbours: 8 × 4.55-stud chords at r 5.40 cover 399° of a 360° ring. |
| D5 | 1 | 5 `HatchPadCore` discs are 0.04-stud films (top 16.64) that read as decals from the phone camera, not a pad. |
| D6 | 1 | 20 `PerfV81_HatchPadMark` corner tiles form a 17.1-stud square 8.55 studs from the hatch pad centre; no script reads them (0 refs) and they add 20 draw-call proxies. |
| D7 | 2 | Pedestal p2/p3/p4/p5/p6 bodies and daises use ad-hoc purple (#180C38), teal (#062A26), extra purples (#201440) and dark navy (#120E24) instead of locked navy1/navy2. |
| D8 | 2 | Dais ring glow colours (p1 cyan, p2 #ffc43c, p3 mint, p4 red #ff5c60, p5 pink #ff8cba, p6 #ffba2c) do not match the locked ZONEDRESS_V80 zone accents. |
| D9 | 2 | Runtime `PEDESTAL_ACCENTS` uses ad-hoc colours (#00d4ff ×3, #b266ff ×2, #ffcc40) that do not match the zone accent table (p1 gold, p4 purple #a855f7, p5 blue #1e90ff, p6 gold #ffbe3c). |
| D10 | 2 | Podiums have no navy3 plinth skirt or front beacon strip: the dais ring is the only marker and it floats loose around a bare pedestal. |
| D11 | 3 | The pack box label is one TextScaled label on a 3.4-stud face: the pack name reads at 3.3 pt at 11 studs (need 16 pt) and the card count at 3.3 pt (need 12 pt) — unreadable on a phone. |
| D12 | 3 | The pickup words "Take Pack" and the pack name exist only in the engine ProximityPrompt (max 12 studs, hidden at 15); no readable world cue shows from the phone at 11 studs. |
| D13 | open | Grab has no audio or VFX feedback: `takePack()` calls neither audioCue nor vfxCue; AudioLogic has no pack-take cue and VfxV81Catalog has no take_pack entry. Needs an audio id and a VFX clip: follow-up, not applied. |
| D14 | open | Carrying state has no carried-pack model: `CarryingPackId` is written 5 times and read 0 times by HatchClient/HudClient; no CarriedPackModel/PackCarryModel exists in any script. Needs a client/gameplay change: follow-up, not applied. |
| D15 | open | The plot hatch pad is decor only: 0 script references to HatchPadCore/HatchPadRing_/HatchPadMark_; the hatch lands where the player taps (clamp ±16) and pack opening uses the whole plot `Pad` click detector. Gameplay/UX decision: open. |

## 3. Staged plan (scripted, idempotent, reversible)

Spec: `devtools/qcppackv81/qcppack_v81.json` (built by `build_qcppackv81.py` from the audit; the
builder validates that all 4 GameServer anchors occur once and match the audit). Shared logic:
`QcPackV81.luau`. Apply: `apply_qcppackv81.luau` (dry run by default, `--apply` to write,
`--stage 1|2|3` to stop at a stage, `--rollback <manifest> --apply` to undo).

### Stage 1 — proportion, anchors, cleanup (59 part edits + 20 removals)
- 6 `Pedestal_pN`: 7 × 1 × 7 at y 16.82 (bottom 16.32 on the dais top, top 17.32; matches the runtime size).
- 48 `PedestalDaisRing_*`: length 4.10 at radius 5.40, y 16.35 (seated on the dais top, 44.6° each, no overlap, small joints).
- 5 `HatchPadCore`: 0.10 thick, y 16.65 (top 16.70; reads as a pad; plot palette unchanged).
- Remove 20 `PerfV81_HatchPadMark_*` parts (0 script refs).

### Stage 2 — colour and material look (60 property edits + 12 adds + 1 script edit)
- 60 property edits: pedestal/dais/ring/hatch bodies to locked navy1/navy2, hatch core to navy3,
  ring material Neon and ring colours to the locked zone accents (1 dais already navy1).
- 12 adds: 6 `QcP2_PedestalTrim_pN` (8.4 × 0.10 × 8.4 navy3 skirt at y 16.37, on the dais top)
  and 6 `QcP2_PedestalBeacon_pN` (5.6 × 0.14 × 0.08 Neon zone accent on the front face, z + 3.54, y 17.05).
- 1 `GameServer` script edit: `PEDESTAL_ACCENTS` set to the zone accent table (no gameplay number touched).

### Stage 3 — prompt text and phone legibility (3 script edits, no parts)
- Remove the unreadable pack-box SurfaceGui label block (D11).
- Add a `PackSign` BillboardGui (11.0 × 4.6 studs, centred 5.2 studs above the pedestal top):
  `Title` = pack name (upper), `Cards` = `pack.cardCount .. " CARDS"`, `Action` = `Take Pack`;
  the existing prompt is kept unchanged (HoldDuration 0, MaxActivationDistance 12,
  `ActionText = "Take Pack"`, `ObjectText = pack.name`).
- Toggle `PackSign` with the prompt in `setPedestalTaken`.
- Locked words kept: "Take Pack", " CARDS", `pack.name`. No gameplay number, no asset id.

### Counts (dry run on the 0.104.0 place: 154 pending changes)
| Stage | Changes | Workspace parts | Total parts | Draw-call proxies |
|---|---|---|---|---|
| Before | — | 1,980 | 2,873 | 2,896 of 3,000 |
| Stage 1 | 59 edits + 20 removes | 1,960 | 2,853 | 2,876 |
| Stage 2 | 60 property edits + 12 adds + 1 script | 1,972 | 2,865 | 2,888 |
| Stage 3 | 3 script edits | 1,972 | 2,865 | 2,888 |

Stage 3 adds 6 runtime PackSign billboards (0 parts, 0 proxies in the static projection; runtime
billboard count 24 → 30). Projection is static: 28 proxies of headroom under the 3,000 cap.

## 4. Phone legibility model (same as the stations pass)

Camera 11 studs in front of the podium, eye 5.0 studs, 390 pt phone, vertical FOV 70, primary
threshold 16 pt, secondary 12 pt, 0.70 em cap height. Implemented in `QcPackV81.legibility` and
recomputed by `check_qcppackv81.luau` from the same constants.

- **BEFORE: 12 of 12** pack-box lines are below threshold: titles read 5.9–7.5 pt (need 16 pt),
  card counts read 10.3–11.8 pt (need 12 pt), zero plate margin.
- **AFTER: 0 of 18** PackSign lines are below threshold: titles 18.4–23.4 pt, card counts 12.6 pt,
  "Take Pack" 16.8 pt; 0.40 studs plate margin and 0.10+ studs text margin on every line.

Rows are listed in `promo/qcppackv81/reference_sheet.md` and in the check report summary.

## 5. Commands

Run from `devtools/` with Lune on PATH (`lune`, `python3` with Pillow for renders):

```
lune run qcppackv81/audit_qcppackv81.luau                 # read-only audit -> audit_v81.json
python3 qcppackv81/build_qcppackv81.py                    # audit -> qcppack_v81.json (validates anchors)
lune run qcppackv81/apply_qcppackv81.luau                 # dry run (prints 154 changes, writes nothing)
lune run qcppackv81/apply_qcppackv81.luau --apply         # writes place + rollback manifest
lune run qcppackv81/apply_qcppackv81.luau --stage 1 --apply
lune run qcppackv81/check_qcppackv81.luau                 # pending: PASS 35/0
lune run qcppackv81/check_qcppackv81.luau --place /tmp/copy.rbxl --report ... # applied: PASS 53/0
lune run qcppackv81/apply_qcppackv81.luau --rollback qcppackv81/rollback_qcppackv81.json --apply
lune run tests/qcppackv81_tests.luau                      # 19 Lune tests
./verify.sh                                               # OVERALL PASS 20/20
```

`Place1.rbxl` is never written by the tools here; the cycle runs on a copy. The applied check report
is committed as `devtools/qcppackv81/check_report_applied.txt`; the pending report is
`check_report.txt`. Rollback manifest: `rollback_qcppackv81.json` (version `V81-QC-P3`, 64 part
snapshots, 20 removed parts, 12 added parts, 1 script source). Rollback restores 1,980 workspace
parts, clears the 3 ReplicatedStorage markers and restores the GameServer source byte-for-byte.

## 6. Renders (`promo/qcppackv81/`)

Software renders only (Pillow box renderer), **not Roblox Studio screenshots**; no asset uploaded.
12 frames: podium p1 at 3, 8 and 15 studs, podium p6 at 11 studs, hatch pad plot 1 and plot 5 at
11 studs, before and after with the same camera (FOV 70, eye 5.0, 390 pt phone). Plus
`reference_sheet.png` / `reference_sheet.md` (legibility table and geometry key), `contact_sheet.png`
and `README.md`. Export: `export_pack_scene.luau` → `scene_before.json` / `scene_after.json`;
render: `render_qcppackv81.py` → `render_report.json`, `render_metrics.json`.

## 7. What was not verified

- The renders are software approximations, not Roblox Studio captures. Studio look, BillboardGui
  rendering, text scaling and the prompt look are **not tested in Studio**.
- The legibility counts are a geometric model, not a device screenshot.
- The applied place was never published; live behaviour (pickup, prompt, sign toggle, restock) was
  not run in a Roblox server. The check verifies place data, diffs and GameServer source blocks only.
- D13–D15 remain open (grab SFX/VFX, carried-pack model, hatch pad as decor) and need decisions or
  assets outside this pass.
- Runtime proxy effect of the 6 new PackSign billboards is estimated from source, not measured.

## 8. Phone check list (once it is live)

1. Zone 1 podium at 3, 8 and 15 studs: pack name, card count and "Take Pack" readable; sign does not cover the prompt.
2. Zone 6 (Finale) podium at 11 studs: "FINALE PACK", "10 CARDS", "Take Pack" all legible; gold accent matches zones 1 and 6.
3. Zone 4 purple and zone 5 blue podium rings: ring glow matches the zone gate/sign accent, ring sits on the dais, no gaps or double bright spots.
4. Pedestal stands on the dais (7 × 7 footprint), trim skirt visible at the base, neon beacon visible on the front face from all four sides.
5. Take a pack: prompt reads "[E] / Take Pack" with the pack name; the sign and prompt hide together; the pack returns after the 5 s restock and the sign comes back.
6. Plot 1..5 hatch pad: core reads as a raised pad, colour matches the plot palette (not zone accents), no stray corner marks around it.
7. Check the diagonals at 15 studs: no pack sign overlapping the dais ring or the next zone's furniture.
8. Confirm grab still has no sound/VFX flash and no carried-pack model (D13, D14) and the hatch still lands where you tap (D15) — expected open items.

## 9. Files delivered

- `devtools/qcppackv81/`: `audit_qcppackv81.luau`, `audit_v81.json`, `build_qcppackv81.py`,
  `qcppack_v81.json`, `QcPackV81.luau`, `apply_qcppackv81.luau`, `check_qcppackv81.luau`,
  `check_report.txt`, `check_report_applied.txt`, `rollback_qcppackv81.json`,
  `export_pack_scene.luau`, `scene_before.json`, `scene_after.json`, `render_qcppackv81.py`,
  `render_report.json`, `render_metrics.json`.
- `devtools/tests/qcppackv81_tests.luau` (registered in `devtools/verify.mjs`).
- `promo/qcppackv81/`: 12 before/after frames, `reference_sheet.png`, `reference_sheet.md`,
  `contact_sheet.png`, `README.md`.
- `docs/QC_PACK_V81.md` (this file).
- `Place1.rbxl`: unchanged, 0.104.0. No `.github` workflow file left on main.
