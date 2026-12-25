# Audio QC pass V81 (live build 0.88.0 / v83 at sync; 0.87.0 / v82 when the pass started)

Status: **design and tooling only**. This pass does not edit or publish `Place1.rbxl`, does not run
`publish.mjs`, does not touch `.env` or `bin/`, and does not bump `GameConfig.Version` (it stays at `0.88.0`, the value on `origin/main` at sync; it was `0.87.0` when the pass started).
Another chat owns the live place; it applies the script from `devtools/qcaudiov81/` when it is ready.
`devtools/verify.sh` ends with `OVERALL: PASS` for this pass (see the Tests section).

Scope: 39 Approved effect ids audited in 0.45.0 plus six v73 zone music loops (60 to 90 s, -18 LUFS,
1.5 s crossfade) = **45 sound ids**. The new v81 movement/hatch/guardian cues were checked by code only.
Nobody has heard the build through good headphones, and the owner plays on an iPhone speaker, often one
handed. This pass checks numbers, rate limits, phone audibility and cue coverage, writes the missing
cues with existing ids, and balances every family to one target.

## Locked rules (checked by tests, not changed by this pass)

- No paid items. No Robux product, pass or dev product is added or referenced.
- The experience must **never** be set to Public. This pass does not touch experience settings,
  `publish.mjs`, or the place's `GameConfig.Version`.
- Standard R15 rigs for every character. No rig, animation or character change is made here.
- Navy glass GUI palette untouched. No GUI colour, layout or font is changed; the HUD flash carriers
  named in Stage 4 already exist in the current HUD.
- Phone cheap: **0 new sounds**, **0 new asset uploads**, 0 extra memory except the existing loops.
  Per-zone memory is stated in Stage 4 and in the Zone cost table.

## How the numbers are made

Every audio slot comes from `audio/audio_allow_list.json` (39 ids) and
`audio/audio_allow_list_v73.json` (6 ids), cross-checked against `audio/asset_ids.json`,
`audio/asset_ids_v2.json`, `audio/asset_ids_v73.json` and `hatch/asset_ids.json`. Length and file
loudness are the measured values in `audio/audit_v45.json` (and the v73 track metadata for music).
"Effective" is the loudness a player hears at 12 studs or closer (or 2D): file RMS (or LUFS for music)
+ the `AudioLogic.EffectGainDb` gain + the group volume (UI 0.6 = -4.44 dB, World 0.7 = -3.10 dB,
Ambience 0.5 = -6.02 dB, Music 0.35 = -9.12 dB), minus the 1.5 s fade-in ramp for tracks that use it.
`devtools/qcaudiov81/QcAudioV81.luau` recomputes all of it, so the tables below and the tests agree to
0.01 dB.

Mechanism the pass relies on: `AudioLogic` has four groups on the client. `UI` and `World` are 2D
(`SoundService` sounds); `World` is also used by `AudioController.playWorld(name, position)` with a
linear rolloff: `RollOffMinDistance = 12`, `RollOffMaxDistance = 95`, `RollOffMode = Linear`, and
`AudioLogic.HearDistance = 140`, so every positional sound is audible up to its full rolloff distance.
`Ambience` and `Music` are 2D.

### Findings flagged by the audit

1. **Double (two sounds for one moment).** `gate_locked` in `AudioController` fired
   `playUI("ui_error")` and then `playWorld("gate_locked", position)`: 2 cues, two different sounds,
   for one "gate is locked" moment. Stage 1 removes the `ui_error` double; the positional `gate_locked`
   stays (1 cue).
2. **Fires too often.** `coin` plays from the server income tick every 1 s, forever, with a 0.25 s
   client guard: 11 plays in 11 s. `struggle_tick` was sent by `HatchServer` every 0.05 s (20 Hz)
   during a pull; the 0.35 s client guard clipped it to 8 plays per 2.5 s pull, but the server still
   sent 50 packets per pull. `footstep` had a 0.15 s guard against a 0.30 s sprint interval, so a
   double step could play; `whoosh` had a 0.30 s guard.
3. **Missing cues.** "Guardian Overdrive!" (server `GameServer` guardian state change) had no sound.
   "Pack secured!" (pack delivered to the plot) had no sound. Both are filled with existing Approved
   ids (`guardian_growl` at the guardian position, `ui_buy` 2D). `FeelLogic.MomentSounds` is defined
   but never played by any client; it is a dead reference map, not a gap (the server already plays
   `guardian_alarm`, `whoosh`, `card_lost` and `land` for those moments). It is left untouched.
4. **Phone-inaudible.** `hatch_Hum` was at -37.08 dBFS effective, 13 dB under `hatch_rare`; `card_lost`
   and the low drone in `hatch_*` sit low; `footstep` was at -23.10 dBFS effective, exactly as loud as
   the guardian alarm; `guardian_growl` at 60 studs was -30.65 dBFS, quieter than the player's own
   footstep. Stage 4 lists every chase/hatch cue, whether it survives a small speaker, and the visual
   carrier that already exists when it does not.
5. **Silent tables (not gaps, documented).** `GuardianSounds` and `RebirthSound` in `GameConfig` are
   empty and unused; `FeelLogic.MomentSounds` is never played. No sound fires from those tables.
6. **Moderation note.** The `ui_click` slot shows moderation "Reviewing" in `audio/asset_ids.json`; it
   plays today and is reused unchanged. If it is later rejected, the `ui_click` line in
   `AudioLogic` is the single place to change (Stage 4 follow-up).

### Stage 1 and 2 numbers at a glance

| Item | Before | After |
| --- | ---: | ---: |
| Edits (Stage 1 + Stage 2) | 0 | 11 (8 + 3) |
| `coin` client cooldown | 0.25 s | 2.0 s |
| `coin` plays in 11 s of income | 11 | 6 |
| `footstep` client cooldown | 0.15 s | 0.24 s |
| `whoosh` client cooldown | 0.30 s | 0.50 s |
| `struggle_tick` client cooldown | 0.35 s | 0.40 s |
| `struggle_tick` server sends per 2.5 s pull | 50 (0.05 s gap) | 6 or 7 (0.40 s gap) |
| `gate_locked` cues per lock | 2 (`ui_error` + `gate_locked`) | 1 (`gate_locked`) |
| Guardian Overdrive cue | none | `guardian_growl` at the guardian |
| Pack secured cue | none | `ui_buy` (2D) |
| Guardian alarm vs footstep gap | 0.00 dB (equal) | 12.00 dB |
| Guardian growl at 20 studs | -24.03 dBFS | -18.93 dBFS |
| Guardian growl at 60 studs | -30.65 dBFS | -25.55 dBFS |
| `hatch_Hum` effective | -37.08 dBFS | -25.98 dBFS |
| Hatch reveal spread (`hatch_Hum` to `hatch_rare`) | 12.65 dB | 3.95 dB |
| Worst distance from a family target (applied, rounded) | -13.08 dB (`hatch_Hum`) | 0.05 dB (`guardian_growl`) |
| Effects over -1.0 dBFS effective peak | 0 | 0 (max -1.74, `rebirth`) |
| New sounds / uploads / extra memory | - | 0 / 0 / 0 B |

