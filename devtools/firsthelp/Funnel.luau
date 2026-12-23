--!strict
-- Funnel: one place to record first-session funnel events on the server.
-- No external web calls and no third-party analytics: events live in a capped in-memory table
-- per player (plus a capped archive for export). Call Funnel.log(player, event, data) from the
-- real gameplay code paths. Each event is recorded at most once per player per session
-- (guide_step once per step). Funnel.exportLines() turns the archive into JSON Lines text that
-- devtools/funnel_report.mjs can read as a saved log file.

export type FunnelData = { [string]: any }

export type FunnelEntry = {
	event: string,
	userId: number,
	name: string,
	at: number,
	data: FunnelData,
}

type PlayerRecord = {
	userId: number,
	name: string,
	joinedAt: number,
	seen: { [string]: boolean },
	entries: { FunnelEntry },
}

local Funnel = {}

Funnel.Events = {
	"join",
	"guide_step",
	"guide_done",
	"first_pull",
	"first_hatch",
	"first_unit_placed",
	"first_rebirth",
	"session_end",
}

local knownEvents: { [string]: boolean } = {}
for _, name in ipairs(Funnel.Events) do
	knownEvents[name] = true
end

-- Per-player cap and archive cap. Tests may lower MaxEntries to check the cap.
Funnel.MaxEntries = 200
Funnel.MaxArchiveEntries = 2000
Funnel.MaxDataKeys = 12

local records: { [any]: PlayerRecord } = {}
local archive: { FunnelEntry } = {}

local function playerInfo(player: any): (number, string)
	local userId, name = 0, "unknown"
	if player ~= nil then
		pcall(function()
			if type(player.UserId) == "number" then
				userId = player.UserId
			end
			if type(player.Name) == "string" and player.Name ~= "" then
				name = player.Name
			end
		end)
	end
	return userId, name
end

local function copyData(data: any): FunnelData
	local out: FunnelData = {}
	if type(data) ~= "table" then
		return out
	end
	local count = 0
	for key, value in pairs(data) do
		if count >= Funnel.MaxDataKeys then
			break
		end
		if type(key) == "string" then
			local valueType = type(value)
			if valueType == "number" then
				if value == value and value ~= math.huge and value ~= -math.huge then
					out[key] = value
					count += 1
				end
			elseif valueType == "string" or valueType == "boolean" then
				out[key] = value
				count += 1
			end
		end
	end
	return out
end

local function pushCapped(list: { FunnelEntry }, entry: FunnelEntry, cap: number)
	local limit = math.max(1, math.floor(tonumber(cap) or 1))
	while #list >= limit do
		table.remove(list, 1)
	end
	table.insert(list, entry)
end

-- Record one funnel event for a player. Returns true when the entry was added, false when the
-- player/event was invalid or the event was already recorded in this session.
function Funnel.log(player: any, event: string, data: FunnelData?): boolean
	if player == nil or type(event) ~= "string" or not knownEvents[event] then
		return false
	end
	local record = records[player]
	if record == nil then
		local userId, name = playerInfo(player)
		record = {
			userId = userId,
			name = name,
			joinedAt = os.time(),
			seen = {},
			entries = {},
		}
		records[player] = record
	end
	local payload = copyData(data)
	local dedupeKey = event
	if event == "guide_step" then
		dedupeKey = "guide_step:" .. tostring(payload.step or 0)
	end
	if record.seen[dedupeKey] then
		return false
	end
	record.seen[dedupeKey] = true
	if event == "session_end" and type(payload.sessionTime) ~= "number" then
		payload.sessionTime = math.max(0, os.time() - record.joinedAt)
	end
	local entry: FunnelEntry = {
		event = event,
		userId = record.userId,
		name = record.name,
		at = os.time(),
		data = payload,
	}
	pushCapped(record.entries, entry, Funnel.MaxEntries)
	pushCapped(archive, entry, Funnel.MaxArchiveEntries)
	return true
end

-- Entries recorded for one player this session (for tests and local inspection).
function Funnel.getEvents(player: any): { FunnelEntry }
	local record = records[player]
	if record == nil then
		return {}
	end
	return record.entries
end

-- True when this event (or guide step) is already recorded for the player this session.
function Funnel.hasLogged(player: any, event: string, step: number?): boolean
	local record = records[player]
	if record == nil or type(event) ~= "string" then
		return false
	end
	local dedupeKey = event
	if event == "guide_step" then
		dedupeKey = "guide_step:" .. tostring(step or 0)
	end
	return record.seen[dedupeKey] == true
end

-- Drop a player's per-player table on leave. The capped archive keeps the session_end entry.
function Funnel.clearPlayer(player: any)
	records[player] = nil
end

-- All archived entries in order (oldest first).
function Funnel.getArchive(): { FunnelEntry }
	return archive
end

local function escapeString(value: string): string
	local out = string.gsub(value, "\\", "\\\\")
	out = string.gsub(out, '"', '\\"')
	out = string.gsub(out, "\n", "\\n")
	out = string.gsub(out, "\r", "\\r")
	out = string.gsub(out, "\t", "\\t")
	return out
end

local function encodeValue(value: any): string
	local valueType = type(value)
	if valueType == "string" then
		return '"' .. escapeString(value) .. '"'
	elseif valueType == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return "null"
		end
		if value == math.floor(value) then
			return tostring(value)
		end
		return string.format("%.6f", value)
	elseif valueType == "boolean" then
		return if value then "true" else "false"
	elseif valueType == "table" then
		local keys = {}
		for key in pairs(value) do
			if type(key) == "string" or type(key) == "number" then
				table.insert(keys, key)
			end
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		local parts = {}
		for _, key in ipairs(keys) do
			local keyText
			if type(key) == "number" then
				keyText = tostring(key)
			else
				keyText = '"' .. escapeString(tostring(key)) .. '"'
			end
			table.insert(parts, keyText .. ":" .. encodeValue(value[key]))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

-- Archive as JSON Lines (one event per line), ready to save to a log file for funnel_report.mjs.
function Funnel.exportLines(): { string }
	local lines = {}
	for _, entry in ipairs(archive) do
		table.insert(lines, encodeValue(entry))
	end
	return lines
end

return Funnel
