--!strict
-- dump_v55.luau: reads the real 0.55.0 GuiTheme, GuiLayout, FirstHelpLogic, ReturnLogic and
-- GameConfig values for the v55 phone renders. Run from devtools/:
-- lune run layout/dump_v55.luau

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
local Modules = { GameConfig = GameConfig }
local FirstHelpLogic = loadModule(
	"extracted/ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({
		game = {
			GetService = function()
				return {
					WaitForChild = function(_, name)
						return name
					end,
				}
			end,
		},
		require = function(name)
			return Modules[name]
		end,
	})
)
local ReturnLogic = loadModule(
	"extracted/ReplicatedStorage.ReturnLogic.luau",
	sandbox({
		game = {
			GetService = function()
				return {
					WaitForChild = function(_, name)
						return name
					end,
				}
			end,
		},
		require = function(name)
			return Modules[name]
		end,
	})
)

local baseProfile = {
	units = { { uid = 1 }, { uid = 2 }, { uid = 3 } },
	cards = { a = 1, b = 1, c = 1, d = 1, e = 1, f = 1, g = 1 },
	coins = 2450,
	speed = 42,
	rebirths = 0,
	helpers = { tier = 1 },
	upgrades = { Treadmill = 0, Grip = 0, Luck = 0, Shelf = 0 },
}
local function with(overrides)
	local p = {}
	for k, v in pairs(baseProfile) do
		p[k] = v
	end
	for k, v in pairs(overrides or {}) do
		p[k] = v
	end
	return p
end
local maxed = {}
for _, name in ipairs(GameConfig.UpgradeOrder) do
	maxed[name] = GameConfig.Upgrades[name].MaxLevel
end

local D = GuiTheme.Design
local screenList = {
	{ w = 844, h = 390 },
	{ w = 640, h = 360 },
}

local screens = {}
for _, screen in ipairs(screenList) do
	local vw, vh = screen.w, screen.h
	local virtualW, virtualH, s = GuiTheme.virtualSize(vw, vh)
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local gr = GuiLayout.goalCardRect(vw, vh, 390 - D.Margin * 2, GuiTheme.FirstHelp.GoalHeight, s)
	local guide = GuiLayout.guideCardRect(
		vw,
		vh,
		GuiTheme.FirstHelp.GuideWidth,
		GuiTheme.FirstHelp.GuideHeight,
		s,
		GuiTheme.FirstHelp.GuideY
	)
	local hl = GuiLayout.hudLayout(vw, vh)
	table.insert(screens, {
		w = vw,
		h = vh,
		scale = s,
		virtualW = virtualW,
		virtualH = virtualH,
		safe = safe,
		layout = hl,
		raw = GuiLayout.rawControlRects(vw, vh),
		jump = GuiLayout.jumpZone(vw, vh),
		goal = gr,
		guide = guide,
		returnRect = GuiLayout.returnCardRect(vw, vh),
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
		goalHatchDetail = FirstHelpLogic.Texts.GoalHatchDetail,
		step4 = FirstHelpLogic.Steps[4].text,
		guideCount = FirstHelpLogic.GuideCount,
	},
	returnCard = {
		width = ReturnLogic.CardWidth,
		height = ReturnLogic.CardHeight,
		speed = ReturnLogic.build(baseProfile, 90000, 0),
		upgrade = ReturnLogic.build(with({ speed = 1000, rebirths = 1, upgrades = {}, coins = 50 }), 90000, 0),
		firstHatch = ReturnLogic.build(
			with({ units = {}, cards = {}, coins = 0, speed = 0, helpers = { tier = 0 } }),
			90000,
			0
		),
	},
	version = GameConfig.Version,
	screens = screens,
}

print(serde.encode("json", out))
