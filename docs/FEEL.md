# FEEL pass — moment spec (0.42.0, Roblox v42)

Owner brief: the loop works, but it does not feel like anything happens. This pass makes the
screen and the sound tell the player first, before the toast text.

All numbers below are the truth in `devtools/feel/FeelLogic.luau` and
`devtools/feel/FeelController.luau`. Palette, fonts, corner radius and banner glass come from
`docs/HUD_LOOK.md` (`GuiTheme`): navy `#051428` to `#0a1932`, cyan `#00d4ff`, blue `#1e90ff`,
purple `#a855f7` (rare), red `#ff465a` (warning). Rarity flash colours use `GuiTheme.Rarity`:
Rare `#1e90ff`, Epic `#a855f7`, Legendary `#ffb627`, Mythic `#ff465a`.

Nothing in this pass changes numbers, prices, timings, the map, the rigs, the unit or guardian
models, or the animation ids.

Pacing anchor (0.122.0, live-faithful): the old timing line here (hatch 1:22, gates z2 7:12,
z3 11:42, z4 14:34, z5 18:53, z6 21:28) and the old first-rebirth 12:00 target came from a
pacing sim that ignored card income, so they never matched the live game and the 12:00 anchor
is **retired**. `devtools/pacing_sim.mjs` now reads `GameLogic.incomePerSecond` (card and unit
income) and checks parity at startup. Owner decision 0.122.0: accept the live-faithful curve,
no balance pass. Live-faithful anchor line: first rebirth about 3:40, third Speed ring 0:23,
Speed gates 0:23 / 0:28 / 0:36 / 0:47 / 1:05. Measured 40-seed medians: active first rebirth
3:14, patient 4:36. Details in `docs/AFTERREBIRTH_V122.md`. No paid items are added and the experience is not made public.

## 1. Screen parts (plain UI, no new images)

| Part | What it is | Look | Duration |
| --- | --- | --- | --- |
| HUD edge pulse | Four thin bars flush on the screen edges, tinted by the moment colour | 4 px thick, colour alpha 0.55 at peak, fades to 0 | Per moment (0.45 to 1.2 s) |
| Screen tint | One full-screen `Frame` in the moment colour | Peak alpha 0.10 to 0.28, fades to 0 | 0.18 to 0.50 s |
| Warning banner | One navy glass strip under the top bar, centred | `#0a1932 -> #051428` gradient, 1.5 px accent edge, sharp 3 px corner, corner ticks, Montserrat SemiBold text (>= 13 px on phone) | Per moment (0.8 to 1.8 s) |
| Rarity flash | Full-screen tint in the card rarity colour plus a sheen sweep on the results panel | Rare `#1e90ff`, Epic `#a855f7`, Legendary `#ffb627`, Mythic `#ff465a`; peak alpha 0.28 | 0.45 s |
| Camera shake | Rotational camera offset (degrees), `BindToRenderStep` at camera priority + 1 | Per moment, capped (see section 3) | 0.15 to 0.32 s |

Only one banner, one edge pulse, one screen tint and one shake can be active at a time. A new
moment replaces the old one; it never adds a second copy.

## 2. Moments: what the player sees and hears

`CUES` = server `AudioCue` remote (existing). `Fe` = the same remote with payload
`( \"feel\", { moment = <id>, ... } )`.

