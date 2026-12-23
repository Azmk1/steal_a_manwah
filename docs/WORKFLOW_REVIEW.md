# Workflow review: other Roblox AI workflows

Reviewed 2026-12. Question: what do the best public Roblox AI-workflow repos do better than this
repo, what do we already match or beat, and what should we copy?

Method: read the source repos and skill files listed in [SOURCES.md](SOURCES.md), plus Adam Does
Roblox's readable notes (`20 FAQ` and the Deep Dives), plus one level of what they cite. A "better"
item means it changes what an agent actually does, can be checked, and fits a cloud-only repo: no
Roblox Studio, no Studio MCP, no device emulator, one publisher at a time. The 10 accepted habits
are in [WORKFLOW_ADOPTIONS.md](WORKFLOW_ADOPTIONS.md); the rules live in
[ROBLOX_PLAYBOOK.md](ROBLOX_PLAYBOOK.md) and [AGENTS.md](../AGENTS.md).

**Licence note.** Adam Does Roblox's vault notes (including `20 FAQ` and the Deep Dives) are
CC BY-NC 4.0: ideas may be reused with credit and a licence link, but not for commercial use and
not copied at length. Code inside the vault may be used in any project, including paid ones. The
`01 AI Workflow/Deep Dives` notes are adapted from LihFolk Vault V2 (CC BY 4.0). This review
summarises ideas in our own words; it does not copy note text. Only the readable part was used:
`01 AI Workflow`, `04 Systems`, `05 Security` and `06 UI` are VIP previews only, so their content
could not be reviewed.

## At a glance

