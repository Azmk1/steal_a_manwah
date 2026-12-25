--!strict
-- apply_qcmovev81.luau: Movement Feel QC round 2 (V81) apply + rollback (headless, no Studio).
-- DESIGN AND MODELS ONLY: run this only in the publisher chat. It writes the target place
-- when --apply is given and rewrites only two script sources:
--   ReplicatedStorage.MovementMath
--   StarterPlayer.StarterPlayerScripts.MovementClient
-- It never bumps GameConfig.Version, never adds assets/scripts/GUIs/rigs, never publishes.
--
-- Run from the REPO ROOT:
--   lune run devtools/qcmovev81/apply_qcmovev81.luau                 -- dry run: validates anchors, writes nothing
--   lune run devtools/qcmovev81/apply_qcmovev81.luau --apply         -- writes Place1.rbxl + rollback_qc81.json
--   lune run devtools/qcmovev81/apply_qcmovev81.luau --apply --place /tmp/Place_qc81_test.rbxl
--   lune run devtools/qcmovev81/apply_qcmovev81.luau --rollback devtools/qcmovev81/rollback_qc81.json --apply
-- Options: --place <path> (default Place1.rbxl), --rollback <json> (undo), --rollback-file <json> (output).
--
-- Stage 1: 9 dash numbers in MovementMath (60 studs over 0.60 s, launch 132 / cruise 116 /
--   slide-out 116->4; cooldown 1.35 s, roll 18).
-- Stage 2: 23 edits in MovementMath + 5 wiring edits in MovementClient (ground/air weight,
--   landing dip/bleed, slide chain, step-up 2.4, wall run 27/1.15 and wall jump 56/30/10).
-- Idempotent: ReplicatedStorage gets attribute QcMoveV81 = "V81-QC". A second run writes nothing.
-- Rollback restores the exact old script sources and removes the marker attribute.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local QcMoveV81 = require("./QcMoveV81")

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
	or (if placePath == "Place1.rbxl" or placePath == "../Place1.rbxl" then "devtools/qcmovev81/rollback_qc81.json" else placePath .. ".rollback_qc81.json")
if not fs.metadata("devtools") and fs.metadata("../devtools") and flag("--rollback-file") == nil then
	rollbackOut = "../devtools/qcmovev81/rollback_qc81.json"
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local replicatedStorage = game:GetService("ReplicatedStorage")
local starterPlayer = game:GetService("StarterPlayer")
local starterPlayerScripts = starterPlayer:FindFirstChild("StarterPlayerScripts")
if replicatedStorage == nil or starterPlayerScripts == nil then
	error("anchor missing: ReplicatedStorage or StarterPlayer.StarterPlayerScripts")
