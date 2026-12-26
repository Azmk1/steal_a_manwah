--!strict
-- v55_tests.luau: 0.55.0 (Roblox v55) first-five-minutes copy fixes and returning-player card.
-- Run from devtools/: lune run tests/v55_tests.luau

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

local function serviceStub()
	return {
		GetService = function()
			return {
				WaitForChild = function(_, name)
					return name
				end,
			}
		end,
	}
end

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
local modules = { GameConfig = GameConfig }
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))

local ReturnLogic = nil
do
	local ok, mod = pcall(function()
		return loadModule(
			OUT_DIR .. "ReplicatedStorage.ReturnLogic.luau",
			sandbox({
				game = serviceStub(),
				require = function(name)
					return modules[name]
				end,
			})
		)
	end)
	if ok then
		ReturnLogic = mod
	end
end
local GuiLayout = loadModule(OUT_DIR .. "ReplicatedStorage.GuiLayout.luau", sandbox({}))
local HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
local CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
-- 0.122.0: FirstHelpLogic reads CardData for the 55-card Collector Rank, so load CardData first.
modules.CardData = CardData
local FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({
		game = serviceStub(),
		require = function(name)
			return modules[name]
		end,
	})
)

local function needReturn()
	check(ReturnLogic ~= nil, "ReturnLogic module exists in ReplicatedStorage")
	return ReturnLogic
end

local function profile(overrides)
	local base = {
		units = {
			{ uid = 1, cardId = "p1-01", rank = 1 },
			{ uid = 2, cardId = "p1-02", rank = 1 },
			{ uid = 3, cardId = "p1-03", rank = 1 },
		},
		cards = {
			["p1-01"] = 2,
			["p1-02"] = 1,
			["p1-03"] = 3,
			["p1-04"] = 1,
			["p1-05"] = 1,
			["p2-01"] = 1,
			["p2-02"] = 1,
		},
		coins = 2450,
		speed = 42,
		rebirths = 0,
		helpers = { tier = 1 },
		upgrades = { Treadmill = 0, Grip = 0, Luck = 0, Shelf = 0 },
	}
	for k, v in pairs(overrides or {}) do
		base[k] = v
	end
	return base
end

-- ===== 1. Return gate, one card and no stacking =====
test("v55 return: shows after a day away, not before, and never stacks with the daily welcome-back card", function()
	local R = needReturn()
	eq(R.MinAwaySeconds, 86400, "one day threshold")
	eq(R.shouldShow(86399, 0), false, "just under a day: hidden")
	eq(R.shouldShow(86400, 0), true, "exactly a day: shown")
	eq(R.shouldShow(172800, 300), false, "daily gift present: return card suppressed")
	eq(R.shouldShow(86400, 300), false, "any daily gift suppresses the return card")
	eq(R.shouldShow(86400, "bad"), true, "bad gift value treated as no gift")
	eq(R.shouldShow(-5, 0), false, "negative away: hidden")
	eq(R.shouldShow(0 / 0, 0), false, "NaN away: hidden")
	eq(R.shouldShow(math.huge, 0), false, "infinite away: hidden")
	eq(R.build(profile(), 86399, 0), nil, "build nil under a day")
	local giftCard = R.build(profile(), 172800, 300)
	eq(giftCard, nil, "build nil when daily gift card shows")
end)

test("v55 return: lastSeen saves the join time so a same-day rejoin does not repeat", function()
	local R = needReturn()
	eq(R.awaySeconds(1000, 1000 + 86400), 86400, "full day away")
	eq(R.awaySeconds(0, 200000), 0, "new player has no lastSeen")
	eq(R.awaySeconds(nil, 200000), 0, "nil lastSeen")
	eq(R.awaySeconds(1000, 1000 + 86400 - 1), 86399, "one second short")
	local daily = modules.DailyLogic.defaultState(0)
	local first = modules.DailyLogic.onJoin(daily, 100000, 0)
	_ = first
	-- Simulate the saved profile after a return join: daily.lastSeen is now the join time.
	local saved = { lastSeen = 200000 }
	local sameDayRejoin = R.awaySeconds(saved.lastSeen, 200000 + 3600)
	eq(R.shouldShow(sameDayRejoin, 0), false, "same-day rejoin is under a day: card hidden")
	eq(daily.lastSeen, 100000, "onJoin stores lastSeen")
	local late = modules.DailyLogic.onJoin(daily, 100000 + 86400 + 60)
	eq(late.awaySeconds, 86400 + 60, "away measured from saved lastSeen")
	eq(late.gift, 0, "1-day return has no 2-day daily gift")
	daily.lastSeen = 100000
	local gift = modules.DailyLogic.onJoin(daily, 100000 + 172800 + 60)
	check(gift.gift > 0, "2-day return gets the daily gift")
end)

