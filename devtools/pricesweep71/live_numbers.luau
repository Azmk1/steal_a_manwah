--!strict
-- live_numbers.luau: live-number dump for the 0.71.0 price consistency sweep.
-- Reads the ModuleScript sources straight out of Place1.rbxl (the same scripts the place runs),
-- loads them, and prints one JSON object with the live prices, odds, treadmill curve and the
-- label strings the real label functions produce. check_prices.mjs runs this with Lune so the
-- sweep never carries typed-in copies of economy numbers.
-- Run from devtools/:  lune run pricesweep71/live_numbers.luau
-- Optional env PRICE_SWEEP_PLACE: path to another place file (used by the negative test).
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local BASE = getfenv(0)
local placePath = process.env.PRICE_SWEEP_PLACE or "../Place1.rbxl"

local function sandbox(extra: any): any
	return setmetatable(extra or {}, { __index = BASE })
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local replicatedStorage = game:GetService("ReplicatedStorage")
local serverStorage = game:GetService("ServerStorage")

local function sourceOf(service: any, name: string): string
	local inst = service:FindFirstChild(name)
	if not inst or not inst:IsA("ModuleScript") then
		error("Missing ModuleScript " .. name .. " in " .. placePath)
	end
	return inst.Source
end

local function loadSource(name: string, source: string, env: any): any
	local chunk, err = loadstring(source, "@" .. placePath .. ":" .. name)
	if not chunk then
		error("Could not compile " .. name .. " from " .. placePath .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local sources: { [string]: string } = {
	CardData = sourceOf(replicatedStorage, "CardData"),
	GameConfig = sourceOf(replicatedStorage, "GameConfig"),
	GameLogic = sourceOf(replicatedStorage, "GameLogic"),
	TrailsLogic = sourceOf(replicatedStorage, "TrailsLogic"),
	SummonsLogic = sourceOf(replicatedStorage, "SummonsLogic"),
	PlotMachineLogic = sourceOf(replicatedStorage, "PlotMachineLogic"),
	PropCatalog = sourceOf(replicatedStorage, "PropCatalog"),
	PropManifest = sourceOf(serverStorage, "PropManifest"),
}

local modules: { [string]: any } = {}
modules.CardData = loadSource("CardData", sources.CardData, sandbox({}))
modules.GameConfig = loadSource(
	"GameConfig",
	sources.GameConfig,
	sandbox({
		Color3 = {
			fromRGB = function(r: number, g: number, b: number)
				return { r, g, b }
			end,
		},
	})
)
modules.TrailsLogic = loadSource("TrailsLogic", sources.TrailsLogic, sandbox({}))
modules.SummonsLogic = loadSource("SummonsLogic", sources.SummonsLogic, sandbox({}))
modules.PlotMachineLogic = loadSource("PlotMachineLogic", sources.PlotMachineLogic, sandbox({}))
modules.PropCatalog = loadSource("PropCatalog", sources.PropCatalog, sandbox({}))
modules.PropManifest = loadSource("PropManifest", sources.PropManifest, sandbox({}))
local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_self: any, name: string)
				return name
			end,
		}
	end,
}
modules.GameLogic = loadSource(
	"GameLogic",
	sources.GameLogic,
	sandbox({
		game = serviceStub,
		require = function(name: string): any
			return modules[name]
		end,
	})
)

local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local TrailsLogic = modules.TrailsLogic
local SummonsLogic = modules.SummonsLogic
local PlotMachineLogic = modules.PlotMachineLogic
local PropCatalog = modules.PropCatalog
local PropManifest = modules.PropManifest
local CardData = modules.CardData

