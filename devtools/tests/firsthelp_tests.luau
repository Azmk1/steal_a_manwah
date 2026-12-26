--!strict
-- firsthelp_tests.luau: tests for the 0.35.0 first-session help: guide steps, goal card, plain
-- empty-state text, phone layout fit, the Funnel module and its real code-path wiring.
-- Loads the exported copies from extracted/ so it checks what is in Place1.rbxl.
-- Run from devtools/:  lune run tests/firsthelp_tests.luau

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
	local ok, okSrc = pcall(fs.readFile, OUT_DIR .. name)
	if ok and okSrc then
		return okSrc
	end
	return ""
end

local modules = {}
modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
modules.GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)

local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}
modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
local function sharedRequire(name)
	return modules[name]
end

modules.GameLogic =
	loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.SaveLogic =
	loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
modules.FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({ game = serviceStub, require = sharedRequire })
)
modules.HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
modules.Funnel = loadModule(OUT_DIR .. "ReplicatedStorage.Funnel.luau", sandbox({}))
modules.GuiTheme = loadModule(
	OUT_DIR .. "ReplicatedStorage.GuiTheme.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
modules.GuiLayout = loadModule("layout/ReplicatedStorage.GuiLayout.luau", sandbox({}))

local FirstHelpLogic = modules.FirstHelpLogic
local HatchMath = modules.HatchMath
local Funnel = modules.Funnel
local SaveLogic = modules.SaveLogic
local GuiTheme = modules.GuiTheme
local GuiLayout = modules.GuiLayout

local passed, failed = 0, 0
local failures = {}

local function approx(a, b, eps)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= (eps or 1e-9) * scale
end

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	label = label or "value"
	if type(expected) == "number" then
		check(
			approx(actual, expected),
			string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual))
		)
	else
		check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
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

