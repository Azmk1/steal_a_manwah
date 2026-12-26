--!strict
-- afterrebirthv123_tests.luau: 0.123.0 After Rebirth stages 4 and 5.
-- Stage 4: the rebirth panel coin reset line (exact copy, comma grouping, zero, large balance,
-- clamping, live update wiring at most 10 times a second, fits 320 wide at body size).
-- Stage 5: the helper panel flat-income line (exact wording, fits 320 wide, helper income flat
-- across rebirths, prices and income constants unchanged).
-- Run from devtools/:  lune run tests/afterrebirthv123_tests.luau

local fs = require("@lune/fs")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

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

local color3 = {
	fromRGB = function(r, g, b)
		return { r, g, b }
	end,
}

local modules = {}
modules.GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({ Color3 = color3 }))
local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}
local function sharedRequire(name)
	return modules[name]
end

modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.GameLogic =
	loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
modules.FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({ game = serviceStub, require = sharedRequire })
)
local FirstHelpLogic = modules.FirstHelpLogic
local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local GuiTheme = loadModule(OUT_DIR .. "ReplicatedStorage.GuiTheme.luau", sandbox({ Color3 = color3 }))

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

local function test(name, fn)
	local ok, okRes = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(okRes))
		print("FAIL  " .. name .. " -> " .. tostring(okRes))
	end
end

local function contains(haystack, needle, label)
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil,
		(label or "text") .. ": missing " .. tostring(needle)
	)
end

local function absent(haystack, needle, label)
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) == nil,
		(label or "text") .. ": still present " .. tostring(needle)
	)
end

local function countOf(haystack: string, needle: string): number
	local count, start = 0, 1
	while true do
		local at = string.find(haystack, needle, start, true)
		if not at then
			break
		end
		count += 1
		start = at + #needle
	end
	return count
end

-- ===== Stage 4: rebirth panel coin reset line =====
test("v123 version and exact stage 4 and 5 copy strings", function()
	eq(GameConfig.Version, "0.124.0", "version")
	eq(FirstHelpLogic.RebirthPanel.CoinsReset, "Coins reset: $%s", "coin reset template")
	eq(FirstHelpLogic.RebirthPanel.IncomeNow, "INCOME NOW", "existing income now copy unchanged")
	eq(FirstHelpLogic.RebirthPanel.IncomeAfter, "AFTER REBIRTH", "existing after rebirth copy unchanged")
	eq(FirstHelpLogic.RebirthPanel.SpeedCost, "Speed cost: %s Speed", "existing speed cost copy unchanged")
	eq(FirstHelpLogic.Texts.HelperNoRebirth, "Helper coins do not grow with rebirths.", "helper flat line copy")
	eq(FirstHelpLogic.Texts.HelperPayback, "Pays back in %s", "existing payback copy unchanged")
	eq(FirstHelpLogic.Texts.HelperBuyPoint, "Buy at your plot Helper Ring.", "existing buy point copy unchanged")
	eq(FirstHelpLogic.Texts.NoHelper, "Hire an Intern at your plot Helper Ring to earn coins for you.", "existing empty state copy unchanged")
end)

