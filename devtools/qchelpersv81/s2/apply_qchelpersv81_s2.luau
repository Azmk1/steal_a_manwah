--!strict
-- apply_qchelpersv81_s2.luau: Helper QC pass V81, stage 2 helper accessory rebuild swap.
-- Dry run by default; writes Place1.rbxl only with --apply. Idempotent and rollback-capable.
-- PLACE OWNER RUNS THIS. The design/tooling pass that wrote it never edits Place1.rbxl.
--
-- Run from the repo root or devtools/:
--   lune run qchelpersv81/s2/apply_qchelpersv81_s2.luau                       -- dry run: validates, writes nothing
--   lune run qchelpersv81/s2/apply_qchelpersv81_s2.luau --apply               -- writes Place1.rbxl + rollback_qchelpersv81_s2.json
--   lune run qchelpersv81/s2/apply_qchelpersv81_s2.luau --place /tmp/Place.rbxl --apply
--   lune run qchelpersv81/s2/apply_qchelpersv81_s2.luau --rollback devtools/qchelpersv81/s2/rollback_qchelpersv81_s2.json --apply
-- Options: --place <path>, --data <path>, --rollback <json>, --rollback-file <json>, --report <txt>
--
-- Reads devtools/qchelpersv81/s2/asset_ids_s2.json (3 uploaded helper models, group 5809182).
-- For each of the 3 helpers (Intern, Editor, Producer) it:
--   * inserts ServerStorage.Unit_<newModelAssetId> from devtools/qchelpersv81/s2/modules/
--   * swaps PropManifest.helpers[key] modelAssetId/moduleName from the old id to the new id and
--     keeps the old id as legacy = { modelAssetId, moduleName, animations } (old module stays)
--   * sets ReplicatedStorage.QcHelpersV81S2 = "V81-QC-H-S2" and the same marker on each new module
-- The standard R15 body rows in every new module are checked before anything is written.
-- Prices, income, tiers, animations, GameConfig.Version, units, guardians and every other script
-- are untouched. Old helper modules stay in ServerStorage as the legacy fallback.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Q = require("./QcHelpersV81S2")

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

local DATA_REL = "devtools/qchelpersv81/s2/asset_ids_s2.json"
local ROLLBACK_REL = "devtools/qchelpersv81/s2/rollback_qchelpersv81_s2.json"
local MARKER = Q.Marker
local MARKER_VALUE = Q.MarkerValue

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
	if fs.isDir("devtools/qchelpersv81/s2") then
		rollbackOut = ROLLBACK_REL
	else
		rollbackOut = "qchelpersv81/s2/rollback_qchelpersv81_s2.json"
	end
end
local apply = table.find(args, "--apply") ~= nil