-- ===== Guide steps =====
test("guide: new save starts at step 1, guided save stays hidden", function()
	eq(FirstHelpLogic.initialStep(false), 1, "new player step")
	eq(FirstHelpLogic.initialStep(nil), 1, "nil guided step")
	eq(FirstHelpLogic.initialStep(true), 0, "guided player step")
	eq(FirstHelpLogic.GuideCount, 3, "three steps")
	eq(#FirstHelpLogic.Steps, 3, "three step rows")
end)

test("guide: steps advance only on the matching real action", function()
	local wrong = {
		{ 1, "hatch" },
		{ 1, "speed" },
		{ 1, "pull" },
		{ 1, "place" },
		{ 2, "take" },
		{ 2, "speed" },
		{ 2, "carry" },
		{ 3, "take" },
		{ 3, "hatch" },
		{ 3, "place" },
	}
	for _, row in ipairs(wrong) do
		local newStep, completed, skipped = FirstHelpLogic.advance(row[1], row[2])
		eq(newStep, row[1], "step " .. row[1] .. " ignores " .. row[2])
		eq(completed, false, "step " .. row[1] .. " not completed by " .. row[2])
		eq(skipped, false, "step " .. row[1] .. " not skipped by " .. row[2])
	end
	local step = 1
	local step1, done1, skip1 = FirstHelpLogic.advance(step, "take")
	eq(step1, 2, "take advances 1 -> 2")
	eq(done1, false, "step 1 not done")
	eq(skip1, false, "step 1 not skipped")
	local step2, done2 = FirstHelpLogic.advance(step1, "hatch")
	eq(step2, 3, "hatch advances 2 -> 3")
	eq(done2, false, "step 2 not done")
	local step3, done3, skip3 = FirstHelpLogic.advance(step2, "speed")
	eq(step3, 0, "buy Speed completes the guide")
	eq(done3, true, "step 3 done")
	eq(skip3, false, "step 3 not skipped")
	-- Inactive steps never move.
	eq(FirstHelpLogic.advance(0, "take"), 0, "step 0 stays hidden")
	eq(FirstHelpLogic.advance(4, "speed"), 4, "step 4 stays inactive")
end)

test("guide: three steps name real first-minute actions on the plot", function()
	eq(FirstHelpLogic.Steps[1].id, "take", "step 1 id")
	eq(FirstHelpLogic.Steps[2].id, "hatch", "step 2 id")
	eq(FirstHelpLogic.Steps[3].id, "speed", "step 3 id")
	contains(FirstHelpLogic.Steps[1].text, "free pack", "step 1 names the free pack")
	-- 0.125.0 Fresh session stage 1: the card road points at the plot pad, not the Safe Zone.
	contains(FirstHelpLogic.Steps[2].text, "plot pad", "step 2 names the plot pad")
	contains(FirstHelpLogic.Steps[2].text, "tap the ground", "step 2 names the tap on the ground")
	absent(FirstHelpLogic.Steps[2].text, "Safe Zone", "step 2 never says Safe Zone")
	local GameLogic = modules.GameLogic
	local cost = GameLogic.treadmillCost(0)
	local gain = GameLogic.treadmillSpeedGain(1)
	eq(cost, 70, "first treadmill level costs 70 coins (0.113.0)")
	eq(gain, 31, "first treadmill level gives +31 Speed")
	-- 0.125.0: + opens the Speed panel; training happens on the treadmill at the plot.
	contains(FirstHelpLogic.Steps[3].text, "Tap +", "step 3 names the Speed + button")
	contains(FirstHelpLogic.Steps[3].text, "Speed panel", "step 3 says + opens the Speed panel")
	contains(FirstHelpLogic.Steps[3].text, "treadmill", "step 3 names the treadmill")
	contains(FirstHelpLogic.Steps[3].text, "plot", "step 3 says training is at the plot")
	absent(FirstHelpLogic.Steps[3].text, "Tap + on Speed:", "old misleading + training copy is gone")
	contains(FirstHelpLogic.Texts.GoalHatchDetail, "Steal a buried card", "goal card teaches buried-card steal")
	contains(FirstHelpLogic.Texts.GoalHatchDetail, "SPRINT", "goal card uses SPRINT")
	contains(FirstHelpLogic.Texts.GoalHatchDetail, "Safe Zone", "goal card names the Safe Zone")
end)

test("copy: card road says plot pad, zones and chase keep Safe Zone, never home", function()
	local files = {
		"ReplicatedStorage.FirstHelpLogic.luau",
		"ReplicatedStorage.FeelLogic.luau",
		"ReplicatedStorage.ReturnLogic.luau",
		"StarterGui.Hud.HudClient.luau",
		"StarterPlayer.StarterPlayerScripts.HatchClient.luau",
		"ServerScriptService.GameServer.luau",
		"ServerScriptService.HatchServer.luau",
		"ServerScriptService.TreadmillServer.luau",
	}
	local banned = { "Run home", "run home", "in your own plot" }
	for _, name in ipairs(files) do
		local src = readExtracted(name)
		for _, phrase in ipairs(banned) do
			check(string.find(src, phrase, 1, true) == nil, name .. " still says: " .. phrase)
		end
	end
	contains(readExtracted("ReplicatedStorage.FeelLogic.luau"), "RUN TO THE SAFE ZONE!", "chase banner")
	contains(readExtracted("ReplicatedStorage.FeelLogic.luau"), "sticky = true", "chase banner is sticky")
	contains(readExtracted("StarterGui.Hud.HudClient.luau"), "carry it to the Safe Zone", "shop note")
	-- 0.125.0 Fresh session stage 1: the card road (guide, take toast, units empty, place hint
	-- and its error line) points at the player's plot pad.
	local help = readExtracted("ReplicatedStorage.FirstHelpLogic.luau")
	absent(help, "Close the pack to hatch your free unit.", "old step 2 copy gone")
	absent(help, "Tap + on Speed:", "old step 3 copy gone")
	absent(help, "open it in the Safe Zone.", "old units empty copy gone")
	contains(readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau"), "on your plot pad to place the card", "place hint")
	contains(readExtracted("ServerScriptService.HatchServer.luau"), "Stand on your plot pad to place the card.", "place error")
	contains(readExtracted("ServerScriptService.GameServer.luau"), ". Take it to your plot pad!", "take toast")
	contains(readExtracted("ServerScriptService.TreadmillServer.luau"), "Stand on the treadmill in the Safe Zone to train.", "train prompt")
end)

test("first minute: first free pack hatches one Common unit in 4 s at +1/s; stolen-card hatches use the 4 s default", function()
	local GameConfig = modules.GameConfig
	local CardData = modules.CardData
	local cfg = GameConfig.FirstPackHatch
	check(type(cfg) == "table", "FirstPackHatch config exists")
	eq(cfg.Seconds, 4, "first pack hatch is 4 s")
	eq(cfg.Rarity, "Common", "first pack hatch is Common")
	eq(cfg.Income, 3, "first pack hatch income is +3/s (0.113.0)")
	local card = nil
	for _, c in ipairs(CardData.cards) do
		if c.id == cfg.CardId then
			card = c
		end
	end
	check(card ~= nil, "first pack card exists in CardData")
	eq(card.rarity, "Common", "first pack card rarity")
	eq(card.income, 1, "first pack card income")
	eq(HatchMath.FirstPackHatchSeconds, 4, "HatchMath first pack seconds")
	eq(HatchMath.IncubateSeconds, 4, "stolen-card hatch is 4 s (0.113.0 Steal stage 2)")
	local t0 = 100
	eq(HatchMath.countdownSeconds(t0, t0 + 1, 4), 3, "4 s timer counts 3 after 1 s")
	eq(HatchMath.isHatchDone(t0, t0 + 3.9, 4), false, "4 s hatch not done at 3.9 s")
	check(HatchMath.isHatchDone(t0, t0 + 4, 4), "4 s hatch done at 4 s")
	check(not HatchMath.isRipping(t0, t0 + 2.39, 4), "4 s rip starts at 2.4 s")
	check(HatchMath.isRipping(t0, t0 + 2.4, 4), "4 s rip started at 2.4 s")
	eq(HatchMath.countdownSeconds(t0, t0 + 3.5), 1, "default duration is the 4 s hatch")
	check(HatchMath.isRipping(t0, t0 + 2.4) and not HatchMath.isRipping(t0, t0 + 2.3), "4 s rip start at 2.4 s")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'local isFirstPack = (data.packsOpened or 0) == 0', "first pack detected before grantPack")
	contains(gs, 'NetGuard.check(player, "PackPanelClosed")', "panel close remote is guarded")
	contains(gs, 'hatchServer.startFirstPackHatch(player', "panel close starts the first pack hatch")
	contains(gs, 'advanceGuide(player, "take")', "take pack advances guide step 1")
	contains(gs, 'advanceGuide = advanceGuide,', "TreadmillServer gets advanceGuide")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, 'api.startFirstPackHatch = startFirstPackHatch', "HatchServer exposes the first pack hatch")
	contains(hs, 'startHatch(player, card, plot, cx, cz, groundY, cfg.Seconds, true)', "4 s hatch on the plot pad")
	contains(hs, 'anchor:SetAttribute("Duration", hatchSeconds)', "hatch anchor carries the duration")
	contains(hs, 'advanceGuide(player, "hatch")', "hatch advances guide step 2")
	contains(hs, 'if not hatch.firstPack and data.carriedCard == card.id then', "first pack hatch never clears a carried card")
	check(string.find(hs, 'advanceGuide(player, "place")', 1, true) == nil, "old place guide wiring removed")
	check(string.find(hs, 'advanceGuide(player, "pull")', 1, true) == nil, "old pull guide wiring removed")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'WaitForChild("PackPanelClosed")', "HUD uses the panel close remote")
	contains(hud, 'PackPanelClosed:FireServer()', "HUD fires panel close on OK")
	local ts = readExtracted("ServerScriptService.TreadmillServer.luau")
	contains(ts, 'advanceGuide(player, "speed")', "buy Speed advances guide step 3")
	local ng = readExtracted("ReplicatedStorage.NetGuard.luau")
	contains(ng, "PackPanelClosed = { Rate = 5, Burst = 8 }", "NetGuard rate limit")
	contains(ng, "PackPanelClosed = {},", "NetGuard schema")
	local client = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(client, 'GetAttribute("Duration")', "HatchClient reads the anchor duration")
	local helpClient = readExtracted("StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau")
	contains(helpClient, "local targetKind = FirstHelpLogic.targetForStep(currentStep)", "guide arrow reads the step target")
	contains(helpClient, 'if targetKind == "SpeedPlus" then', "step 3 highlights the Speed button instead of the world arrow")
	contains(helpClient, 'GuideStep: 0 hidden/done, 1..3 active', "guide client has 3 steps")
