# Cloud workflow (headless, no Roblox Studio)

Tools and one verify command for the Steal a Manhwa Pack place (`Place1.rbxl`) in the cloud project.

## Check gate and the `--fix` flag

From `devtools/`:

```sh
./verify.sh                 # full gate
./verify.sh --fix           # re-extract stale copies, then run the full gate
./verify.sh --only types    # run one named check (see the summary block for names)
```

`verify.sh` (Windows: `verify.cmd`) runs `verify.mjs`. A green run now proves the current
`Place1.rbxl` is the code that was checked. The gate runs eleven checks and prints one summary
block at the end: each check, PASS or FAIL, its time, and the command to reproduce a failure.
A check that cannot run (missing tool, missing summary, failed extraction) is a FAIL. Skipped
is not passed.

1. **Fresh export.** It reads the scripts out of `Place1.rbxl` into a temporary folder and
   compares their sha256 hashes with the tracked copies in `devtools/extracted/`. A changed,
   missing or extra copy fails the gate and prints the script path and both hashes. Tests,
   Selene, StyLua and the type check never quietly run on old code.
2. **Place inspection.** `inspect_place.py` prints the read-only place report.
3. **R15 rigs.** `tools/unitpipe/check_r15.mjs` checks the 55 units and 6 guardians.
   **R15 rig audit (0.75.0).** `rigv75/check_rigs_v75.mjs` checks every character rig
   module and saved rig in `Place1.rbxl` (55 units, 6 guardians, 3 helpers, player setup)
   for standard R15 (16 parts, 15 joints, no R6); `tests/rig_v75_negative_test.mjs` proves it fails on
   broken rigs. Table: `docs/RIGS_V75.md`.
4. **Spec match.** `tools/unitpipe/check_spec_match.mjs` checks built models against their specs
   (colours and `Acc_*` accessory lists).
5. **Lune tests.** All sixteen `tests/*_tests.luau` files run and their counts must add up.
6. **Gate negative test.** `tests/gate_negative_test.mjs` deliberately breaks invariants (for
   example, a script copy with a changed hash) and asserts that the gate catches them, so the
   gate cannot pass by doing nothing.
7. **Agent rules.** `tests/agent_rules_test.mjs` checks that `AGENTS.md` v2 has its task loop,
   self-check, ownership, version and never-do rules, that the six `.agents/skills/` folders
   have valid `SKILL.md` frontmatter and sections, and that `devtools/agent-eval/rubric.json`,
   the six briefs and `history.json` follow the eval format. It needs no Roblox toolchain.
8. **Selene.** `selene extracted` must show 0 errors and 0 parse errors. Warnings are reported,
   not enforced.
9. **Luau type check.** `rojo sourcemap` builds a temporary sourcemap for the extracted
   scripts, then `luau-lsp analyze` checks them against the pinned Roblox definitions in
   `devtools/globalTypes.d.luau` (from luau-lsp 1.71.0). Errors are enforced, warnings are not.
   Known type errors from the current place are recorded in `devtools/typecheck-baseline.jsonl`,
   so the gate stays green today and fails on any new error.
10. **StyLua format check.** `stylua --check extracted` lists every unformatted file. The files
   that already fail today are recorded in `devtools/stylua-baseline.txt`; the gate fails when
   a new unformatted file appears. This gate does not reformat the repo.
11. **Playbook source links.** `devtools/check_playbook_sources.mjs` reads `docs/ROBLOX_PLAYBOOK.md`
   and finds every rule heading (`**ID · Title**`). It fails if any rule has no `- Source:` line
   with at least one working link (an `http(s)` URL or a local file under `docs/`), or if no
   rules are found. Run it alone with `node check_playbook_sources.mjs`.

What `--fix` does, in plain words: it reads the scripts out of `Place1.rbxl` again into
`devtools/extracted/`, replaces stale or missing copies, removes extra files that are not in
the place, and then runs the gate. Use it when the freshness check prints `STALE`, `MISSING`
or `EXTRA`. It only reads `Place1.rbxl`; it never writes the place. You can also run
`lune run extract_scripts.luau` by hand.

The pinned tools come from `devtools/rokit.toml`: Rojo 7.8.1, Lune 0.11.2, Selene 0.33.0,
StyLua 2.7.0, Wally 0.3.2, remodel 0.11.0 and luau-lsp 1.71.0. Run `rokit install` in
`devtools/` if a tool is missing. `verify.sh` adds `~/.rokit/bin` and a nearby `bin/` folder
to PATH.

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
- `ServerStorage.UnitManifest` and the 55 `ServerStorage.Unit_<modelAssetId>`
  ModuleScripts from `blender/ServerStorage/`: the real character models.
  `realunits/apply_real_units.luau` inserts them (see "Real unit models" below).
  The first hatch-loop build used the unitpipe test unit (model 97788675523379)
  as a placeholder; it is no longer in the place. If a unit module or its model
  cannot load, a part-built fallback rig walks instead.
- `GameLogic`: `unitIncomeFor`, `unitBaseIncome`, `unitIncomePerSecond`,
  `unitCount`, `unitRankAfterHatch`, saved `units` list (cap 200). A unit earns
  card income x rank multiplier x rebirth multiplier: Common/Rare/Epic/Legendary/
  Mythic = 1/1.5/3/7/15 per second, ranks 1/1.2/1.45/1.75/2.1 (0.30.0 values). A duplicate hatch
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
  per second = 0.2 base + 0.02 per Treadmill upgrade level + 0.02 per treadmill level.
  Upgrading costs coins (`2200 + 1400 * (L + 1)^2`: 3,600, 7,800, 14,800, 24,600,
  37,200, 52,600, ...) and adds Speed at once (`L^2 + 10L + 20`: 31, 44, 59, 76,
  95, 116, ...), max level 25. The level is saved per player (`data.treadmillLevel`) and is
  kept on rebirth. Plot treadmill attributes drive the client look.
