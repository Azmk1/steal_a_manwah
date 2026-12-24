# Summons — 0.53.0 (Roblox v53) reference sheet

Owner brief (Azm, 2026-12-24): "Three summons, each reusing a character model that is already
uploaded and approved (pick three that look strong and different, one from a higher tier). No new
Roblox asset uploads for this stage... A SUMMON panel in the HUD, navy glass like UNITS and
TRAILS: the three summons, price in game coins, OWNED or CALL, and a cooldown timer on the card.
Only the owned ones can be called... Calling a summon spawns the character next to the player as
a server-owned NPC for about 20 seconds. It runs to the nearest guardian, taunts it, and holds its
attention, so the guardian chases the summon for that time instead of the player. Then it plays a
small vanish effect and disappears... one summon active per player, one guardian distracted per
summon, no double call on a fast double tap, cooldown about 60 seconds per summon, and the summon
disappears if the player leaves. The guardian goes back to its normal chase when the summon ends...
Prices in coins only (5,000 / 60,000 / 260,000 since 0.70.0, see Hard numbers), saved per player, old saves load with
nothing owned and no errors. Slow Mode still shows the summon rig but caps its effects."
This brief is the owner's approval for the screen and summon scope; no further approval stop is
needed for this task. All numbers below are the truth in `ReplicatedStorage.SummonsLogic` and the
panel builder in `devtools/summons/StarterGui.Hud.HudClient.luau`.

## 1. Header

- Name: Summons (SUMMON panel + server-owned guardian-distraction NPC).
- What it is: three buy-once, coin-only summon cards. Each reuses an existing, uploaded, approved
  standard R15 unit model from `ServerStorage.UnitManifest`; no new asset ids are uploaded.
- Purpose: make the steal safer without removing the risk. A called summon pulls one guardian's
  attention for about 20 seconds. The player still carries the pack or card, and a caught player
  still loses it. This is the "summons" piece of the owner's extra-stuff frame.
- Version: 0.53.0 (Roblox v53). No new Roblox asset uploads, no Robux items, no PvP.

## 2. Views

The panel is a normal HUD panel in the navy glass style: `GuiTheme.panelSize` = 366 x 694 on
390 x 844 (panel margin 12), and 524 x 648 on 844 x 390. Header strip 50 px with title `SUMMON`
and the round X close button. Content is one scrolling well.

States shown on the look images (390 x 844 and 844 x 390):
- **Closed HUD**: the utility row keeps `SLOW MODE` on the left and `TRAILS` beside it, and adds a
  new `SUMMON` glass button to the right of `TRAILS` (x = `D.Margin + 266`, 104 x 44 design px,
  right margin 6 px at 390 px wide).
- **Panel, mixed states**: intro row explains the rule
  ("One summon at a time. It pulls one guardian for 20s. Works while you steal. Slow Mode keeps the rig, caps its effects.").
  Three rows in tier order Rare -> Legendary, each 112 px high:
  - left: a 84 x 72 navy preview well with the summon's tier accent, a simple original guardian
    icon (shield, staff, blade) and the tier accent edge; no 3D preview is started for this panel;
  - middle: summon name in Michroma 12, tier tag in the tier colour, `PRICE $n` or `OWNED` line,
    one-line role note in muted text, and a status line (`READY`, `ACTIVE 17s`, `READY IN 42s`);
  - right column, 96 px wide: top button is `BUY $price` (primary, disabled look when coins are
    short) or an `OWNED` chip (disabled tab style); bottom button is `CALL` when owned and ready,
    or disabled with the timer text (`ACTIVE 17s`, `READY IN 42s`) during cooldown.
- **Pressed / disabled**: normal `newButton` styles (primary, tab, disabled slate).
- **Slow Mode on**: the panel still builds; the world summon rig still spawns and moves; taunt
  and vanish particle bursts are skipped.

World summon states (third-person view):
- **Called**: the summon model spawns about 4 studs beside the player, standard R15 height
  3.192 studs root height, runs at 22 studs/s toward the chosen guardian, stops at a hold
  distance of 8 studs and kites away when the guardian gets closer. It plays the `run` clip while
  moving and `idle` while holding.
- **Guardian distracted**: the chosen guardian enters the `distracted` state and chases the
  summon at its normal chase speed (or overdrive speed if it was already in overdrive).
- **End (20 s)**: a small origami-like glow burst (existing Glow texture id `74585671190847`,
  no new upload) plays at the summon, then the model is destroyed. The guardian resumes its
  normal chase of the player if the player is still carrying and inside the zone; otherwise it
  returns home. Slow Mode skips the burst.

## 3. Silhouette

At thumbnail size the HUD reads as one narrow glass panel with three stacked horizontal cards;
each card has a small tier-coloured icon well on the left, name/price/status text in the middle
and two stacked buttons on the right. The three summon models read differently at game distance:
a heavy shield-and-cap guard, a hooded staff caster, and a heavy helm-and-katana blade master.

## 4. Palette

