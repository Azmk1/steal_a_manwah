# Sources

Every link used in [ROBLOX_PLAYBOOK.md](ROBLOX_PLAYBOOK.md), [AGENTS.md](../AGENTS.md) and
[PLAYBOOK_GAPS.md](PLAYBOOK_GAPS.md), plus the extra inputs reviewed during research. One line says
what each source gave. Tiers: **Official** = Roblox docs, Roblox staff or Roblox org repos;
**Practitioner** = named developer repos and skill files; **Community** = DevForum threads, blogs,
vendor posts or practitioner rules that are **unconfirmed** by Roblox.

## Roblox official documentation and staff posts

- https://create.roblox.com/docs/scripting/security/client-server-boundary — Official rule that every client message must be validated server-side: value types, bounds, `math.isfinite`, ownership, and rate limiting; warns against remotes that take arbitrary instance paths.
- https://create.roblox.com/docs/scripting/security/security-tactics — What an exploiter controls (remotes, network ownership, local DataModel) and why the server must not trust it.
- https://create.roblox.com/docs/scripting/security/server-side-detection — Guidance to neutralize exploit harm server-side first, not to ban from client-side detections.
- https://create.roblox.com/docs/scripting/events/remote — RemoteEvent/RemoteFunction behavior; says the server cannot trust anything a client sends, and warns against `InvokeClient`.
- https://create.roblox.com/docs/reference/engine/classes/RemoteEvent — RemoteEvent API and the ~500 requests/s per client per remote type throttle; also a reference for rate-limit limits.
- https://create.roblox.com/docs/reference/engine/classes/RemoteFunction — Documents the `InvokeClient` hang/error risk and server-yield behavior.
- https://create.roblox.com/docs/projects/server-authority — Official server-authority model: validate, rate-limit, reject NaN/out-of-range, clamp reach.
- https://create.roblox.com/docs/physics/network-ownership — Server owns anchored parts and defaults; `SetNetworkOwner` is server-side; clients can own nearby unanchored physics.
- https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing — Session locking with `UpdateAsync`, load/save race, and data-store guidance for player data.
- https://create.roblox.com/docs/performance-optimization/improve — Connection/GC behavior, preloading anti-pattern, streaming as memory mitigation, and memory/leak guidance.
- https://create.roblox.com/docs/performance-optimization/design — Example baseline budget (1,000 draw calls, 1,000,000 triangles) and low-end device memory limits.
- https://create.roblox.com/docs/performance-optimization/identify — How to read memory metrics (LuaHeap, InstanceCount, PlaceScriptMemory) on the client.
- https://create.roblox.com/docs/performance-optimization/test-on-hardware — Real-device testing matters for touch targets, gestures and low-end performance.
- https://create.roblox.com/docs/production/analytics/performance — Production signals for leaks: crash rate, unexpected OOM exits, client memory per device.
- https://create.roblox.com/docs/production/analytics/retention — Defines D1/D7/D30 retention and how to interpret it.
- https://create.roblox.com/docs/production/analytics/get-started — Low D1 usually means weak onboarding or fun arriving late; priority order of metrics.
- https://create.roblox.com/docs/production/analytics/engagement — “Fun within the first five minutes,” starter items/currency, contextual learning.
- https://create.roblox.com/docs/production/analytics/funnel-events — Funnel events: one-time steps, server-only, published games only.
- https://create.roblox.com/docs/production/analytics/analytics-dashboard — Overview of the analytics dashboard and KPIs.
- https://create.roblox.com/docs/production/game-design/onboarding — Onboarding goals, short/contextual tutorials, A/B testing onboarding steps.
- https://create.roblox.com/docs/workspace/streaming/techniques — Recommended streaming settings (min radius 64, target radius 1024, Improved, Opportunistic).
- https://create.roblox.com/docs/reference/engine/classes/Workspace — `StreamingEnabled` is set on Workspace, not scriptable at runtime; streaming properties reference.
- https://create.roblox.com/docs/reference/engine/classes/ContentProvider — `PreloadAsync` behavior: preload only essential assets, limitations (SurfaceAppearance/MaterialVariant).
- https://create.roblox.com/docs/players/loading-screens — Loading screens belong in `ReplicatedFirst`.
- https://create.roblox.com/docs/reference/engine/classes/ContentProvider/RequestQueueSize — Do not use RequestQueueSize as a progress bar (it fluctuates).
- https://create.roblox.com/docs/art/modeling/specifications — Mesh triangle/vertex limits (single mesh max 20,000 triangles, ~65,535 vertices).
- https://create.roblox.com/docs/art/blender — Configure Blender units to studs so sizes survive import.
- https://create.roblox.com/docs/resources/beyond-the-dark/building-architecture — DCC units import 1:1 as studs; 1 stud ≈ 28 cm; shared grid practice.
- https://create.roblox.com/docs/avatar/character-bodies/specifications — Canonical Roblox character scale reference in studs.
- https://create.roblox.com/docs/tutorials/curriculums/environmental-art/develop-polished-assets — Choose art style and a source-of-truth mood board before making assets.
- https://create.roblox.com/docs/tutorials/curriculums/environmental-art/greybox-your-environment — Greybox first, then polish; concrete stud scale guidance.
- https://create.roblox.com/docs/tutorials/curriculums/user-interface-design/choose-an-art-style — Palette colors should carry roles/messages.
- https://devforum.roblox.com/t/designing-ui-tips-and-best-practices/3074034 — Roblox staff UI advice: design mobile first, use Scale not offset, constraints.
- https://create.roblox.com/docs/ui/position-and-size — Reserved mobile control zones, thumb zones, safe-area positioning.
- https://create.roblox.com/docs/ui/size-modifiers — Scale, UIScale, UIAspectRatioConstraint, UISizeConstraint, UISizeConstraint behavior.
- https://create.roblox.com/docs/tutorials/use-case-tutorials/ui/create-hud-meters — `ScreenGui.ScreenInsets` (`CoreUISafeInsets`) and safe-area handling.
- https://create.roblox.com/docs/production/publishing/adaptive-design — Cross-device controls, focus, dynamic sizing, accessibility/responsive layout rules.
- https://create.roblox.com/docs/projects/cross-platform — Platform reach and cross-platform design expectations.
- https://create.roblox.com/docs/studio/device-simulator — Emulated form factors for catching safe-area/overflow bugs.
- https://create.roblox.com/docs/reference/engine/classes/Humanoid — `Humanoid:LoadAnimation` is deprecated; use Animator.
- https://devforum.roblox.com/t/deprecating-loadanimation-on-humanoid-and-animationcontroller/857129 — Roblox announcement: deprecated LoadAnimation can create a client-only Animator and break replication.
- https://create.roblox.com/docs/reference/engine/classes/Animator — Animator must exist in Workspace before LoadAnimation; official animation loading path.
- https://create.roblox.com/docs/reference/engine/classes/ViewportFrame — ViewportFrame caveats: no shadows/post-processing, nested GuiObjects unsupported, lighting limitations.
- https://devforum.roblox.com/t/worldmodels-too-costly-due-to-running-in-serial/3952084 — Roblox staff response: WorldModels add overhead even when not rendered; create only on show and delete when hidden.
- https://create.roblox.com/docs/reference/engine/deprecated — Master list of deprecated engine APIs and replacements.
- https://devforum.roblox.com/t/real-world-building-and-scripting-optimization-for-roblox/3127146 — Roblox staff 2024 budget guidance: ~500k triangles/500 draw calls, <1.3 GB memory, <50 KB/s receive.
- https://devforum.roblox.com/t/how-many-parts-is-too-many-when-is-geometry-optimization-overkill/1116692 — Community part-count heuristics (~15k–30k parts); **unconfirmed**, not a Roblox limit.
- https://devforum.roblox.com/t/connecting-events-without-disconnecting-them-is-probably-the-most-common-memory-leak-nobody-talks-about/4525277 — Community explanation of the reconnect-per-respawn connection leak.
- https://devforum.roblox.com/t/properly-using-runservice-along-with-preventing-memory-leaks/1183703 — RunService per-frame handlers need disconnecting; `Destroy()` does not disconnect them.
- https://devforum.roblox.com/t/how-safe-are-remotefunctions/63336 — Community warning against “god remotes” (client tells the server to do anything) and for intent-based remotes.
- https://create.roblox.com/docs/projects/rojo — Official Rojo overview: filesystem-first workflow, build/sync, Git/CI.
- https://create.roblox.com/docs/projects/rojo/fully-managed — Roblox team workflow guidance: agree who owns each area, terrain one owner, “anything only set in Studio is lost on the next build,” CI checks.
- https://create.roblox.com/docs/scripting/sync — Script Sync naming rules and warning that two people syncing/editing one script overwrite each other.
- https://create.roblox.com/docs/assistant/skills — Roblox Assistant skills are Markdown docs matched by name/description.
- https://create.roblox.com/docs/ai/coding-harness — Roblox's own step-by-step agent setup for Studio/MCP workflows; useful contrast for a Studio-free setup.
- https://create.roblox.com/docs/studio/mcp — Studio MCP tool surface (not used in this repo; read for comparison only).
- https://create.roblox.com/docs/cloud/reference/features/luau-execution — Open Cloud Luau Execution (OCALE): headless engine tests in a real place, CI use.
- https://devforum.roblox.com/t/viewportframe-performance-issues-for-displaying-items/1798310 — Staff-adjacent guidance that animated/many ViewportFrames are expensive; keep counts low.
- https://devforum.roblox.com/t/psa-connections-can-memory-leak-instances/90082 — Connection/instance reference cycle explanation.
- https://devforum.roblox.com/t/do-while-loops-cost-performance/2621908 — Community explanation: loops themselves are not the cost; per-frame work inside them is.
- https://github.com/Roblox/jest-roblox — Roblox's own Jest port; specs and running in Roblox or via OCALE for CI.
- https://github.com/Roblox/jest-roblox/blob/master/AGENTS.md — Roblox org's public-repo AGENTS.md: never reference internal content (tickets, internal docs, hosts, unreleased features) in code, comments, commits or PRs.
- https://roblox.github.io/jest-roblox/ — Jest-Roblox setup/docs pointer.
- https://github.com/Roblox/creator-docs — Roblox docs repo; its contributing guidance favors one-class/small PRs.
- https://create.roblox.com/docs/en-us/production/game-design/onboarding.md — Onboarding page reference used when checking sampling/A-B guidance; no numeric benchmark targets found.

