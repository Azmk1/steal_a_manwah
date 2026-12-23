--!strict
-- AssetCache: pure cache keying and timeout helpers for the server rig/template cache.
-- No Roblox APIs, so the Lune tests load it directly. Every built rig template gets one stable
-- key per kind and asset id; a returning player whose cards were preloaded needs zero new loads.

local TIMEOUT_SECONDS = 4

local KINDS = {
	unit = true,
	unit_legacy = true,
	unit_legacy_r15 = true,
	guardian = true,
	guardian_legacy = true,
	guardian_legacy_r15 = true,
	helper = true,
	prop = true,
	pack = true,
	preview = true,
}

local function cleanId(id: any): string?
	if type(id) == "string" then
		local trimmed = string.match(id, "^%s*(.-)%s*$")
		if trimmed ~= nil and trimmed ~= "" then
			return trimmed
		end
		return nil
	end
	if type(id) == "number" and id == id and id ~= math.huge and id ~= -math.huge and id == math.floor(id) then
		return tostring(id)
	end
	return nil
end

-- Stable key for a cached template: "<kind>:<clean id>", or nil for an invalid kind or id.
local function key(kind: string, id: any): string?
	if type(kind) ~= "string" or KINDS[kind] ~= true then
		return nil
	end
	local clean = cleanId(id)
	if clean == nil then
		return nil
	end
	return kind .. ":" .. clean
end

local function unitKey(cardId: any, legacy: boolean?): string?
	return key(if legacy == true then "unit_legacy" else "unit", cardId)
end

local function guardianKey(zone: any, legacy: boolean?): string?
	return key(if legacy == true then "guardian_legacy" else "guardian", zone)
end

-- Old R15 model kept as the first fallback (its own key, so it never shares the new R15 template).
local function unitLegacyR15Key(cardId: any): string?
	return key("unit_legacy_r15", cardId)
end

local function guardianLegacyR15Key(zone: any): string?
	return key("guardian_legacy_r15", zone)
end

local function helperKey(helperName: any): string?
	return key("helper", helperName)
end

local function propKey(propName: any): string?
	return key("prop", propName)
end

local function packKey(packId: any): string?
	return key("pack", packId)
end

local function previewKey(cardId: any): string?
	return key("preview", cardId)
end

-- Split a key back into its kind and id (the id may contain ':').
local function parse(cacheKey: string): (string?, string?)
	if type(cacheKey) ~= "string" then
		return nil, nil
	end
	local kind, id = string.match(cacheKey, "^([^:]+):(.+)$")
	if kind == nil or id == nil or KINDS[kind] ~= true then
		return nil, nil
	end
	return kind, id
end

-- True when a build that started at startedAt has used its whole hard timeout at now.
local function isExpired(startedAt: any, now: any, timeoutSeconds: any): boolean
	if type(startedAt) ~= "number" or startedAt ~= startedAt then
		return false
	end
	if type(now) ~= "number" or now ~= now then
		return false
	end
	local limit = tonumber(timeoutSeconds)
	if limit == nil or limit <= 0 then
		limit = TIMEOUT_SECONDS
	end
	return (now - startedAt) >= limit
end

-- Compare the keys preloaded at server start with the keys a player needs on join.
-- Duplicate needs count once. Returned loads = keys that would still call InsertService:LoadAsset.
local function preloadPlan(
	preloadedKeys: { string },
	neededKeys: { string }
): { hits: number, loads: number, missing: { string } }
	local available: { [string]: boolean } = {}
	for _, preloaded in ipairs(preloadedKeys or {}) do
		if type(preloaded) == "string" and preloaded ~= "" then
			available[preloaded] = true
		end
	end
	local missing: { string } = {}
	local hits = 0
	for _, needed in ipairs(neededKeys or {}) do
		if type(needed) == "string" and needed ~= "" then
			if available[needed] then
				hits += 1
			else
				available[needed] = true
				table.insert(missing, needed)
			end
		end
	end
	return { hits = hits, loads = #missing, missing = missing }
end

local AssetCache = {
	Kind = KINDS,
	TimeoutSeconds = TIMEOUT_SECONDS,
	key = key,
	unitKey = unitKey,
	unitLegacyR15Key = unitLegacyR15Key,
	guardianKey = guardianKey,
	guardianLegacyR15Key = guardianLegacyR15Key,
	helperKey = helperKey,
	propKey = propKey,
	packKey = packKey,
	previewKey = previewKey,
	parse = parse,
	isExpired = isExpired,
	preloadPlan = preloadPlan,
}

return AssetCache
