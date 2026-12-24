# Launch Day — Steal a Manhwa Pack (after it goes Public)

Short checklists for the first 2 hours, the first 48 hours and the first week. No paid ads and no Robux spending. Watch, talk to players, fix only real blockers.

Game page: `roblox.com/games/135232626548054`
Current build: `0.37.0 (Roblox v37)`

Related docs: [LAUNCH_KIT.md](LAUNCH_KIT.md), [LAUNCH_PLAN.md](LAUNCH_PLAN.md), [CHANGELOG.md](CHANGELOG.md).

## First 2 hours after Public

### Watch

- [ ] Open the Creator Dashboard **Analytics** page and check **Live Players** and **Join Time** every 15 minutes.
- [ ] Open **Monitoring** → **Errors** and check for new server or client errors.
- [ ] Join the game on a real phone from the public page and run the 15 checks in [LAUNCH_PLAN.md](LAUNCH_PLAN.md) section 5.
- [ ] Join once more after 10 seconds and confirm coins, Speed, cards and units come back.
- [ ] Check the game page shows the icon, the 7 thumbnails and the description.

### Tell players

- [ ] Post one short welcome message in the group or community: game name, the link, one tip ("Hold PULL on a buried pack, then run home before the guardian wakes").
- [ ] Pin the message so new players see it.
- [ ] Reply to every comment on the page within the first 2 hours.

### Fix first

- [ ] Joining fails or the HUD does not load: stop and fix first.
- [ ] A lost save on rejoin: stop and fix first.
- [ ] A gate that opens early or stays locked: fix first.
- [ ] A hatch that does not finish or a unit that does not earn: fix first.
- [ ] Cosmetic or text issues: write them down and wait for the 48-hour window.
- [ ] Rollback trigger: if a blocker above hits 3 or more players, stage the last good saved version and ask Azm before any rollback.

## First 48 hours

### Watch

- [ ] Check **Live Players**, **Average Session Time** and **Day 1 Retention** once in the morning and once at night.
- [ ] Check **Errors** for repeated lines and note the script name.
- [ ] Check how many players reach the first hatch and the Zone 2 gate (the server funnel log and `devtools/funnel_report.mjs` read saved logs).
- [ ] Re-run the 15 checks on a real phone if any error repeats.

### Tell players

- [ ] Answer every page comment and group post.
- [ ] Post one short update when a real fix ships: what changed in one sentence.
- [ ] Ask one question in the group: "What did you hatch first?" to get replies and feedback.

### Fix first

- [ ] Any crash, lost save, stuck gate or broken hatch: fix and publish.
- [ ] A step where most new players stop (usually the first pull or the first hatch): improve the text or hint only.
- [ ] Do not change balance numbers, rigs, models or the map in the first 48 hours unless a blocker forces it.

## First week

### Watch

- [ ] Check **Day 1** and **Day 7** retention, **Average Session Time** and **Total Visits** once a day.
- [ ] Check **Errors** daily and close any new repeating error.
- [ ] Check the **Age Questionnaire** result is saved and the page is still **Public**.
- [ ] Read every comment and group post and list the top 3 requests.

### Tell players

- [ ] Post one changelog note per published build, in plain words.
- [ ] Thank players who report a bug in the group or comments.
- [ ] Share the 3 short clips from `promo/shorts/` on the group or social accounts (free, no ad spend).

### Fix first

- [ ] Save loss, join failure, stuck gate, broken hatch: fix first, every time.
- [ ] Small text, UI fit or wrong-number bugs: collect them and ship one build per week.
- [ ] After 7 days, compare results with the 15 checks and decide the one open question: is the game ready for `1.0.0`?

## Never during launch

- Do not run paid ads.
- Do not spend Robux on ads, sponsorships or paid items.
- Do not add paid items, passes or developer products without Azm's decision.
- Do not change rigs, animations, character models, economy numbers or the map during the launch window.