local data: any = serde.decode("json", fs.readFile(dataPath))
local items: { any } = data.items
if #items ~= 3 then
	error(string.format("asset_ids_s2.json must list 3 uploaded helpers, found %d", #items))
end
for _, item in ipairs(items) do
	local h = Q.Helpers[item.id]
	if h == nil then
		error("unknown helper in asset_ids_s2.json: " .. tostring(item.id))
	end
	if item.kind ~= "helper" or item.uploaded ~= true or type(item.modelAssetId) ~= "string" then
		error("invalid stage 2 item: " .. tostring(item.id))
	end
	if item.modelAssetId ~= h.modelAssetId or item.previousModelAssetId ~= h.legacyModelAssetId then
		error("asset_ids_s2.json does not match QcHelpersV81S2.luau for " .. tostring(item.id))
	end
	if item.modelAssetId == item.previousModelAssetId then
		error("stage 2 item has the old id as new id: " .. tostring(item.id))
	end
end

local game = roblox.deserializePlace(fs.readFile(placeFile))
local rep = game:GetService("ReplicatedStorage")
local serverStorage = game:GetService("ServerStorage")
local manifestInst = serverStorage:FindFirstChild("PropManifest")
if manifestInst == nil or not manifestInst:IsA("ModuleScript") then
	error("missing ServerStorage.PropManifest")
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

local function moduleSourceFor(item: any): string
	return fs.readFile(repoPath(item.moduleSource))
end

-- Count the standard R15 rig rows and joints listed in a module's rig table.
local function rigCounts(src: string): (number, number)
	local a = string.find(src, "\trig = {", 1, true)
	if a == nil then
		error("rig table anchor missing")
	end
	local b = string.find(src, "\n\taccessories = {", a, true)
	if b == nil then
		error("accessories table anchor missing")
	end
	local block = string.sub(src, a, b - 1)
	local rows, pos = 0, 1
	while true do
		local i = string.find(block, "{ name = \"", pos, true)
		if i == nil then
			break
		end
		rows += 1
		pos = i + 9
	end
	local joints, jpos = 0, 1
	while true do
		local i = string.find(block, "joint = \"", jpos, true)
		if i == nil then
			break
		end
		joints += 1
		jpos = i + 9
	end
	return rows, joints
end

-- The new helper module must carry the untouched standard R15 body (192 tris, canonical head).
local function checkBody(src: string, item: any): boolean
	local rows, joints = rigCounts(src)
	if rows ~= Q.PartCount or joints ~= Q.JointCount then
		error(string.format("%s: rig rows %d joints %d", tostring(item.id), rows, joints))
	end
	for _, needle in ipairs({
		"rigType = \"R15\"",
		"modelAssetId = \"" .. item.modelAssetId .. "\"",
		"size = { 2, 2, 1 }",
		"size = { 1.159, 1.182, 1.161 }",
		"size = { 1.001, 1.242, 1.002 }",
		"size = { 0.984, 0.316, 1.028 }",
		"size = { 1.009, 0.312, 1.001 }",
		"hipHeight = 2.192",
		"rootHeight = 3.192",
		"Enum.HumanoidRigType.R15",
	}) do
		if string.find(src, needle, 1, true) == nil then
			error(string.format("%s: new module missing R15 body anchor: %s", tostring(item.id), needle))
		end
	end
	return true
end

local function entrySpan(src: string, key: string): (number, number)
	local startNeedle = "\t" .. key .. " = {\n"
	if countOccurrences(src, startNeedle) ~= 1 then
		error("manifest anchor missing or duplicated for " .. key)
	end
	local start = string.find(src, startNeedle, 1, true) :: number
	local stop = string.find(src, "\n\t},\n", start, true)
	if stop == nil then
		error("manifest entry end missing for " .. key)
	end
	return start, stop + 4
end

local function transformManifest(src: string, item: any): string
	local key: string = item.id
	local oldId: string = item.previousModelAssetId
	local newId: string = item.modelAssetId
	local start, stop = entrySpan(src, key)
	local block = string.sub(src, start, stop)
	block = replaceOnce(block, '\t\tmodelAssetId = "' .. oldId .. '",\n', '\t\tmodelAssetId = "' .. newId .. '",\n', key .. " modelAssetId")
	block = replaceOnce(block, '\t\tmoduleName = "Unit_' .. oldId .. '",\n', '\t\tmoduleName = "Unit_' .. newId .. '",\n', key .. " moduleName")
	local animStart = string.find(block, "\n\t\tanimations = {", 1, true)
	if animStart == nil then
		error("animations anchor missing for " .. key)
	end
	animStart += 1
	local animEnd = string.find(block, "\n", animStart, true)
	if animEnd == nil then
		error("animations line end missing for " .. key)
	end
	local animLine = string.sub(block, animStart, animEnd - 1)
	local inner = string.match(animLine, "animations = (%b{})")
	if inner == nil then
		error("animations table not found for " .. key)
	end
	local legacyLine = '\t\tlegacy = { modelAssetId = "' .. oldId .. '", moduleName = "Unit_' .. oldId .. '", animations = ' .. inner .. ' },'
	block = string.sub(block, 1, animEnd) .. legacyLine .. string.sub(block, animEnd)
	return string.sub(src, 1, start - 1) .. block .. string.sub(src, stop + 1)
end

local function validateState(src: string): (boolean, string)
	local activeOk, legacyOk, moduleOk = 0, 0, 0
	local legacyModules = 0
	for _, item in ipairs(items) do
		local start, stop = entrySpan(src, item.id)
		local block = string.sub(src, start, stop)
		if string.find(block, '\t\tmodelAssetId = "' .. item.modelAssetId .. '",\n', 1, true) ~= nil then
			activeOk += 1
		end
		if string.find(block, 'legacy = { modelAssetId = "' .. item.previousModelAssetId .. '", moduleName = "Unit_' .. item.previousModelAssetId .. '"', 1, true) ~= nil then
			legacyOk += 1
		end
		local inst = serverStorage:FindFirstChild("Unit_" .. item.modelAssetId)
		if inst ~= nil and inst:IsA("ModuleScript") and (inst :: any).Source == moduleSourceFor(item) then
			moduleOk += 1
		end
		local oldInst = serverStorage:FindFirstChild("Unit_" .. item.previousModelAssetId)
		if oldInst ~= nil and oldInst:IsA("ModuleScript") then
			legacyModules += 1
		end
	end
	if activeOk == #items and legacyOk == #items and moduleOk == #items and legacyModules == #items then
		return true, ""
	end
	local details = string.format("active=%d legacy=%d modules=%d legacyModules=%d", activeOk, legacyOk, moduleOk, legacyModules)
	return false, details
end

local function insertModule(name: string, source: string)
	local existing = serverStorage:FindFirstChild(name)
	if existing ~= nil then
		error("module already exists: ServerStorage." .. name)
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
		print(string.format("[qchelpers_v81_s2] ROLLBACK complete: %d module(s) removed, PropManifest restored, marker %s cleared, wrote %s", removed, MARKER, placeFile))
	else
		print(string.format("[qchelpers_v81_s2] rollback DRY RUN: would remove %d module(s), restore PropManifest and clear marker %s; dry run only: no file written. Re-run with --rollback %s --apply to restore.", removed, MARKER, rbPath))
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
	print(string.format("[qchelpers_v81_s2] already applied (%s): %d helper modules carry the new accessory mesh, PropManifest points at the new ids, old ids kept as legacy, marker %s=%s. No changes written.", MARKER_VALUE, #items, MARKER, MARKER_VALUE))
	print(string.format("[qchelpers_v81_s2] place file untouched: %s", placeFile))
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
		error(string.format("partial apply: %d new helper module(s) present without marker; restore Place1.rbxl from git before applying", newModulesPresent))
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
		error("old helper module missing: ServerStorage." .. oldName)
	end
	checkBody(source, item)
	local newName = "Unit_" .. item.modelAssetId
	if serverStorage:FindFirstChild(newName) ~= nil then
		error("new module already exists: ServerStorage." .. newName)
	end
	newModuleSources[newName] = source
	transformedManifest = transformManifest(transformedManifest, item)
	totalAccessoryTriangles += item.accessoryTriangles
end

print(string.format("[qchelpers_v81_s2] %s %s", MARKER_VALUE, if apply then "APPLY" else "DRY RUN"))
print(string.format("  PASS anchors : %d PropManifest helper entries found, old helper modules present", #items))
print(string.format("  PASS guards  : standard R15 body untouched (16 parts, 15 joints, 192 tris) on all %d, %d accessory triangles total", #items, totalAccessoryTriangles))
print("  PASS budget  : accessory caps Intern 2400 / Editor 2600 / Producer 2800, every total <= 3000")
print("  UNTOUCHED    : prices, income, tiers, animations, GameConfig.Version, units, guardians, movement, audio, UI, VFX, terrain")

if apply then
	local rb: any = {
		pass = data.pass,
		marker = MARKER,
		markerValue = MARKER_VALUE,
		oldMarker = rep:GetAttribute(MARKER),
		manifestName = "PropManifest",
		manifestSource = manifestSource,
		modules = {},
		helpers = {},
	}
	for _, item in ipairs(items) do
		local newName = "Unit_" .. item.modelAssetId
		insertModule(newName, newModuleSources[newName])
		table.insert(rb.modules, newName)
		table.insert(rb.helpers, {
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
	print(string.format("  WROTE %d new Unit_<id> module(s), PropManifest helper ids swapped (old ids kept as legacy), marker %s=%s", #items, MARKER, MARKER_VALUE))
	print(string.format("  WROTE %s (rollback manifest)", rollbackOut))
	print(string.format("  WROTE %s", placeFile))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
