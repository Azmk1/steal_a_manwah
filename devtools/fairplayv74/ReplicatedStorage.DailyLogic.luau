--!strict
-- DailyLogic: pure rules for daily goals, daily streak and the comeback gift (0.46.0).
-- No Roblox APIs, so the Lune tests load this file directly. Every rule takes `now` (unix seconds).
-- Day boundary is UTC midnight: day index = floor(now / 86400).

local DailyLogic = {}

DailyLogic.DaySeconds = 86400
DailyLogic.ComebackDays = 2
DailyLogic.ComebackSeconds = 172800
DailyLogic.ComebackCoins = 300
DailyLogic.ComebackLine = "Daily Goals are here: three small goals each day, plus a streak bonus at day 3 and day 7."
DailyLogic.StreakBonus = { [3] = 300, [7] = 700 }
DailyLogic.MaxProgress = 1000000
DailyLogic.MaxDay = 10000000
DailyLogic.MaxStreak = 100000
-- 0.74.0: server clocks can differ by a few seconds around UTC midnight. The saved day index
-- never rolls backward (a lagging server keeps the claimed day), a new day only starts this many
-- seconds after UTC midnight (servers within that skew agree on the day), and a saved day more
-- than MaxClockSkewDays ahead of the server clock is a bad record reset to today.
DailyLogic.ClockSkewSeconds = 10
DailyLogic.MaxClockSkewDays = 1

-- Same order as GameConfig.ZoneNames: index = pack zone number (p1..p6).
DailyLogic.ZoneNames = {
	"Newsstand Alley",
	"Bookstore Row",
	"Print House",
	"Webtoon Studio",
	"Archive Tower",
	"Finale Spire",
}

-- Six goal sets rotate by dayIndex % 6. Same set for every player on the same UTC day.
-- zone is the pack id of the named zone (p1..p6) for kind = "steal".
DailyLogic.GoalSets = {
	{
		{ id = "hatch_3", kind = "hatch", target = 3, reward = 200 },
		{ id = "earn_300", kind = "earn", target = 300, reward = 150 },
		{ id = "steal_p1", kind = "steal", zone = "p1", target = 1, reward = 150 },
	},
	{
		{ id = "hatch_3", kind = "hatch", target = 3, reward = 200 },
		{ id = "treadmill_1", kind = "treadmill", target = 1, reward = 250 },
		{ id = "earn_400", kind = "earn", target = 400, reward = 180 },
	},
	{
		{ id = "steal_p2", kind = "steal", zone = "p2", target = 1, reward = 150 },
		{ id = "treadmill_1", kind = "treadmill", target = 1, reward = 250 },
		{ id = "earn_500", kind = "earn", target = 500, reward = 200 },
	},
	{
		{ id = "hatch_4", kind = "hatch", target = 4, reward = 250 },
		{ id = "steal_p3", kind = "steal", zone = "p3", target = 1, reward = 180 },
		{ id = "earn_600", kind = "earn", target = 600, reward = 220 },
	},
	{
		{ id = "treadmill_1", kind = "treadmill", target = 1, reward = 250 },
		{ id = "steal_p4", kind = "steal", zone = "p4", target = 1, reward = 200 },
		{ id = "earn_700", kind = "earn", target = 700, reward = 240 },
	},
	{
		{ id = "hatch_4", kind = "hatch", target = 4, reward = 250 },
		{ id = "treadmill_1", kind = "treadmill", target = 1, reward = 250 },
		{ id = "steal_p5", kind = "steal", zone = "p5", target = 1, reward = 220 },
	},
}

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function clampNumber(value: any, minValue: number, maxValue: number, fallback: number): number
	if not finite(value) then
		return fallback
	end
	if value < minValue then
		return minValue
	end
	if value > maxValue then
		return maxValue
	end
	return value
end

local function clampInt(value: any, minValue: number, maxValue: number, fallback: number): number
	return math.floor(clampNumber(value, minValue, maxValue, fallback))
end

local function commaNumber(value: number): string
	local text = tostring(math.floor(value))
	local out = text
	while true do
		local replaced
		out, replaced = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
		if replaced == 0 then
			break
		end
	end
	return out
end

local function goalLabel(goal: any): string
	if goal.kind == "hatch" then
		return "Hatch " .. tostring(goal.target) .. " units"
	elseif goal.kind == "steal" then
		local zoneNumber = tonumber(string.sub(tostring(goal.zone), 2)) or 0
		local zoneName = DailyLogic.ZoneNames[zoneNumber] or tostring(goal.zone)
		return "Steal a pack from " .. zoneName
	elseif goal.kind == "earn" then
		return "Earn $" .. commaNumber(goal.target) .. " from income"
	elseif goal.kind == "treadmill" then
		if goal.target == 1 then
			return "Run a treadmill level"
		end
		return "Run " .. tostring(goal.target) .. " treadmill levels"
	end
	return tostring(goal.id)
end

