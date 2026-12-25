-- MovementMath: pure numbers and helpers for the player movement system.
-- No Roblox globals, so the Lune tests can load it directly.

local MovementMath = {}

local TIME_EPSILON = 1e-9

-- Sprint (hold Shift or double-tap W to toggle)
MovementMath.BaseWalkSpeed = 16
MovementMath.SprintMultiplier = 1.5
MovementMath.DoubleTapWindow = 0.28

-- Ground and air acceleration (0.79.0). Speeds change over time instead of snapping.
MovementMath.GroundAcceleration = 52
MovementMath.GroundFriction = 40
MovementMath.AirAcceleration = 24
MovementMath.AirDrag = 4

-- Slide (Left Ctrl or C)
MovementMath.SlideSpeed = 32
MovementMath.SlideDuration = 0.6
MovementMath.SlideCooldown = 0.5
MovementMath.SlideRollDegrees = 12

-- Dodge dash (Q or touch DODGE button). 0.79.0 owner decision: 50 studs over 0.50 s.
-- Launch 140 studs/s for 0.10 s (14 studs) + cruise 108 for 0.25 s (27 studs) +
-- slide-out 108 -> 12 over 0.15 s (9 studs) = 50 studs in 0.50 s (average 100 studs/s).
MovementMath.DodgeDistance = 60
MovementMath.DodgeDuration = 0.6
MovementMath.DodgeCooldown = 1.35
MovementMath.DodgeIFrames = 0.3
MovementMath.DodgeRollDegrees = 18
MovementMath.DodgeSpinDegrees = 360
MovementMath.DashLaunchTime = 0.1
MovementMath.DashLaunchSpeed = 132
MovementMath.DashCruiseTime = 0.3
MovementMath.DashCruiseSpeed = 116
MovementMath.DashSlideOutTime = 0.2
MovementMath.DashSlideOutEndSpeed = 4
MovementMath.DashChainExitSpeed = 10
MovementMath.DashAirUses = 1
MovementMath.AfterimageCount = 5
MovementMath.AfterimageLifetime = 0.28
MovementMath.AfterimageInterval = 0.045

-- Jump, double jump, coyote time and jump buffering
MovementMath.JumpPower = 50
MovementMath.DoubleJumpPower = 55
MovementMath.DoubleJumpHorizontalAssist = 5
MovementMath.MaxAirJumps = 1
MovementMath.CoyoteTime = 0.12
MovementMath.JumpBufferTime = 0.14

-- Step-up over curbs and rubble (about 2 studs)
MovementMath.StepUpHeight = 2.4
MovementMath.StepUpProbeDistance = 1.5

-- Wall run and wall jump
MovementMath.WallRunSpeed = 27
MovementMath.WallRunMaxTime = 1.15
MovementMath.WallRunDetectDistance = 2.4
MovementMath.WallRunMinDot = 0.28
MovementMath.WallRunUpwardSpeed = 2
MovementMath.WallRunCooldown = 0.3
MovementMath.WallJumpPower = 56
MovementMath.WallJumpPush = 30
MovementMath.WallJumpForward = 10

-- SLOW MODE is a graphics-only toggle (0.33.0). It never scales walk speed.

-- Camera
MovementMath.BaseFOV = 70
MovementMath.SprintFOV = 78
MovementMath.SlideFOV = 84
MovementMath.DodgeFOV = 92
MovementMath.WallRunFOV = 80
MovementMath.FovLerpSpeed = 10
MovementMath.SprintRollDegrees = 3
MovementMath.LandingDip = 1.15
MovementMath.LandingDipTime = 0.24
MovementMath.LandingSpeedKeep = 0.82

-- Controls. Keyboard prompts are never shown on PC; these names drive input only.
MovementMath.SlideKeys = { "LeftControl", "C" }
MovementMath.DodgeKey = "Q"
MovementMath.SprintToggleKey = "W"
MovementMath.SprintHoldKeys = { "LeftShift", "RightShift" }