## Roblox tooling (repos and docs)

- https://github.com/lune-org/lune — Lune, standalone Luau runtime with `@lune/roblox` for place files; headless test engine.
- https://lune-org.github.io/docs — Lune documentation.
- https://github.com/Kampfkarren/selene — Selene linter; Roblox standard library support.
- https://kampfkarren.github.io/selene/roblox.html — Selene Roblox std instructions; auto-refresh behavior and pinning for CI.
- https://kampfkarren.github.io/selene/cli/usage.html — Selene CLI usage for CI checks.
- https://github.com/JohnnyMorganz/StyLua — Deterministic Lua/Luau formatter with CI-friendly `--check`.
- https://github.com/JohnnyMorganz/luau-lsp — Luau language server and `luau-lsp analyze` for CI type checks without Studio.
- https://roblox.github.io/lua-style-guide — Roblox Lua style guide (naming conventions).
- https://github.com/MadStudioRoblox/ProfileStore — Supported session-locked data library; what session locking solves.
- https://madstudioroblox.github.io/ProfileStore — ProfileStore docs home.
- https://madstudioroblox.github.io/ProfileStore/api — `StartSessionAsync`, `{Steal = true}` debug-only warning, and lock semantics.
- https://madstudioroblox.github.io/ProfileStore/datause — API-call budgeting, auto-save interval, backoff during outages.
- https://github.com/MadStudioRoblox/ProfileService — Legacy library; README says no longer supported and points to ProfileStore.
- https://github.com/buildthomas/MockDataStoreService — Mock DataStoreService for offline/local tests.
- https://create.roblox.com/docs/projects/rojo — (listed above) Rojo as the file-based workflow.

