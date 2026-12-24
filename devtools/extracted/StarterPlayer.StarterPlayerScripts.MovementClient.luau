-- MovementClient: sprint, slide, dodge, wall run, wall jump, double jump and coyote time.
-- The touch GUI (SPRINT, SLIDE, DODGE) is shown on touch devices only.
-- Keyboard prompts are not shown on PC.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))
local GuiLayout = require(ReplicatedStorage:WaitForChild("GuiLayout"))
local PlayerAnimLogic = require(ReplicatedStorage:WaitForChild("PlayerAnimLogic"))

-- Sound helpers: audio never breaks movement.
local function sfxWorld(name)
	pcall(function()
		AudioController.playWorld(name)
	end)
end

local function sfxUI(name)
	pcall(function()
		AudioController.playUI(name)
	end)
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local movementGui = playerGui:WaitForChild("MovementGui", 10)
local remotes = ReplicatedStorage:WaitForChild("MovementRemotes")
local dodgeRemote = remotes:WaitForChild("Dodge")

local isTouchDevice = MovementMath.useTouchControls(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)

local character = nil
local humanoid = nil
local hrp = nil

local currentFov = MovementMath.BaseFOV
local cameraRoll = 0
local targetRoll = 0

local grounded = true
local wasGrounded = true
local lastGroundedTime = os.clock()
local airborneStart = 0
local airJumpsUsed = 0
local baseSpeed = GameConfig.WalkSpeed

local shiftHeld = false
local sprintToggled = false
local lastTapW = nil
local sprintActive = false
local lastSprinting = false
local footstepAccum = 0

local sliding = false
local slideStart = 0
local slideEndTime = 0
local slideDir = Vector3.zero
local nextSlideTime = 0

local dodging = false
local dodgeStart = 0
local dodgeEndTime = 0
local dodgeDir = Vector3.zero
local dodgeBaseYaw = 0
local nextDodgeTime = 0
local nextAfterimageTime = 0

local wallRunning = false
local wallRunStart = 0
local wallRunNormal = Vector3.zero
local wallRunDir = Vector3.zero
local nextWallRunTime = 0

-- Player movement animation state. Only our own Action tracks are stopped; stock clips and
-- HatchServer's pull/carry tracks are left alone so the default set resumes on stop.
local transientAnim = nil
local transientAnimUntil = 0
local playerAnim = { humanoid = nil, animator = nil, tracks = {}, currentClip = nil, slowMode = nil }

local function isAlive()
	return humanoid ~= nil and hrp ~= nil and character ~= nil and humanoid.Health > 0
end

local function currentBaseSpeed()
	local attr = player:GetAttribute("BaseWalkSpeed")
	if type(attr) == "number" and attr > 0 then
		return attr
	end
	return GameConfig.WalkSpeed
end

-- ===== Visual helpers =====

local function playLandingDip()
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	humanoid.CameraOffset = Vector3.zero
	local downTime = MovementMath.LandingDipTime * 0.4
	local upTime = MovementMath.LandingDipTime * 0.6
	local down = TweenService:Create(
		humanoid,
		TweenInfo.new(downTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CameraOffset = Vector3.new(0, -MovementMath.LandingDip, 0) }
	)
	local up = TweenService:Create(
		humanoid,
		TweenInfo.new(upTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CameraOffset = Vector3.zero }
	)
	down.Completed:Connect(function()
		if humanoid and humanoid.Parent and humanoid.Health > 0 then
			up:Play()
		end
	end)
	down:Play()
end

