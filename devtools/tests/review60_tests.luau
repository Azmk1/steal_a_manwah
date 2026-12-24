--!strict
-- review60_tests.luau: 0.60.0 "Final Code Review" failing-first regression checks.
-- The live place and devtools/extracted/ stay at 0.55.0 (read-only review), so the smallest
-- fixes are staged in devtools/v60/ with v60/apply_v60.luau for the place owner to apply later.
-- Run from devtools/:  lune run tests/review60_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local SRC_DIR = "v60/"

local passed, failed = 0, 0
local failures = {}

local function readSource(name)
	return fs.readFile(SRC_DIR .. name)
end

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function contains(haystack, needle, label)
	if type(haystack) ~= "string" or string.find(haystack, needle, 1, true) == nil then
		error((label or "text") .. ": missing " .. tostring(needle), 2)
	end
end

local function indexOf(text, needle, from)
	if type(text) ~= "string" then
		return nil
	end
	return string.find(text, needle, from or 1, true)
end

local function between(text, startMarker, endMarker, label)
	local a = indexOf(text, startMarker)
	check(a ~= nil, (label or "block") .. ": missing start " .. startMarker)
	local b = indexOf(text, endMarker, (a :: number) + #startMarker)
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

-- ===== Finding 1: card lost when a player leaves or the server stops during a 30 s hatch =====
test("v60 review: placing a card keeps it saved until the hatch grants the unit", function()
	local hs = readSource("ServerScriptService.HatchServer.luau")
	local placeBlock = between(
		hs,
		"placeRemote.OnServerEvent:Connect",
		"startHatch(player, card, plotIndex",
		"place card handler"
	)
	check(
		indexOf(placeBlock, 'data.carriedCard = ""') == nil,
		"placing a card must not clear the saved carriedCard before the hatch finishes"
	)
	local spawnAt = indexOf(hs, "spawnUnit = function(player, data, hatch)")
	check(spawnAt ~= nil, "spawnUnit exists")
	local spawnBody = string.sub(hs, spawnAt :: number, (spawnAt :: number) + 2000)
	local grantCall = indexOf(spawnBody, "local record = grantHatchUnit(data, hatch, dx, dz)")
	local clearCall = indexOf(spawnBody, "if data.carriedCard == card.id then")
	check(grantCall ~= nil, "spawnUnit calls grantHatchUnit")
	check(clearCall ~= nil, "spawnUnit clears the saved card only when it is the hatched card")
	check(
		(grantCall :: number) < (clearCall :: number),
		"saved carriedCard clears after a successful hatch grant, not before"
	)
	local removingBody = between(
		hs,
		"api.onPlayerRemoving = function(player)",
		"local leavingPlot",
		"onPlayerRemoving"
	)
	check(
		indexOf(removingBody, "carriedCard") == nil,
		"leaving during a hatch must keep the saved card for the next join"
	)
end)

test("v60 review: a new pull cannot overwrite a card waiting in a hatch", function()
	local hs = readSource("ServerScriptService.HatchServer.luau")
	local stealBlock = between(
		hs,
		"stealRemote.OnServerEvent:Connect",
		"local target = state.target",
		"steal handler"
	)
	contains(stealBlock, "data.carriedCard", "steal start checks the saved card slot")
	contains(
		stealBlock,
		"Wait for it to finish before pulling another",
		"steal start blocks a second card while the placed card hatches"
	)
end)

-- ===== Finding 2: a full unit list consumes the placed card and grants nothing =====
test("v60 review: a full unit list never consumes the placed card", function()
	local hs = readSource("ServerScriptService.HatchServer.luau")
	local placeBlock = between(
		hs,
		"placeRemote.OnServerEvent:Connect",
		"startHatch(player, card, plotIndex",
		"place card handler"
	)
	local fullAt = indexOf(placeBlock, "if #units >= GameLogic.MaxUnits then")
	check(fullAt ~= nil, "place handler refuses a card when the saved unit list is full")
	local afterFull = string.sub(placeBlock, fullAt :: number)
	local clearAt = indexOf(afterFull, "local x, z = HatchMath.clampToPlot")
	check(clearAt ~= nil, "placement continues to consume the hand card after the full-list check")
	local clearBlock = string.sub(afterFull, clearAt :: number, (clearAt :: number) + 200)
	contains(clearBlock, 'player:SetAttribute("CarryingCardId", nil)', "hand card clears after the full-list check")
	local spawnAt = indexOf(hs, "spawnUnit = function(player, data, hatch)")
	check(spawnAt ~= nil, "spawnUnit exists")
	local spawnBody = string.sub(hs, spawnAt :: number, (spawnAt :: number) + 2000)
	local failAt = indexOf(spawnBody, "if not record then")
	check(failAt ~= nil, "spawnUnit handles a refused grant")
	local failBody = string.sub(spawnBody, failAt :: number, (failAt :: number) + 700)
	contains(failBody, 'player:SetAttribute("CarryingCardId", card.id)', "failed grant returns the card to the hand")
end)

-- ===== Finding 3: leaderboard read keeps paging past MaxRankScan =====
test("v60 review: leaderboard read stops paging at MaxRankScan", function()
	local gs = readSource("ServerScriptService.GameServer.luau")
	local readBlock = between(
		gs,
		"local function refreshLeaderboardRead()",
		"local function writeLeaderboardScore",
		"refreshLeaderboardRead"
	)
	contains(
		readBlock,
		"\t\t\tif scanned >= SocialLogic.MaxRankScan then\n\t\t\t\tbreak\n\t\t\tend\n\t\t\tif pages.IsFinished then",
		"page loop breaks at the scan cap before advancing"
	)
	check(
		indexOf(readBlock, "pages:AdvanceToNextPageAsync()") == nil
			or (indexOf(readBlock, "if scanned >= SocialLogic.MaxRankScan then\n\t\t\t\tbreak\n\t\t\tend\n\t\t\tif pages.IsFinished then") :: number)
				< (indexOf(readBlock, "pages:AdvanceToNextPageAsync()") :: number),
		"scan-cap break runs before the next page fetch"
	)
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