-- Touch GUI buttons. There is no JUMP button: Roblox has its own jump button.
MovementMath.TouchButtons = { "SprintButton", "SlideButton", "DodgeButton" }
MovementMath.RemovedButtons = { "JumpButton", "Jump" }

-- ===== Sprint =====

function MovementMath.sprintSpeed(baseSpeed)
	return baseSpeed * MovementMath.SprintMultiplier
end

-- Walk speed with SLOW MODE on or off. The toggle only lowers graphics, so the speed is the same.
function MovementMath.slowModeSpeed(baseSpeed, _slowEnabled)
	local base = tonumber(baseSpeed) or 0
	if base <= 0 then
		return 0
	end
	return base
end

function MovementMath.canDoubleTap(lastTapTime, now)
	if type(lastTapTime) ~= "number" then
		return false
	end
	local dt = now - lastTapTime
	return dt >= 0 and dt <= MovementMath.DoubleTapWindow + TIME_EPSILON
end

-- Returns the next toggled sprint state and whether the tap memory must be cleared.
function MovementMath.nextSprintState(isSprinting, lastTapTime, now)
	if isSprinting then
		return false, true
	end
	if MovementMath.canDoubleTap(lastTapTime, now) then
		return true, true
	end
	return false, false
end

-- ===== Acceleration and friction =====

-- One ground step toward a target speed. Acceleration ramps up; friction slows momentum down.
function MovementMath.stepGroundSpeed(currentSpeed, targetSpeed, dt)
	local current = tonumber(currentSpeed) or 0
	local target = tonumber(targetSpeed) or 0
	local step = tonumber(dt) or 0
	if step <= 0 or current ~= current or target ~= target or step ~= step then
		return math.max(0, current)
	end
	current = math.max(0, current)
	target = math.max(0, target)
	if current < target then
		return math.min(target, current + MovementMath.GroundAcceleration * step)
	end
	return math.max(target, current - MovementMath.GroundFriction * step)
end

-- One air step: input accelerates toward the wish direction at AirAcceleration; no input drags
-- at AirDrag, so jump and landing momentum carries through instead of resetting to walk speed.
function MovementMath.stepAirVelocity(vx, vz, wishX, wishZ, targetSpeed, dt)
	local x = tonumber(vx) or 0
	local z = tonumber(vz) or 0
	local wx = tonumber(wishX) or 0
	local wz = tonumber(wishZ) or 0
	local step = tonumber(dt) or 0
	local speed = math.max(0, tonumber(targetSpeed) or 0)
	if step <= 0 or x ~= x or z ~= z or wx ~= wx or wz ~= wz or step ~= step then
		return x, z
	end
	local wishMag = math.sqrt(wx * wx + wz * wz)
	if wishMag > 0.01 then
		wx /= wishMag
		wz /= wishMag
		local dvx = wx * speed - x
		local dvz = wz * speed - z
		local dist = math.sqrt(dvx * dvx + dvz * dvz)
		local maxStep = MovementMath.AirAcceleration * step
		if dist > maxStep then
			if dist > 0 then
				local scale = maxStep / dist
				dvx *= scale
				dvz *= scale
			end
		end
		x += dvx
		z += dvz
	else
		local mag = math.sqrt(x * x + z * z)
		local drop = MovementMath.AirDrag * step
		if mag <= drop then
			return 0, 0
		end
		local scale = (mag - drop) / mag
		x *= scale
		z *= scale
	end
	return x, z
end

-- A double jump nudges the horizontal velocity toward the input direction without erasing momentum.
function MovementMath.doubleJumpVelocity(vx, vz, wishX, wishZ, assist)
	local x = tonumber(vx) or 0
	local z = tonumber(vz) or 0
	local wx = tonumber(wishX) or 0
	local wz = tonumber(wishZ) or 0
	local push = math.max(0, tonumber(assist) or MovementMath.DoubleJumpHorizontalAssist)
	local mag = math.sqrt(wx * wx + wz * wz)
	if mag > 0.01 then
		x += (wx / mag) * push
		z += (wz / mag) * push
	end
	return x, z
