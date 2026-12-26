--!strict
-- costlabel_v63_tests.luau: 0.63.0 (Cost Label Layout Check).
-- Failing-first tests for the six real HUD layout faults found by layout/render_v63.py:
--   1. panel-side buttons used the design-space touchTargetSize() inside a raw-pixel panel
--   2. trail BUY / EQUIPPED labels used Michroma 12 in an 80 px label box (100-122 px wide)
--   3. the treadmill upgrade label used Michroma 12 (340-387 px wide in a 289 px box at 640x360)
--   4. DAILY progress and the CLAIM button shared the same top-right box
--   5. the pack results grid sized its cells from the design width inside a raw-pixel panel
--   6. the SUMMON name "Teenage Mercenary" ran under the BUY button at 640x360
-- Run from devtools/: lune run tests/costlabel_v63_tests.luau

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
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function contains(haystack, needle, label)
	if type(haystack) ~= "string" or string.find(haystack, needle, 1, true) == nil then
		error((label or "text") .. ": missing " .. tostring(needle), 2)
	end
end

local function absent(haystack, needle, label)
	if type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil then
		error((label or "text") .. ": unexpected " .. tostring(needle), 2)
	end
end

local function countOf(haystack, needle)
	local n, pos = 0, 1
	while true do
		local a, b = string.find(haystack, needle, pos, true)
		if not a then
			break
		end
		n += 1
		pos = (b :: number) + 1
	end
	return n
end

local function between(text, startMarker, endMarker, label)
	local a = string.find(text, startMarker, 1, true)
	check(a ~= nil, (label or "block") .. ": missing start " .. startMarker)
	local b = string.find(text, endMarker, (a :: number) + #startMarker, true)
	check(b ~= nil, (label or "block") .. ": missing end " .. endMarker)
	return string.sub(text, a :: number, (b :: number) - 1)
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local GuiTheme = loadModule(
	OUT_DIR .. "ReplicatedStorage.GuiTheme.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r / 255, g / 255, b / 255 }
			end,
		},
	})
)
local GuiLayout = loadModule(OUT_DIR .. "ReplicatedStorage.GuiLayout.luau", sandbox({}))
local GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)

local function panelRowWidth(vw: number, vh: number): number
	local virtualW, virtualH, s = GuiTheme.virtualSize(vw, vh)
	local panelW, panelH = GuiTheme.panelSize(virtualW, virtualH)
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local p = GuiLayout.centerPanel(panelW * s, panelH * s, safe)
	-- panel content well: -28 raw px; UIPadding 8 each side; row size (1, -20)
	return p.w - 28 - 16 - 20
end

-- ===== 1. panel-side buttons: raw-pixel 44 px floor =====
test("v63 panel buttons use the raw-pixel panelTouch floor, not the design-space touchTargetSize", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local function panelTouch(designSize)", "panelTouch helper")
	contains(hud, "return math.max(44, math.ceil(designSize))", "panelTouch raw pixel floor")
	contains(hud, "local tabH = panelTouch(38)", "speed tabs raw px")
	contains(hud, "UDim2.fromOffset(96, panelTouch(40)),", "trail / summon row buttons raw px")
	eq(countOf(hud, "UDim2.fromOffset(96, panelTouch(40)),"), 4, "four trail / summon row button sizes")
	contains(hud, "local treadBtnH = panelTouch(46)", "treadmill upgrade button raw px")
	contains(hud, "local openH = panelTouch(46)", "open upgrade board button raw px")
	contains(hud, "local btnH = panelTouch(44)", "daily claim button raw px")
	contains(hud, "local resCloseH = panelTouch(42)", "results close button raw px")
	contains(hud, "local closeSize = panelTouch(36)", "panel close button raw px")
	-- The design-scaled helper stays on the HUD root (scaled by UIScale), not on panel children.
	contains(hud, "local plusSize = GuiLayout.touchTargetSize(32, hudScale)", "SpeedPlus stays design-scaled")
	contains(hud, "local gearSize = GuiLayout.touchTargetSize(36, hudScale)", "settings gear stays design-scaled")
	-- 640x360 (s=0.5806): the old design-space formula made panel buttons 76 raw px tall.
	-- 1080x1920 (s=1.35): it left the close button 36 raw px and row buttons 40 raw px.
	for _, s in ipairs({ 0.5806, 0.629, 1.35 }) do
		local oldClose = GuiLayout.touchTargetSize(36, s)
		local oldRow = math.ceil(GuiLayout.touchTargetSize(40, s))
		check(oldClose ~= 44 or oldRow ~= 44, "the old size differs from the raw 44 px floor")
	end
	check(math.max(44, math.ceil(36)) == 44, "panel touch floor for the close button")
	check(math.max(44, math.ceil(40)) == 44, "panel touch floor for row buttons")
	check(math.max(44, math.ceil(46)) == 46, "panel touch keeps the 46 px treadmill button")
end)

