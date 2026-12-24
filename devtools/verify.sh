#!/usr/bin/env bash
# One-command headless verification gate for Steal a Manhwa Pack (Linux / macOS).
# Runs verify.mjs: freshness, inspect_place.py, check_r15.mjs, check_spec_match.mjs, Lune tests, launch_check.mjs (15 launch checks), perf budget gate (perf-budget: parts, draw-call proxies, per-frame loops, per-player bytes), save soak gate (save-soak: 40 seeded sessions on the real save/load code plus fault injection), gate negative test,
# agent rules test, Selene, luau-lsp type check and stylua --check.
# Flags: --fix re-extracts Place1.rbxl scripts into devtools/extracted/, --only <check,...>
set -euo pipefail

cd "$(dirname "$0")"

# Find lune, selene, rojo, luau-lsp and stylua from Rokkit or a bin folder next to this project.
for dir in "$HOME/.rokit/bin" "$(cd .. && pwd)/bin" "$(cd ../.. && pwd)/bin"; do
	if [ -d "$dir" ]; then
		PATH="$dir:$PATH"
	fi
done
export PATH

node verify.mjs "$@"
