-- GuardianCatalog: pure mapping helpers for the real guardian and buried pack models.
-- No Roblox APIs here, so the Lune tests load it straight from extracted/.
-- GameServer uses it to map a zone to ServerStorage.Guardian_<modelAssetId> (rig + clips),
-- HatchServer uses it to map a buried pack id to ServerStorage.Pack_<modelAssetId> (static model),
-- and both keep their part-built stand-in when a manifest entry or module fails.

local GuardianCatalog = {}

GuardianCatalog.Clips = { "idle", "walk", "run" }
GuardianCatalog.FallbackClip = "idle"
GuardianCatalog.GuardianPrefix = "Guardian_"
GuardianCatalog.PackPrefix = "Pack_"
GuardianCatalog.PartBuiltModelPrefix = "Guardian_z"

-- Clip for a guardian state: sleeping / waking idle, chasing / overdrive run, returning walk.
GuardianCatalog.StateClips = {
	sleeping = "idle",
	waking = "idle",
	chasing = "run",
	overdrive = "run",
	returning = "walk",
}

local function isAssetId(value)
	if type(value) == "number" then
		return value > 0 and value == math.floor(value)
	end
	return type(value) == "string" and string.match(value, "^%d+$") ~= nil
end

-- Pack key "p1".."p6" from a pack id ("p1") or a zone number (1). Nil when it is neither.
function GuardianCatalog.packIdFor(key)
	if type(key) == "number" then
		if key >= 1 and key == math.floor(key) then
			return "p" .. tostring(key)
		end
		return nil
	end
	if type(key) == "string" then
		if string.match(key, "^p%d+$") then
			return key
		end
		local n = tonumber(key)
		if n and n >= 1 and n == math.floor(n) then
			return "p" .. tostring(n)
		end
	end
	return nil
end

-- Manifest entry for a pack id or zone number, or nil when the entry is missing or incomplete.
function GuardianCatalog.entryFor(manifest, key)
	if type(manifest) ~= "table" then
		return nil
	end
	local packId = GuardianCatalog.packIdFor(key)
	if not packId then
		return nil
	end
	local entry = manifest[packId]
	if type(entry) ~= "table" then
		return nil
	end
	local guardian = entry.guardian
	if type(guardian) ~= "table" or not isAssetId(guardian.modelAssetId) or type(guardian.animations) ~= "table" then
		return nil
	end
	for _, clip in ipairs(GuardianCatalog.Clips) do
		if not isAssetId(guardian.animations[clip]) then
			return nil
		end
	end
	local pack = entry.pack
	if type(pack) ~= "table" or not isAssetId(pack.modelAssetId) then
		return nil
	end
	return entry
end

function GuardianCatalog.guardianAssetIdFor(manifest, key)
	local entry = GuardianCatalog.entryFor(manifest, key)
	if not entry then
		return nil
	end
	return tostring(entry.guardian.modelAssetId)
end

function GuardianCatalog.guardianModuleNameFor(manifest, key)
	local assetId = GuardianCatalog.guardianAssetIdFor(manifest, key)
	if not assetId then
		return nil
	end
	return GuardianCatalog.GuardianPrefix .. assetId
end

function GuardianCatalog.packAssetIdFor(manifest, key)
	local entry = GuardianCatalog.entryFor(manifest, key)
	if not entry then
		return nil
	end
	return tostring(entry.pack.modelAssetId)
end

function GuardianCatalog.packModuleNameFor(manifest, key)
	local assetId = GuardianCatalog.packAssetIdFor(manifest, key)
	if not assetId then
		return nil
	end
	return GuardianCatalog.PackPrefix .. assetId
end

local function loadWith(manifest, key, loader, moduleNameFor, needsPlay, label)
	local moduleName = moduleNameFor(manifest, key)
	if not moduleName then
		return nil, "GuardianManifest has no " .. label .. " model for " .. tostring(key)
	end
	if type(loader) ~= "function" then
		return nil, "no module loader for " .. moduleName
	end
	local ok, mod = pcall(loader, moduleName)
	if not ok then
		return nil, "Guardian module " .. moduleName .. " failed to load: " .. tostring(mod)
	end
	if type(mod) ~= "table" or type(mod.spawn) ~= "function" then
		return nil, "Guardian module " .. moduleName .. " has no spawn function"
	end
	if needsPlay and type(mod.play) ~= "function" then
		return nil, "Guardian module " .. moduleName .. " has no play function"
	end
	return mod
end

-- Load ServerStorage.Guardian_<modelAssetId> through loader(moduleName). Returns module or nil, reason.
function GuardianCatalog.loadGuardianModule(manifest, key, loader)
	return loadWith(manifest, key, loader, GuardianCatalog.guardianModuleNameFor, true, "guardian")
end

-- Load ServerStorage.Pack_<modelAssetId> through loader(moduleName). Returns module or nil, reason.
function GuardianCatalog.loadPackModule(manifest, key, loader)
	return loadWith(manifest, key, loader, GuardianCatalog.packModuleNameFor, false, "pack")
end

function GuardianCatalog.clipForState(state)
	local clip = GuardianCatalog.StateClips[state]
	if clip then
		return clip
	end
	return GuardianCatalog.FallbackClip
end

-- Height of the rig pivot (HumanoidRootPart centre) above the feet in studs.
-- Generated guardian modules export it as rootHeight; modules without it use 0.
function GuardianCatalog.rootLift(module)
	if type(module) == "table" then
		local h = tonumber(module.rootHeight)
		if h and h == h and h >= 0 and h < 100 then
			return h
		end
	end
	return 0
end

return GuardianCatalog