## Practitioner repos: AGENTS.md, CLAUDE.md, skills and rules

- https://github.com/agentkitco/agent-config-templates/blob/main/stack-starters/AGENTS.roblox.md — AGENTS.roblox.md: server authority, no `InvokeClient`, remotes in one place, DataStore session-lock rules, migrations, pcall/retry, `task.*`, connection cleanup, publishing is never run by the agent, Studio-only work must be listed for a human.
- https://github.com/R3LCH/roblox-dev-setup/blob/main/AGENTS.md — Skill routing, all-ages content rating, monetization/odds/policy rules, player-psychology and retention skills, “not tested in Studio” labeling, do-not-publish side effects.
- https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/SKILL.md — Studio-first workflow, tunable attributes, one-owner-per-file, FAST/GAMEPLAY lanes, verifier who did not write the code, only the integrator publishes.
- https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md — Remote validation (type/NaN/range/ownership/rate), ProfileStore, load-failure handling, BindToClose under 25 s, schema migrations, sanitize, backdoor scanning.
- https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md — Lune headless tests against built place, “new test must fail on base build and pass on new build,” what tests cannot tell you.
- https://github.com/m4bwav/roblox-agent/blob/main/AGENTS.md — One source of truth per script, docs over recall, current API names, validation, UpdateAsync retries, streaming-aware client code, public-repo hygiene.
- https://github.com/m4bwav/roblox-agent — Verification-ladder skill descriptions (static → Lune unit → place assertions → engine → Studio).
- https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-workflow/references/AGENTS-snippet.md — One-writer rule, toolchain check-and-fix-every-failure, skipped check is reported skipped not passed.
- https://github.com/andrian-syh/roblox-best-practices-skill/blob/main/roblox-best-practices/SKILL.md — Session invariants: re-validate after yields, connections have owners, no avoidable per-frame garbage, UpdateAsync/backoff, source-of-truth detection.
- https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/knowledge/00-master-checklist.md — 25-rule master checklist, build phases, definition of done, analytics/onboarding plan, verify-by-playing.
- https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md — Starter game rules: strict Luau, single remote table + guard, ProfileStore schema/migration, ProcessReceipt, mobile-first 44 px targets, native UI, audio/IP rules, playtest log.
- https://github.com/105hua/roblox-ai-development-workflow/blob/main/AGENTS.md — Look-change-look-again, explicit gaps, Studio MCP traps, `execute_luau` limits, server authority, validation, mesh/perf/UI rules, art budgets.
- https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-animation/SKILL.md — Author animation as data, verify contact sheets, FK vs IK, 30 fps and short combat timing, animation priority masking traps (**practitioner, timing numbers unconfirmed**).
- https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-ui/SKILL.md — One spec → PNG mockup + model + builder, text-fit and touch-size checks, layout-hygiene gates, no drift between preview and shipped UI (**practitioner**).
- https://github.com/nonlooped/roblox-suite/blob/main/roblox-animation/SKILL.md — Animator tracks/priorities, cache tracks, marker signals for gameplay events, track cleanup, reduced-motion UI tweens.
- https://github.com/nonlooped/roblox-suite/blob/main/roblox-user-interfaces/SKILL.md — GUI containers, ScreenInsets, SurfaceGui/BillboardGui input rules, ViewportFrame limits, `GuiButton.Activated`, StyleSheet/StyleQuery.

