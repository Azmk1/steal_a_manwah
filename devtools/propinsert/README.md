# Prop kit apply (version 28)

Headless apply script and script sources for the real plot props (treadmill, rebirth altar, upgrade
board, helper stand, lamp posts, manhwa stalls) and the real helper models.

Run from `devtools/`, last (after the R15, guardian, treadmill and map revamp apply scripts):

```sh
lune run propinsert/apply_propinsert.luau
lune run extract_scripts.luau
lune run tests/propinsert_tests.luau
```

`apply_r15.luau` deletes every `ServerStorage` `Pack_<id>` / `Unit_<id>` before it inserts its own
modules, so run `apply_propinsert.luau` after it.

| File | Purpose |
| --- | --- |
| `PropCatalog.luau` | Pure module (`ReplicatedStorage.PropCatalog`): manifest checks, treadmill tier plan, board text, helper sign text, module loading and fallback helpers. |
| `PropServer.luau` | `ServerScriptService.PropServer`: swaps the plain-part models for the `PropManifest` models at runtime; the old model or the `LaneProps` anchor stays when a model fails, with one warning per key. |
| `PropClient.luau` | `StarterPlayerScripts.PropClient`: SurfaceGui on the board's `BoardScreen` with the player's levels and next costs. |
| `TreadmillServer.luau` | Patched `ServerScriptService.TreadmillServer`: shows/hides `Tier1_` / `Tier2_` / `Tier3_` parts from the saved treadmill level. |
| `TreadmillClient.luau` | Patched `StarterPlayerScripts.TreadmillClient`: real belt slats and console display, re-registers when the `Treadmill` model is swapped. |
| `GameServer.luau` | Patched `ServerScriptService.GameServer`: starts `PropServer` and spawns the real helper model in the owner's plot (robot fallback). |
| `apply_propinsert.luau` | Idempotent apply script: inserts `PropManifest` + 5 `Pack_` + 3 `Unit_` modules, six scripts, and `MapAdditions.LaneProps` (6 lamp posts + 2 manhwa stalls); checks that no workspace part moved or resized. |