| # | Moment | Trigger | Banner text and colour | HUD edge pulse | Screen tint | Shake | VFX (full quality only) | Sound id(s) and length | Total |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Guardian spots you | Server `guardianOnTake` / `guardianOnCardTake` wake the guardian | `Watch out — guardian!`, red `#ff465a`, 1.4 s | Red, 0.9 s | Red, 0.25 s | 2.2 deg, 0.22 s | `shadow_smoke` puff at the guardian (Emit 8, 0.7 s) | `guardian_alarm` `rbxassetid://135109421614413` (existing cue, all clients within 140 studs; alarm only, the growl is held for chase start) | 1.4 s |
| 2 | The chase starts | Server: guardian switches `waking -> chasing` (1.5 s after a stand-pack spot, 0.5 s after a buried-card spot) | `RUN TO THE SAFE ZONE!`, red `#ff465a`, 1.1 s, **sticky** until `chase_end` | Red, 0.7 s | Red, 0.18 s | 1.2 deg, 0.18 s | None | `guardian_growl` `rbxassetid://115947976559526` 3.00 s (existing cue to the chased player at the guardian) | 1.1 s |
| 3 | You almost get caught | Server: chase distance <= 8 studs (`FeelLogic.NearCatchDistance`), once per chase | `Too close!`, red `#ff465a`, 0.8 s (not shown while the sticky chase banner is up) | Red, 0.45 s | None | 3.0 deg, 0.20 s | None | `whoosh` `rbxassetid://114293279859922` 0.63 s (existing cue to the chased player at the guardian) | 0.8 s |
| 4 | You are caught and lose a card | Server `guardianCatch` with a carried card (pack loss uses `caught_pack`, same look, text `Caught — pack back on its stand.`, 1.2 s; hold 0.6 s before respawn) | `Caught — card lost.`, red `#ff465a`, 1.6 s | Red, 1.1 s | Red, 0.35 s | 4.0 deg, 0.32 s | `guardian_catch_snatch_v81` | `card_lost` `rbxassetid://82976269865078` (existing cue after respawn) | 1.6 s |
| 4b | Safe! The guardian stopped. | Server 0.1 s loop: player crosses Z 380 after a real escaped chase (10 coins, no saved flag) | `Safe! The guardian stopped.`, cyan `#00d4ff`, 1.4 s | Cyan, 0.9 s | Cyan, 0.25 s | None | None | `coin` `rbxassetid://102556437726392` (existing cue) | 1.4 s |
| 5 | A hatch starts | Server `startHatch` when the card is placed | `Hatching · 4s` (the real hatch seconds: 4 s), cyan `#00d4ff`, 1.0 s | Cyan, 0.6 s | None | None | None (the hatch billboard and its hum, tick, rattle and rip stay as they are) | `pack_land` `rbxassetid://80925751424332` 0.52 s (new cue to the owner) | 1.0 s |
| 6 | A hatch lands | Server `spawnUnit` at the end of the 30 s timer (Common cards) | `Hatched!` / `Hatched · <card name>`, cyan `#00d4ff`, 1.2 s | Cyan, 0.7 s | Cyan, 0.20 s | 1.2 deg, 0.15 s | None (HatchClient burst flash stays as it is) | Hatch kit `Hatch.Burst` `rbxassetid://106641798770235` 2.2 s + `Hatch.Appear` `rbxassetid://106074845568691` 1.5 s (existing HatchClient sounds) | 1.2 s |
| 7 | A rare hatch lands | Server `spawnUnit` for Rare, Epic, Legendary or Mythic | `<RARITY> HATCH! · <card name>`, rarity colour, 1.6 s | Rarity colour, 0.9 s | Rarity flash, 0.45 s (peak 0.28) | 2.4 deg, 0.20 s | `hatch_burst_2` particle burst at the hatch (Emit 24, 0.45 s) | `hatch_rare` `rbxassetid://108316443233782` 2.20 s / `hatch_epic` `rbxassetid://126341345083039` 3.00 s / `hatch_legendary` `rbxassetid://73938070713857` 3.60 s / `mythic_victory` `rbxassetid://96998423263907` 6.00 s (existing cues), plus hatch kit burst 2.2 s | 1.6 s |
| 8 | A gate opens | Server gate loop when the player passes a zone gate (`zone_gate_open` cue) | `Zone open · <zone name>`, cyan `#00d4ff`, 1.2 s | Cyan, 0.9 s | Cyan, 0.22 s | 1.0 deg, 0.15 s | `gate_flash` beam curtain at the gate threshold (0.5 s) | `zone_gate_open` `rbxassetid://105854041508846` 1.60 s (existing cue) | 1.2 s |
| 9 | A rebirth completes | Server `doRebirth` (`rebirth` cue) | `Rebirth · ×<multiplier>`, purple `#a855f7`, 1.8 s | Purple, 1.2 s | Soft cyan/gold flash, 0.50 s (peak 0.20) | 2.0 deg, 0.25 s | `ripple_ring` beam ring on the ground under the player (0.8 s) | `rebirth` `rbxassetid://123094375600858` 3.80 s (existing cue) + legacy `GameConfig.RebirthSound` `rbxassetid://12222253` (unchanged) | 1.8 s |
| 10 | A pack opens | Client `HudClient.showResults` on `PackOpened` | `Pack opened` (cyan), or `<RARITY> PACK!` if the best card is Rare or better, 1.2 s | Cyan, or best rarity colour, 0.7 s | Cyan 0.20 s, or rarity flash 0.40 s for Rare+ | None | Results panel sheen sweep using `card_shine` texture `rbxassetid://120557679845539` (0.45 s, Rare+ only) | `pack_open_loop` `rbxassetid://89414962946672` music accent 4.5 s (existing) + `ui_open` `rbxassetid://139531809318464` 0.47 s (existing) | 1.2 s |

