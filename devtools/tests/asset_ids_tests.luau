--!strict
-- asset_ids_tests.luau: every unit and guardian id resolves to an Approved asset, and the
-- fallback chain (new low-poly R15 model -> legacy full-detail R15 model -> old custom-rig
-- fallback) works through UnitCatalog / GuardianCatalog.
-- Reads the exported manifests from extracted/ plus blender/r15_asset_ids.json and
-- blender/guardians/asset_ids.json (which record the Approved moderation state for every id).
-- Run from devtools/:  lune run tests/asset_ids_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local function sandbox(extra: { [string]: any }?)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path: string, env: any)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local passed, failed = 0, 0
local failures: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function check(cond: any, label: string)
	if not cond then
		error(label, 2)
	end
end

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function loadPlaceModule(scriptName: string)
	return loadModule(OUT_DIR .. "ServerStorage." .. scriptName .. ".luau", sandbox({
		game = {
			GetService = function()
				return { LoadAsset = function() end }
			end,
		},
	}))
end

local UnitCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.UnitCatalog.luau", sandbox({}))
local GuardianCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.GuardianCatalog.luau", sandbox({}))
local R15Catalog = loadModule(OUT_DIR .. "ReplicatedStorage.R15Catalog.luau", sandbox({}))
local UnitManifest = loadModule(OUT_DIR .. "ServerStorage.UnitManifest.luau", sandbox({}))
local GuardianManifest = loadModule(OUT_DIR .. "ServerStorage.GuardianManifest.luau", sandbox({}))
local r15Ids = serde.decode("json", fs.readFile("../blender/r15_asset_ids.json"))
local guardianIds = serde.decode("json", fs.readFile("../blender/guardians/asset_ids.json"))
local PACKS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local CLIPS = { "idle", "walk", "run" }
local OFFICIAL = { idle = "507766666", walk = "507777826", run = "507767714" }

local function approved(rec: any, label: string)
	check(type(rec) == "table", label .. " record missing")
	eq(rec.moderationState, "Approved", label .. " moderationState")
end

local function hasModule(name: string, label: string)
	check(fs.isFile(OUT_DIR .. "ServerStorage." .. name .. ".luau"), label .. " module missing from the place: " .. name)
end

test("unit ids: every unit model, legacy R15 and fallback id is an Approved asset in the place", function()
	local seen: { [string]: boolean } = {}
	local count = 0
	for card, rec in pairs(r15Ids.units) do
		count += 1
		check(type(rec.modelAssetId) == "string" and string.match(rec.modelAssetId, "^%d+$") ~= nil, card .. " model id")
		check(type(rec.legacy) == "table" and string.match(tostring(rec.legacy.modelAssetId), "^%d+$") ~= nil, card .. " legacy R15 id")
		check(type(rec.fallback) == "table" and string.match(tostring(rec.fallback.modelAssetId), "^%d+$") ~= nil, card .. " custom fallback id")
		local ids = { rec.modelAssetId, tostring(rec.legacy.modelAssetId), tostring(rec.fallback.modelAssetId) }
		approved(rec, card .. " current low-poly")
		approved(rec.legacy, card .. " legacy R15")
		approved(rec.fallback, card .. " custom fallback")
		for _, id in ipairs(ids) do
			check(not seen[id], card .. " duplicate asset id " .. id)
			seen[id] = true
		end
		check(ids[1] ~= ids[2] and ids[1] ~= ids[3] and ids[2] ~= ids[3], card .. " ids must be distinct")
		local entry = UnitManifest[card]
		check(type(entry) == "table", card .. " missing from UnitManifest")
		eq(entry.modelAssetId, rec.modelAssetId, card .. " manifest current id")
		eq(entry.legacy.modelAssetId, tostring(rec.legacy.modelAssetId), card .. " manifest legacy R15 id")
		eq(entry.fallback.modelAssetId, tostring(rec.fallback.modelAssetId), card .. " manifest fallback id")
		for _, clip in ipairs(CLIPS) do
			eq(entry.animations[clip], OFFICIAL[clip], card .. " " .. clip .. " clip kept")
			eq(entry.legacy.animations[clip], OFFICIAL[clip], card .. " legacy " .. clip .. " clip kept")
		end
		hasModule("Unit_" .. ids[1], card .. " current")
		hasModule("Unit_" .. ids[2], card .. " legacy R15")
		hasModule("Unit_" .. ids[3], card .. " custom fallback")
	end
	eq(count, 55, "unit count")
	for gid, rec in pairs(r15Ids.guardians) do
		check(type(rec.legacy) == "table" and type(rec.fallback) == "table", gid .. " saved guardian chain")
		approved(rec, gid .. " current low-poly")
		approved(rec.legacy, gid .. " legacy R15")
		approved(rec.fallback, gid .. " custom fallback")
	end
end)

