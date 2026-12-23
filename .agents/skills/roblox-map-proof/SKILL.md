---
name: roblox-map-proof
description: Prove a Roblox map or zone is playable before dressing it: run a headless reachability check from real movement numbers and raycasts, require grounded spawn, reachable route, no softlock and no unintended exit, and report DEFINITE/MAYBE/NO. Cloud only, no Studio.
---

# Map playability proof

Use for any new or changed map, zone, spawn, route, gate, arena or kill plane. Cloud only: the
prover runs in Lune or Node against a layout spec; PathfindingService is **not** a proof. Follow
`AGENTS.md` §1 and the reference-sheet rule before new zones.

## 1. Greybox spec first

Write a layout spec (pure table, e.g. `devtools/<feature>/map_spec.luau`) with one entry per block:

- `id`, `role` (mandatory: `floor`, `wall`, `platform`, `ramp`, `spawn`, `objective`, `shop`,
  `hazard`, `killplane`, `decor`), position and size in studs, rotation.
- `surface`: `floor`/`wall`/`ramp`/`trim` to drive color and material later.
- `intents`: pairs the map promises, for example `spawn -> objective` reachable,
  `objective -> spawn` return, `arena -> killplane` only by ring-out.
- `forbidden`: areas the player must not reach (out of bounds, behind a shop counter, inside a
  locked zone before its gate opens).

Use the real movement numbers from the repo (read `MovementMath`/config; do not invent them). If
the repo has no movement module yet, state the constants you used in the report (default R15:
walk speed 16, jump height about 7.2 studs, jump length about 8.7 studs with default gravity).

## 2. Run the headless prover

Procedure (adapted from SyphoDev's map prover, using plain numbers so Lune can run it):

1. Sample the walkable surfaces on a grid (about 4 studs; 2.5 studs near gaps and ledges).
2. Expand reachable nodes from the spawn:
   - Walk edges: step height ≤ auto-step (about 1 stud) up, drops allowed.
   - Jump edges: conservative envelope (95% of max jump length and height) and generous envelope
     (105%); a target reachable only in the generous envelope is `MAYBE`, both is `DEFINITE`,
     neither is `NO`.
3. Raycast line-of-sight where the intent says "no jump possible" (full block between nodes).
4. Check roles and contracts:
   - Spawn stands on a floor and is not inside a hazard or kill plane.
   - Every `reachable` intent is `DEFINITE`; report `MAYBE` as a warning and `NO` as a failure.
   - Every `destination` (objective, shop, spawn) can reach every other one, so no one-way pit
     traps the player.
   - No `forbidden` area is `DEFINITE` or `MAYBE` reachable.
   - Every gap on the promised route has at least 1 stud of margin inside the conservative
     envelope.
   - Every block has a role; no role, no pass.
5. Do not use `PathfindingService` as proof: its navmesh is unreliable to rebuild headless, it
   mislabels walls and doorways, and it solves NPC routing, not player movement. Use it only for
   runtime NPC movement, never as a map gate.

Output one row per intent: `from -> to: DEFINITE | MAYBE | NO (route, jump count, margin)`. Keep
the output in the report and add failing cases as Lune tests where the pure geometry can be
tested.

## 3. Greybox build, then dress

1. Only after the proof passes, build the greybox in the place (owner only, via the patch lane in
   `roblox-change-lanes`). Verify built geometry against the spec numerically: block positions and
   bounds, no floating parts, no clipped ramps, no part missing its role attribute.
2. Look at the map even if numbers pass. AI maps fail on look as often as on reachability.
3. Then dress it: one area at a time, list five concrete differences against the art reference,
   props after the layout is locked, lighting last. Keep 3–4 main colors, one surface style, and
   check phone performance (part count, draw calls, streaming).

## 4. Not verified headless (list in the report)

A human must check: the spawn drop-in feel, walking the main route, trying to climb out or
exploit ledges, jump feel against the prover's envelope, camera clipping, the final art look, and
phone frame rate.

## Sources

- [SyphoDev roblox-map skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-map/SKILL.md) (free licence) — raycast prover, tri-state verdict, mandatory roles, grounded spawn, kill plane/ring-out, mesh budgets.
- [Adam FAQ: Why Do My AI Maps Look Bad](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20Why%20Do%20My%20AI%20Maps%20Look%20Bad.md) (CC BY-NC 4.0 notes, idea only) — blockout, one area at a time, five differences, props, lighting last.
- [Roblox: greybox your environment](https://create.roblox.com/docs/tutorials/curriculums/environmental-art/greybox-your-environment) (Official) — greybox before polish.
- [Roblox: building architecture](https://create.roblox.com/docs/resources/beyond-the-dark/building-architecture) (Official) — 1 stud ≈ 28 cm, shared grid.