| Role | Hex | Use |
| --- | --- | --- |
| Navy deep | `#051428` | panel and preview well fill (from `GuiTheme`) |
| Navy mid | `#0a1932` | panel header/glass top stop |
| Cyan | `#00d4ff` | panel edge, close button, default HUD accent |
| Tier Rare | `#4A8BE0` | Teenage Mercenary card accent, taunt glow |
| Tier Epic | `#9B5CF0` | GOSU card accent, taunt glow |
| Tier Legendary | `#F2B93B` | The Breaker card accent, taunt glow |
| White | `#f0f8ff` | titles, button labels |

No new palette colours outside the locked tier colours and existing `GuiTheme` values.

## 5. Hard numbers

Summon definitions (live 0.70.0 prices; ids are the NetGuard enum values):

| Id | Name | Card title (plain text) | Tier | Colour | Price (coins) | Reused card id | Reused model asset id | Role |
| --- | --- | --- | --- | --- | ---: | --- | --- | --- |
| `merc` | Teenage Mercenary | Teenage Mercenary | Rare | `#4A8BE0` | 5,000 | `p3-04` | `74105525328466` | heavy frame, peaked cap, big round shield |
| `gosu` | GOSU | GOSU | Epic | `#9B5CF0` | 60,000 | `p3-06` | `104494913050560` | medium frame, deep hood, tall orb staff |
| `breaker` | The Breaker | The Breaker | Legendary | `#F2B93B` | 260,000 | `p3-08` | `105724132360086` | heavy frame, crested helm, long katana |

- All three card ids and model asset ids already exist in `ServerStorage.UnitManifest` and
  `ReplicatedStorage.CardData`; the models are built through the existing `RigCache` template
  cache and `UnitCatalog` loader, with the existing R15 idle/walk/run clips.
- One higher tier is included: Rare, Epic and Legendary (The Breaker).
- Save shape: one field `summons = { owned = { <ids in tier order> } }`. Old saves without
  `summons` load as `{ owned = {} }`. Sanitize drops unknown ids and duplicates and keeps tier order.
- Runtime state (not saved): `activeId`, `activeUntil`, `cooldowns[id]` in server time
  (`workspace:GetServerTimeNow()`); cleared on leave.
- Durations: summon active 20 s; per-summon cooldown 60 s from the call; one active summon per
  player; one guardian distracted per summon; a busy guardian (already distracted) is skipped.
- Movement: summon run speed 22 studs/s (guardian base 14, overdrive 16.1); hold distance 8
  studs; spawn side offset +4 studs on X; run target is the nearest eligible guardian. Prefer a
  guardian that is awake and chasing this player; otherwise the nearest non-distracted guardian.
- Vanish burst: one 0.5 s ParticleEmitter using existing Glow `rbxassetid://74585671190847`;
  0 particles in Slow Mode. The rig itself still spawns, runs, holds and vanishes on time.
- Remote: `SummonAction` RemoteFunction, args `(action: "buy" | "call", summonId: "merc" |
  "gosu" | "breaker")`; NetGuard rate limit 5/s, burst 8. Server checks ownership, balance,
  cooldown, one active, double-tap reservation; saves after buy.
- HUD design pixels (390 px canvas): same panel/rows as TRAILS; panel 366 x 694; intro 48; row
  112; row gap 8; icon well 84 x 72 at x 14, y 14; text column x 108; button column 96 wide at
  right -8; buttons 40 high (touch target at least 44 screen px via `GuiLayout.touchTargetSize`);
  text 12 px minimum.
- World: standard R15 summon height 5.4572 studs, root height 3.192 studs above the feet; the
  guardian morphologies and speeds are unchanged except for the new `distracted` state.

## 6. Do and don't

- Do reuse only the three listed uploaded unit models; do not upload, fetch or build a new model
  for this stage.
- Do keep one active summon per player and one distracted guardian per summon; a second call
  while active or cooling down returns false and spawns nothing.
- Do return the guardian to the player's chase when the summon ends if the player is still
  carrying and inside the zone; otherwise send it home.
- Don't add Robux, passes, paid packs or any coin price other than 5,000 / 60,000 / 260,000.
- Don't let the summon catch the guardian, carry the pack/card or grant a free steal; the player
  still carries the risk.
- Don't hide the summon rig in Slow Mode; only cap/skip its extra particle effects.

## 7. Build checklist

- [ ] `SummonsLogic` has three defs in tier order with exact prices 5000 / 60000 / 260000, real
      card ids and model asset ids from `UnitManifest`, duration 20, cooldown 60.
- [ ] Tests cover prices, ownership, cooldown, one-at-a-time, double-call rejection, leave
      cleanup, guardian retarget/release, nearest-guardian selection, Slow Mode effects, save
      shape, old-save load, invalid save sanitize and source wiring.
- [ ] `SummonAction` remote is created in the place and guarded by NetGuard (21 remotes total).
- [ ] `SaveLogic` and `GameLogic` sanitize `summons`; GameServer sends summon state, saves after
      buy, spawns the model next to the player, distracts one guardian, runs/kites for 20 s, plays
      the vanish burst, restores the guardian, and removes the summon on leave.
- [ ] HUD has the SUMMON button and panel with three rows, OWNED/BUY, CALL and cooldown timer.
- [ ] Look images rendered and viewed at 390 x 844 and 844 x 390.
- [ ] `extract_scripts.luau`, then `./verify.sh` ends with `OVERALL: PASS`.