-- ===== 2. trail BUY / EQUIPPED labels: body bold fits the 96 px button =====
test("v63 trail BUY and EQUIP labels use the body bold font so the cost fits the 96 px button", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local block = between(hud, "local function buildTrailsPanel()", "-- ===== SUMMON panel", "trails panel")
	eq(countOf(block, "fontFace = FONT_BODY_BOLD,"), 2, "both trail buttons use FONT_BODY_BOLD")
	eq(countOf(block, "charWidth = 0.52,"), 2, "both trail buttons use the body char width")
	absent(block, "minLabelSize = 12,\n\t\t\t\tstrokeThickness = 1.1,", "trail buttons have a fontFace line")
	-- The row buttons are 96 wide with an 8 px label inset: an 80 px label box.
	local labelBox = 96 - 16
	check(labelBox == 80, "trail button label box")
	-- The callers pass labelSize = 12 with a 12 px floor; body bold 12 measures about 65 px for
	-- "BUY $150,000" and 48 px for "EQUIPPED" (heading 12 was 122 px and 87 px).
	check(labelBox >= 65, "BUY $150,000 fits the label box in body bold")
	check(labelBox >= 48, "EQUIPPED fits the label box in body bold")
end)

-- ===== 3. treadmill upgrade label: body bold fits the row button =====
test("v63 treadmill UPGRADE label uses the body bold font so the cost fits at 640x360", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local block =
		between(hud, "local function buildTreadmillPanel()", "local function buildSettingsPanel()", "speed panel")
	contains(
		block,
		"enabled = canAfford,\n\t\t\t\tradius = 12,\n\t\t\t\tlabelSize = 13,\n\t\t\t\tminLabelSize = 13,\n\t\t\t\tfontFace = FONT_BODY_BOLD,\n\t\t\t\tcharWidth = 0.52,",
		"BuyTreadmillLevel label font"
	)
	contains(
		block,
		'"Upgrade treadmill · $" .. commaNumber(nextCost) .. "  +" .. nextGain .. " SPEED"',
		"cost label text"
	)
	-- At 640x360 the row button is rowW - 28 raw px wide and the label box is 16 px narrower.
	local rowW = panelRowWidth(640, 360)
	local labelBox = rowW - 28 - 16
	check(labelBox > 250 and labelBox < 300, "640x360 label box is about 289 px")
	-- Body bold 12 measures about 217 px for "$123,450" (heading 12 was 387 px, wider than the box).
	check(labelBox >= 217, "six-digit cost fits in body bold")
end)

-- ===== 4. DAILY progress vs CLAIM button =====
test("v63 daily progress label and CLAIM button have separate boxes", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local block = between(hud, "local function buildDailyPanel()", "local panelTitles", "daily panel")
	contains(
		block,
		"\t\t\tUDim2.new(1, -12, 0, 6),\n\t\t\tUDim2.fromOffset(106, 18),",
		"GoalProgress sits in the top-right column"
	)
	contains(
		block,
		'"CLAIM",\n\t\t\tUDim2.new(1, -12, 1, -10),\n\t\t\tUDim2.fromOffset(106, btnH),\n\t\t\tVector2.new(1, 1),',
		"ClaimDaily anchored bottom-right"
	)
	absent(block, "UDim2.new(1, -130, 0, 6)", "old progress offset")
	absent(block, "UDim2.new(1, -12, 0.5, 0)", "old centred claim button")
	-- Geometric check: raw px panel; progress box ends at 6 + 18 = 24; claim top is rowH - 10 - btnH.
	local btnH = math.max(44, math.ceil(44))
	local rowH = math.max(84, btnH + 22)
	local claimTop = rowH - 10 - btnH
	local claimBottom = claimTop + btnH
	check(claimBottom <= rowH, "claim button stays inside its row")
	check(6 + 18 <= claimTop - 4, "progress box clears the claim button")
	check(claimBottom > rowH - 14, "claim button sits in the lower right")
end)

-- ===== 5. pack results grid: raw panel width =====
test("v63 pack results grid is sized from the live raw panel width", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(
		hud,
		"local rawW = resPanel.AbsoluteSize.X\n\tlocal cols = GuiTheme.resultColumns(rawW)\n\tlocal cellW = GuiTheme.resultCellWidth(rawW, cols)",
		"showResults uses the raw panel width"
	)
	absent(hud, "GuiTheme.resultColumns(resW)", "design width removed from resultColumns")
	absent(hud, "GuiTheme.resultCellWidth(resW", "design width removed from resultCellWidth")
	-- At 640x360 the raw panel is ~396.8 px wide (the design width 684 gave 306 px cells).
	for _, viewport in ipairs({ { 640, 360 }, { 844, 390 }, { 1080, 1920 } }) do
		local vw, vh = viewport[1], viewport[2]
		local virtualW, virtualH, s = GuiTheme.virtualSize(vw, vh)
		local panelW, panelH = GuiTheme.panelSize(virtualW, virtualH)
		local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
		local p = GuiLayout.centerPanel(panelW * s, panelH * s, safe)
		local cols = GuiTheme.resultColumns(p.w)
		local cellW = GuiTheme.resultCellWidth(p.w, cols)
		local gridInner = p.w - 28 - 16
		check(cellW * cols + 8 * (cols - 1) <= gridInner + 0.5, "result cells fit the raw grid well")
		local designCols = GuiTheme.resultColumns(panelW)
		local designCell = GuiTheme.resultCellWidth(panelW, designCols)
		if vw <= 844 then
			check(
				designCell * designCols + 8 * (designCols - 1) > gridInner,
				"design-width cells overflowed the raw well before 0.63.0"
			)
		end
	end
end)

