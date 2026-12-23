# VFX pack 2 kit (vfxkit)

Builds, validates and uploads the nine VFX pack 2 textures for Steal a Manhwa Pack (creator group
`5809182`) and records their Roblox Image asset ids. It never edits or publishes `Place1.rbxl`.

| File | Purpose |
| --- | --- |
| `build_vfx2.py` | Generates the nine RGBA PNGs into `textures/` with Pillow + NumPy, and validates alpha, size, power-of-two, transparent border and the 200 KB cap (`--only verify` checks existing files) |
| `upload_vfx2.py` | Uploads missing PNGs as `Image` assets through the Open Cloud Assets API (`ROBLOX_API_KEY` from the environment only), polls moderation, and writes `asset_ids.json` after every upload |
| `textures/*.png` | The nine final textures: two 512×512, one 256×512, two 256×256, one 128×128, one 64×64 and two 32×32; each under 200 KB |
| `asset_ids.json` | Live asset ids, sizes, bytes and moderation state (single source of truth) |
| `../ServerStorage/VfxCatalog.lua` | Pure-data effect kit: id, kind, budget, suggested ParticleEmitter/Beam properties and the low-quality variant |
| `../VFX_GUIDE.md` | Where each effect plays, particle cost at full and low quality, and the low-quality rule |

## Build, upload, verify

```bash
# From the repo root. Needs Pillow + NumPy (devtools/.venv has them in the cloud chat).
python3 vfxkit/build_vfx2.py                 # build all nine + validate
python3 vfxkit/build_vfx2.py --only verify   # validate only
python3 vfxkit/build_vfx2.py --only coin_pop  # rebuild one

# Needs ROBLOX_API_KEY in the environment (never written to a file or printed).
python3 vfxkit/upload_vfx2.py --dry-run
python3 vfxkit/upload_vfx2.py                # skips textures already in asset_ids.json
python3 vfxkit/upload_vfx2.py --refresh      # re-read moderation state from the API
```

`upload_vfx2.py` is restartable: it saves progress after every upload and exits 0 only when every
selected texture is `Approved`. Uploads are sequential. A texture with an id in `asset_ids.json`
is not uploaded again unless `--force` is passed.

## Texture rules

- PNG, RGBA (color type 6, 8-bit), straight alpha, fully transparent border.
- Power-of-two width and height, at most 512 px per side.
- Under 200 KB each.
- Original, wordless art in the game palette (`#F4FAFF` white, `#00D4FF` cyan, `#1E90FF` blue,
  `#FFB627` gold, `#FF8A1F` amber, dark navy smoke with a cyan rim).

## Tests

`devtools/tests/vfx_catalog_tests.luau` checks the catalog schema (ids, kinds, property ranges,
keypoint curves, easing names, kind-specific fields), the budget fields, the low-quality halving,
the `shouldUseLowQuality` rule, the asset_ids.json match (all `Approved`) and the PNG headers.
It is listed in `devtools/verify.mjs` and runs with the rest of the gate.
