---
name: roblox-change-lanes
description: Pick the FAST or GAMEPLAY lane, apply place patches safely and idempotently, run the independent verifier, and write the verification-rung report and handoff for Steal a Manhwa Pack. Cloud only, no Studio.
---

# Change lanes, patch lane and handoff

Use for any task in this repo. Cloud only: no Roblox Studio, no Studio MCP.

## 1. Pick the lane

| Lane | When | Process |
| --- | --- | --- |
| **FAST** | Typo, copy, docs, comment, layout fit, one tunable value, a test-only fix with no behaviour change | Owner does the edit, runs the smallest useful check, says what ran. No plan needed. |
| **GAMEPLAY** | Logic, saves, money, remotes, permissions, new system, new asset, place edit beyond a label, anything you are unsure about | Full steps below. **When unsure, use GAMEPLAY.** |

A FAST change that grows past its lane stops and restarts as GAMEPLAY. Never change a remote,
saved field, price or admin rule in the FAST lane.

## 2. GAMEPLAY lane (cloud)

1. **Start state.** Check `git log --oneline -5`, the user's latest owner note and (if it exists)
   `docs/PROJECT_STATE.md`. Confirm who owns `Place1.rbxl`; read-only checks are always safe, place
   writes are owner only.
2. **Read the owning source.** Change `devtools/<feature>/` sources, never `devtools/extracted/`
   and never another chat's files. New numbers go in pure modules so Lune can load them.
3. **Write the test first.** The new regression test must fail on the old code and pass on the new
   code. Record both runs. For owner-chosen numbers, put the decision in a comment.
4. **Implement.**
   - Pure logic: plain numbers, no `Vector3`/`CFrame` in testable core modules.
   - Place edit: follow the patch lane below (owner only).
   - Server/remote/save change: also run the [security review](../roblox-security-review/SKILL.md).
   - UI change: also run the [UI spec](../roblox-ui-spec/SKILL.md).
   - Map change: also run the [map proof](../roblox-map-proof/SKILL.md).
5. **Verify.** After any place script change: `lune run extract_scripts.luau`, then `./verify.sh`
   from `devtools/`. The gate must end `OVERALL: PASS`. A skipped check is never a pass.
6. **Independent verifier.** Another agent or chat that did not write the change reads the task
   and the diff (not the author's summary), checks the gate output, checks no test was weakened
   and no secret or unrelated file changed. Verdict: `SHIP` or `FIX FIRST` with file/line. The
   place owner still gives the final publish yes.

## 3. Patch lane (place edits, place owner only)

Every place patch is a small program with this contract:

- **Explicit paths.** Input place and output place are named; dry-run is the default, writing
  needs an explicit flag.
- **Anchored edits.** Each edit finds one exact anchor. If the anchor is missing or found twice,
  stop with an error that names the script and the anchor. Do not `string.gsub` the whole tree
  blindly and hope.
- **Stored old values.** Keep the source text or old attributes needed to reverse the edit.
- **Marker attributes.** Mark changed nodes (for example `PreR15`, `GuiRevamp`) so the patch can
  see it already ran.
- **Idempotent.** Run the patch, then run it again on its own output: the second run must change
  zero nodes. If it changes anything, fix the patch before reporting.
- **No silent deletes.** Delete only what is proven unreferenced, and list it in the report.
- **Restore** is the owner's `git checkout -- Place1.rbxl`, never another chat's action.

After writing: `lune run extract_scripts.luau`, then `./verify.sh`.

## 4. Verification rungs (name the one you reached)

| Rung | What it proves | Here |
| --- | --- | --- |
| R0 | Read | you read the code, spec or doc |
| R1 | Compiles / parses | extract, parse, Rojo build if a project exists |
| R2 | Static | Selene, luau-lsp, StyLua, scans |
| R3 | Loads | place loads, inspection report |
| R4 | Headless logic | Lune unit tests on pure modules |
| R5 | Place assertions | R15/spec/place checks, layout and map provers |
| R6 | Real playtest | **desktop/manual only, not available here** |
| R7 | Multi-client / test universe | desktop or OCALE, not used now |
| R8 | Live telemetry | after publish, watch window |

Stop at the rung your tools reach. Do not imply a higher rung.

## 5. Report template (end of every task)

```text
Lane: FAST | GAMEPLAY (verifier: <name/chat> for GAMEPLAY)
Changed: <files and what changed>
Verified: R<n> — <check command> (<result, e.g. OVERALL: PASS 10/10>); test failed before <run>, passes after <run>
Not verified: <what needs Studio / real phone / live purchase, with the exact manual check>
Risks: <what could break or regress>
Revert: <git checkout -- Place1.rbxl / revert commit / apply script and marker>
Release: <not a release | change-list statuses | Saved staged | live + version>
```

Nothing to hide: if a check did not run, write `SKIPPED` and say why, never "passed".

## 6. Handoff / project state

Keep it under 150 lines. Only the place owner edits `docs/PROJECT_STATE.md` if the team creates
it; other chats put the same block in their final reply.

```text
# Project state — <date>
Identity: one line on the place and version label (0.0.0 style)
Works (verified): <feature> — verified <how + rung>, <date>
In progress: <task, owner chat, branch/commit>
Broken / risky: <known failure, repro, last checked>
Decisions: <date> — <decision> — <reason>
Open questions: <question, who can answer>
Do not touch: <files/areas owned by other chats>
Ownership: Place1.rbxl owner = <chat>; publisher = <chat>
Next step: <the one concrete action for the next session>
```

At the start of the next session, check this block against the latest commits before acting; if
they disagree, ask.

## Sources

- [hishambaoom workflow.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/workflow.md) (MIT) — FAST/GAMEPLAY lanes, patch lane, integrator publish.
- [hishambaoom subagents.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/subagents.md) (MIT) — verifier who did not write the change.
- [hishambaoom testing.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/testing.md) (MIT) — fail on base, pass on new; what tests cannot tell.
- [hishambaoom project-state-template.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/project-state-template.md) (MIT).
- [Adam: Prompting and Verifying AI Output](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/Prompting%20and%20Verifying%20AI%20Output.md) (LihFolk Vault V2, CC BY 4.0, adapted) — verification rungs and report fields.
- [Adam: Agent Handoff Notes](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Handoff%20Notes%20-%20Project%20State%20and%20Resume%20Templates.md) (LihFolk Vault V2, CC BY 4.0, adapted).
- [Adam: Pipeline Design Principles](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/Pipelines/Pipeline%20Design%20Principles.md) (LihFolk Vault V2, CC BY 4.0, adapted) — anchors, dry-run, reversible beats careful.
- [Adam: Agent Review Loops and Guardrails in Practice](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/MCP%20and%20Agents/Agent%20Review%20Loops%20and%20Guardrails%20in%20Practice.md) (LihFolk Vault V2, CC BY 4.0, adapted).
