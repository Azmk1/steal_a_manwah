# Flux

- URL: https://github.com/kohltastrophe/flux
- Licence: MIT
- What it does: Declarative, strictly typed reactive UI library for Luau: typed properties, per-frame batched updates, signals, and a small terse syntax.
- Verdict: keep
- Tested: 2026-12-23 - `rojo build default.project.json -o /tmp/flux.rbxm` printed `Built project to flux.rbxm` and wrote 373,907 bytes. Not run inside Roblox (no Studio here).
- Use: `rojo build default.project.json -o flux.rbxm` then require the built module in a UI screen.
- Reach for it when: A new screen needs reactive state-driven UI in Luau and you want types; the existing HUD stays on the plain-instance builder in `devtools/gui/`.
