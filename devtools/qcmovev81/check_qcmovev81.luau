--!strict
-- check_qcmovev81.luau: read-only proof for the Movement Feel QC round 2 (V81) pass.
-- Run from the repo root (or devtools/):
--   lune run devtools/qcmovev81/check_qcmovev81.luau --baseline /tmp/place_before.rbxl --place /tmp/place_after.rbxl
-- Defaults: --baseline Place1.rbxl, --place Place1.rbxl.
-- Proves:
--   * marker ReplicatedStorage.QcMoveV81 = "V81-QC"; GameConfig.Version unchanged
--   * MovementMath and MovementClient after sources equal the staged data transform
--   * every stage 1 and stage 2 number in the after module matches QcMoveV81.ExpectedAfter
--   * the old numbers are gone from the after module; no other script source changes
--   * anti-teleport cap stays 42 normal, 142 inside the 0.95 s dash window; dash 60 <= 140.9
--   * no asset id, GUI, rig or class count changes
-- Exit code 0 = PASS, 1 = FAIL. Writes devtools/qcmovev81/check_report.txt only.

local fs = require("@lune/fs")
local process = require("@lune/process")

local PlaceV81 = require("../perfv81/PlaceV81")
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

local function pick(path: string): string
	if fs.metadata(path) then
		return path
	end
	if fs.metadata("../" .. path) then
		return "../" .. path
	end
	return path
end

local baselinePath = flag("--baseline") or pick("Place1.rbxl")
local afterPath = flag("--place") or pick("Place1.rbxl")
local outDir = pick("devtools/qcmovev81")
local reportPath = outDir .. "/check_report.txt"

local passed, failed = 0, 0
local lines: { string } = {}
local function check(cond: any, msg: string)
	if cond then
		passed += 1
		table.insert(lines, "PASS  " .. msg)
	else
		failed += 1
		table.insert(lines, "FAIL  " .. msg)
	end
end

local baseGame = PlaceV81.readPlace(baselinePath)
local afterGame = PlaceV81.readPlace(afterPath)