## Agent workflow and repo-hygiene sources

- https://agents.md/ — AGENTS.md spec: “a README for agents,” plain Markdown, no required fields, nested files nearest wins.
- https://developers.openai.com/codex/learn/best-practices — Codex guidance on what a good AGENTS.md covers: layout, commands, conventions, do-not rules, what “done” means.
- https://developers.openai.com/codex/agent-configuration/agents-md — How Codex loads root-to-cwd AGENTS.md files (one per directory, closer overrides).
- https://code.claude.com/docs/en/memory — Claude Code memory/instructions; target under 200 lines, concrete verifiable instructions.
- https://code.claude.com/docs/en/best-practices — Keep the instructions short, give the agent a check command that closes the loop, run parallel sessions in separate worktrees.
- https://code.claude.com/docs/en/agent-teams — “Each teammate owns a different set of files”; task sizing (~5–6 tasks per teammate).
- https://code.claude.com/docs/en/worktrees — Worktree isolation for parallel agents.
- https://code.claude.com/docs/en/model-config — Model aliases vs pinned model names, model setting.
- https://code.claude.com/docs/en/context-window — AGENTS.md can load in place of CLAUDE.md; context management.
- https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents — Just-in-time retrieval and short subagent summaries instead of preloading everything.
- https://academy.claude.com/courses/ai-native-sdlc-playbook/plan-mode — Commit the approved plan as `plan.md`; update it in the same commit when implementation departs.
- https://github.com/github/spec-kit — Spec-driven workflow artifacts (constitution, spec, plan, tasks) live in the repo.
- https://code.visualstudio.com/docs/agents/guides/delegate-two-tasks.md — Delegation brief template: allowed files, acceptance criteria, out of scope.
- https://blog.github.com/ai-and-ml/github-copilot/run-multiple-agents-at-once-with-fleet-in-copilot-cli — Map work to artifacts; give sub-agents file boundaries, what not to touch, validation criteria.
- https://docs.github.com/en/copilot/reference/custom-instructions-support — GitHub Copilot supports AGENTS.md/CLAUDE.md/GEMINI.md as agent instructions.
- https://www.conventionalcommits.org/ — Conventional Commits format; used as the default when a repo has no commit style.
- https://developers.openai.com/codex/models — Codex model configured in config.toml; unset means Codex picks.
- https://create.roblox.com/docs/studio/mcp-open-cloud — Studio MCP Open Cloud permission tiers/scopes (comparison only; not used here).
- https://github.com/Azmk1/steal_a_manwah/commit/a35b130 — This repo's helper-branch + temporary workflow pattern for cloud-chat sync (whitelist check, workflow removal, retry merge, branch delete).
- https://github.com/Azmk1/steal_a_manwah/commits/main — Repo commit style examples (short imperative subjects, `[skip ci]` on sync-bot commits).