### Sound ids used (all already uploaded, group 5809182)

| Slot | Asset id | Moment |
| --- | --- | --- |
| `guardian_alarm` | `rbxassetid://135109421614413` | 1 Guardian spots you (wake) |
| `guardian_growl` | `rbxassetid://115947976559526` | 2 The chase starts |
| `whoosh` | `rbxassetid://114293279859922` | 3 You almost get caught |
| `land` | `rbxassetid://137164786551434` | Chase stomp every 0.5 s to 0.25 s (server cue) |
| `coin` | `rbxassetid://102556437726392` | 4b Safe! The guardian stopped. |
| `card_lost` | `rbxassetid://122277666599563` | 4 Caught, card lost |
| `pack_land` | `rbxassetid://80925751424332` | 5 Hatch starts |
| Hatch `Burst` | `rbxassetid://106641798770235` | 6 Hatch lands (all rarities) |
| Hatch `Appear` | `rbxassetid://106074845568691` | 6 Hatch lands (all rarities) |
| `hatch_rare` | `rbxassetid://108316443233782` | 7 Rare hatch lands (Rare) |
| `hatch_epic` | `rbxassetid://126341345083039` | 7 Rare hatch lands (Epic) |
| `hatch_legendary` | `rbxassetid://73938070713857` | 7 Rare hatch lands (Legendary) |
| `mythic_victory` | `rbxassetid://96998423263907` | 7 Rare hatch lands (Mythic) |
| `zone_gate_open` | `rbxassetid://105854041508846` | 8 Gate opens |
| `rebirth` | `rbxassetid://123094375600858` | 9 Rebirth completes |
| `RebirthSound` (legacy) | `rbxassetid://12222253` | 9 Rebirth completes (unchanged) |
| `pack_open_loop` | `rbxassetid://89414962946672` | 10 Pack opens |
| `ui_open` | `rbxassetid://139531809318464` | 10 Pack opens |

0.121.0 Deeper Chase adds no new audio: the existing `guardian_growl` also plays once more during a buried-card chase when the player passes Z 340 (`GameConfig.BuriedGrowlZ`, 26 studs before each deeper zone gate), on top of chase start and overdrive. No new audio is uploaded. The chase also plays the existing `guardian_wake_ring_v81` red ring at the guardian's feet on chase start and every 1.5 s (`GameConfig.GuardianChaseRingSeconds`); `FeelLogic.stompInterval(distance)` gives 0.5 s at 20+ studs and 0.25 s at 8 studs or closer.

0.122.0 After Rebirth stages 1 to 3 add no new audio and no new VFX: the Collector Rank banner and the one-time collection-complete banner reuse the existing chapter banner card and the existing `level_up` chime; the carrying countdown is goal card text only.

### VFX ids used (all in `vfxkit/asset_ids.json`, Approved)

| Slot | Asset id | Moment |
| --- | --- | --- |
| `shadow_smoke` | `rbxassetid://113742582237702` | 1 Guardian spots you |
| `hatch_burst_2` | `rbxassetid://88951453941824` | 7 Rare hatch lands |
| `gate_flash` | `rbxassetid://136694700660606` | 8 Gate opens |
| `ripple_ring` | `rbxassetid://120891337225639` | 9 Rebirth completes |
| `card_shine` | `rbxassetid://120557679845539` | 10 Pack opens (Rare+) |

## 3. Camera shake caps

