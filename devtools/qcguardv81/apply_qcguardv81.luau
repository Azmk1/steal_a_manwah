--!strict
-- apply_qcguardv81.luau: Guardian QC pass V81, stage 1 (fairness numbers) apply + rollback.
-- Headless, no Studio. Run from the REPO ROOT:
--   lune run devtools/qcguardv81/apply_qcguardv81.luau                    -- dry run: validates anchors, writes nothing
--   lune run devtools/qcguardv81/apply_qcguardv81.luau --apply            -- writes Place1.rbxl + rollback json
--   lune run devtools/qcguardv81/apply_qcguardv81.luau --apply --place /tmp/Place_qcguard_test.rbxl
--   lune run devtools/qcguardv81/apply_qcguardv81.luau --rollback devtools/qcguardv81/rollback_v81.json --apply
-- Options: --place <path> (default Place1.rbxl), --rollback <json>, --rollback-file <json>.
--
-- Stage 1: 6 fairness numbers (GameConfig) + 2 anchored GameServer edits (safe spawn room
-- helper, chase give-up/length/catch guard). 5 anchored edits in total.
-- Idempotent: ReplicatedStorage gets attribute QcGuardV81 = "V81-QC". Second run writes nothing.
-- Never changes GameConfig.Version, never adds an asset id or a class, never writes .env,
-- never runs publish.mjs, no network.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local PlaceV81 = require("../perfv81/PlaceV81")
local QcGuardV81 = require("./QcGuardV81")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local placePath = flag("--place") or "Place1.rbxl"
if not fs.metadata(placePath) then
	if fs.metadata("../Place1.rbxl") and flag("--place") == nil then
		placePath = "../Place1.rbxl"
	end
end
local apply = table.find(args, "--apply") ~= nil
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-file")
	or (if placePath == "Place1.rbxl" or placePath == "../Place1.rbxl" then "devtools/qcguardv81/rollback_v81.json" else placePath .. ".rollback_v81.json")
if not fs.metadata("devtools") and fs.metadata("../devtools") and flag("--rollback-file") == nil then
	rollbackOut = "../devtools/qcguardv81/rollback_v81.json"
end

local game = PlaceV81.readPlace(placePath)
local replicatedStorage = game:GetService("ReplicatedStorage")
local serverScriptService = game:GetService("ServerScriptService")

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if child == nil then
		error("anchor invalid: missing " .. parent:GetFullName() .. "." .. name)
	end
	if not child:IsA("LuaSourceContainer") then
		error("anchor invalid: " .. child:GetFullName() .. " is not a script")
	end
	return child
end

