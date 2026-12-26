--!strict
-- movementv79_tests.luau: 0.79.0 (Roblox v72) Movement and Dash Pass.
-- Failing-first tests: run on the 0.78.0 extracted sources, most fail; after the
-- 0.79.0 place patch and re-extract all pass.
-- Run from devtools/: lune run tests/movementv79_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local modules = {}
modules.MovementMath = loadModule(OUT_DIR .. "ReplicatedStorage.MovementMath.luau", sandbox({}))
modules.MovementVfxMath = loadModule(OUT_DIR .. "StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfxMath.luau", sandbox({}))
modules.PlayerAnimLogic = loadModule(OUT_DIR .. "ReplicatedStorage.PlayerAnimLogic.luau", sandbox({}))
modules.GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}
modules.GameLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameLogic.luau",
	sandbox({
		game = serviceStub,
		require = function(name)
			return modules[name]
		end,
	})
)

local MovementMath = modules.MovementMath
-- Dual-state pins: pending 0.87.0 movement or the V81 QC stage 1+2 profile, each as one exact set.
local QC_NEW = MovementMath.DodgeDistance == 60
local QC = if QC_NEW then {
	distance = 60,
	duration = 0.6,
	cooldown = 1.35,
	launch = 132,
	launchT = 0.1,
	cruise = 116,
	cruiseT = 0.3,
	slideOutEnd = 4,
	slideOutT = 0.2,
	groundAccel = 52,
	groundFriction = 40,
	airAccel = 24,
	airDrag = 4,
	slideSpeed = 32,
	slideDuration = 0.6,
	slideCooldown = 0.5,
	slideRoll = 12,
	landingDip6 = 0.8625,
	landingDip36 = 1.495,
	stepUp = 2.4,
	stepUpProbe = 1.5,
	wallMax = 1.15,
	wallCooldown = 0.3,
	wallDot = 0.28,
	teleportDash = 142,
	dashWindow = 0.95,
} else {
	distance = 50,
	duration = 0.5,
	cooldown = 1.2,
	launch = 140,
	launchT = 0.1,
	cruise = 108,
	cruiseT = 0.25,
	slideOutEnd = 12,
	slideOutT = 0.15,
	groundAccel = 64,
	groundFriction = 48,
	airAccel = 28,
	airDrag = 6,
	slideSpeed = 34,
	slideDuration = 0.55,
	slideCooldown = 0.6,
	slideRoll = 10,
	landingDip6 = 0.63,
	landingDip36 = 1.08,
	stepUp = 2.0,
	stepUpProbe = 1.3,
	wallMax = 1.0,
	wallCooldown = 0.25,
	wallDot = 0.3,
	teleportDash = 150,
	dashWindow = 0.85,
}
local MovementVfxMath = modules.MovementVfxMath
local PlayerAnimLogic = modules.PlayerAnimLogic
local GameLogic = modules.GameLogic
local GameConfig = modules.GameConfig

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual, expected, tol, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > (tol or 1e-6) then
		error(string.format("%s: expected %.6f +- %.6f, got %s", label or "value", expected, tol or 1e-6, tostring(actual)), 2)
	end
end

local function contains(haystack, needle, label)
	if type(haystack) ~= "string" or string.find(haystack, needle, 1, true) == nil then
		error((label or "text") .. ": missing " .. tostring(needle), 2)
	end
end

local function countOf(haystack, needle)
	local n = 0
	local at = 1
	while true do
		local hit = string.find(haystack, needle, at, true)
		if not hit then
			break
		end
		n += 1
		at = hit + #needle
	end
	return n
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local client = readExtracted("StarterPlayer.StarterPlayerScripts.MovementClient.luau")
local vfx = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau")
local gs = readExtracted("ServerScriptService.GameServer.luau")
local guard = readExtracted("ServerScriptService.MovementGuard.luau")

-- ===== 1. Dash distance, time and profile =====

