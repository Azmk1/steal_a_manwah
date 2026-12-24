-- socialv50_tests.luau: 0.50.0 leaderboard + base showcase logic and source wiring.
-- Loads SocialLogic from extracted/ and checks the server/board/pedestal/HUD source.
-- Run from devtools/: lune run tests/socialv50_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local OUT_DIR = "extracted/"

local function loadModule(path)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	return chunk()
end

local Social = loadModule(OUT_DIR .. "ReplicatedStorage.SocialLogic.luau")
local gameServer = fs.readFile(OUT_DIR .. "ServerScriptService.GameServer.luau")
local hatchServer = fs.readFile(OUT_DIR .. "ServerScriptService.HatchServer.luau")
local hud = fs.readFile(OUT_DIR .. "StarterGui.Hud.HudClient.luau")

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
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil,
		(label or "text") .. ": missing " .. tostring(needle)
	)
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

test("top 10 sorts by income descending and caps at 10", function()
	local entries = {}
	for i = 1, 14 do
		entries[i] = { userId = 500 + i, name = "P" .. i, income = i * 10 }
	end
	local top = Social.topEntries(entries)
	eq(#top, 10, "top count")
	eq(top[1].userId, 514, "first is highest income")
	eq(top[1].income, 140, "first income")
	eq(top[1].rank, 1, "first rank")
	eq(top[10].userId, 505, "tenth is 10th highest")
	eq(top[10].rank, 10, "tenth rank")
	for i = 2, #top do
		check(top[i - 1].income >= top[i].income, "income must not increase down the board")
	end
end)

test("ties sort by lower userId and duplicates keep highest income", function()
	local entries = {
		{ userId = 30, name = "Thirty", income = 50 },
		{ userId = 10, name = "Ten", income = 50 },
		{ userId = 20, name = "Twenty", income = 50 },
		{ userId = 20, name = "Twenty updated", income = 90 },
		{ userId = -5, name = "Bad", income = 999 },
		{ userId = 0, name = "Zero", income = 999 },
	}
	local sorted = Social.sortEntries(entries)
	eq(#sorted, 3, "bad/duplicate entries dropped")
	eq(sorted[1].userId, 20, "duplicate kept with higher income")
	eq(sorted[1].income, 90, "duplicate income")
	eq(sorted[1].name, "Twenty updated", "duplicate name")
	eq(sorted[2].userId, 10, "tie lower userId first")
	eq(sorted[3].userId, 30, "tie higher userId second")
	local top = Social.topEntries({
		{ userId = 9, name = "B", income = 25 },
		{ userId = 4, name = "A", income = 25 },
		{ userId = 7, name = "C", income = 25 },
	})
	eq(top[1].userId, 4, "tie rank 1")
	eq(top[2].userId, 7, "tie rank 2")
	eq(top[3].userId, 9, "tie rank 3")
end)

test("own rank works when the player is outside the top 10", function()
	local entries = {}
	for i = 1, 12 do
		entries[i] = { userId = 100 + i, name = "Player" .. i, income = 1000 - i * 10 }
	end
	local own = Social.ownRank(entries, 777, 5, "Latecomer")
	check(own ~= nil, "own rank returned")
	eq(own.rank, 13, "rank is 13 of 13")
	eq(own.total, 13, "total includes viewer")
	eq(own.entry.name, "Latecomer", "viewer name")
	-- Viewer already listed with a stale low score is replaced by the saved server income.
	local own2 = Social.ownRank(entries, 112, 5000, "Player12")
	eq(own2.rank, 1, "saved income moves viewer to rank 1")
	eq(own2.total, 12, "no duplicate viewer row")
	-- Top 10 stays unchanged for a viewer far below it.
	local board = Social.buildBoard(entries, { userId = 777, name = "Latecomer", income = 5 })
	eq(#board.top, 10, "top stays 10")
	eq(board.top[1].userId, 101, "top first unchanged")
	eq(board.own.rank, 13, "pinned own rank")
	check(board.own.rank > #board.top, "own rank is outside top 10")
end)

test("empty board state and zero-income viewer", function()
	local empty = Social.buildBoard({}, nil)
	eq(empty.empty, true, "empty flag")
	eq(#empty.top, 0, "no top rows")
	eq(empty.own, nil, "no viewer")
	local withViewer = Social.buildBoard({}, { userId = 42, name = "New", income = 0 })
	eq(withViewer.empty, true, "still empty with a zero viewer")
	eq(#withViewer.top, 0, "zero viewer row is not a score")
	eq(withViewer.own.rank, 0, "zero income viewer is unranked")
	check(Social.shouldPublishScore(0) == false, "zero score is never published")
	check(Social.shouldPublishScore(0.01) == true, "positive small score is published")
end)

test("buildBoard adds a scoring viewer to the top 10", function()
	local entries = {}
	for i = 1, 10 do
		entries[i] = { userId = 200 + i, name = "Old" .. i, income = 100 - i }
	end
	local board = Social.buildBoard(entries, { userId = 1, name = "Ace", income = 250 })
	eq(board.empty, false, "not empty")
	eq(#board.top, 10, "top stays capped")
	eq(board.top[1].userId, 1, "viewer at rank 1")
	eq(board.top[1].rank, 1, "rank 1")
	eq(board.own.rank, 1, "own rank 1")
	eq(board.total, 11, "total includes all scores")
end)

test("bad score values are clamped to finite non-negative numbers", function()
	eq(Social.clampIncome(nil), 0, "nil")
	eq(Social.clampIncome("not a number"), 0, "string")
	eq(Social.clampIncome(-25), 0, "negative")
	eq(Social.clampIncome(0 / 0), 0, "NaN")
	eq(Social.clampIncome(math.huge), 0, "infinity")
	eq(Social.clampIncome(-math.huge), 0, "negative infinity")
	eq(Social.clampIncome(12.5), 12.5, "normal value")
	eq(Social.clampIncome(1e30), Social.MaxIncome, "huge value capped")
	eq(Social.scoreToStore(12.345), 1234, "scaled integer")
	eq(Social.scoreToStore(-4), 0, "negative store score")
	eq(Social.scoreToStore(0 / 0), 0, "NaN store score")
	eq(Social.storeToScore("bad"), 0, "bad store value")
	eq(Social.storeToScore(-99), 0, "negative store value")
	eq(Social.storeToScore(Social.scoreToStore(15)), 15, "scale round trip")
end)

test("bad entries are dropped and clamped before sorting", function()
	local entries = {
		"not a table",
		{ userId = 5, name = "Huge", income = math.huge },
		{ userId = 6, name = "NaN", income = 0 / 0 },
		{ userId = 7, name = "Negative", income = -10 },
		{ userId = 8, name = "Fine", income = 3 },
		{ userId = "abc", name = "Bad id", income = 99 },
		{ userId = 9, name = string.rep("x", 200), income = 1 },
	}
	local sorted = Social.sortEntries(entries)
	eq(#sorted, 5, "invalid rows dropped")
	eq(sorted[1].userId, 8, "positive score ranks above zero rows")
	eq(sorted[1].income, 3, "fine income")
	eq(sorted[2].userId, 9, "second positive score")
	eq(sorted[2].income, 1, "long name income")
	eq(#sorted[2].name, Social.NameMax, "long name trimmed")
	eq(sorted[3].userId, 5, "zero rows sort by userId")
	eq(sorted[3].income, 0, "huge clamped to 0")
	eq(sorted[4].userId, 6, "NaN income becomes 0")
	eq(sorted[4].income, 0, "NaN clamped to 0")
	eq(sorted[5].userId, 7, "negative income becomes 0")
	eq(sorted[5].income, 0, "negative clamped to 0")
end)

test("ordered data store write schedule is throttled", function()
	eq(Social.WriteInterval, 30, "write interval")
	eq(Social.RefreshInterval, 15, "refresh interval")
	eq(Social.shouldWrite(nil, 100), true, "first write allowed")
	eq(Social.shouldWrite(nil, 0), true, "first write at zero allowed")
	eq(Social.shouldWrite(100, 100), false, "same time blocked")
	eq(Social.shouldWrite(100, 129.9), false, "inside 30 s blocked")
	eq(Social.shouldWrite(100, 130), true, "at 30 s allowed")
	eq(Social.shouldWrite(100, 200), true, "after 30 s allowed")
	eq(Social.shouldWrite(200, 150), false, "clock going backwards blocked")
	eq(Social.shouldWrite(nil, 0 / 0), false, "NaN now blocked")
	eq(Social.shouldWrite(100, 120, 10), true, "explicit interval")
	eq(Social.retryDelay(1), 1, "first retry delay")
	eq(Social.retryDelay(2), 2, "second retry delay")
	eq(Social.retryDelay(9), 2, "delay table caps")
	eq(Social.MaxAttempts, 3, "max attempts")
end)

test("pickBestUnit chooses highest income and breaks ties by lower uid", function()
	local units = {
		{ uid = 9, cardId = "a" },
		{ uid = 4, cardId = "b" },
		{ uid = 2, cardId = "c" },
		{ uid = 7, cardId = "d" },
	}
	local incomes = { a = 5, b = 12, c = 12, d = 3 }
	local best = Social.pickBestUnit(units, function(unit)
		return incomes[unit.cardId]
	end)
	eq(best.uid, 2, "tie picks lower uid")
	local bestOne = Social.pickBestUnit(units, function(unit)
		return if unit.cardId == "a" then 50 else 10
	end)
	eq(bestOne.uid, 9, "highest income wins")
	eq(
		Social.pickBestUnit(nil, function()
			return 1
		end),
		nil,
		"nil units"
	)
	eq(
		Social.pickBestUnit({ { uid = 1 } }, function()
			return 0 / 0
		end),
		nil,
		"NaN income ignored"
	)
	eq(
		Social.pickBestUnit({ { uid = 1 } }, function()
			return -5
		end),
		nil,
		"negative income ignored"
	)
	eq(
		Social.pickBestUnit({ { uid = 1 } }, function()
			return 0
		end),
		nil,
		"zero income ignored"
	)
end)

test("GameServer wires OrderedDataStore leaderboard, throttled writes and pedestal refresh", function()
	contains(gameServer, "SocialLogic", "GameServer requires SocialLogic")
	contains(gameServer, "GetOrderedDataStore(SocialLogic.DataStoreName)", "ordered data store name")
	contains(gameServer, "GetLeaderboard", "GetLeaderboard remote")
	contains(gameServer, 'NetGuard.check(player, "GetLeaderboard"', "GetLeaderboard NetGuard check")
	-- 0.74.0: ordered store writes use UpdateAsync with the max merge so two servers cannot clobber a rank.
	contains(gameServer, "orderedStore:UpdateAsync(tostring(userId), function(oldValue)", "ordered store write")
	contains(gameServer, "SocialLogic.mergeStoreValue(oldValue, value)", "ordered store merge")
	contains(gameServer, "GetSortedAsync", "ordered store sorted read")
	contains(gameServer, "SocialLogic.shouldWrite", "throttled write check")
	contains(gameServer, "SocialLogic.retryDelay", "retry backoff helper")
	contains(gameServer, "SocialLogic.buildBoard", "board build")
	contains(gameServer, "SocialLogic.clampIncome", "clamp income")
	contains(gameServer, "refreshPedestal", "pedestal hook")
	contains(gameServer, "GetNameFromUserIdAsync", "player name lookup")
	-- Scores must come from saved player data only, never from the client argument.
	local handlerAt = string.find(gameServer, "GetLeaderboard.OnServerInvoke", 1, true)
	check(handlerAt ~= nil, "GetLeaderboard handler exists")
	local handler = string.sub(gameServer, handlerAt, handlerAt + 600)
	contains(handler, "leaderboardPayloadFor(player, data)", "handler returns server board")
	contains(handler, 'NetGuard.check(player, "GetLeaderboard")', "handler checks NetGuard")
	contains(gameServer, "updateSocialBoard", "base board updater")
	contains(gameServer, "findSocialBoard", "board lookup")
end)

test("HatchServer pedestal display uses real R15 rig, best unit label and cleanup", function()
	contains(hatchServer, "refreshPedestalForPlot", "plot pedestal refresh")
	contains(hatchServer, "SocialLogic.pickBestUnit", "best unit selection")
	contains(hatchServer, "GameLogic.unitIncomeShown", "income includes rebirth multiplier")
	contains(hatchServer, "PedestalLabel", "pedestal billboard label")
	contains(hatchServer, "UnitName", "label unit name")
	contains(hatchServer, "UnitInfo", "label tier and income")
	contains(hatchServer, "BestUnitDisplay", "pedestal model name")
	contains(hatchServer, "api.refreshPedestal", "public refresh hook")
	contains(hatchServer, "spawnFromUnitModule", "reuses unit rig pipeline")
	contains(hatchServer, "prepareR15Rig", "R15 rig prep")
	contains(hatchServer, "Anchored = true", "pedestal rig anchored")
	contains(hatchServer, "destroyPedestalDisplay", "old display cleanup")
	contains(hatchServer, "refreshPedestalForPlot(plotIndex, exclude", "leave refresh excludes leaver")
end)

test("HUD has LEADERBOARD action, panel, empty state and pinned own rank", function()
	contains(hud, "LeaderboardButton", "LEADERBOARD action button")
	contains(hud, "leaderboard", "leaderboard panel kind")
	contains(hud, "GetLeaderboard", "remote call")
	contains(hud, "NO SCORES YET", "empty state text")
	contains(hud, "YOUR RANK", "pinned own rank label")
	contains(hud, "leaderboardView", "leaderboard fixed view")
	contains(hud, "buildLeaderboardPanel", "leaderboard panel builder")
	contains(hud, "renderLeaderboard", "leaderboard renderer")
	contains(hud, "RefreshInterval", "leaderboard refresh timer")
	contains(hud, "SocialLogic.TopN", "top 10 limit constant")
end)

print(string.format("\nLUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("FAILED: " .. f)
	end
	process.exit(1)
end
