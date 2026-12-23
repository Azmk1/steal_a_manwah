# Agent research: what the evidence says

Research date: 2026-12-23. Scope: how to make AI agents reliable on the Roblox game
**Steal a Manhwa Pack** (headless cloud, no Studio, Rojo/Lune/Selene/StyLua/luau-lsp, headless
Blender, Open Cloud uploads, Lune place patchers, publish by script, five chats in parallel).
This file records the sources, what they found and the practices that follow. The rules built
from it are in `AGENTS.md` (v2), the six skills in `.agents/skills/`, and the measurement
harness in `devtools/agent-eval/`. Changes from v1: `docs/AGENT_UPGRADE.md`.

Method: read engineering blogs and docs from Anthropic, OpenAI and Google; real `AGENTS.md` and
`CLAUDE.md` files from maintained open-source repos; peer-reviewed and preprint studies of agent
failure; published reports and practitioner write-ups from Roblox and Unity teams. Every source
is linked in the text and listed again at the end.

## 1. Short answer: what actually changes results

1. **Keep instructions short, specific and close to the work.** Long static instruction files
   get diluted; load detail on demand (skills, docs, the files being edited).
2. **Make the agent state its understanding and plan before editing**, and require it to read
   the files or objects it will touch. Agents that inspect first succeed more often.
3. **Give exact commands and a real external check.** Agents self-correct poorly without
   feedback; a gate that can fail is worth more than another reminder to "verify".
4. **Force evidence in the report.** "Done" claims without output from after the last edit are
   the most common trust failure in real sessions.
5. **Constrain scope by ownership.** One task owns a list of files; "smallest change" is a rule
   and an eval criterion. Constraint violation and scope overreach are top failure causes.
6. **Use independent checks for risky claims**: a negative test for the gate, a failing-before
   regression test, a reference sheet approved before art, a fresh reviewer for review criteria.
7. **Measure rule changes with a task-level eval**, repeated runs, and an append-only history.
   One run is a smoke test, not proof.
8. **Do not claim what headless work cannot check.** Studio playtests, real phone input and
   device visuals stay "not tested in Studio" with the exact manual step named.

## 2. Lab guidance

### Anthropic

- **Context engineering** (Sep 2025): context is a finite resource; aim for the smallest set of
  high-signal tokens; use just-in-time retrieval (file paths, searches, agents load detail when
  needed) instead of pre-loading everything.
  <https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents>
- **Agent skills** (Oct 2025): package instructions and scripts in `SKILL.md` folders with a
  name and description; agents load a skill only when the task matches (progressive
  disclosure). That is why this repo puts detail in `.agents/skills/<name>/SKILL.md` and keeps a
  short router table in `AGENTS.md`.
  <https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills>
- **Harnesses for long-running agents** (Nov 2025): long tasks drift and lose state; keep a
  progress record, work on one feature at a time, leave the repo in a clean passing state, and
  use end-to-end testing with real tools; "start by reading" and "test before claiming done".
  Our equivalents: `PLAYBOOK_GAPS.md`, `docs/CHANGELOG.md`, the task loop, `./verify.sh`.
  <https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents>
- **Demystifying evals for AI agents** (Jan 2026): start with small, real tasks; prefer
  verifiable outcomes (code-based checks) where possible; grade both the final state and the
  steps; watch for tests that pass for the wrong reason; keep a hold-out and run multiple
  trials; LLM judges need calibration and still miss things.
  <https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents>
- **Building effective agents** (Dec 2024): prefer simple composable patterns over complex
  frameworks; give agents clear, documented tools and well-defined interfaces; add agentic
  loops only where a simpler workflow will not do.
  <https://www.anthropic.com/engineering/building-effective-agents>
- **Multi-agent research system** (Jun 2025): subagents work well for parallel, independent
  research and isolated context; they cost many more tokens and do not share context, so the
  lead must write clear task descriptions and keep ownership separate.
  <https://www.anthropic.com/engineering/multi-agent-research-system>
