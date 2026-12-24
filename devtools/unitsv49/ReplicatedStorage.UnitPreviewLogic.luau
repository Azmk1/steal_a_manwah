-- UnitPreviewLogic: pure rules for the 0.49.0 live unit previews on UNITS cards and the detail page.
-- No Roblox APIs, so Lune tests load this exact file.
--  - which cards are visible in the grid
--  - which viewers get a live 3D model (cap 6; detail viewer first)
--  - SLOW MODE shows rendered stills and keeps zero live 3D viewers
--  - turn speed (about one turn every 7 seconds, continuous, no snap)
--  - pool and server preview reconciliation / close cleanup

local UnitPreviewLogic = {}

UnitPreviewLogic.MAX_LIVE = 6
UnitPreviewLogic.SLOW_LIVE_CAP = 0
UnitPreviewLogic.TURN_PERIOD = 7.0
UnitPreviewLogic.TURN_DEGREES_PER_SECOND = 360 / UnitPreviewLogic.TURN_PERIOD
UnitPreviewLogic.IDLE_CLIP = "idle"
UnitPreviewLogic.CAP = 6

local function cleanNumber(value, fallback)
	local n = tonumber(value)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return fallback or 0
	end
	return n
end

-- Live 3D viewer cap for normal mode or SLOW MODE.
function UnitPreviewLogic.capFor(slowMode)
	if slowMode == true then
		return UnitPreviewLogic.SLOW_LIVE_CAP
	end
	return UnitPreviewLogic.MAX_LIVE
end

function UnitPreviewLogic.isSlowMode(value)
	return value == true
end

-- SLOW MODE shows the pre-rendered still image instead of a live turning model.
function UnitPreviewLogic.isStillMode(slowMode)
	return slowMode == true
end

-- Degrees per second of the continuous model yaw. Zero in SLOW MODE.
function UnitPreviewLogic.turnSpeed(slowMode)
	if slowMode == true then
		return 0
	end
	return UnitPreviewLogic.TURN_DEGREES_PER_SECOND
end

function UnitPreviewLogic.turnPeriod()
	return UnitPreviewLogic.TURN_PERIOD
end

-- Advance a slowly turning angle. Wrap at 360 degrees: the loop point is continuous.
function UnitPreviewLogic.advanceAngle(angle, dt, slowMode)
	local a = cleanNumber(angle, 0) % 360
	local step = cleanNumber(dt, 0)
	if slowMode == true or step <= 0 then
		return a
	end
	return (a + step * UnitPreviewLogic.TURN_DEGREES_PER_SECOND) % 360
end

