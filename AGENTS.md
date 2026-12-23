# AGENTS.md — Steal a Manhwa Pack

This is the Roblox game **Steal a Manhwa Pack** (place `135232626548054`, asset group `5809182`).
Everything runs headless in the cloud: **no Roblox Studio, no Studio MCP**. This file is binding.
Read [docs/ROBLOX_PLAYBOOK.md](docs/ROBLOX_PLAYBOOK.md) for the why behind each rule, and
[docs/PLAYBOOK_GAPS.md](docs/PLAYBOOK_GAPS.md) for known gaps in this repo.

## Facts you must not guess

- Player saves live in DataStore `ManhwaPackPlayers_v1`, key `u_<UserId>`, through `SaveLogic` and
  `ServerScriptService.GameServer`. Never rename the DataStore, the key or a stored field without a
  migration and a test.
- Real manhwa titles stay **plain text** (card/unit/zone names, docs). **No cover art** and no
  character likeness, logos or scanned art from the titles. Card art is wordless and original.
- Game assets are uploaded to group `5809182` with the Open Cloud Assets API. Secrets
  (`ROBLOX_API_KEY`, `ROBLOX_UNIVERSE_ID`, optional `ROBLOX_PLACE_ID`) come from the environment
  only. Never print, log, write to a file, or commit them. No `.env` in git.
- **One publisher at a time.** One chat/agent owns `Place1.rbxl` at a time. The current owner is the
  only one that edits the place, runs apply scripts that write the place, or publishes. Read-only
  checks are always safe. Check recent commits and the user's latest owner note; if unsure, ask.
- A `.project.json` (Rojo) does not exist yet. Rojo is pinned in `devtools/rokit.toml`, but do not
  report a Rojo build as passing until a project file exists and `rojo build` actually ran.

## Commands (run from the paths shown)

```sh
# Verify — required before publish. From devtools/:
./verify.sh                  # Linux/macOS
verify.cmd                   # Windows (or: node verify.mjs)
# Runs fresh export, inspect_place.py, check_r15.mjs, check_spec_match.mjs, 15 Lune test
# files, the gate negative test, selene, luau-lsp types and stylua --check.
# PASS requires every check to pass. It ends with "OVERALL: PASS".

# Re-export place scripts (read-only on the place). From devtools/, after ANY place script change:
lune run extract_scripts.luau

# Individual Lune tests. From devtools/:
lune run tests/run_tests.luau            # plus movement_vfx, audio, gui, guardian, savedata, r15 tests

# Lint and format checks. From devtools/:
selene extracted
stylua --check extracted

# Toolchain: devtools/rokit.toml pins rojo 7.8.1, lune 0.11.2, selene 0.33.0, StyLua 2.7.0,
# wally 0.3.2, remodel 0.11.0. Run `rokit install` in devtools/ if a tool is missing.

# Place edits — PLACE OWNER ONLY. From devtools/, Lune scripts edit Place1.rbxl directly:
lune run apply_movement.luau
lune run apply_movement_vfx.luau
lune run apply_hatch.luau
lune run treadmill/apply_treadmill_units.luau
lune run maprevamp/apply_maprevamp.luau
lune run realunits/apply_real_units.luau
lune run audio/apply_audio.luau
lune run gui/apply_gui.luau
lune run guardians/apply_guardians.luau
lune run savedata/apply_savedata.luau
lune run r15/apply_r15.luau              # 0.27.0 (Roblox v27) R15 rigs; see devtools/README-cloud.md
lune run extract_scripts.luau
./verify.sh
# Full rebuild order is in devtools/README-cloud.md. apply_hatch.luau and
# treadmill/apply_treadmill_units.luau stop if already patched; only the owner may
# restore with `git checkout -- Place1.rbxl`.

# Publish — PLACE OWNER ONLY, after OVERALL: PASS and the user's explicit yes. From devtools/:
node publish.mjs                         # live version (versionType=Published)
node publish.mjs --saved                 # saved version only
# Prints "PUBLISHED: version N". Never run two publishes at once.

# Headless Blender 4.5.18 LTS (CPU Cycles, no GPU, no Studio):
bash blender/install_blender.sh          # fresh chat only
cd blender && ./blender --background --factory-startup --python-exit-code 1 \
  --python build_unit.py -- --spec specs/p1-09.json
bash blender/build_all.sh                # all specs; outputs in blender/units/<id>/

# Open Cloud uploads (Node 18+, no npm; secrets from env only):
node tools/unitpipe/import_unit.mjs --glb <unit.glb> --clips <unit.clips.json> --name <name>
# writes ids + ModuleScript to tools/unitpipe/out/; see tools/unitpipe/README.md
python3 audio/upload_audio_v2.py         # audio pack uploads; see audio/README_v2.md

# GitHub sync from a cloud chat (no direct push): helper branch + temporary workflow.
# Create a branch such as `playbook-sync` from main with the GitHub app, put ONLY
# .github/workflows/sync-<task>.yml on it, and let the workflow:
#   1. fail unless the changed paths are on an explicit whitelist, and fail on .env;
#   2. remove the temporary workflow and commit that removal on the helper branch;
#   3. merge the helper branch into main with --no-ff in a fetch/merge/push retry loop;
#   4. delete the helper branch.
# Never push to main directly. Never use or delete another chat's helper branch.
# Pattern: commit a35b130 (docs sync).
```

