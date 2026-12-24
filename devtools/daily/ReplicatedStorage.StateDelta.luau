--!strict
-- StateDelta: pure scalar delta build/merge for the StateChanged remote.
-- Tick pushes send only { delta = { coins = <abs value> } } or { delta = { speed = <abs value> } }.
-- dailyEarn is the absolute progress of today's earn daily goal, sent with the income tick.
-- A full state table still goes out on join, after a rebirth and after every structural change.
-- No Roblox APIs, so the Lune tests load it directly.

local FIELDS: { string } = { "coins", "speed", "dailyEarn" }
local FIELD_SET: { [string]: boolean } = { coins = true, speed = true, dailyEarn = true }

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Compare two states and return the scalar fields that changed, or nil when nothing changed.
local function diff(oldState: any, newState: any): { [string]: number }?
	if type(newState) ~= "table" then
		return nil
	end
	local old = if type(oldState) == "table" then oldState else {}
	local delta: { [string]: number } = {}
	local changed = false
	for _, field in ipairs(FIELDS) do
		local newValue = newState[field]
		if isFiniteNumber(newValue) and old[field] ~= newValue then
			delta[field] = newValue
			changed = true
		end
	end
	if not changed then
		return nil
	end
	return delta
end

-- Sanitize a scalar patch and wrap it for StateChanged. Returns nil when no valid field is present.
local function message(patch: any): { delta: { [string]: number } }?
	if type(patch) ~= "table" then
		return nil
	end
	local clean: { [string]: number } = {}
	for _, field in ipairs(FIELDS) do
		local value = patch[field]
		if isFiniteNumber(value) then
			clean[field] = value
		end
	end
	if next(clean) == nil then
		return nil
	end
	return { delta = clean }
end

local function isDelta(payload: any): boolean
	return type(payload) == "table" and type(payload.delta) == "table"
end

-- Merge a delta payload into a copy of state. Full states and unknown fields are never touched.
local function apply(state: any, payload: any): any
	if type(state) ~= "table" or type(payload) ~= "table" then
		return state
	end
	local patch = if type(payload.delta) == "table" then payload.delta else payload
	local out = {}
	for key, value in pairs(state) do
		out[key] = value
	end
	for _, field in ipairs(FIELDS) do
		local value = patch[field]
		if isFiniteNumber(value) then
			out[field] = value
		end
	end
	return out
end

local StateDelta = {
	Fields = FIELDS,
	FieldSet = FIELD_SET,
	diff = diff,
	message = message,
	isDelta = isDelta,
	apply = apply,
}

return StateDelta
