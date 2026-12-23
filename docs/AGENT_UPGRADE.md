# Agent rules upgrade: v1 to v2

Scope: documentation, agent rule files, skills and the evaluation harness only. No gameplay,
place or asset files changed. Evidence and sources: `docs/AGENT_RESEARCH.md`. Binding rules:
`AGENTS.md`. Skills: `.agents/skills/*/SKILL.md`. Harness: `devtools/agent-eval/`.

The work is based on current `main` (`8e4aad9`), so the VFX, performance and version-label
work that landed after `625a0c1` is kept.

## Before and after

| | v1 (224 lines on `8e4aad9`; 218 at `625a0c1`) | v2 (213 lines) |
| --- | --- | --- |
| File shape | Facts, commands, file-layout table with long descriptions, 8 rules, definition of done, never list | Task loop, skill router, facts, ownership table, exact commands, 6 rules, self-check, never list, report format |
| Rules | Good rules, told as prose mixed with commands and layout | Same rules, sharper and shorter; detail moved to six skills loaded only for the matching task |
| Skills | None | `reference-sheet-first`, `roblox-model`, `roblox-animation`, `roblox-ui-spec`, `roblox-performance`, `preflight-report` |
| Task loop | Not stated as a loop | Understand → Plan → Build the smallest change → Prove it → Report |
| Done check | 6 "definition of done" boxes | 9 self-check boxes that each demand evidence (diff, gate output, skill read, report lines) |
| Version rule | "Version labels" section (major.minor.patch, 1.0.0 launch) | Start at `0.0.0`; `major.minor.patch` labels carry the Roblox number (next `0.31.0 (Roblox v31)`); `1.0.0` is public launch; in facts, skill, self-check, eval |
| Report | "state not-verified work plainly" | Fixed six-line report: Changed, Checks, Evidence, Not verified, Open, Next |
| Publication | Prose in commands and rules | One place per rule: facts, rule 3, self-check, never list, `preflight-report` skill, eval criteria |
| Measurement | None | `devtools/agent-eval/` rubric + 6 briefs + runner + append-only history; rules test in the gate (9 → 10 checks) |
| Gate docs | Nine checks | Ten checks in `devtools/README-cloud.md`, `verify.sh` header and `verify.mjs` |

## What we added, and why

- **Skill router and six skills.** Progressive disclosure: `AGENTS.md` stays short and each
  task loads one skill with steps, checks, inputs and common mistakes. Evidence: Anthropic
  context engineering and Agent Skills; Google's harness-engineering post; real rule files
  point to deeper docs instead of repeating them.
- **Task loop with understand and plan first.** "Read the files you will touch" is the
  strongest single predictor in OpenGameEval (inspect before acting: +13.4 points on
  scene tasks, +9.8 on script tasks). Understand/Plan also targets wrong diagnosis (11.6%),
  misread intent (26.9%) and premature action (11.1%) in the EMNLP 2026 study.
- **Facts you must not guess**, with the owner rules in one place: DataStore name and key,
  real titles as plain text only, no cover art, upload group, secrets from env only, one
  publisher at a time, and the **version rule**: start at `0.0.0`, releases use
  `major.minor.patch` carrying the Roblox number (next `0.31.0 (Roblox v31)`), `1.0.0` is the
  public launch. This keeps main's "Version labels" rule and makes the `0.0.0` start explicit;
  `GameConfig.Version`, `docs/CHANGELOG.md`, SETTINGS and the report all carry the label.
  `PUBLISHED: version N` from `publish.mjs` is the separate Roblox build counter.
- **File ownership table** replaces the descriptive file layout. One task owns one set of
  files; touching a shared file needs a warning and a minimal diff. Scope overreach (9.5% of
  failure causes) and self-initiated overreach (10.2% of symptoms) are real; the eval's
  `scope` and `forbidden` criteria now fail on any path outside `allowed_paths`.
- **Exact commands**, including `./verify.sh` (full gate), `lune run extract_scripts.luau`,
  `node publish.mjs`, the eval runner, the headless Blender call and the helper-branch sync
  pattern. Real rule files (Next.js, n8n, openai-python, PyTorch) all carry copyable commands.
- **Reference sheet first as the always-first skill.** Matches the owner rule and Roblox's
  Build eval finding that spec quality and static design quality need separate checks. Each
  visual skill repeats the approval gate so a task cannot skip it by not loading the rule 1
  text.
- **Tighter server and save rules:** every remote goes through `NetGuard` with type, range,
  finite value, ownership, state and per-player rate; `UpdateAsync`, session lock, retry,
  sanitize, and no save over a failed load. Evidence: Roblox's static-quality failure list
  (unsafe client authority) and the repo's own `PLAYBOOK_GAPS.md`.
- **Self-check before "done"** with evidence: diff name-only, gate line after the last edit,
  failing-before test, skill read, report lines, publish conditions. Evidence: false success
  in 45–48% of τ²-bench failures and 75.8% of self-assessing AppWorld coding trajectories;
  inaccurate self-report in 22.6% of real sessions; overclaiming in frontier agents.
- **Never-do list**: merged duplicates, added "never claim a Studio playtest", "never report a
  skipped check as passed", "never fix lint by editing `extracted/`", connection and
  ViewportFrame limits, and the git rules.
