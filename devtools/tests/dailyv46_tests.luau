-- dailyv46_tests.luau: 0.55.0 (Roblox v46) daily goals, streak, comeback gift and panel state.
-- Run from devtools/:  lune run tests/dailyv46_tests.luau
-- Loads the exported modules from extracted/ in a sandbox, so the tests check the scripts in Place1.rbxl.
-- Every rule takes a fake unix clock; no test waits or uses the real time.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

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
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))

modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))

local function sharedRequire(name)
	return modules[name]
end

local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}

modules.SaveLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.SaveLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)
modules.StateDelta = loadModule(OUT_DIR .. "ReplicatedStorage.StateDelta.luau", sandbox({}))
modules.NetGuard = loadModule(OUT_DIR .. "ReplicatedStorage.NetGuard.luau", sandbox({}))

local DailyLogic = modules.DailyLogic
local GameConfig = modules.GameConfig
local SaveLogic = modules.SaveLogic
local StateDelta = modules.StateDelta
local NetGuard = modules.NetGuard

local DAY = 86400
local BASE_DAY = 20000
local function noon(dayOffset)
	return (BASE_DAY + (dayOffset or 0)) * DAY + 12 * 3600
end

-- Pick a UTC day that lands on goal set index 1..6.
local function dayForSet(setIndex)
	for offset = 0, 5 do
		local day = BASE_DAY + offset
		if DailyLogic.setForDay(day) == setIndex then
			return offset
		end
	end
	error("no day for set " .. tostring(setIndex))
end

local passed, failed = 0, 0
local failures = {}

local function approx(a, b)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= 1e-9 * scale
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

local function contains(haystack, needle, label)
	check(string.find(haystack, needle, 1, true) ~= nil, (label or "source") .. " is missing: " .. needle)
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

local function fresh(dayOffset)
	local now = noon(dayOffset or 0)
	local raw = DailyLogic.defaultState(0)
	DailyLogic.onJoin(raw, now)
	return raw, now
end

local function goalKinds(raw, now)
	local view = DailyLogic.view(raw, now)
	local kinds = {}
	for i, goal in ipairs(view.goals) do
		kinds[i] = goal.kind
	end
	return view, kinds
end

local function completeGoal(raw, now, index)
	local view = DailyLogic.view(raw, now)
	local goal = view.goals[index]
	if goal.kind == "hatch" then
		for _ = 1, goal.target do
			DailyLogic.recordEvent(raw, now, "hatch")
		end
	elseif goal.kind == "treadmill" then
		for _ = 1, goal.target do
			DailyLogic.recordEvent(raw, now, "treadmill")
		end
	elseif goal.kind == "steal" then
		DailyLogic.recordEvent(raw, now, "steal", goal.zone)
	elseif goal.kind == "earn" then
		DailyLogic.recordEvent(raw, now, "earn", goal.target)
	end
end

-- Complete all three goals of the day and claim them. Returns coins paid and bonus paid.
local function completeDay(raw, now)
	local coins, bonus = 0, 0
	local view = DailyLogic.view(raw, now)
	for i = 1, 3 do
		if not view.goals[i].claimed then
			completeGoal(raw, now, i)
			local result = DailyLogic.claimGoal(raw, now, i)
			check(result.ok == true, "day completion claim " .. i .. ": " .. tostring(result.reason))
			coins += result.reward
			bonus += result.bonus
		end
	end
	return coins, bonus
end

