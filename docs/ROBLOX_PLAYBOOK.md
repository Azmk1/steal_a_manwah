# Roblox Playbook for AI-Assisted Teams

This playbook collects the rules that experienced Roblox developers and AI-assisted Roblox teams
repeat, and turns them into checks an agent can follow without Roblox Studio. It is written for
**Steal a Manhwa Pack** (headless cloud build, Rojo/Lune/Selene/StyLua, Blender 4.5, Open Cloud,
Lune place edits, publish through `devtools/publish.mjs`) and works for any Roblox repo.

How to read it:
- Every rule has a **Why** and a **Source**. Sources are grouped in [SOURCES.md](SOURCES.md).
- **[unconfirmed]** marks a community rule of thumb, a vendor/blog claim, or something Roblox does
  not document. Treat those as leads to test, not as engine facts.
- Tier 1 = Roblox official docs, Roblox staff posts, Roblox org repos. Tier 2 = named practitioner
  repos and skill files. Tier 3 = community/vendor guidance. Most agent-config repos are Tier 2/3:
  useful patterns, not proof of what Roblox does.
- Our repo audit against these rules is in [PLAYBOOK_GAPS.md](PLAYBOOK_GAPS.md). The short,
  binding version for this repo is [AGENTS.md](../AGENTS.md).
- The 10 workflow rules adopted from the 2026-12 review are in
  [WORKFLOW_ADOPTIONS.md](WORKFLOW_ADOPTIONS.md); the source comparison is in
  [WORKFLOW_REVIEW.md](WORKFLOW_REVIEW.md). Domain procedures are in `.agents/skills/`.

## 1. Server authority and remotes

