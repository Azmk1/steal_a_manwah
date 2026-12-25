# QC Pickup V81 — carried pack, pickup feel and hatch pad hookup

Pass: `QCPICKUP_V81`. Status: applied to `Place1.rbxl` in **0.106.0 (Roblox v101)** with
`devtools/qcpickupv81/apply_qcpickupv81.luau --apply` (markers `QcPickupV81`, `QcPickupV81S2`,
`QcPickupV81S3`; rollback `devtools/qcpickupv81/rollback_qcpickupv81.json`), closing the three
open rows of `docs/QC_PACK_V81.md`: D13, D14, D15. The design baseline was the **0.105.0**
place (`Place1.rbxl`, main at `e332f352`), which this pass did not edit while it was design and
tooling only. No asset was uploaded (0 new asset ids, 0 uploads). All characters stay the
standard Roblox R15 rig
(5.4572 studs, body 192 tris) — no body rig was modelled. Gameplay numbers are frozen: hatch 30 s,
pull 2.5 s, restock 5 s, reach 30 studs. Locked words ("Take Pack", " CARDS", pack names) are
untouched; manhwa titles stay plain text only.

## 1. Audit (read-only, `devtools/qcpickupv81/audit_v81.json`)

Measured from `Place1.rbxl` and the `GameServer` / `AudioLogic` / `VfxV81` source by
`audit_qcpickupv81.luau`. Script state is counted from source, not run in Studio.

| Area | Saved in place / source | Finding |
|---|---|---|
| Budget | workspace 1,972 parts; total 2,865; 2,888 draw-call proxies of 3,000 | 112 proxies of headroom |
| Asset ids | 133 in the place | 0 new ids in this pass |
| Pack podiums | 6 pedestals (`Pedestal_p1..p6`), `PackVisual` box RGB 215 / 215 / 222 | podium pack colour reused for the carried pack |
| Plots | 5 plots, each `HatchPadCore` (9.6 dia, top 16.70) + `HatchPadRing_1..16` + 4 mark parts = 17 pad parts | 0 parts added by this pass |
| Carry state | `CarryingPackId` written 5 times, read 8 times in `GameServer`; client scripts read it 0 times | D14: id never read on a client |
| Pickup feedback | `takePack()` audio calls 0, VFX calls 0 | D13: no grab sound, no effect |
| Hatch pad | 0 script references to `HatchPadCore` / `HatchPadRing_` | D15: pad is decor only |
| Reusable cues | `AudioLogic.SoundIds.whoosh` = `rbxassetid://114293279859922`; `VfxV81 effects.hatch_land_ring_v81` texture `ripple_ring` = `rbxassetid://120891337225639` | both reused, 0 uploads |
| Frozen numbers | restock `RESTOCK_SECONDS = 5`, reach 30, `HatchMath.IncubateSeconds = 30`, `PullSeconds = 2.5` | unchanged |
| Prompt | `ActionText = "Take Pack"`, `ObjectText = pack.name` | unchanged |

## 2. Defect table

| # | Severity | Stage | Defect (0.105.0) | Fix in this pass |
|---|---|---|---|---|
| D13 | phone feel | Stage 2 | Picking a pack up has no sound and no visual effect; the prompt shows "[E] / Take Pack" and the pack just disappears. `takePack()` calls no audio cue and no VFX cue. | `takePack()` fires the reused `whoosh` sound at the podium and the reused `hatch_land_ring_v81` effect (cyan ring) at the pack position. `setPedestalTaken` hides prompt first, then PackVisual and PackSign together; the 5 s restock returns both. |
| D14 | readability | Stage 1 | No carried-pack model: `CarryingPackId` is written but read 0 times on the client, so hands stay empty. | Shared module `ReplicatedStorage.PackCarryV81` holds carry state (`getCarriedPack` / `setCarriedPack` / `hasPack`). `PackCarryClient` reads it and welds a 3-part stock pack to R15 `UpperTorso`; one pack at a time; model vanishes when the id clears (hatch end, drop, secure, catch). |
| D15 | UX | Stage 3 | The plot hatch pad is decoration only (0 script refs); a player cannot hatch from it. | `GameServer` loop: a player standing on their own `HatchPadCore` while carrying a pack calls the existing `openPackAtPlot(player, plotIndex)` once per stand; `HatchPadClient` recolours the saved 17 pad parts to idle / ready / hatching in the plot palette. Existing 30 s hatch, 2.5 s pull and tap-to-land are untouched. |

## 3. Staged plan (scripted, idempotent, reversible)

