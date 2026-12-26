--!strict
-- min2to12v120_tests.luau: 0.121.0 Helper Stand truth + Grip warning once-per-session fix.
-- Checks: the low Grip warning shows at most once per session and never while carrying;
-- helper UI text never says to buy at the stand or that the stand is a shop; each helper
-- payback line uses the live GameConfig price and added income and fits at 320 wide;
-- helper prices and income are unchanged in GameConfig; the placed HelperStand board,
-- prompt and plot labels match. Run from devtools/:  lune run tests/min2to12v120_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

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
local PropCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.PropCatalog.luau", sandbox({}))

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(
			string.format("%s: expected %s, got %s", tostring(label or "value"), tostring(expected), tostring(actual)),
			2
		)
	end
end

local function contains(haystack, needle, label)
	if string.find(haystack, needle, 1, true) == nil then
		error(string.format("%s: missing %q", tostring(label or "source"), needle), 2)
	end
end

local function absent(haystack, needle, label)
	if string.find(haystack, needle, 1, true) ~= nil then
		error(string.format("%s: must not contain %q", tostring(label or "source"), needle), 2)
	end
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

-- ===== 1. Grip warning once per session =====
test("grip: warning shows at most once per session and keeps its copy", function()
	local texts = FirstHelpLogic.Texts
	eq(texts.GripWarning, "Low Grip. SPRINT back or get caught.", "grip copy")
	local shown = false
	local first = FirstHelpLogic.gripWarning(0, false, shown)
	eq(first, texts.GripWarning, "first pull below Grip 5 warns")
	if first then
		shown = true
	end
	eq(FirstHelpLogic.gripWarning(2, false, shown), nil, "second pull this session is quiet")
	eq(FirstHelpLogic.gripWarning(0, true, false), nil, "never while carrying / during the chase")
	eq(FirstHelpLogic.gripWarning(5, false, false), nil, "never at Grip 5 or higher")
end)

test("grip: HatchServer keeps a session-only flag, clears it on leave, never saves it", function()
	local hatch = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hatch, "local gripWarningShown = {}", "session-only flag table")
	contains(hatch, "gripWarningShown[player] == true", "passes alreadyShown")
	contains(hatch, "gripWarningShown[player] = true", "marks after first warning")
	contains(hatch, "gripWarningShown[player] = nil", "clears on player remove")
	contains(hatch, 'player:GetAttribute("CarryingCardId") ~= nil', "still skips while carrying")
	local _, calls = string.gsub(hatch, "FirstHelpLogic.gripWarning%(", "")
	eq(calls, 1, "one Grip warning call site")
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	absent(hatch, "data.gripWarningShown", "not in saved player data")
	absent(hatch, "pdata.gripWarningShown", "not in saved player data")
	absent(save, "gripWarningShown", "not in SaveLogic")
	absent(save, "gripWarning", "no Grip warning save field")
end)

