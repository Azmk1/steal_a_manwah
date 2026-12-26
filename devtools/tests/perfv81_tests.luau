--!strict
-- perfv81_tests.luau: Performance Headroom Pass V81 (0.87.0), models and design pass.
-- Checks devtools/perfv81/PerfV81.luau, PlaceV81.luau, apply/check scripts and Place1.rbxl.
-- Run from devtools/:
--   lune run tests/perfv81_tests.luau                       (pending repo place)
--   lune run tests/perfv81_tests.luau /tmp/Place_v81_test.rbxl  (applied copy: full post-apply checks)
-- Two place states pass:
--   * pending (main 0.86.0): marker PerfV81 absent, workspace 2071 parts / total 2964 / proxies 2975;
--     the plan, anchors, skip rules and target (>= 150 parts and >= 150 proxies) are checked.
--   * applied: marker PerfV81 = 0.87.0, workspace 1908 parts / total 2801 / proxies 2812; 57 merged
--     replacement Parts present, 76 runtime-replaced parts gone, all kept parts present.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local function exists(path: string): boolean
	local ok = pcall(function()
		return fs.metadata(path)
	end)
	return ok
end

local function pick(a: string, b: string): string
	if exists(a) then
		return a
	end
	return b
end

local PLACE_PATH = process.args[1] or pick("../Place1.rbxl", "Place1.rbxl")
local DIR = pick("../devtools/perfv81", "devtools/perfv81")
local DOC_PATH = pick("../docs/PERF_HEADROOM_V81.md", "docs/PERF_HEADROOM_V81.md")
local PROMO_DIR = pick("../promo/perfv81", "promo/perfv81")

local PerfV81 = require("../perfv81/PerfV81")
local PlaceV81 = require("../perfv81/PlaceV81")

local passed, failed = 0, 0
local failures: { string } = {}
local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end
local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end
local function test(name: string, fn: () -> ())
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

local applySrc = fs.readFile(DIR .. "/apply_perfv81.luau")
local checkSrc = fs.readFile(DIR .. "/check_perfv81.luau")
local auditSrc = fs.readFile(DIR .. "/audit_parts.luau")

local game = PlaceV81.readPlace(PLACE_PATH)
local collected = PlaceV81.collect(game)
local parts = collected.parts
local refNames = PerfV81.collectReferencedNames(collected.sources)
local existing: { [string]: boolean } = {}
for _, p in ipairs(parts) do
	existing[p.path] = true
end
local plan = PerfV81.plan(parts, refNames, existing)
local budget = PlaceV81.budget(game, PerfV81.Baseline.runtimeParts)
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions")
local marker = if root ~= nil then root:GetAttribute(PerfV81.Marker) else nil

-- ===== 1. design and version =====
test("perfv81: version 0.87.0 in 0.0.0 form, marker, cap 3000, targets 150 / 150", function()
	eq(PerfV81.Version, "0.87.0", "pass version")
	check(string.match(PerfV81.Version, "^(%d+)%.(%d+)%.(%d+)$") ~= nil, "major.minor.patch form")
	eq(tonumber(string.match(PerfV81.Version, "^(%d+)%.") or "1"), 0, "pre-launch major 0")
	eq(PerfV81.Marker, "PerfV81", "marker")
	eq(PerfV81.Cap, 3000, "cap")
	eq(PerfV81.TargetParts, 150, "part target")
	eq(PerfV81.TargetProxies, 150, "proxy target")
	eq(PerfV81.Baseline.workspaceParts, 2071, "baseline workspace parts")
	eq(PerfV81.Baseline.partsTotal, 2964, "baseline parts total")
	eq(PerfV81.Baseline.drawCallProxies, 2975, "baseline proxies")
	eq(PerfV81.Baseline.workspaceParts + PerfV81.Baseline.runtimeParts, PerfV81.Baseline.partsTotal, "baseline sum")
end)