**SA-1 · The server owns every value; the client sends intent only.**
- Why: a client can fire any remote, at any time, with any argument. Currency, inventory, damage, cooldowns and ownership must live on the server.
- Source: [Roblox: client-server boundary](https://create.roblox.com/docs/scripting/security/client-server-boundary), [Roblox: remote events](https://create.roblox.com/docs/scripting/events/remote)

**SA-2 · Validate every remote argument on the server: type, range, finite number, ownership, state, rate; re-check after any yield, and prove each rejection with a test.**
- Why: type checks alone are not enough. Official docs show checking bounds and using `math.isfinite()` to reject `inf`/`NaN`, plus checking that the sender actually owns the thing being changed. A guard nobody tested is a hope: send wrong types, NaN, out-of-range values, unknown IDs and bursts in Lune tests (`.agents/skills/roblox-security-review/SKILL.md`).
- Source: [Roblox: client-server boundary](https://create.roblox.com/docs/scripting/security/client-server-boundary), [Roblox: Server Authority](https://create.roblox.com/docs/projects/server-authority), [Adam: AI Pitfalls - Networking and Security](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Networking%20and%20Security.md)

**SA-3 · Rate-limit everything a client can trigger: remotes, `Touched`, `ProximityPrompt`, `ClickDetector`; use a per-player token bucket and test an over-rate burst.**
- Why: exploiters can call handlers far faster than a player can. The documented ~500 requests/s per client per remote type is a throttle ceiling, not a safety target. Pick a real per-player limit and assert the server rejects the burst without changing state.
- Source: [Roblox: client-server boundary](https://create.roblox.com/docs/scripting/security/client-server-boundary), [Roblox: RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent), [Adam: AI Pitfalls - Networking and Security](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Networking%20and%20Security.md)

**SA-4 · Never let a remote pass an arbitrary instance path or reference for the server to delete or change.**
- Why: accepting a path, name or instance from the client turns any cleanup or lookup handler into an exploit tool. Send an ID and look it up in server-owned tables.
- Source: [Roblox: client-server boundary](https://create.roblox.com/docs/scripting/security/client-server-boundary)

**SA-5 · Never call `RemoteFunction:InvokeClient` from the server.**
- Why: a client can hang, error or disconnect and leave the server yielding forever. Use a `RemoteEvent` for one-way server-to-client messages.
- Source: [Roblox: remote events](https://create.roblox.com/docs/scripting/events/remote), [Roblox: RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction)

**SA-6 · Declare remotes in one place, name them by intent, and treat any remote that takes "damage(player, amount)" as a bug.**
- Why: one table of remotes makes review possible; intent-shaped remotes ("shoot(direction)") keep the decision on the server. A "god remote" that does whatever the client asks is an open door.
- Source: [agentkit AGENTS.roblox.md](https://github.com/agentkitco/agent-config-templates/blob/main/stack-starters/AGENTS.roblox.md), [DevForum: how safe are RemoteFunctions](https://devforum.roblox.com/t/how-safe-are-remotefunctions/63336) (community)

**SA-7 · Do not rely on secrecy or remote keys; neutralize harm server-side first, and never ban from client-side detections.**
- Why: clients can read and replay remotes. Obscurity does not validate anything. Roblox's guidance is to make the exploit worthless on the server and only then consider detection.
- Source: [Roblox: server-side detection](https://create.roblox.com/docs/scripting/security/server-side-detection)

**SA-8 · Physics ownership is a server decision: the server owns anchored parts and defaults, and only the server may call `SetNetworkOwner`.**
- Why: the engine gives unanchored parts near a player to that client's hardware. Exploiters can take network ownership of their own character, so movement that matters must be checked server-side.
- Source: [Roblox: network ownership](https://create.roblox.com/docs/physics/network-ownership), [Roblox: security tactics](https://create.roblox.com/docs/scripting/security/security-tactics)

**SA-9 · Re-validate state after every yield, and never yield between a check and the write that depends on it.**
- Why: a `task.wait`, DataStore call or remote round-trip can let the world change (player left, item sold, balance spent). Re-check after the yield or make the operation atomic.
- Source: [andrian-syh roblox-best-practices skill](https://github.com/andrian-syh/roblox-best-practices-skill/blob/main/roblox-best-practices/SKILL.md), [AntB08 starter CLAUDE.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md)

## 2. Data and persistence

**DB-1 · Use ProfileStore (or an equally strong session-locked wrapper) for player data. ProfileService is no longer supported.**
- Why: two servers loading and saving the same key overwrite each other and duplicate or erase items. ProfileStore loads, caches and session-locks a key on one server.
- Source: [MadStudioRoblox/ProfileStore](https://github.com/MadStudioRoblox/ProfileStore), [ProfileService (unsupported notice)](https://github.com/MadStudioRoblox/ProfileService)

**DB-2 · Session locking is the anti-dupe mechanism: never use `{Steal = true}` in production, and understand what happens when a lock is stale.**
- Why: `Steal` bypasses the lock that stops two servers touching one profile. Roblox's own docs describe writing the lock atomically inside `UpdateAsync()`; ProfileStore uses DataStore + MessagingService to resolve dead sessions.
- Source: [ProfileStore API](https://madstudioroblox.github.io/ProfileStore/api), [Roblox: player data and purchases](https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing)

**DB-3 · Write with `UpdateAsync`, wrap every web call in `pcall` with retry/backoff, save on `PlayerRemoving`, and flush on `BindToClose` (wait under 25 s).**
- Why: DataStores are fragile and rate-limited. A server shutdown without a flush loses the session; an unhandled error loses the save silently.
- Source: [agentkit AGENTS.roblox.md](https://github.com/agentkitco/agent-config-templates/blob/main/stack-starters/AGENTS.roblox.md), [hishambaoom security.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md)

**DB-4 · Version the save schema, write a migration for every rename/retype, and never change the DataStore name or key format without a migration plan.**
- Why: old saves must keep loading. A silent key change looks exactly like data loss to every existing player.
- Source: [agentkit AGENTS.roblox.md](https://github.com/agentkitco/agent-config-templates/blob/main/stack-starters/AGENTS.roblox.md), [AntB08 starter CLAUDE.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md)

**DB-5 · Sanitize every loaded save: fill defaults, clamp numbers, drop unknown keys and IDs, and never error on corrupt input.**
- Why: old, partial, malicious or corrupted records must become a valid profile, not a broken session or a crash loop.
- Source: [hishambaoom security.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md)

**DB-6 · When a load fails, do not play on defaults and overwrite the old save. Give a fresh session, refuse saves, and log the reason.**
- Why: a failed load is usually a lock conflict or an outage; writing defaults back destroys the real profile. ProfileStore's backoff exists for the same reason.
- Source: [hishambaoom security.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md), [ProfileStore: data use](https://madstudioroblox.github.io/ProfileStore/datause)

**DB-7 · Grant Robux purchases in one idempotent `ProcessReceipt` handler that records `PurchaseId` before it grants, reads live prices, and gates paid random items with `PolicyService` and visible odds.**
- Why: receipts retry; an unguarded handler pays twice. Hidden odds and policy-gated features are a compliance problem, not only a design problem.
- Source: [AntB08 master checklist](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/knowledge/00-master-checklist.md), [R3LCH roblox-dev-setup AGENTS.md](https://github.com/R3LCH/roblox-dev-setup/blob/main/AGENTS.md)

## 3. Performance, memory and streaming

**PF-1 · Budget to a phone baseline: Roblox staff (2024) recommend about 500,000 triangles and 500 draw calls in scene, under 1.3 GB client memory for 2 GB phones, and under 50 KB/s receive.**
- Why: these are the numbers given for 60 FPS on most phones without automatic quality reduction. They are staff recommendations, not engine limits.
- Source: [DevForum: real-world building and scripting optimization](https://devforum.roblox.com/t/real-world-building-and-scripting-optimization-for-roblox/3127146) (Roblox staff)

**PF-2 · Treat the docs' 1,000 draw calls / 1,000,000 triangles as a starting ceiling, then measure on your baseline device.**
- Why: the official example budget is a place to start, not a guarantee. Measure with the Render/Summary stats rather than guessing.
- Source: [Roblox: design for performance](https://create.roblox.com/docs/performance-optimization/design)

**PF-3 · Do not use part count as the only lag metric.**
- Why: draw calls, triangles and memory drive cost. Community part-count rules of thumb (about 15k–30k parts; under 15k–20k for low-end devices) are **unconfirmed** heuristics, not Roblox limits.
- Source: [DevForum: how many parts is too many](https://devforum.roblox.com/t/how-many-parts-is-too-many-when-is-geometry-optimization-overkill/1116692) (community, **unconfirmed**)

**PF-4 · Keep one mesh at or under 20,000 triangles (~65,535 vertices).**
- Why: Roblox imports over-limit meshes with automatic decimation; you lose the shape you designed and may not notice until it is in game.
- Source: [Roblox: mesh specifications](https://create.roblox.com/docs/art/modeling/specifications)

**PF-5 · Design for StreamingEnabled from the first line: recommended starting settings are min radius 64, target radius 1024, `ModelStreamingBehavior.Improved`, and `StreamOutBehavior.Opportunistic`.**
- Why: streaming is the main memory mitigation for larger worlds; `StreamingEnabled` itself is set on Workspace, not scriptable at runtime.
- Source: [Roblox: streaming techniques](https://create.roblox.com/docs/workspace/streaming/techniques), [Roblox: Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace)

**PF-6 · On the client, treat anything under Workspace as a handle that can disappear.**
- Why: streamed-out instances are parented to `nil`. Use `WaitForChild` with timeouts, check `IsDescendantOf(workspace)`, avoid deep `workspace.A.B.C` paths, and mark must-stay models Persistent.
- Source: [m4bwav roblox-agent AGENTS.md](https://github.com/m4bwav/roblox-agent/blob/main/AGENTS.md), [AntB08 master checklist](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/knowledge/00-master-checklist.md)

**PF-7 · Every connection has an owner and a teardown path. The engine never garbage-collects a live connection, and departed Player objects are not destroyed.**
- Why: reconnecting on every respawn stacks copies of the same handler; `Destroy()` does not disconnect your `RenderStepped`/`Heartbeat` callbacks. Leaks show up as growing `LuaHeap` and `InstanceCount`.
- Source: [Roblox: improve performance](https://create.roblox.com/docs/performance-optimization/improve), [DevForum: connections memory leak](https://devforum.roblox.com/t/connecting-events-without-disconnecting-them-is-probably-the-most-common-memory-leak-nobody-talks-about/4525277)

**PF-8 · No avoidable per-frame work: prefer signals over polling, keep `Heartbeat`/`RenderStepped` handlers cheap, and never leave an unthrottled `while` loop.**
- Why: per-frame allocations, `FindFirstChild` calls and duplicated loops in hot paths cost far more than the loop statements themselves. A `while ... task.wait()` is fine when you do not need every frame.
- Source: [Roblox: improve performance](https://create.roblox.com/docs/performance-optimization/improve), [DevForum: properly using RunService](https://devforum.roblox.com/t/properly-using-runservice-along-with-preventing-memory-leaks/1183703)

**PF-9 · ViewportFrames and WorldModels are expensive: create them only while shown, delete them when hidden, and do not nest GUI objects or expect shadows/effects inside them.**
- Why: a Roblox staff response confirmed each WorldModel adds overhead even when not rendered, and even a disabled ViewportFrame steps its WorldModel physics. The "20–40 ViewportFrames" guideline is **unconfirmed** community advice.
- Source: [Roblox: ViewportFrame](https://create.roblox.com/docs/reference/engine/classes/ViewportFrame), [DevForum: WorldModels too costly](https://devforum.roblox.com/t/worldmodels-too-costly-due-to-running-in-serial/3952084)

**PF-10 · Measure memory on the client, not only in Studio: watch `LuaHeap`, `InstanceCount`, `PlaceScriptMemory`, and the unexpected out-of-memory exit rate in analytics.**
- Why: sustained growth in heap or instance count is the leak signal; a steady unexpected-OOM rate is how leaks show up in production.
- Source: [Roblox: identify performance issues](https://create.roblox.com/docs/performance-optimization/identify), [Roblox: performance analytics](https://create.roblox.com/docs/production/analytics/performance)

**PF-11 · Preload only the assets the player needs first (loading screen, starting area, key menu art) with `ContentProvider:PreloadAsync`; never preload the whole Workspace.**
- Why: over-preloading is a documented anti-pattern that significantly increases load time. `SurfaceAppearance` and `MaterialVariant` are unsupported by `PreloadAsync`, and `RequestQueueSize` is not a progress bar.
- Source: [Roblox: ContentProvider](https://create.roblox.com/docs/reference/engine/classes/ContentProvider), [Roblox: improve performance](https://create.roblox.com/docs/performance-optimization/improve)

**PF-12 · Put the loading screen in `ReplicatedFirst` and let the player skip it.**
- Why: `ReplicatedFirst` replicates before anything else, so the screen can show while the rest loads. Loading screens are a good place to preload the essential starting assets.
- Source: [Roblox: loading screens](https://create.roblox.com/docs/players/loading-screens)

## 4. Mobile-first UI

**UI-1 · Design for the phone first, then scale up.**
- Why: the phone has the least screen space and the most input constraints. Roblox staff advice is to design for mobile first when mobile is supported; a layout that works on a monitor can be unusable on a small phone.
- Source: [DevForum: designing UI tips and best practices](https://devforum.roblox.com/t/designing-ui-tips-and-best-practices/3074034) (Roblox staff)

**UI-2 · Use Scale, `AnchorPoint`, `UIAspectRatioConstraint`, `UISizeConstraint` and layouts instead of pixel offset math.**
- Why: offset is pixels; the same offset gives unexpected results across screens. Scale is a percentage of the parent, and constraints keep shapes and text stable.
- Source: [DevForum: designing UI tips and best practices](https://devforum.roblox.com/t/designing-ui-tips-and-best-practices/3074034), [Roblox: size modifiers](https://create.roblox.com/docs/ui/size-modifiers)

**UI-3 · Respect safe areas and reserved zones: keep controls out of the bottom-left/bottom-right thumb areas and clear of `CoreUISafeInsets`.**
- Why: mobile default controls cover those corners, and notches cut into the screen. `ScreenGui.ScreenInsets` defaults to `CoreUISafeInsets`; `DeviceSafeInsets` reclaims space only when you handle it.
- Source: [Roblox: position and size](https://create.roblox.com/docs/ui/position-and-size), [Roblox: create HUD meters](https://create.roblox.com/docs/tutorials/use-case-tutorials/ui/create-hud-meters)

**UI-4 · Make touch targets at least 44 px after scaling, with text readable at phone size.**
- Why: small buttons and 8–10 pt labels fail on real phones. This 44 px figure is a practitioner rule repeated in several Roblox starter configs — **unconfirmed** as an official number, but a good floor.
- Source: [AntB08 starter CLAUDE.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md) (**unconfirmed**), [Roblox: adaptive design](https://create.roblox.com/docs/production/publishing/adaptive-design)

**UI-5 · Every action must work with touch, mouse/keyboard and gamepad, be focusable, and reflow on narrow screens.**
- Why: Roblox publishes across devices. A control you can only click is a control half the players cannot use; focus and selection must be reachable with a D-pad.
- Source: [Roblox: adaptive design](https://create.roblox.com/docs/production/publishing/adaptive-design), [Roblox: cross-platform](https://create.roblox.com/docs/projects/cross-platform)

**UI-6 · Build UI from native, editable GUI instances, not flattened images of menus.**
- Why: screenshots do not scale, localize, accept focus, or let a designer fix a label. Native instances also keep text crisp and layout-testable.
- Source: [AntB08 starter CLAUDE.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md), [105hua AGENTS.md](https://github.com/105hua/roblox-ai-development-workflow/blob/main/AGENTS.md)

**UI-7 · Use `GuiButton.Activated` (works across input types), test in the Device Emulator, and check on a real phone.**
- Why: `MouseButton1Click` misses touch and gamepad; emulator tests catch safe-area and overflow bugs, but only real hardware catches tap size and gesture conflicts.
- Source: [nonlooped roblox-user-interfaces](https://github.com/nonlooped/roblox-suite/blob/main/roblox-user-interfaces/SKILL.md), [Roblox: device simulator](https://create.roblox.com/docs/studio/device-simulator), [Roblox: test on hardware](https://create.roblox.com/docs/performance-optimization/test-on-hardware)

**UI-8 · Honor `ReducedMotionEnabled` and text-size preferences; wrap long text and set explicit bounds.**
- Why: accessibility settings exist on Roblox; ignoring them breaks players who need them. `TextScaled` without wrapping shrink-clips or overflows.
- Source: [nonlooped roblox-animation skill](https://github.com/nonlooped/roblox-suite/blob/main/roblox-animation/SKILL.md), [Roblox: adaptive design](https://create.roblox.com/docs/production/publishing/adaptive-design)

**UI-9 · Drive the mockup, the builder and the shipped UI from one resolved spec/theme, and give every palette color a role.**
- Why: a hand-drawn mockup drifts from what ships. One spec is rendered to a mockup and a Luau builder from the same data, so the picture you approve is the tree that ships; the theme keeps hex codes, sizes and states consistent. Roblox's own art-style lesson is that a palette color should carry a message or role. Follow `.agents/skills/roblox-ui-spec/SKILL.md`.
- Source: [SyphoDev roblox-ui skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-ui/SKILL.md) (community), [Roblox: choose an art style](https://create.roblox.com/docs/tutorials/curriculums/user-interface-design/choose-an-art-style), [Adam UI FAQ](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20How%20Do%20I%20Make%20UI%20That%20Does%20Not%20Look%20AI-Made.md) (notes CC BY-NC 4.0, idea only)

**UI-10 · Gate every screen at phone and desktop sizes with numbers, not eyeballs: 390×844, 320×568, 1024×768 and 1920×1080 (add 844×390 and 667×375 when the spec allows landscape); drawn text ≥ 12 px (never shrunk under 55% of design size or 11 pt), taps ≥ 44 px, gaps ≥ 8 px, zero overlaps or off-screen rects, one `UIScale` per canvas, safe insets kept, and portrait locked unless the spec designs for it.**
- Why: AI-written UI fails in the same places: text shrinks to unreadable, labels overlap, buttons fall off the screen or sit under the thumb zone. Measure the resolved rectangles before building (`.agents/skills/roblox-ui-spec/SKILL.md`); check layout again on a real phone.
- Source: [SyphoDev roblox-ui skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-ui/SKILL.md) (community), [Adam: AI Pitfalls - UI and Input](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20UI%20and%20Input.md)

**UI-11 · Move dynamic text with a wired placeholder like `<unbound>`, never `--`, `0` or an empty label; fail the check when a sentinel label is not reached by client code.**
- Why: fake numbers in a mockup hide a missing data path, and a label that is never bound ships as `--` in game. A sentinel that the build proves is overwritten cannot leak.
- Source: [SyphoDev roblox-ui skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-ui/SKILL.md) (community), [Adam: AI Pitfalls - UI and Input](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20UI%20and%20Input.md)

## 5. Art, animation and content

**ART-1 · Reference sheet first: no model, animation, prop or screen starts before an approved sheet with front, side, back and 3/4 views, a silhouette test, palette hex codes, exact sizes in studs, and a do/don't list.**
- Why: it makes the cheap checkpoint before the expensive one. Turnaround sheets, silhouette readability, annotations with hex/palette and role, and explicit do's/don'ts are standard character-art and art-brief practice; this is a **team rule**, not an official Roblox requirement. Community proof-first skill workflows use the same gate.
- Source: [Adobe: character design sheet](https://www.adobe.com/uk/products/firefly/discover/character-design-sheet.html), [Game Developer: crafting the perfect game art brief](https://www.gamedeveloper.com/design/crafting-the-perfect-game-art-brief), [Roblox: develop polished assets](https://create.roblox.com/docs/tutorials/curriculums/environmental-art/develop-polished-assets) (**team rule**)

**ART-2 · Greybox first with real character scale, then polish.**
- Why: a layout that is not fun with plain parts will not be saved by art. Roblox's environment-art curriculum puts greyboxing before polished assets.
- Source: [Roblox: greybox your environment](https://create.roblox.com/docs/tutorials/curriculums/environmental-art/greybox-your-environment)

**ART-3 · Fix the stud scale before modeling: DCC units import 1:1 as studs (1 stud is about 28 cm), and a shared grid keeps a kit consistent.**
- Why: a model built in meters arrives 100× too big or too small, and every join needs fixing. Blender must be configured in studs to survive import.
- Source: [Roblox: building architecture](https://create.roblox.com/docs/resources/beyond-the-dark/building-architecture), [Roblox: Blender](https://create.roblox.com/docs/art/blender)

**ART-4 · Generate rigs from one checked spec and verify them with a script; do not hand-place R15 parts.**
- Why: R15 needs the right part names, 15 joints and canonical C0/C1 values. In this repo `blender/r15_spec.py` is the single source and `tools/unitpipe/check_r15.mjs` verifies all 61 models in `verify.sh`.
- Source: [Roblox: character body specifications](https://create.roblox.com/docs/avatar/character-bodies/specifications), [repo: blender/r15_spec.py](../blender/r15_spec.py), [repo: devtools/README-cloud.md](../devtools/README-cloud.md)

**ART-5 · Load animations through `Animator:LoadAnimation`, never the deprecated `Humanoid:LoadAnimation`.**
- Why: the deprecated method on a client before the server's Animator exists can create a client-only Animator and break replication. The Animator must be in the DataModel before loading.
- Source: [Roblox: Humanoid](https://create.roblox.com/docs/reference/engine/classes/Humanoid), [DevForum: deprecating LoadAnimation](https://devforum.roblox.com/t/deprecating-loadanimation-on-humanoid-and-animationcontroller/857129)

**ART-6 · Cache loaded tracks, set explicit `AnimationPriority`, and time gameplay events with keyframe markers instead of `task.wait`.**
- Why: repeated `LoadAnimation` calls waste memory and hit active-track limits; hard-coded waits drift with animation speed. Tracks on a client-owned character's Animator replicate; server-owned NPCs play on the server Animator.
- Source: [nonlooped roblox-animation skill](https://github.com/nonlooped/roblox-suite/blob/main/roblox-animation/SKILL.md), [Roblox: Animator](https://create.roblox.com/docs/reference/engine/classes/Animator)

**ART-7 · Author animation as data, render a contact sheet, and look at it against the reference; 30 FPS and roughly 0.3–0.7 s for combat moves.**
- Why: numeric probes can pass while the render shows the rig's rest pose. The timing numbers are **unconfirmed** community guidance from a published skill, useful as a starting point.
- Source: [SyphoDev roblox-animation skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-animation/SKILL.md) (community, **unconfirmed**)

**ART-8 · Audio: use only assets you own or are licensed, loop instrumental music, and keep SFX non-vocal; check approval state and fall back cleanly if a sound fails.**
- Why: uploads go through moderation and can fail; a missing sound must never break gameplay. The starter configs also ban vocals/choir in music loops.
- Source: [AntB08 starter CLAUDE.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md), [repo: hatch/README.md](../hatch/README.md)

**ART-9 · Original work only; real manhwa titles stay plain text and no cover art is used.**
- Why: storing a title as text (card name, zone name, wiki) avoids reproducing covers, characters or logos owned by rights holders. This is a project rule and good IP hygiene; the repo already states it on the store page.
- Source: [AntB08 master checklist](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/knowledge/00-master-checklist.md), [R3LCH roblox-dev-setup AGENTS.md](https://github.com/R3LCH/roblox-dev-setup/blob/main/AGENTS.md), [repo: docs/STORE_PAGE.md](STORE_PAGE.md)

**ART-10 · Scan every imported model for backdoors before it enters the place: `require(<number>)`, `loadstring`, `getfenv`, unknown HTTP hosts, obfuscated strings.**
- Why: free models and inserted assets can carry scripts. Never run `require` or `loadstring` on code you have not read.
- Source: [hishambaoom security.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md), [m4bwav roblox-agent AGENTS.md](https://github.com/m4bwav/roblox-agent/blob/main/AGENTS.md)

**ART-11 · Prove a map before dressing it: run a headless reachability check from movement numbers and raycasts (not PathfindingService), require the spawn grounded, the intended route reachable, and no softlock or unintended exit; report DEFINITE / MAYBE / NO.**
- Why: AI-written maps look open but block the player, leak them out of bounds, or hide one-way drops. PathfindingService is a runtime NPC tool, not a proof: its navmesh is unreliable to rebuild headless and it mislabels walls and doorways. Build greybox first, prove it, then dress it; see `.agents/skills/roblox-map-proof/SKILL.md`.
- Source: [SyphoDev roblox-map skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-map/SKILL.md) (community), [Adam: Why Do My AI Maps Look Bad](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20Why%20Do%20My%20AI%20Maps%20Look%20Bad.md) (notes CC BY-NC 4.0, idea only), [Roblox: greybox your environment](https://create.roblox.com/docs/tutorials/curriculums/environmental-art/greybox-your-environment)

## 6. Analytics, retention and onboarding

**GR-1 · Measure D1 retention and session time first; D7/D30 tell you about long-term progress. No official numeric benchmark targets are published.**
- Why: retention is the share of players who return after 1/7/30 days. Roblox says low D1 usually means weak onboarding or fun arriving too late. Any "aim for X% D1" number you see is **unconfirmed**.
- Source: [Roblox: retention](https://create.roblox.com/docs/production/analytics/retention), [Roblox: analytics get started](https://create.roblox.com/docs/production/analytics/get-started)

**GR-2 · Reach the fun fast: brief, contextual onboarding, fun inside the first five minutes, no long tutorial.**
- Why: Roblox's onboarding and engagement guidance is to teach the essentials just in time and get players into the core loop. A starter item or currency is a common shortcut.
- Source: [Roblox: onboarding](https://create.roblox.com/docs/production/game-design/onboarding), [Roblox: engagement](https://create.roblox.com/docs/production/analytics/engagement)

**GR-3 · Track the onboarding funnel as server-side one-time funnel events; events only send from the server in a published game.**
- Why: funnel steps show where new players drop out, which a single D1 number cannot. Client-side and Studio events do not count.
- Source: [Roblox: funnel events](https://create.roblox.com/docs/production/analytics/funnel-events)

**GR-4 · Add one analytics wrapper and an error reporter, and plan events for onboarding, economy and progression before launch.**
- Why: ad-hoc events become inconsistent and unreviewable. A wrapper keeps event names and payloads in one place.
- Source: [AntB08 master checklist](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/knowledge/00-master-checklist.md), [Roblox: analytics dashboard](https://create.roblox.com/docs/production/analytics/analytics-dashboard)

**GR-5 · Change one thing at a time and A/B test onboarding steps with Experiments.**
- Why: Roblox's onboarding guidance recommends measuring causal impact on completion and D1 instead of guessing from a hunch.
- Source: [Roblox: onboarding](https://create.roblox.com/docs/production/game-design/onboarding)

## 7. Agent workflow: keep the agent from making a mess

**AG-1 · Keep a short, concrete `AGENTS.md` at the repo root: layout, real commands, do-not rules, and what "done" means.**
- Why: `AGENTS.md` is the "README for agents" and is read by Codex, Copilot, Cursor and Claude Code. Claude Code's guide targets under 200 lines; Codex says keep it small and add rules after repeated mistakes.
- Source: [agents.md](https://agents.md/), [Codex best practices](https://developers.openai.com/codex/learn/best-practices), [Claude Code memory](https://code.claude.com/docs/en/memory)

**AG-2 · One owner per file. Give parallel agents disjoint file sets, and list shared files nobody may edit.**
- Why: two agents editing the same file overwrite each other. Roblox's own Rojo guide says to agree who owns each area and gives terrain one owner; Script Sync warns that two people syncing one script overwrite each other.
- Source: [Claude Code agent teams](https://code.claude.com/docs/en/agent-teams), [Roblox: fully managed Rojo](https://create.roblox.com/docs/projects/rojo/fully-managed), [Roblox: Script Sync](https://create.roblox.com/docs/scripting/sync)

**AG-3 · Make tasks small: self-contained units with a clear deliverable, about 5–6 tasks per teammate, never two owners on a hot file.**
- Why: small tasks are easy to verify, review and merge; large tasks hide mistakes until the end.
- Source: [Claude Code agent teams](https://code.claude.com/docs/en/agent-teams)

**AG-4 · Write the plan in the repo; if implementation departs from the plan, update the plan in the same commit.**
- Why: the plan becomes the review checklist and the next session's memory. Spec-driven workflows keep the plan, tasks and decisions next to the code.
- Source: [Claude Academy: plan mode](https://academy.claude.com/courses/ai-native-sdlc-playbook/plan-mode), [github/spec-kit](https://github.com/github/spec-kit)

**AG-5 · Give the agent a pass/fail check before it says done. A skipped check is reported as skipped, never as passed.**
- Why: agents stop when work "looks done"; a command that fails closes the loop. This is the single most useful line in an agent config.
- Source: [Claude Code best practices](https://code.claude.com/docs/en/best-practices), [m4bwav AGENTS snippet](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-workflow/references/AGENTS-snippet.md)

**AG-6 · Keep context short: load only the references the task needs, retrieve just in time, and return short summaries from subagents.**
- Why: preloading every document dilutes the instructions that matter and costs tokens. Skill routers that load one reference at a time are the documented pattern.
- Source: [Anthropic: effective context engineering](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents), [R3LCH roblox-dev-setup AGENTS.md](https://github.com/R3LCH/roblox-dev-setup/blob/main/AGENTS.md)

**AG-7 · Docs over recall: fetch current API docs, check the deprecated list before using an unfamiliar API, and never guess.**
- Why: model training data lags the engine; Roblox ships deprecations and new APIs continuously. One deprecated call can silently break replication. Roblox publishes `llms.txt` and Markdown page versions for agents.
- Source: [m4bwav roblox-agent AGENTS.md](https://github.com/m4bwav/roblox-agent/blob/main/AGENTS.md), [Roblox: deprecated APIs](https://create.roblox.com/docs/reference/engine/deprecated), [Roblox docs for agents (llms.txt)](https://create.roblox.com/docs/llms.txt)

**AG-8 · Pin the toolchain (Rokkit/rokit.toml, selene, StyLua) and record which model or tool version made a change; do not claim model pinning where the tool does not offer it.**
- Why: unpinned tools change behavior between runs. Agent configs pin tool versions; Codex and Claude Code accept explicit model IDs. Roblox Studio Assistant model pinning is **unconfirmed** (not documented).
- Source: [agentkit AGENTS.roblox.md](https://github.com/agentkitco/agent-config-templates/blob/main/stack-starters/AGENTS.roblox.md), [Claude Code model config](https://code.claude.com/docs/en/model-config)

**AG-9 · One source of truth per script: edit on disk or in the place, never both. In this repo the place owner is the only writer of `Place1.rbxl`.**
- Why: two writers wipe each other out — Studio edits get overwritten by the next build, and two apply scripts on the same binary conflict.
- Source: [m4bwav AGENTS snippet](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-workflow/references/AGENTS-snippet.md), [hishambaoom SKILL.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/SKILL.md)

**AG-10 · One publisher at a time, and no publish without an explicit yes and a green verify.**
- Why: two simultaneous publishes race and one overwrites the other. A published version is a live change to every player.
- Source: [m4bwav roblox-agent AGENTS.md](https://github.com/m4bwav/roblox-agent/blob/main/AGENTS.md), [repo: devtools/publish.mjs](../devtools/publish.mjs)

**AG-11 · When a chat cannot push, sync through a helper branch and a temporary workflow: whitelist changed paths, remove the workflow, merge into `main` with retry, delete the branch.**
- Why: it gives a reviewable commit path without direct push rights, and the whitelist stops a docs task from carrying unrelated binary or secret changes.
- Source: [repo: helper-branch workflow commit a35b130](https://github.com/Azmk1/steal_a_manwah/commit/a35b130)

**AG-12 · Keep secrets in env/project secrets only; never hardcode, print, log or commit them, and never add `.env`. In public repos, never reference internal content (tickets, internal docs, hosts, unreleased features).**
- Why: a leaked Roblox Open Cloud key can upload or overwrite assets; Roblox's own public-repo AGENTS.md bans internal references in code, comments, commits and PRs. Agent configs and `.gitignore` both exist to stop this.
- Source: [agentkit AGENTS.roblox.md](https://github.com/agentkitco/agent-config-templates/blob/main/stack-starters/AGENTS.roblox.md), [R3LCH roblox-dev-setup AGENTS.md](https://github.com/R3LCH/roblox-dev-setup/blob/main/AGENTS.md), [Roblox/jest-roblox AGENTS.md](https://github.com/Roblox/jest-roblox/blob/master/AGENTS.md), [repo: .gitignore](../.gitignore)

**AG-13 · Commit style: one coherent change per commit, short imperative subject lines; Conventional Commits is a good default when the repo has no style.**
- Why: history is how the next agent and reviewer understand what changed and why. This repo already uses plain imperative subjects and `[skip ci]` on sync-bot commits.
- Source: [Conventional Commits](https://www.conventionalcommits.org/), [repo commits](https://github.com/Azmk1/steal_a_manwah/commits/main)

**AG-14 · Route work through short skill files: read the matching `SKILL.md` first, and load only the reference files it names for the task.**
- Why: one file per domain with an index beats one giant prompt. Roblox's own Assistant skills are Markdown files with a name and description used for matching.
- Source: [Roblox: Assistant skills](https://create.roblox.com/docs/assistant/skills), [R3LCH roblox-dev-setup AGENTS.md](https://github.com/R3LCH/roblox-dev-setup/blob/main/AGENTS.md)

**AG-15 · Name the verification rung reached and list what is not verified: every report says Changed / Verified (with the check and how) / Not verified / Risks / Revert. Label Studio-only or untested work "not tested in Studio".**
- Why: a passing headless check is not a playtest, and "done" without a rung hides which evidence exists. Naming the rung and the exact manual check keeps an untested claim from turning into a false one. Report template in `.agents/skills/roblox-change-lanes/SKILL.md`.
- Source: [Adam: Prompting and Verifying AI Output](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/Prompting%20and%20Verifying%20AI%20Output.md), [hishambaoom testing.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md), [R3LCH roblox-dev-setup AGENTS.md](https://github.com/R3LCH/roblox-dev-setup/blob/main/AGENTS.md), [105hua AGENTS.md](https://github.com/105hua/roblox-ai-development-workflow/blob/main/AGENTS.md)

**AG-16 · Use two lanes: FAST (typo, copy, layout fit, one tunable value) and GAMEPLAY (anything that changes logic, saves, money, remotes, permissions or a new system). When unsure, use GAMEPLAY. A verifier who did not write the change checks every GAMEPLAY change and every publish.**
- Why: a heavy process on a one-line fix wastes the owner's time, and a light process on a save or remote change ships bugs. An independent reviewer reads the task and the diff, not the author's summary, so it is not anchored on the same mistake. See `.agents/skills/roblox-change-lanes/SKILL.md`.
- Source: [hishambaoom workflow.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md), [hishambaoom subagents.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/subagents.md), [Adam: Agent Review Loops and Guardrails in Practice](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Review%20Loops%20and%20Guardrails%20in%20Practice.md)

**AG-17 · Make every place patch an idempotent program: explicit input and output place, anchor edits that error if the anchor is missing or found twice, stored old values, marker attributes, and a second run that makes zero changes.**
- Why: apply scripts run on a binary that cannot be diffed. Anchored checks stop a patch from silently corrupting a changed script, and a no-op second run proves it is safe to re-run and safe to resume. Contract in `.agents/skills/roblox-change-lanes/SKILL.md`.
- Source: [Adam: Pipeline Design Principles](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Pipeline%20Design%20Principles.md), [hishambaoom workflow.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md), [repo: devtools/r15/apply_r15.luau](../devtools/r15/apply_r15.luau)

**AG-18 · Start a session by reading the current state; end it with a short handoff: Works (verified, how), In progress, Broken/risky, dated Decisions, Open questions, Do not touch, and the next concrete step. Only the place owner edits the shared state file.**
- Why: parallel chats and new sessions lose the reason behind decisions and repeat broken attempts. A short state file (under 150 lines) plus a resume check gives the next agent a correct starting point; dated decisions say why, not only what. Template in `.agents/skills/roblox-change-lanes/SKILL.md`.
- Source: [Adam: Agent Handoff Notes](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Handoff%20Notes%20-%20Project%20State%20and%20Resume%20Templates.md), [hishambaoom project-state-template.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/project-state-template.md)

**AG-19 · Treat the asset ledger as the product: every upload writes an id map per item (asset id, file hash, type, moderation state, previous id), skips unchanged files by hash, uploads to group `5809182`, and records owner, licence and credit line; stop if an asset needs credit we cannot give. Stage as Saved before live.**
- Why: uploads cost Robux, can fail moderation, and cannot be undone. A per-item ledger makes a retry skip what already succeeded, turns moderation failures into data, and keeps licence proof next to every id. One key per purpose; no key in a file.
- Source: [Adam: Asset Upload Automation with Open Cloud](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Asset%20Upload%20Automation%20with%20Open%20Cloud.md), [105hua AGENTS.md](https://github.com/105hua/roblox-ai-development-workflow/blob/main/AGENTS.md), [m4bwav roblox-agent-cloud skill](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-cloud/SKILL.md)

**AG-20 · Release from a change list with honest statuses: `headless-verified, not playtested in Studio`, `playtested in Studio`, `ready to publish` or `not done`; state what ships, stage with `node publish.mjs --saved`, publish live only on explicit yes, and write down the rollback trigger and kill switch before go-live.**
- Why: "tested" without naming the rung hides a missed playtest, and a release without a rollback decision turns a small bug into a long outage. Roblox keeps old servers on the old version for a while, so the first minutes need a watch window and a clear stop signal.
- Source: [Adam: Build Test and Release Pipeline](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Build%20Test%20and%20Release%20Pipeline.md), [hishambaoom publishing-open-cloud.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/publishing-open-cloud.md), [m4bwav roblox-agent-cloud skill](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-cloud/SKILL.md), [repo: devtools/publish.mjs](../devtools/publish.mjs)

**AG-21 · Put each rule in the strongest layer that can express it, and turn every repeated mistake into a gate plus a negative test that fails on the bad input; if a tool or host blocks an action, stop and report.**
- Why: a rule in a prompt is a suggestion, a check in the gate is enforcement. Permissions and required checks beat review, review beats instructions. A gate without a negative test can pass by doing nothing.
- Source: [Adam: Agent Review Loops and Guardrails in Practice](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Review%20Loops%20and%20Guardrails%20in%20Practice.md), [hishambaoom testing.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md), [repo: devtools/tests/gate_negative_test.mjs](../devtools/tests/gate_negative_test.mjs)

## 8. Testing and verification without Studio

**TS-1 · Use the verification ladder and stop where your tools stop: R0 read → R1 compiles → R2 lint/types/scans → R3 place loads → R4 Lune unit/probe → R5 place assertions → R6 real playtest → R7 multi-client/test universe → R8 live telemetry. Say which rung you reached.**
- Why: each rung proves more and costs more. Lune, Selene, StyLua and luau-lsp cover the lower rungs headless; Jest-Roblox runs in Studio and via OCALE (Open Cloud Luau Execution) in CI; only a playtest proves feel and rendering. Logging what breaks only live closes the last rung.
- Source: [Adam: Prompting and Verifying AI Output](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/Prompting%20and%20Verifying%20AI%20Output.md), [m4bwav roblox-agent](https://github.com/m4bwav/roblox-agent), [Roblox/jest-roblox](https://github.com/Roblox/jest-roblox), [Roblox: Luau execution](https://create.roblox.com/docs/cloud/reference/features/luau-execution)

**TS-2 · Put game numbers in plain ModuleScripts with no Roblox APIs so Lune/Jest can load them; mock DataStores and never point tests at live player data.**
- Why: pure modules are testable without Studio and without risk. MockDataStoreService exists for offline DataStore tests.
- Source: [agentkit AGENTS.roblox.md](https://github.com/agentkitco/agent-config-templates/blob/main/stack-starters/AGENTS.roblox.md), [MockDataStoreService](https://github.com/buildthomas/MockDataStoreService)

**TS-3 · A new regression test must fail on the old code and pass on the new code; assert owner-decided numbers with the decision in a comment.**
- Why: a test that passes before the fix proves nothing, and a bare magic number gets "fixed" by the next agent.
- Source: [hishambaoom testing.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md)

**TS-4 · Know what headless tests cannot prove: rendering, Instance GC, physics ownership, real device input, purchases, DataStore throttling. Only a playtest is "verified".**
- Why: claims that are untested in those areas are guesses. AntB08 puts it plainly: verify by playing; syntax checks and self-written tests do not prove a game is fun or looks good.
- Source: [hishambaoom testing.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md), [AntB08 master checklist](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/knowledge/00-master-checklist.md)

**TS-5 · Tool map: Lune (headless Luau + place files), Selene (linter), StyLua (formatter), luau-lsp (types/sourcemaps), Rojo (build/sync), Jest-Roblox + OCALE (engine tests in CI).**
- Why: these are the tools that make a Studio-free workflow real. Each checks a different class of error; none replaces the others.
- Source: [lune-org/lune](https://github.com/lune-org/lune), [Kampfkarren/selene](https://github.com/Kampfkarren/selene), [JohnnyMorganz/StyLua](https://github.com/JohnnyMorganz/StyLua), [JohnnyMorganz/luau-lsp](https://github.com/JohnnyMorganz/luau-lsp), [Roblox: Rojo](https://create.roblox.com/docs/projects/rojo)

**TS-6 · Configure Selene with `std = "roblox"`; in CI pin the Roblox standard library for reproducible lint results.**
- Why: Selene's Roblox std updates automatically every few hours; pinning stops a linter update from turning a green build red.
- Source: [Selene: Roblox standard library](https://kampfkarren.github.io/selene/roblox.html)

**TS-7 · Report skipped checks as skipped and stale artifacts as stale; a screenshot or export taken before the change proves nothing about the change.**
- Why: the failure mode is a green result from an old artifact. Re-export, re-run, and state what actually ran.
- Source: [hishambaoom SKILL.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/SKILL.md), [105hua AGENTS.md](https://github.com/105hua/roblox-ai-development-workflow/blob/main/AGENTS.md)

**TS-8 · Test the dark side of every remote and save change: wrong type, NaN/inf, negative or huge value, unknown ID, over-rate burst, two fast calls, leave mid-action, rejoin with prompt open, receipt replay, save load failure. Assert the server rejects with no state change.**
- Why: the normal path is the easy part; exploits and dupes live in the rejected inputs, the races and the failed loads. Use the checklist in `.agents/skills/roblox-security-review/SKILL.md`.
- Source: [Adam: AI Pitfalls - Networking and Security](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Networking%20and%20Security.md), [Adam: AI Pitfalls - Data and Monetization](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Data%20and%20Monetization.md), [hishambaoom security.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md), [AntB08 starter CLAUDE.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md)

## 9. Known traps in AI-written Roblox code

| Trap | What goes wrong | Rule |
| --- | --- | --- |
| `Humanoid:LoadAnimation` | Deprecated; can create a client-only Animator and break replication. Use `Animator:LoadAnimation`. | [ART-5](ROBLOX_PLAYBOOK.md#5-art-animation-and-content), [Humanoid docs](https://create.roblox.com/docs/reference/engine/classes/Humanoid) |
| "Unpinned" remotes | Not a standard Roblox term. Here it means remotes with no server-side validation or that accept arbitrary instance refs; client checks/keys protect nothing. | [SA-2](https://create.roblox.com/docs/scripting/security/client-server-boundary), [SA-4](https://create.roblox.com/docs/scripting/security/client-server-boundary) |
| Trusting client values | Client sends position, price, damage or ID; server grants value from it. Validate and recompute on the server. | [SA-1](https://create.roblox.com/docs/scripting/security/client-server-boundary) |
| `RemoteFunction:InvokeClient` | Server can hang forever or error when the client misbehaves. | [SA-5](https://create.roblox.com/docs/scripting/events/remote) |
| Connection leaks | `Heartbeat`/`CharacterAdded`/attribute connections reconnect every respawn or are never disconnected; Player objects are not destroyed. | [PF-7](https://create.roblox.com/docs/performance-optimization/improve), [RunService leak thread](https://devforum.roblox.com/t/properly-using-runservice-along-with-preventing-memory-leaks/1183703) |
| Unbounded loops and per-frame work | `while true do end` hangs the thread; polling `FindFirstChild` or creating instances every frame burns CPU and memory. | [PF-8](https://create.roblox.com/docs/performance-optimization/improve) |
| ViewportFrame limits | No shadows/post-processing; unsupported nested GUI; WorldModels cost memory and step physics even when hidden. | [PF-9](https://create.roblox.com/docs/reference/engine/classes/ViewportFrame) |
| Wrong physics ownership | Server assumes it simulates a player's unanchored parts; anchor or call `SetNetworkOwner` on the server only. | [SA-8](https://create.roblox.com/docs/physics/network-ownership) |
| Mobile layout bugs | Offset sizing, controls under thumbsticks/cutouts, text too small, no gamepad support. | [UI-2](https://devforum.roblox.com/t/designing-ui-tips-and-best-practices/3074034), [UI-3](https://create.roblox.com/docs/ui/position-and-size) |
| `ProfileService` or raw `SetAsync` | Unsupported library or lost updates from two servers. Use ProfileStore (or a session lock) and `UpdateAsync`. | [DB-1](https://github.com/MadStudioRoblox/ProfileStore), [DB-3](https://github.com/agentkitco/agent-config-templates/blob/main/stack-starters/AGENTS.roblox.md) |
| `wait`/`spawn`/`delay` | Deprecated globals; use `task.wait`, `task.spawn`, `task.delay`. Also replace `BodyVelocity` and `SetPrimaryPartCFrame`. | [m4bwav AGENTS.md](https://github.com/m4bwav/roblox-agent/blob/main/AGENTS.md), [deprecated list](https://create.roblox.com/docs/reference/engine/deprecated) |
| Two writers on one file | Studio/Script Sync and disk edits overwrite each other; two apply scripts on one place conflict. | [AG-9](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/SKILL.md), [Script Sync](https://create.roblox.com/docs/scripting/sync) |
| Backdoored free models | Hidden `require(<number>)`, `loadstring`, `getfenv` or unknown HTTP calls in inserted assets. | [ART-10](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md) |
| Preloading everything | Preloading the whole Workspace slows loading; many assets warm only the disk cache. | [PF-11](https://create.roblox.com/docs/reference/engine/classes/ContentProvider) |

## 10. Definition of done (any change)

- [ ] The change is small, in one owner's files, with no unrelated edits.
- [ ] New or edited Luau files pass Selene and StyLua, start with `--!strict`, and use current APIs (check the deprecated list).
- [ ] New server behaviour validates type, range, finite value, ownership, state and rate; no `InvokeClient`.
- [ ] Data changes use `UpdateAsync` + session lock, sanitize on load, and have a test.
- [ ] A new regression test failed before the change and passes after it; the full verify command passes.
- [ ] No secrets, `.env`, keys or another chat's files are in the diff.
- [ ] The report names the verification rung reached, the independent verifier (for GAMEPLAY), and every item not verified with the exact next step ("not tested in Studio" for anything Studio-only).
- [ ] Remote or save changes include rejection tests; UI changes include the spec layout gate output; map changes include the reachability proof.
- [ ] Visual/UI work: phone layout gates passed (844×390, 667×375); a real-phone look and touch check is listed as manual.
- [ ] Docs updated: `docs/CHANGELOG.md` for player-visible changes, `devtools/README-cloud.md` for new apply steps, reference sheet before new art/screens.
- [ ] For a publish: owner's explicit yes, one publisher, `OVERALL: PASS`, a change list with honest statuses, Saved staged first with `node publish.mjs --saved`, then live with `node publish.mjs`; record the version, watch window and rollback trigger.

## 11. Using this playbook in Steal a Manhwa Pack

- The binding repo rules and exact commands are in [AGENTS.md](../AGENTS.md); this file explains why.
- `Place1.rbxl` has one owner at a time. The current owner is the only chat that edits, applies to, or publishes it; read-only checks (`inspect_place.py`, `extract_scripts.luau`) are safe.
- Headless verify is `cd devtools && ./verify.sh` (Windows: `verify.cmd`). Run `lune run extract_scripts.luau` first after any place script change.
- Real manhwa titles stay plain text; no cover art. Card art is wordless and original. Reference sheet first for every new model or screen.
- Domain procedures are in `.agents/skills/`: `roblox-change-lanes`, `roblox-ui-spec`, `roblox-map-proof`, `roblox-security-review`.
- If a rule here conflicts with something you found in the repo, stop and ask; record the gap in [PLAYBOOK_GAPS.md](PLAYBOOK_GAPS.md) so the next chat inherits the fix.
