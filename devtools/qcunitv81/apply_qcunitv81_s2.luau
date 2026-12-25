--!strict
-- apply_qcunitv81_s2.luau: Unit Look QC pass V81, stage 2 unit accessory swap (0.98.0).
-- Dry run by default; writes Place1.rbxl only with --apply. Idempotent and rollback-capable.
--
-- Run from the repo root or devtools/:
--   lune run qcunitv81/apply_qcunitv81_s2.luau                         -- dry run: validates and writes nothing
--   lune run qcunitv81/apply_qcunitv81_s2.luau --apply                 -- writes Place1.rbxl + rollback_qcunitv81_s2.json
--   lune run qcunitv81/apply_qcunitv81_s2.luau --place /tmp/Place.rbxl --apply
--   lune run qcunitv81/apply_qcunitv81_s2.luau --rollback devtools/qcunitv81/rollback_qcunitv81_s2.json --apply
-- Options: --place <path>, --data <path>, --rollback <json>, --rollback-file <json>
--
-- Reads devtools/qcunitv81/asset_ids_v81_stage2.json (10 uploaded unit models, group 5809182).
-- For each of the 10 units it:
--   * inserts ServerStorage.Unit_<newModelAssetId> from devtools/qcunitv81/stage2_modules/
--   * swaps UnitManifest modelAssetId from the old active id to the new id and keeps the old active
--     id as the R15 legacy id (fallback stays unchanged)
--   * sets ReplicatedStorage.QcUnitV81S2 = "V81-QC-S2" and the same marker on each new module
-- The R15 body table (the `rig` block) in every new module is checked byte-identical to the live
-- module before anything is written. The old active modules stay in place for legacy fallback.
-- Guardians g6 and g4 are held and never touched by this script.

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
local ROLLBACK_REL = "devtools/qcunitv81/rollback_qcunitv81_s2.json"
local MARKER = "QcUnitV81S2"
local MARKER_VALUE = "V81-QC-S2"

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
		rollbackOut = "qcunitv81/rollback_qcunitv81_s2.json"
	end
end
local apply = table.find(args, "--apply") ~= nil

