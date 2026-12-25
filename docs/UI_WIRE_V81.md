# UI wiring pass V81 — Steal a Manhwa Pack 0.81.0

Wiring plan for the panel art pass (merge `bb8efad`). The art assets, the `GuiTheme.Art` table and the
reference sheet are already on `main`. This pass makes the on-screen HUD and its panels **use** the
9-slice frames and the icon set instead of the vector glass fallback. Design and tooling only: no
`Place1.rbxl` edit, no `publish.mjs`, no live place, no 3D parts (budget 2,979 / 3,000).

Checked against `main` at `bb8efad`: `devtools/extracted/StarterGui.Hud.HudClient.luau` (7,292 lines,
the only GUI script in `StarterGui`; every panel builder lives in it), `devtools/uiv81/ReplicatedStorage.GuiTheme.luau`
(`GuiTheme.Art`, `imageUrl`, `slice`, `panelArt`), `assets/ui_v81/` (45 PNGs) and `docs/UI_TEXT_V80.md`.

Status (0.89.0, Roblox v84): the wiring is applied to `Place1.rbxl` with `uiv81/apply_uiwire_v81.luau --apply`; only `ReplicatedStorage.GuiTheme` and `StarterGui.Hud.HudClient` change, no instances or parts are added, and the part budget stays 2,964 / 3,000.