test("dash 0.79: 50 over 0.50 s or V81 QC 60 over 0.60 s with launch, cruise and slide-out", function()
	eq(MovementMath.DodgeDistance, QC.distance, "DodgeDistance")
	eq(MovementMath.DodgeDuration, QC.duration, "DodgeDuration")
	eq(MovementMath.dodgeSpeed(), 100, "average dodge speed")
	eq(MovementMath.DodgeCooldown, QC.cooldown, "cooldown")
	near(MovementMath.dashDistance(), QC.distance, 1e-9, "exact dash distance")
	near(MovementMath.dodgeEndTime(5), 5 + QC.duration, 1e-9, "dodgeEndTime")
	eq(MovementMath.dashSpeedAt(0), QC.launch, "launch start")
	eq(MovementMath.dashSpeedAt(QC.launchT * 0.5), QC.launch, "launch burst")
	eq(MovementMath.dashSpeedAt(QC.launchT + QC.cruiseT * 0.5), QC.cruise, "cruise")
	near(MovementMath.dashSpeedAt(QC.launchT + QC.cruiseT + QC.slideOutT * 0.5), 60, 1e-6, "slide-out midpoint")
	near(MovementMath.dashSpeedAt(QC.duration), QC.slideOutEnd, 1e-6, "slide-out end")
	-- Numeric integration matches the exact distance.
	local sum = 0
	local steps = 10000
	for i = 0, steps - 1 do
		sum += MovementMath.dashSpeedAt((i + 0.5) * MovementMath.DodgeDuration / steps) * MovementMath.DodgeDuration / steps
	end
	near(sum, MovementMath.DodgeDistance, 0.01, "integrated dash distance")
end)

test("dash 0.79: air dash once per airtime and edge stop guard", function()
	eq(MovementMath.DashAirUses, 1, "one air dash")
	eq(MovementMath.dodgeAirAllowed(true, true), true, "ground dash always allowed")
	eq(MovementMath.dodgeAirAllowed(false, false), true, "first air dash allowed")
	eq(MovementMath.dodgeAirAllowed(false, true), false, "second air dash blocked")
	eq(MovementMath.dashShouldStopForEdge(true, false), true, "grounded dash stops at a void edge")
	eq(MovementMath.dashShouldStopForEdge(true, true), false, "grounded dash continues over ground")
	eq(MovementMath.dashShouldStopForEdge(false, false), false, "air dash skips the ground edge rule")
	contains(client, "MovementMath.dodgeAirAllowed(grounded, airDashUsed)", "client air dash gate")
	contains(client, "airDashUsed = true", "air dash consumed")
	contains(client, "airDashUsed = false", "air dash reset on landing")
	contains(client, "MovementMath.dashShouldStopForEdge(dodgeStartedGrounded, groundAhead(root, dodgeDir))", "client edge guard")
	contains(client, "local function groundAhead(root, dir)", "ground look-ahead raycast")
end)

test("dash 0.79: i-frames stay 0.3 s and guardian catch 2.5 studs after V81 QC", function()
	eq(MovementMath.DodgeIFrames, 0.3, "DodgeIFrames")
	eq(GameConfig.GuardianWakeSeconds, 1.5, "wake 1.5 s")
	eq(GameConfig.GuardianSpeed, 12, "chase 12 studs/s")
	eq(GameConfig.GuardianCatchRadius, 2.5, "catch 2.5 studs")
	check(MovementMath.isDodgeInvulnerable(10, 10), "immune at start")
	check(MovementMath.isDodgeInvulnerable(10, 10.3), "immune at 0.3 s")
	check(not MovementMath.isDodgeInvulnerable(10, 10.31), "vulnerable after 0.3 s")
	check(MovementMath.canGuardianCatch(2.5, 2.5, false), "catch at radius")
	check(not MovementMath.canGuardianCatch(2.51, 2.5, false), "no catch outside radius")
	check(not MovementMath.canGuardianCatch(1, 2.5, true), "i-frame blocks catch")
end)

test("dash 0.79: cosy cooldown restarts at 1.2 s (1.35 after V81 QC) and works from a slide", function()
	eq(MovementMath.dodgeReady(QC.cooldown, QC.cooldown), true, "ready at cooldown end")
	eq(MovementMath.dodgeReady(QC.cooldown, QC.cooldown - 0.01), false, "not ready before cooldown end")
	eq(MovementMath.dodgeCooldownEnd(3), 3 + QC.cooldown, "cooldown end")
	contains(client, "if sliding then\n\t\t\tdir = slideDir", "dash takes the slide direction")
	contains(client, "if dodging or not MovementMath.dodgeReady(nextDodgeTime, now) then", "dash is allowed out of a slide")
end)