local function spawnAfterimage()
	if not hrp or not hrp.Parent then
		return
	end
	local image = Instance.new("Part")
	image.Name = "DodgeAfterimage"
	image.Anchored = true
	image.CanCollide = false
	image.CanQuery = false
	image.CanTouch = false
	image.CastShadow = false
	image.Massless = true
	image.Material = Enum.Material.Neon
	image.Color = Color3.fromRGB(90, 220, 255)
	image.Size = Vector3.new(2.2, 2.4, 1.2)
	image.Transparency = 0.35
	image.CFrame = hrp.CFrame
	image.Parent = Workspace
	local tween = TweenService:Create(
		image,
		TweenInfo.new(MovementMath.AfterimageLifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	)
	tween.Completed:Connect(function()
		image:Destroy()
	end)
	tween:Play()
end

-- ===== Player movement animation =====

local function stopPlayerAnim(fade)
	if playerAnim.currentClip == nil then
		return
	end
	local entry = playerAnim.tracks[playerAnim.currentClip]
	if entry then
		pcall(function()
			if entry.track.IsPlaying then
				entry.track:Stop(fade or 0.1)
			end
		end)
	end
	playerAnim.currentClip = nil
end

local function clearPlayerAnim()
	for _, entry in pairs(playerAnim.tracks) do
		pcall(function()
			if entry.track.IsPlaying then
				entry.track:Stop(0)
			end
		end)
		pcall(function()
			entry.anim:Destroy()
		end)
	end
	playerAnim.tracks = {}
	playerAnim.currentClip = nil
	playerAnim.humanoid = nil
	playerAnim.animator = nil
	playerAnim.slowMode = nil
end

-- SLOW MODE keeps only the run clip: drop every other movement track.
local function dropNonRunTracks()
	for name, entry in pairs(playerAnim.tracks) do
		local clip = PlayerAnimLogic.Clips[name]
		if clip and clip.slowMode ~= true then
			if playerAnim.currentClip == name then
				pcall(function()
					if entry.track.IsPlaying then
						entry.track:Stop(0.1)
					end
				end)
				playerAnim.currentClip = nil
			end
			pcall(function()
				entry.track:Stop(0)
				entry.anim:Destroy()
			end)
			playerAnim.tracks[name] = nil
		end
	end
end

local function ensurePlayerAnimator(hum)
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	if playerAnim.humanoid ~= hum or playerAnim.animator ~= animator then
		if playerAnim.humanoid ~= nil then
			clearPlayerAnim()
		end
		playerAnim.humanoid = hum
		playerAnim.animator = animator
		playerAnim.slowMode = nil
	end
	return animator
end

local function getPlayerAnimTrack(hum, clipInfo)
	local existing = playerAnim.tracks[clipInfo.name]
	if existing then
		return existing.track
	end
	local animator = ensurePlayerAnimator(hum)
	local anim = Instance.new("Animation")
	anim.Name = "PlayerAnim_" .. clipInfo.name
	anim.AnimationId = clipInfo.assetId
	anim.Parent = animator
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if not ok or not track then
		anim:Destroy()
		return nil
	end
	track.Looped = clipInfo.loop == true
	track.Priority = Enum.AnimationPriority.Action
	playerAnim.tracks[clipInfo.name] = { track = track, anim = anim, assetId = clipInfo.assetId }
	return track
end

local function syncPlayerAnim(hum, animState, slowMode)
	if not hum then
		return
	end
	if playerAnim.slowMode ~= slowMode then
		playerAnim.slowMode = slowMode
		if slowMode then
			dropNonRunTracks()
		end
	end
	local desired = PlayerAnimLogic.clipFor(animState, slowMode)
	if not desired then
		if playerAnim.currentClip ~= nil then
			stopPlayerAnim(0.1)
		end
		return
	end
	-- Each state plays one clip; the same clip is never requested twice in a row.
	if not PlayerAnimLogic.shouldPlay(playerAnim.currentClip, desired) then
		return
	end
	if playerAnim.currentClip ~= nil then
		stopPlayerAnim(0.1)
	end
	local track = getPlayerAnimTrack(hum, desired)
	if not track then
		return
	end
	track.Looped = desired.loop == true
	local speed = 1
	if not desired.stock and type(desired.naturalSpeed) == "number" and desired.naturalSpeed > 0 then
		local groundSpeed = if animState == "wallrun" then MovementMath.WallRunSpeed else hum.WalkSpeed
		speed = math.clamp(groundSpeed / desired.naturalSpeed, 0.4, 3.5)
	end
	local fade = if desired.loop then 0.12 else 0.06
	pcall(function()
		track:Play(fade, 1, speed)
	end)
	playerAnim.currentClip = desired.name
end

-- ===== Movement actions =====

local function trySlide()
	if not isAlive() then
		return
	end
	local now = os.clock()
	if dodging or sliding or not grounded then
		return
	end
	if not MovementMath.slideReady(nextSlideTime, now) then
		return
	end
	local dir = humanoid.MoveDirection
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.1 then
		local v = hrp.AssemblyLinearVelocity
		dir = Vector3.new(v.X, 0, v.Z)
	end
	if dir.Magnitude < 0.1 then
		local look = hrp.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	if dir.Magnitude < 0.01 then
		return
	end
	slideDir = dir.Unit
	sliding = true
	transientAnim = nil
	slideStart = now
	slideEndTime = now + MovementMath.SlideDuration
	nextSlideTime = MovementMath.slideCooldownEnd(now)
end

local function tryDodge()
	if not isAlive() then
		return
	end
	local now = os.clock()
	if dodging or not MovementMath.dodgeReady(nextDodgeTime, now) then
		return
	end
	local dir = humanoid.MoveDirection
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.1 then
		local look = hrp.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	if dir.Magnitude < 0.01 then
		return
	end
	dodgeDir = dir.Unit
	dodging = true
	transientAnim = nil
	sliding = false
	dodgeStart = now
	dodgeEndTime = MovementMath.dodgeEndTime(now)
	nextDodgeTime = MovementMath.dodgeCooldownEnd(now)
	nextAfterimageTime = now
	local _, yaw, _ = hrp.CFrame:ToOrientation()
	dodgeBaseYaw = yaw
	dodgeRemote:FireServer()
end

local function onWPressed()
	local now = os.clock()
	local toggled, clearTap = MovementMath.nextSprintState(sprintToggled, lastTapW, now)
	sprintToggled = toggled
	if clearTap then
		lastTapW = nil
	else
		lastTapW = now
	end
end

local function onJumpRequest()
	if not isAlive() then
		return
	end
	local now = os.clock()
	if sliding then
		sliding = false
	end
	if wallRunning then
		wallRunning = false
		nextWallRunTime = now + MovementMath.WallRunCooldown
		airJumpsUsed = 0
		hrp.AssemblyLinearVelocity = wallRunNormal * MovementMath.WallJumpPush
			+ Vector3.new(0, MovementMath.WallJumpPower, 0)
			+ wallRunDir * MovementMath.WallJumpForward
		return
	end
	if grounded then
		-- Roblox handles the normal ground jump. Consume coyote time so it cannot double up.
		lastGroundedTime = -1e9
		return
	end
	if MovementMath.coyoteAvailable(lastGroundedTime, now) then
		lastGroundedTime = -1e9
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(v.X, MovementMath.JumpPower, v.Z)
		return
	end
	if MovementMath.airJumpsLeft(airJumpsUsed, MovementMath.MaxAirJumps) > 0 then
		airJumpsUsed += 1
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(v.X, MovementMath.DoubleJumpPower, v.Z)
		transientAnim = "double_jump"
		transientAnimUntil = now + (PlayerAnimLogic.clipLength("doublejump") or 0.4)
	end
end

-- ===== Wall detection =====

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.IgnoreWater = true

local function findWall(flatMove)
	if not character or not hrp then
		return nil, nil
	end
	if flatMove.Magnitude < 0.01 then
		return nil, nil
	end
	raycastParams.FilterDescendantsInstances = { character }
	local base = flatMove.Unit
	local right = Vector3.new(-base.Z, 0, base.X)
	local dirs = {
		base,
		base + right * 0.8,
		base - right * 0.8,
		right,
		-right,
	}
	local origin = hrp.Position
	local bestNormal = nil
	local bestScore = -math.huge
	for _, dir in ipairs(dirs) do
		local unit = dir.Unit
		local result = Workspace:Raycast(origin, unit * MovementMath.WallRunDetectDistance, raycastParams)
		if result and math.abs(result.Normal.Y) < 0.35 then
			local normal = Vector3.new(result.Normal.X, 0, result.Normal.Z)
			if normal.Magnitude > 0.01 then
				normal = normal.Unit
				local into = flatMove.X * normal.X + flatMove.Z * normal.Z
				if MovementMath.canStartWallRun(into) then
					local score = -into - result.Distance * 0.1
					if score > bestScore then
						bestScore = score
						bestNormal = normal
					end
				end
			end
		end
	end
	return bestNormal ~= nil, bestNormal
end

local function wallStillThere()
	if not character or not hrp or wallRunNormal.Magnitude < 0.01 then
		return false
	end
	raycastParams.FilterDescendantsInstances = { character }
	local result = Workspace:Raycast(
		hrp.Position,
		-wallRunNormal * (MovementMath.WallRunDetectDistance + 0.6),
		raycastParams
	)
	return result ~= nil
end

-- Movement attributes are written only when they change (no per-frame :SetAttribute).
local lastAttrs = { Sprinting = false, Sliding = false, WallRunning = false, WallSide = 0, Dashing = false }
local function setMovementAttr(part, name, value)
	if lastAttrs[name] ~= value then
		lastAttrs[name] = value
		part:SetAttribute(name, value)
	end
end

-- ===== Main step =====

local function stepCharacter(dt)
	if not isAlive() then
		return
	end
	local now = os.clock()
	local hum = humanoid
	local root = hrp
	local md = hum.MoveDirection
	local flatMove = Vector3.new(md.X, 0, md.Z)
	local isGrounded = hum.FloorMaterial ~= Enum.Material.Air

	if isGrounded then
		if not wasGrounded then
			airJumpsUsed = 0
			if now - airborneStart > 0.12 then
				playLandingDip()
				sfxWorld("land")
				transientAnim = "land"
				transientAnimUntil = now + (PlayerAnimLogic.clipLength("land") or 0.4)
			end
		end
		lastGroundedTime = now
	elseif wasGrounded then
		airborneStart = now
		lastGroundedTime = now
	end
	wasGrounded = isGrounded
	grounded = isGrounded

	baseSpeed = currentBaseSpeed()
	-- SLOW MODE is a graphics-only toggle; keep the server base walk speed unchanged.
	local slowMode = player:GetAttribute("SlowMode") == true
	local moveSpeed = MovementMath.slowModeSpeed(baseSpeed, slowMode)

	if sprintToggled and flatMove.Magnitude < 0.1 then
		sprintToggled = false
	end

	local state = "normal"
	local wallSideValue = 0
	targetRoll = 0

	if dodging then
		state = "dodge"
		if now >= dodgeEndTime then
			dodging = false
			local pos = root.Position
			root.CFrame = CFrame.lookAt(pos, pos + dodgeDir)
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(dodgeDir.X * moveSpeed, v.Y, dodgeDir.Z * moveSpeed)
		else
			local k = math.clamp((now - dodgeStart) / MovementMath.DodgeDuration, 0, 1)
			local spin = math.rad(MovementMath.DodgeSpinDegrees) * k
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, dodgeBaseYaw + spin, 0)
			root.AssemblyLinearVelocity = Vector3.new(
				dodgeDir.X * MovementMath.dodgeSpeed(),
				0,
				dodgeDir.Z * MovementMath.dodgeSpeed()
			)
			targetRoll = MovementMath.DodgeRollDegrees * math.sin(k * math.pi)
			if now >= nextAfterimageTime then
				nextAfterimageTime = now + MovementMath.AfterimageInterval
				spawnAfterimage()
			end
		end
	elseif sliding then
		state = "slide"
		if now >= slideEndTime or not isGrounded or flatMove.Magnitude < 0.05 then
			sliding = false
			hum.WalkSpeed = moveSpeed
		else
			local k = math.clamp((now - slideStart) / MovementMath.SlideDuration, 0, 1)
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(slideDir.X * MovementMath.SlideSpeed, v.Y, slideDir.Z * MovementMath.SlideSpeed)
			targetRoll = -MovementMath.SlideRollDegrees * math.sin(k * math.pi)
			hum.WalkSpeed = moveSpeed
		end
	elseif wallRunning then
		state = "wallrun"
		local elapsed = now - wallRunStart
		local intoDot = flatMove.X * wallRunNormal.X + flatMove.Z * wallRunNormal.Z
		local released = flatMove.Magnitude < 0.1 or intoDot > -0.05
		if not MovementMath.wallRunActive(elapsed, wallStillThere(), released) or isGrounded then
			wallRunning = false
			nextWallRunTime = now + MovementMath.WallRunCooldown
		else
			root.AssemblyLinearVelocity = Vector3.new(
				wallRunDir.X * MovementMath.WallRunSpeed,
				MovementMath.WallRunUpwardSpeed,
				wallRunDir.Z * MovementMath.WallRunSpeed
			)
			local side = wallRunNormal.X * wallRunDir.Z - wallRunNormal.Z * wallRunDir.X
			wallSideValue = (side >= 0) and 1 or -1
			targetRoll = (side >= 0) and 9 or -9
		end
	else
		if not isGrounded and flatMove.Magnitude > 0.2 and now >= nextWallRunTime then
			local hit, normal = findWall(flatMove)
			if hit and normal then
				local tangent = flatMove - normal * flatMove:Dot(normal)
				if tangent.Magnitude < 0.1 then
					local v = root.AssemblyLinearVelocity
					local flatV = Vector3.new(v.X, 0, v.Z)
					tangent = flatV - normal * flatV:Dot(normal)
				end
				if tangent.Magnitude >= 0.1 then
					wallRunning = true
					wallRunStart = now
					wallRunNormal = normal
					wallRunDir = tangent.Unit
					root.AssemblyLinearVelocity = Vector3.new(
						wallRunDir.X * MovementMath.WallRunSpeed,
						MovementMath.WallRunUpwardSpeed,
						wallRunDir.Z * MovementMath.WallRunSpeed
					)
					state = "wallrun"
					local startSide = normal.X * wallRunDir.Z - normal.Z * wallRunDir.X
					wallSideValue = (startSide >= 0) and 1 or -1
				end
			end
		end
		if wallRunning then
			sprintActive = false
		else
			sprintActive = (sprintToggled or shiftHeld) and flatMove.Magnitude > 0.1 and not dodging and not sliding
			if sprintActive then
				hum.WalkSpeed = MovementMath.sprintSpeed(moveSpeed)
				state = "sprint"
			else
				hum.WalkSpeed = moveSpeed
			end
		end
	end

	if state ~= "sprint" then
		sprintActive = false
	end

	local sprinting = state == "sprint"
	if sprinting and not lastSprinting then
		sfxWorld("whoosh")
	end
	lastSprinting = sprinting

	-- Animation state is separate from the movement/camera state: landing recovery and the
	-- double jump play over sprint without touching speed, roll, FOV or the movement state.
	local animState = state
	if state == "normal" or state == "sprint" then
		if transientAnim ~= nil and now < transientAnimUntil then
			animState = transientAnim
		elseif transientAnim ~= nil then
			transientAnim = nil
		end
	else
		transientAnim = nil
	end
	syncPlayerAnim(hum, animState, slowMode)

	-- Footsteps on a ground-speed interval while walking or running (not while sliding, dodging or wall running).
	local stepMoving = flatMove.Magnitude > 0.1 and state ~= "slide" and state ~= "dodge" and state ~= "wallrun"
	local nextAccum, stepNow = AudioLogic.nextFootstep(footstepAccum, dt, hum.WalkSpeed, stepMoving, isGrounded)
	footstepAccum = nextAccum
	if stepNow then
		sfxWorld("footstep")
	end

	-- Movement state attributes for the MovementVfx layer (read on the root part).
	setMovementAttr(root, "Sprinting", sprinting)
	setMovementAttr(root, "Sliding", state == "slide")
	setMovementAttr(root, "WallRunning", state == "wallrun")
	setMovementAttr(root, "WallSide", wallSideValue)
	setMovementAttr(root, "Dashing", state == "dodge")

	cameraRoll += (targetRoll - cameraRoll) * math.min(1, dt * 14)
	currentFov = MovementMath.approachFov(currentFov, MovementMath.fovTarget(state), dt)
