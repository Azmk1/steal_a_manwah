# Guardian QC pass V81 (design and models only)

Scope: the six zone guardians of **Steal a Manhwa Pack** (live build 0.89.0, published as Roblox
v84). The guardian is the only thing that can cost you a pack, so it must read clearly and feel
fair. It has never had a quality pass. Numbers today: wake delay 1 s, speed 14 studs/s, catch
radius 3.5 studs, a nest in every zone, and the pending movement plan dash of 60 studs over
0.60 s.

**This pass does not edit `Place1.rbxl`, does not run `publish.mjs`, does not touch `.env` or
`bin/` and does not bump `GameConfig.Version` (it stays `0.89.0`).** Another chat owns the live
place. Stage 1 is built as data tables, an idempotent dry-run-default apply script, a read-only
check script and Lune tests for the publisher chat. Stage 2 is plan, model files and an upload
list only (never uploaded here). Stage 3 is plan only, costed.

- Pass marker: `ReplicatedStorage.QcGuardV81 = "V81-QC"` (an attribute, **not** a game version).
- Locked rules intact: every character body is Roblox's own standard R15 rig (never modelled
  from scratch; accessories only, 3,000-triangle accessory cap); no paid items; the experience is
  never set to Public; the navy glass GUI palette is untouched; real manhwa titles are plain
  text only; free packs only; no PvP; part budget 3,000.
- Status: Stage 1 built (5 anchored edits: 6 fairness numbers in `GameConfig` + 2 `GameServer`
  guards), Stage 2 model files + upload list (12 OBJ meshes, 12 upload entries, 0 uploads),
  Stage 3 plan. Renders are **software renders, not Roblox Studio screenshots**.

Files owned by this pass:

| File | Purpose |
| --- | --- |
| `docs/QC_GUARDIANS_V81.md` | This audit and staged plan |
| `devtools/qcguardv81/QcGuardV81.luau` | Pure data: zones, live numbers, stage 1 table, 5 anchored edits, chase model, contrast/pixel helpers, stage 2 table, stage 3 costed plan |
| `devtools/qcguardv81/apply_qcguardv81.luau` | Stage 1 idempotent apply + rollback (dry run by default) |
| `devtools/qcguardv81/check_qcguardv81.luau` | Read-only before/after proof on a temp copy (`check_report.txt`) |
| `devtools/qcguardv81/export_guardian_scene.luau` | Read-only geometry + palette + sim export (`render_scene.json`) |
| `devtools/qcguardv81/render_guardians.py` | Pillow software renderer (31 PNG) |
| `devtools/qcguardv81/stage2/stage2_spec.json` | Stage 2 look spec, triangle budget and reclaim table |
| `devtools/qcguardv81/stage2/build_stage2_meshes.py` | Builds the 12 OBJ accessory meshes + upload list (never uploads) |
| `devtools/qcguardv81/stage2/models/*.obj` | 12 model files (6 eye markers, 6 ground rings) |
| `devtools/qcguardv81/stage2/upload_list.json` | Upload list (`assetId: null`, `uploaded: false`) |
| `devtools/tests/qcguardv81_tests.luau` | Failing-first numeric tests, registered in `devtools/verify.mjs` |
| `promo/qcguardv81/*.png` | Before/after renders at 20 and 60 studs, chase diagram per zone, contact sheet |

---

## 1. Audit: every guardian

Read from `devtools/extracted/ReplicatedStorage.GameConfig.luau`,
`ServerScriptService.GameServer.luau` (guardian section, lines 1425 to 2450),
`ReplicatedStorage.MovementMath.luau`, `ReplicatedStorage.AtmosCatalog.luau`,
`ReplicatedStorage.AnimV81Clips.luau`, `ReplicatedStorage.GuardianCatalog.luau`,
`guardians/designs.json`, `guardians/guardian_map.json`, and `Place1.rbxl` (read-only: pedestals,
nest ring, spawn, gates, RunWalls, buried cards).

### 1.1 Shared mechanics (the same code path for all six guardians)

| Item | Live value (0.89.0) | Where |
| --- | --- | --- |
| Nest position | pedestal `(-183.5, gateZ - 12)` + offset `(22, 4)` = **`(-161.5, gateZ - 8)`** | `GameConfig.GuardianNestSideOffset = 22`, `GuardianNestBackOffset = 4`, `setupGuardians()` |
| Distance nest to pedestal | **22.36 studs** (`sqrt(22^2 + 4^2)`) | derived |
| Distance nest to buried card | **19.10 studs** (`sqrt(14^2 + 13^2)`) | derived |
| Distance nest to top exit line | **8.8 studs** (inZone leaves at `gateZ + 0.8`) | `inZone()` |
| Wake trigger | take the pedestal pack (`guardianOnTake`) or pull the buried card (`guardianOnCardTake`) | `GameServer` |
| Wake delay | `GuardianWakeSeconds = 1` s; R15 guardians also wait for the wake clip chain `guardian_wake_v81` (36 f) + `guardian_roar_v81` (30 f) at 30 fps = **2.2 s** (timeout 2.7 s). Part-built stand-in wakes at 1.0 s. | `GameConfig`, `AnimV81Clips`, `startGuardianWakeChain` |
| Path | straight-line flat chase toward the player, no pathfinding, **passes through RunWalls**, clamped to zone X -260..-105, Z `zMin + 2`..`gateZ + 2` | `GameServer` heartbeat |
| Speed | 14 studs/s; **overdrive 16.1 studs/s** (+15 %) 12 s after chase start, no end | `GuardianSpeed = 14`, `OverdriveSpeedBonus = 0.15`, `GetawaySeconds = 12` |
| Carry speed (player) | 16 x (1 - 0.20) = **12.8 studs/s**; dash live 50 studs / 0.50 s / 1.2 s cooldown / 0.3 s i-frames; pending plan 60 studs / 0.60 s / 1.35 s cooldown / 0.3 s i-frames | `WalkSpeed`, `CarrySlowPercent`, `MovementMath` |
| Catch radius | **3.5 studs** horizontal, blocked during 0.3 s dash i-frames | `GuardianCatchRadius = 3.5`, `canGuardianCatch` |
| Give-up | zone edge only (`inZone(zone, pos)` false at Z > `gateZ + 0.8`, Z < `zMin - 2`, or X outside corridor ± 2). **No chase time cap and no give-up gap.** | `GameServer` chase loop |
| Respawn after catch | `LoadCharacter()`; `SpawnLocation` at **(-188, 16.6, 416)**, 50 studs past gate 1 and 36 studs past `SafeZoneZ = 380`; no explicit spawn-room rule in code | `guardianCatch`, place |
| On-screen height (FOV 70, 390 x 844) | **350 to 386 px at 20 studs**, **119 to 132 px at 60 studs** (11.51 px per stud at 60, 34.53 px per stud at 20) | derived |