test("v123 coins reset line: commas, 0, large balance, clamping and NaN safety", function()
	eq(FirstHelpLogic.coinsResetText(49940), "Coins reset: $49,940", "49,940 example")
	eq(FirstHelpLogic.coinsResetText(210852), "Coins reset: $210,852", "210,852 example")
	eq(FirstHelpLogic.coinsResetText(0), "Coins reset: $0", "zero balance")
	eq(FirstHelpLogic.coinsResetText(999), "Coins reset: $999", "under one thousand")
	eq(FirstHelpLogic.coinsResetText(1000), "Coins reset: $1,000", "one thousand")
	eq(FirstHelpLogic.coinsResetText(1234.9), "Coins reset: $1,234", "whole coins only")
	eq(FirstHelpLogic.coinsResetText(1234567), "Coins reset: $1,234,567", "one million balance")
	eq(FirstHelpLogic.coinsResetText(1234567890), "Coins reset: $1,234,567,890", "large balance")
	eq(FirstHelpLogic.coinsResetText(999999999999), "Coins reset: $999,999,999,999", "very large balance")
	-- Negative, NaN, infinite, nil and bad values clamp to 0 and never show a negative or NaN.
	eq(FirstHelpLogic.coinsResetText(-1), "Coins reset: $0", "negative clamps to 0")
	eq(FirstHelpLogic.coinsResetText(-49940), "Coins reset: $0", "large negative clamps to 0")
	eq(FirstHelpLogic.coinsResetText(0 / 0), "Coins reset: $0", "NaN clamps to 0")
	eq(FirstHelpLogic.coinsResetText(math.huge), "Coins reset: $0", "infinite clamps to 0")
	eq(FirstHelpLogic.coinsResetText(-math.huge), "Coins reset: $0", "negative infinite clamps to 0")
	eq(FirstHelpLogic.coinsResetText(nil), "Coins reset: $0", "nil balance reads 0")
	eq(FirstHelpLogic.coinsResetText("bad"), "Coins reset: $0", "bad balance reads 0")
	eq(FirstHelpLogic.coinsResetValue(49940.9), 49940, "whole coin value")
	eq(FirstHelpLogic.coinsResetValue(-50), 0, "clamped coin value")
	eq(FirstHelpLogic.coinsResetValue(0 / 0), 0, "NaN coin value")
	-- The comma grouping matches the game's own coin grouping (GuiTheme.commaNumber).
	for _, n in ipairs({ 0, 7, 999, 1000, 49940, 210852, 1234567890 }) do
		eq(
			FirstHelpLogic.coinsResetText(n),
			string.format(FirstHelpLogic.RebirthPanel.CoinsReset, GuiTheme.commaNumber(n)),
			"same grouping as GuiTheme at " .. tostring(n)
		)
	end
	absent(FirstHelpLogic.coinsResetText(49940), "NaN", "never shows NaN")
	absent(FirstHelpLogic.coinsResetText(-5), "-", "never shows a negative sign")
end)

test("v123 rebirth panel wiring: red line shown in all three states, live at most 10 times a second", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	-- One line, built with the panel so it shows when not ready, when ready and after a rebirth.
	contains(hud, 'local coinsReset = makeLabel(', "coin reset label is created in the rebirth panel")
	contains(hud, '"CoinsReset"', "coin reset label name")
	contains(hud, "FirstHelpLogic.coinsResetText(st.coins)", "initial text uses the shared pure format")
	check(countOf(hud, "FirstHelpLogic.coinsResetText(") >= 2, "initial and live text use the same format")
	contains(hud, "MIN_TEXT_SIZE,\n\t\tP.red,", "line uses the red warning colour")
	contains(hud, "fitLabel(coinsReset, 278, 18, 13, 12, 0.52)", "line fits one line at body size 13 at 320 wide")
	-- It lives outside the ready branches: the only if around the income block is the Speed cost.
	local resetAt = string.find(hud, 'local coinsResetRow = addRow(22, nil, true)', 1, true)
	check(resetAt ~= nil, "coin reset row exists")
	local beforeReset = string.sub(hud, 1, resetAt - 1)
	check(
		string.find(beforeReset, "local cards = addRow(106, nil, true)", 1, true) == nil,
		"coin reset row sits under the income block and before the resets/keeps cards"
	)
	local afterReset = string.sub(hud, resetAt, resetAt + 1400)
	absent(afterReset, "if ready then", "coin reset line is not inside a ready-only branch")
	-- Live read: the gated loop updates it while the panel is open, at most 10 times a second.
	contains(hud, 'overlay.Visible and panelKind == "rebirth" and rebirthCoinsResetLabel ~= nil', "loop runs while the rebirth panel is open")
	contains(hud, "rebirthCoinsClock >= 0.1", "coin line refreshed at most 10 times a second")
	contains(hud, "local liveCoins = if state then FirstHelpLogic.coinsResetValue(state.coins) else 0", "reads the live coin balance")
	contains(hud, "label.Text = FirstHelpLogic.coinsResetText(liveCoins)", "live update rewrites the label text")
	contains(hud, "rebirthCoinsResetLabel = nil", "label cleared when the panel content is cleared")
	eq(countOf(hud, "RunService.Heartbeat:Connect"), 3, "no extra Heartbeat loop; the existing gated loop is reused")
	contains(hud, "local rebirthCoinsResetLabel: TextLabel? = nil", "label is stored once for the gated loop")
end)

