-- inspect_colors.luau: read-only colour dump of key yard, spawn and zone deco parts (0.78.0 pass).
-- Run from devtools/: lune run atmosv78/inspect_colors.luau

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local game = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))

local function hex(c: any): string
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local WANT = {
	YardFloor = true, SafeBorder = true, SafeGlowFront = true, SafeGlowBack = true, SafeCrystal = true,
	SafeCrystalCore = true, SpawnRing_1 = true, SpawnRingInner_1 = true, PaveSpawnPlaza = true,
	SpawnPlazaBorder_N = true, PaveAvenue = true, AvenueRunner = true, WallFrontWingL = true,
	TitleBanner_1 = true, ToriiGlow = true, PillarL = true, TopBeam = true, LowerBeam = true, TopCap = true,
	PlinthL = true, PaveSafeLink = true, PavePlotLane = true, PaveBoardPad = true, PaveMarketLane = true,
	PaveSellPad = true, ServicePlazaLine = true, WallGlowFL = true, WallGlowL = true, WallGlowB = true,
	Hill_1 = true, PalmTrunk_1 = true, PalmCrown_1 = true, PalmLeaf_1_1 = true,
	Road = true, RoadGuide1 = true, PedestalDais = true, PedestalDaisRing_1 = true,
	CanyonPanelL = true, CanyonPanelCapL = true, CanyonPanelGlowL = true,
}
local WANT_NAMES = { "PalmTrunk_1", "PalmCrown_1", "PalmLeaf_1_1", "StallBase", "Counter", "CounterTop", "AwningStripe", "CraftBeam", "CraftTopStrip", "Post" }

local WS = game:GetService("Workspace")
local MA = WS:FindFirstChild("MapAdditions")
for _, d in ipairs(MA:GetDescendants()) do
	if d:IsA("BasePart") and (WANT[d.Name] or table.find(WANT_NAMES, d.Name)) then
		local ok, mat = pcall(function()
			return d.Material
		end)
		local okN, neon = pcall(function()
			return d.NeonMaterial
		end)
		print(string.format("%s | %s | %s | %s", d.Name, d.Parent and d.Parent.Name or "?", hex(d.Color), ok and tostring(mat) or "?"))
		if okN and neon ~= nil then
			print("   NeonMaterial=" .. tostring(neon))
		end
	end
end
