--!strict
-- first2minv115_tests.luau: 0.121.0 First 30 seconds stages 1 and 2.
-- Checks the calm free first pack, the corrected pad toast, the delayed steal toast, guide
-- copy and targets, the Speed "+" button highlight, HUD hiding during the guide, the
-- full-width guide card, 16 px guide / 15 px toast text, the goal/toast no-overlap rule and
-- the deferred slow-mode hint. Loads extracted/ (the placed copies) and layout/.
-- Run from devtools/:  lune run tests/first2minv115_tests.luau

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
local GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({ Color3 = color3 }))
modules.GameConfig = GameConfig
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
modules.SaveLogic =
	loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
local FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({ game = serviceStub, require = sharedRequire, Color3 = color3 })
)
local GuiTheme = loadModule(OUT_DIR .. "ReplicatedStorage.GuiTheme.luau", sandbox({ Color3 = color3 }))
local GuiLayout = loadModule("layout/ReplicatedStorage.GuiLayout.luau", sandbox({}))
local GameLogic = modules.GameLogic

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

local function countOf(haystack, needle)
	local count = 0
	local at = 1
	while true do
		local hit = string.find(haystack, needle, at, true)
		if hit == nil then
			return count
		end
		count += 1
		at = hit + #needle
	end
end

-- ===== Version and copy =====
test("v115 config and guide copy", function()
	eq(GameConfig.Version, "0.125.0", "version")
	eq(FirstHelpLogic.Steps[1].text, "Take a free pack from a stand.", "step 1 copy")
	eq(FirstHelpLogic.Steps[2].text, "Take the cards to your plot pad and tap the ground there.", "step 2 copy")
	eq(FirstHelpLogic.Steps[3].text, "Tap + to open the Speed panel. Train on your plot treadmill.", "step 3 copy")
	eq(FirstHelpLogic.StepTargets.take, "PackPedestal", "step 1 target")
	eq(FirstHelpLogic.StepTargets.hatch, "PlotPad", "step 2 target")
	eq(FirstHelpLogic.StepTargets.speed, "SpeedPlus", "step 3 target")
	eq(FirstHelpLogic.targetForStep(1), "PackPedestal", "targetForStep 1")
	eq(FirstHelpLogic.targetForStep(2), "PlotPad", "targetForStep 2")
	eq(FirstHelpLogic.targetForStep(3), "SpeedPlus", "targetForStep 3")
	check(FirstHelpLogic.GuideDoneToastDelay >= 3.5, "steal toast wait covers the 3.5 s purchase toast")
	eq(FirstHelpLogic.GuideDoneToastDelay, 3.6, "steal toast delay")
	-- Hard limits: balance numbers stayed as they are.
	local treadmill = GameConfig.Treadmill
	eq(treadmill.EarlyCosts[1], 70, "first Speed cost stays 70")
	near(treadmill.GainBase + treadmill.GainLinear + treadmill.GainQuad, 31, 1e-9, "first Speed gain stays +31")
	eq(GameConfig.GuardianWakeSeconds, 1.5, "stand wake stays 1.5 s")
	eq(GameConfig.GuardianSpeed, 12, "stand chase speed stays 12")
	eq(GameConfig.GuardianCardWakeSeconds, 0.5, "card wake stays 0.5 s")
	eq(GameConfig.GuardianCardSpeed, 19.5, "card chase speed stays 19.5")
end)

-- ===== Stage 1: calm free first pack =====
test("stage 1: free first pack is calm (no guardian sound, wake or red banner)", function()
	check(GameLogic.isFreeFirstPack({ packsOpened = 0, carried = {} }), "fresh save is the free first pack")
	check(GameLogic.isFreeFirstPack({}), "empty save is the free first pack")
	check(not GameLogic.isFreeFirstPack({ packsOpened = 1, carried = {} }), "after a secured pack it is not")
	check(not GameLogic.isFreeFirstPack({ packsOpened = 0, carried = { "p1" } }), "with a carried pack it is not")
	check(not GameLogic.isFreeFirstPack(nil), "nil data is not free")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local freeFirstPack = GameLogic.isFreeFirstPack(data)", "takePack checks free first pack")
	contains(gs, "if not freeFirstPack then\n\t\tguardianOnTake(pack.zone, player, packId)\n\tend", "guardian wake skipped")
	absent(gs, "firstPackWarned", "old first-pack warning table gone")
	absent(gs, "The guardian wakes when you take a pack", "old first-pack warning toast gone")
	absent(gs, "Pack secured! Click the ground on your own plot to open it.", "old mouse-only pad toast gone")
	absent(gs, "notify(player, FirstHelpLogic.Texts.GuideDoneToast)\n\t\treturn true", "steal toast is not sent instantly")
	contains(gs, "task.delay(FirstHelpLogic.GuideDoneToastDelay or 3.6, function()", "steal toast delayed")
	eq(countOf(gs, 'audioCueAll("guardian_alarm"'), 2, "alarm stays on the non-free stand pack and card take only")
end)