-- ===== 2. Acceleration, friction, momentum, air control =====

test("movement 0.79: ground acceleration and friction ramp real speeds", function()
	near(MovementMath.stepGroundSpeed(0, 16, 0.1), QC.groundAccel * 0.1, 1e-9, "walk ramp step")
	local speed = 0
	local walkFrames = math.ceil(16 / QC.groundAccel * 60)
	for _ = 1, walkFrames do
		speed = MovementMath.stepGroundSpeed(speed, 16, 1 / 60)
	end
	near(speed, 16, 1e-9, "walk reaches 16")
	speed = 0
	local sprintFrames = math.ceil(24 / QC.groundAccel * 60)
	for _ = 1, sprintFrames do
		speed = MovementMath.stepGroundSpeed(speed, 24, 1 / 60)
	end
	near(speed, 24, 1e-9, "sprint reaches 24")
	near(MovementMath.stepGroundSpeed(24, 16, 0.1), 24 - QC.groundFriction * 0.1, 1e-9, "friction drops toward walk")
	near(MovementMath.stepGroundSpeed(16, 0, 0.1), 16 - QC.groundFriction * 0.1, 1e-9, "friction to stop")
	eq(MovementMath.stepGroundSpeed(16, 16, 0.1), 16, "already at target")
	eq(MovementMath.stepGroundSpeed(-5, 16, 0.1), QC.groundAccel * 0.1, "negative speed clamps to zero")
	eq(MovementMath.stepGroundSpeed(0 / 0, 16, 0.1), 0, "NaN speed safe")
end)

test("movement 0.79: air control keeps jump momentum and drags slowly", function()
	local vx, vz = MovementMath.stepAirVelocity(24, 0, 0, 0, 24, 0.1)
	near(vx, 24 - QC.airDrag * 0.1, 1e-9, "no input drags")
	near(vz, 0, 1e-9, "no sideways drift")
	local mx, mz = 24, 0
	for _ = 1, 10 do
		mx, mz = MovementMath.stepAirVelocity(mx, mz, 0, 0, 24, 0.1)
	end
	near(mx, 24 - QC.airDrag, 1e-9, "momentum survives 1 s without input")
	near(mz, 0, 1e-9, "sidways momentum stays zero")
	vx, vz = MovementMath.stepAirVelocity(0, 0, 1, 0, 16, 0.1)
	near(vx, QC.airAccel * 0.1, 1e-9, "air acceleration toward input")
	vx, vz = MovementMath.stepAirVelocity(24, 0, -1, 0, 24, 0.1)
	near(vx, 24 - QC.airAccel * 0.1, 1e-9, "air control can reverse momentum")
	local ax, az = MovementMath.doubleJumpVelocity(20, 0, 1, 0, 5)
	near(ax, 25, 1e-9, "double jump assist adds momentum")
	near(az, 0, 1e-9, "double jump keeps direction")
	ax, az = MovementMath.doubleJumpVelocity(20, 0, 0, 0, 5)
	near(ax, 20, 1e-9, "no input keeps momentum")
end)

test("movement 0.79: slide carries momentum and settles to base slide speed", function()
	near(MovementMath.slideSpeedAt(16, 0), QC.slideSpeed, 1e-9, "walk into slide")
	near(MovementMath.slideSpeedAt(50, 0), 50, 1e-9, "high speed entry kept")
	near(MovementMath.slideSpeedAt(50, QC.slideDuration * 0.5), (50 + QC.slideSpeed) * 0.5, 1e-9, "momentum settles over the slide")
	near(MovementMath.slideSpeedAt(50, QC.slideDuration), QC.slideSpeed, 1e-9, "settles to base slide speed")
	near(MovementMath.slideSpeedAt(QC.slideSpeed, 0.5), QC.slideSpeed, 1e-9, "normal slide unchanged")
	contains(client, "MovementMath.slideSpeedAt(slideEntrySpeed, elapsed)", "client uses slide momentum")
	contains(client, "slideEntrySpeed = math.max(currentSpeed", "slide captures entry speed")
end)

