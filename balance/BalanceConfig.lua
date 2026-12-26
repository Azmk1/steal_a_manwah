-- BalanceConfig.lua: balance sheet and tuning proposal for Steal a Manhwa Pack (live version 27).
-- Pure data only: no functions, no Roblox APIs. Loads in Lune, plain Lua and Roblox.
-- Every number is a leaf { Current = <live value>, Proposed = <new value>, Reason = "<one short line>" }.
-- Field names match GameConfig, CardData card.income, HatchMath and GameServer RESTOCK_SECONDS,
-- so a later chat can swap each .Proposed value into the game one field at a time.
-- Current values were read from devtools/extracted/ on main at 9df37e7 (published version 27);
-- GameConfig, CardData and the HatchMath timings are identical in versions 26 and 27.

return {
	Version = 27,
	Name = "Steal a Manhwa Pack",

	-- Income per second for a card of each rarity (CardData card.income; GameLogic.unitIncomeFor).
	CardIncome = {
		Common = { Current = 1, Proposed = 1, Reason = "Common stays the 1 coin/s yardstick for every cost." },
		Rare = { Current = 4, Proposed = 1.5, Reason = "One free p1 pack drops from 351/s to 34/s." },
		Epic = { Current = 15, Proposed = 3, Reason = "Keeps a 15x Common-to-Mythic spread instead of 250x." },
		Legendary = { Current = 60, Proposed = 7, Reason = "One guaranteed Legendary per pack must not pay for a zone." },
		Mythic = { Current = 250, Proposed = 15, Reason = "One guaranteed Mythic (250/s) broke every early cost." },
	},

	-- Rank multiplier by copy count 1..MaxCardRank (GameConfig.RankMultipliers).
	RankMultipliers = {
		{ Rank = 1, Current = 1.0, Proposed = 1.0, Reason = "First copy is the base value." },
		{ Rank = 2, Current = 1.15, Proposed = 1.2, Reason = "Duplicates should feel stronger at the new income scale." },
		{ Rank = 3, Current = 1.3, Proposed = 1.45, Reason = "Rising step keeps the 5-pack zone goal rewarding." },
		{ Rank = 4, Current = 1.5, Proposed = 1.75, Reason = "Rising step keeps the 5-pack zone goal rewarding." },
		{ Rank = 5, Current = 1.75, Proposed = 2.1, Reason = "Rank 5 = 2.1x so a maxed zone is worth twice rank 1." },
	},

	-- Highest card rank (GameConfig.MaxCardRank); copies above this add no income.
	MaxCardRank = { Current = 5, Proposed = 5, Reason = "HUD stars and 5-pack zones stay unchanged." },

	-- First free stand pack unit (GameConfig.FirstPackHatch and GameLogic.unitIncomeFor for p1-01).
	FirstPackHatch = {
		Income = { Current = 1, Proposed = 3, Reason = "0.112.0 early pacing: free pack card p1-01 unit pays 3 coins/s; hatch bonuses and timer stay." },
	},

	-- Per-plot treadmill (GameConfig.Treadmill).
	Treadmill = {
		MaxLevel = { Current = 25, Proposed = 35, Reason = "0.70.0 pacing pass (docs/PACING_V70.md): 10 more levels, +470,450 coins and +12,635 Speed; L1..L25 unchanged." },
		CostBase = { Current = 100, Proposed = 120, Reason = "0.62.0 pacing fix (was 2200): hatch loop buys Speed ring levels from hatch income." },
		CostQuad = { Current = 50, Proposed = 50, Reason = "0.62.0 formula, kept for level 11+; 0.112.0 cuts the first 10 ring costs." },
		-- 0.112.0 early pacing fix: first 10 Speed ring costs (index 1 = level 0 -> 1) in place of the formula.
		EarlyCosts = { 70, 100, 140, 190, 270, 400, 620, 880, 1220, 1620 },
		GainQuad = { Current = 5, Proposed = 1, Reason = "Gain curve gain(L) = GainQuad * L^2 + GainLinear * L + GainBase." },
		GainLinear = { Current = 5, Proposed = 10, Reason = "Gains 31/44/59/76/95/116/139/164/191/220: one gate per level L3..L7, then 1,000 Speed at L10." },
		GainBase = { Current = 15, Proposed = 20, Reason = "Level 1 gives 31 Speed at a 70 coin first ring cost (0.112.0 early pacing)." },
		TrainSeconds = { Current = 3, Proposed = 3, Reason = "One train bar every 3 s is fine; no change." },
		TrainRateBase = { Current = 2, Proposed = 0.8, Reason = "0.111.0 Retention: base training is 0.8 Speed/s, so a new player can train toward the first Speed levels and rebirth." },
		TrainRatePerUpgrade = { Current = 1, Proposed = 0.10, Reason = "0.111.0 Retention: Treadmill upgrade adds +0.10 Speed/s per level, faster than a ring level but still a coin sink." },
		TrainRatePerLevel = { Current = 1, Proposed = 0.06, Reason = "0.111.0 Retention: each treadmill level adds +0.06 Speed/s while training; ring gains stay unchanged." },
	},

	-- Speed needed to pass each zone gate (GameConfig.ZoneSpeedRequirements, index = zone).
	ZoneSpeedRequirements = {
		{ Zone = 1, Current = 0, Proposed = 0, Reason = "Starting zone is always open." },
		{ Zone = 2, Current = 100, Proposed = 100, Reason = "Round gate numbers stay; treadmill gains now land one per gate." },
		{ Zone = 3, Current = 200, Proposed = 200, Reason = "Round gate numbers stay." },
		{ Zone = 4, Current = 300, Proposed = 300, Reason = "Round gate numbers stay." },
		{ Zone = 5, Current = 400, Proposed = 400, Reason = "Round gate numbers stay." },
		{ Zone = 6, Current = 500, Proposed = 500, Reason = "Mythic zone stays the 500 Speed goal, reached around 21 minutes." },
	},

	-- Upgrade Board (GameConfig.MaxUpgradeLevel and GameConfig.Upgrades).
	MaxUpgradeLevel = { Current = 25, Proposed = 25, Reason = "Upgrade cap and save clamp stay unchanged." },
	Upgrades = {
		Treadmill = {
			BaseCost = { Current = 100, Proposed = 100, Reason = "Cost 100 * 2^level stays; it is a cheap training boost." },
			CostGrowth = { Current = 2, Proposed = 2, Reason = "Doubling cost keeps the upgrade a short early sink." },
		},
		Grip = {
			BaseCost = { Current = 150, Proposed = 150, Reason = "Four cheap levels remove the 20% carry slow." },
			CostGrowth = { Current = 2, Proposed = 2, Reason = "Cheap quality-of-life upgrade; no change." },
			SlowReductionPerLevel = { Current = 5, Proposed = 5, Reason = "20% slow clears at level 4; no change." },
		},
		Luck = {
			BaseCost = { Current = 200, Proposed = 200, Reason = "Pack bonus only; keep it a low-cost extra." },
			CostGrowth = { Current = 2, Proposed = 2, Reason = "No change." },
			ChancePerLevel = { Current = 5, Proposed = 5, Reason = "+5% bump per card per level; no change." },
			ChanceCap = { Current = 40, Proposed = 40, Reason = "40% cap at level 8; no change." },
		},
		Shelf = {
			BaseCost = { Current = 250, Proposed = 400, Reason = "Shelf levels 1..5 now cost 6,323 in total and land around 10-11 minutes." },
			CostGrowth = { Current = 2, Proposed = 1.6, Reason = "Growth 1.6 removes the Shelf wall at level 10+ that x2 created." },
			IncomeBonusPerLevel = { Current = 0.1, Proposed = 0.12, Reason = "+12% per level pays back faster and keeps Shelf a real choice." },
		},
	},

	-- Duplicate unit sell value = card income * UnitHatchValuePerIncome * UnitSellPercent (GameConfig).
	UnitHatchValuePerIncome = {
		Current = 40,
		Proposed = 40,
		Reason = "Same 25% of 40x income: sells become 10/15/30/70/150 at the new income.",
	},
	UnitSellPercent = { Current = 0.25, Proposed = 0.25, Reason = "25% of hatch value; no change." },

	-- Rebirth (GameConfig.RebirthSpeedRequired, RebirthIncomeBonus).
	RebirthSpeedRequired = {
		Current = 500,
		Proposed = 1000,
		Reason = "Above the 500 gate, so the first rebirth is its own goal after zone 6, not a side effect.",
	},
	RebirthIncomeBonus = { Current = 0.25, Proposed = 0.25, Reason = "+25% additive per rebirth still reads clearly on the HUD." },

	-- Studio Assistant helpers (GameConfig.Helpers, tier order Intern, Editor, Producer).
	Helpers = {
		{
			Name = "Intern",
			Price = { Current = 500, Proposed = 1000, Reason = "0.51.0: 1,000 coins for +1/s is a 1,000 s full payback, long against a 30 s hatch." },
			Income = { Current = 5, Proposed = 1, Reason = "0.51.0: +1/s keeps helpers a small bonus so units stay the main earner." },
		},
		{
			Name = "Editor",
			Price = { Current = 5000, Proposed = 15000, Reason = "0.51.0: upgrade costs 14,000 for +9/s (1,556 s payback); full payback 1,500 s." },
			Income = { Current = 30, Proposed = 10, Reason = "0.51.0: +10/s total, +9/s over Intern, still a small bonus next to unit income." },
		},
		{
			Name = "Producer",
			Price = { Current = 50000, Proposed = 280000, Reason = "0.70.0 pacing pass (docs/PACING_V70.md): upgrade costs 265,000 for +20/s; full payback 9,333 s." },
			Income = { Current = 200, Proposed = 30, Reason = "0.51.0: +30/s total, +20/s over Editor; stays a small bonus next to units." },
		},
	},

	-- Steal and hatch timings (HatchMath, GameServer RESTOCK_SECONDS, HatchMath.UnitModelCap).
	Hatch = {
		PullSeconds = { Current = 2.0, Proposed = 2.0, Reason = "0.113.0 Steal stage 2: pull 2.5 s -> 2.0 s." },
		PullRange = { Current = 7, Proposed = 7, Reason = "7 stud pull range works in every zone lane; no change." },
		BuriedRestockSeconds = { Current = 15, Proposed = 15, Reason = "Restock is never the limit: a round trip is 33 s or more." },
		IncubateSeconds = { Current = 4, Proposed = 4, Reason = "0.113.0 Steal stage 2: stolen-card hatch 30 s -> 4 s." },
		RipStartSeconds = { Current = 2.4, Proposed = 2.4, Reason = "0.113.0: rip starts 1.6 s before the 4 s burst; tied to IncubateSeconds." },
		WarnSeconds = { Current = 2, Proposed = 2, Reason = "0.113.0: last 2 s of the 4 s hatch show the warning." },
		PackRestockSeconds = { Current = 5, Proposed = 5, Reason = "Every pack round trip is 18 s or more, so 5 s never blocks." },
		UnitModelCap = { Current = 12, Proposed = 12, Reason = "12 visible unit models per plot; extra saved units still pay." },
		StolenHatchCoinMultiplier = { Current = 1, Proposed = 2.5, Reason = "0.121.0 Deeper Chase: a stolen buried card hatch pays 2.5x hatch coins (368.75 coin EV at p1 odds) to offset the 62.12 s walk loop." },
		GuardianWakeSeconds = { Current = 1.5, Proposed = 1.5, Reason = "0.114.0 Steal stage 4: stand-pack guardian wake stays 1.5 s (no change)." },
		GuardianSpeed = { Current = 12, Proposed = 12, Reason = "0.114.0 Steal stage 4: stand-pack guardian chase stays 12 studs/s (no change)." },
		GuardianCardWakeSeconds = { Current = 2.2, Proposed = 0.5, Reason = "0.114.0 Steal stage 4: buried-card guardian wakes in 0.5 s instead of 2.2 s." },
		GuardianCardSpeed = { Current = 12, Proposed = 19.5, Reason = "0.121.0 Deeper Chase: buried-card guardian chases at 19.5 studs/s, separate from stand 12; keeps the base sprint escape gap at 3.08 studs." },
	},
}