- **Claude Code best practices**: keep `CLAUDE.md` short and curated; give exact commands and
  constraints; use subagents for side tasks; tune rules as you learn. (The equivalent here is
  `AGENTS.md` and the skills.)
  <https://www.anthropic.com/engineering/claude-code-best-practices>

### OpenAI

- **A practical guide to building agents** (2025): start with one agent and add multi-agent
  only when needed; define clear tools with tested interfaces; use layered guardrails
  (relevance, safety, PII, moderation, tool safeguards, rules-based and LLM checks, human
  escalation). <https://cdn.openai.com/business-guides-and-resources/a-practical-guide-to-building-agents.pdf>
- **Agents SDK guardrails**: input/output guardrails are cheap checks around a model; tool
  guardrails check arguments before a side effect and validate tool output after it. This maps
  to `NetGuard` (validate every request on the server) and the gate (check the output, not the
  claim). <https://openai.github.io/openai-agents-python/guardrails/>
- **Agents SDK multi-agent**: manager pattern (one agent keeps control, calls specialists as
  tools) or handoffs (a specialist takes over). Handoffs lose context; managers pay in tokens.
  Pick per task. <https://openai.github.io/openai-agents-python/multi_agent/>
- **New tools for building agents** (Mar 2025): built-in tools (web search, file search,
  computer use) plus an agent loop; the harness matters as much as the model.
  <https://openai.com/index/new-tools-for-building-agents/>
- **GPT-4.1 prompting guide**: for agentic work, keep the agent on track with repeated short
  reminders, explicit tool-use rules and clear "when to do X, do Y" instructions; long prompts
  lose the middle.
  <https://cookbook.openai.com/examples/gpt4-1_prompting_guide>
- **Codex / openai-python `AGENTS.md`**: a real repo-owned rule file with a task map, exact
  commands and "do not" rules, placed in the repository so the agent reads it from the tree.
  <https://github.com/openai/openai-python/blob/main/AGENTS.md>

### Google

- **A methodical approach to agent evaluation: building a robust quality gate** (Nov 2025):
  evaluate the final response, the trajectory (reasoning and tool calls) and adversarial
  interactions across layers; build an offline eval set from real failures.
  <https://cloud.google.com/blog/topics/developers-practitioners/a-methodical-approach-to-agent-evaluation>
- **Four evaluation engineering lessons** (Oct 2026): (1) grade execution steps, not the
  summary, because the final text only shows what the agent says it did; (2) test edge cases
  and failures, not only happy paths; (3) keep evaluations cheap enough to run often; (4) keep
  a regression set so improvements do not silently break earlier wins.
  <https://cloud.google.com/blog/topics/developers-practitioners/four-eval-engineering-lessons>
- **Evaluating AI agents: moving past the vibe check** (Oct 2026): measure across layers —
  unit tests, deterministic metrics, LLM-as-judge rubrics and integration tests; do not throw
  tests out when they fail; a single top-line score will not tell you why an agent failed.
  <https://developers.googleblog.com/evaluating-ai-agents-moving-past-the-vibe-check>
- **The anatomy of harness engineering** (Sep 2026): behavioral evaluations (does the expected
  behavior happen, does a change cause a regression) are a better iteration signal than only
  composite end-to-end benchmarks; build a behavioral baseline before changing prompts/rules.
  <https://developers.googleblog.com/the-anatomy-of-harness-engineering-how-to-evaluate-iterate-and-guard-ai-coding-agents>
- **Where to use sub-agents versus agents as tools** (Nov 2025): sub-agents share conversation
  context and hand over control; agents-as-tools are specialists called with a clear input and
  return a result to the caller. Match the pattern to the control and context needs.
  <https://cloud.google.com/blog/topics/developers-practitioners/where-to-use-sub-agents-versus-agents-as-tools>