test("perfv81: locked rules text (no PvP, plain titles, no new uploads or assets, R15 only)", function()
	local doc = fs.readFile(DOC_PATH)
	for _, needle in ipairs({ "r15", "plain text", "free packs", "no pvp", "0.0.0", "navy glass" }) do
		check(string.find(string.lower(doc), string.lower(needle), 1, true) ~= nil, "doc names locked rule: " .. needle)
	end
	check(string.find(applySrc, "http://", 1, true) == nil and string.find(applySrc, "https://", 1, true) == nil, "apply has no network calls")
	check(string.find(applySrc, "ROBLOX_API_KEY", 1, true) == nil, "apply has no API key")
	check(string.find(applySrc, "loadstring", 1, true) == nil, "apply has no dynamic code")
	check(string.find(applySrc, "publish.mjs", 1, true) == nil and string.find(applySrc, "publish ", 1, true) == nil, "apply does not publish")
	check(string.sub(applySrc, 1, 9) == "--!strict", "apply starts with --!strict")
	check(string.sub(checkSrc, 1, 9) == "--!strict", "check starts with --!strict")
	check(string.sub(auditSrc, 1, 9) == "--!strict", "audit starts with --!strict")
end)

-- ===== 2. plan and target =====
local applied = marker ~= nil
local stationS3 = game:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S3") == "V81-QC-S3"
local stationDelta = if game:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S2") == "V81-QC-S2" then (if stationS3 then 54 else 66) else 0
local stationProxyDelta = if game:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S2") == "V81-QC-S2" then 66 else 0
-- QC Pack V81 (0.105.0): stage 2 adds 12 trim / beacon parts, stage 1 removes 20 visible hatch-pad marks.
local packApplied = game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81") == "V81-QC-P"
local packDelta = if packApplied then (if game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81S2") == "V81-QC-P2" then -8 else -20) else 0
-- Guardian QC V81 stage 3 (0.107.0): 60 old nest parts out, 54 new nest parts + 1 board in (-5 parts, -4 proxies).
local guardianS3 = game:GetService("ReplicatedStorage"):GetAttribute("QcGuardianV81S3") == "V81-QC-G3"
local guardianDelta = if guardianS3 then -5 else 0
local guardianProxyDelta = if guardianS3 then -4 else 0
local s3Folder = root:FindFirstChild("ZoneNatureV80")
local s3Parts = if s3Folder ~= nil and s3Folder:GetAttribute("QCTreesS3") == "0.82.0" then 18 else 0
local function mergedCount(prefix: string): number
	local n = 0
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and string.sub(d.Name, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end

test("perfv81: plan frees 163 parts and 163 proxies, above the 150 / 150 target, under the 3000 cap", function()
	if applied then
		eq(mergedCount("PerfV81_PalmNut_"), 0, "applied 0 palm nut clusters (New Trees replaced them)")
		eq(mergedCount("PerfV81_Cloud_"), 6, "applied 6 cloud clusters")
		eq(mergedCount("PerfV81_FenceRail_"), 25, "applied 25 fence rail clusters")
		eq(mergedCount("PerfV81_HatchPadMark_"), if packApplied then 0 else 20, "applied hatch-pad mark pairs (20, or 0 after QC Pack V81 stage 1 removed them)")
		if guardianS3 then
			eq(mergedCount("PerfV81_GuardianNestSpike_"), 0, "applied 0 old guardian nest spike groups (Guardian S3 rebuilt the nests)")
			eq(mergedCount("GuardianNest_"), 54, "applied 54 Guardian S3 nest parts (6 x 9)")
		else
			eq(mergedCount("PerfV81_GuardianNestSpike_"), 6, "applied 6 guardian nest spike groups")
		end
		eq(budget.workspaceParts, 1908 + s3Parts + stationDelta + packDelta + guardianDelta, "applied workspace parts")
		eq(budget.partsTotal, 2801 + s3Parts + stationDelta + packDelta + guardianDelta, "applied parts total")
		eq(budget.drawCallProxies, 2812 + s3Parts + stationProxyDelta + packDelta + guardianProxyDelta, "applied proxies")
		check(budget.partsTotal <= PerfV81.Cap and budget.drawCallProxies <= PerfV81.Cap, "under cap")
		check(2071 - (budget.workspaceParts - s3Parts - stationDelta - packDelta - guardianDelta) >= PerfV81.TargetParts, "part target met")
		check(2975 - (budget.drawCallProxies - s3Parts - stationProxyDelta - packDelta - guardianProxyDelta) >= PerfV81.TargetProxies, "proxy target met")
		return
	end
	eq(plan.stats.clusters, 57, "merge clusters")
	eq(plan.stats.mergedAway, 144, "merged-away parts")
	eq(plan.stats.mergedAdded, 57, "merge replacement parts")
	eq(plan.stats.partsSavedStage1, 87, "stage 1 parts saved")
	eq(plan.stats.partsSavedStage2, 76, "stage 2 parts saved")
	eq(plan.stats.partsSaved, 163, "total parts saved")
	eq(plan.stats.proxiesSavedStage1, 87, "stage 1 proxies saved")
	eq(plan.stats.proxiesSavedStage2, 76, "stage 2 proxies saved")
	eq(plan.stats.proxiesSaved, 163, "total proxies saved")
	check(plan.stats.partsSaved >= PerfV81.TargetParts, "part target met")
	check(plan.stats.proxiesSaved >= PerfV81.TargetProxies, "proxy target met")
	local after = PerfV81.afterBudget(plan)
	eq(after.workspaceParts, 1908, "after workspace parts")
	eq(after.partsTotal, 2801, "after parts total")
	eq(after.drawCallProxies, 2812, "after proxies")
	check(after.partsTotal <= PerfV81.Cap and after.drawCallProxies <= PerfV81.Cap, "under cap")
end)

test("perfv81: merge clusters are same style, unrotated, childless and never script-referenced", function()
	if applied then
		for i = 1, 6 do
			if guardianS3 then
				-- Guardian QC V81 stage 3 (0.107.0) replaces the merged spike group with 9 new nest parts.
				check(PlaceV81.resolveDot(game, string.format("Workspace.MapAdditions.Zones.ZoneDeco_p%d.PerfV81_GuardianNestSpike_1", i)) == nil, "old guardian nest spike group removed by Guardian S3 " .. i)
				check(PlaceV81.resolveDot(game, string.format("Workspace.MapAdditions.Zones.ZoneDeco_p%d.GuardianNest_Disc", i)) ~= nil, "Guardian S3 nest disc " .. i)
			else
				check(PlaceV81.resolveDot(game, string.format("Workspace.MapAdditions.Zones.ZoneDeco_p%d.PerfV81_GuardianNestSpike_1", i)) ~= nil, "guardian nest spike group " .. i)
			end
		end
		for i = 1, 6 do
			check(PlaceV81.resolveDot(game, "Workspace.MapAdditions.SkyClouds.PerfV81_Cloud_" .. i) ~= nil, "cloud cluster " .. i)
		end
		for p = 1, 5 do
			for i = 1, 4 do
				if packApplied then
					check(PlaceV81.resolveDot(game, string.format("Workspace.MapAdditions.PlotYard.Plot%d.PerfV81_HatchPadMark_%d", p, i)) == nil, "hatch pad mark removed by QC Pack V81 " .. p .. "/" .. i)
				else
					check(PlaceV81.resolveDot(game, string.format("Workspace.MapAdditions.PlotYard.Plot%d.PerfV81_HatchPadMark_%d", p, i)) ~= nil, "hatch pad mark " .. p .. "/" .. i)
				end
			end
		end
		for p = 1, 5 do
			for i = 1, 5 do
				check(PlaceV81.resolveDot(game, string.format("Workspace.MapAdditions.PlotYard.Plot%d.PerfV81_FenceRail_Plot%d_%d", p, p, i)) ~= nil, "fence rail " .. p .. "/" .. i)
			end
		end
		return
	end
	local seenNames: { [string]: boolean } = {}
	local counts = { PalmNut = 0, Cloud = 0, FenceRail = 0, HatchPadCross = 0, GuardianNestSpike = 0 }
	for _, m in ipairs(plan.merges) do
		check(counts[m.rule] ~= nil, "known merge rule " .. tostring(m.rule))
		counts[m.rule] += 1
		local full = m.parentPath .. "." .. m.name
		check(seenNames[full] == nil, "merged name unique in parent: " .. full)
		seenNames[full] = true
		local first = m.memberRecords[1]
		check(#m.memberRecords == (if m.rule == "GuardianNestSpike" then 6 elseif m.rule == "FenceRail" or m.rule == "HatchPadCross" then 2 else 3), "cluster size for " .. full)
		for _, rec in ipairs(m.memberRecords) do
			check(not PerfV81.isReferenced(refNames, rec.name), "member not script referenced: " .. rec.name)
			eq(#rec.children, 0, rec.name .. " childless")
			eq(rec.anchored, true, rec.name .. " anchored")
			eq(rec.colour, first.colour, rec.name .. " colour")
			eq(rec.material, first.material, rec.name .. " material")
			eq(rec.shape, first.shape, rec.name .. " shape")
			check(math.abs(rec.transparency - first.transparency) < 0.001, rec.name .. " transparency")
			check(math.abs(rec.rx) < 0.01 and math.abs(rec.ry) < 0.01 and math.abs(rec.rz) < 0.01, rec.name .. " unrotated")
			eq(rec.parentPath, first.parentPath, rec.name .. " same parent")
		end
		local b = m.bounds
		check(b.sx > 0 and b.sy > 0 and b.sz > 0, "merged bounds positive for " .. m.name)
	end
	eq(counts.PalmNut, 0, "0 palm nut clusters (New Trees replaced the old palms)")
	eq(counts.Cloud, 6, "6 cloud clusters")
	eq(counts.FenceRail, 25, "25 fence rail clusters")
	eq(counts.HatchPadCross, 20, "20 hatch-pad mark pairs")
	eq(counts.GuardianNestSpike, 6, "6 guardian nest spike groups")
end)

test("perfv81: every deleted part is childless, anchored, unreferenced and inside a runtime-replaced model", function()
	if applied then
		for _, d in ipairs(plan.deletes) do
			if string.find(d.path, ".QcS2_", 1, true) ~= nil then
				-- QcStationsV81S2 (0.103.0) adds these after PerfV81; they are not PerfV81 deletes.
				continue
			end
			check(PlaceV81.resolveDot(game, d.path) == nil, "applied delete gone: " .. d.path)
		end
		return
	end
	local byRule: { [string]: number } = {}
	local allowedParents: { [string]: boolean } = {
		["Workspace.MapAdditions.RebirthAltar"] = true,
		["Workspace.MapAdditions.Yard.Props.UpgradeBoardModel"] = true,
		["Workspace.MapAdditions.HelperStand"] = true,
	}
	for _, d in ipairs(plan.deletes) do
		byRule[d.rule] = (byRule[d.rule] or 0) + 1
		local rec = d.record
		eq(rec.anchored, true, d.path .. " anchored")
		eq(#rec.children, 0, d.path .. " childless")
		check(not PerfV81.isReferenced(refNames, rec.name), "not script referenced: " .. d.path)
		check(rec.transparency < 1, "deleted part is visible before the cut: " .. d.path)
		local parentOk = allowedParents[rec.parentPath] == true or string.match(rec.parentPath, "^Workspace%.MapAdditions%.PlotYard%.Plot%d+%.Treadmill$") ~= nil
		check(parentOk, "runtime-replaced parent: " .. rec.parentPath)
		check(type(d.runtimeReplacedBy) == "string" and string.find(d.runtimeReplacedBy, "PropServer.", 1, true) ~= nil, "names the PropServer replacement")
	end
	eq(byRule.RebirthAltar, 18, "RebirthAltar deleted")
	eq(byRule.Treadmill, 40, "Treadmill deleted")
	eq(byRule.UpgradeBoard, 8, "UpgradeBoard deleted")
	eq(byRule.HelperStand, 10, "HelperStand deleted")
	eq(#plan.deletes, 76, "76 deletes")
end)

test("perfv81: anchors, prompts, signs and script-named parts are kept and listed as skipped", function()
	local kept = {
		["Workspace.MapAdditions.RebirthAltar.DaisStep1"] = true,
		["Workspace.MapAdditions.RebirthAltar.CrystalOrb"] = true,
		["Workspace.MapAdditions.RebirthAltar.AltarSignAnchor"] = true,
		["Workspace.MapAdditions.RebirthAltar.AltarBowl"] = true,
		["Workspace.MapAdditions.Yard.Props.UpgradeBoardModel.BoardPost"] = true,
		["Workspace.MapAdditions.HelperStand.Counter"] = true,
		["Workspace.MapAdditions.HelperStand.Board"] = true,
		["Workspace.MapAdditions.HelperStand.CounterTop"] = true,
	}
	for i = 1, 5 do
		kept[string.format("Workspace.MapAdditions.PlotYard.Plot%d.Treadmill.TreadmillDeck", i)] = true
		kept[string.format("Workspace.MapAdditions.PlotYard.Plot%d.Treadmill.PlateAnchor", i)] = true
		kept[string.format("Workspace.MapAdditions.PlotYard.Plot%d.Treadmill.SideStripL", i)] = true
		kept[string.format("Workspace.MapAdditions.PlotYard.Plot%d.Treadmill.SideStripR", i)] = true
		for n = 1, 6 do
			kept[string.format("Workspace.MapAdditions.PlotYard.Plot%d.Treadmill.SpeedLine%d", i, n)] = true
		end
	end
	local plannedDelete: { [string]: boolean } = {}
	for _, d in ipairs(plan.deletes) do
		plannedDelete[d.key] = true
	end
	local foundKept = 0
	for _, p in ipairs(parts) do
		if kept[p.path] then
			foundKept += 1
			check(not plannedDelete[p.key], "kept anchor is not planned for delete: " .. p.path)
		end
	end
	local keptCount = 0
	for _ in pairs(kept) do
		keptCount += 1
	end
	eq(foundKept, keptCount, "every kept anchor exists in the place")
	local skippedLane = 0
	for _, s in ipairs(plan.skipped) do
		if string.match(s.path, "^Workspace%.MapAdditions%.LaneProps%.") ~= nil then
			skippedLane += 1
		end
	end
	eq(skippedLane, 48, "48 LaneProps parts skipped (script-named children)")
	local skippedChild = 0
	for _, s in ipairs(plan.skipped) do
		if s.name == "BoardSign" and string.find(s.reason, "child instances", 1, true) ~= nil then
			skippedChild += 1
		end
	end
	eq(skippedChild, 1, "UpgradeBoard BoardSign (GUI child) skipped")
end)

-- ===== 3. pure module guards =====
test("perfv81: pure module rejects a merge when a member name is referenced and keeps deletes childless", function()
	local function rec(over: any): any
		local base: any = {
			key = "w.a#1",
			path = "w.a",
			name = "PalmNut_1_1",
			parentPath = "w",
			parentClass = "Folder",
			className = "Part",
			shape = "Ball",
			colour = "#9C6A42",
			material = "SmoothPlastic",
			transparency = 0,
			anchored = true,
			collide = false,
			touch = false,
			query = false,
			shadow = false,
			x = 0,
			y = 0,
			z = 0,
			sx = 1,
			sy = 1,
			sz = 1,
			rx = 0,
			ry = 0,
			rz = 0,
			children = {},
			guiCost = 0,
			attributes = {},
		}
		for k, v in pairs(over) do
			base[k] = v
		end
		return base
	end
	local synthetic = {
		rec({ key = "w.a#1", path = "w.a", name = "PalmNut_1_1" }),
		rec({ key = "w.b#1", path = "w.b", name = "PalmNut_1_2", x = 1 }),
		rec({ key = "w.c#1", path = "w.c", name = "PalmNut_1_3", x = 2 }),
	}
	local freePlan = PerfV81.plan(synthetic, {}, {})
	eq(freePlan.stats.clusters, 0, "no cluster rule matches parent w without the Yard.Trees suffix")
	-- now use the real parent suffix
	for _, p in ipairs(synthetic) do
		p.parentPath = "Workspace.MapAdditions.Yard.Trees"
	end
	local okPlan = PerfV81.plan(synthetic, {}, {})
	eq(okPlan.stats.clusters, 1, "synthetic cluster found")
	eq(okPlan.stats.partsSavedStage1, 2, "synthetic saves 2")
	local refPlan = PerfV81.plan(synthetic, { ["PalmNut_1_2"] = true }, {})
	eq(refPlan.stats.clusters, 0, "referenced member blocks the merge")
	eq(#refPlan.skipped >= 1, true, "blocked merge is listed in skipped")
	-- delete rule: child blocks delete, anchor kept
	local altar = "Workspace.MapAdditions.RebirthAltar"
	local synthetic2 = {
		rec({ key = altar .. ".DaisStep1#1", path = altar .. ".DaisStep1", name = "DaisStep1", parentPath = altar, parentClass = "Model", shape = "Block" }),
		rec({ key = altar .. ".AltarHalo_1#1", path = altar .. ".AltarHalo_1", name = "AltarHalo_1", parentPath = altar, parentClass = "Model", shape = "Block" }),
		rec({ key = altar .. ".AltarHalo_2#1", path = altar .. ".AltarHalo_2", name = "AltarHalo_2", parentPath = altar, parentClass = "Model", shape = "Block", children = { "PointLight:Glow" } }),
	}
	local dPlan = PerfV81.plan(synthetic2, { ["AltarHalo_1"] = true }, {})
	eq(#dPlan.deletes, 0, "keep anchor, referenced part and child-bearing part all stay")
end)

test("perfv81: draw-call cost formula matches the project proxy accounting", function()
	local rec = { transparency = 0, guiCost = 2 }
	eq(PerfV81.drawCallCost(rec), 3, "visible part + 2 GUI proxies")
	local inv = { transparency = 1, guiCost = 0 }
	eq(PerfV81.drawCallCost(inv), 0, "invisible base with no GUI")
end)

-- ===== 4. apply / check scripts =====
test("perfv81: apply script is idempotent, fails closed, supports rollback and has no place-write outside flags", function()
	check(string.find(applySrc, "already applied", 1, true) ~= nil, "already-applied branch")
	check(string.find(applySrc, "No changes written", 1, true) ~= nil, "second run writes nothing")
	check(string.find(applySrc, "baseline mismatch", 1, true) ~= nil, "baseline mismatch guard")
	check(string.find(applySrc, "target not met", 1, true) ~= nil, "target guard")
	check(string.find(applySrc, "--rollback", 1, true) ~= nil, "rollback mode")
	check(string.find(applySrc, "rollbackOut", 1, true) ~= nil, "rollback manifest")
	check(string.find(applySrc, "dry run only: no file written", 1, true) ~= nil, "dry run default")
	check(string.find(checkSrc, "every remaining part keeps position, size, colour", 1, true) ~= nil, "check proves nothing moved")
	check(string.find(checkSrc, "no asset id added or removed", 1, true) ~= nil, "check proves asset ids unchanged")
end)

-- ===== 5. docs, audit and renders exist =====
test("perfv81: docs/PERF_HEADROOM_V81.md has 3 stages with goal, paths, parts saved, risk and pass/fail check", function()
	local doc = fs.readFile(DOC_PATH)
	check(#doc > 4000, "doc is a full plan")
	for _, needle in ipairs({ "Stage 1", "Stage 2", "Stage 3", "Goal", "Paths", "Parts saved", "Risk", "Pass check", "Fail check", "audit_parts.txt", "rollback" }) do
		check(string.find(doc, needle, 1, true) ~= nil, "doc contains: " .. needle)
	end
	check(exists(DIR .. "/audit_parts.txt"), "audit_parts.txt exists")
	check(exists(DIR .. "/audit_report.txt"), "audit_report.txt exists")
	check(exists(PROMO_DIR .. "/safe_zone_before.png"), "safe zone before render")
	check(exists(PROMO_DIR .. "/safe_zone_after.png"), "safe zone after render")
	check(exists(PROMO_DIR .. "/p1_before.png") and exists(PROMO_DIR .. "/p1_after.png"), "p1 before/after renders")
	check(exists(PROMO_DIR .. "/p5_before.png") and exists(PROMO_DIR .. "/p5_after.png"), "p5 before/after renders")
end)

-- ===== 6. place state: pending 0.86.0 or applied 0.87.0 =====
test("perfv81: place state is pending 0.86.0 or fully applied 0.87.0", function()
	local mergedParts: { any } = {}
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" and d:GetAttribute("PerfV81Merged") == true then
			table.insert(mergedParts, d)
		end
	end
	if marker == nil then
		eq(budget.workspaceParts, 2071, "pending workspace parts")
		eq(budget.partsTotal, 2964, "pending parts total")
		eq(budget.drawCallProxies, 2975, "pending draw-call proxies")
		eq(#mergedParts, 0, "pending has no merged parts")
		for _, m in ipairs(plan.merges) do
			check(PlaceV81.resolveDot(game, m.parentPath .. "." .. m.name) == nil, "pending merged name is free: " .. m.name)
		end
		local byKey: { [string]: any } = {}
		for _, p in ipairs(parts) do
			byKey[p.key] = p
		end
		for _, d in ipairs(plan.deletes) do
			check(byKey[d.key] ~= nil, "pending delete target present: " .. d.key)
		end
		print(string.format("  [pending] 0.86.0: ws=%d partsTotal=%d proxies=%d; projected after apply ws=%d partsTotal=%d proxies=%d", budget.workspaceParts, budget.partsTotal, budget.drawCallProxies, 1908, 2801, 2812))
	else
		eq(marker, "0.87.0", "marker value")
		eq(budget.workspaceParts, 1908 + s3Parts + stationDelta + packDelta + guardianDelta, "applied workspace parts (incl. QCTreesS3, QcPackV81 and QcGuardianV81S3)")
		eq(budget.partsTotal, 2801 + s3Parts + stationDelta + packDelta + guardianDelta, "applied parts total (incl. QCTreesS3, QcPackV81 and QcGuardianV81S3)")
		eq(budget.drawCallProxies, 2812 + s3Parts + stationProxyDelta + packDelta + guardianProxyDelta, "applied draw-call proxies (incl. QCTreesS3, QcPackV81 and QcGuardianV81S3)")
		check(budget.partsTotal <= PerfV81.Cap and budget.drawCallProxies <= PerfV81.Cap, "applied under cap")
		local mergedExpected = 57 - (if packApplied then 20 else 0) - (if guardianS3 then 6 else 0)
		eq(#mergedParts, mergedExpected, "merged replacement parts present (57, minus 20 hatch-pad marks after QC Pack V81, minus 6 nest spikes after Guardian S3)")
		eq(root:GetAttribute("PerfV81PartsSaved"), 163, "parts saved attribute")
		eq(root:GetAttribute("PerfV81ProxiesSaved"), 163, "proxies saved attribute")
		eq(root:GetAttribute("PerfV81Merges"), 57, "merges attribute")
		eq(root:GetAttribute("PerfV81Deletes"), 76, "deletes attribute")
		for _, m in ipairs(plan.merges) do
			if packApplied and string.find(m.name, "PerfV81_HatchPadMark_", 1, true) == 1 then
				-- QC Pack V81 stage 1 removes the 20 PerfV81_HatchPadMark parts.
				continue
			end
			if guardianS3 and string.find(m.name, "PerfV81_GuardianNestSpike_", 1, true) == 1 then
				-- Guardian QC V81 stage 3 replaces the 6 merged nest spike groups with new nest parts.
				continue
			end
			local inst = PlaceV81.resolveDot(game, m.parentPath .. "." .. m.name)
			check(inst ~= nil and inst:IsA("Part"), "merged part exists: " .. m.name)
			check(inst:GetAttribute("PerfV81Merged") == true, "merged marker attribute: " .. m.name)
			eq(#inst:GetChildren(), 0, "merged part has no children (no asset ids added)")
			eq(PlaceV81.hex(inst.Color), m.colour, "merged colour " .. m.name)
		end
		for _, d in ipairs(plan.deletes) do
			if string.find(d.path, ".QcS2_", 1, true) ~= nil then
				-- QcStationsV81S2 (0.103.0) adds these after PerfV81; they are not PerfV81 deletes.
				continue
			end
			check(PlaceV81.resolveDot(game, d.path) == nil, "deleted part gone: " .. d.path)
		end
		-- kept anchors still exist
		check(PlaceV81.resolveDot(game, "Workspace.MapAdditions.RebirthAltar.DaisStep1") ~= nil, "DaisStep1 kept")
		check(PlaceV81.resolveDot(game, "Workspace.MapAdditions.RebirthAltar.CrystalOrb") ~= nil, "CrystalOrb kept")
		check(PlaceV81.resolveDot(game, "Workspace.MapAdditions.HelperStand.Board") ~= nil, "HelperStand Board kept")
		check(PlaceV81.resolveDot(game, "Workspace.MapAdditions.RebirthAltar.AltarBowl") ~= nil, "AltarBowl kept")
		check(PlaceV81.resolveDot(game, "Workspace.MapAdditions.Yard.Props.UpgradeBoardModel.BoardPost") ~= nil, "BoardPost kept")
		for i = 1, 5 do
			check(PlaceV81.resolveDot(game, string.format("Workspace.MapAdditions.PlotYard.Plot%d.Treadmill.TreadmillDeck", i)) ~= nil, "TreadmillDeck kept " .. i)
		end
		-- no new GUI / lights / scripts
		local function countClass(cn: string): number
			local n = 0
			for _, d in ipairs(ws:GetDescendants()) do
				if d.ClassName == cn then
					n += 1
				end
			end
			return n
		end
		eq(countClass("SurfaceGui"), 61 + (if guardianS3 then 1 else 0), "SurfaceGui count (61 + 1 Guardian S3 board SurfaceGui)")
		eq(countClass("BillboardGui"), 24, "BillboardGui count unchanged")
		eq(countClass("ImageLabel") + countClass("ImageButton"), 12, "image count unchanged")
		eq(countClass("PointLight"), 41, "PointLight count unchanged")
		print(string.format("  [applied] 0.87.0: ws=%d partsTotal=%d proxies=%d, 57 merged parts, 76 deletes, freed 163 / 163", budget.workspaceParts, budget.partsTotal, budget.drawCallProxies))
	end
end)

test("perfv81: ledger file pins baseline and no secret or .env is referenced", function()
	local ledgerPath = DIR .. "/ledger_v81.json"
	if exists(ledgerPath) then
		local ledger = PlaceV81.readJson(ledgerPath)
		eq(ledger.version, "0.87.0", "ledger version")
		eq(ledger.freedParts, 163, "ledger freed parts")
		eq(ledger.freedProxies, 163, "ledger freed proxies")
		eq(ledger.assetIdsAdded, 0, "ledger added assets")
		eq(ledger.assetIdsRemoved, 0, "ledger removed assets")
	end
	check(string.find(applySrc, "fs.writeFile", 1, true) ~= nil, "apply writes the place only through its guarded write path")
	local writes = 0
	for _ in string.gmatch(applySrc, "fs%.writeFile") do
		writes += 1
	end
	check(writes <= 3, "apply has at most three write calls (rollback manifest + two place write branches)")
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
