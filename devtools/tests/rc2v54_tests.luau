--!strict
-- rc2v54_tests.luau: 0.54.0 (Roblox v54) release-candidate-two loop, number and layout fixes.
-- Run from devtools/: lune run tests/rc2v54_tests.luau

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

local GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({
	Color3 = {
		fromRGB = function(r, g, b)
			return { r, g, b }
		end,
	},
}))
local modules = { GameConfig = GameConfig }
modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
local function sharedRequire(name)
	return modules[name]
end
modules.GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({
	game = serviceStub(),
	require = sharedRequire,
}))
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({
	game = serviceStub(),
	require = sharedRequire,
}))
local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic
local GuiLayout = loadModule(OUT_DIR .. "ReplicatedStorage.GuiLayout.luau", sandbox({}))

-- ===== 1. Slow Mode gates summon particles from real server data =====
test("v54 loop: summon particles read server slowMode, not a client-only attribute", function()
	local server = readExtracted("ServerScriptService.GameServer.luau")
	local block = between(server, "local function summonParticleBurst", "local c = SummonsLogic.rgb", "summonParticleBurst")
	contains(block, "slowMode", "burst reads server slowMode")
	contains(block, "playerData[player]", "burst reads the server profile")
	contains(server, "SummonsLogic.effectsAllowed(slow)", "still goes through the pure Slow Mode gate")
end)

