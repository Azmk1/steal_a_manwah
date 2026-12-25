-- animv81_stage3_tests.luau: tests for the ANIM_V81 stage 3 guardian clips (wake, roar, chase,
-- catch), the guardian variation table and guardian playback speed. Same harness as stages 1 and 2.
-- Run from devtools/:  lune run animv81/animv81_stage3_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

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

local STAGE3 = Clips.Stage3Order
local GUARDIANS = { "g1", "g2", "g3", "g4", "g5", "g6" }
local GUARDIAN_SCALE = { g1 = 2.1, g2 = 2.0, g3 = 1.9, g4 = 2.0, g5 = 1.9, g6 = 2.1 }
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

-- Standard R15 rig with plain body parts, 15 Motor6D joints and (optional) accessory parts
-- welded under valid hosts, like the 0.78.0 guardians.
local function buildRig(withAccessories)
	local model = roblox.Instance.new("Model")
	model.Name = "GuardianRig"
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
		for _, host in ipairs({ "Head", "UpperTorso", "LowerTorso" }) do
			for _, kind in ipairs({ "Look", "Extras" }) do
				local acc = roblox.Instance.new("Part")
				acc.Name = "Acc_" .. host .. "_" .. kind
				acc.Parent = parts[host]
				local weld = roblox.Instance.new("WeldConstraint")
				weld.Name = "Weld_" .. host .. "_" .. kind
				weld.Part0 = parts[host]
				weld.Part1 = acc
				weld.Parent = acc
			end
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

-- ===== Clip data =====

