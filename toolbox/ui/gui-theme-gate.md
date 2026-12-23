# GuiTheme + UI spec gate (own repo devtools/gui, .agents/skills/roblox-ui-spec)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/.agents/skills/roblox-ui-spec
- Licence: Own repo (internal; no public licence file)
- What it does: One resolved UI spec and theme (`GuiTheme.luau`) drive the 390 px phone canvas, text-fit rules, panel sizes and shipped HUD; Lune tests check layout numbers and formatting, and the skill gives the numeric gate (text >= 12 px, taps >= 44 px, gaps >= 8 px, no overlaps, wired sentinels).
- Verdict: keep
- Tested: 2026-12-23 - `cd devtools && lune run tests/gui_tests.luau` printed `LUNE TESTS: 28 passed, 0 failed, 28 total`; `node tests/agent_rules_test.mjs` printed `AGENT RULES TESTS: 20 passed, 0 failed`.
- Use: `cd devtools && lune run tests/gui_tests.luau` after any `GuiTheme` or HUD change; read `.agents/skills/roblox-ui-spec/SKILL.md` before a new screen.
- Reach for it when: Any phone HUD, panel, prompt or layout change needs the palette, sizes and numeric gate in one place.