Sound cues that exist today (audio QC V81 numbers: `guardian_alarm` -18.00 dBFS effective,
`guardian_growl` -18.05 dBFS at 12 studs, growl -25.55 dBFS at 60 studs):

| Moment | Cue | Notes |
| --- | --- | --- |
| Wake (`guardianOnTake` / `guardianOnCardTake`) | `guardian_alarm` (1.93 s) + `guardian_growl` (3.00 s), positional to all clients at the guardian | 2 cues for 1 moment |
| Chase start (waking -> chasing) | `whoosh` 2D to the chased player | only the chased player hears it |
| Near catch | `feelCue("near_catch")`, `FeelLogic.NearCatchDistance` | feel cue, not a sound |
| Overdrive (12 s) | `notify("Guardian Overdrive!")` + `guardian_growl` at the guardian (audio V81 stage 1) | **no dedicated overdrive sound** |
| Catch | `card_lost` 2D 0.15 s after respawn | `playGuardianSound("Caught")` does nothing: `GuardianSounds.Caught = ""` |
| Give-up / return home | **no cue** | the player cannot tell the chase ended |
| Chase loop | no footstep / no proximity loop while chasing | the guardian is silent between wake and catch |

### 1.2 Every guardian

| Pack | Zone | Guardian (title plain text) | Dusk profile (clock / mood) | Nest `(X, Z)` | Pedestal / buried `Z` | Accent | Acc. tris (cap 3,000) | Body tris | Height studs | 20 studs | 60 studs |
| --- | ---: | --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| p1 | 1 | Newsstand Golem (The Sound of Your Heart) | 17:25 / Golden Hour Market | (-161.5, 358) | 354 / 345 | `#FF8A2B` | 2,982 (headroom 18) | 192 | 11.46 | 386 px | 132 px |
| p2 | 2 | Hallway Tyrant (Lookism) | 18:15 / Blue Hour Study Hall | (-161.5, 158) | 154 / 145 | `#00D4FF` | 2,990 (headroom 10) | 192 | 10.91 | 368 px | 125 px |
| p3 | 3 | Courier Cyclone (Wind Breaker) | 18:35 / Ink Press Dusk | (-161.5, -42) | -46 / -55 | `#C8F53A` | 2,996 (headroom 4) | 192 | 10.37 | 350 px | 119 px |
| p4 | 4 | Midnight Regent (Noblesse) | 18:55 / Violet Gallery Night | (-161.5, -242) | -246 / -255 | `#5B33D6` | 2,976 (headroom 24) | 192 | 10.91 | 368 px | 125 px |
| p5 | 5 | Tower Warden (Tower of God) | 18:45 / Tower Dusk | (-161.5, -442) | -446 / -455 | `#14C7B0` | 2,992 (headroom 8) | 192 | 10.37 | 350 px | 119 px |
| p6 | 6 | Shadow Gatekeeper (Solo Leveling) | 19:20 / Crimson Rift Night | (-161.5, -642) | -646 / -655 | `#F0384B` | 2,964 (headroom 36) | 192 | 11.46 | 386 px | 132 px |

Every guardian is a standard R15 rig (`Humanoid.RigType = R15`, 16 R15 parts, 15 canonical
`Motor6D` joints, 192 body triangles) scaled 1.9x to 2.1x. The modelled work is 17 or 18 `Acc_*`
accessories (2,964 to 2,996 triangles). Animation clips: idle/walk/run official R15 ids, plus
`guardian_roar`/`guardian_carry`/`run_fast` per manifest, plus the V81 clips
`guardian_wake_v81`, `guardian_roar_v81`, `guardian_chase_v81`, `guardian_catch_v81`.

### 1.3 How each guardian reads at dusk (colour contrast, WCAG ratio)

Contrast of the zone accent against the zone dusk palette (`AtmosCatalog` profiles), and of the
proposed pale marker colour `#FFF4D6`:

| Guardian | Accent | vs fog | vs ambient | vs sky | Cream `#FFF4D6` vs ambient | Read at 60 studs (119-132 px tall) |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| g1 Newsstand Golem | `#FF8A2B` | 7.13 | 2.63 | **1.36** | 5.64 | Orange pages glow on the dark fog; the pale paper against the warm sky `#FFB66B` is weak (1.36) when the camera looks toward the horizon. |
| g2 Hallway Tyrant | `#00D4FF` | 9.06 | 2.92 | **1.08** | 4.71 | Cyan locker vents read on dark fog; against the pale blue sky `#7FD4FF` the accent nearly vanishes (1.08). |
| g3 Courier Cyclone | `#C8F53A` | 12.94 | 4.80 | 1.18 | 5.55 | Best read of the six. The big lime ring frames the body at 60 studs. |
| g4 Midnight Regent | `#5B33D6` | **2.52** | **1.03** | 2.52 | **6.44** | **Worst case.** Violet glow on violet gallery ambient (1.03) and on violet fog (2.52): at 60 studs the crescent edge and crown disappear. The guardian reads as a dark shape only. |
| g5 Tower Warden | `#14C7B0` | 7.27 | 2.64 | 1.38 | 5.15 | Teal beacon reads on fog; the teal bands melt into the teal sky `#7FE0D6` (1.38). |
| g6 Shadow Gatekeeper | `#F0384B` | 4.71 | 1.99 | 1.56 | 7.10 | Crimson wings read on the dark rift (4.71) but the accent against the pink-red sky `#FF7A8A` is weak (1.56). |