## Art direction, reference sheets and IP hygiene

- https://www.adobe.com/uk/products/firefly/discover/character-design-sheet.html — Model sheet practice: front, three-quarter, side, back turnaround on shared guides; draw front first, 3/4 last (**general art practice**).
- https://www.gamedeveloper.com/design/crafting-the-perfect-game-art-brief — Art brief should include a do's and don'ts list, annotated mood board, and examples of what you do not want.
- https://github.com/BlissDirective/Roblox-Game-Design/blob/main/harness/prompts/concept_artist.md — Community concept-art prompt requiring stud dimensions, named hex palette, silhouette sentence (**community, unconfirmed**).
- https://github.com/ishsharm0/roblox-gamesmith/blob/main/references/art-direction.md — Community art-direction notes: silhouette test and scale bands (**community, unconfirmed**).

## Research inputs reviewed but not cited inline

- https://github.com/Roblox/jest-roblox — (listed above) engine-test option for CI.
- https://create.roblox.com/docs/projects/rojo/partially-managed — Partially managed Rojo split: place owns art/level, Git owns managed code; Studio edits to managed content are overwritten.
- https://github.com/Roblox/creator-docs — contributing scope guidance.
- https://github.com/buildthomas/MockDataStoreService — offline DataStore testing.
- https://github.com/SyphoDev-yt/roblox-ai-skills — skill pack index reviewed for animation/UI/liveops workflows (only the animation and UI skills are cited).
- https://github.com/nonlooped/roblox-suite — skill pack index reviewed for animation/UI/networking/datastore skill scope (only animation and UI skills are cited).
- https://github.com/AntB08/Roblox/tree/claude/roblox-knowledge-base/knowledge — knowledge folder index (20 guides plus checklist) reviewed for rule coverage.
- https://github.com/R3LCH/roblox-dev-setup/blob/main/CLAUDE.md — Claude entry file reviewed; defers to AGENTS.md and the skills.

## Workflow mining sources (2026-12 review)

Used in [WORKFLOW_REVIEW.md](WORKFLOW_REVIEW.md), [WORKFLOW_ADOPTIONS.md](WORKFLOW_ADOPTIONS.md), the
adopted playbook rules and `.agents/skills/`. Licences were read from each repo at review time.

### Adam Does Roblox vault

Licence: vault notes are **CC BY-NC 4.0** — ideas may be reused with attribution and a licence
link, non-commercial only, no long copies. **Code inside the vault is free to use in any project,
including paid ones.** The Deep Dives under `01 AI Workflow/Deep Dives` are adapted from
**LihFolk Vault V2 (CC BY 4.0)**. Only paraphrased ideas are used in this repo, never note text.
Only the readable part was reviewed: `20 FAQ` and the Deep Dives. `01 AI Workflow` top-level,
`04 Systems`, `05 Security` and `06 UI` are VIP previews only and were not used.

