# Skills for this repo

Short procedures that load only when the task matches. Read the matching `SKILL.md` first, then
only the files it names. Binding rules are in [AGENTS.md](../../AGENTS.md); the reason behind each
rule is in [docs/ROBLOX_PLAYBOOK.md](../../docs/ROBLOX_PLAYBOOK.md).

| Skill | Use when |
| --- | --- |
| [reference-sheet-first](reference-sheet-first/SKILL.md) | Before any new model, prop, animation or screen (always first). |
| [roblox-model](roblox-model/SKILL.md) | Blender model, R15 rig, prop kit or upload. |
| [roblox-animation](roblox-animation/SKILL.md) | Animation clip, AnimCatalog or playback wiring. |
| [roblox-ui-spec](roblox-ui-spec/SKILL.md) | Phone HUD, panel, prompt or layout; also the UI spec to mockup and numeric gate procedure. |
| [roblox-performance](roblox-performance/SKILL.md) | Memory, FPS, loops, ViewportFrames or streaming. |
| [preflight-report](preflight-report/SKILL.md) | Before "done", before publish, after any failure. |
| [roblox-change-lanes](roblox-change-lanes/SKILL.md) | Any task: pick FAST or GAMEPLAY, patch the place safely, verify, report and hand off. |
| [roblox-map-proof](roblox-map-proof/SKILL.md) | Any new or changed map, zone, spawn, route or arena. |
| [roblox-security-review](roblox-security-review/SKILL.md) | Any remote, save schema, purchase, import or asset upload change. |

All skills are cloud only: no Roblox Studio, no Studio MCP, no device emulator. Where a step needs
Studio, a real phone or a live purchase, the skill says "desktop/manual only" and lists the exact
check for a human. `roblox-change-lanes`, `roblox-map-proof` and `roblox-security-review` were
added in the 2026-12 workflow review ([docs/WORKFLOW_ADOPTIONS.md](../../docs/WORKFLOW_ADOPTIONS.md));
`roblox-ui-spec` keeps its phone-first steps and adds the spec to mockup/gate procedure.