The existing face read is **twin glowing visor eye bars** (0.9 x 0.7 studs pre-scale, about 1.9 x
1.5 studs after scale = 22 x 17 px each at 60 studs, 7 x 6 px at 60 for g3/g5). There is **no
ground warning ring** on the guardian body, and no single eye or marker. From behind, the player
sees only the back of the guardian and the fixed nest disc at home, not the moving catch radius.

### 1.4 Unfair or unclear cases (named, with zone and stud distance)

Every chase geometry is identical across the six zones (nest at `gateZ - 8`, pedestal at
`gateZ - 12`, buried card at `gateZ - 21`, corridor 157 studs wide, zone 190 studs long), so each
case below applies to **all six zones**; the numbers use the zone gate Z for that zone.

| # | Case | Zones | Stud distance / time | Why it is unfair or unclear |
| ---: | --- | --- | --- | --- |
| U1 | **Forward route is a trap.** Carrying at 12.8 studs/s against 14 studs/s guardian: the gap shrinks. | p1-p6 | 180 studs from pedestal `(X -183.5, Z gateZ - 12)` to the lower zone edge `Z zMin - 2`; caught at **12.53 s** with a 0.5 s read delay, 19.6 studs short of the exit; clean run exits at 14.07 s with **4.6 studs gap** (0.9 studs over the 3.5 catch radius) | A phone player who reads "You took the pack" for half a second is caught. Even a perfect line has 0.9 studs of margin (0.07 s). |
| U2 | **Buried card to the top gate is a coin flip.** Buried card is 19.1 studs from the nest; the top exit is 21.8 studs away and the route passes beside the nest. | p1-p6 | buried card `(X -175.5, Z gateZ - 21)` to gate exit `Z gateZ + 0.8`: clean escape 1.72 s with **7.3 studs gap**; 0.5 s read delay = **caught at 2.12 s** | A 7.3-stud gap is under the 8-stud fair gap used by this pass and one stumble is a catch at 2.1 s. |
| U3 | **Buried card to the forward edge leaves 4.3 studs** with a 0.5 s read delay. | p1-p6 | 171 studs to `Z zMin - 2`; 13.88 s, gap **4.3 studs** | Only 0.8 studs outside the catch radius. Unclear, not safely readable. |
| U4 | **The only fair route is the one the guardian never enters.** Pedestal to the top gate is 12.8 studs = 1.0 s, shorter than the 1.0 s config wake. | p1-p6 | 12.8 studs from `Z gateZ - 12` to `Z gateZ + 0.8`; escaped at 1.0 s with 23.5 studs gap | The chase is binary: free on the top route, near-certain catch on the forward route. The player never learns how the guardian behaves. |
| U5 | **Catch radius 3.5 studs is bigger than body contact.** A scale-2.0 R15 body is about 4 studs wide; the player is about 2 studs wide; bodies touch at about 3.0 studs centre to centre. | p1-p6, all guardians | caught at centre distance **3.5 studs** (bodies about 0.5 studs apart, 40 px apart at 20 studs, 14 px at 60 studs) | On a phone, with camera behind the player and network latency, the grab happens before visual contact. |
| U6 | **Overdrive never ends.** +15 % speed (16.1 studs/s) starts 12 s into the chase and lasts until the catch or the zone edge. | p1-p6, worst in p6 | p6 buried card to lower edge: 171 studs (13.4 s at carry speed); overdrive starts at 12 s, 20 studs before the exit | A player who misses the read has no second chance without a dash. |
| U7 | **Wake number and wake feel disagree.** Config says 1 s; R15 guardians wait for the 2.2 s wake chain (up to 2.7 s on a missed clip event); the stand-in wakes at 1 s. | p1-p6 | alarm at 0 s, chase starts at **2.2 s** (R15) or 1.0 s (stand-in) | The player hears the alarm and does not know when the chase starts. |
| U8 | **Nest sits in the exit lane.** Nest at `gateZ - 8`, gate exit at `gateZ + 0.8`. | p1-p6 | **8.8 studs** from the nest to the top exit line; 22.36 studs lateral to the pedestal path | The nest ring and 6 spikes (1.2 studs tall) sit between the pedestal and the gate; they read as an obstacle when the top route is the safe one. |
| U9 | **Chase ignores walls.** Straight-line movement; the guardian passes through `RunWall_*` parts. | p1 (RunWall_3 at X -162.4, Z 262..314), all zones | e.g. wall at X -162.4, Z 288; nest at X -161.5 | A player who breaks line of sight behind a RunWall is still caught; it looks like clipping through a wall. |
| U10 | **g4 Midnight Regent vanishes at dusk.** Accent `#5B33D6` on ambient `#4F5680` = 1.03, on fog `#140F33` = 2.52. | p4 | at 60 studs the guardian is 125 px tall; the crescent edge is about 21 px thick | The scariest thing in the zone reads as a dark blob at the distance where you decide to steal. |
| U11 | **No ground warning ring / no catch-radius read.** Nothing shows the moving catch radius. | p1-p6 | catch circle radius 3.5 studs = 40 px radius at 20 studs, 14 px at 60 studs | From behind the player cannot judge the grab distance; U5 hits harder. |
| U12 | **Nest colour does not match the guardian accent.** Nest spike colours in the place: p1 cyan, p2 amber, p3 mint, p4 crimson, p5 blue, p6 amber. Guardian accents: orange, cyan, lime, indigo, jade, crimson. | p1-p6 | nest ring 8.6 studs wide | The nest does not tell the player which guardian lives there. |
| U13 | **Safe spawn room is implicit.** `SpawnLocation` at (-188, 16.6, 416) is 50 studs past gate 1 and 36 studs past `SafeZoneZ 380`; only the zone-edge check keeps the guardian out. | safe yard | 50 studs gate 1 to spawn; 16 studs proposed room | Any map edit near the gate would let a catch touch the spawn; there is no code rule to test. |
| U14 | **Silent give-up and reused overdrive cue.** No sound when the guardian gives up; overdrive reuses `guardian_growl`; `GuardianSounds.Caught` and `Wake` are empty strings. | p1-p6 | - | The player cannot tell the chase ended; overdrive and wake sound the same. |

