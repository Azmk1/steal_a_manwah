# Movement trails — 0.52.0 (Roblox v52) reference sheet

Owner brief (Azm, 2026-12-24): "five trails with real looks, one per tier colour already in the game
(Common #8E98A6, Rare #4A8BE0, Epic #9B5CF0, Legendary #F2B93B, Mythic #E0362F)... particle ribbon
that only shows while the player sprints, slides, dodges or wall runs... a TRAILS panel in the HUD,
same navy glass style as UNITS... prices suggested in the brief (set to 2,500 / 30,000 / 100,000 / 220,000 / 380,000 coins in 0.70.0, see Hard numbers)...
One trail equipped at a time, saved per player, default is none... Slow Mode hides the trail
particles entirely and keeps movement speed unchanged." This brief is the owner's approval for the
screen and VFX scope; no further approval stop is needed for this task. All numbers below are the
truth in `ReplicatedStorage.TrailsLogic` and the panel builder in `devtools/trails/StarterGui.Hud.HudClient.luau`.

## 1. Header

- Name: Movement Trails (TRAILS panel + player ribbon VFX).
- What it is: five buy-once, coin-only movement ribbons, one per existing tier colour, shown on a
  standard R15 player only while sprinting, sliding, dodging or wall running.
- Purpose: make movement a visible reward, the first piece of the "extra stuff" around the core
  steal -> hatch -> treadmill loop. No paid items, no Robux, no PvP.
- Version: 0.52.0 (Roblox v52). No new asset uploads: every texture is an existing `fx/` or
  VfxCatalog image id already in the place.

## 2. Views

The panel is a normal HUD panel built in the navy glass style: `GuiTheme.panelSize` = 366 x 694 on
390 x 844 (panel margin 12), and 524 x 648 on 844 x 390. Header strip 50 px with title `TRAILS`
and the round X close button. Content is one scrolling well.

States shown on the look images (390 x 844 and 844 x 390):
- **Closed HUD**: the normal utility row shows `SLOW MODE` on the left and a new `TRAILS` glass
  button to its right (`D.Margin + 156`, 102 x 44 design px). The 4 x 2 action grid is unchanged.
- **Panel, all unowned / some owned**: an intro row explains the rule
  ("One trail at a time. Shows only while you sprint, slide, dodge or wall run. Slow Mode hides trails.").
  Five rows, tier order Common -> Mythic, each 112 px high:
  - left: a 84 x 72 navy live preview well with the trail's own coloured ribbon bar, two moving
    streak lines (one loop tween each, skipped while SLOW MODE is on) and the tier accent edge;
  - middle: trail name in Michroma 12, tier tag in the tier colour, `PRICE $n` or `OWNED` line,
    one-line shape note in muted text;
  - right column, 96 px wide: top button is `BUY $price` (primary, disabled look when coins are
    short) or an `OWNED` chip (disabled tab style); bottom button is `EQUIP` (enabled only when
    owned and not equipped) or `EQUIPPED` (disabled, active style).
- **Pressed / disabled**: use the normal `newButton` styles (primary, tab, disabled slate).
- **Equipped state**: `EQUIPPED` button, row accent stroke stays in the tier colour; the world
  ribbon uses the equipped trail only while a movement state below is active.
- **SLOW MODE on**: no world trail particles, no trail ribbon, and the panel previews are static.

World ribbon states (third-person back view, standard R15):
- **Idle / walking**: nothing. No ribbon, no trail particles.
- **Sprint (24 studs/s), slide, dodge dash, wall run**: the equipped ribbon streams behind the
  HumanoidRootPart from 2.7 studs above the feet to -2.4 below (top attachment `(-0.7, 1.3, 0)`,
  bottom `(-0.7, -2.4, 0)` on the root) plus a light particle emitter on the root.
- **No trail equipped**: nothing, even while sprinting. Default save state is none.

## 3. Silhouette

At thumbnail size the HUD reads as one narrow glass panel with five stacked horizontal cards; each
card shows a small bright ribbon swatch in a dark well on the left and two stacked buttons on the
right. Each trail's silhouette is one ribbon body of a different width, texture and length: a short
soft smoke tuft (Common), a clean medium line (Rare), a thin long speed stripe (Epic), a wide bright
band (Legendary), and the widest longest swirl with sparks (Mythic).

## 4. Palette

| Role | Hex | Use |
| --- | --- | --- |
| Navy deep | `#051428` | panel and preview well fill (from `GuiTheme`) |
| Navy mid | `#0a1932` | panel header/glass top stop |
| Cyan | `#00d4ff` | panel edge, close button, default HUD accent |
| Tier Common | `#8E98A6` | Dust Runner ribbon, row accent, tier tag |
| Tier Rare | `#4A8BE0` | Tide Dash ribbon, row accent, tier tag |
| Tier Epic | `#9B5CF0` | Violet Pulse ribbon, row accent, tier tag |
| Tier Legendary | `#F2B93B` | Solar Streak ribbon, row accent, tier tag |
| Tier Mythic | `#E0362F` | Crimson Break ribbon, row accent, tier tag |
| White | `#f0f8ff` | titles, button labels |

No new palette colours outside the five locked tier colours and existing `GuiTheme` values.

## 5. Hard numbers

Trail definitions (live 0.70.0 prices; ids are the NetGuard enum values):

| Id | Name | Tier | Colour | Price (coins) | Ribbon texture (existing id) | Width (studs) | Lifetime (s) | TextureLength | Particle texture | Particle rate (full) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `dust` | Dust Runner | Common | `#8E98A6` | 2,500 | DustPuff `118671952460796` | 1.05 | 0.26 | 1.0 | ParticleRound `96035189912423` | 8 |
| `tide` | Tide Dash | Rare | `#4A8BE0` | 30,000 | WindStreak `110680587061278` | 1.30 | 0.40 | 1.6 | WindStreak `110680587061278` | 12 |
| `pulse` | Violet Pulse | Epic | `#9B5CF0` | 100,000 | SpeedLine `92137364285086` | 1.20 | 0.50 | 2.2 | SpeedLine `92137364285086` | 14 |
| `solar` | Solar Streak | Legendary | `#F2B93B` | 220,000 | Glow `74585671190847` | 1.75 | 0.62 | 1.8 | Glow `74585671190847` | 16 |
| `crimson` | Crimson Break | Mythic | `#E0362F` | 380,000 | WindSwirl `130025732818589` | 1.95 | 0.72 | 2.6 | spark_trail `128148691061421` | 20 |

- Ribbon colour keys: 0 = light core, 0.45 = tier colour, 1 = darker tier fade. Width at 45%
  intensity is 45% of the max width, as the existing `MovementVfxMath.trailWidth`.
- Trail is visible only when `sprinting or sliding or wallRunning or dashing` (dash window 0.24 s)
  and an owned trail is equipped, and `SlowMode ~= true`. Walking gives no trail.
- Particle rate scales by the existing MovementVfx quality `particleMultiplier`; low quality uses
  fewer particles; SLOW MODE disables both the Trail and the emitter (rate 0, Enabled false).
- Save shape: one field `trails = { owned = { <ids in tier order> }, equipped = "" | <owned id> }`.
  Old saves without `trails` load as `{ owned = {}, equipped = "" }`. Sanitize drops unknown ids,
  duplicates, and any equipped id that is not owned; equipped is one trail or empty.
- Remote: `TrailAction` RemoteFunction, args `(action: "buy" | "equip", trailId: valid id or "none")`,
  NetGuard rate limit 5/s, burst 8. Server checks ownership, coin balance, one equip, saves after.
- HUD design pixels (390 px canvas): panel 366 x 694; content inset 14 / header 50 + 8;
  intro row 48; trail row 112; row gap 8; preview well 84 x 72 at x 14, y 14; text column x 108;
  button column width 96 at right -8; buttons 40 high (touch target at least 44 screen px via
  `GuiLayout.touchTargetSize`); text 12 px minimum; tier bar 4 px wide.
- World VFX attachments are unchanged from the existing MovementVfx trail: root top `(-0.7, 1.3, 0)`,
  root bottom `(-0.7, -2.4, 0)`. R15 player rig and walk/sprint/slide/dodge speeds are untouched.

## 6. Do and don't

- Do keep all five trail colours exactly on the locked tier hex values, and use the same hex for
  the ribbon, the row accent bar and the tier tag.
- Do keep the default state at none: a new or old save without `trails` shows no world ribbon until
  the player buys and equips one.
- Do make BUY and EQUIP separate server-checked actions: BUY unlocks, EQUIP selects one owned trail;
  a second tap is rejected without charging again.
- Don't add Robux, passes, paid packs or any coin price other than the five brief prices.
- Don't show any trail while walking, idle, in Slow Mode, or when no trail is equipped.
- Don't reuse the old always-on cyan sprint trail as a free default; it is replaced by the equipped
  trail look only while moving.

## 7. Build checklist

- [ ] `TrailsLogic` has five defs in tier order with exact colours, prices 2500 / 30000 / 100000 /
      220000 / 380000, and all texture ids exist in MovementVfx ASSETS or VfxCatalog.
- [ ] Tests cover prices, buy/equip rules, double-tap no double charge, save shape, old-save load,
      invalid save sanitize, Slow Mode visibility, movement-only visibility and source wiring.
- [ ] `TrailAction` remote is created in the place, guarded by NetGuard (20 remotes total).
- [ ] `SaveLogic` and `GameLogic` sanitize `trails`; GameServer sends `trails` in state, sets the
      `EquippedTrail` attribute, and saves after buy/equip.
- [ ] HUD has the TRAILS button and panel with five rows, live previews, OWNED/BUY and EQUIP.
- [ ] MovementVfx uses the equipped trail only for sprint/slide/dodge/wall run, and stops both
      trail and emitter in Slow Mode; MovementClient speed code is unchanged.
- [ ] Look images rendered and viewed at 390 x 844 and 844 x 390.
- [ ] `extract_scripts.luau`, then `./verify.sh` ends with `OVERALL: PASS`.
