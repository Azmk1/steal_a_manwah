# First 30 Seconds V116 (0.116.0) — Stage 3

Date: 2026-12-26. Scope: stage 3 only of the First 30 Seconds plan, published as Roblox v112.
Stages 1 and 2 shipped in 0.115.0 (see `docs/FIRST2MIN_V115.md`). Stage 4 is not in this build.

## Stage 3: invite the player to try a steal

### Copy (written here; the 0.115.0 doc had no Stage 3 copy)

- **Offer title:** `TRY A STEAL`
- **Offer body:** `A buried card is out in the zone. It pays the zone's whole card set. A guardian will chase you, so SPRINT back.`
- **Buttons:** `Go` (start the steal hint) and `Later` (dismiss for this session)
- **World marker:** `BURIED CARD` and `Hold PULL`

The player word is `buried card` everywhere. The offer copy never says "loot" or "chest".
The same copy was added to `docs/FIRST2MIN_V115.md`.

### Offer card and rules

- **When it shows:** after the player's first unit lands and the guide-end steal toast has
  already shown (`FirstHelpLogic.OfferDelayAfterToast = 3.6` s after the toast), on a fresh save
  only, once per session. It never shows before the first unit, never on top of the guide
  (`GuideStep > 0` hides the card; `startGuide` also clears the offer attribute), and never on a
  save that has already stolen a card.
- **Fresh saves only:** `SaveLogic` adds `stealEligible` (default `true` for new saves; old saves
  that already finished the guide or have legacy progress load as `false`) and `hasStolen`
  (default `false`; set `true` and saved at once when a buried-card pull completes).
  `SaveLogic.Fields` grows from 25 to 27 fields; `SaveVersion` stays 2.
- **Later:** sends `"later"` on the script-created `StealOfferAction` remote. The server marks
  `st.dismissed = true` for this session and clears `StealOffer`. A returning session offers it
  again only when the save is eligible, `hasStolen` is still false, the guide is done and the
  player has a unit. Accepting sends `"accept"`, sets `StealHuntActive = true` and hides the card.
- **HUD:** `HudClient` builds the `StealOfferCard` from `FirstHelpLogic.Offer`, with `Go` and
  `Later` buttons (44 px touch targets on small phones), placed by
  `GuiLayout.stealOfferCardRect` below the top HUD rows and above the jump button. The goal card
  hides while the offer card is up so they never overlap. Guide card and toast sizes from 0.115.0
  are unchanged (guide 16 px design text, toast 15 px design text).

### Accept: arrow, marker and focused ring

- **Arrow:** `HatchClient` tracks the nearest available buried card (`findNearestBuried`) and
  draws `StealOfferArrow` pointing at it, clamped to the safe screen area.
- **Marker:** a script-created `BillboardGui` (`BuriedCardOfferMarker`) on the nearest buried card
  with title `BURIED CARD` and hint `Hold PULL`. `MaxDistance = 26` studs; the marker is shown
  when `FirstHelpLogic.markerVisible(distance)` is true (distance > 10 and <= 26 studs) and hidden
  at 10 studs or closer, where the real card and its existing `Hold Pull` prompt take over.
- **Focused ring:** `BuriedCardFocusRing` uses the existing hatch ring texture
  (`rbxassetid://78527503737632`, `HATCH_IDS.Ring`) with no background and follows the projected
  buried card. `FirstHelpLogic.focusRingPixels` floors the diameter at **110 px on a 320-wide
  phone** (110 px at 320 x 568) and grows it to 1.8x the projected card plus 18 px padding so the
  hollow ring stays around the card and the card face stays readable up close.
- **Steal clears the hint:** when a pull completes, `HatchServer` sets `data.hasStolen = true`,
  saves at once (`reason = "steal"`) and `GameServer` clears `StealHuntActive` and `StealOffer`.

### Scripts only

Apply with `cd devtools && lune run first2minv116/apply_first2min_v116.luau --apply`
(9 script sources only: GameConfig, FirstHelpLogic, SaveLogic, GuiLayout, GuiTheme, GameServer,
HatchServer, HatchClient, HudClient). No instances or parts added or removed, no place layout
edits, no new assets or sounds, no asset uploads. Only ids already in the repo are used.

### Hard limits kept

Guide card and toast sizes stay from 0.115.0. First upgrade ~0:19, third ~1:26 and rebirth
~12:00 do not move. Pull time 2.0 s, stolen hatch 4.0 s, stolen card reward (2.0x hatch coins
plus the zone's whole stand-pack card set) and buried guardian values (0.5 s wake / 17.5 chase)
are unchanged. Kid-friendly, free packs only, no paywalls, no PvP, no paid items; experience
stays Private.

### Tests

`devtools/tests/first2minv116_tests.luau` (registered in `verify.mjs`) covers the exact copy and
player word, guide/toast/balance limits, fresh-only save rules, no offer before the first unit,
no offer during the guide, no offer on a save that has stolen before, Later dismissing for the
session and returning next session only if still never stolen, accept starting the hunt, marker
showing at 26 studs and hiding close, and the ring floor at 110 px on a 320-wide phone with the
existing ring texture, plus the offer card buttons and layout.

### Result

Published as 0.116.0 (Roblox v112). Part counts unchanged: Workspace 1,967 / total 2,860,
draw-call proxies 2,884 (peak 2,888). Offer card copy: title `TRY A STEAL`, body
`A buried card is out in the zone. It pays the zone's whole card set. A guardian will chase you, so SPRINT back.`,
buttons `Go` and `Later`. Marker: `BURIED CARD` / `Hold PULL`, shown from 26 studs away and
hidden at 10 studs or closer. Focused ring: at least 110 px on a 320 x 568 phone, using the
existing hatch ring texture `rbxassetid://78527503737632`.