---

## 2. Stage 1: fairness numbers only (built)

Goal: a carrying player with no dash has a fair line of escape from every nest, and a player who
dashes away always escapes. Only six numbers and two server guards change; movement, saves,
economy, rigs, assets and GUI are untouched.

### 2.1 Changes (data table `QcGuardV81.Stage1`, 5 anchored edits)

| # | Key | Before | After | Unit | Where | Why |
| ---: | --- | ---: | ---: | --- | --- | --- |
| 1 | `GuardianWakeSeconds` | 1 | **1.5** | s | `GameConfig` | Head start on the config path and for the part-built stand-in. R15 guardians still wait for the 2.2 s wake chain, so the real R15 wake stays `max(1.5, 2.2) = 2.2 s`. |
| 2 | `GuardianSpeed` | 14 | **12** | studs/s | `GameConfig` | Below the 12.8 studs/s carry speed: a clean run gains 0.8 studs/s instead of losing 1.2. Overdrive is 12 x 1.15 = **13.8** studs/s after 12 s. |
| 3 | `GuardianCatchRadius` | 3.5 | **2.5** | studs | `GameConfig` | Catches a real touch (bodies touch at about 3.0 studs centre to centre), not a near miss; dash i-frames stay 0.3 s. |
| 4 | `GuardianChaseSeconds` | none | **20** | s | `GameConfig` + `GameServer` | One chase cannot last forever; overdrive still starts at 12 s (8 s overdrive window). |
| 5 | `GuardianGiveUpDistance` | none | **40** | studs | `GameConfig` + `GameServer` | When the gap reaches 40 studs the guardian gives up and walks home. |
| 6 | `GuardianSafeSpawnRoom` | none | **16** | studs | `GameConfig` + `GameServer` | Codifies the spawn room around `SpawnLocation` (-188, 16.6, 416): the guardian can never catch inside 16 studs of it. |

Anchored `GameServer` edits: (a) new `guardianInSafeSpawnRoom(pos)` helper before
`guardianCatch` (falls back to `pos.Z >= SafeZoneZ` when no spawn part exists); (b) the chase loop
gives up on `(now - g.chaseStart) >= GameConfig.GuardianChaseSeconds`, gives up on
`catchDistance >= GameConfig.GuardianGiveUpDistance`, and catches only when
`canGuardianCatch(..., catchDistance, GameConfig.GuardianCatchRadius, invulnerable)` **and**
`not guardianInSafeSpawnRoom(targetPos)`.

Unchanged on purpose: `GetawaySeconds = 12`, `OverdriveSpeedBonus = 0.15`, `WalkSpeed = 16`,
`CarrySlowPercent = 20`, `SafeZoneZ = 380`, nest offsets 22 / 4, dash i-frames 0.3 s,
`MovementMath.TeleportMaxSpeed = 42`.

Derived after stage 1:

| Derived item | Before | After |
| --- | ---: | ---: |
| Carry speed | 12.8 studs/s | 12.8 studs/s |
| Guardian speed vs carry speed | 14 vs 12.8 (guardian faster by 1.2) | 12 vs 12.8 (player faster by 0.8) |
| Overdrive speed | 16.1 (after 12 s, forever) | 13.8 (after 12 s, ends at 20 s or 40 studs gap) |
| Wake (R15, chain) | 2.2 s | 2.2 s (config 1.5 s, chain gates) |
| Wake (config / stand-in) | 1.0 s | 1.5 s |
| Catch radius | 3.5 studs | 2.5 studs |
| Chase length | none | 20 s |
| Give-up gap | none | 40 studs |
| Safe spawn room | none (implicit 50 studs) | 16 studs radius around (-188, 16.6, 416) |
| Gap added by one live dash away (50 studs / 0.5 s) | - | >= 2.5 + 50 - 16.1 x 0.5 = **44.5 studs** >= 40 |
| Gap added by one plan dash away (60 studs / 0.6 s) | - | >= 2.5 + 60 - 13.8 x 0.6 = **54.2 studs** >= 40 |

### 2.2 Proof: a player with no dash still has a fair line of escape from every nest

Model (`QcGuardV81.simulate`, 60 Hz, flat XZ, straight-line guardian, conservative assumptions):
carry speed 12.8 studs/s; wake = `min(GuardianWakeSeconds, 2.2)` (earliest possible wake);
overdrive 12 s after chase start; player escapes when `inZone(zone)` turns false; "fair" = never
caught and either gave up or exits with at least **8 studs** gap. "Latest fair reaction" = the
longest time a player can stand still at the pickup (0.05 s steps) and still escape fairly.

**BEFORE (live 0.89.0)** - identical for p1 Newsstand Golem, p2 Hallway Tyrant, p3 Courier
Cyclone, p4 Midnight Regent, p5 Tower Warden, p6 Shadow Gatekeeper (gate Z = 366, 166, -34, -234,
-434, -634; nest Z = 358, 158, -42, -242, -442, -642; pedestal Z = 354, 154, -46, -246, -446,
-646; buried Z = 345, 145, -55, -255, -455, -655):

