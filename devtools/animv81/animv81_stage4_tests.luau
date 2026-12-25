-- animv81_stage4_tests.luau: tests for the ANIM_V81 stage 4 heavy player clips (sprint, slide, dodge,
-- wall run, land, double jump), the player playback speed sync and the dash window. Same harness as
-- stages 1-3. Run from devtools/:  lune run animv81/animv81_stage4_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local BASE = getfenv(0)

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

local Clips = loadModule("animv81/anim_v81_clips.luau", sandbox({}))
local AnimationPlayer = loadModule(
	"animv81/AnimationPlayer.luau",
	sandbox({ Instance = roblox.Instance, CFrame = roblox.CFrame, Enum = roblox.Enum, warn = function() end })
)
local Player = AnimationPlayer.new(Clips)

local passed, failed = 0, 0
local failures = {}

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function check(cond, label)
	if not cond then
		error(label, 2)
	end
end

local function near(actual, expected, tol, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%s: expected %.5f +/- %.5f, got %s", label, expected, tol, tostring(actual)), 2)
	end
end

local STAGE4 = Clips.Stage4Order
local SPRINT, SLIDE, DODGE, WALLRUN, LAND, DOUBLEJUMP = STAGE4[1], STAGE4[2], STAGE4[3], STAGE4[4], STAGE4[5], STAGE4[6]
local JOINT_SET = {}
for _, def in ipairs(Clips.Joints) do
	JOINT_SET[def.joint] = def
end
local PART_SET = {}
for _, p in ipairs(Clips.Parts) do
	PART_SET[p] = true
end

local RIG_PARTS = {
	"HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
}

local function buildRig(withAccessories)
	local model = roblox.Instance.new("Model")
	model.Name = "PlayerRig"
	local humanoid = roblox.Instance.new("Humanoid")
	humanoid.Parent = model
	local animator = roblox.Instance.new("Animator")
	animator.Parent = humanoid
	local parts = {}
	for _, name in ipairs(RIG_PARTS) do
		local part = roblox.Instance.new("Part")
		part.Name = name
		part.Parent = model
		parts[name] = part
	end
	for _, def in ipairs(AnimationPlayer.R15Joints) do
		local m = roblox.Instance.new("Motor6D")
		m.Name = def.joint
		m.Part0 = parts[def.part0]
		m.Part1 = parts[def.part1]
		m.Parent = parts[def.part1]
	end
	if withAccessories then
		for _, host in ipairs({ "Head", "UpperTorso" }) do
			local acc = roblox.Instance.new("Part")
			acc.Name = "Acc_" .. host .. "_Look"
			acc.Parent = parts[host]
			local weld = roblox.Instance.new("WeldConstraint")
			weld.Name = "Weld_" .. host
			weld.Part0 = parts[host]
			weld.Part1 = acc
			weld.Parent = acc
		end
	end
	return model
end

local function allJointsEqual(a, b, tol, label)
	for _, def in ipairs(Clips.Joints) do
		for _, axis in ipairs({ "x", "y", "z" }) do
			near(b.joints[def.joint][axis], a.joints[def.joint][axis], tol, label .. " " .. def.joint .. " " .. axis)
		end
	end
	near(b.offset.y, a.offset.y, tol, label .. " offset y")
	near(b.offset.z, a.offset.z, tol, label .. " offset z")
end

local function parseRbxmx(xml)
	local loop = string.match(xml, '<bool name="Loop">(%a+)</bool>') == "true"
	local priority = tonumber(string.match(xml, '<string name="Priority">(%d+)</string>'))
	local name = string.match(xml, '<string name="Name">([%w_]+)</string>')
	local keyframes = {}
	local starts = {}
	local pos = 1
	while true do
		local s = string.find(xml, '<Item class="Keyframe"', pos, true)
		if not s then
			break
		end
		table.insert(starts, s)
		pos = s + 1
	end
	for i, s in ipairs(starts) do
		local e = starts[i + 1] or string.find(xml, "\t</Item>\n</roblox>", s, true) or #xml
		local block = string.sub(xml, s, e)
		local time = tonumber(string.match(block, '<float name="Time">([%-%d%.e]+)</float>'))
		local poses = {}
		local poseCount = 0
		for poseBlock in string.gmatch(block, '<Item class="Pose"[^>]*>(.-)</Item>') do
			poseCount += 1
			poses[string.match(poseBlock, '<string name="Name">([%w_]+)</string>')] = true
		end
		table.insert(keyframes, { time = time, poses = poses, count = poseCount })
	end
	return { loop = loop, priority = priority, name = name, keyframes = keyframes }
end

local function fakeTrack(events, label)
	local track
	track = {
		IsPlaying = false,
		TimePosition = 0,
		Play = function(_, fade, weight, speed)
			table.insert(events, string.format("%s:play:%.2f:%.3f", label, fade or 0, speed or 1))
			track.IsPlaying = true
		end,
		AdjustSpeed = function(_, speed)
			table.insert(events, string.format("%s:speed:%.3f", label, speed))
		end,
		Stop = function(_, fade)
			table.insert(events, string.format("%s:stop:%s", label, tostring(fade)))
			track.IsPlaying = false
		end,
	}
	return track
end

-- Game numbers, read straight from the extracted game scripts that the publisher ships.
local gameConfig = fs.readFile("extracted/ReplicatedStorage.GameConfig.luau")
local movementMath = fs.readFile("extracted/ReplicatedStorage.MovementMath.luau")
local playerAnimLogic = fs.readFile("extracted/ReplicatedStorage.PlayerAnimLogic.luau")

local function cfgNumber(name)
	local v = tonumber(string.match(gameConfig, "GameConfig%." .. name .. "%s*=%s*([%d%.]+)"))
	check(v ~= nil, "GameConfig." .. name .. " not found")
	return v
end

local function moveNumber(name)
	local v = tonumber(string.match(movementMath, "MovementMath%." .. name .. "%s*=%s*([%d%.]+)"))
	check(v ~= nil, "MovementMath." .. name .. " not found")
	return v
end

-- ===== Clip data =====

test("stage4: six heavy player clips in order on the one clip set", function()
	eq(#STAGE4, 6, "stage 4 count")
	eq(SPRINT, "player_sprint_heavy_v81", "clip 1")
	eq(SLIDE, "player_slide_heavy_v81", "clip 2")
	eq(DODGE, "player_dodge_heavy_v81", "clip 3")
	eq(WALLRUN, "player_wall_run_v81", "clip 4")
	eq(LAND, "player_land_heavy_v81", "clip 5")
	eq(DOUBLEJUMP, "player_double_jump_v81", "clip 6")
	for _, name in ipairs(STAGE4) do
		eq(Clips.Clips[name].name, name, name .. " name")
		eq(Clips.Clips[name].rig, "player", name .. " rig")
	end
	eq(#Clips.PlayerClips, 6, "PlayerClips count")
	for i, name in ipairs(STAGE4) do
		eq(Clips.PlayerClips[i], name, "PlayerClips[" .. i .. "]")
	end
	eq(#Clips.Stage1Order + #Clips.Stage2Order + #Clips.Stage3Order + #Clips.Stage4Order, #Clips.Order, "one clip set")
	eq(#Clips.Order, 16, "sixteen clips total")
	eq(Clips.Version, "0.0.0", "version label")
end)

test("stage4: frame counts and lengths (20, 22, 24, 20, 26, 20)", function()
	eq(Clips.Clips[SPRINT].frames, 20, "sprint frames")
	eq(Clips.Clips[SLIDE].frames, 22, "slide frames")
	eq(Clips.Clips[DODGE].frames, 24, "dodge frames")
	eq(Clips.Clips[WALLRUN].frames, 20, "wall run frames")
	eq(Clips.Clips[LAND].frames, 26, "land frames")
	eq(Clips.Clips[DOUBLEJUMP].frames, 20, "double jump frames")
	near(Clips.Clips[SPRINT].frames / 30, 20 / 30, 1e-9, "sprint seconds")
	near(Clips.Clips[SLIDE].frames / 30, 22 / 30, 1e-9, "slide seconds")
	near(Clips.Clips[DODGE].frames / 30, 24 / 30, 1e-9, "dodge seconds")
	near(Clips.Clips[WALLRUN].frames / 30, 20 / 30, 1e-9, "wall run seconds")
	near(Clips.Clips[LAND].frames / 30, 26 / 30, 1e-9, "land seconds")
	near(Clips.Clips[DOUBLEJUMP].frames / 30, 20 / 30, 1e-9, "double jump seconds")
end)

test("stage4: loop points, one-shot flags and natural speeds", function()
	for _, name in ipairs({ SPRINT, WALLRUN }) do
		eq(Clips.Clips[name].loop, true, name .. " loops")
		eq(Clips.Clips[name].priority, "Action", name .. " priority")
	end
	eq(Clips.Clips[SPRINT].naturalSpeed, 16, "sprint naturalSpeed")
	eq(Clips.Clips[WALLRUN].naturalSpeed, 12, "wall run naturalSpeed")
	for _, name in ipairs({ SLIDE, DODGE, LAND, DOUBLEJUMP }) do
		eq(Clips.Clips[name].loop, false, name .. " one shot")
		eq(Clips.Clips[name].priority, "Action", name .. " priority")
		eq(Clips.Clips[name].naturalSpeed, nil, name .. " no naturalSpeed")
	end
	eq(Clips.Clips[SPRINT].keys[1].frame, 0, "sprint loop starts at 0")
	eq(Clips.Clips[SPRINT].keys[#Clips.Clips[SPRINT].keys].frame, 20, "sprint loop closes at 20")
	eq(Clips.Clips[WALLRUN].keys[#Clips.Clips[WALLRUN].keys].frame, 20, "wall run loop closes at 20")
	for _, name in ipairs({ SLIDE, DODGE, LAND, DOUBLEJUMP }) do
		local clip = Clips.Clips[name]
		eq(clip.keys[#clip.keys].frame, clip.frames, name .. " one shot ends on last frame")
	end
end)

test("stage4: PlayerClipFor maps every PlayerAnimLogic state to a heavy clip and old clips stay fallback", function()
	local oldNames = {
		sprint = "player_sprint",
		slide = "player_slide",
		dodge = "player_dodge_roll",
		wallrun = "player_wall_run",
		doublejump = "player_double_jump",
		land = "player_land",
	}
	local states = {}
	local block = string.match(playerAnimLogic, "PlayerAnimLogic%.States = {(.-)}")
	check(block ~= nil, "PlayerAnimLogic.States block")
	for state, heavyName in string.gmatch(block, '(%w+) = "(player_[%w_]+)"') do
		states[state] = heavyName
		local heavy = Clips.PlayerClipFor[state]
		check(heavy ~= nil, "no heavy clip for state " .. state)
		check(Clips.Clips[heavy] ~= nil, "heavy clip missing: " .. tostring(heavy))
		eq(Clips.Clips[heavy].rig, "player", heavy .. " rig")
		eq(heavyName, heavy, state .. " PlayerAnimLogic state uses the heavy clip")
		check(heavy ~= oldNames[state], state .. " heavy clip is the new name")
		check(string.find(playerAnimLogic, oldNames[state] .. " = {", 1, true) ~= nil, oldNames[state] .. " old clip kept in Clips")
	end
	eq(states.sprint, SPRINT, "sprint state")
	eq(states.slide, SLIDE, "slide state")
	eq(states.dodge, DODGE, "dodge state")
	eq(states.wallrun, WALLRUN, "wall run state")
	eq(states.doublejump, DOUBLEJUMP, "double jump state")
	eq(states.land, LAND, "land state")
	eq(Clips.PlayerClipFor.sprint, SPRINT, "sprint map")
	eq(Clips.PlayerClipFor.slide, SLIDE, "slide map")
	eq(Clips.PlayerClipFor.dodge, DODGE, "dodge map")
	eq(Clips.PlayerClipFor.wallrun, WALLRUN, "wall run map")
	eq(Clips.PlayerClipFor.doublejump, DOUBLEJUMP, "double jump map")
	eq(Clips.PlayerClipFor.land, LAND, "land map")
end)

test("stage4: key poses sorted, start at 0, end at the last frame", function()
	for _, name in ipairs(STAGE4) do
		local clip = Clips.Clips[name]
		eq(clip.keys[1].frame, 0, name .. " first frame")
		eq(clip.keys[#clip.keys].frame, clip.frames, name .. " last frame")
		for i = 2, #clip.keys do
			check(clip.keys[i].frame > clip.keys[i - 1].frame, name .. " key frames not sorted at " .. i)
		end
	end
end)

test("stage4: every key pose has 15 exact R15 joints", function()
	for _, name in ipairs(STAGE4) do
		for _, key in ipairs(Clips.Clips[name].keys) do
			local count = 0
			for jointName in pairs(key.joints) do
				count += 1
				check(JOINT_SET[jointName] ~= nil, name .. " unknown joint " .. tostring(jointName))
			end
			eq(count, 15, name .. " joint count at frame " .. key.frame)
		end
	end
end)

test("stage4: sampled frames have all limbs and stay inside R15 limits", function()
	for _, name in ipairs(STAGE4) do
		local sampled = Player:sampleClip(name)
		eq(#sampled.frames, Clips.Clips[name].frames + 1, name .. " sampled count")
		for i, frame in ipairs(sampled.frames) do
			eq(i - 1, frame.frame, name .. " frame index")
			near(frame.time, frame.frame / 30, 1e-9, name .. " time")
			local count = 0
			for _ in pairs(frame.joints) do
				count += 1
			end
			eq(count, 15, name .. " frame " .. frame.frame .. " joints")
			for _, def in ipairs(Clips.Joints) do
				local j = frame.joints[def.joint]
				for _, axis in ipairs({ "x", "y", "z" }) do
					check(math.abs(j[axis]) <= def.limit + 0.5, string.format("%s frame %d %s %s over limit", name, frame.frame, def.joint, axis))
				end
			end
		end
	end
end)

test("stage4: validation passes for all six clips and easing is used", function()
	for _, name in ipairs(STAGE4) do
		local issues = Player:validate(name)
		eq(#issues, 0, name .. " issues: " .. table.concat(issues, "; "))
		local eased = 0
		for _, key in ipairs(Clips.Clips[name].keys) do
			check(Clips.EasingTokens[key.easing] ~= nil, name .. " unknown easing " .. tostring(key.easing))
			if key.easing ~= "Linear" then
				eased += 1
			end
		end
		check(eased >= 2, name .. " needs eased key segments")
	end
end)

test("stage4: loops close (sprint and wall run frame 20 equal frame 0)", function()
	for _, name in ipairs({ SPRINT, WALLRUN }) do
		allJointsEqual(Player:samplePose(name, 0), Player:samplePose(name, 20), 1e-6, name .. " loop")
	end
end)

-- ===== Sprint =====

test("sprint: heavy gait has a longer stride and a deeper lean than the old clip", function()
	local frames = Player:sampleClip(SPRINT).frames
	local minWaist, minRoot, maxHip, minHip, maxY, minY = 999, 999, 0, 0, -999, 999
	for _, f in ipairs(frames) do
		minWaist = math.min(minWaist, f.joints.Waist.x)
		minRoot = math.min(minRoot, f.joints.Root.x)
		maxHip = math.max(maxHip, f.joints.LeftHip.x, f.joints.RightHip.x)
		minHip = math.min(minHip, f.joints.LeftHip.x, f.joints.RightHip.x)
		maxY = math.max(maxY, f.offset.y)
		minY = math.min(minY, f.offset.y)
	end
	check(minWaist >= 14, string.format("sprint lean Waist rx %.1f must be >= 14", minWaist))
	check(minRoot >= 6, string.format("sprint root lean %.1f must be >= 6", minRoot))
	check(maxHip >= 40, string.format("sprint front stride hip %.1f must be >= 40", maxHip))
	check(minHip <= -30, string.format("sprint back stride hip %.1f must be <= -30", minHip))
	check(maxY <= 0, string.format("sprint root y %.3f must never be positive", maxY))
	check(minY <= -0.20, string.format("sprint step drop %.3f must be <= -0.20", minY))
	-- Old player_sprint (extracted PlayerAnimLogic): 0.5 s at natural speed 12 = 6 studs per cycle.
	-- New clip: 20 / 30 s at natural speed 16 = 10.67 studs per cycle.
	local oldNat = tonumber(string.match(playerAnimLogic, "player_sprint = {.-naturalSpeed = ([%d%.]+)"))
	local oldLen = tonumber(string.match(playerAnimLogic, "player_sprint = {.-length = ([%d%.]+)"))
	eq(oldNat, 12, "old sprint natural speed")
	near(oldLen, 0.5, 1e-9, "old sprint length")
	local newDistance = Clips.Clips[SPRINT].naturalSpeed * (Clips.Clips[SPRINT].frames / 30)
	check(newDistance > oldNat * oldLen * 1.5, string.format("sprint cycle distance %.2f must be at least 1.5x the old %.2f", newDistance, oldNat * oldLen))
end)

test("sprint: arms and legs oppose, frame 10 mirrors frame 0, steps ease in", function()
	local a = Player:samplePose(SPRINT, 0)
	check(a.joints.LeftShoulder.x * a.joints.RightShoulder.x < 0, "arms swing opposite")
	check(a.joints.LeftHip.x * a.joints.RightHip.x < 0, "legs swing opposite")
	check(a.joints.LeftShoulder.x * a.joints.LeftHip.x < 0, "left arm opposes left leg")
	local b = Player:samplePose(SPRINT, 10)
	local mirror = {
		LeftShoulder = "RightShoulder", RightShoulder = "LeftShoulder",
		LeftElbow = "RightElbow", RightElbow = "LeftElbow",
		LeftWrist = "RightWrist", RightWrist = "LeftWrist",
		LeftHip = "RightHip", RightHip = "LeftHip",
		LeftKnee = "RightKnee", RightKnee = "LeftKnee",
		LeftAnkle = "RightAnkle", RightAnkle = "LeftAnkle",
	}
	for left, right in pairs(mirror) do
		near(b.joints[left].x, a.joints[right].x, 1e-6, "mirror rx " .. left)
		near(b.joints[left].y, -a.joints[right].y, 1e-6, "mirror ry " .. left)
		near(b.joints[left].z, -a.joints[right].z, 1e-6, "mirror rz " .. left)
	end
	local frames = Player:sampleClip(SPRINT).frames
	local y0, y1, y2 = frames[1].offset.y, frames[2].offset.y, frames[3].offset.y
	check(math.abs(y1 - y0) < 0.5 * math.abs(y2 - y0), "first frame after contact eases in (QuadIn): half the time covers less than half the drop")
end)

test("sprint: loop speed matches the game sprint speed", function()
	local walkSpeed = cfgNumber("WalkSpeed")
	local multiplier = moveNumber("SprintMultiplier")
	eq(walkSpeed, 16, "GameConfig.WalkSpeed")
	near(multiplier, 1.5, 1e-9, "MovementMath.SprintMultiplier")
	local sprintSpeed = walkSpeed * multiplier
	near(sprintSpeed, 24, 1e-9, "game sprint speed")
	local natural = Clips.Clips[SPRINT].naturalSpeed
	eq(natural, 16, "sprint naturalSpeed")
	local plan = Player:playerPlayback(SPRINT, sprintSpeed, 1)
	check(plan ~= nil, "sprint plan")
	near(plan.speedScale, sprintSpeed / natural, 1e-9, "sprint speed scale")
	near(plan.speedScale, 1.5, 1e-9, "sprint plays at 1.5x")
	check(plan.speedScale >= 0.4 and plan.speedScale <= 3.5, "sprint speed inside the 0.4..3.5 clamp")
	near(plan.cycleSeconds, (20 / 30) / plan.speedScale, 1e-9, "sprint cycle seconds")
	near(plan.cycleSeconds, 4 / 9, 1e-9, "sprint cycle 0.444 s")
	eq(plan.loop, true, "sprint plan loops")
	eq(plan.oneShot, false, "sprint is not a one shot")
	-- Walking speed (16) also stays inside the clamp: 16 / 16 = 1.0.
	local walkPlan = Player:playerPlayback(SPRINT, walkSpeed, 1)
	near(walkPlan.speedScale, 1.0, 1e-9, "walk speed scale on the heavy sprint")
end)

-- ===== Slide =====

test("slide: low body with one leg tucked, starts and ends on the idle stance", function()
	local idle = Player:samplePose("idle_heavy_v81", 0)
	allJointsEqual(Player:samplePose(SLIDE, 0), idle, 1e-6, "slide start")
	allJointsEqual(Player:samplePose(SLIDE, 22), idle, 1e-6, "slide end")
	local frames = Player:sampleClip(SLIDE).frames
	local minY, lowFrames, maxTuck, minLeftKnee = 999, 0, 0, 999
	for _, f in ipairs(frames) do
		minY = math.min(minY, f.offset.y)
		if f.offset.y <= -0.40 then
			lowFrames += 1
			maxTuck = math.max(maxTuck, -f.joints.RightKnee.x)
			minLeftKnee = math.min(minLeftKnee, f.joints.LeftKnee.x)
		end
	end
	check(minY <= -0.52, string.format("slide low body %.3f must be <= -0.52", minY))
	check(lowFrames >= 8, string.format("slide low for %d frames must be >= 8", lowFrames))
	check(maxTuck >= 100, string.format("slide tuck right knee %.1f must be <= -100", -maxTuck))
	check(minLeftKnee >= -20, string.format("slide lead leg stays out (left knee %.1f must be >= -20)", minLeftKnee))
	local low = Player:samplePose(SLIDE, 10)
	check(low.joints.RightKnee.x <= -100, "right leg tucked at frame 10")
	check(low.joints.LeftKnee.x >= -20, "left leg out at frame 10")
	check(low.joints.Root.x <= -10, "slide leans back")
end)

-- ===== Dodge =====

test("dodge: roll carries weight on the shoulder, starts and ends on the idle stance", function()
	local idle = Player:samplePose("idle_heavy_v81", 0)
	allJointsEqual(Player:samplePose(DODGE, 0), idle, 1e-6, "dodge start")
	allJointsEqual(Player:samplePose(DODGE, 24), idle, 1e-6, "dodge end")
	local frames = Player:sampleClip(DODGE).frames
	local minY, minWaistZ, minRootZ, maxWaistX, shoulderFrames = 999, 999, 999, 0, 0
	for _, f in ipairs(frames) do
		minY = math.min(minY, f.offset.y)
		minWaistZ = math.min(minWaistZ, f.joints.Waist.z)
		minRootZ = math.min(minRootZ, f.joints.Root.z)
		maxWaistX = math.max(maxWaistX, f.joints.Waist.x)
		if f.joints.Waist.z <= -18 and f.joints.Waist.x >= 30 then
			shoulderFrames += 1
		end
	end
	check(minY <= -0.56, string.format("dodge depth %.3f must be <= -0.56", minY))
	check(minWaistZ <= -20, string.format("dodge shoulder tilt Waist rz %.1f must be <= -20", minWaistZ))
	check(minRootZ <= -8, string.format("dodge body roll Root rz %.1f must be <= -8", minRootZ))
	check(maxWaistX >= 30, string.format("dodge crouch Waist rx %.1f must be >= 30", maxWaistX))
	check(shoulderFrames >= 5, string.format("dodge shoulder plant held %d frames must be >= 5", shoulderFrames))
	-- The right shoulder carries the roll: right arm folds in across the body first.
	local plant = Player:samplePose(DODGE, 8)
	check(plant.joints.RightShoulder.x >= plant.joints.LeftShoulder.x, "right arm leads the shoulder plant")
	check(plant.joints.RightElbow.x >= 90, "right arm tucks tight on the shoulder")
end)

test("dash window: the 0.50 s dash is covered by the slide and dodge lengths", function()
	local dodgeDuration = moveNumber("DodgeDuration")
	local dodgeDistance = moveNumber("DodgeDistance")
	near(dodgeDuration, 0.5, 1e-9, "MovementMath.DodgeDuration")
	near(dodgeDistance, 50, 1e-9, "MovementMath.DodgeDistance")
	local slideLength = Clips.Clips[SLIDE].frames / Clips.Fps
	local dodgeLength = Clips.Clips[DODGE].frames / Clips.Fps
	check(slideLength >= dodgeDuration, string.format("slide %.3f s must cover the %.2f s dash", slideLength, dodgeDuration))
	check(dodgeLength >= dodgeDuration, string.format("dodge %.3f s must cover the %.2f s dash", dodgeLength, dodgeDuration))
	check(slideLength >= dodgeDuration + 0.2, "slide has margin over the dash window")
	check(dodgeLength >= dodgeDuration + 0.25, "dodge has margin over the dash window")
	-- The old dodge (0.4 s) was shorter than the dash window; that is why the heavy one is 0.8 s.
	local oldDodgeLength = tonumber(string.match(playerAnimLogic, "player_dodge_roll = {.-length = ([%d%.]+)"))
	near(oldDodgeLength, 0.4, 1e-9, "old dodge length")
	check(oldDodgeLength < dodgeDuration, "old dodge was shorter than the dash")
	check(slideLength > oldDodgeLength and dodgeLength > oldDodgeLength, "new dash clips are longer than the old dodge")
	-- One-shot plans cover the full window without looping.
	local slidePlan = Player:playerPlayback(SLIDE, 34, 1)
	local dodgePlan = Player:playerPlayback(DODGE, 100, 1)
	eq(slidePlan.oneShot, true, "slide one shot plan")
	eq(dodgePlan.oneShot, true, "dodge one shot plan")
	near(slidePlan.lengthSeconds, slideLength, 1e-9, "slide plan length")
	near(dodgePlan.lengthSeconds, dodgeLength, 1e-9, "dodge plan length")
	check(slidePlan.speedScale == 1 and dodgePlan.speedScale == 1, "one-shot clips play at speed 1")
end)

-- ===== Wall run =====

test("wall run: tilted run with the left arm on the wall", function()
	local frames = Player:sampleClip(WALLRUN).frames
	local maxArmZ, minArmZ, minRootZ, minWaistZ, maxHip, minY, maxY = -999, 999, 999, 999, 0, 999, -999
	for _, f in ipairs(frames) do
		maxArmZ = math.max(maxArmZ, f.joints.LeftShoulder.z)
		minArmZ = math.min(minArmZ, f.joints.LeftShoulder.z)
		minRootZ = math.min(minRootZ, f.joints.Root.z)
		minWaistZ = math.min(minWaistZ, f.joints.Waist.z)
		maxHip = math.max(maxHip, f.joints.LeftHip.x, f.joints.RightHip.x)
		minY = math.min(minY, f.offset.y)
		maxY = math.max(maxY, f.offset.y)
	end
	check(maxArmZ <= -90, string.format("wall arm rz %.1f must stay <= -90", maxArmZ))
	check(minArmZ >= -120, string.format("wall arm rz %.1f must stay >= -120", minArmZ))
	check(minRootZ >= 6, string.format("wall run tilt Root rz %.1f must be >= 6", minRootZ))
	check(minWaistZ >= 10, string.format("wall run tilt Waist rz %.1f must be >= 10", minWaistZ))
	check(maxHip >= 35, string.format("wall run stride hip %.1f must be >= 35", maxHip))
	check(minY <= -0.18, string.format("wall run step drop %.3f must be <= -0.18", minY))
	check(maxY <= 0, string.format("wall run root y %.3f must never be positive", maxY))
	local a = Player:samplePose(WALLRUN, 0)
	local b = Player:samplePose(WALLRUN, 10)
	near(b.joints.LeftHip.x, a.joints.RightHip.x, 1e-6, "wall run f10 mirrors left hip")
	near(b.joints.RightHip.x, a.joints.LeftHip.x, 1e-6, "wall run f10 mirrors right hip")
	check(a.joints.RightShoulder.x * b.joints.RightShoulder.x < 0, "right arm swings both ways")
	-- Speed sync against the game wall run speed (26 studs/s at natural speed 12).
	local wallSpeed = moveNumber("WallRunSpeed")
	near(wallSpeed, 26, 1e-9, "MovementMath.WallRunSpeed")
	local plan = Player:playerPlayback(WALLRUN, wallSpeed, 1)
	near(plan.speedScale, wallSpeed / 12, 1e-9, "wall run speed scale")
	check(plan.speedScale >= 0.4 and plan.speedScale <= 3.5, "wall run speed inside the clamp")
	eq(plan.loop, true, "wall run plan loops")
end)

-- ===== Land =====

test("land: hard impact with a deep knee dip, hold and slow rise", function()
	local idle = Player:samplePose("idle_heavy_v81", 0)
	allJointsEqual(Player:samplePose(LAND, 26), idle, 1e-6, "land ends in the idle stance")
	local frames = Player:sampleClip(LAND).frames
	local minY, minYFrame, holdFrames, minKnee = 999, -1, 0, 999
	for _, f in ipairs(frames) do
		if f.offset.y < minY then
			minY = f.offset.y
			minYFrame = f.frame
		end
		if f.offset.y <= -0.5 then
			holdFrames += 1
		end
		minKnee = math.min(minKnee, f.joints.LeftKnee.x, f.joints.RightKnee.x)
	end
	check(minY <= -0.60, string.format("land impact depth %.3f must be <= -0.60", minY))
	check(minYFrame <= 4, string.format("land impact at frame %d must be <= 4", minYFrame))
	check(minKnee <= -100, string.format("land knee dip %.1f must be <= -100", minKnee))
	check(holdFrames >= 4, string.format("land heavy hold %d frames must be >= 4", holdFrames))
	-- Slow rise: the last 20 frames (0.667 s) climb from the hold to the idle stance.
	local keys = Clips.Clips[LAND].keys
	local holdKey, lastKey = keys[3], keys[#keys]
	eq(holdKey.frame, 6, "land hold key frame")
	eq(holdKey.easing, "SineOut", "land hold easing")
	check(lastKey.easing ~= "Linear", "land settle uses an eased segment")
	local riseFrames = lastKey.frame - holdKey.frame
	check(riseFrames >= 18, string.format("land rise %d frames must be >= 18 (old clip rose in 6)", riseFrames))
	check(riseFrames / 30 >= 0.6, "land rise lasts at least 0.6 s")
	local mid = Player:samplePose(LAND, 12)
	check(mid.offset.y > holdKey.offset.y and mid.offset.y < -0.1, "land is still low at frame 12 (slow rise)")
	local late = Player:samplePose(LAND, 19)
	check(late.offset.y > mid.offset.y and late.offset.y < 0, "land still rising at frame 19")
	-- The first frame is a braced contact pose, not the idle stance.
	local start = Player:samplePose(LAND, 0)
	check(start.joints.LeftKnee.x <= -12, "land starts braced")
	check(start.joints.LeftShoulder.z <= -20, "land starts with arms out for balance")
end)

-- ===== Double jump =====

test("double jump: tuck first, then extend, settling to the idle stance", function()
	local idle = Player:samplePose("idle_heavy_v81", 0)
	allJointsEqual(Player:samplePose(DOUBLEJUMP, 0), idle, 1e-6, "double jump start")
	allJointsEqual(Player:samplePose(DOUBLEJUMP, 20), idle, 1e-6, "double jump end")
	local frames = Player:sampleClip(DOUBLEJUMP).frames
	local maxHip, maxHipFrame, tuckKnee, minKnee, extendFrame, extendAnkle = 0, -1, 999, 999, -1, 0
	for _, f in ipairs(frames) do
		if f.joints.LeftHip.x > maxHip then
			maxHip = f.joints.LeftHip.x
			maxHipFrame = f.frame
			tuckKnee = f.joints.LeftKnee.x
		end
		if f.joints.LeftKnee.x < minKnee then
			minKnee = f.joints.LeftKnee.x
		end
		if f.joints.LeftKnee.x >= -10 and f.joints.LeftAnkle.x <= -15 and extendFrame < 0 then
			extendFrame = f.frame
			extendAnkle = f.joints.LeftAnkle.x
		end
	end
	check(maxHip >= 75, string.format("double jump tuck hip %.1f must be >= 75", maxHip))
	check(tuckKnee <= -115, string.format("double jump tuck knee %.1f must be <= -115", tuckKnee))
	check(minKnee <= -115, "double jump tucks the knee deep")
	check(maxHipFrame <= 10, string.format("tuck at frame %d must be in the first half", maxHipFrame))
	check(extendFrame > maxHipFrame, "extend comes after the tuck")
	check(extendFrame >= 14, string.format("extend at frame %d must be >= 14", extendFrame))
	check(extendAnkle <= -15, "extend points the toes down")
	local tuck = Player:samplePose(DOUBLEJUMP, 8)
	check(tuck.offset.y >= 0.08, "tuck lifts the Root")
	local extend = Player:samplePose(DOUBLEJUMP, 16)
	check(extend.joints.LeftKnee.x >= -10 and extend.joints.RightKnee.x >= -8, "legs extend at frame 16")
	check(extend.joints.Waist.x <= -3, "chest opens on the extend")
	check(extend.joints.LeftShoulder.z <= -30, "arms open out on the extend")
end)

-- ===== Playback =====

test("playback: playerPlayback plans for all six clips, unknown clip returns nil", function()
	for _, name in ipairs(STAGE4) do
		local plan = Player:playerPlayback(name, 24, 1)
		check(plan ~= nil, name .. " plan")
		eq(plan.clip, name, name .. " plan clip")
		near(plan.lengthSeconds, Clips.Clips[name].frames / 30, 1e-9, name .. " plan length")
		eq(plan.loop, Clips.Clips[name].loop == true, name .. " plan loop")
		eq(plan.oneShot, Clips.Clips[name].loop ~= true, name .. " plan oneShot")
		if Clips.Clips[name].loop then
			near(plan.speedScale, 24 / Clips.Clips[name].naturalSpeed, 1e-9, name .. " gait speed")
		else
			eq(plan.speedScale, 1, name .. " one-shot speed")
		end
	end
	eq(Player:playerPlayback("ghost", 24, 1), nil, "unknown clip returns nil")
end)

test("playback: playPlayer plays sprint at sprint speed and rejects missing tracks", function()
	local events = {}
	local tracks = {
		[SPRINT] = fakeTrack(events, "sprint"),
		[LAND] = fakeTrack(events, "land"),
	}
	local records = {
		[SPRINT] = { clip = Clips.Clips[SPRINT], track = tracks[SPRINT] },
		[LAND] = { clip = Clips.Clips[LAND], track = tracks[LAND] },
	}
	eq(Player:playPlayer(records, SPRINT, 24, 1), true, "sprint plays")
	check(string.find(events[1], "sprint:play:0.25:1.500", 1, true) == 1, "sprint plays at 1.5x with loop fade")
	eq(Player:playPlayer(records, LAND, nil, 1), true, "land plays")
	local joined = table.concat(events, " | ")
	check(string.find(joined, "sprint:stop:0.1", 1, true) ~= nil, "landing stops the sprint")
	eq(events[#events], "land:play:0.10:1.000", "land plays at speed 1 with action fade")
	eq(Player:playPlayer(records, "ghost", 24, 1), false, "unknown clip returns false")
	eq(Player:playPlayer({}, SPRINT, 24, 1), false, "missing record returns false")
end)

-- ===== rbxmx + rig =====

test("rbxmx: each player clip has frames + 1 keyframes x 16 R15 part poses", function()
	local expect = { [SPRINT] = 21, [SLIDE] = 23, [DODGE] = 25, [WALLRUN] = 21, [LAND] = 27, [DOUBLEJUMP] = 21 }
	for _, name in ipairs(STAGE4) do
		local parsed = parseRbxmx(Player:toRbxmx(name))
		eq(parsed.name, name, name .. " rbxmx name")
		eq(parsed.loop, Clips.Clips[name].loop == true, name .. " rbxmx loop")
		eq(parsed.priority, 2, name .. " rbxmx priority Action")
		eq(#parsed.keyframes, expect[name], name .. " rbxmx keyframes")
		for i, kf in ipairs(parsed.keyframes) do
			eq(kf.count, 16, name .. " poses at " .. i)
			near(kf.time, (i - 1) / 30, 1e-6, name .. " time at " .. i)
			for partName in pairs(kf.poses) do
				check(PART_SET[partName] == true, name .. " bad pose name " .. tostring(partName))
				check(JOINT_SET[partName] == nil, name .. " joint name used as pose " .. partName)
			end
			for _, partName in ipairs(Clips.Parts) do
				check(kf.poses[partName] == true, name .. " keyframe " .. i .. " missing " .. partName)
			end
		end
	end
end)

test("rbxmx: player export is deterministic and the land clip ends on the idle keyframe", function()
	for _, name in ipairs(STAGE4) do
		eq(Player:toRbxmx(name), Player:toRbxmx(name), name .. " deterministic")
	end
	local idle = parseRbxmx(Player:toRbxmx("idle_heavy_v81"))
	local land = parseRbxmx(Player:toRbxmx(LAND))
	local idleFirst = Player:toRbxmx("idle_heavy_v81")
	local function firstKeyframeBlock(xml)
		local s = string.find(xml, '<Item class="Keyframe"', 1, true)
		local e = string.find(xml, '<Item class="Keyframe"', s + 1, true)
		return string.sub(xml, s, e - 1)
	end
	local function lastKeyframeBlock(xml)
		local last = 1
		while true do
			local s = string.find(xml, '<Item class="Keyframe"', last, true)
			if not s then
				break
			end
			last = s + 1
		end
		local s = string.find(xml, '<Item class="Keyframe"', last - 1, true)
		return string.sub(xml, s)
	end
	-- Same poses and CFrame numbers on the idle clip first keyframe and the land clip last keyframe (only the time differs).
	local landLast = lastKeyframeBlock(Player:toRbxmx(LAND))
	local idleFirstBlock = firstKeyframeBlock(idleFirst)
	local function posesOnly(block)
		local out = {}
		for m in string.gmatch(block, '<Item class="Pose"[^>]*>.-</Item>') do
			table.insert(out, (string.gsub(m, ' referent="[^"]*"', "")))
		end
		return table.concat(out, "\n")
	end
	eq(posesOnly(landLast), posesOnly(idleFirstBlock), "land last keyframe equals the idle stance keyframe")
	eq(#land.keyframes, 27, "land keyframes")
	eq(#idle.keyframes, 31, "idle keyframes")
end)

test("rig: all six heavy player clips load on an R15 rig with welded accessories", function()
	local ids = {}
	for i, name in ipairs(STAGE4) do
		ids[name] = "rbxassetid://" .. tostring(4000 + i)
	end
	for _, name in ipairs(STAGE4) do
		local rig = buildRig(true)
		eq(#Player:rigIssues(rig), 0, name .. " rig with accessories passes rigIssues")
		local record, err = Player:prepareRig(rig, name, ids)
		check(record ~= nil, name .. " prepareRig failed: " .. tostring(err))
		eq(record.animation.AnimationId, ids[name], name .. " animation id")
		eq(record.animation.Parent, record.animator, name .. " animation parent")
		local seq = Player:buildKeyframeSequence(name)
		eq(seq.ClassName, "KeyframeSequence", name .. " sequence class")
		eq(seq.Loop, Clips.Clips[name].loop, name .. " sequence loop")
		local count = 0
		for _, c in ipairs(seq:GetChildren()) do
			if c.ClassName == "Keyframe" then
				count += 1
			end
		end
		eq(count, Clips.Clips[name].frames + 1, name .. " sequence keyframes")
	end
	local missing, err = Player:prepareRig(buildRig(false), SPRINT, {})
	eq(missing, nil, "missing asset id fails")
	check(string.find(tostring(err), "no uploaded asset id", 1, true) ~= nil, "error names the asset id")
end)

-- ===== Previews =====

test("previews: stage 4 contact sheets exist", function()
	for _, name in ipairs(STAGE4) do
		check(fs.isFile("../promo/anim_v81/" .. name .. "_contact.png"), name .. " contact sheet missing")
	end
end)

-- ===== Summary =====
local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
