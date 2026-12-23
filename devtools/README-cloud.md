# Cloud workflow (headless, no Roblox Studio)

Tools and one verify command for the Steal a Manhwa Pack place (`Place1.rbxl`) in the cloud project.

## Verify

From `devtools/`:

```sh
./verify.sh
```

It runs `verify.mjs`, which does three checks and prints PASS or FAIL:

1. `inspect_place.py` (read-only place report through Lune)
2. `lune run tests/run_tests.luau` (game logic numbers)
3. `selene extracted` (Luau lint on the exported scripts)

`verify.sh` adds `~/.rokit/bin` and a nearby `bin/` folder to PATH so `lune` and
`selene` are found. On Windows use `verify.cmd`.

## Publish

From `devtools/`:

```sh
node publish.mjs          # publish a live version (versionType=Published)
node publish.mjs --saved  # upload a saved version only
```

`publish.mjs` uploads `Place1.rbxl` to place `135232626548054` with the Open Cloud
Place Publishing API. It reads these project secrets from the environment:

| Secret | Use |
| --- | --- |
| `ROBLOX_API_KEY` | Open Cloud API key with `universe-places:write` on the universe. |
| `ROBLOX_UNIVERSE_ID` | Universe id of the experience. |
| `ROBLOX_PLACE_ID` | Optional. Defaults to `135232626548054`. |

The script prints `PUBLISHED: version N` on success and exits 1 on failure.
Keys are never written to files or printed.

## Movement system

`lune run apply_movement.luau` writes the movement scripts into `Place1.rbxl`
from `devtools/movement/` and patches `GameServer` once (idempotent):

- `ReplicatedStorage.MovementMath`: pure numbers and helpers (double-tap sprint
  window, slide, dodge distance/speed/cooldown/i-frames, coyote time, air jumps,
  wall run, FOV and touch-control rules).
- `StarterPlayer.StarterPlayerScripts.MovementClient`: sprint (Shift hold or
  double-tap W toggle), slide (Left Ctrl / C), dodge (Q), wall run, wall jump,
  double jump, coyote time, FOV widen, landing dip and dodge afterimages.
- `ServerScriptService.MovementGuard`: dodge remote with server-side cooldown and
  server-clock i-frame stamp (`DodgeIFrameStart`).
- `StarterGui.MovementGui`: touch-only ScreenGui with SPRINT, SLIDE and DODGE.
  No JUMP button. The client hides the GUI on PC.
- `GameServer` patch: publishes `BaseWalkSpeed` and uses
  `MovementMath.canGuardianCatch` so the 3.5 stud guardian catch cannot grab
  during dodge i-frames.

Run `lune run extract_scripts.luau` after `apply_movement.luau` so the tests and
Selene check the current scripts.

## Movement VFX layer

`lune run apply_movement_vfx.luau` writes the wind VFX layer into `Place1.rbxl`
from `devtools/movement/`: it replaces `StarterPlayer.StarterPlayerScripts.MovementVfx`
with a Folder holding:

- `MovementVfxMath` (ModuleScript): pure number functions (wind intensity vs speed,
  trail transparency, particle rate, dash afterimage count and fade, quality scaling).
- `MovementVfx` (LocalScript): reads the player's speed every frame. Sprint wind
  streaks around the camera and body, a cyan wind trail, dust puffs on sprint start,
  landing, wall kick and slide, slide sparks with a low dust plume, Q dodge afterimage
  silhouettes with a speed ring and short screen flash, wall-run streaks, and a small
  air ring on double jump. High on desktop, Medium on touch-only phones, Low on weak
  phones (or after slow frames). Low uses fewer, shorter particles and no screen flash.
- `AmbientWind` (LocalScript): light breeze with tiny leaves and paper scraps around
  the player; stronger while sprinting.

`MovementClient` now also sets five attributes on the `HumanoidRootPart` every frame so
`MovementVfx` reads the real movement state: `Sprinting`, `Sliding`, `WallRunning`,
`WallSide` (-1 left, 1 right) and `Dashing`. Without them the VFX falls back to motion
heuristics. The wall-run camera tilt stays in `MovementClient` only, so the camera is
not tilted twice.

The VFX textures are Roblox Image assets uploaded through the Open Cloud Assets API.
Their ids are in `devtools/vfx/asset_ids.json` and in the `ASSETS` table of the VFX
scripts. The textures are also white or cyan so scripts can tint them.