- `StarterPlayer.StarterPlayerScripts.TreadmillClient`: moving belt slats, side
  strip glow (blue to cyan to white), speed lines from level 2, a number plate
  above the deck (`TREADMILL LV n`, next cost/gain, HOLD E hint) and the train
  progress bar while training. `StarterGui.TreadmillGui.TrainButton` is the
  phone TRAIN button (touch only, shown only while standing on your own deck).
- `HatchServer` + `GameLogic`: units have a stable `uid` and a `hidden` flag;
  `SetUnitHidden` and `SellUnit` RemoteFunctions. Selling a duplicate pays 25%
  of hatch value (income x 40 -> Common 10, Rare 15, Epic 30, Legendary 70,
  Mythic 150) and removes only that unit; the last copy can never be sold.
  Hidden units keep earning. `HatchServer` publishes one anchored preview
  template per card into `ReplicatedStorage.UnitPreviews` the first time that
  card is needed; the panel cards use the template for their own card.
- `HudClient`: the UNITS panel is a 2-column (phone) or 4-column (PC) grid of
  cards sorted by income. Each card has a ViewportFrame with the real 3D unit
  model slowly turning, the manhwa title, rarity, `★/☆` rank stars, income per
  second, HIDE/SHOW and (for duplicates) SELL. The header shows total units,
  shown units and total income per second. The treadmill panel shows the level,
  training rate and a BUY button for the next treadmill level.

Order when rebuilding the place: `apply_movement.luau`, `apply_movement_vfx.luau`,
`apply_hatch.luau`, `treadmill/apply_treadmill_units.luau`,
`maprevamp/apply_maprevamp.luau`, `realunits/apply_real_units.luau`,
`extract_scripts.luau`, then `./verify.sh`.

## World map revamp (0.21.0, Roblox v21)

`lune run maprevamp/apply_maprevamp.luau` (from `devtools/`, idempotent, no
scripts changed) restyles the whole world of `Place1.rbxl`:

- Lighting: bright 13:30 sky, warm sun, bloom on the cyan neon, light distance
  fog (340..1600), soft shadows and a `ColorGrade` ColorCorrectionEffect.
- Base yard: green toy floor, 18 stud navy walls with white caps and cyan base
  strips, front wall wings closing the opening beside lane 1, clean stone paths
  (spawn plaza, avenue to the plot lane, plot lane, helper/rebirth plaza, market
  lane, grades pad, craft pad, west summon arch path), restyled spawn pad, safe
  zone strip with a `SAFE ZONE` floor text, six title banners on the front wall.
- Plots `Plot1..5`: pad, hatch ring marker, doormat, 15-post fence with an
  entrance gap at the treadmill, floor tile lines, restyled board (same
  `BoardTitle`/`BoardOwner`/`BoardLuck` labels on both faces) and treadmill.
- Props: torii moved onto the avenue center, sell stall moved onto its paved pad
  at (8, 492), restyled craft machine, grades pad, summon arch moved to
  (-300, 566), upgrade board moved to the plot lane edge (-262, 656) facing the
  lane, helper stand with a two-faced three-tier board and canopy, rebirth
  altar with a sign billboard, crates and rubble piles.
- Zones 1..6 (`Zones.ZoneDeco_pN`): own ground colour and canyon panels, road
  with guide lines, pedestal dais, guardian nest ring, rubble ring around the
  buried card, sign pylons, restyled gate and zone sign, wall-run wall layouts
  (straight, U courtyard, angled V, staggered comic panels, octagon pavilion,
  colonnade) and one landmark each (system portal, stepped tower, open book,
  comic wall, mirror fountain, finale spire).

All server anchors keep their original position (`PackPedestals`, `ZoneLabel`
parts, `Gates`, `PlotYard` pad/treadmill/board/prompts, `BuriedCards`,
`SpawnLocation`, `RebirthAltar.CrystalOrb`, `HelperStand` board and counter).

## Real unit models (0.22.0, Roblox v22)

`lune run realunits/apply_real_units.luau` (from `devtools/`, idempotent) puts
the 55 real character models into `Place1.rbxl`:

- `ServerStorage.UnitManifest` and 55 `ServerStorage.Unit_<modelAssetId>`
  ModuleScripts, copied from `blender/ServerStorage/` with their exact names.
  The old placeholder `Unit_97788675523379` is removed.
- `ReplicatedStorage.UnitCatalog`: pure helpers for the card id -> model id
  mapping, module name (`Unit_<modelAssetId>`), module load check and clip name
  selection (`idle`, `walk`, `run`). No Roblox APIs, so the Lune tests load it.
- `ServerScriptService.HatchServer`: requires `ServerStorage.UnitManifest`,
  caches each `ServerStorage["Unit_" .. M[cardId].modelAssetId]` module on first
  use, spawns rigs with `Unit.spawn(unitsFolder, cframe)` and plays clips with
  `Unit.play(tracks, "idle" | "walk" | "run")`. Walking, idle emotes, plot
  bounds, income, saved units, hide/show and sell duplicate are unchanged, and
  the cap of 12 unit models per plot stays. No unit model loads at server
  startup.
- If a module is missing or fails to load, or the model fails to spawn,
  `HatchServer` logs a warning once per card and spawns the old part-built
  stand-in rig instead, so a hatch never breaks.
- `HatchServer` publishes one anchored `UnitPreview_<cardId>` template (attribute
  `CardId`) into `ReplicatedStorage.UnitPreviews` per owned card, cloned from
  the spawned rig or built on demand for hidden units. `HudClient` picks the
  template whose `CardId` matches each UNITS panel card, so every card shows
  its own model. The preview folder is runtime-only and not saved in the place.

Publishing added 56 ModuleScripts in `ServerStorage` (+1 `UnitCatalog`): the
place report went from 707 to 762 scripts and from 70,610 to 70,665 objects
with the same 18,562 base parts and 0 NaN parts. No model assets are loaded at
startup, so startup memory does not grow with the 55 models.

## Music and sound effects (0.23.0, Roblox v23)

`lune run audio/apply_audio.luau` (from `devtools/`, idempotent) wires the music
and sound pack from `audio/asset_ids.json` into `Place1.rbxl`:

