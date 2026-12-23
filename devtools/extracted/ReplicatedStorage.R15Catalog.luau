-- R15Catalog: pure data and helpers for the standard Roblox R15 rigs (55 units + 6 guardians).
-- No Roblox APIs here, so the Lune tests load it straight from extracted/.
-- One source of truth in the place for the R15 part names, the 15 standard Motor6D joints
-- (name, parent -> child, canonical R15 C0/C1 values), the official Roblox R15 animation ids,
-- the standard HipHeight / root height and the walk/run animation speed sync.
--
-- The same numbers live in blender/r15_spec.py and tools/unitpipe/lib/r15_rig.mjs, and in the
-- generated ServerStorage.Unit_<id> / Guardian_<id> modules.

local R15Catalog = {}

R15Catalog.RigType = "R15"
R15Catalog.AccessoryPrefix = "Acc_"
R15Catalog.UnitPrefix = "Unit_"
R15Catalog.GuardianPrefix = "Guardian_"

-- Standard Roblox R15 parts: HumanoidRootPart + the 15 body parts, in rig order.
R15Catalog.Parts = {
	"HumanoidRootPart",
	"LowerTorso", "UpperTorso", "Head",
	"LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot",
}
R15Catalog.BodyParts = {
	"LowerTorso", "UpperTorso", "Head",
	"LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot",
}

-- Standard R15 part sizes (x, y, z) in studs, scale 1.
R15Catalog.Sizes = {
	HumanoidRootPart = { 2, 2, 1 },
	LowerTorso = { 1.9914, 0.4007, 1.004 },
	UpperTorso = { 1.9432, 1.698, 1.004 },
	Head = { 1.159, 1.182, 1.1606 },
	LeftUpperArm = { 1.0011, 1.2416, 1.0019 },
	LeftLowerArm = { 1.0011, 1.1175, 1.0019 },
	LeftHand = { 0.9843, 0.3158, 1.0283 },
	RightUpperArm = { 1.0011, 1.2416, 1.0019 },
	RightLowerArm = { 1.0011, 1.1175, 1.0019 },
	RightHand = { 0.9843, 0.3158, 1.0283 },
	LeftUpperLeg = { 0.9928, 1.3629, 0.9727 },
	LeftLowerLeg = { 0.9928, 1.3007, 0.9728 },
	LeftFoot = { 1.0089, 0.312, 1.0011 },
	RightUpperLeg = { 0.9928, 1.3629, 0.9727 },
	RightLowerLeg = { 0.9928, 1.3007, 0.9728 },
	RightFoot = { 1.0089, 0.312, 1.0011 },
}

