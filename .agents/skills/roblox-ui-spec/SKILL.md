---
name: roblox-ui-spec
description: Design and implement phone-first Roblox UI for Steal a Manhwa Pack from one spec and theme, including the one-spec to mockup/builder flow and numeric phone layout gates. Use when adding or changing a HUD row, panel, prompt, touch button, billboard, GuiTheme value, GuiLayout helper, or fixing a phone layout audit item.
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
- `docs/PHONE_LAYOUT.md`, `docs/ROBLOX_PLAYBOOK.md` UI-1 to UI-11.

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

## Spec to mockup and builder (cloud)

Use this when a screen is new or the layout changes enough that hand-editing GUI numbers would
drift. The numbers are the loop; a PNG is for humans; a real-phone look stays a manual step.

1. **Style guide first (one screen's worth).** One font family, 3-4 colors with a role each (for
   example background, panel, accent, danger, text), one button style, one panel style, one icon
   set. Reuse `GuiTheme`; write the sample strings and longest expected text into the spec.
2. **Write one resolved spec (source of truth).** Put it in a pure data module
   (`devtools/<feature>/ui_spec.luau` as a table, or JSON) with:
   - `page`: id, title, viewport intent (`portrait` by default; `landscape` or `both` only when
     the owner asked for it), theme tokens.
   - `elements`: stable `id`, `kind` (`frame`, `label`, `button`, `image`, `bar`, `list`), parent
     id, position and size as scale/offset plus anchor, optional aspect/size constraints, z-order.
   - `text`: sample string and `maxLines`/wrap. For dynamic labels put the literal `<unbound>` in
     the spec and name the binding key; never `--`, `0`, `N/A`, `...` or an empty label.
   - `states`: normal, pressed, disabled, hidden; focus order for gamepad.
   - `contract`: every button/label id client code will bind, so a build can check both ways.
   One pure function resolves the spec into absolute rectangles per viewport. Mockup, model dump
   and Luau builder all read **that resolved tree**; never hand-edit one output.
3. **Emit from the spec.**
   - `layout.json`: resolved rectangles, font size, visibility and state per viewport.
   - A PNG mockup (optional, for humans) drawn from the same rectangles; do not judge spacing by
     eye.
   - A Luau builder that creates the native GUI tree (no flattened images of menus).
4. **Gate each viewport** (arithmetic on the resolved tree, no new dependency):
   **390×844**, **320×568**, **1024×768**, **1920×1080**; add **844×390** and **667×375** when
   the spec allows landscape (source checklist viewports).

| Gate | Threshold | Fails when |
| --- | --- | --- |
| Text fit | Drawn size ≥ 12 px; scaling may shrink to at most 55% of design size and never below 11 pt; text fits its box | A label shrinks past the floor, clips or overflows |
| Tap target | ≥ 44 px on each side after scaling; main HUD buttons ≥ 48 px; jump/action button ≥ 70 px | A button is smaller |
| Gap | ≥ 8 px between sibling controls | Two controls touch or nearly touch |
| No overlap | Sibling rectangles do not intersect unless the spec marks `overlay = true` | Labels or buttons overlap |
| On screen | Every visible rect is inside the safe viewport (keep out of `CoreUISafeInsets` and the bottom thumb zones) | Off-screen or under the thumbstick |
| Centred | Centred elements sit within 1.5 px of centre at every viewport | Visually biased |
| Wrapper box | No frame drawn around a single control unless the spec declares it | Box-in-a-box drift |
| Drawn inset | Stroke/shadow thickness stays inside the parent rect | Border clipped by the parent |
| HUD cover | HUD does not cover more than 20% of the viewport, and never the centre action | HUD blocks play |
| Scaling | Exactly one `UIScale` per canvas; container sizes in scale, small paddings in offset | Double scaling or pixel drift |
| Orientation | `ScreenOrientation` is `LandscapeSensor` only if the spec declares landscape; portrait by default | The HUD turns sideways |
| Localization room | +40% text length (pseudo-loc) still passes text fit | Text only fits in English |
| Sentinel wiring | Every `<unbound>` label id is assigned in client code, and every client binding exists in the spec | A mock label ships as `--` |
| Names | Every button the client listens to exists in the spec, and every spec button has a handler or is marked display-only | Dead button or silent binding miss |

5. **Build and verify.** The place owner builds the GUI from the same spec (apply script) or edits
   the owning source in `devtools/gui/` and re-exports. Never hand-edit `extracted/`. Add or
   update Lune tests for the spec gates, then run `lune run extract_scripts.luau` and `./verify.sh`.
   Re-run the gates only on text/layout failures and fix the spec; look at the PNG once when the
   page is complete.
6. **Not verified headless (list in the report).** A human must check: real font rendering and
   stroke weights, real phone aspect ratios and cutouts, touch accuracy and gesture conflicts
   around the thumb zones, gamepad focus order and selection visuals, `ReducedMotionEnabled` and
   text-size preferences, and the final visual feel.

## Sources

- [SyphoDev roblox-ui skill](https://github.com/SyphoDev-yt/roblox-ai-skills/blob/main/skills/roblox-ui/SKILL.md) (free licence) — one spec to mockup/builder, layout gates, `<unbound>` sentinel, orientation, pseudo-loc.
- [Adam: AI Pitfalls - UI and Input](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20UI%20and%20Input.md) (CC BY 4.0, adapted) — phone viewports, 12/44/8 px floors, safe insets, FontFace, filter player text.
- [Adam FAQ: How Do I Make UI That Does Not Look AI-Made](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/20%20FAQ/FAQ%20-%20How%20Do%20I%20Make%20UI%20That%20Does%20Not%20Look%20AI-Made.md) (CC BY-NC 4.0 notes, idea only) — style guide and palette roles.
- [Roblox: choose an art style](https://create.roblox.com/docs/tutorials/curriculums/user-interface-design/choose-an-art-style) (Official) — palette colors carry roles.
- [TemporaryLooker22/Stud-UI-Clean-Roblox](https://github.com/TemporaryLooker22/Stud-UI-Clean-Roblox) (MIT) — reference resolution and one-UIScale clamp idea.
