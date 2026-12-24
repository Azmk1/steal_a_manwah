# HUD look spec — System Window (0.39.0, Roblox v39)

Owner brief: the GUI read as "cheap" and "AI-looking". The target is a Solo Leveling "system
window": dark navy glass, thin cyan light edges, sharp corners with small corner ticks, a faint
scanline inside the glass, and one clear accent colour per state. No flat rounded card with a drop
shadow.

All numbers below are the truth in `devtools/gui/GuiTheme.luau` (`GuiTheme.Look`, `GuiTheme.Type`,
`GuiTheme.buttonColors`). Screens read them through the shared helpers in `HudClient` (and
`apply_gui.luau` for the raw touch buttons); no screen hard-codes its own colours or radius.

## 1. Palette (locked, exact values)

| Role | Hex | RGB | Use |
| --- | --- | --- | --- |
| Navy deep | `#051428` | 5, 20, 40 | panel bottom stop, page backdrop |
| Navy mid | `#0a1932` | 10, 25, 50 | panel top stop, header |
| Cyan | `#00d4ff` | 0, 212, 255 | default edge, ticks, normal accent |
| Cyan soft | `#78e2ff` | 120, 226, 255 | hover / active edge highlight |
| Blue | `#1e90ff` | 30, 144, 255 | active fill, primary accent bar |
| Blue deep | `#0c3e8c` | 12, 62, 140 | active fill bottom stop |
| Purple (rare) | `#a855f7` | 168, 85, 247 | rare state edge and accent |
| Purple deep | `#6246b0` | 98, 46, 176 | rare active fill bottom stop |
| Red (warning) | `#ff465a` | 255, 70, 90 | danger buttons, rebirth, sell, errors |
| White | `#f0f8ff` | 240, 248, 255 | normal label text |
| Text | `#e2f0ff` | 226, 240, 255 | body text |
| Muted | `#8eacd0` | 142, 172, 208 | hints, captions |
| Dim | `#546e96` | 84, 110, 150 | disabled edge |
| Disabled text | `#8c9cb8` | 140, 156, 184 | disabled label |
| Ink | `#051224` | 5, 18, 36 | text on a bright badge |

## 2. Panel glass

- **Fill gradient** (90 degrees, top to bottom): `#0a1932` at the top to `#051428` at the bottom.
  `glassTransparency = 0.06` on cards that sit over the world, `0.04` inside a panel. No flat
  colour fill except small solid chips (knobs, number pills, tag pills) that pass a colour.
- **Corner radius**: `3 px` on panels, cards, rows and buttons (`2 px` on the accent bar and small
  tags). No 12–18 px rounded cards, no `UDim.new(1, 0)` pill buttons. Pill radius stays only on
  knobs, progress bars and side badges.
- **Drop shadow**: removed. `addShadow` is a no-op. A panel keeps only a 2 px dark backing
  (`Transparency 0.38`) and a faint cyan outer glow (`Transparency 0.88`) for separation.
- **Header strip**: `#0c2240` to `#0a1932` gradient, 2 px bottom line cyan `#00d4ff` to blue
  `#1e90ff` left to right.

## 3. Border and corner ticks

- **Outer edge**: one `UIStroke`, `1.5 px`, cyan `#00d4ff`, `Transparency 0.14` on panels and
  `0.22` on cards (border mode, so it never paints over the text).
- **Inner well** (scroll content): 1 px cyan edge at `Transparency 0.70`, fill `#040e1e` at
  `Transparency 0.20`.
- **Corner ticks**: two thin `Frame` bars per corner (one horizontal, one vertical), placed flush
  on the corner and pointing inward: `10 px` long and `2 px` thick on panels, `7 px` long and
  `1.5 px` thick on cards and buttons. Colour follows the state edge (`#00d4ff` normal, `#78e2ff`
  hover/active, `#546e96` disabled, `#a855f7` rare), `Transparency 0.08`. They are direct children
  of the panel (names `TickTL_H`, `TickTL_V`, ...), so one panel adds one nested level for them.

## 4. Inner scanline

- **Lines**: 1 px cyan `#00d4ff` frames at `Transparency 0.92` (8% ink), full width, spread at
  equal fractions of the panel height. Count = `clamp(floor(height / 14), 2, 7)`; tall panels use 7
  lines. Named `Scan1..ScanN`, direct children of the panel, drawn under the content.
- **Where**: full panels (settings, units, upgrades, helpers, rebirth, pack results) and cards at
  least 96 design px tall (UNITS preview card, hero cards). Shorter cards (top bar, goal card,
  rows, tiles) get ticks only.
- **SLOW MODE**: when the player attribute `SlowMode` is true, every scanline frame is set
  `Visible = false` and new scanlines start hidden. Ticks and hairlines stay. This keeps SLOW MODE
  as the low-graphics toggle with no per-frame work.

## 5. Five states (one accent each)