| Pickup | Route | Clean (0 s) no dash | 0.5 s read delay | Latest fair reaction | Verdict |
| --- | --- | --- | --- | ---: | --- |
| pedestal | top (12.8 studs) | escape at 1.0 s, gap 23.5-23.7 | escape at 1.5 s, gap 16.4-16.6 | 1.25 s | fair (the only one) |
| pedestal | forward (180 studs) | escape at 14.07 s, gap 4.6 | **caught at 12.53 s** | **none** | **unfair** |
| buried | top (21.8 studs) | escape at 1.72 s, gap 7.3 | **caught at 2.12 s** | **none** | **unfair** |
| buried | forward (171 studs) | escape at 13.37 s, gap 12.1 | escape at 13.88 s, gap 4.3 | 0.25 s | **unfair** (4.3 gap) |

Before: 5 of 24 no-dash rows are fair (the same 4 pedestal-top rows are the only safe route, 12
of 24 rows caught or under 8 studs gap; the clean buried-top and pedestal-forward rows have
0.9-0.8 studs of margin, and the buried-forward row fails with a 0.5 s read delay).

**AFTER (stage 1)** - all six zones, identical geometry:

| Pickup | Route | Clean (0 s) no dash | 0.5 s read delay | Latest fair reaction | Verdict |
| --- | --- | --- | --- | ---: | --- |
| pedestal | top (12.8 studs) | escape at 1.0 s, gap 23.7-23.8 | escape at 1.5 s, gap 23.6-23.7 | **2.00 s** | fair |
| pedestal | forward (180 studs) | escape at 14.07 s, gap 36.7 | escape at 14.58 s, gap 30.6 | **2.90 s** | fair |
| buried | top (21.8 studs) | escape at 1.72 s, gap 14.2 | escape at 2.23 s, gap 8.6 | **0.55 s** | fair |
| buried | forward (171 studs) | **guardian gives up at 9.50 s, gap 40.0** | escape at 13.88 s, gap 36.8 | **2.80 s** | fair |

After: **24 of 24 no-dash rows fair** (24/24 clean, 24/24 with a 0.5 s read delay; 0 caught).
The tightest row is buried card to the top gate: 0.55 s of reaction, 8.6 studs gap after a 0.5 s
read delay, 14.2 studs clean. Every route now has at least 2.0 s of reaction on the pedestal
routes.

### 2.3 Proof: a player who dashes away always escapes

Two independent proofs, both run by the tests:

1. **Analytic bound.** A dash can only start while the player is not caught, so the gap at dash
   start is > `GuardianCatchRadius` = 2.5 studs. In the worst case the guardian is already in
   overdrive (13.8 studs/s, the after speed; the before overdrive 16.1 is covered by the live
   dash bound below). Over the dash the gap grows by `dashDistance - guardianSpeed x duration`:
   - live dash 50 studs / 0.50 s even against the old 16.1 studs/s overdrive:
     `2.5 + 50 - 16.1 x 0.5 = 44.45` studs >= 40;
   - plan dash 60 studs / 0.60 s against 13.8 studs/s: `2.5 + 60 - 13.8 x 0.6 = 54.22` studs >= 40.
   The gap therefore reaches `GuardianGiveUpDistance` (40 studs) during every dash away, and the
   guardian gives up (the 0.3 s dash i-frames cover the first half of the dash).
2. **Simulation sweep.** `QcGuardV81.dashEscapeSweep` runs 192 rows: 6 zones x 2 pickups x 2
   routes x 8 dash start times (0, 0.5, 1.0, 1.5, 2.2, 3.0, 5.0, 8.0 s), for the live 50-stud
   dash and for the plan 60-stud dash. **0 caught of 192, twice (384 of 384 rows escape).**
   A dense sweep of the after profile at 0.25 s steps up to just before every exit also escapes.

### 2.4 Tests that prove stage 1

- One test per change (6): wake 1 -> 1.5, speed 14 -> 12, catch 3.5 -> 2.5, chase length
  `nil -> 20`, give-up `nil -> 40`, safe spawn room `nil -> 16`. Each loads the live extracted
  `GameConfig` + `GameServer`, applies the anchored transform in memory and checks the new
  number / new guard, so on the old code the tests fail and after the transform they pass.
- `stage 1: carry speed 12.8 vs speed 12, overdrive 13.8 after 12 s`: numbers.
- `stage 1: no-dash fairness - 24 of 24 routes fair after, 12 of 24 caught before`: the full
  table above for both profiles, including the latest fair reaction (>= 0.55 s after, 0 s for two
  routes before).
- `stage 1: catch radius 2.5 catches at 2.5 and not at 2.51; i-frames still block a catch`.
- `stage 1: give-up gap 40 and chase length 20`: the guardian returns at gap 40 and at 20 s
  chase; a 39.9-stud gap still chases.
- `stage 1: dash away always escapes (live 50 and plan 60; 384 rows, 0 caught)`.
- `stage 1: safe spawn room 16 studs covers the spawn and gate 1 is 50 studs away`.
- `stage 1: apply script is dry-run by default, idempotent and rolls back byte-identical`
  (temp copy, never `Place1.rbxl`).
- `stage 1: never changes GameConfig.Version, adds no asset id, part, GUI or class`.

### 2.5 Rollback

- On a staging copy:
  `lune run devtools/qcguardv81/apply_qcguardv81.luau --rollback <rollback.json> --apply --place <copy>`
  restores the two exact original script sources (`GameConfig`, `GameServer`) and clears the
  `QcGuardV81` attribute. Proven byte-identical with `cmp` on a copy.
- On the live place: publisher restores `Place1.rbxl` from git
  (`git checkout -- Place1.rbxl`), re-extracts scripts and re-runs `./verify.sh`.
- Rollback trigger: a no-dash carried player is ever caught on a clean line; a dash away still
  ends in a catch; or the guardian gives up so early that the chase feels pointless (< 5 s on
  the forward route).

---

## 3. Stage 2: look and read (plan, model files and upload list only)

Goal: the guardian is unmistakable at 60 studs at dusk: a clear silhouette, a colour that holds
against the zone palette, **one glowing eye or marker**, and a **ground warning ring visible
from behind** that shows the catch radius. Accessories only, welded to one valid R15 body part,
inside the 3,000-triangle accessory cap. The body stays the standard R15 rig (16 parts, 192
triangles). Nothing is uploaded by this pass.