test("movement 0.79: jump buffer and coyote time", function()
	eq(MovementMath.JumpBufferTime, 0.14, "JumpBufferTime")
	check(MovementMath.jumpBuffered(10, 10), "buffered at press")
	check(MovementMath.jumpBuffered(10, 10.14), "buffered at edge")
	check(not MovementMath.jumpBuffered(10, 10.141), "expired after 0.14 s")
	check(not MovementMath.jumpBuffered(nil, 10), "no press")
	check(not MovementMath.jumpBuffered(10, 9.9), "clock before press")
	eq(MovementMath.CoyoteTime, 0.12, "CoyoteTime")
	contains(client, "MovementMath.jumpBuffered(lastJumpPressTime, now)", "client buffered landing jump")
	contains(client, "lastJumpPressTime = now", "client records jump presses")
end)

test("movement 0.79: step-up rises over curbs and rubble", function()
	eq(MovementMath.StepUpHeight, QC.stepUp, "StepUpHeight")
	near(MovementMath.stepUpRise(0, 1.2, 1), 1.2, 1e-9, "1.2 stud curb")
	near(MovementMath.stepUpRise(0, QC.stepUp, 0.9), QC.stepUp, 1e-9, "max step")
	eq(MovementMath.stepUpRise(0, QC.stepUp + 0.01, 1), 0, "taller than the step height is not a step")
	eq(MovementMath.stepUpRise(0, 1.0, 0.3), 0, "steep wall is not a step")
	eq(MovementMath.stepUpRise(0, -1.0, 1), 0, "drop is not a step")
	eq(MovementMath.stepUpRise(0, 0, 1), 0, "flat ground is not a step")
	contains(client, "local function tryStepUp(root, dir)", "client step-up helper")
	contains(client, "MovementMath.stepUpRise(groundHit.Position.Y, highHit.Position.Y, highHit.Normal.Y)", "step-up math")
end)

test("movement 0.79: double jump and wall run tightened", function()
	eq(MovementMath.DoubleJumpPower, 55, "double jump power kept")
	eq(MovementMath.DoubleJumpHorizontalAssist, 5, "double jump assist")
	eq(MovementMath.WallRunMaxTime, QC.wallMax, "wall run max time")
	eq(MovementMath.WallRunCooldown, QC.wallCooldown, "wall run cooldown")
	eq(MovementMath.WallRunMinDot, QC.wallDot, "wall run grab dot")
	check(MovementMath.canStartWallRun(-QC.wallDot), "at the minimum dot")
	check(not MovementMath.canStartWallRun(-(QC.wallDot - 0.01)), "too shallow")
	contains(client, "MovementMath.doubleJumpVelocity(", "client double jump assist")
	contains(client, "airDashUsed = false", "wall jump refreshes air dash")
end)

-- ===== 3. Camera, sounds, VFX =====

test("feel 0.79: FOV kick, sprint lean, slide roll and landing dip", function()
	eq(MovementMath.BaseFOV, 70, "base FOV")
	eq(MovementMath.SprintFOV, 78, "sprint FOV")
	eq(MovementMath.SlideFOV, 84, "slide FOV")
	eq(MovementMath.DodgeFOV, 92, "dash FOV kick")
	eq(MovementMath.SprintRollDegrees, 3, "sprint camera lean")
	eq(MovementMath.SlideRollDegrees, QC.slideRoll, "slide roll")
	near(MovementMath.landingDip(6), QC.landingDip6, 1e-9, "soft landing dip")
	near(MovementMath.landingDip(36), QC.landingDip36, 1e-9, "hard landing dip")
	contains(client, "MovementMath.SprintRollDegrees", "client sprint lean")
	contains(client, "MovementMath.fovTarget(state)", "client dash FOV")
	if type(MovementMath.fovTarget) == "function" then
		eq(MovementMath.fovTarget("dodge"), 92, "dodge FOV target")
		eq(MovementMath.fovTarget("sprint"), 78, "sprint FOV target")
	end
	contains(client, "playLandingDip(impact)", "client landing dip")
	contains(client, "transientAnim = \"land\"", "client player_land clip")
	eq(PlayerAnimLogic.clipFor("land", false).name, "player_land_heavy_v81", "land clip mapping")
	check(PlayerAnimLogic.Clips.player_land ~= nil, "old player_land clip kept as fallback")
end)

