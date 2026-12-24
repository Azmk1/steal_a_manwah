--!strict
-- dump_rc2.luau: reads the real 0.54.0 GuiTheme, GuiLayout and GameConfig values for the
-- release-candidate-two screen renders. Run from devtools/: lune run layout/dump_rc2.luau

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
local TrailsLogic = loadModule("extracted/ReplicatedStorage.TrailsLogic.luau", sandbox({}))
local SummonsLogic = loadModule("extracted/ReplicatedStorage.SummonsLogic.luau", sandbox({}))

local D = GuiTheme.Design
local screenList = {
	{ w = 844, h = 390 },
	{ w = 640, h = 360 },
}

local screens = {}
for _, screen in ipairs(screenList) do
	local vw, vh = screen.w, screen.h
	local virtualW, virtualH, s = GuiTheme.virtualSize(vw, vh)
	local panelW, panelH = GuiTheme.panelSize(virtualW, virtualH)
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local panel = GuiLayout.centerPanel(panelW * s, panelH * s, safe)
	local toastW = math.min(D.ToastWidth, virtualW - D.Margin * 2)
	local toastH = math.max(D.ToastHeight, 42)
	local goalDesignW = 390 - D.Margin * 2
	local gr = GuiLayout.goalCardRect(vw, vh, goalDesignW, GuiTheme.FirstHelp.GoalHeight, s)
	local guide = GuiLayout.guideCardRect(vw, vh, GuiTheme.FirstHelp.GuideWidth, GuiTheme.FirstHelp.GuideHeight, s, GuiTheme.FirstHelp.GuideY)
	local hl = GuiLayout.hudLayout(vw, vh)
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
		toast = GuiLayout.toastAbovePull(vw, vh, toastW, toastH, s),
		goal = gr,
		guide = guide,
		panelInnerW = hl.width - D.Margin * 2,
		touch44 = GuiLayout.touchTargetSize(44, s),
	})
end

local out = {
	palette = convertColors(GuiTheme.Palette),
	text = GuiTheme.Text,
	type = GuiTheme.Type,
	design = {
		margin = D.Margin,
		corner = D.Corner,
		panelHeader = D.PanelHeader,
		toastSeconds = D.ToastSeconds,
		actionGap = D.ActionGap,
		actionHeight = D.ActionHeight,
	},
	firstHelp = {
		goalHeight = GuiTheme.FirstHelp.GoalHeight,
		goalBarY = GuiTheme.FirstHelp.GoalBarY,
		goalBarHeight = GuiTheme.FirstHelp.GoalBarHeight,
		guideY = GuiTheme.FirstHelp.GuideY,
		guideWidth = GuiTheme.FirstHelp.GuideWidth,
		guideHeight = GuiTheme.FirstHelp.GuideHeight,
		skipWidth = GuiTheme.FirstHelp.SkipWidth,
	},
	version = GameConfig.Version,
	gameLink = GameConfig.GameLink,
	helpers = GameConfig.Helpers,
	upgrades = GameConfig.Upgrades,
	upgradeOrder = GameConfig.UpgradeOrder,
	upgradeMax = GameConfig.MaxUpgradeLevel,
	treadmill = GameConfig.Treadmill,
	rebirth = {
		speed = GameConfig.RebirthSpeedRequired,
		bonus = GameConfig.RebirthIncomeBonus,
	},
	zones = GameConfig.ZoneNames,
	zoneTitles = GameConfig.ZoneTitles,
	zoneSpeed = GameConfig.ZoneSpeedRequirements,
	unitHatchPerIncome = GameConfig.UnitHatchValuePerIncome,
	unitSell = GameConfig.UnitSellPercent,
	trails = TrailsLogic.Trails,
	summons = SummonsLogic.Summons,
	screens = screens,
}

print(serde.encode("json", out))
