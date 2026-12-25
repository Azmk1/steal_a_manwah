--!strict
-- audit_parts.luau: READ-ONLY performance headroom audit for Steal a Manhwa Pack 0.83.0 (Roblox v78).
-- Run from the repo root (or devtools/):
--   lune run devtools/perfv81/audit_parts.luau [place] [out dir]
-- Reads Place1.rbxl only. Writes nothing to the place.
-- Outputs:
--   devtools/perfv81/audit_parts.txt   every BasePart sorted by draw-call cost, with merge/delete/invisible flags
--   devtools/perfv81/audit_report.txt  summary: biggest 40, merge proposals, delete proposals, invisible parts, skips
-- Draw-call cost of one part (same accounting as devtools/perfv67/measure_v67.luau):
--   +1 when Transparency < 1 (one visible part proxy)
--   +1 per enabled SurfaceGui or BillboardGui on the part, +1 per ImageLabel/ImageButton inside those GUIs.

local process = require("@lune/process")
local fs = require("@lune/fs")

local placePath = process.args[1] or "Place1.rbxl"
local outDir = process.args[2] or "devtools/perfv81"
if not fs.metadata(placePath) then
	if fs.metadata("../Place1.rbxl") then
		placePath = "../Place1.rbxl"
	end
end
if not fs.metadata(outDir) then
	if fs.metadata("../devtools/perfv81") then
		outDir = "../devtools/perfv81"
	end
end

local PlaceV81 = require("./PlaceV81")
local PerfV81 = require("./PerfV81")

local game = PlaceV81.readPlace(placePath)
local collected = PlaceV81.collect(game)
local parts = collected.parts
local refNames = PerfV81.collectReferencedNames(collected.sources)
local budget = PlaceV81.budget(game, PerfV81.Baseline.runtimeParts)

local existing: { [string]: boolean } = {}
for _, p in ipairs(parts) do
	existing[p.path] = true
end
local plan = PerfV81.plan(parts, refNames, existing)

local mergeByPath: { [string]: string } = {}
for _, m in ipairs(plan.merges) do
	for _, key in ipairs(m.memberKeys) do
		mergeByPath[key] = m.rule
	end
end
local deleteByKey: { [string]: string } = {}
for _, d in ipairs(plan.deletes) do
	deleteByKey[d.key or (d.path .. "#1")] = d.runtimeReplacedBy
end
local keepRuntimeByKey: { [string]: boolean } = {}
for _, rule in ipairs(PerfV81.DeleteRules) do
	for _, p in ipairs(parts) do
		local parentOk = (rule.parent ~= nil and p.parentPath == rule.parent) or (rule.parentPattern ~= nil and string.match(p.parentPath, rule.parentPattern) ~= nil)
		if parentOk then
			keepRuntimeByKey[p.key] = true
		end
	end
end
for _, skipRule in ipairs(PerfV81.SkippedRuntimeModels) do
	for _, p in ipairs(parts) do
		if string.match(p.parentPath, skipRule.parentPattern) ~= nil then
			keepRuntimeByKey[p.key] = true
		end
	end
end

local costOf: { [string]: number } = {}
for _, p in ipairs(parts) do
	costOf[p.key] = PerfV81.drawCallCost(p)
end
table.sort(parts, function(a, b)
	local ca, cb = costOf[a.key], costOf[b.key]
	if ca == cb then
		return a.key < b.key
	end
	return ca > cb
end)

local function flagsOf(p: any): string
	local flags: { string } = {}
	if p.transparency >= 1 then
		table.insert(flags, "INVISIBLE")
	end
	if keepRuntimeByKey[p.key] then
		table.insert(flags, "RUNTIME-REPLACED")
	end
	if mergeByPath[p.key] ~= nil then
		table.insert(flags, "MERGE:" .. mergeByPath[p.key])
	end
	if deleteByKey[p.key] ~= nil then
		table.insert(flags, "DELETE")
	end
	if refNames[p.name] then
		table.insert(flags, "NAME-REF")
	end
	if #p.children > 0 then
		table.insert(flags, "KIDS=" .. table.concat(p.children, ","))
	end
	return table.concat(flags, " ")
end

