# Playbook Gaps — Steal a Manhwa Pack Audit

Audit of this repo against [ROBLOX_PLAYBOOK.md](ROBLOX_PLAYBOOK.md). Snapshot: `main` at `9df37e7`
(after published version 27). Read-only audit: no repo files were changed for this list. Each item
names the rule, the file evidence and the fix. Ordered by expected impact on correctness, cost or
player experience.

## Top 10 gaps

### 1. Tests and Selene check exported copies, not the current place — they can pass on stale code
- **Rule:** [TS-7 report stale artifacts as stale](ROBLOX_PLAYBOOK.md#8-testing-and-verification-without-studio), [AG-9 one source of truth](ROBLOX_PLAYBOOK.md#7-agent-workflow-keep-the-agent-from-making-a-mess).
- **Evidence:** `devtools/verify.mjs` runs `selene extracted` and the seven `devtools/tests/*.luau`
  files; every test loads modules from `devtools/extracted/` (`devtools/tests/run_tests.luau` line 9
  `OUT_DIR = "extracted/"`). Only `inspect_place.py` reads `Place1.rbxl`. If someone edits the place
  or applies a feature and forgets `lune run extract_scripts.luau`, verify tests old code and can
  print `OVERALL: PASS`.
- **Why it matters:** a green gate that does not prove the shipped artifact is green is worse than
  no gate; it hides regressions until publish.
- **Fix:** in `verify.mjs`, before the tests, re-export the place scripts read-only into a temp
  folder and diff them against `devtools/extracted/` (fail on any difference, tell the user to run
  `lune run extract_scripts.luau`), or run tests against a fresh temp export. Keep `extracted/` as
  read-only output.

### 2. The gate has no type check, no format check and no Rojo build; core gameplay scripts are not `--!strict`
- **Rule:** [TS-1 verification ladder](ROBLOX_PLAYBOOK.md#8-testing-and-verification-without-studio), [TS-5 tool map](ROBLOX_PLAYBOOK.md#8-testing-and-verification-without-studio), [AG-7 docs over recall](ROBLOX_PLAYBOOK.md#7-agent-workflow-keep-the-agent-from-making-a-mess).
- **Evidence:** `devtools/verify.mjs` has four stages (inspect, `check_r15.mjs`, Lune tests, Selene)
  and never runs `luau-lsp analyze`, `stylua --check extracted` or `rojo build`. No `*.project.json`
  exists anywhere in the repo, although `devtools/rokit.toml` pins Rojo 7.8.1. `luau-lsp` is not in
  `rokit.toml`. Of 154 files in `devtools/extracted/`, 131 contain `--!strict`; the core scripts do
  not — `ServerScriptService.GameServer.luau`, `ServerScriptService.HatchServer.luau`,
  `ServerScriptService.TreadmillServer.luau`, `ReplicatedStorage.SaveLogic.luau` and
  `StarterGui.Hud.HudClient.luau` all start with a plain comment (lines 1–2).
- **Why it matters:** type errors and formatting drift are invisible to the current gate, and a
  repo with no Rojo project cannot rebuild or type-check the place from source files.
- **Fix:** add `JohnnyMorganz/luau-lsp` to `devtools/rokit.toml`; add a `rojo sourcemap` +
  `luau-lsp analyze` step and `stylua --check` to `verify.mjs`; add a `default.project.json` (or
  document the place as partially managed) so `rojo build` is possible; add `--!strict` to each
  script as it is edited and fix the reported types in a dedicated change (do not mass-convert in a
  feature diff).

### 3. Client-callable remotes have no rate limits and no shared validation guard
- **Rule:** [SA-2 validate every argument](ROBLOX_PLAYBOOK.md#1-server-authority-and-remotes), [SA-3 rate-limit everything](ROBLOX_PLAYBOOK.md#1-server-authority-and-remotes).
- **Evidence:** `ServerScriptService.GameServer.luau` lines 831–875 assign seven `OnServerInvoke`
  handlers directly (`GetState`, `TakePack`, `OpenPack`, `BuyUpgrade`, `Rebirth`, `BuyHelper`,
  `SetAudioSettings`). `ServerScriptService.HatchServer.luau` lines 486 and 552 handle
  `stealRemote` and `placeRemote` on `OnServerEvent`, and lines 1595/1601 handle `SetUnitHidden`
  and `SellUnit`; `ServerScriptService.TreadmillServer.luau` lines 146 and 191 handle `trainRemote`
  and `upgradeRemote`. None of these handlers has a per-player rate limit; only
  `ServerScriptService.MovementGuard.luau` has a cooldown (dodge, line 38). Some handlers do good
  state checks (owner, range, availability), but there is no single validation layer and no shared
  test for it.
- **Why it matters:** remotes are the only public API of the game. A spammer can hammer
  `GetState` (full state copy), `OpenPack` (save spawn), or `placeRemote` and create server load
  even when each individual call is rejected.
- **Fix:** add one `Net`/`Guard` module (declare every remote with allowed argument types,
  ranges, `math.isfinite`, and per-player token-bucket rate), route all 14 client-callable
  handlers through it, return generic errors, and add Lune tests for the guard and for each
  handler's rejected inputs.

### 4. Server `PlayerAdded` connections are kept forever (leak on every join/leave)
- **Rule:** [PF-7 every connection has an owner and teardown](ROBLOX_PLAYBOOK.md#3-performance-memory-and-streaming), [TS-4 what tests cannot prove](ROBLOX_PLAYBOOK.md#8-testing-and-verification-without-studio).
- **Evidence:** `ServerScriptService.GameServer.luau` `onPlayerAdded` connects
  `player:GetAttributeChangedSignal("CarryingPackId")` and `("CarryingCardId")` (lines ~2022–2027)
  and `player.CharacterAdded` (line ~2035) without storing or disconnecting them. The
  `PlayerRemoving` handler (line 2052) clears `playerData`, `saveSessions`, `lastGateNotice` and
  the helper, but never disconnects those three connections. `ServerScriptService.MovementGuard.luau`
  lines 52–64 connect `player.CharacterAdded` in `PlayerAdded` and only clear `lastAccepted` and the
  dodge attribute on leave. Roblox does not destroy the `Player` object when a player leaves, so
  these callbacks stay alive.
- **Why it matters:** long-running servers accumulate dead callbacks and captured state; it is the
  classic Roblox connection leak and grows with every player who joins.
- **Fix:** give each player a small Trove/Janitor table; add every connection to it in
  `onPlayerAdded` and call `:cleanup()` in `PlayerRemoving`. Do the same in `MovementGuard` (or
  connect `CharacterAdded` inside a per-player helper that disconnects on leave). Hatch's
  `carriedConns` cleanup at `HatchServer.luau` lines 1508–1513 is the pattern to copy.

### 5. UNITS panel creates one ViewportFrame + WorldModel per saved unit (up to 200)
- **Rule:** [PF-9 ViewportFrame and WorldModel limits](ROBLOX_PLAYBOOK.md#3-performance-memory-and-streaming), [UI-7 test on device](ROBLOX_PLAYBOOK.md#4-mobile-first-ui).
- **Evidence:** `StarterGui.Hud.HudClient.luau` builds one `ViewportFrame` and one `WorldModel` for
  each card (lines 1168–1180) inside `buildUnitCard`, and `renderUnitsPanel` loops over every saved
  unit (lines 1314–1336). `SaveLogic.PlotUnitCap` is 200, so a full plot renders 200 WorldModels at
  once. The spin loop is guarded and `unitSpinConn` is disconnected in `clearContent` (lines
  851–863), so the Heartbeat cost is handled; the WorldModel count is not. Roblox staff acknowledged
  that each WorldModel adds overhead even when not rendered and steps physics even in a disabled
  ViewportFrame.
- **Why it matters:** low-end phones pay for every WorldModel while the panel is open; opening the
  UNITS panel with a full plot is the most likely place to cause an FPS drop or memory spike.
- **Fix:** render a fixed pool (for example 8–12 visible cards at a time, or only the selected
  unit) with ViewportFrames; use a static thumbnail/render for the rest of the grid; destroy the
  frame and WorldModel when a card scrolls out or the panel closes; measure client memory before
  and after on a phone-class device.

### 6. No reference-sheet gate on `main`; art direction lives in code and README tables
- **Rule:** [ART-1 reference sheet first](ROBLOX_PLAYBOOK.md#5-art-animation-and-content), [ART-9 titles plain text, no cover art](ROBLOX_PLAYBOOK.md#5-art-animation-and-content).
- **Evidence:** the repo has no reference-sheet file (no `docs/ART_BIBLE.md`, no sheet with
  front/side/back/3-4 views, silhouette test, hex palette with roles, stud sizes and a do/don't
  list). `devtools/README-cloud.md` says reference images live in `promo/gui/` and a chat workspace
  folder `gui-refs/v2/` and are "layout and feel only". Palette hexes exist in
  `devtools/extracted/ReplicatedStorage.GuiTheme.luau` and `hatch/README.md`; rig sizes exist in
  `blender/r15_spec.py` and `blender/UNITS.md`. Good data, no single approved sheet, and
  `devtools/verify.mjs` / `devtools/publish.mjs` do not check for one.
- **Why it matters:** without a written source of truth, each new model or screen re-invents the
  palette, scale and silhouette; review becomes taste instead of a check.
- **Fix:** add `docs/ART_BIBLE.md` plus one reference sheet per new asset family or screen (views,
  silhouette, hex palette with roles, exact stud sizes, do/don't), require owner approval before
  modeling/UI work, link it from `AGENTS.md`, and keep existing palettes/specs as the canonical
  values. A sibling `refsheets-sync` branch already carries related work; do not edit it here.

### 7. No analytics wrapper, no onboarding funnel and no in-game FTUE stage tracking
- **Rule:** [GR-1 retention](ROBLOX_PLAYBOOK.md#6-analytics-retention-and-onboarding), [GR-3 funnel events](ROBLOX_PLAYBOOK.md#6-analytics-retention-and-onboarding), [GR-4 analytics wrapper](ROBLOX_PLAYBOOK.md#6-analytics-retention-and-onboarding).
- **Evidence:** a search of `devtools/extracted/` finds no `AnalyticsService`, `LogService` or
  `LogAnalyticsEvent` call. Onboarding is `docs/CONTROLS_GUIDE.md` ("First 5 minutes") plus HUD
  toasts and PROMPT hints; nothing records whether a new player reached the first pack, first
  placed card, first hatch or first gate. `docs/WIKI.md` documents the loop for readers, not for
  measurement.
- **Why it matters:** D1 and session time cannot be improved from guesses; without funnel events
  the team cannot see where new players drop out, and the playbook's retention rules stay
  theoretical.
- **Fix:** add one server-side `AnalyticsService` wrapper and one-time funnel events (join →
  open controls/read HUD → take or pull first pack → secure first pack → place first card → first
  hatch → pass first gate → first purchase). Send only from the server in the published game;
  keep event names in one module and test the calls with stubs.

### 8. Gameplay and UI assets are not preloaded; there is no loading screen
- **Rule:** [PF-11 preload only essentials](ROBLOX_PLAYBOOK.md#3-performance-memory-and-streaming), [PF-12 loading screen in ReplicatedFirst](ROBLOX_PLAYBOOK.md#3-performance-memory-and-streaming).
- **Evidence:** the only `ContentProvider:PreloadAsync` call in the exported scripts is an audio
  probe in `ReplicatedStorage.AudioController.luau` (line 86). There is no `ReplicatedFirst`
  loading screen; HUD icons, hatch kit sprites, pack card decals and unit previews load on first use
  in `StarterGui.Hud.HudClient.luau` and `StarterPlayer.StarterPlayerScripts.HatchClient.luau`.
- **Why it matters:** the first pack open, first hatch and first panel open hit the network; on a
  phone these are the moments where a hitch is most visible and where new players decide whether
  the game feels good.
- **Fix:** add a minimal `ReplicatedFirst` loading screen that preloads only the starting-area,
  HUD and hatch-kit essentials (never the whole Workspace), with a skip path; do not use
  `RequestQueueSize` as a progress bar; measure join time on a phone-class device before and
  after.

### 9. No playtest record and the gate cannot see rendering, real input, UI layout or saves end to end
- **Rule:** [TS-4 know what headless tests cannot prove](ROBLOX_PLAYBOOK.md#8-testing-and-verification-without-studio), [AG-15 be explicit about gaps](ROBLOX_PLAYBOOK.md#7-agent-workflow-keep-the-agent-from-making-a-mess).
- **Evidence:** `hatch/README.md` says "**Not done:** no Roblox Studio run, so the uploaded copies
  were not played in-engine." `devtools/verify.mjs` checks place structure, R15 rig statics, Lune
  logic and Selene only. There is no `docs/PLAYTEST.md`, `docs/DESIGN.md` or `docs/STYLE.md`, and
  `devtools/README-cloud.md` explicitly has no Studio. `gui_tests.luau` checks theme math, not a
  rendered phone layout.
- **Why it matters:** the current gate can be fully green while the phone HUD overlaps the
  thumbstick, a 3D preview fails to render, or a save does not survive leave/rejoin.
- **Fix:** add a `docs/PLAYTEST.md` template (date, version, device class, steps, result, issues)
  and require an entry for any visual, input, save or platform change. Until someone plays it, the
  change is "not tested in Studio". Later, add an Open Cloud Luau Execution (OCALE) or test-universe
  run for save round-trip and multi-client checks.

### 10. Movement is mostly client-simulated; the dodge i-frame remote validates cooldown but not position or distance
- **Rule:** [SA-8 physics ownership is a server decision](ROBLOX_PLAYBOOK.md#1-server-authority-and-remotes), [SA-2 validate every argument](ROBLOX_PLAYBOOK.md#1-server-authority-and-remotes).
- **Evidence:** `StarterPlayer.StarterPlayerScripts.MovementClient.luau` sets `root.CFrame`,
  `AssemblyLinearVelocity` and `hum.WalkSpeed` for dodge, wall jump, double jump and slide
  (lines ~230–382) and fires `dodgeRemote:FireServer()` (line 207). `ServerScriptService.MovementGuard.luau`
  `onDodge` checks only that the Humanoid is alive and that the cooldown has passed, then stamps
  `DodgeIFrameStart` from the server clock (lines 28–43). The server does enforce gates
  (`GameServer.luau` gate loop teleports a blocked player back) and guardian catch distance, so
  value is still server-owned; the gap is physics/movement trust.
- **Why it matters:** a modified client can move faster or dodge farther than the rules allow, and
  the dodge i-frame is granted on a bare remote event. Movement is part of the core loop (the chase).
- **Fix:** keep the client as input intent; on the server, recompute/cap speed from server-held
  stats, validate that a dodge starts near the player's last server-known position and within the
  allowed distance/time, and store any i-frame window only after those checks. Document that the
  character's physics is client-owned by default and list server-side assumptions for any new
  mechanic.

## Other watch items (not in the top 10)

- **Session lock liveness:** `SaveLogic` uses its own `sessionLock = { job, at }` with a 180 s stale
  timeout (`ReplicatedStorage.SaveLogic.luau`, `GameServer.luau` load/save paths). That is a real
  lock and has tests, but it has no `MessagingService` liveness check; after a server crash a
  player can wait up to 180 s (and gets a non-saving session on load failure). ProfileStore uses
  MessagingService for this. Consider ProfileStore or a liveness check the next time save code is
  touched.
- **No Robux products yet:** there is no `ProcessReceipt` handler. Before adding any developer
  product or pass, add one idempotent handler that records `PurchaseId`, reads prices live, and
  follows the paid-random-item odds and `PolicyService` rules ([DB-7](ROBLOX_PLAYBOOK.md#2-data-and-persistence)).
- **What already matches the playbook:** server-side session locking and sanitize on load, bounded
  unit cap with owner checks, `UpdateAsync` + retry/backoff, `BindToClose` flush, no
  `Humanoid:LoadAnimation` (all animation loads use `animator:LoadAnimation`), no `InvokeClient`,
  `--!strict` on the generated rig modules and catalogs, no `.env` in git, secrets read only from
  env in `publish.mjs` / `import_unit.mjs`, and titles kept as plain text with wordless original
  card art.
