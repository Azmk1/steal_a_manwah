# Workflow adoptions (2026-12)

Ten habits worth copying from the review in [WORKFLOW_REVIEW.md](WORKFLOW_REVIEW.md). Each item
names the rule we add, where it lives, what it should gain and its source. All 10 rules are in
[ROBLOX_PLAYBOOK.md](ROBLOX_PLAYBOOK.md) with source links, and the binding short form is in
[AGENTS.md](../AGENTS.md). Procedures live in `.agents/skills/`.

Licence note: Adam Does Roblox vault notes are CC BY-NC 4.0 (ideas reused with credit, not copied
and not for commercial use); code in the vault is free to use. Deep Dives are adapted from
LihFolk Vault V2 (CC BY 4.0). Other licences are in [SOURCES.md](SOURCES.md). Every rule below is
a short paraphrase, not a quote.

## A-1 · Name the verification rung and the not-verified list

- **Rule:** every report says Changed / Verified (rung + check + how) / Not verified / Risks /
  Revert. Use the rungs R0 read, R1 compiles, R2 lint/types/scans, R3 place loads, R4 Lune
  unit/probe, R5 place assertions, R6 playtest, R7 multi-client/test universe, R8 live telemetry.
  Stop where the tools stop and label it "not tested in Studio".
- **Where:** playbook `AG-15` (replaces the weaker gap rule), `TS-1` (ladder reworded to the same
  rungs); `AGENTS.md` §3 + adopted workflow rules; `roblox-change-lanes` skill report template.
- **Gain:** a reader can tell in one line what was proven and what was not. No more "done" that
  hides a skipped rung.
- **Source:** [Adam: Prompting and Verifying AI Output](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/Prompting%20and%20Verifying%20AI%20Output.md)
  (LihFolk Vault V2, CC BY 4.0, adapted), [hishambaoom testing.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md)
  (MIT).

## A-2 · Two lanes and an independent verifier

- **Rule:** FAST lane for typos, copy, layout fit and one tunable value; GAMEPLAY lane for logic,
  saves, money, remotes, permissions and new systems. When unsure, use GAMEPLAY. Every GAMEPLAY
  change and every publish is checked by a verifier who did not write it, using the task and the
  diff, not the author's summary.
- **Where:** playbook `AG-16`; `AGENTS.md` Task loop/File ownership + adopted workflow rules;
  `roblox-change-lanes` skill.
- **Gain:** small fixes stop paying heavy process cost; risky changes stop shipping on the
  author's own say-so.
- **Source:** [hishambaoom workflow.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md),
  [subagents.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/subagents.md)
  (MIT), [Adam: Agent Review Loops and Guardrails in Practice](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Review%20Loops%20and%20Guardrails%20in%20Practice.md)
  (LihFolk Vault V2, CC BY 4.0, adapted).

## A-3 · The idempotent patch lane for place edits

- **Rule:** every place patch is a program: explicit input and output place, anchor edits that
  error if the anchor is missing or found twice, stored old values, marker attributes, and a
  second run that makes zero changes. Dry-run before writing. Restore stays with the place owner.
- **Where:** playbook `AG-17`; `AGENTS.md` Commands + adopted workflow rules;
  `roblox-change-lanes` skill.
- **Gain:** a patch cannot silently corrupt a script that changed since it was written, and a
  second run proves it is safe to re-run and to resume.
- **Source:** [Adam: Pipeline Design Principles](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Pipeline%20Design%20Principles.md)
  (LihFolk Vault V2, CC BY 4.0, adapted), [hishambaoom workflow.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md)
  (MIT), [repo: devtools/r15/apply_r15.luau](../devtools/r15/apply_r15.luau).

## A-4 · State file and handoff with "Works (verified, how)"

- **Rule:** start a session by reading the current state (recent commits, owner note, state file
  if it exists). End it with a short handoff: Identity, Works (verified + how + date), In
  progress, Broken/risky, dated Decisions with reason, Open questions, Do not touch, Ownership,
  and the next concrete step. Only the place owner edits a shared `PROJECT_STATE.md` if one is
  created; other chats report state in their reply.
