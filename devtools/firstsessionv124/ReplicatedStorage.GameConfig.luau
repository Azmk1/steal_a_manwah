-- GameConfig: gameplay numbers for Steal a Manhwa Pack.
local GameConfig = {}

-- Release label (major.minor.patch; see AGENTS.md). Shown in SETTINGS and docs/CHANGELOG.md.
GameConfig.Version = "0.124.0"

-- Game page link string shown in SETTINGS next to the version (plain text, place id).
GameConfig.GameLink = "roblox.com/games/135232626548054"

GameConfig.ZoneNames =
	{ "Newsstand Alley", "Bookstore Row", "Print House", "Webtoon Studio", "Archive Tower", "Finale Spire" }

-- Featured manhwa title per zone (plain text). Must match GuardianManifest.pN.manhwa and CardData card names.
GameConfig.ZoneTitles =
	{ "The Sound of Your Heart", "Lookism", "Wind Breaker", "Noblesse", "Tower of God", "Solo Leveling" }

-- Player movement. SLOW MODE is a graphics-only toggle and never changes walk speed.
GameConfig.WalkSpeed = 16

-- Stealing and chase (M5)
GameConfig.CarrySlowPercent = 20
-- 0.109.0 First Minute stage 4: carry slow starts only after the player owns this many units.
GameConfig.CarrySlowMinUnits = 1
-- 0.109.0 First Minute stage 3: first-hatch notice holds this long, then fades out.
GameConfig.FirstHatchNoticeSeconds = 2.5
GameConfig.GuardianWakeSeconds = 1.5
GameConfig.GetawaySeconds = 12
GameConfig.OverdriveSpeedBonus = 0.15

-- Cards and income (M3) - balance proposal applied (version 29).
GameConfig.MaxCardRank = 5
-- Rank 1 to 5: one rank per extra copy.
GameConfig.RankMultipliers = { 1.0, 1.2, 1.45, 1.75, 2.1 }
GameConfig.IncomeTickSeconds = 1

-- Treadmill and Speed (M4): every plot has one treadmill. Levels cost coins and each level adds Speed.
GameConfig.Treadmill = {
	-- 0.70.0 pacing pass: 25 -> 35 levels (docs/PACING_V70.md). Same cost and Speed curves, so
	-- levels 1..25 cost and give exactly what 0.69.0 did; levels 26..35 add 31,370..61,370 coin
	-- steps and +12,635 Speed for the late game.
	MaxLevel = 35,
	-- Cost to go from level L to L + 1: CostBase + CostQuad * (L + 1)^2  ->  6170 at L11, ...
	-- 0.62.0 pacing fix: CostBase 2200 -> 120 and CostQuad 1400 -> 50 (docs/PACING_V62.md).
	CostBase = 120,
	CostQuad = 50,
	-- 0.112.0 early pacing fix: cut the first 10 Speed levels only; level 11+ uses the formula above.
	-- Index 1 = cost from level 0 to 1, index 10 = level 9 to 10 (docs/RETENTION_V111.md).
	EarlyCosts = { 70, 100, 140, 190, 270, 400, 620, 880, 1220, 1620 },
	-- Speed added when the treadmill reaches level L (1..MaxLevel): GainQuad * L^2 + GainLinear * L + GainBase -> 31, 44, 59, 76, ...
	GainQuad = 1,
	GainLinear = 10,
	GainBase = 20,
	-- Holding on the treadmill fills the train bar in TrainSeconds and pays one train gain.
	TrainSeconds = 3,
	-- 0.111.0 Retention pass (docs/RETENTION_V111.md): training rates 0.8 / 0.10 / 0.06.
	-- Speed per second while training = TrainRateBase + TrainRatePerUpgrade * Treadmill upgrade level + TrainRatePerLevel * treadmill level
	TrainRateBase = 0.8,
	TrainRatePerUpgrade = 0.10,
	TrainRatePerLevel = 0.06,
	Key = "E",
	DeckHalfWidth = 2.9,
	DeckHalfLength = 4.9,
	DeckHeightDown = 1.2,
	DeckHeightUp = 6,
}
-- 0.111.0 Retention (docs/RETENTION_V111.md): Crew bonus gives +3% card income per owned unit,
-- capped at +600% (6.0). Hatch coin bonuses are paid once per hatched unit by rarity.
GameConfig.Crew = {
	IncomeBonusPerUnit = 0.03,
	IncomeBonusCap = 6.0,
}
GameConfig.HatchCoinBonus = {
	Common = 100,
	Rare = 150,
	Epic = 300,
	Legendary = 700,
	Mythic = 1500,
}
-- 0.114.0 Steal stage 3 (docs/STEAL_V114.md): a stolen buried card hatch pays 2.0x hatch coins
-- and grants one copy of every card in the zone's stand pack (9 cards, or 10 in Zone 6).
-- 0.121.0 Deeper Chase (docs/DEEPERCHASE_V121.md): the buried card moved 61 studs inside the
-- gate, so the walk loop passed 62 s and the stolen hatch coin multiplier rose to 2.5x.
GameConfig.StolenHatchCoinMultiplier = 2.5
-- Speed needed to pass each zone gate (index = zone number).
GameConfig.ZoneSpeedRequirements = { 0, 100, 200, 300, 400, 500 }
-- Z position of each zone gate (index = zone number).
GameConfig.GateZ = { 366, 166, -34, -234, -434, -634 }