-- ===== Stage 5: helper panel flat income line =====
test("v123 helper panel wiring: exact wording fits at 320 wide, one extra line, row grows to fit", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "FirstHelpLogic.Texts.HelperNoRebirth", "helper line copy comes from shared logic")
	contains(hud, '"HelperFlat"', "helper flat line label name")
	contains(hud, "fitLabel(flat, 278, 18, 13, 12, 0.52)", "helper line fits one line at body size 13 at 320 wide")
	contains(hud, "local rowH = 132", "helper row height raised for the extra 18 px line")
	contains(hud, "UDim2.fromOffset(12, 104)", "helper flat line sits under the payback line")
	-- The payback line and the other helper panel copy are unchanged.
	contains(hud, "string.format(FirstHelpLogic.Texts.HelperPayback, formatPayback(paybackSeconds))", "payback line untouched")
	contains(hud, "FirstHelpLogic.Texts.HelperBuyPoint", "buy point copy untouched")
	contains(hud, "GameLogic.helperPaybackSeconds(st, i)", "payback numbers untouched")
	contains(hud, 'label = (curTier == 0) and ("BUY $" .. commaNumber(cost))', "price button copy untouched")
	-- The line fits one line at 320 wide at 13 design px in the helper row box.
	local text = FirstHelpLogic.Texts.HelperNoRebirth
	check(GuiTheme.textFits(text, 278, 18, 13, 0.52), "helper line fits one line at 13 px")
	check(GuiTheme.fitTextSize(text, 278, 18, 13, 12, 0.52) >= 13, "helper line keeps 13 px")
	check(GuiTheme.textFits(text, 278, 18, 13, 0.5), "helper line fits at the payback char width too")
end)

test("v123 helper income really is flat across rebirths and the coin line fits at 320 wide", function()
	-- Truth check for the new copy: helper coins are added after the rebirth multiplier.
	local zeroRebirth = { helpers = { tier = 2 }, rebirths = 0, cards = {}, units = {}, upgrades = {} }
	local manyRebirths = { helpers = { tier = 2 }, rebirths = 7, cards = {}, units = {}, upgrades = {} }
	eq(GameLogic.helperIncome(zeroRebirth), 10, "Editor helper income")
	eq(GameLogic.helperIncome(manyRebirths), 10, "helper income after 7 rebirths")
	eq(GameLogic.incomePerSecond(zeroRebirth), 10, "helper only income at 0 rebirths")
	eq(GameLogic.incomePerSecond(manyRebirths), 10, "helper only income at 7 rebirths")
	local src = readExtracted("ReplicatedStorage.GameLogic.luau")
	contains(src, "return total + GameLogic.helperIncome(data)", "helper income is added after the rebirth multiplier")
	-- The chosen full wording fits one line at 320 wide at the panel body size 13.
	eq(FirstHelpLogic.RebirthPanel.CoinsReset, "Coins reset: $%s", "full wording is used, not the short fallback")
	for _, balance in ipairs({ 0, 49940, 210852, 999999999, 1234567890, 999999999999 }) do
		local text = FirstHelpLogic.coinsResetText(balance)
		check(GuiTheme.textFits(text, 278, 18, 13, 0.52), "coin reset line fits one line at 13 px: " .. text)
		check(GuiTheme.fitTextSize(text, 278, 18, 13, 12, 0.52) >= 13, "coin reset line keeps 13 px: " .. text)
		check(GuiTheme.textFits(text, 278, 18, 13, 0.54), "coin reset line fits at the cost line char width: " .. text)
	end
end)