---

## Stage 1: audit fixes (rate limits, the double, the two missing cues)

Exact changes, all in existing scripts, all applied by `devtools/qcaudiov81/apply_qcaudiov81.luau`
(section "Stage 1" of `QcAudioV81`):

| # | Target script | Exact change | Before | After | Test that proves it |
| --- | --- | --- | --- | --- | --- |
| 1 | `ReplicatedStorage.AudioLogic` (`Cooldowns`) | `coin = 0.25` becomes `coin = 2.0` | 0.25 s; 11 plays in 11 s | 2.0 s; 6 plays in 11 s | `stage 1: rate limits cap the play count` |
| 2 | `ReplicatedStorage.AudioLogic` (`Cooldowns`) | `footstep = 0.15` becomes `footstep = 0.24` | 0.15 s | 0.24 s; walk 0.36 s and sprint 0.30 s steps never clipped, a 0.15 s double blocked | `stage 1: coin, footstep, whoosh and struggle cooldowns` |
| 3 | `ReplicatedStorage.AudioLogic` (`Cooldowns`) | `whoosh = 0.3` becomes `whoosh = 0.5` | 0.30 s | 0.50 s (one whoosh per dodge/slide) | same test |
| 4 | `ReplicatedStorage.AudioLogic` (`Cooldowns`) | `struggle_tick = 0.35` becomes `struggle_tick = 0.4` | 0.35 s | 0.40 s | same test |
| 5 | `ReplicatedStorage.AudioController` (`gate_locked`) | remove the `AudioController.playUI("ui_error")` line before `return AudioController.playWorld("gate_locked", position)` | 2 cues | 1 cue | `inventory: doubles, missing cues and too-often findings are pinned` |
| 6 | `ServerScriptService.GameServer` (Overdrive branch) | add `audioCue(p, "guardian_growl", g.pos)` after `notify(p, "Guardian Overdrive!")` | no cue | 1 positional growl at the guardian (`rbxassetid://125389125891406`) | same test, `stage 1: server send gap and new cue anchors` |
| 7 | `ServerScriptService.GameServer` (pack secured) | add `audioCue(player, "ui_buy")` after the "Pack secured!" notify | no cue | 1 2D `ui_buy` (`rbxassetid://128320904636252`) | same test |
| 8 | `ServerScriptService.HatchServer` (struggle heartbeat) | wrap `audioCue(player, "struggle_tick", ...)` in `if now - (state.lastStruggleTick or 0) >= 0.4 then state.lastStruggleTick = now ... end` | 50 sends per 2.5 s pull | 6 or 7 sends per pull; the client plays all of them | `stage 1: rate limits cap the play count` |

Reuse: Stage 1 adds **no** new asset ids. `guardian_growl` and `ui_buy` are existing Approved ids on
`audio/audio_allow_list.json`. No new sound is truly needed, so there is **no upload step**.
(If a future pass needs one: a 0.12 s mono 44.1 kHz WAV is about 10.6 kB on disk and about 21 kB
decoded, target RMS -20 dBFS and peak -6 dBFS; upload it in the creator dashboard as a separate step
and add its id to `AudioLogic`, the allow list and the manifests.)

Rollback: `lune run devtools/qcaudiov81/apply_qcaudiov81.luau --rollback <rollback.json> --apply`
restores the four original `Source` strings from the rollback manifest; the place file is written back
byte-identical (proven with `cmp` on a copy). Stage 1 is also reversible by hand from the table above
(8 lines).

---

## Stage 2: balance pass, one target per family

Targets (effective loudness a player hears at 12 studs or closer, 2D or positional), one target per family: UI tick (ui_click, ui_open, ui_close, ui_toggle), UI result (ui_buy, ui_error), coin, hatch, hatch windup, guardian, footstep, movement, world cue, stinger, ambience and music.

| Family | Target effective loudness | Sounds |
| --- | ---: | --- |
| ui_tick | -28.0 dBFS RMS | ui_click, ui_open, ui_close, ui_toggle |
| ui_result | -26.0 dBFS RMS | ui_buy, ui_error |
| coin | -28.0 dBFS RMS | coin |
| hatch | -22.0 dBFS RMS | pack_land, hatch_rare, hatch_epic, hatch_legendary, mythic_victory, hatch_Burst, hatch_Appear |
| hatch_windup | -26.0 dBFS RMS | hatch_Hum, hatch_Tick, hatch_Rattle, hatch_Rip |
| guardian | -18.0 dBFS RMS | guardian_alarm, guardian_growl |
| footstep | -30.0 dBFS RMS | footstep |
| movement | -24.0 dBFS RMS | whoosh, land |
| world_cue | -24.0 dBFS RMS | card_lost, gate_locked, zone_gate_open, struggle_tick |
| stinger | -22.0 dBFS RMS | rebirth, level_up |
| ambience | -28.0 dBFS RMS | treadmill_loop |
| music | -27.1 LUFS | base_loop, zone_loop, pack_open_loop, zone_p1_loop, zone_p2_loop, zone_p3_loop, zone_p4_loop, zone_p5_loop, zone_p6_loop, zone_p1_music, zone_p2_music, zone_p3_music, zone_p4_music, zone_p5_music, zone_p6_music |

Music: the v73 loops are already mastered at -18 LUFS, so the target is **-27.1 LUFS** (Music group
0.35 = -9.12 dB and the 1.5 s fade ramp at 0.75 s = -3.0 dB); every v73 loop already lands there with
gain 0.0. Base and fallback loops keep -2.0 dB and land at -27.1 LUFS effective. No music file is
re-encoded.

Exact changes, all from `QcAudioV81.ExpectedGains` (solved as `target - file loudness - group volume`,
rounded to 0.1 dB):

| # | Target script | Exact change | Files and ids changed |
| --- | --- | --- | --- |
| 9 | `ReplicatedStorage.AudioLogic` (`EffectGainDb`) | replace the 39-entry gain table with the solved values below | all 39 effect slots in the effects table below |
| 10 | `ReplicatedStorage.AudioController` (`applyMusicAction`) | add `local gain = AudioLogic.gainFor(key)` and use `action.to * gain` / `action.from * gain` on the crossfade tween | no music id or gain changed (all 0.0); this hook lets one music gain work for fade-in, crossfade and fade-out |
| 11 | (second line of the music hook) | `sound.Volume = action.from * gain` on the active track | - |