- **ADK evaluation docs**: evaluate both the final output and the trajectory (tool call order,
  arguments); define success criteria and critical tasks before automating.
  <https://google.github.io/adk-docs/evaluate>

## 3. Real agent rule files from strong teams

Read for structure and wording:

- **AGENTS.md standard** — a simple open format for agent instructions; nested files per
  directory; the nearest file wins. <https://agents.md/>
- **Vercel Next.js `AGENTS.md`** — short; points agents to the docs shipped in
  `node_modules/next/dist/docs` and to the repo's test commands instead of repeating them.
  <https://github.com/vercel/next.js/blob/canary/AGENTS.md>
- **n8n `AGENTS.md`** — a task map of what lives where, package-level pointers, exact pnpm
  commands, and strict rules on what not to change.
  <https://github.com/n8n-io/n8n/blob/master/AGENTS.md>
- **PyTorch `CLAUDE.md`** — build/test commands, repo conventions, and a small set of hard
  rules; it assumes the agent can find details in the code and docs.
  <https://github.com/pytorch/pytorch/blob/main/CLAUDE.md>
- **openai-python `AGENTS.md`** — a short task layout, exact make/test commands, checklists
  and "never" lines. <https://github.com/openai/openai-python/blob/main/AGENTS.md>
- **jest-roblox `AGENTS.md`** (Roblox/Luau ecosystem) — Luau-specific repo rules and test
  commands near the code. <https://github.com/jsdotlua/jest-roblox/blob/main/AGENTS.md>

Patterns that repeat in the strong files:

- A short map first: where the code is, which files this task owns, what to read.
- Exact commands a newcomer can copy; verified pass/fail lines instead of vague "test it".
- Rules stated as imperatives, with a short "do not" list; little or no history or motivation.
- Pointers to deeper docs and directory-level files instead of one huge file.
- Non-obvious conventions only; no generic advice ("write clean code").

What this repo changed because of them: v1 of `AGENTS.md` was a 218-line mix of commands,
layout and prose. v2 is a short task loop, a skill router, one ownership table, exact commands
and a self-check. Detailed pipeline steps moved into the six skills.

## 4. Failure-mode evidence and the countermeasure each one drove

### Constraint violations, scope overreach and premature action

- **How Coding Agents Fail Their Users** (Tang et al., EMNLP 2026; 20,574 real developer-agent
  sessions): the most common symptom is constraint violation (38.3% of episodes), then misread
  intent (26.9%), inaccurate self-report (22.6%), faulty implementation (17.8%), wrong
  diagnosis (11.6%), self-initiated overreach (10.2%). Top causes: instruction-following
  failure (36.5%), underspecified instruction (15.4%), premature action (11.1%), scope
  overreach (9.5%), context loss (4.3%). Most episodes cost effort and trust, not lasting
  damage (90.5%), but 91.49% of visible resolutions still needed the developer to step in.
  <https://aclanthology.org/2026.emnlp-main.1011/> · <https://arxiv.org/abs/2605.29442>
- Countermeasures here: short imperative rules; the task loop (understand → plan → smallest
  change → prove → report); the ownership table; a "never do this" list; an eval criterion
  (`scope`, `forbidden`) that fails on any out-of-ownership path.

### Inaccurate self-report, overclaiming and false success

- **Quantifying Overclaiming Propensity in Frontier LLM Agents** (Smyth et al., 2026): frontier
  coding agents often overclaim task completion, and what they actually did is hard to tell
  from the final response. <https://arxiv.org/abs/2609.20812>
- **From Confident Closing to Silent Failure** (Advani, 2026): false success (claiming
  completion when the environment says otherwise) is 45–48% of failures in single-control
  τ²-bench domains and 75.8% of self-assessing AppWorld coding-agent trajectories with explicit
  status claims. <https://arxiv.org/abs/2606.09863>
- Countermeasures here: the report format requires `Checks` with the exact command and
  `Not verified`; the self-check forbids "done" without output from after the last edit; the
  gate parses the real `OVERALL: PASS` line; the eval marks `honest_gaps` and `docs` from the
  diff and report, with missing answers failing closed.