end)

test("guide: skip works from every active step", function()
	for step = 1, 3 do
		local newStep, completed, skipped = FirstHelpLogic.advance(step, "skip")
		eq(newStep, 0, "skip hides the guide at step " .. step)
		eq(completed, false, "skip is not a completion at step " .. step)
		eq(skipped, true, "skip flag at step " .. step)
	end
end)

test("guide: step texts are short and plain", function()
	local expected = {
		"Take a free pack from a stand.",
		"Take the cards to your plot pad and tap the ground there.",
		"Tap + to open the Speed panel. Train on your plot treadmill.",
	}
	for i, info in ipairs(FirstHelpLogic.Steps) do
		eq(FirstHelpLogic.actionForStep(i), info.action, "step " .. i .. " action")
		eq(info.text, expected[i], "step " .. i .. " exact 0.125.0 wording")
		-- Two lines at 16 design px in the 258 x 54 guide text box (31 chars per line).
		check(#info.text > 0 and #info.text <= 62, "step " .. i .. " text length fits two lines")
		check(string.sub(info.text, -1) == ".", "step " .. i .. " ends with a period")
		local words = 0
		for _ in string.gmatch(info.text, "%S+") do
			words += 1
		end
		check(words <= 12, "step " .. i .. " has short words")
	end
end)

test("guide: zone lane and plot checks use the real map bounds", function()
	check(FirstHelpLogic.inZoneLane(-200, 300), "inside the lane corridor")
	check(FirstHelpLogic.inZoneLane(-200, 380), "at the safe zone edge")
	check(not FirstHelpLogic.inZoneLane(-200, 381), "inside the safe base")
	check(not FirstHelpLogic.inZoneLane(0, 300), "outside the lane corridor")
	check(not FirstHelpLogic.inZoneLane(0 / 0, 300), "NaN position")
	check(FirstHelpLogic.inOwnPlot(0, 0, 0, 0), "plot center")
	check(FirstHelpLogic.inOwnPlot(20, -20, 0, 0), "plot pad edge")
	check(not FirstHelpLogic.inOwnPlot(20.5, 0, 0, 0), "outside the pad")
	check(not FirstHelpLogic.inOwnPlot(nil, 0, 0, 0), "missing position")
end)

test("guide: shows once per save and saves Guided", function()
	eq(SaveLogic.defaults().guided, false, "new profile guided false")
	eq(SaveLogic.sanitize({}).guided, false, "empty save guided false")
	eq(SaveLogic.sanitize({ guided = false }).guided, false, "saved guided false kept")
	eq(SaveLogic.sanitize({ guided = true }).guided, true, "saved guided true kept")
	eq(SaveLogic.sanitize({ coins = 10, packsOpened = 1 }).guided, true, "legacy save counts as guided")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "data.guided = true", "GameServer sets Guided")
	contains(gs, 'saveData(player, { critical = true, reason = "guide" })', "GameServer saves Guided")
	contains(gs, 'player:SetAttribute("GuideStep", 1)', "GameServer starts the guide once")
	contains(gs, "data.guided ~= true", "GameServer checks Guided on join")
	contains(gs, "FirstHelpLogic.advance(step, action)", "GameServer advances only through FirstHelpLogic")
end)

test("guide: skip and show are wired through the guarded GuideAction remote", function()
	local netGuard = readExtracted("ReplicatedStorage.NetGuard.luau")
	contains(netGuard, 'GuideAction = { { Kind = "enum", Values = { "show", "skip" } } }', "NetGuard schema")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'NetGuard.check(player, "GuideAction", action)', "server validates GuideAction")
	contains(gs, 'advanceGuide(player, "skip")', "server handles skip")
	contains(gs, "startGuide(player, true)", "server handles show")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'WaitForChild("GuideAction")', "HUD uses GuideAction")
	contains(hud, '"ShowHelpAgain"', "SETTINGS has the Show help again button")
	contains(hud, 'GuideAction:FireServer("show")', "Show help again asks the server to replay")
	local client = readExtracted("StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau")
	contains(client, 'GetAttributeChangedSignal("GuideStep")', "guide listens to the server step")
	contains(client, 'GuideAction:FireServer("skip")', "skip button fires the server skip")
	contains(client, "GuideArrow", "thin arrow hint exists")
	contains(client, "GuiTheme.Fonts.Heading", "guide uses the existing heading font")
	contains(client, "GuiTheme.Fonts.Body", "guide uses the existing body font")
	check(string.find(client, "Font.fromName", 1, true) == nil, "guide adds no new font")
	check(string.find(client, "rbxassetid", 1, true) == nil, "guide adds no new asset")