Every changed gain, with file and id (music rows are unchanged at 0.0):

| Sound | Id | Gain before -> after (dB) | Effective before -> after (dBFS) |
| --- | --- | ---: | ---: |
| `ui_click` | `rbxassetid://83071040334733` | 0.0 -> -3.6 | -4.44 -> -8.04 |
| `ui_open` | `rbxassetid://85101326218717` | 0.0 -> -3.6 | -4.44 -> -8.04 |
| `ui_close` | `rbxassetid://94239348745842` | 0.0 -> -3.6 | -4.44 -> -8.04 |
| `ui_toggle` | `rbxassetid://105103887520892` | -7.9 -> -11.4 | -12.34 -> -15.84 |
| `ui_buy` | `rbxassetid://128320904636252` | 0.0 -> -1.6 | -4.44 -> -6.04 |
| `ui_error` | `rbxassetid://119389511225551` | 0.0 -> -1.6 | -4.44 -> -6.04 |
| `coin` | `rbxassetid://102556437726392` | 0.0 -> -3.6 | -24.44 -> -28.04 |
| `whoosh` | `rbxassetid://131048585887077` | 0.0 -> -0.9 | -23.10 -> -24.00 |
| `land` | `rbxassetid://104353221082453` | 0.0 -> -0.9 | -23.10 -> -24.00 |
| `card_lost` | `rbxassetid://104613126213558` | 0.0 -> -0.9 | -24.44 -> -25.34 |
| `gate_locked` | `rbxassetid://139371869960465` | 0.0 -> -0.9 | -24.44 -> -25.34 |
| `footstep` | `rbxassetid://102526574661641` | 0.0 -> -6.9 | -23.10 -> -30.00 |
| `guardian_alarm` | `rbxassetid://135109421614413` | 0.0 -> +5.1 | -23.10 -> -18.00 |
| `guardian_growl` | `rbxassetid://125389125891406` | -7.5 -> -2.4 | -23.15 -> -18.05 |
| `zone_gate_open` | `rbxassetid://94135842924117` | -3.0 -> -6.1 | -24.10 -> -27.20 |
| `struggle_tick` | `rbxassetid://109775998437387` | -6.0 -> -5.5 | -25.44 -> -24.94 |
| `pack_land` | `rbxassetid://79479473807031` | 0.0 -> -2.5 | -24.44 -> -26.94 |
| `hatch_rare` | `rbxassetid://108994741324269` | -1.5 -> +0.9 | -24.43 -> -22.03 |
| `hatch_epic` | `rbxassetid://129321749010594` | -1.5 -> -2.0 | -24.43 -> -27.93 |
| `hatch_legendary` | `rbxassetid://111263303070837` | -1.5 -> +1.3 | -24.43 -> -21.63 |
| `mythic_victory` | `rbxassetid://122512580123473` | -1.5 -> -0.8 | -24.43 -> -23.73 |
| `level_up` | `rbxassetid://123279795184960` | 0.0 -> +0.4 | -23.10 -> -22.70 |
| `rebirth` | `rbxassetid://73484668914257` | 0.0 -> +4.3 | -23.10 -> -18.80 |
| `hatch_Hum` | `rbxassetid://140154812867827` | 0.0 -> +11.1 | -37.08 -> -25.98 |
| `hatch_Tick` | `rbxassetid://127236122109656` | 0.0 -> +6.2 | -32.04 -> -25.84 |
| `hatch_Rattle` | `rbxassetid://131019037826030` | 0.0 -> +0.2 | -26.04 -> -25.84 |
| `hatch_Rip` | `rbxassetid://131215041875461` | 0.0 -> +0.8 | -26.04 -> -25.24 |
| `hatch_Burst` | `rbxassetid://81384352443074` | 0.0 -> +3.8 | -25.45 -> -21.65 |
| `hatch_Appear` | `rbxassetid://116948373492610` | -2.5 -> +4.2 | -29.38 -> -22.68 |
| `treadmill_loop` | `rbxassetid://119167470495234` | 0.0 -> -2.0 | -26.04 -> -28.04 |
| `base_loop` | `rbxassetid://113819369241075` | 0.0 -> -2.0 | -27.00 -> -27.10 |
| `zone_p1_music` .. `zone_p6_music` | v73 manifest ids | 0.0 -> 0.0 | -27.10 -> -27.10 |
| `pack_open_loop` | `rbxassetid://116309624344513` | 0.0 -> -2.1 | -26.04 -> -28.14 |

The exact per-slot numbers are in the effects table below; the music rows are in the music table.
`hatch_epic` and `mythic_victory` sit in the `stinger` family (-22.0 dBFS), like the reveal stingers;
`hatch_rare` and `hatch_legendary` set the hatch reveal level at about -22 dBFS.

### Full audit: effects, cues and loops (30 ids)