- Per event: at most **4.0 degrees** and **0.35 seconds** (`FeelLogic.ShakeMaxDegrees`,
  `FeelLogic.ShakeMaxSeconds`). Moment 4 is the largest at 4.0 deg, 0.32 s.
- Per second: at most **8.0 degrees** in any rolling 1-second window
  (`FeelLogic.ShakeMaxDegreesPerSecond`). A new shake takes only what is left of the budget;
  if the budget is 0, the shake is skipped. The shake is a rotational offset only, applied at
  camera priority + 1 and unbound when the shake ends, so it never leaves the camera off-centre.
- One shake runs at a time. A new request replaces the old one after the cap is applied.

## 4. Fires once, no stacking

`FeelLogic.claim(lastTimes, momentId, now)` returns true only when the moment is not already
active for its own duration (a re-trigger inside that window is ignored). The controller keeps
one banner, one edge pulse, one screen tint and one shake, so two moments never stack on top of
each other. Server side, each moment is sent once per event:

- `guardian_spots`: once per take, in `guardianOnTake` / `guardianOnCardTake`.
- `chase_start`: once per chase, on the `waking -> chasing` edge; it is sticky and `chase_end`
  clears it on return, give-up, catch or distract. `near_catch` is sent once per chase
  (`g.nearCatchSent`), reset in `guardianReturn`. `chase_safe` is sent once when a real escaped
  chase pays 10 coins at Z 380 (0.110.0 stage 4).
- `caught_card` / `caught_pack`: once per catch.
- `hatch_start`: once per hatch, in `startHatch`.
- `hatch_lands` / `hatch_rare_lands`: once per hatch, in `spawnUnit`.
- 0.109.0 First Minute stage 3: `hatch_land_ring_v81` is no longer fired by `HatchClient` at the burst. `HatchServer.hatchLandingCue` fires it at the unit's feet on the plot pad when the hatch chain advances from `hatch_pop_v81` to `hatch_land_v81`; the first-pack landing also plays `whoosh` + `pack_land` and shows `FIRST HATCH +$1/s` in the existing notice style fading after 2.5 s.
- `gate_open`: once per gate (`lastGatePassed`), existing cue.
- `rebirth`: once per rebirth, existing cue.
- `pack_open`: once per `showResults` call.

## 5. SLOW MODE path

`FeelLogic.effectsFor(momentId, slowMode)` is the single switch:

| Part | Full quality | SLOW MODE |
| --- | --- | --- |
| Banner | Yes | Yes (plain text, cheap) |
| HUD edge pulse | Yes | Yes (the one allowed flash) |
| Screen tint / rarity flash | Yes | **Off** (so at most one flash per event: the edge pulse) |
| Results panel sheen | Yes | **Off** |
| Camera shake | Yes | **Off** (0 deg, never binds) |
| `shadow_smoke`, `hatch_burst_2`, `gate_flash`, `ripple_ring` | Yes | **Off** (no particle emitters, no beams) |
| Sound | Same | Same |

Walk speed check: `FeelLogic` and `FeelController` never read or write `WalkSpeed` or any
movement value. `SlowModeLogic.walkSpeed(16, true) == 16` and `SlowModeLogic.walkSpeed(16, false)
== 16` stay true; the `feel_tests.luau` test checks this and scans the feel sources for any
`WalkSpeed` write. `GameConfig.WalkSpeed` is untouched at 16.

## 6. Checks

- `devtools/tests/feel_tests.luau`: moments list and durations, sound ids against
  `audio/asset_ids*.json` and `hatch/asset_ids.json`, VFX ids against `vfxkit/asset_ids.json`,
  once-per-moment claim, shake caps (per event and per second), SLOW MODE heavy parts off and
  walk speed unchanged, and source checks on the exported place scripts.
- `devtools/feel/render_feel.py`: renders key moments into `promo/feel/` from the real
  `FeelLogic` data and writes `promo/feel/report.txt`.
- `devtools/verify.sh` must print `OVERALL: PASS` before publish.

## 7. Not verified in engine

There is no Roblox Studio or phone in the cloud chat. Camera shake feel, banner placement over
the real HUD at 390x844 and 844x390, VFX placement on real gate and hatch geometry, and the
phone frame rate were not measured in engine. Check those on the first in-game run. The mock
renders in `promo/feel/` show the layout and colours only.