## File layout

| Path | What it is | Who may write |
| --- | --- | --- |
| `Place1.rbxl` | The built place, uploaded by `publish.mjs`. Binary. | Current place owner only |
| `devtools/` | `verify.sh/.cmd/.mjs`, `publish.mjs`, `inspect_place.py`, `place_report.luau`, `extract_scripts.luau`, `tests/`, `rokit.toml`, `selene.toml`, `stylua.toml`, `README-cloud.md`, `SAVE_DATA_AUDIT.md` | Agents on tasks touching devtools |
| `devtools/extracted/` | Read-only export of place scripts. Tests and Selene read this. | Nobody by hand; only `extract_scripts.luau` |
| `devtools/<feature>/` | Feature sources and `apply_*.luau` place patchers (`movement`, `hatch`, `treadmill`, `maprevamp`, `realunits`, `audio`, `gui`, `guardians`, `savedata`, `r15`) | Feature task owner |
| `devtools/tests/` | Lune logic tests, all listed in `verify.mjs` (includes `run_tests`, `gui_tests`, `r15_tests`, `tuning_tests`, `phone_layout_tests`, `animation_tests`, `version_tests`) | Test owner for that system |
| `tools/unitpipe/` | GLB + clips uploader, R15 rig lib, `check_r15.mjs` (run by verify) | Unit pipeline owner |
| `blender/` | Headless Blender 4.5 kit, `r15_spec.py`, specs, models, `ServerStorage/` modules, `UNITS.md`, `GUARDIANS.md`, README | Blender/rig task owner. Do not touch from other tasks |
| `audio/` | Sound generators, upload script, asset ids, README | Audio task owner. Do not touch from other tasks |
| `hatch/`, `propkit/`, `previews/` | Hatch kit, prop kit, preview renders | Their task owners |
| `promo/` | Promo art, trailer, GUI reference screenshots (layout/feel only, not in-game art) | Promo task owner. Do not touch from other tasks |
| `docs/` | Player docs (`WIKI`, `CONTROLS_GUIDE`, `STORE_PAGE`, `CHANGELOG`), this playbook, `SOURCES.md`, `PLAYBOOK_GAPS.md` | Docs/playbook task owner |

## Rules

### 1. Reference sheet first
Before any model, animation, prop or screen, write a reference sheet and get the owner's approval.
The sheet must include:
- **Front, side, back and 3/4 views** of the thing.
- A **silhouette test**: the black shape still reads at small size; state what it is.
- **Palette hex codes** with a role for each color (for example UI navy `#051428`, cyan `#00d4ff`,
  blue `#1e90ff`; see `devtools/gui/GuiTheme.luau` and `hatch/README.md`).