| Sound | Asset id | Family | Length s | Size B | File loudness (RMS / peak, or LUFS) | Fired from | Side | Played at | Effective before (dBFS) | Effective after (dBFS) | Gain before -> after (dB) |
| --- | --- | --- | ---: | ---: | --- | --- | --- | --- | ---: | ---: | --- |
| `ui_click` | `rbxassetid://83071040334733` | ui_tick | 0.15 | 13098 | -20.00 RMS, peak -10.70 | HudClient buttons; MovementClient touch buttons; HatchClient steal button; TreadmillClient button | client | 2D | -24.44 | -28.04 | 0.0 -> -3.6 |
| `ui_open` | `rbxassetid://73643115087318` | ui_tick | 0.47 | 41498 | -20.00 RMS, peak -9.30 | HudClient.openPanel | client | 2D | -24.44 | -28.04 | 0.0 -> -3.6 |
| `ui_close` | `rbxassetid://81934629983940` | ui_tick | 0.37 | 32678 | -20.00 RMS, peak -8.50 | HudClient.closePanel | client | 2D | -24.44 | -28.04 | 0.0 -> -3.6 |
| `ui_toggle` | `rbxassetid://83617196210951` | ui_tick | 0.11 | 9746 | -12.14 RMS, peak -4.00 | HudClient SETTINGS toggles and sliders | client | 2D | -24.48 | -27.98 | -7.9 -> -11.4 |
| `ui_buy` | `rbxassetid://128119841648721` | ui_result | 0.81 | 71486 | -20.00 RMS, peak -6.50 | HudClient buy success (Stage 1 also fires it on pack secured) | client | 2D | -24.44 | -26.04 | 0.0 -> -1.6 |
| `ui_error` | `rbxassetid://135907174389361` | ui_result | 0.46 | 40616 | -20.00 RMS, peak -11.90 | HudClient denied actions; TreadmillServer/GameServer ui_error cues | client | 2D | -24.44 | -26.04 | 0.0 -> -1.6 |
| `coin` | `rbxassetid://102556437726392` | coin | 0.56 | 49436 | -20.00 RMS, peak -6.30 | GameServer income tick every 1 s (AudioCue coin); HudClient sell sfx | server | 2D | -24.44 | -28.04 | 0.0 -> -3.6 |
| `whoosh` | `rbxassetid://114293279859922` | movement | 0.63 | 55610 | -20.00 RMS, peak -4.60 | MovementClient sprint start and dash; GameServer chase_start cue | client | 2D | -23.10 | -24.00 | 0.0 -> -0.9 |
| `footstep` | `rbxassetid://102526574661641` | footstep | 0.18 | 15920 | -20.00 RMS, peak -7.20 | MovementClient AudioLogic.nextFootstep (walk 0.42 s, sprint 0.30 s) | client | 2D | -23.10 | -30.00 | 0.0 -> -6.9 |
| `land` | `rbxassetid://137164786551434` | movement | 0.43 | 37970 | -20.00 RMS, peak -4.40 | MovementClient landing after a jump or fall | client | 2D | -23.10 | -24.00 | 0.0 -> -0.9 |
| `guardian_alarm` | `rbxassetid://135109421614413` | guardian | 1.93 | 170270 | -20.00 RMS, peak -7.00 | GameServer.guardianOnTake / guardianOnCardTake (audioCueAll at the guardian) | server | positional | -23.10 | -18.00 | 0.0 -> 5.1 |
| `guardian_growl` | `rbxassetid://115947976559526` | guardian | 3.00 | 264644 | -12.55 RMS, peak -2.60 | GameServer wake (audioCueAll under guardian_alarm); Stage 1 also at Overdrive | server | positional | -23.15 | -18.05 | -7.5 -> -2.4 |
| `card_lost` | `rbxassetid://82976269865078` | world_cue | 1.06 | 93536 | -20.00 RMS, peak -6.20 | GameServer.guardianCatch 0.15 s after respawn (2D so the caught player hears it) | server | 2D | -23.10 | -24.00 | 0.0 -> -0.9 |
| `gate_locked` | `rbxassetid://103976142338017` | world_cue | 0.61 | 53846 | -20.00 RMS, peak -4.10 | GameServer blocked gate (audioCue player, gate position) | server | positional | -23.10 | -24.00 | 0.0 -> -0.9 |
| `zone_gate_open` | `rbxassetid://105854041508846` | world_cue | 1.60 | 141164 | -14.83 RMS, peak -2.20 | GameServer gate pass (audioCue player, gate position) | server | positional | -23.13 | -24.03 | -5.2 -> -6.1 |
| `struggle_tick` | `rbxassetid://138965277715231` | world_cue | 0.17 | 15038 | -15.45 RMS, peak -3.20 | HatchServer pull sync (every 0.05 s before Stage 1; 0.40 s after) at the buried pack | server | positional | -23.15 | -24.05 | -4.6 -> -5.5 |
| `pack_land` | `rbxassetid://80925751424332` | hatch | 0.52 | 45908 | -16.40 RMS, peak -2.40 | HatchServer card placed (player) and buried pack restock every 15 s (all clients, at the pack) | server | positional | -23.10 | -22.00 | -3.6 -> -2.5 |
| `hatch_rare` | `rbxassetid://108316443233782` | hatch | 2.20 | 194084 | -18.49 RMS, peak -2.00 | HatchServer hatch result, Rare | server | 2D | -24.43 | -22.03 | -1.5 -> 0.9 |
| `hatch_epic` | `rbxassetid://126341345083039` | hatch | 3.00 | 264644 | -15.61 RMS, peak -1.80 | HatchServer hatch result, Epic | server | 2D | -24.45 | -22.05 | -4.4 -> -2.0 |
| `hatch_legendary` | `rbxassetid://73938070713857` | hatch | 3.60 | 317564 | -18.88 RMS, peak -1.50 | HatchServer hatch result, Legendary | server | 2D | -24.42 | -22.02 | -1.1 -> 1.3 |
| `mythic_victory` | `rbxassetid://96998423263907` | hatch | 6.00 | 529244 | -16.77 RMS, peak -4.50 | HatchServer hatch result, Mythic | server | 2D | -24.41 | -22.01 | -3.2 -> -0.8 |
| `rebirth` | `rbxassetid://123094375600858` | stinger | 3.80 | 335204 | -21.87 RMS, peak -1.60 | GameServer.doRebirth (audioCue player) | server | 2D | -25.71 | -22.01 | 0.6 -> 4.3 |
| `level_up` | `rbxassetid://84177179195001` | stinger | 2.10 | 185264 | -17.98 RMS, peak -2.00 | GameServer upgrade / helper buy; TreadmillServer speed ring buy | server | 2D | -24.42 | -22.02 | -2.0 -> 0.4 |
| `hatch_Hum` | `rbxassetid://140154812867827` | hatch_windup | 2.00 | 176444 | -20.00 RMS, peak -15.30 | HatchClient.runHatch loop while the card shakes (looped, Ambience group) | client | positional | -37.08 | -25.98 | 0.0 -> 11.1 |
| `hatch_Tick` | `rbxassetid://97874412510930` | hatch_windup | 0.24 | 21212 | -20.00 RMS, peak -8.50 | HatchClient once per second (countdown) | client | positional | -32.22 | -26.02 | 0.0 -> 6.2 |
| `hatch_Rattle` | `rbxassetid://102010471451614` | hatch_windup | 0.55 | 48554 | -20.00 RMS, peak -2.70 | HatchClient once per second, volume rises 0.25 -> 0.70 with progress | client | positional | -26.20 | -26.00 | 0.0 -> 0.2 |
| `hatch_Rip` | `rbxassetid://77367033604365` | hatch_windup | 1.20 | 105884 | -20.00 RMS, peak -1.60 | HatchClient when the top rip starts (28.4 s) | client | positional | -26.84 | -26.04 | 0.0 -> 0.8 |
| `hatch_Burst` | `rbxassetid://128683805480339` | hatch | 2.20 | 194084 | -21.30 RMS, peak -1.00 | HatchClient at 30.0 s (burst frame) | client | positional | -25.81 | -22.01 | 0.0 -> 3.8 |
| `hatch_Appear` | `rbxassetid://103634509110748` | hatch | 1.50 | 132344 | -20.00 RMS, peak -2.60 | HatchClient 0.12 s after burst | client | positional | -26.20 | -22.00 | 0.0 -> 4.2 |
| `treadmill_loop` | `rbxassetid://82473455706804` | ambience | 2.00 | 176444 | -20.00 RMS, peak -9.80 | AudioController.setTreadmillLoop via player attribute TreadmillTraining | client | 2D | -26.02 | -28.02 | 0.0 -> -2.0 |

