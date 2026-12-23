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

## Script export

`lune run extract_scripts.luau` re-exports the 6 game scripts from `Place1.rbxl`
into `extracted/` (read-only on the place). Run it after any place script change
so the tests and Selene check the current code.

## What the tests check

The tests load the exported `GameConfig`, `CardData`, `PackRoller`, `GameLogic` and
`MovementMath` in a Lune sandbox and check:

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

Result with the movement system: **97 passed, 0 failed, 97 total**.
