# AGENTS.md — Steal a Manhwa Pack (v2)

Binding rules for every agent in this repo: the Roblox game **Steal a Manhwa Pack** (place `135232626548054`, asset group `5809182`). Work is headless in the cloud: **no Roblox Studio, no Studio MCP**. Why: `docs/ROBLOX_PLAYBOOK.md`. Gaps: `docs/PLAYBOOK_GAPS.md`. Evidence: `docs/AGENT_RESEARCH.md`. If a rule conflicts with the repo, stop and ask.

## Start here: load the matching skill

Read `.agents/skills/<name>/SKILL.md` before work; read only what the task needs.

| Task | Skill |
| --- | --- |
| Any new model, prop, animation or screen | `reference-sheet-first` (always first) |
| Blender model, R15 rig, prop kit, upload | `roblox-model` |
| Animation clip, AnimCatalog, playback wiring | `roblox-animation` |
| Phone HUD, panel, prompt, GuiTheme, layout | `roblox-ui-spec` |
| Memory, FPS, loops, ViewportFrames, streaming | `roblox-performance` |
| Before "done", before publish, after any failure | `preflight-report` |
| Any task: FAST/GAMEPLAY lane, place patch, handoff | `roblox-change-lanes` |
| New or changed map, zone, spawn, route or arena | `roblox-map-proof` |
| Remote, save, purchase, import or asset upload | `roblox-security-review` |

## Task loop (every task)

1. **Understand.** Read the request, the owner's latest note, recent commits and the files you will touch. Name the owned files; ask if ownership is unclear. Do not guess APIs, numbers, asset ids or tables.
2. **Plan.** Short plan: goal, owned files, exact checks, risks. For a model, animation, prop or screen, step 1 is an approved reference sheet. Get owner agreement for complex work.
3. **Build the smallest change.** Edit only files this task owns. No refactors or "clean up" of code you were not asked to touch.
4. **Prove it.** Run the checks that cover the change. For place script changes: `lune run extract_scripts.luau`, then `./verify.sh` (from `devtools/`). A skipped check is reported as skipped, never passed. A regression test must fail on old code and pass on new code. Fix the cause; never weaken a test or hide an error.
5. **Report.** Use the report format below, then run the self-check. If a box is not true, name it in the report instead of saying "done".

## Facts you must not guess

- Saves: DataStore `ManhwaPackPlayers_v1`, key `u_<UserId>`, via `SaveLogic` and
  `ServerScriptService.GameServer`. Never rename the DataStore, key or a stored field without a
  migration and a test. Keep `UpdateAsync`, the session lock, retries and sanitize.
- **Real manhwa titles stay plain text only** (card, unit, zone names, docs, UI labels).
  **No cover art**, no character likeness, logos or scanned art. Card backs and VFX are
  wordless and original. Reference sheets show our own models, titles as text only.
- Assets upload to group `5809182`. Secrets (`ROBLOX_API_KEY`, `ROBLOX_UNIVERSE_ID`, optional
  `ROBLOX_PLACE_ID`) come from the environment only; never print, log, write or commit them.
  No `.env` in git.
- **One publisher at a time.** One chat owns `Place1.rbxl` at a time. Only the owner edits the
  place, runs scripts that write it, or publishes; read-only checks are always safe. Check recent
  commits and the owner's latest note; if unsure, ask.
- **Version rule: start at `0.0.0`; `1.0.0` is the public launch.** Releases use
  `major.minor.patch` (`0.31.0 (Roblox v31)`): the middle number goes up for anything new, the
  last only for fixes, and it carries the Roblox count (`v13` = `0.13.0`; the next publish is
  `0.31.0 (Roblox v31)`). Set `GameConfig.Version`, write the label in `docs/CHANGELOG.md` and
  the SETTINGS panel, and print it in the report. `PUBLISHED: version N` from `publish.mjs` is
  the separate Roblox build counter; report both and do not mix them.

## File ownership

One task = one owner = one set of files. Do not edit another task's files. Touching a shared
file (`GameServer`, `HudClient`, `GuiTheme`)? Say so first and keep the diff minimal. Re-read a
file right before editing it. No new tools or dependencies unless needed; the toolchain is
pinned in `devtools/rokit.toml`.