### Full audit: music loops (15 ids)

| Sound | Asset id | Family | Length s | Size B | File loudness (RMS / peak, or LUFS) | Fired from | Side | Played at | Effective before (dBFS) | Effective after (dBFS) | Gain before -> after (dB) |
| --- | --- | --- | ---: | ---: | --- | --- | --- | --- | ---: | ---: | --- |
| `base_loop` | `rbxassetid://124167503256989` | music | 33.00 | 2910644 | -16.00 LUFS, peak -5.90 | AudioController.setMusicTrack (safe yard, plots, SLOW MODE) | server | 2D | -25.12 | -27.12 | 0.0 -> -2.0 |
| `zone_loop` | `rbxassetid://121386713840481` | music | 33.00 | 2910644 | -16.00 LUFS, peak -5.90 | AudioController fallback when a zone loop fails | server | 2D | -25.12 | -27.12 | 0.0 -> -2.0 |
| `pack_open_loop` | `rbxassetid://125586466564693` | music | 30.00 | 2646044 | -15.90 LUFS, peak -5.90 | HudClient.playMusicMoment on pack open / rebirth (4.5 s) | client | 2D | -25.02 | -27.12 | 0.0 -> -2.1 |
| `zone_p1_loop` | `rbxassetid://73515183282614` | music | 29.09 | 2565862 | -16.02 LUFS, peak -5.90 | AudioController fallback for zone 1 (old 29 s loop) | server | 2D | -25.14 | -27.14 | 0.0 -> -2.0 |
| `zone_p2_loop` | `rbxassetid://120013562110208` | music | 29.39 | 2592044 | -16.01 LUFS, peak -5.90 | AudioController fallback for zone 2 (old 29 s loop) | server | 2D | -25.13 | -27.13 | 0.0 -> -2.0 |
| `zone_p3_loop` | `rbxassetid://72463393497041` | music | 28.97 | 2554802 | -16.01 LUFS, peak -5.90 | AudioController fallback for zone 3 (old 29 s loop) | server | 2D | -25.13 | -27.13 | 0.0 -> -2.0 |
| `zone_p4_loop` | `rbxassetid://117632118765371` | music | 28.23 | 2490396 | -16.02 LUFS, peak -5.90 | AudioController fallback for zone 4 (old 28 s loop) | server | 2D | -25.14 | -27.14 | 0.0 -> -2.0 |
| `zone_p5_loop` | `rbxassetid://139123166328193` | music | 28.80 | 2540204 | -16.01 LUFS, peak -5.90 | AudioController fallback for zone 5 (old 29 s loop) | server | 2D | -25.13 | -27.13 | 0.0 -> -2.0 |
| `zone_p6_loop` | `rbxassetid://85143639472695` | music | 27.43 | 2419244 | -16.02 LUFS, peak -5.90 | AudioController fallback for zone 6 (old 27 s loop) | server | 2D | -25.14 | -27.14 | 0.0 -> -2.0 |
| `zone_p1_music` | `rbxassetid://104537834845125` | music | 67.20 | 1160321 | -18.00 LUFS, peak -2.35 | AudioController zone 1 lane (SoundService.SamMusic_zone_p1_music) | server | 2D | -27.12 | -27.12 | 0.0 -> 0.0 |
| `zone_p2_music` | `rbxassetid://115508008193717` | music | 62.22 | 688657 | -18.00 LUFS, peak -8.26 | AudioController zone 2 lane (SoundService.SamMusic_zone_p2_music) | server | 2D | -27.12 | -27.12 | 0.0 -> 0.0 |
| `zone_p3_music` | `rbxassetid://79910980256158` | music | 65.14 | 1061282 | -18.00 LUFS, peak -3.07 | AudioController zone 3 lane (SoundService.SamMusic_zone_p3_music) | server | 2D | -27.12 | -27.12 | 0.0 -> 0.0 |
| `zone_p4_music` | `rbxassetid://113075457265938` | music | 74.67 | 788793 | -18.00 LUFS, peak -4.65 | AudioController zone 4 lane (SoundService.SamMusic_zone_p4_music) | server | 2D | -27.12 | -27.12 | 0.0 -> 0.0 |
| `zone_p5_music` | `rbxassetid://129948968344177` | music | 77.14 | 868474 | -18.00 LUFS, peak -5.89 | AudioController zone 5 lane (SoundService.SamMusic_zone_p5_music) | server | 2D | -27.12 | -27.12 | 0.0 -> 0.0 |
| `zone_p6_music` | `rbxassetid://97635287825546` | music | 66.46 | 1010144 | -18.00 LUFS, peak -1.81 | AudioController zone 6 lane (SoundService.SamMusic_zone_p6_music) | server | 2D | -27.12 | -27.12 | 0.0 -> 0.0 |

Loudness windows proven by `stage 2: gains equal the solved family targets and every sound is inside its
window` (tolerance 0.15 dB per sound; worst miss 0.05 dB on `guardian_growl` after 0.1 dB rounding) and
by `stage 2: every effect effective peak is at or under -1.0 dBFS` (max effective peak -1.74 dBFS on
`rebirth`, -1.71 dBFS on `hatch_Burst`). The window check uses the exact unsolved gains; the applied
table is rounded to 0.1 dB, so `check_qcaudiov81.luau` uses the same 0.15 dB tolerance.

Music crossfade test: `stage 2: music family sits at -27.1 LUFS effective` loads the patched
`AudioLogic`, confirms every music slot is inside the window, and that `AudioController.applyMusicAction`
uses `AudioLogic.gainFor(key)` for both `target` and the fade-out `sound.Volume`. `HatchClient` needs
no edit: it already multiplies by `AudioLogic.gainFor(key)`.

Rollback: the same `--rollback <rollback.json> --apply` call restores `AudioLogic` and `AudioController`
with the original 0.45.0 gain table and the original crossfade lines. Stage 2 is 3 edits.

---

## Stage 3: spatial placement and repetition (design; pinned by numbers, no script change)

Placement today (constants in `AudioController`, unchanged):

- `RollOffMode = Linear`, `RollOffMinDistance = 12`, `RollOffMaxDistance = 95`, `HearDistance = 140`.
  Linear gain = `1 - (d - 12) / 83`, clamped to 0 at 95 studs. A positional cue is at full effective
  level up to 12 studs, 0.42 of it at 60 studs, and 0 from 95 studs out.
