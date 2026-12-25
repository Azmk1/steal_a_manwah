--!strict
-- check_perfv81.luau: read-only proof for the V81 headroom pass.
-- Run from the repo root (or devtools/):
--   lune run devtools/perfv81/check_perfv81.luau --baseline /tmp/place_v81_baseline.rbxl [--place /tmp/place_v81_after.rbxl]
-- Defaults: --baseline Place1.rbxl, --place Place1.rbxl (use a patched copy for the after state).
-- Proves:
--   * every remaining part keeps its position, size, colour, material, shape and transparency
--   * every deleted part was planned and is gone; every skipped/kept part is still present
--   * every merge replacement matches the union bounds of the cluster it replaced
--   * no asset id is added or removed (place properties and script sources)
--   * parts and draw-call proxies freed >= 150 each, budgets under the 3000 cap
--   * no new GUIs, lights, scripts, rigs or new materials; marker PerfV81 = 0.87.0
-- Exit code 0 = PASS, 1 = FAIL. Writes devtools/perfv81/check_report.txt only.

local fs = require("@lune/fs")
local process = require("@lune/process")

local PlaceV81 = require("./PlaceV81")
local PerfV81 = require("./PerfV81")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function pick(path: string): string
	if fs.metadata(path) then
		return path
	end
	if fs.metadata("../" .. path) then
		return "../" .. path
	end
	return path
end

local baselinePath = flag("--baseline") or pick("Place1.rbxl")
local afterPath = flag("--place") or pick("Place1.rbxl")
local outDir = pick("devtools/perfv81")
local reportPath = outDir .. "/check_report.txt"

local passed, failed = 0, 0
local lines: { string } = {}
local function check(cond: any, msg: string)
	if cond then
		passed += 1
		table.insert(lines, "PASS  " .. msg)
	else
		failed += 1
		table.insert(lines, "FAIL  " .. msg)
	end
end

local baseGame = PlaceV81.readPlace(baselinePath)
local afterGame = PlaceV81.readPlace(afterPath)
local baseCollected = PlaceV81.collect(baseGame)
local afterCollected = PlaceV81.collect(afterGame)
local refNames = PerfV81.collectReferencedNames(baseCollected.sources)
local existing: { [string]: boolean } = {}
for _, p in ipairs(baseCollected.parts) do
	existing[p.path] = true
end
local plan = PerfV81.plan(baseCollected.parts, refNames, existing)

local baseBudget = PlaceV81.budget(baseGame, PerfV81.Baseline.runtimeParts)
local afterBudget = PlaceV81.budget(afterGame, PerfV81.Baseline.runtimeParts)
local root = afterGame:GetService("Workspace"):FindFirstChild("MapAdditions")
local marker = if root ~= nil then root:GetAttribute(PerfV81.Marker) else nil

-- ===== 1. marker and baseline =====
check(marker == PerfV81.Version, string.format("marker Workspace.MapAdditions.%s = %s (got %s)", PerfV81.Marker, PerfV81.Version, tostring(marker)))
check(baseBudget.workspaceParts == PerfV81.Baseline.workspaceParts, string.format("baseline workspace parts %d (expected %d)", baseBudget.workspaceParts, PerfV81.Baseline.workspaceParts))
check(plan.stats.partsSaved >= PerfV81.TargetParts, string.format("plan frees %d parts (target %d)", plan.stats.partsSaved, PerfV81.TargetParts))
check(plan.stats.proxiesSaved >= PerfV81.TargetProxies, string.format("plan frees %d proxies (target %d)", plan.stats.proxiesSaved, PerfV81.TargetProxies))

-- ===== 2. index after parts =====
local afterByKey: { [string]: any } = {}
for _, p in ipairs(afterCollected.parts) do
	afterByKey[p.key] = p
end
local baseByKey: { [string]: any } = {}
for _, p in ipairs(baseCollected.parts) do
	baseByKey[p.key] = p
end