test("stage 1: pad toast says hatch pad and step 3 highlights Speed + instead of the floor arrow", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'notify(player, "Pack secured! Step on your hatch pad to open it.")', "corrected pad toast")
	local helpClient = readExtracted("StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau")
	contains(helpClient, "local targetKind = FirstHelpLogic.targetForStep(currentStep)", "arrow uses step target")
	contains(helpClient, 'if targetKind == "SpeedPlus" then\n\t\tarrow.Visible = false\n\t\treturn', "step 3 hides world arrow")
	contains(helpClient, "FONT_BODY_BOLD,\n\tFH.GuideTextSize,", "guide text uses 16 px design size")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'speedGuideGlow.Name = "SpeedGuideGlow"', "Speed + glow frame")
	contains(hud, "speedGuideGlow.Parent = speedChip", "glow sits on the Speed chip")
	contains(hud, "setSpeedGuideGlow(guideStep == 3)", "glow only on step 3")
	contains(hud, "speedGuideGlow.Visible = on == true", "glow toggles visibility")
end)

-- ===== Stage 2: clear the stage for the guide =====
test("stage 2: HUD action grid and utility buttons hide during guide and return after", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local function updateGuideHud()", "guide HUD updater")
	contains(hud, 'local guideStep = tonumber(player:GetAttribute("GuideStep")) or 0', "reads GuideStep")
	contains(hud, "local guideOn = guideStep > 0", "guide on while steps show")
	contains(hud, "actions.Visible = not guideOn", "8 action buttons hidden")
	contains(hud, "slowRow.Visible = (not guideOn) and HUD_FEATURES.SlowMode == true", "Slow mode row hidden and restored")
	contains(hud, "trailsButton.Visible = not guideOn", "Trails button hidden and restored")
	contains(hud, "summonButton.Visible = not guideOn", "Summon button hidden and restored")
	contains(hud, "friendRow.Visible = (not guideOn) and HUD_FEATURES.FriendBoost == true", "hidden friend row")
	contains(hud, "x2Button.Visible = (not guideOn) and HUD_FEATURES.X2Boost == true", "hidden x2 button")
	contains(hud, 'player:GetAttributeChangedSignal("GuideStep"):Connect(updateGuideStageUi)', "relayouts when guide changes")
	contains(hud, "updateGoalCard()\nupdateGuideHud()", "initial HUD state applied")
end)

test("stage 2: guide card full width under top bar, 16 px guide, 15 px toast, 320 phone readable", function()
	local FH = GuiTheme.FirstHelp
	local D = GuiTheme.Design
	eq(FH.GuideWidth, 366, "guide full design width")
	eq(FH.GuideHeight, 100, "guide height")
	eq(FH.GuideTextSize, 16, "guide design text size")
	eq(FH.ToastTextSize, 15, "toast design text size")
	eq(D.ToastSeconds, 3.5, "purchase toast duration")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local TOAST_HEIGHT = math.max(D.ToastHeight, 48)", "toast box tall enough for 15 px two lines")
	contains(hud, "local TOAST_TEXT_SIZE = FH.ToastTextSize or 15", "HUD reads toast text size")
	contains(hud, "TOAST_TEXT_SIZE,\n\t\tTOAST_TEXT_SIZE,", "toast fit keeps 15 px")
	-- 320 x 568 phone: guide text is at least 13 actual px and the card is full content width.
	local s = GuiTheme.fitScale(320, 568)
	check(FH.GuideTextSize * s >= GuiLayout.MIN_TEXT - 1e-6, "guide text at least 13 px on 320 phone")
	local r = GuiLayout.guideCardRect(320, 568, FH.GuideWidth, FH.GuideHeight, s, FH.GuideY)
	near(r.w, 320 - 24 * s, 1e-6, "guide card full content width on 320 phone")
	near(r.x, 12 * s, 1e-6, "guide card 12 px side margin on 320 phone")
	check(r.y >= GuiLayout.TOP_BAR, "guide card under the top bar")
	-- Guide text area holds two lines of 16 px text with the skip button beside it.
	check(FH.GuideTextHeight >= 16 * 2 * 1.15, "guide text box fits two 16 px lines")
end)

