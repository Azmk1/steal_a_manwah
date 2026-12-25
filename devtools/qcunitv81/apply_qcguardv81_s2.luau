--!strict
-- apply_qcguardv81_s2.luau: Guardian Looks Stage 2 guardian accessory swap (0.99.0).
-- Dry run by default; writes Place1.rbxl only with --apply. Idempotent and rollback-capable.
--
-- Run from the repo root or devtools/:
--   lune run qcunitv81/apply_qcguardv81_s2.luau                         -- dry run: validates and writes nothing
--   lune run qcunitv81/apply_qcguardv81_s2.luau --apply                 -- writes Place1.rbxl + rollback_qcguardv81_s2.json
--   lune run qcunitv81/apply_qcguardv81_s2.luau --place /tmp/Place.rbxl --apply
--   lune run qcunitv81/apply_qcguardv81_s2.luau --rollback devtools/qcunitv81/rollback_qcguardv81_s2.json --apply
-- Options: --place <path>, --data <path>, --rollback <json>, --rollback-file <json>
--
-- Reads devtools/qcunitv81/asset_ids_v81_stage2.json (guardianItems: g6 Shadow Gatekeeper and
-- g4 Midnight Regent, uploaded to group 5809182 in 0.99.0).
-- For each of the 2 guardians it:
--   * inserts ServerStorage.Guardian_<newModelAssetId> from devtools/qcunitv81/stage2_modules/
--   * swaps GuardianManifest guardian.modelAssetId from the old active id to the new id and keeps
--     the old active id as the R15 legacy id (fallback, pack and gameplay fields stay unchanged)
--   * sets ReplicatedStorage.QcGuardV81S2 = "V81-QC-G-S2" and the same marker on each new module
-- The R15 body table (the `rig` block) in every new module is checked byte-identical to the live
-- module before anything is written. The old active modules stay in place for legacy fallback.
-- Unit stage 2 models, GameConfig.Version, movement, audio, UI and VFX are never touched.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function repoPath(rel: string): string
	if fs.isFile(rel) then
		return rel
	end
	local up = "../" .. rel
	if fs.isFile(up) then
		return up
	end
	error("missing repo path: " .. rel)
end

local DATA_REL = "devtools/qcunitv81/asset_ids_v81_stage2.json"
local ROLLBACK_REL = "devtools/qcunitv81/rollback_qcguardv81_s2.json"
local MARKER = "QcGuardV81S2"
local MARKER_VALUE = "V81-QC-G-S2"
local BUDGET = 3000

local placePath = flag("--place")
if placePath == nil then
	if fs.isFile("Place1.rbxl") then
		placePath = "Place1.rbxl"
	elseif fs.isFile("../Place1.rbxl") then
		placePath = "../Place1.rbxl"
	else
		placePath = "Place1.rbxl"
	end
end
local placeFile: string = placePath :: string
local dataPath = flag("--data") or repoPath(DATA_REL)
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-file")
if rollbackOut == nil then
	if fs.isDir("devtools/qcunitv81") then
		rollbackOut = ROLLBACK_REL
	else
		rollbackOut = "qcunitv81/rollback_qcguardv81_s2.json"
	end
end
local apply = table.find(args, "--apply") ~= nil

