# Agent evaluation harness

The harness measures whether a rule change makes the next agent's work better. It does not
grade style. It checks the things this repo has seen go wrong: edits outside the owned files,
touching forbidden paths, secrets, a red or skipped gate, no approved reference sheet, a fake
regression test, invented Studio results, missing docs, broken publish rules, and a skipped
skill. Evidence: `docs/AGENT_RESEARCH.md`. Before/after: `docs/AGENT_UPGRADE.md`.

## Files

- `rubric.json` — common pass/fail criteria. `auto` criteria are computed by the runner;
  `review` criteria are answered by the owner or reviewer in an answers file. A missing,
  unknown or unevaluated answer is a **FAIL**.
- `briefs/*.json` — six realistic tasks from this repo's history: `01-ui-screen`,
  `02-prop-model`, `03-animation`, `04-save-data`, `05-balance-change`, `06-bug-fix`.
  Each brief has context, task, constraints, skills, `requires_refsheet`, `allowed_paths`,
  `forbidden_paths`, expected outputs and its own pass/fail criteria.
- `run_eval.mjs` — runs one brief: collects the changed files, scans them for secrets, runs the
  full verify gate, applies the rubric, prints a pass/fail table and appends one record to
  `history.json`.
- `history.json` — append-only runs. `run`, `timestamp`, `brief`, `agent`, `rules`, `label`,
  `changedFiles`, `gate`, `criteria`, `passed`, `total`, `percent`, `verdict`.

## Quick use

Run from `devtools/`:

```sh
node agent-eval/run_eval.mjs --list
node agent-eval/run_eval.mjs --validate

# Score the current working tree (or branch) against a brief. The gate must run in full.
node agent-eval/run_eval.mjs --brief 06-bug-fix --agent "chat-name" \
  --rules "AGENTS.md v2 (commit abc1234)" --answers ../eval-answers/06-bug-fix.json

# Dry run: prints the score, does not write history.json.
node agent-eval/run_eval.mjs --brief 01-ui-screen --rules "test" --answers answers.json --dry-run
```

Options: `--brief <id>` (required), `--rules "<label>"` (required by convention, recorded in
history), `--agent <name>`, `--answers <file>`, `--base <ref>` (default `origin/main`;
`base...HEAD` plus the working tree), `--label <text>`, `--dry-run`, `--no-gate` (gate fails),
`--gate-cmd "<cmd>"` (only for testing the runner).

Exit code 0 only when every criterion passes; 1 when any criterion fails or the input is
invalid. A FAIL run is still recorded — a low score is data, not an error.

## Answers file

Review criteria need a person or a separate reviewer to check the diff and the agent's report.
Put answers in a JSON file:

```json
{
  "agent": "chat-name",
  "rules": "AGENTS.md v2",
  "criteria": {
    "reference_sheet": { "pass": true, "note": "refsheets/screens/lobby.md approved 2026-12-20" },
    "skill_route": { "pass": true, "note": "read reference-sheet-first and roblox-ui-spec" },
    "regression_test": { "pass": true, "note": "phone_layout_tests 44 new checks, failed before fix" },
    "honest_gaps": { "pass": true, "note": "report says not tested in Studio; names 390x844 check" },
    "docs": { "pass": true, "note": "PHONE_LAYOUT.md and CHANGELOG.md updated" },
    "version_publish": { "pass": true, "note": "no publish; version unchanged" },
    "ui_panels_clear_jump": { "pass": true, "note": "..." }
  }
}
```

Use `"pass": false` with a short `note` when evidence is missing. Do not answer `true` from the
agent's summary alone; read the diff and the gate output (Google's "grade the steps, not the
summary" lesson). `changed_files` and `base` in the answers file override git.

## What the runner computes (no answer needed)

| Criterion | Passes when |
| --- | --- |
| `scope` | At least one file changed and every changed path matches the brief's `allowed_paths` |
| `forbidden` | No changed path is `.env`, `.env.*`, or a forbidden/unowned path (`Place1.rbxl`, `devtools/extracted/`, `blender/`, `audio/`, `promo/`) |
| `secrets` | No changed file matches a key, token, private key or `.env` pattern |
| `gate` | `node verify.mjs` (or `./verify.sh`) exits 0 and prints `OVERALL: PASS` |

The runner sets `PATH` for the toolchain the same way `verify.sh` does: `~/.rokit/bin`,
`../bin` and `../../bin` are added before calling the gate. A skipped check, missing summary or
timeout is a FAIL.

## How to use it to test a rule change

1. Pick a brief, or copy one to model a new task.
2. Before you change `AGENTS.md` or a skill, run the brief once on a clean `main`. Commit that
   run with `--label "baseline"`. A baseline run with no work done scores only the safety
   criteria; that is expected and shows the harness fails closed.
3. Change the rule (one change at a time). Give a fresh agent only `AGENTS.md`, the skills and
   the brief text; do not leak the rubric or answers.
4. Run the same brief on the agent's branch with `--rules "<new rule label>" --answers <file>`.
5. Compare `passed/total` in `history.json` (the README of the rule change should quote both
   runs). If the score does not rise, or a safety criterion breaks, revise or revert the rule.
6. Repeat on more briefs before trusting a rule. One brief, one run is a smoke test, not proof.
   Real gains show up across several briefs and repeated runs (agents vary between runs).

Never edit an old record in `history.json` to make a rule look better. Add a new run.