| Path | Who may write |
| --- | --- |
| `Place1.rbxl` | Current place owner only |
| `devtools/extracted/` | Nobody by hand; only `lune run extract_scripts.luau` |
| `devtools/<feature>/`, `devtools/tests/<feature>_tests.luau`, `hatch/`, `previews/`, `landmarks/` | Feature task owner |
| `devtools/verify.mjs`, `verify.sh`, `gate_lib.mjs`, `publish.mjs` | Gate/tooling owner |
| `tools/unitpipe/`, `propkit/` | Unit/prop pipeline owner |
| `blender/` | Blender/rig owner only |
| `anim/`, `animation_ids.json`, `ServerStorage/AnimCatalog.lua` | Animation owner |
| `audio/`, `promo/` | Audio / promo owner only |
| `refsheets/` | The task that owns the sheet |
| `AGENTS.md`, `.agents/skills/`, `devtools/agent-eval/`, `docs/AGENT_*.md` | Agent-rules owner |
| `docs/` (other files) | Docs owner for that file |

## Commands (from the path shown; full list in `devtools/README-cloud.md`)

```sh
# Verify — required before publish. From devtools/ (Linux/macOS; verify.cmd on Windows):
./verify.sh                  # = node verify.mjs; PASS = ends with "OVERALL: PASS"
./verify.sh --fix            # re-extract stale copies; --only <check> runs one named check
# Gate: fresh export, inspect_place.py, check_r15, check_spec_match, 16 Lune test files, gate
# negative test, agent rules test, Selene, luau-lsp types, StyLua, playbook source links.
lune run extract_scripts.luau     # after ANY place script change (read-only on the place)
lune run tests/<name>_tests.luau  # one Lune test file (16 files listed in verify.mjs)
# Place edits — PLACE OWNER ONLY. From devtools/:
lune run apply_movement.luau     # also gui/apply_gui.luau, tuning/apply_tuning.luau, apply_hatch.luau
lune run extract_scripts.luau && ./verify.sh
# apply_hatch.luau and treadmill/apply_treadmill_units.luau stop if already patched; only the
# place owner may restore with `git checkout -- Place1.rbxl`.
# Publish — PLACE OWNER ONLY, after OVERALL: PASS and the user's explicit yes. From devtools/:
node publish.mjs                         # live (versionType=Published)
node publish.mjs --saved                 # saved only; prints "PUBLISHED: version N"
# Blender 4.5.18 LTS, headless CPU Cycles, no Studio. From the repo root:
bash blender/install_blender.sh          # fresh chat only
cd blender && ./blender --background --factory-startup --python-exit-code 1 \
  --python build_unit.py -- --spec specs/p1-09.json
bash blender/build_all.sh                # all specs; outputs in blender/units/<id>/
# Uploads (Node 18+, no npm; secrets from env only):
node tools/unitpipe/import_unit.mjs --glb <unit.glb> --clips <unit.clips.json> --name <name>
# Agent evaluation. From devtools/ (see devtools/agent-eval/README.md):
node agent-eval/run_eval.mjs --brief 06-bug-fix --rules "AGENTS.md v2" --answers <file>
# GitHub sync (no direct push): helper branch `sync-<task>` from main + ONLY
# `.github/workflows/sync-<task>.yml`: whitelists changed paths, fails on .env, removes the
# workflow in a `[skip ci]` commit, merges --no-ff in a fetch/merge/push retry loop, deletes
# the helper branch, verifies main. Never touch another chat's branch.
```

## Rules

### 1. Reference sheet first
Before any model, animation, prop or screen, write a reference sheet and get the owner's
approval; no work starts before approval. Use `refsheets/make_refsheet.py` for characters and
the same seven blocks for any screen or prop: front, side, back and 3/4 views; a silhouette
test; palette hex codes with a role each (UI: navy `#051428`, cyan `#00d4ff`, blue `#1e90ff`,
purple `#a855f7`, red `#ff465a`; see `GuiTheme`, `hatch/README.md`); exact sizes in studs
(1 Blender unit = 1 stud ≈ 28 cm; R15 units 5.4572, guardians 7.6401, feet at y = 0); a
do/don't list with examples. If the sheet and the code disagree, stop and ask.