test("feel 0.79: dash whoosh, landing thud and allowed asset ids", function()
	local allow = serde.decode("json", fs.readFile("../audio/audio_allow_list.json"))
	local sounds = allow.sounds or allow
	check(type(sounds.whoosh) == "table", "whoosh in allow list")
	check(type(sounds.land) == "table", "land in allow list")
	eq(sounds.whoosh.id, "rbxassetid://114293279859922", "allow-listed whoosh id")
	eq(sounds.land.id, "rbxassetid://137164786551434", "allow-listed land id")
	local dodgeStart = string.find(client, "local function tryDodge()", 1, true)
	check(dodgeStart ~= nil, "tryDodge exists")
	local dodgeBody = string.sub(client, dodgeStart, dodgeStart + 1700)
	contains(dodgeBody, "sfxWorld(\"whoosh\")", "dash whoosh")
	contains(client, "sfxWorld(\"land\")", "landing thud")
end)

test("feel 0.79: dash speed trail, afterimages and dust at start and landing", function()
	eq(MovementVfxMath.DashAfterimageWindow, 0.5, "dash afterimage window")
	contains(vfx, "local window = VfxMath.DashAfterimageWindow", "longer dash ghosts")
	contains(vfx, "state.dashing = isDashing", "dash state read from attribute")
	contains(vfx, "local windActive = state.sprinting or state.wallRunning or state.dashing", "dash speed trail")
	contains(vfx, "dustBurst(root.Position - Vector3.new(0, 2.6, 0), VfxMath.burstCount(6, quality), 0.95)", "dash start dust")
	contains(vfx, "if grounded and not state.grounded and state.lastVelY < -6 then", "landing dust threshold")
	contains(vfx, "dustBurst(feetPosition, VfxMath.burstCount(6 + math.floor(impact * 6), quality)", "landing dust burst")
end)

-- ===== 4. Fair play: anti-teleport, gates, map edge =====

test("anti-teleport 0.79: a legal dash never snaps, with or without lag", function()
	eq(MovementMath.TeleportMaxSpeed, 42, "normal cap stays 42")
	eq(MovementMath.TeleportDashMaxSpeed, QC.teleportDash, "dash cap")
	eq(MovementMath.TeleportLagCreditSeconds, 1.5, "lag credit 1.5 s")
	eq(MovementMath.TeleportSlackStuds, 6, "snap slack 6 studs")
	eq(MovementMath.TeleportVerticalSlackStuds, 80, "vertical slack 80 studs")
	eq(MovementMath.TeleportDashWindowSeconds, QC.dashWindow, "dash window")
	check(MovementMath.isDashWindow(10, 10), "window starts at dodge")
	check(MovementMath.isDashWindow(10, 10 + QC.dashWindow), "window at edge")
	check(not MovementMath.isDashWindow(10, 10 + QC.dashWindow + 0.01), "window closed after the dash window")
	check(not MovementMath.isDashWindow(nil, 10), "no dodge window")
	local track = MovementMath.newTeleportTrack(0, 5, 0, 0)
	local now, x, dt = 0, 0, 1 / 60
	local steps = math.floor(QC.duration * 60 + 0.5)
	for i = 1, steps do
		now += dt
		local speed = MovementMath.dashSpeedAt((i - 0.5) * dt)
		x += speed * dt
		eq(MovementMath.checkTeleport(track, x, 5, 0, now, true), false, "dash accepted at step " .. i)
	end
	near(x, QC.distance, 0.5, "dash travelled the full distance")
	-- Laggy phone: freeze 0.4 s during the dash window, then receive the burst.
	local lagTrack = MovementMath.newTeleportTrack(0, 5, 0, 0)
	local t = 0
	for _ = 1, 24 do
		t += dt
		eq(MovementMath.checkTeleport(lagTrack, 0, 5, 0, t, true), false, "standing still in dash window")
	end
	eq(MovementMath.checkTeleport(lagTrack, QC.distance, 5, 0, t + dt, true), false, "lag burst accepted")
end)

