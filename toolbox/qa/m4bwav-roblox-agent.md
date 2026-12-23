# m4bwav roblox-agent

- URL: https://github.com/m4bwav/roblox-agent
- Licence: MIT
- What it does: Five evergreen agent skills for Roblox: safe Studio connection, keeping code on disk, checking Luau without Studio, Open Cloud use, and code review. Includes Python scripts (rbx_check, budget, saved-by-default publish) and structure tests.
- Verdict: keep
- Tested: 2026-12-23 - shallow clone; `python3 tests/check_skills.py` -> `ok: 5 skills, companions, manifests, links and text guards`; `python3 tests/test_scripts.py` -> `Ran 13 tests ... OK (skipped=1)` (the toolchain test skips without the setup-rokit toolchain).
- Use: `python3 tests/check_skills.py`; read `skills/roblox-agent-cloud/SKILL.md` for saved-first upload and release steps.
- Reach for it when: You want saved-by-default release habits, headless Luau checks or skill structure to compare against ours.