end

-- Forward step-up rise from a look-ahead floor hit. Returns 0 for a wall, a drop or a normal step.
function MovementMath.stepUpRise(currentGroundY, aheadFloorY, floorNormalY)
	local ground = tonumber(currentGroundY)
	local ahead = tonumber(aheadFloorY)
	local normal = tonumber(floorNormalY) or 0
	if ground == nil or ahead == nil or ground ~= ground or ahead ~= ahead then
		return 0
	end
	if normal < 0.6 then
		return 0
	end
	local rise = ahead - ground
	if rise > 0.05 and rise <= MovementMath.StepUpHeight + TIME_EPSILON then
		return rise
	end
	return 0
end

-- ===== Slide =====

function MovementMath.slideReady(nextSlideTime, now)
	return now >= (nextSlideTime or 0)
end

function MovementMath.slideCooldownEnd(now)
	return now + MovementMath.SlideCooldown
end

-- A slide carries its entry momentum and settles to SlideSpeed over the slide window.
function MovementMath.slideSpeedAt(entrySpeed, elapsed)
	local entry = tonumber(entrySpeed) or 0
	if entry ~= entry then
		entry = 0
	end
	local start = math.max(MovementMath.SlideSpeed, entry)
	local t = math.clamp((tonumber(elapsed) or 0) / MovementMath.SlideDuration, 0, 1)
	return start + (MovementMath.SlideSpeed - start) * t
end

-- ===== Dodge =====

-- Speed at a point in the dash window: launch burst, cruise, then a short slide-out.
function MovementMath.dashSpeedAt(elapsed)
	local t = tonumber(elapsed) or 0
	if t <= 0 then
		return MovementMath.DashLaunchSpeed
	end
	if t < MovementMath.DashLaunchTime then
		return MovementMath.DashLaunchSpeed
	end
	local cruiseEnd = MovementMath.DashLaunchTime + MovementMath.DashCruiseTime
	if t < cruiseEnd then
		return MovementMath.DashCruiseSpeed
	end
	if t < MovementMath.DodgeDuration then
		local k = (t - cruiseEnd) / MovementMath.DashSlideOutTime
		return MovementMath.DashCruiseSpeed + (MovementMath.DashSlideOutEndSpeed - MovementMath.DashCruiseSpeed) * k
	end
	return MovementMath.DashSlideOutEndSpeed
end

-- Exact distance under dashSpeedAt from 0 to DodgeDuration (50 studs).
function MovementMath.dashDistance()
	local launch = MovementMath.DashLaunchSpeed * MovementMath.DashLaunchTime
	local cruise = MovementMath.DashCruiseSpeed * MovementMath.DashCruiseTime
	local slideOut = (MovementMath.DashCruiseSpeed + MovementMath.DashSlideOutEndSpeed)
		* 0.5
		* MovementMath.DashSlideOutTime
	return launch + cruise + slideOut
end

-- Exit speed after a dash: a dash started out of a slide keeps more momentum.
function MovementMath.dashExitSpeed(edgeStop, fromSlide)
	if edgeStop then
		return 0
	end
	if fromSlide then
		return MovementMath.DashChainExitSpeed
	end
	return MovementMath.DashSlideOutEndSpeed
end

function MovementMath.dodgeSpeed()
	return MovementMath.DodgeDistance / MovementMath.DodgeDuration
end

function MovementMath.dodgeReady(nextDodgeTime, now)
	return now >= (nextDodgeTime or 0)
end

function MovementMath.dodgeCooldownEnd(now)
	return now + MovementMath.DodgeCooldown
end

function MovementMath.dodgeEndTime(now)
	return now + MovementMath.DodgeDuration
end

-- Air dash is allowed once per airtime. A ground dash does not spend that air dash.
function MovementMath.dodgeAirAllowed(isGrounded, airDashUsed)
	return isGrounded == true or airDashUsed ~= true
end