end

-- ===== Touch GUI =====

local sprintButton = nil
local slideButton = nil
local dodgeButton = nil

local function paintButton(button, active, activeColor)
	if not button then
		return
	end
	-- GUI polish: navy glass idle, coloured glass when active
	button.BackgroundColor3 = active and activeColor or Color3.fromRGB(10, 25, 50)
	local buttonGrad = button:FindFirstChild("Gradient")
	if buttonGrad and buttonGrad:IsA("UIGradient") then
		local top = if active then activeColor else Color3.fromRGB(24, 52, 96)
		buttonGrad.Color = ColorSequence.new(top, Color3.fromRGB(6, 20, 42))
	end
end

local lastButtonKey = nil
local function refreshButtons()
	if not isTouchDevice or not movementGui then
		return
	end
	local key = tostring(sprintActive) .. "|" .. tostring(sliding) .. "|" .. tostring(dodging)
	if key == lastButtonKey then
		return
	end
	lastButtonKey = key
	paintButton(sprintButton, sprintActive, Color3.fromRGB(60, 170, 110))
	paintButton(slideButton, sliding, Color3.fromRGB(60, 130, 220))
	paintButton(dodgeButton, dodging, Color3.fromRGB(210, 95, 60))
end

if movementGui then
	movementGui.Enabled = isTouchDevice
	for _, name in ipairs(MovementMath.RemovedButtons) do
		local old = movementGui:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	sprintButton = movementGui:FindFirstChild("SprintButton")
	slideButton = movementGui:FindFirstChild("SlideButton")
	dodgeButton = movementGui:FindFirstChild("DodgeButton")
	if sprintButton then
		sprintButton.Activated:Connect(function()
			sfxUI("ui_click")
			sprintToggled = not sprintToggled
			lastTapW = nil
		end)
	end
	if slideButton then
		slideButton.Activated:Connect(function()
			sfxUI("ui_click")
			trySlide()
		end)
	end
	if dodgeButton then
		dodgeButton.Activated:Connect(function()
			sfxUI("ui_click")
			tryDodge()
		end)
	end
	-- Phone layout: on small landscape phones the movement row moves below PULL/TRAIN so it stays
	-- clear of the Roblox top bar and the jump button. Runs at startup and on viewport change.
	local function layoutMovementButtons()
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(390, 844)
		local rects = GuiLayout.rawControlRects(vp.X, vp.Y)
		local function place(button, rect)
			if not button then
				return
			end
			button.AnchorPoint = Vector2.new(1, 1)
			button.Position = UDim2.fromOffset(rect.x + rect.w, rect.y + rect.h)
			button.Size = UDim2.fromOffset(rect.w, rect.h)
		end
		place(sprintButton, rects.sprint)
		place(slideButton, rects.slide)
		place(dodgeButton, rects.dodge)
	end
	layoutMovementButtons()
	task.spawn(function()
		local cam = Workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(layoutMovementButtons)
		end
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			local cam2 = Workspace.CurrentCamera
			if cam2 then
				cam2:GetPropertyChangedSignal("ViewportSize"):Connect(layoutMovementButtons)
			end
			layoutMovementButtons()
		end)
	end)
