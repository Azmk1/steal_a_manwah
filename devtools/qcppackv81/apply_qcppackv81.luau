--!strict
-- apply_qcppackv81.luau: Pack Loop Furniture QC pass V81, apply + rollback (headless, no Studio).
-- DESIGN AND TOOLING ONLY: run this only in the publisher chat. It writes the target place only
-- when --apply is given. It never bumps GameConfig.Version, never adds textures or asset ids,
-- never publishes and never touches gameplay numbers.
--
-- Run from the repo root (or devtools/):
--   lune run devtools/qcppackv81/apply_qcppackv81.luau                     -- dry run (stage all = 1+2+3)
--   lune run devtools/qcppackv81/apply_qcppackv81.luau --apply             -- writes Place1.rbxl + rollback manifest
--   lune run devtools/qcppackv81/apply_qcppackv81.luau --stage 1 --apply   -- stage 1 only
--   lune run devtools/qcppackv81/apply_qcppackv81.luau --stage 2 --apply   -- stage 2 only (needs stage 1)
--   lune run devtools/qcppackv81/apply_qcppackv81.luau --stage 3 --apply   -- stage 3 only (needs stages 1+2)
--   lune run devtools/qcppackv81/apply_qcppackv81.luau --rollback devtools/qcppackv81/rollback_qcppackv81.json --apply
-- Options: --place <path>, --stage all|1|2|3, --rollback <json>, --rollback-out <json>, --spec <path>.
--
-- Stage 1: 59 anchored position / size edits + 20 stale PerfV81_HatchPadMark parts removed.
--          0 parts added, 0 scripts edited. Marker QcPackV81 = "V81-QC-P".
-- Stage 2: 60 colour / material edits + 12 new trim / beacon parts + 1 anchored GameServer edit
--          (PEDESTAL_ACCENTS). Marker QcPackV81S2 = "V81-QC-P2".
-- Stage 3: 3 anchored GameServer edits (pack box label out, PackSign billboard in, PackSign toggle).
--          0 parts added or removed. Marker QcPackV81S3 = "V81-QC-P3".
-- Idempotent: absolute edits; a second --apply writes nothing. Rollback restores every snapshot,
-- recreates the 20 removed marks, removes the 12 added parts, restores the GameServer source and
-- clears all three markers.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Qc = require("./QcPackV81")

local Vector3 = roblox.Vector3
local Color3 = roblox.Color3

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function isFile(path: string): boolean
	local ok, meta = pcall(function()
		return fs.metadata(path)
	end)
	return ok and meta ~= nil and (type(meta) ~= "table" or meta.exists ~= false)
end

local DEV = if isFile("devtools/qcppackv81/qcppack_v81.json") then "devtools/qcppackv81/"
	elseif isFile("qcppackv81/qcppack_v81.json") then "qcppackv81/"
	else "../devtools/qcppackv81/"
local PLACE_REL = if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl"

local apply = table.find(args, "--apply") ~= nil
local placePath = flag("--place") or PLACE_REL
local specPath = flag("--spec") or (DEV .. "qcppack_v81.json")
local stage = flag("--stage") or "all"
if stage ~= "all" and stage ~= "1" and stage ~= "2" and stage ~= "3" then
	error("--stage must be all, 1, 2 or 3")
end
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-out") or (if placePath == PLACE_REL then DEV .. "rollback_qcppackv81.json" else placePath .. ".rollback_qcppackv81.json")

local spec = Qc.loadSpec(specPath)
local game = roblox.deserializePlace(fs.readFile(placePath))
local rs = game:GetService("ReplicatedStorage")