- **Luau style:** new or edited source starts with `--!strict` (no mass conversion), cached
  animation tracks and `Animator:LoadAnimation`, owned connections, no `loadstring` tricks.
- **Evaluation harness** in `devtools/agent-eval/`: pass/fail rubric, six briefs from repo
  history (UI screen, prop model, animation, save data, balance, bug fix), a runner that
  computes four criteria from the diff and gate and fails closed on missing review answers,
  and `history.json`. Evidence: Anthropic "Demystifying evals", Google "Four evaluation
  engineering lessons" (grade steps, not the summary) and "AI Agents That Matter" / τ-bench
  (repeat runs, cost and reliability).
- **Rules test wired into the gate:** `devtools/tests/agent_rules_test.mjs` checks `AGENTS.md`
  sections and key phrases, line limit (≤220), the six skills' frontmatter and sections, the
  rubric and brief format, and the history format. Evidence: Roblox's code-review agent
  evaluates against historical cases including clean ones so checks do not pass by accident.

## What we removed from v1, and why

- **Rojo bullet** ("no `.project.json` yet; do not report a Rojo build"): no project file
  exists and no task has used one; the honesty rule ("never report a check that did not run")
  already covers it. Toolchain pins stay in `devtools/rokit.toml` and `README-cloud.md`.
- **Full place-apply script list and individual Lune test names:** moved out of the always-on
  file because it duplicated `devtools/README-cloud.md` and `verify.mjs` and goes stale when
  test files are added. Commands now show the pattern and the pointer. Evidence: context rot
  and Lost in the Middle (longer always-on text dilutes the important rules); every strong
  repo rule file points to docs rather than copying them.
- **"File layout" descriptions** ("what it is"): replaced by the ownership table ("who may
  write"). Descriptions of directories remain in `README-cloud.md` and the playbook.
- **"Definition of done" section:** renamed to "Self-check before you say 'done'" and
  rewritten as evidence checks. "Done" framing encourages ticking boxes; false-success
  research shows the failure is claiming completion without checking state.
- **Rule 4 "Small changes, one owner per file" as its own section:** folded into the ownership
  intro and the task loop's "Build the smallest change". No rule was dropped; the section
  numbering is now 1–6 instead of 1–7.
- **Duplicated lines:** "one task = one owner" appeared in the layout table, rule 4 and the
  never list; "never open Roblox Studio / never claim a Studio playtest" appeared in header,
  rules and never list. Each now has one primary place plus at most one short echo where an
  agent will scan for it.
- **`audio/upload_audio_v2.py` example:** removed from the short command list; it stays in
  `audio/README_v2.md`, and the upload pattern (`tools/unitpipe/import_unit.mjs`) still shows
  how env secrets are used.
- **Stale "7 Lune test files" count and old check list:** v2 states the current 16 Lune test
  files and the 10-check gate (9 checks on main plus the new agent-rules check).

Nothing was removed from the core owner rules: reference sheet first, plain-text titles, no
cover art, one publisher, verify then publish, saves, Luau safety and commit rules are all kept
and now repeated in the right skill and eval criterion.

## How to use the eval to check future changes

Full guide: `devtools/agent-eval/README.md`.

```sh
cd devtools
node agent-eval/run_eval.mjs --list
node agent-eval/run_eval.mjs --validate
node agent-eval/run_eval.mjs --brief 06-bug-fix --agent "chat-name" \
  --rules "AGENTS.md v2 + <your change>" --label "after: <rule change>" --answers answers.json
```

1. **Baseline:** run a brief on clean `main` (or before the rule change) and record it.
   First recorded run (run 1, brief `06-bug-fix`, seed baseline on clean main with the brief
   not attempted): **3/12 (25%) — FAIL**. Passing: `forbidden`, `secrets`, `gate`. Failing:
   `scope` (no changed files; the brief was not done) and all eight review/task criteria,
   which fail closed because no answers exist. This is the floor that shows the harness
   refuses to pass unattempted work; it is not a score for the new rules.
2. **Change one rule at a time** in `AGENTS.md` or one skill.
3. **Run a fresh agent** with only the rules, skills and the brief text. Do not give it the
   rubric or the answers file.
4. **Review the diff and gate output yourself** (not the agent's summary), write
   `pass`/`note` answers for every review criterion, then run the same brief with the new
   label. A missing answer counts as FAIL.
5. **Compare in `history.json`.** The runner records `passed/total`, `percent` and `verdict`
   per run; never edit an old run, add a new one. Repeat each brief more than once and use
   more than one brief before you trust a change, because agents vary between runs.
6. **Keep what wins, revert what loses.** If a safety criterion (`scope`, `forbidden`,
   `secrets`, `gate`) drops, revert the rule even if the total rose.

## Files added or changed

- `AGENTS.md` (v2), `docs/AGENT_RESEARCH.md`, `docs/AGENT_UPGRADE.md`
- `.agents/skills/{reference-sheet-first,roblox-model,roblox-animation,roblox-ui-spec,roblox-performance,preflight-report}/SKILL.md`
- `devtools/agent-eval/{README.md,rubric.json,run_eval.mjs,history.json}` and six files in
  `devtools/agent-eval/briefs/`
- `devtools/tests/agent_rules_test.mjs`
- `devtools/verify.mjs`, `devtools/verify.sh`, `devtools/README-cloud.md` (agent-rules check
  added; gate is now ten checks)
