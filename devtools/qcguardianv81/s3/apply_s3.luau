--!strict
-- apply_s3.luau: Guardian QC pass V81, stage 3 (nests, spawn A, summary board) apply + rollback.
-- DESIGN AND TOOLING ONLY. Run only in the place-owner chat. Writes the target place only when
-- --apply is given. It never edits GameConfig/GameServer, never bumps GameConfig.Version, never
-- adds an asset id or upload, never publishes, and never changes a gameplay number.
--
-- Run from the repo root (or devtools/):
--   lune run devtools/qcguardianv81/s3/apply_s3.luau
--       dry run: validates all 60 old nest anchors and prints the change counts; writes nothing
--   lune run devtools/qcguardianv81/s3/apply_s3.luau --apply
--       writes Place1.rbxl + devtools/qcguardianv81/s3/rollback_s3.json
--   lune run devtools/qcguardianv81/s3/apply_s3.luau --apply --spawn-b
--       also adds the 12 spawn B safe-yard parts (off by default)
--   lune run devtools/qcguardianv81/s3/apply_s3.luau --rollback devtools/qcguardianv81/s3/rollback_s3.json --apply
--   lune run devtools/qcguardianv81/s3/apply_s3.luau --apply --place /tmp/Place_s3.rbxl --rollback-out /tmp/rb.json
-- Options: --place <path>, --spec <path>, --spawn-b, --rollback <json>, --rollback-out <json>.
--
-- What changes: 60 old nest parts out (6 zones x 10: disc + 8 ring bars + 1 merged spike), 54
-- new nest parts in (6 x 9: disc + 4 accent ring bars + 4 guardian motif parts), 1 summary board
-- part (+ SurfaceGui + 2 Frames + 19 TextLabels) in the safe room. Spawn A = 0 extra parts and
-- guardian home == nest centre for all six zones.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Qc = require("./QcGuardS3")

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

local DEV = if isFile("devtools/qcguardianv81/s3/spec_s3.json") then "devtools/qcguardianv81/s3/"
	elseif isFile("qcguardianv81/s3/spec_s3.json") then "qcguardianv81/s3/"
	else "../devtools/qcguardianv81/s3/"
local PLACE_REL = if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl"

local apply = table.find(args, "--apply") ~= nil
local spawnB = table.find(args, "--spawn-b") ~= nil
local placePath = flag("--place") or PLACE_REL
local specPath = flag("--spec") or (DEV .. "spec_s3.json")
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-out")
	or (if placePath == PLACE_REL then DEV .. "rollback_s3.json" else placePath .. ".rollback_s3.json")

if not isFile(placePath) then
	error("place missing: " .. placePath)
end
if not isFile(specPath) then
	error("spec missing: " .. specPath .. " (run python3 devtools/qcguardianv81/s3/build_s3_spec.py)")
