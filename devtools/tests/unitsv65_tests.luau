--!strict
-- unitsv65_tests.luau: 0.65.0 (Units Grid and Welcome Back Faults).
-- Failing-first tests for the five real HUD layout faults found by the 0.64.0 look proof
-- (promo/look_v64/report.txt):
--   1. UNITS grid sized cells and columns from the design panel while the grid is raw pixels
--   2. UNITS tile HIDE/SELL and detail BACK/HIDE buttons were 33 px at 1080x1920
--   3. SETTINGS MuteToggle was 132x42 at 1080x1920
--   4. UNITS detail page used the design panel height inside the raw-pixel detail card
--   5. the daily WELCOME BACK card line box ran under the CONTINUE button at 640x360 and 844x390
-- Run from devtools/: lune run tests/unitsv65_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local OUT_DIR = "extracted/"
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

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg, 2)
	end
end

local function eq(a, b, msg)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", msg or "equal", tostring(b), tostring(a)), 2)
	end
end

local function contains(text, needle, msg)
	if string.find(text, needle, 1, true) == nil then
		error(string.format("%s: missing '%s'", msg or "contains", needle), 2)
	end
end

local function countOf(text, needle)
	local n = 0
	local pos = 1
	while true do
		local at = string.find(text, needle, pos, true)
		if not at then
			break
		end
		n += 1
		pos = at + #needle
	end
	return n
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local hud = readExtracted("StarterGui.Hud.HudClient.luau")

test("v65 UNITS grid sizes cells and columns from the live raw view width", function()
	contains(hud, "local rawW = unitsView.AbsoluteSize.X", "raw view width")
	contains(hud, "local cols = GuiTheme.unitsColumns(rawW)", "columns from raw width")
	contains(hud, "local cellW = GuiTheme.unitCellWidth(rawW, cols)", "cell width from raw width")
	check(
		string.find(hud, "local cols = GuiTheme.unitsColumns(virtualW)", 1, true) == nil,
		"design virtualW columns must be gone"
	)
	check(string.find(hud, "local contentW = panelW - 28", 1, true) == nil, "design panel width cell math must be gone")
end)

test("v65 UNITS tile and detail buttons use the raw-pixel panelTouch(30) floor", function()
	eq(countOf(hud, "local btnH = panelTouch(30)"), 3, "three UNITS buttons use panelTouch(30)")
	check(string.find(hud, "touchTargetSize(30, hudScale)", 1, true) == nil, "design-scaled 30 px buttons must be gone")
end)

test("v65 SETTINGS mute button uses the raw-pixel panelTouch(42) floor", function()
	contains(hud, "UDim2.fromOffset(132, panelTouch(42)),", "mute button raw px")
	check(
		string.find(hud, "UDim2.fromOffset(132, math.ceil(GuiLayout.touchTargetSize(42, hudScale))),", 1, true) == nil,
		"design-scaled mute button must be gone"
	)
end)

test("v65 UNITS detail page lays out from the live raw card size", function()
	contains(hud, "local detailH = unitsDetailCard.AbsoluteSize.Y", "detail height from raw card")
	contains(hud, "local cardW = unitsDetailCard.AbsoluteSize.X", "detail width from raw card")
	contains(hud, "local compact = detailH < 180", "compact strip layout on very short cards")
	contains(hud, "selectedInfo.Visible = not compact", "info line hidden when it cannot fit")
	contains(hud, "selectedHint.Visible = not compact", "hint line hidden when it cannot fit")
	contains(hud, "local infoBlockH = 88", "right column block height")
	contains(hud, "btnY = topY + infoBlockH + 2", "buttons sit below the info block")
	contains(hud, "local widthCap = math.max(80, cardW - 12 - 14 - 12 - 250)", "info column width kept")
	check(
		string.find(hud, "local detailH = panelH - (D.PanelHeader + 20) - 86", 1, true) == nil,
		"design detail height must be gone"
	)
	check(string.find(hud, "local cardW = panelW - 28", 1, true) == nil, "design detail width must be gone")
end)

test("v65 daily WELCOME BACK card grows so the line box clears the CONTINUE button", function()
	contains(
		hud,
		"local comebackCardH = math.max(178, 74 + 42 + 8 + comebackBtnH + 12)",
		"card height from button height"
	)
	contains(hud, "UDim2.fromOffset(320, comebackCardH)", "card uses the computed height")
	eq(
		countOf(hud, "local comebackBtnH = math.ceil(GuiLayout.touchTargetSize(44, hudScale))"),
		1,
		"one button height local"
	)
	check(
		string.find(
			hud,
			'glassCard(root, "ComebackCard", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(320, 178)',
			1,
			true
		) == nil,
		"fixed 178 card height must be gone"
	)
end)

test("v65 renders are saved under promo/look_v65 and the report shows 0 layout faults", function()
	local report = fs.readFile("../promo/look_v65/report.txt")
	contains(report, "0.65.0 Units Grid and Welcome Back Faults", "report title")
	contains(report, "layout faults: 0", "report is clean")
	local files = {
		{ "units_panel", "_s0" },
		{ "units_detail", "" },
		{ "settings_panel", "_s0" },
		{ "welcome_back_daily", "" },
	}
	for _, f in ipairs(files) do
		for _, size in ipairs({ "640x360", "844x390", "1080x1920" }) do
			local base = string.format("../promo/look_v65/%s_%s", f[1], size)
			check(fs.isFile(base .. f[2] .. ".png") or fs.isFile(base .. ".png"), "missing render " .. base)
		end
	end
end)

test("v65 GameConfig.Version follows the live build (0.120.0)", function()
	local cfg = loadModule(
		OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
		sandbox({
			Color3 = {
				fromRGB = function(r, g, b)
					return { r, g, b }
				end,
			},
		})
	)
	eq(cfg.Version, "0.120.0", "version")
	local staged = fs.readFile("tuning/GameConfig.luau")
	contains(staged, 'GameConfig.Version = "0.120.0"', "staged tuning copy")
end)

print("")
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("FAILED: " .. f)
	end
	process.exit(1)
end
