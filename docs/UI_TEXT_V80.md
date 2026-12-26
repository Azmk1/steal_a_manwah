# UI text pass V80 — Steal a Manhwa Pack 0.79.0 (Roblox v72)

Design, copy and mockup pass for the on-screen text. The live place is **not** edited by this
pass. `devtools/uitxtv80/` holds an idempotent apply script (text labels + TextSizes only) and its
tests. The publisher chat owns `Place1.rbxl`, `publish.mjs` and the live place.

Checked against: `main` at `e0313e3` (0.78.0 Safe Zone and Plots Pass), `GameConfig.Version = "0.79.0"`,
`devtools/extracted/StarterGui.Hud.HudClient.luau` (7,287 lines), `FeelLogic`, `FirstHelpLogic`,
`ReturnLogic`, `GuiTheme`, and a fresh read-only dump of all 221 text objects and prompts in
`Place1.rbxl` at `e0313e3`. `HudClient`, `GuiTheme`, `FeelLogic`, `FirstHelpLogic` and `ReturnLogic`
did not change between 0.77.0 and `e0313e3`; the 0.78.0/0.79.0 commits touched terrain, sections,
guardians and movement only. So the 0.77.0 audit is still the current truth, and every anchor below
was resolved against the current place.

Locked rules kept: standard R15 rigs (no text change), real manhwa titles as plain text only,
free packs only (no paid pack text anywhere), no PvP, version labels in `0.0.0` form (`0.79.0`).

## Top 10 text fixes

1. Jargon is cut: "SLOW MODE · RENDERED STILL" becomes "Still preview · Slow mode"; "LIVE 3D · IDLE · SLOW TURN" becomes "Live preview".
2. The action grid reads like a game, not an inventory app: PACK / INV / INDEX / LEADERBOARD → Packs / Bag / Card list / Ranks; emoji icon labels (🎴 🃏 🎯 🎒 🛒 📚 🔄 💨 ⚔) are cleared from text.
3. Panel headers use sentence case and plain names: STUDIO ASSISTANTS → Studio assistants, SHOP & SELL → Shop, UPGRADE BOARD → Upgrades, SPEED → Treadmill, INVENTORY → Bag.
4. "HELP" and "HELPER" are one word now: "Studio assistants" / "assistant" (+$30/s · 1 assistant, Your assistant, Cannot hire an assistant).
5. FeelLogic banners are short sentences: GUARDIAN SPOTTED → "Watch out — guardian!", CHASE! RUN HOME → "RUN TO THE SAFE ZONE!" (0.110.0, sticky), CAUGHT! CARD LOST → "Caught — card lost.", CAUGHT! PACK RETURNED → "Caught — pack back on its stand." (0.110.0), SAFE → "Safe! The guardian stopped." (0.110.0).
6b. 0.110.0 Guardian Chase adds these player-facing strings: catch toasts `Caught! Pack back on its stand.`, `Caught! Card lost.`, first-pack warning `The guardian wakes when you take a pack. Run to the Safe Zone!`, sticky chase banner `RUN TO THE SAFE ZONE!`, safe notice `Safe! The guardian stopped. +10 coins` and banner `Safe! The guardian stopped.`, and guide step 1 `Take a free pack. Run to the Safe Zone!`.
6a. 0.109.0 First Minute stages 3 to 5 add these player-facing strings: landing notice `FIRST HATCH +$1/s` (existing notice style, fades after 2.5 s), Packs panel live income `Income now +$X/s` (X read from live income), and income-rise toast `+$X/s` (X is the increase, existing toast path).
6. The first-run guide uses 3 real actions in 0.108.0 (docs/FIRST_MINUTE_V108.md), step 1 wording updated in 0.110.0: "Take a free pack. Run to the Safe Zone!", "Close the pack to hatch your unit.", "Buy Speed for 170 coins: +31 Speed.", title "First steps", button "Skip". One destination phrase everywhere: "Safe Zone".
7. Settings loses the shouting and the wall of text: "Slow mode · Less graphics, same speed.", "FPS meter · Show frame rate and mode.", note cut from 198 to 92 characters.
8. Multipliers use the real times sign: CONFIRM REBIRTH (x1.25) → Rebirth now (×1.25), "Income multiplier: ×", "card income × 40".
9. Pack info loses `[p1]`, "Pool:", "Shape:" and the `|` odds separator: "Chance per card: Common 66.5% · Rare 25% · …"; zone tags lose the double space (ZONE 2  ·  BOOKSTORE ROW → ZONE 2 · BOOKSTORE ROW).
10. The smallest HUD text goes up from 9–11 design px to 13 design px (12.0 real px at 360×780), and all 11 mockup screens pass the text-fit check with zero shrink.

## 1. Text system V80

### Font — Montserrat, two weights