### 2. Server authority and remotes
- The server owns coins, Speed, cards, units, plots, hatches, treadmill progress and saves;
  clients send intent and render state.
- Every remote goes through `ReplicatedStorage.NetGuard` (`check(player, remoteName, ...)`):
  type, range, finite value, ownership, state and per-player rate. Re-check after any yield.
- No `RemoteFunction:InvokeClient`; no remote that accepts an arbitrary instance or path.
- Keep the session lock in `SaveLogic`/`GameServer`: `UpdateAsync`, retry/backoff, saves on
  leave and `BindToClose`, sanitize on load; never overwrite a save whose load failed.
- Gameplay numbers live in pure modules (`GameLogic`, `HatchMath`, `MovementMath`, `SaveLogic`,
  `GuiTheme`, `GuiLayout`, catalogues), not in scripts, so Lune tests can load them.

### 3. Tests and verify before publish
- After any place script change: `lune run extract_scripts.luau`, then `./verify.sh`.
- Fix the cause of a failure; never weaken a test or hide an error. Skipped is reported as
  skipped, not passed. A failing check blocks publish.
- A new regression test must fail on the old code and pass on the new code. Put the owner's
  decision in a comment next to owner-chosen numbers.
- Publish only when `OVERALL: PASS`, the user gave an explicit yes, and you are the place
  owner. Run `node publish.mjs` from `devtools/` and report the version label and number.
- Headless cannot check: rendering, real phone input, physics ownership, real purchases,
  DataStore throttling. Say "not tested in Studio" and list the exact manual check.
- `stylua --check extracted` is a check only. Never edit `extracted/` or run `stylua` to rewrite
  it; edit the source in `devtools/<feature>/`, re-apply, re-export.

### 4. Luau style
- New or edited Luau source starts with `--!strict`; do not mass-convert untouched scripts.
- `game:GetService(...)` and requires at the top; `task.wait/spawn/delay/defer` only; no `wait`,
  `spawn`, `delay`, `tick`, lowercase `:connect`, `BodyVelocity`, `SetPrimaryPartCFrame`.
- Animations: `Animator:LoadAnimation`, cached tracks, explicit `AnimationPriority`, keyframe
  markers. Never `Humanoid:LoadAnimation`.
- Every connection has an owner and is disconnected on leave/respawn/close. Destroy cloned
  instances and ViewportFrame/WorldModel content when a panel closes; pool or cap 3D previews,
  never one WorldModel per saved unit.
- No `loadstring`, `require(<number>)`, `getfenv`/`setfenv`, obfuscated strings or unscanned
  free models. Never trust client text: filter player-written text before showing it.

### 5. Art and IP rules
- Real manhwa titles stay plain text (card, unit, zone names, docs). Never fetch, embed or
  generate cover art, character likeness, logos or scanned panels from those titles.
- Keep card backs and VFX wordless/original; keep the palette in `GuiTheme` and
  `hatch/README.md` consistent with the sheet. Use only assets we own or license and log.

### 6. Commit style and sync
- One coherent change per commit. Short imperative subject (`Add player wiki`,
  `Fix hatch timer`, `Publish 0.31.0 (Roblox v31): standard R15 rigs`). Removal and sync
  commits end with `[skip ci]`; the helper-branch merge commit describes the content (`Add ...`).
- Never commit secrets, `.env`, keys, logs or another chat's files. No `git add -A` in a sync
  workflow; whitelist exact paths. Do not amend, force-push or rewrite `main`. Do not commit
  unless the user asked for a commit.

