# Social v50 screen reference — leaderboard panel, base board, plot pedestal (0.50.0, Roblox v50)

## 1. Header

- Name: **LEADERBOARD** HUD panel, **base top 10 board**, and **best unit plot pedestal**.
- What it is: the social showcase pass for Steal a Manhwa Pack. One ordered score (income per second) drives a world board near spawn, a HUD panel with the top 10 plus the player's own pinned rank, and a pedestal on each plot showing that plot's best unit as a real idling 3D model.
- Purpose: make the base feel alive when other players are there and let a player see how they compare with everyone else.
- Version: 0.50.0 (Roblox v50). Owner brief: leaderboard + base showcase; navy glass, cyan accent, Gotham fonts, 44 px targets, readable at small phone sizes.

## 2. Views / states

1. **Phone 390x844 panel (open, scores present):** night navy glass window centered at 366 x 694 design px (x 12–378, y 75–769), title strip `LEADERBOARD` in Michroma with cyan-to-blue underline, inner well with 10 rank rows (rank, display name, `+$x/s`), and a fixed bottom strip `YOUR RANK` pinned outside the list.
2. **Phone 390x844 panel (empty):** same frame; rows area shows centered `NO SCORES YET` and the hint `Earn income to appear on the board.`; bottom strip still shows the player's own row.
3. **Landscape 844x390 panel:** panel 560 x 372 design px (clamped desktop layout), 10 rows fit by scroll; fixed own-rank strip stays visible at the bottom edge; every target stays at least 44 px.
4. **Wide 1024x768 / 1920x1080:** same panel tree scaled by the one HUD `UIScale`; rows widen, text stays 12 px or larger.
5. **HUD closed state:** `LEADERBOARD` action button sits next to `DAILY` in row 1 (PACK, UNITS, DAILY, LEADERBOARD); navy glass, cyan edge, 12 px body-bold label with no icon so the full word fits the 87 px action cell; row 2 becomes INV, SHOP, INDEX, REBIRTH. The 4 x 2 grid is kept on portrait and small landscape phones; actions stay 50 design px tall (>= 44 px real at every viewport).
6. **Base board (front):** freestanding board on the east side of the spawn plaza at `(-146, 23.6, 416)`, facing the spawn pad at `(-188, 16.6, 416)`. Dark navy monolith slab on a plinth with a cyan neon top trim, `LEADERBOARD` heading, `TOP 10 · INCOME PER SECOND` subtitle, 10 rows (`#1`, display name, `+$x/s`), empty state `NO SCORES YET / EARN INCOME TO APPEAR ON THE BOARD`, footer `UPDATES EVERY 15s · SERVER SCORES ONLY`. Back/side view: navy backing slab on the plinth; no text on the back.
7. **Plot pedestal:** on each plot (`Plot1..Plot5`) at the back-left corner `(cx - 13, 17.15, 716)`, a 6 x 1 x 6 navy block. The real R15 best unit stands on it idling (no walking, no physics). Above the unit a small billboard card with a cyan-edged navy glass frame shows `UNIT NAME` and `MYTHIC · +$15/s`. Empty pedestal state: the block stays, the unit and billboard are hidden.

## 3. Silhouette

- Panel: one tall rounded-sharp navy glass rectangle with cyan corner ticks, a header rule and one pinned footer bar; at thumbnail size it reads as a single system window with a clear top list and a bottom "you" strip.
- Base board: wide landscape slab on two posts with a bright cyan top/bottom edge, readable as a scoreboard from across the spawn plaza.
- Pedestal: a low block with a figure silhouette on top and a floating two-line name plate; reads as a display stand, not a bin or a plot pad.

## 4. Palette

| Role | Hex | RGB | Use |
| --- | --- | --- | --- |
| Navy deep | `#051428` | 5, 20, 40 | panel bottom stop, board screen backdrop, pedestal trim |
| Navy mid | `#0a1932` | 10, 25, 50 | panel top stop, board frame, pedestal body |
| Cyan | `#00d4ff` | 0, 212, 255 | panel edge, corner ticks, board neon trim, own-rank accent, rank numbers |
| Cyan soft | `#78e2ff` | 120, 226, 255 | subtitle, hints, pinned `YOUR RANK` label |
| Blue | `#1e90ff` | 30, 144, 255 | header underline, row separators, secondary glow strips |
| Green | `#78e68c` | 120, 230, 140 | income per second values (matches income text on the HUD) |
| White | `#f0f8ff` | 240, 248, 255 | names, title |
| Muted | `#8eacd0` | 142, 172, 208 | subtitle, footer, empty hint |

Tier accents for the pedestal info line stay the locked unit accents (`Common #8E98A6`, `Rare #4A8BE0`, `Epic #9B5CF0`, `Legendary #F2B93B`, `Mythic #E0362F`). No cover art, no character likeness, no logos, titles are plain text only.

## 5. Hard numbers

