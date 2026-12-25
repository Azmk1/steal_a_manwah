--!strict
-- apply_qcpickupv81.luau: QC Pickup V81 apply + rollback (headless, no Studio).
-- DESIGN AND TOOLING ONLY: run this only in the publisher chat. It writes the target place only
-- when --apply is given. It never bumps GameConfig.Version (stays 0.105.0), never adds or removes a
-- Workspace part, never adds an asset id, never publishes and never touches gameplay numbers.
--
-- Run from the repo root (or devtools/):
--   lune run devtools/qcpickupv81/apply_qcpickupv81.luau                     -- dry run (stage all = 1+2+3)
--   lune run devtools/qcpickupv81/apply_qcpickupv81.luau --apply             -- writes Place1.rbxl + rollback manifest
--   lune run devtools/qcpickupv81/apply_qcpickupv81.luau --stage 1 --apply   -- stage 1 only
--   lune run devtools/qcpickupv81/apply_qcpickupv81.luau --stage 2 --apply   -- stage 2 only (needs stage 1)
--   lune run devtools/qcpickupv81/apply_qcpickupv81.luau --stage 3 --apply   -- stage 3 only (needs stages 1+2)
--   lune run devtools/qcpickupv81/apply_qcpickupv81.luau --rollback devtools/qcpickupv81/rollback_qcpickupv81.json --apply
-- Options: --place <path>, --stage all|1|2|3, --rollback <json>, --rollback-out <json>, --spec <path>.
--
-- Stage 1: 2 added scripts (ReplicatedStorage.PackCarryV81, StarterPlayerScripts.PackCarryClient) and
--          13 anchored GameServer edits: the carrying state goes through the shared module.
--          Marker QcPickupV81 = "V81-QC-PK1".
-- Stage 2: 2 anchored GameServer edits: pickup whoosh + hatch_land_ring_v81 cue in takePack, and
--          setPedestalTaken hides the prompt first, then the pack box and PackSign together.
--          Marker QcPickupV81S2 = "V81-QC-PK2".
-- Stage 3: 1 anchored GameServer edit (plot hatch pad loop + HatchPadState) and 1 added script
--          (StarterPlayerScripts.HatchPadClient paints idle / ready / hatching). Marker "V81-QC-PK3".
-- Idempotent: absolute edits; a second --apply writes nothing. Rollback restores every edited
-- script, removes the 3 added scripts and clears all three markers.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Qc = require("./QcPickupV81")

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

local DEV = if isFile("devtools/qcpickupv81/qcpickup_v81.json") then "devtools/qcpickupv81/"
	elseif isFile("qcpickupv81/qcpickup_v81.json") then "qcpickupv81/"
	else "../devtools/qcpickupv81/"
local PLACE_REL = if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl"

local apply = table.find(args, "--apply") ~= nil
local placePath = flag("--place") or PLACE_REL
local specPath = flag("--spec") or (DEV .. "qcpickup_v81.json")
local stage = flag("--stage") or "all"
if stage ~= "all" and stage ~= "1" and stage ~= "2" and stage ~= "3" then
	error("--stage must be all, 1, 2 or 3")
end
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-out") or (if placePath == PLACE_REL then DEV .. "rollback_qcpickupv81.json" else placePath .. ".rollback_qcpickupv81.json")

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