-- ===== No balance, price or save change =====
test("v123 no price, income, save or gameplay constant changed", function()
	-- Helpers: same names, prices and incomes as 0.120.0 to 0.122.0.
	eq(#GameConfig.Helpers, 3, "three helpers")
	eq(GameConfig.Helpers[1].Name, "Intern", "Intern name")
	eq(GameConfig.Helpers[1].Price, 1000, "Intern price")
	eq(GameConfig.Helpers[1].Income, 1, "Intern income")
	eq(GameConfig.Helpers[2].Name, "Editor", "Editor name")
	eq(GameConfig.Helpers[2].Price, 15000, "Editor price")
	eq(GameConfig.Helpers[2].Income, 10, "Editor income")
	eq(GameConfig.Helpers[3].Name, "Producer", "Producer name")
	eq(GameConfig.Helpers[3].Price, 280000, "Producer price")
	eq(GameConfig.Helpers[3].Income, 30, "Producer income")
	-- Rebirth, upgrades, treadmill, pack and steal numbers.
	eq(GameConfig.RebirthSpeedRequired, 1000, "rebirth Speed requirement")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "rebirth income bonus")
	eq(GameConfig.FirstPackHatch.Income, 3, "first pack hatch income")
	eq(GameConfig.StolenHatchCoinMultiplier, 2.5, "stolen hatch coin multiplier")
	eq(GameConfig.Upgrades.Treadmill.BaseCost, 100, "Treadmill base cost")
	eq(GameConfig.Upgrades.Treadmill.CostGrowth, 2, "Treadmill cost growth")
	eq(GameConfig.Upgrades.Treadmill.MaxLevel, 25, "Treadmill upgrade max level")
	eq(GameConfig.Upgrades.Grip.BaseCost, 150, "Grip base cost")
	eq(GameConfig.Upgrades.Luck.BaseCost, 200, "Luck base cost")
	eq(GameConfig.Upgrades.Shelf.BaseCost, 400, "Shelf base cost")
	eq(GameConfig.Upgrades.Shelf.IncomeBonusPerLevel, 0.12, "Shelf bonus per level")
	eq(GameConfig.Upgrades.Grip.SlowReductionPerLevel, 5, "Grip slow reduction")
	eq(GameConfig.UnitHatchValuePerIncome, 40, "unit hatch value per income")
	eq(GameConfig.UnitSellPercent, 0.25, "unit sell percent")
	eq(GameConfig.Treadmill.CostBase, 120, "treadmill cost base")
	eq(GameConfig.Treadmill.CostQuad, 50, "treadmill cost quad")
	eq(GameConfig.Treadmill.MaxLevel, 35, "treadmill max level")
	eq(GameConfig.Treadmill.TrainRateBase, 0.8, "train rate base")
	eq(GameConfig.Treadmill.TrainRatePerUpgrade, 0.10, "train rate per upgrade")
	eq(GameConfig.Treadmill.TrainRatePerLevel, 0.06, "train rate per level")
	local early = GameConfig.Treadmill.EarlyCosts
	eq(#early, 10, "ten early treadmill costs")
	for i, want in ipairs({ 70, 100, 140, 190, 270, 400, 620, 880, 1220, 1620 }) do
		eq(early[i], want, "early treadmill cost " .. tostring(i))
	end
	for i, want in ipairs({ 100, 200, 300, 400, 500 }) do
		eq(GameConfig.ZoneSpeedRequirements[i + 1], want, "zone gate Speed " .. tostring(i + 1))
	end
	-- The apply script only touches the 3 UI/copy scripts, never GameLogic, Save or GameServer.
	local apply = fs.readFile("afterrebirthv123/apply_afterrebirth_v123.luau")
	contains(apply, '{ path = { "ReplicatedStorage", "GameConfig" }', "apply script writes GameConfig")
	contains(apply, '{ path = { "ReplicatedStorage", "FirstHelpLogic" }', "apply script writes FirstHelpLogic")
	contains(apply, '{ path = { "StarterGui", "Hud", "HudClient" }', "apply script writes HudClient")
	absent(apply, '{ path = { "ReplicatedStorage", "GameLogic" }', "apply script never writes GameLogic")
	absent(apply, '{ path = { "ReplicatedStorage", "SaveLogic" }', "apply script never writes SaveLogic")
	absent(apply, '{ path = { "ServerScriptService", "GameServer" }', "apply script never writes GameServer")
	-- No save field added: Stage 4 and 5 are UI and copy only.
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	eq(countOf(save, "SaveLogic.SaveVersion = 3"), 1, "save schema stays v3")
	absent(save, "coinsReset", "no coin reset save field")
	absent(save, "helperFlat", "no helper flat save field")
	-- GameConfig differs from the 0.122.0 copy only by the version line.
	local oldConfig = fs.readFile("afterrebirthv122/ReplicatedStorage.GameConfig.luau")
	local newConfig = fs.readFile("afterrebirthv123/ReplicatedStorage.GameConfig.luau")
	eq(
		string.gsub(oldConfig, 'GameConfig%.Version = "0%.122%.0"', 'GameConfig.Version = "0.123.0"'),
		newConfig,
		"GameConfig changes only the version line"
	)
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	local process = require("@lune/process")
	process.exit(1)
end
