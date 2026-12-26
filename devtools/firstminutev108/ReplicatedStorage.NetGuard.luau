--!strict
-- NetGuard: one shared validation and per-player rate limit guard for all 22 client-callable remotes.
-- Pure module: no Roblox APIs, so the Lune tests load it directly. Every server script requires the
-- same ModuleScript, so the per-player token buckets are shared across GameServer, HatchServer,
-- TreadmillServer and MovementGuard. A rejected call logs a warning and returns false; it never throws.

type Limit = { Rate: number, Burst: number }
type ArgSpec = { Kind: string, Min: number?, Max: number?, Values: { string }? }
type Bucket = { Tokens: number, Last: number }
type NetGuardModule = {
	RateLimits: { [string]: Limit },
	Schemas: { [string]: { ArgSpec } },
	RemoteNames: { string },
	check: (any, string, ...any) -> (boolean, string?),
	clearPlayer: (any) -> (),
	reset: () -> (),
}

local RATE_LIMITS: { [string]: Limit } = {
	-- Token bucket per remote per player. Rate = tokens refilled per second, Burst = bucket size.
	-- Normal play stays well below every limit; a spammer is rejected after the burst.
	GetState = { Rate = 10, Burst = 20 },
	TakePack = { Rate = 5, Burst = 8 },
	OpenPack = { Rate = 3, Burst = 5 },
	PackPanelClosed = { Rate = 5, Burst = 8 },
	BuyUpgrade = { Rate = 8, Burst = 12 },
	Rebirth = { Rate = 2, Burst = 4 },
	BuyHelper = { Rate = 5, Burst = 8 },
	SetAudioSettings = { Rate = 5, Burst = 8 },
	SetSlowMode = { Rate = 5, Burst = 8 },
	StealCard = { Rate = 10, Burst = 15 },
	PlaceCard = { Rate = 5, Burst = 8 },
	SetUnitHidden = { Rate = 8, Burst = 12 },
	SellUnit = { Rate = 8, Burst = 12 },
	TrainTreadmill = { Rate = 10, Burst = 15 },
	UpgradeTreadmill = { Rate = 5, Burst = 8 },
	Dodge = { Rate = 4, Burst = 6 },
	UnitPreview = { Rate = 10, Burst = 20 },
	GuideAction = { Rate = 5, Burst = 8 },
	ClaimDaily = { Rate = 5, Burst = 8 },
	GetLeaderboard = { Rate = 5, Burst = 8 },
	TrailAction = { Rate = 5, Burst = 8 },
	SummonAction = { Rate = 5, Burst = 8 },
}

local REMOTE_NAMES: { string } = {
	"GetState",
	"TakePack",
	"OpenPack",
	"PackPanelClosed",
	"BuyUpgrade",
	"Rebirth",
	"BuyHelper",
	"SetAudioSettings",
	"SetSlowMode",
	"StealCard",
	"PlaceCard",
	"SetUnitHidden",
	"SellUnit",
	"TrainTreadmill",
	"UpgradeTreadmill",
	"Dodge",
	"UnitPreview",
	"GuideAction",
	"ClaimDaily",
	"GetLeaderboard",
	"TrailAction",
	"SummonAction",
}

local PACK_IDS: { string } = { "p1", "p2", "p3", "p4", "p5", "p6" }
local UPGRADE_NAMES: { string } = { "Treadmill", "Grip", "Luck", "Shelf" }

-- Argument schemas in call order. Kinds:
--   "boolean"  -> true or false
--   "int"      -> whole finite number in [Min, Max]
--   "number"   -> finite number in [Min, Max]
--   "enum"     -> string in Values
--   "string"   -> string with length in [Min, Max]
--   "position" -> finite Vector3-like value (X, Y, Z) with |axis| <= Max
local SCHEMAS: { [string]: { ArgSpec } } = {
	GetState = {},
	TakePack = { { Kind = "enum", Values = PACK_IDS } },
	OpenPack = {},
	PackPanelClosed = {},
	BuyUpgrade = { { Kind = "enum", Values = UPGRADE_NAMES } },
	Rebirth = {},
	BuyHelper = { { Kind = "int", Min = 1, Max = 3 } },
	SetAudioSettings = {
		{ Kind = "boolean" },
		{ Kind = "number", Min = 0, Max = 1 },
		{ Kind = "number", Min = 0, Max = 1 },
		{ Kind = "number", Min = 0, Max = 1 },
		{ Kind = "number", Min = 0, Max = 1 },
	},
	SetSlowMode = { { Kind = "boolean" } },
	StealCard = { { Kind = "boolean" } },
	PlaceCard = { { Kind = "position", Max = 10000 } },
	SetUnitHidden = { { Kind = "int", Min = 1, Max = 1000000000 }, { Kind = "boolean" } },
	SellUnit = { { Kind = "int", Min = 1, Max = 1000000000 } },
	TrainTreadmill = { { Kind = "boolean" } },
	UpgradeTreadmill = {},
	Dodge = {},
	UnitPreview = { { Kind = "string", Min = 1, Max = 32 } },
	GuideAction = { { Kind = "enum", Values = { "show", "skip" } } },
	ClaimDaily = { { Kind = "int", Min = 1, Max = 3 } },
	GetLeaderboard = {},
	TrailAction = {
		{ Kind = "enum", Values = { "buy", "equip" } },
		{ Kind = "enum", Values = { "none", "dust", "tide", "pulse", "solar", "crimson" } },
	},
	SummonAction = {
		{ Kind = "enum", Values = { "buy", "call" } },
		{ Kind = "enum", Values = { "merc", "gosu", "breaker" } },
	},
}