Spec: `devtools/qcpickupv81/qcpickup_v81.json` (built by `build_qcpickupv81.py` from the audit;
all 16 GameServer anchors are validated to occur once). Shared logic: `QcPickupV81.luau`.
Apply: `apply_qcpickupv81.luau` (dry run by default, `--apply` to write, `--stage 1|2|3` to stop
at a stage, `--rollback <json> --apply` to undo). Markers on `ReplicatedStorage`:
`QcPickupV81` → `V81-QC-PK1`, `QcPickupV81S2` → `V81-QC-PK2`, `QcPickupV81S3` → `V81-QC-PK3`.

### Stage 1 — carried pack model (13 GameServer edits + 2 added scripts)
- New shared module `ReplicatedStorage.PackCarryV81` (`ReplicatedStorage.PackCarryV81` from
  `PackCarryV81.luau`): carry state on the player attribute `CarryingPackId`
  (`getCarriedPack` / `setCarriedPack` / `hasPack`, one pack at a time), the model spec, pickup cue
  names, and the pad state machine / look / `isOnPad`. No `rbxassetid` literal in the module.
- `PackCarryClient` (StarterPlayerScripts): reads `PackCarry.getCarriedPack(player)`; builds the
  pack from stock `Block` parts only and welds it with `WeldConstraint` to the R15 `UpperTorso`;
  destroys it when the id clears.
- Model (3 runtime parts, 0 uploads): `PackBody` 2.2 × 2.8 × 0.7 studs RGB 215, 215, 222
  SmoothPlastic (podium pack colour), offset (0, 0, 0.9); `PackBand` 2.26 × 0.42 × 0.76 RGB
  10, 25, 50 (navy2), offset (0, 0.6, 0.9); `PackGlow` 1.4 × 0.14 × 0.08 RGB 0, 212, 255
  (cyan) Neon, offset (0, 0.9, 1.29). Pack height 2.8 studs against R15 5.4572 studs (51%).
- `GameServer` edits: require the module; `buildState` / `updateWalkSpeed` read the shared id;
  `releaseCarriedPack` clears through the module; `takePack` guard (one pack), set via
  `PackCarry.setCarriedPack`; `stillCarrying`, `guardianCatch`, `securePack`, safe-zone loop and
  `openPackAtPlot` clear via the module; attribute signal `CarryingPackIdChanged` for the client.

### Stage 2 — pickup feel (2 GameServer edits, no parts)
- `takePack()` after `setPedestalTaken(ped, true)`:
  `audioCue(player, PackCarry.Pickup.soundCue, ped.Position)` — world positional `whoosh`
  (`rbxassetid://114293279859922`, reused from `AudioLogic.SoundIds.whoosh` /
  `WorldSounds.whoosh`); and `AudioCue:FireClient(player, "vfx81", { effect =
  PackCarry.Pickup.effect, ... })` — the reused `hatch_land_ring_v81` effect
  (`rbxassetid://120891337225639`), cyan tint, at the pack position. Cost: 1 host part, 0 particles
  (Beam), ≤ 3 parts per pickup effect.
- `setPedestalTaken(ped, taken)`: prompt hides first (`prompt.Enabled = not taken`), then
  `visual.Transparency = taken and 1 or 0`, then `packSign.Enabled = not taken`, all from one
  `taken` flag. The 5 s restock calls it again with `false`, so pack and PackSign hide and return
  together.
- Sound / VFX ids: `whoosh` `rbxassetid://114293279859922` (reused, no upload);
  `hatch_land_ring_v81` / `ripple_ring` `rbxassetid://120891337225639` (reused, no upload).
  New ids 0, uploads 0.