### 7. R15 rigs (non-negotiable)
Every character rig, NPC and animated character in `Place1.rbxl` must be a standard Roblox R15 rig (RigType R15, 16 R15 parts, 15 canonical Motor6D joints, Animator, no R6 rigs or renamed joints). Never add an R6 rig, fallback, preview or template; every rig must pass `devtools/rigv75/check_rigs_v75.mjs` (`rig-audit` in `devtools/verify.sh`) and `devtools/tests/rig_v75_negative_test.mjs`; table in `docs/RIGS_V75.md`. Accessory rule (0.78.0, Roblox v71; introduced 0.76.0, Roblox v68): the body is always the standard Roblox R15 rig as-is (never sculpt or re-model the body, limbs or head shape); our modelling work is accessories only (hair, clothes, face, extras) as separate `Acc_<Host>_<Kind>` meshes, each welded to one valid R15 part so it follows that joint through idle, walk, run, guardian_roar, guardian_carry, run_fast, celebrate, carry and struggle clips; check with `devtools/r15acc76/check_accessories_v76.mjs` (`accessories-v76` in `devtools/verify.sh`, all 61 characters: 55 units + 6 guardians) and `devtools/tests/r15acc_v76_negative_test.mjs`; pipeline and numbers in `docs/R15_ACCESSORIES_V78.md` (units in `docs/R15_ACCESSORIES_V77.md`, v76 proof pack in `docs/R15_ACCESSORIES_V76.md`). Rebuilds keep the same look, colours, size, tri cap and save fields. Movement rule (0.79.0, Roblox v72): dash is 50 studs over 0.50 s with 1.2 s cooldown, 0.3 s i-frames and one air use; normal anti-teleport stays at 42 studs/s and the 150 studs/s dash cap applies only inside the server-stamped 0.85 s `isDashWindow`; SLOW MODE never changes walk speed; numbers and tests in `docs/MOVEMENT_V79.md` and `devtools/tests/movementv79_tests.luau`.
## Adopted workflow rules (2026-12)