test("unit fallback chain: new R15 fails -> legacy R15 loads -> old custom fallback loads", function()
	for card, rec in pairs(r15Ids.units) do
		local entry = UnitManifest[card]
		local newName = UnitCatalog.moduleNameFor(UnitManifest, card)
		local legacyName = UnitCatalog.legacyModuleNameFor(UnitManifest, card)
		local fallbackName = UnitCatalog.fallbackModuleNameFor(UnitManifest, card)
		eq(newName, "Unit_" .. rec.modelAssetId, card .. " new module name")
		eq(legacyName, "Unit_" .. tostring(rec.legacy.modelAssetId), card .. " legacy module name")
		eq(fallbackName, "Unit_" .. tostring(rec.fallback.modelAssetId), card .. " fallback module name")

		-- New R15 module fails to load.
		local asked = nil
		local mod, err = UnitCatalog.loadModule(UnitManifest, card, function(name)
			asked = name
			error("Missing child " .. name)
		end)
		eq(asked, newName, card .. " loader asked for new model")
		eq(mod, nil, card .. " failed new model is nil")
		check(type(err) == "string" and string.find(err, newName, 1, true) ~= nil, card .. " error names new module")

		-- Legacy full-detail R15 module loads next.
		local legacyAsked = nil
		local legacy, legacyErr = UnitCatalog.loadLegacyModule(UnitManifest, card, function(name)
			legacyAsked = name
			return { spawn = function() end, play = function() end, rigType = "R15" }
		end)
		eq(legacyErr, nil, card .. " legacy R15 loads")
		eq(legacyAsked, legacyName, card .. " loader asked for legacy R15 model")
		check(UnitCatalog.isR15Module(legacy), card .. " legacy R15 module is an R15 module")

		-- If the legacy R15 module also fails, the old custom-rig fallback loads.
		local customAsked = nil
		local custom, customErr = UnitCatalog.loadFallbackModule(UnitManifest, card, function(name)
			customAsked = name
			return { spawn = function() end, play = function() end }
		end)
		eq(customErr, nil, card .. " custom fallback loads")
		eq(customAsked, fallbackName, card .. " loader asked for custom fallback")
		eq(UnitCatalog.isR15Module(custom), false, card .. " custom fallback is not R15")

		-- The real legacy R15 and custom modules are in the place and load.
		local realLegacy = loadPlaceModule(legacyName)
		check(R15Catalog.isR15Module(realLegacy), card .. " real legacy R15 module in the place")
		eq(realLegacy.modelAssetId, tostring(rec.legacy.modelAssetId), card .. " real legacy module id")
		local realCustom = loadPlaceModule(fallbackName)
		eq(type(realCustom.spawn), "function", card .. " real custom fallback spawn")
		eq(realCustom.rigType, nil, card .. " real custom fallback is not marked R15")
		check(type(entry.legacy) == "table", card .. " manifest keeps legacy table")
	end
end)

