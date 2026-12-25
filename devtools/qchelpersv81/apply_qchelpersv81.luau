--!strict
-- apply_qchelpersv81.luau: Helper and NPC Proportion QC pass V81 (QC Helpers V81).
-- Dry run by default; writes Place1.rbxl only with --apply. Idempotent and rollback-capable.
--
-- Run from the repo root or devtools/:
--   lune run devtools/qchelpersv81/apply_qchelpersv81.luau                  -- dry run: validates, writes nothing
--   lune run devtools/qchelpersv81/apply_qchelpersv81.luau --apply          -- writes Place1.rbxl + rollback_qchelpersv81.json
--   lune run devtools/qchelpersv81/apply_qchelpersv81.luau --place /tmp/Place.rbxl --apply
--   lune run devtools/qchelpersv81/apply_qchelpersv81.luau --rollback devtools/qchelpersv81/rollback_qchelpersv81.json --apply
-- Options: --place <path>, --rollback <json>, --rollback-out <json>, --spec <path>
--
-- For each of the 3 real helper modules (Intern, Editor, Producer) it replaces the 16-row rig table
-- with the standard R15 rows (Head at 1.05 / 1.08 / 1.06 x R15 head), sets Unit.rootHeight = 3.1924
-- and humanoid.HipHeight = 2.1924, inserts ReplicatedStorage.QcHelpersV81 (the pure edit list) and
-- sets marker QcHelpersV81 = "V81-QC-H" on ReplicatedStorage and on each patched helper module.
-- It never changes model ids, animations, PropManifest, GameConfig.Version, prices, income or gameplay.
-- 0 BaseParts added or removed, 0 draw-call proxies added, 1 ModuleScript added.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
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
	local candidates = { rel, "../" .. rel }
	local base = string.match(rel, "([^/]+)$")
	if base ~= nil then
		table.insert(candidates, "qchelpersv81/" .. base)
		table.insert(candidates, "../qchelpersv81/" .. base)
	end
	for _, c in ipairs(candidates) do
		if fs.isFile(c) then
			return c
		end
	end
	error("missing repo path: " .. rel)
end

local DATA_REL = "devtools/qchelpersv81/QcHelpersV81.luau"
local ROLLBACK_REL = "devtools/qchelpersv81/rollback_qchelpersv81.json"
local apply = table.find(args, "--apply") ~= nil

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
local specPath = flag("--spec") or repoPath(DATA_REL)
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-out")
if rollbackOut == nil then
	if fs.isDir("devtools/qchelpersv81") then
		rollbackOut = ROLLBACK_REL
	else
		rollbackOut = "qchelpersv81/rollback_qchelpersv81.json"
	end
end

local specSource = fs.readFile(specPath)
local Q = luau.load(specSource)()
local MARKER: string = Q.Marker
local MARKER_VALUE: string = Q.MarkerValue
if #Q.Order ~= 3 or Q.RealHelperCount ~= 3 then
	error("QcHelpersV81 must list the 3 real helpers (Intern, Editor, Producer)")
end

local game = roblox.deserializePlace(fs.readFile(placeFile))
local rep = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")

local function helperInstance(id: string): any
	local h = Q.Helpers[id]
	local inst = ss:FindFirstChild(h.moduleName)
	if inst == nil or not inst:IsA("ModuleScript") then
		error("missing ServerStorage." .. tostring(h.moduleName))
	end
	return inst
end

