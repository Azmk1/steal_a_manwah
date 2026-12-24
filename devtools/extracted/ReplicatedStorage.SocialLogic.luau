--!strict
-- SocialLogic: pure score and showcase rules for the 0.50.0 leaderboard + plot pedestal pass.
-- Server only reads saved DataStore/player data for scores; this module clamps every value
-- to a finite, non-negative number and decides when an ordered-store write is allowed.

local SocialLogic = {}

SocialLogic.DataStoreName = "ManhwaPackLeaderboard_v1"
SocialLogic.TopN = 10
SocialLogic.ScoreScale = 100
SocialLogic.MaxIncome = 1e9
SocialLogic.WriteInterval = 30
SocialLogic.RefreshInterval = 15
SocialLogic.WritePollSeconds = 5
SocialLogic.MaxAttempts = 3
SocialLogic.RetryDelays = { 1, 2 }
SocialLogic.MaxRankScan = 1000
SocialLogic.PageSize = 100
SocialLogic.NameMax = 32

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

SocialLogic.isFinite = isFinite

local function finiteNumber(value: any): number?
	if not isFinite(value) then
		return nil
	end
	return value :: number
end

-- Finite, non-negative income clamped to the leaderboard ceiling. Bad input becomes 0.
function SocialLogic.clampIncome(value: any): number
	local n = finiteNumber(tonumber(value))
	if not n or n < 0 then
		return 0
	end
	if n > SocialLogic.MaxIncome then
		return SocialLogic.MaxIncome
	end
	return n
end

-- OrderedDataStore stores integers only: income per second scaled to integer hundredths.
function SocialLogic.scoreToStore(value: any): number
	return math.floor(SocialLogic.clampIncome(value) * SocialLogic.ScoreScale)
end

-- 0.74.0: UpdateAsync merge for the ordered store. Two servers writing the same key at once
-- must not overwrite a higher rank with a lower value, so keep the higher non-negative integer.
-- Bad old values (nil, text, NaN, negative) are ignored and the incoming value wins.
function SocialLogic.mergeStoreValue(oldValue: any, incomingValue: any): number
	local rawIncoming = finiteNumber(tonumber(incomingValue))
	local incoming: number = if rawIncoming and rawIncoming >= 0 then math.floor(rawIncoming) else 0
	local previous = finiteNumber(tonumber(oldValue))
	if previous and previous > incoming then
		return math.floor(previous)
	end
	return incoming
end

function SocialLogic.storeToScore(value: any): number
	local n = finiteNumber(tonumber(value))
	if not n or n <= 0 then
		return 0
	end
	return math.floor(n) / SocialLogic.ScoreScale
end

-- Never publish a zero score to the ordered store.
function SocialLogic.shouldPublishScore(value: any): boolean
	return SocialLogic.scoreToStore(value) > 0
end

local function cleanName(value: any, fallback: string): string
	if type(value) ~= "string" then
		return fallback
	end
	local trimmed = string.sub(value, 1, SocialLogic.NameMax)
	if trimmed == "" then
		return fallback
	end
	return trimmed
end

SocialLogic.cleanName = cleanName

local function validUserId(value: any): number?
	local n = finiteNumber(tonumber(value))
	if not n then
		return nil
	end
	n = math.floor(n)
	if n <= 0 then
		return nil
	end
	return n
end

SocialLogic.validUserId = validUserId

local function normalizeEntry(raw: any): { userId: number, name: string, income: number }?
	if type(raw) ~= "table" then
		return nil
	end
	local userId = validUserId(raw.userId or raw.UserId or raw.key)
	if not userId then
		return nil
	end
	local income = 0
	if raw.income ~= nil then
		income = SocialLogic.clampIncome(raw.income)
	elseif raw.value ~= nil then
		income = SocialLogic.storeToScore(raw.value)
	end
	local name = cleanName(raw.name or raw.displayName, "Player " .. tostring(userId))
	return { userId = userId, name = name, income = income }
end

SocialLogic.normalizeEntry = normalizeEntry

local function incomeBefore(a: { userId: number, income: number }, b: { userId: number, income: number }): boolean
	if a.income ~= b.income then
		return a.income > b.income
	end
	return a.userId < b.userId
end

-- Sanitize, de-duplicate by userId (keep the highest income) and sort:
-- income per second descending, then lower userId first so ties are stable.
function SocialLogic.sortEntries(entries: any): { { userId: number, name: string, income: number } }
	local byUser: { [number]: { userId: number, name: string, income: number } } = {}
	local order: { number } = {}
	if type(entries) == "table" then
		for _, raw in ipairs(entries) do
			local entry = normalizeEntry(raw)
			if entry then
				local existing = byUser[entry.userId]
				if existing then
					if entry.income > existing.income then
						byUser[entry.userId] = entry
					end
				else
					byUser[entry.userId] = entry
					table.insert(order, entry.userId)
				end
			end
		end
	end
	local sorted: { { userId: number, name: string, income: number } } = {}
	for _, userId in ipairs(order) do
		local entry = byUser[userId]
		if entry then
			table.insert(sorted, entry)
		end
	end
	table.sort(sorted, incomeBefore)
	return sorted
end