local targets = {
	GameConfig = mustFind(replicatedStorage, "GameConfig"),
	GameServer = mustFind(serverScriptService, "GameServer"),
}

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not fs.metadata(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local marker = replicatedStorage:GetAttribute(QcGuardV81.Marker)
	if marker == nil then
		print(string.format("[qcguardv81] already rolled back: ReplicatedStorage has no %s marker. No changes written.", QcGuardV81.Marker))
		process.exit(0)
	end
	if marker ~= QcGuardV81.MarkerValue then
		error(string.format("marker mismatch: place has %s=%s, rollback file is %s", QcGuardV81.Marker, tostring(marker), tostring(QcGuardV81.MarkerValue)))
	end
	for _, rec in ipairs(rb.scripts) do
		local inst = targets[rec.target]
		if inst == nil or inst:GetFullName() ~= rec.path then
			error("rollback anchor missing: " .. tostring(rec.path))
		end
		if type(rec.source) ~= "string" then
			error("rollback file invalid: missing source for " .. tostring(rec.path))
		end
	end
	print(string.format("[qcguardv81] %s ROLLBACK %s", QcGuardV81.MarkerValue, if apply then "" else "DRY RUN "))
	for _, rec in ipairs(rb.scripts) do
		print(string.format("  restore %s (%d chars)", rec.path, #rec.source))
	end
	if apply then
		for _, rec in ipairs(rb.scripts) do
			targets[rec.target].Source = rec.source
		end
		replicatedStorage:SetAttribute(QcGuardV81.Marker, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  WROTE %s (rolled back, marker cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback <json> --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local marker = replicatedStorage:GetAttribute(QcGuardV81.Marker)
if marker ~= nil then
	if marker ~= QcGuardV81.MarkerValue then
		error(string.format("ReplicatedStorage has %s=%s but this script is %s; refusing to mix versions", QcGuardV81.Marker, tostring(marker), QcGuardV81.MarkerValue))
	end
	print(string.format("[qcguardv81] already applied (%s): marker %s=%s. No changes written.", QcGuardV81.MarkerValue, QcGuardV81.Marker, QcGuardV81.MarkerValue))
	print(string.format("[qcguardv81] place file untouched: %s", placePath))
	process.exit(0)
end

local versionLine = string.match(targets.GameConfig.Source, 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown"

print(string.format("[qcguardv81] %s %s", QcGuardV81.MarkerValue, if apply then "APPLY" else "DRY RUN"))
print(string.format("  place        : %s (GameConfig.Version stays %s, not a release)", placePath, versionLine))

local originals: { [string]: string } = {}
local transformed: { [string]: string } = {}
local totalApply, totalSkip = 0, 0
for _, target in ipairs({ "GameConfig", "GameServer" }) do
	local inst = targets[target]
	local source = inst.Source
	originals[target] = source
	local ok, newSource, applied, skipped, perEdit = pcall(QcGuardV81.transformTarget, source, target)
	if not ok then
		error(string.format("anchor failure on %s: %s", inst:GetFullName(), tostring(newSource)))
	end
	transformed[target] = newSource :: string
	totalApply += applied :: number
	totalSkip += skipped :: number
	for _, item in ipairs(perEdit :: { any }) do
		print(string.format("  %-7s %-22s stage %d  %s", tostring(item.status), tostring(item.key), item.stage, inst:GetFullName()))
	end
end

local expectedTotal = #QcGuardV81.Edits
if totalApply + totalSkip ~= expectedTotal then
	error(string.format("edit count mismatch: %d apply + %d already = %d, expected %d", totalApply, totalSkip, totalApply + totalSkip, expectedTotal))
end

local A = QcGuardV81.ExpectedAfter
print(string.format(
	"  edits        : %d to apply, %d already present, %d total",
	totalApply,
	totalSkip,
	expectedTotal
))
print(string.format(
	"  stage 1      : wake %s -> %s s, speed 14 -> %d studs/s, catch radius 3.5 -> %s studs, chase length new %d s, give-up distance new %d studs, safe spawn room new %d studs",
	string.format("%s", tostring(QcGuardV81.Stage1[1].before)),
	string.format("%s", tostring(QcGuardV81.Stage1[1].after)),
	A.GuardianSpeed,
	string.format("%s", tostring(A.GuardianCatchRadius)),
	A.GuardianChaseSeconds,
	A.GuardianGiveUpDistance,
	A.GuardianSafeSpawnRoom
))
print(string.format("  after        : overdrive %s studs/s after 12 s vs carry speed %s studs/s", tostring(A.OverdriveSpeed), tostring(A.CarrySpeed)))

-- Refuse to write if a guard fails.
local afterConfig = transformed.GameConfig
local afterServer = transformed.GameServer
for _, needle in ipairs({
	"GameConfig.GuardianWakeSeconds = 1.5",
	"GameConfig.GuardianSpeed = 12",
	"GameConfig.GuardianCatchRadius = 2.5",
	"GameConfig.GuardianChaseSeconds = 20",
	"GameConfig.GuardianGiveUpDistance = 40",
	"GameConfig.GuardianSafeSpawnRoom = 16",
}) do
	if string.find(afterConfig, needle, 1, true) == nil then
		error("guard failed: GameConfig after transform missing " .. needle)
	end
end
for _, needle in ipairs({
	"local function guardianInSafeSpawnRoom(pos)",
	"GameConfig.GuardianChaseSeconds",
	"GameConfig.GuardianGiveUpDistance",
	"and not guardianInSafeSpawnRoom(targetPos)",
}) do
	if string.find(afterServer, needle, 1, true) == nil then
		error("guard failed: GameServer after transform missing " .. needle)
	end
end
if string.find(afterConfig, 'GameConfig.Version = "', 1, true) == nil then
	error("guard failed: GameConfig.Version line missing")
end
if string.match(afterConfig, 'GameConfig%.Version%s*=%s*"([^"]+)"') ~= versionLine then
	error("guard failed: GameConfig.Version changed")
end

if apply and totalApply > 0 then
	targets.GameConfig.Source = transformed.GameConfig
	targets.GameServer.Source = transformed.GameServer
	replicatedStorage:SetAttribute(QcGuardV81.Marker, QcGuardV81.MarkerValue)
	local rb = {
		version = QcGuardV81.MarkerValue,
		marker = QcGuardV81.Marker,
		gameConfigVersionAtApply = versionLine,
		scripts = {
			{ target = "GameConfig", path = targets.GameConfig:GetFullName(), source = originals.GameConfig },
			{ target = "GameServer", path = targets.GameServer:GetFullName(), source = originals.GameServer },
		},
	}
	fs.writeFile(rollbackOut, serde.encode("json", rb, true))
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %s", placePath))
	print(string.format("  WROTE %s", rollbackOut))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