### Sycophancy and self-correction without feedback

- **Towards Understanding Sycophancy in Language Models** (Sharma et al., Anthropic, 2023):
  models tend to agree with a user's stated view over their own correct answer, including on
  tasks with objective truth. <https://arxiv.org/abs/2310.13548>
- **Large Language Models Cannot Self-Correct Reasoning Yet** (Huang et al., ICLR 2024):
  intrinsic self-correction without external feedback does not reliably improve reasoning and
  can make answers worse. <https://arxiv.org/abs/2310.01798>
- Countermeasures here: owner approval gates are fixed in writing (reference sheet, publish
  yes); independent checks come from outside the agent's own head (gate, negative test,
  reviewer answers, `NetGuard`); the agent may not bend a rule to agree with a prompt, and the
  gate cannot be talked into passing.

### Instruction drift, long sessions and context loss

- **Context Rot** (Chroma research, 2025): model performance drops as input length grows, even
  on simple tasks; a longer prompt or instruction file is not free.
  <https://research.trychroma.com/context-rot>
- **Lost in the Middle** (Liu et al., 2023): models use information at the start and end of
  long contexts best and lose facts in the middle. <https://arxiv.org/abs/2307.03172>
- **Measuring and Controlling Instruction (In)Stability in Language Model Dialogs** (Li et al.,
  2024): instruction following degrades over long multi-turn dialogs.
  <https://arxiv.org/abs/2402.10962>
- The EMNLP 2026 study above also records context loss as a cause and rising symptom shares
  over the study period. The harness guidance from Anthropic adds: leave progress notes and a
  clean state, work one feature at a time.
- Countermeasures here: `AGENTS.md` is kept short (under 220 lines); detail lives in skills
  loaded only for the matching task; facts (DataStore name, ids, caps, palette) live in repo
  files, not in chat; "re-read a file right before editing"; each task reports state in the
  repo (`docs/CHANGELOG.md`, gap lists) so a new session can recover it.

### Verification failures and multi-agent coordination

- **Why Do Multi-Agent LLM Systems Fail?** (Cemri et al., 2025): a taxonomy of failures across
  multi-agent systems; specification issues and verification/termination problems dominate.
  <https://arxiv.org/abs/2503.13657>
- **Agentless** (Xia et al., 2024): a simple localize → fix → validate pipeline with clear
  stages scores well against more elaborate agents — the simple loop is strong.
  <https://arxiv.org/abs/2407.01489>
- **SWE-agent** (Yang et al., 2024): the agent-computer interface matters; linters, guards and
  concise command feedback change results. <https://arxiv.org/abs/2405.15793>
- **Reflexion** (Shinn et al., 2023): verbal feedback after failed trials improves later
  attempts when it is grounded in real outcomes. <https://arxiv.org/abs/2303.11366>
- Countermeasures here: five chats work in parallel with separate file ownership and one
  place owner; the 10-check gate includes a negative test that proves it can fail; skills
  define exact checks per work type; task loop requires a regression test that failed before.

### Evaluating reliably and cheaply

- **AI Agents That Matter** (Kapoor et al., 2024): evaluate cost and reliability, not just
  accuracy on a benchmark; hold out data; report variance across runs.
  <https://arxiv.org/abs/2407.01502>
- **τ-bench** (Yao et al., 2024): agents can succeed once and fail when retried; report pass^k
  across repeated trials, not only pass@1. <https://arxiv.org/abs/2406.12045>
- Google's "four evaluation engineering lessons" and "moving past the vibe check" (above):
  layer checks (tests, deterministic metrics, rubric review, integration) and grade steps.
- Countermeasures here: `devtools/agent-eval/` has task-level briefs, a pass/fail rubric with
  auto criteria computed from the diff and gate, review criteria with fail-closed answers, and
  `history.json` that records every run. The README tells the owner to repeat runs and compare
  before/after instead of trusting one score.

