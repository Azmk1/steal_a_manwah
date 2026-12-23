---
name: roblox-performance
description: Keep Steal a Manhwa Pack inside phone budgets for memory, FPS, loops, connections, ViewportFrames, network pushes and streaming. Use when adding per-frame work, 3D previews, remote or state traffic, streaming-sensitive client code, or when reviewing a performance audit item.
---

# Roblox performance

The target is a mid-range phone. The audit in `docs/PERFORMANCE_AUDIT.md` measured the current
place; `devtools/perf/` holds pure budget helpers and `devtools/tests/perf_tests.luau` locks
the counts. No Studio profiler exists here, so separate measured facts from estimates.

## When to use

- A new `RunService` loop, timer, polling task or `while` loop.
- A panel with 3D previews, many cards, or instance creation on open.
- State pushes, remotes, attributes or replication changes.
- Anything under `Workspace` on the client with `StreamingEnabled = true`.
- Fixing an item from `docs/PERFORMANCE_AUDIT.md`.

## Inputs to read first

- `docs/PERFORMANCE_AUDIT.md` (ranked issues P1-P11, C1-C7, measured facts).
- `docs/ROBLOX_PLAYBOOK.md` PF-1 to PF-12, SA-8, SA-9, TS-4.
- `devtools/perf/PartBudget.luau`, `RemoteFrequency.luau`, `LoopScanner.luau`,
  `ChurnCheck.luau`, `JoinBudget.luau`; `devtools/tests/perf_tests.luau`.

## Phone budgets

- Roblox staff 2024 baseline: about 500,000 triangles and 500 draw calls in scene, under
  1.3 GB client memory on 2 GB phones, under 50 KB/s receive.
- Official docs starting ceiling: 1,000 draw calls / 1,000,000 triangles. Measure on the
  baseline device before trusting either number.
- Do not use part count as the only lag metric. Mesh limit: one mesh <= 20,000 triangles
  (~65,535 vertices).
- Streaming: starting settings min radius 64, target radius 1024, `ModelStreamingBehavior.Improved`,
  `StreamOutBehavior.Opportunistic`; audit P7 recommends lowering target to 400-512 for this
  map. A streamed-out instance is parented to `nil`: use `WaitForChild` with timeouts,
  `IsDescendantOf(workspace)`, no deep `workspace.A.B.C` paths, and a `ChildAdded` retry when a
  plot may arrive late.

## Steps

1. Measure before changing: find hooks and loops (`LoopScanner`), instance churn (`ChurnCheck`),
   state/remote size and frequency (`RemoteFrequency`), join loads (`JoinBudget`), parts and
   triangles (`PartBudget`). Read the matching audit item.
2. Fix the cause in the owning source (`devtools/<feature>/`, `devtools/extracted/` is
   read-only output). Keep the change small and in the task's files.
3. Apply the rules:
   - Every connection has an owner and is disconnected on leave, respawn and close. Roblox
     does not destroy `Player` objects; a missed disconnect leaks on every join.
   - No avoidable per-frame work: prefer signals to polling, keep `Heartbeat` handlers cheap,
     never leave an unthrottled `while` loop, update at 10-15 Hz when every frame is not needed.
   - ViewportFrames and WorldModels cost memory and step physics even when hidden. Create only
     while shown, pool a small fixed count (audit P1 targets 8-12 visible cards or one shared
     selected preview), and destroy on scroll-out or close. Never one WorldModel per saved unit.
   - Publish previews only when the UNITS panel opens; cache templates instead of re-fetching
     with `InsertService:LoadAsset` at every join.
   - Send a scalar delta on the 1 Hz income tick and 4 Hz training tick; keep full state for
     structural changes. A maxed state JSON is 20,802 bytes; the audit budget is 8-15 KB per
     push.
   - Preload only essentials with `ContentProvider:PreloadAsync`; never preload the whole
     Workspace. Put a loading screen in `ReplicatedFirst` with a skip path.
   - Client code must assume `Workspace` parts can disappear while streaming.
   - Watch client memory: `LuaHeap`, `InstanceCount`, `PlaceScriptMemory`, unexpected OOM rate.
4. Add or update pure tests in `devtools/tests/perf_tests.luau` for the new budget or count.
5. Run `cd devtools && lune run tests/perf_tests.luau` and `./verify.sh` (place owner applies
   and re-exports if place scripts changed).
6. Report measured facts, estimates, and the exact phone check still needed.

## Checks

- No new always-on per-frame callback without a stated reason and a cheap body.
- No unbounded loop, no per-frame `Instance.new`, `FindFirstChild` or attribute writes.
- Every new connection is stored and disconnected on leave/respawn/close.
- 3D previews are pooled or destroyed; no per-card WorldModel survives panel close.
- Tick traffic uses deltas; remotes are rate-limited through `NetGuard`.
- Client workspace access tolerates streaming (`WaitForChild` timeout, `ChildAdded` retry).
- `perf_tests.luau` and `./verify.sh` pass; counts match the audit.
- Report separates measured numbers from estimates and states "not profiled in Studio/on phone".

## Common mistakes

- Counting parts as the only cost; draw calls, triangles and memory drive phone cost.
- Adding a `Heartbeat` for work that only needs a 10 Hz timer or a signal.
- Reconnecting on every respawn or leaving player connections alive on leave.
- Building 200 ViewportFrame + WorldModel cards on panel open or never destroying them.
- Re-running `InsertService:LoadAsset` for every join or every spawn instead of cloning a cache.
- Pushing the full state table at 4 Hz; pushing 20 KB per second per player.
- Preloading the whole Workspace, or trusting `RequestQueueSize` as a progress bar.
- Claiming FPS or memory gains without a measurement.