One Roblox built-in family: `rbxasset://fonts/families/Montserrat.json`.

| Role | Weight | `Font.new` |
| --- | --- | --- |
| Headings, buttons, values, tags | SemiBold 600 | `Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)` |
| Body, hints, notes | Medium 500 | `Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)` |

This replaces three families in the HUD (Michroma headings + Rajdhani body + emoji glyphs) and the
Gotham / FredokaOne mix on world signs. The apply script does **not** change fonts (owner scope: text
labels + TextSizes only); the font switch is step 2 of the publisher handoff in section 5.

### Type scale (design px on the 390×844 canvas)

| Role | px at 390 | Real px at 360×780 (×0.9231) | Weight | Use |
| --- | --- | --- | --- | --- |
| Display | 30 | 27.7 | SemiBold | Zone name on a gate, Speed value on the Treadmill hero card |
| Title | 18 | 16.6 | SemiBold | Panel header, card names, big coin value, row names, 92 px Pull/Train labels |
| Body | 15 | 13.8 | Medium | Sentences, prompts, toasts, list notes |
| Label | 13 | 12.0 | SemiBold | Buttons, tabs, tags, captions, values in rows |
| Hint | 13 | 12.0 | Medium | Helper lines, counters, sub-labels |

Floor: **13 design px = 12.0 real px at 360×780**. Do not go below 13 in the 390 canvas.
Panels must sit inside the same scaled root as the HUD (`UIScale = min(1.35, vw/390, vh/620)`) so
every screen scales together; today panels are raw pixels and a 12 px label stays 11.1 px at 360.

Tap targets: 44 px minimum, 48 px for buttons that carry a cost or a confirm action.

### TextSize tables applied in GuiTheme

`GuiTheme.Text` (design tokens):

| Token | Now | V80 |
| --- | --- | --- |
| PanelTitle | 16 | 18 |
| Title | 15 | 18 |
| Button | 14 | 15 |
| ButtonSmall | 12 | 13 |
| Body | 14 | 15 |
| BodySmall | 12 | 13 |
| Hint | 11 | 13 |
| ChipLabel | 9 | 13 |
| ChipValue | 20 | 18 |
| CardTitle | 13 | 13 |
| CardInfo | 11 | 13 |
| Rarity | 10 | 13 |

`GuiTheme.Type.Phone` (used by `GuiTheme.typeSize(role, isTablet)`): PanelTitle 16→18, Button 14→15,
ButtonSmall 12→13, Body 14→15, BodySmall 12→13, Caption 12→13, Rarity 12→13, Toast 13→15;
PanelSubtitle 13 stays; SectionTitle 12→13; ChipValue 20→18; CardTitle 13 stays. `Tablet` keeps its
larger sizes and is lifted to the same floor (SectionTitle 13, ButtonSmall 13, Caption 13, Rarity 13).

### Palette and contrast

Text colours on navy glass (WCAG ratios, measured on the darker panel glass):

| Token | Hex | Contrast on #051428 | Contrast on #0e2240 |
| --- | --- | --- | --- |
| textHi | #f0f8ff | 17.2:1 | 14.6:1 |
| body | #dbe9fb | 15.0:1 | 12.7:1 |
| muted | #9db4d4 | 8.7:1 | 7.4:1 |
| disabled | #8c9cb8 | 6.6:1 | 5.6:1 |