local buckets: { [any]: { [string]: Bucket } } = {}
local warnedUnknown: { [string]: boolean } = {}

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isFinitePosition(value: any): boolean
	local valueType = type(value)
	if value == nil or valueType == "boolean" or valueType == "number" or valueType == "string" then
		return false
	end
	local ok, x, y, z = pcall(function(): (any, any, any)
		return value.X, value.Y, value.Z
	end)
	if not ok then
		return false
	end
	return isFiniteNumber(x) and isFiniteNumber(y) and isFiniteNumber(z)
end

local function validateValue(value: any, spec: ArgSpec): (boolean, string?)
	local kind = spec.Kind
	if kind == "boolean" then
		if type(value) ~= "boolean" then
			return false, "expected boolean, got " .. type(value)
		end
		return true, nil
	elseif kind == "int" then
		if not isFiniteNumber(value) or value ~= math.floor(value) then
			return false, "expected whole number, got " .. tostring(value)
		end
		local minValue = spec.Min or 0
		local maxValue = spec.Max or math.huge
		if value < minValue or value > maxValue then
			return false, "number out of range [" .. tostring(minValue) .. ", " .. tostring(maxValue) .. "]"
		end
		return true, nil
	elseif kind == "number" then
		if not isFiniteNumber(value) then
			return false, "expected finite number, got " .. tostring(value)
		end
		local minValue = spec.Min or 0
		local maxValue = spec.Max or math.huge
		if value < minValue or value > maxValue then
			return false, "number out of range [" .. tostring(minValue) .. ", " .. tostring(maxValue) .. "]"
		end
		return true, nil
	elseif kind == "enum" then
		if type(value) ~= "string" then
			return false, "expected string, got " .. type(value)
		end
		local values = spec.Values or {}
		for _, allowed in ipairs(values) do
			if value == allowed then
				return true, nil
			end
		end
		return false, "unknown value " .. tostring(value)
	elseif kind == "string" then
		if type(value) ~= "string" then
			return false, "expected string, got " .. type(value)
		end
		local minLength = spec.Min or 0
		local maxLength = spec.Max or 64
		if #value < minLength or #value > maxLength then
			return false, "string length out of range [" .. tostring(minLength) .. ", " .. tostring(maxLength) .. "]"
		end
		return true, nil
	elseif kind == "position" then
		if not isFinitePosition(value) then
			return false, "expected finite Vector3, got " .. type(value)
		end
		local maxValue = spec.Max or 10000
		if math.abs(value.X) > maxValue or math.abs(value.Y) > maxValue or math.abs(value.Z) > maxValue then
			return false, "position out of range"
		end
		return true, nil
	end
	return false, "unknown schema kind " .. tostring(kind)
end

local function playerLabel(player: any): string
	if type(player) == "table" or type(player) == "userdata" then
		local ok, name = pcall(function(): any
			return player.Name
		end)
		if ok and type(name) == "string" and name ~= "" then
			return name
		end
	end
	return tostring(player)
end

local function logWarning(message: string)
	warn("[NetGuard] " .. message)
end

-- Validate the arguments and spend one token for this player and remote.
-- Returns true when the call may run, or false plus a short reason.
local function check(player: any, remoteName: string, ...: any): (boolean, string?)
	local limit = RATE_LIMITS[remoteName]
	local schema = SCHEMAS[remoteName]
	if not limit or not schema then
		local unknownKey = tostring(remoteName)
		if not warnedUnknown[unknownKey] then
			warnedUnknown[unknownKey] = true
			logWarning("unknown remote " .. unknownKey)
		end
		return false, "Unknown remote"
	end
	if player == nil then
		logWarning(tostring(remoteName) .. " called without a player")
		return false, "Missing player"
	end
	local args = { ... }
	local count = select("#", ...)
	if count ~= #schema then
		logWarning(
			playerLabel(player)
				.. " sent "
				.. tostring(count)
				.. " args to "
				.. remoteName
				.. " (expected "
				.. tostring(#schema)
				.. ")"
		)
		return false, "Wrong argument count"
	end
	for i, spec in ipairs(schema) do
		local ok, reason = validateValue(args[i], spec)
		if not ok then
			logWarning(
				playerLabel(player)
					.. " sent invalid arg "
					.. tostring(i)
					.. " to "
					.. remoteName
					.. ": "
					.. tostring(reason)
			)
			return false, "Invalid argument " .. tostring(i)
		end
	end

	local now = os.clock()
	local playerBuckets = buckets[player]
	if not playerBuckets then
		playerBuckets = {}
		buckets[player] = playerBuckets
	end
	local bucket = playerBuckets[remoteName]
	if not bucket then
		bucket = { Tokens = limit.Burst, Last = now }
		playerBuckets[remoteName] = bucket
	else
		local elapsed = now - bucket.Last
		if elapsed < 0 then
			elapsed = 0
		end
		bucket.Tokens = math.min(limit.Burst, bucket.Tokens + elapsed * limit.Rate)
		bucket.Last = now
	end
	if bucket.Tokens < 1 then
		logWarning(playerLabel(player) .. " rate limit reached on " .. remoteName)
		return false, "Rate limited"
	end
	bucket.Tokens -= 1
	return true, nil
end

-- Drop every bucket for a player on leave, so server memory does not grow.
local function clearPlayer(player: any)
	buckets[player] = nil
end

-- Clear all buckets (tests only).
local function reset()
	buckets = {}
	warnedUnknown = {}
end

local NetGuard: NetGuardModule = {
	RateLimits = RATE_LIMITS,
	Schemas = SCHEMAS,
	RemoteNames = REMOTE_NAMES,
	check = check,
	clearPlayer = clearPlayer,
	reset = reset,
}

return NetGuard