- https://github.com/adamdoesroblox/adam-does-roblox-vault — vault home.
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/LICENSE.md — licence: notes CC BY-NC 4.0, code free, Deep Dives LihFolk Vault V2 CC BY 4.0.
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/Prompting%20and%20Verifying%20AI%20Output.md — verification rungs 0–8, report fields Changed / Verified / Not verified / Risks / Revert, raw vs checked claims (LihFolk Vault V2, CC BY 4.0, adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Handoff%20Notes%20-%20Project%20State%20and%20Resume%20Templates.md — short project-state file, Works (verified, how), dated decisions, resume protocol (adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Review%20Loops%20and%20Guardrails%20in%20Practice.md — strongest-layer guardrails, incident to guardrail, independent reviewer, thresholds that block (adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Pipeline%20Design%20Principles.md — explicit input/output, anchor edits, dry-run default, cheap gates first, idempotent reruns, reversible beats careful (adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Asset%20Upload%20Automation%20with%20Open%20Cloud.md — per-item id map, hash skip, group upload, moderation state, Saved before live (adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Build%20Test%20and%20Release%20Pipeline.md — change-list statuses, Saved/Publish stages, watch window, rollback trigger, kill switch, old servers keep the old version (adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Networking%20and%20Security.md — client intent only, finite/range/ownership/rate, token bucket, no `InvokeClient`, secrets via `GetSecret` (adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Data%20and%20Monetization.md — failed load blocks saving, idempotent receipts, save before grant, live prices, odds from the roll table (adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20UI%20and%20Input.md — phone viewports, 12/44/8 px floors, safe insets, FontFace, filter player text (adapted).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Stale%20APIs%20and%20Luau.md — API renames and stale training-data traps (adapted; reviewed for AG-7).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20How%20Do%20I%20Make%20UI%20That%20Does%20Not%20Look%20AI-Made.md — style guide, palette roles, reference-first UI (notes CC BY-NC 4.0, idea only).
- https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20Why%20Do%20My%20AI%20Maps%20Look%20Bad.md — blockout, one area at a time, five differences, props, lighting last (notes CC BY-NC 4.0, idea only).

### Practitioner repos and skills

- https://github.com/hishambaoom/roblox-agent-skill-no-README- — public repo read (MIT); the repo name `roblox-agent-skill` did not clone.
- https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md — FAST/GAMEPLAY lanes, patch lane (anchor errors, markers, old values), integrator publishes, retry on publish conflict (MIT).
- https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/subagents.md — verifier who did not write the change (MIT).
- https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/publishing-open-cloud.md — version read-back, publish conflict retry, no secrets (MIT).
- https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/project-state-template.md — state template with ownership and next step (MIT).
- https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-checks/SKILL.md — evidence outside the transcript, one JSON report, skipped is not passed (MIT).
- https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-cloud/SKILL.md — Saved-first uploads, `--yes` for live, Luau Execution limits (MIT).
- https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-map/SKILL.md — headless map prover with raycasts and movement profile, tri-state verdict, mandatory roles, grounded spawn, kill plane (free licence).
- https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-code/SKILL.md — disk-only truth, pure modules with plain numbers, one remote module, tunables in config (free licence).
- https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-liveops/SKILL.md — onboarding length, payout timing, funnel wiring, economy source/sink, pacing simulation (free licence; reviewed, not adopted now).
- https://github.com/SyphoDev-yt/roblox-ai-skills — skill pack home and licence terms (free licence: use/modify incl. commercial, no resale, link the channel if shared).
- https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/assets/ASSETS.md — asset table with owner and licence per asset (no licence file; idea only).
- https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/docs/PLAYTEST.md — playtest log table and what remains manual (no licence file; idea only).
- https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/lune/scan-place.luau — place scan for suspicious patterns and stray spec files (no licence file; idea only).
- https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/tests/run-cloud-tests.luau — OCALE test runner (no licence file; idea only).
- https://github.com/TemporaryLooker22/Stud-UI-Clean-Roblox — MIT UI kit and icon set; reference resolution and one `UIScale` clamp; Studio-validated (reviewed, not adopted).
- https://create.roblox.com/docs/llms.txt — Roblox docs index for AI agents (`llms.txt`; `.md` page versions available).
- Other sources read for the review: `m4bwav/roblox-agent` AGENTS.md + workflow skill (MIT), `agentkitco/agent-config-templates` AGENTS.roblox.md (CC BY 4.0), `105hua/roblox-ai-development-workflow` AGENTS.md (no licence file), `R3LCH/roblox-dev-setup` AGENTS.md (no licence file), `AntB08/Roblox` master checklist and starter CLAUDE.md (no licence file), SyphoDev UI skill (free licence).