-- ===== 1. Goal selection =====
test("daily: goal set is the same for every player, stable within a day and rotates across days", function()
	local morning = (BASE_DAY + dayForSet(1)) * DAY + 5
	local night = (BASE_DAY + dayForSet(1)) * DAY + DAY - 5
	local a = DailyLogic.goalsForDay(DailyLogic.dayIndex(morning))
	local b = DailyLogic.goalsForDay(DailyLogic.dayIndex(night))
	local c = DailyLogic.goalsForDay(DailyLogic.dayIndex(morning))
	eq(#a, 3, "three goals per day")
	for i = 1, 3 do
		eq(a[i].id, b[i].id, "same goal within the day slot " .. i)
		eq(a[i].id, c[i].id, "same goal for another player slot " .. i)
		eq(a[i].target, b[i].target, "same target within the day slot " .. i)
		eq(a[i].reward, b[i].reward, "same reward within the day slot " .. i)
	end
	local first = DailyLogic.goalsForDay(DailyLogic.dayIndex(BASE_DAY * DAY + 10))
	local nextIds = {}
	for i = 1, 3 do
		nextIds[DailyLogic.goalsForDay(DailyLogic.dayIndex((BASE_DAY + 1) * DAY + 10))[i].id] = true
	end
	local anyDifferent = false
	for i = 1, 3 do
		if not nextIds[first[i].id] then
			anyDifferent = true
		end
	end
	check(anyDifferent, "next day rotates to a different goal set")
	local seen = {}
	for offset = 0, 5 do
		local goals = DailyLogic.goalsForDay(BASE_DAY + offset)
		local key = goals[1].id .. "|" .. goals[2].id .. "|" .. goals[3].id
		check(seen[key] == nil, "six-day cycle has no repeated set: " .. key)
		seen[key] = true
	end
	for offset = 0, 5 do
		local aDay = DailyLogic.goalsForDay(BASE_DAY + offset)
		local bDay = DailyLogic.goalsForDay(BASE_DAY + offset + 6)
		for i = 1, 3 do
			eq(aDay[i].id, bDay[i].id, "set repeats after six days slot " .. i)
		end
	end
end)

test("daily: goal pool covers all four kinds, named zones, small rewards and lock rules", function()
	local kinds = {}
	local totalDays, maxReward, maxDayTotal = 0, 0, 0
	for _, set in ipairs(DailyLogic.GoalSets) do
		eq(#set, 3, "every goal set has three goals")
		local total = 0
		for _, goal in ipairs(set) do
			kinds[goal.kind] = true
			check(goal.reward >= 100 and goal.reward <= 250, "reward stays small: " .. tostring(goal.reward))
			maxReward = math.max(maxReward, goal.reward)
			total += goal.reward
			if goal.kind == "steal" then
				local zoneNumber = tonumber(string.sub(goal.zone, 2))
				check(
					zoneNumber ~= nil and GameConfig.ZoneNames[zoneNumber] ~= nil,
					"named zone " .. tostring(goal.zone)
				)
			end
		end
		maxDayTotal = math.max(maxDayTotal, total)
		totalDays += 1
	end
	eq(totalDays, 6, "six rotating sets")
	check(kinds.hatch and kinds.steal and kinds.earn and kinds.treadmill, "all four goal kinds appear")
	check(maxDayTotal <= 720, "daily total stays small: " .. tostring(maxDayTotal))
	check(maxReward <= 250, "single reward stays small")
	-- 0.113.0 early pacing fix cuts the first 10 ring costs; the first Speed gate (level 3) costs
	-- 310 coins, and the full 3+7 day streak bonuses (1,000) stay under the 5,510 coins to rebirth.
	local costs = GameConfig.Treadmill.EarlyCosts
	check(type(costs) == "table" and #costs == 10, "10 early ring costs")
	local treadmillL1 = costs[1]
	eq(treadmillL1, 70, "treadmill level 1 cost (0.113.0)")
	eq(GameConfig.Treadmill.CostBase, 120, "treadmill formula CostBase (0.62.0)")
	eq(GameConfig.Treadmill.CostQuad, 50, "treadmill formula CostQuad (0.62.0)")
	local firstGateCost = costs[1] + costs[2] + costs[3]
	eq(firstGateCost, 310, "first Speed gate cost (0.113.0)")
	local toRebirth = 0
	for i = 1, 10 do
		toRebirth += costs[i]
	end
	eq(toRebirth, 5510, "first 10 ring costs to rebirth (0.113.0)")
	eq(DailyLogic.StreakBonus[3], 300, "day 3 bonus")
	eq(DailyLogic.StreakBonus[7], 700, "day 7 bonus")
	check(
		DailyLogic.StreakBonus[3] + DailyLogic.StreakBonus[7] < toRebirth,
		"streak bonus stays under the early Speed curve to rebirth"
	)
	for _, name in ipairs({ "Robux", "Product", "Pass", "Purchase" }) do
		check(
			string.find(readExtracted("ReplicatedStorage.DailyLogic.luau"), name, 1, true) == nil,
			"no paid item code: " .. name
		)
	end
end)

-- ===== 2. Server-side progress per goal type =====
test("daily: hatch progress counts real hatch events and caps at the target", function()
	local offset = dayForSet(1)
	local raw, now = fresh(offset)
	eq(raw.progress.hatch, 0, "fresh hatch progress")
	DailyLogic.recordEvent(raw, now, "hatch")
	DailyLogic.recordEvent(raw, now, "hatch")
	eq(raw.progress.hatch, 2, "two hatches")
	DailyLogic.recordEvent(raw, now, "hatch")
	eq(raw.progress.hatch, 3, "three hatches reaches target")
	DailyLogic.recordEvent(raw, now, "hatch")
	eq(raw.progress.hatch, 3, "progress caps at target")
	local view = DailyLogic.view(raw, now)
	for _, goal in ipairs(view.goals) do
		if goal.kind == "hatch" then
			eq(goal.progress, goal.target, "hatch goal complete")
			eq(goal.canClaim, true, "hatch goal can claim")
		end
	end
end)

test("daily: steal progress counts only the goal's named zone pack", function()
	local offset = dayForSet(3) -- steal p2 Bookstore Row
	local raw, now = fresh(offset)
	local view = DailyLogic.view(raw, now)
	local stealGoal = nil
	for _, goal in ipairs(view.goals) do
		if goal.kind == "steal" then
			stealGoal = goal
		end
	end
	check(stealGoal ~= nil, "day has a steal goal")
	eq(stealGoal.zone, "p2", "steal goal zone")
	check(string.find(stealGoal.label, "Bookstore Row", 1, true) ~= nil, "goal names the zone")
	DailyLogic.recordEvent(raw, now, "steal", "p1")
	DailyLogic.recordEvent(raw, now, "steal", "p6")
	eq(raw.progress.steal, 0, "other zones do not count")
	DailyLogic.recordEvent(raw, now, "steal", "p2")
	eq(raw.progress.steal, 1, "matching zone counts")
	DailyLogic.recordEvent(raw, now, "steal", "p2")
	eq(raw.progress.steal, 1, "steal progress caps at target")
	-- A day without a steal goal ignores steal events.
	local hatchDay = DailyLogic.goalsForDay(BASE_DAY + dayForSet(2))
	local hasSteal = false
	for _, goal in ipairs(hatchDay) do
		if goal.kind == "steal" then
			hasSteal = true
		end
	end
	check(not hasSteal, "set 2 has no steal goal")
	local otherRaw, otherNow = fresh(dayForSet(2))
	DailyLogic.recordEvent(otherRaw, otherNow, "steal", "p1")
	eq(otherRaw.progress.steal, 0, "steal ignored when not a daily goal")
end)

test("daily: earn progress counts income cents, ignores bad amounts and does not count rewards", function()
	local offset = dayForSet(1) -- earn 300
	local raw, now = fresh(offset)
	DailyLogic.recordEvent(raw, now, "earn", 120.5)
	eq(raw.progress.earn, 120.5, "fractional income counts")
	DailyLogic.recordEvent(raw, now, "earn", 0)
	DailyLogic.recordEvent(raw, now, "earn", -50)
	eq(raw.progress.earn, 120.5, "zero and negative ignored")
	DailyLogic.recordEvent(raw, now, "earn", 500)
	eq(raw.progress.earn, 300, "earn caps at target")
	local result = DailyLogic.claimGoal(raw, now, 2)
	check(result.ok == true, "earn goal claim ok")
	eq(result.reward, 150, "earn reward")
	eq(result.payout, 150, "payout excludes goal coins")
	eq(raw.progress.earn, 300, "reward coins do not add earn progress")
	DailyLogic.recordEvent(raw, now, "earn", 50)
	eq(raw.progress.earn, 300, "claimed goal no longer counts")
end)

test("daily: treadmill progress counts level-ups and resets on a new UTC day", function()
	local offset = dayForSet(2) -- treadmill goal present
	local raw, now = fresh(offset)
	DailyLogic.recordEvent(raw, now, "treadmill")
	eq(raw.progress.treadmill, 1, "one treadmill level")
	DailyLogic.recordEvent(raw, now, "treadmill")
	eq(raw.progress.treadmill, 1, "treadmill progress caps at target")
	DailyLogic.recordEvent(raw, now, "hatch")
	eq(raw.progress.hatch, 1, "hatch also counts on this day")
	local nextDay = now + DAY
	local changed = DailyLogic.ensureDay(raw, nextDay)
	eq(changed, true, "day change reports changed")
	eq(raw.progress.treadmill, 0, "treadmill progress resets on new day")
	eq(raw.progress.hatch, 0, "hatch progress resets on new day")
	for i = 1, 3 do
		eq(raw.claimed[i], false, "claimed flags reset on new day slot " .. i)
	end
	eq(raw.day, DailyLogic.dayIndex(nextDay), "stored day index follows UTC date")
end)

-- ===== 3. Claim pays once and only when complete =====
test("daily: claim rejects incomplete, invalid and repeated claims", function()
	local offset = dayForSet(1)
	local raw, now = fresh(offset)
	local early = DailyLogic.claimGoal(raw, now, 1)
	eq(early.ok, false, "incomplete claim rejected")
	eq(early.reason, "Goal not complete.", "incomplete reason")
	eq(early.payout, nil, "no payout on rejected claim")
	for _, bad in ipairs({ 0, 4, -1, 1.5, "x" }) do
		local r = DailyLogic.claimGoal(raw, now, bad)
		eq(r.ok, false, "invalid slot rejected: " .. tostring(bad))
	end
	completeGoal(raw, now, 1)
	local first = DailyLogic.claimGoal(raw, now, 1)
	eq(first.ok, true, "complete claim ok")
	eq(first.reward, 200, "hatch goal reward")
	local coins = 0
	if first.ok then
		coins += first.payout
	end
	eq(coins, 200, "first payout adds once")
	local second = DailyLogic.claimGoal(raw, now, 1)
	eq(second.ok, false, "second claim rejected")
	eq(second.reason, "Already claimed.", "repeat reason")
	eq(second.payout, nil, "repeat claim pays nothing")
	eq(raw.claimed[1], true, "claimed flag stays set")
end)

test("daily: claiming a slot does not claim the others and all three raise the streak once", function()
	local offset = dayForSet(1)
	local raw, now = fresh(offset)
	completeGoal(raw, now, 1)
	local r1 = DailyLogic.claimGoal(raw, now, 1)
	check(r1.ok == true, "first claim")
	eq(r1.allDone, false, "one goal is not all done")
	eq(raw.streak, 0, "streak waits for all three")
	eq(raw.lastDone, 0, "lastDone waits for all three")
	completeGoal(raw, now, 2)
	local r2 = DailyLogic.claimGoal(raw, now, 2)
	check(r2.ok == true, "second claim")
	eq(raw.streak, 0, "two goals do not raise streak")
	completeGoal(raw, now, 3)
	local r3 = DailyLogic.claimGoal(raw, now, 3)
	check(r3.ok == true, "third claim")
	eq(r3.allDone, true, "third claim completes the day")
	eq(raw.streak, 1, "first completed day streak 1")
	eq(raw.lastDone, raw.day, "lastDone set to today")
	eq(r3.bonus, 0, "no bonus on day 1")
	eq(r1.reward + r2.reward + r3.reward, 500, "set 1 rewards total 500")
end)

-- ===== 4. Streak raise, reset and bonuses =====
test("daily: streak keeps raising across consecutive days and pays bonuses only at 3 and 7", function()
	local raw = DailyLogic.defaultState(0)
	local startOffset = dayForSet(1)
	DailyLogic.onJoin(raw, noon(startOffset))
	local bonuses = {}
	for dayOffset = 0, 6 do
		local now = noon(startOffset + dayOffset)
		DailyLogic.onLeave(raw, now - 3600)
		DailyLogic.onJoin(raw, now)
		local paidCoins, paidBonus = completeDay(raw, now)
		eq(raw.streak, dayOffset + 1, "streak after day " .. (dayOffset + 1))
		eq(raw.lastDone, DailyLogic.dayIndex(now), "lastDone after day " .. (dayOffset + 1))
		check(paidCoins >= 500 and paidCoins <= 720, "day payout in range")
		bonuses[dayOffset + 1] = paidBonus
	end
	for day = 1, 7 do
		local expected = if day == 3 then 300 elseif day == 7 then 700 else 0
		eq(bonuses[day], expected, "bonus on day " .. day)
	end
	eq(raw.streak, 7, "seven-day streak reached")
	local view = DailyLogic.view(raw, noon(startOffset + 6))
	eq(view.marks, 7, "all seven streak marks filled")
	eq(view.nextBonus, 0, "no next bonus after day 7")
end)

test("daily: missed day resets the streak quietly and a new day starts at streak 1", function()
	local raw = DailyLogic.defaultState(0)
	local startOffset = dayForSet(1)
	DailyLogic.onJoin(raw, noon(startOffset))
	completeDay(raw, noon(startOffset))
	DailyLogic.onLeave(raw, noon(startOffset))
	DailyLogic.onJoin(raw, noon(startOffset + 1))
	completeDay(raw, noon(startOffset + 1))
	eq(raw.streak, 2, "two days in a row")
	-- Skip day 3, come back on day 4.
	local day4 = noon(startOffset + 3)
	local info = DailyLogic.onJoin(raw, day4)
	eq(raw.streak, 0, "missed day resets streak")
	eq(raw.lastDone, DailyLogic.dayIndex(noon(startOffset + 1)), "lastDone stays on the last completed day")
	eq(info.gift, DailyLogic.ComebackCoins, "two days away also gives the comeback gift")
	local view = DailyLogic.view(raw, day4)
	eq(view.streak, 0, "view shows 0 streak")
	eq(view.marks, 0, "no filled marks after reset")
	eq(view.nextBonus, 3, "next bonus is day 3 again")
	for i, goal in ipairs(view.goals) do
		eq(goal.progress, 0, "fresh progress on day 4 slot " .. i)
		eq(goal.claimed, false, "fresh claimed on day 4 slot " .. i)
	end
	check(string.find(view.goals[1].label, "miss", 1, true) == nil, "goal label has no shaming text")
	completeDay(raw, day4)
	eq(raw.streak, 1, "day after a miss starts at streak 1")
end)

test("daily: same-day rejoin keeps progress, claimed flags and does not raise the streak again", function()
	local offset = dayForSet(4)
	local raw, now = fresh(offset)
	completeGoal(raw, now, 1)
	check(DailyLogic.claimGoal(raw, now, 1).ok == true, "claim before rejoin")
	local progressBefore = raw.progress.hatch + raw.progress.steal + raw.progress.earn + raw.progress.treadmill
	local later = now + 3600
	local info = DailyLogic.onJoin(raw, later)
	eq(info.gift, 0, "same-day rejoin has no gift")
	eq(info.changed, false, "same-day rejoin does not reset the day")
	eq(raw.claimed[1], true, "claimed flag survives rejoin")
	eq(
		raw.progress.hatch + raw.progress.steal + raw.progress.earn + raw.progress.treadmill,
		progressBefore,
		"progress survives rejoin"
	)
	eq(raw.streak, 0, "rejoin before all goals does not raise streak")
	completeDay(raw, later)
	eq(raw.streak, 1, "completed day raises streak once")
	local info2 = DailyLogic.onJoin(raw, later + 60)
	eq(info2.gift, 0, "rejoin after completion has no gift")
	eq(raw.streak, 1, "rejoin after completion keeps streak at 1")
	eq(raw.claimed[1], true, "claimed flags stay after rejoin")
end)

-- ===== 5. Comeback gift =====
test("daily: comeback gift is once per return and never under 2 days", function()
	local raw = DailyLogic.defaultState(0)
	local t0 = noon(0)
	local first = DailyLogic.onJoin(raw, t0)
	eq(first.gift, 0, "fresh player gets no gift")
	eq(first.line, "", "fresh player gets no line")
	eq(raw.day, DailyLogic.dayIndex(t0), "fresh join sets today's day")
	eq(raw.lastSeen, t0, "fresh join records lastSeen")
	eq(raw.giftAt, 0, "fresh player giftAt stays 0")

	DailyLogic.onLeave(raw, t0 + 600)
	local underOne = DailyLogic.onJoin(raw, t0 + 600 + DAY - 1)
	eq(underOne.gift, 0, "one day away gives no gift")
	eq(underOne.line, "", "one day away gives no line")
	eq(raw.giftAt, 0, "no gift recorded under 2 days")

	DailyLogic.onLeave(raw, t0 + 600 + DAY)
	local oneDay = DailyLogic.onJoin(raw, t0 + 600 + 2 * DAY - 1)
	eq(oneDay.gift, 0, "just under 2 days gives no gift")

	DailyLogic.onLeave(raw, t0 + 700)
	local returnAt = t0 + 700 + 2 * DAY
	local back = DailyLogic.onJoin(raw, returnAt)
	eq(back.gift, 300, "2 days away pays 300 coins")
	eq(back.line, DailyLogic.ComebackLine, "one comeback line")
	eq(raw.giftAt, returnAt, "giftAt recorded")
	eq(raw.lastSeen, returnAt, "lastSeen moves to the return")
	eq(back.changed, true, "gift marks changed")

	local again = DailyLogic.onJoin(raw, returnAt + 10)
	eq(again.gift, 0, "immediate rejoin never stacks or repeats")
	eq(raw.giftAt, returnAt, "giftAt stays at the first gift")
	DailyLogic.onLeave(raw, returnAt + 20)
	local nextMorning = DailyLogic.onJoin(raw, returnAt + 20 + DAY)
	eq(nextMorning.gift, 0, "returning the next day gives no gift")
	eq(raw.giftAt, returnAt, "no extra gift after a short absence")
end)

test("daily: legacy save gets no false comeback gift and the gift never counts as earn progress", function()
	local legacy = SaveLogic.sanitize({ coins = 100, speed = 25, packsOpened = 4 })
	eq(legacy.daily.lastSeen, 0, "legacy save lastSeen 0")
	eq(legacy.daily.day, 0, "legacy save day 0")
	local now = noon(dayForSet(1))
	local info = DailyLogic.onJoin(legacy.daily, now)
	eq(info.gift, 0, "legacy save first join has no gift")
	eq(legacy.daily.day, DailyLogic.dayIndex(now), "legacy save day rolls to today")
	eq(legacy.daily.progress.earn, 0, "gift and join do not count as earn progress")
	local raw, t = fresh(dayForSet(1))
	DailyLogic.onLeave(raw, t)
	local back = DailyLogic.onJoin(raw, t + 2 * DAY)
	eq(back.gift, 300, "two-day absence gift")
	eq(raw.progress.earn, 0, "comeback gift is not income progress")
end)

-- ===== 6. Save round-trip =====
test("daily: daily state survives SaveLogic sanitize and a JSON round trip", function()
	local raw, now = fresh(dayForSet(2))
	completeGoal(raw, now, 1)
	check(DailyLogic.claimGoal(raw, now, 1).ok == true, "claim for save test")
	DailyLogic.recordEvent(raw, now, "hatch")
	DailyLogic.onLeave(raw, now + 500)
	local profile = SaveLogic.sanitize({
		coins = 1234.5,
		speed = 42,
		daily = raw,
	})
	eq(profile.daily.day, raw.day, "saved day")
	eq(profile.daily.streak, raw.streak, "saved streak")
	eq(profile.daily.claimed[1], true, "saved claimed 1")
	eq(profile.daily.claimed[2], false, "saved claimed 2")
	eq(profile.daily.progress.hatch, raw.progress.hatch, "saved hatch progress")
	eq(profile.daily.progress.earn, raw.progress.earn, "saved earn progress")
	eq(profile.daily.lastDone, raw.lastDone, "saved lastDone")
	eq(profile.daily.lastSeen, raw.lastSeen, "saved lastSeen")
	eq(profile.daily.giftAt, raw.giftAt, "saved giftAt")
	local json = serde.encode("json", { daily = raw })
	local decoded = serde.decode("json", json)
	local again = SaveLogic.sanitize({ daily = decoded.daily })
	for _, key in ipairs({ "hatch", "steal", "earn", "treadmill" }) do
		eq(again.daily.progress[key], raw.progress[key], "JSON progress " .. key)
	end
	for i = 1, 3 do
		eq(again.daily.claimed[i], raw.claimed[i], "JSON claimed " .. i)
	end
	eq(again.daily.day, raw.day, "JSON day")
	eq(again.daily.streak, raw.streak, "JSON streak")
	eq(again.daily.lastDone, raw.lastDone, "JSON lastDone")
	eq(again.daily.lastSeen, raw.lastSeen, "JSON lastSeen")
	eq(again.daily.giftAt, raw.giftAt, "JSON giftAt")
	local twice = SaveLogic.sanitize(again)
	eq(twice.daily.day, again.daily.day, "sanitize is stable")
end)

test("daily: bad daily fields clamp safely and the schema keeps one new field", function()
	eq(#SaveLogic.Fields, 27, "SaveLogic field count with daily, trails and summons")
	local hasDaily = false
	for _, name in ipairs(SaveLogic.Fields) do
		if name == "daily" then
			hasDaily = true
		end
	end
	check(hasDaily, "daily is a schema field")
	local bad = SaveLogic.sanitize({
		daily = {
			day = -5,
			progress = { hatch = -10, steal = 1e99, earn = "x", treadmill = 0 / 0 },
			claimed = { true, "yes", nil },
			streak = -3,
			lastDone = 1e99,
			lastSeen = -50,
			giftAt = "bad",
		},
	})
	eq(bad.daily.day, 0, "negative day clamps to 0")
	eq(bad.daily.progress.hatch, 0, "negative hatch clamps")
	eq(bad.daily.progress.steal, DailyLogic.MaxProgress, "huge steal clamps")
	eq(bad.daily.progress.earn, 0, "string earn falls back")
	eq(bad.daily.progress.treadmill, 0, "NaN treadmill falls back")
	eq(bad.daily.claimed[1], true, "true claimed kept")
	eq(bad.daily.claimed[2], false, "non-boolean claimed false")
	eq(bad.daily.claimed[3], false, "nil claimed false")
	eq(bad.daily.streak, 0, "negative streak clamps")
	eq(bad.daily.lastDone, DailyLogic.MaxDay, "huge lastDone clamps")
	eq(bad.daily.lastSeen, 0, "negative lastSeen clamps")
	eq(bad.daily.giftAt, 0, "bad giftAt falls back")
	eq(SaveLogic.sanitize({ daily = "nope" }).daily.day, 0, "non-table daily gives clean default")
end)

-- ===== 7. Panel state per case =====
test("daily: panel view for fresh, same-day, missed-day and 2-day-absent players", function()
	-- Fresh player
	local freshRaw, now = fresh(dayForSet(1))
	local v = DailyLogic.view(freshRaw, now)
	eq(v.ready, false, "fresh: no dot")
	eq(v.readyCount, 0, "fresh: ready count")
	eq(v.streak, 0, "fresh: streak 0")
	eq(v.marks, 0, "fresh: no marks")
	eq(v.nextBonus, 3, "fresh: next bonus day 3")
	eq(v.allDone, false, "fresh: not done")
	eq(#v.goals, 3, "fresh: three rows")
	check(v.resetIn > 0 and v.resetIn <= DAY, "fresh: reset time inside a day")
	for i, goal in ipairs(v.goals) do
		eq(goal.progress, 0, "fresh: progress 0 row " .. i)
		eq(goal.complete, false, "fresh: not complete row " .. i)
		eq(goal.claimed, false, "fresh: not claimed row " .. i)
		eq(goal.canClaim, false, "fresh: claim disabled row " .. i)
		check(goal.label ~= "", "fresh: row has a label " .. i)
		eq(goal.reward, DailyLogic.goalsForDay(DailyLogic.dayIndex(now))[i].reward, "fresh: reward row " .. i)
	end

	-- Same-day player with one complete unclaimed goal: dot on, CLAIM enabled.
	local sameRaw = freshRaw
	completeGoal(sameRaw, now, 1)
	local va = DailyLogic.view(sameRaw, now)
	eq(va.ready, true, "same day: dot on when a goal is ready")
	eq(va.readyCount, 1, "same day: ready count 1")
	eq(va.goals[1].complete, true, "same day: goal 1 complete")
	eq(va.goals[1].claimed, false, "same day: goal 1 unclaimed")
	eq(va.goals[1].canClaim, true, "same day: goal 1 claim enabled")
	eq(va.goals[2].canClaim, false, "same day: goal 2 claim disabled")
	check(DailyLogic.claimGoal(sameRaw, now, 1).ok == true, "same day: claim")
	local vb = DailyLogic.view(sameRaw, now)
	eq(vb.ready, false, "same day: dot off after the only ready goal is claimed")
	eq(vb.goals[1].claimed, true, "same day: goal 1 shows claimed")
	eq(vb.goals[1].canClaim, false, "same day: claimed button disabled")
	eq(vb.goals[1].progress, vb.goals[1].target, "same day: claimed bar full")
	eq(vb.streak, 0, "same day: streak still 0 until all three")

	-- Rejoining same day shows the same state.
	DailyLogic.onJoin(sameRaw, now + 1800)
	local vc = DailyLogic.view(sameRaw, now + 1800)
	eq(vc.goals[1].claimed, true, "rejoin: claimed row kept")
	eq(vc.ready, false, "rejoin: dot state kept")
	eq(vc.day, vb.day, "rejoin: same day")

	-- Missed day: quiet reset, fresh rows, no shaming.
	local missedRaw = DailyLogic.defaultState(0)
	local day0 = noon(dayForSet(1))
	DailyLogic.onJoin(missedRaw, day0)
	completeDay(missedRaw, day0)
	DailyLogic.onLeave(missedRaw, day0)
	local day2 = noon(dayForSet(1) + 2)
	DailyLogic.onJoin(missedRaw, day2)
	local vm = DailyLogic.view(missedRaw, day2)
	eq(vm.streak, 0, "missed: streak 0")
	eq(vm.marks, 0, "missed: marks empty")
	eq(vm.allDone, false, "missed: not done")
	for i, goal in ipairs(vm.goals) do
		eq(goal.progress, 0, "missed: fresh row " .. i)
		eq(goal.claimed, false, "missed: unclaimed row " .. i)
		eq(goal.canClaim, false, "missed: claim disabled row " .. i)
		check(string.find(string.lower(goal.label), "miss", 1, true) == nil, "missed: no shaming label")
	end

	-- 2-day absent player: gift paid once at join, panel still shows fresh goals.
	local absentRaw = DailyLogic.defaultState(0)
	local t0 = noon(0)
	DailyLogic.onJoin(absentRaw, t0)
	DailyLogic.onLeave(absentRaw, t0 + 100)
	local backAt = t0 + 100 + 2 * DAY
	local info = DailyLogic.onJoin(absentRaw, backAt)
	eq(info.gift, 300, "absent: 300 coin gift")
	eq(info.line, DailyLogic.ComebackLine, "absent: one line of news")
	local vab = DailyLogic.view(absentRaw, backAt)
	eq(vab.streak, 0, "absent: streak reset quietly")
	eq(vab.ready, false, "absent: dot off")
	eq(vab.goals[1].progress, 0, "absent: fresh progress")
	eq(absentRaw.giftAt, backAt, "absent: gift recorded once")
	local again = DailyLogic.onJoin(absentRaw, backAt + 30)
	eq(again.gift, 0, "absent: no stacking on the next join")
end)

test("daily: reset countdown and streak marks change around UTC midnight and streak thresholds", function()
	local dayStart = BASE_DAY * DAY
	eq(DailyLogic.dayIndex(dayStart - 1), BASE_DAY - 1, "one second before midnight is the old day")
	eq(DailyLogic.dayIndex(dayStart), BASE_DAY, "midnight starts the new day")
	eq(DailyLogic.secondsUntilReset(dayStart), DAY, "midnight resets in 24 hours")
	eq(DailyLogic.secondsUntilReset(dayStart + DAY - 1), 1, "last second resets in 1 second")
	eq(DailyLogic.secondsUntilReset(dayStart + 3600), DAY - 3600, "one hour in")
	local raw = DailyLogic.defaultState(0)
	raw.streak = 2
	raw.lastDone = DailyLogic.dayIndex(dayStart)
	local v2 = DailyLogic.view(raw, dayStart + 60)
	eq(v2.marks, 2, "two marks at streak 2")
	eq(v2.nextBonus, 3, "next bonus day 3 at streak 2")
	raw.streak = 3
	local v3 = DailyLogic.view(raw, dayStart + 60)
	eq(v3.marks, 3, "three marks at streak 3")
	eq(v3.nextBonus, 7, "next bonus day 7 at streak 3")
	raw.streak = 9
	local v9 = DailyLogic.view(raw, dayStart + 60)
	eq(v9.marks, 7, "marks cap at seven")
	eq(v9.nextBonus, 0, "no next bonus past day 7")
end)

-- ===== 8. Wiring and HUD checks =====
test("daily: server counts progress only from real events and guards ClaimDaily", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'require(ReplicatedStorage:WaitForChild("DailyLogic"))', "GameServer requires DailyLogic")
	contains(gs, 'NetGuard.check(player, "ClaimDaily", goalIndex)', "ClaimDaily is NetGuard guarded")
	contains(gs, "ClaimDaily.OnServerInvoke", "ClaimDaily handler exists")
	contains(gs, 'DailyLogic.recordEvent(data.daily, os.time(), "steal", packId)', "steal event from takePack")
	contains(gs, 'DailyLogic.recordEvent(data.daily, now, "earn", inc)', "earn event from the income tick")
	contains(gs, "onDailyEvent = function(player, kind, detail)", "daily event hook in GameServer")
	contains(gs, "DailyLogic.onJoin(data.daily, os.time())", "join hook")
	contains(gs, "DailyLogic.onLeave(data.daily, os.time())", "leave hook saves lastSeen")
	contains(gs, "DailyLogic.claimGoal(data.daily, os.time(), goalIndex)", "claim on the server")
	contains(gs, 'saveData(player, { critical = true, reason = "daily_join" })', "gift saved on join")
	contains(gs, 'saveData(player, { critical = true, reason = "daily_claim" })', "claim saved")
	check(string.find(gs, '"dailyProgress"', 1, true) == nil, "no client progress remote")
	contains(readExtracted("ServerScriptService.HatchServer.luau"), 'onDailyEvent(player, "hatch")', "hatch event site")
	contains(
		readExtracted("ServerScriptService.TreadmillServer.luau"),
		'onDailyEvent(player, "treadmill")',
		"treadmill event site"
	)
	local net = readExtracted("ReplicatedStorage.NetGuard.luau")
	contains(net, "ClaimDaily = { Rate = 5, Burst = 8 }", "ClaimDaily rate limit")
	contains(net, 'ClaimDaily = { { Kind = "int", Min = 1, Max = 3 } }', "ClaimDaily schema is only the slot")
	eq(NetGuard.check({ Name = "Test" }, "ClaimDaily", 4), false, "slot 4 rejected by NetGuard")
	eq(NetGuard.check({ Name = "Test" }, "ClaimDaily", 0), false, "slot 0 rejected by NetGuard")
	eq(NetGuard.check({ Name = "Test" }, "ClaimDaily", 2), true, "slot 2 accepted by NetGuard")
	check(StateDelta.FieldSet.dailyEarn == true, "StateDelta carries dailyEarn")
	check(StateDelta.FieldSet.daily == nil, "client cannot send a daily table")
end)

test("daily: HUD has DAILY next to UNITS, dot, panel, claim feel and 44 px controls", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'require(ReplicatedStorage:WaitForChild("DailyLogic"))', "HUD requires DailyLogic")
	contains(hud, 'WaitForChild("ClaimDaily")', "HUD uses ClaimDaily")
	contains(hud, "local ACTION_BUTTON_ORDER =", "action order list")
	contains(
		hud,
		'"PackButton",\n\t"UnitsButton",\n\t"DailyButton",\n\t"LeaderboardButton",\n\t"InvButton",\n\t"ShopButton",\n\t"IndexButton",\n\t"RebirthButton",',
		"DAILY and LEADERBOARD sit next to UNITS"
	)
	contains(hud, '"DailyButton"', "DAILY button")
	contains(hud, '"DailyDot"', "small ready dot")
	contains(hud, 'openPanel("daily")', "DAILY opens the panel")
	contains(hud, 'daily = "Daily goals"', "panel title")
	contains(hud, 'kind == "daily"', "panel branch")
	contains(hud, "buildDailyPanel()", "panel builder")
end)

test("daily: HUD look, feel and layout stay inside the locked rules", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	for _, snippet in ipairs({
		'sfx("coin")',
		"popLabel(cashValue, 1.15)",
		"showDailyBanner(",
		'"DailyBanner"',
		'"ComebackCard"',
		"glassCard(",
		'"Welcome back"',
		"math.ceil(GuiLayout.touchTargetSize(44, hudScale))",
		"updateDailyPanel(state)",
		"dailyDot.Visible = dailyView.ready",
		"DailyLogic.view(raw, os.time())",
		"Resets in ",
		'"StreakMark" .. i',
		'"GoalBar_" .. i',
		'"ClaimDaily_" .. i',
		"applyButtonStyle(r.button",
	}) do
		contains(hud, snippet, "daily HUD")
	end
	check(string.find(hud, "DailyTimer = true", 1, true) == nil, "old fake DAILY timer stays off")
	check(string.find(hud, "DailyTimer = false", 1, true) ~= nil, "old fake DAILY timer flag kept")
	-- No new sound upload id and no RenderStepped loop in the daily block.
	local block = string.sub(
		hud,
		string.find(hud, "===== Daily goals and comeback card", 1, true),
		string.find(hud, "local function buildDailyPanel", 1, true)
	)
	check(string.find(block, "RenderStepped", 1, true) == nil, "no per-frame hook in daily HUD")
	check(string.find(block, "rbxassetid", 1, true) == nil, "no new audio upload in daily HUD")
	local layout = readExtracted("ReplicatedStorage.GuiLayout.luau")
	contains(layout, "local actionCols = 4", "four action columns on every screen")
	contains(layout, "local actionRows = 2", "two action rows on every screen")
	local theme = readExtracted("ReplicatedStorage.GuiTheme.luau")
	contains(theme, "ActionCols = 4,", "GuiTheme action columns")
end)

test("daily: docs and version reflect 0.63.0 and the locked rules", function()
	eq(GameConfig.Version, "0.118.0", "GameConfig version")
	local doc = fs.readFile("../docs/DAILY_V46.md")
	contains(doc, "00:00 UTC", "doc day boundary")
	contains(doc, "daily = { day, progress, claimed, streak, lastDone, lastSeen, giftAt }", "doc save fields")
	contains(doc, "172,800", "doc comeback threshold")
	contains(doc, "| 3 | 300 |", "doc day 3 bonus")
	contains(doc, "| 7 | 700 |", "doc day 7 bonus")
	contains(doc, "no paid items", "doc lock rule")
end)

print("")
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("FAILED: " .. f)
	end
	process.exit(1)
end