end

-- ===== Input =====

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	local keyName = input.KeyCode.Name
	if MovementMath.isSlideKey(keyName) then
		trySlide()
	elseif MovementMath.isDodgeKey(keyName) then
		tryDodge()
	elseif keyName == MovementMath.SprintToggleKey then
		onWPressed()
	elseif keyName == "S" then
		sprintToggled = false
		lastTapW = nil
	elseif MovementMath.isSprintHoldKey(keyName) then
		shiftHeld = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if MovementMath.isSprintHoldKey(input.KeyCode.Name) then
		shiftHeld = false
	end
end)

UserInputService.JumpRequest:Connect(onJumpRequest)

-- ===== Character lifecycle =====

local function onCharacterAdded(newCharacter)
	character = newCharacter
	clearPlayerAnim()
	transientAnim = nil
	transientAnimUntil = 0
	humanoid = newCharacter:WaitForChild("Humanoid")
	hrp = newCharacter:WaitForChild("HumanoidRootPart")
	grounded = true
	wasGrounded = true
	lastGroundedTime = os.clock()
	airborneStart = 0
	airJumpsUsed = 0
	shiftHeld = false
	sprintToggled = false
	lastTapW = nil
	sprintActive = false
	lastSprinting = false
	footstepAccum = 0
	sliding = false
	nextSlideTime = 0
	dodging = false
	nextDodgeTime = 0
	wallRunning = false
	nextWallRunTime = 0
	cameraRoll = 0
	targetRoll = 0
	currentFov = MovementMath.BaseFOV
	baseSpeed = currentBaseSpeed()
	hrp:SetAttribute("Sprinting", false)
	hrp:SetAttribute("Sliding", false)
	hrp:SetAttribute("WallRunning", false)
	hrp:SetAttribute("WallSide", 0)
	hrp:SetAttribute("Dashing", false)
	lastAttrs.Sprinting = false
	lastAttrs.Sliding = false
	lastAttrs.WallRunning = false
	lastAttrs.WallSide = 0
	lastAttrs.Dashing = false
	humanoid.Died:Connect(function()
		clearPlayerAnim()
		transientAnim = nil
		transientAnimUntil = 0
		sliding = false
		dodging = false
		wallRunning = false
		sprintToggled = false
		shiftHeld = false
		sprintActive = false
		lastSprinting = false
		footstepAccum = 0
	end)
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end

RunService.Heartbeat:Connect(function(dt)
	stepCharacter(dt)
	refreshButtons()
end)

RunService:BindToRenderStep("MovementCamera", Enum.RenderPriority.Camera.Value + 1, function()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if math.abs(cameraRoll) > 0.05 then
		cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, math.rad(cameraRoll))
	end
	if math.abs(cam.FieldOfView - currentFov) > 0.01 then
		cam.FieldOfView = currentFov
	end
end)