test("anti-teleport 0.79: normal movement and non-dash jumps still get caught", function()
	-- Long idle: normal credit caps at 42 * 1.5 = 63 (+6 slack = 69).
	local idle = MovementMath.newTeleportTrack(0, 5, 0, 0)
	local t = 0
	for _ = 1, 180 do
		t += 1 / 60
		MovementMath.checkTeleport(idle, 0, 5, 0, t)
	end
	eq(MovementMath.checkTeleport(idle, 100, 5, 0, t + 1 / 60), true, "100-stud jump outside dash rejected")
	local maxJump = MovementMath.TeleportMaxSpeed * MovementMath.TeleportLagCreditSeconds + MovementMath.TeleportSlackStuds
	check(maxJump <= 80, "normal jump budget stays small")
	-- Same jump with dashActive = false after a dodge window is still capped normally.
	local track = MovementMath.newTeleportTrack(0, 5, 0, 0)
	t = 0
	for _ = 1, 60 do
		t += 1 / 60
		MovementMath.checkTeleport(track, 0, 5, 0, t, true)
	end
	eq(MovementMath.checkTeleport(track, 100, 5, 0, t + 1 / 60, false), true, "dash credit cannot pay for a 100-stud normal jump")
	check(track.credit <= MovementMath.TeleportMaxSpeed * MovementMath.TeleportLagCreditSeconds + 1e-6, "credit capped after window")
	-- The dash rate only applies while isDashWindow is true.
	local noDash = MovementMath.newTeleportTrack(0, 5, 0, 0)
	t = 0
	for _ = 1, 60 do
		t += 1 / 60
		MovementMath.checkTeleport(noDash, 0, 5, 0, t, false)
	end
	eq(MovementMath.checkTeleport(noDash, 80, 5, 0, t + 1 / 60, false), true, "80-stud jump outside dash window rejected")
	-- Vertical teleport and NaN are still rejected.
	local vTrack = MovementMath.newTeleportTrack(0, 40, 0, 0)
	eq(MovementMath.checkTeleport(vTrack, 0, 400, 0, 1 / 60, false), true, "vertical teleport rejected")
	eq(MovementMath.checkTeleport(vTrack, 0 / 0, 40, 0, 1 / 60, false), true, "NaN rejected")
end)

test("fairplay 0.79: GameServer uses the dash window and keeps catch and gate pushback", function()
	eq(countOf(gs, "MovementMath.isDashWindow(player:GetAttribute(\"DodgeIFrameStart\"), now)"), 1, "dash window read")
	eq(countOf(gs, "MovementMath.checkTeleport(track, pos.X, pos.Y, pos.Z, now, dashActive)"), 1, "dash-aware check")
	contains(gs, "MovementMath.newTeleportTrack(pos.X, pos.Y, pos.Z, now)", "track seeded")
	contains(gs, "hrp.CFrame = CFrame.new(track.x, track.y, track.z) * hrp.CFrame.Rotation", "snap back")
	check(countOf(gs, "teleportTracks[player] = nil") >= 3, "track reset on respawn, leave and gate pushback")
	contains(gs, "MovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable)", "catch unchanged")
	contains(gs, "local zone = GameLogic.blockedGate(pos.Z, GameLogic.zoneSpeed(data))", "gate check exists")
	contains(gs, "hrp.CFrame = hrp.CFrame + Vector3.new(0, 0, backZ - pos.Z)", "gate pushback exists")
	contains(gs, "pcall(function()\n\t\t\t\t\t\thrp.AssemblyLinearVelocity = Vector3.zero\n\t\t\t\t\tend)", "speed zeroed on snap/gate")
	contains(guard, "player:SetAttribute(\"DodgeIFrameStart\", now)", "server stamps the dodge window")
end)

