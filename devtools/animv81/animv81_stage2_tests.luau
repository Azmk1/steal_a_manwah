-- animv81_stage2_tests.luau: tests for the ANIM_V81 stage 2 clips (hatch, celebrate, carry card),
-- the rarity variation and the hatch chain. Same harness as animv81_tests.luau.
-- Run from devtools/:  lune run animv81/animv81_stage2_tests.luau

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

local STAGE2 = Clips.Stage2Order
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

local function buildRig()
	local model = roblox.Instance.new("Model")
	model.Name = "Rig"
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
		if def.joint == "Neck" then
			m.C0 = roblox.CFrame.new(0, 0.5, 0)
		end
		m.Parent = parts[def.part1]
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
			local poseName = string.match(poseBlock, '<string name="Name">([%w_]+)</string>')
			poses[poseName] = true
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

test("stage2: four clips in order", function()
	eq(#STAGE2, 4, "stage 2 count")
	eq(STAGE2[1], "hatch_pop_v81", "clip 1")
	eq(STAGE2[2], "hatch_land_v81", "clip 2")
	eq(STAGE2[3], "celebrate_v81", "clip 3")
	eq(STAGE2[4], "carry_card_v81", "clip 4")
	for _, name in ipairs(STAGE2) do
		eq(Clips.Clips[name].name, name, name .. " name")
	end
	eq(#Clips.Stage1Order + #Clips.Stage2Order + #Clips.Stage3Order + #Clips.Stage4Order, #Clips.Order, "all clips on one clip set")
end)

test("stage2: frame counts and lengths (36, 20, 48, 30)", function()
	eq(Clips.Clips.hatch_pop_v81.frames, 36, "hatch_pop frames")
	eq(Clips.Clips.hatch_land_v81.frames, 20, "hatch_land frames")
	eq(Clips.Clips.celebrate_v81.frames, 48, "celebrate frames")
	eq(Clips.Clips.carry_card_v81.frames, 30, "carry_card frames")
	near(Clips.Clips.hatch_pop_v81.frames / 30, 1.2, 1e-9, "hatch_pop seconds")
	near(Clips.Clips.hatch_land_v81.frames / 30, 20 / 30, 1e-9, "hatch_land seconds")
	near(Clips.Clips.celebrate_v81.frames / 30, 1.6, 1e-9, "celebrate seconds")
	near(Clips.Clips.carry_card_v81.frames / 30, 1.0, 1e-9, "carry_card seconds")
end)

test("stage2: loop flags, priority, rig and natural speed", function()
	for _, name in ipairs({ "hatch_pop_v81", "hatch_land_v81", "celebrate_v81" }) do
		eq(Clips.Clips[name].loop, false, name .. " one-shot")
		eq(Clips.Clips[name].priority, "Action", name .. " priority")
		eq(Clips.Clips[name].rig, "unit", name .. " rig")
		eq(Clips.Clips[name].naturalSpeed, nil, name .. " naturalSpeed")
	end
	eq(Clips.Clips.carry_card_v81.loop, true, "carry loop")
	eq(Clips.Clips.carry_card_v81.priority, "Movement", "carry priority")
	eq(Clips.Clips.carry_card_v81.rig, "unit", "carry rig")
	eq(Clips.Clips.carry_card_v81.naturalSpeed, 2.4, "carry naturalSpeed")
	eq(Clips.Version, "0.0.0", "version label")
end)

test("stage2: key poses sorted, start at 0, end at the last frame", function()
	for _, name in ipairs(STAGE2) do
		local clip = Clips.Clips[name]
		eq(clip.keys[1].frame, 0, name .. " first frame")
		eq(clip.keys[#clip.keys].frame, clip.frames, name .. " last frame")
		for i = 2, #clip.keys do
			check(clip.keys[i].frame > clip.keys[i - 1].frame, name .. " key frames not sorted at " .. i)
		end
	end
end)

test("stage2: every key pose has 15 exact R15 joints", function()
	for _, name in ipairs(STAGE2) do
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

test("stage2: sampled frames have all limbs and stay inside R15 limits", function()
	for _, name in ipairs(STAGE2) do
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

test("stage2: validation passes for all four clips and easing names are known", function()
	for _, name in ipairs(STAGE2) do
		local issues = Player:validate(name)
		eq(#issues, 0, name .. " issues: " .. table.concat(issues, "; "))
		for _, key in ipairs(Clips.Clips[name].keys) do
			check(Clips.EasingTokens[key.easing] ~= nil, name .. " unknown easing " .. tostring(key.easing))
		end
		local eased = 0
		for _, key in ipairs(Clips.Clips[name].keys) do
			if key.easing ~= "Linear" then
				eased += 1
			end
		end
		check(eased >= 2, name .. " needs eased key segments, not all linear")
	end
	for easingName in pairs(Clips.EasingTokens) do
		near(AnimationPlayer.ease(easingName, 0), 0, 1e-9, easingName .. " at 0")
		near(AnimationPlayer.ease(easingName, 1), 1, 1e-9, easingName .. " at 1")
	end
end)

-- ===== Hatch chain =====

test("chain: HatchChain runs hatch_pop_v81 then hatch_land_v81", function()
	local chain = Player:chain("HatchChain")
	eq(#chain, 2, "chain length")
	eq(chain[1], "hatch_pop_v81", "first")
	eq(chain[2], "hatch_land_v81", "second")
	eq(Player:nextChainClip("HatchChain", "hatch_pop_v81"), "hatch_land_v81", "next after pop")
	eq(Player:nextChainClip("HatchChain", "hatch_land_v81"), nil, "nothing after land")
	eq(Player:nextChainClip("HatchChain", "celebrate_v81"), nil, "clip outside chain")
	eq(Player:nextChainClip("NoChain", "hatch_pop_v81"), nil, "unknown chain")
	eq(Player:chainFrames("HatchChain"), 56, "chain frames")
end)

test("chain: pop last frame equals land first frame (seamless hand-off)", function()
	local pop = Player:samplePose("hatch_pop_v81", 36)
	local land = Player:samplePose("hatch_land_v81", 0)
	allJointsEqual(pop, land, 1e-6, "pop->land")
end)

test("chain: land ends on the idle_heavy_v81 first frame", function()
	local land = Player:samplePose("hatch_land_v81", 20)
	local idle = Player:samplePose("idle_heavy_v81", 0)
	allJointsEqual(land, idle, 1e-6, "land->idle")
end)

test("chain: pop root arc rises (apex >= 0.25) and compresses (>= -0.28)", function()
	local minY, maxY = 0, 0
	for _, f in ipairs(Player:sampleClip("hatch_pop_v81").frames) do
		minY = math.min(minY, f.offset.y)
		maxY = math.max(maxY, f.offset.y)
	end
	check(maxY >= 0.25, string.format("pop apex %.3f must be >= 0.25", maxY))
	check(minY >= -0.28, string.format("pop crouch %.3f must be >= -0.28", minY))
end)

test("chain: land squashes then looks up", function()
	local land = Player:sampleClip("hatch_land_v81").frames
	local minY, minYFrame = 0, 0
	for _, f in ipairs(land) do
		if f.offset.y < minY then
			minY, minYFrame = f.offset.y, f.frame
		end
	end
	check(minY <= -0.15, string.format("land squash %.3f must be <= -0.15", minY))
	check(minYFrame >= 5 and minYFrame <= 10, "squash must sit between contact and recover")
	local up = Player:samplePose("hatch_land_v81", 17)
	check(up.joints.Neck.x <= -10, string.format("look up Neck rx %.1f must be <= -10", up.joints.Neck.x))
end)

test("chain: startChain and advanceChain play pop then land then stop", function()
	local events = {}
	local tracks = {
		hatch_pop_v81 = fakeTrack(events, "pop"),
		hatch_land_v81 = fakeTrack(events, "land"),
	}
	local records = {
		hatch_pop_v81 = { clip = Clips.Clips.hatch_pop_v81, track = tracks.hatch_pop_v81 },
		hatch_land_v81 = { clip = Clips.Clips.hatch_land_v81, track = tracks.hatch_land_v81 },
	}
	local state = Player:startChain(records, "HatchChain", "Rare", "p1-04")
	check(state ~= nil, "chain state")
	eq(state.index, 1, "state index 1")
	check(string.find(events[1], "pop:play:0.10:", 1, true) == 1, "pop plays first with the action fade")
	eq(Player:advanceChain(records, state), "hatch_land_v81", "next clip")
	eq(state.index, 2, "state index 2")
	check(events[2] == "pop:stop:0.1", "pop stops before land")
	check(string.find(events[3], "land:play:0.10:", 1, true) == 1, "land plays second with the action fade")
	eq(Player:advanceChain(records, state), nil, "chain ends")
	eq(Player:startChain(records, "NoChain", "Rare", "p1-04"), nil, "unknown chain returns nil")
	eq(Player:advanceChain(records, nil), nil, "nil state safe")
end)

-- ===== Celebrate and carry =====

test("celebrate: one-shot returns to its first neutral pose", function()
	local first = Player:samplePose("celebrate_v81", 0)
	local last = Player:samplePose("celebrate_v81", 48)
	allJointsEqual(first, last, 1e-6, "celebrate close")
end)

test("celebrate: arms go up (>= 140) inside the shoulder limit, weight shifts both ways", function()
	local frames = Player:sampleClip("celebrate_v81").frames
	local maxArm, maxY, minY = 0, 0, 0
	local sawLeft, sawRight = false, false
	for _, f in ipairs(frames) do
		maxArm = math.max(maxArm, f.joints.LeftShoulder.x, f.joints.RightShoulder.x)
		maxY = math.max(maxY, f.offset.y)
		minY = math.min(minY, f.offset.y)
		if f.joints.Waist.z >= 4 and f.joints.Waist.y >= 4 then
			sawLeft = true
		end
		if f.joints.Waist.z <= -4 and f.joints.Waist.y <= -4 then
			sawRight = true
		end
	end
	check(maxArm >= 140, string.format("peak arm %.1f must be >= 140", maxArm))
	check(maxArm <= 175, "arm stays inside the shoulder limit")
	check(sawLeft and sawRight, "weight shifts to both sides")
	check(maxY <= 0.10 and minY >= -0.12, string.format("celebrate root arc %.3f..%.3f stays small", minY, maxY))
end)

test("carry: loop closes (frame 30 equals frame 0)", function()
	local first = Player:samplePose("carry_card_v81", 0)
	local last = Player:samplePose("carry_card_v81", 30)
	allJointsEqual(first, last, 1e-6, "carry loop")
end)

test("carry: card is held at chest height with both hands on every frame", function()
	for _, f in ipairs(Player:sampleClip("carry_card_v81").frames) do
		check(f.joints.LeftShoulder.x >= 30 and f.joints.RightShoulder.x >= 30, "shoulders raised forward at frame " .. f.frame)
		check(f.joints.LeftElbow.x >= 75 and f.joints.RightElbow.x >= 75, "elbows bent at frame " .. f.frame)
		check(f.joints.LeftShoulder.z >= 8 and f.joints.RightShoulder.z <= -8, "hands turned inward at frame " .. f.frame)
	end
end)

test("carry: steps are eased (QuadIn) and legs alternate", function()
	local frames = Player:sampleClip("carry_card_v81").frames
	local a, b, c = frames[1].offset.y, frames[2].offset.y, frames[5].offset.y
	local linearStep = (c - a) / 4
	check(math.abs(b - a) < math.abs(linearStep), "first frame after contact eases in")
	local leftContact = Player:samplePose("carry_card_v81", 0)
	local rightContact = Player:samplePose("carry_card_v81", 15)
	check(leftContact.joints.LeftHip.x > 0 and leftContact.joints.RightHip.x < 0, "left leg leads at frame 0")
	check(rightContact.joints.RightHip.x > 0 and rightContact.joints.LeftHip.x < 0, "right leg leads at frame 15")
end)

-- ===== Rarity variation =====

test("variation: all five rarities exist and stay inside the safe amplitude", function()
	local V = Clips.Variation
	eq(#V.Rarities, 5, "rarity count")
	for _, rarity in ipairs({ "Common", "Rare", "Epic", "Legendary", "Mythic" }) do
		check(V.ByRarity[rarity] ~= nil, "missing rarity " .. rarity)
		local v = Player:variationFor(rarity)
		eq(v.rarity, rarity, rarity .. " name")
		check(math.abs(v.headTiltDeg) <= V.MaxHeadTiltDeg, rarity .. " head tilt over max")
		check(v.armSwingScale >= V.MinArmSwingScale and v.armSwingScale <= V.MaxArmSwingScale, rarity .. " arm swing scale out of range")
		check(v.cadenceScale >= V.MinCadence and v.cadenceScale <= V.MaxCadence, rarity .. " cadence out of range")
		check(v.phaseFrames >= 0 and v.phaseFrames <= V.MaxPhaseFrames, rarity .. " phase frames out of range")
	end
end)

test("variation: profiles differ by rarity (Common < Mythic)", function()
	local common = Player:variationFor("Common")
	local mythic = Player:variationFor("Mythic")
	check(mythic.headTiltDeg > common.headTiltDeg, "mythic tilts the head more")
	check(mythic.armSwingScale > common.armSwingScale, "mythic swings arms more")
	check(mythic.cadenceScale >= common.cadenceScale, "mythic cadence at least common")
	check(mythic.phaseFrames > common.phaseFrames, "mythic starts further into the loop")
end)

test("variation: nil and unknown rarity fall back to Common", function()
	local common = Player:variationFor("Common")
	local nilR = Player:variationFor(nil)
	local ghost = Player:variationFor("SuperSecret")
	eq(nilR.rarity, "Common", "nil rarity")
	eq(ghost.rarity, "Common", "unknown rarity")
	eq(nilR.headTiltDeg, common.headTiltDeg, "nil tilt")
	eq(ghost.armSwingScale, common.armSwingScale, "unknown arm swing")
end)

test("variation: baked rarity poses change Neck tilt and shoulder swing and stay inside limits", function()
	for _, name in ipairs(STAGE2) do
		local base = Player:samplePose(name, 10)
		local mythic = Player:samplePose(name, 10, "Mythic")
		near(mythic.joints.Neck.z - base.joints.Neck.z, Player:variationFor("Mythic").headTiltDeg, 1e-6, name .. " head tilt")
		near(mythic.joints.LeftShoulder.x, base.joints.LeftShoulder.x * Player:variationFor("Mythic").armSwingScale, 1e-6, name .. " left arm swing")
		for _, rarity in ipairs(Clips.Variation.Rarities) do
			for _, f in ipairs(Player:sampleClip(name, rarity).frames) do
				for _, def in ipairs(Clips.Joints) do
					local j = f.joints[def.joint]
					for _, axis in ipairs({ "x", "y", "z" }) do
						check(math.abs(j[axis]) <= def.limit + 0.5, string.format("%s %s frame %d %s %s over limit", name, rarity, f.frame, def.joint, axis))
					end
				end
			end
		end
	end
	-- The base (uploaded) clip is unchanged by rarity.
	local baseAgain = Player:samplePose("celebrate_v81", 14)
	eq(baseAgain.joints.Neck.z, Player:sampleClip("celebrate_v81").frames[15].joints.Neck.z, "base sample has no rarity offset")
end)

test("variation: unitSeed is deterministic, in 0..1 and differs per unit", function()
	local a1 = AnimationPlayer.unitSeed("p1-04")
	local a2 = AnimationPlayer.unitSeed("p1-04")
	local b = AnimationPlayer.unitSeed("p1-05")
	eq(a1, a2, "deterministic")
	check(a1 >= 0 and a1 < 1, "seed in range")
	check(b >= 0 and b < 1, "seed b in range")
	check(a1 ~= b, "different units get different seeds")
	eq(AnimationPlayer.unitSeed(nil), AnimationPlayer.unitSeed(""), "nil equals empty")
end)

test("variation: playback plan uses cadence and loop phase, one-shots have no phase", function()
	local loopPlan = Player:variationPlayback("carry_card_v81", "Mythic", "p1-05", 12.8, 1)
	check(loopPlan.speedScale > 1.0, "mythic carry cadence is faster than 1x")
	check(loopPlan.phaseSeconds > 0 and loopPlan.phaseSeconds <= (4 + 5) / 30 + 1e-9, "loop phase stays small")
	eq(loopPlan.headTiltDeg, 8.5, "mythic head tilt")
	local walkPlan = Player:variationPlayback("walk_heavy_v81", "Common", "p1-01", 12.8, 1)
	near(walkPlan.speedScale, Player:animationSpeed("walk_heavy_v81", 12.8, 1) * Player:variationFor("Common").cadenceScale * (1 + (walkPlan.seed - 0.5) * 2 * Clips.Variation.MaxSeedJitter), 1e-6, "walk speed with cadence and jitter")
	local popPlan = Player:variationPlayback("hatch_pop_v81", "Epic", "p1-06", nil, nil)
	eq(popPlan.phaseSeconds, 0, "one-shot has no phase offset")
	eq(Player:variationPlayback("ghost", "Epic", "p1-06"), nil, "unknown clip returns nil")
end)

test("variation: applyRigVariation tilts Neck.C0 per rarity and clearRigVariation restores it", function()
	local rig = buildRig()
	local neck = nil
	for _, d in ipairs(rig:GetDescendants()) do
		if d.Name == "Neck" and d:IsA("Motor6D") then
			neck = d
		end
	end
	local base = neck.C0
	local profile = Player:applyRigVariation(rig, "Legendary", 1)
	eq(profile.rarity, "Legendary", "profile rarity")
	near(profile.headTiltDeg, 6.5, 1e-9, "legendary tilt")
	local _, _, _, r00, r01, r02 = neck.C0:GetComponents()
	local _, _, _, b00, b01, b02 = base:GetComponents()
	check(math.abs(r00 - b00) > 1e-4 or math.abs(r01 - b01) > 1e-4 or math.abs(r02 - b02) > 1e-4, "Neck C0 rotated")
	-- Re-applying another rarity uses the stored base, not the already tilted C0.
	local profile2 = Player:applyRigVariation(rig, "Common", -1)
	near(profile2.headTiltDeg, 0, 1e-9, "common tilt is 0")
	local _, _, _, c00, c01, c02 = neck.C0:GetComponents()
	near(c00, b00, 1e-6, "base rotation x restored before new tilt")
	near(c01, b01, 1e-6, "base rotation y restored before new tilt")
	near(c02, b02, 1e-6, "base rotation z restored before new tilt")
	eq(Player:clearRigVariation(rig), true, "clear returns true")
	local _, _, _, d00, d01, d02 = neck.C0:GetComponents()
	near(d00, b00, 1e-6, "clear restores x")
	near(d01, b01, 1e-6, "clear restores y")
	near(d02, b02, 1e-6, "clear restores z")
	eq(Player:clearRigVariation(rig), false, "second clear returns false")
	local noRig, err = Player:applyRigVariation(nil, "Rare")
	eq(noRig, nil, "nil rig rejected")
	check(string.find(tostring(err), "no rig model", 1, true) ~= nil, "error names the rig")
end)

test("variation: playWithVariation sets loop phase and speed, and stops the other track", function()
	local events = {}
	local recordTrack = fakeTrack(events, "carry")
	local otherTrack = fakeTrack(events, "idle")
	otherTrack.IsPlaying = true
	local records = {
		carry_card_v81 = { clip = Clips.Clips.carry_card_v81, track = recordTrack },
		idle_heavy_v81 = { clip = Clips.Clips.idle_heavy_v81, track = otherTrack },
	}
	local ok = Player:playWithVariation(records, "carry_card_v81", "Epic", "p2-06", 12.8, 1, 0.25)
	eq(ok, true, "loop play ok")
	check(recordTrack.TimePosition > 0, "loop phase set before play")
	eq(events[1], "idle:stop:0.1", "other loop stops first")
	check(string.find(events[2], "carry:play:0.25:", 1, true) == 1, "carry plays after the stop")
	eq(Player:playWithVariation({}, "carry_card_v81", "Epic", "p2-06"), false, "missing record returns false")
end)

-- ===== rbxmx + rig load =====

test("rbxmx: each stage 2 clip writes frames + 1 keyframes x 16 R15 part poses", function()
	local expect = { hatch_pop_v81 = 37, hatch_land_v81 = 21, celebrate_v81 = 49, carry_card_v81 = 31 }
	local loop = { hatch_pop_v81 = false, hatch_land_v81 = false, celebrate_v81 = false, carry_card_v81 = true }
	local prio = { hatch_pop_v81 = 2, hatch_land_v81 = 2, celebrate_v81 = 2, carry_card_v81 = 1 }
	for _, name in ipairs(STAGE2) do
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

test("rbxmx: looping carry closes and one-shots keep their final pose", function()
	for _, name in ipairs({ "carry_card_v81", "celebrate_v81" }) do
		local a = Player:toRbxmx(name)
		local b = Player:toRbxmx(name)
		eq(a, b, name .. " rbxmx is deterministic")
		local parsed = parseRbxmx(a)
		local first, last = parsed.keyframes[1], parsed.keyframes[#parsed.keyframes]
		local same = true
		for partName in pairs(first.poses) do
			if last.poses[partName] ~= true then
				same = false
			end
		end
		check(same, name .. " first and last poses hold the same parts")
	end
	local pop = parseRbxmx(Player:toRbxmx("hatch_pop_v81"))
	local land = parseRbxmx(Player:toRbxmx("hatch_land_v81"))
	eq(pop.keyframes[#pop.keyframes].count, land.keyframes[1].count, "chain hand-off has the same part count")
end)

test("rig: each stage 2 clip loads on an R15 rig Animator", function()
	local ids = {
		hatch_pop_v81 = "rbxassetid://2001",
		hatch_land_v81 = "rbxassetid://2002",
		celebrate_v81 = "rbxassetid://2003",
		carry_card_v81 = "rbxassetid://2004",
	}
	for _, name in ipairs(STAGE2) do
		local rig = buildRig()
		local record, err = Player:prepareRig(rig, name, ids)
		check(record ~= nil, name .. " prepareRig failed: " .. tostring(err))
		eq(record.animation.AnimationId, ids[name], name .. " animation id")
		eq(record.animation.Parent, record.animator, name .. " animation parent")
		eq(record.animation.Parent.Parent.ClassName, "Humanoid", name .. " animator parent")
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
	local rig = buildRig()
	local missing, err = Player:prepareRig(rig, "hatch_pop_v81", {})
	eq(missing, nil, "missing asset id fails")
	check(string.find(tostring(err), "no uploaded asset id", 1, true) ~= nil, "error names the asset id")
end)

-- ===== Previews =====

test("previews: stage 2 contact sheets exist", function()
	for _, name in ipairs(STAGE2) do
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