- `ReplicatedStorage.AudioLogic` (ModuleScript, pure): the single sound id table
  for all 16 assets (`base_loop`, `zone_loop`, `pack_open_loop`, 13 one-shots),
  SoundService group names and default volumes (Music 0.35, UI 0.6, World 0.7),
  crossfade 1.5 s, the music state from player position (`safe` in the base yard,
  `plot` on a plot pad or its treadmill, `zone` past `SafeZoneZ` in the zone
  lanes; safe and plot play `base_loop`, zone plays `zone_loop`), footstep
  interval by ground speed, the same-moment cooldown guard, and the mute/volume
  sanitize helpers. `GameConfig.AudioPlotZones` holds the plot pad bounds.
- `ReplicatedStorage.AudioController` (ModuleScript, client only): owns all
  playback. It creates or reuses the `SoundService` groups `Music`, `UI` and
  `World`, keeps one Sound per music track and crossfades in about 1.5 s (never
  stacks music), plays `pack_open_loop` for 4.5 s on a pack open and fades back
  to the state track, plays UI one-shots on the UI group and world sounds on the
  World group (2D for the local player, 3D at the source for things near the
  player within 140 studs), starts and stops `treadmill_loop` from the server's
  `TreadmillTraining` player attribute, applies the saved mute and master volume,
  and stops sounds on death, respawn and leaving. Every call is wrapped in
  `pcall`; an asset that fails to load or play logs one warning and is skipped,
  so audio never breaks gameplay.
- Server cues (`Remotes.AudioCue`, RemoteEvent): `guardian_alarm` when a guardian
  wakes (sent to all clients at the guardian position; the client plays it when
  it is within 140 studs), `card_lost` to the caught player after respawn,
  `gate_locked` to the blocked player at the gate (the client plays `ui_error`
  plus `gate_locked`), `coin` on every income tick that pays coins, and
  `ui_buy`/`ui_error` for the treadmill prompt upgrade. TreadmillServer only
  sends cues for the ProximityPrompt path; HUD button purchases play from the
  HUD flow result.
- HUD (`HudClient`): the gear button opens the SETTINGS panel with a mute toggle
  and a 10% master volume stepper; changes apply at once and are saved per player
  through `Remotes.SetAudioSettings` in `data.audioMuted` and `data.audioVolume`
  (cleaned in `GameLogic.sanitizeData`). Every panel and the pack result popup
  play `ui_open`/`ui_close`; every HUD and touch button plays `ui_click`; every
  purchase (upgrade, helper, rebirth, treadmill) plays `ui_buy` on success and
  `ui_error` on failure, including maxed/owned/not-ready toasts; a duplicate
  unit sell plays `coin`; a failed unit action plays `ui_error`.
- Movement (`MovementClient`): `whoosh` on sprint start, `footstep` on the
  speed-based interval while walking or running (no steps while sliding,
  dodging, wall running or airborne), `land` on landing from a fall.
- The hatch kit sounds in `HatchClient` are unchanged; HatchClient only adds the
  PULL touch button click, and TreadmillClient adds the TRAIN touch button click.
- Tests: `lune run tests/audio_tests.luau` (13 tests) checks the sound id table
  against `audio/asset_ids.json`, the volume defaults, the music state and track
  choice for safe/plot/zone positions, the mute/volume clamp and save round trip
  through `GameLogic.sanitizeData`, the cooldown guard, footstep timing, and that
  the exported place scripts carry the audio wiring and keep the hatch sounds.

The publish added `AudioLogic`, `AudioController`, `AudioCue`, `SetAudioSettings`
and the three SoundGroups: the place report went from 762 to 764 scripts and from
70,665 to 70,672 objects with the same 18,562 base parts and 0 NaN parts.

Order when rebuilding the place: `apply_movement.luau`, `apply_movement_vfx.luau`,
`apply_hatch.luau`, `treadmill/apply_treadmill_units.luau`,
`maprevamp/apply_maprevamp.luau`, `realunits/apply_real_units.luau`,
`audio/apply_audio.luau`, `gui/apply_gui.luau`, `guardians/apply_guardians.luau`,
`savedata/apply_savedata.luau`, `extract_scripts.luau`, then `./verify.sh`.

## GUI polish (0.24.0, Roblox v24)