-- ===== 2. Helper Stand truth =====
test("helper stand: hub board says helpers are bought at your plot with an arrow", function()
	local hint = PropCatalog.HelperSignHint
	contains(hint, "BUY AT YOUR PLOT", "board hint copy")
	check(
		string.find(hint, "➤", 1, true) ~= nil
			or string.find(hint, "→", 1, true) ~= nil
			or string.find(hint, "←", 1, true) ~= nil
			or string.find(hint, "⬅", 1, true) ~= nil,
		"board hint has an arrow"
	)
	check(string.find(hint, "\n", 1, true) == nil, "board hint is one line")
	check(GuiTheme.textFits(hint, 278, 20, 13, 0.52), "board hint fits one line at 320 wide")
	local info = PropCatalog.helperBoardText(nil, GameConfig)
	eq(info.hint, hint, "helperBoardText uses the new hint")
	eq(#info.rows, 3, "helper board still lists three helpers")
	local old = readExtracted("ServerScriptService.PropServer.luau")
	absent(old, "PRESS E OR TAP TO HIRE", "PropServer old stand-hire copy")
	contains(old, "info.hint", "PropServer sign uses PropCatalog hint")
end)

test("helper panel: buy point is the plot ring, no stand or shop buy text", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local start = string.find(hud, "local function buildHelpersPanel()", 1, true)
	check(start ~= nil, "helper panel exists")
	local stop = string.find(hud, "local isTouchDevice", start, true)
	check(stop ~= nil, "helper panel end exists")
	local panel = string.sub(hud, start, stop - 1)
	local lower = string.lower(panel)
	absent(lower, "shop", "helper panel shop text")
	absent(lower, "at the stand", "helper panel stand buy point")
	absent(lower, "press e", "helper panel press E hire text")
	absent(lower, "hire or upgrade", "helper panel hire prompt text")
	contains(panel, "FirstHelpLogic.Texts.HelperBuyPoint", "helper panel buy point wired")
	eq(FirstHelpLogic.Texts.HelperBuyPoint, "Buy at your plot Helper Ring.", "buy point copy")
	contains(FirstHelpLogic.Texts.HelperBuyPoint, "plot", "buy point names the plot")
	contains(FirstHelpLogic.Texts.HelperBuyPoint, "Ring", "buy point names the ring")
	check(GuiTheme.textFits(FirstHelpLogic.Texts.HelperBuyPoint, 294, 26, 13, 0.52), "buy point fits one line at 320 wide")
	eq(
		FirstHelpLogic.Texts.NoHelper,
		"Hire an Intern at your plot Helper Ring to earn coins for you.",
		"empty helper text names the plot ring"
	)
	check(#FirstHelpLogic.Texts.NoHelper <= 80, "empty helper text stays short")
	local all = ""
	for _, name in ipairs({
		"ReplicatedStorage.FirstHelpLogic.luau",
		"ReplicatedStorage.PropCatalog.luau",
		"ServerScriptService.PropServer.luau",
		"ServerScriptService.GameServer.luau",
		"StarterPlayer.StarterPlayerScripts.PropClient.luau",
		"StarterGui.Hud.HudClient.luau",
	}) do
		all ..= "\n" .. readExtracted(name)
		all ..= "\n" .. readExtracted("ReplicatedStorage.PlotMachineLogic.luau")
	end
	for _, old in ipairs({
		"PRESS E OR TAP TO HIRE",
		"Hire or Upgrade",
		"Walk up and press E to hire or upgrade",
		"Stand at your Helper Station",
	}) do
		absent(all, old, "old helper stand buy copy")
	end
	contains(readExtracted("ServerScriptService.GameServer.luau"), "Stand at your plot Helper Ring to hire or upgrade a helper.", "buy error names plot ring")
	local plotLogic = readExtracted("ReplicatedStorage.PlotMachineLogic.luau")
	absent(string.lower(plotLogic), "helper shop", "no helper shop label")
	absent(string.lower(plotLogic), "at the stand", "no helper stand buy label")
end)

test("helper stand: placed board, prompts and plot labels are truthful", function()
	local game = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local map = game:FindFirstChild("Workspace"):FindFirstChild("MapAdditions")
	local stand = map:FindFirstChild("HelperStand")
	check(stand ~= nil, "HelperStand exists")
	local prompts, footers = 0, 0
	for _, d in ipairs(stand:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "HelperStandPrompt" then
			prompts += 1
			eq(d.ActionText, "View Helpers", "helper prompt action")
			eq(d.ObjectText, "Studio Assistants", "helper prompt object")
		elseif d:IsA("TextLabel") and d.Name == "Footer" then
			footers += 1
			eq(d.Text, "BUY AT YOUR PLOT ➤", "static board footer")
		end
	end
	check(prompts >= 1, "helper prompts exist")
	check(footers >= 1, "helper board footer exists")
	-- Every helper/assistant label or prompt under the map is true: no stand hire, no shop.
	for _, d in ipairs(map:GetDescendants()) do
		local text = nil
		if d:IsA("TextLabel") then
			text = d.Text
		elseif d:IsA("ProximityPrompt") then
			text = tostring(d.ActionText) .. " " .. tostring(d.ObjectText)
		elseif d:IsA("BillboardGui") then
			text = d.Name
		end
		if type(text) == "string" then
			local low = string.lower(text)
			if string.find(low, "helper", 1, true) or string.find(low, "assistant", 1, true) then
				absent(low, "shop", "map helper text")
				absent(low, "press e", "map helper text")
				absent(low, "hire or upgrade", "map helper text")
				absent(low, "at the stand", "map helper text")
			end
		end
	end
end)

-- ===== 3. Payback line and live GameConfig values =====
test("payback: formats correctly for all three helpers from live GameConfig", function()
	eq(FirstHelpLogic.Texts.HelperPayback, "Pays back in %s", "payback template")
	eq(GuiTheme.formatPayback(1000), "16:40", "format 1000 s")
	eq(GuiTheme.formatPayback(1500), "25:00", "format 1500 s")
	eq(GuiTheme.formatPayback(9333), "2:35:33", "format 9333 s")
	eq(GuiTheme.formatPayback(13250), "3:40:50", "format 13250 s")
	local fresh = { helpers = { tier = 0 } }
	local expected = {
		{ index = 1, text = "Pays back in 16:40" },
		{ index = 2, text = "Pays back in 25:00" },
		{ index = 3, text = "Pays back in 2:35:33" },
	}
	for _, row in ipairs(expected) do
		local secs = GameLogic.helperPaybackSeconds(fresh, row.index)
		check(secs ~= nil, "payback seconds " .. row.index)
		eq(string.format(FirstHelpLogic.Texts.HelperPayback, GuiTheme.formatPayback(secs)), row.text, "payback row " .. row.index)
		check(GuiTheme.textFits(row.text, 278, 18, 13, 0.5), "payback fits 320 wide row " .. row.index)
	end
	-- Upgrade state: payback uses the upgrade cost and added income over the owned tier.
	local internOwner = { helpers = { tier = 1 } }
	eq(
		string.format(
			FirstHelpLogic.Texts.HelperPayback,
			GuiTheme.formatPayback(GameLogic.helperPaybackSeconds(internOwner, 2) or 0)
		),
		"Pays back in 25:55",
		"Editor upgrade payback"
	)
	eq(
		string.format(
			FirstHelpLogic.Texts.HelperPayback,
			GuiTheme.formatPayback(GameLogic.helperPaybackSeconds(internOwner, 3) or 0)
		),
		"Pays back in 2:40:20",
		"Producer upgrade payback"
	)
	eq(
		string.format(
			FirstHelpLogic.Texts.HelperPayback,
			GuiTheme.formatPayback(GameLogic.helperPaybackSeconds({ helpers = { tier = 2 } }, 3) or 0)
		),
		"Pays back in 3:40:50",
		"Producer after Editor payback"
	)
	-- Live values: changing GameConfig changes the payback and board numbers.
	local def = GameConfig.Helpers[1]
	local price, income = def.Price, def.Income
	def.Price = 1200
	def.Income = 3
	eq(
		string.format(
			FirstHelpLogic.Texts.HelperPayback,
			GuiTheme.formatPayback(GameLogic.helperPaybackSeconds(fresh, 1) or 0)
		),
		"Pays back in 6:40",
		"live Intern payback"
	)
	local live = PropCatalog.helperBoardText(nil, GameConfig)
	eq(live.rows[1].price, 1200, "board price from live GameConfig")
	eq(live.rows[1].income, 3, "board income from live GameConfig")
	def.Price = price
	def.Income = income
end)

test("helper numbers: prices and income still come from unchanged GameConfig", function()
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
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "for i, def in ipairs(GameConfig.Helpers) do", "helper rows read GameConfig.Helpers")
	contains(hud, "commaNumber(def.Price)", "row price reads def.Price")
	contains(hud, "formatNumber(def.Income)", "row income reads def.Income")
	contains(hud, "GameLogic.helperPaybackSeconds(st, i)", "row payback reads live helper values")
	contains(hud, "formatPayback(paybackSeconds)", "row payback uses shared time format")
end)

test("version: GameConfig is 0.121.0", function()
	eq(GameConfig.Version, "0.124.0", "GameConfig.Version")
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  - " .. f)
	end
	process.exit(1)
end