- Design canvas: 390 x 844 first, then 320 x 568, 1024 x 768, 1920 x 1080; landscape checks 844 x 390 and 667 x 375. One HUD `UIScale`.
- Panel: `GuiTheme.panelSize` (phone 366 x 694 at 390x844; wide 560+ x 420..640), centered with `GuiLayout.centerPanel` inside safe bounds that clear the 36 px top bar and 70 px jump circle. Sharp 3 px radius, 1.5 px cyan edge, corner ticks, scanlines.
- Panel rows: list row height >= 48 design px (44 px real floor at 320 wide uses touchTargetSize only for buttons), row text 12–14 px, name column counts on the left and income right aligned; pinned footer >= 64 design px with a 4 px cyan left bar and `YOUR RANK` / `#rank` / name / income.
- HUD buttons: 50 design px tall; label min 12 px; gap 6 px inside the current action grid; `LEADERBOARD` uses the same action cell width (~83 px at 390) and min label 10 -> fitted to fit the cell with 12 px floor where possible.
- Base board: `BoardScreen` 11 x 10 x 0.3 studs, `BoardBack` 11.6 x 12.74 x 0.6 studs down to the plinth, plinth 12 x 0.6 x 3.2 studs at ground `PAVE_TOP`, top cyan neon trim; surface canvas 605 x 550 px; title GothamBlack, rows 21–22 px GothamBold/Gotham, footer 13 px Gotham. Four parts total on the board and one part per pedestal keep the place inside the 2,950 draw-call budget.
- Plot pedestal: `Pedestal` 6 x 1 x 6 studs, top at y = `PAD_TOP + 1` (17.65 studs above origin; plot pad top 16.65), placed at `cx - 13, 716` inside the plot fence; unit R15 height 5.4572 studs with feet on the pedestal top; billboard 220 x 60 px, offset 7.4 studs above pedestal center, max distance 50 studs.
- Score rules (`SocialLogic`): top N = 10, score scale 100 (income stored as integer cents per second), max income 1e9, ordered data store `ManhwaPackLeaderboard_v1`, write interval 30 s per player, refresh interval 15 s, poll 5 s, max 3 attempts with 1 s and 2 s backoff, rank scan max 1000 entries.
- Data store: `OrderedDataStore` only; keys are `UserId`; values are clamped finite non-negative integers; reads/writes wrapped in `pcall`; no client argument controls a score.

## 6. Do and don't

Do:
- Put `LEADERBOARD` in the main action grid next to `DAILY` and open a native panel built from `glassCard`, `makeLabel`, `addRow`, `newButton`.
- Show the server-provided top 10 and a pinned footer for the player's own rank even when it is below 10; show `NO SCORES YET` when the ordered store is empty.
- Read only saved server data for scores; clamp every income with `SocialLogic.clampIncome`; write scores only when `shouldWrite` allows; retry with backoff and keep the game running on DataStore errors.
- Reuse the existing R15 unit rig pipeline for the pedestal (clone cached templates, idle clip, cleanup on replace/leave); no new uploads.

Don't:
- Do not add a new image, model or audio upload for the board or pedestal; build from parts and native GUI.
- Do not put free-form client text on the board; display names come from the server/player object.
- Do not write to the ordered store every income tick or every frame, and do not use `SetAsync` for player saves here.
- Do not put real manhwa cover art, logos or character likeness on the board, panel or pedestal; titles stay plain text.
- Do not use 8–10 px body labels, targets under 44 px, pill buttons or bright flat cards.

## 7. Build checklist

- [ ] `SocialLogic` exports TopN, score conversion, clamp, sanitize/sort, top entries, own rank, buildBoard empty state, shouldWrite, retryDelay, pickBestUnit, datastore/name constants.
- [ ] Lune tests cover top 10 sorting and ties, own rank outside top 10, empty board, bad value clamping and the write throttle (new file in `verify.mjs`; all existing tests still pass).
- [ ] `GameServer` creates `GetLeaderboard` with `NetGuard`, reads and writes `ManhwaPackLeaderboard_v1` via `OrderedDataStore` with `pcall` and retries, updates the base board on `SocialLogic.RefreshInterval`, and never reads client scores.
- [x] `HudClient` has `LeaderboardButton` in `ACTION_BUTTON_ORDER` next to `DailyButton`, opens `leaderboard` panel, shows top 10 and pinned own rank footer, empty state, and closes/clears cleanly on panel close and leave/respawn.
- [ ] `HatchServer` refreshes each plot's pedestal best unit (highest income per second) after hatch, sell, plot assign, leave and rebirth; uses the real R15 model idling; label shows name, tier and income per second; destroys replaced displays.
- [ ] `Place1.rbxl` has `MapAdditions.SocialBoard` and `Plot1..5.Pedestal` with `PedestalLabel`; apply script is idempotent and leaves no marker mismatch.
- [ ] `devtools/verify.sh` prints `OVERALL: PASS`; then publish saved, publish live, update docs/CHANGELOG/WIKI/LAUNCH_PLAN, and sync by whitelist helper branch (`promo/social_v50/` included; `.env`, `bin/` excluded).
- [ ] Promo look images at 390x844 and 844x390 exist under `promo/social_v50/` and show the new leaderboard panel.