`lune run gui/apply_gui.luau` (from `devtools/`, idempotent) restyles the whole
on-screen interface for phone portrait (390x844 first) with the owner's style:
dark navy glass panels (#051428 to #0a1932), cyan #00d4ff hairlines, blue #1e90ff
primary buttons, purple for rare/sell highlights and red for warnings. Reference
images (layout and feel only, not in-game art) live in `promo/gui/` and
`gui-refs/v2/` in the chat workspace.

- `ReplicatedStorage.GuiTheme` (ModuleScript, pure): palette table with `color`,
  `rarityColor` and `zoneColor` lookups, rarity order and zone accents, font
  specs, text sizes, layout numbers (`Design`: top bar, action grid, utility and
  status rows, toast, panel sizes), `Units` / `Results` grid numbers, text fit
  rules (`estimateLines`, `textFits`, `fitTextSize`, `scaledBounds`), viewport
  scale helpers (`fitScale`, `virtualSize`, `panelSize`, `unitsColumns`,
  `unitCellWidth`, `resultColumns`, `resultCellWidth`) and number formatting
  (`formatNumber`, `commaNumber`, `formatMoney`, `formatSpeed`, `formatRate`,
  `formatMult`, `formatTime`, `formatPercent`, `formatStars`).
- Fonts: body text is Rajdhani (Creator Store font family `12187375422`, used
  through `Font.new` with `Enum.FontWeight`). Roblox has no Orbitron font family
  asset (it is not a built-in or Roblox-published font), so headings use the
  built-in Michroma (`rbxasset://fonts/families/Michroma.json`), the closest
  wide geometric face. The family strings live in `GuiTheme.Fonts` only.
- `StarterGui.Hud.HudClient` (LocalScript, rewritten on the same remotes and
  flows): one root frame designed on a 390 px canvas and fitted to the viewport
  width with one `UIScale` (`GuiTheme.virtualSize`); a slim top bar with the
  Speed chip (+ opens Speed) and currency chip (coins, income rate with the
  rebirth multiplier, helper income line) plus the settings gear; a 3 x 2 grid
  of big glass action buttons (PACK, UNITS, INV, SHOP, INDEX, REBIRTH) with
  icons, badges, pressed scale and pop animations; a utility row (Slow Mode
  toggle, Friend Boost chip, x2 button); a status row (restock and daily timers
  with 1 Hz countdown text, Bat and Trap tool cards); a toast pill area under
  the rows. All buttons have gradient, hairline, rounded corners and a dimmed
  disabled state (`applyButtonStyle`); labels are `TextScaled` with
  `UITextSizeConstraint` bounds from `GuiTheme.scaledBounds`.
- Panels open centred in a dimmed overlay with a soft drop shadow, cyan glow
  pop and the same panel kinds and flows: PACK INFO, SHOP & SELL (free pack
  list with odds and shape plus SELL DUPLICATES using the real `SellUnit`), 
  INDEX, UNITS (2 columns on phone, 4 on wide canvases, each card keeps its
  `ViewportFrame` with the real 3D unit model from `ReplicatedStorage.UnitPreviews`,
  title, rarity, `★/☆`, income, HIDE/SHOW, SELL for duplicates), INVENTORY,
  REBIRTH (Speed progress bar, resets/keeps cards, confirm button),
  STUDIO ASSISTANTS (three helper tiers with BUY/UPGRADE/OWNED/LOWER TIER),
  SPEED and UPGRADE BOARD (tabs on both, summary tiles, four upgrade rows with
  BUY/MAX, treadmill level bar, UPGRADE TREADMILL button, OPEN UPGRADE BOARD)
  and SETTINGS (SOUND: ON/OFF, 10% volume stepper, volume bar, note). Pack
  results open in a matching popup (1 column on phone, 2 on wide canvases).
  The prompts `UpgradeBoardPrompt`, `RebirthAltarPrompt` and `HelperStandPrompt`
  still open their panels.
- Small pop animations: income and Speed readouts pop when they go up, bought
  buttons pop when their panel rebuilds, unit actions pop their card, and the
  toast pill pops in. No per-frame work while a panel is closed: the one
  `Heartbeat` connection only spins UNITS preview models, guards on panel
  visibility and is disconnected in `clearContent` when a panel closes.
- Touch GUIs: `HatchGui` (PULL button 88x88 at bottom right offset -14/-176,
  progress ring at bottom -360, hints with scaled text) and `TreadmillGui`
  (TRAIN button 88x88 at -110/-176) are rebuilt with the same child names, and
  `MovementGui` SPRINT/SLIDE/DODGE buttons are restyled in place as 68x68 round
  glass buttons at bottom -272 (offsets -14, -88, -162), so nothing sits off
  screen or under the thumb. `MovementClient.paintButton` uses the navy glass
  idle colour and updates the gradient; `HatchClient` countdown and the
  `TreadmillClient` billboard title, info and bar labels use the heading/body
  fonts.
- Tests: `lune run tests/gui_tests.luau` (28 tests) checks money, Speed and
  compact number formatting and edge cases, palette/rarity/zone lookups and
  fallbacks, font specs, the 390x844 layout numbers, scale/virtual size and
  panel size bounds, UNITS and result grid columns and cell widths, text fit
  rules (`textFits`, `fitTextSize`, `scaledBounds`) and that every HUD button
  caption fits at phone size, plus source checks on the applied scripts.

The publish replaces `HudClient` and adds `GuiTheme`: the place report went
from 764 to 765 scripts and from 70,672 to 70,708 objects with the same 18,562
base parts and 0 NaN parts.

## Real guardians and buried card packs (0.25.0, Roblox v25)

The six zone guardians and the six buried card packs are real 3D models built
with the unit kit (`blender/GUARDIANS.md`). `lune run guardians/apply_guardians.luau`
(from `devtools/`, idempotent) puts them into `Place1.rbxl`:

- `ServerStorage.GuardianManifest` plus 6 `ServerStorage.Guardian_<modelAssetId>`
  ModuleScripts (rig + `idle` / `walk` / `run` clips) and 6
  `ServerStorage.Pack_<modelAssetId>` static modules, copied from
  `blender/guardians/ServerStorage/` with their exact names. `Unit_*` modules are
  left alone.
- `ReplicatedStorage.GuardianCatalog`: pure helpers for zone / pack id ->
  entry, guardian and pack asset ids, module names (`Guardian_<id>`,
  `Pack_<id>`), module load checks, state -> clip (`sleeping`/`waking` ->
  `idle`, `chasing`/`overdrive` -> `run`, `returning` -> `walk`) and root lift
  (`rootHeight`). No Roblox APIs, so the Lune tests load it.
- `ServerScriptService.GameServer`: `setupGuardians` loads the zone's guardian
  module through `GuardianCatalog`, spawns the rig at the old home position
  lifted by `rootHeight` (HumanoidRootPart centre) so the feet stay on the nest
  pad, anchors only the root, zeroes Humanoid movement and plays `idle` when
  sleeping or waking, `run` when chasing or in overdrive and `walk` when
  returning. Home positions are still computed from the unchanged
  `PackPedestals`, so no world position moves. If the manifest, module, spawn or
  rig preparation fails, the old part-built `makeGuardianModel` stand-in is
  used (with its bob) and a warning is logged.
- `ServerScriptService.HatchServer`: each `BuriedCard_pN` anchor Part keeps its
  exact CFrame, attributes and children. `HatchServer` spawns
  `Pack_<id>.spawn(buriedFolder, baseCF)` as a sibling Model, hides the anchor
  Part and its part-built children (`Glow`, `CardFace` SurfaceGuis, `BuriedGlow`
  light) while the real model shows, restores each part's `BaseTransparency` on
  restock, and keeps the model glued to the anchor during pull wobble and
  resets (`PivotTo`). `HatchClient.findNearBuried` only reads `BasePart` anchor
  Parts, so the sibling Model is ignored. If the pack module or model fails, the
  part-built card is used and a warning is logged once per pack.

The place report went from 765 to 779 scripts and from 70,708 to 70,722
objects with the same 18,562 base parts and 0 NaN parts. No model asset is
loaded at startup; guardian modules load once in `setupGuardians`, pack modules
load lazily on the first buried card spawn.

## Safe player saves (0.26.0, Roblox v26)

`lune run savedata/apply_savedata.luau` (from `devtools/`, idempotent) makes
player data safe. The full audit of every read and write is in
`devtools/SAVE_DATA_AUDIT.md`.

- `ReplicatedStorage.SaveLogic` (ModuleScript, pure): the existing DataStore name
  `ManhwaPackPlayers_v1` and key `u_<UserId>` are unchanged. `SaveLogic.sanitize`
  fills missing fields from defaults, drops unknown fields and ids, clamps numbers
  (coins and Speed >= 0, treadmill level 0..25, unit count per plot <= 200,
  rank 1..5, plot offsets -16..16, audio volume 0..1) and never errors on a
  corrupt save. `SaveLogic.retryDelay` gives 3 attempts with 1 s and 2 s backoff,
  `SaveLogic.shouldSkipSave` skips non-critical saves under budget 30, and
  `SaveLogic.isMyLock` / `isLockedByOther` / `lockRefreshDue` handle the session
  lock `{ job, at }` saved in the record (stale after 180 s).
- `ServerScriptService.GameServer`: load claims the session lock and sanitizes
  with `UpdateAsync`. If the load fails after 3 tries, the player gets a fresh
  default profile and a `[SaveData] Load failed ...` log, and that session never
  saves, so the old save is not overwritten. Saves use `UpdateAsync` with a lock
  check, 3 tries and 1 s / 2 s backoff. Save points: leaving (critical),
  shutdown (critical, waits for writes and releases every lock), 60 s timer
  (non-critical, skipped with `[SaveData] Skipped ...` when the write budget is
  low), pack open, upgrade, secured pack, rebirth, helper, treadmill upgrade,
  unit hatch and duplicate sell (critical), audio settings, plot assign and unit
  hide/show (non-critical). The lock is refreshed on every save; a save that is
  at least half the lock timeout old runs as critical so the lock stays fresh.
  Leaving clears `playerData[player]`, `saveSessions[player]`,
  `lastGateNotice[player]`, the helper, HatchServer tables and TreadmillServer
  sessions, so memory does not grow.
- `ServerScriptService.HatchServer` and `ServerScriptService.TreadmillServer`:
  pass `{ critical, reason }` on each `ctx.saveData` call.
- Tests: `lune run tests/savedata_tests.luau` (16 tests) checks schema fill,
  old-save load, unknown field removal, clamping, unit uids, corrupt input, the
  200 unit plot cap, the retry schedule, the budget guard, the session lock
  helpers and the save wiring in the exported place scripts.

The publish adds `SaveLogic`: the place report went from 779 to 780 scripts and
from 70,722 to 70,723 objects with the same 18,562 base parts and 0 NaN parts.

## Standard R15 rigs (0.27.0, Roblox v27)

Azm asked for the NPCs and characters to use standard Roblox R15 rigs instead of the custom rigs. All 55
hatching units and 6 guardians were rebuilt as standard R15 rigs in Blender (16 R15 body parts, 15 standard
`Motor6D` joints with canonical C0/C1, `Humanoid.RigType = R15`, `Animator`, `Acc_*` accessories for the look)
and uploaded as new `Model` assets to group 5809182 (no custom clips). Full ids: `blender/r15_asset_ids.json`,
`blender/UNITS.md`, `blender/GUARDIANS.md`.

- **Animations**: official Roblox R15 animation ids through the `Animator` - idle `507766666`, walk `507777826`,
  run `507767714`. `ReplicatedStorage.R15Catalog` holds the part list, joint map, official ids, heights and
  `animationSpeed(clip, speed, scale)` so walk/run playback matches the ground speed (units 5 / 8 studs/s,
  guardians 14 / 16.1 studs/s at scale 1.4).
- **Manifests**: `ServerStorage.UnitManifest` keeps all 55 cards with `rigType = "R15"`, the official clips and
  `fallback = { modelAssetId, animations }` pointing at the old custom-rig module (all 55 old `Unit_<oldId>`
  modules stay in `ServerStorage`). `ServerStorage.GuardianManifest` has the 6 R15 guardians (+ `scale`,
  `heightStuds`), `guardian.fallback` with the old custom guardian, and the unchanged `pack` entries (12 old +
  new `Guardian_<id>` modules and 6 `Pack_<id>` modules stay in `ServerStorage`).
- **HatchServer**: R15 units spawn at pad top + 3.1924 (`HatchMath.UnitRootHeight`), walk with
  `Humanoid:MoveTo` + `AutoRotate` inside the plot bounds, play idle/walk/run with speed sync, and keep the
  12-model cap, hide/show, sell, income and the 3D UNITS panel cards (`publishPreview` strips joints, welds,
  Humanoid and Animator). Fallback: R15 module -> old custom-rig `Unit_<oldId>` (`UnitLegacyRootHeight` = 3,
  anchored root + joint swing) -> part-built stand-in. The carried backing card billboard now hangs on the
  player's `RightHand` (`StudsOffset` (0, 1.7, 0), fallback R6 `Right Arm` / chest).
- **GameServer**: R15 guardians keep the server-driven `PivotTo` chase/return with anchored root, lift =
  `GuardianCatalog.rootLift(mod)` (4.4694), clip by state (`idle` sleeping/waking, `run` chasing/overdrive,
  `walk` returning) with speed sync; fallback: R15 module -> old custom guardian -> part-built stand-in.
- **HudClient**: preview clones also strip `JointInstance`, `WeldConstraint`, `Animator` and `Animation`;
  framing and spin use the bounding box as before.
- **Checks**: `tools/unitpipe/check_r15.mjs` (run by `verify.mjs`) confirms all 61 models: 16 R15 part names,
  15 joints with canonical C0/C1, standard sizes, height 5.4572 / 7.6401 studs, feet y = 0, GLB nodes,
  official clip ids and the legacy fallback module. `tests/r15_tests.luau` (13 tests) covers `R15Catalog`,
  manifest completeness for 55 + 6, the modules and the fallback path. Apply with
  `lune run r15/apply_r15.luau` (sources in `r15/sources/` are the version-26 place scripts plus the R15
  changes). Verify: 236 Lune tests pass, Selene 0 errors, 0 NaN parts.

## Prop kit models (0.28.0, Roblox v28)

The plot props now use the uploaded prop kit models from `propkit/` (ids in `asset_ids.json` and
`propkit/ServerStorage/PropManifest.lua`) instead of the plain-part builds:

- **ServerStorage**: `PropManifest` + 5 `Pack_<id>` prop modules (treadmill `85881484877404`,
  rebirth altar `113303151954593`, upgrade board `81008801146116`, lamp post `125774386499533`,
  manhwa stall `136120127217502`) + 3 `Unit_<id>` helper modules (Intern `131820464673726`,
  Editor `72667551717722`, Producer `126150266012387`, idle + walk clips in the manifest).
- **`ReplicatedStorage.PropCatalog`** (pure, no Roblox APIs): manifest checks, treadmill tier
  choice, board text formatting, helper sign text, module loading and fallback helpers.
- **`ServerScriptService.PropServer`** (started by `GameServer` before `TreadmillServer`): replaces
  each plot's `Treadmill` with the real model (origin at the old `TreadmillDeck` bottom centre, same
  facing), the `RebirthAltar` (origin at `DaisStep1` bottom centre, prompt moved to `CoreGem`, the
  ALTAR billboard kept above the ring), `Yard.Props.UpgradeBoardModel` (same centre, screen turned
  to +X toward the lane, prompt moved to `BoardScreen`), `MapAdditions.HelperStand` (manhwa stall
  1.4 studs deeper than the old counter, one `HelperStandPrompt` on `CounterTop`, STUDIO ASSISTANTS
  billboard) and `MapAdditions.LaneProps` (6 lamp posts on the grass by the plot lane, 2 manhwa
  stalls beside the market lane and avenue; 8 lane props total). Three display helpers play `idle`
  in front of the stall. If a model fails (manifest, module, asset, part, clip) the old plain-part
  model or the LaneProps anchor stays and one warning per key is logged (`PropFallback` attribute).