test("guardian ids: every guardian model, legacy R15 and fallback id is an Approved asset in the place", function()
	local seen: { [string]: boolean } = {}
	for i, packId in ipairs(PACKS) do
		local gid = "g" .. tostring(i)
		local rec = r15Ids.guardians[gid]
		local saved = guardianIds.guardians[gid]
		local entry = GuardianManifest[packId]
		check(type(rec) == "table" and type(saved) == "table" and type(entry) == "table", gid .. " records")
		local ids = {
			rec.modelAssetId,
			tostring(rec.legacy.modelAssetId),
			tostring(rec.fallback.modelAssetId),
		}
		approved(rec, gid .. " current low-poly")
		approved(rec.legacy, gid .. " legacy R15")
		approved(rec.fallback, gid .. " custom fallback")
		approved(saved, gid .. " asset_ids.json")
		approved(saved.legacy.r15, gid .. " asset_ids.json legacy R15")
		approved(saved.legacy, gid .. " asset_ids.json custom fallback")
		for _, id in ipairs(ids) do
			check(not seen[id], gid .. " duplicate asset id " .. id)
			seen[id] = true
		end
		check(ids[1] ~= ids[2] and ids[1] ~= ids[3] and ids[2] ~= ids[3], gid .. " ids must be distinct")
		eq(entry.guardian.modelAssetId, ids[1], gid .. " manifest current id")
		eq(entry.guardian.legacy.modelAssetId, ids[2], gid .. " manifest legacy R15 id")
		eq(entry.guardian.fallback.modelAssetId, ids[3], gid .. " manifest fallback id")
		eq(saved.modelAssetId, ids[1], gid .. " asset_ids.json current id")
		eq(saved.legacy.r15.modelAssetId, ids[2], gid .. " asset_ids.json legacy R15 id")
		eq(saved.legacy.modelAssetId, ids[3], gid .. " asset_ids.json custom fallback id")
		eq(entry.pack.modelAssetId, guardianIds.packs[packId].modelAssetId, packId .. " pack id unchanged")
		for _, clip in ipairs(CLIPS) do
			eq(entry.guardian.animations[clip], OFFICIAL[clip], gid .. " " .. clip .. " clip kept")
			eq(entry.guardian.legacy.animations[clip], OFFICIAL[clip], gid .. " legacy " .. clip .. " clip kept")
		end
		hasModule("Guardian_" .. ids[1], gid .. " current")
		hasModule("Guardian_" .. ids[2], gid .. " legacy R15")
		hasModule("Guardian_" .. ids[3], gid .. " custom fallback")
	end
end)

test("guardian fallback chain: new R15 fails -> legacy R15 loads -> old custom fallback loads", function()
	for i, packId in ipairs(PACKS) do
		local gid = "g" .. tostring(i)
		local rec = r15Ids.guardians[gid]
		local entry = GuardianManifest[packId]
		local newName = GuardianCatalog.guardianModuleNameFor(GuardianManifest, packId)
		local legacyName = GuardianCatalog.legacyGuardianModuleNameFor(GuardianManifest, packId)
		local fallbackName = GuardianCatalog.fallbackGuardianModuleNameFor(GuardianManifest, packId)
		eq(newName, "Guardian_" .. rec.modelAssetId, gid .. " new module name")
		eq(legacyName, "Guardian_" .. tostring(rec.legacy.modelAssetId), gid .. " legacy module name")
		eq(fallbackName, "Guardian_" .. tostring(rec.fallback.modelAssetId), gid .. " fallback module name")

		local asked = nil
		local mod, err = GuardianCatalog.loadGuardianModule(GuardianManifest, packId, function(name)
			asked = name
			error("Missing child " .. name)
		end)
		eq(asked, newName, gid .. " loader asked for new model")
		eq(mod, nil, gid .. " failed new model is nil")
		check(type(err) == "string" and string.find(err, newName, 1, true) ~= nil, gid .. " error names new module")

		local legacyAsked = nil
		local legacy, legacyErr = GuardianCatalog.loadLegacyGuardianModule(GuardianManifest, packId, function(name)
			legacyAsked = name
			return { spawn = function() end, play = function() end, rigType = "R15" }
		end)
		eq(legacyErr, nil, gid .. " legacy R15 loads")
		eq(legacyAsked, legacyName, gid .. " loader asked for legacy R15 model")
		check(GuardianCatalog.isR15Module(legacy), gid .. " legacy R15 guardian is an R15 module")
		eq(GuardianCatalog.legacyGuardianAssetIdFor(GuardianManifest, packId), tostring(rec.legacy.modelAssetId), gid .. " legacy id lookup")

		local customAsked = nil
		local custom, customErr = GuardianCatalog.loadFallbackGuardianModule(GuardianManifest, packId, function(name)
			customAsked = name
			return { spawn = function() end, play = function() end }
		end)
		eq(customErr, nil, gid .. " custom fallback loads")
		eq(customAsked, fallbackName, gid .. " loader asked for custom fallback")
		eq(GuardianCatalog.isR15Module(custom), false, gid .. " custom fallback is not R15")

		local realLegacy = loadPlaceModule(legacyName)
		check(R15Catalog.isR15Module(realLegacy), gid .. " real legacy R15 guardian in the place")
		eq(realLegacy.modelAssetId, tostring(rec.legacy.modelAssetId), gid .. " real legacy guardian id")
		local realCustom = loadPlaceModule(fallbackName)
		eq(type(realCustom.spawn), "function", gid .. " real custom fallback spawn")
		eq(realCustom.rigType, nil, gid .. " real custom fallback is not marked R15")
		check(type(entry.guardian.legacy) == "table", gid .. " manifest keeps legacy table")
	end
end)

-- ===== Summary =====
local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