local lines: { string } = {}
table.insert(lines, "# V81 performance headroom audit — every BasePart in Place1.rbxl sorted by draw-call cost")
table.insert(
	lines,
	string.format(
		"# place: %s  parts=%d  visible=%d  gui proxies=%d (SurfaceGui %d, BillboardGui %d, images %d)  runtime=%d  partsTotal=%d  drawCallProxies=%d",
		placePath,
		budget.workspaceParts,
		budget.visibleParts,
		budget.surfaceGui + budget.billboardGui + budget.images,
		budget.surfaceGui,
		budget.billboardGui,
		budget.images,
		budget.runtimeParts,
		budget.partsTotal,
		budget.drawCallProxies
	)
)
table.insert(lines, "# cost = (Transparency < 1 ? 1 : 0) + enabled SurfaceGui/BillboardGui on the part + ImageLabel/ImageButton inside them")
table.insert(lines, string.format("%5s %4s %4s  %-58s %-8s %-12s %-22s %-10s %-8s %s", "COST", "VIS", "GUI", "PATH", "SHAPE", "MATERIAL", "SIZE", "COLOUR", "TR", "FLAGS"))
for _, p in ipairs(parts) do
	local vis = if p.transparency < 1 then 1 else 0
	table.insert(
		lines,
		string.format(
			"%5d %4d %4d  %-58s %-8s %-12s %-22s %-10s %-8.3f %s",
			costOf[p.key],
			vis,
			p.guiCost or 0,
			p.path,
			p.shape,
			p.material,
			string.format("%.2f,%.2f,%.2f", p.sx, p.sy, p.sz),
			p.colour,
			p.transparency,
			flagsOf(p)
		)
	)
end
fs.writeFile(outDir .. "/audit_parts.txt", table.concat(lines, "\n") .. "\n")

-- ===== report =====
local report: { string } = {}
local function out(s: string)
	table.insert(report, s)
end
out("V81 PERFORMANCE HEADROOM AUDIT (read-only)")
out(string.format("place: %s   parts=%d   visible=%d   partsTotal=%d   drawCallProxies=%d   cap=%d", placePath, budget.workspaceParts, budget.visibleParts, budget.partsTotal, budget.drawCallProxies, PerfV81.Cap))
out(string.format("headroom now: parts %d, draw-call proxies %d", PerfV81.Cap - budget.partsTotal, PerfV81.Cap - budget.drawCallProxies))
out("")
out("== BIGGEST 40 (by draw-call cost) ==")
for i = 1, math.min(40, #parts) do
	local p = parts[i]
	local vis = if p.transparency < 1 then 1 else 0
	out(string.format("%2d. cost=%d vis=%d gui=%d %s  (%s %s %s, tr=%.2f)%s", i, costOf[p.key], vis, p.guiCost or 0, p.path, p.shape, p.material, p.colour, p.transparency, if refNames[p.name] then " NAME-REF" else ""))
end
out("")
out(string.format("== COST DISTRIBUTION ==  total parts=%d  at cost>=1=%d  at cost 0 (invisible base)=%d  gui-bearing parts=%d", #parts, (function()
	local n = 0
	for _, p in ipairs(parts) do
		if costOf[p.key] >= 1 then
			n += 1
		end
	end
	return n
end)(), (function()
	local n = 0
	for _, p in ipairs(parts) do
		if costOf[p.key] == 0 then
			n += 1
		end
	end
	return n
end)(), (function()
	local n = 0
	for _, p in ipairs(parts) do
		if (p.guiCost or 0) > 0 then
			n += 1
		end
	end
	return n
end)()))
out("")
out("== INVISIBLE FROM EVERY PLAYER ANGLE ==")
out("A. Transparency >= 1 (invisible base). 95 parts; many carry a Texture, SurfaceGui, BillboardGui, PointLight or anchor role, so most stay.")
local invCount = 0
for _, p in ipairs(parts) do
	if p.transparency >= 1 then
		invCount += 1
	end