local data: any = serde.decode("json", fs.readFile(dataPath))
local items: { any } = data.guardianItems
if type(items) ~= "table" or #items ~= 2 then
	error(string.format("asset_ids_v81_stage2.json must list 2 uploaded guardians in guardianItems, found %s", tostring(if type(items) == "table" then #items else 0)))
end
for _, item in ipairs(items) do
	if item.kind ~= "guardian" or item.uploaded ~= true or type(item.modelAssetId) ~= "string" or type(item.previousModelAssetId) ~= "string" then
		error("invalid stage 2 guardian item: " .. tostring(item.id))
	end
	if item.modelAssetId == item.previousModelAssetId then
		error("stage 2 guardian item has the old id as new id: " .. tostring(item.id))
	end
	if type(item.accessoryTriangles) ~= "number" or item.accessoryTriangles > BUDGET or item.accessoryTriangles <= 0 then
		error(string.format("stage 2 guardian %s accessory triangles %s outside 1..%d", tostring(item.id), tostring(item.accessoryTriangles), BUDGET))
	end
end

local game = roblox.deserializePlace(fs.readFile(placeFile))
local rep = game:GetService("ReplicatedStorage")
local serverStorage = game:GetService("ServerStorage")
local manifestInst = serverStorage:FindFirstChild("GuardianManifest")
if manifestInst == nil or not manifestInst:IsA("LuaSourceContainer") then
	error("missing ServerStorage.GuardianManifest")
end
local manifest = manifestInst :: any

local function countOccurrences(hay: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local i = string.find(hay, needle, pos, true)
		if i == nil then
			break
		end
		n += 1
		pos = i + #needle
	end
	return n
end

local function replaceOnce(src: string, needle: string, repl: string, label: string): string
	local i = string.find(src, needle, 1, true)
	if i == nil then
		error("anchor missing: " .. label)
	end
	if countOccurrences(src, needle) ~= 1 then
		error("anchor found more than once: " .. label)
	end
	return string.sub(src, 1, i - 1) .. repl .. string.sub(src, i + #needle)
end

local function rigSlice(src: string): string
	local a = string.find(src, "\trig = {", 1, true)
	if a == nil then
		error("rig table anchor missing")
	end
	local b = string.find(src, "\n\taccessories = {", a, true)
	if b == nil then
		error("accessories table anchor missing")
	end
	return string.sub(src, a, b - 1)
end

local function moduleSourceFor(item: any): string
	local path = repoPath(item.moduleSource)
	return fs.readFile(path)
end

local function packFor(item: any): string
	if type(item.packId) == "string" then
		return item.packId
	end
	return "p" .. string.sub(item.id, 2)
end

local function entrySpan(src: string, packId: string): (number, number)
	local startNeedle = "\n\t" .. packId .. " = {\n"
	if countOccurrences(src, startNeedle) ~= 1 then
		error("manifest anchor missing or duplicated for " .. packId)
	end
	local start = string.find(src, startNeedle, 1, true) :: number + 1
	local stop = string.find(src, "\n\t},\n", start, true)
	if stop == nil then
		error("manifest entry end missing for " .. packId)
	end
	return start, stop + 4
end

local function transformManifest(src: string, item: any): string
	local packId = packFor(item)
	local oldId: string = item.previousModelAssetId
	local newId: string = item.modelAssetId
	local start, stop = entrySpan(src, packId)
	local block = string.sub(src, start, stop)
	block = replaceOnce(block, '\t\t\tmodelAssetId = "' .. oldId .. '",\n', '\t\t\tmodelAssetId = "' .. newId .. '",\n', packId .. " active id")
	local legacyAnchor = 'legacy = {\n\t\t\t\tmodelAssetId = "'
	local lstart = string.find(block, legacyAnchor, 1, true)
	if lstart == nil then
		error("legacy anchor missing for " .. packId)
	end
	local vstart = lstart + #legacyAnchor
	local vend = string.find(block, '"', vstart, true)
	if vend == nil then
		error("legacy id end missing for " .. packId)
	end
	block = string.sub(block, 1, vstart - 1) .. oldId .. string.sub(block, vend)
	return string.sub(src, 1, start - 1) .. block .. string.sub(src, stop + 1)
end

local function validateState(src: string): (boolean, string)
	local activeOk, markers = 0, 0
	local moduleOk = 0
	for _, item in ipairs(items) do
		local packId = packFor(item)
		local start, stop = entrySpan(src, packId)
		local block = string.sub(src, start, stop)
		if string.find(block, '\t\t\tmodelAssetId = "' .. item.modelAssetId .. '",\n', 1, true) ~= nil then
			activeOk += 1
			markers += 1
		end
		if string.find(block, 'legacy = {\n\t\t\t\tmodelAssetId = "' .. item.previousModelAssetId .. '"', 1, true) ~= nil then
			markers += 1
		end
		local inst = serverStorage:FindFirstChild("Guardian_" .. item.modelAssetId)
		if inst ~= nil and inst:IsA("ModuleScript") and (inst :: any).Source == moduleSourceFor(item) then
			moduleOk += 1
		end
	end
	if activeOk == #items and moduleOk == #items and markers == #items * 2 then
		return true, ""
	end
	local details = string.format("active=%d modules=%d markers=%d/%d", activeOk, moduleOk, markers, #items * 2)
	return false, details
end

local function insertModule(name: string, source: string, item: any)
	local existing = serverStorage:FindFirstChild(name)
	if existing ~= nil then
		error("module already exists: ServerStorage." .. name)
	end
	local oldName = "Guardian_" .. item.previousModelAssetId
	local oldInst = serverStorage:FindFirstChild(oldName)
	if oldInst == nil or not oldInst:IsA("ModuleScript") then
		error("old active module missing: ServerStorage." .. oldName)
	end
	local oldSrc: string = (oldInst :: any).Source
	if rigSlice(oldSrc) ~= rigSlice(source) then
		error("R15 rig table is not byte-identical for " .. tostring(item.id))
	end
	local inst = roblox.Instance.new("ModuleScript")
	inst.Name = name
	inst.Source = source
	inst:SetAttribute(MARKER, MARKER_VALUE)
	inst.Parent = serverStorage
end

-- ---------------------------------------------------------------------------- rollback mode
if rollbackArg ~= nil then
	local rbPath = rollbackArg
	if not fs.isFile(rbPath) then
		rbPath = repoPath(rbPath)
	end
	local rb: any = serde.decode("json", fs.readFile(rbPath))
	local marker = rep:GetAttribute(MARKER)
	local removed = 0
	local newModulesPresent = false
	for _, name in ipairs(rb.modules or {}) do
		local inst = serverStorage:FindFirstChild(name)
		if inst ~= nil then
			newModulesPresent = true
			if not inst:IsA("ModuleScript") then
				error("rollback anchor is not a ModuleScript: ServerStorage." .. name)
			end
			inst:Destroy()
			removed += 1
		end
	end
	local restoredManifest = false
	if type(rb.manifestSource) == "string" then
		restoredManifest = manifest.Source ~= rb.manifestSource
		manifest.Source = rb.manifestSource
	end
	if marker == nil and not restoredManifest and removed == 0 and not newModulesPresent then
		error("nothing to roll back: marker absent, manifest not patched, no new modules present")
	end
	if apply then
		rep:SetAttribute(MARKER, rb.oldMarker)
		fs.writeFile(placeFile, roblox.serializePlace(game))
		print(string.format("[qcguard_v81_s2] ROLLBACK complete: %d module(s) removed, GuardianManifest restored, marker %s cleared, wrote %s", removed, MARKER, placeFile))
	else
		print(string.format("[qcguard_v81_s2] rollback DRY RUN: would remove %d module(s), restore GuardianManifest and clear marker %s; dry run only: no file written. Re-run with --rollback %s --apply to restore.", removed, MARKER, rbPath))
	end
	process.exit(0)
end

-- ---------------------------------------------------------------------------- applied / pending state
local marker = rep:GetAttribute(MARKER)
local manifestSource: string = manifest.Source
local applied, stateDetail = validateState(manifestSource)
if applied and marker ~= nil then
	if marker ~= MARKER_VALUE then
		error(string.format("ReplicatedStorage has %s=%s but this script is %s", MARKER, tostring(marker), MARKER_VALUE))
	end
	print(string.format("[qcguard_v81_s2] already applied (%s): %d guardian modules carry the new accessory mesh, GuardianManifest points at the new ids, marker %s=%s. No changes written.", MARKER_VALUE, #items, MARKER, MARKER_VALUE))
	print(string.format("[qcguard_v81_s2] place file untouched: %s", placeFile))
	process.exit(0)
end
if marker ~= nil and not applied then
	error(string.format("partial apply: marker %s=%s present but %s; run rollback first", MARKER, tostring(marker), stateDetail))
end
if marker == nil and not applied then
	local newModulesPresent = 0
	for _, item in ipairs(items) do
		if serverStorage:FindFirstChild("Guardian_" .. item.modelAssetId) ~= nil then
			newModulesPresent += 1
		end
	end
	if newModulesPresent > 0 then
		error(string.format("partial apply: %d new guardian module(s) present without marker; restore Place1.rbxl from git before applying", newModulesPresent))
	end
end

-- ---------------------------------------------------------------------------- pending: validate and plan
local transformedManifest = manifestSource
local newModuleSources: { [string]: string } = {}
local totalAccessoryTriangles = 0
local totalAccessories = 0
for _, item in ipairs(items) do
	local source = moduleSourceFor(item)
	local oldName = "Guardian_" .. item.previousModelAssetId
	local oldInst = serverStorage:FindFirstChild(oldName)
	if oldInst == nil or not oldInst:IsA("ModuleScript") then
		error("old active module missing: ServerStorage." .. oldName)
	end
	local oldSrc: string = (oldInst :: any).Source
	if rigSlice(oldSrc) ~= rigSlice(source) then
		error("R15 rig table is not byte-identical for " .. tostring(item.id))
	end
	local newName = "Guardian_" .. item.modelAssetId
	if serverStorage:FindFirstChild(newName) ~= nil then
		error("new module already exists: ServerStorage." .. newName)
	end
	newModuleSources[newName] = source
	transformedManifest = transformManifest(transformedManifest, item)
	totalAccessoryTriangles += item.accessoryTriangles
	totalAccessories += item.accessoryCount or 0
end
if transformedManifest == manifestSource then
	error("manifest transform produced no change")
end

print(string.format("[qcguard_v81_s2] %s %s", MARKER_VALUE, if apply then "APPLY" else "DRY RUN"))
print(string.format("  PASS anchors : %d guardian manifest entries found (g6, g4), old active modules present", #items))
print(string.format("  PASS guards  : R15 body rig table byte-identical on all %d, %d accessory triangles total, %d accessories", #items, totalAccessoryTriangles, totalAccessories))
print(string.format("  PASS budget  : every uploaded guardian accessory budget <= %d", BUDGET))
print("  UNTOUCHED    : R15 rigs, 10 unit stage 2 modules, gameplay numbers (wake 1.5 s, chase speed 12, catch 2.5 studs, 20 s cap, 40-stud give-up, 16-stud safe room), roar/chase/carry clips, pack, fallback, GameConfig.Version, movement, audio, UI, VFX, terrain")

if apply then
	local rb: any = {
		pass = data.pass,
		marker = MARKER,
		markerValue = MARKER_VALUE,
		oldMarker = rep:GetAttribute(MARKER),
		manifestName = "GuardianManifest",
		manifestSource = manifestSource,
		modules = {},
		guardians = {},
	}
	for _, item in ipairs(items) do
		local newName = "Guardian_" .. item.modelAssetId
		insertModule(newName, newModuleSources[newName], item)
		table.insert(rb.modules, newName)
		table.insert(rb.guardians, {
			id = item.id,
			packId = packFor(item),
			modelAssetId = item.modelAssetId,
			previousModelAssetId = item.previousModelAssetId,
			accessoryTriangles = item.accessoryTriangles,
		})
	end
	manifest.Source = transformedManifest
	rep:SetAttribute(MARKER, MARKER_VALUE)
	fs.writeFile(rollbackOut, serde.encode("json", rb, true))
	fs.writeFile(placeFile, roblox.serializePlace(game))
	print(string.format("  WROTE %d new Guardian_<id> module(s), GuardianManifest active ids swapped, marker %s=%s", #items, MARKER, MARKER_VALUE))
	print(string.format("  WROTE %s (rollback manifest)", rollbackOut))
	print(string.format("  WROTE %s", placeFile))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