- **Helpers**: `GameServer.buildHelperModel` spawns the real Intern / Editor / Producer rig at
  `(pad.X + 13, pad top, pad.Z - 12)` with anchored root, non-colliding parts and the `idle` clip,
  facing the owner (no bob); the floating robot stays as fallback. Price, income, cap and upgrade
  logic are unchanged.
- **Treadmill**: `TreadmillServer.applyTreadmillTiers` hides every `Tier*` part at level 0 and shows
  cumulative tiers from `PropManifest` (`Tier1_` at 1+, `Tier2_` at 4+, `Tier3_` at 8+) by restoring
  each part's `BaseTransparency`; deck standing accepts `TreadmillDeck`, `Belt` or `DeckFrame`.
  `TreadmillClient` re-registers when the `Treadmill` model is swapped, scrolls `BeltSlat1..6` on the
  real belt, follows the level glow on `ConsoleDisplay`, and the plain-part treadmill keeps its old
  slats, side strips, speed lines and deck. Prompt, train action, cost table and saved level stay.
- **Board**: `StarterPlayerScripts.PropClient` builds a `SurfaceGui` (640 x 568 px, FixedSize) on
  `BoardScreen` with the player's four upgrade rows (level + next cost or MAX), treadmill level and
  rebirth bonus from `PropCatalog.boardText`, refreshed on `StateChanged` and `GetState`, and
  rebinds if the board model arrives later.