-- planned removed keys (merge members + deletes) and added merged names
local removedKeys: { [string]: boolean } = {}
for _, m in ipairs(plan.merges) do
	for _, k in ipairs(m.memberKeys) do
		removedKeys[k] = true
	end
end
for _, d in ipairs(plan.deletes) do
	removedKeys[d.key] = true
end
local skippedKeys: { [string]: boolean } = {}
for _, s in ipairs(plan.skipped) do
	-- skipped records carry a path; match every occurrence of that path
	for _, p in ipairs(baseCollected.parts) do
		if p.path == s.path then
			skippedKeys[p.key] = true
		end
	end
end

-- ===== 3. nothing moved: every remaining original part keeps position, size, colour =====
local remaining, moved, missing = 0, 0, 0
local movedSamples: { string } = {}
for _, b in ipairs(baseCollected.parts) do
	if removedKeys[b.key] then
		continue
	end
	local a = afterByKey[b.key]
	if a == nil then
		-- key can shift when a same-named sibling was removed; fall back to an unmatched same-path part
		missing += 1
		if #movedSamples < 5 then
			table.insert(movedSamples, "missing " .. b.key)
		end
		continue
	end
	remaining += 1
	if PerfV81.partFingerprint(a) ~= PerfV81.partFingerprint(b) then
		moved += 1
		if #movedSamples < 5 then
			table.insert(movedSamples, "moved " .. b.key)
		end
	end
end
check(moved == 0 and missing == 0, string.format("every remaining part keeps position, size, colour, material, shape and transparency (%d parts checked, %d moved, %d missing)", remaining, moved, missing))
if movedSamples and #movedSamples > 0 then
	for _, s in ipairs(movedSamples) do
		table.insert(lines, "      " .. s)
	end
end

-- ===== 4. all planned removals gone, all skipped/kept parts still present =====
local goneOk, stillThere = 0, 0
for _, m in ipairs(plan.merges) do
	for _, k in ipairs(m.memberKeys) do
		if afterByKey[k] == nil then
			goneOk += 1
		else
			stillThere += 1
		end
	end
end
local delGone = 0
for _, d in ipairs(plan.deletes) do
	if afterByKey[d.key] == nil then
		delGone += 1
	end
end
check(goneOk == plan.stats.mergedAway and stillThere == 0, string.format("all %d merged-away parts are gone", plan.stats.mergedAway))
check(delGone == plan.stats.deletes, string.format("all %d planned runtime-replaced deleted parts are gone", plan.stats.deletes))
local skippedPresent, skippedMissing = 0, 0
for key in pairs(skippedKeys) do
	if afterByKey[key] ~= nil then
		skippedPresent += 1
	else
		skippedMissing += 1
	end
end
check(skippedMissing == 0, string.format("every skipped/kept part is still present (%d present, %d missing)", skippedPresent, skippedMissing))

-- ===== 5. merge replacements match cluster union bounds and style =====
local newKeys: { [string]: any } = {}
local baseKeySet: { [string]: boolean } = {}
for key in pairs(baseByKey) do
	baseKeySet[key] = true
end
for _, a in ipairs(afterCollected.parts) do
	if not baseKeySet[a.key] then
		newKeys[a.key] = a
	end
end
check((function()
	local n = 0
	for _ in pairs(newKeys) do
		n += 1
	end
	return n == plan.stats.mergedAdded
end)(), string.format("exactly %d new parts added (one per cluster)", plan.stats.mergedAdded))

local mergeOk, mergeBad = 0, 0
local newNamesUsed: { [string]: boolean } = {}
for _, m in ipairs(plan.merges) do
	local newKey = m.parentPath .. "." .. m.name .. "#1"
	local a = afterByKey[newKey]
	if a == nil then
		mergeBad += 1
		table.insert(lines, "      missing merged part " .. newKey)
		continue
	end
	newNamesUsed[newKey] = true
	local b = m.bounds
	local ok = (a.attributes or {}).PerfV81Merged == true
		and math.abs(a.x - b.x) < 0.01 and math.abs(a.y - b.y) < 0.01 and math.abs(a.z - b.z) < 0.01
		and math.abs(a.sx - b.sx) < 0.01 and math.abs(a.sy - b.sy) < 0.01 and math.abs(a.sz - b.sz) < 0.01
		and a.colour == m.colour and a.material == m.material and a.shape == m.shape
		and math.abs(a.transparency - m.transparency) < 0.001
		and a.collide == m.collide and a.touch == m.touch and a.query == m.query and a.shadow == m.shadow
	if ok then
		mergeOk += 1
	else
		mergeBad += 1
		table.insert(lines, "      bad merged part " .. newKey)
	end