-- UTC day index for unix seconds.
function DailyLogic.dayIndex(now: number): number
	local t = if finite(now) then now else 0
	return math.floor(t / DailyLogic.DaySeconds)
end

function DailyLogic.secondsUntilReset(now: number): number
	local t = if finite(now) then now else 0
	return math.max(0, (DailyLogic.dayIndex(t) + 1) * DailyLogic.DaySeconds - math.floor(t))
end

function DailyLogic.setForDay(day: number): number
	local count = #DailyLogic.GoalSets
	return ((math.floor(day) % count) + count) % count + 1
end

-- The three goals for a UTC day, as fresh tables with a display label.
function DailyLogic.goalsForDay(day: number): { any }
	local set = DailyLogic.GoalSets[DailyLogic.setForDay(day)]
	local out = {}
	for i, goal in ipairs(set) do
		local g: any = goal
		out[i] = {
			id = g.id,
			kind = g.kind,
			zone = g.zone,
			target = g.target,
			reward = g.reward,
			label = goalLabel(g),
		}
	end
	return out
end

function DailyLogic.defaultState(now: number?): any
	return {
		day = DailyLogic.dayIndex(now or 0),
		progress = { hatch = 0, steal = 0, earn = 0, treadmill = 0 },
		claimed = { false, false, false },
		streak = 0,
		lastDone = 0,
		lastSeen = 0,
		giftAt = 0,
	}
end

-- Safe clean copy of a saved daily table. Bad input gives safe defaults.
function DailyLogic.sanitizeDaily(saved: any): any
	if type(saved) ~= "table" then
		return DailyLogic.defaultState(0)
	end
	local rawProgress = if type(saved.progress) == "table" then saved.progress else {}
	local rawClaimed = if type(saved.claimed) == "table" then saved.claimed else {}
	local claimed = {}
	for i = 1, 3 do
		claimed[i] = rawClaimed[i] == true
	end
	local day = clampInt(saved.day, 0, DailyLogic.MaxDay, 0)
	return {
		day = day,
		progress = {
			hatch = clampNumber(rawProgress.hatch, 0, DailyLogic.MaxProgress, 0),
			steal = clampNumber(rawProgress.steal, 0, DailyLogic.MaxProgress, 0),
			earn = clampNumber(rawProgress.earn, 0, DailyLogic.MaxProgress, 0),
			treadmill = clampNumber(rawProgress.treadmill, 0, DailyLogic.MaxProgress, 0),
		},
		claimed = claimed,
		streak = clampInt(saved.streak, 0, DailyLogic.MaxStreak, 0),
		lastDone = clampInt(saved.lastDone, 0, DailyLogic.MaxDay, 0),
		lastSeen = clampNumber(saved.lastSeen, 0, 1e11, 0),
		giftAt = clampNumber(saved.giftAt, 0, 1e11, 0),
	}
end

-- Roll the record to the UTC day of `now`. A missed day resets the streak quietly.
-- Returns true when the day changed (progress and claimed flags reset).
-- 0.74.0 cross-server clock skew guard: the saved day index is monotonic. If this server's
-- clock is behind the saved day (a server whose clock has not reached UTC midnight yet), the
-- record keeps the saved day and its claimed flags, so a player cannot claim daily again by
-- hopping to a server whose clock differs. A saved day more than MaxClockSkewDays ahead of
-- the server clock is a bad record and is reset to today.
function DailyLogic.ensureDay(raw: any, now: number): boolean
	local today = DailyLogic.dayIndex(now)
	if raw.day == today then
		return false
	end
	if raw.day > today then
		if raw.day <= today + DailyLogic.MaxClockSkewDays then
			return false
		end
		raw.day = today
		raw.progress = { hatch = 0, steal = 0, earn = 0, treadmill = 0 }
		raw.claimed = { false, false, false }
		return true
	end
	if finite(now) and now < (raw.day + 1) * DailyLogic.DaySeconds + DailyLogic.ClockSkewSeconds then
		-- Ahead-clock guard: hold the saved day until the new UTC day is ClockSkewSeconds old.
		return false
	end
	if raw.streak > 0 and raw.lastDone < today - 1 then
		raw.streak = 0
	end
	raw.day = today
	raw.progress = { hatch = 0, steal = 0, earn = 0, treadmill = 0 }
	raw.claimed = { false, false, false }
	return true
end

-- Count one real server event toward today's goal of the same kind.
-- kind: "hatch" | "steal" (detail = pack id) | "earn" (detail = coin amount) | "treadmill".
-- Returns true when the record changed (day rollover or progress moved).
function DailyLogic.recordEvent(raw: any, now: number, kind: string, detail: any?): boolean
	local changed = DailyLogic.ensureDay(raw, now)
	local goals = DailyLogic.goalsForDay(raw.day)
	for i, goal in ipairs(goals) do
		if goal.kind == kind and raw.claimed[i] ~= true then
			local amount = 0
			if kind == "steal" then
				if detail == goal.zone then
					amount = 1
				end
			elseif kind == "earn" then
				local value = tonumber(detail)
				if value ~= nil and finite(value) and value > 0 then
					amount = value
				end
			else
				amount = 1
			end
			if amount > 0 then
				local before = raw.progress[kind]
				local after = math.min(goal.target, before + amount)
				if after ~= before then
					raw.progress[kind] = after
					changed = true
				end
			end
		end
	end
	return changed
