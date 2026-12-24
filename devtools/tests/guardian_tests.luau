-- guardian_tests.luau: tests for the real guardian and buried pack models mapping, fallback and place wiring.
-- Loads the exported modules from extracted/ in a sandbox, like run_tests.luau, so the tests check
-- the scripts that are inside Place1.rbxl. Also cross-checks blender/guardians/asset_ids.json.
-- Run from devtools/:  lune run tests/guardian_tests.luau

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

local GuardianCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.GuardianCatalog.luau", sandbox({}))
local R15Catalog = loadModule(OUT_DIR .. "ReplicatedStorage.R15Catalog.luau", sandbox({}))
local GuardianManifest = loadModule(OUT_DIR .. "ServerStorage.GuardianManifest.luau", sandbox({}))
local assetIds = serde.decode("json", fs.readFile("../blender/guardians/asset_ids.json"))
local guardianMap = serde.decode("json", fs.readFile("../guardians/guardian_map.json"))

local PACKS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local CLIPS = { "idle", "walk", "run" }

-- Fake module sandbox: the generated modules only need InsertService at load time (spawn is not called).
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

test("guardian manifest: six zones, one guardian and one pack each", function()
	local count = 0
	for _ in pairs(GuardianManifest) do
		count += 1
	end
	eq(count, 6, "manifest entry count")
	for i, packId in ipairs(PACKS) do
		local entry = GuardianManifest[packId]
		check(type(entry) == "table", packId .. " entry missing")
		eq(entry.zone, i, packId .. " zone")
		eq(entry.packId, packId, packId .. " packId")
		check(type(entry.name) == "string" and entry.name ~= "", packId .. " guardian name")
		check(type(entry.manhwa) == "string" and entry.manhwa ~= "", packId .. " manhwa")
		check(
			type(entry.guardian.modelAssetId) == "string" and string.match(entry.guardian.modelAssetId, "^%d+$") ~= nil,
			packId .. " guardian model id"
		)
		check(
			type(entry.pack.modelAssetId) == "string" and string.match(entry.pack.modelAssetId, "^%d+$") ~= nil,
			packId .. " pack model id"
		)
		eq(entry.pack.rank, i, packId .. " pack rank")
		local clips = 0
		for clip, id in pairs(entry.guardian.animations) do
			clips += 1
			check(
				type(id) == "string" and string.match(id, "^%d+$") ~= nil,
				packId .. " clip " .. tostring(clip) .. " id"
			)
		end
		eq(clips, 3, packId .. " clip count")
		for _, clip in ipairs(CLIPS) do
			eq(
				entry.guardian.animations[clip],
				R15Catalog.Animations[clip],
				packId .. " " .. clip .. " is the official R15 clip"
			)
		end
		-- Standard R15 guardian silhouette pack (per-guardian scale 1.9x..2.1x), 0.40.0 R15 model as legacy,
		-- old custom-rig guardian kept as the fallback.
		local gm = guardianMap.guardians["g" .. tostring(entry.zone)]
		check(type(gm) == "table", packId .. " guardian_map entry")
		eq(entry.guardian.rigType, "R15", packId .. " guardian rigType")
		eq(entry.guardian.scale, gm.scale, packId .. " guardian scale")
		check(math.abs(entry.guardian.heightStuds - gm.heightStuds) < 0.01, packId .. " guardian height")
		check(gm.scale >= 1.8 and gm.scale <= 2.4, packId .. " guardian scale in the 1.8x..2.4x unit range")
		local cfg = GuardianCatalog.guardianAnimFor(GuardianManifest, packId)
		check(type(cfg) == "table", packId .. " per-guardian roar/chase/carry anim choice")
		for _, slot in ipairs({ "roar", "chase", "carry" }) do
			eq(cfg[slot].clip, gm.anim[slot].clip, packId .. " " .. slot .. " clip")
			eq(cfg[slot].speed, gm.anim[slot].speed, packId .. " " .. slot .. " speed")
		end
		local fb = GuardianCatalog.fallbackGuardianEntryFor(GuardianManifest, packId)
		check(type(fb) == "table", packId .. " guardian fallback entry")
		check(string.match(tostring(fb.modelAssetId), "^%d+$") ~= nil, packId .. " fallback guardian id")
		check(
			tostring(fb.modelAssetId) ~= entry.guardian.modelAssetId,
			packId .. " fallback id differs from the R15 id"
		)
		for _, clip in ipairs(CLIPS) do
			check(string.match(tostring(fb.animations[clip]), "^%d+$") ~= nil, packId .. " fallback " .. clip .. " id")
		end
	end
end)