Run `lune run tests/movement_vfx_tests.luau` for the VFX math tests (27 tests).
Order when rebuilding the place: `apply_movement.luau`, `apply_movement_vfx.luau`,
`extract_scripts.luau`, then `./verify.sh`.

## Steal and hatch loop

`lune run apply_hatch.luau` writes the steal-and-hatch loop into `Place1.rbxl`
from `devtools/hatch/` and patches `GameLogic`, `GameServer` and `HudClient`
once (it stops with an error if the place is already patched, so run
`git checkout -- Place1.rbxl` before re-applying):

- `ReplicatedStorage.HatchMath`: pure numbers and helpers for the loop (hold-E
  pull key, 2.5 s pull fill and 0.5/s drain, 7 stud pull range, 30 s incubation,
  28.4 s rip start, 118 px crop, 512x720 card, 5 s warning, glow and crack ramps,
  rarity roll from pack odds, plot bounds, wander targets and unit steps).
- `ServerScriptService.HatchServer`: server authority. Buried cards in six zone
  lanes (`Workspace.MapAdditions.BuriedCards`, one per zone pack), hold-to-pull
  ring on the server (player anchored while pulling, one card at a time), card
  above the head for all players, place-in-own-plot check, 30 s hatch timer,
  unit spawn at 30 s, hatch cancel when the owner leaves, unit income added at
  hatch time, 15 s restock for a taken buried card.
- `StarterPlayer.StarterPlayerScripts.HatchClient`: hold E (PC) or hold the PULL
  touch button, progress ring and hints (`StarterGui.HatchGui`), pull pose (lean
  back, arms forward, tug), ground click or touch tap in your plot to place,
  and the hatch billboard from the shared server clock: kit sprites, spinning
  card, timer bar and countdown, a tick each second, harder shake and glow, crack
  overlay, top rip, burst flash and sounds, then the unit stands up.
- `ServerStorage.UnitManifest` and `ServerStorage.Unit_97788675523379`: the
  unitpipe test unit (model 97788675523379, idle/walk/run clips) used as the
  placeholder NPC. `HatchServer` spawns it with `Unit.spawn`, plays idle, walk
  and run clips, and wanders inside the owner's plot. If the model cannot load,
  a part-built fallback rig walks instead.
- `GameLogic`: `unitIncomeFor`, `unitBaseIncome`, `unitIncomePerSecond`,
  `unitCount`, `unitRankAfterHatch`, saved `units` list (cap 200). A unit earns
  card income x rank multiplier x rebirth multiplier: Common/Rare/Epic/Legendary/
  Mythic = 1/4/15/60/250 per second, ranks 1/1.15/1.3/1.5/1.75. A duplicate hatch
  of the same card raises its rank (cap 5).
- `GameServer`: `CarryingCardId` adds the same carry slow as a pack (20% unless
  Grip is upgraded), guardians wake and chase card carriers, catch drops the card
  ("Caught! Card lost"), plots now set a `PlotIndex` attribute, and held cards
  block pack opening until placed.
- `HudClient`: the UNITS panel shows hatched units, rank and unit income; the
  INV panel shows the card in hand and the unit count.

The hatch kit ids are the real ones from `hatch/asset_ids.json` (creator group
5809182). All 20 hatch kit assets were checked again before publish: images and
audio are Approved and Active.

Run `lune run extract_scripts.luau` after `apply_hatch.luau`.

## Plot treadmill and UNITS panel

`lune run treadmill/apply_treadmill_units.luau` adds the per-plot treadmill and the
real 3D UNITS panel to `Place1.rbxl` from `devtools/treadmill/` and patches
`GameConfig`, `GameLogic`, `GameServer` and `HudClient` once (it stops with an
error if the place is already patched, so run `git checkout -- Place1.rbxl`
before re-applying):

- World: the shared treadmill area `Workspace.MapAdditions.Yard.Pens` (8 base
  pens with treadmills) is removed. Every plot (`MapAdditions.PlotYard.Plot1..5`)
  gets one `Treadmill` model in front of the entrance: deck, belt, 8 moving slats,
  rails, neon side strips, console, 6 speed lines, plate anchor and a
  `TreadmillUpgradePrompt` ProximityPrompt (key F) on the deck.
- `ServerScriptService.TreadmillServer`: server authority for the treadmill.
  Standing on your own plot treadmill and holding E (or the TRAIN touch button)
  fills the train bar in 3 s and pays `speedPerSecond * 3` Speed per bar. Speed
  per second = 2 base + 1 per Treadmill upgrade level + 1 per treadmill level.
  Upgrading costs coins (`100 + 50 * (L + 1)^2`: 150, 300, 550, 900, 1350, 1900, ...)
  and adds Speed at once (`5L^2 + 5L + 15`: 25, 45, 75, 115, 165, 225, ...),
  max level 25. The level is saved per player (`data.treadmillLevel`) and is
  kept on rebirth. Plot treadmill attributes drive the client look.