end

local function progressFor(raw: any, goal: any): number
	local value = raw.progress[goal.kind]
	if not finite(value) then
		return 0
	end
	return math.min(goal.target, math.max(0, value))
end

-- Claim goal slot 1..3. Pays only when complete and not claimed yet. Mutates `raw`, adds no coins
-- itself: the caller adds result.reward + result.bonus to the player's coins.
function DailyLogic.claimGoal(raw: any, now: number, index: any): any
	DailyLogic.ensureDay(raw, now)
	local value = tonumber(index)
	if value == nil or value ~= value or value == math.huge or value == -math.huge then
		return { ok = false, reason = "Unknown daily goal." }
	end
	local slot = math.floor(value)
	if slot ~= value or slot < 1 or slot > 3 then
		return { ok = false, reason = "Unknown daily goal." }
	end
	local goals = DailyLogic.goalsForDay(raw.day)
	local goal = goals[slot]
	if raw.claimed[slot] == true then
		return { ok = false, reason = "Already claimed.", goal = goal }
	end
	if progressFor(raw, goal) < goal.target then
		return { ok = false, reason = "Goal not complete.", goal = goal }
	end
	raw.claimed[slot] = true
	local allDone = raw.claimed[1] == true and raw.claimed[2] == true and raw.claimed[3] == true
	local bonus = 0
	if allDone then
		local previousDone = raw.lastDone
		raw.lastDone = raw.day
		if previousDone == raw.day - 1 then
			raw.streak = raw.streak + 1
		else
			raw.streak = 1
		end
		bonus = DailyLogic.StreakBonus[raw.streak] or 0
	end
	return {
		ok = true,
		goal = goal,
		goalIndex = slot,
		reward = goal.reward,
		bonus = bonus,
		payout = goal.reward + bonus,
		allDone = allDone,
		streak = raw.streak,
		label = goal.label,
	}
end

-- Join hook: roll the day, pay one comeback gift when the saved lastSeen is 2+ days old,
-- then set lastSeen = now so the gift can never stack or repeat on the same return.
function DailyLogic.onJoin(raw: any, now: number): any
	local changed = DailyLogic.ensureDay(raw, now)
	local gift = 0
	local away = 0
	if finite(raw.lastSeen) and raw.lastSeen > 0 then
		away = now - raw.lastSeen
		if away >= DailyLogic.ComebackSeconds then
			gift = DailyLogic.ComebackCoins
			raw.giftAt = now
		end
	end
	raw.lastSeen = now
	return {
		gift = gift,
		left = 0,
		line = if gift > 0 then DailyLogic.ComebackLine else "",
		awaySeconds = away,
		changed = changed or gift > 0,
	}
end

-- Leave hook: save the leave time so absence is measured from when the player left.
function DailyLogic.onLeave(raw: any, now: number)
	DailyLogic.ensureDay(raw, now)
	raw.lastSeen = now
end

-- Read-only view for the HUD. Uses a clean copy and rolls the day for display only.
function DailyLogic.view(raw: any, now: number): any
	local copy = DailyLogic.sanitizeDaily(raw)
	DailyLogic.ensureDay(copy, now)
	local goals = DailyLogic.goalsForDay(copy.day)
	local outGoals = {}
	local ready = false
	local readyCount = 0
	local allDone = true
	for i, goal in ipairs(goals) do
		local progress = progressFor(copy, goal)
		local claimed = copy.claimed[i] == true
		local complete = progress >= goal.target
		local canClaim = complete and not claimed
		if canClaim then
			ready = true
			readyCount += 1
		end
		if not claimed then
			allDone = false
		end
		outGoals[i] = {
			id = goal.id,
			kind = goal.kind,
			zone = goal.zone,
			label = goal.label,
			target = goal.target,
			reward = goal.reward,
			progress = progress,
			claimed = claimed,
			complete = complete,
			canClaim = canClaim,
		}
	end
	local streak = math.max(0, math.floor(copy.streak))
	local marks = math.min(streak, 7)
	local nextBonus = 0
	if streak < 3 then
		nextBonus = 3
	elseif streak < 7 then
		nextBonus = 7
	end
	return {
		day = copy.day,
		goals = outGoals,
		streak = streak,
		marks = marks,
		nextBonus = nextBonus,
		bonusAt3 = DailyLogic.StreakBonus[3],
		bonusAt7 = DailyLogic.StreakBonus[7],
		allDone = allDone,
		ready = ready,
		readyCount = readyCount,
		resetIn = DailyLogic.secondsUntilReset(now),
		lastDone = copy.lastDone,
	}
end

return DailyLogic