test("guardian manifest: asset ids are unique and match asset_ids.json", function()
	local seen = {}
	for _, packId in ipairs(PACKS) do
		local entry = GuardianManifest[packId]
		local fb = entry.guardian.fallback
		-- Model ids are unique per guardian (the official R15 clips are shared by every R15 rig).
		local ids = {
			entry.guardian.modelAssetId,
			entry.pack.modelAssetId,
			fb.modelAssetId,
		}
		for _, id in ipairs(ids) do
			check(not seen[id], "duplicate asset id " .. id)
			seen[id] = true
		end
		for _, clip in ipairs(CLIPS) do
			eq(entry.guardian.animations[clip], R15Catalog.Animations[clip], packId .. " official R15 " .. clip)
		end
		local gid = "g" .. tostring(entry.zone)
		local gm = guardianMap.guardians[gid]
		local g = assetIds.guardians[gid]
		check(type(g) == "table", "asset_ids.json missing " .. gid)
		eq(g.rigType, "R15", packId .. " rigType in asset_ids.json")
		-- The place uses the saved R15 guardian id; rebuilt guardians keep the previous R15 id in legacy.r15.
		local placeId = entry.guardian.modelAssetId
		local r15Legacy = g.legacy.r15 and tostring(g.legacy.r15.modelAssetId) or nil
		eq(g.modelAssetId, placeId, packId .. " guardian model id in asset_ids.json matches the place")
		check(
			fs.isFile("../blender/guardians/ServerStorage/Guardian_" .. g.modelAssetId .. ".lua"),
			packId .. " new R15 guardian module file in blender/guardians/ServerStorage"
		)
		if r15Legacy ~= nil then
			check(r15Legacy ~= g.modelAssetId, packId .. " legacy.r15 id differs from the new R15 id")
			eq(
				GuardianCatalog.legacyGuardianAssetIdFor(GuardianManifest, packId),
				r15Legacy,
				packId .. " legacy R15 guardian id in the manifest"
			)
			check(
				fs.isFile("../blender/guardians/ServerStorage/Guardian_" .. r15Legacy .. ".lua"),
				packId .. " legacy R15 guardian module file in blender/guardians/ServerStorage"
			)
		else
			eq(
				GuardianCatalog.legacyGuardianAssetIdFor(GuardianManifest, packId),
				nil,
				packId .. " has no legacy R15 guardian"
			)
		end
		eq(g.animations.idle, entry.guardian.animations.idle, packId .. " idle id in asset_ids.json")
		eq(g.animations.walk, entry.guardian.animations.walk, packId .. " walk id in asset_ids.json")
		eq(g.animations.run, entry.guardian.animations.run, packId .. " run id in asset_ids.json")
		eq(g.legacy.modelAssetId, fb.modelAssetId, packId .. " legacy guardian id in asset_ids.json")
		eq(g.legacy.animations.idle, fb.animations.idle, packId .. " legacy idle in asset_ids.json")
		eq(g.legacy.animations.walk, fb.animations.walk, packId .. " legacy walk in asset_ids.json")
		eq(g.legacy.animations.run, fb.animations.run, packId .. " legacy run in asset_ids.json")
		check(math.abs(g.heightStuds - gm.heightStuds) < 0.01, packId .. " guardian height")
		eq(g.scale, gm.scale, packId .. " guardian scale in asset_ids.json")
		check(math.abs(g.rootHeight - gm.rootHeight) < 0.002, packId .. " rootHeight in asset_ids.json")
		eq(g.shape, gm.shape, packId .. " shape in asset_ids.json")
		eq(g.anim.roar.clip, gm.anim.roar.clip, packId .. " roar clip in asset_ids.json")
		eq(g.anim.chase.clip, gm.anim.chase.clip, packId .. " chase clip in asset_ids.json")
		eq(g.anim.carry.speed, gm.anim.carry.speed, packId .. " carry speed in asset_ids.json")
		eq(g.parts, 16, packId .. " guardian parts")
		eq(g.bones, 15, packId .. " guardian bones")
		local p = assetIds.packs[packId]
		check(type(p) == "table", "asset_ids.json missing pack " .. packId)
		eq(p.modelAssetId, entry.pack.modelAssetId, packId .. " pack model id in asset_ids.json")
	end
	eq(GuardianManifest.p1.name, "Newsstand Golem", "p1 guardian name")
	eq(GuardianManifest.p2.name, "Hallway Tyrant", "p2 guardian name")
	eq(GuardianManifest.p3.name, "Courier Cyclone", "p3 guardian name")
	eq(GuardianManifest.p4.name, "Midnight Regent", "p4 guardian name")
	eq(GuardianManifest.p5.name, "Tower Warden", "p5 guardian name")
	eq(GuardianManifest.p6.name, "Shadow Gatekeeper", "p6 guardian name")
end)