end
local spec = Qc.loadSpec(specPath)
local game = roblox.deserializePlace(fs.readFile(placePath))
local rs = game:GetService("ReplicatedStorage")

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not isFile(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local state = Qc.stateOf(game)
	if state == "pending" then
		print(string.format("[qcguardianv81/s3] already rolled back: ReplicatedStorage has no %s marker. No changes written.", Qc.Marker))
		process.exit(0)
	end
	if state == "invalid" then
		error("marker mismatch: refusing to roll back")
	end
	if rb.version ~= Qc.MarkerValue then
		error(string.format("rollback manifest version %s != %s", tostring(rb.version), tostring(Qc.MarkerValue)))
	end
	print(string.format("[qcguardianv81/s3] %s ROLLBACK%s", Qc.MarkerValue, if apply then "" else " (DRY RUN)"))
	print(string.format("  restore %d removed nest parts, remove %d added parts, clear marker", #(rb.removed or {}), #(rb.adds or {})))
	if apply then
		local res = Qc.rollbackGame(game, rb)
		fs.writeFile(placePath, roblox.serializePlace(game))
		local b = Qc.budgetLike(game, spec.baseline.runtimeParts)
		print(string.format("  recreated %d parts, removed %d added parts; workspace parts %d, total %d, proxies %d", res.recreated, res.removedAdds, b.workspaceParts, b.partsTotal, b.drawCallProxies))
		print(string.format("  WROTE %s (rolled back, marker cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback <json> --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local state = Qc.stateOf(game)
print(string.format("[qcguardianv81/s3] %s %s", Qc.MarkerValue, if apply then "APPLY" else "DRY RUN"))
print(string.format("  place          : %s (GameConfig.Version stays %s)", placePath, spec.versionUnchanged))
print(string.format("  state          : %s", state))
if state == "invalid" then
	error("ReplicatedStorage markers are mixed; refusing to continue")
end
if state == "applied" or state == "applied-spawn-b" then
	local hasB = state == "applied-spawn-b"
	if hasB == spawnB then
		print("  changes        : 0 (stage 3 is already applied with the same spawn mode)")
		print("  place file untouched.")
		process.exit(0)
	end
	error(string.format("stage 3 is already applied with spawnB=%s; roll back first to change spawn B", tostring(hasB)))
end

local changes = 0
for _, g in ipairs(spec.guardians) do
	changes += g.oldNestPartCount + g.newPartCount
end
changes += 1 -- summary board part
local spawnBParts = if spawnB then #spec.spawn.spawnB.parts else 0
changes += spawnBParts

print(string.format("  nests          : 6 x (%d old out -> %d new in, max %d) = %d removals, %d adds", spec.guardians[1].oldNestPartCount, spec.guardians[1].newPartCount, spec.guardians[1].partBudgetMax, 6 * spec.guardians[1].oldNestPartCount, 6 * spec.guardians[1].newPartCount))
print(string.format("  summary board  : 1 part + 1 SurfaceGui + %d TextLabels in the safe room", #spec.summaryBoard.labels))
print(string.format("  spawn          : A (0 extra parts; guardian home == nest centre) %s", if spawnB then "OVERRIDDEN by --spawn-b: +" .. tostring(spawnBParts) .. " parts" else "(spawn B off)"))
print(string.format("  changes        : %d (60 nest removals, 54 nest adds, 1 board%s)", changes, if spawnB then ", " .. tostring(spawnBParts) .. " spawn B parts" else ""))
print(string.format("  budget         : before ws %d / total %d / proxies %d -> after ws %d / total %d / proxies %d (peak %d, cap %d)", spec.budget.before.workspaceParts, spec.budget.before.partsTotal, spec.budget.before.drawCallProxies, spec.budget.after.workspaceParts + spawnBParts, spec.budget.after.partsTotal + spawnBParts, spec.budget.after.drawCallProxies + spawnBParts, spec.budget.after.peakProxies + spawnBParts, spec.budget.cap))

local result = Qc.applyToGame(game, spec, { spawnB = spawnB })
local after = Qc.budgetLike(game, spec.baseline.runtimeParts)
if after.drawCallProxies > Qc.BaselinePeakProxies and not spawnB then
	error(string.format("budget guard failed: proxies %d > baseline peak %d", after.drawCallProxies, Qc.BaselinePeakProxies))
end
if after.workspaceParts ~= spec.budget.after.workspaceParts + spawnBParts then
	error(string.format("budget guard failed: workspace parts %d != spec %d", after.workspaceParts, spec.budget.after.workspaceParts + spawnBParts))
end
if after.partsTotal > spec.budget.cap or after.drawCallProxies > spec.budget.cap then
	error(string.format("part budget failed: parts %d, proxies %d (cap %d)", after.partsTotal, after.drawCallProxies, spec.budget.cap))
end
print(string.format("  after          : ws %d, total %d, proxies %d (of %d)", after.workspaceParts, after.partsTotal, after.drawCallProxies, spec.budget.cap))

if not apply then
	print("  dry run only: no file written. Re-run with --apply to write the place.")
	process.exit(0)
end

local rb = Qc.makeRollback(spec, result)
fs.writeFile(rollbackOut, serde.encode("json", rb, true))
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("  WROTE %s and %s", placePath, rollbackOut))