- **Where:** playbook `AG-18`; `AGENTS.md` Task loop + adopted workflow rules; `roblox-change-lanes`
  skill.
- **Gain:** parallel chats and new sessions stop losing the reason behind decisions and repeating
  broken attempts. The next agent knows the first action without reading a long chat.
- **Source:** [Adam: Agent Handoff Notes](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Handoff%20Notes%20-%20Project%20State%20and%20Resume%20Templates.md)
  (LihFolk Vault V2, CC BY 4.0, adapted), [hishambaoom project-state-template.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/project-state-template.md)
  (MIT).

## A-5 · UI from one spec, with numeric phone gates

- **Rule:** one resolved UI spec drives the mockup, the builder and the shipped tree. Gate at
  390×844, 320×568, 1024×768 and 1920×1080 (plus 844×390 and 667×375 when landscape is allowed):
  drawn text ≥ 12 px (never shrunk below 55% of design size or 11 pt), taps ≥ 44 px, gaps ≥ 8 px,
  zero overlaps/off-screen rects, one `UIScale` per canvas, safe insets kept, portrait locked
  unless the spec designs for it. Dynamic labels use a wired `<unbound>` sentinel; an unbound
  label fails the check.
- **Where:** playbook `UI-9` (upgraded to spec to mockup/builder/no drift), new `UI-10` and
  `UI-11`; `AGENTS.md` §1 + adopted workflow rules; `roblox-ui-spec` skill (extended with this
  procedure, keeping the existing phone-first steps).
- **Gain:** the usual AI UI failures (shrunk text, overlapping labels, off-screen buttons, `--`
  in game, portrait upside-down) get caught as numbers before a build and can fail the check.
- **Source:** [SyphoDev roblox-ui skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-ui/SKILL.md)
  (free licence), [Adam: AI Pitfalls - UI and Input](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20UI%20and%20Input.md)
  (CC BY 4.0, adapted), [Adam UI FAQ](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20How%20Do%20I%20Make%20UI%20That%20Does%20Not%20Look%20AI-Made.md)
  (CC BY-NC 4.0, idea only).

## A-6 · Headless map playability proof before dressing

- **Rule:** prove a map's greybox before adding props or lighting: run a headless check from the
  real movement numbers and raycasts (not PathfindingService), require a grounded spawn, the
  intended route reachable, every destination escapable, and no unintended exit; report
  DEFINITE / MAYBE / NO per intent.
- **Where:** playbook `ART-11`; `AGENTS.md` §1 + adopted workflow rules; `roblox-map-proof` skill.
- **Gain:** stops maps that look open but block the player, leak out of bounds or trap them in a
  one-way pit; keeps dressing cheap because the layout is proven first.
- **Source:** [SyphoDev roblox-map skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-map/SKILL.md)
  (free licence), [Adam: Why Do My AI Maps Look Bad](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20Why%20Do%20My%20AI%20Maps%20Look%20Bad.md)
  (CC BY-NC 4.0, idea only).

## A-7 · Abuse tests for every remote and save change

- **Rule:** every remote or save change ships with rejection tests: wrong type, NaN/inf, negative
  or huge value, unknown ID, over-rate burst, two fast calls, leave mid-action, rejoin with prompt
  open, receipt replay, save load failure. Each asserts the server rejects with no state change.
- **Where:** playbook `SA-2` and `SA-3` (validation/rate rules now require proof), new `TS-8`;
  `AGENTS.md` §2 + adopted workflow rules; `roblox-security-review` skill.
- **Gain:** exploits and dupes live in rejected inputs, races and failed loads; those paths get
  tested before live instead of after a report.
- **Source:** [Adam: AI Pitfalls - Networking and Security](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Networking%20and%20Security.md),
  [Data and Monetization](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Data%20and%20Monetization.md)
  (CC BY 4.0, adapted), [hishambaoom security.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md)
  (MIT), [AntB08 starter CLAUDE.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md)
  (no licence file; idea only).

