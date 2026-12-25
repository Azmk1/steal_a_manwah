-- animv81_tests.luau: tests for the ANIM_V81 stage 1 unit animation clips and AnimationPlayer.
-- Run from devtools/:  lune run animv81/animv81_tests.luau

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

-- Build a standard R15 rig with @lune/roblox (16 parts + 15 Motor6D + Humanoid + Animator).
local function buildRig(opts)
	opts = opts or {}
	local model = roblox.Instance.new("Model")
	model.Name = "Rig"
	local humanoid = roblox.Instance.new("Humanoid")
	humanoid.Parent = model
	if not opts.noAnimator then
		local animator = roblox.Instance.new("Animator")
		animator.Parent = humanoid
	end
	local parts = {}
	for _, name in ipairs(RIG_PARTS) do
		if not (opts.missingPart and opts.missingPart == name) then
			local part = roblox.Instance.new("Part")
			part.Name = name
			part.Parent = model
			parts[name] = part
		end
	end
	for _, def in ipairs(AnimationPlayer.R15Joints) do
		if not (opts.missingJoint and opts.missingJoint == def.joint) then
			local m = roblox.Instance.new("Motor6D")
			m.Name = def.joint
			m.Part0 = parts[def.part0]
			m.Part1 = parts[def.part1]
			m.Parent = parts[def.part1] or model
		end
	end
	return model, parts
end

-- Parse the rbxmx string into Keyframe blocks: each { time, poses = { [name] = {12 cf numbers} } }.
local function parseRbxmx(xml)
	local loop = string.match(xml, '<bool name="Loop">(%a+)</bool>') == "true"
	local priority = tonumber(string.match(xml, '<string name="Priority">(%d+)</string>'))
	local name = string.match(xml, '<string name="Name">([%w_]+)</string>')
	local keyframes = {}
	for block in string.gmatch(xml, '<Item class="Keyframe"[^>]*>(.-)</Item>%s*<Item class="Keyframe"') do
		table.insert(keyframes, block)
	end
	-- The last Keyframe is not followed by another Keyframe tag, so collect all by splitting.
	keyframes = {}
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
			local poseName = string.match(poseBlock, '<string name="Name">([%w_]+)</string>')
			local cf = {}
			for i2 = 1, 12 do
				local tag = ({ "X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22" })[i2]
				local v = string.match(poseBlock, "<" .. tag .. ">([%-%d%.e]+)</" .. tag .. ">")
				cf[i2] = tonumber(v)
			end
			poses[poseName] = cf
		end
		table.insert(keyframes, { time = time, poses = poses, count = poseCount })
	end
	return { loop = loop, priority = priority, name = name, keyframes = keyframes }
end

-- ===== Clip data =====

