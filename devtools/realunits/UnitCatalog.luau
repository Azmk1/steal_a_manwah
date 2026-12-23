-- UnitCatalog: pure mapping helpers for the real hatched unit models.
-- No Roblox APIs here, so the Lune tests load it straight from extracted/.
-- HatchServer uses it to map card ids to ServerStorage.Unit_<modelAssetId> modules,
-- pick the idle/walk/run clip name and fall back safely when a module is missing.

local UnitCatalog = {}

UnitCatalog.Clips = { "idle", "walk", "run" }
-- Clip to keep playing while a unit stands still (also used by the part-built stand-in).
UnitCatalog.FallbackClip = "idle"

local function isAssetId(value)
	if type(value) == "number" then
		return value > 0 and value == math.floor(value)
	end
	return type(value) == "string" and value ~= ""
end

-- Valid ServerStorage.UnitManifest entry for a card id, or nil when the card has no real unit.
function UnitCatalog.entryFor(manifest, cardId)
	if type(manifest) ~= "table" or type(cardId) ~= "string" then
		return nil
	end
	local entry = manifest[cardId]
	if type(entry) ~= "table" or not isAssetId(entry.modelAssetId) then
		return nil
	end
	if type(entry.animations) ~= "table" then
		return nil
	end
	for _, clip in ipairs(UnitCatalog.Clips) do
		if not isAssetId(entry.animations[clip]) then
			return nil
		end
	end
	return entry
end

-- Model asset id (string) for a card id, e.g. "118918940445755" for "p1-09".
function UnitCatalog.modelAssetIdFor(manifest, cardId)
	local entry = UnitCatalog.entryFor(manifest, cardId)
	if not entry then
		return nil
	end
	return tostring(entry.modelAssetId)
end

-- ServerStorage child name for the card's real unit ModuleScript, e.g. "Unit_118918940445755".
function UnitCatalog.moduleNameFor(manifest, cardId)
	local assetId = UnitCatalog.modelAssetIdFor(manifest, cardId)
	if not assetId then
		return nil
	end
	return "Unit_" .. assetId
end

-- Load the unit module through loader(moduleName). Returns module or (nil, warningMessage).
-- A valid module has spawn and play functions. This function never throws.
function UnitCatalog.loadModule(manifest, cardId, loader)
	local moduleName = UnitCatalog.moduleNameFor(manifest, cardId)
	if not moduleName then
		return nil, "UnitManifest has no model for card " .. tostring(cardId)
	end
	if type(loader) ~= "function" then
		return nil, "no module loader for " .. moduleName
	end
	local ok, mod = pcall(loader, moduleName)
	if not ok then
		return nil, "Unit module " .. moduleName .. " failed to load: " .. tostring(mod)
	end
	if type(mod) ~= "table" or type(mod.spawn) ~= "function" or type(mod.play) ~= "function" then
		return nil, "Unit module " .. moduleName .. " has no spawn/play functions"
	end
	return mod
end

-- Clip name for a wander state: walking picks run for long targets, otherwise idle.
function UnitCatalog.clipFor(state, run)
	if state == "run" or (state == "walk" and run) then
		return "run"
	end
	if state == "walk" then
		return "walk"
	end
	return UnitCatalog.FallbackClip
end

return UnitCatalog