### 3.1 What changes per guardian

| Guardian | Silhouette kept (body + Acc_Extras) | Colour fix at dusk | One glowing eye (new) | Ground warning ring (new) | Accessory tris before | Reclaim | After | Body |
| --- | --- | --- | --- | --- | ---: | --- | ---: | ---: |
| g1 Newsstand Golem | twin broadsheet pages, top 12.86 studs | ring band `#FF8A2B`, pale eye `#FFF4D6` reads on the warm sky (cream vs ambient 5.64) | `Acc_Head_Eye` on `Head`, 16 tris, 1.9 x 2.6 x 1.1 studs at scale 2 | `Acc_Ground_Ring` on `LowerTorso`, 64 tris, 11.0 studs outer diameter, 8.7 studs band edge | 2,982 | `Acc_UpperTorso_Look` 550 -> 470 (-80) | **2,982** (headroom 18) | 192 |
| g2 Hallway Tyrant | locker slab on the right back | ring band `#00D4FF`, eye `#EAFBFF` (cream vs ambient 4.71) | same, 16 tris | same, 64 tris | 2,990 | `Acc_UpperTorso_Look` 766 -> 676 (-90) | **2,980** (headroom 20) | 192 |
| g3 Courier Cyclone | monowheel ring around the torso | ring band `#C8F53A`, eye `#F6FFDB` | same, 16 tris | same, 64 tris | 2,996 | `Acc_Head_Look` 476 -> 390 (-86) | **2,990** (headroom 10) | 192 |
| g4 Midnight Regent | crescent halo above the shoulders | ring band lifted to `#8B66FF` (contrast vs fog 4.75, up from 2.52), eye `#F3ECFF`, ring edge `#FFF4D6` (cream vs ambient 6.44, up from 1.03) | same, 16 tris | same, 64 tris | 2,976 | `Acc_UpperTorso_Extras` 554 -> 480 (-74) | **2,982** (headroom 18) | 192 |
| g5 Tower Warden | stacked stone tower + beacon | ring band `#14C7B0`, eye `#E8FFFA` | same, 16 tris | same, 64 tris | 2,992 | `Acc_UpperTorso_Look` 514 -> 432 (-82) | **2,990** (headroom 10) | 192 |
| g6 Shadow Gatekeeper | jagged shadow wings | ring band `#F0384B`, eye `#FFE8EA` (cream vs ambient 7.10) | same, 16 tris | same, 64 tris | 2,964 | `Acc_UpperTorso_Look` 644 -> 560 (-84) | **2,960** (headroom 40) | 192 |

Rules: the locked zone accent stays on the body and the silhouette glow (no accent colour is
renamed or removed). The pale marker colour `#FFF4D6` is used for the eye core and the ring
inner edge so low-contrast accents still read; for g4 the ring outer band uses `#8B66FF` (a
lighter violet of the same hue) because `#5B33D6` is 2.52 against its fog and 1.03 against its
ambient. Every new mesh is an `Acc_*` accessory welded by `WeldConstraint` to one valid R15 body
part (`Head` for the eye, `LowerTorso` for the ring; `HumanoidRootPart` is not allowed by
`check_accessories_v76.mjs`).

### 3.2 Size on screen at 20 and 60 studs (FOV 70, 390 x 844)

| Guardian | Guardian height | Eye marker (16 tris) | Ring outer diameter (64 tris) |
| --- | --- | --- | --- |
| g1, g6 (scale 2.1) | 386 px @20, 132 px @60 | 31 px @60 / 93 px @20 | 133 px @60 / 399 px @20 |
| g2, g4 (scale 2.0) | 368 px @20, 125 px @60 | 30 px @60 / 89 px @20 | 127 px @60 / 380 px @20 |
| g3, g5 (scale 1.9) | 350 px @20, 119 px @60 | 28 px @60 / 85 px @20 | 120 px @60 / 361 px @20 |

At 60 studs the eye is 28-31 px and the ring is 120-133 px wide: both clear the 12 px phone text
floor with margin, unlike the current twin visor bars (22 x 17 px each; 7 x 6 px on g3/g5).

### 3.3 Model files and upload list (never uploaded here)

- `devtools/qcguardv81/stage2/stage2_spec.json`: single source of truth (hosts, sizes, offsets,
  triangles, reclaim table, colours).
- `devtools/qcguardv81/stage2/build_stage2_meshes.py`: writes the OBJ files and the upload list.
  No network, no Open Cloud call, no asset id.
- `devtools/qcguardv81/stage2/models/<gid>_Acc_Head_Eye.obj` (6 files, 16 triangles each) and
  `<gid>_Acc_Ground_Ring.obj` (6 files, 64 triangles each).
- `devtools/qcguardv81/stage2/upload_list.json`: 12 items, each with guardian, pack, name, host,
  file, size in studs, centre in studs, triangles, material `Neon`, colour, display name,
  `assetId: null`, `uploaded: false`, group `5809182`, plus the after-triangle totals. The ring
  mesh is identical for all six guardians except scale: upload once and scale.
- Publisher upload step (later, only after the owner approves the look renders): upload 7 meshes
  (6 eye files + 1 ring file; or 12 files if uploaded per guardian), then rebuild the guardian
  modules with the new `Acc_Head_Eye` / `Acc_Ground_Ring` rows and the polycut reclaim, and
  re-run `node r15acc76/check_accessories_v76.mjs` (all 61 characters) and `./verify.sh`. No
  Robux is spent on mesh uploads for group `5809182`; the owner must approve first.

### 3.4 Tests that prove stage 2 (model files and numbers; nothing is in the place yet)

- `stage 2: 12 model files exist and each OBJ holds the counted triangles (6 x 16 + 6 x 64)`.
- `stage 2: every guardian stays under the 3,000 accessory cap and the body stays 192 tris`
  (2,982 / 2,980 / 2,990 / 2,982 / 2,990 / 2,960; headroom 10 to 40).