- **Exact sizes in studs**: 1 Blender/DCC unit = 1 stud, 1 stud is about 28 cm. R15 rigs use
  `blender/r15_spec.py` (units 5.4572 studs, guardians 7.6401 studs, feet at y = 0).
- A **do/don't list** with examples of what to avoid.
No model or screen work starts before the sheet is approved. If the sheet and the code disagree,
stop and ask.

### 2. Server authority and remotes
- The server owns coins, Speed, cards, units, plots, hatches, treadmill progress and saves. Clients
  send intent and render state.
- Every remote handler validates sender state, argument type, finite values, range, ownership,
  cooldown and rate before it acts. Re-check after any yield.
- No `RemoteFunction:InvokeClient`. No remote that accepts an arbitrary instance/path from a client.
- Keep the session lock in `SaveLogic`/`GameServer`: `UpdateAsync`, retry/backoff, saves on
  leave and `BindToClose`, sanitize on load, and never overwrite a save whose load failed.
- New gameplay numbers go in pure modules (`GameLogic`, `HatchMath`, `MovementMath`, `SaveLogic`,
  `GuiTheme`, catalogues), not in scripts, so Lune tests can load them.

### 3. Tests and verify before publish
- After any place script change: `lune run extract_scripts.luau`, then `./verify.sh`.
- Fix the cause of a failure; never weaken a test or hide an error. A skipped check is reported as
  skipped, not passed.
- A new regression test must fail on the old code and pass on the new code. Put the owner's
  decision in a comment next to owner-chosen numbers.
- Publish only when `OVERALL: PASS`, the user gave an explicit yes, and you are the place owner.
  Then run `node publish.mjs` from `devtools/` and report the version number.
- Some things cannot be checked headless: rendering, real phone input, physics ownership, real
  purchases, DataStore throttling. Say "not tested in Studio" and list the exact manual check.
- `stylua --check extracted` is a check only. Never fix code by editing `extracted/` or by running
  `stylua` to rewrite it; edit the source in `devtools/<feature>/`, re-apply, re-export.

### 4. Small changes, one owner per file
- One task = one owner = one set of files. Do not edit another task's files. If you must touch a
  shared file (for example `GameServer` or `HudClient`), say so before you start and keep the diff
  minimal.
- Prefer a small focused change over a refactor. Never "clean up" code you were not asked to touch.
- Do not add new tools or dependencies unless the task needs them; the toolchain is pinned in
  `devtools/rokit.toml`.

### 5. Luau style
- New or edited Luau source files start with `--!strict`. Do not mass-convert untouched scripts.
- `game:GetService(...)` at the top; requires at the top; `task.wait/spawn/delay/defer` only; no
  `wait`, `spawn`, `delay`, `tick`, lowercase `:connect`, `BodyVelocity`, `SetPrimaryPartCFrame`.
- Animations: `Animator:LoadAnimation`, cached tracks, explicit `AnimationPriority`, keyframe
  markers for timing. Never `Humanoid:LoadAnimation`.
- Every connection has an owner and is disconnected on leave/respawn/close. Destroy cloned
  instances and ViewportFrame/WorldModel content when a panel closes. Use pooling or a small
  fixed count for 3D previews; never one WorldModel per saved unit.
- Do not add `loadstring`, `require(<number>)`, `getfenv`/`setfenv` tricks, obfuscated strings or
  unscanned free models. Never trust client text: filter player-written text before showing it.

### 6. Art and IP rules
- Real manhwa titles stay plain text: card names, unit names, zone names, docs. Never fetch, embed
  or generate cover art, character likeness, logos or scanned panels from those titles.
- Keep card backs and VFX wordless/original. Keep the palette and theme in `GuiTheme` and
  `hatch/README.md` consistent with the reference sheet.