-- A grounded dash ends early if there is no ground ahead, so it cannot run off the map edge.
function MovementMath.dashShouldStopForEdge(startedGrounded, hasGroundAhead)
	return startedGrounded == true and hasGroundAhead ~= true
end

-- True while the dodge i-frames protect the player from the guardian catch.
function MovementMath.isDodgeInvulnerable(dodgeStartTime, now)
	if type(dodgeStartTime) ~= "number" then
		return false
	end
	local dt = now - dodgeStartTime
	return dt >= 0 and dt <= MovementMath.DodgeIFrames + TIME_EPSILON
end

-- The guardian can catch only inside the catch radius and never during dodge i-frames.
function MovementMath.canGuardianCatch(distance, catchRadius, invulnerable)
	if invulnerable then
		return false
	end
	return type(distance) == "number" and distance <= catchRadius
end

-- ===== Air movement =====

function MovementMath.coyoteAvailable(lastGroundedTime, now)
	if type(lastGroundedTime) ~= "number" then
		return false
	end
	local dt = now - lastGroundedTime
	return dt >= 0 and dt <= MovementMath.CoyoteTime + TIME_EPSILON
end

-- A jump pressed just before landing fires on the landing frame.
function MovementMath.jumpBuffered(lastJumpPressTime, now)
	if type(lastJumpPressTime) ~= "number" then
		return false
	end
	local dt = now - lastJumpPressTime
	return dt >= 0 and dt <= MovementMath.JumpBufferTime + TIME_EPSILON
end

function MovementMath.airJumpsLeft(used, maxJumps)
	maxJumps = maxJumps or MovementMath.MaxAirJumps
	used = used or 0
	return math.max(0, maxJumps - used)
end

-- moveIntoNormalDot is the dot product of the flat move direction and the wall normal.
-- A negative value means the player moves into the wall.
function MovementMath.canStartWallRun(moveIntoNormalDot)
	return moveIntoNormalDot <= -MovementMath.WallRunMinDot
end

function MovementMath.wallRunActive(elapsed, stillOnWall, releasedInput)
	if elapsed > MovementMath.WallRunMaxTime then
		return false
	end
	if not stillOnWall then
		return false
	end
	if releasedInput then
		return false
	end
	return true
end

-- ===== Camera =====

-- Landing camera dip: 0.7x on a small hop, 1.2x on a hard fall (owner decision 0.79.0).
function MovementMath.landingDip(fallSpeed)
	local impact = math.clamp(((tonumber(fallSpeed) or 0) - 6) / 30, 0, 1)
	return MovementMath.LandingDip * (0.75 + 0.55 * impact)
end

function MovementMath.fovTarget(state)
	if state == "dodge" then
		return MovementMath.DodgeFOV
	elseif state == "slide" then
		return MovementMath.SlideFOV
	elseif state == "wallrun" then
		return MovementMath.WallRunFOV
	elseif state == "sprint" then
		return MovementMath.SprintFOV
	end
	return MovementMath.BaseFOV
end

function MovementMath.approachFov(current, target, dt)
	local alpha = math.clamp(dt * MovementMath.FovLerpSpeed, 0, 1)
	return current + (target - current) * alpha
end

-- ===== Device and key helpers =====

-- Touch buttons show on touch devices only. A PC with keyboard and mouse hides the whole GUI.
function MovementMath.useTouchControls(touchEnabled, keyboardEnabled)
	return touchEnabled == true and keyboardEnabled ~= true
end

function MovementMath.isSlideKey(keyName)
	for _, name in ipairs(MovementMath.SlideKeys) do
		if name == keyName then
			return true
		end
	end
	return false
end

function MovementMath.isDodgeKey(keyName)
	return keyName == MovementMath.DodgeKey
end

function MovementMath.isSprintHoldKey(keyName)
	for _, name in ipairs(MovementMath.SprintHoldKeys) do
		if name == keyName then
			return true
		end
	end
	return false
end

