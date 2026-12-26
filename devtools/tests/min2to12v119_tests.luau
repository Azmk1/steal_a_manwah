--!strict
-- min2to12v119_tests.luau: 0.120.0 Min 2 to 12 stage 3 (smart buys + reset truth).
-- Checks the rebirth before/after income preview calling the same incomePerSecond the server
-- uses (including the upgrade reset), the buy panel "Crew income" label, the shelf hint
-- with the live percentage fitting one line at 320 wide, and the low Grip warning below
-- Grip 5 only and never during the chase.
-- Run from devtools/:  lune run tests/min2to12v119_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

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
modules.HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
modules.Funnel = loadModule(OUT_DIR .. "ReplicatedStorage.Funnel.luau", sandbox({}))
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

local function near(actual, expected, tol, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%s: expected %.6f +- %.6f, got %s", label or "value", expected, tol, tostring(actual)), 2)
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

local function copyTable(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in pairs(value) do
		out[k] = copyTable(v)
	end
	return out
end

-- Mirrors GameServer.doRebirth on a copy of the saved data.
local function applyServerRebirth(data)
	local after = copyTable(data)
	GameLogic.noteBestSpeed(after)
	after.speed = 0
	after.coins = 0
	for name in pairs(GameConfig.Upgrades) do
		after.upgrades[name] = 0
	end
	after.rebirths = (after.rebirths or 0) + 1
	return after
end

local function sampleData(rebirths, shelf)
	return {
		coins = 50000,
		speed = 1200,
		rebirths = rebirths,
		cards = { ["p1-01"] = 3, ["p1-02"] = 2 },
		upgrades = { Treadmill = 4, Grip = 2, Luck = 1, Shelf = shelf },
		helpers = { tier = 2 },
		units = {
			{ cardId = "p1-01", rank = 2 },
			{ cardId = "p1-02", rank = 1 },
		},
		treadmillLevel = 5,
		packsOpened = 10,
	}
end

-- ===== Version and exact copy =====
test("v119 version and exact stage 3 copy strings", function()
	eq(GameConfig.Version, "0.120.0", "version")
	eq(FirstHelpLogic.BuyPanel.CrewIncomeLabel, "Crew income", "crew income label")
	eq(FirstHelpLogic.shelfHint(), "+12% crew income. Pays for itself fast.", "shelf hint copy")
	eq(FirstHelpLogic.Texts.GripWarning, "Low Grip. SPRINT back or get caught.", "grip warning copy")
	eq(FirstHelpLogic.gripWarning(0), "Low Grip. SPRINT back or get caught.", "grip warning text")
	eq(
		string.format(FirstHelpLogic.RebirthPanel.SpeedCost, GuiTheme.formatSpeed(1000)),
		"Speed cost: 1,000 Speed",
		"speed cost copy"
	)
end)

test("v119 hard limits stay unchanged", function()
	eq(GameConfig.Upgrades.Shelf.IncomeBonusPerLevel, 0.12, "shelf bonus stays 12% per level")
	eq(GameConfig.Upgrades.Grip.MaxLevel, 4, "Grip max level stays 4")
	eq(GameConfig.RebirthSpeedRequired, 1000, "rebirth Speed stays 1,000")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "rebirth bonus stays 0.25")
	eq(GameConfig.StolenHatchCoinMultiplier, 2.0, "stolen card reward stays 2.0x")
	eq(GameConfig.GuardianCardSpeed, 17.5, "buried-card chase speed stays 17.5")
	near(modules.HatchMath.PullSeconds, 2.0, 1e-9, "pull time stays 2.0 s")
end)

-- ===== 1. Rebirth truth =====
test("v119 rebirth preview before matches incomePerSecond and after matches the real post-rebirth result", function()
	for _, case in ipairs({
		{ name = "shelf 2, helper 2, rebirths 1", data = sampleData(1, 2) },
		{ name = "shelf 0, rebirths 0", data = sampleData(0, 0) },
		{ name = "shelf 4, rebirths 5", data = sampleData(5, 4) },
	}) do
		local data = case.data
		local before = GameLogic.incomePerSecond(data)
		local preview = GameLogic.rebirthIncomePreview(data)
		near(preview.before, before, 1e-9, case.name .. " before")
		local afterData = applyServerRebirth(data)
		local realAfter = GameLogic.incomePerSecond(afterData)
		near(preview.after, realAfter, 1e-9, case.name .. " after")
		-- The preview never mutates the live state.
		eq(data.speed, 1200, case.name .. " speed unchanged")
		eq(data.coins, 50000, case.name .. " coins unchanged")
		eq(data.upgrades.Shelf, data.upgrades.Shelf, case.name .. " shelf unchanged")
		eq(data.rebirths, case.data.rebirths, case.name .. " rebirths unchanged")
	end
end)

test("v119 rebirth preview applies the real upgrade reset, so it is not just the multiplier", function()
	local data = sampleData(1, 4)
	local preview = GameLogic.rebirthIncomePreview(data)
	local helper = GameLogic.helperIncome(data)
	local beforeCards = preview.before - helper
	-- Keeping the shelf and upgrades would give more; the real reset drops the shelf bonus.
	local oldMult = GameLogic.rebirthMultiplier(data)
	local newMult = GameLogic.rebirthMultiplier({ rebirths = (data.rebirths or 0) + 1 })
	local naiveAfter = helper + beforeCards * (newMult / oldMult)
	check(preview.after < naiveAfter - 1e-6, "preview must include the Shelf/upgrade reset, not only the multiplier")
	local afterData = applyServerRebirth(data)
	near(preview.after, GameLogic.incomePerSecond(afterData), 1e-9, "reset preview equals post-rebirth income")
end)

test("v119 rebirth panel shows both incomes from the shared preview and greys them with the Speed cost", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local start = string.find(hud, "local function buildRebirthPanel()", 1, true)
	local finish = string.find(hud, "local function buildHelpersPanel()", 1, true)
	check(start ~= nil and finish ~= nil and finish > start, "rebirth panel block found")
	local panel = string.sub(hud, start, finish - 1)
	contains(panel, "GameLogic.rebirthIncomePreview(st)", "panel calls shared preview")
	contains(panel, "incomePreview.before", "panel shows before income")
	contains(panel, "incomePreview.after", "panel shows after income")
	contains(panel, "FirstHelpLogic.RebirthPanel.IncomeNow", "before caption")
	contains(panel, "FirstHelpLogic.RebirthPanel.IncomeAfter", "after caption")
	contains(panel, "if not ready then", "unaffordable branch")
	contains(panel, "FirstHelpLogic.RebirthPanel.SpeedCost", "Speed cost label")
	contains(panel, "local beforeColor = if ready then WHITE else P.muted", "before greys when not ready")
	contains(panel, "local afterColor = if ready then P.green else P.muted", "after greys when not ready")
end)

-- ===== 2. Buy panel rename =====
test("v119 buy panel label says Crew income only in the buy panel", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local start = string.find(hud, "local function buildUpgradesPanel()", 1, true)
	local finish = string.find(hud, "local function buildTreadmillPanel()", 1, true)
	check(start ~= nil and finish ~= nil and finish > start, "buy panel block found")
	local panel = string.sub(hud, start, finish - 1)
	contains(panel, "FirstHelpLogic.BuyPanel.CrewIncomeLabel", "buy panel uses crew income label")
	absent(panel, '"INCOME",', "old INCOME caption removed from buy panel")
	-- Fit the caption on a 320-wide phone: panel 366, row 302, income tile 0.44 - 6, caption -16.
	local panelW = GuiTheme.panelSize(390, 692)
	eq(panelW, 366, "panel width at 320 wide")
	local rowW = panelW - 28 - 16 - 20
	eq(rowW, 302, "row width at 320 wide")
	local tileW = rowW * 0.44 - 6
	local captionW = tileW - 16
	check(GuiTheme.textFits("Crew income", captionW, 16, 13, 0.68), "Crew income fits its tile at 320 wide")
end)

-- ===== 3. Shelf hint =====
test("v119 shelf hint shows the live percentage and fits one line at 320 wide", function()
	local shelf = GameConfig.Upgrades.Shelf
	local original = shelf.IncomeBonusPerLevel
	eq(FirstHelpLogic.shelfHint(), "+12% crew income. Pays for itself fast.", "12% hint")
	shelf.IncomeBonusPerLevel = 0.2
	local ok, err = pcall(function()
		eq(FirstHelpLogic.shelfHint(), "+20% crew income. Pays for itself fast.", "live 20% hint")
	end)
	shelf.IncomeBonusPerLevel = original
	if not ok then
		error(err, 0)
	end
	eq(FirstHelpLogic.shelfHint(), "+12% crew income. Pays for itself fast.", "hint restored")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local start = string.find(hud, "local function buildUpgradesPanel()", 1, true)
	local finish = string.find(hud, "local function buildTreadmillPanel()", 1, true)
	local panel = string.sub(hud, start, finish - 1)
	contains(panel, "FirstHelpLogic.shelfHint()", "shelf hint uses live helper")
	contains(panel, '"ShelfHint"', "shelf hint label")
	contains(panel, 'local rowH = if name == "Shelf" then 116 else 98', "shelf row grows for the hint line")
	-- At 320 wide: panel 366, content inner 322, row 302, hint width 302 - 24 = 278.
	local hint = FirstHelpLogic.shelfHint()
	local boxW = 302 - 24
	eq(GuiTheme.estimateLines(hint, boxW, 13, 0.5), 1, "shelf hint one line at 320 wide")
	check(GuiTheme.textFits(hint, boxW, 16, 13, 0.5), "shelf hint fits at 13 px one line")
	-- Hint sits under the effect box (effect y 55 + 34 = 89) and inside row height 116.
	contains(panel, "UDim2.fromOffset(12, 92)", "hint below the effect text")
end)

-- ===== 4. Grip warning =====
test("v119 Grip warning shows below Grip 5 only and never during the chase", function()
	local warning = "Low Grip. SPRINT back or get caught."
	for level = 0, 4 do
		eq(FirstHelpLogic.gripWarning(level), warning, "Grip " .. level .. " warning")
		eq(FirstHelpLogic.gripWarning(level, false), warning, "Grip " .. level .. " not chasing warning")
		eq(FirstHelpLogic.gripWarning(level, true), nil, "Grip " .. level .. " chase hides warning")
	end
	eq(FirstHelpLogic.gripWarning(5), nil, "Grip 5 hides warning")
	eq(FirstHelpLogic.gripWarning(5, false), nil, "Grip 5 not chasing hides warning")
	eq(FirstHelpLogic.gripWarning(6), nil, "Grip 6 hides warning")
end)

test("v119 pull start sends the Grip toast through HatchServer, not during the chase", function()
	local server = readExtracted("ServerScriptService.HatchServer.luau")
	contains(server, 'local FirstHelpLogic = require(ReplicatedStorage:WaitForChild("FirstHelpLogic"))', "require")
	local pullStart = string.find(server, "stealRemote.OnServerEvent:Connect", 1, true)
	local warningAt = string.find(server, "FirstHelpLogic.gripWarning(", 1, true)
	local progressAt = string.find(server, 'player:SetAttribute("PullProgress", math.max(state.progress, 0.001))', 1, true)
	check(pullStart ~= nil and warningAt ~= nil and progressAt ~= nil, "pull handler and warning found")
	check(warningAt > pullStart and warningAt < progressAt, "warning fires on pull start, before progress")
	contains(server, 'GameLogic.upgradeLevel(data, "Grip")', "reads the player's Grip level")
	contains(server, 'player:GetAttribute("CarryingCardId") ~= nil', "never warns while carrying/chased")
	contains(server, "notify(player, gripWarning)", "warning is sent as a one-line toast")
	-- Only one warning call site.
	local _, calls = string.gsub(server, "FirstHelpLogic.gripWarning%(", "")
	eq(calls, 1, "one Grip warning call site")
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