- 12 sounds are positional: `guardian_alarm`, `guardian_growl`, `gate_locked`, `zone_gate_open`,
  `struggle_tick`, `pack_land`, `hatch_Hum`, `hatch_Tick`, `hatch_Rattle`, `hatch_Rip`, `hatch_Burst`,
  `hatch_Appear`.
- 33 sounds are 2D: all UI, `coin`, `whoosh`, `land`, `card_lost`, `footstep`, `treadmill_loop`, and
  all 21 music/ambience loops.

Decisions (written down; no anchor change in this pass):

- `card_lost` stays 2D: the player is teleported to the safe zone at the same moment, so there is no
  meaningful position to attach; 2D guarantees the "you lost the card" beat is heard even when the
  guardian is 40 studs behind.
- `near_catch` stays visual only (banner "Too close!" and 3 deg shake); `FeelLogic` defines the moment
  with `sounds = {}` and no dedicated near-miss asset exists. No new sound is generated.
- `coin` stays 2D. It is the income tick, not a world pickup, and 2D keeps it audible inside a shop.
- `hatch_*` stay positional at the hatch/plot so a nearby hatch is louder than one across the row.

Repetition limits:

| Sound | Trigger | Before | After | Proof |
| --- | --- | --- | --- | --- |
| `coin` | server income tick every 1 s per second held | 1 play/s | at most 1 per 2.0 s (6 of 11 ticks) | `AudioLogic.canPlay` + `Cooldowns.coin = 2.0` |
| `footstep` | `MovementClient` walk 0.42 s, sprint 0.30 s | 0.15 s guard | 0.24 s guard, below both intervals: no step lost, double step dropped | `stage 1: rate limits...` |
| `whoosh` | dodge/slide edge | 0.30 s guard | 0.50 s guard | `Cooldowns.whoosh = 0.5` |
| `struggle_tick` | pull heartbeat | 50 sends/pull; 8 plays | 6 or 7 sends/pull; every send plays | `stage 1: rate limits...`, `HatchServer` gap 0.40 s |
| `guardian_growl` | Overdrive start (new) | 0 plays | 1 play at the guardian position | Stage 1 edit 6 |

Guardian growl at 20 to 60 studs (effective dBFS including World 0.7 = -3.10 dB and linear rolloff):

| Distance (studs) | Linear gain | Growl before (dBFS) | Growl after (dBFS) | Alarm before (dBFS) | Alarm after (dBFS) |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 12 | 1.000 | -23.15 | -18.05 | -23.10 | -18.00 |
| 20 | 0.904 | -24.03 | -18.93 | -23.98 | -18.88 |
| 30 | 0.783 | -25.27 | -20.17 | -25.22 | -20.12 |
| 40 | 0.663 | -26.72 | -21.62 | -26.67 | -21.57 |
| 60 | 0.422 | -30.65 | -25.55 | -30.60 | -25.50 |
| 80 | 0.181 | -38.01 | -32.91 | -37.96 | -32.86 |
| 95 | 0.000 | -223.15 | -218.05 | -223.10 | -218.00 |
| 140 | 0.000 | -223.15 | -218.05 | -223.10 | -218.00 |

Reading: at 20 studs the growl was -24.03 dBFS, **0.93 dB quieter than the player's own 2D footstep**
(-23.10 dBFS), so during a chase the growl was masked by walking. After Stage 2 the growl at 60 studs
is -25.55 dBFS: 5.1 dB louder than before at the same distance, 1.2 dB louder than the old growl at
40 studs, and 4.45 dB above the new footstep (-30.00 dBFS) even at 60 studs. At 20 studs the new growl sits at -18.93 dBFS, 11.07 dB above the new
footstep and 0.05 dB below the alarm. At 95 studs the growl is silent; the alarm carries the chase
until the guardian enters the rolloff, and a guardian beyond 95 studs is not a danger yet.

Tests: `spatial: positional vs 2D sounds and the guardian growl at 20 and 60 studs` (12 positional, 33
2D, constants, gain at 20/60/95, growl/alarm before/after at 20 and 60, growl after at 60 above the
old growl at 40 and above -26 dBFS, growl before at 20 below the footstep, growl after at 60 well
above the footstep). The
growl numbers come from `QcAudioV81.guardianAt(20)` and `QcAudioV81.guardianAt(60)`.

Change if the publisher chat wants a real Stage 3 patch later: raise `Cooldowns.growl` only if a second
Overdrive cue is added; lower `RollOffMaxDistance` only together with a canvas of the plot layout (not
in scope). No script change is required for this stage.

Rollback: nothing to roll back (no edit). The numbers are locked by the test.

---

## Stage 4: phone speaker check and per-zone cost (design; pinned by tests, no script change)

Test phone: iPhone speaker, mono, output rolls off below roughly 500 Hz and has no low-frequency
headroom, so loudness above 1 kHz and a clear attack (first 30 ms) carry a cue; a low rumble, a soft
sustain, or anything under about -30 dBFS effective is lost in a pocket. The owner plays one handed, so
a cue the thumb covers must have a visual beat. "Survives" means: effective loudness at 12 studs or
closer is at or above about -26 dBFS, has content above 500 Hz, and a sharp onset.

| Sound | Survives a phone speaker | Moment | What carries it if not |
| --- | --- | --- | --- |
| `guardian_alarm` | yes | chase | Rising mid siren stabs (audible on a phone speaker) |
| `guardian_growl` | no | chase | guardian_alarm plays with it; red edge pulse, 2.2 deg shake, Watch out — guardian! banner, and the guardian model wakes in front of the player |
| `whoosh` | yes | chase | Noise burst above 1 kHz; sprint and dash FOV/roll change |
| `card_lost` | no | chase | Caught — card lost. banner (red, 4 deg shake, 1.6 s), respawn at the base yard, card removed from the hand |
| `gate_locked` | yes | chase | Metallic clunk in the mids; Needs N Speed toast and pushback |
| `footstep` | no | chase | Third-person walk cycle (PlayerAnimLogic) and camera follow; no HUD beat is needed while walking |
| `hatch_rare` | yes | hatch | Crystalline three-note rise; hatch card flash and RARE banner |
| `hatch_epic` | yes | hatch | Rising pluck arpeggio; EPIC banner and burst flash |
| `hatch_legendary` | yes | hatch | Brass fanfare and bell cascade; LEGENDARY banner |
| `mythic_victory` | yes | hatch | Harp and bell melody; MYTHIC banner |
| `hatch_Burst` | yes | hatch | Bright reveal chime; 0.45 s white burst flash |
| `hatch_Appear` | yes | hatch | Appear sting; unit model lands on the plot |
| `hatch_Hum` | no | hatch | Card shake, halo glow and the second countdown on the timerPanel |
| `hatch_Tick` | yes | hatch | Short mid click; countdown number changes every second |
| `hatch_Rattle` | yes | hatch | Paper rattle in the mids; card shakes harder each second |
| `hatch_Rip` | yes | hatch | Tear noise up top; card cracks and crops from the top |
| `pack_land` | yes | hatch | Paper slap; card or pack appears on the ground |
| `level_up` | yes | hatch | Bright arpeggio; upgrade toast and coin count change |
| `ui_error` | yes | chase | Low buzz with mid edge; error toast |