-- ===== 2. Owned summary and next step =====
test("v55 return: owned line states real units, cards, helper and coins from saved data", function()
	local R = needReturn()
	local card = R.build(profile(), 90000, 0)
	check(card ~= nil, "card built")
	eq(card.title, "Welcome back", "quiet title")
	eq(card.dismiss, "Got it", "dismiss label")
	contains(card.ownedLine, "3 units", "unit count")
	contains(card.ownedLine, "7 cards", "card count")
	contains(card.ownedLine, "1 assistant (Intern)", "assistant tier")
	contains(card.ownedLine, "$2,450", "coins")
	local noHelper = R.build(profile({ helpers = { tier = 0 } }), 90000, 0)
	check(string.find(noHelper.ownedLine, "assistant", 1, true) == nil, "no assistant text at tier 0")
	eq(
		R.ownedLine({ units = { { uid = 1 } }, cards = { a = 1 }, coins = 0 }),
		"You own 1 unit, 1 card and $0.",
		"singular wording"
	)
end)

test("v55 return: next step picks first hatch, next Speed gate, then next upgrade or helper", function()
	local R = needReturn()
	local first = R.nextStep(profile({ units = {}, cards = {}, coins = 0, speed = 0, helpers = { tier = 0 } }))
	contains(first, "take a free pack", "first unit goal")
	contains(first, "Safe Zone", "first unit goal names the Safe Zone")
	local zone2 = R.nextStep(profile({ speed = 42 }))
	contains(zone2, "100 Speed", "next Speed gate 100")
	contains(zone2, "Zone 2", "next zone 2")
	local zone4 = R.nextStep(profile({ speed = 250 }))
	contains(zone4, "300 Speed", "next Speed gate 300")
	contains(zone4, "Zone 4", "next zone 4")
	local rebirth = R.nextStep(profile({ speed = 550, rebirths = 0 }))
	contains(rebirth, "1,000 Speed", "rebirth Speed after the last gate")
	contains(rebirth, "rebirth", "rebirth wording")
	-- After a rebirth, Speed is 1000+ and upgrades are reset: point at the next upgrade.
	local save = R.nextStep(profile({ speed = 1000, rebirths = 1, upgrades = {}, coins = 50 }))
	contains(save, "save $100", "first upgrade cost at level 0")
	contains(save, "Treadmill Lv 1", "first upgrade name")
	local buy = R.nextStep(profile({ speed = 1000, rebirths = 1, upgrades = {}, coins = 500 }))
	contains(buy, "buy Treadmill Lv 1", "affordable upgrade says buy")
	local maxed = {}
	for _, name in ipairs(GameConfig.UpgradeOrder) do
		maxed[name] = GameConfig.Upgrades[name].MaxLevel
	end
	local helper1 =
		R.nextStep(profile({ speed = 1000, rebirths = 1, upgrades = maxed, helpers = { tier = 1 }, coins = 1000 }))
	contains(helper1, "Editor", "next helper after upgrades max")
	contains(helper1, "$14,000", "helper upgrade pays the price difference")
	local all = R.nextStep(profile({ speed = 1000, rebirths = 2, upgrades = maxed, helpers = { tier = 3 } }))
	contains(all, "Train", "last fallback still gives one action")
end)

-- ===== 3. Server join, save and leave wiring =====
test("v55 server: join builds the card from real profile data, saves lastSeen and clears it on leave", function()
	local server = readExtracted("ServerScriptService.GameServer.luau")
	contains(server, 'require(ReplicatedStorage:WaitForChild("ReturnLogic"))', "server requires ReturnLogic")
	contains(server, "local returnHook = {}", "per-player return card table")
	contains(server, "dailyInfo.awaySeconds", "uses away time from DailyLogic.onJoin")
	contains(
		server,
		"ReturnLogic.build(data, dailyInfo.awaySeconds, dailyInfo.gift)",
		"builds from real data and daily gift"
	)
	contains(server, "returnHook[player] = hookInfo", "stores one card per session")
	contains(server, 'reason = "return_hook"', "saves join time so same-day rejoin does not repeat")
	contains(server, "returnHook = returnHook[player]", "state carries the card")
	contains(server, "returnHook[player] = nil", "leave clears the card")
	local daily = readExtracted("ReplicatedStorage.DailyLogic.luau")
	contains(daily, "raw.lastSeen = now", "existing lastSeen field records the join")
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	contains(save, '"daily",', "daily is already the saved field")
	check(string.find(save, '"returnHook"', 1, true) == nil, "no new save field added")
end)