-- Guardian chase (M5)
GameConfig.GuardianSpeed = 12
-- 0.114.0 Steal stage 4: buried-card guardians wake in 0.5 s and chase at 17.5; stand packs stay 1.5 s and 12.
-- 0.121.0 Deeper Chase: buried-card guardian chases at 19.5 so the sprint escape stays at 2-8 studs;
-- stand-pack guardians stay at 12.
GameConfig.GuardianCardSpeed = 19.5
GameConfig.GuardianCatchRadius = 2.5
-- QC_GUARDIANS_V81 stage 1 (fair chase): chase length, give-up distance, safe spawn room.
GameConfig.GuardianChaseSeconds = 20
GameConfig.GuardianGiveUpDistance = 40
GameConfig.GuardianSafeSpawnRoom = 16
-- 0.114.0 Steal stage 4: buried-card wake 0.5 s; stand packs keep GuardianWakeSeconds = 1.5.
GameConfig.GuardianCardWakeSeconds = 0.5
GameConfig.GuardianNestSideOffset = 22
GameConfig.GuardianNestBackOffset = 4
GameConfig.CorridorY = 16.2
GameConfig.CorridorXMin = -262
GameConfig.CorridorXMax = -105
GameConfig.ZoneTopZ = 376
GameConfig.ZoneLengthZ = 200
-- Entering the base yard past this Z with a pack secures it.
GameConfig.SafeZoneZ = 380
-- 0.121.0 Deeper Chase: during a buried-card chase the guardian growls again when the player
-- passes this Z in Zone 1 (deeper zones use the same 26 studs before their own gate).
GameConfig.BuriedGrowlZ = 340
-- Guardian Chase 0.110.0 stage 3: red ring pulse every 1.5 s during a chase.
GameConfig.GuardianChaseRingSeconds = 1.5
-- Guardian Chase 0.110.0 stage 4: coins paid at Z 380 after a real escaped chase (no saved flag).
GameConfig.GuardianEscapeCoins = 10
-- Guardian Chase 0.110.0 stage 5: hold before respawn so the player sees the catch.
GameConfig.GuardianCatchHoldSeconds = 0.6
-- Sound: plot pads for the music state. Plot1..5 pads are 40 x 40 at Z 705, 48 studs apart; the treadmill sits in front.
GameConfig.AudioPlotZones = {
	Plot1X = -200,
	PlotSpacingX = 48,
	PlotHalfX = 22,
	PlotMinZ = 668,
	PlotMaxZ = 727,
}
-- Optional sound asset ids for the guardian. Leave empty to skip sound.
GameConfig.GuardianSounds = { Wake = "", Caught = "" }

-- Plots and pack opening (Part B)
GameConfig.PlotCount = 5
GameConfig.OpenLuckMultiplier = 1.0

-- First Minute pass (0.108.0, docs/FIRST_MINUTE_V108.md): the first free stand pack (the first
-- pack a save ever opens) hatches one guaranteed Common unit after the player closes the 9-card
-- panel. 4 s hatch, +3 income/s (0.112.0 early income fix). 0.113.0 Steal stages 1 and 2
-- (docs/STEAL_V113.md) cut the stolen-card hatch from 30 s to 4 s too.
GameConfig.FirstPackHatch = {
	Seconds = 4,
	CardId = "p1-01", -- The Sound of Your Heart: Common, pays FirstPackHatch.Income
	Rarity = "Common",
	Income = 3,
}