end
check(mergeBad == 0 and mergeOk == plan.stats.mergedAdded, string.format("all %d merge replacements match their cluster union bounds and style", mergeOk))
local extraNew = 0
for key in pairs(newKeys) do
	if not newNamesUsed[key] then
		extraNew += 1
	end
end
check(extraNew == 0, "no unexpected new parts")

-- ===== 6. asset ids unchanged =====
local baseAssets = PlaceV81.assetIds(baseGame)
local afterAssets = PlaceV81.assetIds(afterGame)
local addedIds, removedIds, idDiff = PlaceV81.assetDelta(baseAssets, afterAssets)
check(addedIds == 0 and removedIds == 0, string.format("no asset id added or removed (%d added, %d removed)", addedIds, removedIds))
for _, d in ipairs(idDiff) do
	table.insert(lines, "      asset diff " .. d)
end

-- ===== 7. counts and budgets =====
local freedParts = baseBudget.workspaceParts - afterBudget.workspaceParts
local freedProxies = baseBudget.drawCallProxies - afterBudget.drawCallProxies
check(freedParts == plan.stats.partsSaved and freedParts >= PerfV81.TargetParts, string.format("parts freed %d (plan %d, target %d)", freedParts, plan.stats.partsSaved, PerfV81.TargetParts))
check(freedProxies == plan.stats.proxiesSaved and freedProxies >= PerfV81.TargetProxies, string.format("draw-call proxies freed %d (plan %d, target %d)", freedProxies, plan.stats.proxiesSaved, PerfV81.TargetProxies))
check(afterBudget.workspaceParts == PerfV81.Baseline.workspaceParts - plan.stats.partsSaved, string.format("workspace parts %d -> %d", baseBudget.workspaceParts, afterBudget.workspaceParts))
check(afterBudget.partsTotal == baseBudget.partsTotal - plan.stats.partsSaved, string.format("parts total %d -> %d (cap %d)", baseBudget.partsTotal, afterBudget.partsTotal, PerfV81.Cap))
check(afterBudget.drawCallProxies == baseBudget.drawCallProxies - plan.stats.proxiesSaved, string.format("draw-call proxies %d -> %d (cap %d)", baseBudget.drawCallProxies, afterBudget.drawCallProxies, PerfV81.Cap))
check(afterBudget.partsTotal <= PerfV81.Cap and afterBudget.drawCallProxies <= PerfV81.Cap, "after budgets are under the 3000 cap")

-- ===== 8. locked rules / no new functional instances =====
local function countClass(g: any, names: { [string]: boolean }): number
	local n = 0
	for _, d in ipairs(g:GetDescendants()) do
		if names[d.ClassName] then
			n += 1
		end
	end
	return n
end
local function allClass(g: any): { [string]: number }
	local out: { [string]: number } = {}
	for _, d in ipairs(g:GetDescendants()) do
		local key = d:IsA("LuaSourceContainer") and "LuaSourceContainer" or d.ClassName
		out[key] = (out[key] or 0) + 1
	end
	return out