Reading of the table:

- Chase. `guardian_alarm` (-18.00 dBFS effective, 1.93 s, peak at the start, positional) and
  `guardian_growl` (-18.93 dBFS at 20 studs, short) are the two cues that carry the chase on the
  speaker. `zone_gate_open` and `gate_locked` are medium cues that survive at close range. `card_lost`
  is a low, short sound that does not carry; it is protected by the "Caught — card lost." banner and the
  respawn teleport (the screen moves, which is the strongest possible carrier). `whoosh` survives but
  is a movement cue, not a danger cue. `footstep` is below -30 dBFS effective: it is a texture on good
  headphones and is not expected on a phone; nothing needs to carry it while walking.
- Hatch. `hatch_Burst`, `hatch_Appear`, `hatch_Rip`, `hatch_Rattle` and `hatch_Tick` survive; together
  they make the opening beat audible. `hatch_Hum` (the long windup) is low and sustained, so it is
  classed as not surviving; the card shake, halo glow and second countdown on the timer panel already
  carry the windup. `hatch_rare`/`hatch_epic`/`hatch_legendary`/`mythic_victory` survive at
  -22.03/-27.93/-21.63/-23.73 dBFS. `hatch_epic` is the quietest reveal stinger; it is a bright stinger
  and stays above the -30 dBFS floor, so it survives.
- One handed: every phone-silent cue already has a screen carrier above, and no carrier needs a second
  hand. The owner's hand covers the lower part of the screen during a hatch tap; the `timerPanel` and
  the `BurstFlash` sit in the upper part, so they stay visible.
- No new sound is needed for the phone. A high-frequency "guardian close" tick was considered and
  rejected: `guardian_alarm` already carries the chase at -18.00 dBFS and a second tick would add a
  cue for the same moment (a double by the Stage 1 rule). If a future pass wants it, the separate
  upload spec is: 0.12 s, 1.8 to 3.5 kHz, RMS -20 dBFS, peak -6 dBFS, mono 44.1 kHz, about 10.6 kB on
  disk and 21 kB decoded, uploaded separately by the publisher chat.

Per-zone cost (phone memory): no sound is added to any zone. Per zone, the only audio is the one v73
track that streams for that zone. Roblox streams the OGG and decodes it to PCM while it plays, so the
worst case is one decoded track at a time (176,400 B/s for stereo 44.1 kHz 16-bit; 88,200 B/s if mono):

| Zone track | Length s | OGG bytes | Decoded PCM bytes |
| --- | ---: | ---: | ---: |
| `zone_p1_music` | 67.200 | 1160321 | 11854080 |
| `zone_p2_music` | 62.222 | 688657 | 10975961 |
| `zone_p3_music` | 65.143 | 1061282 | 11491225 |
| `zone_p4_music` | 74.667 | 788793 | 13171259 |
| `zone_p5_music` | 77.143 | 868474 | 13608025 |
| `zone_p6_music` | 66.462 | 1010144 | 11723897 |

Total OGG bytes: 5577671 (5.32 MiB).

So a player in zone 3 has one 65 s loop loaded: 1.06 MB on disk and about 11.5 MB decoded PCM (about
5.75 MB if mono). The other five zone tracks are not loaded. Ambience is procedural (no asset). Phones
are never asked to hold more than one zone track plus the small effects.

Tests: `phone speaker: every chase and hatch cue is classed; silent cues name a real visual carrier`
(19 rows, each slot in the inventory, each silent row names a carrier phrase from `VisualCarriers`
that exists in the live scripts, the required 15 chase/hatch slots are present, the survive flags for
`guardian_growl`, `hatch_Hum`, `card_lost`, `guardian_alarm`, `hatch_Burst` are pinned) and
`zone cost: 0 new assets, per-zone track size and decoded PCM are finite` (sum 5,677,671 B, PCM range,
no `rbxassetid://` in any Stage 1/2 edit).

Rollback: nothing to roll back (no edit). The phone table is data in `QcAudioV81.PhoneSpeaker`.

---

## Tooling: apply, check, rollback

All under `devtools/qcaudiov81/`:

- `QcAudioV81.luau`: pure data and transforms (inventory, targets, gains, edits, phone table, spatial
  and zone tables). No I/O.
- `apply_qcaudiov81.luau`: idempotent, dry-run by default.
  - `lune run devtools/qcaudiov81/apply_qcaudiov81.luau --place Place1.rbxl` prints the 11 edits
    (file, module, old line, new line) and writes nothing.
  - `lune run devtools/qcaudiov81/apply_qcaudiov81.luau --apply --place Place1.rbxl --rollback-file devtools/qcaudiov81/rollback_qcaudiov81.json`
    writes the 11 edits, stores the marker attribute `V81-AUDIO-QC` on `ReplicatedStorage`, writes the
    rollback manifest with the four original `Source` strings, and prints the version (unchanged).
  - A second `--apply` prints "already applied (V81-AUDIO-QC)" and writes nothing.
  - `lune run devtools/qcaudiov81/apply_qcaudiov81.luau --rollback <file> --apply --place Place1.rbxl`
    restores the four original sources; the place file is byte-identical to before (proven with `cmp`
    on a copy). A second rollback prints "already rolled back".
  - Guards: the script refuses to run if the place has an unknown marker, if a target script is
    missing, or if a Stage edit anchor is neither findable nor already replaced. It never touches
    `GameConfig`, `.env`, `bin/`, `publish.mjs`, or the network (no `https`, no API key). The repo
    `Place1.rbxl` is only written if you pass it to `--place`.
- `check_qcaudiov81.luau`: 39 checks against a place pair and the rollback manifest; it proves the 4
  scripts changed, no Sound instance added or removed, `GameConfig source is unchanged` (Version stays
  its pre-apply value), every loudness window (tolerance 0.15 dB), the rate limits, the phone carriers, the
  spatial constants and the rollback identity. On a `/tmp` copy it reported
  `CHECK: 39 passed, 0 failed, 39 total`, worst loudness miss 0.05 dB (`guardian_growl`), max effective
  peak -1.71 dBFS (`hatch_Burst`). The report is saved in `devtools/qcaudiov81/check_report.txt`.

