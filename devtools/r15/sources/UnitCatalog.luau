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

-- ===== Standard R15 rigs and the legacy custom-rig fallback =====
-- UnitManifest entries point at the standard Roblox R15 model (rigType = "R15"). The old custom-rig
-- model id and clip ids stay in entry.fallback, used when the R15 model or module fails to load.
UnitCatalog.RigType = "R15"

function UnitCatalog.isR15Module(mod)
	return type(mod) == "table" and mod.rigType == "R15" and type(mod.spawn) == "function" and type(mod.play) == "function"
end

-- Legacy fallback entry { modelAssetId, animations } from entry.fallback, or nil when absent or incomplete.
function UnitCatalog.fallbackEntryFor(manifest, cardId)
	if type(manifest) ~= "table" or type(cardId) ~= "string" then
		return nil
	end
	local entry = manifest[cardId]
	local fb = type(entry) == "table" and entry.fallback or nil
	if type(fb) ~= "table" or not isAssetId(fb.modelAssetId) or type(fb.animations) ~= "table" then
		return nil
	end
	for _, clip in ipairs(UnitCatalog.Clips) do
		if not isAssetId(fb.animations[clip]) then
			return nil
		end
	end
	return fb
end

function UnitCatalog.fallbackAssetIdFor(manifest, cardId)
	local fb = UnitCatalog.fallbackEntryFor(manifest, cardId)
	if not fb then
		return nil
	end
	return tostring(fb.modelAssetId)
end

-- ServerStorage child name for the card's old custom-rig ModuleScript, e.g. "Unit_110100635786883".
function UnitCatalog.fallbackModuleNameFor(manifest, cardId)
	local assetId = UnitCatalog.fallbackAssetIdFor(manifest, cardId)
	if not assetId then
		return nil
	end
	return "Unit_" .. assetId
end

-- Load the legacy custom-rig module through loader(moduleName). Returns module or (nil, reason). Never throws.
function UnitCatalog.loadFallbackModule(manifest, cardId, loader)
	local moduleName = UnitCatalog.fallbackModuleNameFor(manifest, cardId)
	if not moduleName then
		return nil, "UnitManifest has no fallback model for card " .. tostring(cardId)
	end
	if type(loader) ~= "function" then
		return nil, "no module loader for " .. moduleName
	end
	local ok, mod = pcall(loader, moduleName)
	if not ok then
		return nil, "Unit fallback module " .. moduleName .. " failed to load: " .. tostring(mod)
	end
	if type(mod) ~= "table" or type(mod.spawn) ~= "function" or type(mod.play) ~= "function" then
		return nil, "Unit fallback module " .. moduleName .. " has no spawn/play functions"
	end
	return mod
end

-- ===== Old R15 model kept as the first fallback before the custom rig =====
-- 29 cards were rebuilt: entry.legacy holds the previous R15 model id and its official clips.
-- Chain: new R15 model -> legacy R15 model -> old custom-rig fallback -> part-built stand-in.
local function isCompleteR15Entry(fb)
	if type(fb) ~= "table" or not isAssetId(fb.modelAssetId) or type(fb.animations) ~= "table" then
		return false
	end
	for _, clip in ipairs(UnitCatalog.Clips) do
		if not isAssetId(fb.animations[clip]) then
			return false
		end
	end
	return true
end

function UnitCatalog.legacyEntryFor(manifest, cardId)
	if type(manifest) ~= "table" or type(cardId) ~= "string" then
		return nil
	end
	local entry = manifest[cardId]
	local legacy = type(entry) == "table" and entry.legacy or nil
	if not isCompleteR15Entry(legacy) then
		return nil
	end
	return legacy
end

function UnitCatalog.legacyAssetIdFor(manifest, cardId)
	local legacy = UnitCatalog.legacyEntryFor(manifest, cardId)
	if not legacy then
		return nil
	end
	return tostring(legacy.modelAssetId)
end

function UnitCatalog.legacyModuleNameFor(manifest, cardId)
	local assetId = UnitCatalog.legacyAssetIdFor(manifest, cardId)
	if not assetId then
		return nil
	end
	return "Unit_" .. assetId
end

function UnitCatalog.loadLegacyModule(manifest, cardId, loader)
	local moduleName = UnitCatalog.legacyModuleNameFor(manifest, cardId)
	if not moduleName then
		return nil, "UnitManifest has no legacy R15 model for card " .. tostring(cardId)
	end
	if type(loader) ~= "function" then
		return nil, "no module loader for " .. moduleName
	end
	local ok, mod = pcall(loader, moduleName)
	if not ok then
		return nil, "Unit legacy R15 module " .. moduleName .. " failed to load: " .. tostring(mod)
	end
	if type(mod) ~= "table" or type(mod.spawn) ~= "function" or type(mod.play) ~= "function" then
		return nil, "Unit legacy R15 module " .. moduleName .. " has no spawn/play functions"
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
