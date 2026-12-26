--!strict
-- zonedetail_tests.luau: 0.43.0 zone detail pass and g5 Tower Warden fix.
-- Loads the placed pure modules from extracted/ and checks the saved place.
-- Run from devtools/:  lune run tests/zonedetail_tests.luau
--
-- Covers:
--   * six zones, locked accents, identity, landmark and 3 repeat prop types / 6 repeat props each
--   * prop asset ids against zoneprops/asset_ids.json and the prop kit manifest
--   * prop clearance from the road, guardian nest and buried pack
--   * prop counts per zone and the 280-part zone budget (place + catalog counts)
--   * SLOW MODE hide list (old bin/bench/planter + all new repeat props; landmarks and signs kept)
--   * treatment part rules (flat, non-colliding, no shadow/query/touch, one zone light)
--   * g5 dimensions (same R15 rig, scale, height, feet, animations, triangles under 6,000)

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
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

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual, expected, eps, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > eps then
		error(string.format("%s: expected %.4f +- %.4f, got %s", label or "value", expected, eps, tostring(actual)), 2)
	end
end

local function contains(src, needle, label)
	check(string.find(src, needle, 1, true) ~= nil, (label or "source") .. " missing: " .. needle)
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local ZoneDetail = loadModule(OUT_DIR .. "ReplicatedStorage.ZoneDetailCatalog.luau", sandbox({}))
local ZoneArtCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.ZoneArtCatalog.luau", sandbox({}))
local SlowModeLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SlowModeLogic.luau", sandbox({}))
local GuardianManifest = loadModule(OUT_DIR .. "ServerStorage.GuardianManifest.luau", sandbox({}))
local zonePropsIds = serde.decode("json", fs.readFile("../zoneprops/asset_ids.json"))
local landmarkIds = serde.decode("json", fs.readFile("../landmarks/asset_ids.json"))
local propManifestSrc = fs.readFile("../propkit/ServerStorage/PropManifest.lua")
local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
local MapAdditions = place:FindFirstChild("Workspace"):FindFirstChild("MapAdditions")

local ZONE_IDS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local ACCENTS = {
	p1 = "#FF8A2B",
	p2 = "#00D4FF",
	p3 = "#C8F53A",
	p4 = "#5B33D6",
	p5 = "#14C7B0",
	p6 = "#F0384B",
}
local MANHWA = {
	p1 = "The Sound of Your Heart",
	p2 = "Lookism",
	p3 = "Wind Breaker",
	p4 = "Noblesse",
	p5 = "Tower of God",
	p6 = "Solo Leveling",
}
local BUDGET = 280
-- 0.44.0 perf pass: ring segments merged into half as many parts (catalog counts stay 0.43).
local RING_MERGE_CUT = { p1 = 0, p2 = 0, p3 = 0, p4 = 0, p5 = 0, p6 = 0 }
-- Perf Headroom V81 (0.87.0): GuardianNestSpike 1..6 merged into one part in each zone (-5 parts per zone).
local PERF_V81_NEST_CUT = if MapAdditions:GetAttribute("PerfV81") ~= nil then 5 else 0
-- Guardian QC V81 stage 3 (0.107.0): nests rebuilt 10 -> 9 parts each (-1 part per zone, +1 safe-room board).
local GUARDIAN_S3_CUT = if place:GetService("ReplicatedStorage"):GetAttribute("QcGuardianV81S3") == "V81-QC-G3" then 1 else 0
local EXPECTED_TOTAL = { p1 = 174, p2 = 173, p3 = 182, p4 = 201, p5 = 205, p6 = 191 }
local OLD_PROP_PARTS = 37

local function gz(zone: number): number
	return ZoneArtCatalog.GateZ[zone]
end

local function zoneEntry(id: string): any
	for _, z in ipairs(ZoneDetail.ZoneList) do
		if z.id == id then
			return z
		end
	end
	return nil
end