test("guardian catalog: pack id and zone number map to the same module", function()
	eq(GuardianCatalog.packIdFor("p1"), "p1", "pack id string")
	eq(GuardianCatalog.packIdFor(1), "p1", "zone number")
	eq(GuardianCatalog.packIdFor("6"), "p6", "zone string")
	eq(GuardianCatalog.packIdFor("p10"), "p10", "larger pack id")
	eq(GuardianCatalog.packIdFor(0), nil, "zone 0")
	eq(GuardianCatalog.packIdFor(-1), nil, "negative zone")
	eq(GuardianCatalog.packIdFor(1.5), nil, "fraction zone")
	eq(GuardianCatalog.packIdFor("zone1"), nil, "bad string")
	eq(GuardianCatalog.packIdFor(nil), nil, "nil key")
	eq(GuardianCatalog.packIdFor({}), nil, "table key")
	for i, packId in ipairs(PACKS) do
		local entry = GuardianManifest[packId]
		local gid = entry.guardian.modelAssetId
		local pid = entry.pack.modelAssetId
		eq(GuardianCatalog.guardianAssetIdFor(GuardianManifest, i), gid, packId .. " guardian id by zone")
		eq(GuardianCatalog.guardianAssetIdFor(GuardianManifest, packId), gid, packId .. " guardian id by pack")
		eq(
			GuardianCatalog.guardianModuleNameFor(GuardianManifest, i),
			"Guardian_" .. gid,
			packId .. " guardian module by zone"
		)
		eq(
			GuardianCatalog.guardianModuleNameFor(GuardianManifest, packId),
			"Guardian_" .. gid,
			packId .. " guardian module by pack"
		)
		eq(GuardianCatalog.packAssetIdFor(GuardianManifest, i), pid, packId .. " pack id by zone")
		eq(GuardianCatalog.packAssetIdFor(GuardianManifest, packId), pid, packId .. " pack id by pack")
		eq(GuardianCatalog.packModuleNameFor(GuardianManifest, i), "Pack_" .. pid, packId .. " pack module by zone")
		eq(
			GuardianCatalog.packModuleNameFor(GuardianManifest, packId),
			"Pack_" .. pid,
			packId .. " pack module by pack"
		)
	end
	eq(GuardianCatalog.guardianModuleNameFor(GuardianManifest, "p9"), nil, "unknown pack has no module")
	eq(GuardianCatalog.packModuleNameFor(GuardianManifest, 9), nil, "unknown zone has no module")
	eq(GuardianCatalog.guardianModuleNameFor(nil, 1), nil, "nil manifest")
	eq(GuardianCatalog.entryFor(GuardianManifest, "p0"), nil, "pack p0 is not in the manifest")
end)