local function scriptSource(game: any, path: string): string?
	local inst = PlaceV81.resolveDot(game, path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		return nil
	end
	return inst.Source
end

local baseMath = scriptSource(baseGame, QcMoveV81.Targets.MovementMath) or ""
local baseClient = scriptSource(baseGame, QcMoveV81.Targets.MovementClient) or ""
local afterMath = scriptSource(afterGame, QcMoveV81.Targets.MovementMath) or ""
local afterClient = scriptSource(afterGame, QcMoveV81.Targets.MovementClient) or ""
local baseConfig = scriptSource(baseGame, "ReplicatedStorage.GameConfig") or ""
local afterConfig = scriptSource(afterGame, "ReplicatedStorage.GameConfig") or ""

local baseRoot = baseGame:GetService("ReplicatedStorage")
local afterRoot = afterGame:GetService("ReplicatedStorage")
local baseMarker = baseRoot:GetAttribute(QcMoveV81.Marker)
local afterMarker = afterRoot:GetAttribute(QcMoveV81.Marker)

-- ===== 1. marker, version, baseline state =====
check(afterMarker == QcMoveV81.MarkerValue, string.format("marker ReplicatedStorage.%s = %s (got %s)", QcMoveV81.Marker, QcMoveV81.MarkerValue, tostring(afterMarker)))
check(afterConfig == baseConfig, "GameConfig source is unchanged (no version bump, no release)")
check(baseMarker == nil or baseMarker == QcMoveV81.MarkerValue, "baseline marker absent (or same applied version)")
if baseMarker == QcMoveV81.MarkerValue then
	check(true, "baseline is already applied; before/after source proof skipped")
else
	check(QcMoveV81.stateOf(baseMath, baseClient) == "pending", "baseline MovementMath + MovementClient are in the pending state")
end

-- ===== 2. after sources equal the staged transform =====
local expectedMath, expMathApplied, expMathSkipped = QcMoveV81.transformTarget(baseMath, "MovementMath")
local expectedClient, expClientApplied, expClientSkipped = QcMoveV81.transformTarget(baseClient, "MovementClient")
	check(expMathApplied == 33, string.format("plan transforms 33 MovementMath edits (got %d applied, %d already)", expMathApplied, expMathSkipped))
check(expClientApplied == 5, string.format("plan transforms 5 MovementClient edits (got %d applied, %d already)", expClientApplied, expClientSkipped))
check(afterMath == expectedMath, "MovementMath after source equals the staged data transform")
check(afterClient == expectedClient, "MovementClient after source equals the staged data transform")
check(QcMoveV81.stateOf(afterMath, afterClient) == "applied", "after place is fully applied (no partial state)")

-- Idempotency: transform of the after source applies 0 edits.
local _, mathAgain = QcMoveV81.transformTarget(afterMath, "MovementMath")
local _, clientAgain = QcMoveV81.transformTarget(afterClient, "MovementClient")
check(mathAgain == 0 and clientAgain == 0, "second transform changes 0 edits (idempotent)")

-- ===== 3. numbers in the after module =====
local function loadPure(source: string, label: string): any
	local chunk, err = loadstring(source, "@" .. label)
	if chunk == nil then
		error("could not compile " .. label .. ": " .. tostring(err))
	end
	setfenv(chunk, setmetatable({}, { __index = getfenv(0) }))
	return chunk()
end
local okLoad, mathModule = pcall(loadPure, afterMath, "after.MovementMath")
check(okLoad and type(mathModule) == "table", "after MovementMath loads as Luau")
if okLoad and type(mathModule) == "table" then
	local M = mathModule
	local A = QcMoveV81.ExpectedAfter
	local function near(actual: any, expected: number, tol: number): boolean
		return type(actual) == "number" and math.abs(actual - expected) <= tol
	end
	check(near(M.DodgeDistance, A.DodgeDistance, 1e-9), string.format("after DodgeDistance = %d (got %s)", A.DodgeDistance, tostring(M.DodgeDistance)))
	check(near(M.DodgeDuration, A.DodgeDuration, 1e-9), string.format("after DodgeDuration = %.2f (got %s)", A.DodgeDuration, tostring(M.DodgeDuration)))
	check(near(M.DodgeCooldown, A.DodgeCooldown, 1e-9), string.format("after DodgeCooldown = %.2f (got %s)", A.DodgeCooldown, tostring(M.DodgeCooldown)))
	check(near(M.DodgeRollDegrees, A.DodgeRollDegrees, 1e-9), string.format("after DodgeRollDegrees = %d (got %s)", A.DodgeRollDegrees, tostring(M.DodgeRollDegrees)))
	check(near(M.DashLaunchSpeed, A.DashLaunchSpeed, 1e-9), string.format("after DashLaunchSpeed = %d (got %s)", A.DashLaunchSpeed, tostring(M.DashLaunchSpeed)))
	check(not near(M.DashLaunchSpeed, 140, 1e-9), "old DashLaunchSpeed 140 is gone")
	check(near(M.DashCruiseTime, A.DashCruiseTime, 1e-9), string.format("after DashCruiseTime = %.2f (got %s)", A.DashCruiseTime, tostring(M.DashCruiseTime)))
	check(near(M.DashCruiseSpeed, A.DashCruiseSpeed, 1e-9), string.format("after DashCruiseSpeed = %d (got %s)", A.DashCruiseSpeed, tostring(M.DashCruiseSpeed)))
	check(near(M.DashSlideOutTime, A.DashSlideOutTime, 1e-9), string.format("after DashSlideOutTime = %.2f (got %s)", A.DashSlideOutTime, tostring(M.DashSlideOutTime)))
	check(near(M.DashSlideOutEndSpeed, A.DashSlideOutEndSpeed, 1e-9), string.format("after DashSlideOutEndSpeed = %d (got %s)", A.DashSlideOutEndSpeed, tostring(M.DashSlideOutEndSpeed)))
	check(near(M.DashChainExitSpeed, A.DashChainExitSpeed, 1e-9), string.format("after DashChainExitSpeed = %d (got %s)", A.DashChainExitSpeed, tostring(M.DashChainExitSpeed)))
	check(near(M.dashDistance(), A.DodgeDistance, 1e-9), string.format("after dashDistance() = %.6f (expected %d)", M.dashDistance(), A.DodgeDistance))
	check(near(M.dodgeSpeed(), 100, 1e-9), string.format("after average dash speed = %.3f (expected 100)", M.dodgeSpeed()))
	check(near(M.dashSpeedAt(0.05), 132, 1e-9), "after launch phase = 132 studs/s")
	check(near(M.dashSpeedAt(0.25), 116, 1e-9), "after cruise phase = 116 studs/s")
	check(near(M.dashSpeedAt(0.5), 60, 1e-9), "after slide-out midpoint = 60 studs/s")
	check(near(M.dashSpeedAt(0.6), 4, 1e-9), "after slide-out end = 4 studs/s")
	check(type(M.dashExitSpeed) == "function", "after dashExitSpeed helper exists")
	if type(M.dashExitSpeed) == "function" then
		check(M.dashExitSpeed(true, true) == 0, "dashExitSpeed(edgeStop=true) = 0")
		check(M.dashExitSpeed(false, true) == 10, "dashExitSpeed(fromSlide=true) = 10")
		check(M.dashExitSpeed(false, false) == 4, "dashExitSpeed(normal) = 4")
	end
	check(near(M.GroundAcceleration, A.GroundAcceleration, 1e-9), "after GroundAcceleration = 52")
	check(near(M.GroundFriction, A.GroundFriction, 1e-9), "after GroundFriction = 40")
	check(near(M.AirAcceleration, A.AirAcceleration, 1e-9), "after AirAcceleration = 24")
	check(near(M.AirDrag, A.AirDrag, 1e-9), "after AirDrag = 4")
	check(near(M.SlideSpeed, A.SlideSpeed, 1e-9), "after SlideSpeed = 32")
	check(near(M.SlideDuration, A.SlideDuration, 1e-9), "after SlideDuration = 0.60")
	check(near(M.SlideCooldown, A.SlideCooldown, 1e-9), "after SlideCooldown = 0.50")
	check(near(M.SlideRollDegrees, A.SlideRollDegrees, 1e-9), "after SlideRollDegrees = 12")
	check(near(M.LandingDip, A.LandingDip, 1e-9), "after LandingDip = 1.15")
	check(near(M.LandingDipTime, A.LandingDipTime, 1e-9), "after LandingDipTime = 0.24")
	check(near(M.LandingSpeedKeep, A.LandingSpeedKeep, 1e-9), "after LandingSpeedKeep = 0.82")
	check(near(M.landingDip(6), 0.8625, 1e-9), "after landingDip(6) = 0.8625")
	check(near(M.landingDip(36), 1.495, 1e-9), "after landingDip(36) = 1.495")
	check(near(M.StepUpHeight, A.StepUpHeight, 1e-9), "after StepUpHeight = 2.4")
	check(near(M.StepUpProbeDistance, A.StepUpProbeDistance, 1e-9), "after StepUpProbeDistance = 1.5")
	check(near(M.WallRunSpeed, A.WallRunSpeed, 1e-9), "after WallRunSpeed = 27")
	check(near(M.WallRunMaxTime, A.WallRunMaxTime, 1e-9), "after WallRunMaxTime = 1.15")
	check(near(M.WallRunMinDot, A.WallRunMinDot, 1e-9), "after WallRunMinDot = 0.28")
	check(near(M.WallRunCooldown, A.WallRunCooldown, 1e-9), "after WallRunCooldown = 0.30")
	check(near(M.WallJumpPower, A.WallJumpPower, 1e-9), "after WallJumpPower = 56")
	check(near(M.WallJumpPush, A.WallJumpPush, 1e-9), "after WallJumpPush = 30")
	check(near(M.WallJumpForward, A.WallJumpForward, 1e-9), "after WallJumpForward = 10")

	-- ===== 4. anti-teleport honesty =====
	local anti = QcMoveV81.antiTeleport()
	check(M.TeleportMaxSpeed == 42, "normal anti-teleport cap stays 42 studs/s")
	check(M.TeleportDashMaxSpeed == 142, "dash cap 142 studs/s = launch 132 + 10")
	check(math.abs(M.TeleportDashWindowSeconds - 0.95) < 1e-9, "dash window 0.95 s = dash 0.60 + 0.35")
	check(anti.dashCreditCap == 140.9, "dash credit cap = 142 * 0.95 + 6 = 140.9 studs")
	check(anti.margin == 80.9, "dash 60 leaves 80.9 studs margin under the window cap")
	check(anti.normalBudget == 69, "normal jump budget stays 69 studs (42 * 1.5 + 6)")
	-- Simulate the legal dash: every step accepted, ends near 60.
	local track = M.newTeleportTrack(0, 5, 0, 0)
	local now, x, dt = 0, 0, 1 / 60
	local accepted = true
	local steps = math.floor(M.DodgeDuration * 60 + 0.5)
	for i = 1, steps do
		now += dt
		x += M.dashSpeedAt((i - 0.5) * dt) * dt
		if M.checkTeleport(track, x, 5, 0, now, M.isDashWindow(0, now)) then
			accepted = false
			break
		end
	end
	check(accepted, "a full dash at 60 Hz is accepted at every step")
	check(math.abs(x - 60) < 0.5, string.format("simulated dash travels %.2f studs (expected 60)", x))
	check(M.checkTeleport(M.newTeleportTrack(0, 5, 0, 0), 100, 5, 0, 0.5, false), "a 100-stud normal jump outside the window is rejected")
	check(not M.isDashWindow(0, 0.951), "dash window closes after 0.95 s")
end

-- ===== 5. nothing else changed =====
local baselineAssets = PlaceV81.assetIds(baseGame)
local afterAssets = PlaceV81.assetIds(afterGame)
local addedIds, removedIds = PlaceV81.assetDelta(baselineAssets, afterAssets)
check(addedIds == 0 and removedIds == 0, string.format("no asset id added or removed (%d added, %d removed)", addedIds, removedIds))

local function classCounts(game: any): { [string]: number }
	local out: { [string]: number } = {}
	for _, d in ipairs(game:GetDescendants()) do
		local key = if d:IsA("LuaSourceContainer") then "LuaSourceContainer" else d.ClassName
		out[key] = (out[key] or 0) + 1
	end
	return out
end
local baseClasses = classCounts(baseGame)
local afterClasses = classCounts(afterGame)
local classOk = true
for cls, n in pairs(afterClasses) do
	if (baseClasses[cls] or 0) ~= n then
		classOk = false
		table.insert(lines, string.format("      class %s changed %d -> %d", cls, baseClasses[cls] or 0, n))
	end
end
for cls, n in pairs(baseClasses) do
	if afterClasses[cls] == nil then
		classOk = false
		table.insert(lines, string.format("      class %s removed (%d)", cls, n))
	end
end
check(classOk, "no instance class added or removed (no new scripts, GUIs, rigs or parts)")

local baseScripts: { [string]: string } = {}
for _, d in ipairs(baseGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		baseScripts[d:GetFullName()] = d.Source
	end
end
local changedScripts = 0
local unexpectedChanges = 0
for _, d in ipairs(afterGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		local before = baseScripts[d:GetFullName()]
		if before ~= nil and before ~= d.Source then
			changedScripts += 1
			if d:GetFullName() ~= QcMoveV81.Targets.MovementMath and d:GetFullName() ~= QcMoveV81.Targets.MovementClient then
				unexpectedChanges += 1
				table.insert(lines, "      unexpected script change: " .. d:GetFullName())
			end
		end
	end
end
check(changedScripts == 2 and unexpectedChanges == 0, string.format("exactly 2 script sources changed (MovementMath, MovementClient); %d changed, %d unexpected", changedScripts, unexpectedChanges))

-- ===== 6. rollback manifest =====
local rbPath = flag("--rollback-file")
if rbPath == nil then
	for _, cand in ipairs({ "devtools/qcmovev81/rollback_qc81.json", "../devtools/qcmovev81/rollback_qc81.json" }) do
		if fs.metadata(cand) then
			rbPath = cand
			break
		end
	end
end
if rbPath ~= nil and fs.metadata(rbPath) then
	local okRb, rbOrErr = pcall(function()
		return PlaceV81.readJson(rbPath)
	end)
	if okRb and type(rbOrErr) == "table" then
		local rb: any = rbOrErr
		local mathRec, clientRec = nil, nil
		for _, rec in ipairs(rb.scripts or {}) do
			if rec.target == "MovementMath" then
				mathRec = rec
			elseif rec.target == "MovementClient" then
				clientRec = rec
			end
		end
		check(mathRec ~= nil and clientRec ~= nil, "rollback manifest holds both original script sources")
		if baseMarker ~= QcMoveV81.MarkerValue then
			check(mathRec ~= nil and mathRec.source == baseMath, "rollback MovementMath source equals the baseline source")
			check(clientRec ~= nil and clientRec.source == baseClient, "rollback MovementClient source equals the baseline source")
		end
	else
		table.insert(lines, "INFO  rollback manifest not read: " .. tostring(rbPath))
	end
end

table.insert(lines, "")
table.insert(lines, string.format("CHECK: %d passed, %d failed, %d total", passed, failed, passed + failed))
table.insert(lines, string.format("SUMMARY: marker %s=%s, GameConfig.Version unchanged, dash 50/0.5 -> 60/0.6, anti-teleport 42 normal / 142 in 0.95 s window", QcMoveV81.Marker, tostring(afterMarker)))
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
for _, line in ipairs(lines) do
	print(line)
end
if failed > 0 then
	process.exit(1)
end
process.exit(0)