- `StarterPlayer.StarterPlayerScripts.TreadmillClient`: moving belt slats, side
  strip glow (blue to cyan to white), speed lines from level 2, a number plate
  above the deck (`TREADMILL LV n`, next cost/gain, HOLD E hint) and the train
  progress bar while training. `StarterGui.TreadmillGui.TrainButton` is the
  phone TRAIN button (touch only, shown only while standing on your own deck).
- `HatchServer` + `GameLogic`: units have a stable `uid` and a `hidden` flag;
  `SetUnitHidden` and `SellUnit` RemoteFunctions. Selling a duplicate pays 25%
  of hatch value (income x 40 -> Common 10, Rare 40, Epic 150, Legendary 600,
  Mythic 2500) and removes only that unit; the last copy can never be sold.
  Hidden units keep earning. `HatchServer` also publishes the real unit model
  into `ReplicatedStorage.UnitPreviews` for the panel cards.
- `HudClient`: the UNITS panel is a 2-column (phone) or 4-column (PC) grid of
  cards sorted by income. Each card has a ViewportFrame with the real 3D unit
  model slowly turning, the manhwa title, rarity, `★/☆` rank stars, income per
  second, HIDE/SHOW and (for duplicates) SELL. The header shows total units,
  shown units and total income per second. The treadmill panel shows the level,
  training rate and a BUY button for the next treadmill level.

Order when rebuilding the place: `apply_movement.luau`, `apply_movement_vfx.luau`,
`apply_hatch.luau`, `treadmill/apply_treadmill_units.luau`, `extract_scripts.luau`,
then `./verify.sh`.

## Script export

`lune run extract_scripts.luau` re-exports the 17 game scripts from `Place1.rbxl`
into `extracted/` (read-only on the place). Run it after any place script change
so the tests and Selene check the current code.

## What the tests check

The tests load the exported `GameConfig`, `CardData`, `PackRoller`, `GameLogic`,
`MovementMath` and `HatchMath` in a Lune sandbox and check:

- Income per rarity, rank multipliers, zone Speed needs, gates, pack counts and odds
- Rebirth multiplier: `1 + 0.25 * rebirths`, needs 500 Speed; income per second with rebirths
- Upgrade costs (100 / 150 / 200 / 250, doubling each level)
- Studio Assistant helpers: tier prices and income (Intern 500/+5, Editor 5000/+30,
  Producer 50000/+200), upgrade price difference, helper income added after the
  rebirth multiplier, and saved rebirth and helper data
- Movement math: double-tap sprint window and toggle, slide speed/cooldown,
  dodge distance (7 studs), speed, 1.2 s cooldown, 0.3 s i-frames that block the
  3.5 stud guardian catch, coyote time, double jump, wall run, FOV targets,
  landing dip, PC/touch GUI visibility rule, keys and touch button list

- Hatch math: hold-E pull key, 2.5 s fill, 2 s drain, pull range, 30 s incubation,
  28.4 s rip, crop pixels, countdown text, 5 s warning, glow/crack ramps, rarity
  roll against pack odds (all packs, p6 never Common), card backs and tints, plot
  bounds, wander targets and unit steps
- Hatched units: income per rarity at rank 1, rank multipliers, rebirth
  multiplier, `incomePerSecond` with cards, units and helpers, rank after hatch
  (cap 5), saved units kept and clamped by `sanitizeData`, saved units still pay

- Plot treadmill: cost curve (150/300/550/900/1350/1900, rising, nil at max),
  Speed gain per level (25/45/75/115/165/225, rising, 650 Speed by level 6 above
  the 500 gate), training rate with base + upgrade + level, train bar gain,
  deck bounds, key check, look curve (belt speed, glow, strip colour, speed lines)
- UNITS panel: sell value per rarity (10/40/150/600/2500), duplicate-only selling
  and last copy protection, header totals that include hidden units, income with
  rank and rebirth multiplier, income sort order, saved treadmill level, unit
  uids and hidden flags in `sanitizeData`

Result with the movement system, steal-and-hatch loop, plot treadmill and UNITS
panel: **125 passed, 0 failed, 125 total**
(plus 27 movement VFX tests in `tests/movement_vfx_tests.luau`).