end

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if child == nil then
		error("anchor missing: " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	if not child:IsA("LuaSourceContainer") then
		error("anchor invalid: " .. child:GetFullName() .. " is not a script")
	end
	return child
end

local targets = {
	MovementMath = mustFind(replicatedStorage, "MovementMath"),
	MovementClient = mustFind(starterPlayerScripts, "MovementClient"),
}

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not fs.metadata(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local marker = replicatedStorage:GetAttribute(QcMoveV81.Marker)
	if marker == nil then
		print(string.format("[qcmovev81] already rolled back: ReplicatedStorage has no %s marker. No changes written.", QcMoveV81.Marker))
		process.exit(0)
	end
	if marker ~= QcMoveV81.MarkerValue then
		error(string.format("marker mismatch: place has %s=%s, rollback file is %s", QcMoveV81.Marker, tostring(marker), tostring(QcMoveV81.MarkerValue)))
	end
	-- Validate before touching anything.
	for _, rec in ipairs(rb.scripts) do
		local inst = targets[rec.target]
		if inst == nil or inst:GetFullName() ~= rec.path then
			error("rollback anchor missing: " .. tostring(rec.path))
		end
		if type(rec.source) ~= "string" then
			error("rollback file invalid: missing source for " .. tostring(rec.path))
		end
	end
	print(string.format("[qcmovev81] %s ROLLBACK %s", QcMoveV81.MarkerValue, if apply then "" else "DRY RUN "))
	for _, rec in ipairs(rb.scripts) do
		print(string.format("  restore %s (%d chars)", rec.path, #rec.source))
	end
	if apply then
		for _, rec in ipairs(rb.scripts) do
			targets[rec.target].Source = rec.source
		end
		replicatedStorage:SetAttribute(QcMoveV81.Marker, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  WROTE %s (rolled back, marker cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback <json> --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local marker = replicatedStorage:GetAttribute(QcMoveV81.Marker)
if marker ~= nil then
	if marker ~= QcMoveV81.MarkerValue then
		error(string.format("ReplicatedStorage has %s=%s but this script is %s; refusing to mix versions", QcMoveV81.Marker, tostring(marker), QcMoveV81.MarkerValue))
	end
	print(string.format("[qcmovev81] already applied (%s): marker %s=%s. No changes written.", QcMoveV81.MarkerValue, QcMoveV81.Marker, QcMoveV81.MarkerValue))
	print(string.format("[qcmovev81] place file untouched: %s", placePath))
	process.exit(0)
end

local gameConfig = mustFind(replicatedStorage, "GameConfig")
local versionLine = string.match(gameConfig.Source, 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown"

print(string.format("[qcmovev81] %s %s", QcMoveV81.MarkerValue, if apply then "APPLY" else "DRY RUN"))
print(string.format("  place        : %s (GameConfig.Version stays %s, not a release)", placePath, versionLine))

local originals: { [string]: string } = {}
local transformed: { [string]: string } = {}
local totalApply, totalSkip = 0, 0
for _, target in ipairs({ "MovementMath", "MovementClient" }) do
	local inst = targets[target]
	local source = inst.Source
	originals[target] = source
	local ok, newSource, applied, skipped, perEdit = pcall(QcMoveV81.transformTarget, source, target)
	if not ok then
		error(string.format("anchor failure on %s: %s", inst:GetFullName(), tostring(newSource)))
	end
	transformed[target] = newSource :: string
	totalApply += applied :: number
	totalSkip += skipped :: number
	for _, item in ipairs(perEdit :: { any }) do
		print(string.format("  %-6s %-28s stage %d  %s", tostring(item.status), tostring(item.key), item.stage, inst:GetFullName()))
	end
end

local expectedTotal = #QcMoveV81.Stage1 + #QcMoveV81.Stage2
if totalApply + totalSkip ~= expectedTotal then
	error(string.format("edit count mismatch: %d apply + %d already = %d, expected %d", totalApply, totalSkip, totalApply + totalSkip, expectedTotal))
end

print(string.format("  edits        : %d to apply, %d already present, %d total", totalApply, totalSkip, expectedTotal))
print(string.format("  stage 1      : dash %d studs / %.2f s; launch %d, cruise %d, slide-out %d->%d; cooldown %.2f s",
	QcMoveV81.ExpectedAfter.DodgeDistance,
	QcMoveV81.ExpectedAfter.DodgeDuration,
	QcMoveV81.ExpectedAfter.DashLaunchSpeed,
	QcMoveV81.ExpectedAfter.DashCruiseSpeed,
	QcMoveV81.ExpectedAfter.DashCruiseSpeed,
	QcMoveV81.ExpectedAfter.DashSlideOutEndSpeed,
	QcMoveV81.ExpectedAfter.DodgeCooldown))
print(string.format("  stage 2      : ground accel %d / friction %d, air %d / drag %d, slide %d for %.2f s, landing dip %.2f / bleed keep %.2f, step-up %.1f, wall run %d for %.2f s",
	QcMoveV81.ExpectedAfter.GroundAcceleration,
	QcMoveV81.ExpectedAfter.GroundFriction,
	QcMoveV81.ExpectedAfter.AirAcceleration,
	QcMoveV81.ExpectedAfter.AirDrag,
	QcMoveV81.ExpectedAfter.SlideSpeed,
	QcMoveV81.ExpectedAfter.SlideDuration,
	QcMoveV81.ExpectedAfter.LandingDip,
	QcMoveV81.ExpectedAfter.LandingSpeedKeep,
	QcMoveV81.ExpectedAfter.StepUpHeight,
	QcMoveV81.ExpectedAfter.WallRunSpeed,
	QcMoveV81.ExpectedAfter.WallRunMaxTime))
local anti = QcMoveV81.antiTeleport()
print(string.format("  anti-teleport: normal cap %d studs/s, dash cap %d studs/s inside server window %.2f s; dash %.0f <= credit cap %.1f (margin %.1f); normal jump budget %.0f",
	QcMoveV81.ExpectedAfter.TeleportMaxSpeed,
	anti.dashMaxSpeed,
	anti.window,
	anti.dashDistance,
	anti.dashCreditCap,
	anti.margin,
	anti.normalBudget))

-- Refuse to write if a guard fails.
local afterMath = transformed.MovementMath
if string.find(afterMath, "MovementMath.DashLaunchSpeed = 132", 1, true) == nil
	or string.find(afterMath, "MovementMath.TeleportDashMaxSpeed = MovementMath.DashLaunchSpeed + 10", 1, true) == nil
	or string.find(afterMath, "MovementMath.TeleportDashWindowSeconds = MovementMath.DodgeDuration + 0.35", 1, true) == nil then
	error("guard failed: MovementMath after transform does not carry the expected dash and anti-teleport lines")
end
for _, needle in ipairs({
	"MovementMath.DodgeDistance = 60",
	"MovementMath.DodgeDuration = 0.6",
	"MovementMath.GroundAcceleration = 52",
	"MovementMath.GroundFriction = 40",
	"MovementMath.LandingSpeedKeep = 0.82",
	"MovementMath.WallRunSpeed = 27",
	"function MovementMath.dashExitSpeed(edgeStop, fromSlide)",
}) do
	if string.find(afterMath, needle, 1, true) == nil then
		error("guard failed: MovementMath after transform missing " .. needle)
	end
end
for _, needle in ipairs({
	"dodgeFromSlide = sliding",
	"local endSpeed = MovementMath.dashExitSpeed(edgeStop, dodgeFromSlide)",
	"landSpeed * MovementMath.LandingSpeedKeep",
}) do
	if string.find(transformed.MovementClient, needle, 1, true) == nil then
		error("guard failed: MovementClient after transform missing " .. needle)
	end
end

if apply and totalApply > 0 then
	targets.MovementMath.Source = transformed.MovementMath
	targets.MovementClient.Source = transformed.MovementClient
	replicatedStorage:SetAttribute(QcMoveV81.Marker, QcMoveV81.MarkerValue)
	local rb = {
		version = QcMoveV81.MarkerValue,
		marker = QcMoveV81.Marker,
		gameConfigVersionAtApply = versionLine,
		scripts = {
			{ target = "MovementMath", path = targets.MovementMath:GetFullName(), source = originals.MovementMath },
			{ target = "MovementClient", path = targets.MovementClient:GetFullName(), source = originals.MovementClient },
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