-- Returns "pending" | "applied" | "partial", detail
local function classify(): (string, string)
	local repMarker = rep:GetAttribute(MARKER)
	local specInst = ss:FindFirstChild("QcHelpersV81")
	-- the inserted module lives in ReplicatedStorage, not ServerStorage
	local inserted = rep:FindFirstChild("QcHelpersV81")
	local beforeCount, appliedCount, attrCount = 0, 0, 0
	local details: { string } = {}
	for _, id in ipairs(Q.Order) do
		local inst = ss:FindFirstChild(Q.Helpers[id].moduleName)
		if inst == nil or not inst:IsA("ModuleScript") then
			table.insert(details, id .. " module missing")
		else
			local src: string = (inst :: any).Source
			if Q.sourceIsBefore(src, id) then
				beforeCount += 1
			elseif Q.sourceIsApplied(src, id) then
				appliedCount += 1
			else
				table.insert(details, id .. " source neither before nor applied")
			end
			if (inst :: any):GetAttribute(MARKER) == MARKER_VALUE then
				attrCount += 1
			end
		end
	end
	local insertedOk = inserted ~= nil and inserted:IsA("ModuleScript") and (inserted :: any).Source == specSource
	if specInst ~= nil then
		table.insert(details, "unexpected ServerStorage.QcHelpersV81")
	end
	if beforeCount == 3 and repMarker == nil and inserted == nil and attrCount == 0 then
		return "pending", ""
	end
	if appliedCount == 3 and repMarker == MARKER_VALUE and insertedOk and attrCount == 3 then
		return "applied", ""
	end
	if appliedCount == 3 and repMarker == MARKER_VALUE and insertedOk and attrCount == 0 then
		-- helper module attributes are set in the same apply as the source edits; missing = partial
		return "partial", "helper module markers missing"
	end
	if #details == 0 then
		table.insert(
			details,
			string.format(
				"before=%d applied=%d moduleMarkers=%d/3 repMarker=%s insertedModule=%s",
				beforeCount,
				appliedCount,
				attrCount,
				tostring(repMarker),
				if inserted == nil then "absent" else "present"
			)
		)
	end
	return "partial", table.concat(details, "; ")
end

-- ---------------------------------------------------------------------------- rollback mode
if rollbackArg ~= nil then
	local rbPath = rollbackArg
	if not fs.isFile(rbPath) then
		rbPath = repoPath(rbPath)
	end
	local rb: any = serde.decode("json", fs.readFile(rbPath))
	if rb.marker ~= MARKER or rb.markerValue ~= MARKER_VALUE then
		error("rollback file is not for this pass")
	end
	local restoredSources, clearedMarkers, destroyedModule = 0, 0, false
	for _, entry in ipairs(rb.modules or {}) do
		local inst = ss:FindFirstChild(entry.name)
		if inst == nil or not inst:IsA("ModuleScript") then
			error("rollback anchor is not a ModuleScript: ServerStorage." .. tostring(entry.name))
		end
		if (inst :: any).Source ~= entry.source then
			(inst :: any).Source = entry.source
			restoredSources += 1
		end
		if (inst :: any):GetAttribute(MARKER) ~= nil then
			if entry.oldAttr == nil then
				(inst :: any):SetAttribute(MARKER, nil)
			else
				(inst :: any):SetAttribute(MARKER, entry.oldAttr)
			end
			clearedMarkers += 1
		end
	end
	local inserted = rep:FindFirstChild("QcHelpersV81")
	if inserted ~= nil then
		if not inserted:IsA("ModuleScript") then
			error("rollback anchor ReplicatedStorage.QcHelpersV81 is not a ModuleScript")
		end
		inserted:Destroy()
		destroyedModule = true
	end
	local restoredRepMarker = false
	if rep:GetAttribute(MARKER) ~= nil then
		rep:SetAttribute(MARKER, rb.oldMarker)
		restoredRepMarker = true
	end
	if restoredSources == 0 and clearedMarkers == 0 and not destroyedModule and rep:GetAttribute(MARKER) == nil then
		error("nothing to roll back: helper sources already baseline, module absent, marker absent")
	end
	if apply then
		fs.writeFile(placeFile, roblox.serializePlace(game))
		print(
			string.format(
				"[qc_helpers_v81] ROLLBACK complete: %d helper module(s) restored, %d module marker(s) cleared, inserted module %s, marker %s cleared, wrote %s",
				restoredSources,
				clearedMarkers,
				if destroyedModule then "removed" else "already absent",
				MARKER,
				placeFile
			)
		)
	else
		print(
			string.format(
				"[qc_helpers_v81] rollback DRY RUN: would restore %d helper module(s), clear %d marker(s), remove inserted module (%s), clear marker %s; dry run only: no file written. Re-run with --rollback %s --apply to restore.",
				restoredSources,
				clearedMarkers,
				if destroyedModule then "present" else "absent",
				MARKER,
				rbPath
			)
		)
	end
	process.exit(0)
end

-- ---------------------------------------------------------------------------- applied / pending state
local state, detail = classify()
if state == "applied" then
	print(string.format("[qc_helpers_v81] already applied (%s): 3 helper modules carry the R15 rig rows and settings, marker %s=%s. No changes written.", MARKER_VALUE, MARKER, MARKER_VALUE))
	print(string.format("[qc_helpers_v81] place file untouched: %s", placeFile))
	process.exit(0)
elseif state == "partial" then
	error(string.format("partial apply: %s; run rollback first (restore Place1.rbxl from git if no rollback file exists)", detail))