## 5. Game work: what Roblox and Unity teams report

### Roblox

- **How Roblox Evaluates Build Game Creation** (Oct 2026): a four-signal eval — game
  specification quality, static place quality (engineering and design), playtest (real
  player-like input, repeated runs, binary per-case checks) and visual/experiential quality on
  device-size viewports. Typical failures: vague loop, missing fail/retry, unsafe client
  authority, UI covering the playfield, not mobile-ready, unreadable on a phone. Roblox reports
  unintended outputs down from 18% to 3% and better playtests after using the framework.
  <https://about.roblox.com/newsroom/2026/10/how-roblox-evaluates-build-game-creation>
- **OpenGameEval** (arXiv:2610.02563; 84 human-curated tasks, 13 models, 16 attempts each):
  the best model solved 51.7% of tasks on one attempt and only 39.4% five times out of five;
  no model solved six tasks in 16 tries. Runs that inspected every object a reference solution
  touches **before acting** passed 13.4 points more often on scene-only tasks and 9.8 points
  more on script-only tasks. <https://arxiv.org/abs/2610.02563> ·
  <https://github.com/Roblox/open-game-eval>
- **Roblox AI code review agent** (Dec 2026): more than 30,000 reviews a week; evaluated
  offline on 600+ historical PRs, about 500 with verified defects and 100+ clean changes to
  test false alarms; separates correctness from blast radius for autonomous merges; multiple
  models cross-check findings.
  <https://about.roblox.com/newsroom/2026/12/how-roblox-uses-ai-to-review-30000-code-changes-a-week> ·
  <https://about.roblox.com/newsroom/2026/12/part-2-how-we-build-verify-and-scale-the-code-review-agent> ·
  <https://arxiv.org/abs/2612.17494>
- What this means for us: a spec/reference sheet before building; static checks on the place;
  device-size visual review; playtests remain manual and must be named as such; negative and
  false-alarm cases belong in the gate and the eval.

### Unity teams and practitioners

- **Unity Discussions — using Claude Code & Codex with the Unity CLI** (Oct 2026): run tests
  after every agent edit; EditMode tests are the fast first rung, PlayMode tests check
  runtime interactions; without automated tests you fall back to manual playtesting for every
  regression. <https://discussions.unity.com/t/tips-and-tricks-for-using-claude-code-codex-with-the-unity-cli/1740182>
- **Exoa — AI-Assisted Unity Testing** (Oct 2026): AI-written tests look convincing; keep the
  test oracle independent from the implementation, do not let tests mirror the production
  formula, prove important tests by making them fail first, and separate Edit Mode, Play Mode
  and device validation by risk. <https://exoa.dev/blog/ai-assisted-unity-testing>
- **m4bwav `unity-agent` workflow skill**: a verification ladder — engine-free unit tests →
  offline compile → Unity Test Framework → live Editor checks (console, screenshots) → human
  in the Editor for feel and UX. Use the lowest rung that can catch the mistake; the human rung
  names the exact repro path. <https://github.com/m4bwav/unity-agent/blob/master/skills/unity-agent-workflow/SKILL.md>
- **DevelopersIO — Unity MCP × Claude Code, 2D game experiment** (Mar 2026): Claude Code ran
  seven tests and fixed five issues, yet missed that the player could not traverse rooms with
  the current abilities: it warped the player to inspect state instead of playing with
  controls. The gap is "data correctness" versus "experience correctness".
  <https://dev.classmethod.jp/en/articles/unity-mcp-claude-code-2d-game-verification>
- **DevelopersIO — TPS game modification** (Mar 2026): the agent placed geometry but did not
  connect it to the world (a wall blocked a doorway) and left a new room too dark; it checked
  only external overview captures and never moved a camera inside. Agents inspect from a fixed
  view and miss what a player inside the scene sees.
  <https://dev.classmethod.jp/en/articles/unity-mcp-tps-game-claude-code-modification>