-- First 30 Seconds stage 3 (0.116.0, docs/FIRST2MIN_V116.md): TRY A STEAL offer.
-- The world marker shows on the nearest buried card from 26 studs away and hides at 10 studs
-- where the real card takes over. The focused ring uses the existing hatch ring texture and
-- is at least 110 px on a 320-wide phone, sized around the card so the card stays readable.
GameConfig.StealOffer = {
	MarkerMaxDistance = 26,
	MarkerHideDistance = 10,
	FocusRingMinPixels = 110,
	FocusRingPadding = 18,
}

-- Upgrade Board: coin cost per level = floor(BaseCost * CostGrowth ^ level)
-- MaxUpgradeLevel is the save clamp ceiling; each upgrade also has its own MaxLevel where its effect stops.
GameConfig.MaxUpgradeLevel = 25
GameConfig.Upgrades = {
	Treadmill = {
		Name = "Treadmill",
		BaseCost = 100,
		CostGrowth = 2,
		MaxLevel = 25,
		Info = "More Speed per second while training on your treadmill",
	},
	Grip = { Name = "Grip", BaseCost = 150, CostGrowth = 2, MaxLevel = 4, Info = "Less carry slowdown" },
	Luck = { Name = "Luck", BaseCost = 200, CostGrowth = 2, MaxLevel = 8, Info = "Better pack odds" },
	Shelf = { Name = "Shelf", BaseCost = 400, CostGrowth = 1.6, MaxLevel = 25, Info = "More income per card" },
}
GameConfig.UpgradeOrder = { "Treadmill", "Grip", "Luck", "Shelf" }
GameConfig.Upgrades.Grip.SlowReductionPerLevel = 5
GameConfig.Upgrades.Luck.ChancePerLevel = 5
GameConfig.Upgrades.Luck.ChanceCap = 40
GameConfig.Upgrades.Shelf.IncomeBonusPerLevel = 0.12

-- UNITS panel: a duplicate sells for UnitSellPercent of its hatch value (card income * UnitHatchValuePerIncome).
GameConfig.UnitHatchValuePerIncome = 40
GameConfig.UnitSellPercent = 0.25

-- Rebirth (M8)
GameConfig.RebirthSpeedRequired = 1000
GameConfig.RebirthIncomeBonus = 0.25
-- 0.111.0 Retention stage 5: one-shot cue when current Speed first reaches the rebirth requirement.
GameConfig.RebirthReadyText = "Rebirth ready! Go to the Rebirth Altar."
GameConfig.RebirthReadyCue = "level_up"
-- Sound asset id for the rebirth jingle. Empty = no extra sound: the 0.45.0 audio cue "rebirth"
-- (AudioLogic.SoundIdsV2.rebirth, on the allow list) plays the rebirth stinger. The old free
-- Creator Store sound 12222253 was not on the allow list and played twice with that stinger.
GameConfig.RebirthSound = ""

-- Studio Assistant helpers (M10). Tier order: Intern, Editor, Producer.
-- Owner rebalance 0.51.0: helpers are a small flat bonus on top of unit income. Full payback
-- 1,000 s / 1,500 s / 9,333 s and upgrade payback 1,556 s / 13,250 s (0.70.0), long against the 30 s hatch
-- (first free pack: 4 s, docs/FIRST_MINUTE_V108.md).
-- 0.70.0 pacing pass: Producer 280,000 (upgrade 265,000); docs/PACING_V70.md.
GameConfig.Helpers = {
	{
		Name = "Intern",
		Price = 1000,
		Income = 1,
		Body = Color3.fromRGB(26, 188, 172),
		Trim = Color3.fromRGB(205, 240, 235),
	},
	{
		Name = "Editor",
		Price = 15000,
		Income = 10,
		Body = Color3.fromRGB(40, 120, 235),
		Trim = Color3.fromRGB(255, 200, 60),
	},
	{
		Name = "Producer",
		Price = 280000,
		Income = 30,
		Body = Color3.fromRGB(160, 90, 255),
		Trim = Color3.fromRGB(255, 200, 60),
	},
}

return GameConfig
