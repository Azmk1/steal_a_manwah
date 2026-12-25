--!strict
-- AnimationPlayer (ANIM_V81 stage 1): small R15 AnimationClip player for the unit animation polish.
-- It samples the Luau clip tables in anim_v81_clips and builds: (1) an .rbxmx KeyframeSequence string
-- for upload, (2) a Roblox KeyframeSequence instance, (3) AnimationTracks on a standard R15 rig's
-- Animator (never the legacy Humanoid loader). No clip data lives here and no asset id is invented:
-- the publisher passes the uploaded ids in through assetIds[clipName].
--
-- Usage (Roblox, after upload):
--   local Clips = require(path.anim_v81_clips)
--   local AnimationPlayer = require(path.AnimationPlayer).new(Clips)
--   local records = AnimationPlayer.loadRig(unitModel, { "idle_heavy_v81", "walk_heavy_v81" }, AssetIds)
--   AnimationPlayer.play(records, "walk_heavy_v81", 1.0, 0.25)
--
-- This file never edits Place1.rbxl and never publishes.

local AnimationPlayer = {}
AnimationPlayer.__index = AnimationPlayer

AnimationPlayer.R15Parts = {
	"HumanoidRootPart",
	"LowerTorso",
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

AnimationPlayer.R15Joints = {
	{ joint = "Root", part0 = "HumanoidRootPart", part1 = "LowerTorso", limit = 35 },
	{ joint = "Waist", part0 = "LowerTorso", part1 = "UpperTorso", limit = 45 },
	{ joint = "Neck", part0 = "UpperTorso", part1 = "Head", limit = 60 },
	{ joint = "LeftShoulder", part0 = "UpperTorso", part1 = "LeftUpperArm", limit = 175 },
	{ joint = "LeftElbow", part0 = "LeftUpperArm", part1 = "LeftLowerArm", limit = 150 },
	{ joint = "LeftWrist", part0 = "LeftLowerArm", part1 = "LeftHand", limit = 70 },
	{ joint = "RightShoulder", part0 = "UpperTorso", part1 = "RightUpperArm", limit = 175 },
	{ joint = "RightElbow", part0 = "RightUpperArm", part1 = "RightLowerArm", limit = 150 },
	{ joint = "RightWrist", part0 = "RightLowerArm", part1 = "RightHand", limit = 70 },
	{ joint = "LeftHip", part0 = "LowerTorso", part1 = "LeftUpperLeg", limit = 125 },
	{ joint = "LeftKnee", part0 = "LeftUpperLeg", part1 = "LeftLowerLeg", limit = 150 },
	{ joint = "LeftAnkle", part0 = "LeftLowerLeg", part1 = "LeftFoot", limit = 60 },
	{ joint = "RightHip", part0 = "LowerTorso", part1 = "RightUpperLeg", limit = 125 },
	{ joint = "RightKnee", part0 = "RightUpperLeg", part1 = "RightLowerLeg", limit = 150 },
	{ joint = "RightAnkle", part0 = "RightLowerLeg", part1 = "RightFoot", limit = 60 },
}

AnimationPlayer.FadeLoop = 0.25
AnimationPlayer.FadeAction = 0.1
AnimationPlayer.ClosureTolerance = 1e-6

local PRIORITY = { Idle = 0, Movement = 1, Action = 2, Core = 1000 }
AnimationPlayer.PRIORITY = PRIORITY

-- ===== easing =====

local function ease(name: string, t: number): number
	if t <= 0 then
		return 0
	elseif t >= 1 then
		return 1
	end
	if name == "Linear" then
		return t
	elseif name == "SineIn" then
		return 1 - math.cos((t * math.pi) / 2)
	elseif name == "SineOut" then
		return math.sin((t * math.pi) / 2)
	elseif name == "SineInOut" then
		return -(math.cos(math.pi * t) - 1) / 2
	elseif name == "QuadIn" then
		return t * t
	elseif name == "QuadOut" then
		return 1 - (1 - t) * (1 - t)
	elseif name == "QuadInOut" then
		return if t < 0.5 then 2 * t * t else 1 - ((-2 * t + 2) ^ 2) / 2
	elseif name == "CubicOut" then
		return 1 - (1 - t) ^ 3
	end
	return t
end
AnimationPlayer.ease = ease

-- ===== sampling (pure Luau, runs in Lune) =====

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function findSegment(keys, frame)
	for i = 1, #keys - 1 do
		if frame >= keys[i].frame and frame <= keys[i + 1].frame then
			return i
		end
	end
	return #keys - 1
end

function AnimationPlayer.samplePose(self, clipName: string, frame: number)
	local clip = self.clips.Clips[clipName]
	if not clip then
		error("unknown ANIM_V81 clip: " .. tostring(clipName))
	end
	local keys = clip.keys
	local i = findSegment(keys, frame)
	local a, b = keys[i], keys[i + 1]
	local span = b.frame - a.frame
	local raw = if span > 0 then math.clamp((frame - a.frame) / span, 0, 1) else 1
	local t = ease(b.easing or "Linear", raw)
	local joints = {}
	for _, def in ipairs(self.clips.Joints) do
		local ja = a.joints[def.joint]
		local jb = b.joints[def.joint]
		joints[def.joint] = {
			x = lerp(ja.x, jb.x, t),
			y = lerp(ja.y, jb.y, t),
			z = lerp(ja.z, jb.z, t),
		}
	end
	local offset = {
		y = lerp(a.offset.y or 0, b.offset.y or 0, t),
		z = lerp(a.offset.z or 0, b.offset.z or 0, t),
	}
	return { joints = joints, offset = offset }
end

-- Each source key frame, with the easing that shapes the segment ending on it.
function AnimationPlayer.segmentEasing(self, clipName: string, frame: number): string
	local clip = self.clips.Clips[clipName]
	local keys = clip.keys
	for i = 2, #keys do
		if frame > keys[i - 1].frame and frame <= keys[i].frame then
			return keys[i].easing or "Linear"
		end
	end
	return keys[1].easing or "Linear"
end

-- Every frame 0..frames sampled: time in seconds, 15 joint eulers, Root offset.
function AnimationPlayer.sampleClip(self, clipName: string)
	local clip = self.clips.Clips[clipName]
	if not clip then
		error("unknown ANIM_V81 clip: " .. tostring(clipName))
	end
	local fps = self.clips.Fps
	local frames = {}
	for f = 0, clip.frames do
		local pose = self:samplePose(clipName, f)
		frames[f + 1] = {
			frame = f,
			time = f / fps,
			easing = self:segmentEasing(clipName, f),
			joints = pose.joints,
			offset = pose.offset,
		}
	end
	return { name = clipName, clip = clip, fps = fps, frames = frames }
end

-- ===== rotation math (same R = Rx * Ry * Rz as Roblox CFrame.Angles) =====

local function rotMatrix(xDeg: number, yDeg: number, zDeg: number)
	local rx, ry, rz = math.rad(xDeg), math.rad(yDeg), math.rad(zDeg)
	local cx, sx = math.cos(rx), math.sin(rx)
	local cy, sy = math.cos(ry), math.sin(ry)
	local cz, sz = math.cos(rz), math.sin(rz)
	-- Rx * Ry
	local r00, r01, r02 = cy, 0, sy
	local r10, r11, r12 = sx * sy, cx, -sx * cy
	local r20, r21, r22 = -cx * sy, sx, cx * cy
	-- (Rx * Ry) * Rz
	return {
		r00 * cz + r01 * sz, -r00 * sz + r01 * cz, r02,
		r10 * cz + r11 * sz, -r10 * sz + r11 * cz, r12,
		r20 * cz + r21 * sz, -r20 * sz + r21 * cz, r22,
	}
end
AnimationPlayer.rotMatrix = rotMatrix

-- CFrame components (12 numbers) for every R15 part at one sampled frame.
-- Pose CFrames are joint deltas relative to the Rest C0: rotation only, except LowerTorso
-- (Root joint) which also carries the Root offset translation.
function AnimationPlayer.poseParts(self, clipName: string, frame: number)
	local pose = self:samplePose(clipName, frame)
	local parts = { HumanoidRootPart = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } }
	for _, def in ipairs(self.clips.Joints) do
		local j = pose.joints[def.joint]
		local m = rotMatrix(j.x, j.y, j.z)
		local px, py, pz = 0, 0, 0
		if def.joint == "Root" then
			px, py, pz = 0, pose.offset.y, pose.offset.z
		end
		parts[def.part] = { px, py, pz, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9] }
	end
	return parts