end

-- ---------------------------------------------------------------------------- pending: validate and plan
local newSources: { [string]: string } = {}
local totalChanges = 0
local recostParts: { string } = {}
for _, id in ipairs(Q.Order) do
	local h = Q.Helpers[id]
	local inst = helperInstance(id)
	local src: string = inst.Source
	if not Q.sourceIsBefore(src, id) then
		error("baseline anchor mismatch for " .. id .. ": rig rows or height settings are not the live baseline")
	end
	local rig = Q.parseRig(src)
	if #rig ~= 16 then
		error(string.format("%s: expected 16 rig rows, found %d", id, #rig))
	end
	local okBefore, issuesBefore = Q.checkRig(rig, h.headScale)
	if okBefore then
		error(id .. ": baseline already passes target checks; refusing to apply a no-op")
	end
	if #issuesBefore < 20 then
		error(id .. ": baseline has too few faults to be the live helper")
	end
	local patched, err = Q.patchSource(src, id)
	if patched == nil then
		error(id .. ": " .. tostring(err))
	end
	local afterRig = Q.parseRig(patched)
	local okAfter, issuesAfter = Q.checkRig(afterRig, h.headScale)
	if not okAfter then
		error(id .. ": patched rig fails target checks: " .. table.concat(issuesAfter, ", "))
	end
	newSources[id] = patched
	totalChanges += h.editCount
	table.insert(
		recostParts,
		string.format("%s %d accessories (proposed rebuild %d, total %d)", h.name, h.triangles.accessories, h.triangles.proposedAccessories, h.triangles.proposedTotal)
	)
end
if rep:FindFirstChild("QcHelpersV81") ~= nil then
	error("ReplicatedStorage.QcHelpersV81 already exists on a pending place")
end

print(string.format("[qc_helpers_v81] %s %s", MARKER_VALUE, if apply then "APPLY" else "DRY RUN"))
print(string.format("  PASS anchors : %d helper modules found in ServerStorage with live baseline rigs (16 rows each)", #Q.Order))
print(string.format("  PASS edits   : %d source edits (16 R15 rig rows + Unit.rootHeight + humanoid.HipHeight per helper)", totalChanges))
print(string.format("  PASS markers : 4 (ReplicatedStorage + 3 helper modules) = %s=%s; 1 ModuleScript ReplicatedStorage.QcHelpersV81", MARKER, MARKER_VALUE))
print("  PASS guards  : standard R15 body rows and pivots on all 3, head x1.05 / x1.08 / x1.06 inside 1.0..1.1, total height within 2%")
print("  PASS budget  : 0 triangles changed, 0 BaseParts added or removed, 0 draw-call proxies added; recost: " .. table.concat(recostParts, "; "))
print("  UNTOUCHED    : helper model ids, animation ids, PropManifest, GameConfig.Version, prices, income, units, guardians, movement, audio, UI, VFX")

if not apply then
	print("  dry run only: no file written. Re-run with --apply to write the place.")
	process.exit(0)
end

local rb: any = {
	pass = Q.Pass,
	id = Q.Id,
	marker = MARKER,
	markerValue = MARKER_VALUE,
	oldMarker = rep:GetAttribute(MARKER),
	insertedModule = "QcHelpersV81",
	modules = {},
}
for _, id in ipairs(Q.Order) do
	local h = Q.Helpers[id]
	local inst = helperInstance(id)
	table.insert(rb.modules, {
		id = id,
		name = h.moduleName,
		source = inst.Source,
		oldAttr = inst:GetAttribute(MARKER),
		modelAssetId = h.modelAssetId,
	})
end
for _, entry in ipairs(rb.modules) do
	local inst = helperInstance(entry.id)
	inst.Source = newSources[entry.id]
	inst:SetAttribute(MARKER, MARKER_VALUE)
end
local inserted = roblox.Instance.new("ModuleScript")
inserted.Name = "QcHelpersV81"
inserted.Source = specSource
inserted.Parent = rep
rep:SetAttribute(MARKER, MARKER_VALUE)
fs.writeFile(rollbackOut, serde.encode("json", rb, true))
fs.writeFile(placeFile, roblox.serializePlace(game))
print(string.format("  WROTE 3 helper modules (54 source edits), ReplicatedStorage.QcHelpersV81, marker %s=%s", MARKER, MARKER_VALUE))
print(string.format("  WROTE %s (rollback manifest)", rollbackOut))
print(string.format("  WROTE %s", placeFile))