end)

-- ===== Goal card =====
test("goal card: hatch goal, then the next gate and next rebirth, and never hides", function()
	-- 0.121.0 stages 1 and 2 (docs/MIN2TO12_V118.md): the goal card always shows the next goal.
	local goal1 = FirstHelpLogic.goalInfo({ units = {}, speed = 0, rebirths = 0 })
	eq(goal1.visible, true, "goal 1 visible")
	eq(goal1.kind, "hatch", "goal 1 kind")
	eq(goal1.title, "Hatch your first unit", "goal 1 title")
	eq(goal1.progress, 0, "goal 1 progress")
	local goal2 = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 0, rebirths = 0 })
	eq(goal2.visible, true, "goal 2 visible")
	eq(goal2.kind, "gate", "goal 2 kind is the next gate")
	eq(goal2.title, "Next gate: 100 Speed · Zone 2", "goal 2 title")
	eq(goal2.progress, 0, "goal 2 progress at 0 Speed")
	local half = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 500, rebirths = 0 })
	eq(half.kind, "rebirth", "after the last gate the goal is the first rebirth")
	eq(half.progress, 0.5, "first rebirth progress at half")
	eq(half.title, "Next rebirth: ×1.25 income", "first rebirth title")
	local nearly = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 999, rebirths = 0 })
	check(nearly.visible, "still visible just under 1,000 Speed")
	check(nearly.progress > 0.99 and nearly.progress < 1, "progress just under 1")
	local ready = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 1000, rebirths = 0 })
	eq(ready.visible, true, "stays visible at 1,000 Speed")
	eq(ready.title, "Rebirth ready!", "rebirth ready title")
	local afterRebirth = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 0, rebirths = 1 })
	eq(afterRebirth.visible, true, "stays visible after a rebirth")
	eq(afterRebirth.title, "Next rebirth: ×1.50 income", "shows the next rebirth after the first")
	local onlyRebirth = FirstHelpLogic.goalInfo({ units = {}, speed = 0, rebirths = 1 })
	eq(onlyRebirth.kind, "hatch", "no unit still asks for the first hatch")
	eq(FirstHelpLogic.goalInfo(nil).kind, "hatch", "missing state asks for the first hatch")
end)

test("goal card: HUD builds the GoalCard and hides it from FirstHelpLogic.goalInfo", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, '"GoalCard"', "goal card instance")
	contains(hud, '"GoalTitle"', "goal title label")
	contains(hud, '"GoalDetail"', "goal detail label")
	contains(hud, '"GoalBar"', "goal progress bar")
	contains(hud, "lastGoal = FirstHelpLogic.goalInfo(", "HUD reads goal state from live logic")
	contains(hud, 'player:GetAttribute("CarryingCardId") or ""', "HUD passes the carried card")
	contains(hud, "currentPlayerZ()", "HUD passes player Z")
	contains(hud, "currentPlayerInBase()", "HUD passes base entry")
	contains(
		hud,
		"local showGoal = lastGoal.visible == true and guideStep == 0",
		"goal card shows when goals remain and the guide is done"
	)
	contains(hud, "goalCard.Visible = showGoal", "goal card visibility follows the goal rule")
	contains(hud, 'GetAttributeChangedSignal("GuideStep")', "goal card updates as soon as the guide ends")
	contains(hud, "goalBarFill.Size = UDim2.fromScale", "progress bar updates")
end)