-- ===== Server anti-teleport (0.74.0, dash window 0.79.0) =====
-- The server tracks each character's own last trusted position with a movement budget:
-- each second adds TeleportMaxSpeed studs of credit, capped at TeleportLagCreditSeconds.
-- A step inside the budget (credit + slack) is accepted; a step past it is rejected and the
-- caller snaps the character back to the last trusted position.
-- Numbers (owner decision, docs/FAIRPLAY_V74.md and docs/MOVEMENT_V79.md):
--   * TeleportMaxSpeed = SlideSpeed + 8 = 42 studs/s for normal movement.
--   * During the server-stamped dash window only (DodgeIFrameStart + 0.85 s), the dash rate
--     TeleportDashMaxSpeed = DashLaunchSpeed + 10 = 150 studs/s applies. After the window the
--     credit clamps back to the normal 1.5 s cap.
--   * 1.5 s credit absorbs a laggy phone; 6 stud slack covers small jitter; 80 stud vertical.
MovementMath.TeleportMaxSpeed = 42
MovementMath.TeleportDashMaxSpeed = MovementMath.DashLaunchSpeed + 10
MovementMath.TeleportLagCreditSeconds = 1.5
MovementMath.TeleportSlackStuds = 6
MovementMath.TeleportVerticalSlackStuds = 80
MovementMath.TeleportDashWindowSeconds = MovementMath.DodgeDuration + 0.35

local function teleportFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function MovementMath.newTeleportTrack(x: number, y: number, z: number, now: number): any
	return { x = x, y = y, z = z, credit = 0, last = now }
end

-- True during the short window after a server-stamped dodge that allows the dash burst.
function MovementMath.isDashWindow(dodgeStartTime, now): boolean
	if type(dodgeStartTime) ~= "number" or type(now) ~= "number" then
		return false
	end
	local dt = now - dodgeStartTime
	return dt >= 0 and dt <= MovementMath.TeleportDashWindowSeconds + TIME_EPSILON
end

-- Returns true when the move must be rejected (snapped back to track.x/y/z).
-- Mutates track only when the move is accepted. A bad (non-finite) position is always rejected.
-- dashActive is optional; only the server-stamped dash window sets it true.
function MovementMath.checkTeleport(
	track: any,
	x: number,
	y: number,
	z: number,
	now: number,
	dashActive: boolean?
): boolean
	if type(track) ~= "table" then
		return false
	end
	if not (teleportFinite(x) and teleportFinite(y) and teleportFinite(z) and teleportFinite(now)) then
		return true
	end
	local dt = now - (track.last or now)
	if dt < 0 then
		dt = 0
	elseif dt > 1 then
		dt = 1
	end
	track.last = now
	local normalCap = MovementMath.TeleportMaxSpeed * MovementMath.TeleportLagCreditSeconds
	local maxSpeed = MovementMath.TeleportMaxSpeed
	local cap = normalCap
	if dashActive == true then
		maxSpeed = MovementMath.TeleportDashMaxSpeed
		cap = MovementMath.TeleportDashMaxSpeed * MovementMath.TeleportDashWindowSeconds
			+ MovementMath.TeleportSlackStuds
	end
	track.credit = math.min((track.credit or 0) + maxSpeed * dt, cap)
	if dashActive ~= true then
		-- The dash allowance never carries past its window into normal movement.
		track.credit = math.min(track.credit, normalCap)
	end
	local dx = x - track.x
	local dy = y - track.y
	local dz = z - track.z
	local horizontal = math.sqrt(dx * dx + dz * dz)
	local horizontalLimit = track.credit + MovementMath.TeleportSlackStuds
	local verticalLimit = track.credit + MovementMath.TeleportVerticalSlackStuds
	if horizontal > horizontalLimit or math.abs(dy) > verticalLimit then
		-- Rejected: keep the trusted position; the caller puts the character back there.
		return true
	end
	track.x = x
	track.y = y
	track.z = z
	track.credit = math.max(0, track.credit - horizontal)
	return false
end

return MovementMath
