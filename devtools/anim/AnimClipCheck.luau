-- AnimClipCheck: checks the shared R15 animation clips against the standard R15 set and sane joint limits.
-- Pure Luau helpers for local clips JSON, generated .rbxmx files and animation_ids.json.
-- No Roblox APIs, so the Lune tests load it straight from devtools/.
--
-- The joint table and limits are the same numbers as anim/check_poses.py and tools/unitpipe/lib/r15_rig.mjs.
-- Degrees; a rotation past LIMIT + ToleranceDeg is reported with the clip, frame and joint name.

local roblox = require("@lune/roblox")

local AnimClipCheck = {}

-- Standard R15 parts (16 bones: root + 15 body parts), in rig order.
AnimClipCheck.R15Parts = {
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
AnimClipCheck.R15PartSet = {}
for _, name in ipairs(AnimClipCheck.R15Parts) do
	AnimClipCheck.R15PartSet[name] = true
end

AnimClipCheck.PartParent = {
	LowerTorso = "HumanoidRootPart",
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	LeftUpperArm = "UpperTorso",
	LeftLowerArm = "LeftUpperArm",
	LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso",
	RightLowerArm = "RightUpperArm",
	RightHand = "RightLowerArm",
	LeftUpperLeg = "LowerTorso",
	LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg",
	RightUpperLeg = "LowerTorso",
	RightLowerLeg = "RightUpperLeg",
	RightFoot = "RightLowerLeg",
}

-- The 15 standard R15 Motor6D joints. JointParts[joint] = { part0, part1 }.
AnimClipCheck.Joints = {
	{ name = "Root", part0 = "HumanoidRootPart", part1 = "LowerTorso", limit = 35 },
	{ name = "Waist", part0 = "LowerTorso", part1 = "UpperTorso", limit = 45 },
	{ name = "Neck", part0 = "UpperTorso", part1 = "Head", limit = 60 },
	{ name = "LeftShoulder", part0 = "UpperTorso", part1 = "LeftUpperArm", limit = 175 },
	{ name = "LeftElbow", part0 = "LeftUpperArm", part1 = "LeftLowerArm", limit = 150 },
	{ name = "LeftWrist", part0 = "LeftLowerArm", part1 = "LeftHand", limit = 70 },
	{ name = "RightShoulder", part0 = "UpperTorso", part1 = "RightUpperArm", limit = 175 },
	{ name = "RightElbow", part0 = "RightUpperArm", part1 = "RightLowerArm", limit = 150 },
	{ name = "RightWrist", part0 = "RightLowerArm", part1 = "RightHand", limit = 70 },
	{ name = "LeftHip", part0 = "LowerTorso", part1 = "LeftUpperLeg", limit = 125 },
	{ name = "LeftKnee", part0 = "LeftUpperLeg", part1 = "LeftLowerLeg", limit = 150 },
	{ name = "LeftAnkle", part0 = "LeftLowerLeg", part1 = "LeftFoot", limit = 60 },
	{ name = "RightHip", part0 = "LowerTorso", part1 = "RightUpperLeg", limit = 125 },
	{ name = "RightKnee", part0 = "RightUpperLeg", part1 = "RightLowerLeg", limit = 150 },
	{ name = "RightAnkle", part0 = "RightLowerLeg", part1 = "RightFoot", limit = 60 },
}
AnimClipCheck.JointSet = {}
AnimClipCheck.JointParts = {}
AnimClipCheck.PartJoint = {}
AnimClipCheck.Limits = {}
for _, j in ipairs(AnimClipCheck.Joints) do
	AnimClipCheck.JointSet[j.name] = true
	AnimClipCheck.JointParts[j.name] = { j.part0, j.part1 }
	AnimClipCheck.PartJoint[j.part1] = j.name
	AnimClipCheck.Limits[j.name] = j.limit
end

AnimClipCheck.ToleranceDeg = 0.5
AnimClipCheck.ClosureTolerance = 1e-3

AnimClipCheck.OrderNames = {
	"idle_breathe",
	"idle_look",
	"walk_bouncy",
	"run_fast",
	"celebrate",
	"carry_card",
	"struggle_pull",
	"guardian_roar",
	"guardian_carry",
	"player_sprint",
	"player_slide",
	"player_dodge_roll",
	"player_wall_run",
	"player_double_jump",
	"player_land",
}

-- ===== math helpers =====

local function clamp(v, lo, hi)
	if v < lo then
		return lo
	elseif v > hi then
		return hi
	end
	return v
end

local function qMul(a, b)
	local ax, ay, az, aw = a[1], a[2], a[3], a[4]
	local bx, by, bz, bw = b[1], b[2], b[3], b[4]
	return {
		aw * bx + ax * bw + ay * bz - az * by,
		aw * by - ax * bz + ay * bw + az * bx,
		aw * bz + ax * by - ay * bx + az * bw,
		aw * bw - ax * bx - ay * by - az * bz,
	}
end

local function qInv(q)
	return { -q[1], -q[2], -q[3], q[4] }
end

-- Rotation angle of a quaternion in degrees (0..360).
local function qAngleDeg(q)
	local v = math.sqrt(q[1] * q[1] + q[2] * q[2] + q[3] * q[3])
	local w = math.abs(q[4])
	if v == 0 and w == 0 then
		return 0
	end
	return math.deg(math.atan2(v, w) * 2)
end

-- Angle between two quaternions, treating q and -q as the same rotation.
local function qBetweenDeg(a, b)
	return qAngleDeg(qMul(qInv(a), b))
end

local function isNumArray(t, n)
	if type(t) ~= "table" or #t ~= n then
		return false
	end
	for i = 1, n do
		if type(t[i]) ~= "number" then
			return false
		end
	end
	return true
end

-- ===== report helpers =====

local function newReport(source, kind)
	return { source = source, kind = kind, ok = true, issues = {}, clips = {} }
end

local function addIssue(report, clip, frame, joint, message)
	report.ok = false
	table.insert(report.issues, {
		clip = clip or "-",
		frame = frame,
		joint = joint or "-",
		message = message,
	})
	return report
end

local function newClipRecord(name, loop, frames, duration, priority)
	return {
		name = name,
		loop = loop,
		frames = frames,
		duration = duration,
		priority = priority,
		maxAngle = { deg = 0, joint = nil, frame = nil },
		maxAngles = {},
	}
end

local function noteAngle(clip, joint, deg, frame)
	local prev = clip.maxAngles[joint]
	if not prev or deg > prev.deg then
		clip.maxAngles[joint] = { deg = deg, frame = frame }
	end
	if deg > clip.maxAngle.deg then
		clip.maxAngle = { deg = deg, joint = joint, frame = frame }
	end
end

local function checkLimit(report, clip, frame, joint, deg)
	local limit = AnimClipCheck.Limits[joint]
	if deg > limit + AnimClipCheck.ToleranceDeg then
		addIssue(
			report,
			clip.name,
			frame,
			joint,
			string.format("%s rotates %.1f deg (limit %.0f deg)", joint, deg, limit)
		)
		return false
	end
	return true
end

-- ===== local clips JSON =====

local function checkJointTable(data, report)
	if type(data.joints) ~= "table" then
		addIssue(report, "-", nil, "-", "clips file has no joints table")
		return
	end
	local seen = {}
	for _, j in ipairs(data.joints) do
		local name = type(j) == "table" and j.name or nil
		if type(name) ~= "string" or not AnimClipCheck.JointSet[name] then
			addIssue(report, "-", nil, tostring(name), string.format('unknown joint name "%s" (not a standard R15 joint)', tostring(name)))
		elseif seen[name] then
			addIssue(report, "-", nil, name, string.format('duplicate R15 joint "%s"', name))
		else
			seen[name] = true
			local expect = AnimClipCheck.JointParts[name]
			if j.part0 ~= expect[1] or j.part1 ~= expect[2] then
				addIssue(
					report,
					"-",
					nil,
					name,
					string.format(
						'joint "%s" connects %s -> %s, expected %s -> %s',
						name,
						tostring(j.part0),
						tostring(j.part1),
						expect[1],
						expect[2]
					)
				)
			end
		end
	end
	for _, j in ipairs(AnimClipCheck.Joints) do
		if not seen[j.name] then
			addIssue(report, "-", nil, j.name, string.format('missing standard R15 joint "%s"', j.name))
		end
	end
end

local function checkRest(data, report)
	if type(data.rest) ~= "table" then
		addIssue(report, "-", nil, "-", "clips file has no rest table")
		return
	end
	for part, entry in pairs(data.rest) do
		if not AnimClipCheck.R15PartSet[part] then
			addIssue(report, "-", nil, tostring(part), string.format('unknown rest part/joint name "%s" (not an R15 part)', tostring(part)))
		else
			local joint = AnimClipCheck.PartJoint[part]
			local got = type(entry) == "table" and entry.joint or nil
			if part == "HumanoidRootPart" then
				if got ~= nil then
					addIssue(report, "-", nil, "HumanoidRootPart", 'HumanoidRootPart must have no joint, got "' .. tostring(got) .. '"')
				end
			elseif got ~= joint then
				addIssue(report, "-", nil, part, string.format('rest part "%s" has joint "%s", expected "%s"', part, tostring(got), tostring(joint)))
			end
		end
	end
	for _, part in ipairs(AnimClipCheck.R15Parts) do
		if data.rest[part] == nil then
			addIssue(report, "-", nil, part, string.format('rest table is missing R15 part "%s"', part))
		end
	end
end

local function keyframeIssueBone(report, clipName, frame, bone)
	if AnimClipCheck.R15PartSet[bone] then
		return true
	end
	if AnimClipCheck.JointSet[bone] then
		addIssue(
			report,
			clipName,
			frame,
			bone,
			string.format('"%s" is an R15 joint name, not an R15 part name (use the child part, e.g. %s)', bone, AnimClipCheck.JointParts[bone][2])
		)
	else
		addIssue(report, clipName, frame, bone, string.format('unknown bone/joint name "%s" (not an R15 part)', bone))
	end
	return false
end

local function checkLocalClip(clip, report)
	local name = type(clip.name) == "string" and clip.name or "<unnamed>"
	local frames = {}
	local sortedKeys = {}
	local frameOf = {}
	for idx, k in ipairs(type(clip.keyframes) == "table" and clip.keyframes or {}) do
		if type(k) ~= "table" or type(k.bone) ~= "string" or type(k.time) ~= "number" then
			addIssue(report, name, idx, "-", "keyframe is missing a bone name, time or transform")
		else
			local key = string.format("%.4f", k.time)
			local frame = frames[key]
			if not frame then
				frame = { time = k.time, bones = {}, firstIndex = idx }
				frames[key] = frame
				table.insert(sortedKeys, key)
			end
			if not keyframeIssueBone(report, name, frame.firstIndex, k.bone) then
				-- reported above; keep going so the rest of the clip is still checked
			elseif not (isNumArray(k.position, 3) and isNumArray(k.rotation, 4)) then
				addIssue(report, name, frame.firstIndex, k.bone, "keyframe has an invalid position or rotation")
			else
				frame.bones[k.bone] = k
			end
		end
	end
	table.sort(sortedKeys, function(a, b)
		return frames[a].time < frames[b].time
	end)
	if #sortedKeys == 0 then
		addIssue(report, name, nil, "-", "clip has no keyframes")
		return nil
	end
	for i, key in ipairs(sortedKeys) do
		frameOf[i - 1] = frames[key]
	end

	local clipRecord = newClipRecord(name, clip.loop == true, #sortedKeys - 1, frames[sortedKeys[#sortedKeys]].time - frames[sortedKeys[1]].time, clip.priority)

	-- Keyframe rotations are armature-space (world) rotations, so the local joint rotation is
	-- inverse(parent world rotation) * child world rotation.
	local function worldQuat(frame, part, depth)
		local k = frame.bones[part]
		if k then
			return k.rotation
		end
		local parent = AnimClipCheck.PartParent[part]
		if parent and (depth or 0) < 16 then
			return worldQuat(frame, parent, (depth or 0) + 1)
		end
		return { 0, 0, 0, 1 }
	end

	for fi = 0, #sortedKeys - 1 do
		local frame = frameOf[fi]
		for _, part in ipairs(AnimClipCheck.R15Parts) do
			local joint = AnimClipCheck.PartJoint[part]
			if joint and frame.bones[part] then
				local parent = AnimClipCheck.PartParent[part]
				local parentQ = worldQuat(frame, parent, 0)
				local deltaQ = qMul(qInv(parentQ), frame.bones[part].rotation)
				local deg = qAngleDeg(deltaQ)
				noteAngle(clipRecord, joint, deg, fi)
				checkLimit(report, clipRecord, fi, joint, deg)
			end
		end
	end

	-- Loop closure: first frame must equal the last frame.
	local first = frameOf[0]
	local last = frameOf[#frameOf]
	local closure = { maxPos = 0, maxRotDeg = 0 }
	for _, part in ipairs(AnimClipCheck.R15Parts) do
		local a = first.bones[part]
		local b = last.bones[part]
		if a and b then
			local dx = a.position[1] - b.position[1]
			local dy = a.position[2] - b.position[2]
			local dz = a.position[3] - b.position[3]
			local pos = math.sqrt(dx * dx + dy * dy + dz * dz)
			local rot = qBetweenDeg(a.rotation, b.rotation)
			if pos > closure.maxPos then
				closure.maxPos = pos
			end
			if rot > closure.maxRotDeg then
				closure.maxRotDeg = rot
			end
			if clip.loop == true and (pos > AnimClipCheck.ClosureTolerance or rot > AnimClipCheck.ClosureTolerance) then
				addIssue(
					report,
					name,
					0,
					part,
					string.format("loop does not close: %s moves %.5f studs / rotates %.3f deg between first and last frame", part, pos, rot)
				)
			end
		end
	end
	if clip.loop == true then
		clipRecord.closure = closure
	end
	table.insert(report.clips, clipRecord)
	return clipRecord
end

function AnimClipCheck.checkLocalClips(data, source)
	local report = newReport(source or "clips", "clips")
	if type(data) ~= "table" then
		addIssue(report, "-", nil, "-", "clips file is not a JSON object")
		return report
	end
	checkJointTable(data, report)
	checkRest(data, report)
	if type(data.clips) ~= "table" or #data.clips == 0 then
		addIssue(report, "-", nil, "-", "clips file has no clips")
		return report
	end
	for _, clip in ipairs(data.clips) do
		if type(clip) ~= "table" then
			addIssue(report, "-", nil, "-", "clip entry is not an object")
		else
			checkLocalClip(clip, report)
		end
	end
	return report
end

-- ===== .rbxmx KeyframeSequence =====

local function collectPoses(inst, out)
	if inst.ClassName == "Pose" then
		table.insert(out, inst)
	end
	for _, child in inst:GetChildren() do
		collectPoses(child, out)
	end
end

local function cframeRotationDeg(cf)
	local c = { cf:GetComponents() }
	-- GetComponents returns x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22.
	local trace = c[4] + c[8] + c[12]
	return math.deg(math.acos(clamp((trace - 1) / 2, -1, 1)))
end

function AnimClipCheck.checkRbxmx(xml, source)
	local report = newReport(source or "rbxmx", "rbxmx")
	local ok, model = pcall(roblox.deserializeModel, xml)
	if not ok then
		addIssue(report, "-", nil, "-", "could not parse rbxmx: " .. tostring(model))
		return report
	end
	local root = model and model[1]
	if not root or root.ClassName ~= "KeyframeSequence" then
		addIssue(report, "-", nil, "-", "rbxmx root is not a KeyframeSequence")
		return report
	end

	local clipName = tostring(root.Name)
	local priority = root.Priority and root.Priority.Name or tostring(root.Priority)
	local keyframes = {}
	for _, child in root:GetChildren() do
		if child.ClassName == "Keyframe" then
			table.insert(keyframes, child)
		end
	end
	table.sort(keyframes, function(a, b)
		return a.Time < b.Time
	end)
	if #keyframes == 0 then
		addIssue(report, clipName, nil, "-", "KeyframeSequence has no keyframes")
		return report
	end

	local clipRecord = newClipRecord(clipName, root.Loop == true, #keyframes - 1, keyframes[#keyframes].Time - keyframes[1].Time, priority)
	local framePoses = {}
	for frameIdx, kf in ipairs(keyframes) do
		local fi = frameIdx - 1
		local poses = {}
		collectPoses(kf, poses)
		local byName = {}
		for _, pose in poses do
			local poseName = tostring(pose.Name)
			if not AnimClipCheck.R15PartSet[poseName] then
				if AnimClipCheck.JointSet[poseName] then
					addIssue(
						report,
						clipName,
						fi,
						poseName,
						string.format('Pose "%s" is an R15 joint name, not an R15 part name', poseName)
					)
				else
					addIssue(report, clipName, fi, poseName, string.format('unknown Pose/joint name "%s" (not an R15 part)', poseName))
				end
			else
				byName[poseName] = pose
				local joint = AnimClipCheck.PartJoint[poseName]
				if joint then
					local deg = cframeRotationDeg(pose.CFrame)
					noteAngle(clipRecord, joint, deg, fi)
					checkLimit(report, clipRecord, fi, joint, deg)
				end
			end
		end
		framePoses[frameIdx] = byName
	end

	if root.Loop == true then
		local first = framePoses[1]
		local last = framePoses[#framePoses]
		local closure = { maxPos = 0, maxRotDeg = 0, maxComponent = 0 }
		for _, part in ipairs(AnimClipCheck.R15Parts) do
			if first[part] and last[part] then
				local a = { first[part].CFrame:GetComponents() }
				local b = { last[part].CFrame:GetComponents() }
				for i = 1, 12 do
					local d = math.abs(a[i] - b[i])
					if d > closure.maxComponent then
						closure.maxComponent = d
					end
				end
			end
		end
		-- Reuse the component distance as both the position and rotation closure measure.
		closure.maxPos = closure.maxComponent
		if closure.maxComponent > AnimClipCheck.ClosureTolerance then
			addIssue(
				report,
				clipName,
				0,
				"-",
				string.format("loop does not close: first and last Keyframe pose CFrames differ by %.5f", closure.maxComponent)
			)
		end
		clipRecord.closure = closure
	end
	table.insert(report.clips, clipRecord)
	return report
end

-- ===== animation_ids.json =====

-- localByName: map clip name -> local clip table (from anim/clips/*.clips.json).
function AnimClipCheck.checkIds(ids, localByName)
	local report = newReport("animation_ids.json", "ids")
	if type(ids) ~= "table" then
		addIssue(report, "-", nil, "-", "animation_ids.json is not a JSON object")
		return report
	end
	if ids.schema ~= 1 then
		addIssue(report, "-", nil, "-", "schema is not 1")
	end
	if tostring(ids.group) ~= "5809182" then
		addIssue(report, "-", nil, "-", string.format("group is %s, expected 5809182", tostring(ids.group)))
	end
	if ids.rigType ~= "R15" then
		addIssue(report, "-", nil, "-", string.format("rigType is %s, expected R15", tostring(ids.rigType)))
	end
	if ids.fps ~= 30 then
		addIssue(report, "-", nil, "-", string.format("fps is %s, expected 30", tostring(ids.fps)))
	end
	if type(ids.clips) ~= "table" then
		addIssue(report, "-", nil, "-", "animation_ids.json has no clips list")
		return report
	end
	local seenNames, seenIds = {}, {}
	for _, entry in ipairs(ids.clips) do
		local name = type(entry) == "table" and entry.name or nil
		if type(name) ~= "string" then
			addIssue(report, "-", nil, "-", "clip entry has no name")
		elseif seenNames[name] then
			addIssue(report, name, nil, "-", "duplicate clip name")
		else
			seenNames[name] = true
			local id = entry.id
			if type(id) ~= "string" or not string.match(id, "^%d+$") or tonumber(id) == 0 then
				addIssue(report, name, nil, "-", string.format('clip "%s" has an invalid numeric id "%s"', name, tostring(id)))
			elseif seenIds[id] then
				addIssue(report, name, nil, "-", string.format('clip "%s" reuses asset id %s', name, id))
			else
				seenIds[id] = true
				if entry.assetId ~= "rbxassetid://" .. id then
					addIssue(report, name, nil, "-", string.format('assetId "%s" does not match id %s', tostring(entry.assetId), id))
				end
			end
			local localClip = localByName and localByName[name]
			if localClip then
				if entry.length ~= localClip.duration then
					addIssue(report, name, nil, "-", string.format("length %s does not match local clip duration %s", tostring(entry.length), tostring(localClip.duration)))
				end
				if entry.loop ~= (localClip.loop == true) then
					addIssue(report, name, nil, "-", string.format("loop flag %s does not match local clip %s", tostring(entry.loop), tostring(localClip.loop == true)))
				end
				if type(entry.use) ~= "string" or entry.use ~= localClip.use then
					addIssue(report, name, nil, "-", "intended use text does not match the local clip")
				end
			elseif localByName then
				addIssue(report, name, nil, "-", "clip has no matching local clip")
			end
			if type(entry.loop) ~= "boolean" then
				addIssue(report, name, nil, "-", "loop flag is not a boolean")
			end
			if type(entry.use) ~= "string" or entry.use == "" then
				addIssue(report, name, nil, "-", "intended use is missing")
			end
		end
	end
	for _, name in ipairs(AnimClipCheck.OrderNames) do
		if not seenNames[name] then
			addIssue(report, name, nil, "-", string.format('missing clip "%s"', name))
		end
	end
	for name in pairs(seenNames) do
		local known = false
		for _, expected in ipairs(AnimClipCheck.OrderNames) do
			if expected == name then
				known = true
				break
			end
		end
		if not known then
			addIssue(report, name, nil, "-", string.format('unexpected clip "%s" (not one of the fifteen R15 clips)', tostring(name)))
		end
	end
	return report
end

-- ===== output =====

function AnimClipCheck.formatReport(report)
	local lines = {}
	if report.ok then
		table.insert(lines, string.format("PASS %s (%d clip(s), 0 issues)", report.source, #report.clips))
	else
		table.insert(lines, string.format("FAIL %s (%d issue(s))", report.source, #report.issues))
	end
	for _, clip in ipairs(report.clips) do
		local desc = string.format("  %s: R15 joints OK, frames=%s duration=%ss loop=%s priority=%s", clip.name, tostring(clip.frames), tostring(clip.duration), tostring(clip.loop), tostring(clip.priority))
		if clip.maxAngle and clip.maxAngle.joint then
			local limit = AnimClipCheck.Limits[clip.maxAngle.joint] or 0
			desc = desc
				.. string.format(
					", max rotation %.1f deg at %s frame %s (limit %.0f deg)",
					clip.maxAngle.deg,
					clip.maxAngle.joint,
					tostring(clip.maxAngle.frame),
					limit
				)
		end
		if clip.closure then
			desc = desc .. string.format(", loop closure maxPos=%.6f", clip.closure.maxPos or 0)
		end
		table.insert(lines, desc)
	end
	for _, issue in ipairs(report.issues) do
		table.insert(
			lines,
			string.format("  ISSUE [%s frame %s joint %s] %s", tostring(issue.clip), tostring(issue.frame or "-"), tostring(issue.joint), issue.message)
		)
	end
	return table.concat(lines, "\n")
end

return AnimClipCheck