local function countParts(game_: any): number
	local n = 0
	for _, d in ipairs(game_:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not isFile(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local state = Qc.stateOf(game)
	if state == "pending" then
		print(string.format("[qcppackv81] already rolled back: ReplicatedStorage has no %s / %s / %s marker. No changes written.", Qc.Marker, Qc.MarkerS2, Qc.MarkerS3))
		process.exit(0)
	end
	if state == "invalid" then
		error("marker set is mixed; refusing to roll back")
	end
	for _, rec in ipairs(rb.parts or {}) do
		local part = Qc.resolve(game, rec.path)
		if part == nil or not part:IsA("BasePart") then
			error("rollback anchor missing (part snapshot): " .. tostring(rec.path))
		end
	end
	for _, rec in ipairs(rb.removed or {}) do
		if Qc.resolve(game, rec.parent) == nil then
			error("rollback anchor missing (parent of removed part): " .. tostring(rec.parent))
		end
		if Qc.resolve(game, rec.path) ~= nil then
			error("rollback target already exists: " .. tostring(rec.path))
		end
	end
	for path, _ in pairs(rb.scripts or {}) do
		local inst = Qc.resolve(game, path)
		if inst == nil or not inst:IsA("LuaSourceContainer") then
			error("rollback anchor missing (script): " .. tostring(path))
		end
	end
	for _, path in ipairs(rb.adds or {}) do
		if Qc.resolve(game, path) ~= nil then
			local part = Qc.resolve(game, path)
			if part == nil or not part:IsA("BasePart") then
				error("rollback add anchor is not a base part: " .. path)
			end
		end
	end
	print(string.format("[qcppackv81] %s ROLLBACK%s", Qc.MarkerS3Value, if apply then "" else " (DRY RUN)"))
	print(string.format("  restore %d part snapshots, recreate %d removed parts, remove %d added parts, restore %d script source(s), clear all markers", #(rb.parts or {}), #(rb.removed or {}), #(rb.adds or {}), (function()
		local n = 0
		for _ in pairs(rb.scripts or {}) do
			n += 1
		end
		return n
	end)()))
	if apply then
		for _, rec in ipairs(rb.parts or {}) do
			if not Qc.restorePart(game, rec) then
				error("rollback failed to restore " .. rec.path)
			end
		end
		local recreated = 0
		for _, rec in ipairs(rb.removed or {}) do
			if Qc.recreateRemoved(game, rec) ~= nil then
				recreated += 1
			end
		end
		local removed = 0
		for _, path in ipairs(rb.adds or {}) do
			local part = Qc.resolve(game, path)
			if part ~= nil then
				part:Destroy()
				removed += 1
			end
		end
		for path, src in pairs(rb.scripts or {}) do
			Qc.restoreScript(game, { path = path, source = src })
		end
		rs:SetAttribute(Qc.Marker, nil)
		rs:SetAttribute(Qc.MarkerS2, nil)
		rs:SetAttribute(Qc.MarkerS3, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  recreated %d removed parts, removed %d added parts; workspace parts now %d", recreated, removed, countParts(game)))
		print(string.format("  WROTE %s (rolled back, all markers cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback <json> --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local state = Qc.stateOf(game)
if state == "invalid" then
	error(string.format("ReplicatedStorage markers are mixed (%s=%s, %s=%s, %s=%s); refusing to continue", Qc.Marker, tostring(rs:GetAttribute(Qc.Marker)), Qc.MarkerS2, tostring(rs:GetAttribute(Qc.MarkerS2)), Qc.MarkerS3, tostring(rs:GetAttribute(Qc.MarkerS3))))
end
local doS1 = stage == "all" or stage == "1"
local doS2 = stage == "all" or stage == "2"
local doS3 = stage == "all" or stage == "3"
if stage == "1" and state ~= "pending" then
	print(string.format("[qcppackv81] already applied (state=%s): stage 1 has nothing to do. No changes written.", state))
	process.exit(0)
end
if stage == "2" and (state == "pending") then
	error("stage 2 needs stage 1 applied first (ReplicatedStorage." .. Qc.Marker .. " is missing); run --stage 1 or --stage all")
end
if stage == "2" and (state == "stage2" or state == "applied") then
	print(string.format("[qcppackv81] already applied (state=%s): stage 2 has nothing to do. No changes written.", state))
	process.exit(0)
end
if stage == "3" and (state == "pending" or state == "stage1") then
	error("stage 3 needs stages 1 + 2 applied first (state=" .. state .. "); run --stage all first")
end
if stage == "3" and state == "applied" then
	print(string.format("[qcppackv81] already applied (%s): markers %s=%s, %s=%s, %s=%s. No changes written.", Qc.MarkerS3Value, Qc.Marker, Qc.MarkerValue, Qc.MarkerS2, Qc.MarkerS2Value, Qc.MarkerS3, Qc.MarkerS3Value))
	process.exit(0)
end
if stage == "all" and state == "applied" then
	print(string.format("[qcppackv81] already applied (%s): markers %s=%s, %s=%s, %s=%s. No changes written.", Qc.MarkerS3Value, Qc.Marker, Qc.MarkerValue, Qc.MarkerS2, Qc.MarkerS2Value, Qc.MarkerS3, Qc.MarkerS3Value))
	process.exit(0)
end
-- stage "all" on a partially applied copy: run only the missing stages
local runS1 = doS1 and state == "pending"
local runS2 = doS2 and (state == "pending" or state == "stage1")
local runS3 = doS3 and state ~= "applied"

local gameConfig = rs:FindFirstChild("GameConfig")
local versionLine = "unknown"
if gameConfig ~= nil and gameConfig:IsA("LuaSourceContainer") then
	versionLine = string.match(gameConfig.Source, 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown"
end

local partsBefore = countParts(game)
print(string.format("[qcppackv81] %s %s (stage %s)", Qc.MarkerS3Value, if apply then "APPLY" else "DRY RUN", stage))
print(string.format("  place        : %s (GameConfig.Version stays %s, not a release)", placePath, versionLine))

local s1 = if runS1 then Qc.stage1Diff(game, spec) else { pending = {}, already = #spec.stage1.partEdits, missing = 0, removePending = {}, removeAlready = #spec.stage1.removes }
if s1.missing > 0 then
	error(string.format("stage 1 anchors missing: %d part(s) not found", s1.missing))
end
local s2 = if runS2 then Qc.stage2EditDiff(game, spec) else { pending = {}, already = #spec.stage2.partEdits, missing = 0 }
if s2.missing > 0 then
	error(string.format("stage 2 anchors missing: %d part(s) not found", s2.missing))
end
local ad = if runS2 then Qc.stage2AddDiff(game, spec) else { missing = {}, present = #spec.stage2.adds }
local sc2 = if runS2 then Qc.scriptDiff(game, spec.stage2.scripts) else { pending = {}, already = #spec.stage2.scripts, missing = {} }
if #sc2.missing > 0 then
	error("stage 2 script anchor missing: " .. tostring(sc2.missing[1].path) .. " (" .. tostring(sc2.missing[1].name) .. ")")
end
local sc3 = if runS3 then Qc.scriptDiff(game, spec.stage3.scripts) else { pending = {}, already = #spec.stage3.scripts, missing = {} }
if #sc3.missing > 0 then
	error("stage 3 script anchor missing: " .. tostring(sc3.missing[1].path) .. " (" .. tostring(sc3.missing[1].name) .. ")")
end

local changes = #s1.pending + #s1.removePending + #s2.pending + #ad.missing + #sc2.pending + #sc3.pending
local needM1 = runS1 and rs:GetAttribute(Qc.Marker) ~= Qc.MarkerValue
local needM2 = runS2 and rs:GetAttribute(Qc.MarkerS2) ~= Qc.MarkerS2Value
local needM3 = runS3 and rs:GetAttribute(Qc.MarkerS3) ~= Qc.MarkerS3Value
if changes == 0 and not needM1 and not needM2 and not needM3 then
	print("  changes      : 0 (every edit is already in place)")
	print("  dry run only: no file written; nothing to apply.")
	process.exit(0)
end

print(string.format("  stage 1      : %d / %d part edits to apply (%d already), %d / %d stale marks to remove (%d already), 0 scripts", #s1.pending, #spec.stage1.partEdits, s1.already, #s1.removePending, #spec.stage1.removes, s1.removeAlready))
print(string.format("  stage 2      : %d / %d colour-material edits to apply (%d already), %d / %d new parts to add (%d already), %d / %d script edits", #s2.pending, #spec.stage2.partEdits, s2.already, #ad.missing, #spec.stage2.adds, ad.present, #sc2.pending, #spec.stage2.scripts))
print(string.format("  stage 3      : %d / %d script edits to apply (%d already)", #sc3.pending, #spec.stage3.scripts, sc3.already))
print(string.format("  changes      : %d (%d stage 1 part edits, %d stale marks removed, %d stage 2 property edits, %d new parts, %d script edits)", changes, #s1.pending, #s1.removePending, #s2.pending, #ad.missing, #sc2.pending + #sc3.pending))

-- Guard: budget cap and final workspace count
local partsAfter = partsBefore - #s1.removePending + #ad.missing
if partsAfter > spec.budget.cap then
	error(string.format("guard failed: workspace parts %d would exceed the cap %d", partsAfter, spec.budget.cap))
end
local expectedFinal = spec.budget.after.workspaceParts
if stage == "all" and partsAfter ~= expectedFinal then
	error(string.format("guard failed: stage all should end at %d workspace parts, plan gives %d", expectedFinal, partsAfter))
end
if stage == "1" and partsAfter ~= spec.budget.stage1.workspaceParts then
	error(string.format("guard failed: stage 1 should end at %d workspace parts, plan gives %d", spec.budget.stage1.workspaceParts, partsAfter))
end

if not apply then
	print("  dry run only: no file written. Re-run with --apply to write the place.")
	process.exit(0)
end

-- ===== build the rollback record BEFORE changing anything =====
local rb: any = { version = Qc.MarkerS3Value, marker = Qc.Marker, markerS2 = Qc.MarkerS2, markerS3 = Qc.MarkerS3, gameConfigVersionAtApply = versionLine, parts = {}, scripts = {}, adds = {}, removes = {}, removed = {} }
if isFile(rollbackOut) and state ~= "pending" then
	-- merge with earlier stage manifests so one rollback always undoes the whole pass
	local ok, prev = pcall(function()
		return serde.decode("json", fs.readFile(rollbackOut))
	end)
	if ok and type(prev) == "table" and prev.version == Qc.MarkerS3Value then
		rb.parts = prev.parts or {}
		rb.scripts = prev.scripts or {}
		rb.adds = prev.adds or {}
		rb.removes = prev.removes or {}
		rb.removed = prev.removed or {}
	end
end
local seenPart: { [string]: boolean } = {}
for _, rec in ipairs(rb.parts) do
	seenPart[rec.path] = true
end
local seenAdd: { [string]: boolean } = {}
for _, path in ipairs(rb.adds) do
	seenAdd[path] = true
end
local seenRemove: { [string]: boolean } = {}
for _, path in ipairs(rb.removes) do
	seenRemove[path] = true
end
local function snap(e: any)
	local part = Qc.resolve(game, e.path)
	if part == nil then
		error("snapshot anchor missing: " .. e.path)
	end
	if not seenPart[e.path] then
		seenPart[e.path] = true
		table.insert(rb.parts, Qc.snapshotPart(game, part))
	end
end
local function snapScript(ed: any)
	if rb.scripts[ed.path] == nil then
		local inst = Qc.resolve(game, ed.path)
		if inst == nil or not inst:IsA("LuaSourceContainer") then
			error("script snapshot anchor missing: " .. ed.path)
		end
		rb.scripts[ed.path] = (inst :: any).Source
	end
end

-- ===== stage 1: position / size edits, then removals =====
if runS1 then
	for _, e in ipairs(s1.pending) do
		snap(e)
	end
	for _, r in ipairs(s1.removePending) do
		local part = Qc.resolve(game, r.path)
		if part == nil then
			error("stage 1 remove anchor missing: " .. r.path)
		end
		table.insert(rb.removes, r.path)
		table.insert(rb.removed, Qc.snapshotRemoved(game, part))
	end
	for _, e in ipairs(s1.pending) do
		local part = Qc.resolve(game, e.path)
		if e.pos ~= nil then
			part.CFrame = Qc.position(part, e.pos)
		end
		if e.size ~= nil then
			part.Size = Vector3.new(e.size[1], e.size[2], e.size[3])
		end
	end
	for _, r in ipairs(s1.removePending) do
		local part = Qc.resolve(game, r.path)
		if part ~= nil then
			part:Destroy()
		end
	end
	rs:SetAttribute(Qc.Marker, Qc.MarkerValue)
end

-- ===== stage 2: colour / material, new parts, decor accents script =====
if runS2 then
	for _, e in ipairs(s2.pending) do
		snap(e)
	end
	for _, e in ipairs(s2.pending) do
		local part = Qc.resolve(game, e.path)
		if e.rgb ~= nil then
			part.Color = Color3.fromRGB(e.rgb[1], e.rgb[2], e.rgb[3])
		end
		if e.material ~= nil then
			part.Material = (roblox.Enum.Material :: any)[e.material]
		end
	end
	for _, a in ipairs(ad.missing) do
		if Qc.createAdd(game, a) == nil then
			error("stage 2 add parent missing: " .. a.parent)
		end
		local addPath = Qc.addPath(a)
		if not seenAdd[addPath] then
			seenAdd[addPath] = true
			table.insert(rb.adds, addPath)
		end
	end
	for _, ed in ipairs(sc2.pending) do
		snapScript(ed)
		if not Qc.applyScript(game, ed) then
			error("stage 2 script edit failed: " .. ed.path .. " (" .. ed.name .. ")")
		end
	end
	rs:SetAttribute(Qc.MarkerS2, Qc.MarkerS2Value)
end

-- ===== stage 3: pack sign script edits =====
if runS3 then
	for _, ed in ipairs(sc3.pending) do
		snapScript(ed)
		if not Qc.applyScript(game, ed) then
			error("stage 3 script edit failed: " .. ed.path .. " (" .. ed.name .. ")")
		end
	end
	rs:SetAttribute(Qc.MarkerS3, Qc.MarkerS3Value)
end

local finalParts = countParts(game)
fs.writeFile(rollbackOut, serde.encode("json", rb, true))
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("  workspace    : %d -> %d parts (%d cap); rollback manifest %d part snapshots, %d removed parts, %d added parts, %d script source(s)", partsBefore, finalParts, spec.budget.cap, #rb.parts, #rb.removed, #rb.adds, (function()
	local n = 0
	for _ in pairs(rb.scripts) do
		n += 1
	end
	return n
end)()))
print(string.format("  WROTE %s", placePath))
print(string.format("  WROTE %s", rollbackOut))
process.exit(0)