- `stage 2: reclaim meshes exist in the current accessory table and reclaim matches the spec`
  (g1 550 -> 470, g2 766 -> 676, g3 476 -> 390, g4 554 -> 480, g5 514 -> 432, g6 644 -> 560).
- `stage 2: upload list has 12 items, all assetId null and uploaded false, group 5809182, hosts
  are valid R15 body parts (not HumanoidRootPart)`.
- `stage 2: the eye marker and the ring are 28-31 px and 120-133 px at 60 studs`.
- `stage 2: g4 ring band contrast vs fog >= 4.5 and the pale eye colour vs ambient >= 4.5 in
  every zone; no zone accent file is edited`.
- After the publisher applies stage 2: `check_accessories_v76.mjs` (61 characters), `rig-audit`,
  and `./verify.sh` (all must pass; the body stays the standard R15 rig).

### 3.5 Rollback

Stage 2 is not applied. If it is built and later fails: restore the six guardian modules and the
manifest from git, keep the uploaded mesh ids unused (no player-facing change), re-run
`check_accessories_v76.mjs` and `./verify.sh`. Rollback trigger: any guardian fails the accessory
check, reads worse than before at 60 studs, or the eye/ring clips through the body during
`guardian_wake_v81` / `guardian_chase_v81` / `guardian_carry`.

---

## 4. Stage 3: nests, spawn points and audio (plan only, costed)

Not built. Every item is an owner choice. Cost unit: Robux (always 0), new part instances, new
audio uploads, minutes of publisher work. No paid items; no experience setting change.

### 4.1 Nests (recommended)

Move each nest 8 studs deeper (`+(-8)` on Z) so it sits at `gateZ - 16`, not 8.8 studs from the
exit line, and repaint the nest ring in the zone accent. No new parts: move the existing
`GuardianNestDisc` + 8 ring parts + 6 spikes (15 parts per zone, 90 parts total) or move the
`GuardianHome` offset in `GameConfig` only (`GuardianNestBackOffset`: 4 + (-8) = -4) and move the
decor with the same delta. Cost: **0 Robux, 0 new parts, 0 uploads**, about 20 minutes.

| Zone | Nest before `(X, Z)` | Nest after `(X, Z)` | Ring colour before | Ring colour after | Parts |
| --- | --- | --- | --- | --- | ---: |
| p1 | (-161.5, 358) | (-161.5, 350) | cyan (spikes) | `#FF8A2B` | 0 |
| p2 | (-161.5, 158) | (-161.5, 150) | amber | `#00D4FF` | 0 |
| p3 | (-161.5, -42) | (-161.5, -50) | mint | `#C8F53A` | 0 |
| p4 | (-161.5, -242) | (-161.5, -250) | crimson | `#5B33D6` (ring band `#8B66FF`) | 0 |
| p5 | (-161.5, -442) | (-161.5, -450) | blue | `#14C7B0` | 0 |
| p6 | (-161.5, -642) | (-161.5, -650) | amber | `#F0384B` | 0 |

Alternative (owner may decline): keep the nests where they are. The fair top route is 12.8 studs
from the pedestal and the stage 1 numbers keep it fair either way.

### 4.2 Spawn points (owner choice)

| Option | What | Parts | Cost | Note |
| --- | --- | ---: | --- | --- |
| A (recommended) | Keep the one `SpawnLocation` at (-188, 16.6, 416) with the new 16-stud safe room | 0 | 0 Robux | Already 50 studs past gate 1 and 36 past `SafeZoneZ`; no map change. |
| B | Six safe-side respawn pads inside the yard at Z 388 / 396 / 404, X -213.5 and -153.5 (12 parts: 6 pads + 6 glow rims) | 12 | 0 Robux | A caught player respawns near the gate side they came from; the yard still has 2,964 parts of 3,000 budget (12 parts fit). |

Do not put respawn pads inside a zone: a pad at the gate landing would spawn caught players next
to the nest (8.8 studs today).

### 4.3 Audio (recommended)

Reuse the four existing Approved ids; add two new cues (one upload each, mono 44.1 kHz, about
17-19 kB on disk, about 21 kB decoded per second, RMS -20 dBFS, peak -6 dBFS, group `5809182`,
free upload, 0 Robux):

| Cue | Status | When | Id / size | Cost |
| --- | --- | --- | --- | --- |
| `guardian_alarm` | reuse | wake | `rbxassetid://135109421614413` (1.93 s) | 0 |
| `guardian_growl` | reuse | wake | `rbxassetid://115947976559526` (3.00 s) | 0 |
| `whoosh` | reuse | chase start | `rbxassetid://114293279859922` (0.63 s) | 0 |
| `card_lost` | reuse | catch | `rbxassetid://82976269865078` (1.06 s) | 0 |
| `guardian_giveup` | **new** | gap reaches 40 studs or chase reaches 20 s | new upload: 0.8 s, about 17 kB | 0 Robux, 1 upload |
| `guardian_overdrive` | **new** | overdrive starts at 12 s | new upload: 0.9 s, about 19 kB | 0 Robux, 1 upload |

Pins: `guardian_alarm` and `guardian_growl` keep the audio QC V81 gains (-18.0 dBFS family); new
cues target the same guardian family (-18.0 dBFS effective at 12 studs) and must be added to
`AudioLogic`, the allow list and the manifests by the audio owner (not this pass).

### 4.4 Cost roll-up

| Option | Robux | New parts | New uploads | Publisher time |
| --- | ---: | ---: | ---: | --- |
| 3A nests + 4.3 audio + spawn A | 0 | 0 | 2 | about 45 minutes |
| 3A nests + 4.3 audio + spawn B | 0 | 12 | 2 | about 70 minutes |
| Audio only (nests and spawn stay) | 0 | 0 | 2 | about 25 minutes |

### 4.5 Tests and rollback (when built)