end
out(string.format("   count=%d", invCount))
out("B. Buried inside another opaque part (surface sample coverage): 2 parts — Yard.Paths.SpawnPlazaBorder_N (inside ServicePlazaBorder_N) and ZoneDressV80.Zone_p5.TomeStack (inside RunWall_9). Both stay: tiny saving, and ZoneDressV80 tests pin TomeStack.")
out("C. Runtime-replaced fallback models (PropServer destroys the model at server start, so a joining player never sees these parts):")
for _, rule in ipairs(PerfV81.DeleteRules) do
	local n = 0
	for _, p in ipairs(parts) do
		local parentOk = (rule.parent ~= nil and p.parentPath == rule.parent) or (rule.parentPattern ~= nil and string.match(p.parentPath, rule.parentPattern) ~= nil)
		if parentOk then
			n += 1
		end
	end
	local del = 0
	for _, d in ipairs(plan.deletes) do
		if d.rule == rule.key then
			del += 1
		end
	end
	out(string.format("   %-13s parts in place=%3d  delete=%3d  keep=%3d  [%s]", rule.key, n, del, n - del, rule.runtimeReplacedBy))
end
out("")
out(string.format("== STAGE 1 MERGE PROPOSALS (%d clusters, %d parts removed, %d replacements, %d parts/proxies saved) ==", plan.stats.clusters, plan.stats.mergedAway, plan.stats.mergedAdded, plan.stats.partsSavedStage1))
for _, m in ipairs(plan.merges) do
	local b = m.bounds
	out(string.format("  [%s] %s <- %s  => %s  centre=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) %s %s %s tr=%.2f", m.rule, m.parentPath, table.concat(m.names, "+"), m.mergedName, b.x, b.y, b.z, b.sx, b.sy, b.sz, m.shape, m.material, m.colour, m.transparency))
end
out("")
out(string.format("== STAGE 2 DELETE PROPOSALS (%d parts, %d proxies) ==", plan.stats.partsSavedStage2, plan.stats.proxiesSavedStage2))
for _, d in ipairs(plan.deletes) do
	out(string.format("  [%s] %s  (never seen; %s)", d.rule, d.path, d.runtimeReplacedBy))
end
out("")
out(string.format("== SKIPPED (name reference / child / anchor rule): %d records ==", #plan.skipped))
local reasonCounts: { [string]: number } = {}
for _, s in ipairs(plan.skipped) do
	reasonCounts[s.reason] = (reasonCounts[s.reason] or 0) + 1
end
local reasons: { string } = {}
for r in pairs(reasonCounts) do
	table.insert(reasons, r)
end
table.sort(reasons)
for _, r in ipairs(reasons) do
	out(string.format("  %4d  %s", reasonCounts[r], r))
end
out("  (every skipped record is listed in audit_parts.txt with its flag)")
out("")
out(string.format("== PROJECTION == parts total %d -> %d (cap %d, margin %d), draw-call proxies %d -> %d (cap %d, margin %d); freed %d parts / %d proxies (target %d / %d)", budget.partsTotal, budget.partsTotal - plan.stats.partsSaved, PerfV81.Cap, PerfV81.Cap - (budget.partsTotal - plan.stats.partsSaved), budget.drawCallProxies, budget.drawCallProxies - plan.stats.proxiesSaved, PerfV81.Cap, PerfV81.Cap - (budget.drawCallProxies - plan.stats.proxiesSaved), plan.stats.partsSaved, plan.stats.proxiesSaved, PerfV81.TargetParts, PerfV81.TargetProxies))

fs.writeFile(outDir .. "/audit_report.txt", table.concat(report, "\n") .. "\n")
print("== BIGGEST 40 (by draw-call cost) ==")
for i = 1, math.min(40, #parts) do
	local p = parts[i]
	print(string.format("%2d. cost=%d gui=%d %s", i, costOf[p.key], p.guiCost or 0, p.path))
end
print(string.format("AUDIT: %d parts, %d visible, partsTotal=%d, drawCallProxies=%d", budget.workspaceParts, budget.visibleParts, budget.partsTotal, budget.drawCallProxies))
print(string.format("PLAN: %d merge clusters (%d saved), %d deletes (%d saved) -> freed %d parts / %d proxies (target %d/%d)", plan.stats.clusters, plan.stats.partsSavedStage1, plan.stats.partsSavedStage2, plan.stats.partsSavedStage2, plan.stats.partsSaved, plan.stats.proxiesSaved, PerfV81.TargetParts, PerfV81.TargetProxies))
print(string.format("wrote %s/audit_parts.txt (%d rows) and %s/audit_report.txt", outDir, #lines - 3, outDir))
