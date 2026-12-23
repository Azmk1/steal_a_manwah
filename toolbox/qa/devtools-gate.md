# Repo QA gate (own repo devtools/ + tools/unitpipe)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/devtools
- Licence: Own repo (internal; no public licence file)
- What it does: `verify.sh` runs the whole gate: fresh script export, place report, R15 and spec-match checks, 16 Lune test files, gate negative test, agent-rules test, Selene, luau-lsp types, StyLua check and playbook source links. `agent-eval/run_eval.mjs` scores agent answers against a rubric.
- Verdict: keep
- Tested: 2026-12-23 - `cd devtools && lune run tests/gui_tests.luau` -> 28/28 PASS; `node tests/agent_rules_test.mjs` -> 20/20 PASS; `node tools/unitpipe/check_r15.mjs` -> `R15 CHECK ... PASS` (55 units + 6 guardians). Full `./verify.sh` not run here (needs the full Rokkit toolchain and Python venv).
- Use: `cd devtools && ./verify.sh` (focused: `./verify.sh --only <name>` or `lune run tests/<name>_tests.luau`)
- Reach for it when: Before any publish or after any place script change; it is the pass/fail check for "done".