-- ===== 1. Six zones, accents, names, landmarks =====
test("zone detail: six zones keep the locked accents and plain-text titles", function()
	eq(#ZoneDetail.ZoneList, 6, "zone count")
	eq(ZoneDetail.Version, "0.43.0", "catalog version")
	eq(ZoneDetail.BudgetPartsPerZone, BUDGET, "budget")
	local seen = {}
	for _, z in ipairs(ZoneDetail.ZoneList) do
		check(not seen[z.id], "duplicate zone " .. z.id)
		seen[z.id] = true
		eq(z.accent, ACCENTS[z.id], z.id .. " accent")
		eq(ZoneDetail.Accents[z.id], ACCENTS[z.id], z.id .. " catalog accent")
		eq(z.manhwa, MANHWA[z.id], z.id .. " manhwa title")
		eq(z.lightColor, z.accent, z.id .. " light colour is the zone accent")
		check(type(z.zoneName) == "string" and #z.zoneName > 0, z.id .. " zone name")
		check(type(z.identity) == "string" and #z.identity > 0, z.id .. " identity")
		eq(z.landmark.key, "landmark_p" .. z.zone, z.id .. " landmark key")
		eq(z.budget.partsPerZone, BUDGET, z.id .. " budget")
	end
end)

-- ===== 2. Three repeat prop types and six repeat props per zone =====
test("zone detail: three repeat prop types and six repeat props per zone", function()
	local seenKeys = {}
	local total = 0
	for _, z in ipairs(ZoneDetail.ZoneList) do
		eq(#z.repeatPropTypes, 3, z.id .. " repeat prop types")
		eq(#z.repeatProps, 6, z.id .. " repeat props")
		local typeCounts = {}
		local modelCounts = {}
		for _, entry in ipairs(z.repeatProps) do
			total += 1
			check(not seenKeys[entry.key], "duplicate prop key " .. entry.key)
			seenKeys[entry.key] = true
			eq(entry.zone, z.zone, entry.key .. " zone")
			check(type(entry.parts) == "number" and entry.parts > 0, entry.key .. " parts")
			typeCounts[entry.kind] = (typeCounts[entry.kind] or 0) + 1
			modelCounts[entry.model] = (modelCounts[entry.model] or 0) + 1
		end
		local models = 0
		for _, count in pairs(modelCounts) do
			models += 1
			eq(count, 2, z.id .. " each repeat prop appears twice")
		end
		eq(models, 3, z.id .. " three distinct repeat models")
		local kinds = 0
		for _, count in pairs(typeCounts) do
			kinds += 1
		end
		eq(kinds, 3, z.id .. " three repeat prop kinds")
	end
	eq(total, 36, "36 repeat props total")
end)

-- ===== 3. Asset ids against the prop kit =====
test("zone detail: repeat prop asset ids match the uploaded zone props and prop kit", function()
	for _, z in ipairs(ZoneDetail.ZoneList) do
		for _, entry in ipairs(z.repeatProps) do
			local model = zonePropsIds.models[entry.model]
			if model ~= nil then
				eq(string.match(tostring(entry.assetId), "^%d+$") ~= nil, true, entry.key .. " numeric asset id")
				eq(entry.assetId, model.modelAssetId, entry.key .. " asset id matches " .. entry.model)
				eq(#model.glowParts, #entry.glowParts, entry.key .. " glow part count")
				for i, glow in ipairs(model.glowParts) do
					eq(entry.glowParts[i], glow, entry.key .. " glow part " .. i)
				end
			elseif entry.model == "lamp_post" then
				eq(entry.assetId, "125774386499533", entry.key .. " lamp post id")
				contains(propManifestSrc, 'modelAssetId = "125774386499533"', "propkit lamp post id")
				contains(propManifestSrc, "LampHead_L", "propkit lamp parts")
				contains(propManifestSrc, "LampHead_R", "propkit lamp parts")
			else
				error(entry.key .. ": unknown model " .. tostring(entry.model))
			end
		end
	end
end)

-- ===== 4. Clearance from road, nest and pack =====
test("zone detail: every repeat prop is clear of the road, nest and buried pack", function()
	for _, z in ipairs(ZoneDetail.ZoneList) do
		local road = ZoneArtCatalog.roadFootprint(z.zone)
		local nest = ZoneArtCatalog.nestPoint(z.zone)
		local pack = ZoneArtCatalog.packPoint(z.zone)
		for _, entry in ipairs(z.repeatProps) do
			local fp = ZoneArtCatalog.footprint(entry.x, entry.z, entry.width, entry.depth, entry.yaw)
			check(ZoneArtCatalog.gapBetween(fp, road) >= 1.0, entry.key .. " clear of the road")
			check(
				ZoneArtCatalog.gapBetween(
					fp,
					{ x1 = nest.x - 4.4, x2 = nest.x + 4.4, z1 = nest.z - 4.4, z2 = nest.z + 4.4 }
				) >= 2.0,
				entry.key .. " clear of the nest"
			)
			check(
				ZoneArtCatalog.gapBetween(fp, { x1 = pack.x - 2, x2 = pack.x + 2, z1 = pack.z - 2, z2 = pack.z + 2 })
					>= 2.0,
				entry.key .. " clear of the buried pack"
			)
			check(entry.z >= gz(z.zone) - 188 and entry.z <= gz(z.zone) + 8, entry.key .. " inside the lane")
		end
	end
end)

-- ===== 5. Prop counts per zone and budget =====
test("zone detail: prop counts per zone stay under the 280-part budget", function()
	local zonesFolder = MapAdditions:FindFirstChild("Zones")
	local detailRoot = MapAdditions:FindFirstChild("ZoneDetail")
	check(detailRoot ~= nil and detailRoot:IsA("Folder"), "MapAdditions.ZoneDetail exists")
	local budget = ZoneDetail.BudgetPartsPerZone
	for _, z in ipairs(ZoneDetail.ZoneList) do
		local deco = zonesFolder:FindFirstChild("ZoneDeco_p" .. z.zone)
		check(deco ~= nil, "ZoneDeco_p" .. z.zone .. " exists")
		local decoParts = 0
		for _, d in ipairs(deco:GetDescendants()) do
			if d:IsA("BasePart") then
				decoParts += 1
			end
		end
		local lm = landmarkIds.landmarks[z.id]
		check(lm ~= nil, z.id .. " landmark record")
		local landmarkParts = #lm.partNames
		check(landmarkParts > 0, z.id .. " landmark parts from landmarks/asset_ids.json")
		eq(z.landmark.parts, landmarkParts, z.id .. " catalog landmark parts")
		local propParts = 0
		for _, entry in ipairs(z.repeatProps) do
			propParts += entry.parts
		end
		local zoneFolder = detailRoot:FindFirstChild("Zone_" .. z.id)
		check(zoneFolder ~= nil, "MapAdditions.ZoneDetail.Zone_" .. z.id .. " exists")
		local propsFolder = zoneFolder:FindFirstChild("Props")
		check(propsFolder ~= nil, z.id .. " Props folder")
		eq(#propsFolder:GetChildren(), 6, z.id .. " 6 prop anchors in the place")
		local treatment = zoneFolder:FindFirstChild("Treatment")
		check(treatment ~= nil, z.id .. " Treatment folder")
		local treatmentParts = 0
		local lightParts = 0
		for _, p in ipairs(treatment:GetChildren()) do
			if p:IsA("BasePart") then
				if p.Name == "ZD_Light_p" .. z.zone then
					lightParts += 1
				else
					treatmentParts += 1
				end
			end
		end
		eq(lightParts, 1, z.id .. " one light part")
		local total = decoParts + OLD_PROP_PARTS + landmarkParts + propParts + treatmentParts + lightParts
		local c = ZoneDetail.Counts[z.id]
		eq(c.zoneDecoParts - RING_MERGE_CUT[z.id] - PERF_V81_NEST_CUT - GUARDIAN_S3_CUT, decoParts, z.id .. " catalog ZoneDeco parts after ring, PerfV81 nest merge and Guardian S3 nest rebuild")
		eq(c.oldZoneArtParts, OLD_PROP_PARTS, z.id .. " catalog old zone art parts")
		eq(c.repeatPropModels, 6, z.id .. " catalog repeat prop models")
		eq(c.repeatPropParts, propParts, z.id .. " catalog repeat prop parts")
		eq(c.treatmentParts, treatmentParts, z.id .. " catalog treatment parts")
		eq(c.lightParts, 1, z.id .. " catalog light parts")
		eq(c.newDetailParts, propParts + treatmentParts + 1, z.id .. " catalog new detail parts")
		eq(c.totalParts - RING_MERGE_CUT[z.id] - PERF_V81_NEST_CUT - GUARDIAN_S3_CUT, total, z.id .. " catalog total minus ring, PerfV81 and Guardian S3 cuts equals place count")
		eq(total, EXPECTED_TOTAL[z.id], z.id .. " owner-checked zone part count")
		check(total <= budget, string.format("%s: %d parts is over %d", z.id, total, budget))
		check(c.budget == budget, z.id .. " catalog budget")
	end
end)

-- ===== 6. SLOW MODE hide list =====
test("zone detail: SLOW MODE hides the 54 small decorative props and keeps landmarks and signs", function()
	local hide = ZoneDetail.SlowModeHide
	local count = 0
	for _ in pairs(hide) do
		count += 1
	end
	eq(count, 54, "hide key count")
	local repeatCount = 0
	for _, z in ipairs(ZoneDetail.ZoneList) do
		for _, old in ipairs({ "bin", "bench", "planter" }) do
			eq(hide[old .. "_p" .. z.zone], true, z.id .. " hides old " .. old)
			eq(SlowModeLogic.hidesDecor(old, true), true, z.id .. " SlowModeLogic hides " .. old)
			eq(SlowModeLogic.hidesDecor(old, false), false, z.id .. " slow off keeps " .. old)
		end
		for _, entry in ipairs(z.repeatProps) do
			repeatCount += 1
			eq(hide[entry.key], true, entry.key .. " in hide list")
			eq(SlowModeLogic.shouldHideProp(entry, true), true, entry.key .. " hidden in SLOW MODE")
			eq(SlowModeLogic.shouldHideProp(entry, false), false, entry.key .. " kept when SLOW MODE is off")
		end
		check(hide["landmark_p" .. z.zone] == nil, z.id .. " landmark stays")
		check(hide["zone_sign_p" .. z.zone] == nil, z.id .. " sign stays")
		eq(SlowModeLogic.hidesDecor("landmark", true), false, "landmark kind stays")
		eq(SlowModeLogic.hidesDecor("zone_sign", true), false, "sign kind stays")
	end
	eq(repeatCount, 36, "36 repeat props in hide list")

	local zoneArt = MapAdditions:FindFirstChild("ZoneArt")
	local zoneProps = zoneArt and zoneArt:FindFirstChild("ZoneProps")
	check(zoneProps ~= nil, "ZoneArt.ZoneProps exists")
	local marked = 0
	for _, anchor in ipairs(zoneProps:GetChildren()) do
		if anchor:IsA("Model") then
			local isSmall = string.match(anchor.Name, "^bin_p%d+$") ~= nil
				or string.match(anchor.Name, "^bench_p%d+$") ~= nil
				or string.match(anchor.Name, "^planter_p%d+$") ~= nil
			eq(anchor:GetAttribute("SlowHide") == true, isSmall, anchor.Name .. " SlowHide attribute")
			if isSmall then
				marked += 1
			end
		end
	end
	eq(marked, 18, "18 old zone prop anchors marked")
	local detailRoot = MapAdditions:FindFirstChild("ZoneDetail")
	for _, z in ipairs(ZoneDetail.ZoneList) do
		local props = detailRoot:FindFirstChild("Zone_" .. z.id):FindFirstChild("Props")
		for _, anchor in ipairs(props:GetChildren()) do
			eq(anchor:GetAttribute("SlowHide"), true, anchor.Name .. " SlowHide attribute")
			check(hide[anchor.Name] == true, anchor.Name .. " anchor is in the hide list")
		end
	end
	local server = fs.readFile(OUT_DIR .. "ServerScriptService.ZoneArtServer.luau")
	contains(server, "ZoneDetailCatalog", "ZoneArtServer reads ZoneDetailCatalog")
	contains(server, "zone.repeatProps", "ZoneArtServer loads repeat props")
	local client = fs.readFile(OUT_DIR .. "StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")
	contains(client, "hidesSmallDecor", "SlowModeClient hides small decor")
	contains(client, "SlowHide", "SlowModeClient reads SlowHide")
	contains(client, "ZoneDetail", "SlowModeClient updates ZoneDetail props")
	local logic = fs.readFile(OUT_DIR .. "ReplicatedStorage.SlowModeLogic.luau")
	contains(logic, "SmallDecorKinds", "SlowModeLogic kind list")
	contains(logic, "shouldHideProp", "SlowModeLogic hide helper")
end)

-- ===== 7. Treatment parts =====
test("zone detail: treatment parts are flat, non-colliding and one zone light per zone", function()
	local detailRoot = MapAdditions:FindFirstChild("ZoneDetail")
	local totalTreatment = 0
	for _, z in ipairs(ZoneDetail.ZoneList) do
		local zoneFolder = detailRoot:FindFirstChild("Zone_" .. z.id)
		local treatment = zoneFolder:FindFirstChild("Treatment")
		local ground = 0
		local wall = 0
		local accent = 0
		local lights = 0
		for _, p in ipairs(treatment:GetChildren()) do
			if p:IsA("BasePart") then
				eq(p.Anchored, true, p.Name .. " anchored")
				eq(p.CanCollide, false, p.Name .. " non-colliding")
				eq(p.CanQuery, false, p.Name .. " not queryable")
				eq(p.CanTouch, false, p.Name .. " not touchable")
				eq(p.CastShadow, false, p.Name .. " no shadow")
				local role = p:GetAttribute("DetailRole")
				if role == "ground" then
					ground += 1
					check(p.Size.Y <= 0.1, p.Name .. " flat ground part")
				elseif role == "accent" then
					accent += 1
					check(p.Size.Y <= 0.1, p.Name .. " flat accent line")
					eq(p.Material, roblox.Enum.Material.Neon, p.Name .. " accent is Neon")
				elseif role == "wall" then
					wall += 1
					check(p.Size.X <= 0.25, p.Name .. " thin wall panel")
				elseif role == "light" then
					local light = p:FindFirstChildOfClass("PointLight")
					check(light ~= nil, p.Name .. " has a PointLight")
					lights += 1
					eq(p.Transparency, 1, p.Name .. " light part is invisible")
				else
					error(p.Name .. ": unknown detail role " .. tostring(role))
				end
			end
		end
		eq(accent, 0, z.id .. " no accent line parts in Treatment")
		eq(lights, 1, z.id .. " one zone light")
		eq(ground, 0, z.id .. " no ground treatment parts in Treatment")
		check(wall == 4, z.id .. " four wall panels")
		local childCount = 0
		for _, child in ipairs(treatment:GetChildren()) do
			if child:IsA("BasePart") then
				childCount += 1
			end
		end
		eq(
			childCount,
			ZoneDetail.Counts[z.id].treatmentParts + ZoneDetail.Counts[z.id].lightParts,
			z.id .. " treatment folder part count"
		)
		totalTreatment += ZoneDetail.Counts[z.id].treatmentParts
	end
	eq(totalTreatment, 24, "24 non-light treatment parts across six zones")
end)

-- ===== 8. g5 dimensions =====
test("g5: same R15 rig, scale, height, feet, animations and under the 6,000-triangle cap", function()
	local designs = serde.decode("json", fs.readFile("../guardians/designs.json"))
	local g5 = nil
	for _, g in ipairs(designs.guardians) do
		if g.id == "g5" then
			g5 = g
		end
	end
	check(g5 ~= nil, "g5 design row")
	eq(g5.name, "Tower Warden", "g5 name")
	eq(g5.manhwa, "Tower of God", "g5 title")
	eq(g5.accent, "#14C7B0", "g5 accent")
	eq(g5.scale, 1.9, "g5 scale")
	eq(g5.heightStuds, 10.3687, "g5 rig height")
	eq(g5.heightRatio, 1.9, "g5 height ratio")
	eq(g5.feetY, 0, "g5 feet at 0")
	local build = serde.decode("json", fs.readFile("../guardians/models/g5/build.json"))
	eq(build.scale, 1.9, "built scale")
	eq(build.height_studs, 10.3687, "built rig height")
	eq(build.parts, 16, "16 standard R15 parts")
	eq(build.bones, 15, "15 joints")
	eq(#build.accessories, 13, "13 accessory parts")
	check(build.triangles <= 6000, "triangles under 6000: " .. tostring(build.triangles))
	eq(build.triangles, 4422, "g5 triangle count")
	eq(build.within_budget, true, "within budget")
	near(build.feet_y, 0, 0.01, "built feet y")
	eq(build.rigType, "R15", "R15 rig")
	eq(g5.anims.roar, "guardian_carry", "roar clip unchanged")
	eq(g5.anims.chase, "guardian_carry", "chase clip unchanged")
	eq(g5.anims.carry, "guardian_carry", "carry clip unchanged")
	eq(g5.anims.roarSpeed, 0.85, "roar speed unchanged")
	eq(g5.anims.chaseSpeed, 0.9, "chase speed unchanged")
	eq(g5.anims.carrySpeed, 0.88, "carry speed unchanged")
	-- New uploaded g5 model in the manifest, module and place; old id stays as legacy fallback.
	eq(GuardianManifest.p5.guardian.modelAssetId, "96801249064799", "p5 manifest g5 model id")
	eq(GuardianManifest.p5.guardian.legacy.modelAssetId, "93711675827844", "p5 legacy g5 model id")
	local ServerStorage = place:FindFirstChild("ServerStorage")
	check(ServerStorage:FindFirstChild("Guardian_96801249064799") ~= nil, "new g5 module in place")
	check(ServerStorage:FindFirstChild("Guardian_93711675827844") ~= nil, "legacy g5 module in place")
	check(
		fs.isFile("../blender/guardians/ServerStorage/Guardian_96801249064799.lua"),
		"new g5 module source in blender/guardians/ServerStorage"
	)
	eq(
		ServerStorage:FindFirstChild("Guardian_96801249064799").Source,
		fs.readFile("../blender/guardians/ServerStorage/Guardian_96801249064799.lua"),
		"placed g5 module matches the generated module"
	)
	local r15 = serde.decode("json", fs.readFile("../blender/r15_asset_ids.json"))
	eq(r15.guardians.g5.modelAssetId, "96801249064799", "r15 g5 id")
	-- Silhouette source: wide tower shaft and low small crown (0.43.0 fix).
	local silhouette = fs.readFile("../guardians/guardian_silhouette.py")
	contains(silhouette, "(2.60, 1.90, 1.15)", "wide g5 tower shaft")
	contains(
		silhouette,
		"for sx in (-1, 1):\n        for sz in (-1, 1):\n            H.box((sx * 0.42, 0.42, sz * 0.40)",
		"low small g5 crown"
	)
	check(string.find(silhouette, "0.66 * math.sin(a)", 1, true) == nil, "old tall g5 crown ring removed")
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
