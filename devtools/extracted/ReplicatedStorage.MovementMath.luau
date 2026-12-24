-- MovementMath: pure numbers and helpers for the player movement system.
-- No Roblox globals, so the Lune tests can load it directly.

local MovementMath = {}

local TIME_EPSILON = 1e-9

-- Sprint (hold Shift or double-tap W to toggle)
MovementMath.BaseWalkSpeed = 16
MovementMath.SprintMultiplier = 1.5
MovementMath.DoubleTapWindow = 0.28

-- Slide (Left Ctrl or C)
MovementMath.SlideSpeed = 34
MovementMath.SlideDuration = 0.55
MovementMath.SlideCooldown = 0.6
MovementMath.SlideRollDegrees = 10

-- Dodge (Q or touch DODGE button)
MovementMath.DodgeDistance = 7
MovementMath.DodgeDuration = 0.25
MovementMath.DodgeCooldown = 1.2
MovementMath.DodgeIFrames = 0.3
MovementMath.DodgeRollDegrees = 22
MovementMath.DodgeSpinDegrees = 360
MovementMath.AfterimageCount = 5
MovementMath.AfterimageLifetime = 0.28
MovementMath.AfterimageInterval = 0.045

-- Jump, double jump and coyote time
MovementMath.JumpPower = 50
MovementMath.DoubleJumpPower = 55
MovementMath.MaxAirJumps = 1
MovementMath.CoyoteTime = 0.12

-- Wall run and wall jump
MovementMath.WallRunSpeed = 26
MovementMath.WallRunMaxTime = 1.1
MovementMath.WallRunDetectDistance = 2.4
MovementMath.WallRunMinDot = 0.35
MovementMath.WallRunUpwardSpeed = 2
MovementMath.WallRunCooldown = 0.35
MovementMath.WallJumpPower = 54
MovementMath.WallJumpPush = 28
MovementMath.WallJumpForward = 8

-- SLOW MODE is a graphics-only toggle (0.33.0). It never scales walk speed.

-- Camera
MovementMath.BaseFOV = 70
MovementMath.SprintFOV = 78
MovementMath.SlideFOV = 84
MovementMath.DodgeFOV = 86
MovementMath.WallRunFOV = 80
MovementMath.FovLerpSpeed = 10
MovementMath.LandingDip = 0.9
MovementMath.LandingDipTime = 0.18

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

-- ===== Slide =====

function MovementMath.slideReady(nextSlideTime, now)
	return now >= (nextSlideTime or 0)
end

function MovementMath.slideCooldownEnd(now)
	return now + MovementMath.SlideCooldown
end

-- ===== Dodge =====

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

-- ===== Server anti-teleport (0.74.0) =====
-- The server tracks each character's own last trusted position with a movement budget:
-- each second adds TeleportMaxSpeed studs of credit, capped at TeleportLagCreditSeconds.
-- A step inside the budget (credit + slack) is accepted; a step past it is rejected and the
-- caller snaps the character back to the last trusted position.
-- Numbers (owner decision, docs/FAIRPLAY_V74.md): fastest legal horizontal speed is
-- SlideSpeed 34 (sprint 24, dodge 28, wall run 26, wall jump push 28), so 42 leaves an 8 stud/s
-- phone replication margin; 1.5 s credit absorbs a laggy phone (up to ~60 studs at sprint) and
-- still bounds a teleport cheater to about 46 studs/s; the 6 stud slack covers small jitter.
MovementMath.TeleportMaxSpeed = MovementMath.SlideSpeed + 8
MovementMath.TeleportLagCreditSeconds = 1.5
MovementMath.TeleportSlackStuds = 6
MovementMath.TeleportVerticalSlackStuds = 80

local function teleportFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function MovementMath.newTeleportTrack(x: number, y: number, z: number, now: number): any
	return { x = x, y = y, z = z, credit = 0, last = now }
end

-- Returns true when the move must be rejected (snapped back to track.x/y/z).
-- Mutates track only when the move is accepted. A bad (non-finite) position is always rejected.
function MovementMath.checkTeleport(track: any, x: number, y: number, z: number, now: number): boolean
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
	local cap = MovementMath.TeleportMaxSpeed * MovementMath.TeleportLagCreditSeconds
	track.credit = math.min((track.credit or 0) + MovementMath.TeleportMaxSpeed * dt, cap)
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
