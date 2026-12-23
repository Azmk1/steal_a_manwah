# Toolbox - the tool shelf for Steal a Manhwa Pack

One place that lists every reusable tool, repo and skill we have tried for Roblox modeling,
animation, VFX, UI, film and QA. Look here before you search again.

Each entry is one Markdown file in a job folder: `modeling/`, `animation/`, `vfx/`, `ui/`,
`film/`, `qa/`. Every entry has the same seven fields:

```markdown
# Tool name

- URL: https://github.com/owner/repo
- Licence: MIT
- What it does: One or two short sentences.
- Verdict: keep
- Tested: 2026-12-23 - shallow clone + `tool --version` - printed `tool 1.2.3`.
- Use: `tool build -o out.rbxm`
- Reach for it when: One line on the job it is best at.
```

Verdict values: `keep`, `fix`, `drop`, `untested - needs PC`. Use `untested - needs PC` when
the tool needs Roblox Studio, a Windows PC or Blender on a desktop and we could not run it in
the cloud chat. Say that in the `Tested` line too.

## Add a tool

1. Clone the repo shallow (`git clone --depth 1 <url> /tmp/cand/<name>`) and try it for real if
   it runs on Linux: run `--version`, `--help`, build a tiny project, or run its own tests.
   Do not copy the repo's claims into the entry.
2. Check the licence file. Skip dead repos, paid tools and repos with no licence or a licence
   that blocks us. A no-licence repo can still get a `drop` entry so nobody tests it again.
3. Put one file in the right job folder: `toolbox/<job>/<slug>.md`. Use lowercase kebab-case
   for the file name.
4. Fill all seven fields. The `Tested` line must name the exact command and the result. If a
   tool cannot run in the cloud chat, write `untested - needs PC` as the verdict.
5. Run the checker and its test from the repo root:

   ```sh
   node toolbox/check_toolbox.mjs
   node --test toolbox/check_toolbox.test.mjs
   ```

   The checker fails on a missing field, a missing licence, a dead URL, a bad verdict or an
   entry with no test result. `--no-url-check` skips the network check, but the real check
   always fetches every URL.
6. Keep the diff inside `toolbox/`. Do not touch `Place1.rbxl`, `blender/`, `anim/` or any
   other folder.

## Top three picks per job (fast phone-only workflow)

Everything here works from a phone chat: headless cloud tools, no Roblox Studio, no PC.

| Job | Pick 1 | Pick 2 | Pick 3 |
| --- | --- | --- | --- |
| Modeling | `blender/r15_spec.py` + `build_unit.py` (one spec to R15 GLB) | `refsheets/make_refsheet.py` (sheet before build) | `Roblox/tarmac` (asset sync for Rojo projects) |
| Animation | `anim/` R15 kit (`check_poses.py`, `build_animations.py`) | `erdinco467/roblox-anim-tools` (JSON to `.rbxm` with Lune) | `anim2rbx` (FBX/glTF to KeyframeSequence) |
| VFX | `vfxkit/` (textures + `VfxCatalog`) | `roblox-vfxmith` (effect library to copy layer values) | `adnvli/vfxskill` (effect recipes; Studio part needs PC) |
| UI | `.agents/skills/roblox-ui-spec` + `devtools/gui` (spec, gate, `GuiTheme`) | `SyphoDev-yt/roblox-ai-skills` (UI, animation, map rules) | `kohltastrophe/flux` (typed Luau UI library, builds with Rojo) |
| Film | `promo/trailer` + `promo/shorts` (Pillow frames + ffmpeg) | `Pillow` (frames, sheets, contact sheets) | `imageio-ffmpeg` (bundled ffmpeg for MP4 encode) |
| QA | `devtools/verify.sh` gate (Lune tests, Selene, luau-lsp, StyLua) | `Lune` (headless Luau runtime and `.rbxl` reader) | `Rokkit` (pins Rojo, Lune, Selene, StyLua, Wally, luau-lsp) |

## Rules

- One entry = one tool or repo. A repo that needs Studio or Blender GUI is marked
  `untested - needs PC`, not `keep`.
- Notes are not code. Adam Does Roblox's vault notes are CC BY-NC 4.0: read for ideas, credit
  the author, do not copy note text or sell them. Code inside the vault is free to use.
- Re-test before you upgrade a "keep". Put the new date and command in `Tested`.