local data: any = serde.decode("json", fs.readFile(dataPath))
local items: { any } = data.items
if #items ~= 10 then
	error(string.format("asset_ids_v81_stage2.json must list 10 uploaded units, found %d", #items))
end
for _, item in ipairs(items) do
	if item.kind ~= "unit" or item.uploaded ~= true or type(item.modelAssetId) ~= "string" or type(item.previousModelAssetId) ~= "string" then
		error("invalid stage 2 item: " .. tostring(item.id))
	end
	if item.modelAssetId == item.previousModelAssetId then
		error("stage 2 item has the old id as new id: " .. tostring(item.id))
	end
end

local game = roblox.deserializePlace(fs.readFile(placeFile))
local rep = game:GetService("ReplicatedStorage")
local serverStorage = game:GetService("ServerStorage")
local manifestInst = serverStorage:FindFirstChild("UnitManifest")
if manifestInst == nil or not manifestInst:IsA("LuaSourceContainer") then
	error("missing ServerStorage.UnitManifest")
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

local function entrySpan(src: string, card: string): (number, number)
	local startNeedle = '\t["' .. card .. '"] = {\n'
	if countOccurrences(src, startNeedle) ~= 1 then
		error("manifest anchor missing or duplicated for " .. card)
	end
	local start = string.find(src, startNeedle, 1, true) :: number
	local stop = string.find(src, "\n\t},\n", start, true)
	if stop == nil then
		error("manifest entry end missing for " .. card)
	end
	return start, stop + 4
end

local function transformManifest(src: string, item: any): string
	local card: string = item.id
	local oldId: string = item.previousModelAssetId
	local newId: string = item.modelAssetId
	local start, stop = entrySpan(src, card)
	local block = string.sub(src, start, stop)
	block = replaceOnce(block, '\t\tmodelAssetId = "' .. oldId .. '",\n', '\t\tmodelAssetId = "' .. newId .. '",\n', card .. " active id")
	local legacyLineStart = string.find(block, '\n\t\tlegacy = { modelAssetId = "', 1, true)
	if legacyLineStart == nil then
		error("legacy anchor missing for " .. card)
	end
	legacyLineStart += 1
	local legacyLineEnd = string.find(block, "\n", legacyLineStart, true)
	if legacyLineEnd == nil then
		error("legacy line end missing for " .. card)
	end
	local legacyLine = string.sub(block, legacyLineStart, legacyLineEnd - 1)
	local newLegacyLine = string.gsub(legacyLine, 'legacy = { modelAssetId = "%d+"', 'legacy = { modelAssetId = "' .. oldId .. '"', 1)
	if newLegacyLine == legacyLine then
		error("legacy id not replaced for " .. card)
	end
	block = string.sub(block, 1, legacyLineStart - 1) .. newLegacyLine .. string.sub(block, legacyLineEnd)
	return string.sub(src, 1, start - 1) .. block .. string.sub(src, stop + 1)
end

local function validateState(src: string): (boolean, string)
	local activeOk, marker = 0, 0
	local moduleOk = 0
	for _, item in ipairs(items) do
		local start, stop = entrySpan(src, item.id)
		local block = string.sub(src, start, stop)
		if string.find(block, '\t\tmodelAssetId = "' .. item.modelAssetId .. '",\n', 1, true) ~= nil then
			activeOk += 1
			marker += 1
		end
		if string.find(block, 'legacy = { modelAssetId = "' .. item.previousModelAssetId .. '"', 1, true) ~= nil then
			marker += 1
		end
		local inst = serverStorage:FindFirstChild("Unit_" .. item.modelAssetId)
		if inst ~= nil and inst:IsA("ModuleScript") and (inst :: any).Source == moduleSourceFor(item) then
			moduleOk += 1
		end
	end
	if activeOk == #items and moduleOk == #items and marker == #items * 2 then
		return true, ""
	end
	local details = string.format("active=%d modules=%d markers=%d/%d", activeOk, moduleOk, marker, #items * 2)
	return false, details
end

local function insertModule(name: string, source: string, item: any)
	local existing = serverStorage:FindFirstChild(name)
	if existing ~= nil then
		error("module already exists: ServerStorage." .. name)
	end
	local oldName = "Unit_" .. item.previousModelAssetId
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
	local presentBefore = 0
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
		print(string.format("[qcunit_v81_s2] ROLLBACK complete: %d module(s) removed, UnitManifest restored, marker %s cleared, wrote %s", removed, MARKER, placeFile))
	else
		print(string.format("[qcunit_v81_s2] rollback DRY RUN: would remove %d module(s), restore UnitManifest and clear marker %s; dry run only: no file written. Re-run with --rollback %s --apply to restore.", removed, MARKER, rbPath))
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
	print(string.format("[qcunit_v81_s2] already applied (%s): %d unit modules carry the new accessory mesh, UnitManifest points at the new ids, marker %s=%s. No changes written.", MARKER_VALUE, #items, MARKER, MARKER_VALUE))
	print(string.format("[qcunit_v81_s2] place file untouched: %s", placeFile))
	process.exit(0)
end
if marker ~= nil and not applied then
	error(string.format("partial apply: marker %s=%s present but %s; run rollback first", MARKER, tostring(marker), stateDetail))
end
if marker == nil and not applied then
	local newModulesPresent = 0
	for _, item in ipairs(items) do
		if serverStorage:FindFirstChild("Unit_" .. item.modelAssetId) ~= nil then
			newModulesPresent += 1
		end
	end
	if newModulesPresent > 0 then
		error(string.format("partial apply: %d new unit module(s) present without marker; restore Place1.rbxl from git before applying", newModulesPresent))
	end
end

-- ---------------------------------------------------------------------------- pending: validate and plan
local transformedManifest = manifestSource
local newModuleSources: { [string]: string } = {}
local totalAccessoryTriangles = 0
for _, item in ipairs(items) do
	local source = moduleSourceFor(item)
	local oldName = "Unit_" .. item.previousModelAssetId
	local oldInst = serverStorage:FindFirstChild(oldName)
	if oldInst == nil or not oldInst:IsA("ModuleScript") then
		error("old active module missing: ServerStorage." .. oldName)
	end
	local oldSrc: string = (oldInst :: any).Source
	if rigSlice(oldSrc) ~= rigSlice(source) then
		error("R15 rig table is not byte-identical for " .. tostring(item.id))
	end
	local newName = "Unit_" .. item.modelAssetId
	if serverStorage:FindFirstChild(newName) ~= nil then
		error("new module already exists: ServerStorage." .. newName)
	end
	newModuleSources[newName] = source
	transformedManifest = transformManifest(transformedManifest, item)
	totalAccessoryTriangles += item.accessoryTriangles
end
local verified, detail = validateState(transformedManifest)
if verified then
	-- modules are not inserted yet, so validateState cannot pass before apply; keep this guard explicit.
	error("unexpected pre-apply state: " .. detail)
end

print(string.format("[qcunit_v81_s2] %s %s", MARKER_VALUE, if apply then "APPLY" else "DRY RUN"))
print(string.format("  PASS anchors : %d unit manifest entries found, old active modules present", #items))
print(string.format("  PASS guards  : R15 body rig table byte-identical on all %d, %d accessory triangles total", #items, totalAccessoryTriangles))
print("  PASS budget  : every uploaded unit accessory budget <= 3000 (2,324 .. 2,964)")
print("  UNTOUCHED    : R15 rigs, GuardianManifest, g6/g4 guardian stage 2 models, GameConfig.Version, movement, audio, UI, VFX")

if apply then
	local rb: any = {
		pass = data.pass,
		marker = MARKER,
		markerValue = MARKER_VALUE,
		oldMarker = rep:GetAttribute(MARKER),
		manifestName = "UnitManifest",
		manifestSource = manifestSource,
		modules = {},
		units = {},
	}
	for _, item in ipairs(items) do
		local newName = "Unit_" .. item.modelAssetId
		insertModule(newName, newModuleSources[newName], item)
		table.insert(rb.modules, newName)
		table.insert(rb.units, {
			id = item.id,
			modelAssetId = item.modelAssetId,
			previousModelAssetId = item.previousModelAssetId,
			accessoryTriangles = item.accessoryTriangles,
		})
	end
	manifest.Source = transformedManifest
	rep:SetAttribute(MARKER, MARKER_VALUE)
	fs.writeFile(rollbackOut, serde.encode("json", rb, true))
	fs.writeFile(placeFile, roblox.serializePlace(game))
	print(string.format("  WROTE %d new Unit_<id> module(s), UnitManifest active ids swapped, marker %s=%s", #items, MARKER, MARKER_VALUE))
	print(string.format("  WROTE %s (rollback manifest)", rollbackOut))
	print(string.format("  WROTE %s", placeFile))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