-- ===== 2. Treadmill deck follows the +90 degree model rotation =====
test("v54 loop: treadmill deck accepts the rotated long axis and rejects the old sideways spot", function()
	local topY = 16.7
	eq(GameLogic.onTreadmillDeck(4.8, 0, 16.75, topY, 90), true, "east end of the rotated belt is on the deck")
	eq(GameLogic.onTreadmillDeck(-4.8, 0, 16.75, topY, 90), true, "west end of the rotated belt is on the deck")
	eq(GameLogic.onTreadmillDeck(0, 2.8, 16.75, topY, 90), true, "2.8 studs to the side is on the deck")
	eq(GameLogic.onTreadmillDeck(0, 4.0, 16.75, topY, 90), false, "4 studs beside the belt is off the deck")
	eq(GameLogic.onTreadmillDeck(0, 4.8, 16.75, topY, 90), false, "the old sideways exploit spot is off the deck")
	eq(GameLogic.onTreadmillDeck(5.0, 0, 16.75, topY, 90), false, "past the east end is off the deck")
	eq(GameLogic.onTreadmillDeck(2.8, -4.8, 16.75, topY), true, "legacy unrotated footprint still works")
	local tServer = readExtracted("ServerScriptService.TreadmillServer.luau")
	local tClient = readExtracted("StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
	contains(tServer, "ToOrientation", "server passes the deck yaw")
	contains(tServer, "math.deg(ry)", "server converts the yaw to degrees")
	contains(tClient, "ToOrientation", "client passes the deck yaw")
	contains(tClient, "math.deg(ry)", "client converts the yaw to degrees")
end)

-- ===== 3. Card placement requires standing in the own plot pad =====
test("v54 loop: card placement checks the own plot pad, not a 46 stud circle", function()
	local hatch = readExtracted("ServerScriptService.HatchServer.luau")
	local block = between(hatch, 'placeRemote.OnServerEvent:Connect', "local x, z = HatchMath.clampToPlot", "place card handler")
	contains(block, "HatchMath.isInPlot(cx, cz, hrp.Position.X, hrp.Position.Z", "placement uses the plot pad check")
	absent(block, "> 46", "old 46 stud range removed")
	assert(hatch ~= nil)
end)

-- ===== 4. Save wipe guard counts carried items, daily progress and plot ids =====
test("v54 save: hasProgress protects carried packs, carried cards, daily progress and ids", function()
	local defaults = SaveLogic.defaults()
	eq(SaveLogic.hasProgress(defaults), false, "empty defaults have no progress")
	eq(SaveLogic.wouldWipe({ carried = { "p1" } }, defaults), true, "a carried pack is real progress")
	eq(SaveLogic.wouldWipe({ carriedCard = "p1-01" }, defaults), true, "a carried card is real progress")
	eq(SaveLogic.hasProgress({ daily = { progress = { packs = 1 } } }), true, "daily goal progress counts")
	eq(SaveLogic.hasProgress({ daily = { claimed = { [1] = true } } }), true, "a daily claim counts")
	eq(SaveLogic.hasProgress({ daily = { streak = 1 } }), true, "a daily streak counts")
	eq(SaveLogic.hasProgress({ daily = { lastDone = 19700 } }), true, "a completed daily day counts")
	eq(SaveLogic.hasProgress({ daily = { giftAt = 1 } }), true, "a comeback gift marker counts")
	eq(SaveLogic.hasProgress({ plot = 2 }), true, "an assigned plot counts")
	eq(SaveLogic.hasProgress({ nextUnitUid = 5 }), true, "unit ids count")
	eq(SaveLogic.hasProgress({ carried = {} }), false, "empty carried list is not progress")
	eq(SaveLogic.hasProgress({ daily = { day = 19700, progress = {}, claimed = {}, streak = 0 } }), false, "fresh daily day alone is not progress")
end)

-- ===== 5. Per-player tables are released on leave =====
test("v54 loop: leave clears summon runtime and gate cue memory", function()
	local server = readExtracted("ServerScriptService.GameServer.luau")
	local block = between(server, "Players.PlayerRemoving:Connect", "if not session then", "PlayerRemoving")
	contains(block, "endSummonFor(player, false)", "active summon still ends on leave")
	contains(block, "summonRuntime[player] = nil", "summon runtime table released")
	contains(block, "lastGatePassed[player] = nil", "gate cue memory released")
end)

-- ===== 6. Secured pack list stops at the save cap =====
test("v54 loop: securing a pack respects the 200 pack save cap", function()
	local server = readExtracted("ServerScriptService.GameServer.luau")
	local block = between(server, "local function securePack", "task.spawn(function()", "securePack")
	contains(block, "SaveLogic.MaxCarriedPacks", "securePack checks the save cap")
	contains(block, "Pack list is full", "player gets a clear error message")
	eq(SaveLogic.MaxCarriedPacks, 200, "cap stays 200")
end)

-- ===== 7. Pull progress keeps checking distance while held =====
test("v54 loop: a held pull cancels if the player leaves pull range", function()
	local hatch = readExtracted("ServerScriptService.HatchServer.luau")
	local block = between(hatch, "elseif state.holding then", "else\n\t\t\t\t\t\tlocal dist = HatchMath.distance2D", "held pull branch")
	contains(block, "HatchMath.distance2D", "held pull re-checks distance")
	contains(block, "HatchMath.PullRange", "uses the shared pull range")
end)

-- ===== 8. Copy and doc truth =====
test("v54 copy: daily streak text, rebirth keeps helper, sell wording and WIKI summon roles", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	absent(hud, "Each new day starts at day 1", "stale daily streak sentence removed")
	contains(hud, "7-day bonus earned. Your streak keeps counting.", "daily streak copy matches DailyLogic")
	contains(hud, "Keeps cards, units, treadmill, assistants and rebirths", "rebirth note lists assistants")
	contains(hud, '"Helper"', "rebirth keeps list includes the assistant")
	contains(hud, "25% of its hatch value (card income × 40)", "sell wording names the hatch value base")
	local wiki = fs.readFile("../docs/WIKI.md")
	contains(wiki, "Heavy shield guard", "WIKI Teenage Mercenary role")
	contains(wiki, "Hooded staff caster", "WIKI GOSU role")
	contains(wiki, "Heavy helm blade master", "WIKI The Breaker role")
end)

-- ===== 9. Compact-landscape overlays use the free gap =====
local function insideSafe(vw, vh, r)
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	return GuiLayout.contains(safe, r, 1)
end

test("v54 layout: goal card and guide card sit in the free top gap on compact landscape", function()
	local goalFn = (GuiLayout :: any).goalCardRect
	local guideFn = (GuiLayout :: any).guideCardRect
	check(type(goalFn) == "function", "goalCardRect helper exists")
	check(type(guideFn) == "function", "guideCardRect helper exists")
	for _, viewport in ipairs({ { 640, 360, 0.5806 }, { 844, 390, 0.6290 } }) do
		local vw, vh, s = viewport[1], viewport[2], viewport[3]
		local layout = GuiLayout.hudLayout(vw, vh)
		local raw = GuiLayout.rawControlRects(vw, vh)
		local toast = GuiLayout.toastAbovePull(vw, vh, math.min(366, vw / s - 24), 42, s)
		local jump = GuiLayout.jumpZone(vw, vh)
		local goal = goalFn(vw, vh, 366, 62, s)
		local guide = guideFn(vw, vh, 318, 90, s)
		for label, r in ipairs({ goal, guide }) do
			local name = if label == 1 then "goal" else "guide"
			check(r.x >= layout.hudRight + 8 - 0.5, name .. " clears the HUD column")
			check(r.x + r.w <= raw.train.x - 8 + 0.5, name .. " clears PULL and TRAIN")
			check(r.y >= (layout.topBarY + layout.topBarH) * layout.scale, name .. " stays under the top bar")
			check(r.y + r.h <= raw.dodge.y - 8 + 0.5, name .. " stays above the movement row")
			check(not GuiLayout.overlaps(r, jump, 8), name .. " clears the jump circle")
			check(insideSafe(vw, vh, r), name .. " stays inside the safe screen")
		end
		check(not GuiLayout.overlaps(goal, toast, 0), "goal clears the toast band")
		check(not GuiLayout.overlaps(goal, raw.pull, 8), "goal clears PULL")
		check(not GuiLayout.overlaps(guide, jump, 8), "guide clears the jump circle")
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
