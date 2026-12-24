--!strict
-- dump_look.luau: reads GuiTheme.Look / Type / Design and GuiLayout for the HUD look renderer.
-- Run from devtools/:  lune run layout/dump_look.luau
-- Prints one JSON object (no file writes). Used by layout/render_hud.py (docs/HUD_LOOK.md).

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
local GuiLayout = loadModule("layout/ReplicatedStorage.GuiLayout.luau", sandbox({}))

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
	local buttonNames = { "PACK", "UNITS", "INV", "SHOP", "INDEX", "REBIRTH" }
	table.insert(screens, {
		w = vw,
		h = vh,
		scale = s,
		virtualW = virtualW,
		virtualH = virtualH,
		panelW = panelW,
		panelH = panelH,
		panel = panel,
		safe = safe,
		layout = GuiLayout.hudLayout(vw, vh),
		raw = GuiLayout.rawControlRects(vw, vh),
		jump = GuiLayout.jumpZone(vw, vh),
		prompts = GuiLayout.promptRects(vw, vh),
		toast = GuiLayout.toastAbovePull(vw, vh, toastW, toastH, s),
		resultCols = GuiTheme.resultColumns(panelW),
		resultCellW = GuiTheme.resultCellWidth(panelW, GuiTheme.resultColumns(panelW)),
		unitCols = GuiTheme.unitsColumns(virtualW),
		unitCellW = GuiTheme.unitCellWidth(panelW - 28, GuiTheme.unitsColumns(virtualW)),
		actionNames = buttonNames,
		versionLayout = GuiLayout.settingsVersionRects(290),
	})
end

local out = {
	look = convertColors(GuiTheme.Look),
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
	units = GuiTheme.Units,
	firstHelp = {
		goalHeight = GuiTheme.FirstHelp.GoalHeight,
		goalBarY = GuiTheme.FirstHelp.GoalBarY,
		goalBarHeight = GuiTheme.FirstHelp.GoalBarHeight,
	},
	rarity = convertColors(GuiTheme.Rarity),
	screens = screens,
}

print(serde.encode("json", out))