-- ===== 4. HUD card wiring =====
test("v55 HUD: one glass ReturnCard, GOT IT only, one per return, hidden when daily card shows", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'require(ReplicatedStorage:WaitForChild("ReturnLogic"))', "HUD requires ReturnLogic")
	contains(hud, "local returnCard = glassCard(", "new card uses existing glass style")
	contains(hud, '"ReturnCard"', "card name ReturnCard")
	contains(hud, '"ReturnTitle"', "title label")
	contains(hud, '"ReturnOwned"', "owned label")
	contains(hud, '"ReturnNext"', "next label")
	contains(hud, '"ReturnButton"', "dismiss button")
	contains(hud, "ReturnLogic.DismissLabel", "dismiss label from ReturnLogic")
	contains(readExtracted("ReplicatedStorage.ReturnLogic.luau"), 'DismissLabel = "Got it"', "dismiss label text")
	contains(hud, "returnShown = true", "one card per return guard")
	contains(hud, "returnShown", "return shown flag")
	contains(hud, "st.dailyComeback", "checks daily welcome-back card")
	contains(hud, "GuiLayout.returnCardRect", "uses the shared card rect")
	contains(hud, "maybeShowReturn(state)", "state hook shows the card")
	contains(hud, "returnCard.Visible = false", "dismiss hides the card")
	-- No new permanent HUD button: the action list is unchanged.
	contains(hud, "ACTION_BUTTON_ORDER", "permanent action button order list unchanged")
	local buttons = 0
	for _, name in ipairs({
		"PackButton",
		"UnitsButton",
		"DailyButton",
		"LeaderboardButton",
		"InvButton",
		"ShopButton",
		"IndexButton",
		"RebirthButton",
	}) do
		if string.find(hud, '"' .. name .. '"', 1, true) ~= nil then
			buttons += 1
		end
	end
	eq(buttons, 8, "the eight permanent HUD buttons are unchanged")
end)

-- ===== 5. First-five-minutes copy and locked numbers =====
test("v55 first session: guide and goal copy teach the real first actions, economy numbers unchanged", function()
	-- 0.113.0 First Minute pass (docs/FIRST_MINUTE_V108.md): 3 guide steps; the goal card teaches
	-- buried-card carry and place with the one destination phrase "Safe Zone".
	contains(FirstHelpLogic.Texts.GoalHatchDetail, "Safe Zone", "goal card names the Safe Zone")
	contains(FirstHelpLogic.Texts.GoalHatchDetail, "Steal a buried card", "goal card teaches buried-card steal")
	contains(FirstHelpLogic.Texts.GoalHatchDetail, "SPRINT", "goal card uses SPRINT")
	-- 0.124.0 Fresh session stage 1: + opens the Speed panel; training is on the treadmill at the plot.
	contains(FirstHelpLogic.Steps[3].text, "Tap +", "guide step 3 names the Speed + button")
	contains(FirstHelpLogic.Steps[3].text, "Speed panel", "guide step 3 says + opens the Speed panel")
	contains(FirstHelpLogic.Steps[3].text, "treadmill", "guide step 3 names the treadmill")
	eq(FirstHelpLogic.GuideCount, 3, "guide has three steps")
	eq(HatchMath.IncubateSeconds, 4, "stolen-card hatch is 4 s (0.113.0)")
	eq(HatchMath.PullSeconds, 2.0, "pull time is 2.0 s (0.113.0)")
	local p1 = nil
	for _, card in ipairs(CardData.cards) do
		if card.id == "p1-01" then
			p1 = card
		end
	end
	check(p1 ~= nil and p1.income == 1, "first zone Common income unchanged")
	eq(GameConfig.Version, "0.124.0", "version label")
end)

-- ===== 6. Card layout at both phone sizes =====
test("v55 layout: return card fits safe bounds and clears jump and thumbstick at 640x360 and 844x390", function()
	local fn = (GuiLayout :: any).returnCardRect
	check(type(fn) == "function", "GuiLayout.returnCardRect exists")
	for _, vp in ipairs({ { 640, 360 }, { 844, 390 }, { 390, 844 }, { 320, 568 } }) do
		local vw, vh = vp[1], vp[2]
		local r = fn(vw, vh)
		local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
		local jump = GuiLayout.jumpZone(vw, vh)
		local thumb = { x = 10, y = vh - 120, w = 150, h = 110 }
		check(GuiLayout.contains(safe, r, 1), "inside safe bounds at " .. vw .. "x" .. vh)
		check(not GuiLayout.overlaps(r, jump, 2), "clears jump at " .. vw .. "x" .. vh)
		check(not GuiLayout.overlaps(r, thumb, 2), "clears left thumbstick at " .. vw .. "x" .. vh)
		check(r.w >= 280 and r.h >= 150, "card keeps readable size at " .. vw .. "x" .. vh)
		check(math.abs((r.x + r.w / 2) - vw / 2) <= 1.5, "centered at " .. vw .. "x" .. vh)
	end
end)

print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAILED: " .. f)
	end
	process.exit(1)
end
