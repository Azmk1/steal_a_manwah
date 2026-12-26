# First 30 Seconds V117 (0.117.0) — Stage 4

Date: 2026-12-26. Scope: stage 4 only of the First 30 Seconds plan, published as Roblox v113.
Stages 1 and 2 shipped in 0.115.0 (see `docs/FIRST2MIN_V115.md`) and stage 3 shipped in 0.116.0
(see `docs/FIRST2MIN_V116.md`). This is the last stage of the plan.

## Stage 4: show the loot so the first pack feels like a win

### Copy (written here; the 0.115.0 doc had no Stage 4 copy)

- **Summary line:** `You got %d cards. Best: %s.` -> for a 9-card pack with a Legendary:
  `You got 9 cards. Best: Legendary.` For one card: `You got 1 card. Best: %s.`
  Zone 6 ten-card packs read `You got 10 cards. Best: Legendary.`
- **BEST tag:** `BEST`
- **First-pack button:** `HATCH UNIT`; later packs keep `OK`.
- **Sort order (display only):** Mythic, Legendary, Epic, Rare, Common.

The player word is `buried card` elsewhere and the copy never says "loot" or "chest".
The same Stage 4 copy was added to `docs/FIRST2MIN_V115.md`.

### What ships

1. **Sorted cards, best first.** `HudClient.showResults` calls
   `FirstHelpLogic.sortHatchCards(result.cards)`. The helper returns a new list sorted by rarity
   (Mythic, Legendary, Epic, Rare, Common), equal rarities keep their original rolled order, and
   the rolled list is not changed. Card drop rates and rewards stay exactly the same; this is a
   display sort only. The render loop uses the sorted list so the rarest card sits at the top and
   is not hidden below the scroll on a phone.
2. **BEST tag on the top card.** The first sorted card gets a `BestTag` badge at its top-right
   corner (`UDim2.new(1, -6, 0, 6)`, anchor `(1, 0)`), with text `BEST` from
   `FirstHelpLogic.HatchPanel.BestTag`. Only that card gets the tag. Its title box shrinks to
   leave room for the badge, so the card name stays readable.
3. **Plain summary line.** The result header line is now
   `FirstHelpLogic.hatchSummary(sortedCards)` -> `You got 9 cards. Best: Legendary.` The old
   rarity-count line is replaced by this one short sentence. The label is fitted to the real
   screen width with `GuiTheme.resultSummaryWidth(rawW, resTileInset)` at 13 px minimum, so the
   longest wording (`You got 10 cards. Best: Legendary.`) fits on one line on a 320 x 568 phone.
4. **HATCH UNIT button on the first pack only.** `grantPack` adds the display flag
   `isFirstPack` to the pack result (computed before `packsOpened` is incremented). The result
   panel shows a `HatchUnitButton` with label `HATCH UNIT` when `result.isFirstPack == true` and
   hides the `OK` button; later packs hide `HATCH UNIT` and show `OK`. Both buttons run the same
   close path, so closing the first-pack panel still fires `PackPanelClosed` and starts the 4 s
   first hatch.
5. **Readable cards at 320 wide.** The result grid keeps one column at 320 wide with cells at
   least 180 px wide, 12 px card text, and the existing 96 px row height. The shake, glow, hatch
   opening, landing ring (`hatch_land_ring_v81`) and `FIRST HATCH +$1/s` notice are not changed.
   The guide card, toast, TRY A STEAL offer, marker and ring from 0.115.0 to 0.116.0 stay as they
   are.

### Scripts only

Apply with `cd devtools && lune run first2minv117/apply_first2min_v117.luau --apply`
(5 script sources only: GameConfig, FirstHelpLogic, GuiTheme, GameServer, HudClient). No
instances or parts added or removed, no place layout edits, no new assets or sounds, no asset
uploads. Only ids already in the repo are used.

### Hard limits kept

Guide card and toast sizes stay from 0.115.0. First upgrade ~0:19, third ~1:26 and rebirth
~12:00 do not move. Pull time 2.0 s, stolen hatch 4.0 s, stolen card reward (2.0x hatch coins
plus the zone's whole stand-pack card set), buried and stand pack guardian values, and card drop
rates are unchanged. Kid-friendly, free packs only, no paywalls, no PvP, no paid items;
experience stays Private.

### Tests

`devtools/tests/first2minv117_tests.luau` (registered in `verify.mjs`) covers the copy and
player words, sort order with stable ties and no input change, the BEST tag landing on the
rarest (top) card only, the summary line text, summary and card fit at 320 wide, the HATCH UNIT
button existing on the first pack only, and unchanged limits plus the earlier guide, toast,
offer, marker and ring values.

### Result

Published as 0.117.0 (Roblox v113). Part counts unchanged: Workspace 1,967 / total 2,860,
draw-call proxies 2,884 (peak 2,888). Summary line shipped: `You got 9 cards. Best: Legendary.`
(template `You got %d cards. Best: %s.`, single `You got 1 card. Best: %s.`). BEST tag sits at
the top-right of the first (rarest) card in the sorted panel. HATCH UNIT shows on the first pack
only.