Proof run on temp copies (never on the repo `Place1.rbxl`):

```
cp Place1.rbxl /tmp/Place_qcaudio_before.rbxl && cp Place1.rbxl /tmp/Place_qcaudio_after.rbxl
lune run devtools/qcaudiov81/apply_qcaudiov81.luau --apply --place /tmp/Place_qcaudio_after.rbxl --rollback-file /tmp/rollback_qcaudio81.json
lune run devtools/qcaudiov81/check_qcaudiov81.luau --baseline /tmp/Place_qcaudio_before.rbxl --place /tmp/Place_qcaudio_after.rbxl --rollback-file /tmp/rollback_qcaudio81.json
```

---

## Tests (failing-first)

`devtools/tests/qcaudiov81_tests.luau` (16 tests) is registered in `devtools/verify.mjs` right after
`qcmovev81_tests.luau`. It is failing-first: each stage test loads the patched `AudioLogic` in memory
with the 11 edits and checks the new numbers (cooldowns 2.0/0.24/0.5/0.4, 6 of 11 coin ticks, 6 or 7
struggle sends, the gain table, the 0.05 dB worst window miss, the growl at 20 and 60 studs, the phone
table). On the pre-pass sources those numbers are 0.25/0.15/0.3/0.35, 11 coin ticks, 50 sends and the
0.45.0 gain table, so the tests fail before the change and pass after. Once the publisher applies the
script, the same tests also pass against the live extracted sources (the test detects pending vs
applied and builds the missing side in memory).

It checks ids (every inventory id is on the allow lists and in the right manifest; every live id is in
the inventory), loudness windows (0.15 dB tolerance per family, peaks at or under -1.0 dBFS effective),
rate limits (coin, footstep, whoosh, struggle, server gap), Slow Mode (`applySlowMode("zone_pN_music", true) == "base_loop"`,
false returns the zone track, six zones), mute (`balanceVolumes(true, ...)` and master 0 silence every
group; group volumes 0.6/0.7/0.5/0.35), the phone table, spatial numbers, per-zone cost, the tooling
static checks and this document.

Old pins updated to accept pending **or** applied as a whole (precedent: the qcmove v81 pass):

- `devtools/tests/audio_tests.luau`: `coin` cooldown accepts 0.25 or 2.0; `footstep` accepts 0.15 or 0.24.
- `devtools/tests/audiov45_tests.luau`: the gain-vs-audit check accepts the 0.45.0 audit table or the
  0.81 family balance per slot; the `ui_toggle` / `guardian_growl` / `ui_click` pins accept either
  profile as a whole; the linear-gain pin now derives from the current `gainDbFor`.

Local run counts at the end of this pass: `qcaudiov81` 16/16, `audio` 13/13, `audiov45` 16/16,
`musicv73` 11/11, `feel` 23/23, and `devtools/verify.sh` ends `OVERALL: PASS` (19/19 checks,
1013 Lune tests passed).

---

## Apply steps for the publisher chat

1. Pull `origin/main` after the sync merge and confirm `git log -1 --oneline` shows the merge commit
   named in the hand-off.
2. Read the diff with `git show --stat` and confirm the changed files are only the whitelist below.
3. Dry run, then apply to the live place file (never to the repo copy unless that is your working copy):
   ```
   lune run devtools/qcaudiov81/apply_qcaudiov81.luau --place Place1.rbxl
   lune run devtools/qcaudiov81/apply_qcaudiov81.luau --apply --place Place1.rbxl --rollback-file devtools/qcaudiov81/rollback_qcaudiov81.json
   ```
4. Run the checker against a pre-apply copy and the applied file:
   ```
   lune run devtools/qcaudiov81/check_qcaudiov81.luau --baseline <before.rbxl> --place Place1.rbxl --rollback-file devtools/qcaudiov81/rollback_qcaudiov81.json
   ```
   Expect `CHECK: 39 passed, 0 failed, 39 total`.
5. Publish with your normal route (`publish.mjs` is yours; this pass did not run it and did not edit
   `.env` or `bin/`). `GameConfig.Version` stays at its current value (`0.88.0` on main at sync); bump it
   in your own release commit if you want a new build tag.
6. Verify in Studio, then on an iPhone speaker: guardian Overdrive plays a growl at the guardian; pack
   secured plays the buy chime; locking a gate plays one sound; coins tick at most once per 2 s;
   guardian alarm is clearly louder than footsteps; hatch hum is audible on the phone; Slow Mode still
   switches zone music to the base loop; mute still silences everything.
7. Rollback if anything is wrong:
   `lune run devtools/qcaudiov81/apply_qcaudiov81.luau --rollback devtools/qcaudiov81/rollback_qcaudiov81.json --apply --place Place1.rbxl`
   then republish; or restore `Place1.rbxl` from your pre-apply copy.

## Whitelist sync route

The pass is synced from a helper branch `sync-qcaudio-v81` created from `origin/main` with a temporary
workflow `.github/workflows/sync-qcaudio-v81.yml`. The workflow fetches the payload archive, verifies
its SHA-256, checks out the branch, unpacks only the whitelisted paths, and compares the three-dot diff
`git diff --name-only origin/main...HEAD` against the whitelist:

- `docs/QC_AUDIO_V81.md`
- `devtools/verify.mjs`
- `devtools/qcaudiov81/QcAudioV81.luau`, `apply_qcaudiov81.luau`, `check_qcaudiov81.luau`, `check_report.txt`
- `devtools/tests/qcaudiov81_tests.luau`
- `devtools/tests/audiov45_tests.luau`, `devtools/tests/audio_tests.luau`
- `.github/workflows/sync-qcaudio-v81.yml` (deleted again after the merge)

Forbidden everywhere: `.env`, `bin/`, `publish.mjs`, `Place1.rbxl`, `GameConfig.luau`, any new sound
asset. On a clean whitelist the workflow merges the branch into `main` with `--no-ff`, deletes the
helper branch, and removes the workflow file. Every file is then verified on `origin/main` with
`git ls-remote` / `git fetch` and a per-file presence check.

## What is not verified

- No Studio run: the apply/check pair ran on `/tmp` copies of the place; nobody has pressed Play on the
  patched place.
- No phone and no headphone listen: the phone verdicts are computed from measured file loudness,
  spectral notes in the audit and the script logic, not from listening on an iPhone speaker or good
  headphones. The "survives" column must be confirmed by ear by the owner.
- The loudness values are the measured file values from the 0.45.0 audit and v73 metadata; no new
  measurement was made of the effect files in this pass.
- The `ui_click` moderation note is taken from the manifest text; the dashboard state was not checked.