test("fairplay 0.79: a 50-stud dash cannot pass a locked zone gate", function()
	eq(MovementMath.TeleportDashMaxSpeed > MovementMath.dodgeSpeed() * MovementMath.DodgeDuration, true, "dash cap covers burst")
	local gateZ = GameConfig.GateZ[2]
	local required = GameLogic.speedRequiredForZone(2)
	eq(required, 100, "zone 2 gate needs 100 Speed")
	local z = gateZ + 30
	local speed = 0
	local now = 0
	local dt = 1 / 10 -- server gate loop runs at 10 Hz
	local dashStart = now
	local stopped = false
	for step = 1, 6 do
		now += dt
		local elapsed = now - dashStart
		z -= MovementMath.dashSpeedAt(elapsed) * dt
		local blocked = GameLogic.blockedGate(z, speed)
		if blocked then
			z = GameConfig.GateZ[blocked] + 2.5
			stopped = true
			break
		end
	end
	check(stopped, "gate blocked the dash")
	check(z >= gateZ + 2.5 - 1e-6, "player is held before the gate")
	eq(GameLogic.blockedGate(z, speed), nil, "held position is clear")
	eq(GameLogic.blockedGate(gateZ - 20, speed), 2, "zone past the gate still needs the Speed value")
end)

test("fairplay 0.79: dash keeps the player on the map and report wiring stays clean", function()
	check(
		string.find(client, "if edgeStop then 0 else MovementMath.DashSlideOutEndSpeed", 1, true) ~= nil
			or string.find(client, "MovementMath.dashExitSpeed(edgeStop, dodgeFromSlide)", 1, true) ~= nil,
		"edge stop ends forward motion"
	)
	contains(client, "root.AssemblyLinearVelocity = Vector3.new(dodgeDir.X * speed, 0, dodgeDir.Z * speed)", "dash is horizontal only")
	check(string.find(client, "BodyVelocity", 1, true) == nil, "no BodyVelocity")
	check(string.find(client, "SetPrimaryPartCFrame", 1, true) == nil, "no SetPrimaryPartCFrame")
end)

-- ===== 5. Locked rules and client wiring =====

test("locked 0.79: SLOW MODE keeps walk speed and animations keep their clips", function()
	eq(GameConfig.WalkSpeed, 16, "base walk 16")
	eq(MovementMath.slowModeSpeed(16, false), 16, "slow off keeps speed")
	eq(MovementMath.slowModeSpeed(16, true), 16, "slow on keeps speed")
	eq(MovementMath.slowModeSpeed(12.8, true), 12.8, "carry slow kept")
	contains(client, "local moveSpeed = MovementMath.slowModeSpeed(baseSpeed, slowMode)", "slow mode path kept")
	contains(client, "syncPlayerAnim(hum, animState, slowMode)", "player animation wiring kept")
	contains(client, "local desired = PlayerAnimLogic.clipFor(animState, slowMode)", "clip map kept")
	contains(client, "PlayerAnimLogic.clipLength(\"land\")", "land clip duration")
	contains(client, "PlayerAnimLogic.clipLength(\"doublejump\")", "double jump clip duration")
	check(string.find(client, "SlowModeMultiplier", 1, true) == nil, "no slow-mode speed multiplier")
end)

test("client 0.79: dash uses the speed profile and movement uses the new helpers", function()
	contains(client, "MovementMath.dashSpeedAt(elapsed)", "dash profile in step")
	contains(client, "MovementMath.stepGroundSpeed(currentSpeed, targetSpeed, dt)", "ground acceleration")
	contains(client, "MovementMath.stepAirVelocity(", "air control")
	contains(client, "MovementMath.sprintSpeed(moveSpeed)", "sprint speed source")
	contains(client, "dodgeRemote:FireServer()", "server dodge event")
	contains(client, "MovementMath.landingDip(fallSpeed)", "landing dip scale")
	contains(client, "local speed = MovementMath.slideSpeedAt(slideEntrySpeed, elapsed)", "slide speed")
	contains(client, "root.AssemblyLinearVelocity = Vector3.new(ax, v.Y, az)", "air velocity applied")
	check(countOf(client, "MovementMath.dashSpeedAt(elapsed)") <= 3, "dash profile not duplicated")
end)

print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAILED: " .. f)
	end
	process.exit(1)
end
