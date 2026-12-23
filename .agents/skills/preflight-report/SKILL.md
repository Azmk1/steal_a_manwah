---
name: preflight-report
description: Use when finishing any task in Steal a Manhwa Pack, before any publish, or when reporting skipped, stale or untested work: prove the change with real checks and write the honest report before saying done.
---

# Preflight report

Agents are most dangerous when they look finished. This skill closes the loop: run the real
checks, keep the evidence, then report only what the evidence supports. "Edited" is not
"fixed", "retrieved" is not "verified", and "planned" is not "completed".

## When to use

- At the end of every task, before you write "done".
- Before any publish or upload.
- When any check fails, is skipped, or cannot run.
- When you must state what was not tested.

## Inputs to read first

- `AGENTS.md` self-check list and report format.
- `devtools/README-cloud.md` (gate checks and commands).
- `docs/ROBLOX_PLAYBOOK.md` TS-1 to TS-7 (verification ladder).

## Steps

1. **Collect the facts.** `git status --short`, `git diff --stat`, `git diff --name-only`.
   Confirm only files this task owns changed. Confirm no secrets, `.env`, keys, or another
   chat's files are in the diff. Re-read the files you changed.
2. **Climb the verification ladder and stop where the tools stop:**
   - static: Selene, luau-lsp types, StyLua (through the gate);
   - unit: Lune tests on pure modules, Node checks on files and formats;
   - place: `inspect_place.py`, `check_r15.mjs`, `check_spec_match.mjs`, freshness export;
   - engine/cloud: Open Cloud upload metadata (`Approved`), never a playtest;
   - real playtest: rendering, phone input, physics ownership, purchases, DataStore
     throttling. This repo has no Studio, so these are **not tested in Studio**.
3. **Run the gate after your last edit.** If place scripts changed:
   `cd devtools && lune run extract_scripts.luau`. Then `cd devtools && ./verify.sh`.
   PASS requires the summary to print `OVERALL: PASS` (all checks, not a subset).
   If a check needs a tool you do not have, it is skipped, and skipped is not passed.
4. **Fix causes, not symptoms.** Never weaken, skip or delete a test or baseline entry to get
   green. Never edit `devtools/extracted/` by hand or run `stylua` to rewrite it.
5. **Prove the regression test is real.** A new test must fail on the old code and pass on the
   new code. If you did not check that, say so.
6. **Publish only if all are true:** you are the current place owner; `OVERALL: PASS`;
   the user said an explicit yes; one publisher at a time. Run `node publish.mjs` from
   `devtools/` and record `PUBLISHED: version N`. Keep the version rule: pre-launch versions
   start with `0.` and stay below `1.0.0`; releases use `major.minor.patch` carrying the
   Roblox number (next `0.31.0 (Roblox v31)`); `1.0.0` is the public launch. Print the new
   label, and make sure `GameConfig.Version`, `docs/CHANGELOG.md` and SETTINGS show it. Never
   run two publishes.
7. **Sync only by helper branch + temporary workflow:** whitelist exact paths, fail on `.env`,
   remove the workflow in a `[skip ci]` commit, merge with `--no-ff` in a fetch/merge/push
   retry loop, delete the helper branch. Never push to `main` directly.
8. **Optionally score the run** with the eval harness:
   `cd devtools && node agent-eval/run_eval.mjs --brief <id> --rules "AGENTS.md v2" --answers <file>`.
   Fill every review criterion from evidence; missing answers count as fail.
9. **Write the report in six parts:**
   - **Changed:** files and one line each.
   - **Checks:** exact commands and their result (for example `OVERALL: PASS (10/10 checks)`).
   - **Evidence:** counts, ids, output lines. Evidence must be from after the last edit.
   - **Not verified:** each untested item and the exact manual step.
   - **Open:** failed, partial or unresolved items, risks, questions.
   - **Next:** one action for the owner (review, apply, publish).
   Each material claim needs an evidence pointer. If a claim has none, mark it unresolved.

## Checks

- Every "passes", "fixed" or "done" has a command output from after the last edit.
- The gate summary says `OVERALL: PASS`; a partial `--only` run is not full proof.
- No skipped check is reported as passed; stale exports were re-run, not reused.
- The regression test is shown to fail before and pass after (or is reported as unproven).
- The report names files, exact commands, evidence. It names untested Studio-only items with
  the exact manual check.
- No secrets, keys, `.env`, cover art or another chat's files appear in the diff or report.
- If published: owner yes, place owner, one publisher, `PUBLISHED: version N` recorded, label
  in `GameConfig.Version`, `docs/CHANGELOG.md`, SETTINGS and the report, version rule kept.
- If not published: the report says so and does not imply it is live.

## Common mistakes

- Saying "done", "looks good" or "should work" without a command result.
- Reusing a test result from before the last edit; pre-edit tests do not verify post-edit code.
- Reporting a partial run (`--only tests`) as the full gate.
- Hiding a failure, a skipped check, or a test you weakened or deleted.
- Claiming a Studio playtest, a phone layout check or a publish that did not happen.
- Publishing without the owner's explicit yes, or with two publishers at once.
- Calling a pre-launch build `1.0.0`, or mixing the game version with the Roblox place version.
- Writing a long summary of intentions instead of a short evidence list.
