--!strict
-- dump_v63.luau: reads the real 0.63.0 HUD values for the cost label layout renders.
-- Loads the live GuiTheme, GuiLayout, GameConfig, GameLogic, CardData, TrailsLogic, SummonsLogic,
-- DailyLogic, PlotMachineLogic and FirstHelpLogic from devtools/extracted/ and prints one JSON line.
-- Run from devtools/: lune run layout/dump_v63.luau

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local BASE = getfenv(0)
local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local function toHexList(c)
	if type(c) ~= "table" then
		return { 255, 255, 255 }
	end
	return {
		math.floor(c[1] * 255 + 0.5),
		math.floor(c[2] * 255 + 0.5),
		math.floor(c[3] * 255 + 0.5),
	}
end

local function convertColors(tbl)
	if type(tbl) ~= "table" then
		return tbl
	end
	local out = {}
	for k, v in pairs(tbl) do
		if type(v) == "table" and type(v[1]) == "number" and v[2] ~= nil and v[3] ~= nil and #v == 3 then
			out[k] = toHexList(v)
		elseif type(v) == "table" then
			out[k] = convertColors(v)
		else
			out[k] = v
		end
	end
	return out
end

local GuiTheme = loadModule(
	"extracted/ReplicatedStorage.GuiTheme.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r / 255, g / 255, b / 255 }
			end,
		},
	})
)
local GuiLayout = loadModule("extracted/ReplicatedStorage.GuiLayout.luau", sandbox({}))
local GameConfig = loadModule(
	"extracted/ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
local CardData = loadModule("extracted/ReplicatedStorage.CardData.luau", sandbox({}))
local TrailsLogic = loadModule("extracted/ReplicatedStorage.TrailsLogic.luau", sandbox({}))
local SummonsLogic = loadModule("extracted/ReplicatedStorage.SummonsLogic.luau", sandbox({}))
local DailyLogic = loadModule("extracted/ReplicatedStorage.DailyLogic.luau", sandbox({}))
local PlotMachineLogic = loadModule("extracted/ReplicatedStorage.PlotMachineLogic.luau", sandbox({}))
local Modules = {
	CardData = CardData,
	GameConfig = GameConfig,
	TrailsLogic = TrailsLogic,
	SummonsLogic = SummonsLogic,
	GuiTheme = GuiTheme,
	GuiLayout = GuiLayout,
}
local function moduleEnv(extra)
	local base = sandbox(extra)
	base.game = {
		GetService = function()
			return {
				WaitForChild = function(_, name)
					return name
				end,
			}
		end,
	}
	base.ReplicatedStorage = {
		WaitForChild = function(_, name)
			return name
		end,
	}
	base.require = function(name)
		if type(name) == "string" and Modules[name] ~= nil then
			return Modules[name]
		end
		error("Unknown module require: " .. tostring(name))
	end
	return base
end
local FirstHelpLogic = loadModule("extracted/ReplicatedStorage.FirstHelpLogic.luau", moduleEnv())
local GameLogic = loadModule("extracted/ReplicatedStorage.GameLogic.luau", moduleEnv())

local D = GuiTheme.Design
local screenList = {
	{ w = 844, h = 390 },
	{ w = 640, h = 360 },
	{ w = 1080, h = 1920 },
}

local screens = {}
for _, screen in ipairs(screenList) do
	local vw, vh = screen.w, screen.h
	local virtualW, virtualH, s = GuiTheme.virtualSize(vw, vh)
	local panelW, panelH = GuiTheme.panelSize(virtualW, virtualH)
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local panel = GuiLayout.centerPanel(panelW * s, panelH * s, safe)
	local hl = GuiLayout.hudLayout(vw, vh)
	local toastW = math.min(D.ToastWidth, virtualW - D.Margin * 2)
	table.insert(screens, {
		w = vw,
		h = vh,
		scale = s,
		virtualW = virtualW,
		virtualH = virtualH,
		panelDesignW = panelW,
		panelDesignH = panelH,
		panel = panel,
		safe = safe,
		layout = hl,
		raw = GuiLayout.rawControlRects(vw, vh),
		jump = GuiLayout.jumpZone(vw, vh),
		prompts = GuiLayout.promptRects(vw, vh),
		ring = GuiLayout.ringRect(vw, vh),
		toast = GuiLayout.toastAbovePull(vw, vh, toastW, 42, s),
	})
end

-- Speed (treadmill) scenarios: live cost curve and Speed gains.
local speedScenarios = {}
local speedStates = {
	{ key = "lv0_new", level = 0, speed = 42, coins = 120 },
	{ key = "lv0_afford", level = 0, speed = 42, coins = 999999 },
	{ key = "lv2", level = 2, speed = 124, coins = 999999 },
	{ key = "lv3", level = 3, speed = 200, coins = 999999 },
	{ key = "lv9", level = 9, speed = 1234, coins = 999999 },
	{ key = "lv24", level = 24, speed = 1234567, coins = 999999 },
	{ key = "max", level = 25, speed = 1234567, coins = 999999 },
	{ key = "sixdigit", level = 12, speed = 1234, coins = 999999, costOverride = 123450 },
}
for _, st in ipairs(speedStates) do
	local cost = if st.costOverride ~= nil then st.costOverride else GameLogic.treadmillCost(st.level)
	local gain = GameLogic.treadmillSpeedGain(st.level + 1)
	local rate = GameLogic.speedPerSecond({ upgrades = { Treadmill = 0 }, treadmillLevel = st.level })
	local ring = PlotMachineLogic.speedLabel(st.level, cost or 0, gain)
	table.insert(speedScenarios, {
		key = st.key,
		level = st.level,
		maxLevel = GameConfig.Treadmill.MaxLevel,
		speed = st.speed,
		coins = st.coins,
		cost = cost,
		gain = gain,
		rate = rate,
		ring = ring,
	})
end

local function trailRows(coins, owned, equipped)
	local state = { owned = owned, equipped = equipped }
	local rows = {}
	for _, def in ipairs(TrailsLogic.Trails) do
		local view = TrailsLogic.rowView(state, def.id, coins)
		table.insert(rows, {
			id = def.id,
			name = def.name,
			tier = def.tier,
			price = def.price,
			blurb = def.blurb,
			colorHex = def.colorHex,
			owned = view.owned,
			equipped = view.equipped,
			affordable = view.affordable,
		})
	end
	return rows
end

local function summonRows(coins, owned, activeId, activeUntil, cooldowns)
	local state = SummonsLogic.defaultState()
	state.owned = owned
	state.activeId = activeId or ""
	state.activeUntil = activeUntil or 0
	state.cooldowns = cooldowns or {}
	local rows = {}
	for _, def in ipairs(SummonsLogic.Summons) do
		local view = SummonsLogic.rowView(state, def.id, coins, 1000)
		table.insert(rows, {
			id = def.id,
			name = def.name,
			tier = def.tier,
			price = def.price,
			blurb = def.blurb,
			colorHex = def.colorHex,
			owned = view.owned,
			affordable = view.affordable,
			callable = view.callable,
			statusText = view.statusText,
		})
	end
	return rows
end

local resultCards = {}
for _, spec in ipairs({
	{ id = "p2-05", isNew = true, rank = 1 },
	{ id = "p4-06", isNew = false, rank = 2 },
	{ id = "p6-09", isNew = false, rank = 3 },
	{ id = "p1-01", isNew = true, rank = 1 },
}) do
	for _, card in ipairs(CardData.cards) do
		if card.id == spec.id then
			table.insert(resultCards, {
				id = card.id,
				name = card.name,
				rarity = card.rarity,
				genre = card.genre,
				income = card.income,
				isNew = spec.isNew,
				rank = spec.rank,
			})
		end
	end
end

local out = {
	palette = convertColors(GuiTheme.Palette),
	rarity = convertColors(GuiTheme.Rarity),
	text = GuiTheme.Text,
	design = {
		width = D.Width,
		margin = D.Margin,
		topBarHeight = D.TopBarHeight,
		panelHeader = D.PanelHeader,
		panelRowGap = D.PanelRowGap,
		scrollBar = GuiTheme.Units.ScrollBar,
		resultRowHeight = GuiTheme.Results.RowHeight,
		resultGap = GuiTheme.Results.Gap,
		wideBreakpoint = GuiTheme.Results.WideBreakpoint,
	},
	version = GameConfig.Version,
	gameLink = GameConfig.GameLink,
	zeroSpeed = FirstHelpLogic.Texts.ZeroSpeed,
	treadmill = {
		costBase = GameConfig.Treadmill.CostBase,
		costQuad = GameConfig.Treadmill.CostQuad,
		maxLevel = GameConfig.Treadmill.MaxLevel,
	},
	zoneNames = GameConfig.ZoneNames,
	rarityOrder = GuiTheme.RarityOrder,
	ringSize = PlotMachineLogic.Layout.Labels.SpeedSize,
	ringRows = {
		{ name = "Title", y = 0.19, h = 0.30 },
		{ name = "Info", y = 0.47, h = 0.24 },
		{ name = "Hint", y = 0.77, h = 0.16 },
	},
	speed = speedScenarios,
	trails = {
		{ key = "normal", coins = 12480, rows = trailRows(12480, { "dust" }, "dust") },
		{ key = "rich", coins = 999999, rows = trailRows(999999, { "dust" }, "dust") },
	},
	summons = {
		{ key = "normal", coins = 12480, rows = summonRows(12480, {}, nil) },
		{ key = "rich", coins = 999999, rows = summonRows(999999, {}, nil) },
		{ key = "owned", coins = 999999, rows = summonRows(999999, { "merc", "gosu" }, "merc", 1017, { gosu = 1042 }) },
	},
	daily = {
		goalSets = DailyLogic.GoalSets,
		zoneNames = DailyLogic.ZoneNames,
		streakBonus = { ["3"] = DailyLogic.StreakBonus[3], ["7"] = DailyLogic.StreakBonus[7] },
	},
	packs = CardData.packs,
	results = {
		packName = "Bookstore Row",
		cards = resultCards,
	},
	screens = screens,
}

print(serde.encode("json", out))
