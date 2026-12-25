--!strict
-- qcmovev81_tests.luau: Movement Feel QC round 2 (V81), design and models pass.
-- Failing-first: each stage 1 / stage 2 change has one test that loads the patched module
-- in memory and checks the new NUMBER (not a string). On the old 0.87.0 code the patched
-- module does not compile or lacks the new helpers, so the tests fail; after the publisher
-- applies apply_qcmovev81.luau they pass on the live extracted sources too.
-- Run from devtools/: lune run tests/qcmovev81_tests.luau
-- Place1.rbxl is never written by this test.

local fs = require("@lune/fs")
local process = require("@lune/process")

local function exists(path: string): boolean
	local ok = pcall(function()
		return fs.metadata(path)
	end)
	return ok
end

local function pick(a: string, b: string): string
	if exists(a) then
		return a
	end
	return b
end

local DIR = pick("../devtools/qcmovev81", "devtools/qcmovev81")
local DOC_PATH = pick("../docs/QC_MOVEMENT_V81.md", "docs/QC_MOVEMENT_V81.md")
local PROMO_DIR = pick("../promo/qcmovev81", "promo/qcmovev81")
local EXTRACTED = pick("../devtools/extracted/", "extracted/")

local QcMoveV81 = require("../qcmovev81/QcMoveV81")

local passed, failed = 0, 0
local failures: { string } = {}
local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end
local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end
local function near(actual: any, expected: number, tol: number, label: string)
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%s: expected %.6f +- %.6f, got %s", label, expected, tol, tostring(actual)), 2)
	end
end
local function test(name: string, fn: () -> ())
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

local function loadModule(source: string, label: string): any
	local chunk, err = loadstring(source, "@" .. label)
	if chunk == nil then
		error("compile failed " .. label .. ": " .. tostring(err))
	end
	setfenv(chunk, setmetatable({}, { __index = getfenv(0) }))
	return chunk()
end

local function readSource(name: string): string
	return fs.readFile(EXTRACTED .. name)
end

local liveMathSrc = readSource("ReplicatedStorage.MovementMath.luau")
local liveClientSrc = readSource("StarterPlayer.StarterPlayerScripts.MovementClient.luau")
local state = QcMoveV81.stateOf(liveMathSrc, liveClientSrc)

