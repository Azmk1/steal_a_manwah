-- GameConfig: gameplay numbers for Steal a Manhwa Pack.
local GameConfig = {}

GameConfig.ZoneNames = { "Newsstand Alley", "Bookstore Row", "Print House", "Webtoon Studio", "Archive Tower", "Finale Spire" }

-- Player movement
GameConfig.WalkSpeed = 16
GameConfig.SlowModeWalkSpeed = 8

-- Stealing and chase (M5)
GameConfig.CarrySlowPercent = 20
GameConfig.GuardianWakeSeconds = 1
GameConfig.GetawaySeconds = 12
GameConfig.OverdriveSpeedBonus = 0.15

-- Cards and income (M3)
GameConfig.MaxCardRank = 5
-- Rank 1 to 5: one rank per extra copy.
GameConfig.RankMultipliers = { 1.0, 1.15, 1.3, 1.5, 1.75 }
GameConfig.IncomeTickSeconds = 1

-- Treadmill and Speed (M4)
GameConfig.TreadmillSpeedBase = 1
GameConfig.TreadmillSpeedPerLevel = 0.5
-- Speed needed to pass each zone gate (index = zone number).
GameConfig.ZoneSpeedRequirements = { 0, 100, 200, 300, 400, 500 }
-- Z position of each zone gate (index = zone number).
GameConfig.GateZ = { 366, 166, -34, -234, -434, -634 }

-- Guardian chase (M5)
GameConfig.GuardianSpeed = 14
GameConfig.GuardianCatchRadius = 3.5
GameConfig.GuardianNestSideOffset = 22
GameConfig.GuardianNestBackOffset = 4
GameConfig.CorridorY = 16.2
GameConfig.CorridorXMin = -262
GameConfig.CorridorXMax = -105
GameConfig.ZoneTopZ = 376
GameConfig.ZoneLengthZ = 200
-- Entering the base yard past this Z with a pack secures it.
GameConfig.SafeZoneZ = 380
-- Optional sound asset ids for the guardian. Leave empty to skip sound.
GameConfig.GuardianSounds = { Wake = "", Caught = "" }

-- Plots and pack opening (Part B)
GameConfig.PlotCount = 5
GameConfig.OpenLuckMultiplier = 1.0

-- Upgrade Board: coin cost per level = floor(BaseCost * CostGrowth ^ level)
GameConfig.MaxUpgradeLevel = 25
GameConfig.Upgrades = {
	Treadmill = { Name = "Treadmill", BaseCost = 100, CostGrowth = 2, Info = "More Speed per second on the treadmill" },
	Grip = { Name = "Grip", BaseCost = 150, CostGrowth = 2, Info = "Less carry slowdown" },
	Luck = { Name = "Luck", BaseCost = 200, CostGrowth = 2, Info = "Better pack odds" },
	Shelf = { Name = "Shelf", BaseCost = 250, CostGrowth = 2, Info = "More income per card" },
}
GameConfig.UpgradeOrder = { "Treadmill", "Grip", "Luck", "Shelf" }
GameConfig.Upgrades.Grip.SlowReductionPerLevel = 5
GameConfig.Upgrades.Luck.ChancePerLevel = 5
GameConfig.Upgrades.Luck.ChanceCap = 40
GameConfig.Upgrades.Shelf.IncomeBonusPerLevel = 0.10

-- Rebirth (M8)
GameConfig.RebirthSpeedRequired = 500
GameConfig.RebirthIncomeBonus = 0.25
-- Sound asset id for the rebirth jingle (Creator Store, free). Empty = no sound.
GameConfig.RebirthSound = "rbxassetid://12222253"

-- Studio Assistant helpers (M10). Tier order: Intern, Editor, Producer.
GameConfig.Helpers = {
	{ Name = "Intern", Price = 500, Income = 5, Body = Color3.fromRGB(26, 188, 172), Trim = Color3.fromRGB(205, 240, 235) },
	{ Name = "Editor", Price = 5000, Income = 30, Body = Color3.fromRGB(40, 120, 235), Trim = Color3.fromRGB(255, 200, 60) },
	{ Name = "Producer", Price = 50000, Income = 200, Body = Color3.fromRGB(160, 90, 255), Trim = Color3.fromRGB(255, 200, 60) },
}

return GameConfig