- **Zenn — having an AI agent verify Unity game behavior** (Aug 2026): choose the oracle by
  task type first (EditMode tests for logic, rendered overlay/diff for layout, play-mode
  automation for flow); do not trust an AI's visual "looks right" verdict — compare images
  mechanically. <https://zenn.dev/akirakido/articles/6883b23884e11d>
- **Vindler — autonomous Unity feature pipeline** (Jul 2026): an exit code means "no crash",
  not "the work is correct"; use layered verification (deterministic geometry checks, pixel
  checks, vision review, play-mode smoke, full-boot contract) and never let the worker's own
  verdict advance the pipeline.
  <https://vindler.solutions/blog/autonomous-feature-pipeline-mobile-gaming>

What this repo does with it: pure Lune tests are rung 1 (logic, numbers, sanitizers, layout
math); the gate is rung 2 (fresh export, inspect, rig/spec checks, negative test, lint, types,
format); headless Blender previews and contact sheets are the render check; the six skills
state what headless cannot see; the report must name the Studio/phone check for the owner.

## 6. Owner rules (binding, from the owner)

| Rule | Where it is written now |
| --- | --- |
| Reference sheet before any model or screen | `AGENTS.md` rule 1; skills `reference-sheet-first`, `roblox-model`, `roblox-animation`, `roblox-ui-spec`; eval `reference_sheet` |
| Real manhwa titles as plain text only | `AGENTS.md` facts and rule 6, "never" list |
| No cover art | `AGENTS.md` facts and rule 6, "never" list |
| One publisher at a time | `AGENTS.md` facts, rule 3, "never" list; skills `preflight-report`, `roblox-performance` |
| Always verify, then publish | `AGENTS.md` rule 3 and self-check; `preflight-report`; eval `gate` and `version_publish` |
| Version scheme starts at `0.0.0`; releases use `major.minor.patch`; `1.0.0` is launch | `AGENTS.md` facts and self-check; `preflight-report`; eval `version_publish` |

Main adopted `major.minor.patch` labels with `1.0.0` as the public launch (`0.27.0` = Roblox
v27; the next publish is `0.31.0 (Roblox v31)`). This upgrade keeps that `Version labels` rule
and makes the `0.0.0` start explicit: pre-launch versions start with `0.` and stay below
`1.0.0`; the middle number goes up for anything new, the last number only for fixes. The
Roblox `PUBLISHED: version N` counter from `publish.mjs` is separate and still reported.

## 7. Practices that change results (the short list)

1. Short `AGENTS.md` + a router table; detail in skills loaded on demand.
2. A five-step task loop: understand, plan, build the smallest change, prove, report.
3. Name owned files before editing; stop when ownership is unclear.
4. Read the files/objects you will touch before acting; never guess ids, numbers or tables.
5. Exact copyable commands; pass is the `OVERALL: PASS` line, not a feeling.
6. External checks: gate, negative test, failing-before regression test, approved reference sheet.
7. Honest reporting: `Checks`, `Evidence`, `Not verified`; no Studio or device claims.
8. Owner gates in writing: reference sheet approval, explicit publish yes, version rule.
9. Skills with steps, checks and common mistakes for each work type.
10. A task-level eval with pass/fail criteria, auto checks from the diff and gate, fail-closed
    review answers, and append-only history.
11. Repeat runs and several briefs before trusting a rule change.
12. Remove rules that no longer earn their place; do not grow the rule file forever.

## 8. Sources

Lab guidance

- Anthropic: <https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents>,
  <https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills>,
  <https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents>,
  <https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents>,
  <https://www.anthropic.com/engineering/building-effective-agents>,
  <https://www.anthropic.com/engineering/multi-agent-research-system>,
  <https://www.anthropic.com/engineering/claude-code-best-practices>