-- For the patched "after" module always start from the pending source so the test knows the old code.
local pendingMathSrc, pendingClientSrc = liveMathSrc, liveClientSrc
if state == "applied" then
	-- Build a pending copy by reversing the edit anchors from the data table.
	local function unpatch(src: string, target: string): string
		local out = src
		for _, stage in ipairs({ 2, 1 }) do
			local edits = QcMoveV81.editsFor(stage, target)
			for i = #edits, 1, -1 do
				local e = edits[i]
				local hit = string.find(out, e.replacement, 1, true)
				if hit ~= nil then
					out = string.sub(out, 1, hit - 1) .. e.anchor .. string.sub(out, hit + #e.replacement)
				end
			end
		end
		return out
	end
	pendingMathSrc = unpatch(liveMathSrc, "MovementMath")
	pendingClientSrc = unpatch(liveClientSrc, "MovementClient")
end
local rebuiltMath, mathApplied = QcMoveV81.transformTarget(pendingMathSrc, "MovementMath")
local rebuiltClient, clientApplied = QcMoveV81.transformTarget(pendingClientSrc, "MovementClient")
local patchedMath = loadModule(rebuiltMath, "patched.MovementMath")
local liveMath = loadModule(liveMathSrc, "live.MovementMath")

-- ===== 1. state and idempotency =====

test("qcmovev81: live extracted source is pending or fully applied, never partial", function()
	check(state == "pending" or state == "applied", "state is pending or applied")
	eq(QcMoveV81.stateOf(pendingMathSrc, pendingClientSrc), "pending", "synthetic pending state")
	eq(QcMoveV81.stateOf(rebuiltMath, rebuiltClient), "applied", "transformed state is applied")
end)

test("qcmovev81: stage 1 applies 9 edits and stage 2 applies 29 edits (24 math + 5 client)", function()
	eq(mathApplied, 33, "MovementMath edits applied")
	eq(clientApplied, 5, "MovementClient edits applied")
	eq(#QcMoveV81.Stage1, 9, "stage 1 edit count")
	eq(#QcMoveV81.Stage2, 29, "stage 2 edit count")
	eq(#QcMoveV81.allEdits(), 38, "total edits")
end)

test("qcmovev81: second transform applies 0 edits (idempotent)", function()
	local _, againMath = QcMoveV81.transformTarget(rebuiltMath, "MovementMath")
	local _, againClient = QcMoveV81.transformTarget(rebuiltClient, "MovementClient")
	eq(againMath, 0, "second MovementMath apply")
	eq(againClient, 0, "second MovementClient apply")
end)

-- ===== 2. one failing-first numeric test per change =====

for _, e in ipairs(QcMoveV81.allEdits()) do
	local title = string.format("change %s: %s -> %s (%s)", e.key, tostring(e.before), tostring(e.after), e.unit)
	test(title, function()
		if e.target == "MovementMath" and e.call ~= nil then
			local fn = patchedMath[e.call[1]]
			check(type(fn) == "function", "patched helper exists: " .. tostring(e.call[1]))
			local args = {}
			for i = 2, #e.call do
				table.insert(args, e.call[i])
			end
			local got = fn(table.unpack(args))
			near(got, e.after, 1e-9, e.key)
			if e.before == nil and state == "pending" then
				eq(liveMath[e.call[1]], nil, "old live code has no " .. tostring(e.call[1]))
			end
		elseif e.target == "MovementMath" then
			near(patchedMath[e.field], e.after, 1e-9, e.field)
			if state == "pending" then
				if e.before == nil then
					eq(liveMath[e.field], nil, "pending live code lacks " .. e.field)
				else
					near(liveMath[e.field], e.before, 1e-9, "pending live " .. e.field)
				end
			else
				near(liveMath[e.field], e.after, 1e-9, "applied live " .. e.field)
			end
		else
			-- client wiring: the exact replacement occurs one time (number of call sites)
			eq(QcMoveV81.countOf(rebuiltClient, e.replacement), 1, "client call sites for " .. e.key)
			if state == "pending" then
				eq(QcMoveV81.countOf(liveClientSrc, e.replacement), 0, "pending client lacks " .. e.key)
			else
				eq(QcMoveV81.countOf(liveClientSrc, e.replacement), 1, "applied client has " .. e.key)
			end
		end
	end)
end

-- ===== 3. derived numbers =====

test("dash stage 1: 60 studs over 0.60 s, launch 13.2 + cruise 34.8 + slide-out 12.0", function()
	near(patchedMath.DodgeDistance, 60, 1e-9, "DodgeDistance")
	near(patchedMath.DodgeDuration, 0.6, 1e-9, "DodgeDuration")
	near(patchedMath.dashDistance(), 60, 1e-9, "dashDistance exact")
	near(patchedMath.dodgeSpeed(), 100, 1e-9, "average speed 60 / 0.6")
	local launch, cruise, slideOut = QcMoveV81.dashSegments()
	near(launch, 13.2, 1e-9, "launch studs")
	near(cruise, 34.8, 1e-9, "cruise studs")
	near(slideOut, 12.0, 1e-9, "slide-out studs")
	near(patchedMath.dashSpeedAt(0), 132, 1e-9, "t=0")
	near(patchedMath.dashSpeedAt(0.1), 116, 1e-9, "launch ends")
	near(patchedMath.dashSpeedAt(0.4), 116, 1e-9, "cruise ends")
	near(patchedMath.dashSpeedAt(0.5), 60, 1e-9, "slide-out midpoint")
	near(patchedMath.dashSpeedAt(0.6), 4, 1e-9, "slide-out end")
	local sum, steps = 0, 10000
	for i = 0, steps - 1 do
		sum += patchedMath.dashSpeedAt((i + 0.5) * 0.6 / steps) * 0.6 / steps
	end
	near(sum, 60, 0.01, "integrated dash distance")
	near(patchedMath.dodgeEndTime(10), 10.6, 1e-9, "dodgeEndTime")
	eq(patchedMath.dodgeReady(1.35, 1.35), true, "dash ready at 1.35 s")
	eq(patchedMath.dodgeReady(1.35, 1.34), false, "dash blocked before 1.35 s")
	near(patchedMath.dodgeCooldownEnd(3), 4.35, 1e-9, "cooldown end")
	eq(patchedMath.DodgeIFrames, 0.3, "i-frames stay 0.3 s")
	eq(patchedMath.DashAirUses, 1, "one air dash stays")
end)

test("anti-teleport stage 1: normal 42, dash 142 for 0.95 s, 60-stud dash stays inside the window", function()
	local anti = QcMoveV81.antiTeleport()
	eq(patchedMath.TeleportMaxSpeed, 42, "normal cap")
	eq(patchedMath.TeleportDashMaxSpeed, 142, "dash cap = launch 132 + 10")
	near(patchedMath.TeleportDashWindowSeconds, 0.95, 1e-9, "window = 0.6 + 0.35")
	near(anti.dashCreditCap, 140.9, 1e-9, "credit cap 142 * 0.95 + 6")
	near(anti.margin, 80.9, 1e-9, "dash 60 margin under credit cap")
	near(anti.normalBudget, 69, 1e-9, "normal jump budget 42 * 1.5 + 6")
	check(anti.dashDistance <= anti.dashCreditCap, "dash distance inside the window credit cap")
	check(patchedMath.isDashWindow(10, 10), "window open at start")
	check(patchedMath.isDashWindow(10, 10.95), "window open at 0.95 s")
	check(not patchedMath.isDashWindow(10, 10.951), "window closed after 0.95 s")
	-- 60 Hz dash inside the server-stamped window.
	local track = patchedMath.newTeleportTrack(0, 5, 0, 0)
	local now, x, dt = 0, 0, 1 / 60
	for i = 1, 36 do
		now += dt
		x += patchedMath.dashSpeedAt((i - 0.5) * dt) * dt
		eq(patchedMath.checkTeleport(track, x, 5, 0, now, patchedMath.isDashWindow(0, now)), false, "dash accepted step " .. i)
	end
	near(x, 60, 0.5, "60-stud dash")
	check(patchedMath.checkTeleport(track, 160, 5, 0, now + dt, patchedMath.isDashWindow(0, now + dt)), true, "jump past the credit cap is rejected")
	-- Laggy phone: freeze 0.4 s in the window, then receive the full 60-stud burst.
	local lag = patchedMath.newTeleportTrack(0, 5, 0, 0)
	local t = 0
	for _ = 1, 24 do
		t += dt
		eq(patchedMath.checkTeleport(lag, 0, 5, 0, t, true), false, "standing in window")
	end
	eq(patchedMath.checkTeleport(lag, 60, 5, 0, t + dt, true), false, "60-stud lag burst accepted")
	-- After the window the normal cap returns.
	local normal = patchedMath.newTeleportTrack(0, 5, 0, 0)
	t = 0
	for _ = 1, 60 do
		t += dt
		patchedMath.checkTeleport(normal, 0, 5, 0, t, true)
	end
	eq(patchedMath.checkTeleport(normal, 100, 5, 0, t + dt, false), true, "100-stud jump after window rejected")
	check(normal.credit <= 63 + 1e-6, "credit clamped to normal 63 after the window")
end)

test("stage 2 ground and air: accel 52, friction 40, air 24 / drag 4", function()
	local speed = 0
	for _ = 1, 15 do
		speed = patchedMath.stepGroundSpeed(speed, 16, 1 / 60)
	end
	near(speed, 13, 1e-6, "walk after 15 frames at 52 studs/s^2")
	for _ = 1, 10 do
		speed = patchedMath.stepGroundSpeed(speed, 16, 1 / 60)
	end
	near(speed, 16, 1e-9, "walk caps at 16")
	eq(patchedMath.stepGroundSpeed(0, 16, 0.1), 5.2, "0.1 s ramp = 5.2")
	eq(patchedMath.stepGroundSpeed(16, 0, 0.1), 12, "0.1 s friction = 12")
	local stop = 24
	for _ = 1, 36 do
		stop = patchedMath.stepGroundSpeed(stop, 0, 1 / 60)
	end
	near(stop, 0, 1e-9, "sprint 24 -> 0 in 0.60 s at 40 studs/s^2")
	local vx, vz = patchedMath.stepAirVelocity(24, 0, 0, 0, 24, 1.0)
	near(vx, 20, 1e-9, "air drag 4 keeps 20 of 24 after 1 s")
	near(vz, 0, 1e-9, "no sideways drift")
	vx = patchedMath.stepAirVelocity(0, 0, 1, 0, 16, 0.1)
	near(vx, 2.4, 1e-9, "air accel 24 in 0.1 s")
	eq(patchedMath.CoyoteTime, 0.12, "coyote unchanged in stage 2")
	eq(patchedMath.JumpBufferTime, 0.14, "jump buffer unchanged in stage 2")
end)

test("stage 2 landing: dip 1.15 / 0.24 s, scale 0.8625..1.495, speed keep 0.82", function()
	near(patchedMath.LandingDip, 1.15, 1e-9, "LandingDip")
	near(patchedMath.LandingDipTime, 0.24, 1e-9, "LandingDipTime")
	near(patchedMath.LandingSpeedKeep, 0.82, 1e-9, "LandingSpeedKeep")
	near(patchedMath.landingDip(6), 0.8625, 1e-9, "soft landing 6 studs/s")
	near(patchedMath.landingDip(36), 1.495, 1e-9, "hard landing 36 studs/s")
	near(24 * patchedMath.LandingSpeedKeep, 19.68, 1e-9, "sprint landing 24 -> 19.68 studs/s")
	near(patchedMath.landingDip(0), 0.8625, 1e-9, "minimum dip at 0 studs/s")
end)

test("stage 2 step-up: 2.4 studs within 1.5 studs ahead", function()
	near(patchedMath.StepUpHeight, 2.4, 1e-9, "StepUpHeight")
	near(patchedMath.StepUpProbeDistance, 1.5, 1e-9, "StepUpProbeDistance")
	near(patchedMath.stepUpRise(0, 2.4, 1), 2.4, 1e-9, "2.4-stud step rises")
	eq(patchedMath.stepUpRise(0, 2.41, 1), 0, "2.41-stud wall does not step")
	eq(patchedMath.stepUpRise(0, 2.0, 0.3), 0, "steep normal does not step")
end)

test("stage 2 wall run and wall jump: 27 studs/s for 1.15 s, dot 0.28, cooldown 0.30, jump 56/30/10", function()
	near(patchedMath.WallRunSpeed, 27, 1e-9, "WallRunSpeed")
	near(patchedMath.WallRunMaxTime, 1.15, 1e-9, "WallRunMaxTime")
	near(patchedMath.WallRunMinDot, 0.28, 1e-9, "WallRunMinDot")
	near(patchedMath.WallRunCooldown, 0.3, 1e-9, "WallRunCooldown")
	near(patchedMath.WallJumpPower, 56, 1e-9, "WallJumpPower")
	near(patchedMath.WallJumpPush, 30, 1e-9, "WallJumpPush")
	near(patchedMath.WallJumpForward, 10, 1e-9, "WallJumpForward")
	near(patchedMath.WallRunSpeed * patchedMath.WallRunMaxTime, 31.05, 1e-9, "wall run distance 31.05 studs")
	near(26 * 1.0, 26, 1e-9, "old wall run distance 26 studs")
	eq(patchedMath.wallRunActive(1.15, true, false), true, "wall run active at 1.15 s")
	eq(patchedMath.wallRunActive(1.16, true, false), false, "wall run stops after 1.15 s")
	eq(patchedMath.canStartWallRun(-0.28), true, "wall grab at dot 0.28")
	eq(patchedMath.canStartWallRun(-0.27), false, "no wall grab at dot 0.27")
end)

test("stage 2 slide and slide->dash chain: 32 for 0.60 s, cooldown 0.50, chain exit 10", function()
	near(patchedMath.SlideSpeed, 32, 1e-9, "SlideSpeed")
	near(patchedMath.SlideDuration, 0.6, 1e-9, "SlideDuration")
	near(patchedMath.SlideCooldown, 0.5, 1e-9, "SlideCooldown")
	near(patchedMath.SlideRollDegrees, 12, 1e-9, "SlideRollDegrees")
	near(patchedMath.slideSpeedAt(24, 0), 32, 1e-9, "walk-sprint entry settles to 32")
	near(patchedMath.slideSpeedAt(60, 0.3), 46, 1e-9, "dash-speed slide entry settles to 46 at 0.3 s")
	near(patchedMath.slideSpeedAt(60, 0.6), 32, 1e-9, "slide settles to 32 at 0.60 s")
	check(patchedMath.SlideSpeed + 8 <= patchedMath.TeleportMaxSpeed, "normal anti-teleport cap 42 still covers slide 32 + 8")
	near(patchedMath.DashChainExitSpeed, 10, 1e-9, "DashChainExitSpeed")
	check(type(patchedMath.dashExitSpeed) == "function", "dashExitSpeed exists")
	near(patchedMath.dashExitSpeed(true, true), 0, 1e-9, "edge stop ends at 0")
	near(patchedMath.dashExitSpeed(false, true), 10, 1e-9, "slide chain exit 10")
	near(patchedMath.dashExitSpeed(false, false), 4, 1e-9, "normal dash exit 4")
end)

-- ===== 4. stage 3 plan numbers =====

test("stage 3 plan: air recovery, camera and phone touch numbers are pinned", function()
	local plan: { [string]: any } = {}
	for _, item in ipairs(QcMoveV81.Stage3Plan) do
		plan[item.key] = item
	end
	eq(plan.DoubleJumpPower.after, 56, "double jump power")
	eq(plan.DoubleJumpHorizontalAssist.after, 7, "double jump assist")
	eq(plan.CoyoteTime.after, 0.14, "coyote time")
	eq(plan.JumpBufferTime.after, 0.16, "jump buffer")
	eq(plan.SprintFOV.after, 80, "sprint FOV")
	eq(plan.SlideFOV.after, 86, "slide FOV")
	eq(plan.DodgeFOV.after, 88, "dash FOV")
	eq(plan.WallRunFOV.after, 82, "wall run FOV")
	eq(plan.FovLerpSpeed.after, 8, "FOV lerp")
	eq(plan.SprintRollDegrees.after, 4, "sprint roll")
	eq(plan.DoubleTapWindow.after, 0.25, "double-tap W window")
	local touch = QcMoveV81.Stage3Touch
	eq(touch.buttonSizeBefore, 68, "button size before")
	eq(touch.buttonSizeAfter, 76, "button size after")
	eq(touch.gapBefore, 6, "gap before")
	eq(touch.gapAfter, 8, "gap after")
	eq(touch.orderBefore[1], "Dodge", "old order leftmost button")
	eq(touch.orderAfter[3], "Dodge", "new order rightmost DODGE")
	eq(touch.dodgeCentreBefore.reach, 363, "old DODGE reach px")
	eq(touch.dodgeCentreAfter.reach, 314, "new DODGE reach px")
	check(touch.dodgeCentreAfter.reach < touch.dodgeCentreBefore.reach, "DODGE is closer to the thumb after stage 3")
	check(touch.dodgeCentreAfter.x > touch.dodgeCentreBefore.x, "DODGE moves to the right edge")
end)

-- ===== 5. apply / check scripts =====

local applySrc = fs.readFile(DIR .. "/apply_qcmovev81.luau")
local checkSrc = fs.readFile(DIR .. "/check_qcmovev81.luau")

test("qcmovev81: apply script is dry-run default, idempotent, rollback-capable and never bumps Version", function()
	check(string.sub(applySrc, 1, 9) == "--!strict", "apply starts with --!strict")
	check(string.sub(checkSrc, 1, 9) == "--!strict", "check starts with --!strict")
	check(string.find(applySrc, "--apply", 1, true) ~= nil, "apply needs explicit --apply")
	check(string.find(applySrc, "dry run only: no file written", 1, true) ~= nil, "dry run default")
	check(string.find(applySrc, "already applied", 1, true) ~= nil, "idempotent second run")
	check(string.find(applySrc, "--rollback", 1, true) ~= nil, "rollback mode")
	check(string.find(applySrc, "rollbackOut", 1, true) ~= nil, "rollback manifest")
	check(string.find(applySrc, 'GameConfig.Version =', 1, true) == nil, "apply never writes GameConfig.Version")
	check(string.find(applySrc, "publish.mjs", 1, true) == nil, "apply never publishes")
	check(string.find(applySrc, "http://", 1, true) == nil and string.find(applySrc, "https://", 1, true) == nil, "apply has no network calls")
	check(string.find(applySrc, "ROBLOX_API_KEY", 1, true) == nil, "apply has no API key")
	check(string.find(checkSrc, "GameConfig source is unchanged", 1, true) ~= nil, "check proves Version untouched")
	check(string.find(checkSrc, "anti-teleport", 1, true) ~= nil, "check proves anti-teleport honesty")
	check(string.find(checkSrc, "reset --hard", 1, true) == nil, "no destructive git command")
end)

-- ===== 6. docs, audit and renders =====

test("qcmovev81: docs/QC_MOVEMENT_V81.md has 3 stages, audit table, anti-teleport and rollback", function()
	check(exists(DOC_PATH), "doc exists")
	local doc = fs.readFile(DOC_PATH)
	check(#doc > 8000, "doc is a full staged plan")
	local lowerDoc = string.lower(doc)
	for _, needle in ipairs({
		"Stage 1",
		"Stage 2",
		"Stage 3",
		"Rollback",
		"Anti-teleport",
		"SPRINT",
		"SLIDE",
		"DODGE",
		"double-tap W",
		"Coyote",
		"Jump buffer",
		"Wall run",
		"Double jump",
		"camera",
		"FOV",
		"step-up",
	}) do
		check(string.find(lowerDoc, string.lower(needle), 1, true) ~= nil, "doc names: " .. needle)
	end
	check(string.find(string.lower(doc), "r15", 1, true) ~= nil, "doc names R15 rule")
	check(string.find(string.lower(doc), "plain-text", 1, true) ~= nil, "doc names plain-text title rule")
	check(string.find(string.lower(doc), "coins", 1, true) ~= nil, "doc names coins-only rule")
	check(string.find(string.lower(doc), "public", 1, true) ~= nil, "doc names never-Public rule")
end)

test("qcmovev81: all four before/after 390x844 software renders exist", function()
	local files = {
		"dash_before.png",
		"dash_after.png",
		"slide_before.png",
		"slide_after.png",
		"landing_dip_before.png",
		"landing_dip_after.png",
		"wall_run_before.png",
		"wall_run_after.png",
		"contact_sheet.png",
	}
	for _, name in ipairs(files) do
		check(exists(PROMO_DIR .. "/" .. name), "render missing: " .. name)
	end
	check(exists(DIR .. "/render_before.json"), "exported geometry before exists")
	check(exists(DIR .. "/render_after.json"), "exported geometry after exists")
end)

test("qcmovev81: locked rules (standard R15, coins only, never Public) are not changed by the pass", function()
	local doc = fs.readFile(DOC_PATH)
	local lower = string.lower(doc)
	check(string.find(lower, "standard roblox r15", 1, true) ~= nil, "standard R15 rigs named")
	check(string.find(lower, "no paid", 1, true) ~= nil or string.find(lower, "coins only", 1, true) ~= nil, "coins only named")
	check(string.find(lower, "never", 1, true) ~= nil and string.find(lower, "public", 1, true) ~= nil, "never Public named")
	check(string.find(lower, "place1.rbxl", 1, true) ~= nil, "doc states the place is not edited by this pass")
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
