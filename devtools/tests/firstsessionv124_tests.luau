--!strict
-- firstsessionv124_tests.luau: 0.124.0 Fresh session stages 1 and 2.
-- Stage 1: every word on the card road points at the player's plot pad.
-- Stage 2: the carrying countdown switches to the plot pad copy when it reaches 0 or the player
-- enters the base.
-- Run from devtools/:  lune run tests/firstsessionv124_tests.luau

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
modules.FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({ game = serviceStub, require = sharedRequire })
)
local FirstHelpLogic = modules.FirstHelpLogic
local GameConfig = modules.GameConfig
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

local function near(actual, expected, eps, label)
	if math.abs(actual - expected) > eps then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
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

-- ===== Version and exact copy =====
test("v124 version and exact stage 1 and stage 2 copy strings", function()
	eq(GameConfig.Version, "0.124.0", "version")
	eq(FirstHelpLogic.Steps[1].text, "Take a free pack from a stand.", "step 1 unchanged")
	eq(FirstHelpLogic.Steps[2].text, "Take the cards to your plot pad and tap the ground there.", "step 2 copy")
	eq(FirstHelpLogic.Steps[3].text, "Tap + to open the Speed panel. Train on your plot treadmill.", "step 3 copy")
	eq(
		FirstHelpLogic.Texts.UnitsEmpty,
		"Take a free pack from a zone stand and open it on your plot pad. The Rebirth Altar on your plot needs 1,000 Speed.",
		"units empty copy and rebirth altar line"
	)
	eq(FirstHelpLogic.Texts.CarryTitle, "Run back to the Safe Zone", "far out title unchanged")
	eq(FirstHelpLogic.Texts.CarryDetail, "%s studs to the Safe Zone", "far out detail unchanged")
	eq(FirstHelpLogic.Texts.CarryPlotTitle, "Take the card to your plot", "plot stage title")
	eq(FirstHelpLogic.Texts.CarryPlotDetail, "Tap the ground on your plot pad.", "plot stage detail")
end)

test("v124 stage 1 copy is wired in the live scripts", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'notify(player, "You took the " .. pack.name .. ". Take it to your plot pad!")', "take pack toast")
	absent(gs, 'pack.name .. ". SPRINT to the Safe Zone!"', "old take pack toast gone")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, 'notify(player, "Stand on your plot pad to place the card.")', "place card error line")
	absent(hs, '"Stand in the Safe Zone to place the card."', "old place card error gone")
	local hc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(hc, 'isTouchDevice then "Tap the ground on your plot pad to place the card"', "touch place hint")
	contains(hc, 'else "Click the ground on your plot pad to place the card"', "desktop place hint")
	absent(hc, "Safe Zone to place the card", "old place hint gone")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "FirstHelpLogic.Texts.UnitsEmpty", "UNITS empty text wired")
end)

-- ===== Stage 2: carrying countdown switch =====
local function carryInfo(z: number?, inBase: boolean?)
	return FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 0, rebirths = 0 }, z, "p1-01", inBase)
end

test("v124 carrying countdown: studs far out, plot pad copy at 0 or in the base", function()
	-- Far out: studs countdown as before.
	for _, case in ipairs({
		{ z = 305, detail = "75 studs to the Safe Zone" },
		{ z = 370, detail = "10 studs to the Safe Zone" },
		{ z = 379.4, detail = "1 studs to the Safe Zone" },
		{ z = 190, detail = "190 studs to the Safe Zone" },
		{ z = 0, detail = "380 studs to the Safe Zone" },
		{ z = -60, detail = "440 studs to the Safe Zone" },
	}) do
		local info = carryInfo(case.z, false)
		eq(info.kind, "carry", "carry kind at Z " .. tostring(case.z))
		eq(info.title, "Run back to the Safe Zone", "far out title at Z " .. tostring(case.z))
		eq(info.detail, case.detail, "far out detail at Z " .. tostring(case.z))
		local d = FirstHelpLogic.carryDistance(case.z) or 0
		near(info.progress, math.clamp(1 - d / 380, 0, 1), 1e-6, "progress at Z " .. tostring(case.z))
	end
	-- Countdown reaches 0 at the Safe Zone line (base entrance) and switches.
	for _, z in ipairs({ 379.6, 380, 400, 705, 5000 }) do
		local info = carryInfo(z, false)
		eq(info.kind, "carry", "carry kind at Z " .. tostring(z))
		eq(info.title, "Take the card to your plot", "plot title at Z " .. tostring(z))
		eq(info.detail, "Tap the ground on your plot pad.", "plot detail at Z " .. tostring(z))
		near(info.progress, 1, 1e-9, "plot stage bar full at Z " .. tostring(z))
		eq(info.studs, 0, "plot stage studs 0 at Z " .. tostring(z))
	end
	-- Explicit base entry switches even before the studs countdown reaches 0.
	local inBaseInfo = carryInfo(100, true)
	eq(inBaseInfo.title, "Take the card to your plot", "in base title")
	eq(inBaseInfo.detail, "Tap the ground on your plot pad.", "in base detail")
	near(inBaseInfo.progress, 1, 1e-9, "in base bar full")
	-- No switch while far out and not in the base.
	local laneInfo = carryInfo(100, false)
	eq(laneInfo.title, "Run back to the Safe Zone", "not in base keeps studs title")
	eq(laneInfo.detail, "280 studs to the Safe Zone", "not in base keeps studs detail")
	-- Missing Z still shows the normal goal; carrying wins over rank and hatch goals.
	eq(FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 0, rebirths = 0 }, nil, "p1-01").kind, "gate", "no Z keeps normal goal")
	eq(FirstHelpLogic.carryGoalInfo(nil), nil, "carry goal needs a player Z")
	eq(FirstHelpLogic.goalInfo({ units = {}, cards = {} }, 380, "p1-01").kind, "carry", "carry wins over hatch goal")
	eq(FirstHelpLogic.carryDistance(380), 0, "distance helper at the line")
	eq(FirstHelpLogic.carryDistance(305), 75, "distance helper at buried card")
	-- Old zero-studs copy is never shown.
	local atZero = carryInfo(380, false)
	absent(atZero.detail, "0 studs", "never shows 0 studs to the Safe Zone")