- Nest move: `inZone` distance from nest to top exit >= 16 studs; nest is still 22+ studs from
  the pedestal path; guardian home clamp unchanged; the 6 zones are identical.
- Spawn option B: every pad is 16 studs from the other pads and at Z >= 388; no pad inside a
  zone; part budget <= 3,000.
- Audio: new cues added to `AudioLogic`, the allow list and the manifests; rate limits unchanged;
  no cue plays more than once per event.
- Rollback: nests are a `GameConfig.GuardianNestBackOffset` value plus a decor move (revert from
  git); spawn pads are 12 named parts (delete by name); audio is two ids (remove from
  `AudioLogic`). Rollback trigger: any nest overlaps a RunWall, any pad sits in a zone, or a new
  cue fails moderation.

---

## 5. Renders (software renders, closed to `promo/qcguardv81/`)

Method: `lune run devtools/qcguardv81/export_guardian_scene.luau` reads `Place1.rbxl` (read-only:
nest discs, rings, spikes, pedestals, gates, RunWalls, spawn) and `QcGuardV81` (palettes, sizes,
sim rows, 24 traces) into `devtools/qcguardv81/render_scene.json`.
`python3 devtools/qcguardv81/render_guardians.py` draws every image with Pillow. Each image
carries the caption **"SOFTWARE RENDER - not Roblox Studio"**. The guardian is a box proxy with
the standard R15 proportions plus the silhouette shapes; it is not a screenshot.

| Files | Content |
| --- | --- |
| `g1..g6_before_20.png`, `g1..g6_after_20.png` | Each guardian at 20 studs, before (live) and after (stage 2 plan) in its zone dusk palette |
| `g1..g6_before_60.png`, `g1..g6_after_60.png` | Same at 60 studs (119-132 px tall; eye 28-31 px; ring 120-133 px) |
| `chase_p1.png` .. `chase_p6.png` | Top-down chase diagram per zone: nest, pedestal, buried card, RunWalls, gate and safe line, spawn, routes, before catch marker (r 3.5, caught at 12.53 s with a 0.5 s read), after give-up point (gap 40), dash trace, full before/after number rows |
| `contact_sheet.png` | All 24 guardian views in one board |

31 PNG files in total.

---

## 6. Apply steps for the publisher (`Place1.rbxl` owner only)

```bash
# 0. Read-only tests first (no place change)
cd devtools && lune run tests/qcguardv81_tests.luau

# 1. Dry run (validates every anchor, writes nothing)
cd .. && lune run devtools/qcguardv81/apply_qcguardv81.luau

# 2. Apply to the live place (writes Place1.rbxl + devtools/qcguardv81/rollback_v81.json)
lune run devtools/qcguardv81/apply_qcguardv81.luau --apply

# 3. Re-export and gate
cd devtools
lune run extract_scripts.luau
lune run tests/qcguardv81_tests.luau
./verify.sh                      # must end with OVERALL: PASS

# 4. Proof report (optional on the applied place)
cd .. && lune run devtools/qcguardv81/check_qcguardv81.luau \
  --baseline /tmp/Place_qcguard_before.rbxl --place Place1.rbxl

# 5. Publish ONLY with OVERALL: PASS, the owner's explicit yes and the place-owner chat
cd devtools && node publish.mjs
```

Stage 1 rollback command (place owner only):

```bash
lune run devtools/qcguardv81/apply_qcguardv81.luau --rollback devtools/qcguardv81/rollback_v81.json --apply
```

Stage 2 upload steps (later, owner approval first, publisher chat): upload the 7 meshes from
`devtools/qcguardv81/stage2/models/` (6 eye files + 1 ring file, or 12 if per guardian) to asset
group `5809182` using the display names in `upload_list.json`, record the returned ids in the
guardian build specs, rebuild the six guardian modules with `Acc_Head_Eye` and `Acc_Ground_Ring`
and the reclaim rows, then run `node r15acc76/check_accessories_v76.mjs` and `./verify.sh`.
This pass never uploads.

The apply script never changes `GameConfig.Version`, never adds an asset id or a new instance
class, never edits a save field, price, income or Speed value, and never runs `publish.mjs`.

---

## 7. What is not verified

- No Roblox Studio run: the chase feel (straight-line movement, clamps, catch timing, wall
  clipping, camera) is not tested in the engine. Everything above is R0-R4/R5 headless proof
  plus software renders.
- No phone run: thumb input while carrying, the 12.8 studs/s carry speed on a real connection,
  and the 60-stud read on a small speaker and screen need the owner on his iPhone.
- No live apply: this pass does not edit `Place1.rbxl`; the applied state was proven only on a
  `/tmp` copy by `check_qcguardv81.luau` (34/34 checks, rollback byte-identical).
- Stage 2 meshes are not uploaded and not in any guardian module; the renders show box proxies,
  not the Blender-built R15 models.
- Stage 3 is plan only.
- Manual checks for the owner after apply: (1) take p1 pedestal pack, wait 0.5 s, run forward:
  you must outpace the guardian and it must give up around gap 40 (about 9.5 s); (2) pull the p1
  buried card and run to the gate with a 0.5 s pause: you must reach the gate with the guardian
  behind you; (3) dash away from any guardian at any distance before it grabs you: it must give
  up and walk home; (4) let it chase for 12 s without running: "Guardian Overdrive!" plays and it
  must give up at 20 s; (5) walk to the spawn at (-188, 416) and confirm nothing catches there;
  (6) run behind a RunWall and confirm the guardian still clips through it (known U9, not fixed
  by stage 1).

---

## 8. Stage 3 update (built as design and tooling only)

Stage 3 is built as `devtools/qcguardianv81/s3/` (audit, spec, shared module, apply, check,
rollback manifest, tests, renders). See `docs/QC_GUARDIAN_V81.md` for the audit, defect table, plan,
commands, rollback and phone check list. Stage 3 is applied in `Place1.rbxl` in 0.107.0 (Roblox v103) with spawn A only. The nest audio cue ids are documented only and not wired; spawn B stays off.
