---
name: roblox-ui-spec
description: Design and implement phone-first Roblox UI for Steal a Manhwa Pack from one spec and theme. Use when adding or changing a HUD row, panel, prompt, touch button, billboard, GuiTheme value, GuiLayout helper, or fixing a phone layout audit item.
---

# Roblox UI spec (phone first)

The UI is designed on a 390 x 844 phone canvas, then scaled up. One theme (`GuiTheme`) and one
layout helper module (`GuiLayout`) drive the shipped UI and the tests. The audit in
`docs/PHONE_LAYOUT.md` is the current truth for phone problems.

## When to use

- New or changed HUD row, action button, panel, result popup or settings screen.
- Touch controls (`HatchGui`, `TreadmillGui`, `MovementGui`), prompts, billboards, world signs.
- Palette, font, text-size or layout-number changes in `GuiTheme` / `GuiLayout`.
- Fixing a "will block play" item from `docs/PHONE_LAYOUT.md`.

## Inputs to read first

- Approved reference sheet/screen spec (`.agents/skills/reference-sheet-first/SKILL.md`).
- `devtools/gui/GuiTheme.luau` (palette, fonts, `Design`, grid rules, text-fit helpers).
- `devtools/layout/ReplicatedStorage.GuiLayout.luau` (staged helper module) and
  `devtools/tests/phone_layout_tests.luau`.
- `docs/PHONE_LAYOUT.md`, `docs/ROBLOX_PLAYBOOK.md` UI-1 to UI-9.

## Steps

1. Confirm the screen sheet is approved. It must name the states (default, disabled, open,
   closed), the 390 x 844 and 320 x 568 layouts, palette hex codes with roles, and do/don'ts.
2. Put numbers in the pure modules, never in inline magic values:
   - Palette: navy `#051428`, mid navy `#0a1932`, cyan `#00d4ff`, blue `#1e90ff`, purple
     `#a855f7`, red `#ff465a`. Body font Rajdhani (family `12187375422`), headings Michroma.
   - `GuiLayout`: `MIN_TOUCH = 44`, `MIN_TEXT = 12`, `TOP_BAR = 36`, jump circle 70 px with
     16 px right / 24 px bottom margins; `safeBounds`, `jumpZone`, `touchTargetSize`,
     `clampPanel`, `centerPanel`, `overlaps`, `contains`.
3. Build native GUI instances in the owning source (`devtools/gui/HudClient.luau`,
   `devtools/gui/apply_gui.luau`, or the feature source). Never ship flattened menu images.
4. Use `UDim2.fromScale` / `AnchorPoint` / `UISizeConstraint` / `UIAspectRatioConstraint` /
   one `UIScale`, not pixel-offset math. Center panels with `GuiLayout.centerPanel` inside
   `safeBounds(vw, vh, { bottom = 94 })` so the jump button never covers the panel corner.
5. Make every target at least 44 px after the HUD `UIScale` (`GuiLayout.touchTargetSize`) and
   every label at least 12 px. Wrap long text, keep explicit bounds, use `TextScaled` with a
   `UITextSizeConstraint` floor of 12. `TextWrapped = true` on toasts and notes.
6. Use `GuiButton.Activated` (works for touch, mouse and gamepad), make controls focusable,
   support all inputs, and keep scrolling lists in `ScrollingFrame` with `AutomaticCanvasSize`.
7. Keep `HUD_FEATURES` flags as they are unless the task owns them. Turning a row on requires
   the report's `docs/PHONE_LAYOUT.md` fix first and updated tests.
8. Respect safe areas and performance: hide or pool 3D previews (one shared preview is better
   than one ViewportFrame per card), destroy content on panel close, honor
   `ReducedMotionEnabled` and text-size preferences.
9. Add or update pure tests in `devtools/tests/phone_layout_tests.luau` / `gui_tests.luau` at
   390 x 844, 320 x 568, 1024 x 768 and 1920 x 1080. The place owner applies with
   `cd devtools && lune run gui/apply_gui.luau`, then `lune run extract_scripts.luau`, then
   `./verify.sh`.
10. Report: what changed, test counts, and "not tested in Studio or on a real phone" with the
    exact device check (real tap size, font metrics, safe insets, prompts).

## Checks

- Screen spec approved before code; numbers match `GuiTheme` and `GuiLayout`.
- At 390 x 844 and 320 x 568: every target is >= 44 px, every text is >= 12 px, panels clear
  the 36 px top bar and the 70 px jump circle, nothing overlaps the action grid or toast.
- Buttons use `Activated` and work with touch, mouse/keyboard and gamepad.
- UI is native instances; no screenshot of a menu is used as a screen.
- `phone_layout_tests.luau` and `gui_tests.luau` pass; `./verify.sh` prints `OVERALL: PASS`.
- Source edits are in `devtools/<feature>/`; `devtools/extracted/` was not hand-edited.
- Report lists what was not verified in Studio/on device.

## Common mistakes

- Designing on a 1920 x 1080 canvas first and letting phone sizes overflow.
- Offset pixel math that breaks at another screen size; raw `ScreenGui` prompts with no scale.
- Leaving 30 px buttons or 8-10 px labels; `TextScaled` shrinks text below the floor.
- Placing the panel bottom under Roblox's jump button, or the toast over PULL/TRAIN.
- Using `MouseButton1Click` only, so touch and gamepad cannot use the control.
- Hardcoding colors or sizes outside `GuiTheme` / `GuiLayout`, or editing the exported copy.
- Turning on a hidden `HUD_FEATURES` row without its layout fix and report update.
- Claiming a layout works without a Studio or real-phone check.