test("guardian catalog: every manifest module exists in the place and loads", function()
	for _, packId in ipairs(PACKS) do
		local entry = GuardianManifest[packId]
		local gName = GuardianCatalog.guardianModuleNameFor(GuardianManifest, packId)
		local pName = GuardianCatalog.packModuleNameFor(GuardianManifest, packId)
		check(fs.isFile(OUT_DIR .. "ServerStorage." .. gName .. ".luau"), gName .. " missing from the place")
		check(fs.isFile(OUT_DIR .. "ServerStorage." .. pName .. ".luau"), pName .. " missing from the place")

		local gMod = loadPlaceModule(gName)
		eq(type(gMod.spawn), "function", gName .. " spawn")
		eq(type(gMod.play), "function", gName .. " play")
		eq(gMod.rigType, "R15", gName .. " is an R15 guardian")
		local gm = guardianMap.guardians["g" .. tostring(entry.zone)]
		local lift = GuardianCatalog.rootLift(gMod)
		check(
			math.abs(lift - gm.rootHeight) < 0.002,
			gName .. " R15 rootHeight ~" .. tostring(gm.rootHeight) .. " studs, got " .. tostring(lift)
		)
		local rep = R15Catalog.inspectModule(gMod)
		eq(rep.parts, 16, gName .. " R15 parts")
		eq(rep.joints, 15, gName .. " R15 joints")
		eq(#rep.missingParts, 0, gName .. " missing R15 parts")
		eq(#rep.missingJoints, 0, gName .. " missing R15 joints")
		check(
			math.abs(rep.height - gm.heightStuds) < 0.01,
			gName .. " height " .. tostring(gm.heightStuds) .. " studs, got " .. tostring(rep.height)
		)

		local gSrc = fs.readFile(OUT_DIR .. "ServerStorage." .. gName .. ".luau")
		for _, clip in ipairs(CLIPS) do
			local needle = string.format("%s = %q", clip, entry.guardian.animations[clip])
			check(
				string.find(gSrc, needle, 1, true) ~= nil,
				gName .. " has " .. clip .. " id " .. entry.guardian.animations[clip]
			)
		end

		-- Old custom-rig guardian stays as the fallback when the R15 model fails.
		local fbName = GuardianCatalog.fallbackGuardianModuleNameFor(GuardianManifest, packId)
		check(fs.isFile(OUT_DIR .. "ServerStorage." .. fbName .. ".luau"), fbName .. " fallback missing from the place")
		local fbMod = loadPlaceModule(fbName)
		eq(type(fbMod.spawn), "function", fbName .. " spawn")
		eq(type(fbMod.play), "function", fbName .. " play")
		eq(fbMod.rigType, nil, fbName .. " is the old custom rig")
		local fbLift = GuardianCatalog.rootLift(fbMod)
		check(fbLift > 2.5 and fbLift < 3.5, fbName .. " legacy rootHeight in 2.5..3.5 studs, got " .. tostring(fbLift))
		local fbSrc = fs.readFile(OUT_DIR .. "ServerStorage." .. fbName .. ".luau")
		for _, clip in ipairs(CLIPS) do
			local needle = string.format("%s = { assetId = %q", clip, entry.guardian.fallback.animations[clip])
			check(
				string.find(fbSrc, needle, 1, true) ~= nil,
				fbName .. " has legacy " .. clip .. " id " .. entry.guardian.fallback.animations[clip]
			)
		end

		local pMod = loadPlaceModule(pName)
		eq(type(pMod.spawn), "function", pName .. " spawn")
		eq(pMod.play, nil, pName .. " is a static pack module without play")
		check(pMod.rootHeight == nil, pName .. " is a static pack module without rootHeight")
		local pSrc = fs.readFile(OUT_DIR .. "ServerStorage." .. pName .. ".luau")
		check(
			string.find(pSrc, 'modelAssetId = "' .. entry.pack.modelAssetId .. '"', 1, true) ~= nil,
			pName .. " model id"
		)
		check(string.find(pSrc, 'name = "Slab"', 1, true) ~= nil, pName .. " slab part")
		check(string.find(pSrc, 'name = "Rubble_1"', 1, true) ~= nil, pName .. " rubble ring")
		check(string.find(pSrc, 'name = "EmblemGlyph_A"', 1, true) ~= nil, pName .. " rank emblem")
		check(string.find(pSrc, 'material = "Neon"', 1, true) ~= nil, pName .. " glow parts are Neon")
		check(string.find(pSrc, "BaseTransparency", 1, true) ~= nil, pName .. " keeps base transparency for show/hide")
		check(string.find(pSrc, "CanCollide = false", 1, true) ~= nil, pName .. " parts do not collide")
	end
end)

test("guardian catalog: bad manifest entries fall back to nil", function()
	local custom = {
		p1 = {
			guardian = { modelAssetId = "101", animations = { idle = "1", walk = "2", run = "3" } },
			pack = { modelAssetId = "201" },
		},
		p2 = {
			guardian = { modelAssetId = 102, animations = { idle = 1, walk = 2, run = 3 } },
			pack = { modelAssetId = 202 },
		},
		p3 = { guardian = { animations = { idle = "1", walk = "2", run = "3" } }, pack = { modelAssetId = "203" } },
		p4 = {
			guardian = { modelAssetId = "104", animations = { idle = "1", walk = "2" } },
			pack = { modelAssetId = "204" },
		},
		p5 = { guardian = { modelAssetId = "105", animations = { idle = "1", walk = "2", run = "3" } } },
		p6 = {
			guardian = { modelAssetId = "", animations = { idle = "1", walk = "2", run = "3" } },
			pack = { modelAssetId = "206" },
		},
		p7 = {
			guardian = { modelAssetId = "107", animations = { idle = "1", walk = "2", run = "3" } },
			pack = { modelAssetId = "small" },
		},
	}
	eq(GuardianCatalog.guardianModuleNameFor(custom, 1), "Guardian_101", "string ids")
	eq(GuardianCatalog.packModuleNameFor(custom, 1), "Pack_201", "string pack id")
	eq(GuardianCatalog.guardianModuleNameFor(custom, 2), "Guardian_102", "numeric ids become strings")
	eq(GuardianCatalog.packModuleNameFor(custom, 2), "Pack_202", "numeric pack id becomes string")
	eq(GuardianCatalog.entryFor(custom, "p3"), nil, "missing guardian model id")
	eq(GuardianCatalog.entryFor(custom, "p4"), nil, "missing run clip")
	eq(GuardianCatalog.entryFor(custom, "p5"), nil, "missing pack")
	eq(GuardianCatalog.entryFor(custom, "p6"), nil, "empty guardian model id")
	eq(GuardianCatalog.entryFor(custom, "p7"), nil, "non-numeric pack id")
end)

test("guardian catalog: missing or bad guardian module falls back with a clear warning", function()
	local asked = nil
	local mod, err = GuardianCatalog.loadGuardianModule(GuardianManifest, 1, function(name)
		asked = name
		error("Missing child " .. name)
	end)
	eq(asked, "Guardian_" .. GuardianManifest.p1.guardian.modelAssetId, "loader asked for the manifest module")
	eq(mod, nil, "failed guardian module is nil")
	check(type(err) == "string" and string.find(err, asked, 1, true) ~= nil, "error names the module")
	check(string.find(err, "failed to load", 1, true) ~= nil, "error says failed to load")

	local noPlay, errPlay = GuardianCatalog.loadGuardianModule(GuardianManifest, 2, function()
		return { spawn = function() end }
	end)
	eq(noPlay, nil, "guardian module without play is rejected")
	check(string.find(errPlay, "play function", 1, true) ~= nil, "error says play function missing")

	local noSpawn, errSpawn = GuardianCatalog.loadGuardianModule(GuardianManifest, 3, function()
		return { play = function() end }
	end)
	eq(noSpawn, nil, "guardian module without spawn is rejected")
	check(string.find(errSpawn, "spawn function", 1, true) ~= nil, "error says spawn function missing")

	local called = false
	local noEntry, errEntry = GuardianCatalog.loadGuardianModule({}, 9, function()
		called = true
		return {}
	end)
	eq(called, false, "loader is not called when the manifest has no entry")
	eq(noEntry, nil, "unknown zone is nil")
	check(
		string.find(errEntry, "GuardianManifest has no guardian model", 1, true) ~= nil,
		"error names the manifest gap"
	)

	local badLoader, errLoader = GuardianCatalog.loadGuardianModule(GuardianManifest, 1, nil)
	eq(badLoader, nil, "nil loader is rejected")
	check(string.find(errLoader, "no module loader", 1, true) ~= nil, "error says loader missing")

	local good = GuardianCatalog.loadGuardianModule(GuardianManifest, 4, function(name)
		return { name = name, spawn = function() end, play = function() end }
	end)
	check(
		type(good) == "table" and good.name == "Guardian_" .. GuardianManifest.p4.guardian.modelAssetId,
		"valid guardian module loads"
	)
end)

test("guardian catalog: missing or bad pack module falls back with a clear warning", function()
	local asked = nil
	local mod, err = GuardianCatalog.loadPackModule(GuardianManifest, "p5", function(name)
		asked = name
		error("InsertService rejected " .. name)
	end)
	eq(asked, "Pack_" .. GuardianManifest.p5.pack.modelAssetId, "loader asked for the pack module")
	eq(mod, nil, "failed pack module is nil")
	check(string.find(err, "failed to load", 1, true) ~= nil, "error says failed to load")
	check(string.find(err, asked, 1, true) ~= nil, "error names the pack module")

	local noSpawn, errSpawn = GuardianCatalog.loadPackModule(GuardianManifest, "p6", function()
		return { play = function() end }
	end)
	eq(noSpawn, nil, "pack module without spawn is rejected")
	check(string.find(errSpawn, "spawn function", 1, true) ~= nil, "error says spawn function missing")

	local noEntry, errEntry = GuardianCatalog.loadPackModule({}, 2, function()
		error("should not be called")
	end)
	eq(noEntry, nil, "missing pack entry is nil")
	check(string.find(errEntry, "no pack model", 1, true) ~= nil, "error names the pack gap")

	local good = GuardianCatalog.loadPackModule(GuardianManifest, 1, function(name)
		return { name = name, spawn = function() end }
	end)
	check(
		type(good) == "table" and good.name == "Pack_" .. GuardianManifest.p1.pack.modelAssetId,
		"static pack module without play loads"
	)
end)

test("guardian catalog: clip name selection for every guardian state", function()
	eq(table.concat(GuardianCatalog.Clips, ","), "idle,walk,run", "clip list")
	eq(GuardianCatalog.FallbackClip, "idle", "fallback clip")
	eq(GuardianCatalog.clipForState("sleeping"), "idle", "sleeping is idle")
	eq(GuardianCatalog.clipForState("waking"), "idle", "waking is idle")
	eq(GuardianCatalog.clipForState("chasing"), "run", "chasing is run")
	eq(GuardianCatalog.clipForState("overdrive"), "run", "overdrive is run")
	eq(GuardianCatalog.clipForState("returning"), "walk", "returning is walk")
	eq(GuardianCatalog.clipForState("unknown"), "idle", "unknown state is idle")
	eq(GuardianCatalog.clipForState(nil), "idle", "nil state is idle")
end)

test("guardian catalog: root lift puts the rig pivot on the feet for the real model only", function()
	eq(GuardianCatalog.rootLift({ rootHeight = 2.955 }), 2.955, "generated module rootHeight")
	eq(GuardianCatalog.rootLift({}), 0, "module without rootHeight")
	eq(GuardianCatalog.rootLift(nil), 0, "nil module (part-built stand-in)")
	eq(GuardianCatalog.rootLift(false), 0, "false cached module")
	eq(GuardianCatalog.rootLift({ rootHeight = "2.9" }), 2.9, "numeric string rootHeight")
	eq(GuardianCatalog.rootLift({ rootHeight = -1 }), 0, "negative rootHeight is ignored")
	eq(GuardianCatalog.rootLift({ rootHeight = 500 }), 0, "absurd rootHeight is ignored")
	eq(GuardianCatalog.rootLift({ rootHeight = 0 / 0 }), 0, "NaN rootHeight is ignored")
end)

test("place wiring: guardian and buried pack code use the catalog, modules and fallback", function()
	local gs = fs.readFile(OUT_DIR .. "ServerScriptService.GameServer.luau")
	for _, needle in ipairs({
		'require(ReplicatedStorage:WaitForChild("GuardianCatalog", 10))',
		'require(ReplicatedStorage:WaitForChild("R15Catalog", 10))',
		"GuardianCatalog.loadGuardianModule(getGuardianManifest(), zone",
		"GuardianCatalog.loadFallbackGuardianModule(getGuardianManifest(), zone",
		'local kind = if mod.rigType == "R15" then "r15" else "guardianpipe"',
		"R15Catalog.animationSpeed(clipName, speed or 0, g.scale or 1)",
		"GuardianCatalog.rootLift(mod)",
		"GuardianCatalog.clipForState",
		'model.Name = "Guardian_z" .. tostring(zone)',
		'kind = "fallback"',
		"makeGuardianModel(zone, color)",
		"GuardianCatalog.clipForState(state)",
		'playGuardianStateClip(g, "sleeping")',
		'playGuardianStateClip(g, "waking")',
		'playGuardianStateClip(g, "returning")',
		'playGuardianStateClip(g, "chasing")',
		'playGuardianStateClip(g, "overdrive")',
		"GuardianCatalog.guardianAnimFor(getGuardianManifest(), zone)",
		"guardianStateAnim(g, state)",
		"roarSpeed = animCfg and animCfg.roar.speed or nil",
		"chaseSpeed = animCfg and animCfg.chase.speed or nil",
		"carrySpeed = animCfg and animCfg.carry.speed or nil",
	}) do
		check(string.find(gs, needle, 1, true) ~= nil, "GameServer is missing: " .. needle)
	end
	check(
		string.find(gs, 'if g.kind == "fallback" and (g.state == "chasing"', 1, true) ~= nil,
		"bob is kept for the part-built stand-in only"
	)

	local hs = fs.readFile(OUT_DIR .. "ServerScriptService.HatchServer.luau")
	for _, needle in ipairs({
		'require(ReplicatedStorage:WaitForChild("GuardianCatalog", 10))',
		"GuardianCatalog.loadPackModule(guardianManifest, packId",
		"b.visual = spawnBuriedVisual(b)",
		"setBuriedCFrame(target, target.baseCF)",
		"setBuriedCFrame(b, b.baseCF)",
		'SetAttribute("PackId", b.packId)',
		"Using the part-built buried card.",
	}) do
		check(string.find(hs, needle, 1, true) ~= nil, "HatchServer is missing: " .. needle)
	end
	-- The anchor Part keeps its world CFrame: it is only ever set to baseCF or the wobble around baseCF.
	check(
		string.find(hs, "b.part.CFrame = cf", 1, true) ~= nil,
		"setBuriedCFrame sets the anchor Part to the same CFrame"
	)
	check(string.find(hs, "child.CFrame = b.baseCF", 1, true) ~= nil, "anchor starts at its saved baseCF")
end)

test("guardian catalog: per-guardian roar and chase read is distinct and uses existing clips only", function()
	local allowed = { guardian_roar = true, guardian_carry = true, run_fast = true }
	local roarSeen, chaseSeen, carrySeen = {}, {}, {}
	for i, gid in ipairs({ "g1", "g2", "g3", "g4", "g5", "g6" }) do
		local gm = guardianMap.guardians[gid]
		local cfg = GuardianCatalog.guardianAnimFor(GuardianManifest, "p" .. i)
		check(cfg ~= nil, gid .. " anim config")
		for _, slot in ipairs({ "roar", "chase", "carry" }) do
			check(allowed[cfg[slot].clip], gid .. " " .. slot .. " uses an existing clip: " .. tostring(cfg[slot].clip))
			eq(cfg[slot].speed, gm.anim[slot].speed, gid .. " " .. slot .. " speed from the design table")
			check(
				cfg[slot].speed >= 0.4 and cfg[slot].speed <= 3.5,
				gid .. " " .. slot .. " speed in AnimCatalog clamp range"
			)
		end
		roarSeen[cfg.roar.clip .. "@" .. tostring(cfg.roar.speed)] = true
		chaseSeen[cfg.chase.clip .. "@" .. tostring(cfg.chase.speed)] = true
		carrySeen[cfg.carry.clip .. "@" .. tostring(cfg.carry.speed)] = true
	end
	local function count(t)
		local n = 0
		for _ in pairs(t) do
			n += 1
		end
		return n
	end
	eq(count(roarSeen), 6, "all six roars differ (clip + speed)")
	eq(count(chaseSeen), 6, "all six chases differ (clip + speed)")
	eq(count(carrySeen), 6, "all six carries differ (clip + speed)")
	eq(
		GuardianCatalog.guardianAnimFor(GuardianManifest, "p3").roar.clip,
		"guardian_carry",
		"g3 roars with guardian_carry"
	)
	eq(GuardianCatalog.guardianAnimFor(GuardianManifest, "p3").chase.clip, "run_fast", "g3 chases with run_fast")
	eq(
		GuardianCatalog.guardianAnimFor(GuardianManifest, "p4").chase.clip,
		"guardian_carry",
		"g4 chases with guardian_carry"
	)
	eq(
		GuardianCatalog.guardianAnimFor(GuardianManifest, "p5").chase.clip,
		"guardian_carry",
		"g5 chases with guardian_carry"
	)
	eq(GuardianCatalog.guardianAnimFor(GuardianManifest, "p6").chase.clip, "run_fast", "g6 chases with run_fast")
end)

test("guardian catalog: bad per-guardian anim choices fall back to nil", function()
	local good = { clip = "guardian_roar", speed = 1.0 }
	local function withAnim(roar, chase, carry)
		return {
			p1 = {
				guardian = {
					modelAssetId = "1",
					animations = { idle = "1", walk = "2", run = "3" },
					roar = roar,
					chase = chase,
					carry = carry,
				},
				pack = { modelAssetId = "2" },
			},
		}
	end
	eq(GuardianCatalog.guardianAnimFor(withAnim(good, good, good), 1).roar.speed, 1.0, "valid config")
	eq(
		GuardianCatalog.guardianAnimFor(withAnim({ clip = "walk", speed = 1 }, good, good), 1),
		nil,
		"stock clip name rejected"
	)
	eq(
		GuardianCatalog.guardianAnimFor(withAnim({ clip = "guardian_roar", speed = 9 }, good, good), 1),
		nil,
		"speed over clamp rejected"
	)
	eq(
		GuardianCatalog.guardianAnimFor(withAnim({ clip = "guardian_roar", speed = 0.1 }, good, good), 1),
		nil,
		"speed under clamp rejected"
	)
	eq(GuardianCatalog.guardianAnimFor(withAnim(good, good, nil), 1), nil, "missing carry slot rejected")
	eq(GuardianCatalog.guardianAnimFor(GuardianManifest, "p9"), nil, "unknown pack has no anim config")
	eq(GuardianCatalog.guardianAnimFor(nil, 1), nil, "nil manifest has no anim config")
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
