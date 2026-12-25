# devtools/uiv81 — UI panel art pass V81 (0.81.0)

Design, image assets and theme module for the on-screen panel art. The 0.81.0 pass made the
assets and theme; the 0.88.0 UI Art Upload pass puts all 45 images on Roblox (group 5809182,
all Approved), records their ids in `asset_ids.json` and fills `GuiTheme.Art.AssetIds`, then
applies the one `ReplicatedStorage.GuiTheme` ModuleScript source to the place. **No 3D parts**
(part budget stays 2,964 of 3,000); `HudClient` still draws its vector look until 0.89.0.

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

All 45 files in `assets/ui_v81/` are uploaded to Roblox group `5809182` as Image assets with
exact file-stem display names. The uploader is `upload_uiv81.mjs`:

```
node devtools/uiv81/upload_uiv81.mjs              # upload every image not yet Approved
node devtools/uiv81/upload_uiv81.mjs --range 0:15 # small batch (0-based start:end)
node devtools/uiv81/upload_uiv81.mjs --refresh    # re-check recorded moderation only
node devtools/uiv81/upload_uiv81.mjs --dry-run
```

Every id is recorded in `asset_ids.json` (the script saves each id at once and skips Approved
ones on retry) and copied into `GuiTheme.Art.AssetIds`. `0` still means not uploaded yet and
`GuiTheme.imageUrl` returns `""`; all 45 ids are now nonzero, so `imageUrl` returns
`rbxassetid://<id>`. `HudClient` keeps its vector look until the next wiring pass uses the
frames and icons.