local function countKeys(t: any): number
	local n = 0
	for _ in pairs(t) do
		n += 1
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
		print(string.format("[qcpickupv81] already rolled back: ReplicatedStorage has no %s / %s / %s marker. No changes written.", Qc.Marker, Qc.MarkerS2, Qc.MarkerS3))
		process.exit(0)
	end
	if state == "invalid" then
		error("marker set is mixed; refusing to roll back")
	end
	for path, _ in pairs(rb.scripts or {}) do
		local inst = Qc.resolve(game, path)
		if inst == nil or not inst:IsA("LuaSourceContainer") then
			error("rollback anchor missing (script): " .. tostring(path))
		end
	end
	for _, path in ipairs(rb.adds or {}) do
		local inst = Qc.resolve(game, path)
		if inst ~= nil and not inst:IsA("LuaSourceContainer") then
			error("rollback add anchor is not a script: " .. path)
		end
	end
	print(string.format("[qcpickupv81] %s ROLLBACK%s", Qc.MarkerS3Value, if apply then "" else " (DRY RUN)"))
	print(string.format("  restore %d script source(s), remove %d added script(s), clear all markers", countKeys(rb.scripts or {}), #(rb.adds or {})))
	if apply then
		for path, src in pairs(rb.scripts or {}) do
			if not Qc.restoreScript(game, { path = path, source = src }) then
				error("rollback failed to restore " .. path)
			end
		end
		local removed = 0
		for _, path in ipairs(rb.adds or {}) do
			if Qc.removeAdd(game, path) then
				removed += 1
			end
		end
		rs:SetAttribute(Qc.Marker, nil)
		rs:SetAttribute(Qc.MarkerS2, nil)
		rs:SetAttribute(Qc.MarkerS3, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  removed %d added script(s); workspace parts now %d", removed, countParts(game)))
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
if stage == "1" and state ~= "pending" then
	print(string.format("[qcpickupv81] already applied (state=%s): stage 1 has nothing to do. No changes written.", state))
	process.exit(0)
end
if stage == "2" and state == "pending" then
	error("stage 2 needs stage 1 applied first (ReplicatedStorage." .. Qc.Marker .. " is missing); run --stage 1 or --stage all")
end
if stage == "2" and (state == "stage2" or state == "applied") then
	print(string.format("[qcpickupv81] already applied (state=%s): stage 2 has nothing to do. No changes written.", state))
	process.exit(0)
end
if stage == "3" and (state == "pending" or state == "stage1") then
	error("stage 3 needs stages 1 and 2 applied first (state=" .. state .. "); run --stage all first")
end
if stage == "3" and state == "applied" then
	print(string.format("[qcpickupv81] already applied (%s): markers %s=%s, %s=%s, %s=%s. No changes written.", Qc.MarkerS3Value, Qc.Marker, Qc.MarkerValue, Qc.MarkerS2, Qc.MarkerS2Value, Qc.MarkerS3, Qc.MarkerS3Value))
	process.exit(0)
end
if stage == "all" and state == "applied" then
	print(string.format("[qcpickupv81] already applied (%s): markers %s=%s, %s=%s, %s=%s. No changes written.", Qc.MarkerS3Value, Qc.Marker, Qc.MarkerValue, Qc.MarkerS2, Qc.MarkerS2Value, Qc.MarkerS3, Qc.MarkerS3Value))
	process.exit(0)
end
local runS1 = (stage == "all" or stage == "1") and state == "pending"
local runS2 = (stage == "all" or stage == "2") and (state == "pending" or state == "stage1")
local runS3 = (stage == "all" or stage == "3") and state ~= "applied"

local gameConfig = rs:FindFirstChild("GameConfig")
local versionLine = "unknown"
if gameConfig ~= nil and gameConfig:IsA("LuaSourceContainer") then
	versionLine = string.match(gameConfig.Source, 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown"
end

local partsBefore = countParts(game)
print(string.format("[qcpickupv81] %s %s (stage %s)", Qc.MarkerS3Value, if apply then "APPLY" else "DRY RUN", stage))
print(string.format("  place        : %s (GameConfig.Version stays %s, not a release)", placePath, versionLine))

local s1 = if runS1 then Qc.scriptDiff(game, spec.stage1.scripts) else { pending = {}, already = #spec.stage1.scripts, missing = {} }
local s2 = if runS2 then Qc.scriptDiff(game, spec.stage2.scripts) else { pending = {}, already = #spec.stage2.scripts, missing = {} }
local s3 = if runS3 then Qc.scriptDiff(game, spec.stage3.scripts) else { pending = {}, already = #spec.stage3.scripts, missing = {} }
for _, pair in ipairs({ { s1, "stage 1" }, { s2, "stage 2" }, { s3, "stage 3" } }) do
	local diff = pair[1]
	if #diff.missing > 0 then
		error(string.format("%s script anchor missing: %s (%s)", pair[2], tostring(diff.missing[1].path), tostring(diff.missing[1].name)))
	end
end
local a1 = if runS1 then Qc.addDiff(game, spec.stage1.adds) else { missing = {}, present = #spec.stage1.adds }
local a3 = if runS3 then Qc.addDiff(game, spec.stage3.adds) else { missing = {}, present = #spec.stage3.adds }
for _, stageAdds in ipairs({ { a1, spec.stage1.adds, "stage 1" }, { a3, spec.stage3.adds, "stage 3" } }) do
	local diff = stageAdds[1]
	for _, a in ipairs(diff.missing) do
		if Qc.addConflict(game, a) then
			error(string.format("%s add conflict: %s already exists with different source", stageAdds[3], a.path))
		end
		if Qc.resolve(game, a.parent) == nil then
			error(string.format("%s add parent missing: %s", stageAdds[3], a.parent))
		end
	end
end

local changes = #s1.pending + #a1.missing + #s2.pending + #s3.pending + #a3.missing
local needM1 = runS1 and rs:GetAttribute(Qc.Marker) ~= Qc.MarkerValue
local needM2 = runS2 and rs:GetAttribute(Qc.MarkerS2) ~= Qc.MarkerS2Value
local needM3 = runS3 and rs:GetAttribute(Qc.MarkerS3) ~= Qc.MarkerS3Value
if changes == 0 and not needM1 and not needM2 and not needM3 then
	print("  changes      : 0 (every edit is already in place)")
	print("  dry run only: no file written; nothing to apply.")
	process.exit(0)
end

print(string.format("  stage 1      : %d / %d script edits to apply (%d already), %d / %d new scripts to add", #s1.pending, #spec.stage1.scripts, s1.already, #a1.missing, #spec.stage1.adds))
print(string.format("  stage 2      : %d / %d script edits to apply (%d already), 0 new scripts", #s2.pending, #spec.stage2.scripts, s2.already))
print(string.format("  stage 3      : %d / %d script edits to apply (%d already), %d / %d new scripts to add", #s3.pending, #spec.stage3.scripts, s3.already, #a3.missing, #spec.stage3.adds))
print(string.format("  changes      : %d (%d stage 1 script edits, %d new scripts, %d stage 2 script edits, %d stage 3 script edits, %d new script)", changes, #s1.pending, #a1.missing, #s2.pending, #s3.pending, #a3.missing))

-- Guard: this pass adds no Workspace part and must keep the 1,972 workspace parts verified in the spec.
local partsAfter = partsBefore + 0
if partsAfter ~= spec.budget.after.workspaceParts then
	error(string.format("guard failed: workspace parts %d != %d in the spec", partsAfter, spec.budget.after.workspaceParts))
end

if not apply then
	print("  dry run only: no file written. Re-run with --apply to write the place.")
	process.exit(0)
end

-- ===== build the rollback record BEFORE changing anything =====
local rb: any = {
	version = Qc.MarkerS3Value,
	marker = Qc.Marker,
	markerS2 = Qc.MarkerS2,
	markerS3 = Qc.MarkerS3,
	gameConfigVersionAtApply = versionLine,
	scripts = {},
	adds = {},
}
if isFile(rollbackOut) and state ~= "pending" then
	-- merge with earlier stage manifests so one rollback always undoes the whole pass
	local ok, prev = pcall(function()
		return serde.decode("json", fs.readFile(rollbackOut))
	end)
	if ok and type(prev) == "table" and prev.version == Qc.MarkerS3Value then
		rb.scripts = prev.scripts or {}
		rb.adds = prev.adds or {}
	end
end
local seenAdd: { [string]: boolean } = {}
for _, path in ipairs(rb.adds) do
	seenAdd[path] = true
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

-- ===== stage 1: carry state module + carried pack model =====
if runS1 then
	for _, ed in ipairs(s1.pending) do
		snapScript(ed)
	end
	for _, ed in ipairs(s1.pending) do
		if not Qc.applyScript(game, ed) then
			error("stage 1 script edit failed: " .. ed.name)
		end
	end
	for _, a in ipairs(a1.missing) do
		if Qc.applyAdd(game, a) == nil then
			error("stage 1 add failed: " .. a.path)
		end
		if not seenAdd[a.path] then
			seenAdd[a.path] = true
			table.insert(rb.adds, a.path)
		end
	end
	rs:SetAttribute(Qc.Marker, Qc.MarkerValue)
end

-- ===== stage 2: pickup feel + pedestal hide / return contract =====
if runS2 then
	for _, ed in ipairs(s2.pending) do
		snapScript(ed)
	end
	for _, ed in ipairs(s2.pending) do
		if not Qc.applyScript(game, ed) then
			error("stage 2 script edit failed: " .. ed.name)
		end
	end
	rs:SetAttribute(Qc.MarkerS2, Qc.MarkerS2Value)
end

-- ===== stage 3: hatch pad hookup + pad state client =====
if runS3 then
	for _, ed in ipairs(s3.pending) do
		snapScript(ed)
	end
	for _, ed in ipairs(s3.pending) do
		if not Qc.applyScript(game, ed) then
			error("stage 3 script edit failed: " .. ed.name)
		end
	end
	for _, a in ipairs(a3.missing) do
		if Qc.applyAdd(game, a) == nil then
			error("stage 3 add failed: " .. a.path)
		end
		if not seenAdd[a.path] then
			seenAdd[a.path] = true
			table.insert(rb.adds, a.path)
		end
	end
	rs:SetAttribute(Qc.MarkerS3, Qc.MarkerS3Value)
end

local finalParts = countParts(game)
fs.writeFile(rollbackOut, serde.encode("json", rb, true))
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("  workspace    : %d -> %d parts (%d cap); rollback manifest %d script source(s), %d added scripts", partsBefore, finalParts, spec.budget.cap, countKeys(rb.scripts), #rb.adds))
print(string.format("  WROTE %s", placePath))
print(string.format("  WROTE %s", rollbackOut))
process.exit(0)