end
local baseClasses = allClass(baseGame)
local afterClasses = allClass(afterGame)
local allowed = { Part = true, LuaSourceContainer = false, Folder = false, Model = false } -- set below
allowed = { Part = true }
local expectedRemoved = { Part = plan.stats.mergedAway + plan.stats.deletes, LuaSourceContainer = 0, Folder = 0, Model = 0, SpawnLocation = 0 }
local classOk = true
for cls, n in pairs(afterClasses) do
	local b = baseClasses[cls] or 0
	if allowed[cls] then
		-- BaseParts: merged away and deleted, plus one new Part per cluster
		if cls == "Part" then
			if n ~= b - plan.stats.mergedAway - plan.stats.deletes + plan.stats.mergedAdded then
				classOk = false
				table.insert(lines, string.format("      class %s count %d, expected %d", cls, n, b - plan.stats.mergedAway - plan.stats.deletes + plan.stats.mergedAdded))
			end
		end
	elseif n ~= b then
		classOk = false
		table.insert(lines, string.format("      class %s count %d, expected %d (unchanged)", cls, n, b))
	end
end
for cls, n in pairs(baseClasses) do
	if afterClasses[cls] == nil and n ~= 0 then
		classOk = false
		table.insert(lines, "      class removed " .. cls)
	end
end
check(classOk, "no new GUIs, lights, scripts, rigs or other instances; only Parts changed")
check(countClass(afterGame, { Humanoid = true, Animator = true }) == countClass(baseGame, { Humanoid = true, Animator = true }), "R15 rigs unchanged (Humanoid/Animator counts identical)")
local baseMats: { [string]: number } = {}
local afterMats: { [string]: number } = {}
for _, p in ipairs(baseCollected.parts) do
	baseMats[p.material] = (baseMats[p.material] or 0) + 1
end
for _, p in ipairs(afterCollected.parts) do
	afterMats[p.material] = (afterMats[p.material] or 0) + 1
end
local materialOk = true
for mat in pairs(afterMats) do
	if baseMats[mat] == nil then
		materialOk = false
		table.insert(lines, "      new material " .. mat)
	end
end
check(materialOk, "no new material type used")
-- reference rule: no part a script names by string was removed
local refRemoved = 0
for _, b in ipairs(baseCollected.parts) do
	if removedKeys[b.key] and refNames[b.name] then
		refRemoved += 1
		table.insert(lines, "      removed referenced part " .. b.path)
	end
end
check(refRemoved == 0, "no part named in a script was merged or deleted")

-- ===== 9. rollback manifest presence =====
local rbPath = flag("--rollback-file")
if rbPath == nil then
	for _, cand in ipairs({ "devtools/perfv81/rollback_v81.json", "../devtools/perfv81/rollback_v81.json" }) do
		if fs.metadata(cand) then
			rbPath = cand
			break
		end
	end
end
if rbPath ~= nil and fs.metadata(rbPath) then
	local ok, rbOrErr = pcall(function()
		return PlaceV81.readJson(rbPath)
	end)
	if ok and type(rbOrErr) == "table" then
		local rb: any = rbOrErr
		check(#rb.merges == plan.stats.clusters and #rb.deletes == plan.stats.deletes, string.format("rollback manifest matches the plan (%d clusters, %d deletes)", #rb.merges, #rb.deletes))
	else
		table.insert(lines, "INFO  rollback manifest not read (expected for a /tmp apply copy): " .. tostring(rbPath))
	end
end

table.insert(lines, "")
table.insert(lines, string.format("CHECK: %d passed, %d failed, %d total", passed, failed, passed + failed))
table.insert(lines, string.format("SUMMARY: parts %d -> %d (-%d), partsTotal %d -> %d, drawCallProxies %d -> %d (-%d), asset ids %d before / %d after", baseBudget.workspaceParts, afterBudget.workspaceParts, freedParts, baseBudget.partsTotal, afterBudget.partsTotal, baseBudget.drawCallProxies, afterBudget.drawCallProxies, freedProxies, (function()
	local n = 0
	for _ in pairs(baseAssets) do
		n += 1
	end
	return n
end)(), (function()
	local n = 0
	for _ in pairs(afterAssets) do
		n += 1
	end
	return n
end)()))
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
for _, line in ipairs(lines) do
	print(line)
end
if failed > 0 then
	process.exit(1)
end
process.exit(0)
