-- r15_tests.luau: tests for the standard Roblox R15 unit + guardian rigs, manifests and fallback path.
-- Loads the exported modules from extracted/ in a sandbox, like run_tests.luau, so the tests check the
-- scripts that are inside Place1.rbxl. Also cross-checks blender/r15_asset_ids.json and
-- blender/guardians/asset_ids.json.
-- Run from devtools/:  lune run tests/r15_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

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

local function contains(src, needle, label)
	if string.find(src, needle, 1, true) == nil then
		error(label .. ": missing " .. needle, 2)
	end
end

local function vecEq(actual, expected, label)
	check(type(actual) == "table" and #actual == 3, label .. ": not a vector")
	for i = 1, 3 do
		near(actual[i], expected[i], 0.002, label .. "[" .. i .. "]")
	end
end

local R15Catalog = loadModule(OUT_DIR .. "ReplicatedStorage.R15Catalog.luau", sandbox({}))
local UnitCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.UnitCatalog.luau", sandbox({}))
local GuardianCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.GuardianCatalog.luau", sandbox({}))
local HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
local UnitManifest = loadModule(OUT_DIR .. "ServerStorage.UnitManifest.luau", sandbox({}))
local GuardianManifest = loadModule(OUT_DIR .. "ServerStorage.GuardianManifest.luau", sandbox({}))
local CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
local r15Ids = serde.decode("json", fs.readFile("../blender/r15_asset_ids.json"))
local guardianIds = serde.decode("json", fs.readFile("../blender/guardians/asset_ids.json"))
local guardianMap = serde.decode("json", fs.readFile("../guardians/guardian_map.json"))

-- Canonical Roblox R15 data, written out here independently from R15Catalog so the test catches edits.
local R15_PARTS = {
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
local R15_BODY = {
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
-- name, part0, part1, c0, c1
local R15_JOINTS = {
	{ "Root", "HumanoidRootPart", "LowerTorso", { 0, -1, 0 }, { 0, -0.2, 0 } },
	{ "Waist", "LowerTorso", "UpperTorso", { 0, 0.2, 0 }, { 0, -0.849, 0 } },
	{ "Neck", "UpperTorso", "Head", { 0, 0.849, 0 }, { 0, -0.5758, 0 } },
	{ "LeftShoulder", "UpperTorso", "LeftUpperArm", { -0.9716, 0.5975, 0 }, { 0.5005, 0.4189, 0 } },
	{ "LeftElbow", "LeftUpperArm", "LeftLowerArm", { 0.0005, -0.3549, 0 }, { 0.0005, 0.2748, 0 } },
	{ "LeftWrist", "LeftLowerArm", "LeftHand", { 0.0005, -0.5322, 0 }, { 0.0005, 0.1316, 0 } },
	{ "RightShoulder", "UpperTorso", "RightUpperArm", { 0.9716, 0.5975, 0 }, { -0.5005, 0.4189, 0 } },
	{ "RightElbow", "RightUpperArm", "RightLowerArm", { 0, -0.355, 0 }, { 0, 0.2747, 0 } },
	{ "RightWrist", "RightLowerArm", "RightHand", { 0, -0.5322, 0 }, { 0, 0.1316, 0 } },
	{ "LeftHip", "LowerTorso", "LeftUpperLeg", { -0.5, -0.2, 0 }, { 0, 0.4714, 0 } },
	{ "LeftKnee", "LeftUpperLeg", "LeftLowerLeg", { 0, -0.4493, 0 }, { 0, 0.4132, 0 } },
	{ "LeftAnkle", "LeftLowerLeg", "LeftFoot", { 0, -0.5965, 0 }, { 0, 0.106, 0 } },
	{ "RightHip", "LowerTorso", "RightUpperLeg", { 0.5, -0.2, 0 }, { 0, 0.4714, 0 } },
	{ "RightKnee", "RightUpperLeg", "RightLowerLeg", { 0, -0.4492, 0 }, { 0, 0.4134, 0 } },
	{ "RightAnkle", "RightLowerLeg", "RightFoot", { 0, -0.5965, 0 }, { 0, 0.106, 0 } },
}
local OFFICIAL = { idle = "507766666", walk = "507777826", run = "507767714" }
local UNIT_HEIGHT = 5.4572
local GUARDIAN_SCALE = 1.4
local GUARDIAN_HEIGHT = 7.6401
local UNIT_ROOT = 3.1924
local GUARDIAN_ROOT = 4.4694
local LEGACY_ROOT = 2.955
local PACKS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local CLIPS = { "idle", "walk", "run" }

local function loadPlaceModule(scriptName)
	return loadModule(
		OUT_DIR .. "ServerStorage." .. scriptName .. ".luau",
		sandbox({
			game = {
				GetService = function()
					return { LoadAsset = function() end }
				end,
			},
		})
	)
end

local function extractedFiles()
	local set = {}
	for _, name in ipairs(fs.readDir(OUT_DIR)) do
		set[name] = true
	end
	return set
end

-- ServerStorage modules owned by the prop kit (PropManifest -> Pack_<prop id> and Unit_<helper id>).
-- They share the Unit_ / Pack_ naming with the R15 units and guardians, so the counts below skip them.
local function propKitModuleNames()
	local set = {}
	local ok, src = pcall(fs.readFile, OUT_DIR .. "ServerStorage.PropManifest.luau")
	if not ok or type(src) ~= "string" then
		return set
	end
	for moduleName in string.gmatch(src, 'moduleName = "([%w_]+)"') do
		set[moduleName] = true
	end
	return set
end

-- ===== 1. R15Catalog: part name list, joint map, animations, heights =====

test("r15 catalog: standard part name list (15 body parts + HumanoidRootPart)", function()
	eq(#R15Catalog.Parts, 16, "part count")
	for i, name in ipairs(R15_PARTS) do
		eq(R15Catalog.Parts[i], name, "part " .. i)
		check(R15Catalog.isR15Part(name), name .. " is an R15 part")
	end
	eq(#R15Catalog.BodyParts, 15, "body part count")
	for i, name in ipairs(R15_BODY) do
		eq(R15Catalog.BodyParts[i], name, "body part " .. i)
	end
	eq(R15Catalog.isR15Part("Torso"), false, "old R6 Torso is not an R15 part")
	eq(R15Catalog.isR15Part("Left Arm"), false, "old part names are not R15 parts")
	eq(R15Catalog.isR15Part(nil), false, "nil part")
	check(R15Catalog.isAccessoryPart("Acc_Head"), "Acc_Head is an accessory part")
	check(R15Catalog.isAccessoryPart("Acc_LeftHand"), "Acc_LeftHand is an accessory part")
	eq(R15Catalog.isAccessoryPart("Head"), false, "Head is not an accessory part")
	eq(R15Catalog.isAccessoryPart(nil), false, "nil accessory part")
	eq(R15Catalog.RigType, "R15", "rig type")
	eq(R15Catalog.AccessoryPrefix, "Acc_", "accessory prefix")
end)

test("r15 catalog: 15 standard joints with canonical parent, child and C0/C1 values", function()
	eq(#R15Catalog.Joints, 15, "joint count")
	eq(#R15Catalog.JointNames, 15, "joint name count")
	for i, row in ipairs(R15_JOINTS) do
		local name, part0, part1, c0, c1 = row[1], row[2], row[3], row[4], row[5]
		local joint = R15Catalog.Joints[i]
		eq(joint.name, name, "joint " .. i .. " name")
		eq(joint.part0, part0, name .. " part0")
		eq(joint.part1, part1, name .. " part1")
		vecEq(joint.c0, c0, name .. " c0")
		vecEq(joint.c1, c1, name .. " c1")
		eq(R15Catalog.JointNames[i], name, "JointNames " .. i)
		eq(R15Catalog.JointByName[name], joint, name .. " JointByName")
		eq(R15Catalog.JointByChild[part1], joint, name .. " JointByChild")
		eq(R15Catalog.ParentOf[part1], part0, name .. " ParentOf")
		eq(R15Catalog.JointOfChild[part1], name, name .. " JointOfChild")
		check(R15Catalog.Sizes[part1] ~= nil, name .. " child size exists")
		check(#R15Catalog.Sizes[part1] == 3, name .. " child size is a Vector3")
	end
	eq(R15Catalog.ParentOf.HumanoidRootPart, nil, "root part has no parent")
	eq(R15Catalog.JointOfChild.HumanoidRootPart, nil, "root part has no joint")
	eq(R15Catalog.JointByChild.Head.part0, "UpperTorso", "Head hangs from UpperTorso")
	eq(R15Catalog.JointByChild.LeftFoot.part0, "LeftLowerLeg", "LeftFoot hangs from LeftLowerLeg")
end)

test("r15 catalog: official Roblox R15 animation ids and walk/run speed sync", function()
	for i, clip in ipairs(CLIPS) do
		eq(R15Catalog.Animations[clip], OFFICIAL[clip], clip .. " animation id")
		eq(R15Catalog.ClipNames[i], clip, "clip name " .. clip)
	end
	eq(#R15Catalog.ClipNames, 3, "clip name count")
	eq(R15Catalog.animationForClip("idle"), OFFICIAL.idle, "idle animation")
	eq(R15Catalog.animationForClip("walk"), OFFICIAL.walk, "walk animation")
	eq(R15Catalog.animationForClip("run"), OFFICIAL.run, "run animation")
	eq(R15Catalog.animationForClip("nope"), OFFICIAL.idle, "unknown clip is idle")
	eq(R15Catalog.animationForClip(nil), OFFICIAL.idle, "nil clip is idle")
	eq(R15Catalog.NaturalSpeed.walk, 6, "natural walk speed")
	eq(R15Catalog.NaturalSpeed.run, 16, "natural run speed")
	-- Units (scale 1): walk at 5 studs/s and run at 8 studs/s (HatchMath.UnitWalkSpeed / UnitRunSpeed).
	near(R15Catalog.animationSpeed("walk", 5, 1), 5 / 6, 1e-6, "unit walk clip speed")
	near(R15Catalog.animationSpeed("run", 8, 1), 8 / 16, 1e-6, "unit run clip speed")
	-- Guardians (scale 1.4): chase run at 14 studs/s, overdrive run at 14 * 1.15, return walk at 14 studs/s.
	near(
		R15Catalog.animationSpeed("run", 14, GUARDIAN_SCALE),
		14 / (16 * GUARDIAN_SCALE),
		1e-6,
		"guardian chase run clip speed"
	)
	near(
		R15Catalog.animationSpeed("run", 14 * 1.15, GUARDIAN_SCALE),
		(14 * 1.15) / (16 * GUARDIAN_SCALE),
		1e-6,
		"guardian overdrive run clip speed"
	)
	near(
		R15Catalog.animationSpeed("walk", 14, GUARDIAN_SCALE),
		14 / (6 * GUARDIAN_SCALE),
		1e-6,
		"guardian return walk clip speed"
	)
	eq(R15Catalog.animationSpeed("idle", 14, GUARDIAN_SCALE), 1, "idle never speeds up")
	eq(R15Catalog.animationSpeed("walk", 0, 1), 1, "zero speed is 1")
	eq(R15Catalog.animationSpeed("walk", nil, 1), 1, "nil speed is 1")
	eq(R15Catalog.animationSpeed("walk", 0 / 0, 1), 1, "NaN speed is 1")
	eq(R15Catalog.animationSpeed("walk", 1000, 1), R15Catalog.MaxAnimationSpeed, "fast speed clamped")
	eq(R15Catalog.animationSpeed("walk", 0.001, 1), R15Catalog.MinAnimationSpeed, "slow speed clamped")
	eq(R15Catalog.animationSpeed("walk", 5, 0), 5 / 6, "bad scale falls back to 1")
end)

test("r15 catalog: heights, scale and module checks", function()
	eq(R15Catalog.HipHeight, 2.1924, "R15 HipHeight")
	eq(R15Catalog.RootHeight, 3.1924, "R15 root height")
	eq(R15Catalog.HeightStuds, 5.4572, "R15 height")
	eq(R15Catalog.GuardianScale, 1.4, "guardian scale")
	eq(R15Catalog.rootHeight(1), 3.1924, "unit root height")
	near(R15Catalog.rootHeight(1.4), 4.46936, 1e-6, "guardian root height")
	eq(R15Catalog.rootHeight(nil), 3.1924, "nil scale root height")
	eq(R15Catalog.hipHeight(1), 2.1924, "unit hip height")
	near(R15Catalog.hipHeight(1.4), 3.06936, 1e-6, "guardian hip height")
	eq(R15Catalog.FeetY, -0.0001, "feet y")
	near(UNIT_HEIGHT * GUARDIAN_SCALE, GUARDIAN_HEIGHT, 1e-3, "guardian is 1.4x the unit height")
	check(
		R15Catalog.isR15Module({ rigType = "R15", spawn = function() end, play = function() end }),
		"R15 module detected"
	)
	eq(R15Catalog.isR15Module({ rigType = "R15", spawn = function() end }), false, "module without play is not R15")
	eq(R15Catalog.isR15Module({ rigType = "R15", play = function() end }), false, "module without spawn is not R15")
	eq(R15Catalog.isR15Module({ spawn = function() end, play = function() end }), false, "legacy module is not R15")
	eq(R15Catalog.isR15Module(nil), false, "nil module")
	eq(R15Catalog.isR15Module(false), false, "false module")
	eq(UnitCatalog.RigType, "R15", "UnitCatalog rig type")
	eq(GuardianCatalog.RigType, "R15", "GuardianCatalog rig type")
end)

test("r15 catalog: inspectModule reports missing parts, missing joints, height and feet", function()
	local empty = R15Catalog.inspectModule({})
	eq(#empty.missingParts, 16, "empty module misses all 16 parts")
	eq(#empty.missingJoints, 15, "empty module misses all 15 joints")
	eq(empty.joints, 0, "empty module joint count")

	local partial = {
		parts = {
			{
				name = "LowerTorso",
				parent = "HumanoidRootPart",
				joint = "Root",
				size = { 2, 0.4, 1 },
				center = { 0, 2.4, 0 },
				c0 = { 0, -1, 0 },
				c1 = { 0, -0.2, 0 },
			},
			{
				name = "Head",
				parent = "Torso",
				joint = "Neck",
				size = { 1.2, 1.2, 1.2 },
				center = { 0, 4.9, 0 },
				c0 = { 0, 0.8, 0 },
				c1 = { 0, -0.6, 0 },
			},
		},
		accessories = {},
	}
	local rep = R15Catalog.inspectModule(partial)
	eq(rep.parts, 2, "partial module part count")
	eq(#rep.missingParts, 14, "partial module missing part count")
	eq(rep.joints, 1, "partial module joint count (Head hangs from the old Torso, not UpperTorso)")
	check(table.concat(rep.missingParts, ","):find("LeftHand", 1, true) ~= nil, "LeftHand reported missing")
	check(
		table.concat(rep.missingJoints, ","):find("Neck", 1, true) ~= nil,
		"Neck reported missing (Head parent is Torso)"
	)

	local wrongJoint = {
		parts = {
			{
				name = "Head",
				parent = "UpperTorso",
				joint = "Head",
				size = { 1.2, 1.2, 1.2 },
				center = { 0, 4.9, 0 },
				c0 = { 0, 0.8, 0 },
				c1 = { 0, -0.6, 0 },
			},
		},
	}
	local wj = R15Catalog.inspectModule(wrongJoint)
	check(
		table.concat(wj.missingJoints, ","):find("Neck", 1, true) ~= nil,
		"joint with the wrong name is reported missing"
	)
end)

-- ===== 2. Unit manifest + modules + legacy fallback =====

test("unit manifest: all 55 cards point at an R15 model with official clips and a legacy fallback", function()
	local count, seen, legacySeen = 0, {}, {}
	for _, card in ipairs(CardData.cards) do
		local entry = UnitCatalog.entryFor(UnitManifest, card.id)
		check(entry ~= nil, "no manifest entry for " .. card.id)
		eq(entry.rigType, "R15", card.id .. " rigType")
		eq(type(entry.modelAssetId), "string", card.id .. " model id type")
		check(string.match(entry.modelAssetId, "^%d+$") ~= nil, card.id .. " model id is numeric")
		for _, clip in ipairs(CLIPS) do
			eq(entry.animations[clip], OFFICIAL[clip], card.id .. " " .. clip .. " is the official R15 clip")
		end
		check(not seen[entry.modelAssetId], "duplicate R15 model id " .. entry.modelAssetId)
		seen[entry.modelAssetId] = true
		local fb = UnitCatalog.fallbackEntryFor(UnitManifest, card.id)
		check(fb ~= nil, card.id .. " has a legacy fallback entry")
		check(string.match(tostring(fb.modelAssetId), "^%d+$") ~= nil, card.id .. " fallback id is numeric")
		check(tostring(fb.modelAssetId) ~= entry.modelAssetId, card.id .. " fallback id differs from the R15 id")
		check(not legacySeen[tostring(fb.modelAssetId)], "duplicate fallback id " .. tostring(fb.modelAssetId))
		legacySeen[tostring(fb.modelAssetId)] = true
		for _, clip in ipairs(CLIPS) do
			check(
				type(fb.animations[clip]) == "string" and fb.animations[clip] ~= "",
				card.id .. " fallback " .. clip .. " clip"
			)
		end
		eq(
			UnitCatalog.moduleNameFor(UnitManifest, card.id),
			"Unit_" .. entry.modelAssetId,
			card.id .. " R15 module name"
		)
		eq(
			UnitCatalog.fallbackModuleNameFor(UnitManifest, card.id),
			"Unit_" .. tostring(fb.modelAssetId),
			card.id .. " fallback module name"
		)
		count += 1
	end
	eq(count, 55, "card count")
	eq(count, #CardData.cards, "every card mapped")
	local total = 0
	for _ in pairs(UnitManifest) do
		total += 1
	end
	eq(total, 55, "manifest entry count")
	check(not seen["110100635786883"], "the old custom-rig p1-01 id is not an R15 id")
	eq("110100635786883", tostring(UnitManifest["p1-01"].fallback.modelAssetId), "p1-01 legacy fallback id")
	eq("118918940445755", tostring(UnitManifest["p1-09"].fallback.modelAssetId), "p1-09 legacy fallback id")
	eq("92832529664703", tostring(UnitManifest["p6-09"].fallback.modelAssetId), "p6-09 legacy fallback id")
	eq("105009350760046", tostring(UnitManifest["p6-10"].fallback.modelAssetId), "p6-10 legacy fallback id")
end)

test("unit modules: all 55 R15 modules are complete standard R15 rigs in the place", function()
	local files = extractedFiles()
	local propKit = propKitModuleNames()
	local moduleCount, legacyCount = 0, 0
	for name in pairs(files) do
		local moduleName = string.match(name, "^ServerStorage%.(Unit_%d+)%.luau$")
		if moduleName and not propKit[moduleName] then
			moduleCount += 1
		end
	end
	for _, card in ipairs(CardData.cards) do
		local entry = UnitManifest[card.id]
		local modName = UnitCatalog.moduleNameFor(UnitManifest, card.id)
		check(files["ServerStorage." .. modName .. ".luau"], modName .. " missing from the place")
		local mod = loadPlaceModule(modName)
		check(R15Catalog.isR15Module(mod), modName .. " is an R15 module")
		eq(mod.kind, "unit", modName .. " kind")
		eq(mod.modelAssetId, entry.modelAssetId, modName .. " model id")
		eq(mod.rigType, "R15", modName .. " rigType")
		eq(mod.scale, 1, modName .. " scale")
		eq(mod.animations.idle, OFFICIAL.idle, modName .. " idle id")
		eq(mod.animations.walk, OFFICIAL.walk, modName .. " walk id")
		eq(mod.animations.run, OFFICIAL.run, modName .. " run id")
		near(mod.rootHeight, UNIT_ROOT, 0.002, modName .. " rootHeight")
		near(mod.hipHeight, 2.1924 * 1, 0.002, modName .. " hipHeight")
		local rep = R15Catalog.inspectModule(mod)
		eq(rep.parts, 16, modName .. " part count")
		eq(rep.bodyParts, 15, modName .. " body part count")
		eq(rep.joints, 15, modName .. " joint count")
		eq(#rep.missingParts, 0, modName .. " missing parts: " .. table.concat(rep.missingParts, ","))
		eq(#rep.missingJoints, 0, modName .. " missing joints: " .. table.concat(rep.missingJoints, ","))
		near(rep.height, UNIT_HEIGHT, 0.01, modName .. " height")
		near(rep.feetY, -0.0001, 0.01, modName .. " feet y")
		check(rep.accessories >= 1, modName .. " keeps its Acc_* accessory parts")

		local src = fs.readFile(OUT_DIR .. "ServerStorage." .. modName .. ".luau")
		contains(src, "HumanoidRigType.R15", modName .. " R15 Humanoid")
		contains(src, 'Instance.new("Animator")', modName .. " Animator")
		contains(src, "rbxassetid://" .. OFFICIAL.idle, modName .. " idle animation")
		contains(src, "rbxassetid://" .. OFFICIAL.walk, modName .. " walk animation")
		contains(src, "rbxassetid://" .. OFFICIAL.run, modName .. " run animation")
		contains(src, 'modelAssetId = "' .. entry.modelAssetId .. '"', modName .. " model id in source")
		contains(src, "WeldConstraint", modName .. " accessory weld")
		contains(src, "motor.Name = p.joint", modName .. " Motor6D joints")

		local fbName = UnitCatalog.fallbackModuleNameFor(UnitManifest, card.id)
		check(files["ServerStorage." .. fbName .. ".luau"], fbName .. " legacy fallback module missing from the place")
		local fbSrc = fs.readFile(OUT_DIR .. "ServerStorage." .. fbName .. ".luau")
		contains(fbSrc, "function Unit.spawn", fbName .. " legacy spawn")
		contains(fbSrc, "function Unit.play", fbName .. " legacy play")
		legacyCount += 1
	end
	eq(
		moduleCount,
		314,
		"55 silhouette-pack R15 Unit_ modules + 55 0.39.0 low-poly R15 Unit_ modules (legacy) + 55 full-detail legacy R15 Unit_ modules + 29 earlier legacy R15 Unit_ modules + 55 custom fallback Unit_ modules + 55 converted 0.77.0 R15 Base Plus Accessories Unit_ modules + 10 0.98.0 Unit Looks Stage 2 Unit_ modules in ServerStorage"
	)
	eq(legacyCount, 55, "legacy fallback count")
end)

test("unit fallback: old custom-rig module loads when the R15 module fails", function()
	local r15Name = UnitCatalog.moduleNameFor(UnitManifest, "p1-01")
	local asked = nil
	local mod, err = UnitCatalog.loadModule(UnitManifest, "p1-01", function(name)
		asked = name
		error("Missing child " .. name)
	end)
	eq(asked, r15Name, "loader asked for the R15 module")
	eq(mod, nil, "failed R15 module is nil")
	check(type(err) == "string" and string.find(err, r15Name, 1, true) ~= nil, "error names the R15 module")

	local fbAsked = nil
	local fbMod, fbErr = UnitCatalog.loadFallbackModule(UnitManifest, "p1-01", function(name)
		fbAsked = name
		return { spawn = function() end, play = function() end, modelAssetId = name }
	end)
	eq(fbErr, nil, "fallback loads")
	eq(fbAsked, "Unit_110100635786883", "loader asked for the legacy module")
	check(
		type(fbMod) == "table" and type(fbMod.spawn) == "function" and type(fbMod.play) == "function",
		"fallback module has spawn/play"
	)
	eq(UnitCatalog.isR15Module(fbMod), false, "legacy fallback module is not an R15 module")

	-- The real legacy module in the place loads and has spawn/play.
	local realLegacy = loadPlaceModule(UnitCatalog.fallbackModuleNameFor(UnitManifest, "p1-01"))
	eq(type(realLegacy.spawn), "function", "legacy p1-01 spawn")
	eq(type(realLegacy.play), "function", "legacy p1-01 play")
	eq(realLegacy.rigType, nil, "legacy p1-01 module is not marked R15")

	local noFb, noFbErr = UnitCatalog.loadFallbackModule(
		{ p1 = { modelAssetId = "1", animations = OFFICIAL } },
		"p1",
		function()
			error("should not be called")
		end
	)
	eq(noFb, nil, "entry without fallback has no fallback module")
	check(string.find(noFbErr, "no fallback model", 1, true) ~= nil, "missing fallback error message")
	eq(UnitCatalog.fallbackEntryFor(UnitManifest, "zone9-99"), nil, "unknown card fallback is nil")
	eq(UnitCatalog.fallbackModuleNameFor(UnitManifest, "zone9-99"), nil, "unknown card fallback module is nil")

	local badFb = {
		p1 = {
			modelAssetId = "10",
			animations = OFFICIAL,
			fallback = { modelAssetId = "20", animations = { idle = "1", walk = "2" } },
		},
	}
	eq(UnitCatalog.fallbackEntryFor(badFb, "p1"), nil, "fallback missing a clip is rejected")
	eq(
		UnitCatalog.fallbackEntryFor({
			p1 = {
				modelAssetId = "10",
				animations = OFFICIAL,
				fallback = { modelAssetId = "", animations = OFFICIAL },
			},
		}, "p1"),
		nil,
		"fallback with empty id is rejected"
	)
	eq(UnitCatalog.fallbackEntryFor(nil, "p1"), nil, "nil manifest has no fallback")

	local noPlay, noPlayErr = UnitCatalog.loadFallbackModule(UnitManifest, "p1-01", function()
		return { spawn = function() end }
	end)
	eq(noPlay, nil, "fallback module without play is rejected")
	check(string.find(noPlayErr, "spawn/play", 1, true) ~= nil, "fallback error says spawn/play missing")
	local noLoader, noLoaderErr = UnitCatalog.loadFallbackModule(UnitManifest, "p1-01", nil)
	eq(noLoader, nil, "fallback without loader is nil")
	check(string.find(noLoaderErr, "no module loader", 1, true) ~= nil, "fallback error says loader missing")
end)

-- ===== 3. Guardian manifest + modules + legacy fallback =====

test(
	"guardian manifest: 6 R15 guardians at per-guardian scale with official clips, legacy fallback and unchanged packs",
	function()
		local count = 0
		for _ in pairs(GuardianManifest) do
			count += 1
		end
		eq(count, 6, "manifest entry count")
		for i, packId in ipairs(PACKS) do
			local entry = GuardianCatalog.entryFor(GuardianManifest, i)
			check(entry ~= nil, packId .. " entry missing")
			local g = entry.guardian
			local gm = guardianMap.guardians["g" .. i]
			check(gm ~= nil, packId .. " guardian_map entry")
			eq(g.rigType, "R15", packId .. " guardian rigType")
			check(string.match(g.modelAssetId, "^%d+$") ~= nil, packId .. " guardian id is numeric")
			eq(g.scale, gm.scale, packId .. " guardian scale")
			near(g.heightStuds, gm.heightStuds, 0.01, packId .. " guardian height")
			check(g.scale >= 1.8 and g.scale <= 2.4, packId .. " guardian scale in 1.8x..2.4x unit range")
			local cfg = GuardianCatalog.guardianAnimFor(GuardianManifest, packId)
			check(cfg ~= nil, packId .. " per-guardian roar/chase/carry choice")
			for _, slot in ipairs({ "roar", "chase", "carry" }) do
				eq(cfg[slot].clip, gm.anim[slot].clip, packId .. " " .. slot .. " clip")
				near(cfg[slot].speed, gm.anim[slot].speed, 1e-6, packId .. " " .. slot .. " speed")
			end
			check(string.find(gm.anim.roar.clip, "guardian") ~= nil, packId .. " roar uses a guardian animation")
			for _, clip in ipairs(CLIPS) do
				eq(g.animations[clip], OFFICIAL[clip], packId .. " " .. clip .. " is the official R15 clip")
			end
			local fb = GuardianCatalog.fallbackGuardianEntryFor(GuardianManifest, packId)
			check(fb ~= nil, packId .. " guardian fallback entry")
			check(string.match(tostring(fb.modelAssetId), "^%d+$") ~= nil, packId .. " fallback id is numeric")
			check(tostring(fb.modelAssetId) ~= g.modelAssetId, packId .. " fallback id differs from the R15 id")
			for _, clip in ipairs(CLIPS) do
				check(
					type(fb.animations[clip]) == "string" and fb.animations[clip] ~= "",
					packId .. " fallback " .. clip .. " clip"
				)
			end
			eq(
				GuardianCatalog.fallbackGuardianModuleNameFor(GuardianManifest, i),
				"Guardian_" .. tostring(fb.modelAssetId),
				packId .. " fallback module name"
			)
			eq(
				GuardianCatalog.guardianModuleNameFor(GuardianManifest, packId),
				"Guardian_" .. g.modelAssetId,
				packId .. " R15 module name"
			)
			check(string.match(entry.pack.modelAssetId, "^%d+$") ~= nil, packId .. " pack id is numeric")
			eq(entry.pack.modelAssetId, guardianIds.packs[packId].modelAssetId, packId .. " pack id unchanged")
		end
		eq(tostring(GuardianManifest.p1.guardian.fallback.modelAssetId), "122187296430779", "p1 legacy guardian id")
		eq(tostring(GuardianManifest.p6.guardian.fallback.modelAssetId), "92732402737135", "p6 legacy guardian id")
		eq(GuardianCatalog.fallbackGuardianEntryFor({}, "p1"), nil, "missing pack has no fallback")
		eq(GuardianCatalog.fallbackGuardianEntryFor(nil, 1), nil, "nil manifest has no fallback")
	end
)

test("guardian modules: all 6 R15 guardian modules are complete standard R15 rigs at per-guardian scale", function()
	local files = extractedFiles()
	local propKit = propKitModuleNames()
	local guardianFiles, packFiles = 0, 0
	for name in pairs(files) do
		if string.match(name, "^ServerStorage%.Guardian_%d+%.luau$") then
			guardianFiles += 1
		elseif string.match(name, "^ServerStorage%.(Pack_%d+)%.luau$") then
			if not propKit[string.match(name, "^ServerStorage%.(Pack_%d+)%.luau$")] then
				packFiles += 1
			end
		end
	end
	eq(
		guardianFiles,
		36,
		"6 guardian accessory R15 Guardian_ modules (0.78.0) + 2 Guardian Looks Stage 2 R15 Guardian_ modules (0.99.0) + 6 silhouette-pack R15 Guardian_ modules (0.77.0 legacy) + 7 older R15 Guardian_ modules (g5 keeps its 0.42.0 module 114207286700876 as legacy) + 6 full-detail legacy R15 Guardian_ modules + 3 earlier legacy R15 Guardian_ modules + 6 custom fallback Guardian_ modules in ServerStorage"
	)
	eq(packFiles, 6, "6 Pack_ modules in ServerStorage")
	for i, packId in ipairs(PACKS) do
		local entry = GuardianManifest[packId]
		local gName = GuardianCatalog.guardianModuleNameFor(GuardianManifest, packId)
		check(files["ServerStorage." .. gName .. ".luau"], gName .. " missing from the place")
		local mod = loadPlaceModule(gName)
		check(R15Catalog.isR15Module(mod), gName .. " is an R15 module")
		eq(mod.kind, "guardian", gName .. " kind")
		eq(mod.modelAssetId, entry.guardian.modelAssetId, gName .. " model id")
		local gm = guardianMap.guardians["g" .. i]
		eq(mod.scale, gm.scale, gName .. " scale")
		for _, clip in ipairs(CLIPS) do
			eq(mod.animations[clip], OFFICIAL[clip], gName .. " " .. clip .. " id")
		end
		near(mod.rootHeight, gm.rootHeight, 0.002, gName .. " rootHeight")
		near(mod.hipHeight, gm.hipHeight, 0.002, gName .. " hipHeight")
		near(GuardianCatalog.rootLift(mod), gm.rootHeight, 0.002, gName .. " rootLift")
		local rep = R15Catalog.inspectModule(mod)
		eq(rep.parts, 16, gName .. " part count")
		eq(rep.bodyParts, 15, gName .. " body part count")
		eq(rep.joints, 15, gName .. " joint count")
		eq(#rep.missingParts, 0, gName .. " missing parts: " .. table.concat(rep.missingParts, ","))
		eq(#rep.missingJoints, 0, gName .. " missing joints: " .. table.concat(rep.missingJoints, ","))
		near(rep.height, gm.heightStuds, 0.01, gName .. " height")
		near(rep.feetY, 0, 0.01, gName .. " feet y")
		check(rep.accessories >= 1, gName .. " keeps its Acc_* accessory parts")
		local src = fs.readFile(OUT_DIR .. "ServerStorage." .. gName .. ".luau")
		contains(src, "HumanoidRigType.R15", gName .. " R15 Humanoid")
		contains(src, "rbxassetid://" .. OFFICIAL.run, gName .. " run animation")
		contains(src, 'modelAssetId = "' .. entry.guardian.modelAssetId .. '"', gName .. " model id in source")

		local fbName = GuardianCatalog.fallbackGuardianModuleNameFor(GuardianManifest, packId)
		check(
			files["ServerStorage." .. fbName .. ".luau"],
			fbName .. " legacy guardian fallback missing from the place"
		)
		local fbMod = loadPlaceModule(fbName)
		eq(type(fbMod.spawn), "function", fbName .. " legacy spawn")
		eq(type(fbMod.play), "function", fbName .. " legacy play")
		eq(fbMod.rigType, nil, fbName .. " legacy guardian is not marked R15")
		local lift = GuardianCatalog.rootLift(fbMod)
		check(lift > 2.5 and lift < 3.5, fbName .. " legacy rootHeight in 2.5..3.5 studs, got " .. tostring(lift))
		local fbSrc = fs.readFile(OUT_DIR .. "ServerStorage." .. fbName .. ".luau")
		for _, clip in ipairs(CLIPS) do
			contains(
				fbSrc,
				string.format("%s = { assetId = %q", clip, entry.guardian.fallback.animations[clip]),
				fbName .. " legacy " .. clip .. " id"
			)
		end
		check(files["ServerStorage.Pack_" .. entry.pack.modelAssetId .. ".luau"], packId .. " pack module missing")
		eq(packId, "p" .. i, "pack order")
	end
end)

test("guardian fallback: loadFallbackGuardianModule returns the old custom rig when the R15 module fails", function()
	local gName = GuardianCatalog.guardianModuleNameFor(GuardianManifest, 1)
	local asked = nil
	local mod, err = GuardianCatalog.loadGuardianModule(GuardianManifest, 1, function(name)
		asked = name
		error("Missing child " .. name)
	end)
	eq(asked, gName, "loader asked for the R15 guardian module")
	eq(mod, nil, "failed R15 guardian module is nil")
	check(string.find(err, gName, 1, true) ~= nil, "error names the R15 guardian module")

	local fbAsked = nil
	local fb, fbErr = GuardianCatalog.loadFallbackGuardianModule(GuardianManifest, 1, function(name)
		fbAsked = name
		return { spawn = function() end, play = function() end, rootHeight = 2.955 }
	end)
	eq(fbErr, nil, "guardian fallback loads")
	eq(fbAsked, "Guardian_122187296430779", "loader asked for the legacy guardian module")
	eq(GuardianCatalog.isR15Module(fb), false, "legacy guardian module is not R15")
	local realLegacy = loadPlaceModule(GuardianCatalog.fallbackGuardianModuleNameFor(GuardianManifest, 6))
	eq(type(realLegacy.spawn), "function", "legacy g6 spawn")
	eq(type(realLegacy.play), "function", "legacy g6 play")
	eq(realLegacy.rigType, nil, "legacy g6 is not marked R15")

	local noFb, noFbErr = GuardianCatalog.loadFallbackGuardianModule(
		{ p1 = { guardian = { modelAssetId = "1", animations = OFFICIAL }, pack = { modelAssetId = "2" } } },
		1,
		function()
			error("should not be called")
		end
	)
	eq(noFb, nil, "guardian without fallback has no fallback module")
	check(string.find(noFbErr, "no fallback guardian model", 1, true) ~= nil, "missing guardian fallback error")
	eq(
		GuardianCatalog.fallbackGuardianEntryFor({
			p1 = {
				guardian = {
					modelAssetId = "1",
					animations = OFFICIAL,
					fallback = { modelAssetId = "2", animations = { idle = "1", walk = "2" } },
				},
			},
		}, 1),
		nil,
		"guardian fallback missing a clip is rejected"
	)
	local noPlay, noPlayErr = GuardianCatalog.loadFallbackGuardianModule(GuardianManifest, 1, function()
		return { spawn = function() end }
	end)
	eq(noPlay, nil, "guardian fallback without play is rejected")
	check(string.find(noPlayErr, "no play function", 1, true) ~= nil, "guardian fallback error says play missing")
	local noSpawn, noSpawnErr = GuardianCatalog.loadFallbackGuardianModule(GuardianManifest, 1, function()
		return { play = function() end }
	end)
	eq(noSpawn, nil, "guardian fallback without spawn is rejected")
	check(string.find(noSpawnErr, "no spawn function", 1, true) ~= nil, "guardian fallback error says spawn missing")
	eq(
		GuardianCatalog.loadFallbackGuardianModule(GuardianManifest, "p9", function() end),
		nil,
		"unknown pack has no guardian fallback"
	)
end)

-- ===== 4. Saved asset ids =====

test("r15 asset ids: saved JSON matches the manifests, modules and fallback ids", function()
	eq(r15Ids.group, "5809182", "upload group")
	eq(r15Ids.rigType, "R15", "R15 asset ids rigType")
	for _, clip in ipairs(CLIPS) do
		eq(r15Ids.animations[clip], OFFICIAL[clip], "R15 asset ids " .. clip)
	end
	local unitCount, guardCount = 0, 0
	for _, card in ipairs(CardData.cards) do
		local rec = r15Ids.units[card.id]
		check(rec ~= nil, "r15_asset_ids.json missing " .. card.id)
		-- The live place (extracted/) may still hold the previous R15 id until a later chat swaps in the new
		-- module; it must be the saved id or the saved legacy R15 id.
		local placeId = tostring(UnitManifest[card.id].modelAssetId)
		local legacyOk = rec.legacy ~= nil and placeId == tostring(rec.legacy.modelAssetId)
		check(
			placeId == rec.modelAssetId or legacyOk,
			card.id .. " saved R15 id matches the place id or the legacy R15 id"
		)
		if rec.legacy ~= nil then
			check(
				tostring(rec.legacy.modelAssetId) ~= rec.modelAssetId,
				card.id .. " legacy R15 id differs from the new id"
			)
			check(
				fs.isFile("../blender/ServerStorage/Unit_" .. tostring(rec.legacy.modelAssetId) .. ".lua"),
				card.id .. " legacy R15 module file in blender/ServerStorage"
			)
		end
		eq(rec.rigType, "R15", card.id .. " saved rigType")
		near(rec.heightStuds, UNIT_HEIGHT, 0.001, card.id .. " saved height")
		near(rec.rootHeight, UNIT_ROOT, 0.001, card.id .. " saved rootHeight")
		near(rec.hipHeight, 2.1924, 0.001, card.id .. " saved hipHeight")
		eq(rec.bodyParts, 16, card.id .. " saved part count")
		check(type(rec.accessories) == "table" and #rec.accessories >= 1, card.id .. " saved accessories")
		for _, clip in ipairs(CLIPS) do
			eq(rec.animations[clip], OFFICIAL[clip], card.id .. " saved " .. clip)
		end
		eq(
			tostring(rec.fallback.modelAssetId),
			tostring(UnitManifest[card.id].fallback.modelAssetId),
			card.id .. " saved fallback id"
		)
		eq(
			rec.fallback.animations.idle,
			UnitManifest[card.id].fallback.animations.idle,
			card.id .. " saved fallback idle"
		)
		check(
			fs.isFile("../blender/ServerStorage/Unit_" .. rec.modelAssetId .. ".lua"),
			card.id .. " R15 module file in blender/ServerStorage"
		)
		check(
			fs.isFile("../blender/ServerStorage/Unit_" .. tostring(rec.fallback.modelAssetId) .. ".lua"),
			card.id .. " fallback module file in blender/ServerStorage"
		)
		unitCount += 1
	end
	eq(unitCount, 55, "saved unit count")
	for i, packId in ipairs(PACKS) do
		local gid = "g" .. i
		local rec = r15Ids.guardians[gid]
		check(rec ~= nil, "r15_asset_ids.json missing " .. gid)
		local placeG = tostring(GuardianManifest[packId].guardian.modelAssetId)
		local legacyGOk = rec.legacy ~= nil and placeG == tostring(rec.legacy.modelAssetId)
		check(placeG == rec.modelAssetId or legacyGOk, gid .. " saved R15 id matches the place id or the legacy R15 id")
		if rec.legacy ~= nil then
			check(
				tostring(rec.legacy.modelAssetId) ~= rec.modelAssetId,
				gid .. " legacy R15 id differs from the new id"
			)
			check(
				fs.isFile("../blender/guardians/ServerStorage/Guardian_" .. tostring(rec.legacy.modelAssetId) .. ".lua"),
				gid .. " legacy R15 module file in blender/guardians/ServerStorage"
			)
		end
		local gm = guardianMap.guardians[gid]
		near(rec.heightStuds, gm.heightStuds, 0.001, gid .. " saved height")
		near(rec.rootHeight, gm.rootHeight, 0.001, gid .. " saved rootHeight")
		near(rec.hipHeight, gm.hipHeight, 0.001, gid .. " saved hipHeight")
		eq(rec.scale, gm.scale, gid .. " saved scale")
		eq(rec.shape, gm.shape, gid .. " saved shape")
		for _, slot in ipairs({ "roar", "chase", "carry" }) do
			eq(rec.anim[slot].clip, gm.anim[slot].clip, gid .. " saved " .. slot .. " clip")
			near(rec.anim[slot].speed, gm.anim[slot].speed, 1e-6, gid .. " saved " .. slot .. " speed")
		end
		eq(rec.bodyParts, 16, gid .. " saved part count")
		eq(
			tostring(rec.fallback.modelAssetId),
			tostring(GuardianManifest[packId].guardian.fallback.modelAssetId),
			gid .. " saved fallback id"
		)
		check(
			fs.isFile("../blender/guardians/ServerStorage/Guardian_" .. rec.modelAssetId .. ".lua"),
			gid .. " R15 module file in blender/guardians/ServerStorage"
		)
		check(
			fs.isFile("../blender/guardians/ServerStorage/Guardian_" .. tostring(rec.fallback.modelAssetId) .. ".lua"),
			gid .. " fallback module file in blender/guardians/ServerStorage"
		)
		-- blender/guardians/asset_ids.json now carries the R15 id + the old custom id under legacy.
		local saved = guardianIds.guardians[gid]
		eq(saved.modelAssetId, rec.modelAssetId, gid .. " asset_ids.json R15 id")
		eq(saved.rigType, "R15", gid .. " asset_ids.json rigType")
		eq(saved.animations.idle, OFFICIAL.idle, gid .. " asset_ids.json idle")
		eq(saved.animations.walk, OFFICIAL.walk, gid .. " asset_ids.json walk")
		eq(saved.animations.run, OFFICIAL.run, gid .. " asset_ids.json run")
		eq(saved.legacy.modelAssetId, tostring(rec.fallback.modelAssetId), gid .. " asset_ids.json legacy id")
		eq(
			saved.legacy.animations.run,
			GuardianManifest[packId].guardian.fallback.animations.run,
			gid .. " asset_ids.json legacy run"
		)
		if saved.legacy.r15 ~= nil then
			eq(saved.legacy.r15.modelAssetId, tostring(rec.legacy.modelAssetId), gid .. " asset_ids.json legacy R15 id")
		end
		guardCount += 1
	end
	eq(guardCount, 6, "saved guardian count")
end)

-- ===== 5. Place wiring =====

test("place wiring: HatchServer, GameServer, HudClient and HatchMath drive the R15 rigs and fallbacks", function()
	eq(HatchMath.UnitRootHeight, 3.1924, "HatchMath R15 unit root height")
	eq(HatchMath.UnitLegacyRootHeight, 3, "HatchMath legacy unit root height")
	eq(HatchMath.UnitModelCap, 12, "12 unit model cap kept")
	eq(HatchMath.UnitWalkSpeed, 5, "unit walk speed kept")
	eq(HatchMath.UnitRunSpeed, 8, "unit run speed kept")

	local hs = fs.readFile(OUT_DIR .. "ServerScriptService.HatchServer.luau")
	for _, needle in ipairs({
		'require(ReplicatedStorage:WaitForChild("R15Catalog", 10))',
		"R15Catalog.animationSpeed(clipName, speed or 0, actor.scale or 1)",
		"UnitCatalog.loadFallbackModule(M, cardId",
		"local function getFallbackUnitModule(cardId)",
		"tryPreviewModule(cardId, getFallbackUnitModule(cardId))",
		'if mod.rigType == "R15" then',
		"pcall(prepareR15Rig, rig, hum, rootPart, hipHeight)",
		'kind = "r15"',
		"HatchMath.UnitLegacyRootHeight",
		"stepR15Actor(actor, dt, now, cx, cz, half)",
	}) do
		check(string.find(hs, needle, 1, true) ~= nil, "HatchServer is missing: " .. needle)
	end
	-- R15 actors walk with the Humanoid (MoveTo + AutoRotate), not by PivotTo every frame.
	check(string.find(hs, "humanoid.AutoRotate = true", 1, true) ~= nil, "HatchServer turns AutoRotate on for R15 rigs")
	check(
		string.find(hs, "humanoid:MoveTo(Vector3.new(tx, groundY, tz))", 1, true) ~= nil,
		"HatchServer walks R15 units with Humanoid:MoveTo"
	)
	check(
		string.find(hs, 'd.CanCollide = (d.Name == "LowerTorso" or d.Name == "UpperTorso")', 1, true) ~= nil,
		"R15 torso parts collide so the unit stands on the pad"
	)
	-- 0.49.0 live previews clone the whole rig so the real idle clip plays in the ViewportFrame.
	check(string.find(hs, "return template:Clone()", 1, true) ~= nil, "HatchServer preview clones the whole rig")
	check(string.find(hs, 'or d:IsA("Humanoid")', 1, true) == nil, "HatchServer preview keeps the Humanoid")
	check(string.find(hs, 'or d:IsA("Animator")', 1, true) == nil, "HatchServer preview keeps the Animator")
	-- Carried card is held at the right hand.
	check(string.find(hs, 'char:FindFirstChild("RightHand")', 1, true) ~= nil, "carried card attaches to RightHand")
	check(string.find(hs, "bb.Adornee = host", 1, true) ~= nil, "carried card adornee is the hand")
	check(
		string.find(hs, "bb.StudsOffset = if hand then Vector3.new(0, 1.7, 0)", 1, true) ~= nil,
		"carried card sits at the hand"
	)
	check(string.find(hs, "api.sellUnit = function(player, uid)", 1, true) ~= nil, "sell handler kept")
	check(
		string.find(hs, "api.setUnitHidden = function(player, uid, hidden)", 1, true) ~= nil,
		"hide/show handler kept"
	)
	check(string.find(hs, "HatchMath.UnitModelCap", 1, true) ~= nil, "unit model cap still checked")

	local gs = fs.readFile(OUT_DIR .. "ServerScriptService.GameServer.luau")
	for _, needle in ipairs({
		'require(ReplicatedStorage:WaitForChild("R15Catalog", 10))',
		'local kind = if mod.rigType == "R15" then "r15" else "guardianpipe"',
		"GuardianCatalog.loadFallbackGuardianModule(getGuardianManifest(), zone",
		"R15Catalog.animationSpeed(clipName, speed or 0, g.scale or 1)",
		'playGuardianStateClip(g, "overdrive")',
		"GuardianCatalog.rootLift(mod)",
		"GuardianCatalog.clipForState(state)",
		'kind = "fallback"',
		"GuardianCatalog.guardianAnimFor(getGuardianManifest(), zone)",
		"guardianStateAnim(g, state)",
		"roarSpeed",
		"chaseSpeed",
		"carrySpeed",
	}) do
		check(string.find(gs, needle, 1, true) ~= nil, "GameServer is missing: " .. needle)
	end
	check(
		string.find(gs, 'if g.kind == "fallback" and (g.state == "chasing"', 1, true) ~= nil,
		"bob is kept for the part-built stand-in only"
	)

	local hud = fs.readFile(OUT_DIR .. "StarterGui.Hud.HudClient.luau")
	-- 0.49.0 live card viewers keep the real R15 rig and play its idle clip.
	check(string.find(hud, 'd:IsA("JointInstance")', 1, true) == nil, "HudClient viewer keeps joints")
	check(string.find(hud, 'd:IsA("WeldConstraint")', 1, true) == nil, "HudClient viewer keeps welds")
	check(string.find(hud, "animator:LoadAnimation(idleAnim)", 1, true) ~= nil, "HudClient viewer loads the idle clip")
	check(string.find(hud, "track.Looped = true", 1, true) ~= nil, "HudClient viewer loops the idle clip")
	check(
		string.find(hud, "model:GetBoundingBox()", 1, true) ~= nil,
		"HudClient frames the viewer from its bounding box"
	)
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