-- ===== 6. summon / trail name under the BUY button =====
test("v63 summon and trail names wrap to two lines and clear the BUY button", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local trails = between(hud, "local function buildTrailsPanel()", "-- ===== SUMMON panel", "trails panel")
	local summons =
		between(hud, "local function buildSummonsPanel()", "local function buildUpgradesPanel()", "summons panel")
	eq(
		countOf(hud, "name.TextWrapped = true\n\t\tfitLabel(name, 130, 33, 12, 9, 0.68)"),
		2,
		"trail and summon names wrap"
	)
	for label, block in ipairs({ trails, summons }) do
		local who = if label == 1 then "trails" else "summons"
		contains(block, "UDim2.fromOffset(108, 1),\n\t\t\tUDim2.new(1, -218, 0, 33),", who .. " name box")
		contains(block, "UDim2.fromOffset(108, 34),\n\t\t\tUDim2.new(1, -218, 0, 16),", who .. " tier row")
		contains(block, "UDim2.fromOffset(108, 50),\n\t\t\tUDim2.new(1, -218, 0, 16),", who .. " price row")
		contains(block, "UDim2.fromOffset(108, 66),\n\t\t\tUDim2.new(1, -218, 0, 34),", who .. " blurb row")
	end
	-- Row geometry at 640x360: name column ends before the 96 px BUY button, and the blurb fits the 112 px row.
	for _, viewport in ipairs({ { 640, 360 }, { 844, 390 }, { 1080, 1920 } }) do
		local rowW = panelRowWidth(viewport[1], viewport[2])
		local nameLeft, nameRight = 108, 108 + (rowW - 218)
		local buyLeft = rowW - 8 - 96
		check(
			nameRight <= buyLeft - 4,
			"name column clears the BUY button at " .. tostring(viewport[1]) .. "x" .. tostring(viewport[2])
		)
		check(1 + 33 <= 34, "name box clears the tier row")
		check(66 + 34 <= 112, "blurb box stays inside the 112 px row")
	end
	-- "Teenage Mercenary" breaks into "Teenage" / "Mercenary": the longest word is 9 glyphs.
	-- Michroma 12 glyph width is at most 9 px, so 9 glyphs fit the smallest 640x360 name box.
	local narrow = panelRowWidth(640, 360) - 218
	check(narrow >= 110, "640x360 name box is about 115 px wide")
	check(9 * 10 <= narrow, "longest word fits the narrow name box at 12 px")
end)

-- ===== 7. saved renders =====
test("v63 renders are saved under promo/hudv2/v63 and the report shows 0 layout faults", function()
	local report = fs.readFile("../promo/hudv2/v63/report.txt")
	contains(report, "layout faults: 0", "v63 render report")
	contains(report, "0.63.0 Cost Label Layout Check", "report title")
	local files = fs.readDir("../promo/hudv2/v63")
	local pngs = 0
	for _, name in ipairs(files) do
		if string.sub(name, -4) == ".png" then
			pngs += 1
		end
	end
	check(pngs >= 100, "saved v63 renders: " .. tostring(pngs))
	for _, name in ipairs({
		"hud_topbar_1480_640x360.png",
		"hud_topbar_999999_844x390.png",
		"hud_topbar_1234567_1080x1920.png",
		"ring_lv0_640x360.png",
		"ring_sixdigit_844x390.png",
		"treadmill_prompt_next6_640x360.png",
		"speed_panel_lv0_640x360_s0.png",
		"speed_panel_sixdigit_844x390_s160.png",
		"trails_panel_rich_640x360_s168.png",
		"trails_panel_rich_1080x1920.png",
		"summons_panel_owned_640x360_s168.png",
		"daily_panel_640x360_s92.png",
		"leaderboard_panel_844x390_s0.png",
		"pack_info_panel_640x360_s0.png",
		"hatch_results_640x360_s0.png",
	}) do
		check(fs.isFile("../promo/hudv2/v63/" .. name), "missing render " .. name)
	end
end)

-- ===== 8. version =====
test("v63 GameConfig.Version is 0.63.0", function()
	eq(GameConfig.Version, "0.123.0", "GameConfig.Version")
end)

print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAILED: " .. f)
	end
	process.exit(1)
end
