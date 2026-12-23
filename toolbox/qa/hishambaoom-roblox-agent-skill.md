# hishambaoom roblox-agent-skill

- URL: https://github.com/hishambaoom/roblox-agent-skill-no-README-
- Licence: MIT
- What it does: Drop-in agent skill and scripts for AI-built Roblox games: FAST/GAMEPLAY lanes with an independent verifier, idempotent patch lane, handoff template, studded UI guide, VFX budget rules, security review and model/audio prompts.
- Verdict: keep
- Tested: 2026-12-23 - shallow clone; read `SKILL.md`, `README.md` and the docs list; inspected `scripts/` (organize, viewport, apply-template Luau) and `tools/` (get-lune, MCP probe, example game). No headless test run: its scripts need a Roblox place or Studio.
- Use: Read `docs/workflow.md`, `docs/testing.md` and `docs/security.md` when writing a review or patch plan; reuse the two-lane rule already adopted in `AGENTS.md`.
- Reach for it when: You need a second opinion on workflow, independent verification, patch safety or remote rejection tests.