test("stage 2: goal card and toast never overlap; guide and toast do not overlap", function()
	local FH = GuiTheme.FirstHelp
	local D = GuiTheme.Design
	local goal = { x = 12, y = 270, w = 366, h = 62 }
	local toast = { x = 12, y = 260, w = 366, h = 48 }
	local moved = GuiLayout.keepClearOfGoal(goal, toast, 6, 36)
	check(not GuiLayout.overlaps(goal, moved), "moved toast clears the goal card")
	check(moved.y + moved.h <= goal.y - 6 + 1e-6, "moved toast sits above the goal card")
	local clear = { x = 12, y = 600, w = 366, h = 48 }
	local same = GuiLayout.keepClearOfGoal(goal, clear, 6, 36)
	eq(same.y, clear.y, "a clear toast does not move")
	for _, vp in ipairs({
		{ name = "390x844", w = 390, h = 844 },
		{ name = "320x568", w = 320, h = 568 },
		{ name = "640x360", w = 640, h = 360 },
		{ name = "844x390", w = 844, h = 390 },
		{ name = "1024x768", w = 1024, h = 768 },
	}) do
		local s = GuiTheme.fitScale(vp.w, vp.h)
		local guideRect = GuiLayout.guideCardRect(vp.w, vp.h, FH.GuideWidth, FH.GuideHeight, s, FH.GuideY)
		local toastW = math.min(D.ToastWidth, vp.w / s - D.Margin * 2)
		local under = GuiLayout.toastUnderGuide(guideRect, vp.w, vp.h, toastW, 48, s, 8 * s)
		check(not GuiLayout.overlaps(guideRect, under), vp.name .. ": guide and toast do not overlap")
		check(under.y >= guideRect.y + guideRect.h - 1e-6, vp.name .. ": toast under guide")
		check(GuiLayout.contains({ x = 0, y = 0, w = vp.w, h = vp.h }, under, 1e-6), vp.name .. ": toast on screen")
		local goalRect = GuiLayout.goalCardRect(vp.w, vp.h, 366, GuiTheme.FirstHelp.GoalHeight, s)
		local above = GuiLayout.toastAbovePull(vp.w, vp.h, toastW, 48, s)
		check(not GuiLayout.overlaps(goalRect, above), vp.name .. ": goal card and toast do not overlap")
	end
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local guideRect = GuiLayout.guideCardRect(vw, vh, FH.GuideWidth, FH.GuideHeight, hudScale, FH.GuideY)", "HUD uses guide rect")
	contains(hud, "toastRect = GuiLayout.toastUnderGuide(guideRect, vw, vh, toastW, TOAST_HEIGHT, hudScale, 8 * hudScale)", "HUD puts toast under guide")
	contains(hud, "toastRect = GuiLayout.toastAbovePull(vw, vh, toastW, TOAST_HEIGHT, hudScale)", "HUD toast above pull after guide")
end)

test("stage 2: slow-mode hint waits until after the guide", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "if (tonumber(player:GetAttribute(\"GuideStep\")) or 0) > 0 then\n\t\thideSlowHint()\n\tend", "hides slow hint while guide runs")
	contains(hud, "if (tonumber(player:GetAttribute(\"GuideStep\")) or 0) == 0 and PerfLogic.feedHint(perfHint, fps, slowMode) then", "defers auto slow hint until after guide")
	local slow = readExtracted("StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")
	contains(slow, "disabledEmitters", "slow mode stays graphics-only")
	absent(slow, "MoveTo", "slow mode never moves the player")
	local gc = readExtracted("ReplicatedStorage.GameConfig.luau")
	contains(gc, "GameConfig.WalkSpeed = 16", "walk speed unchanged")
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