| Source | Licence | What we took |
| --- | --- | --- |
| [Adam Does Roblox vault](https://github.com/adamdoesroblox/adam-does-roblox-vault) | Notes CC BY-NC 4.0; code free; Deep Dives LihFolk Vault V2 CC BY 4.0 | 6 habits: verification rungs, release change list, patch principles, asset id map, handoff state, guardrail layers |
| [hishambaoom/roblox-agent-skill-no-README-](https://github.com/hishambaoom/roblox-agent-skill-no-README-) | MIT | 2 lanes + independent verifier, idempotent patch lane, handoff template, fail-on-base tests |
| [m4bwav/roblox-agent](https://github.com/m4bwav/roblox-agent) | MIT | Saved-by-default upload, `--yes` for live, evidence from tool output |
| [AntB08/Roblox](https://github.com/AntB08/Roblox) | No licence file | Remote guard + rate limiter structure, scan-place script, playtest logs |
| [SyphoDev-yt/roblox-ai-skills](https://github.com/SyphoDev-yt/roblox-ai-skills) | Free licence (use/modify incl. commercial; no resale) | UI spec → mockup/builder and numeric gates, headless map prover, sentinel wiring |
| [R3LCH/roblox-dev-setup](https://github.com/R3LCH/roblox-dev-setup) | No licence file | Maturity/policy ceiling (already covered), gap honesty |
| [agentkitco/agent-config-templates](https://github.com/agentkitco/agent-config-templates) | CC BY 4.0 | Already matched by our playbook |
| [105hua/roblox-ai-development-workflow](https://github.com/105hua/roblox-ai-development-workflow) | No licence file | Asset attribution stop rule, mesh budgets |

## 1. Adam Does Roblox vault (top pick)

`adamdoesroblox/adam-does-roblox-vault` — the folder layout is promising: `01 AI Workflow`,
`04 Systems`, `05 Security`, `06 UI` and `20 FAQ`. In the public repo the first four are
VIP-locked previews (91 preview pages); the 13 `20 FAQ` notes and most Deep Dives under
`01 AI Workflow/Deep Dives` are readable. Licence: see the note above.

**What its workflow does.** Treats AI output as a draft that must be verified: prompts ask for a
verification plan; reports list Changed, Verified, Not verified and risks; pipelines are idempotent
and dry-run first; assets go through one uploader that records an id map; releases ship from a
change list with statuses, a watch window and a rollback trigger; each session ends with a handoff
state file; repeated mistakes turn into guardrails.

**Genuinely better than ours.**

- Verification rungs 0–8 plus a fixed report shape
  ([Prompting and Verifying AI Output](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/Prompting%20and%20Verifying%20AI%20Output.md)).
  Our verify ladder existed but reports did not have to name the rung reached.
- Release change list with honest statuses, watch window, rollback trigger and kill switch, plus
  the note that old servers keep the old version for a while
  ([Build Test and Release Pipeline](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Build%20Test%20and%20Release%20Pipeline.md)).
  We had publish rules but no release change list or rollback trigger.
- Pipeline principles stated flatly: explicit input/output, anchor edits that error on missing or
  duplicate anchors, marker attributes, dry-run default, cheap gates before expensive ones,
  reversible beats careful
  ([Pipeline Design Principles](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Pipeline%20Design%20Principles.md)).
  Our apply scripts are idempotent; we did not require the anchor/marker/no-op-on-rerun contract
  for new ones.
- Asset upload ledger: id map written per item (id, hash, type, moderation, previous id), hash
  skip, group upload, Saved before live
  ([Asset Upload Automation with Open Cloud](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Asset%20Upload%20Automation%20with%20Open%20Cloud.md)).
  Our `tools/unitpipe` manifest records less and is per unit, not a repo rule.
- Handoff/state template with "Works (verified, how)", dated decisions and a resume protocol
  ([Agent Handoff Notes](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Handoff%20Notes%20-%20Project%20State%20and%20Resume%20Templates.md)).
  We rely on chat history and a user owner note; parallel chats lose the why.
- Guardrails by strength: permissions and hooks beat review, review beats prompts; after an
  incident add a guardrail, not an apology; independent reviewers read the work, not the author's
  summary
  ([Agent Review Loops and Guardrails in Practice](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Review%20Loops%20and%20Guardrails%20in%20Practice.md)).
  Our gate is strong but new rules are mostly prose.
- API pitfall lists with current dates, especially the January 2026 `*Async` renames, pairing,
  network ownership, UI phone viewports and data failure modes
  ([AI Pitfalls - Stale APIs and Luau](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Stale%20APIs%20and%20Luau.md),
  [Networking and Security](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Networking%20and%20Security.md),
  [UI and Input](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20UI%20and%20Input.md),
  [Data and Monetization](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Data%20and%20Monetization.md)).
- The FAQ advice on UI and maps matches what SyphoDev's skills automate: style guide and palette
  roles, blockout one area at a time, list five differences against the reference, lighting last
  ([UI FAQ](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20How%20Do%20I%20Make%20UI%20That%20Does%20Not%20Look%20AI-Made.md),
  [Maps FAQ](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20Why%20Do%20My%20AI%20Maps%20Look%20Bad.md)).

**We already match or beat.** Our gate runs fresh-export hashing, place inspection, R15 and spec
checks, 392 Lune assertions, a negative test of the gate, Selene, luau-lsp with a debt baseline
and StyLua with a baseline; the vault describes gates but its public part has no runnable gate.
We pin the toolchain, keep per-rule Why and Source, use explicit `0.0.0` version labels and
require "not tested in Studio" labels.

**Cannot use.** VIP-locked `01 AI Workflow` top-level notes, `04 Systems`, `05 Security` and
`06 UI` notes: only previews are public. Studio-only ideas (hooks with exit code 2, permission
modes, undo safety, Edit-mode warnings) are marked desktop only, skip. The vault's own hook
examples are Claude Code hooks, which our cloud chats do not run; the principle moved into our
gate instead.

## 2. hishambaoom/roblox-agent-skill (public mirror `roblox-agent-skill-no-README-`)

The original `hishambaoom/roblox-agent-skill` did not clone (not readable); the public mirror
`roblox-agent-skill-no-README-` (MIT) is what was read.

**What its workflow does.** Studio-first agent skill with two lanes: FAST for small fixes and
GAMEPLAY for anything touching real behaviour (when unsure, use GAMEPLAY). A verifier who did not
write the change checks GAMEPLAY work before the integrator publishes. Patches go through a patch
lane with anchors that fail on missing or duplicate matches. A `QUEUE.md`/state template tracks
claims and decisions; tests must fail on the base build and pass on the new one.

**Genuinely better than ours.**

- The lane split plus a named independent verifier
  ([workflow.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md),
  [subagents.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/subagents.md)).
  We have five parallel chats but no size/lane rule and no reviewer role.
- Patch lane contract: error when an anchor is missing or found twice, stored old values, marker
  attributes, second run is a no-op
  ([workflow.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md)).
- Project-state template with resume-before-acting
  ([project-state-template.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/project-state-template.md)).
- "New test fails on base build, passes on new build" with base/new comparison runs, not just a
  claim
  ([testing.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md)).
  Our rule says the same; their procedure writes down both runs.
- Publishing notes: CSRF/token refresh, publish retry on conflict, read back the version number
  ([publishing-open-cloud.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/publishing-open-cloud.md)).
  Our `publish.mjs` already reports `PUBLISHED: version N`; no script change needed.

**We match or beat.** Server validation and save rules (we have more specific rules for this
place), backdoor scanning, headless Lune tests against the built place, one publisher at a time.
Their Studio test steps, MCP tools and Studio plugin flow are desktop only, skip.

## 3. m4bwav/roblox-agent

**What its workflow does.** AGENTS.md (MIT) for agents in a Roblox repo, plus workflow, checks
and cloud skills. Evidence must come from tool output, not the transcript; one JSON report per
check; look up current docs (`llms.txt`, `.md` pages, deprecated list) instead of recalling;
skipped is not passed; live uploads need `--yes` and default to Saved.

**Genuinely better than ours.**

- Saved-first upload and an explicit `--yes` gate before anything live
  ([roblox-agent-cloud](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-cloud/SKILL.md)).
  We have `--saved` in `publish.mjs` but AGENTS did not require staging first.
- "Evidence must be outside the transcript" and "skipped is not passed" are already in our gate;
  their one-JSON-report shape is a good report habit
  ([roblox-agent-checks](https://github.com/m4bwav/roblox-agent/blob/main/skills/roblox-agent-checks/SKILL.md)).
- Docs-over-recall with Roblox's `llms.txt` and `.md` pages
  ([AGENTS.md](https://github.com/m4bwav/roblox-agent/blob/main/AGENTS.md)). We had the rule;
  added the `llms.txt` link as the concrete entry point.
- Luau Execution limits (5-minute tasks, 10 concurrent tasks, 4 MB script) matter if we ever run
  OCALE tests; recorded here, not adopted as a rule.

**We match or beat.** One source of truth per script, validation, `UpdateAsync` retry, streaming
awareness, public-repo hygiene, pinned tools, one writer at a time.

## 4. AntB08/Roblox

**What its workflow does.** A knowledge folder plus a starter game template (no licence file
found; ideas only, no files copied). Template has one remote table, pure `Guard` and
`RateLimiter` modules, a fail-closed `Policy` module, `scan-place.luau` for forbidden patterns and
spec files, docs templates (`DESIGN`, `STYLE`, `SYSTEMS`, `PLAYTEST`), `assets/ASSETS.md` with
owner and licence per asset, and a `check.sh` that runs JSON, format, lint, sourcemap, typecheck,
Rojo builds and the place scan.

**Genuinely better than ours.**

- `scan-place.luau` as a gate step for `require(<number>)`, `getfenv`, `loadstring` and stray spec
  files ([scan-place.luau](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/lune/scan-place.luau)).
  We cover this in Selene plus review, and `inspect_place.py` reports suspicious items; a
  dedicated scan is a good candidate for a future gate check.
- A playtest log table and systems/design templates
  ([PLAYTEST.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/docs/PLAYTEST.md)).
  Their playtest steps happen in Studio (desktop only, skip), but the "record what was tested and
  what was not" section is already covered by our release change list.
- Assets ledger with owner and licence per asset
  ([ASSETS.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/assets/ASSETS.md)).
  We adopted the stronger multi-item id map from Adam.
- A cloud test runner for OCALE
  ([run-cloud-tests.luau](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/tests/run-cloud-tests.luau)).
  Useful if we add engine-level tests later; not needed now.

**We match or beat.** We have a working, faster gate with negative tests and real lint/type/format
baselines; their template is a fresh-start scaffold, ours is a live repo with an audit trail.

## 5. SyphoDev-yt/roblox-ai-skills

Free licence: use, modify and redistribute (including commercial); no resale of the skills; link
the channel if shared; fonts OFL. Skills read: UI, map, code, liveops.

**What its workflow does.** Per-domain skills with generator-plus-verifier procedures. The UI
skill takes one JSON spec and emits a PNG mockup, `model.json` and a Luau builder from the same
resolved tree, then runs numeric layout gates (text fit, touch size, gaps, off-centre, wrapper
boxes, drawn inset, HUD cover, portrait lock, pseudo-localization). The map skill proves
reachability headless from raycasts and a movement profile, with a tri-state verdict and a
mandatory role on every part. Liveops covers onboarding length, payout timing, funnel wiring,
economy source and sink, pacing simulation and shop policy. The code skill keeps pure logic in
plain-number core modules and runs disk-only truth.

**Genuinely better than ours.**

- UI spec to mockup and builder with numeric gates at phone viewports, including the `<unbound>`
  sentinel that must be wired in client code
  ([roblox-ui](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-ui/SKILL.md)).
  Our playbook had UI principles but no spec-to-mockup procedure and no overlap/gap gate.
- Headless map playability proof from movement numbers and raycasts instead of trusting
  PathfindingService, with DEFINITE / MAYBE / NO verdicts and spawn/softlock/escape checks
  ([roblox-map](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-map/SKILL.md)).
  Nothing in our playbook proved a map before dressing it.
- Funnel wiring gate and economy source/sink both sides
  ([roblox-liveops](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-liveops/SKILL.md)).
  Their funnel check assumes analytics events we do not have yet; recorded as a later option, not
  one of the 10 rules.
- Pure logic takes plain numbers, not `Vector3`/`CFrame`
  ([roblox-code](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-code/SKILL.md)).
  Our TS-2 already requires pure modules; this is a good wording detail inside the map/UI skills.

**We match or beat.** Server authority, remote validation, one remote module, save rules and test
rules are stronger in our playbook. Their generators expect a Python/Node toolchain with Pillow and
image libs; our skills keep the same ideas but use plain data tables and Lune so they run in this
repo without new dependencies.

## 6. R3LCH/roblox-dev-setup

No licence file found; no text copied.

**What its workflow does.** A Studio-first AGENTS.md with skill routing, an all-ages content
ceiling, monetization policy (paid random items need visible odds and `PolicyService` checks), no
fake scarcity or near-miss design, no publish or spend without an explicit yes, and explicit "not
tested in Studio" labels.

**Genuinely better than ours.** Policy detail for paid random items; we already carry the same in
DB-7 and the all-ages rule is not relevant to this repo's current rating. Their "old design texts
do not establish current API" warning is a useful phrasing of AG-7. Studio skill routing is
desktop only, skip.

**We match or beat.** Gap honesty, no-publish-without-yes, one-publisher rule, session proof.

## 7. agentkitco/agent-config-templates (`stack-starters/AGENTS.roblox.md`)

CC BY 4.0. **What it does.** One AGENTS.md covering server authority, no `InvokeClient`, remotes in
one place, DataStore session locks, migrations, retries, `task.*`, connection cleanup and
"publishing is never run by the agent".

**Better than ours.** Nothing notable for our setup; since it is a static config it has no gate,
no lane system and no map/UI proof. **We match or beat** every line in it, with sources and a
running gate. The "agent never publishes" stance is handled by our place-owner and explicit-yes
rules.

## 8. 105hua/roblox-ai-development-workflow

No licence file found; no text copied.

**What its workflow does.** One AGENTS.md with "look, change, look again", explicit gap lists,
Studio MCP traps, `execute_luau` limits, server authority and validation, mesh and art budgets
(about 20k triangles, 1024 px maps, four bone influences, quad topology, bottom-centre pivot),
FBX export settings, and an attribution stop rule: if an asset needs credit, stop and record
name, source, licence and credit line in the manifest before using it.

**Genuinely better than ours.**

- The attribution stop rule and a manifest line per asset
  ([AGENTS.md](https://github.com/105hua/roblox-ai-development-workflow/blob/main/AGENTS.md)).
  Our ART-9 says original work only, but did not say "stop when an asset needs credit we cannot
  give" or record the credit line with the id. Folded into AG-19.
- Mesh budgets match our PF-4 plus a texture/bone/topology checklist: useful inside the asset
  pipeline, not a new playbook rule (PF-4 already sets the triangle ceiling).

**We match or beat.** Server authority, validation, UI and perf rules, explicit gaps. Studio MCP,
PhotoCraft and Blender MCP parts are desktop only, skip.

## 9. One level deeper

- **Roblox docs for agents.** Roblox publishes `llms.txt` and Markdown versions of its docs pages
  ([create.roblox.com/docs/llms.txt](https://create.roblox.com/docs/llms.txt)). m4bwav's
  docs-lookup skill is built on this. Added as the concrete starting point in AG-7; nothing else
  to adopt.
- **Open Cloud Luau Execution (OCALE) and Jest-Roblox.** Official headless engine tests in a real
  place ([Luau execution](https://create.roblox.com/docs/cloud/reference/features/luau-execution),
  [jest-roblox](https://github.com/Roblox/jest-roblox)). AntB08 and m4bwav both wrap it. Our Lune
  tests cover pure logic and place assertions; OCALE is the next rung if we ever need engine
  integration tests in CI. Not adopted now because it needs a separate API key flow and a test
  universe, and no current change needs it.
- **TemporaryLooker22/Stud-UI-Clean-Roblox.** MIT UI kit with a large icon set, a fixed reference
  resolution, one `UIScale` clamp and Studio-side validation
  ([repo](https://github.com/TemporaryLooker22/Stud-UI-Clean-Roblox)). It is stronger than Adam's
  UI FAQ as a kit, but adopting it means restyling the game in Studio and shipping a whole theme,
  which is out of scope for a docs task. Its measured-token and one-`UIScale` ideas are already in
  our UI skill. Adam's UI FAQ cites it.
- **AntB08 cloud test runner and `scan-place`.** Read above; candidates for future gate checks,
  not needed for the 10 rules.

## Desktop only, skip

These need Roblox Studio, a Studio plugin, a local MCP bridge or real-device interaction and
cannot run in our cloud chats. Kept as manual checklist items in the skills, never as agent steps:

- Studio MCP servers, Studio plugins, PhotoCraft/Blender MCP, Studio command bar.
- Claude Code hooks and permission modes that rely on the local host (the guardrail idea moved
  into our gate and negative test).
- Studio Edit-mode safety rules, undo/ChangeHistoryService, multi-client Studio playtest, Device
  Emulator screenshots.
- Visual look of UI, font rendering, safe-area cutouts, real touch and gamepad feel, physics
  ownership feel, rendering and performance feel.
- Real-money purchase completion, moderation outcomes, DataStore throttling.