- Original work only. Use only assets we own or that are licensed and logged with their asset ids.

### 7. Commit style
- One coherent change per commit. Short imperative subject, for example `Add player wiki`,
  `Fix hatch timer`, `Publish 0.27.0 (Roblox v27): standard R15 rigs`.
- Sync-bot commits and their removal commits end with `[skip ci]`; the helper-branch merge commit
  describes the content (`Add ...`).
- Never commit secrets, `.env`, keys, logs, or another chat's files. Do not use `git add -A` in a
  sync workflow; whitelist exact paths.
- Do not amend, force-push or rewrite `main`. Do not commit if the user did not ask for a commit.

### 8. Version labels
- Every release is labeled `major.minor.patch`, for example `0.31.0 (Roblox v31)`.
- The middle number goes up for anything new (features, art, place changes). The last number goes up only for fixes. `1.0.0` is the public launch.
- Carry the count over from the old Roblox number (`v13` is `0.13.0`, `v27` is `0.27.0`), so the next publish is `0.31.0 (Roblox v31)`, then `0.32.0 (Roblox v32)`. Keep the Roblox published version number in brackets after the label, because Roblox counts on its own.
- Set `GameConfig.Version` to the new label, write the label into `docs/CHANGELOG.md`, make sure the SETTINGS panel shows it, and print the new label in your end-of-turn report.

## Never do this

- Never edit, apply scripts to, replace or publish `Place1.rbxl` while another chat owns it.
- Never open or depend on Roblox Studio; never claim a Studio playtest or Studio screenshot.
- Never publish without `OVERALL: PASS`, the user's explicit yes, and being the current owner; never
  run two publishes at once; never spend Robux or API credits without explicit permission.
- Never hardcode, print, log or commit secrets; never add `.env`; never put a key in a workflow or
  script. Protect `ROBLOX_API_KEY` and any other server secret. In this public repo, never reference
  internal content (tickets, internal docs, hosts, unreleased features).
- Never touch `Place1.rbxl`, `blender/`, `audio/`, `promo/` from a task that does not own them.
- Never push directly to `main`; never reuse or delete another chat's helper branch; never leave a
  temporary workflow in the repo.
- Never use `Humanoid:LoadAnimation`, `RemoteFunction:InvokeClient`, `wait`/`spawn`/`delay`,
  `BodyVelocity`, `SetPrimaryPartCFrame`, or `SetAsync` for player saves without a session lock.
- Never trust client positions, prices, damage, IDs, currency or rates. Never add or change a
  remote without validation and a rate limit.
- Never rename the DataStore, save key or a stored field without a migration plus a test; never
  remove the session lock; never write defaults over a save whose load failed.
- Never use real manhwa cover art, character likeness or logos; never render titles as images.
- Never skip `extract_scripts.luau` and `./verify.sh` before publish; never weaken a test to make
  it pass; never fix a lint error by editing `devtools/extracted/` by hand.
- Never add unbounded `while true do end`, per-frame loops without a disconnect/exit, or one
  ViewportFrame + WorldModel per unit card that stays alive when the panel closes.
- Never add `loadstring`, `require(<number>)`, obfuscated code or an unscanned free model.
- Never run destructive git commands (`reset --hard`, `push --force`, branch deletion) on shared
  branches unless the owner asked.

## Definition of done

- [ ] Only the files this task owns changed; diff contains no secrets, `.env`, or unrelated areas.
- [ ] New/edited Luau source files pass Selene, are formatted with StyLua and start with `--!strict`.
- [ ] New logic has a test that failed before and passes now; `cd devtools && ./verify.sh` prints
      `OVERALL: PASS` (with `extract_scripts.luau` run first if place scripts changed).
- [ ] Anything not verified (Studio playtest, phone UI, publish) is stated plainly.
- [ ] Docs updated where the task changes behaviour, numbers or commands.
- [ ] Commit(s) follow the style above; publish only by the place owner after the user's yes.
