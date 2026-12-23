#!/usr/bin/env bash
# One-command headless verification for Steal a Manhwa Pack (Linux / macOS).
# Runs inspect_place.py, the Lune logic tests, and Selene through verify.mjs.
set -euo pipefail

cd "$(dirname "$0")"

# Find lune and selene from Rokkit or a bin folder next to this project.
for dir in "$HOME/.rokit/bin" "$(cd .. && pwd)/bin" "$(cd ../.. && pwd)/bin"; do
	if [ -d "$dir" ]; then
		PATH="$dir:$PATH"
	fi
done
export PATH

node verify.mjs