- **Checks**: `lune run propinsert/apply_propinsert.luau` (run last) inserts the modules and scripts,
  builds `MapAdditions.LaneProps` and prints `WORLD CHECK` (2380 pre-existing workspace BaseParts:
  0 moved, 0 resized, 0 removed; spawn, 5 pads, treadmill parts, 6 gates, 6 pedestals, 12 buried
  card parts, 85 hatch ring parts and 138 guardian nest parts unchanged). `tests/propinsert_tests.luau`
  (31 tests) covers manifest completeness against `asset_ids.json`, tier choice at levels 0/1/4/8/25,
  board text and costs, helper sign text, the fallback path and place wiring. `tests/r15_tests.luau`
  skips the prop kit modules in its `Unit_` / `Pack_` counts via `ServerStorage.PropManifest`.

## Balance tuning pass (0.30.0, Roblox v30)

`lune run tuning/apply_tuning.luau` (from `devtools/`, idempotent, run last after the feature apply scripts) writes
the balance proposal from `balance/BalanceConfig.lua` into `GameConfig` and `CardData`, adds per-upgrade caps
(Treadmill/Shelf 25, Luck 8 for the 40% cap, Grip 4 for the 20% carry slow), makes SLOW MODE a real toggle
(`SlowMode` player attribute scaled by `MovementMath.slowModeSpeed` on top of the server's `BaseWalkSpeed`),
fixes the zone banners, signs and gate models to the six manhwa titles (`GameConfig.ZoneTitles`, matching
`GuardianManifest`), hides the dead HUD controls and fake timers behind `HUD_FEATURES` flags, and adds the shared
`ReplicatedStorage.NetGuard` validation + per-player rate limit guard on all 14 client-callable remotes (15 after the phone performance pass added `UnitPreview`).
`CardData` incomes are now 1 / 1.5 / 3 / 7 / 15, rank multipliers 1 / 1.2 / 1.45 / 1.75 / 2.1, rebirth needs
1000 Speed, Editor costs 13,000 and pays 48/s (also in `propkit/ServerStorage/PropManifest.lua` and
`asset_ids.json`). Re-run `balance/economy_model.py --no-xlsx` after changes: first hatch 1:22, gates at
7:12 / 11:42 / 14:34 / 18:53 / 21:28, 12 units 15:46, first rebirth 34:00. `tests/tuning_tests.luau` (13 tests)
locks this in alongside updated `run_tests`, `balance_tests` and `propinsert_tests`.

## Detail-fix pass (0.29.0, Roblox v29)

`refsheets/MISMATCHES.md` listed 38 spec-vs-model disagreements across 32 characters. This pass fixed all of
them in the Blender builders/specs, rebuilt only those 32 models (29 units + 3 guardians), re-uploaded them to
group 5809182 with the existing R15 uploader, and recorded the new ids in `blender/r15_asset_ids.json` and
`blender/guardians/asset_ids.json` with the previous R15 ids under `legacy` (old modules stay in
`ServerStorage/`, so the place can fall back). `Place1.rbxl`, `devtools/extracted/`, `audio/` and `promo/` were not edited by this pass; at that time the live place was still 0.28.0 (Roblox v28, prop kit).

- **Spec right, model changed**: hair highlight now drawn on messy/spiky/short hair (17 cards); lip tint drawn
  for `calm` / `tough` faces when `face.lip` is set (8 cards); round glasses for `p1-01` and `p3-03` (new
  `extras.glasses.shape`); `g2` crimson band left upper arm only; `g3` glowing forearm plate on both arms;
  `g5` chest core, shield emblem and buckle gem use the amber `glow2`.
- **Model right, spec changed**: `glow.buckle = false` on the 6 skirt cards (a skirt replaces the belt, so
  there is no buckle: `p1-04`, `p1-06`, `p1-07`, `p2-06`, `p2-07`, `p4-09`); unused `colors.glow2` removed from
  the `g2` and `g3` specs (not in their designs).
- **New check**: `blender/tools/collect_model_facts.py` (Blender) measures each built `.blend` into
  `blender/model_build_facts.json` (material keys with faces, real sRGB hexes, `Acc_*` parts, parts,
  triangles). `tools/unitpipe/check_spec_match.mjs` (run by `verify.sh`) checks every card's spec colours
  (hair, highlight, skin, outfit, extras, glow; guardian body/trim/accent/glow/glow2), `Acc_*` list against
  `r15_asset_ids.json` and the new module, and the accessory hosts the spec implies.
- **Refsheets**: `refsheets/refsheet_views.py` / `refsheet_specs.py` / `refsheet_template.py` now handle the
  16 R15 body parts + `Acc_*` accessory meshes, report R15 body height/feet, and check specs against the R15
  model. The 32 changed sheets were regenerated; `refsheets/MISMATCHES.md` shows no remaining disagreements.
- **Tests**: `r15_tests.luau` and `guardian_tests.luau` accept the live place holding either the new id or the
  `legacy` / `legacy.r15` id, and check the new and legacy modules exist in `blender/ServerStorage/`.

## Script export

`lune run extract_scripts.luau` re-exports the 171 scripts from `Place1.rbxl`
into `extracted/` (read-only on the place). Run it after any place script change
so the tests and Selene check the current code.

## What the tests check

The tests load the exported `GameConfig`, `CardData`, `PackRoller`, `GameLogic`,
`MovementMath` and `HatchMath` in a Lune sandbox and check:

- Income per rarity, rank multipliers, zone Speed needs, gates, pack counts and odds
- Rebirth multiplier: `1 + 0.25 * rebirths`, needs 1,000 Speed; income per second with rebirths
- Upgrade costs and caps (Treadmill 100/x2/25, Grip 150/x2/4, Luck 200/x2/8, Shelf 400/x1.6/25)
- Studio Assistant helpers: tier prices and income (Intern 500/+5, Editor 13,000/+48,
  Producer 50,000/+200), upgrade price difference, helper income added after the
  rebirth multiplier (flat, not multiplied), and saved rebirth and helper data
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

- Plot treadmill: cost curve (3,600/7,800/14,800/24,600/37,200/52,600, rising, nil at max),
  Speed gain per level (31/44/59/76/95/116, rising, 421 Speed by level 6 above
  the 400 gate and 1,135 by level 10 above the 1,000 rebirth need), training rate
  with base + upgrade + level (0.2 + 0.02 + 0.02), train bar gain, deck bounds, key
  check, look curve (belt speed, glow, strip colour, speed lines)
- UNITS panel: sell value per rarity (10/15/30/70/150), duplicate-only selling
  and last copy protection, header totals that include hidden units, income with
  rank and rebirth multiplier, income sort order, saved treadmill level, unit
  uids and hidden flags in `sanitizeData`
- Real unit models: all 55 cards map to their manifest model asset id and
  `Unit_<modelAssetId>` module (spawn/play present, matching asset id, 55 unique
  ids), bad or missing manifest entries are rejected, a missing/failed module
  returns nil with a warning message for the fallback, and clip selection picks
  idle/walk/run
- GUI polish: palette table lookup and fallback, money/Speed/number/rate/time
  formatting edge cases, text fit rules and scaled bounds, phone/desktop layout
  numbers, viewport scale and panel bounds, UNITS/result grid columns and cell
  widths, HUD button captions fitting at phone size, and source checks on the
  restyled HUD and touch buttons
- Audio: sound id table matches `audio/asset_ids.json` (16 ids), group volume
  defaults (music 0.35, UI 0.6, world 0.7) and master/mute scaling, music state
  from position (safe, plot, zone lanes) and track choice (`base_loop` vs
  `zone_loop`), mute/volume sanitize and save round trip through
  `GameLogic.sanitizeData`, same-moment cooldown guard, footstep interval and
  timing, and the exported place scripts' audio wiring (hatch sounds kept)
- Guardians and buried packs: `GuardianManifest` has six zones with one
  guardian and one pack each and the exact clip names `idle`, `walk`, `run`,
  all 30 asset ids are unique and match `blender/guardians/asset_ids.json`
  (model ids, clip ids, 7.64 studs, standard R15 rig with 16 body parts and
  15 joints plus accessories), zone number and pack id
  map to the same `Guardian_<id>` / `Pack_<id>` module names, every manifest
  module exists in the place and loads (R15 guardian `rootHeight` ~4.4694
  studs, legacy fallback in 2.5..3.5, pack parts Slab / Rubble_1 / EmblemGlyph_A / Neon glow /
  BaseTransparency / no collision, clip ids in the guardian module source),
  bad or missing manifest entries and failed modules return nil with a warning
  message for the part-built fallback (guardian and pack), state -> clip
  choice for all guardian states, root lift fallback to 0, and the exported
  `GameServer` / `HatchServer` sources use the catalog, modules, clips, pivot
  lift and fallback
- Prop kit: `PropManifest` has all 5 props and 3 helpers complete against
  `asset_ids.json` and the place modules equal `propkit/ServerStorage/`,
  treadmill tiers show at levels 0/1/4/8/25 (`Tier1_` 1+, `Tier2_` 4+, `Tier3_` 8+,
  none at 0, covered for all 12 `Tier*` parts), board text and next costs match
  `GameConfig` upgrades for levels 0..25, helper sign text matches price and
  income, and the fallback path returns nil with a warning (missing entry, bad
  module, spawn error, play error) so the plain-part model stays. Source checks
  cover `PropServer`, `PropClient`, `TreadmillServer`, `TreadmillClient`,
  `GameServer` and the apply script (8 lane props, world check)
- Version: `GameConfig.Version` follows major.minor.patch, the SETTINGS panel
  reads it, and the top heading of `docs/CHANGELOG.md` matches it

Result after the prop kit (0.28.0, Roblox v28): **287 Lune tests passed, 0 failed, 287
total** across all test files (`run_tests`, `movement_vfx_tests`, `audio_tests`,
`gui_tests`, `guardian_tests`, `savedata_tests`, `r15_tests`, `balance_tests`,
`propinsert_tests`), Selene 0 errors, 0 NaN parts.

## Phone performance fixes (perffix)

`lune run perffix/apply_perffix.luau` runs last, after the other feature apply scripts
(`apply_movement`, `apply_movement_vfx`, `apply_hatch`, the prop/R15/savedata/gui/tuning passes).
It writes these new modules into `Place1.rbxl` from `devtools/perffix/`:

- `ReplicatedStorage.StateDelta` (pure): builds `{ delta = { coins | speed } }` tick payloads,
  merges them on the client, ignores bad scalars. Full state stays for join, rebirth and every
  structural change.
- `ReplicatedStorage.UnitsPanelState` (pure): selection by unit uid, preview card id, sync after
  hide/show/sell/hatch, close clears the preview target.
- `ReplicatedStorage.AssetCache` (pure): cache kind keys (`unit:`, `unit_legacy:`, `guardian:`,
  `helper:`, `prop:`, `pack:`, `preview:`), 4 s hard timeout check and join preload plan.
- `ServerScriptService.RigCache`: builds each rig once through its module and keeps the template in
  `ServerStorage.TemplateCache`; later spawns and the single UNITS preview are `:Clone()`.

It also updates `HudClient`, `GuiTheme` (`Units.TileHeight`, preview sizes), `PropClient`,
`PropServer`, `GameServer`, `HatchServer`, `TreadmillServer` and `NetGuard` (15 remotes, new
`string` schema kind, `UnitPreview` rate limit).

What changed:

- **UNITS panel:** 2D card tiles (rank/rarity colour bar, name, stars, income, HIDE/SHOW, SELL)
  plus one shared preview `ViewportFrame` in a preview card below the header. The server sends one
  live stripped unit model on `UnitPreview` (card id) and destroys it on `"none"`/leave; the
  client clones it locally and destroys that clone on close. One Heartbeat turns only the selected
  model while the panel is open (30 deg/s). 200 cards: 200 ViewportFrames / ~5,600 MeshParts /
  ~2.7M triangles before -> 1 ViewportFrame / 1 model (average 13,648 triangles, max 17,084)
  after. `HideBtn`, `SellBtn`, header income and `CanvasPosition` scrolling are kept.
- **Join time:** all 55 unit rigs, 6 guardians, 5 props, 6 buried packs and 3 helpers preload in
  parallel at server start (75 `InsertService:LoadAsset` calls, one per asset, concurrent), each
  with a 4 s hard timeout and the existing R15 -> legacy -> part-built fallback chain. Templates
  are cloned after that. Returning player with 10 cards: 21 loads before (10 preview + 10 unit
  models + 1 helper) -> 0; with 25 cards: 38 before (25 preview + 12 unit models capped + 1
  helper) -> 0. `HatchServer.onPlotAssigned` no longer builds a preview per owned card, and the
  duplicate `task.delay(1)` state push is gone; full state is pushed once after the plot/units are
  ready. `PropClient` only calls `GetState` if the board binds before state arrives; the HUD keeps
  one join `GetState` and no longer calls it after BuyUpgrade, BuyHelper, Rebirth,
  UpgradeTreadmill, SellUnit or SetUnitHidden.
- **Network:** income tick sends `{ delta = { coins = ... } }` (33 bytes JSON for a 13-digit
  balance); treadmill training sends `{ delta = { speed = ... } }` (24 bytes) only when a gain
  lands (every 3 s = 20/min), not the 4 Hz full table. Maxed save (20,802-byte JSON state, 200
  units, 55 cards): 6,240,600 bytes/min before (60 income + 240 training pushes) -> 2,460
  bytes/min after (60 coin deltas + 20 speed deltas), about 99.96% less. `PropClient` ignores
  tick deltas and skips label writes when the board text signature is unchanged.

`tests/perffix_tests.luau` (11 tests) covers the delta sequence merge (360 ticks equal the full
state, no drift), panel selection state, cache keying/timeout/preload plan (0 join loads for 10
and 25 cards) and source wiring. Full gate after merging with the versioning work: 15 Lune files,
379 tests passed, 0 failed; Selene 0 errors; 0 new type errors; StyLua 0 new unformatted files.
