--!strict
-- firstsessionv125_tests.luau: 0.125.0 Fresh session stage 3 and the two leftover strings.
-- Stage 3a: the TRY A STEAL popup hides the touch PULL and TRAIN buttons while it is up.
-- Stage 3b: the auto SLOW MODE hint hides the goal card while it is visible.
-- Stage 3c: the pull toast and the two open-pack errors point at the player's plot pad.
-- Run from devtools/:  lune run tests/firstsessionv125_tests.luau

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
	local _, n = string.gsub(haystack, needle, "")
	return n
end

-- ===== Version and exact copy =====
test("v125 version and the three changed strings", function()
	eq(GameConfig.Version, "0.125.0", "version")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, 'card.name .. " (" .. card.rarity .. ")! SPRINT to your plot pad!"', "pull toast plot pad")
	absent(hs, "SPRINT to the Safe Zone and place it.", "old pull toast gone")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	eq(countOf(gs, 'return false, "Stand on your plot pad to open the pack."'), 2, "two open-pack errors on plot pad")
	absent(gs, "Stand in the Safe Zone to open the pack.", "old open-pack error gone")
end)

test("v125 strings that must stay alone are unchanged", function()
	local feel = readExtracted("ReplicatedStorage.FeelLogic.luau")
	contains(feel, 'banner = "RUN TO THE SAFE ZONE!"', "chase banner unchanged")
	local helpLogic = readExtracted("ReplicatedStorage.FirstHelpLogic.luau")
	contains(helpLogic, 'GoalHatchDetail = "Steal a buried card, then SPRINT to the Safe Zone."', "goal hatch detail unchanged")
	contains(
		helpLogic,
		'GuideDoneToast = "You can steal a buried card too! Hold PULL, then SPRINT to the Safe Zone."',
		"guide-end toast unchanged"
	)
	eq(FirstHelpLogic.Texts.GoalHatchDetail, "Steal a buried card, then SPRINT to the Safe Zone.", "goal detail value")
	eq(
		FirstHelpLogic.Texts.GuideDoneToast,
		"You can steal a buried card too! Hold PULL, then SPRINT to the Safe Zone.",
		"guide-end toast value"
	)
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(
		hud,
		"Every pack is free. Take a pack from a zone stand, carry it to the Safe Zone, then open it there.",
		"SHOP note unchanged"
	)
	contains(
		hud,
		"Carry a pack or a stolen card into the Safe Zone to keep it. In the Safe Zone, tap the ground to open a pack or place a card.",
		"INV note unchanged"
	)
end)

-- ===== Stage 3a: offer hides touch PULL and TRAIN =====
test("v125 steal offer visibility helper: one rule for the card and both touch buttons", function()
	eq(FirstHelpLogic.stealOfferShowing(true, 0), true, "offer up, guide off")
	eq(FirstHelpLogic.stealOfferShowing(true, nil), true, "offer up, no guide step")
	eq(FirstHelpLogic.stealOfferShowing(true, 1), false, "offer never shows over the guide")
	eq(FirstHelpLogic.stealOfferShowing(true, 3), false, "offer hidden during guide step 3")
	eq(FirstHelpLogic.stealOfferShowing(false, 0), false, "offer off")
	eq(FirstHelpLogic.stealOfferShowing(nil, 0), false, "no offer attribute")
	eq(FirstHelpLogic.stealOfferShowing("true", 0), false, "non-boolean attribute is not an offer")
end)

test("v125 offer hides PULL and TRAIN through the existing Visible path and they return", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(
		hud,
		'local showOffer = FirstHelpLogic.stealOfferShowing(player:GetAttribute("StealOffer"), guideStep)',
		"HUD offer card uses the shared rule"
	)
	contains(hud, "offerCard.Visible = showOffer", "offer card keeps the Visible path")
	local hc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(
		hc,
		'local offerUp = FirstHelpLogic.stealOfferShowing(player:GetAttribute("StealOffer"), player:GetAttribute("GuideStep"))',
		"HatchClient reads the shared offer rule"
	)
	contains(
		hc,
		"local showButton = isTouchDevice and alive and not carrying and not offerUp and (nearCard or holding or progress > 0)",
		"PULL hides while the offer is up"
	)
	contains(hc, "stealButton.Visible = showButton", "PULL returns from the same live rule")
	local tc = readExtracted("StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
	contains(tc, 'local FirstHelpLogic = require(ReplicatedStorage:WaitForChild("FirstHelpLogic"))', "TreadmillClient loads the rule")
	contains(
		tc,
		'local offerUp = FirstHelpLogic.stealOfferShowing(player:GetAttribute("StealOffer"), player:GetAttribute("GuideStep"))',
		"TreadmillClient reads the shared offer rule"
	)
	contains(tc, "local showTrain = isTouchDevice and standing and not offerUp", "TRAIN hides while the offer is up")
	contains(tc, "trainButton.Visible = showTrain", "TRAIN returns from the same live rule")
	-- Later and accept both clear StealOffer on the server, so both buttons return after either tap.
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "StealOfferAction.OnServerEvent:Connect", "server handles the offer action")
	contains(gs, 'if action == "later" then', "Later handler present")
	contains(gs, 'elseif action == "accept" then', "Go handler present")
	contains(gs, 'st.dismissed = true\n\t\t\tplayer:SetAttribute("StealOffer", nil)', "Later clears the offer attribute")
	contains(gs, 'st.active = true\n\t\t\tplayer:SetAttribute("StealOffer", nil)', "Go clears the offer attribute")
	contains(hud, 'StealOfferAction:FireServer("later")', "Later button still fires later")
	contains(hud, 'StealOfferAction:FireServer("accept")', "Go button still fires accept")
end)