Locked rules kept: navy glass palette (#051428 → #0a1932, cyan #00d4ff, blue #1e90ff), Montserrat,
sentence case, real manhwa titles as plain text only, free packs only, no PvP, version labels `0.0.0`.

## 1. What gets wired

One helper table `ARTW` (a single top-level local, so the Luau local limit of HudClient is not pushed)
is inserted at the top of `HudClient`, right before the shared glass helpers. It only reads `GuiTheme`:

| Helper | What it does | When an asset id is 0 |
| --- | --- | --- |
| `ARTW.url(name)` | `GuiTheme.imageUrl(name)` behind an `Art.Wire` guard | returns `""` |
| `ARTW.glass(frame, name, fixed)` | Adds a `ScaleType.Slice` `ImageLabel` child ("Art") with `SliceCenter` from `GuiTheme.slice(name)` and sets the `Art` attribute; hides the vector fill, stroke, gradient, ticks and scanlines | returns `nil`, frame keeps the vector look |
| `ARTW.icon(parent, name, pos, size, tint, z, anchor)` | Square `ImageLabel` ("ArtIcon") with `ImageColor3` tint, 1:1 aspect | returns `nil`, glyph text stays |
| `ARTW.tile(frame, iconName, tint)` | Chip tile: `chip` 9-slice plus a centred icon | returns `nil` |
| `ARTW.scrollbar(parent, pos, height)` | `scrollbar_thumb` 9-slice image, 4 × 84, anchored right | returns `nil` |
| `ARTW.panelIcon(kind)` | `GuiTheme.panelArt(kind).icon`, then `Wire.PanelIcon[kind]` | returns `nil` |
| `ARTW.syncPanel(tile, kind)` | Header icon tile: `chip` 9-slice + panel icon for the open panel | returns `nil` |
| `ARTW.setToggle(button, on)` | Sets the `ArtOn` attribute the button style reads | no attribute, no image |
| `ARTW.buttonAsset(button, stateName)` | Picks the button frame for kind + state | not used while the id is 0 |

Asset names are never written as raw ids in `HudClient`. All lookups go through `GuiTheme.imageUrl`,
`GuiTheme.slice`, `GuiTheme.panelArt` and the new `GuiTheme.Art.Wire` table (asset names per role).
`newButton` takes `artKind`, `artOn`, `artFixed`, `artIcon`, `artIconOnly`; `glassCard` takes `art`;
`addRow` takes `artState` (`"normal"`, `"selected"`, `"locked"`, `"well"`).

### Frame and state map (`GuiTheme.Art.Wire`)

| Group | Key | Asset |
| --- | --- | --- |
| `Frame` | `panel`, `header`, `well`, `empty`, `chip`, `accent`, `scrollbar` | `panel_frame`, `panel_header`, `inset_well`, `empty_well`, `chip`, `accent_bar`, `scrollbar_thumb` |
| `Row` | `normal`, `selected`, `locked` | `list_item`, `list_item_selected`, `list_item_locked` |
| `Button` | `primary.normal/pressed/disabled` | `button_primary`, `button_primary_pressed`, `button_disabled` |
| `Button` | `secondary.normal/pressed/disabled` | `button_secondary`, `button_secondary_pressed`, `button_disabled` |
| `Button` | `tab.normal/active/disabled` | `tab_normal`, `tab_active`, `button_disabled` |
| `Button` | `toggle.on/off` | `toggle_on`, `toggle_off` |
| `Bars` | `track`, `fill` | `bar_track`, `bar_fill` |
| `PanelIcon` | 14 panel kinds | `pack`, `shop`, `cardlist`, `units`, `bag`, `rebirth`, `star`, `speed`, `plus`, `settings`, `daily`, `ranks`, `trails`, `summon` |
| `Icons` | 24 icon names | the 24-icon set |

## 2. Where each asset is used

| Asset group | Wired place in `HudClient` |
| --- | --- |
| `panel_frame`, `panel_header` | Panel overlay frame and `HeaderStrip` (9-slice); header icon tile is `chip` + `panelArt(kind).icon` |
| `inset_well` | Settings note row (`addRow(84, "well", true)`) |
| `empty_well` | Leaderboard empty list well (with `ranks` icon) |
| `list_item` / `_selected` / `_locked` | Every `addRow` row: normal by default; leaderboard own row and own footer selected; Speed upgrade rows selected when maxed, locked when not affordable yet (with `lock` icon) |
| `button_primary` / `_pressed`, `button_secondary` / `_pressed`, `button_disabled` | `newButton` + `applyButtonStyle`: `primary`/`danger` → primary art, `secondary` → secondary art, `tab` → tab art, pressed → `_pressed`, `enabled = false` → `button_disabled` |
| `tab_normal`, `tab_active` | Speed / Upgrades tabs (`artKind = "tab"`, `artOn` = active) |
| `toggle_on`, `toggle_off` | HUD `SlowSwitch`, Settings `SlowModeToggle` and `FpsMeterToggle` (48 × 28 toggle art, fixed) |
| `bar_track`, `bar_fill` | Rebirth Speed bar, Level bar, HUD goal bar, Daily goal progress bars, Settings music/effects/ambience sliders (track + fill) |
| `chip` | Panel header icon tile, top bar speed and cash tiles, Rebirth hero tile, helper tile |
| `accent_bar` | `colorBar` accent strip on selected rows, own-rank bar in the leaderboard footer |
| `scrollbar_thumb` | Leaderboard list scroll edge |
| Icons (24) | Panel header tiles (14 kinds), close (`close`), top bar (`speed`, `coin`, `settings`, `plus`), utility row (`trails`, `summon`), Units actions (`eye`, `coin`), leaderboard (`ranks`, `chevron`), upgrade rows (`lock`), Daily claim (`check`), Settings sliders (`music`, `effects`, `ambience`), Settings note (`info`), panel tiles (`units`, `shop`, `rebirth`, `daily`, `pack`, `bag`, `cardlist`, `star`, `summon`, `trails`) |

No icon outside the 24-icon set is used. Vector glyphs (`✕`, `⚙`, `👟`, `💵`, `+`) stay as the
fallback when the matching icon id is 0. Icon-only buttons keep the glyph as fallback text and hide
it when the art image is present (`artIconOnly` / `artOnlyLabel`).

## 3. Type floor, tap targets and 360 px width

- `MIN_TEXT_SIZE` goes from 12 to 13. Every `makeLabel` and `fitLabel` call floors on it, so every
  label is 13 px or more on the 390 × 844 canvas.
- `labelSize` and `minLabelSize` literals below 13 become 13 in the wired script.
- No button size is reduced. The panel close button grows from 36 to 44 px (44 × 44 at `(1,-6,0,3)`),
  the header title moves to x = 54 with width `(1, -112)` to clear the 32 px icon tile and the close
  button. `SlowSwitch` is 52 × 44. `panelTouch` and `GuiLayout.touchTargetSize` keep every other
  panel button at 44 px or more.
- The six panels are re-rendered at 390 × 844 and checked at 360 px wide: uniform scale 0.9231,
  widest label box 241.5 px of 312 px content, 0 clipped boxes.

## 4. Pipeline and files (`devtools/uiv81/`)

| File | Role |
| --- | --- |
| `GuiThemeWire_V81.luau` | `GuiTheme.Art.Wire` table (asset map above), appended before `return GuiTheme` by `build_guitheme_v81.py` |
| `uiv81_wire_block.py` | The Luau helper table `ARTW` inserted into `HudClient` |
| `wire_uiv81.py` | Deterministic patcher: `devtools/extracted/StarterGui.Hud.HudClient.luau` → `devtools/uiv81/StarterGui.Hud.HudClient.luau`; 48 exact-once anchors plus a label size floor pass |
| `StarterGui.Hud.HudClient.luau` | Output: the wired HUD (generated by the patcher, never hand-edited) |
| `ReplicatedStorage.GuiTheme.luau` | Output: 0.81.0 text theme + `Art` + `Wire` (generated by `build_guitheme_v81.py`) |
| `apply_uiwire_v81.luau` | Idempotent place patch: sets `ReplicatedStorage.GuiTheme` and `StarterGui.Hud.HudClient` sources only; dry run by default, `--apply` writes |
| `uiv81_wire_tests.luau` | 40 Lune checks (see section 5) |
| `wire_uiv81_render.py` | Re-renders the six panels from the wired code/assets and writes `promo/ui_wire_v81/` plus the before/after contact sheet |

## 5. Tests (`uiv81_wire_tests.luau`, 40 checks, all pass)

- Wire table: shape, every name exists in `GuiTheme.Art` (no invented asset), covers all 45 assets,
  all six V81 panels and 14 HUD kinds have a set icon.
- Wired HUD: carries the helper block, grows under 400 lines; every image lookup goes through
  `GuiTheme` (`imageUrl` / `slice` / `panelArt`); no raw `rbxassetid` string in the HUD (the only
  base id is an `AnimationId`, not an image).
- Usage: every icon/tile call names an icon in the set; all 24 icons used; all 21 frames used; all
  45 assets used; panel/header/rows/accent/empty well/bars/chip/well drawn as 9-slice art; button
  states, row states and scrollbar wired.
- Runtime helper kit, loaded from the wired HUD and run on fake Roblox objects:
  - missing id (all 0): `glass`, `icon`, `tile`, `scrollbar`, `syncPanel` return `nil`, the vector
    frame stays visible, no child added;
  - id set: 9-slice image with `rbxassetid://<id>`, `SliceType.Slice`, `SliceCenter` 32/96/96,
    vector glass hidden, one `Art` child; square tinted icon; chip + icon tile; 4 × 84 scrollbar;
  - `panelIcon`: six panels from `GuiTheme.panelArt`, HUD kinds from `Wire.PanelIcon`, unknown nil;
  - `buttonAsset`: primary/secondary/tab/toggle × normal/active/disabled; `setToggle` writes `ArtOn`;
  - old theme without `Art`: kit still loads and falls back to vector.
- Type floor: `MIN_TEXT_SIZE = 13`; no `labelSize`/`minLabelSize` under 13.
- Tap targets: close button 44 × 44; `panelTouch` and `touchTargetSize` floors; panel title clears
  the icon tile and close button at 360 wide.
- Apply script: dry run reports no changes on the published place (2 pending changes on a stale copy);
  apply writes once, second run reports no changes; only script sources change (same instance and
  part counts); repo `Place1.rbxl` is unchanged.
- Render output: six wired panels, after sheet, before/after sheet present; report shows 6 panels,
  0 failures, min text 13 px, 360 wide 0 clipped, 0 hidden assets, `wired_used=45`.
- Locked rules + version `0.81.0` in the promo README; `Art.AssetIds` holds the 45 filled ids
  from 0.88.0.

## 6. Renders (`promo/ui_wire_v81/`)

`wire_uiv81_render.py` reads the wired `HudClient` and the built `GuiTheme`, collects the asset names
the wired code asks for (45), renders the six panels at 390 × 844 with the real `assets/ui_v81/*.png`
files, and checks every image a panel draws is one the wired HUD uses. Outputs:
`01_units_390x844.png` … `06_leaderboard_390x844.png`, `contact_sheet_after_390x844.png`,
`contact_sheet_before_after_390x844.png` (before = `promo/uip_art_v81/0N_*.png` on top, after below,
one column per panel), `wire_report.txt`, `README.md`.

## 7. Sync, publisher handoff

Helper branch `sync-ui-wire-v81`, temporary workflow `.github/workflows/sync-ui-wire-v81.yml`
(removed in the same run, `[skip ci]`), merge `--no-ff` into `main`. Only `devtools/uiv81/`,
`promo/ui_wire_v81/`, `docs/UI_WIRE_V81.md` are touched (`assets/ui_v81/` unchanged). `.env`, `bin/`,
`publish.mjs`, `Place1.rbxl` stay out.

Publisher steps once the 45 image ids exist:

1. Put the ids into `GuiTheme.Art.AssetIds` in `devtools/uiv81/ReplicatedStorage.GuiTheme.luau`.
2. From `devtools/`: `lune run uiv81/apply_uiwire_v81.luau` (dry run: expect 2 changes), then
   `lune run uiv81/apply_uiwire_v81.luau --apply`. Run once more: expect `no changes`.
3. `lune run extract_scripts.luau`, `./verify.sh`, then publish by the normal route.

With ids still 0 the wired HUD draws exactly the old vector glass look (helpers return `nil`).

## 8. Not covered

- No `Place1.rbxl` edit, no `publish.mjs`, nothing seen running in Roblox Studio.
- HUD toasts, result pop-up card art and world billboards keep their vector look.
- `SlowSwitch` knob movement stays vector; the toggle art swaps on/off instead.
- The wired render is a Pillow mockup from the same asset PNGs, not a Roblox screenshot; the "before"
  column is the art pass mockup, so both columns share the same asset files.