-- Axis-aligned rectangle overlap. Rects are { x, y, w, h } in the same coordinate space.
function UnitPreviewLogic.rectsIntersect(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	local aw = cleanNumber(a.w, 0)
	local ah = cleanNumber(a.h, 0)
	local bw = cleanNumber(b.w, 0)
	local bh = cleanNumber(b.h, 0)
	if aw <= 0 or ah <= 0 or bw <= 0 or bh <= 0 then
		return false
	end
	local ax, ay = cleanNumber(a.x, 0), cleanNumber(a.y, 0)
	local bx, by = cleanNumber(b.x, 0), cleanNumber(b.y, 0)
	return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
end

-- Ordered 1-based indices of card rects that intersect the visible grid rect.
function UnitPreviewLogic.visibleIndices(rects, view)
	local visible = {}
	if type(rects) ~= "table" or type(view) ~= "table" then
		return visible
	end
	for index, rect in ipairs(rects) do
		if UnitPreviewLogic.rectsIntersect(rect, view) then
			table.insert(visible, index)
		end
	end
	return visible
end

local function addItemUnique(list, item, seenKeys)
	if not seenKeys[item.key] then
		seenKeys[item.key] = true
		table.insert(list, item)
	end
end

local function addCardIdUnique(list, seen, cardId)
	if type(cardId) == "string" and cardId ~= "" and not seen[cardId] then
		seen[cardId] = true
		table.insert(list, cardId)
	end
end

-- Build the viewer plan.
-- args = {
--   entries = { { uid = ..., cardId = ... }, ... }, -- sorted unit list
--   visible = { 1, 3, ... }, -- visible indices from visibleIndices
--   detail = true/false, selectedUid = uid, slowMode = true/false,
-- }
-- Priority: detail viewer first, then visible grid cards in order.
-- Normal mode: live list capped at 6. SLOW MODE: live empty, still list has detail + visible cards.
function UnitPreviewLogic.buildPlan(args)
	args = type(args) == "table" and args or {}
	local entries = type(args.entries) == "table" and args.entries or {}
	local slow = args.slowMode == true
	local cap = UnitPreviewLogic.capFor(slow)
	local live = {}
	local still = {}
	local liveKeys = {}
	local stillKeys = {}

	local function findEntry(uid)
		if uid == nil then
			return nil
		end
		for _, entry in ipairs(entries) do
			if type(entry) == "table" and entry.uid == uid then
				return entry
			end
		end
		return nil
	end

	local detailEntry = nil
	if args.detail == true then
		detailEntry = findEntry(args.selectedUid)
		if detailEntry then
			local item = {
				key = "detail",
				uid = detailEntry.uid,
				cardId = detailEntry.cardId,
				kind = "detail",
			}
			if slow then
				addItemUnique(still, item, stillKeys)
			elseif #live < cap then
				addItemUnique(live, item, liveKeys)
			end
		end
	end

	local visible = type(args.visible) == "table" and args.visible or {}
	for _, rawIndex in ipairs(visible) do
		local index = math.floor(cleanNumber(rawIndex, 0))
		local entry = entries[index]
		if type(entry) == "table" then
			local item = {
				key = "card:" .. tostring(entry.uid),
				uid = entry.uid,
				cardId = entry.cardId,
				kind = "card",
			}
			if slow then
				addItemUnique(still, item, stillKeys)
			elseif #live < cap then
				addItemUnique(live, item, liveKeys)
			end
		end
	end

	local liveCardIds = {}
	local stillCardIds = {}
	local liveSeen, stillSeen = {}, {}
	for _, item in ipairs(live) do
		addCardIdUnique(liveCardIds, liveSeen, item.cardId)
	end
	for _, item in ipairs(still) do
		addCardIdUnique(stillCardIds, stillSeen, item.cardId)
	end

	return {
		slowMode = slow,
		stillMode = slow,
		cap = cap,
		live = live,
		still = still,
		liveCardIds = liveCardIds,
		stillCardIds = stillCardIds,
		liveCount = #live,
		stillCount = #still,
	}
end

-- Pool of live ViewportFrame viewers: pool is a map key -> { key, uid, cardId, kind }.
function UnitPreviewLogic.newPool()
	return {}
end

-- Compare the active pool with a plan: release stale/changed keys, create missing keys, keep matches.
function UnitPreviewLogic.reconcile(pool, plan)
	pool = type(pool) == "table" and pool or {}
	local wanted = {}
	local order = {}
	local live = (type(plan) == "table" and plan.live) or {}
	for _, item in ipairs(live) do
		if type(item) == "table" and type(item.key) == "string" then
			wanted[item.key] = item
			table.insert(order, item.key)
		end
	end
	local release = {}
	local keep = {}
	local create = {}
	for key, current in pairs(pool) do
		local want = wanted[key]
		if
			type(want) ~= "table"
			or current.uid ~= want.uid
			or current.cardId ~= want.cardId
			or current.kind ~= want.kind
		then
			table.insert(release, key)
		end
	end
	table.sort(release)
	for _, key in ipairs(order) do
		local want = wanted[key]
		local current = pool[key]
		if
			type(current) == "table"
			and current.uid == want.uid
			and current.cardId == want.cardId
			and current.kind == want.kind
		then
			table.insert(keep, want)
		else
			table.insert(create, want)
		end
	end
	return {
		release = release,
		create = create,
		keep = keep,
		active = #order,
	}
end

-- Compare the server preview card ids we asked for with the plan's live card ids.
function UnitPreviewLogic.reconcileCardIds(activeCardIds, wantedCardIds)
	local active = type(activeCardIds) == "table" and activeCardIds or {}
	local wanted = type(wantedCardIds) == "table" and wantedCardIds or {}
	local activeSet, wantedSet = {}, {}
	for _, id in ipairs(active) do
		if type(id) == "string" and id ~= "" then
			activeSet[id] = true
		end
	end
	for _, id in ipairs(wanted) do
		if type(id) == "string" and id ~= "" then
			wantedSet[id] = true
		end
	end
	local request, drop, keep = {}, {}, {}
	local seen = {}
	for _, id in ipairs(wanted) do
		if type(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			if activeSet[id] then
				table.insert(keep, id)
			else
				table.insert(request, id)
			end
		end
	end
	for _, id in ipairs(active) do
		if type(id) == "string" and id ~= "" and not wantedSet[id] then
			table.insert(drop, id)
		end
	end
	return { request = request, drop = drop, keep = keep }
end

-- Panel close: every live viewer and every server preview card model must be released.
function UnitPreviewLogic.closeCleanup(pool, activeCardIds)
	local keys = {}
	for key in pairs(type(pool) == "table" and pool or {}) do
		table.insert(keys, key)
	end
	table.sort(keys)
	local cards = {}
	for _, id in ipairs(type(activeCardIds) == "table" and activeCardIds or {}) do
		table.insert(cards, id)
	end
	return {
		release = keys,
		dropCardIds = cards,
		requestNone = #keys > 0 or #cards > 0,
		active = 0,
	}
end

return UnitPreviewLogic
