# VFX Editor (VirtualButFake)

- URL: https://github.com/VirtualButFake/vfx-editor
- Licence: MIT
- What it does: Roblox Studio plugin for visual effects: number-sequence and color-sequence editors with Bezier curves, a texture storage system with flipbook support, undo/redo and theme support.
- Verdict: untested - needs PC
- Tested: 2026-12-23 - shallow clone; `rojo build default.project.json -o /tmp/vfxed.rbxm` failed because the `dist` folder is not in the repo, so there is no headless build. Not run: it is a Studio plugin.
- Use: Install the plugin in Roblox Studio on a PC, then edit ParticleEmitter and Beam sequences.
- Reach for it when: A human is tuning VFX properties in Studio on a PC; headless work uses `vfxkit/` and `VfxCatalog.lua`.