## A-8 · Asset ledger with hash skip and a credit stop

- **Rule:** every upload writes an id map per item (asset id, file hash, type, moderation state,
  previous id), skips unchanged files by hash, uploads to group `5809182`, and records owner,
  licence and credit line. Stop if an asset needs credit we cannot give. One key per purpose;
  stage as Saved before live.
- **Where:** playbook `AG-19`; `AGENTS.md` §5 + adopted workflow rules; `roblox-security-review`
  skill (imports/secrets).
- **Gain:** retries skip what already succeeded, moderation failures become data, and licence
  proof sits next to every asset id.
- **Source:** [Adam: Asset Upload Automation with Open Cloud](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Asset%20Upload%20Automation%20with%20Open%20Cloud.md)
  (LihFolk Vault V2, CC BY 4.0, adapted), [105hua AGENTS.md](https://github.com/105hua/roblox-ai-development-workflow/blob/main/AGENTS.md)
  (no licence file; idea only), [m4bwav roblox-agent-cloud](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-cloud/SKILL.md)
  (MIT).

## A-9 · Release change list, Saved first, rollback trigger

- **Rule:** release from a change list with honest statuses (`headless-verified, not playtested in
  Studio` / `playtested in Studio` / `ready to publish` / `not done`), state what ships, stage
  with `node publish.mjs --saved`, publish live only on explicit yes, and write the watch window,
  rollback trigger and kill switch before go-live. Remember old servers keep the old version for
  a while.
- **Where:** playbook `AG-20`; `AGENTS.md` §3 + adopted workflow rules; `roblox-change-lanes` skill
  report template.
- **Gain:** no release claims more testing than it has, and the first bad minutes have a written
  stop signal instead of an argument.
- **Source:** [Adam: Build Test and Release Pipeline](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Build%20Test%20and%20Release%20Pipeline.md)
  (LihFolk Vault V2, CC BY 4.0, adapted), [hishambaoom publishing-open-cloud.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/publishing-open-cloud.md)
  (MIT), [m4bwav roblox-agent-cloud](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-cloud/SKILL.md)
  (MIT).

## A-10 · Put each rule in the strongest layer, and prove the gate can fail

- **Rule:** put each rule in the strongest layer that can express it (gate and permissions before
  review, review before prompts), turn every repeated mistake into a gate plus a negative test
  that fails on the bad input, and stop if a tool or host blocks the action.
- **Where:** playbook `AG-21`; `AGENTS.md` §3 + adopted workflow rules; the new `playbook-sources`
  check (11th) in `devtools/verify.mjs` with tests in `devtools/tests/gate_negative_test.mjs`.
- **Gain:** rules stop depending on an agent remembering them; a gate that cannot fail is caught
  by its own negative test.
- **Source:** [Adam: Agent Review Loops and Guardrails in Practice](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Review%20Loops%20and%20Guardrails%20in%20Practice.md)
  (LihFolk Vault V2, CC BY 4.0, adapted), [repo: devtools/tests/gate_negative_test.mjs](../devtools/tests/gate_negative_test.mjs).

## Desktop only, skip

Not adopted because they need Roblox Studio, a plugin, a local MCP bridge or real hardware:

- Studio MCP / Studio plugins / PhotoCraft / Blender MCP / command bar.
- Claude Code hooks (exit code 2) and host permission modes: the idea became our gate check; the
  mechanism is desktop only.
- Studio Edit-mode safety and undo rules, multi-client Studio playtest, Device Emulator, visual
  UI review, real touch/gamepad feel, physics ownership feel, rendering and phone performance feel.
- Real-money purchase completion, moderation results, DataStore throttling.
- Paid-random-item policy detail from R3LCH: not needed until this place sells paid random items;
  the existing `DB-7` rule already covers odds and `PolicyService`.
- Liveops funnel-wiring gate from SyphoDev: useful when analytics events exist; no event system in
  this repo yet.
- OCALE/Jest-Roblox engine tests: next rung if pure Lune tests stop being enough; needs a test
  universe and key flow.
