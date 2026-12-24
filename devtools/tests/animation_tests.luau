-- animation_tests.luau: tests for the shared R15 animation catalog and clip checks.
-- Loads ServerStorage/AnimCatalog.lua in a sandbox (like r15_tests.luau) and devtools/anim/AnimClipCheck.luau,
-- then cross-checks the catalog against animation_ids.json and anim/clips/*.clips.json.
-- Run from devtools/:  lune run tests/animation_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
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
		error(string.format("%s: expected %.4f +/- %.4f, got %s", label, expected, tol, tostring(actual)), 2)
	end
end

local function contains(text, needle, label)
	if string.find(text, needle, 1, true) == nil then
		error(label .. ": missing " .. needle .. " in: " .. tostring(text), 2)
	end
end

local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in pairs(v) do
		out[k] = copy(x)
	end
	return out
end

local ORDER = {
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

local EXPECT = {
	idle_breathe = { length = 2.0, frames = 60, loop = true, priority = "Idle", rig = "unit", rigScale = 1, naturalSpeed = nil },
	idle_look = { length = 3.0, frames = 90, loop = true, priority = "Idle", rig = "unit", rigScale = 1, naturalSpeed = nil },
	walk_bouncy = { length = 1.0, frames = 30, loop = true, priority = "Movement", rig = "unit", rigScale = 1, naturalSpeed = 3.2 },
	run_fast = { length = 0.7, frames = 21, loop = true, priority = "Movement", rig = "unit", rigScale = 1, naturalSpeed = 8 },
	celebrate = { length = 2.2, frames = 66, loop = false, priority = "Action", rig = "unit", rigScale = 1, naturalSpeed = nil },
	carry_card = { length = 1.0, frames = 30, loop = true, priority = "Movement", rig = "unit", rigScale = 1, naturalSpeed = 3 },
	struggle_pull = { length = 1.5, frames = 45, loop = true, priority = "Action", rig = "unit", rigScale = 1, naturalSpeed = nil },
	guardian_roar = { length = 1.8, frames = 54, loop = false, priority = "Action", rig = "guardian", rigScale = 1.4, naturalSpeed = nil },
	guardian_carry = { length = 1.0, frames = 30, loop = true, priority = "Movement", rig = "guardian", rigScale = 1.4, naturalSpeed = 3.08 },
	player_sprint = { length = 0.5, frames = 15, loop = true, priority = "Action", rig = "player", rigScale = 1, naturalSpeed = 12 },
	player_slide = { length = 0.6, frames = 18, loop = true, priority = "Action", rig = "player", rigScale = 1, naturalSpeed = nil },
	player_dodge_roll = { length = 0.4, frames = 12, loop = false, priority = "Action", rig = "player", rigScale = 1, naturalSpeed = nil },
	player_wall_run = { length = 0.5, frames = 15, loop = true, priority = "Action", rig = "player", rigScale = 1, naturalSpeed = 12 },
	player_double_jump = { length = 0.4, frames = 12, loop = false, priority = "Action", rig = "player", rigScale = 1, naturalSpeed = nil },
	player_land = { length = 0.4, frames = 12, loop = false, priority = "Action", rig = "player", rigScale = 1, naturalSpeed = nil },
}

local UNIT_CLIPS = "../anim/clips/unit_animations.clips.json"
local GUARDIAN_CLIPS = "../anim/clips/guardian_animations.clips.json"
local PLAYER_CLIPS = "../anim/clips/player_animations.clips.json"

local AnimCatalog = loadModule("../ServerStorage/AnimCatalog.lua", sandbox({}))
local AnimClipCheck = loadModule("anim/AnimClipCheck.luau", sandbox({}))

local function loadJson(path)
	return serde.decode("json", fs.readFile(path))
end

local function loadLocalByName()
	local map = {}
	for _, rel in ipairs({ UNIT_CLIPS, GUARDIAN_CLIPS, PLAYER_CLIPS }) do
		for _, clip in ipairs(loadJson(rel).clips) do
			map[clip.name] = clip
		end
	end
	return map
end

local function findClip(data, name)
	for _, clip in ipairs(data.clips) do
		if clip.name == name then
			return clip
		end
	end
	error("clip not found: " .. name)
end

local function findKeyframe(clip, bone, time)
	for _, k in ipairs(clip.keyframes) do
		if k.bone == bone and math.abs(k.time - time) < 1e-6 then
			return k
		end
	end
	error(string.format("keyframe not found: %s @ %s", bone, tostring(time)))
end

local function quatX(deg)
	local half = math.rad(deg) / 2
	return { math.sin(half), 0, 0, math.cos(half) }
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

local function quotesRotX(deg)
	-- 3x3 rotation about X in degrees: R00=1, R11=cos, R12=-sin, R21=sin, R22=cos.
	local r = math.rad(deg)
	local c, s = math.cos(r), math.sin(r)
	return { 0, 0, 0, 1, 0, 0, 0, c, -s, 0, s, c }
end

local IDENTITY_CF = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local CF_FIELDS = { "X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22" }
local PRIORITY_TOKEN = { Idle = 0, Movement = 1, Action = 2, Core = 1000 }

local function makeRbxmx(opts)
	local ref = 0
	local function nextRef()
		ref += 1
		return string.format("RBX%08X", ref)
	end
	local lines = {}
	local function add(s)
		table.insert(lines, s)
	end
	local function prop(indent, tag, name, value)
		add(string.format('%s<%s name="%s">%s</%s>', string.rep("\t", indent), tag, name, tostring(value), tag))
	end
	add('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">')
	add(string.format('\t<Item class="KeyframeSequence" referent="%s">', nextRef()))
	add("\t\t<Properties>")
	prop(3, "bool", "Loop", opts.loop and "true" or "false")
	prop(3, "string", "Name", opts.name or "fixture_clip")
	prop(3, "token", "Priority", PRIORITY_TOKEN[opts.priority or "Movement"])
	add("\t\t</Properties>")
	for _, kf in ipairs(opts.keyframes) do
		add(string.format('\t\t<Item class="Keyframe" referent="%s">', nextRef()))
		add("\t\t\t<Properties>")
		prop(4, "string", "Name", "Keyframe")
		prop(4, "float", "Time", kf.time)
		add("\t\t\t</Properties>")
		for _, pose in ipairs(kf.poses) do
			add(string.format('\t\t\t<Item class="Pose" referent="%s">', nextRef()))
			add("\t\t\t\t<Properties>")
			add('\t\t\t\t\t<CoordinateFrame name="CFrame">')
			local cf = pose.cf or IDENTITY_CF
			for i, field in ipairs(CF_FIELDS) do
				add(string.format("\t\t\t\t\t\t<%s>%s</%s>", field, tostring(cf[i]), field))
			end
			add("\t\t\t\t\t</CoordinateFrame>")
			prop(5, "token", "EasingDirection", 0)
			prop(5, "token", "EasingStyle", 0)
			prop(5, "float", "MaskWeight", 0)
			prop(5, "string", "Name", pose.name)
			prop(5, "float", "Weight", 1)
			add("\t\t\t\t</Properties>")
			add("\t\t\t</Item>")
		end
		add("\t\t</Item>")
	end
	add("\t</Item>")
	add("</roblox>")
	return table.concat(lines, "\n") .. "\n"
end

-- ===== Catalog =====

test("catalog: header constants", function()
	eq(AnimCatalog.RigType, "R15", "RigType")
	eq(AnimCatalog.GroupId, 5809182, "GroupId")
	eq(AnimCatalog.Fps, 30, "Fps")
end)

test("catalog: fifteen clips in task order", function()
	eq(#AnimCatalog.Order, 15, "Order length")
	for i, name in ipairs(ORDER) do
		eq(AnimCatalog.Order[i], name, "Order[" .. i .. "]")
	end
	local names = AnimCatalog.names()
	eq(#names, 15, "names length")
	names[1] = "changed"
	eq(AnimCatalog.Order[1], "idle_breathe", "names() must return a copy")
end)

test("catalog: every clip has id, assetId, length, loop flag, priority, use", function()
	for _, name in ipairs(ORDER) do
		local clip = AnimCatalog.get(name)
		check(type(clip) == "table", name .. " missing from Clips")
		eq(clip.name, name, name .. ".name")
		check(type(clip.id) == "number" and clip.id > 0, name .. " id must be a positive number")
		eq(clip.assetId, "rbxassetid://" .. tostring(clip.id), name .. " assetId")
		check(type(clip.use) == "string" and #clip.use > 10, name .. " use text")
		local exp = EXPECT[name]
		near(clip.length, exp.length, 1e-9, name .. " length")
		eq(clip.frames, exp.frames, name .. " frames")
		eq(clip.loop, exp.loop, name .. " loop")
		eq(clip.priority, exp.priority, name .. " priority")
		eq(clip.rig, exp.rig, name .. " rig")
		eq(clip.rigScale, exp.rigScale, name .. " rigScale")
		eq(clip.naturalSpeed, exp.naturalSpeed, name .. " naturalSpeed")
		eq(AnimCatalog.Ids[name], clip.id, name .. " Ids map")
		eq(AnimCatalog.numericId(name), clip.id, name .. " numericId")
		eq(AnimCatalog.assetId(name), clip.assetId, name .. " assetId helper")
		eq(AnimCatalog.isLoop(name), exp.loop, name .. " isLoop")
		near(AnimCatalog.length(name), exp.length, 1e-9, name .. " length helper")
		check(AnimCatalog.get(name) == clip, name .. " get returns the same table")
	end
end)

test("catalog: unknown clip helpers are safe", function()
	eq(AnimCatalog.get("nope"), nil, "get unknown")
	eq(AnimCatalog.assetId("nope"), nil, "assetId unknown")
	eq(AnimCatalog.numericId("nope"), nil, "numericId unknown")
	eq(AnimCatalog.length("nope"), nil, "length unknown")
	eq(AnimCatalog.isLoop("nope"), false, "isLoop unknown")
end)

test("catalog: priority groups partition the fifteen clips", function()
	local seen = {}
	local total = 0
	for _, groupName in ipairs({ "Idle", "Movement", "Action" }) do
		check(type(AnimCatalog.Groups[groupName]) == "table", "missing group " .. groupName)
		for _, name in ipairs(AnimCatalog.Groups[groupName]) do
			check(not seen[name], "duplicate group entry " .. name)
			seen[name] = true
			eq(AnimCatalog.get(name).priority, groupName, name .. " group priority")
			total += 1
		end
	end
	eq(total, 15, "group total")
	eq(#AnimCatalog.Groups.Idle, 2, "Idle group size")
	eq(#AnimCatalog.Groups.Movement, 4, "Movement group size")
	eq(#AnimCatalog.Groups.Action, 9, "Action group size")
end)

test("catalog: matches animation_ids.json", function()
	local ids = loadJson("../animation_ids.json")
	eq(#ids.clips, 15, "ids clip count")
	for i, entry in ipairs(ids.clips) do
		eq(entry.name, ORDER[i], "ids order " .. i)
		local clip = AnimCatalog.get(entry.name)
		eq(tostring(clip.id), entry.id, entry.name .. " id")
		eq(clip.assetId, entry.assetId, entry.name .. " assetId")
		near(clip.length, entry.length, 1e-9, entry.name .. " length")
		eq(clip.frames, entry.frames, entry.name .. " frames")
		eq(clip.loop, entry.loop, entry.name .. " loop")
		eq(clip.priority, entry.priority, entry.name .. " priority")
		eq(clip.use, entry.use, entry.name .. " use")
		eq(clip.rig, entry.rig, entry.name .. " rig")
		eq(clip.rigScale, entry.rigScale, entry.name .. " rigScale")
		eq(clip.naturalSpeed, entry.naturalSpeed, entry.name .. " naturalSpeed")
		check(entry.moderationState ~= "Rejected", entry.name .. " moderation")
	end
end)

test("catalog: matches the local clip specs", function()
	local localByName = loadLocalByName()
	eq(#AnimClipCheck.OrderNames, #AnimCatalog.Order, "OrderNames length")
	for i, name in ipairs(ORDER) do
		eq(AnimClipCheck.OrderNames[i], name, "OrderNames[" .. i .. "]")
		eq(AnimCatalog.Order[i], name, "Order[" .. i .. "]")
	end
	for _, name in ipairs(ORDER) do
		local clip = AnimCatalog.get(name)
		local spec = localByName[name]
		check(spec ~= nil, "missing local clip " .. name)
		near(clip.length, spec.duration, 1e-9, name .. " duration")
		eq(clip.frames, spec.frames, name .. " frames")
		eq(clip.loop, spec.loop, name .. " loop")
		eq(clip.priority, spec.priority, name .. " priority")
		eq(clip.use, spec.use, name .. " use")
		eq(clip.rig, spec.rig, name .. " rig")
		eq(clip.rigScale, spec.rigScale, name .. " rigScale")
		eq(clip.naturalSpeed, spec.naturalSpeed, name .. " naturalSpeed")
	end
end)

-- ===== Clip checks: local clips =====

test("clips: unit clips pass joint names, limits and loop closure", function()
	local report = AnimClipCheck.checkLocalClips(loadJson(UNIT_CLIPS), UNIT_CLIPS)
	check(report.ok, AnimClipCheck.formatReport(report))
	eq(#report.issues, 0, "unit issues")
	eq(#report.clips, 7, "unit clip count")
end)

test("clips: guardian clips pass joint names, limits and loop closure", function()
	local report = AnimClipCheck.checkLocalClips(loadJson(GUARDIAN_CLIPS), GUARDIAN_CLIPS)
	check(report.ok, AnimClipCheck.formatReport(report))
	eq(#report.issues, 0, "guardian issues")
	eq(#report.clips, 2, "guardian clip count")
end)

test("clips: player clips pass joint names, limits and loop closure", function()
	local report = AnimClipCheck.checkLocalClips(loadJson(PLAYER_CLIPS), PLAYER_CLIPS)
	check(report.ok, AnimClipCheck.formatReport(report))
	eq(#report.issues, 0, "player issues")
	eq(#report.clips, 6, "player clip count")
end)

test("clips: all fifteen clips have the expected frames and safe rotations", function()
	local seen = {}
	for _, rel in ipairs({ UNIT_CLIPS, GUARDIAN_CLIPS, PLAYER_CLIPS }) do
		local report = AnimClipCheck.checkLocalClips(loadJson(rel), rel)
		for _, clip in ipairs(report.clips) do
			local exp = EXPECT[clip.name]
			check(exp ~= nil, "unexpected clip " .. tostring(clip.name))
			seen[clip.name] = true
			eq(clip.frames, exp.frames, clip.name .. " frames")
			near(clip.duration, exp.length, 1e-3, clip.name .. " duration")
			eq(clip.loop, exp.loop, clip.name .. " loop")
			check(clip.maxAngle.joint ~= nil, clip.name .. " has no rotations")
			local limit = AnimClipCheck.Limits[clip.maxAngle.joint]
			check(clip.maxAngle.deg <= limit + AnimClipCheck.ToleranceDeg, clip.name .. " max angle over limit")
			if exp.loop then
				check(clip.closure ~= nil, clip.name .. " loop closure missing")
				check(clip.closure.maxPos <= AnimClipCheck.ClosureTolerance, clip.name .. " loop position closure")
				check(clip.closure.maxRotDeg <= AnimClipCheck.ClosureTolerance, clip.name .. " loop rotation closure")
			end
		end
	end
	for _, name in ipairs(ORDER) do
		check(seen[name], "missing clip " .. name)
	end
end)

test("clips: rejects an unknown bone name", function()
	local data = loadJson(UNIT_CLIPS)
	local clip = findClip(data, "idle_breathe")
	findKeyframe(clip, "Head", 0).bone = "Tail"
	local report = AnimClipCheck.checkLocalClips(data, "bad bone")
	check(not report.ok, "unknown bone must fail")
	local found = false
	for _, issue in ipairs(report.issues) do
		if string.find(issue.message, 'unknown bone/joint name "Tail"', 1, true) then
			found = true
			eq(issue.joint, "Tail", "issue joint")
		end
	end
	check(found, "issue for Tail missing")
end)

test("clips: rejects a Motor6D joint name used as a bone name", function()
	local data = loadJson(UNIT_CLIPS)
	local clip = findClip(data, "idle_breathe")
	findKeyframe(clip, "LeftUpperArm", 0).bone = "LeftShoulder"
	local report = AnimClipCheck.checkLocalClips(data, "joint as bone")
	check(not report.ok, "joint name used as bone must fail")
	local found = false
	for _, issue in ipairs(report.issues) do
		if string.find(issue.message, "is an R15 joint name, not an R15 part name", 1, true) then
			found = true
			eq(issue.joint, "LeftShoulder", "issue joint")
		end
	end
	check(found, "joint-as-bone issue missing")
end)

test("clips: rejects a joint table with a non-R15 joint", function()
	local data = loadJson(UNIT_CLIPS)
	data.joints[1].name = "Spine"
	local report = AnimClipCheck.checkLocalClips(data, "bad joint table")
	check(not report.ok, "bad joints table must fail")
	local formatted = AnimClipCheck.formatReport(report)
	contains(formatted, 'unknown joint name "Spine"', "unknown joint report")
	contains(formatted, 'missing standard R15 joint "Root"', "missing joint report")
end)

test("clips: rejects rest part names and joints outside the R15 set", function()
	local data = loadJson(UNIT_CLIPS)
	data.rest.Tail = copy(data.rest.Head)
	data.rest.Head.joint = "Waist"
	local report = AnimClipCheck.checkLocalClips(data, "bad rest")
	check(not report.ok, "bad rest must fail")
	local formatted = AnimClipCheck.formatReport(report)
	contains(formatted, 'unknown rest part/joint name "Tail"', "unknown rest part report")
	contains(formatted, 'rest part "Head" has joint "Waist", expected "Neck"', "rest joint report")
end)

test("clips: reports a joint past its sane limit", function()
	local data = loadJson(UNIT_CLIPS)
	local clip = findClip(data, "celebrate")
	-- Keyframe rotations are world rotations, so compose the parent rotation with the local joint rotation.
	local parent = findKeyframe(clip, "UpperTorso", 0).rotation
	findKeyframe(clip, "Head", 0).rotation = qMul(parent, quatX(100))
	local report = AnimClipCheck.checkLocalClips({ joints = data.joints, rest = data.rest, clips = { clip } }, "over limit")
	check(not report.ok, "100 deg neck must fail (limit 60)")
	eq(#report.issues, 1, "issue count")
	local issue = report.issues[1]
	eq(issue.clip, "celebrate", "issue clip")
	eq(issue.joint, "Neck", "issue joint")
	eq(issue.frame, 0, "issue frame")
	contains(issue.message, "Neck rotates", "issue message")
	contains(issue.message, "(limit 60 deg)", "issue limit")
	local rec = report.clips[1]
	near(rec.maxAngles.Neck.deg, 100, 0.05, "Neck max angle")
	check(rec.maxAngle.deg >= 100, "clip max angle must include the 100 deg Neck rotation")
	local worked = false
	for _, part in ipairs({ "LeftShoulder", "RightShoulder" }) do
		if rec.maxAngle.joint == part then
			worked = true
		end
	end
	check(worked, "celebrate clip max joint stays a shoulder")
	local formatted = AnimClipCheck.formatReport(report)
	contains(formatted, "FAIL over limit", "format fail header")
	contains(formatted, "ISSUE [celebrate frame 0 joint Neck]", "format issue line")
end)

test("clips: normal neck rotation under the limit still passes", function()
	local data = loadJson(UNIT_CLIPS)
	local clip = findClip(data, "celebrate")
	local parent = findKeyframe(clip, "UpperTorso", 0).rotation
	findKeyframe(clip, "Head", 0).rotation = qMul(parent, quatX(30))
	local report = AnimClipCheck.checkLocalClips({ joints = data.joints, rest = data.rest, clips = { clip } }, "under limit")
	check(report.ok, AnimClipCheck.formatReport(report))
	near(report.clips[1].maxAngles.Neck.deg, 30, 0.05, "Neck max angle")
end)

test("clips: reports a looping clip whose last frame differs from the first", function()
	local data = loadJson(UNIT_CLIPS)
	local clip = findClip(data, "walk_bouncy")
	local last = clip.frames / clip.fps
	findKeyframe(clip, "Head", last).rotation = quatX(5)
	local report = AnimClipCheck.checkLocalClips({ joints = data.joints, rest = data.rest, clips = { clip } }, "broken loop")
	check(not report.ok, "broken loop must fail")
	local found = false
	for _, issue in ipairs(report.issues) do
		if string.find(issue.message, "loop does not close:", 1, true) then
			found = true
			eq(issue.joint, "Head", "loop issue part")
		end
	end
	check(found, "loop closure issue missing")
end)

-- ===== Clip checks: .rbxmx =====

test("rbxmx: valid KeyframeSequence passes", function()
	local cf = quotesRotX(15)
	local xml = makeRbxmx({
		name = "fixture_clip",
		loop = true,
		priority = "Movement",
		keyframes = {
			{ time = 0, poses = { { name = "HumanoidRootPart" }, { name = "LowerTorso" }, { name = "Head", cf = cf } } },
			{ time = 1.0, poses = { { name = "HumanoidRootPart" }, { name = "LowerTorso" }, { name = "Head", cf = cf } } },
		},
	})
	local report = AnimClipCheck.checkRbxmx(xml, "fixture.rbxmx")
	check(report.ok, AnimClipCheck.formatReport(report))
	eq(#report.clips, 1, "rbxmx clip count")
	local clip = report.clips[1]
	eq(clip.name, "fixture_clip", "rbxmx name")
	eq(clip.loop, true, "rbxmx loop")
	eq(clip.frames, 1, "rbxmx frames")
	near(clip.duration, 1.0, 1e-4, "rbxmx duration")
	eq(clip.priority, "Movement", "rbxmx priority")
	near(clip.maxAngle.deg, 15, 0.05, "rbxmx max angle")
	eq(clip.maxAngle.joint, "Neck", "rbxmx max joint")
	check(clip.closure ~= nil, "rbxmx loop closure missing")
	near(clip.closure.maxComponent, 0, 1e-6, "rbxmx closure")
end)

test("rbxmx: rejects a non-R15 Pose name", function()
	local xml = makeRbxmx({
		name = "bad_pose",
		loop = false,
		priority = "Idle",
		keyframes = { { time = 0, poses = { { name = "HumanoidRootPart" }, { name = "Tail" } } } },
	})
	local report = AnimClipCheck.checkRbxmx(xml, "bad_pose.rbxmx")
	check(not report.ok, "unknown Pose name must fail")
	contains(AnimClipCheck.formatReport(report), 'unknown Pose/joint name "Tail"', "rbxmx unknown pose report")
end)

test("rbxmx: rejects a joint name used as a Pose name", function()
	local xml = makeRbxmx({
		name = "bad_joint_pose",
		loop = false,
		priority = "Idle",
		keyframes = { { time = 0, poses = { { name = "HumanoidRootPart" }, { name = "LeftElbow" } } } },
	})
	local report = AnimClipCheck.checkRbxmx(xml, "bad_joint_pose.rbxmx")
	check(not report.ok, "joint name as Pose must fail")
	contains(AnimClipCheck.formatReport(report), 'Pose "LeftElbow" is an R15 joint name, not an R15 part name', "rbxmx joint pose report")
end)

test("rbxmx: reports a Pose CFrame rotation past the limit", function()
	local cf = quotesRotX(120)
	local xml = makeRbxmx({
		name = "over_limit",
		loop = false,
		priority = "Action",
		keyframes = { { time = 0, poses = { { name = "HumanoidRootPart" }, { name = "Head", cf = cf } } } },
	})
	local report = AnimClipCheck.checkRbxmx(xml, "over_limit.rbxmx")
	check(not report.ok, "120 deg neck Pose must fail")
	local found = false
	for _, issue in ipairs(report.issues) do
		if issue.joint == "Neck" and string.find(issue.message, "(limit 60 deg)", 1, true) then
			found = true
			near(report.clips[1].maxAngles.Neck.deg, 120, 0.05, "rbxmx Neck angle")
		end
	end
	check(found, "rbxmx over-limit issue missing")
end)

test("rbxmx: reports a looping KeyframeSequence that does not close", function()
	local xml = makeRbxmx({
		name = "broken_loop",
		loop = true,
		priority = "Movement",
		keyframes = {
			{ time = 0, poses = { { name = "Head" } } },
			{ time = 1.0, poses = { { name = "Head", cf = quotesRotX(15) } } },
		},
	})
	local report = AnimClipCheck.checkRbxmx(xml, "broken_loop.rbxmx")
	check(not report.ok, "broken rbxmx loop must fail")
	contains(AnimClipCheck.formatReport(report), "loop does not close:", "rbxmx loop report")
end)

test("rbxmx: rejects non-KeyframeSequence roots", function()
	local report = AnimClipCheck.checkRbxmx('<roblox version="4"></roblox>', "empty.rbxmx")
	check(not report.ok, "empty rbxmx must fail")
	contains(AnimClipCheck.formatReport(report), "root is not a KeyframeSequence", "empty rbxmx report")
end)

-- ===== Recorded ids =====

test("ids: animation_ids.json matches the local clips", function()
	local ids = loadJson("../animation_ids.json")
	local report = AnimClipCheck.checkIds(ids, loadLocalByName())
	check(report.ok, AnimClipCheck.formatReport(report))
	eq(#ids.clips, 15, "ids clip count")
	for _, entry in ipairs(ids.clips) do
		check(type(entry.id) == "string" and string.match(entry.id, "^%d+$") ~= nil, entry.name .. " numeric id string")
		eq(entry.assetId, "rbxassetid://" .. entry.id, entry.name .. " assetId")
		eq(type(entry.loop), "boolean", entry.name .. " loop flag")
		eq(type(entry.length), "number", entry.name .. " length")
		check(type(entry.use) == "string" and #entry.use > 10, entry.name .. " use")
	end
end)

test("ids: rejects wrong length, loop flag, assetId and missing clips", function()
	local localByName = loadLocalByName()
	local base = loadJson("../animation_ids.json")
	local function issuesOf(mutate, label, needle)
		local ids = copy(base)
		mutate(ids)
		local report = AnimClipCheck.checkIds(ids, localByName)
		check(not report.ok, label .. " must fail")
		contains(AnimClipCheck.formatReport(report), needle, label .. " report")
	end
	issuesOf(function(ids) ids.clips[1].length = 9 end, "wrong length", "length 9 does not match local clip duration 2")
	issuesOf(function(ids) ids.clips[2].loop = false end, "wrong loop", "loop flag false does not match local clip true")
	issuesOf(function(ids) ids.clips[3].assetId = "rbxassetid://1" end, "wrong assetId", "does not match id")
	issuesOf(function(ids) table.remove(ids.clips) end, "missing clip", 'missing clip "player_land"')
	issuesOf(function(ids) ids.clips[4].id = ids.clips[3].id; ids.clips[4].assetId = ids.clips[3].assetId end, "duplicate id", "reuses asset id")
	issuesOf(function(ids) ids.clips[1].id = "abc" end, "bad id", "invalid numeric id")
	issuesOf(function(ids) ids.clips[1].use = "something else" end, "wrong use", "intended use text does not match")
	issuesOf(function(ids) table.insert(ids.clips, copy(ids.clips[1])); ids.clips[#ids.clips].name = "mystery" end, "extra clip", 'unexpected clip "mystery"')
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