function SocialLogic.topEntries(
	entries: any,
	limit: number?
): { { rank: number, userId: number, name: string, income: number } }
	local n = if isFinite(limit) then limit :: number else SocialLogic.TopN
	if n < 0 then
		n = SocialLogic.TopN
	end
	n = math.floor(n)
	local sorted = SocialLogic.sortEntries(entries)
	local top = {}
	for i = 1, math.min(n, #sorted) do
		local entry = sorted[i]
		table.insert(top, {
			rank = i,
			userId = entry.userId,
			name = entry.name,
			income = entry.income,
		})
	end
	return top
end

-- Rank for one viewer, including when the viewer is outside the top 10 or not in entries yet.
-- The viewer's income always comes from server data (not from entries/clients).
function SocialLogic.ownRank(entries: any, userId: any, ownIncome: any, ownName: any?): any?
	local uid = validUserId(userId)
	if not uid then
		return nil
	end
	local sorted = SocialLogic.sortEntries(entries)
	local existing = nil
	local existingIndex = nil
	for i, entry in ipairs(sorted) do
		if entry.userId == uid then
			existing = entry
			existingIndex = i
			break
		end
	end
	local fallbackName = if existing then existing.name else "Player " .. tostring(uid)
	local viewer = {
		userId = uid,
		name = cleanName(ownName, fallbackName),
		income = SocialLogic.clampIncome(ownIncome),
	}
	if existingIndex then
		sorted[existingIndex] = viewer
	else
		table.insert(sorted, viewer)
	end
	table.sort(sorted, incomeBefore)
	for i, entry in ipairs(sorted) do
		if entry.userId == uid then
			return {
				rank = i,
				total = #sorted,
				entry = entry,
			}
		end
	end
	return nil
end

-- Full payload for the board and HUD panel. Empty when no player has a score yet.
function SocialLogic.buildBoard(entries: any, viewer: any?): any
	local sorted = SocialLogic.sortEntries(entries)
	local top = {}
	for i = 1, math.min(SocialLogic.TopN, #sorted) do
		local entry = sorted[i]
		top[i] = {
			rank = i,
			userId = entry.userId,
			name = entry.name,
			income = entry.income,
		}
	end
	local empty = #sorted == 0
	local totalScores = #sorted
	local own = nil
	if type(viewer) == "table" then
		local uid = validUserId(viewer.userId)
		if uid then
			local name = cleanName(viewer.name, "Player " .. tostring(uid))
			local income = SocialLogic.clampIncome(viewer.income)
			if income > 0 then
				-- Upsert the viewer into a copy so the top 10 also reflects the live saved income.
				local withViewer = {}
				local replaced = false
				for _, entry in ipairs(sorted) do
					if entry.userId == uid then
						table.insert(withViewer, { userId = uid, name = name, income = income })
						replaced = true
					else
						table.insert(withViewer, entry)
					end
				end
				if not replaced then
					table.insert(withViewer, { userId = uid, name = name, income = income })
				end
				table.sort(withViewer, incomeBefore)
				top = {}
				for i = 1, math.min(SocialLogic.TopN, #withViewer) do
					local entry = withViewer[i]
					top[i] = {
						rank = i,
						userId = entry.userId,
						name = entry.name,
						income = entry.income,
					}
				end
				empty = false
				totalScores = #withViewer
				local rank = 0
				for i, entry in ipairs(withViewer) do
					if entry.userId == uid then
						rank = i
						break
					end
				end
				own = {
					rank = rank,
					total = #withViewer,
					userId = uid,
					name = name,
					income = income,
				}
			else
				-- A zero-income player stays unranked and does not appear on the top 10.
				local total = #sorted
				for _, entry in ipairs(sorted) do
					if entry.userId == uid then
						total -= 1
						break
					end
				end
				totalScores = total
				own = {
					rank = 0,
					total = total,
					userId = uid,
					name = name,
					income = 0,
				}
			end
		end
	end
	return {
		top = top,
		own = own,
		empty = empty,
		total = totalScores,
		updatedAt = os.time(),
	}
end

-- Throttled write schedule. lastWriteAt nil means this player has never been written.
function SocialLogic.shouldWrite(lastWriteAt: any, now: any, interval: number?): boolean
	if not isFinite(now) then
		return false
	end
	if lastWriteAt == nil then
		return true
	end
	if not isFinite(lastWriteAt) then
		return true
	end
	local wait = if isFinite(interval) then interval :: number else SocialLogic.WriteInterval
	if wait <= 0 then
		wait = SocialLogic.WriteInterval
	end
	local nowN = now :: number
	local lastN = lastWriteAt :: number
	return (nowN - lastN) >= wait
end

-- Backoff delay in seconds before retry number `attempt` (1-based next attempt).
function SocialLogic.retryDelay(attempt: any): number
	local n = math.floor(tonumber(attempt) or 1)
	if n < 1 then
		n = 1
	end
	local delays = SocialLogic.RetryDelays
	if n > #delays then
		n = #delays
	end
	return delays[n]
end

-- Pick the highest-income unit for a pedestal. Ties go to the lower uid.
-- incomeFor(unit) is injected so the server can include the owner's rebirth multiplier.
function SocialLogic.pickBestUnit(units: any, incomeFor: (any) -> any): any?
	if type(units) ~= "table" or type(incomeFor) ~= "function" then
		return nil
	end
	local best = nil
	local bestIncome = 0
	local bestUid = math.huge
	for _, unit in ipairs(units) do
		if type(unit) == "table" then
			local ok, raw = pcall(incomeFor, unit)
			local income = if ok then SocialLogic.clampIncome(raw) else 0
			local unitTable = unit :: any
			local uidRaw = finiteNumber(tonumber(unitTable.uid))
			local uid = if uidRaw then uidRaw else math.huge
			if income > 0 then
				if income > bestIncome or (income == bestIncome and uid < bestUid) then
					best = unit
					bestIncome = income
					bestUid = uid
				end
			end
		end
	end
	return best
end

return SocialLogic