| Rarity text (on #0e2240) | Hex | Ratio |
| --- | --- | --- |
| Common | #a9bdd8 | 8.29:1 |
| Rare | #6fb8ff | 7.55:1 |
| Epic | #cfa8ff | 8.1:1 |
| Legendary | #ffc95c | 10.4:1 |
| Mythic | #ff8a97 | 7.06:1 |

Primary button: fill `#1257b8 → #0d4aa2`, text `#ffffff` = 6.8:1. Do not use white on `#1e90ff`
(3.24:1, fails) and do not use raw blue `#1e90ff`, purple `#a855f7` or red `#ff465a` as small text
on rows; use the rarity text tints and `#ff8a97` for danger text. Keep the glass palette: `#051428`
to `#0a1932`, cyan `#00d4ff` hairlines, blue `#1e90ff` highlights only.

### Numbers, time, separators

| Case | Now (examples) | V80 |
| --- | --- | --- |
| 0–9,999 | 1,234 | 1,234 (commas, no compact) |
| 10,000+ | 12,345 → 12.3K; 999,999 → $1000.0K bug | 12.3K, 123K, 1.2M, 1M (carry; never 1000K) |
| Money | $14,000 / $50,000 | $14K / $50K; under 10,000 stays full ($1,200) |
| Rates | +$1/s, +$9.5/s | +$94/s, +$9.5/s (one decimal under 10) |
| Multiplier | x1.25, x1.0 shown | ×1.25; hide when the multiplier is 1.0 |
| Odds | 66.5% / 25% / 1.5% | same: one decimal under 10, integer at 10+ |
| Time | In 12m 30s, In 1h 5m 12s | 12m 30s, 1h 5m; hatch 30s; restock 4m 12s |
| Separator | "  ·  " (double space), "  \|  " | single " · " with one space each side |

### Icon and glyph rules

- No emoji or symbol characters as labels. The apply script clears the nine action/utility `icon`
  values (`🎴 🃏 🎯 🎒 🛒 📚 🔄 💨 ⚔`). Draw what is left: sliders for Settings, a plus for Add
  Speed, an × for Close, a chevron for back, a check for done, an eye for Show/Hide.
- Raw touch button glyphs `✋ 🏃 » ▼ ✦ ⚙` and the `E` ring label are handoff items (section 5).
- Real manhwa titles stay plain text (no cover art, no logos). Card names wrap, they never truncate
  with "…" — the Units mockup shows a 3-line title inside a 163 px tile at 13 px.

### Copy rules

1. Sentence case everywhere: headings, buttons, tabs, tags that are words ("Ranks", "Rebirth").
   Overlines and small tags may stay UPPERCASE (COINS, SPEED, NEXT GOAL, NEEDS 200 SPEED).
2. One name per thing: **Units** (cards you place), **Bag** (carried cards), **Card list** (collection),
   **Packs**, **Trails**, **Summon**, **Upgrades**, **Studio assistants** / **assistant**, **Treadmill**
   (the panel that adds Speed), **Speed** (always capital S, the stat), **Coins** / **$** (the currency).
3. Short headings: one or two words. Drop "&", "INFO", "BOARD" when the screen already says it.
4. Say what the player does, with the exact button name: "Hold Pull", "Hold Train", "Tap Show".
5. Free packs only: "Every pack is free. No paid packs." Never mention Robux packs or pack prices.
6. No double spaces, no ASCII "x" for multiplication, no "UTC" in the reset line, no "3D" or "rig" jargon.

## 2. Before/after table for every string

Rows = every text swap in `devtools/uitxtv80/UiTextV80.luau` (127 unique texts: 120 script text swaps in
4 scripts + 7 static label texts). The apply script turns these into **136 edits** on the current place:
120 script swaps, 2 TextSize tables, 14 static labels (the 6 zone gate tags and the assistant board
footer each exist twice in the place). `↵` shows a line break inside a Lua anchor. `(no glyph — drawn icon)`
means the emoji text is cleared and replaced by a drawn icon.

### HUD, panels and toasts — `StarterGui.Hud.HudClient` (89)

| Text now | Where it shows | V80 wording |
| --- | --- | --- |
| ` "PackButton", ↵ "PACK",` | HUD · Action grid button (Packs) | `"PackButton", ↵ "Packs",` |
| ` "UnitsButton", ↵ "UNITS",` | HUD · Action grid button (Units) | `"UnitsButton", ↵ "Units",` |
| ` "DailyButton", ↵ "DAILY",` | HUD · Action grid button (Daily) | `"DailyButton", ↵ "Daily",` |
| ` "LeaderboardButton", ↵ "LEADERBOARD",` | HUD · Action grid button (Ranks) | `"LeaderboardButton", ↵ "Ranks",` |
| ` "InvButton", ↵ "INV",` | HUD · Action grid button (Bag) | `"InvButton", ↵ "Bag",` |
| ` "ShopButton", ↵ "SHOP",` | HUD · Action grid button (Shop) | `"ShopButton", ↵ "Shop",` |
| ` "IndexButton", ↵ "INDEX",` | HUD · Action grid button (Card list) | `"IndexButton", ↵ "Card list",` |
| ` "RebirthButton", ↵ "REBIRTH",` | HUD · Action grid button (Rebirth) | `"RebirthButton", ↵ "Rebirth",` |
| ` "TrailsButton", ↵ "TRAILS",` | HUD · Utility row button (Trails) | `"TrailsButton", ↵ "Trails",` |
| ` "SummonButton", ↵ "SUMMON",` | HUD · Utility row button (Summon) | `"SummonButton", ↵ "Summon",` |
| `"SlowLabel", ↵ "SLOW MODE",` | HUD · Slow mode button | `"SlowLabel", ↵ "Slow mode",` |
| `icon = "🎴",` | HUD · Action grid icon (Packs) | `(no glyph — drawn icon)` |
| `icon = "🃏",` | HUD · Action grid icon (Units) | `(no glyph — drawn icon)` |
| `icon = "🎯",` | HUD · Action grid icon (Daily) | `(no glyph — drawn icon)` |
| `icon = "🎒",` | HUD · Action grid icon (Bag) | `(no glyph — drawn icon)` |
| `icon = "🛒",` | HUD · Action grid icon (Shop) | `(no glyph — drawn icon)` |
| `icon = "📚",` | HUD · Action grid icon (Card list) | `(no glyph — drawn icon)` |
| `icon = "🔄",` | HUD · Action grid icon (Rebirth) | `(no glyph — drawn icon)` |
| `icon = "💨",` | HUD · Utility row icon (Trails) | `(no glyph — drawn icon)` |
| `icon = "⚔",` | HUD · Utility row icon (Summon) | `(no glyph — drawn icon)` |
| `pack = "PACK INFO",` | Panel header · Pack info | `pack = "Pack info",` |
| `shop = "SHOP & SELL",` | Panel header · Shop | `shop = "Shop",` |
| `index = "INDEX",` | Panel header · Card list | `index = "Card list",` |
| `units = "UNITS",` | Panel header · Units | `units = "Units",` |
| `inv = "INVENTORY",` | Panel header · Bag | `inv = "Bag",` |
| `rebirth = "REBIRTH",` | Panel header · Rebirth | `rebirth = "Rebirth",` |
| `helpers = "STUDIO ASSISTANTS",` | Panel header · Studio assistants | `helpers = "Studio assistants",` |
| `treadmill = "SPEED",` | Panel header · Treadmill | `treadmill = "Treadmill",` |
| `upgrades = "UPGRADE BOARD",` | Panel header · Upgrades | `upgrades = "Upgrades",` |
| `settings = "SETTINGS",` | Panel header · Settings | `settings = "Settings",` |
| `daily = "DAILY GOALS",` | Panel header · Daily goals | `daily = "Daily goals",` |
| `leaderboard = "LEADERBOARD",` | Panel header · Leaderboard | `leaderboard = "Leaderboard",` |
| `trails = "TRAILS",` | Panel header · Trails | `trails = "Trails",` |
| `summons = "SUMMON",` | Panel header · Summon | `summons = "Summon",` |
| `"MUSIC"` | Settings · Music row | `"Music"` |
| `"EFFECTS"` | Settings · Effects row | `"Effects"` |
| `"AMBIENCE"` | Settings · Ambience row | `"Ambience"` |
| `"PERFORMANCE"` | Settings · section overline | `"Performance"` |
| `"SLOW MODE - less graphics, same speed"` | Settings · Slow mode row | `"Slow mode · Less graphics, same speed."` |
| `"FPS METER - frames per second and mode"` | Settings · FPS meter row | `"FPS meter · Show frame rate and mode."` |
| `"GAME VERSION"` | Settings · version caption | `"Version"` |
| `"Sliders move in 10% steps. Mute-all turns off all music and effects. Settings are saved to your player data and load again next visit. Music is calm in the base and on plots, and each zone lane has its own loop."` | Settings · note under sliders | `"Settings save to your account. Music is calm in the base and on plots; each zone lane has its own loop."` |
| `"SELECT A UNIT"` | Units · empty detail | `"Select a unit"` |
| `"NO UNITS YET"` | Units · empty list | `"No units yet"` |
| `" · HIDDEN"` | Units · detail info suffix | `" · Hidden"` |
| `"LIVE 3D · IDLE · SLOW TURN"` | Units · preview caption | `"Live preview"` |
| `"SLOW MODE · RENDERED STILL"` | Units · preview caption (Slow mode) | `"Still preview · Slow mode"` |
| `"Hidden units keep earning. Selling a duplicate pays 25% of its hatch value (card income x 40) and never removes your last copy."` | Units · duplicate sell note | `"Hidden units still earn coins. Selling a duplicate pays 25% of its hatch value (card income × 40) and never removes your last copy."` |
| `" ["` | Pack info · pack name | `""` |
| `" · Pool: "` | Pack info · zone line | `" · "` |
| `" · Shape: "` | Pack info · cards line | `" · "` |
| `"Shape: " .. packShapeText(pack)` | Pack info · cards line (row label) | `"Chance per card: " .. packShapeText(pack)` |
| `" \| "` | Pack info · odds line separator | `" · "` |
| `.. (GameConfig.ZoneNames[pack.zone] or "") ↵ .. " · "` | Pack info · zone line separator | `.. (GameConfig.ZoneNames[pack.zone] or "") ↵ .. " · "` |
| `"SPEED NEEDED"` | Rebirth · requirement label | `"Speed needed"` |
| `"CONFIRM REBIRTH (x"` | Rebirth · confirm button | `"Rebirth now (×"` |
| `"Income multiplier: x"` | Rebirth · multiplier line | `"Income multiplier: ×"` |
| `"Resets Speed, coins and upgrades. Keeps cards, units, treadmill, helper and rebirths."` | Rebirth · keep/reset note | `"Resets Speed, coins and upgrades. Keeps cards, units, treadmill, assistants and rebirths."` |
| `"Your helper: "` | Studio assistants · owned line | `"Your assistant: "` |
| `"You already own a better helper."` | Studio assistants · warning toast | `"You already own a better assistant."` |
| `"Cannot buy helper."` | Studio assistants · buy error toast | `"Cannot hire an assistant."` |
| `"Helper purchase failed."` | Studio assistants · buy error toast | `"Assistant purchase failed."` |
| `"One helper per player. A higher tier replaces the old one: you pay only the price difference. Helper income adds to coins every second."` | Studio assistants · panel note | `"You can own one assistant at a time. A higher tier replaces the old one: you pay only the difference. Assistants add coins every second."` |
| `"YOUR SPEED"` | Treadmill · speed caption | `"Your speed"` |
| `"Next level: $"` | Treadmill · next level line | `"Next level · $"` |
| `"Hold TRAIN on your plot treadmill to train."` | Treadmill · empty Speed hint | `"Hold Train on your treadmill to train."` |
| `" on your plot treadmill to train."` | Treadmill · empty Speed hint (second) | `" on your treadmill to train."` |
| `" Speed/s while training on your plot treadmill"` | Treadmill · Speed note | `" Speed/s while training on your treadmill"` |
| `"TREADMILL MAX LEVEL"` | Treadmill · max level label | `"Treadmill max level"` |
| `"UPGRADE TREADMILL $"` | Treadmill · upgrade button | `"Upgrade treadmill · $"` |
| `" · Upgrade: pay $"` | Treadmill · upgrade line | `" · Upgrade · $"` |
| `"OPEN UPGRADE BOARD"` | Treadmill · open board button | `"Open upgrade board"` |
| `"Every plot has its own treadmill in front of the entrance. Stand on your own deck and fill the train bar to earn Speed."` | Treadmill · panel note | `"Every plot has a treadmill at the entrance. Stand on your deck and fill the train bar to add Speed."` |
| `"Free packs only. Take a pack from a zone stand, carry it to the Safe Zone, then open it on your own plot. No Robux packs."` | Shop · panel note | `"Every pack is free. Take a pack from a zone stand, carry it to the Safe Zone, then open it there."` (0.108.0) |
| `"Bring a pack or a stolen card into the Safe Zone to secure it. On your own plot, tap the ground to open a pack or place a card."` | Shop · Safe Zone note | `"Carry a pack or a stolen card into the Safe Zone to keep it. In the Safe Zone, tap the ground to open a pack or place a card."` (0.108.0) |
| `"One trail at a time. Shows only while you sprint, slide, dodge or wall run. Slow Mode hides trails."` | Trails · panel note | `"One trail at a time. It shows while you sprint, slide, dodge or wall run. Slow mode hides trails."` |
| `"One summon at a time. It pulls one guardian for 20s. Works while you steal. Slow Mode keeps the rig, caps its effects."` | Summon · panel note | `"One summon at a time. It calls a guardian for 20s and works while you steal. Slow mode keeps the model and caps its effects."` |
| `"FRIEND BOOST +0%"` | HUD · Friend boost chip | `"Friend boost +0%"` |
| `"x2 boost comes later."` | HUD · Friend boost hint | `"Coin boost comes later."` |
| `"Friend Boost comes later."` | HUD · Friend boost hint (second) | `"Friend boost comes later."` |
| `"DAILY STREAK"` | Daily · streak overline | `"Daily streak"` |
| `"DAILY GOAL CLAIMED +$"` | Daily · claimed toast | `"Daily goal claimed · +$"` |
| `"New goals 00:00 UTC"` | Daily · reset hint | `"New goals every day"` |
| `"WELCOME BACK"` | Welcome back card · title | `"Welcome back"` |
| `"CONTINUE"` | Welcome back card · button | `"Continue"` |
| `leaderboardEmptyTitle.Text = "NO SCORES YET"` | Leaderboard · empty state | `leaderboardEmptyTitle.Text = "No scores yet"` |
| `"TOP 10 · INCOME PER SECOND"` | Leaderboard board · subtitle | `"Top 10 · Income per second"` |
| `"PACK OPENED"` | Pack open · title | `"Pack opened"` |
| `sectionRow("SELL DUPLICATES", P.purple, 22)` | Units · section overline | `sectionRow("Sell duplicates", P.purple, 22)` |

### Banners — `ReplicatedStorage.FeelLogic` (14)

| Text now | Where it shows | V80 wording |
| --- | --- | --- |
| `"GUARDIAN SPOTTED"` | Banner · guardian spotted | `"Watch out — guardian!"` |
| `"CHASE! RUN HOME"` | Banner · chase | `"RUN TO THE SAFE ZONE!"` (0.110.0, sticky) |
| `"TOO CLOSE!"` | Banner · too close | `"Too close!"` |
| `"CAUGHT! CARD LOST"` | Banner · caught (card lost) | `"Caught — card lost."` |
| `"CAUGHT! PACK RETURNED"` | Banner · caught (pack back on its stand) | `"Caught — pack back on its stand."` (0.110.0) |
| `"HATCH STARTED · 30s"` | Hatch billboard · hatch start | `"Hatching · 30s"` |
| `"HATCHED!"` | Banner · hatched (no name) | `"Hatched!"` |
| `"HATCHED! · "` | Banner · hatched with card name | `"Hatched · "` |
| `"RARE HATCH!"` | Banner · rare hatch | `"Rare hatch!"` |
| `"ZONE OPEN"` | Banner · zone open | `"Zone open"` |
| `"ZONE OPEN · "` | Banner · zone open with name | `"Zone open · "` |
| `"REBIRTH"` | Banner · rebirth | `"Rebirth"` |
| `"REBIRTH · x"` | Banner · rebirth with multiplier | `"Rebirth · ×"` |
| `"PACK OPENED"` | Banner · pack opened | `"Pack opened"` |

### First-run guide — `ReplicatedStorage.FirstHelpLogic` (10)

| Text now | Where it shows | V80 wording |
| --- | --- | --- |
| `"Walk to a zone lane."` | Guide · step 1 (0.110.0: take) | `"Take a free pack. Run to the Safe Zone!"` |
| `"Hold PULL on a card pack."` | Guide · step 2 (0.108.0: hatch) | `"Close the pack to hatch your unit."` |
| `"Carry the card to your plot."` | Guide · step 3 (0.108.0: speed) | `"Buy Speed for 170 coins: +31 Speed."` |
| `"Tap your plot. Then wait 30s."` | Goal card · goal detail (0.108.0) | `"Carry a buried card to the Safe Zone and place it."` |
| `"Tap your plot. 30s hatch."` | Old goal detail (0.107.0) | `"Tap your plot. Wait 30s."` |
| `"FIRST STEPS"` | Guide · title | `"First steps"` |
| `"SKIP"` | Guide · skip button | `"Skip"` |
| `"Stand on your plot treadmill and hold TRAIN to get Speed."` | Empty Speed tip | `"Stand on your treadmill and hold Train to add Speed."` |
| `"Buy an Intern to earn coins for you."` | Empty units tip (no assistant) | `"Hire an Intern to earn coins for you."` |
| `"Go to a zone lane, hold PULL on a card pack, then tap your plot."` | Units · empty hint | `"Go to a zone, hold Pull on a pack, then tap your plot."` |

### Welcome back card — `ReplicatedStorage.ReturnLogic` (7)

| Text now | Where it shows | V80 wording |
| --- | --- | --- |
| `"WELCOME BACK"` | Welcome back card · title | `"Welcome back"` |
| `"GOT IT"` | Welcome back card · button | `"Got it"` |
| `"Next: steal a card and place it on your plot to hatch your first unit."` | Next step · first unit | `"Next: steal a pack, then place the card on your plot."` |
| `"Next: hold TRAIN on your plot treadmill to reach "` | Next step · Speed goal | `"Next: hold Train on your treadmill to reach "` |
| `" helper for $"` | Owned line · assistant price | `" assistant for $"` |
| `" helper."` | Next step · assistant | `" assistant."` |
| `"1 helper ("` | Owned line · 1 assistant | `"1 assistant ("` |

### Static world labels in `Place1.rbxl` (7 texts, 14 labels)

| Text now | Where it shows | V80 wording |
| --- | --- | --- |
| `ZONE 1 · NEWSSTAND ALLEY` | World · gate 1 zone tag (×2) | `ZONE 1 · NEWSSTAND ALLEY` |
| `ZONE 2 · BOOKSTORE ROW` | World · gate 2 zone tag (×2) | `ZONE 2 · BOOKSTORE ROW` |
| `ZONE 3 · PRINT HOUSE` | World · gate 3 zone tag (×2) | `ZONE 3 · PRINT HOUSE` |
| `ZONE 4 · WEBTOON STUDIO` | World · gate 4 zone tag (×2) | `ZONE 4 · WEBTOON STUDIO` |
| `ZONE 5 · ARCHIVE TOWER` | World · gate 5 zone tag (×2) | `ZONE 5 · ARCHIVE TOWER` |
| `ZONE 6 · FINALE SPIRE` | World · gate 6 zone tag (×2) | `ZONE 6 · FINALE SPIRE` |
| `WALK UP AND PRESS E TO HIRE OR UPGRADE` | World · assistant board footer (×2) | `Walk up and press E to hire or upgrade.` |

### Strings that stay the same (checked, no change)

| Text now | Where | Why it stays |
| --- | --- | --- |
| `PULL` `TRAIN` `SPRINT` `SLIDE` `DODGE` | raw touch buttons (static StarterGui) | Handoff: sentence case and size floor come with the font/icon step in section 5 |
| `NEEDS 100 SPEED` … `NEEDS 500 SPEED`, `OPEN TO ALL` | zone gate banners | Tags, already short and clear |
| `ZONE 1` … `ZONE 6` | zone label billboards | Tag |
| `Hatch your first unit` | first goal title | Clear |
| `Show help again` | Settings and guide button | Clear |
| `Rebirth`, `Daily`, `Units`, `Shop`, `Trails`, `Summon` | HUD buttons and panel titles | Already the V80 word |
| Card names, zone names (`Newsstand Alley` … `Finale Spire`), pack names, rarity names | world and panels | Locked: real names stay as plain text |
| `$12,480`, `+$94/s`, `×1.25`, `66.5%`, `4m 12s` | dynamic values in the mockups | Number rules apply in the formatters (section 5) |

## 3. Mockups (`promo/uitxt_v80/`)

11 screens at **390×844** (+ 360×780 copies at the same 0.9231 scale) drawn with Montserrat Medium and
SemiBold. Demo data: coins $12,480, +$94/s, ×1.25, Speed 1,250, 5 cards, 1 hidden.
The gate screen uses its own state (Speed 124 / 200) to show a locked gate.

| Screen | File (390×844) | Shows |
| --- | --- | --- |
| HUD with goal card | `01_hud_goal_390x844.png` | Top bar (Coins, ×1.25, Speed, +, sliders), 4×2 action grid, utility row, Next goal card, toast, Train/Pull, Sprint/Slide/Dodge |
| Pull prompt | `02_pull_prompt_390x844.png` | Steal ring "Hold Pull", "Hold Pull to steal this pack.", "Leave the zone to keep it.", Bookstore pack, Bag 1 |
| Hatch reveal + pack popup | `03_hatch_reveal_390x844.png` | "Hatching · 12s" billboard, "Bookstore pack opened" popup with 5 cards, New / rarity / Copy ×2 badges, total income, Continue |
| Units page + card | `04_units_page_390x844.png` | 4 tiles (one hidden, still earning), long titles wrapped, "Solo Leveling" detail, Rank 3 / 5, Show / Sell · $450 |
| Speed gate | `05_speed_gate_390x844.png` | Gate sign "Zone 3 · Print House / Wind Breaker / Needs 200 Speed", "Zone 3 is locked" card ("You need 200 Speed. You have 124.") |
| Rebirth + confirm | `06_rebirth_390x844.png` | Stats row, "What changes" Keeps/Resets card, purple Rebirth · ×1.25, "Rebirth now?" confirm dialog |
| Treadmill | `07_treadmill_390x844.png` | Speed 1,250 hero, "Hold Train" with "Adds +25 Speed", four upgrade rows with compact costs |
| Shop | `08_shop_390x844.png` | Tabs Packs / Trails / Assistants, "Free packs" list, locked Print Run pack, "Next free pack 4m 12s", "Every pack is free. No paid packs." |
| Settings | `09_settings_390x844.png` | Audio sliders (Music, Effects, Ambience), Slow mode / FPS meter toggles, Show help again, "Version 0.79.0" in the header |
| Tutorial | `10_tutorial_390x844.png` | "First steps" Step 2 of 4, four guide steps, Steal tips card, Skip guide |
| Studio assistants | `11_studio_assistants_390x844.png` | Intern (Hired), Editor (Hire · $15K), Producer (Hire · $280K, locked), "How assistants work" |

Contact sheets: `contact_sheet_390x844.png`, `contact_sheet_360x780.png`.
Checks: `fit_report.txt` — 11 screens, 239 drawn texts, 55 tap targets, **0 fit failures**, 0 tap
targets under 44 px, smallest role 13 design px (12.0 real px at 360). `text_inventory.txt` lists every
drawn string with role, px, box and fit result. Regenerate with `python3 promo/uitxt_v80/render_uitxt_v80.py`.

Weak spots in this mockup set: world backdrops are drawn stand-ins, not Roblox renders; the 360×780
files are an exact resample of the 390 canvas (a size proof, not a separate layout); the hatch timer,
restock timer and upgrade rows each show one fixed demo state; no before/after pair against
`promo/look_v72` was made in this pass.

## 4. Apply script and tests (`devtools/uitxtv80/`)

| File | Role |
| --- | --- |
| `UiTextV80.luau` | Patch table + `plan(game)` / `apply(game)`; text labels and TextSizes only |
| `apply_uitxt_v80.luau` | CLI: dry run by default, `--apply` writes, any broken anchor stops the run |
| `uitxtv80_tests.luau` | 32 Lune checks: dry plan, apply to /tmp copy, idempotence, negative anchors, size floor, copy rules |
| `README.md` | Short run notes |

Run from `devtools/`:

```
lune run uitxtv80/apply_uitxt_v80.luau                 # dry run on ../Place1.rbxl
lune run uitxtv80/apply_uitxt_v80.luau --apply         # write Place1.rbxl
lune run uitxtv80/uitxtv80_tests.luau                  # tests (Place1.rbxl is only read)
```

Dry run on current `main`: `136 edits (120 script text swaps, 2 TextSize tables, 14 static labels)`.
Second run on a patched copy: `no changes (already applied; 13 parts match the V80 text)`.
Tests: `LUNE TESTS: 32 passed, 0 failed, 32 total` (Lune 0.11.2).

Guarantees tested: only `.Source` of `HudClient`, `FeelLogic`, `FirstHelpLogic`, `ReturnLogic`,
`GuiTheme` and `.Text` of static labels change; `GameServer`, `GameConfig`, `CardData` sources and the
instance count are identical before and after; a second apply returns 0 edits and leaves the place bytes
unchanged; a missing or duplicated anchor is reported and `apply` refuses to write; `Place1.rbxl` is
byte-identical after the tests; all new copy passes the no-double-space / no-jargon check; every new
TextSize token is ≥ 13 design px. The test is registered in `devtools/verify.mjs` (`TEST_FILES`).

## 5. What the publisher chat must do

1. On a branch in your place workspace, run from `devtools/`:
   `lune run uitxtv80/apply_uitxt_v80.luau --apply` and check the summary (expect 136 edits, marker
   `UiTextV80=0.79.0` on `ReplicatedStorage`). Run it once more to confirm "no changes".
2. Fonts (not in the apply script): in `GuiTheme.Fonts` set Heading = Montserrat SemiBold and
   Body/BodyBold/BodyMedium = Montserrat Medium/SemiBold with
   `rbxasset://fonts/families/Montserrat.json`; replace the `FONT_HEADING` / `FONT_BODY` constants in
   `HudClient`, `FirstHelpClient`, `FeelController`, `HatchClient`, `TreadmillClient` and the world
   label fonts (`Gotham*`, `FredokaOne`, `Michroma`) with the same two Montserrat faces.
3. Drop `string.upper` on the panel title (`HudClient`, `panelTitle.Text = string.upper(panelTitles[kind] …)`),
   otherwise the new sentence-case panel titles still draw in capitals.
4. Number formatters in `GuiTheme`: `formatNumber` full with commas below 10,000 and compact at
   10,000+ with carry (no `1000.0K`); `formatMoney` uses it; `formatRate` keeps one decimal under 10;
   `formatTime` returns `12m 30s` / `1h 5m` without "In "; `formatMult` returns `×` and the HUD hides it
   when the multiplier is 1.0. Change the top-bar helper line from `+$30/s HELP` to `+$30/s · 1 assistant`.
5. Raw touch GUIs (`HatchGui`, `TreadmillGui`, `MovementGui` in `StarterGui`): set the labels to Pull,
   Train, Sprint, Slide, Dodge; clear the glyph labels (`✋ 🏃 » ▼ ✦`) and use drawn icons or no icon;
   set the `UITextSizeConstraint` floor to 13 (Pull/Train max 15, movement max 13, hints min 13) and
   point `RingText` to "Hold" on keyboard and a drawn ring on touch.
6. Leftovers that need code or world edits: remaining `"  ·  "` joins in `HudClient` (single ` · `),
   pack-info row labels built in place descriptions ("Zone", "Cards: N", "Chance per card"), the
   stale assistant board prices on the world board (Producer `$50,000` / `+$200/s` vs GameConfig
   `$280,000` / `+$30/s`), and gate 1 static tag `OPEN - NEEDS 0 SPEED` → `Open to all`.
7. Re-extract scripts (`devtools/extract_scripts.luau`) so `devtools/extracted/` matches the new
   `Place1.rbxl`, run `devtools/verify.sh`, then publish with `publish.mjs` from your chat and check the
   live place on a 390×844 and a 360×780 phone: HUD, Units, Settings, Rebirth, a gate, a hatch popup.
8. Do not run `publish.mjs` or touch the live place from this design chat; this pass only adds the
   mockups, this document and the apply script to `main`.

## 6. What this pass does not cover

- No `Place1.rbxl` change, no `publish.mjs`, no live-place test. Nothing was seen running in Roblox.
- The font switch, `string.upper` fix, number formatters and raw touch GUI labels are handoff items
  (section 5); the apply script stops at text labels and TextSizes.
- World static signs beyond the zone tags and the assistant board footer (plot boards, pedestal labels,
  speed ring labels, upgrade board billboard) keep their current text.
- Slow mode, Friend boost, Coin boost and the FPS meter stay as built (SlowMode on by default; the
  others keep their "comes later" hints, now in sentence case).
- No model, rig, prop or layout geometry change in this pass.
