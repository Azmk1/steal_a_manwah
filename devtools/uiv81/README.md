# devtools/uiv81 — UI panel art pass V81 (0.81.0)

Design, image assets and theme module for the on-screen panel art. **No `Place1.rbxl` edit in
this pass, no `publish.mjs`, no 3D parts** (part budget stays at 2,979 of 3,000).

| File | Role |
| --- | --- |
| `make_uiv81_art.py` | Draws the 45 PNG assets into `assets/ui_v81/`, then renders the six 390×844 panels, the contact sheet and the reference sheet into `promo/uip_art_v81/` from those saved files |
| `ReplicatedStorage.GuiTheme.luau` | `GuiTheme` plus `GuiTheme.Art` (palette hex, radius, border, glow, spacing, layout, icon style, type floor, asset ids, slices, icons, six panel maps, image uses) and `imageUrl` / `slice` / `panelArt` |
| `apply_uiv81.luau` | Idempotent place patch: sets `ReplicatedStorage.GuiTheme` source only. Dry run by default, `--apply` writes |
| `uiv81_tests.luau` | Lune checks: theme numbers, frame and icon references, asset size limit, ImageLabel ratios, 13 px floor, render report, locked rules, apply idempotence |

## Run from `devtools/`

```
python3 uiv81/make_uiv81_art.py            # assets + renders + report (from repo root path)
lune run uiv81/uiv81_tests.luau            # tests (Place1.rbxl is only read)
lune run uiv81/apply_uiv81.luau            # dry run on ../Place1.rbxl
lune run uiv81/apply_uiv81.luau --apply    # write Place1.rbxl
```

After `--apply`: `lune run extract_scripts.luau`, then `./verify.sh`.

## Asset upload (group 5809182)

All 45 files in `assets/ui_v81/` go to Roblox group `5809182` through the stage-art upload
ledger. Put the returned ids into `GuiTheme.Art.AssetIds`. `0` means not uploaded yet and
`GuiTheme.imageUrl` returns `""`, so `HudClient` keeps its vector fallback until the ids are set
and `HudClient` is wired to `GuiTheme.Art` in the next pass.