-- ===== Stage 3b: slow-mode hint hides the goal card =====
test("v125 slow-mode hint hides the goal card and restores it from the same goal source", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(
		hud,
		"local showGoal = lastGoal.visible == true and guideStep == 0 and not promptUp and not offerUp and not slowHintOpen",
		"goal card yields to the slow hint"
	)
	contains(
		hud,
		"local function hideSlowHint()\n\tlocal wasOpen = slowHintOpen\n\tslowHint.Visible = false\n\tslowHintOpen = false\n\tif wasOpen then\n\t\tupdateGoalCard()\n\tend\nend",
		"hide resets the flag and restores the goal card"
	)
	contains(
		hud,
		"slowHint.Visible = true\n\t\t\tslowHintOpen = true\n\t\t\tupdateGoalCard()",
		"show hides the goal card at once"
	)
	-- Same goal source as before: no new text, no new state table, no save field.
	contains(
		hud,
		'lastGoal = FirstHelpLogic.goalInfo(state, currentPlayerZ(), player:GetAttribute("CarryingCardId") or "")',
		"goal text still comes from FirstHelpLogic.goalInfo"
	)
	contains(hud, "carryGoalClock < 0.1", "goal card still refreshes at most 10 times a second")
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	contains(save, "SaveLogic.SaveVersion = 3", "save schema stays v3")
	absent(save, "slowHint", "no slow hint save field")
	absent(hud, "SlowHintSeen", "no new slow hint state")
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

test("v125 fit proof at 375 and 390 for the pull toast and the open-pack error", function()
	-- Toast box: min(366, vw - 24) - 32 = 334 x 40 at 15 px, body 0.52.
	local errorText = "Stand on your plot pad to open the pack."
	for _, vp in ipairs({ { 375, 667 }, { 390, 844 } }) do
		local fitsError, keepsError, scale = fitProof(vp[1], vp[2], errorText, 334, 40, 15, 0.52)
		check(fitsError and keepsError, "open-pack error fits at " .. vp[1] .. " (scale " .. tostring(scale) .. ")")
		local longest = ""
		for _, card in ipairs(modules.CardData.cards) do
			local toast = card.name .. " (" .. card.rarity .. ")! SPRINT to your plot pad!"
			if #toast > #longest then
				longest = toast
			end
			local fitsToast, keepsToast = fitProof(vp[1], vp[2], toast, 334, 40, 15, 0.52)
			check(fitsToast and keepsToast, "pull toast fits at " .. vp[1] .. ": " .. toast)
		end
		check(#longest > 0, "checked at least one pull toast at " .. vp[1])
	end
end)

-- ===== No balance, price, timing, odds, save or part change =====
test("v125 no price, income, timing, odds, save or part change", function()
	local apply = fs.readFile("firstsessionv125/apply_firstsession_v125.luau")
	contains(apply, '{ path = { "ReplicatedStorage", "GameConfig" }', "writes GameConfig")
	contains(apply, '{ path = { "ReplicatedStorage", "FirstHelpLogic" }', "writes FirstHelpLogic")
	contains(apply, '{ path = { "StarterGui", "Hud", "HudClient" }', "writes HudClient")
	contains(apply, 'path = { "StarterPlayer", "StarterPlayerScripts", "HatchClient" }', "writes HatchClient")
	contains(apply, 'path = { "StarterPlayer", "StarterPlayerScripts", "TreadmillClient" }', "writes TreadmillClient")
	contains(apply, '{ path = { "ServerScriptService", "HatchServer" }', "writes HatchServer")
	contains(apply, '{ path = { "ServerScriptService", "GameServer" }', "writes GameServer")
	absent(apply, '"GameLogic"', "never writes GameLogic")
	absent(apply, '"SaveLogic"', "never writes SaveLogic")
	absent(apply, "Instance.new", "adds no instance")
	absent(apply, "Destroy(", "removes no instance")
	-- GameConfig differs from the 0.124.0 copy only by the version line.
	local oldConfig = fs.readFile("firstsessionv124/ReplicatedStorage.GameConfig.luau")
	local newConfig = fs.readFile("firstsessionv125/ReplicatedStorage.GameConfig.luau")
	eq(
		string.gsub(oldConfig, 'GameConfig%.Version = "0%.124%.0"', 'GameConfig.Version = "0.125.0"'),
		newConfig,
		"GameConfig changes only the version line"
	)
	eq(GameConfig.RebirthSpeedRequired, 1000, "rebirth Speed requirement")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "rebirth income bonus")
	eq(GameConfig.SafeZoneZ, 380, "Safe Zone line stays Z 380")
	eq(GameConfig.FirstPackHatch.Income, 3, "first pack hatch income")
	eq(GameConfig.FirstPackHatch.Seconds, 4, "first pack hatch seconds")
	eq(GameConfig.Treadmill.CostBase, 120, "treadmill cost base")
	eq(GameConfig.Treadmill.EarlyCosts[1], 70, "first Speed cost")
	eq(GameConfig.Treadmill.GainBase + GameConfig.Treadmill.GainLinear + GameConfig.Treadmill.GainQuad, 31, "first Speed gain")
	eq(#modules.CardData.packs, 6, "six packs")
	eq(#modules.CardData.cards, 55, "55 cards")
	-- No save field added.
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	contains(save, "SaveLogic.SaveVersion = 3", "save schema stays v3")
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