end)

test("v124 base helper and HUD wiring: no new parts, loops or state", function()
	eq(FirstHelpLogic.playerInBase(-180, 100), false, "zone lane is not base")
	eq(FirstHelpLogic.playerInBase(-180, 305), false, "buried card spot in the lane is not base")
	eq(FirstHelpLogic.playerInBase(-180, 379), false, "just before the Safe Zone line is not base")
	eq(FirstHelpLogic.playerInBase(-180, 380), false, "at the Safe Zone line the countdown reaches 0")
	eq(FirstHelpLogic.playerInBase(-180, 381), true, "past the Safe Zone line is base")
	eq(FirstHelpLogic.playerInBase(-180, 500), true, "base after the line")
	eq(FirstHelpLogic.playerInBase(-180, 705), true, "plot pad Z is base")
	eq(FirstHelpLogic.playerInBase(0, 100), true, "outside the corridor is base")
	eq(FirstHelpLogic.playerInBase(nil, 100), false, "missing X is not base")
	eq(FirstHelpLogic.playerInBase(-180, nil), false, "missing Z is not base")
	eq(FirstHelpLogic.playerInBase(0 / 0, 100), false, "NaN X is not base")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local function currentPlayerInBase(): boolean", "HUD reads base entry")
	contains(hud, "return FirstHelpLogic.playerInBase(hrp.Position.X, hrp.Position.Z)", "HUD uses the pure base helper")
	contains(hud, "currentPlayerInBase()", "HUD passes base entry to the goal logic")
	contains(hud, 'char:FindFirstChild("HumanoidRootPart")', "existing root part only")
	contains(hud, "carryGoalClock < 0.1", "countdown still reads at most 10 times a second")
	eq(select(2, string.gsub(hud, "RunService.Heartbeat:Connect", "")), 3, "no extra Heartbeat loop; count stays 3")
	absent(hud, "CarryPlotPart", "no new countdown part")
	contains(hud, "lastGoal.progress", "countdown uses the existing goal bar")
end)

-- ===== Fit proofs at 375 and 390 wide =====
local function fitProof(vw: number, vh: number, text: string, designBoxW: number, designBoxH: number, designSize: number, charWidth: number)
	local _, _, scale = GuiTheme.virtualSize(vw, vh)
	local boxW = designBoxW * scale
	local boxH = designBoxH * scale
	local size = designSize * scale
	local fits = GuiTheme.textFits(text, boxW, boxH, size, charWidth)
	local floorSize = math.max(1, math.floor(size))
	local fitSize = GuiTheme.fitTextSize(text, boxW, boxH, floorSize, math.max(1, floorSize - 4), charWidth)
	return fits, fitSize >= floorSize, scale
end