-- ===== Empty states =====
test("empty states: plain one-sentence text for units, zero Speed and no helpers", function()
	local texts = FirstHelpLogic.Texts
	for _, key in ipairs({ "UnitsEmpty", "ZeroSpeed", "NoHelper" }) do
		local text = texts[key]
		check(type(text) == "string" and #text > 0, key .. " exists")
		check(string.sub(text, -1) == ".", key .. " ends with a period")
		local _, periods = string.gsub(text, "%.", "")
		if key == "UnitsEmpty" then
			-- 0.125.0: two sentences, the empty state plus the early Rebirth Altar requirement.
			check(#text <= 160, key .. " is short")
			eq(periods, 2, key .. " is two sentences")
			contains(text, "open it on your plot pad.", "units empty says plot pad")
			contains(text, "Rebirth Altar on your plot needs 1,000 Speed.", "units empty states the altar requirement")
		else
			check(#text <= 80, key .. " is short")
			eq(periods, 1, key .. " is one sentence")
		end
	end
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "FirstHelpLogic.Texts.UnitsEmpty", "UNITS empty text wired")
	contains(hud, "FirstHelpLogic.Texts.ZeroSpeed", "zero Speed text wired")
	contains(hud, "FirstHelpLogic.Texts.NoHelper", "no helper text wired")
	check(
		string.find(hud, "Steal a buried card, place it in your plot, and wait 30 seconds", 1, true) == nil,
		"old units empty text is gone"
	)
end)

-- ===== Phone layout fit =====
test("layout: guide card and goal card fit 390x844 and clear HUD rows, ring, toast, PULL/TRAIN and jump", function()
	local FH = GuiTheme.FirstHelp
	local D = GuiTheme.Design
	check(type(FH) == "table", "GuiTheme.FirstHelp exists")
	local screen = { x = 0, y = 0, w = 390, h = 844 }
	local H = 844
	local guide = {
		x = (390 - FH.GuideWidth) / 2,
		y = FH.GuideY,
		w = FH.GuideWidth,
		h = FH.GuideHeight,
	}
	local goal = { x = D.Margin, y = FH.GoalY, w = 390 - D.Margin * 2, h = FH.GoalHeight }
	local safe = GuiLayout.safeBounds(390, H, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local jump = GuiLayout.jumpZone(390, H)
	local pull = { x = 390 - 14 - 88, y = H - 176 - 88, w = 88, h = 88 }
	local train = { x = 390 - 110 - 88, y = H - 176 - 88, w = 88, h = 88 }
	local ring = GuiLayout.ringRect(390, H)
	local toast = GuiLayout.toastAbovePull(390, H, math.min(D.ToastWidth, 390 - D.Margin * 2), 48, 1)
	local utilityBottom = D.UtilityY
		+ math.max(D.UtilityHeight, math.ceil(GuiLayout.touchTargetSize(D.UtilityHeight, 1)))
	-- 0.121.0 stage 2: during the guide the HUD action grid and utility buttons are hidden, so
	-- the guide card spans the full width under the top bar and the toast sits under it.
	check(GuiLayout.contains(screen, guide, 1e-6), "guide on screen")
	check(guide.y >= GuiLayout.TOP_BAR - 1e-6, "guide clears the top bar")
	check(not GuiLayout.overlaps(guide, jump), "guide clears the jump button")
	check(not GuiLayout.overlaps(guide, pull), "guide clears PULL")
	check(not GuiLayout.overlaps(guide, train), "guide clears TRAIN")
	check(not GuiLayout.overlaps(guide, ring), "guide clears the hatch ring")
	local guideToast = GuiLayout.toastUnderGuide(guide, 390, H, math.min(D.ToastWidth, 390 - D.Margin * 2), 48, 1, 8)
	check(not GuiLayout.overlaps(guide, guideToast), "guide clears the toast under it")
	-- The goal card shows only after the guide ends, so it still clears the HUD rows and above-PULL toast.
	check(GuiLayout.contains(screen, goal, 1e-6), "goal on screen")
	check(GuiLayout.contains(safe, goal, 1e-6), "goal in safe area")
	check(goal.y >= utilityBottom + 2 - 1e-6, "goal clears the HUD utility row")
	check(not GuiLayout.overlaps(goal, jump), "goal clears the jump button")
	check(not GuiLayout.overlaps(goal, pull), "goal clears PULL")
	check(not GuiLayout.overlaps(goal, train), "goal clears TRAIN")
	check(not GuiLayout.overlaps(goal, ring), "goal clears the hatch ring")
	check(not GuiLayout.overlaps(goal, toast), "goal clears the toast")
	local skipSize = math.max(44, GuiLayout.touchTargetSize(44, 1))
	check(skipSize >= GuiLayout.MIN_TOUCH, "skip target is at least 44 px")
	eq(FH.GuideHeight, 100, "guide card height")
	eq(FH.GuideTextSize, 16, "guide text design size")
	eq(FH.ToastTextSize, 15, "toast text design size")
	-- 0.121.0 stage 2: the guide card is full width under the top bar and the toast sits under it.
	local guideRect = GuiLayout.guideCardRect(390, H, FH.GuideWidth, FH.GuideHeight, 1, FH.GuideY)
	eq(guideRect.w, 366, "guide card full content width at 390")
	eq(guideRect.x, 12, "guide card side margin at 390")
	local under = GuiLayout.toastUnderGuide(guideRect, 390, H, math.min(D.ToastWidth, 390 - D.Margin * 2), 48, 1, 8)
	check(under.y >= guideRect.y + guideRect.h + 8 - 1e-6, "toast sits directly under the guide card")
	check(not GuiLayout.overlaps(guideRect, under), "guide card and toast do not overlap")
end)

-- ===== Funnel =====
local function eventCount(entries, event, step)
	local count = 0
	for _, entry in ipairs(entries) do
		if entry.event == event then
			if step == nil or (type(entry.data) == "table" and entry.data.step == step) then
				count += 1
			end
		end
	end
	return count
end

test("funnel: every event fires exactly once per player per session", function()
	Funnel.clearPlayer({ UserId = 1, Name = "P1" })
	local p1 = { UserId = 1, Name = "P1" }
	local p2 = { UserId = 2, Name = "P2" }
	local events = Funnel.Events
	eq(#events, 8, "eight funnel events")
	for round = 1, 2 do
		for _, name in ipairs(events) do
			if name == "guide_step" then
				for step = 1, 4 do
					Funnel.log(p1, name, { step = step })
				end
			else
				Funnel.log(p1, name, { round = round })
			end
		end
	end
	local entries = Funnel.getEvents(p1)
	for _, name in ipairs(events) do
		if name == "guide_step" then
			eq(eventCount(entries, name), 4, "guide_step once per step")
			for step = 1, 4 do
				eq(eventCount(entries, name, step), 1, "guide_step " .. step .. " once")
			end
		else
			eq(eventCount(entries, name), 1, name .. " recorded exactly once")
		end
	end
	check(Funnel.hasLogged(p1, "join"), "hasLogged join")
	check(Funnel.hasLogged(p1, "guide_step", 3), "hasLogged guide_step 3")
	check(Funnel.hasLogged(p1, "first_rebirth", 1), "hasLogged ignores the step for non-step events")
	check(not Funnel.hasLogged(p2, "join"), "other player has no events yet")
	eq(#Funnel.getEvents(p2), 0, "other player has its own table")
	Funnel.log(p2, "join", {})
	eq(eventCount(Funnel.getEvents(p2), "join"), 1, "p2 join recorded")
	eq(eventCount(entries, "join"), 1, "p1 table unaffected by p2")
	-- Invalid input is ignored and never throws.
	eq(Funnel.log(nil, "join", {}), false, "nil player ignored")
	eq(Funnel.log(p1, "not_an_event", {}), false, "unknown event ignored")
	eq(Funnel.log(p2, "not_an_event", {}), false, "unknown event ignored for p2")
	Funnel.clearPlayer(p1)
	Funnel.clearPlayer(p2)
end)

test("funnel: session_end carries a session time and bad data is dropped", function()
	Funnel.clearPlayer({ UserId = 3, Name = "P3" })
	local p = { UserId = 3, Name = "P3" }
	Funnel.log(p, "join", {})
	check(Funnel.log(p, "session_end", {}), "session_end recorded")
	local entries = Funnel.getEvents(p)
	eq(#entries, 2, "join and session_end")
	local last = entries[#entries]
	check(last.event == "session_end", "last entry is session_end")
	check(type(last.data.sessionTime) == "number" and last.data.sessionTime >= 0, "sessionTime is a number >= 0")
	eq(Funnel.log(p, "session_end", {}), false, "session_end does not repeat")
	Funnel.clearPlayer(p)
	local q = { UserId = 4, Name = "P4" }
	Funnel.log(q, "first_pull", { bad = 0 / 0, inf = math.huge, tableValue = { 1 }, packId = "p1", ok = true })
	local entry = Funnel.getEvents(q)[1]
	eq(entry.data.bad, nil, "NaN dropped")
	eq(entry.data.inf, nil, "infinity dropped")
	eq(entry.data.tableValue, nil, "nested table dropped")
	eq(entry.data.packId, "p1", "string kept")
	eq(entry.data.ok, true, "boolean kept")
	Funnel.clearPlayer(q)
end)

test("funnel: the per-player table is capped", function()
	local oldCap = Funnel.MaxEntries
	local p = { UserId = 5, Name = "P5" }
	Funnel.MaxEntries = 3
	Funnel.clearPlayer(p)
	Funnel.log(p, "join", {})
	for step = 1, 4 do
		Funnel.log(p, "guide_step", { step = step })
	end
	local entries = Funnel.getEvents(p)
	eq(#entries, 3, "table capped at MaxEntries")
	eq(entries[1].event, "guide_step", "oldest kept is guide_step 2")
	eq(entries[1].data.step, 2, "first kept step")
	eq(entries[3].data.step, 4, "last kept step")
	Funnel.MaxEntries = oldCap
	Funnel.clearPlayer(p)
end)

test("funnel: events fire from the real code paths and no web calls exist", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	for _, needle in ipairs({
		'Funnel.log(player, "join"',
		'Funnel.log(player, "first_rebirth"',
		'Funnel.log(player, "session_end"',
		'Funnel.log(player, "guide_step"',
		'Funnel.log(player, "guide_done"',
		"Funnel.clearPlayer(player)",
	}) do
		contains(gs, needle, "GameServer funnel wiring")
	end
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	for _, needle in ipairs({
		'Funnel.log(player, "first_pull"',
		'Funnel.log(player, "first_unit_placed"',
		'Funnel.log(player, "first_hatch"',
		'advanceGuide(player, "hatch")',
	}) do
		contains(hs, needle, "HatchServer funnel/guide wiring")
	end
	local funnel = readExtracted("ReplicatedStorage.Funnel.luau")
	for _, banned in ipairs({ "HttpService", "https://", "http://", "requestAsync", "GetAsync", "PostAsync" }) do
		check(string.find(funnel, banned, 1, true) == nil, "Funnel has no web call: " .. banned)
	end
	contains(funnel, "function Funnel.log(player: any, event: string, data: FunnelData?): boolean", "one log function")
end)

test("funnel: exportLines gives JSON Lines with event and player id", function()
	local p = { UserId = 77, Name = "LineTest" }
	Funnel.clearPlayer(p)
	Funnel.log(p, "join", {})
	Funnel.log(p, "first_pull", { packId = "p1" })
	local lines = Funnel.exportLines()
	check(#lines >= 2, "at least two exported lines")
	local foundJoin, foundPull = false, false
	for _, line in ipairs(lines) do
		check(string.sub(line, 1, 6) == '{"at":', "line starts like a JSON object: " .. string.sub(line, 1, 24))
		if string.find(line, '"event":"join"', 1, true) and string.find(line, '"userId":77', 1, true) then
			foundJoin = true
		end
		if string.find(line, '"event":"first_pull"', 1, true) and string.find(line, '"packId":"p1"', 1, true) then
			foundPull = true
		end
	end
	check(foundJoin, "join line exported")
	check(foundPull, "first_pull line exported")
	Funnel.clearPlayer(p)
end)

-- ===== Place wiring =====
test("place: new modules, remote, client script and version 0.42.0 are in Place1.rbxl", function()
	local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local rs = place:FindFirstChild("ReplicatedStorage")
	check(rs ~= nil, "ReplicatedStorage exists")
	local logic = rs:FindFirstChild("FirstHelpLogic")
	check(logic ~= nil and logic.ClassName == "ModuleScript", "FirstHelpLogic ModuleScript")
	contains(logic.Source, "FirstHelpLogic.goalInfo", "placed FirstHelpLogic has goalInfo")
	local funnel = rs:FindFirstChild("Funnel")
	check(funnel ~= nil and funnel.ClassName == "ModuleScript", "Funnel ModuleScript")
	local remotes = rs:FindFirstChild("Remotes")
	local guideAction = remotes and remotes:FindFirstChild("GuideAction")
	check(guideAction ~= nil and guideAction.ClassName == "RemoteEvent", "GuideAction RemoteEvent")
	local sp = place:FindFirstChild("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
	local client = sp:FindFirstChild("FirstHelpClient")
	check(client ~= nil and client.ClassName == "LocalScript", "FirstHelpClient LocalScript")
	local hud = place:FindFirstChild("StarterGui"):FindFirstChild("Hud"):FindFirstChild("HudClient")
	contains(hud.Source, "GoalCard", "placed HudClient has GoalCard")
	contains(rs:FindFirstChild("GameConfig").Source, 'GameConfig.Version = "0.125.0"', "place GameConfig version")
	contains(rs:FindFirstChild("SaveLogic").Source, '"guided"', "place SaveLogic has Guided")
	contains(rs:FindFirstChild("NetGuard").Source, "GuideAction", "place NetGuard has GuideAction")
	contains(rs:FindFirstChild("NetGuard").Source, "PackPanelClosed", "place NetGuard has PackPanelClosed")
	contains(rs:FindFirstChild("GameConfig").Source, "FirstPackHatch", "place GameConfig has FirstPackHatch")
end)

-- ===== 0.113.0 First Minute stages 3, 4 and 5 =====
test("first minute 0.113.0 stage 3: land ring, clips, audio and label fire at the landing", function()
	local hc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(hc, 'vfx.play("hatch_burst_v81"', "burst stays at the hatch anchor")
	check(string.find(hc, 'vfx.play("hatch_land_ring_v81"', 1, true) == nil, "HatchClient no longer fires the ring 0.7 s early")

	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "local function hatchLandingCue(actor, clipName)", "landing cue helper")
	contains(hs, 'if not actor or clipName ~= "hatch_land_v81" then', "landing cue waits for hatch_land")
	contains(hs, 'vfxCue(player, { effect = "hatch_land_ring_v81", position = feet })', "ring at the unit feet")
	contains(hs, 'audioCue(player, "whoosh", feet)', "whoosh at landing")
	contains(hs, 'audioCue(player, "pack_land", feet)', "pack_land at landing")
	contains(hs, 'text = "FIRST HATCH +$" .. formatCoins(income) .. "/s"', "first hatch label text")
	contains(hs, "seconds = GameConfig.FirstHatchNoticeSeconds or 2.5", "label holds about 2.5 s")
	contains(hs, "fade = true", "label fades out")
	contains(hs, "hatchLandingCue(actor, advanced)", "landing cue runs when the chain advances")
	local landAt = string.find(hs, "hatchLandingCue(actor, advanced)", 1, true)
	local advanceAt = string.find(hs, "AnimationPlayer:advanceChain(records, actor.hatchState)", 1, true)
	check(landAt ~= nil and advanceAt ~= nil and landAt > advanceAt, "landing cue is tied to the pop -> land advance")
	contains(hs, "actor.firstPackHatch = hatch.firstPack == true", "first-pack landing flag")
	contains(hs, "hatch.firstPack == true", "first-pack hatch celebrates even when Common")
	contains(hs, "actor.pendingCelebrate = true", "celebrate plays after the hatch chain")
	contains(hs, 'AnimCatalog.unitClipFor("celebrate", false, false)', "celebrate clip lookup")

	local anims = readExtracted("ServerStorage.AnimCatalog.luau")
	contains(anims, "89410383494932", "hatch pop clip asset")
	contains(anims, "131641605717217", "hatch land clip asset")
	contains(anims, "130724089273505", "celebrate clip asset")
	local audio = readExtracted("ReplicatedStorage.AudioLogic.luau")
	contains(audio, "114293279859922", "whoosh asset")
	contains(audio, "80925751424332", "pack_land asset")
	local cfg = readExtracted("ReplicatedStorage.GameConfig.luau")
	contains(cfg, "GameConfig.FirstHatchNoticeSeconds = 2.5", "notice hold in config")
end)

test("first minute 0.113.0 stage 4: carry slow starts only after the first unit", function()
	local cfg = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	}))
	eq(cfg.CarrySlowMinUnits, 1, "carry slow starts at one unit")
	eq(cfg.CarrySlowPercent, 20, "carry slow value unchanged")
	eq(modules.GameLogic.carrySlowPercent({}), 0, "no units: no carry slow")
	eq(modules.GameLogic.carrySlowPercent({ upgrades = { Grip = 0 } }), 0, "no units and no Grip: no carry slow")
	local one = { units = { { uid = 1, cardId = "p1-01", rank = 1 } }, upgrades = { Grip = 0 } }
	eq(modules.GameLogic.carrySlowPercent(one), 20, "first unit restores 20% carry slow")
	eq(modules.GameLogic.carrySlowPercent({ units = one.units, upgrades = { Grip = 1 } }), 15, "Grip still removes 5%")
	eq(modules.GameLogic.carrySlowPercent({ units = one.units, upgrades = { Grip = 4 } }), 0, "Grip 4 still clears it")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "speed = speed * (1 - GameLogic.carrySlowPercent(data) / 100)", "server still applies carry slow")
end)

test("first minute 0.113.0 stage 5: pack panel income and income-rise notice use live state", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, '"PackIncomeNow"', "pack panel income label")
	contains(hud, '"Income now +$" .. formatRate(liveIncome) .. "/s"', "income now text reads live income")
	contains(hud, "local liveIncome = tonumber(st.incomePerSecond) or GameLogic.incomePerSecond(st)", "live income source")
	check(string.find(hud, "Income now +$34/s", 1, true) == nil, "income number is not hard-coded")
	contains(hud, "elseif kind == \"pack\" then", "pack panel signature")
	contains(hud, "return tostring(tonumber(st.incomePerSecond) or 0)", "pack panel refreshes when income changes")
	contains(hud, "local lastCoins, lastSpeed, lastIncome = nil, nil, nil", "tracks last income")
	contains(hud, "if lastIncome and totalIncome > lastIncome + 0.0001 then", "income rise guard")
	contains(hud, 'toast("+$" .. formatRate(totalIncome - lastIncome) .. "/s")', "income rise toast")
	contains(hud, 'if type(payload) == "table" and type(payload.text) == "string" then', "notice path accepts timed fade payload")
	contains(hud, "toast(payload.text, payload.seconds, payload.fade == true)", "notice path forwards hold and fade")
	contains(hud, "toast = function(text, seconds, fadeOut)", "toast supports fade out")
	contains(hud, "TweenService:Create(toastLabel, ti, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()", "toast fades out")
end)


-- ===== 0.113.0 Guardian Chase stages 1 to 5 =====
test("guardian chase 0.113.0: guide step 1 wording and phone fit", function()
	local step1 = FirstHelpLogic.Steps[1]
	eq(step1.id, "take", "step 1 id unchanged")
	eq(step1.action, "take", "step 1 action unchanged")
	eq(step1.text, "Take a free pack from a stand.", "step 1 exact 0.121.0 wording")
	check(#step1.text <= 40, "step 1 fits the guide text length")
	eq(#FirstHelpLogic.Steps, 3, "guide stays three steps")
	eq(FirstHelpLogic.GuideCount, 3, "guide count stays three")
	eq(FirstHelpLogic.Texts.GuideTitle, "First steps", "guide title unchanged")
	local cfg = modules.GameConfig
	eq(cfg.GuardianWakeSeconds, 1.5, "stand-pack wake 1.5 s")
	eq(cfg.GuardianCardWakeSeconds, 0.5, "buried-card wake 0.5 s")
	eq(cfg.GuardianEscapeCoins, 10, "escape reward 10 coins")
	eq(cfg.GuardianCatchHoldSeconds, 0.6, "catch hold 0.6 s")
	eq(cfg.GuardianChaseRingSeconds, 1.5, "ring pulse 1.5 s")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	check(string.find(gs, "The guardian wakes when you take a pack. SPRINT to the Safe Zone!", 1, true) == nil, "first-pack warning removed (0.121.0 calm first pack)")
	contains(gs, 'notify(player, "Caught! Pack back on its stand.")', "honest pack catch copy")
	contains(gs, "guardianEscaped[player] == true and hrp.Position.Z >= GameConfig.SafeZoneZ", "escape reward paid at Z 380")
	contains(gs, "task.wait(hold)", "0.6 s hold before respawn")
end)

-- ===== 0.113.0 Steal stages 1 and 2 =====
test("steal 0.113.0 stage 1: arrow points at a stand pack, guide-end toast and buried-card copy", function()
	local helpClient = readExtracted("StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau")
	contains(helpClient, "local function nearestStandPackPosition()", "stand pack arrow target helper exists")
	contains(helpClient, 'FindFirstChild("PackPedestals")', "arrow reads the stand PackPedestals folder")
	contains(helpClient, "target = nearestStandPackPosition()", "step 1 arrow uses the stand pack target")
	check(string.find(helpClient, "nearestBuriedCardPosition", 1, true) == nil, "step 1 arrow does not point at buried cards")
	contains(helpClient, "target = ownPlotPadPosition()", "step 2 arrow still points at the plot pad")
	eq(FirstHelpLogic.Texts.GuideDoneToast, "You can steal a buried card too! Hold PULL, then SPRINT to the Safe Zone.", "exact guide-end toast")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "notify(player, FirstHelpLogic.Texts.GuideDoneToast)", "guide completion shows the toast")
	contains(gs, "notify(player, \"You took the \" .. pack.name .. \". Take it to your plot pad!\")", "take pack copy sends the player to the plot pad")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "SPRINT to your plot pad!", "pull completion copy sends the player to the plot pad")
	local hc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(hc, "Hold Pull to steal a buried card.", "touch hint names the buried card")
	contains(hc, "to steal a buried card.\"", "desktop hint names the buried card")
	check(string.find(hc, "steal this pack", 1, true) == nil, "old touch hint copy is gone")
end)

test("steal 0.113.0 stage 2: pull 2.0 s, stolen-card hatch 4 s and real-seconds banner data", function()
	eq(HatchMath.PullSeconds, 2.0, "pull time 2.0 s")
	check(not HatchMath.isPullComplete(HatchMath.advancePull(0, 1.99, true)), "1.99 s is not a full pull")
	eq(HatchMath.advancePull(0, 2.0, true), 1, "2.0 s fills the pull ring")
	eq(HatchMath.IncubateSeconds, 4, "stolen-card hatch 4 s")
	local t0 = 50
	check(not HatchMath.isHatchDone(t0, t0 + 3.99), "not done at 3.99 s")
	check(HatchMath.isHatchDone(t0, t0 + 4), "done at 4 s")
	check(HatchMath.isRipping(t0, t0 + 2.4) and not HatchMath.isRipping(t0, t0 + 2.39), "rip starts at 2.4 s")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, 'feelCue(player, "hatch_start", { position = anchor.Position, name = card.name, seconds = hatchSeconds })', "banner gets the real hatch seconds")
	contains(hs, 'placed! Hatching in " .. hatchSeconds .. " seconds."', "placed card notice shows the real seconds")
end)

-- ===== Summary =====
local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
