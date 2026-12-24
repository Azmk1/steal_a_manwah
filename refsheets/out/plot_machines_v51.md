# Plot front machines — 0.51.0 (Roblox v51) reference sheet

Owner brief (Azm, 2026-12-24): "the treadmill should be in front of ur plot with an upgrade circle
near it and that's how you get faster... at the same time maybe the intern system does fit in
since it's good to have a variety of things." The front strip of every plot carries one small
machine cluster on the right side of the gate: the treadmill, a lit Speed upgrade ring, a lit
Helper ring, and a compact Helper Station stand. All numbers below are the truth in
`ReplicatedStorage.PlotMachineLogic` and the place builder `devtools/plotmachines/apply_plotmachines.luau`.

## 1. Header

- Name: Plot Front Machines (Treadmill + Speed Ring + Helper Station + Helper Ring).
- What it is: one walk-up upgrade cluster in the open strip between each plot fence and the plot lane.
- Purpose: make the treadmill and the Studio Assistant helpers read as plot machines, not menu
  features, and keep the plot entry, hatch ring, pedestal and base board clear.
- Version: 0.51.0 (Roblox v51). No new asset uploads; all parts are plain Roblox parts, all labels
  are native GUI on `BillboardGui` in the navy glass style.

## 2. Views

The plot front is on the -Z side. Plot center X is `c` (Plot1..5: -200, -152, -104, -56, -8); the
plot front fence is Z 685, the plot lane edge is Z 671.55, and the yard floor top is Y 16.1. Gate
opening X `c-8.5 .. c+8.5` and doormat stay clear.

Top view offsets from plot center `c` (studs):

```
Z=685.0  fence  ---- post ----- post ----- GATE ----- post ----- post ----
                                       [doormat c-8.5..c+8.5]
Z=684.3                     [HelperStation 4.0 x 1.8] (c+14.8..c+19.0)
Z=682.2                          ( lit Helper ring r1.85, c+16.9, Z 680.35 )
Z=682.2            ( lit Speed ring r1.85, c+11.85, Z 680.35 )
Z=677.95        [ Treadmill 9.6 wide x 6.4 deep, c+9.4..c+19.0, rotated +90 deg ]
Z=671.55 ==== plot lane walkway edge ====
```

- Front view: treadmill long side spans the right front; its console sits at the east end with the
  screen facing west toward the plot gate so a player walking home sees it. The Speed ring glows
  cyan on the floor just in front of the treadmill. The Helper Station is a 1.0-high base cabinet
  with a 2.4-high back screen panel at the fence; its lit blue-cyan ring sits directly in front.
  A hired Intern, Editor or Producer R15 model idles on the stand top facing the owner.
- Side view: base cabinet is 1.8 deep and clears the fence by 0.7; treadmill top is 0.6 above the
  lane floor; rings are flat 0.08 discs, non-collide.
- Back view: back panel faces the fence and does not touch it; fence posts, rails and caps stay
  unchanged.
- 3/4 view: the cluster sits entirely inside the right front pocket `c+9.4 .. c+19.0`,
  Z `671.55 .. 684.3`; the left front pocket stays open, and the 17-stud gate path stays open.

States:
- Speed ring: normal cyan glow; label shows `SPEED UPGRADE · LV n` / `NEXT $cost  +gain SPEED` /
  `STEP INTO THE RING`. At level 35: `SPEED UPGRADE · MAX` / `TREADMILL MAX LEVEL` (0.70.0).
- Helper ring and station: `HELPER · NONE` / `NOW +$0/s` / `NEXT INTERN $1,000` /
  `ADDS +$1/s · STEP IN`; owned tiers show `HELPER · INTERN` / `NOW +$1/s` /
  `NEXT EDITOR $14,000` / `ADDS +$9/s · STEP IN`; Producer shows `HELPER · PRODUCER` /
  `NOW +$30/s` / `MAX TIER` / `NO MORE UPGRADES`.
- No owner / empty stand: stand top is empty; label still shows the local player's own helper
  prompt on their plot. On another player's plot the label shows the local player's own prompt
  dimmed? No: it shows `HELPER STATION` / `OWN PLOT TO UPGRADE` so the visitor is not misled.

## 3. Silhouette

Solid black at thumbnail size: a low horizontal treadmill block with a raised console at one end,
two flat coin-like floor rings in front, and a small cabinet with a tall screen slab behind the
right ring; the middle gate gap stays empty. It reads as a compact service cluster, not a wall.

## 4. Palette

| Role | Hex | Use |
| --- | --- | --- |
| Navy deep | `#051428` | label glass, ring inner disc, stand cabinet body |
| Navy mid | `#0a1932` | label header/panel stop, stand base trim |
| Cyan | `#00d4ff` | Speed ring outer glow, label edge and info text, ring accent |
| Blue | `#1e90ff` | Helper ring outer glow and station screen light |
| White | `#f0f8ff` | label titles, console screen light |
| Muted | `#8eacd0` | label hints (`STEP INTO THE RING`, `ADDS ...`) |
| Purple (rare) | `#a855f7` | optional Producer stand badge only (same as HUD rare state) |