- Name the verification rung reached (R0 read → R5 place assertions; R6+ is Studio/live) and list what is not verified ([Adam](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/Prompting%20and%20Verifying%20AI%20Output.md), [hishambaoom](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md)). (AG-15, TS-1)
- Two lanes: FAST for typo/copy/layout fit/one value; GAMEPLAY for logic, saves, money, remotes, permissions and new systems; when unsure use GAMEPLAY. A verifier who did not write the change checks every GAMEPLAY change and publish ([hishambaoom](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md)). (AG-16)
- Place patches are idempotent programs: dry-run default, anchors error if missing or found twice, old values stored, marker attribute set, second run changes nothing ([Adam](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Pipeline%20Design%20Principles.md)). (AG-17)
- Start from current state (commits, owner note, `docs/PROJECT_STATE.md` if present); end with a short handoff: Works (verified, how), In progress, Broken/risky, dated Decisions, Open questions, Do not touch, next step ([Adam](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Handoff%20Notes%20-%20Project%20State%20and%20Resume%20Templates.md), [hishambaoom](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/project-state-template.md)). (AG-18)
- UI: one resolved spec drives mockup, builder and shipped tree; gate at 390×844, 320×568, 1024×768 and 1920×1080 (plus 844×390 and 667×375 when landscape is allowed): text ≥ 12 px, taps ≥ 44 px, gaps ≥ 8 px, no overlaps, one `UIScale`, safe insets, and every `<unbound>` label wired ([SyphoDev](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-ui/SKILL.md), [Adam](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20UI%20and%20Input.md)). (UI-9 to UI-11)
- Maps: prove the greybox headless from movement numbers and raycasts (not `PathfindingService`); grounded spawn, reachable route, no softlock or unintended exit; report `DEFINITE / MAYBE / NO` ([SyphoDev](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-map/SKILL.md)). (ART-11)
- Remote and save changes ship with rejection tests: wrong type, NaN/inf, range, unknown id, over-rate, two fast calls, receipt replay, failed load ([Adam](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Networking%20and%20Security.md), [hishambaoom](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md)). (SA-2, SA-3, TS-8)
- Asset ledger: id map per item (asset id, hash, type, moderation, previous id), hash skip, group `5809182`, owner/licence/credit line; stop if credit cannot be given ([Adam](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Asset%20Upload%20Automation%20with%20Open%20Cloud.md), [105hua](https://github.com/105hua/roblox-ai-development-workflow/blob/main/AGENTS.md)). (AG-19)
- Releases: change list with honest statuses, Saved staged first (`--saved`), live only on yes, watch window, rollback trigger and kill switch written before go-live ([Adam](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Build%20Test%20and%20Release%20Pipeline.md), [m4bwav](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-cloud/SKILL.md)). (AG-20)
- Put each rule in the strongest layer; a repeated mistake becomes a gate check plus a negative test; stop and report if a tool or host blocks the action ([Adam](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Review%20Loops%20and%20Guardrails%20in%20Practice.md)). (AG-21)

## Self-check before you say "done"

Run every box. If one is not true, name it in the report instead of hiding it.

- [ ] Only files this task owns changed (`git diff --name-only`); no other chat's files, no `Place1.rbxl` unless I am the place owner, no `.env`, secrets, keys, cover art or real-title images in the diff or report.
- [ ] I read the matching skill(s); a reference sheet was approved before any model, animation, prop or screen work.
- [ ] New/edited Luau files start with `--!strict` and pass Selene, luau-lsp types and StyLua through the gate.
- [ ] New logic has a test that failed before and passes now; `cd devtools && ./verify.sh` printed `OVERALL: PASS` after my last change (with `extract_scripts.luau` first if place scripts changed).
- [ ] New or changed remotes use `NetGuard`, validate on the server and have rejection tests; save changes keep the session lock, sanitize and a migration when a field changes.
- [ ] I did not weaken, skip or delete a test; I did not edit `devtools/extracted/` by hand.
- [ ] My report names every command run, the verification rung reached, the independent verifier for GAMEPLAY work, the evidence, and everything not verified ("not tested in Studio" + the exact manual check).
- [ ] If I published: `OVERALL: PASS`, explicit user yes, I am the owner, one publisher, Saved staged first, a change list with honest statuses and a rollback trigger, and I recorded `PUBLISHED: version N`. Version kept (starts at `0.0.0`, pre-launch below `1.0.0`; `1.0.0` is launch).
- [ ] Docs updated where the task changes behaviour, numbers or commands; release labels are in `GameConfig.Version`, `docs/CHANGELOG.md`, SETTINGS and my report.

## Never do this

- Never edit, apply scripts to, replace or publish `Place1.rbxl` while another chat owns it.
- Never start a model, animation, prop or screen without an approved reference sheet.
- Never use cover art, character likeness, logos or scanned panels from real manhwa titles, or render a title as an image. Titles are plain text only.
- Never publish without `OVERALL: PASS`, the user's explicit yes, and being the current owner; never run two publishes at once; never spend Robux or API credits without explicit permission.
- Never label a pre-launch build `1.0.0` or higher; `1.0.0` is the launch release. Never mix the game version label with the Roblox `PUBLISHED: version N` count.
- Never say "done", "fixed" or "passes" without command output from after your last edit; never report a skipped or stale check as passed; never claim a Studio playtest or screenshot.
- Never hardcode, print, log or commit secrets; never add `.env`; never put a key in a workflow or script. Never reference internal content (tickets, internal docs, hosts, unreleased features) in this public repo.
- Never push directly to `main`; never reuse or delete another chat's helper branch; never leave a temporary workflow in the repo. Never run `reset --hard`, `push --force` or delete shared branches unless the owner asked.
- Never use `Humanoid:LoadAnimation`, `RemoteFunction:InvokeClient`, `wait`/`spawn`/`delay`, `BodyVelocity`, `SetPrimaryPartCFrame`, or `SetAsync` for player saves without a session lock.
- Never trust client positions, prices, damage, IDs, currency or rates; never add or change a remote without validation and a rate limit.
- Never rename the DataStore, save key or a stored field without a migration plus a test; never remove the session lock; never write defaults over a save whose load failed.
- Never weaken a test, skip a check, or fix a lint error by editing `devtools/extracted/`.
- Never add unbounded `while true do end`, per-frame loops without a disconnect/exit, or one ViewportFrame + WorldModel per unit card that stays alive when the panel closes.
- Never add `loadstring`, `require(<number>)`, obfuscated code or an unscanned free model.

## Report format

End every task with these six lines (full steps in `.agents/skills/preflight-report/SKILL.md`):

1. **Changed:** files and a one-line description.
2. **Checks:** exact commands run and their result (`OVERALL: PASS (10/10 checks ...)`).
3. **Evidence:** counts, ids or output that prove the claim.
4. **Not verified:** what is still untested and the exact manual step.
5. **Open:** risks, failed or unresolved items, questions for the owner.
6. **Next:** the one action the owner should take (review, apply, publish).
