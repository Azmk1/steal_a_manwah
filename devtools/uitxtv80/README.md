# devtools/uitxtv80 — UI text V80 apply script

Idempotent place patch for the UI text pass (0.79.0). It edits **only text labels and TextSizes** in
`Place1.rbxl`: script text literals in `HudClient`, `FeelLogic`, `FirstHelpLogic`, `ReturnLogic`, the
`GuiTheme.Text` / `GuiTheme.Type` TextSize tables, and static `TextLabel` texts (zone gate tags and
the assistant board footer). It does not touch prices, income, Speed, odds, saves, remotes, models,
fonts or script logic.

Design rationale, copy rules and the before/after table: [`docs/UI_TEXT_V80.md`](../../docs/UI_TEXT_V80.md).

## Files

| File | Role |
| --- | --- |
| `UiTextV80.luau` | Patch table and `plan(game)` / `apply(game)` |
| `apply_uitxt_v80.luau` | CLI; dry run by default, `--apply` writes |
| `uitxtv80_tests.luau` | 32 Lune checks (runs on `/tmp` copies, reads `../Place1.rbxl` only) |

## Run (from `devtools/`)

```
lune run uitxtv80/apply_uitxt_v80.luau                   # dry run on ../Place1.rbxl
lune run uitxtv80/apply_uitxt_v80.luau path/to/Place1.rbxl --apply
lune run uitxtv80/uitxtv80_tests.luau
```

Expected on current `main`:

- dry run: `UI text V80: 136 edits (120 script text swaps, 2 TextSize tables, 14 static labels)`
- after `--apply`: second run prints `no changes (already applied; 13 parts match the V80 text)`
- tests: `LUNE TESTS: 32 passed, 0 failed, 32 total`

## Rules

- Every old anchor must be found exactly once in its script, or be fully replaced already. A missing
  or duplicated anchor stops the run before anything is written.
- A patched place gets `ReplicatedStorage:GetAttribute("UiTextV80") == "0.79.0"`.
- `apply(game)` returns 0 on a second run and does not change the serialized place.
- After `--apply`, re-extract scripts (`devtools/extract_scripts.luau`) in the publisher workspace so
  `devtools/extracted/` matches `Place1.rbxl`, then run `devtools/verify.sh`.
- The test is listed in `devtools/verify.mjs` (`TEST_FILES`).