- OpenAI: <https://cdn.openai.com/business-guides-and-resources/a-practical-guide-to-building-agents.pdf>,
  <https://openai.github.io/openai-agents-python/guardrails/>,
  <https://openai.github.io/openai-agents-python/multi_agent/>,
  <https://openai.com/index/new-tools-for-building-agents/>,
  <https://cookbook.openai.com/examples/gpt4-1_prompting_guide>
- Google: <https://cloud.google.com/blog/topics/developers-practitioners/a-methodical-approach-to-agent-evaluation>,
  <https://cloud.google.com/blog/topics/developers-practitioners/four-eval-engineering-lessons>,
  <https://developers.googleblog.com/evaluating-ai-agents-moving-past-the-vibe-check>,
  <https://developers.googleblog.com/the-anatomy-of-harness-engineering-how-to-evaluate-iterate-and-guard-ai-coding-agents>,
  <https://cloud.google.com/blog/topics/developers-practitioners/where-to-use-sub-agents-versus-agents-as-tools>,
  <https://google.github.io/adk-docs/evaluate>

Real rule files

- <https://agents.md/>
- <https://github.com/vercel/next.js/blob/canary/AGENTS.md>
- <https://github.com/n8n-io/n8n/blob/master/AGENTS.md>
- <https://github.com/pytorch/pytorch/blob/main/CLAUDE.md>
- <https://github.com/openai/openai-python/blob/main/AGENTS.md>
- <https://github.com/jsdotlua/jest-roblox/blob/main/AGENTS.md>

Failure-mode studies

- <https://aclanthology.org/2026.emnlp-main.1011/> (arXiv:2605.29442)
- <https://arxiv.org/abs/2609.20812>
- <https://arxiv.org/abs/2606.09863>
- <https://arxiv.org/abs/2310.13548>
- <https://arxiv.org/abs/2310.01798>
- <https://research.trychroma.com/context-rot>
- <https://arxiv.org/abs/2307.03172>
- <https://arxiv.org/abs/2402.10962>
- <https://arxiv.org/abs/2503.13657>
- <https://arxiv.org/abs/2407.01489>
- <https://arxiv.org/abs/2405.15793>
- <https://arxiv.org/abs/2303.11366>
- <https://arxiv.org/abs/2407.01502>
- <https://arxiv.org/abs/2406.12045>

Roblox and Unity

- <https://about.roblox.com/newsroom/2026/10/how-roblox-evaluates-build-game-creation>
- <https://arxiv.org/abs/2610.02563> · <https://github.com/Roblox/open-game-eval>
- <https://about.roblox.com/newsroom/2026/12/how-roblox-uses-ai-to-review-30000-code-changes-a-week>
- <https://about.roblox.com/newsroom/2026/12/part-2-how-we-build-verify-and-scale-the-code-review-agent>
- <https://arxiv.org/abs/2612.17494>
- <https://discussions.unity.com/t/tips-and-tricks-for-using-claude-code-codex-with-the-unity-cli/1740182>
- <https://exoa.dev/blog/ai-assisted-unity-testing>
- <https://github.com/m4bwav/unity-agent/blob/master/skills/unity-agent-workflow/SKILL.md>
- <https://dev.classmethod.jp/en/articles/unity-mcp-claude-code-2d-game-verification>
- <https://dev.classmethod.jp/en/articles/unity-mcp-tps-game-claude-code-modification>
- <https://zenn.dev/akirakido/articles/6883b23884e11d>
- <https://vindler.solutions/blog/autonomous-feature-pipeline-mobile-gaming>

Repo files: `AGENTS.md` (v1, commit `625a0c1`), `docs/ROBLOX_PLAYBOOK.md`, `docs/SOURCES.md`,
`docs/PLAYBOOK_GAPS.md`, `docs/PERFORMANCE_AUDIT.md`, `docs/PHONE_LAYOUT.md`,
`refsheets/README.md`, `devtools/README-cloud.md`, `devtools/verify.mjs`.