end

-- ===== .rbxmx (pure string, upload-ready KeyframeSequence) =====

local CF_FIELDS = { "X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22" }

local function fmt(n: number): string
	local r = math.floor(n * 1e7 + 0.5) / 1e7
	if math.abs(r) < 1e-9 then
		return "0"
	end
	return string.format("%.7g", r)
end

function AnimationPlayer.toRbxmx(self, clipName: string): string
	local clip = self.clips.Clips[clipName]
	if not clip then
		error("unknown ANIM_V81 clip: " .. tostring(clipName))
	end
	local fps = self.clips.Fps
	local ref = 0
	local function nextRef(): string
		ref += 1
		return string.format("RBX%08X", ref)
	end
	local lines = {}
	local function add(s: string)
		table.insert(lines, s)
	end
	add(
		'<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
	)
	add(string.format('\t<Item class="KeyframeSequence" referent="%s">', nextRef()))
	add("\t\t<Properties>")
	add(string.format('\t\t\t<bool name="Loop">%s</bool>', if clip.loop then "true" else "false"))
	add(string.format('\t\t\t<string name="Name">%s</string>', clip.name))
	add(
		string.format(
			'\t\t\t<string name="Priority">%d</string>',
			PRIORITY[clip.priority] or PRIORITY.Movement
		)
	)
	add("\t\t</Properties>")
	for f = 0, clip.frames do
		local parts = self:poseParts(clipName, f)
		-- Curves are baked into every sampled frame, so every Pose uses Linear easing (tokens 0, 0).
		local tokens = { 0, 0 }
		add(string.format('\t\t<Item class="Keyframe" referent="%s">', nextRef()))
		add("\t\t\t<Properties>")
		add('\t\t\t\t<string name="Name">Keyframe</string>')
		add(string.format('\t\t\t\t<float name="Time">%s</float>', fmt(f / fps)))
		add("\t\t\t</Properties>")
		for _, partName in ipairs(self.clips.Parts) do
			local cf = parts[partName]
			add(string.format('\t\t\t<Item class="Pose" referent="%s">', nextRef()))
			add("\t\t\t\t<Properties>")
			add('\t\t\t\t\t<CoordinateFrame name="CFrame">')
			for i = 1, 12 do
				add(string.format("\t\t\t\t\t\t<%s>%s</%s>", CF_FIELDS[i], fmt(cf[i]), CF_FIELDS[i]))
			end
			add("\t\t\t\t\t</CoordinateFrame>")
			add(string.format('\t\t\t\t\t<string name="Name">%s</string>', partName))
			if self.clips.PriorityTokens then
				add(string.format('\t\t\t\t\t<token name="EasingDirection">%d</token>', tokens[2]))
				add(string.format('\t\t\t\t\t<token name="EasingStyle">%d</token>', tokens[1]))
			end
			add('\t\t\t\t\t<float name="Weight">1</float>')
			add("\t\t\t\t</Properties>")
			add("\t\t\t</Item>")
		end
		add("\t\t</Item>")
	end
	add("\t</Item>")
	add("</roblox>")
	return table.concat(lines, "\n") .. "\n"