test("data: stage 1 has exactly the two stage 1 clips", function()
	eq(#Clips.Stage1Order, 2, "Order length")
	eq(Clips.Stage1Order[1], "idle_heavy_v81", "Order[1]")
	eq(Clips.Stage1Order[2], "walk_heavy_v81", "Order[2]")
	for _, name in ipairs(Clips.Stage1Order) do
		eq(Clips.Clips[name].name, name, name .. " name")
	end
end)

test("data: 30 fps and version label 0.0.0", function()
	eq(Clips.Fps, 30, "fps")
	eq(Clips.Version, "0.0.0", "version label")
end)

test("data: idle is 30 frames at 30 fps (1.0 s)", function()
	local clip = Clips.Clips.idle_heavy_v81
	eq(clip.frames, 30, "idle frames")
	eq(clip.frames / Clips.Fps, 1.0, "idle seconds")
end)

test("data: walk is 24 frames at 30 fps (0.8 s)", function()
	local clip = Clips.Clips.walk_heavy_v81
	eq(clip.frames, 24, "walk frames")
	eq(clip.frames / Clips.Fps, 0.8, "walk seconds")
end)

test("data: loop, priority, rig and natural speed", function()
	local idle = Clips.Clips.idle_heavy_v81
	local walk = Clips.Clips.walk_heavy_v81
	eq(idle.loop, true, "idle loop")
	eq(idle.priority, "Idle", "idle priority")
	eq(idle.rig, "unit", "idle rig")
	eq(idle.naturalSpeed, nil, "idle naturalSpeed")
	eq(walk.loop, true, "walk loop")
	eq(walk.priority, "Movement", "walk priority")
	eq(walk.rig, "unit", "walk rig")
	eq(walk.naturalSpeed, 2.6, "walk naturalSpeed")
end)

test("data: key poses are sorted by ascending frame and start/end on the clip bounds", function()
	for _, name in ipairs(Clips.Stage1Order) do
		local clip = Clips.Clips[name]
		eq(clip.keys[1].frame, 0, name .. " first frame")
		eq(clip.keys[#clip.keys].frame, clip.frames, name .. " last frame")
		for i = 2, #clip.keys do
			check(clip.keys[i].frame > clip.keys[i - 1].frame, name .. " key frames not sorted at " .. i)
		end
	end
end)

test("data: every key pose uses only exact R15 joint names", function()
	for _, name in ipairs(Clips.Stage1Order) do
		for _, key in ipairs(Clips.Clips[name].keys) do
			for jointName in pairs(key.joints) do
				check(JOINT_SET[jointName] ~= nil, name .. " unknown joint " .. tostring(jointName))
			end
		end
	end
end)

test("data: every key pose defines all 15 joints (no missing limbs)", function()
	for _, name in ipairs(Clips.Stage1Order) do
		for _, key in ipairs(Clips.Clips[name].keys) do
			local count = 0
			for _ in pairs(key.joints) do
				count += 1
			end
			eq(count, 15, name .. " joint count at frame " .. key.frame)
			for _, def in ipairs(Clips.Joints) do
				check(key.joints[def.joint] ~= nil, name .. " missing " .. def.joint .. " at frame " .. key.frame)
			end
		end
	end
end)

-- ===== Sampling =====

test("sample: idle has frames + 1 sampled keyframes (0..30)", function()
	local sampled = Player:sampleClip("idle_heavy_v81")
	eq(#sampled.frames, 31, "idle sampled count")
	eq(sampled.frames[1].frame, 0, "idle first frame")
	eq(sampled.frames[31].frame, 30, "idle last frame")
end)

test("sample: walk has frames + 1 sampled keyframes (0..24)", function()
	local sampled = Player:sampleClip("walk_heavy_v81")
	eq(#sampled.frames, 25, "walk sampled count")
	eq(sampled.frames[1].frame, 0, "walk first frame")
	eq(sampled.frames[25].frame, 24, "walk last frame")
end)

test("sample: keyframe times are sorted and spaced 1/30 s", function()
	for _, name in ipairs(Clips.Stage1Order) do
		local sampled = Player:sampleClip(name)
		for i = 2, #sampled.frames do
			local a, b = sampled.frames[i - 1].time, sampled.frames[i].time
			check(b > a, name .. " times not sorted at " .. i)
			near(b - a, 1 / 30, 1e-9, name .. " spacing at " .. i)
		end
	end
end)

test("sample: idle loop point matches (frame 30 == frame 0)", function()
	local sampled = Player:sampleClip("idle_heavy_v81")
	local first, last = sampled.frames[1], sampled.frames[#sampled.frames]
	for _, def in ipairs(Clips.Joints) do
		for _, axis in ipairs({ "x", "y", "z" }) do
			near(last.joints[def.joint][axis], first.joints[def.joint][axis], 1e-6, "idle loop " .. def.joint .. " " .. axis)
		end
	end
	near(last.offset.y, first.offset.y, 1e-9, "idle loop offset y")
end)

test("sample: walk loop point matches (frame 24 == frame 0)", function()
	local sampled = Player:sampleClip("walk_heavy_v81")
	local first, last = sampled.frames[1], sampled.frames[#sampled.frames]
	for _, def in ipairs(Clips.Joints) do
		for _, axis in ipairs({ "x", "y", "z" }) do
			near(last.joints[def.joint][axis], first.joints[def.joint][axis], 1e-6, "walk loop " .. def.joint .. " " .. axis)
		end
	end
	near(last.offset.y, first.offset.y, 1e-9, "walk loop offset y")
end)

test("sample: every sampled frame has all 15 joints and stays inside R15 limits", function()
	for _, name in ipairs(Clips.Stage1Order) do
		local sampled = Player:sampleClip(name)
		for _, frame in ipairs(sampled.frames) do
			local count = 0
			for _ in pairs(frame.joints) do
				count += 1
			end
			eq(count, 15, name .. " frame " .. frame.frame .. " joint count")
			for _, def in ipairs(Clips.Joints) do
				local j = frame.joints[def.joint]
				check(j ~= nil, name .. " frame " .. frame.frame .. " missing " .. def.joint)
				for _, axis in ipairs({ "x", "y", "z" }) do
					check(math.abs(j[axis]) <= def.limit + 0.5, string.format("%s frame %d %s %s over limit", name, frame.frame, def.joint, axis))
				end
			end
		end
	end
end)

test("sample: easing names are all known and dense", function()
	for _, name in ipairs(Clips.Stage1Order) do
		local sampled = Player:sampleClip(name)
		for i = 2, #sampled.frames do
			check(Clips.EasingTokens[sampled.frames[i].easing] ~= nil, name .. " bad easing at " .. i)
		end
	end
	for easingName in pairs(Clips.EasingTokens) do
		near(AnimationPlayer.ease(easingName, 0), 0, 1e-9, easingName .. " at 0")
		near(AnimationPlayer.ease(easingName, 1), 1, 1e-9, easingName .. " at 1")
	end
end)

test("sample: motion is eased, not linear, in the walk drop segment", function()
	-- Frame 1 is between key 0 (Linear) and key 3 (QuadIn): QuadIn makes the first frame move less than linear.
	local sampled = Player:sampleClip("walk_heavy_v81")
	local a, b, c = sampled.frames[1].offset.y, sampled.frames[2].offset.y, sampled.frames[4].offset.y
	local linearStep = (c - a) / 3
	check(math.abs(b - a) < math.abs(linearStep), "first frame after contact must ease in (QuadIn)")
end)

test("weight: heavy walk drops at least 0.12 studs while idle stays within 0.06", function()
	local walkMin, idleMin = 0, 0
	for _, frame in ipairs(Player:sampleClip("walk_heavy_v81").frames) do
		walkMin = math.min(walkMin, frame.offset.y)
	end
	for _, frame in ipairs(Player:sampleClip("idle_heavy_v81").frames) do
		idleMin = math.min(idleMin, frame.offset.y)
	end
	check(walkMin <= -0.12, string.format("walk Root drop %.3f must be <= -0.12", walkMin))
	check(idleMin >= -0.06, string.format("idle Root drop %.3f must be >= -0.06", idleMin))
end)

test("weight: walk arms swing opposite and opposite the front leg at contact", function()
	local frame = Player:samplePose("walk_heavy_v81", 0)
	check(frame.joints.LeftShoulder.x * frame.joints.RightShoulder.x < 0, "arms must swing opposite")
	check(frame.joints.LeftHip.x * frame.joints.RightHip.x < 0, "legs must swing opposite")
	check(frame.joints.LeftShoulder.x * frame.joints.LeftHip.x < 0, "left arm must oppose left leg")
end)

test("weight: walk frame 12 mirrors frame 0 left/right", function()
	local a = Player:samplePose("walk_heavy_v81", 0)
	local b = Player:samplePose("walk_heavy_v81", 12)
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
	near(b.offset.y, a.offset.y, 1e-9, "mirror offset y")
end)

-- ===== Validation =====

test("validate: both clips pass with no issues", function()
	for _, name in ipairs(Clips.Stage1Order) do
		local issues = Player:validate(name)
		eq(#issues, 0, name .. " issues: " .. table.concat(issues, "; "))
	end
end)

test("validate: rejects a clip with a missing limb, bad limit, unknown joint and broken loop", function()
	local broken = {
		Fps = 30,
		Joints = Clips.Joints,
		EasingTokens = Clips.EasingTokens,
		Clips = {
			bad = {
				name = "bad",
				frames = 2,
				loop = true,
				priority = "Idle",
				keys = {
					{ frame = 0, easing = "Linear", offset = { y = 0 }, joints = {} },
					{ frame = 2, easing = "Nope", offset = { y = 0 }, joints = {} },
				},
			},
		},
	}
	local p = AnimationPlayer.new(broken)
	local issues = p:validate("bad")
	check(#issues > 8, "broken clip must report several issues")
	local text = table.concat(issues, "\n")
	check(string.find(text, "missing joint Root", 1, true) ~= nil, "missing joint not reported")
	check(string.find(text, "unknown easing", 1, true) ~= nil, "easing not reported")
	check(string.find(text, "unknown clip", 1, true) == nil, "clip exists")
	eq(#p:validate("ghost") > 0, true, "unknown clip must fail")
	-- limit + unknown joint
	local limitClips = {
		Fps = 30,
		Joints = Clips.Joints,
		EasingTokens = Clips.EasingTokens,
		Clips = {
			bad = {
				name = "bad",
				frames = 1,
				loop = false,
				priority = "Idle",
				keys = {
					{ frame = 0, easing = "Linear", offset = { y = 0 }, joints = { Neck = { x = 99, y = 0, z = 0 }, Tail = { x = 0, y = 0, z = 0 } } },
					{ frame = 1, easing = "Linear", offset = { y = 0 }, joints = { Neck = { x = 0, y = 0, z = 0 } } },
				},
			},
		},
	}
	local text2 = table.concat(AnimationPlayer.new(limitClips):validate("bad"), "\n")
	check(string.find(text2, "over limit", 1, true) ~= nil, "limit not reported")
	check(string.find(text2, "unknown joint Tail", 1, true) ~= nil, "unknown joint not reported")
end)

-- ===== rbxmx =====

test("rbxmx: idle is a looping Idle KeyframeSequence with 31 keyframes x 16 poses", function()
	local parsed = parseRbxmx(Player:toRbxmx("idle_heavy_v81"))
	eq(parsed.name, "idle_heavy_v81", "name")
	eq(parsed.loop, true, "loop")
	eq(parsed.priority, 0, "priority Idle")
	eq(#parsed.keyframes, 31, "keyframes")
	for i, kf in ipairs(parsed.keyframes) do
		eq(kf.count, 16, "poses at keyframe " .. i)
		near(kf.time, (i - 1) / 30, 1e-6, "time at keyframe " .. i)
	end
end)

test("rbxmx: walk is a looping Movement KeyframeSequence with 25 keyframes x 16 poses", function()
	local parsed = parseRbxmx(Player:toRbxmx("walk_heavy_v81"))
	eq(parsed.name, "walk_heavy_v81", "name")
	eq(parsed.loop, true, "loop")
	eq(parsed.priority, 1, "priority Movement")
	eq(#parsed.keyframes, 25, "keyframes")
	for i, kf in ipairs(parsed.keyframes) do
		eq(kf.count, 16, "poses at keyframe " .. i)
	end
end)

test("rbxmx: every Pose uses an R15 part name (never a joint name) and no limb is missing", function()
	for _, name in ipairs(Clips.Stage1Order) do
		local parsed = parseRbxmx(Player:toRbxmx(name))
		for i, kf in ipairs(parsed.keyframes) do
			for partName in pairs(kf.poses) do
				check(PART_SET[partName] == true, name .. " keyframe " .. i .. " bad pose name " .. tostring(partName))
				check(JOINT_SET[partName] == nil, name .. " keyframe " .. i .. " uses joint name as pose " .. partName)
			end
			for _, partName in ipairs(Clips.Parts) do
				check(kf.poses[partName] ~= nil, name .. " keyframe " .. i .. " missing pose " .. partName)
			end
		end
	end
end)

test("rbxmx: first and last keyframe poses match for both loops", function()
	for _, name in ipairs(Clips.Stage1Order) do
		local parsed = parseRbxmx(Player:toRbxmx(name))
		local first, last = parsed.keyframes[1], parsed.keyframes[#parsed.keyframes]
		for _, partName in ipairs(Clips.Parts) do
			for c = 1, 12 do
				near(last.poses[partName][c], first.poses[partName][c], 1e-5, name .. " " .. partName .. " comp " .. c)
			end
		end
	end
end)

test("rbxmx: pose rotations stay inside R15 joint limits", function()
	for _, name in ipairs(Clips.Stage1Order) do
		local parsed = parseRbxmx(Player:toRbxmx(name))
		for _, kf in ipairs(parsed.keyframes) do
			for _, def in ipairs(Clips.Joints) do
				local cf = kf.poses[def.part]
				-- trace = 1 + 2 cos(angle); bound by tracing (cos(limit)) for a rough axis check.
				local trace = cf[4] + cf[8] + cf[12]
				check(trace > -3.01 and trace < 3.01, "non-orthonormal pose rotation on " .. def.joint)
				local c = math.max(-1, math.min(1, (trace - 1) / 2))
				local angle = math.deg(math.acos(c))
				check(angle <= def.limit + 1.0, string.format("%s %s rotated %.1f deg over limit %d", name, def.joint, angle, def.limit))
			end
		end
	end
end)

test("rbxmx: euler (rx,ry,rz) produces the same rotation as Roblox CFrame.Angles", function()
	for _, sample in ipairs({ { 12, -5, 7 }, { -24, 4, -5 }, { 30, 0, 0 }, { 0, 15, 0 } }) do
		local m = AnimationPlayer.rotMatrix(sample[1], sample[2], sample[3])
		local cf = roblox.CFrame.Angles(math.rad(sample[1]), math.rad(sample[2]), math.rad(sample[3]))
		local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		local expected = { r00, r01, r02, r10, r11, r12, r20, r21, r22 }
		for i = 1, 9 do
			near(m[i], expected[i], 1e-6, string.format("euler %d,%d,%d comp %d", sample[1], sample[2], sample[3], i))
		end
	end
end)

-- ===== Roblox instance build + rig load =====

test("instance: buildKeyframeSequence matches the rbxmx facts", function()
	local seq = Player:buildKeyframeSequence("idle_heavy_v81")
	eq(seq.ClassName, "KeyframeSequence", "class")
	eq(seq.Name, "idle_heavy_v81", "name")
	eq(seq.Loop, true, "loop")
	eq(seq.Priority, roblox.Enum.AnimationPriority.Idle, "priority")
	local keys = {}
	for _, c in ipairs(seq:GetChildren()) do
		if c.ClassName == "Keyframe" then
			table.insert(keys, c)
		end
	end
	eq(#keys, 31, "keyframe count")
	local poseCount = 0
	for _, c in ipairs(keys[1]:GetChildren()) do
		if c.ClassName == "Pose" then
			poseCount += 1
		end
	end
	eq(poseCount, 16, "poses in first keyframe")
end)

test("rig: R15 rig passes rigIssues", function()
	local rig = buildRig()
	eq(#Player:rigIssues(rig), 0, "rig issues")
end)

test("rig: each Stage 1 clip loads on an R15 rig Animator", function()
	local ids = { idle_heavy_v81 = "rbxassetid://1001", walk_heavy_v81 = "rbxassetid://1002" }
	for _, name in ipairs(Clips.Stage1Order) do
		local rig = buildRig()
		local record, err = Player:prepareRig(rig, name, ids)
		check(record ~= nil, "prepareRig failed: " .. tostring(err))
		eq(record.animation.ClassName, "Animation", "animation class")
		eq(record.animation.Name, name, "animation name")
		eq(record.animation.AnimationId, ids[name], "animation id")
		eq(record.animation.Parent, record.animator, "animation parent is Animator")
		eq(record.animator.ClassName, "Animator", "animator class")
		eq(record.clip.frames, Clips.Clips[name].frames, "clip frames")
		eq(record.animation.Parent.Parent.ClassName, "Humanoid", "animator parent is Humanoid")
		-- No duplicate Animation on a second load.
		Player:prepareRig(rig, name, ids)
		local count = 0
		for _, c in ipairs(record.animator:GetChildren()) do
			if c.Name == name then
				count += 1
			end
		end
		eq(count, 1, "animation reused on reload")
	end
end)

test("rig: loadRig loads both clips and creates an Animator when missing", function()
	local rig = buildRig({ noAnimator = true })
	local ids = { idle_heavy_v81 = "rbxassetid://1001", walk_heavy_v81 = "rbxassetid://1002" }
	local records = Player:loadRig(rig, { "idle_heavy_v81", "walk_heavy_v81" }, ids)
	eq(records.idle_heavy_v81 ~= nil, true, "idle record")
	eq(records.walk_heavy_v81 ~= nil, true, "walk record")
	local hum = rig:FindFirstChildOfClass("Humanoid")
	check(hum:FindFirstChildOfClass("Animator") ~= nil, "Animator was created under the Humanoid")
end)

test("rig: missing joint, asset id and unknown clip are rejected", function()
	local ids = { idle_heavy_v81 = "rbxassetid://1001" }
	local noJoint = buildRig({ missingJoint = "LeftElbow" })
	local record, err = Player:prepareRig(noJoint, "idle_heavy_v81", ids)
	eq(record, nil, "missing joint must fail")
	check(string.find(tostring(err), "missing R15 Motor6D LeftElbow", 1, true) ~= nil, "error names the joint")

	local noPart = buildRig({ missingPart = "Head" })
	local record2, err2 = Player:prepareRig(noPart, "idle_heavy_v81", ids)
	eq(record2, nil, "missing part must fail")
	check(string.find(tostring(err2), "missing R15 part Head", 1, true) ~= nil, "error names the part")

	local good = buildRig()
	local record3, err3 = Player:prepareRig(good, "walk_heavy_v81", ids)
	eq(record3, nil, "missing asset id must fail")
	check(string.find(tostring(err3), "no uploaded asset id", 1, true) ~= nil, "error names the asset id")

	local record4, err4 = Player:prepareRig(good, "mystery", ids)
	eq(record4, nil, "unknown clip must fail")
	check(string.find(tostring(err4), "unknown clip", 1, true) ~= nil, "error names the clip")
end)

test("rig: play and stopAll use Animator tracks safely", function()
	local rig = buildRig()
	local ids = { idle_heavy_v81 = "rbxassetid://1001", walk_heavy_v81 = "rbxassetid://1002" }
	local records = Player:loadRig(rig, { "idle_heavy_v81", "walk_heavy_v81" }, ids)
	-- Lune has no Animator:LoadAnimation, so the track is nil and play returns false (no crash).
	eq(Player:play(records, "idle_heavy_v81"), false, "no track -> false")
	eq(Player:play(records, "ghost"), false, "missing clip -> false")
	eq(Player:play({}, "idle_heavy_v81"), false, "empty records -> false")
	-- Fake track path in Roblox: verify play calls Play/AdjustSpeed/Stop.
	local events = {}
	local track
	track = {
		IsPlaying = false,
		Play = function(_, fade, weight, speed)
			table.insert(events, string.format("play:%s:%.2f", tostring(fade), speed or 1))
			track.IsPlaying = true
		end,
		AdjustSpeed = function(_, speed)
			table.insert(events, string.format("speed:%.2f", speed))
		end,
		Stop = function(_, fade)
			table.insert(events, string.format("stop:%s", tostring(fade)))
			track.IsPlaying = false
		end,
	}
	local fake = {
		idle_heavy_v81 = { clip = Clips.Clips.idle_heavy_v81, track = track },
		walk_heavy_v81 = { clip = Clips.Clips.walk_heavy_v81, track = { IsPlaying = false, Stop = function() end } },
	}
	eq(Player:play(fake, "idle_heavy_v81", 1.5, 0.25), true, "fake track plays")
	eq(events[1], "play:0.25:1.50", "first play")
	eq(Player:play(fake, "idle_heavy_v81", 2.0, 0.25), true, "looping track retunes")
	eq(events[2], "speed:2.00", "loop retune adjusts speed")
	-- The playing idle track is stopped before the walk track plays.
	fake.walk_heavy_v81.track.Stop = function(_, fade)
		table.insert(events, string.format("stop:%s", tostring(fade)))
	end
	fake.walk_heavy_v81.track.Play = function(_, fade, weight, speed)
		table.insert(events, string.format("play:%s:%.2f", tostring(fade), speed or 1))
	end
	fake.walk_heavy_v81.track.AdjustSpeed = function() end
	eq(Player:play(fake, "walk_heavy_v81"), true, "second clip plays")
	eq(events[3], "stop:0.1", "previous track stops first")
	eq(events[4], "play:0.25:1.00", "second clip play")
	Player:stopAll(fake)
end)

test("source: AnimationPlayer uses Animator:LoadAnimation only and invents no asset ids", function()
	local src = fs.readFile("animv81/AnimationPlayer.luau")
	check(string.find(src, "animator:LoadAnimation(anim)", 1, true) ~= nil, "must load through Animator:LoadAnimation")
	check(string.find(src, "Humanoid:LoadAnimation", 1, true) == nil, "must not use Humanoid:LoadAnimation")
	check(string.find(src, ":LoadAnimation", 1, true) ~= nil, "LoadAnimation call present")
	local clipSrc = fs.readFile("animv81/anim_v81_clips.luau")
	check(string.find(clipSrc, "rbxassetid://", 1, true) == nil, "clip data must not carry placeholder asset ids")
	-- In code (non-comment lines) the only :LoadAnimation call is on the Animator.
	local codeCalls = 0
	for line in string.gmatch(src, "[^\n]+") do
		if string.sub(line, 1, 2) ~= "--" and string.find(line, ":LoadAnimation", 1, true) ~= nil then
			codeCalls += 1
			check(string.find(line, "animator:LoadAnimation", 1, true) ~= nil, "LoadAnimation sits on animator")
		end
	end
	eq(codeCalls, 1, "single LoadAnimation call site")
end)

-- ===== Upload ids and place wiring (0.85.0) =====

test("ids: all 16 clips are Approved in group 5809182 with exact display names and matching rbxmx/catalog/place ids", function()
	local ids = serde.decode("json", fs.readFile("animv81/asset_ids.json"))
	eq(ids.group, "5809182", "group")
	eq(#ids.clips, 16, "clip count covers stages 1-4")
	local Base = getfenv(0)
	local catalogPath = "extracted/ServerStorage.AnimCatalog.luau"
	local chunk = assert(loadstring(fs.readFile(catalogPath), "@" .. catalogPath))
	setfenv(chunk, setmetatable({}, { __index = Base }))
	local Catalog = chunk()
	local expected = {
		idle_heavy_v81 = true,
		walk_heavy_v81 = true,
		hatch_pop_v81 = true,
		hatch_land_v81 = true,
		celebrate_v81 = true,
		carry_card_v81 = true,
		guardian_wake_v81 = true,
		guardian_roar_v81 = true,
		guardian_chase_v81 = true,
		guardian_catch_v81 = true,
		player_sprint_heavy_v81 = true,
		player_slide_heavy_v81 = true,
		player_dodge_heavy_v81 = true,
		player_wall_run_v81 = true,
		player_land_heavy_v81 = true,
		player_double_jump_v81 = true,
	}
	local seen = {}
	for _, entry in ipairs(ids.clips) do
		check(expected[entry.name] == true, "unexpected or missing stage clip " .. tostring(entry.name))
		check(not seen[entry.name], "duplicate clip " .. tostring(entry.name))
		seen[entry.name] = true
		check(Clips.Clips[entry.name] ~= nil, "unknown clip " .. tostring(entry.name))
		check(type(entry.id) == "string" and string.match(entry.id, "^%d+$") ~= nil, entry.name .. " numeric id")
		eq(entry.assetId, "rbxassetid://" .. entry.id, entry.name .. " assetId")
		eq(entry.assetType, "Animation", entry.name .. " asset type")
		eq(entry.groupId, "5809182", entry.name .. " group id")
		eq(entry.moderationState, "Approved", entry.name .. " moderation")
		eq(entry.displayName, entry.name, entry.name .. " display name")
		eq(entry.frames, Clips.Clips[entry.name].frames, entry.name .. " frames")
		near(entry.length, Clips.Clips[entry.name].frames / Clips.Fps, 1e-9, entry.name .. " length")
		eq(entry.loop, Clips.Clips[entry.name].loop, entry.name .. " loop")
		eq(entry.priority, Clips.Clips[entry.name].priority, entry.name .. " priority")
		eq(entry.naturalSpeed, Clips.Clips[entry.name].naturalSpeed, entry.name .. " natural speed")
		eq(entry.rig, Clips.Clips[entry.name].rig, entry.name .. " rig")
		check(type(entry.rbxmxSha256) == "string" and string.match(entry.rbxmxSha256, "^%x+$") ~= nil, entry.name .. " rbxmx sha")
		check(fs.isFile("animv81/out/rbxmx/" .. entry.name .. ".rbxmx"), entry.name .. " rbxmx exists")
		-- The catalog in the place carries the same id, assetId, frames, length and flags.
		local catalogClip = Catalog.Clips[entry.name]
		check(catalogClip ~= nil, entry.name .. " catalog clip exists")
		eq(catalogClip.id, tonumber(entry.id), entry.name .. " catalog id")
		eq(catalogClip.assetId, entry.assetId, entry.name .. " catalog assetId")
		eq(Catalog.Ids[entry.name], tonumber(entry.id), entry.name .. " catalog Ids map")
		eq(catalogClip.frames, entry.frames, entry.name .. " catalog frames")
		near(catalogClip.length, entry.length, 1e-9, entry.name .. " catalog length")
		eq(catalogClip.loop, entry.loop, entry.name .. " catalog loop")
		eq(catalogClip.priority, entry.priority, entry.name .. " catalog priority")
		eq(catalogClip.rig, entry.rig, entry.name .. " catalog rig")
		eq(catalogClip.naturalSpeed, entry.naturalSpeed, entry.name .. " catalog natural speed")
	end
	eq(seen.idle_heavy_v81, true, "idle_heavy_v81 recorded")
	eq(seen.guardian_catch_v81, true, "guardian_catch_v81 recorded")
	eq(seen.player_double_jump_v81, true, "player_double_jump_v81 recorded")
	-- The active stage 4 player clips carry their approved ids in PlayerAnimLogic.
	local logic = fs.readFile("extracted/ReplicatedStorage.PlayerAnimLogic.luau")
	for _, name in ipairs({ "player_sprint_heavy_v81", "player_slide_heavy_v81", "player_dodge_heavy_v81", "player_wall_run_v81", "player_land_heavy_v81", "player_double_jump_v81" }) do
		local found = false
		for _, entry in ipairs(ids.clips) do
			if entry.name == name then
				found = true
				check(string.find(logic, name .. " = {", 1, true) ~= nil, name .. " logic entry")
				check(string.find(logic, "id = " .. entry.id, 1, true) ~= nil, name .. " logic id " .. entry.id)
			end
		end
		check(found, name .. " in asset_ids")
	end
end)

test("wiring: AnimCatalog maps unit idle and walk to the approved heavy ids and keeps the stock fallback", function()
	local Base = getfenv(0)
	local catalogPath = "extracted/ServerStorage.AnimCatalog.luau"
	local chunk = assert(loadstring(fs.readFile(catalogPath), "@" .. catalogPath))
	setfenv(chunk, setmetatable({}, { __index = Base }))
	local Catalog = chunk()
	local ids = serde.decode("json", fs.readFile("animv81/asset_ids.json"))
	local byName = {}
	for _, entry in ipairs(ids.clips) do
		byName[entry.name] = entry
	end
	local idleName, idleCustom = Catalog.unitClipFor("idle", false, false)
	local walkName, walkCustom = Catalog.unitClipFor("walk", false, false)
	eq(idleName, "idle_heavy_v81", "idle clip")
	eq(idleCustom, true, "idle is custom")
	eq(walkName, "walk_heavy_v81", "walk clip")
	eq(walkCustom, true, "walk is custom")
	eq(Catalog.unitClipFor("idle", false, true), "idle_heavy_v81", "idle toggle uses the same heavy idle")
	eq(Catalog.unitClipFor("walk", true, false), "walk_heavy_v81", "walk ignores the run flag")
	eq(Catalog.unitClipFor("run", true, false), "run_fast", "run keeps run_fast")
	eq(Catalog.StockFallback.idle, "idle", "stock idle fallback kept")
	eq(Catalog.StockFallback.walk, "walk", "stock walk fallback kept")
	eq(Catalog.assetId("idle_heavy_v81"), byName.idle_heavy_v81.assetId, "idle id matches upload")
	eq(Catalog.assetId("walk_heavy_v81"), byName.walk_heavy_v81.assetId, "walk id matches upload")
	check(table.find(Catalog.UnitClips, "idle_heavy_v81") ~= nil, "idle_heavy_v81 in UnitClips")
	check(table.find(Catalog.UnitClips, "walk_heavy_v81") ~= nil, "walk_heavy_v81 in UnitClips")
	check(Catalog.Clips.idle_breathe ~= nil and Catalog.Clips.idle_look ~= nil and Catalog.Clips.walk_bouncy ~= nil, "old clips kept")
	-- The place loader uses the Animator path, never the legacy Humanoid loader.
	local loader = fs.readFile("extracted/ReplicatedStorage.R15AnimClips.luau")
	check(string.find(loader, "animator:LoadAnimation(anim)", 1, true) ~= nil, "R15AnimClips uses Animator:LoadAnimation")
	check(string.find(loader, "Humanoid:LoadAnimation", 1, true) == nil, "R15AnimClips must not use Humanoid:LoadAnimation")
	local hatch = fs.readFile("extracted/ServerScriptService.HatchServer.luau")
	check(string.find(hatch, "Humanoid:LoadAnimation", 1, true) == nil, "HatchServer must not use Humanoid:LoadAnimation")
	check(string.find(hatch, "stockKey", 1, true) ~= nil, "HatchServer keeps the stock fallback path")
end)

-- ===== Previews =====
test("previews: idle and walk side-view contact sheets exist", function()
	check(fs.isFile("../promo/anim_v81/idle_heavy_v81_contact.png"), "idle contact sheet missing")
	check(fs.isFile("../promo/anim_v81/walk_heavy_v81_contact.png"), "walk contact sheet missing")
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