local function comma(n: number): string
	local out = tostring(math.floor(n))
	while true do
		local nextOut, count = string.gsub(out, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		out = nextOut
	end
	return out
end

local trails: any = {}
for _, def in ipairs(TrailsLogic.Trails) do
	local text = TrailsLogic.commaNumber(def.price)
	table.insert(trails, {
		id = def.id,
		name = def.name,
		tier = def.tier,
		price = def.price,
		priceText = text,
		priceLabel = "PRICE $" .. text,
		buyLabel = "BUY $" .. text,
	})
end

local summons: any = {}
for _, def in ipairs(SummonsLogic.Summons) do
	local text = SummonsLogic.commaNumber(def.price)
	table.insert(summons, {
		id = def.id,
		name = def.name,
		tier = def.tier,
		price = def.price,
		priceText = text,
		priceLabel = "PRICE $" .. text,
		buyLabel = "BUY $" .. text,
	})
end

local helpers: any = {}
local helperLabels: any = {}
local previousPrice = 0
for index, def in ipairs(GameConfig.Helpers) do
	local upgradeCost = def.Price - previousPrice
	local label = PlotMachineLogic.helperLabel(index - 1, GameConfig.Helpers)
	table.insert(helpers, {
		name = def.Name,
		price = def.Price,
		income = def.Income,
		priceText = comma(def.Price),
		upgradeCost = upgradeCost,
		upgradeText = comma(upgradeCost),
		paybackSeconds = math.floor(def.Price / def.Income),
		upgradePaybackSeconds = if index > 1 then math.floor(upgradeCost / (def.Income - GameConfig.Helpers[index - 1].Income)) else 0,
	})
	table.insert(helperLabels, {
		tier = index - 1,
		title = label.title,
		nowLine = label.nowLine,
		nextLine = label.nextLine,
		addLine = label.addLine,
	})
	previousPrice = def.Price
end
do
	local maxLabel = PlotMachineLogic.helperLabel(#GameConfig.Helpers, GameConfig.Helpers)
	table.insert(helperLabels, {
		tier = #GameConfig.Helpers,
		title = maxLabel.title,
		nowLine = maxLabel.nowLine,
		nextLine = maxLabel.nextLine,
		addLine = maxLabel.addLine,
	})
end

local treadmillMax = GameConfig.Treadmill.MaxLevel
local treadmillCosts: any = {}
local treadmillTotal = 0
for level = 0, treadmillMax - 1 do
	local cost = GameLogic.treadmillCost(level)
	table.insert(treadmillCosts, cost)
	treadmillTotal += cost
end
local ringFirst = PlotMachineLogic.speedLabel(0, GameLogic.treadmillCost(0), GameLogic.treadmillSpeedGain(1))
local ringMax = PlotMachineLogic.speedLabel(treadmillMax, 0, 0)

local boardConfig = {
	order = GameConfig.UpgradeOrder,
	upgrades = GameConfig.Upgrades,
	maxLevel = GameConfig.MaxUpgradeLevel,
	treadmillMax = treadmillMax,
	rebirthBonus = GameConfig.RebirthIncomeBonus,
}
local boardFresh = PropCatalog.boardText({ upgrades = {}, treadmillLevel = 0, rebirths = 0 }, boardConfig)
local boardLate = PropCatalog.boardText({ upgrades = { Treadmill = 4, Grip = 2, Luck = 3, Shelf = 5 }, treadmillLevel = 999, rebirths = 2 }, boardConfig)
local boardRows: any = {}
for _, row in ipairs(boardLate.rows) do
	table.insert(boardRows, {
		key = row.key,
		name = row.name,
		level = row.level,
		maxLevel = row.maxLevel,
		cost = row.cost,
		costText = row.costText,
		text = row.text,
	})
end

-- PACK INFO odds line, built the same way HudClient.packOddsText builds it.
local RARITY_ORDER = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
local packs: any = {}
for _, pack in ipairs(CardData.packs) do
	local parts: any = {}
	for _, rarity in ipairs(RARITY_ORDER) do
		local value = pack.odds[rarity] or 0
		table.insert(parts, rarity .. " " .. tostring(value) .. "%")
	end
	table.insert(packs, {
		id = pack.id,
		name = pack.name,
		zone = pack.zone,
		odds = pack.odds,
		oddsText = "Chance per card: " .. table.concat(parts, " · "),
	})
end

local hudSource = ""
do
	local hud = game:GetService("StarterGui"):FindFirstChild("Hud")
	local client = hud and hud:FindFirstChild("HudClient")
	if client and client:IsA("LocalScript") then
		hudSource = client.Source
	end
end
local function has(haystack: string, needle: string): boolean
	return string.find(haystack, needle, 1, true) ~= nil
end
local hud = {
	length = #hudSource,
	packOdds = has(hudSource, "pack.odds[r]"),
			oddsLabel = has(hudSource, '"Chance per card: " .. packOddsText(pack)'),
	trailPrice = has(hudSource, '"PRICE $" .. commaNumber(def.price)'),
	trailBuy = has(hudSource, '"BUY $" .. commaNumber(def.price)'),
	helperBuy = has(hudSource, '"BUY $" .. commaNumber(cost)'),
}

local upgrades: any = {}
for name, def in pairs(GameConfig.Upgrades) do
	upgrades[name] = { baseCost = def.BaseCost, costGrowth = def.CostGrowth, maxLevel = def.MaxLevel }
end

-- Scan the place's own scripts for hard-coded price strings and superseded 0.69.0 numbers.
-- Data modules (ServerStorage Unit_/Guardian_/Pack_) and LegacyTemplate never show text, so skip them.
local STALE_TOKENS = {
	"8,000",
	"20,000",
	"150,000",
	"25,000",
	"45,000",
	"59,000",
	"Producer 60,000",
	"upgrade 45,000",
	"150000 ->",
	"100000 ->",
	"1,556 s / 2,250 s",
	"69.5%",
	"MAX LEVEL 25",
}
local function isPlayerScript(inst: any): boolean
	if not (inst:IsA("Script") or inst:IsA("LocalScript") or inst:IsA("ModuleScript")) then
		return false
	end
	if string.match(inst.Name, "^Unit_") or string.match(inst.Name, "^Guardian_") or string.match(inst.Name, "^Pack_") then
		return false
	end
	local node = inst
	while node do
		if node.Name == "LegacyTemplate" then
			return false
		end
		node = node.Parent
	end
	return true
end
-- Whole-number match: "20,000" must not match inside "220,000".
local function hasToken(line: string, token: string): boolean
	local from = 1
	while true do
		local i = string.find(line, token, from, true)
		if not i then
			return false
		end
		local before = if i > 1 then string.sub(line, i - 1, i - 1) else ""
		local after = string.sub(line, i + #token, i + #token)
		if not string.match(before, "%d") and not string.match(after, "%d") then
			return true
		end
		from = i + 1
	end
end
local placeScan: any = {}
local services = { replicatedStorage, serverStorage, game:GetService("ServerScriptService"), game:GetService("StarterPlayer"), game:GetService("StarterGui") }
for _, service in ipairs(services) do
	for _, inst in service:GetDescendants() do
		if isPlayerScript(inst) then
			local source = inst.Source
			local lineNo = 0
			for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
				lineNo += 1
				for _, token in ipairs(STALE_TOKENS) do
					if hasToken(line, token) then
						table.insert(placeScan, {
							script = inst:GetFullName(),
							line = lineNo,
							kind = "stale token",
							text = string.sub(line, 1, 160),
						})
						break
					end
				end
				-- Hard-coded prices in code strings only; comment examples are not shown to players.
				if not string.match(line, "^%s*%-%-") then
					for quoted in string.gmatch(line, '"([^"]*)"') do
						if string.find(quoted, "%$%d") or string.find(quoted, "%d[%d,]* coins") then
							if quoted ~= "$0" and quoted ~= "+$0/s" and quoted ~= "$" then
								table.insert(placeScan, {
									script = inst:GetFullName(),
									line = lineNo,
									kind = "hard-coded price string",
									text = string.sub(line, 1, 160),
								})
							end
						end
					end
				end
			end
		end
	end
end

local dump = {
	place = placePath,
	version = GameConfig.Version,
	placeScan = placeScan,
	hud = hud,
	upgrades = upgrades,
	trails = trails,
	summons = summons,
	helpers = helpers,
	helperLabels = helperLabels,
	propManifestHelperPrices = {
		intern = PropManifest.helpers.helper_intern.price,
		editor = PropManifest.helpers.helper_editor.price,
		producer = PropManifest.helpers.helper_producer.price,
	},
	treadmill = {
		maxLevel = treadmillMax,
		gainFirst = GameLogic.treadmillSpeedGain(1),
		gainMax = GameLogic.treadmillSpeedGain(treadmillMax),
		costs = treadmillCosts,
		totalCost = treadmillTotal,
		speedAtMax = GameLogic.treadmillSpeedAtLevel(treadmillMax),
		ringFirst = ringFirst,
		ringMax = ringMax,
	},
	board = {
		freshTreadmillLine = boardFresh.treadmillLine,
		lateTreadmillLine = boardLate.treadmillLine,
		lateRebirthLine = boardLate.rebirthLine,
		rows = boardRows,
	},
	packs = packs,
}

print(serde.encode("json", dump))