-- The 15 standard R15 Motor6D joints with Roblox's canonical C0/C1 values (scale 1).
R15Catalog.Joints = {
	{ name = "Root", part0 = "HumanoidRootPart", part1 = "LowerTorso", c0 = { 0, -1, 0 }, c1 = { 0, -0.2, 0 } },
	{ name = "Waist", part0 = "LowerTorso", part1 = "UpperTorso", c0 = { 0, 0.2, 0 }, c1 = { 0, -0.849, 0 } },
	{ name = "Neck", part0 = "UpperTorso", part1 = "Head", c0 = { 0, 0.849, 0 }, c1 = { 0, -0.5758, 0 } },
	{ name = "LeftShoulder", part0 = "UpperTorso", part1 = "LeftUpperArm", c0 = { -0.9716, 0.5975, 0 }, c1 = { 0.5005, 0.4189, 0 } },
	{ name = "LeftElbow", part0 = "LeftUpperArm", part1 = "LeftLowerArm", c0 = { 0.0005, -0.3549, 0 }, c1 = { 0.0005, 0.2748, 0 } },
	{ name = "LeftWrist", part0 = "LeftLowerArm", part1 = "LeftHand", c0 = { 0.0005, -0.5322, 0 }, c1 = { 0.0005, 0.1316, 0 } },
	{ name = "RightShoulder", part0 = "UpperTorso", part1 = "RightUpperArm", c0 = { 0.9716, 0.5975, 0 }, c1 = { -0.5005, 0.4189, 0 } },
	{ name = "RightElbow", part0 = "RightUpperArm", part1 = "RightLowerArm", c0 = { 0, -0.355, 0 }, c1 = { 0, 0.2747, 0 } },
	{ name = "RightWrist", part0 = "RightLowerArm", part1 = "RightHand", c0 = { 0, -0.5322, 0 }, c1 = { 0, 0.1316, 0 } },
	{ name = "LeftHip", part0 = "LowerTorso", part1 = "LeftUpperLeg", c0 = { -0.5, -0.2, 0 }, c1 = { 0, 0.4714, 0 } },
	{ name = "LeftKnee", part0 = "LeftUpperLeg", part1 = "LeftLowerLeg", c0 = { 0, -0.4493, 0 }, c1 = { 0, 0.4132, 0 } },
	{ name = "LeftAnkle", part0 = "LeftLowerLeg", part1 = "LeftFoot", c0 = { 0, -0.5965, 0 }, c1 = { 0, 0.106, 0 } },
	{ name = "RightHip", part0 = "LowerTorso", part1 = "RightUpperLeg", c0 = { 0.5, -0.2, 0 }, c1 = { 0, 0.4714, 0 } },
	{ name = "RightKnee", part0 = "RightUpperLeg", part1 = "RightLowerLeg", c0 = { 0, -0.4492, 0 }, c1 = { 0, 0.4134, 0 } },
	{ name = "RightAnkle", part0 = "RightLowerLeg", part1 = "RightFoot", c0 = { 0, -0.5965, 0 }, c1 = { 0, 0.106, 0 } },
}
R15Catalog.JointNames = {}
R15Catalog.JointByName = {}
R15Catalog.JointByChild = {}
R15Catalog.ParentOf = { HumanoidRootPart = nil }
R15Catalog.JointOfChild = { HumanoidRootPart = nil }
for _, joint in ipairs(R15Catalog.Joints) do
	table.insert(R15Catalog.JointNames, joint.name)
	R15Catalog.JointByName[joint.name] = joint
	R15Catalog.JointByChild[joint.part1] = joint
	R15Catalog.ParentOf[joint.part1] = joint.part0
	R15Catalog.JointOfChild[joint.part1] = joint.name
end

-- Official Roblox R15 animations (played through the Animator with Animation instances).
-- idle = Roblox R15 idle (507766666), walk = Roblox R15 walk (507777826), run = Roblox R15 run (507767714).
R15Catalog.Animations = {
	idle = "507766666",
	walk = "507777826",
	run = "507767714",
}
R15Catalog.ClipNames = { "idle", "walk", "run" }

-- Standard R15 Humanoid HipHeight and HumanoidRootPart centre height above the feet (scale 1).
R15Catalog.HipHeight = 2.1924
R15Catalog.RootHeight = 3.1924
R15Catalog.HeightStuds = 5.4572
R15Catalog.FeetY = -0.0001
R15Catalog.GuardianScale = 1.4

-- Natural ground speed (studs/s) the official clips are authored for, used to sync playback speed.
R15Catalog.NaturalSpeed = { idle = 1, walk = 6, run = 16 }
R15Catalog.MinAnimationSpeed = 0.25
R15Catalog.MaxAnimationSpeed = 2.5

function R15Catalog.isR15Part(name)
	if type(name) ~= "string" then
		return false
	end
	for _, partName in ipairs(R15Catalog.Parts) do
		if partName == name then
			return true
		end
	end
	return false
end