test("stage3: four guardian clips in order on the one clip set", function()
	eq(#STAGE3, 4, "stage 3 count")
	eq(STAGE3[1], "guardian_wake_v81", "clip 1")
	eq(STAGE3[2], "guardian_roar_v81", "clip 2")
	eq(STAGE3[3], "guardian_chase_v81", "clip 3")
	eq(STAGE3[4], "guardian_catch_v81", "clip 4")
	for _, name in ipairs(STAGE3) do
		eq(Clips.Clips[name].name, name, name .. " name")
		eq(Clips.Clips[name].rig, "guardian", name .. " rig")
	end
	eq(#Clips.Stage1Order + #Clips.Stage2Order + #Clips.Stage3Order + #Clips.Stage4Order, #Clips.Order, "one clip set")
	eq(#Clips.Order, 16, "sixteen clips total")
	eq(Clips.Version, "0.0.0", "version label")
end)

test("stage3: frame counts and lengths (36, 30, 24, 18)", function()
	eq(Clips.Clips.guardian_wake_v81.frames, 36, "wake frames")
	eq(Clips.Clips.guardian_roar_v81.frames, 30, "roar frames")
	eq(Clips.Clips.guardian_chase_v81.frames, 24, "chase frames")
	eq(Clips.Clips.guardian_catch_v81.frames, 18, "catch frames")
	near(Clips.Clips.guardian_wake_v81.frames / 30, 1.2, 1e-9, "wake seconds")
	near(Clips.Clips.guardian_roar_v81.frames / 30, 1.0, 1e-9, "roar seconds")
	near(Clips.Clips.guardian_chase_v81.frames / 30, 0.8, 1e-9, "chase seconds")
	near(Clips.Clips.guardian_catch_v81.frames / 30, 0.6, 1e-9, "catch seconds")
end)

test("stage3: one-shot flags and chase loop settings", function()
	for _, name in ipairs({ "guardian_wake_v81", "guardian_roar_v81", "guardian_catch_v81" }) do
		eq(Clips.Clips[name].loop, false, name .. " one-shot")
		eq(Clips.Clips[name].priority, "Action", name .. " priority")
		eq(Clips.Clips[name].naturalSpeed, nil, name .. " naturalSpeed")
	end
	eq(Clips.Clips.guardian_chase_v81.loop, true, "chase loop")
	eq(Clips.Clips.guardian_chase_v81.priority, "Movement", "chase priority")
	eq(Clips.Clips.guardian_chase_v81.naturalSpeed, 9, "chase naturalSpeed")
	eq(Clips.GuardianClips[3], "guardian_chase_v81", "GuardianClips lists chase")
end)

test("stage3: key poses sorted, start at 0, end at the last frame", function()
	for _, name in ipairs(STAGE3) do
		local clip = Clips.Clips[name]
		eq(clip.keys[1].frame, 0, name .. " first frame")
		eq(clip.keys[#clip.keys].frame, clip.frames, name .. " last frame")
		for i = 2, #clip.keys do
			check(clip.keys[i].frame > clip.keys[i - 1].frame, name .. " key frames not sorted at " .. i)
		end
	end
end)

test("stage3: every key pose has 15 exact R15 joints", function()
	for _, name in ipairs(STAGE3) do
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

test("stage3: sampled frames have all limbs and stay inside R15 limits", function()
	for _, name in ipairs(STAGE3) do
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

test("stage3: validation passes for all four clips and easing is used", function()
	for _, name in ipairs(STAGE3) do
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

-- ===== Wake -> roar chain =====

test("chain: wake plays before roar", function()
	local chain = Player:chain("GuardianWakeChain")
	eq(#chain, 2, "chain length")
	eq(chain[1], "guardian_wake_v81", "first is wake")
	eq(chain[2], "guardian_roar_v81", "second is roar")
	eq(Player:nextChainClip("GuardianWakeChain", "guardian_wake_v81"), "guardian_roar_v81", "wake -> roar")
	eq(Player:nextChainClip("GuardianWakeChain", "guardian_roar_v81"), nil, "roar ends the wake chain")
	eq(Player:nextChainClip("GuardianWakeChain", "guardian_chase_v81"), nil, "chase is not in the wake chain")
	eq(Player:chainFrames("GuardianWakeChain"), 66, "wake + roar frames")
end)

test("chain: startChain and advanceChain play wake then roar with action fade", function()
	local events = {}
	local tracks = {
		guardian_wake_v81 = fakeTrack(events, "wake"),
		guardian_roar_v81 = fakeTrack(events, "roar"),
	}
	local records = {
		guardian_wake_v81 = { clip = Clips.Clips.guardian_wake_v81, track = tracks.guardian_wake_v81 },
		guardian_roar_v81 = { clip = Clips.Clips.guardian_roar_v81, track = tracks.guardian_roar_v81 },
	}
	local state = Player:startChain(records, "GuardianWakeChain", nil, "g1")
	check(state ~= nil, "chain state")
	eq(state.index, 1, "state index 1")
	check(string.find(events[1], "wake:play:0.10:", 1, true) == 1, "wake plays first with action fade")
	eq(Player:advanceChain(records, state), "guardian_roar_v81", "roar is next")
	eq(state.index, 2, "state index 2")
	check(events[2] == "wake:stop:0.1", "wake stops before roar")
	check(string.find(events[3], "roar:play:0.10:", 1, true) == 1, "roar plays second")
	eq(Player:advanceChain(records, state), nil, "chain ends after roar")
end)

test("chain: wake end equals roar start, roar ends back on the wide stance", function()
	local wakeEnd = Player:samplePose("guardian_wake_v81", 36)
	local roarStart = Player:samplePose("guardian_roar_v81", 0)
	local roarEnd = Player:samplePose("guardian_roar_v81", 30)
	allJointsEqual(wakeEnd, roarStart, 1e-6, "wake->roar")
	allJointsEqual(roarEnd, roarStart, 1e-6, "roar returns to stance")
	allJointsEqual(roarEnd, wakeEnd, 1e-6, "roar ends on the wake end stance")
end)

test("wake: rises from a crouch into a wide stance", function()
	local start = Player:samplePose("guardian_wake_v81", 0)
	local finish = Player:samplePose("guardian_wake_v81", 36)
	check(start.offset.y <= -0.12, string.format("wake crouch %.3f must be <= -0.12", start.offset.y))
	check(finish.offset.y >= -0.06, string.format("wake end %.3f must be >= -0.06", finish.offset.y))
	check(start.joints.LeftKnee.x <= -35, "start knees bent deep")
	check(finish.joints.LeftHip.z >= 10 and finish.joints.RightHip.z <= -10, "end stance is wide (hip abduction)")
	check(finish.joints.LeftShoulder.z <= -25 and finish.joints.RightShoulder.z >= 25, "end arms out")
end)

test("roar: chest out, head back, arms wide, hold at the peak", function()
	local frames = Player:sampleClip("guardian_roar_v81").frames
	local minNeck, minWaist, maxArmZ, holdFrames = 0, 0, 0, 0
	for _, f in ipairs(frames) do
		minNeck = math.min(minNeck, f.joints.Neck.x)
		minWaist = math.min(minWaist, f.joints.Waist.x)
		maxArmZ = math.max(maxArmZ, math.abs(f.joints.LeftShoulder.z), math.abs(f.joints.RightShoulder.z))
		if math.abs(f.joints.LeftShoulder.z) >= 70 and f.joints.Neck.x <= -20 then
			holdFrames += 1
		end
	end
	check(minNeck <= -20, string.format("head back Neck rx %.1f must be <= -20", minNeck))
	check(minWaist <= -6, string.format("chest out Waist rx %.1f must be <= -6", minWaist))
	check(maxArmZ >= 70 and maxArmZ <= 175, string.format("arms wide rz %.1f must be 70..175", maxArmZ))
	check(holdFrames >= 8, string.format("roar peak hold %d frames must be >= 8", holdFrames))
end)

-- ===== Chase =====

test("chase: loop closes (frame 24 equals frame 0)", function()
	local first = Player:samplePose("guardian_chase_v81", 0)
	local last = Player:samplePose("guardian_chase_v81", 24)
	allJointsEqual(first, last, 1e-6, "chase loop")
end)

test("chase: heavy run has forward lean, long stride and never rises above rest", function()
	local frames = Player:sampleClip("guardian_chase_v81").frames
	local minWaist, minRoot, maxHip, maxRootY = 999, 999, 0, -999
	for _, f in ipairs(frames) do
		minWaist = math.min(minWaist, f.joints.Waist.x)
		minRoot = math.min(minRoot, f.joints.Root.x)
		maxHip = math.max(maxHip, f.joints.LeftHip.x, f.joints.RightHip.x)
		maxRootY = math.max(maxRootY, f.offset.y)
	end
	check(minWaist >= 8, string.format("chase forward lean Waist rx %.1f must be >= 8", minWaist))
	check(minRoot >= 2, string.format("chase root lean %.1f must be >= 2", minRoot))
	check(maxHip >= 30, string.format("chase stride hip %.1f must be >= 30", maxHip))
	check(maxRootY <= 0, string.format("chase root y %.3f must never be positive", maxRootY))
	local low = 0
	for _, f in ipairs(frames) do
		low = math.min(low, f.offset.y)
	end
	check(low <= -0.15, string.format("chase step drop %.3f must be <= -0.15", low))
end)

test("chase: arms and legs oppose, frame 12 mirrors frame 0, steps ease in", function()
	local a = Player:samplePose("guardian_chase_v81", 0)
	check(a.joints.LeftShoulder.x * a.joints.RightShoulder.x < 0, "arms swing opposite")
	check(a.joints.LeftHip.x * a.joints.RightHip.x < 0, "legs swing opposite")
	check(a.joints.LeftShoulder.x * a.joints.LeftHip.x < 0, "left arm opposes left leg")
	local b = Player:samplePose("guardian_chase_v81", 12)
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
	local frames = Player:sampleClip("guardian_chase_v81").frames
	local y0, y1, y3 = frames[1].offset.y, frames[2].offset.y, frames[4].offset.y
	check(math.abs(y1 - y0) < math.abs((y3 - y0) / 3), "first frame after contact eases in (QuadIn)")
end)

test("chase: loop speed matches GameConfig.GuardianSpeed for every guardian scale", function()
	local cfg = fs.readFile("extracted/ReplicatedStorage.GameConfig.luau")
	local guardianSpeed = tonumber(string.match(cfg, "GameConfig%.GuardianSpeed%s*=%s*([%d%.]+)"))
	local overdriveBonus = tonumber(string.match(cfg, "GameConfig%.OverdriveSpeedBonus%s*=%s*([%d%.]+)"))
	eq(guardianSpeed, 14, "GameConfig.GuardianSpeed")
	near(overdriveBonus, 0.15, 1e-9, "GameConfig.OverdriveSpeedBonus")
	local natural = Clips.Clips.guardian_chase_v81.naturalSpeed
	eq(natural, 9, "chase naturalSpeed")
	for _, id in ipairs(GUARDIANS) do
		local scale = GUARDIAN_SCALE[id]
		local plan = Player:guardianPlayback("guardian_chase_v81", id, guardianSpeed, scale)
		check(plan ~= nil, id .. " plan")
		near(plan.speedScale, guardianSpeed / (natural * scale), 1e-9, id .. " chase speed")
		check(plan.speedScale >= 0.4 and plan.speedScale <= 3.5, id .. " chase speed inside the 0.4..3.5 clamp")
		near(plan.cycleSeconds, 0.8 / plan.speedScale, 1e-9, id .. " cycle seconds")
		check(plan.loop == true, id .. " chase plan loops")
		local over = Player:guardianPlayback("guardian_chase_v81", id, guardianSpeed * (1 + overdriveBonus), scale)
		near(over.speedScale, (guardianSpeed * (1 + overdriveBonus)) / (natural * scale), 1e-9, id .. " overdrive speed")
	end
	-- Scales match the guardian table in guardians/guardian_map.json.
	local map = serde.decode("json", fs.readFile("../guardians/guardian_map.json"))
	for _, id in ipairs(GUARDIANS) do
		near(map.guardians[id].scale, GUARDIAN_SCALE[id], 1e-9, id .. " scale in guardian_map.json")
	end
	eq(Player:guardianPlayback("ghost", "g1", guardianSpeed, 2.0), nil, "unknown clip returns nil")
end)

-- ===== Catch =====

test("catch: starts and ends on the wide stance, reaches out and grabs", function()
	local wide = Player:samplePose("guardian_wake_v81", 36)
	allJointsEqual(Player:samplePose("guardian_catch_v81", 0), wide, 1e-6, "catch start")
	allJointsEqual(Player:samplePose("guardian_catch_v81", 18), wide, 1e-6, "catch end")
	local frames = Player:sampleClip("guardian_catch_v81").frames
	local maxArm, maxHip, minElbowAtReach = 0, 0, 999
	for _, f in ipairs(frames) do
		local arm = f.joints.LeftShoulder.x
		maxArm = math.max(maxArm, arm)
		maxHip = math.max(maxHip, f.joints.LeftHip.x)
		if arm >= 80 then
			minElbowAtReach = math.min(minElbowAtReach, f.joints.LeftElbow.x * -1)
		end
	end
	check(maxArm >= 80, string.format("catch reach arm %.1f must be >= 80", maxArm))
	check(maxArm <= 175, "catch arm stays inside shoulder limit")
	check(maxHip >= 15, string.format("catch lunge hip %.1f must be >= 15", maxHip))
	local grab = Player:samplePose("guardian_catch_v81", 12)
	check(grab.joints.LeftElbow.x >= 18 and grab.joints.LeftElbow.x <= 35, "grab closes the elbows")
	check(grab.joints.LeftShoulder.z >= 6 and grab.joints.RightShoulder.z <= -6, "grab hands turn inward")
end)

-- ===== Guardian variation =====

test("variation: all six guardians have a profile inside the safe range", function()
	local G = Clips.GuardianVariation
	for _, id in ipairs(GUARDIANS) do
		check(G.ByGuardian[id] ~= nil, "missing guardian " .. id)
		local v = Player:guardianVariationFor(id)
		eq(v.guardianId, id, id .. " id")
		check(v.strideWidth >= G.MinStrideWidth and v.strideWidth <= G.MaxStrideWidth, id .. " stride width out of range")
		check(v.leanDeg >= G.MinLeanDeg and v.leanDeg <= G.MaxLeanDeg, id .. " lean out of range")
		check(v.armSwingDeg >= G.MinArmSwingDeg and v.armSwingDeg <= G.MaxArmSwingDeg, id .. " arm swing out of range")
	end
	eq(G.MinStrideWidth, 0.90, "min stride")
	eq(G.MaxStrideWidth, 1.10, "max stride")
	eq(G.MinLeanDeg, -2.0, "min lean")
	eq(G.MaxLeanDeg, 2.0, "max lean")
	eq(G.MinArmSwingDeg, -4.0, "min arm swing")
	eq(G.MaxArmSwingDeg, 4.0, "max arm swing")
end)

test("variation: six guardians are not identical and cover stride, lean and arm swing", function()
	local seen = {}
	local distinctStride, positiveLean, negativeLean, positiveArm, negativeArm = {}, false, false, false, false
	for _, id in ipairs(GUARDIANS) do
		local v = Player:guardianVariationFor(id)
		local key = string.format("%.2f/%.1f/%.1f", v.strideWidth, v.leanDeg, v.armSwingDeg)
		check(seen[key] == nil, "duplicate profile: " .. key)
		seen[key] = true
		distinctStride[string.format("%.2f", v.strideWidth)] = true
		if v.leanDeg > 0 then positiveLean = true end
		if v.leanDeg < 0 then negativeLean = true end
		if v.armSwingDeg > 0 then positiveArm = true end
		if v.armSwingDeg < 0 then negativeArm = true end
	end
	local strideKinds = 0
	for _ in pairs(distinctStride) do
		strideKinds += 1
	end
	check(strideKinds >= 4, "at least four different stride widths")
	check(positiveLean and negativeLean, "lean varies both ways")
	check(positiveArm and negativeArm, "arm swing varies both ways")
end)

test("variation: unknown or nil guardian falls back to the neutral base", function()
	local base = Player:guardianVariationFor(nil)
	local ghost = Player:guardianVariationFor("g9")
	eq(base.guardianId, "base", "nil id")
	eq(ghost.guardianId, "base", "unknown id")
	eq(base.strideWidth, 1, "base stride")
	eq(base.leanDeg, 0, "base lean")
	eq(base.armSwingDeg, 0, "base arm swing")
	eq(ghost.strideWidth, 1, "unknown stride")
end)

test("variation: baked guardian poses apply stride, lean and arm swing and stay inside limits", function()
	local chase0 = Player:samplePose("guardian_chase_v81", 0)
	for _, id in ipairs(GUARDIANS) do
		local v = Player:guardianVariationFor(id)
		local pose = Player:samplePose("guardian_chase_v81", 0, nil, id)
		near(pose.joints.LeftHip.x, math.clamp(chase0.joints.LeftHip.x * v.strideWidth, -125, 125), 1e-6, id .. " left hip stride")
		near(pose.joints.RightHip.x, math.clamp(chase0.joints.RightHip.x * v.strideWidth, -125, 125), 1e-6, id .. " right hip stride")
		near(pose.joints.Waist.x, math.clamp(chase0.joints.Waist.x + v.leanDeg, -45, 45), 1e-6, id .. " waist lean")
		near(pose.joints.LeftShoulder.x, math.clamp(chase0.joints.LeftShoulder.x + v.armSwingDeg, -175, 175), 1e-6, id .. " left arm swing")
		near(pose.joints.RightShoulder.x, math.clamp(chase0.joints.RightShoulder.x + v.armSwingDeg, -175, 175), 1e-6, id .. " right arm swing")
		for _, name in ipairs(STAGE3) do
			for _, f in ipairs(Player:sampleClip(name, nil, id).frames) do
				for _, def in ipairs(Clips.Joints) do
					local j = f.joints[def.joint]
					for _, axis in ipairs({ "x", "y", "z" }) do
						check(math.abs(j[axis]) <= def.limit + 0.5, string.format("%s %s frame %d %s %s over limit", name, id, f.frame, def.joint, axis))
					end
				end
			end
		end
	end
	-- The base clip has no guardian offset.
	local baseAgain = Player:samplePose("guardian_chase_v81", 0)
	near(baseAgain.joints.Waist.x, chase0.joints.Waist.x, 1e-9, "base pose unchanged")
end)

test("variation: playGuardian plays the chase track at the guardian speed", function()
	local events = {}
	local track = fakeTrack(events, "chase")
	local records = {
		guardian_chase_v81 = { clip = Clips.Clips.guardian_chase_v81, track = track },
		guardian_roar_v81 = { clip = Clips.Clips.guardian_roar_v81, track = fakeTrack(events, "roar") },
	}
	local ok = Player:playGuardian(records, "guardian_chase_v81", "g1", 14, 2.1, 0.25)
	eq(ok, true, "chase plays")
	local expected = 14 / (9 * 2.1)
	check(string.find(events[1], string.format("chase:play:0.25:%.3f", expected), 1, true) == 1, "chase speed matches game speed")
	eq(Player:playGuardian(records, "ghost", "g1", 14, 2.1), false, "unknown clip returns false")
	eq(Player:playGuardian({}, "guardian_chase_v81", "g1", 14, 2.1), false, "missing record returns false")
end)

-- ===== rbxmx + rig =====

test("rbxmx: each guardian clip has frames + 1 keyframes x 16 R15 part poses", function()
	local expect = { guardian_wake_v81 = 37, guardian_roar_v81 = 31, guardian_chase_v81 = 25, guardian_catch_v81 = 19 }
	local loop = { guardian_wake_v81 = false, guardian_roar_v81 = false, guardian_chase_v81 = true, guardian_catch_v81 = false }
	local prio = { guardian_wake_v81 = 2, guardian_roar_v81 = 2, guardian_chase_v81 = 1, guardian_catch_v81 = 2 }
	for _, name in ipairs(STAGE3) do
		local parsed = parseRbxmx(Player:toRbxmx(name))
		eq(parsed.name, name, name .. " rbxmx name")
		eq(parsed.loop, loop[name], name .. " rbxmx loop")
		eq(parsed.priority, prio[name], name .. " rbxmx priority")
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

test("rbxmx: guardian variant export is deterministic and differs from the base clip", function()
	local base = Player:toRbxmx("guardian_chase_v81")
	local g3a = Player:toRbxmx("guardian_chase_v81", nil, "g3")
	local g3b = Player:toRbxmx("guardian_chase_v81", nil, "g3")
	eq(g3a, g3b, "guardian variant is deterministic")
	check(g3a ~= base, "g3 variant differs from the base export")
	local g5 = Player:toRbxmx("guardian_chase_v81", nil, "g5")
	check(g5 ~= g3a, "g5 variant differs from g3")
end)

test("rig: all four guardian clips load on an R15 rig with welded accessories", function()
	local ids = {
		guardian_wake_v81 = "rbxassetid://3001",
		guardian_roar_v81 = "rbxassetid://3002",
		guardian_chase_v81 = "rbxassetid://3003",
		guardian_catch_v81 = "rbxassetid://3004",
	}
	for _, name in ipairs(STAGE3) do
		local rig = buildRig(true)
		eq(#Player:rigIssues(rig), 0, name .. " rig with accessories passes rigIssues")
		local record, err = Player:prepareRig(rig, name, ids)
		check(record ~= nil, name .. " prepareRig failed: " .. tostring(err))
		eq(record.animation.AnimationId, ids[name], name .. " animation id")
		eq(record.animation.Parent, record.animator, name .. " animation parent")
		local seq = Player:buildKeyframeSequence(name, nil, "g2")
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
	local missing, err = Player:prepareRig(buildRig(false), "guardian_wake_v81", {})
	eq(missing, nil, "missing asset id fails")
	check(string.find(tostring(err), "no uploaded asset id", 1, true) ~= nil, "error names the asset id")
end)

-- ===== Previews =====

test("previews: stage 3 contact sheets exist", function()
	for _, name in ipairs(STAGE3) do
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
