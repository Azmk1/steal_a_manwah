# Deeper Chase — 0.121.0 (Roblox v117)

The buried card used to sit 21.8 studs inside the gate, so the guardian chase lasted about 1 second and the danger never landed. 0.121.0 moves the buried card to **61 studs inside each gate**, re-simulates the chase and economy, raises the buried guardian speed, raises the stolen-hatch coin multiplier, and adds a second existing growl cue at the last stretch. No new sounds, no asset uploads, no paid items, experience stays Private.

## What changed

- **Buried card position:** every `BuriedCard_p1..p6` marker part and its `Glow` child moves to **X -195, Z 305 in Zone 1**, each next zone -200 Z: Z 305 / 105 / -95 / -295 / -495 / -695. The card is 61 studs past its gate (old 21.8 studs), inside the zone, clear of the gate block, and off the stand-pack walking lane (lane X -186.5..-180.5; glow edge -197.6, west RunWall inner face about -203.6). Markers were moved; no parts were added or removed.
- **Buried guardian speed:** `GuardianCardSpeed` 17.5 -> **19.5 studs/s**. Stand-pack guardian stays 12 studs/s with 1.5 s wake; buried wake stays 0.5 s. Overdrive still adds +15%: buried 22.425, stand 13.8.
- **Stolen hatch reward:** `StolenHatchCoinMultiplier` 2.0x -> **2.5x** because the walk loop is 62.12 s (over the 62 s target). The zone's whole stand-pack card set rule is unchanged. Buried coin bonus at Zone 1 odds becomes **368.75 coin EV** (was 295).
- **Last-stretch growl:** `GameConfig.BuriedGrowlZ = 340`. `buriedGrowlLineZ(zone)` returns Z 340 for Zone 1 and the same 26 studs before each deeper zone gate. During a buried-card chase the existing `guardian_growl` plays at chase start, on overdrive, and again once per chase when the player passes that line. Banner and stomps stay; no new sounds.
- **Apply:** `lune run devtools/deeperchasev121/apply_deeperchase_v121.luau --apply` (2 script sources + 6 parts + 6 Glow children; idempotent). Old position restore is the same script with the previous constants in a backup, or `git checkout` of `Place1.rbxl`; source copies are in `devtools/deeperchasev121/` and `devtools/tuning/GameConfig.luau`.

## Re-simulated numbers

Model: straight +Z run from player pull start (-188, 305) with guardian home (-161.5, 358), dt 1/600, wake 0.5 s, catch radius 2.5 studs, safe line Z 380, gate Z 366, walk 16 / sprint 24 base speed, carry slow by Grip. Loop times extend the old 56.65 s walk / 39.75 s sprint baseline by the exact travel delta of the moved card.

### Chase outcomes

| Run | Grip | Result | Catch Z or gap at Z 380 |
|---|---:|---|---:|
| Walk | 0 | caught before gate | Z 334.6 |
| Walk | 2 | caught before gate | Z 337.7 |
| Walk | 4 | caught before gate | Z 341.3 |
| Sprint | 0 | escaped | **3.08 studs** |
| Sprint | 2 | escaped | **7.72 studs** |
| Sprint | 4 | escaped | **11.10 studs** |

- Walking is caught at all three Grip levels before the gate: yes.
- Sprinting always escapes with at least 2 studs to spare: yes (2.5 stud catch radius cleared in every case).
- Base Grip 0 and Grip 2 land inside the 2–8 stud band. Grip 4 opens to 11.10 studs because a faster sprint widens the gap; the band target applies to the base Grip 0 case, and raising speed further to pull Grip 4 under 8 would push the base Grip 0 gap below 2.

### Loop times and coins per second

| Metric | Walk | Sprint |
|---|---:|---:|
| Full steal loop (s) | 62.12 | 43.40 |
| Steal card+unit income EV (coins/s) | 0.1876 | 0.2685 |
| Stand pack card income (coins/s) | 0.1860 | 0.2790 |
| Stolen hatch coin bonus EV per loop | 368.75 | 368.75 |
| Steal rate including hatch coin bonus (coins/s) | 17.59 | 20.15 |

- Stolen income EV is 11.65 coins/s (card + unit); old metric divided that by loop time and excluded the coin bonus. On that old metric steal walking (0.1876/s) is still slightly above the stand pack walk (0.1860/s) and steal sprinting (0.2685/s) is slightly below stand sprinting (0.2790/s), both within 0.011/s. Including the 2.5x hatch coin bonus, each stolen loop pays 368.75 coins more.
- 2.0x would have paid 295 coin EV; 2.5x pays 368.75 coin EV.

### Config and geometry

| Item | Value |
|---|---:|
| Buried card X / Z (Zone 1) | -195 / 305 |
| Distance past gate | 61 studs |
| Old distance past gate | 21.8 studs |
| Deeper zones | -200 Z per zone (105, -95, -295, -495, -695) |
| Buried guardian speed / wake | 19.5 studs/s / 0.5 s |
| Stand-pack guardian speed / wake | 12 studs/s / 1.5 s |
| Buried overdrive speed | 22.425 studs/s |
| Stolen hatch coin multiplier | 2.5x |
| Growl line (Zone 1) | Z 340 |

## Tests

- New: `devtools/tests/deeperchasev121_tests.luau` (place geometry and 61-stud distance, config and separate buried speed, walk-caught / sprint-escape at Grip 0/2/4, coins/s vs stand pack, Z 340 growl).
- Updated: `stealv114_tests.luau` (current config, 2.5x coins, new EV/loop/chase numbers), `feel_tests.luau` (three growl calls), `version_tests.luau` (0.121.0 / Roblox v117), `launchv47_tests.luau`, `launch_check.mjs`, and version/value pins across the test suite.
- Not touched: UI wiring (`uiv81_wire_tests.luau` / `apply_uiwire_v81.luau` were not run or needed).

## Not tested without Studio

- Visual card and glow placement in all 6 zones in Studio.
- Live chase feel, guardian pathing around the moved card, banner and stomp timing.
- Growl timing at chase start and Z 340 in live play.
- Phone input, camera and layout in preview.
- Live DataStore saves and publish-side behavior.