end

-- ===== validation (pure Luau) =====

-- Returns a list of issue strings for one clip; empty list means the clip is valid.
function AnimationPlayer.validate(self, clipName: string): { string }
	local issues = {}
	local clip = self.clips.Clips[clipName]
	if not clip then
		return { "unknown clip " .. tostring(clipName) }
	end
	local fps = self.clips.Fps
	if clip.frames ~= math.floor(clip.frames) or clip.frames <= 0 then
		table.insert(issues, "frame count must be a positive integer")
	end
	local limit = {}
	for _, def in ipairs(self.clips.Joints) do
		limit[def.joint] = def.limit
	end
	local keys = clip.keys
	if type(keys) ~= "table" or #keys < 2 then
		table.insert(issues, "needs at least two key poses")
		return issues
	end
	if keys[1].frame ~= 0 then
		table.insert(issues, "first key pose must be at frame 0")
	end
	if keys[#keys].frame ~= clip.frames then
		table.insert(issues, "last key pose must be at the last frame")
	end
	local prev = -1
	for i, key in ipairs(keys) do
		if key.frame <= prev then
			table.insert(issues, string.format("key poses not sorted at index %d", i))
		end
		prev = key.frame
		if not self.clips.EasingTokens[key.easing or ""] then
			table.insert(issues, string.format("key %d has unknown easing %s", key.frame, tostring(key.easing)))
		end
		if type(key.offset) ~= "table" then
			table.insert(issues, string.format("key %d has no Root offset", key.frame))
		end
		for _, def in ipairs(self.clips.Joints) do
			local j = key.joints[def.joint]
			if not j then
				table.insert(issues, string.format("key %d missing joint %s", key.frame, def.joint))
			else
				for _, axis in ipairs({ "x", "y", "z" }) do
					local v = j[axis]
					if type(v) ~= "number" then
						table.insert(issues, string.format("key %d joint %s %s is not a number", key.frame, def.joint, axis))
					elseif math.abs(v) > def.limit + 0.5 then
						table.insert(issues, string.format("key %d joint %s %s=%.1f over limit %d", key.frame, def.joint, axis, v, def.limit))
					end
				end
			end
		end
		for jointName in pairs(key.joints) do
			if limit[jointName] == nil then
				table.insert(issues, string.format("key %d has unknown joint %s", key.frame, tostring(jointName)))
			end
		end
	end
	if clip.loop then
		local first, last = keys[1], keys[#keys]
		for _, def in ipairs(self.clips.Joints) do
			local a, b = first.joints[def.joint], last.joints[def.joint]
			if a and b then
				for _, axis in ipairs({ "x", "y", "z" }) do
					if math.abs(a[axis] - b[axis]) > AnimationPlayer.ClosureTolerance then
						table.insert(issues, string.format("loop does not close on joint %s %s", def.joint, axis))
					end
				end
			end
		end
		if math.abs((first.offset.y or 0) - (last.offset.y or 0)) > AnimationPlayer.ClosureTolerance
			or math.abs((first.offset.z or 0) - (last.offset.z or 0)) > AnimationPlayer.ClosureTolerance then
			table.insert(issues, "loop does not close on Root offset")
		end
	end
	if fps <= 0 then
		table.insert(issues, "fps must be positive")
	end
	return issues
end

-- Returns a list of problems that stop this model from being an R15 rig for these clips.
function AnimationPlayer.rigIssues(self, model): { string }
	local issues = {}
	if not model then
		return { "no rig model" }
	end
	for _, partName in ipairs(self.clips.Parts) do
		if not model:FindFirstChild(partName, true) then
			table.insert(issues, "missing R15 part " .. partName)
		end
	end
	for _, def in ipairs(AnimationPlayer.R15Joints) do
		local jointInstance = nil
		for _, d in ipairs(model:GetDescendants()) do
			if d.Name == def.joint and d:IsA("Motor6D") then
				jointInstance = d
				break
			end
		end
		if not jointInstance then
			table.insert(issues, "missing R15 Motor6D " .. def.joint)
		else
			local p0 = jointInstance.Part0 and jointInstance.Part0.Name or ""
			local p1 = jointInstance.Part1 and jointInstance.Part1.Name or ""
			if p0 ~= def.part0 or p1 ~= def.part1 then
				table.insert(issues, string.format("joint %s connects %s/%s, expected %s/%s", def.joint, p0, p1, def.part0, def.part1))
			end
		end
	end
	if not model:FindFirstChildOfClass("Humanoid") then
		table.insert(issues, "missing Humanoid")
	end
	return issues
end

-- ===== Roblox runtime: AnimationClip instance + Animator tracks =====

-- Build a Roblox KeyframeSequence from the sampled clip (run in Studio/Roblox; uses global CFrame).
function AnimationPlayer.buildKeyframeSequence(self, clipName: string)
	local clip = self.clips.Clips[clipName]
	if not clip then
		error("unknown ANIM_V81 clip: " .. tostring(clipName))
	end
	local fps = self.clips.Fps
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = clip.name
	sequence.Loop = clip.loop == true
	sequence.Priority = Enum.AnimationPriority[clip.priority]
	for f = 0, clip.frames do
		local parts = self:poseParts(clipName, f)
		local keyframe = Instance.new("Keyframe")
		keyframe.Name = "Keyframe"
		keyframe.Time = f / fps
		for _, partName in ipairs(self.clips.Parts) do
			local c = parts[partName]
			local pose = Instance.new("Pose")
			pose.Name = partName
			pose.CFrame = CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
			-- PoseEasingStyle has no Sine/Quad: the eased motion is already sampled on every frame.
			pose.EasingStyle = Enum.PoseEasingStyle.Linear
			pose.EasingDirection = Enum.PoseEasingDirection.In
			pose.Weight = 1
			pose.Parent = keyframe
		end
		keyframe.Parent = sequence
	end
	return sequence
end

-- Prepare one clip on an R15 rig: validate the rig, attach an Animation to its Animator, and
-- load the track when Animator:LoadAnimation is available. assetIds[clipName] is required.
function AnimationPlayer.prepareRig(self, model, clipName: string, assetIds)
	local clip = self.clips.Clips[clipName]
	if not clip then
		return nil, "unknown clip " .. tostring(clipName)
	end
	local issues = self:rigIssues(model)
	if #issues > 0 then
		return nil, table.concat(issues, "; ")
	end
	local assetId = type(assetIds) == "table" and assetIds[clipName] or nil
	if type(assetId) ~= "string" or assetId == "" then
		return nil, "no uploaded asset id for " .. clipName
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local old = animator:FindFirstChild(clipName)
	if old then
		old:Destroy()
	end
	local anim = Instance.new("Animation")
	anim.Name = clipName
	anim.AnimationId = assetId
	anim.Parent = animator
	local track = nil
	local ok, loaded = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and loaded then
		track = loaded
		track.Looped = clip.loop == true
		track.Priority = Enum.AnimationPriority[clip.priority]
	end
	return {
		name = clipName,
		clip = clip,
		animation = anim,
		track = track,
		rig = model,
		animator = animator,
	}
end

function AnimationPlayer.loadRig(self, model, clipNames: { string }, assetIds)
	local records = {}
	for _, clipName in ipairs(clipNames) do
		local record, err = self:prepareRig(model, clipName, assetIds)
		if record then
			records[clipName] = record
		else
			warn("[AnimationPlayer] " .. tostring(err))
		end
	end
	return records
end

local function stopOthers(records, keep: string)
	for name, record in pairs(records) do
		local track = record.track
		if name ~= keep and track and track.IsPlaying then
			pcall(function()
				track:Stop(0.1)
			end)
		end
	end
end

-- Play one clip on a loaded rig. Returns false when the clip or its track is missing.
function AnimationPlayer.play(self, records, clipName: string, speedScale: number?, fadeTime: number?): boolean
	local record = records[clipName]
	if not record or not record.track then
		return false
	end
	local track = record.track
	stopOthers(records, clipName)
	local fade = if fadeTime then fadeTime else AnimationPlayer.FadeLoop
	local speed = if speedScale then speedScale else 1
	local ok = pcall(function()
		if not track.IsPlaying then
			track:Play(fade, 1, speed)
		elseif record.clip.loop then
			track:AdjustSpeed(speed)
		else
			track:Stop(0)
			track:Play(fade, 1, speed)
		end
	end)
	return ok
end

function AnimationPlayer.stopAll(self, records)
	stopOthers(records, "")
end

function AnimationPlayer.new(clips)
	return setmetatable({ clips = clips }, AnimationPlayer)
end

return AnimationPlayer