test("v124 fit proof at 375 and 390 for both countdown strings, guide steps and take toast", function()
	-- Countdown goal card: title box 338 x 22 at 15 px (heading 0.68), detail box 338 x 20 at 15 px (body 0.52).
	local titleText = FirstHelpLogic.Texts.CarryPlotTitle
	local detailText = FirstHelpLogic.Texts.CarryPlotDetail
	for _, vp in ipairs({ { 375, 667 }, { 390, 844 } }) do
		local fitsTitle, keepsTitle, scale = fitProof(vp[1], vp[2], titleText, 338, 22, 15, 0.68)
		check(fitsTitle and keepsTitle, "countdown title fits at " .. vp[1] .. " (scale " .. tostring(scale) .. ")")
		local fitsDetail, keepsDetail = fitProof(vp[1], vp[2], detailText, 338, 20, 15, 0.52)
		check(fitsDetail and keepsDetail, "countdown detail fits at " .. vp[1] .. " (scale " .. tostring(scale) .. ")")
		-- Guide card step text: box 366 - (12*2 + 76 + 8) = 258 x 54 at 16 px, body 0.52.
		for i = 1, 3 do
			local stepText = FirstHelpLogic.Steps[i].text
			local fitsStep, keepsStep = fitProof(vp[1], vp[2], stepText, 258, 54, 16, 0.52)
			check(fitsStep and keepsStep, "guide step " .. i .. " fits at " .. vp[1] .. ": " .. stepText)
		end
		-- Take toast: box min(366, 390 - 24) - 32 = 334 x 40 at 15 px, body 0.52, for every pack name.
		for _, pack in ipairs(modules.CardData.packs) do
			local toast = "You took the " .. pack.name .. ". Take it to your plot pad!"
			local fitsToast, keepsToast = fitProof(vp[1], vp[2], toast, 334, 40, 15, 0.52)
			check(fitsToast and keepsToast, "take toast fits at " .. vp[1] .. ": " .. toast)
		end
		-- UNITS empty state box 302 x 54 at 12 px, body 0.52.
		local fitsEmpty, keepsEmpty = fitProof(vp[1], vp[2], FirstHelpLogic.Texts.UnitsEmpty, 302, 54, 12, 0.52)
		check(fitsEmpty and keepsEmpty, "UNITS empty state fits at " .. vp[1])
	end
	-- The old far-out strings still fit too at both widths.
	for _, vp in ipairs({ { 375, 667 }, { 390, 844 } }) do
		check(fitProof(vp[1], vp[2], "Run back to the Safe Zone", 338, 22, 15, 0.68), "old title fits at " .. vp[1])
		check(fitProof(vp[1], vp[2], "380 studs to the Safe Zone", 338, 20, 15, 0.52), "old detail fits at " .. vp[1])
	end
end)

-- ===== No balance, price, timing, odds, save or part change =====
test("v124 no price, income, timing, odds, save or part change", function()
	-- The apply script writes only the 6 UI and copy scripts, never geometry or balance code.
	local apply = fs.readFile("firstsessionv124/apply_firstsession_v124.luau")
	contains(apply, '{ path = { "ReplicatedStorage", "GameConfig" }', "writes GameConfig")
	contains(apply, '{ path = { "ReplicatedStorage", "FirstHelpLogic" }', "writes FirstHelpLogic")
	contains(apply, '{ path = { "StarterGui", "Hud", "HudClient" }', "writes HudClient")
	contains(apply, '{ path = { "ServerScriptService", "GameServer" }', "writes GameServer")
	contains(apply, '{ path = { "ServerScriptService", "HatchServer" }', "writes HatchServer")
	contains(apply, 'path = { "StarterPlayer", "StarterPlayerScripts", "HatchClient" }', "writes HatchClient")
	absent(apply, '"GameLogic"', "never writes GameLogic")
	absent(apply, '"SaveLogic"', "never writes SaveLogic")
	absent(apply, "Instance.new", "adds no instance")
	absent(apply, "Destroy(", "removes no instance")
	-- GameConfig differs from the 0.123.0 copy only by the version line.
	local oldConfig = fs.readFile("afterrebirthv123/ReplicatedStorage.GameConfig.luau")
	local newConfig = fs.readFile("firstsessionv124/ReplicatedStorage.GameConfig.luau")
	eq(
		string.gsub(oldConfig, 'GameConfig%.Version = "0%.123%.0"', 'GameConfig.Version = "0.124.0"'),
		newConfig,
		"GameConfig changes only the version line"
	)
	-- Gameplay constants pinned (same as 0.123.0).
	eq(GameConfig.RebirthSpeedRequired, 1000, "rebirth Speed requirement")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "rebirth income bonus")
	eq(GameConfig.SafeZoneZ, 380, "Safe Zone line stays Z 380")
	eq(GameConfig.FirstPackHatch.Income, 3, "first pack hatch income")
	eq(GameConfig.FirstPackHatch.Seconds, 4, "first pack hatch seconds")
	eq(GameConfig.Helpers[1].Price, 1000, "Intern price")
	eq(GameConfig.Helpers[1].Income, 1, "Intern income")
	eq(GameConfig.Helpers[3].Price, 280000, "Producer price")
	eq(GameConfig.Treadmill.CostBase, 120, "treadmill cost base")
	eq(GameConfig.Treadmill.EarlyCosts[1], 70, "first Speed cost")
	eq(GameConfig.Treadmill.GainBase + GameConfig.Treadmill.GainLinear + GameConfig.Treadmill.GainQuad, 31, "first Speed gain")
	eq(GameConfig.UnitSellPercent, 0.25, "unit sell percent")
	eq(#modules.CardData.packs, 6, "six packs")
	eq(#modules.CardData.cards, 55, "55 cards")
	-- No save field added.
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	contains(save, "SaveLogic.SaveVersion = 3", "save schema stays v3")
	absent(save, "carryPlot", "no countdown save field")
	-- Part count stays the same: the apply script only replaces script sources.
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'notify(player, "You took the " .. pack.name .. ". Take it to your plot pad!")', "only copy changed in GameServer take")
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