### Stage 3 — hatch pad hookup (1 GameServer edit + 1 added script)
- `GameServer`: a per-player stand check loop (`PackCarry.isOnPad(character position, plot hatch
  pad position)`, stand radius 4.5 studs inside the 4.8 core) reads the plot's `HatchPadCore`.
  Standing on your own pad while carrying a pack (one in hand via `CarryingPackId`, or a secured
  pack in `data.carried`) calls the existing `openPackAtPlot(player, plotIndex)` once per stand;
  stepping off the pad re-arms it. Pad state from `PackCarry.padState(onPad, carrying, hatching)`:
  `idle` → `ready` (cyan #00d4ff) → `hatching` (blue #1e90ff) when a hatch anchor owned by the
  player exists; `idle` is navy1 #051428 core, navy3 #142c56 rings. Plot palette only, never the
  zone accent colours. The state is mirrored to the client through `HatchPadState`.
- `HatchPadClient` (StarterPlayerScripts): recolours the saved `HatchPadCore` and
  `HatchPadRing_1..16` with `PackCarry.padLook(state)`; 0 parts created, 0 asset ids.
- Existing card hatch (30 s), 2.5 s pull and tap-to-land clamp (±16) are unchanged.

### Counts (dry run on 0.105.0: 19 changes)
| Stage | Changes | Workspace parts | Total parts | Draw-call proxies |
|---|---|---|---|---|
| Before | — | 1,972 | 2,865 | 2,888 of 3,000 |
| Stage 1 | 13 script edits + 2 adds | 1,972 | 2,868 | 2,891 |
| Stage 2 | 2 script edits | 1,972 | 2,868 | 2,892 peak (+1 transient pickup host) |
| Stage 3 | 1 script edit + 1 add | 1,972 | 2,868 | 2,892 peak |

Totals: 16 script edits, 3 new scripts, 19 changes, 0 workspace parts added (the carried pack and
the pickup host are runtime instances: 893 → 896 runtime parts, +3). Proxies stay at or under
2,892 of the 3,000 cap (108 of headroom). No part is removed because the pass adds no saved part.

## 4. Commands

Run from the repo root with Lune and python3 + Pillow on PATH:

```
lune run devtools/qcpickupv81/audit_qcpickupv81.luau --place Place1.rbxl --out devtools/qcpickupv81/audit_v81.json
python3 devtools/qcpickupv81/build_qcpickupv81.py
lune run devtools/qcpickupv81/apply_qcpickupv81.luau                                   # dry run, 19 changes, writes nothing
lune run devtools/qcpickupv81/apply_qcpickupv81.luau --apply                          # writes place + rollback manifest
lune run devtools/qcpickupv81/apply_qcpickupv81.luau --stage 1 --apply                # then --stage 2, --stage 3
lune run devtools/qcpickupv81/check_qcpickupv81.luau                                   # pending: PASS 46 / 0
lune run devtools/qcpickupv81/check_qcpickupv81.luau --place /tmp/copy.rbxl --report ... # applied: PASS 55 / 0
lune run devtools/qcpickupv81/apply_qcpickupv81.luau --rollback devtools/qcpickupv81/rollback_qcpickupv81.json --apply
python3 devtools/qcpickupv81/render_qcpickupv81.py
(cd devtools && lune run tests/qcpickupv81_tests.luau)                                # 19 Lune tests
./verify.sh                                                                           # OVERALL PASS
```

The cycle here is always run on a copy: `cp Place1.rbxl /tmp/qcpk_apply.rbxl`, then
`--place /tmp/qcpk_apply.rbxl --rollback-out devtools/qcpickupv81/rollback_qcpickupv81.json --apply`.
`Place1.rbxl` stays byte-identical. Committed reports: `check_report.txt` (pending) and
`check_report_applied.txt` (applied copy).

## 5. Rollback steps

1. On a copy: `cp Place1.rbxl /tmp/qcpk_rollback.rbxl`.
2. `lune run devtools/qcpickupv81/apply_qcpickupv81.luau --place /tmp/qcpk_rollback.rbxl --rollback devtools/qcpickupv81/rollback_qcpickupv81.json --apply`.
3. The rollback manifest `devtools/qcpickupv81/rollback_qcpickupv81.json` (version `V81-QC-PK3`)
   holds 1 script snapshot (`ServerScriptService.GameServer`, pre-pass source) and 3 added script
   paths (`ReplicatedStorage.PackCarryV81`, `StarterPlayer.StarterPlayerScripts.PackCarryClient`,
   `StarterPlayer.StarterPlayerScripts.HatchPadClient`). Rollback restores the GameServer source
   byte-for-byte, removes the 3 added scripts, clears the 3 ReplicatedStorage markers and leaves
   1,972 workspace parts / 2,865 total parts.
4. `lune run devtools/qcpickupv81/check_qcpickupv81.luau --place /tmp/qcpk_rollback.rbxl` → state
   `pending`, PASS.
5. A partial rollback after stage 1 or 2 only: re-apply the manifest written by that stage's
   `--apply` (the `--rollback-out` file is rewritten on every stage apply).

## 6. Renders (`promo/qcpickupv81/`)

**Software renders** made with Pillow (`devtools/qcpickupv81/render_qcpickupv81.py`, box models
and a small perspective renderer). They are **not Roblox Studio screenshots**. No asset uploaded.

- `carry_r15_8_before.png` / `carry_r15_8_after.png`: standard R15 body, camera 8 studs
  behind-right, back and hands empty (before) vs the 3-part pack on the back (after).
- `pickup_effect_before.png` / `pickup_effect_after.png`: podium zone 1 at 8 studs, pack and
  PackSign shown (before) vs pack and sign gone with the cyan ring burst (after).
- `hatch_pad_before.png`: plot pad in its 0.105.0 zone accent look (D15 before).
- `hatch_pad_idle.png`, `hatch_pad_ready.png`, `hatch_pad_hatching.png`: the three states in the
  plot palette (navy1 / navy3, cyan, blue).
- `contact_sheet.png`: all 8 frames. `reference_sheet.png` + `reference_sheet.md`: palette,
  model dimensions, reused ids, pad state table. `README.md`: file list.

Metric record: `devtools/qcpickupv81/render_metrics.json` (8 views, first view 8 studs, 3 carried
pack parts) and `render_report.json` (8 frames, softwareRender true, studioScreenshots false,
uploads 0).

## 7. What was not verified

- The renders are software approximations and are **not tested in Studio**; Studio look, the
  Beam ring, BillboardGui/HatchPadState replication and the carry weld are not checked in a live
  session.
- The applied place was never published; pickup sound, pickup effect, carried model, restock
  toggle and pad hatch were not run in a Roblox server. The check verifies place data, diffs and
  GameServer source blocks only.
- Proxy and part numbers are a static projection from source; the runtime peak (+1 transient
  pickup host) is estimated, not measured.
- The hatch pad meaning of "carrying a pack" (one in hand, or a secured pack in `data.carried`)
  is an interpretation — see the decision list.

## 8. Phone check list (once it is live)

1. Zone 1 podium at 8 studs: prompt shows "[E] / Take Pack" with the pack name.
2. Take a pack: the prompt disappears at once, then the pack box and the PackSign disappear together.
3. On pickup you hear one short whoosh and see a compact cyan ring at the pack position; no frame drop on the phone.
4. On the R15 body the pack appears on the back at once (grey body, navy band, cyan strip), and only one pack is shown.
5. Hatch a pack (30 s timer, 2.5 s pull, tap-to-land as before): the pack on your back disappears when the hatch ends.
6. Drop, secure, get caught or respawn with a pack: the carried pack disappears and the hands stay empty.
7. Wait 5 s on the empty podium: pack box and PackSign return together.
8. Plot hatch pad away from it: idle (navy). Stand on it with a pack: ready (cyan). While the 30 s hatch runs: hatching (blue); after it ends: back to idle (navy).
9. Stand on the pad with a secured pack: one pack opens per stand; step off and back on for the next.
10. Zone accents: the hatch pad never shows gold / mint / purple zone colours; those stay on the podium rings and gates.
11. Check the hatch still lands where you tap at the plot edge (clamp ±16).
12. Frame rate with 3 extra pack parts and the one pickup ring: no proxy warning on the phone.

## 9. Files delivered

- `devtools/qcpickupv81/`: `audit_qcpickupv81.luau`, `audit_v81.json`, `build_qcpickupv81.py`,
  `qcpickup_v81.json`, `QcPickupV81.luau`, `PackCarryV81.luau`, `PackCarryClient.luau`,
  `HatchPadClient.luau`, `apply_qcpickupv81.luau`, `check_qcpickupv81.luau`, `check_report.txt`,
  `check_report_applied.txt`, `rollback_qcpickupv81.json`, `render_qcpickupv81.py`,
  `render_report.json`, `render_metrics.json`.
- `devtools/tests/qcpickupv81_tests.luau` (19 tests, registered in `devtools/verify.mjs`).
- `promo/qcpickupv81/`: 8 frames, `contact_sheet.png`, `reference_sheet.png`,
  `reference_sheet.md`, `README.md`.
- `docs/QC_PICKUP_V81.md` (this file).
- `Place1.rbxl`: unchanged, byte-identical to main `e332f352`. No `.github` workflow file left on main.

## 10. Decisions for Azm

- Does "carrying a pack" on the pad mean a pack in hand only, or also a secured pack in the carried list? This pass accepts both.
- Should one stand open one pack (current choice) or all carried packs with a short cooldown?
- Keep the reused `whoosh` sound and `hatch_land_ring_v81` ring, or upload a dedicated pickup chime / sparkle later?
- Stage 1–3 are ready to apply; only the place-editing chat should run `apply_qcpickupv81.luau --apply` and publish.