function R15Catalog.isAccessoryPart(name)
	return type(name) == "string" and string.sub(name, 1, #R15Catalog.AccessoryPrefix) == R15Catalog.AccessoryPrefix
end

function R15Catalog.rootHeight(scale)
	local s = tonumber(scale) or 1
	return R15Catalog.RootHeight * s
end

function R15Catalog.hipHeight(scale)
	local s = tonumber(scale) or 1
	return R15Catalog.HipHeight * s
end

function R15Catalog.animationForClip(clip)
	return R15Catalog.Animations[clip or "idle"] or R15Catalog.Animations.idle
end

-- Playback speed scale for a clip at a movement speed (studs/s) on a rig of `scale`.
-- walk/run tracks are time-warped so the stride matches the ground speed; idle stays at 1.
function R15Catalog.animationSpeed(clip, speed, scale)
	local v = tonumber(speed)
	if not v or v ~= v or v <= 0 then
		return 1
	end
	local natural = R15Catalog.NaturalSpeed[clip]
	if not natural or clip == "idle" then
		return 1
	end
	local s = tonumber(scale) or 1
	if s <= 0 then
		s = 1
	end
	local factor = v / (natural * s)
	if factor ~= factor then
		return 1
	end
	return math.clamp(factor, R15Catalog.MinAnimationSpeed, R15Catalog.MaxAnimationSpeed)
end

-- A generated R15 module table: rigType "R15" with spawn + play functions.
function R15Catalog.isR15Module(mod)
	return type(mod) == "table"
		and mod.rigType == "R15"
		and type(mod.spawn) == "function"
		and type(mod.play) == "function"
end

-- Inspect a generated R15 module's static rig table. Pure: works on the module table without Roblox.
-- Returns a report with part/joint counts, missing names, joints actually declared, height and feet y.
function R15Catalog.inspectModule(mod)
	local report = {
		parts = 0,
		bodyParts = 0,
		joints = 0,
		accessories = 0,
		missingParts = {},
		missingJoints = {},
		foundNames = {},
		jointNames = {},
		height = 0,
		feetY = 0,
	}
	if type(mod) ~= "table" or type(mod.parts) ~= "table" then
		for _, n in ipairs(R15Catalog.Parts) do
			table.insert(report.missingParts, n)
		end
		for _, n in ipairs(R15Catalog.JointNames) do
			table.insert(report.missingJoints, n)
		end
		return report
	end
	local byName = {}
	for _, p in ipairs(mod.parts) do
		if type(p) == "table" and type(p.name) == "string" then
			byName[p.name] = p
			report.foundNames[p.name] = true
			report.parts += 1
			if R15Catalog.isR15Part(p.name) and p.name ~= "HumanoidRootPart" then
				report.bodyParts += 1
			end
			if R15Catalog.isR15Part(p.name) and type(p.center) == "table" and type(p.size) == "table" then
				local top = (tonumber(p.center[2]) or 0) + (tonumber(p.size[2]) or 0) / 2
				local bottom = (tonumber(p.center[2]) or 0) - (tonumber(p.size[2]) or 0) / 2
				if top > report.height then
					report.height = top
				end
				if bottom < report.feetY or report.feetY == 0 then
					report.feetY = bottom
				end
			end
		end
	end
	local expectedJoints = {}
	for _, name in ipairs(R15Catalog.Parts) do
		local expected = R15Catalog.JointOfChild[name]
		if expected then
			expectedJoints[expected] = true
		end
	end
	for _, jointName in ipairs(R15Catalog.JointNames) do
		local child = R15Catalog.JointByName[jointName].part1
		local p = byName[child]
		if p and p.joint == jointName and type(p.c0) == "table" and type(p.c1) == "table" and p.parent == R15Catalog.ParentOf[child] then
			report.joints += 1
			report.jointNames[jointName] = true
		else
			table.insert(report.missingJoints, jointName)
		end
	end
	for _, name in ipairs(R15Catalog.Parts) do
		if not byName[name] then
			table.insert(report.missingParts, name)
		end
	end
	if type(mod.accessories) == "table" then
		report.accessories = #mod.accessories
	end
	return report
end

return R15Catalog