| State | Fill top → bottom | Edge | Edge transp. | Label | Accent |
| --- | --- | --- | --- | --- | --- |
| normal | `#0e2240` → `#051428` | `#00d4ff` | 0.22 | `#f0f8ff` | cyan `#00d4ff` |
| hovered | `#143662` → `#06162e` | `#00d4ff` | 0.00 | `#ffffff` | cyan soft `#78e2ff` |
| active | `#1e90ff` → `#0c3e8c` | `#78e2ff` | 0.00 | `#ffffff` | cyan `#00d4ff` |
| disabled | `#18243a` → `#0c1426` | `#546e96` | 0.45 | `#8c9cb8` | dim `#546e96` |
| rare | `#2a1550` → `#0a0c22` | `#a855f7` | 0.05 | `#f3e8ff` | purple `#a855f7` |

- **normal**: idle buttons, cards, rows. Navy glass, cyan edge and ticks.
- **hovered**: desktop mouse-over only (`MouseEnter`). Lighter navy, full-strength cyan edge and
  ticks. Instant colour change, no tween.
- **active**: `MouseButton1Down` / held press and the selected tab or toggle. Blue fill, soft cyan
  edge. The only tween is the existing 0.94 press scale.
- **disabled**: unaffordable or maxed buy buttons. Slate fill, dim edge, grey label.
- **rare**: Epic-and-up cards and results tiles. Purple edge, purple ticks, dark violet fill.
- **Warning (danger)**: red `#ff465a` edge and ticks on danger buttons (rebirth, sell, mute),
  fills `#401220` → `#140810`, hovered `#601a2c` → `#1a0a14`, active `#d2364c` → `#701628`.
- Button styles map to the same rules: `primary` (blue glass, cyan edge), `secondary` (navy
  glass, cyan edge), `danger` (red), `purple` (rare purple), `teal` (green, hidden/unhide),
  `glass` (toggle), `tab` (navy with blue edge).

## 6. Type sizes

Fonts stay Michroma (headings, `rbxasset://fonts/families/Michroma.json`) and Rajdhani (body,
`rbxassetid://12187375422`). Sizes are design pixels on the 390 px wide phone canvas; the HUD
`UIScale` maps them to real pixels. Every label keeps the 12 px floor.

| Role | Phone (390 wide) | Tablet (`virtualW >= 800`) |
| --- | --- | --- |
| Panel title | 16 | 19 |
| Panel subtitle / result title | 13 | 15 |
| Section heading | 12 | 13 |
| Action button label | 12–14 | 16 |
| Body / row title | 14 | 16 |
| Body small / info / caption | 12 | 14 |
| Chip value (cash, speed) | 20 | 22 |
| Toast | 13 | 15 |

Compact landscape phones (640x360, 844x390) use the phone tokens under the same `UIScale`, so the
layout numbers in `GuiLayout.hudLayout` stay unchanged. `GuiTheme.typeSize(role, isTablet)`
returns the value; the panel title reads it on relayout.

## 7. How the glass is drawn (plain Roblox UI objects, no blur)

Per panel or card, from back to front:

1. `Frame` with `UICorner` (3 px), `UIGradient` (navy top to bottom) and one `UIStroke` (cyan
   hairline). That is the glass.
2. `Tick..H` / `Tick..V` `Frame`s: 8 thin cyan bars, direct children.
3. `Scan1..ScanN` `Frame`s: up to 7 thin cyan lines, direct children, hidden in SLOW MODE.
4. Content (`ScrollingFrame`, rows, labels, buttons).

Count of nested GUI levels per panel: panel (1) → decorations (2) → button/card children (3) →
label (4). No layer is deeper than 4, no `Blur`, no `UIBlurEffect`, no glow sprites, no per-frame
loop, no per-frame tween on buttons. Everything is native `Frame`, `TextLabel`, `TextButton`,
`UICorner`, `UIStroke`, `UIGradient` and `UITextSizeConstraint`.

Image assets: none are added for this pass. The only image already in the HUD is the hatch ring
sprite `rbxassetid://78527503737632` in `HatchGui.RingRoot`; the glass, ticks and scanlines are
plain UI objects so weak phones stay cheap and nothing new needs uploading.

## 8. Raw touch buttons (HatchGui, TreadmillGui, MovementGui)

Same rules in `apply_gui.luau`: sharp 3 px corner (not a circle), navy gradient `#143460` →
`#051428` (Treadmill teal `#12848a` → `#061a2c`), 1.6 px cyan edge at `Transparency 0.14`,
corner ticks 8 px long, headings Michroma, labels 12 px floor. Hint bars are 3 px corner navy
glass with a cyan edge, no pill.

## 9. Must keep

- Numbers, rigs, animations, models, the map, prices, remotes and saves do not change.
- No paid items. The experience is not set to Public by this pass.
- Layout floors stay: text ≥ 12 px at 390x844, tap targets ≥ 44 px, panels clear the 36 px top
  bar and the 70 px jump circle, HUD rows clear the jump button and the left thumbstick on
  844x390 and 640x360.