No new colours; values match `GuiTheme`.

## 5. Hard numbers

| Item | Value |
| --- | --- |
| Plot front strip | Z 671.55 .. 685.0, fence Z 685.0, lane edge Z 671.55, floor Y 16.1 |
| Gate path (keep clear) | X `c-8.5 .. c+8.5`, Z 671.55 .. 685.0, plus doormat X ±8.5, Z 680.0 .. 685.4 |
| Treadmill center | `(c+14.2, floor 16.1, 674.75)`, yaw +90°, footprint 9.6 (X) x 6.4 (Z), X `c+9.4..c+19.0`, Z 671.55..677.95 |
| Treadmill deck | top at Y 16.7; console at east end `c+18.5`, screen faces west (-X) |
| Speed ring center | `(c+11.85, floor+0.04, 680.35)`, outer radius 1.85, trigger radius 1.60, height 0.08 |
| Helper ring center | `(c+16.9, floor+0.04, 680.35)`, outer radius 1.85, trigger radius 1.60, height 0.08 |
| Helper Station base | 3.8 (X) x 1.0 (Y) x 1.8 (Z), center `(c+16.9, 16.6, 683.4)`, X `c+15.0..c+18.8`, Z 682.5..684.3, top Y 17.1 |
| Helper Station back panel | 3.2 (X) x 2.4 (Y) x 0.25 (Z), center `(c+16.9, 18.3, 684.1)`, bottom Y 17.1 |
| Helper rig feet | `(c+16.9, 17.1, 683.3)`, standard R15 5.46 studs tall, idle clip, non-collide |
| Speed ring label | BillboardGui 5.4 x 2.3 studs, adornee SpeedRing.RingGlow, offset Y +3.3 |
| Helper label | BillboardGui 5.8 x 2.9 studs, adornee HelperStation.Base, offset Y +7.8 |
| Label type | Michroma titles, Rajdhani body, 3-4 rows, native frames, no images |
| Clearances | ring to treadmill 0.55; Speed ring to Helper ring 1.35; Helper ring to stand 0.30; stand to fence 0.70; cluster to gate edge 1.50 |
| No-overlap checks | treadmill, rings, stand; gate path; hatch pad circle (center `c,705`, radius 8); pedestal (`c-13,716`, 6x6); base board (near spawn) |

Helper rebalance (owner: hatched units stay the main earner; helpers are a small bonus; Producer and its upgrades repriced in 0.70.0):

| Tier | Full price | Upgrade from previous | Income | Upgrade adds | Full payback | Upgrade payback |
| --- | --- | --- | --- | --- | --- | --- |
| Intern | 1,000 | 1,000 | +$1/s | +$1/s | 1,000 s (16:40) | 1,000 s (16:40) |
| Editor | 15,000 | 14,000 | +$10/s | +$9/s | 1,500 s (25:00) | 1,556 s (25:56) |
| Producer | 280,000 | 265,000 | +$30/s | +$20/s | 9,333 s (155:33) | 13,250 s (220:50) |

- Intern straight to Producer: 279,000 coins, +$30/s (payback 9,300 s, 155:00).
- Payback floor: 1,000 s full and 1,500 s upgrade, at least 33x the 30 s hatch timer.
- Saved field `helpers.tier` is unchanged; old saves keep the tier and pay the new rate.
- No helper multiplier; helper income stays flat, added after Shelf and rebirth multipliers.

## 6. Do and don't

- Do keep the gate opening X ±8.5 and the doormat clear at all times.
- Do keep the Speed ring, Helper ring and Helper Station in the right front pocket only.
- Do face the treadmill console west toward the gate and face the helper model toward the owner.
- Do keep the rounded navy glass label with cyan/blue accents and Michroma/Rajdhani text.
- Don't place a machine on the hatch ring (center c,705, radius 8) or the pedestal (c-13,716).
- Don't make the rings collide or block the lane edge Z 671.55.
- Don't add cover art, logos, new uploaded images or paid items; titles stay plain text.
- Don't change treadmill level math, Speed gain, saved `treadmillLevel` or the F prompt path.

## 7. Build checklist

- [ ] Every Plot1..5 has Treadmill (yaw 90°, center offset +14.2, Z 674.75), SpeedRing,
      HelperRing and HelperStation at the offsets above.
- [ ] Cluster rects do not intersect each other, gate path, hatch ring, pedestal or base board.
- [ ] SpeedRing and HelperRing parts are flat neon discs, non-collide, non-query; Step trigger
      radius 1.60.
- [ ] Treadmill console is east of the deck and its screen faces west; helper rig feet on stand
      top at Y 17.1.
- [ ] Client labels use `PlotMachineLogic.speedLabel` and `PlotMachineLogic.helperLabel`; server
      uses `PlotMachineLogic.insideRing` for both rings.
- [ ] Helper model spawns on the HelperStation stand when owned; old saves with any tier keep it.
- [ ] Treadmill slat animation follows model orientation after the 90° turn.
- [ ] Place part/draw-call counts stay at or below 2,950; place report and tests pass.
- [ ] Look renders at 390x844 and 844x390 saved under `promo/social_v51/` and reviewed.
