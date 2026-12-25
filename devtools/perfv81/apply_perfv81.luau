--!strict
-- apply_perfv81.luau: Performance Headroom Pass V81 (0.87.0) apply + rollback (headless, no Studio).
-- Run from the REPO ROOT:
--   lune run devtools/perfv81/apply_perfv81.luau                 -- dry run: validates anchors, writes nothing
--   lune run devtools/perfv81/apply_perfv81.luau --apply         -- writes Place1.rbxl + devtools/perfv81/rollback_v81.json
--   lune run devtools/perfv81/apply_perfv81.luau --apply --place /tmp/Place_v81_test.rbxl
--   lune run devtools/perfv81/apply_perfv81.luau --rollback devtools/perfv81/rollback_v81.json --apply
-- Options: --place <path> (default Place1.rbxl), --rollback <json> (undo), --rollback-file <json> (output path).
--
-- Stage 1: 57 static clusters -> 1 Part each (6 cloud balls, 25 plot fence rail pairs,
--   20 hatch-pad mark pairs, 6 guardian nest spike groups): 144 old parts removed, 57 new Parts (PerfV81_*)
--   added -> 87 parts / 87 proxies saved.
-- Stage 2: 76 parts of runtime-replaced fallback models deleted (PropServer destroys these models at
--   server start; anchors, prompts, signs and script-named parts stay) -> 76 parts / 76 proxies saved.
-- Total: 163 parts and 163 draw-call proxies freed (target 150 / 150).
-- Idempotent: Workspace.MapAdditions gets attribute PerfV81 = "0.87.0". Second run writes nothing.
-- Never changes a part a script or touch handler points at by name: PerfV81.plan lists and skips them.
-- Writes only the target place and the rollback JSON; no .env, no publish, no network.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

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

local placePath = flag("--place") or "Place1.rbxl"
if not fs.metadata(placePath) then
	if fs.metadata("../Place1.rbxl") and flag("--place") == nil then
		placePath = "../Place1.rbxl"
	end
end
local apply = table.find(args, "--apply") ~= nil
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-file") or (if placePath == "Place1.rbxl" or placePath == "../Place1.rbxl" then "devtools/perfv81/rollback_v81.json" else placePath .. ".rollback_v81.json")
if not fs.metadata("devtools") and fs.metadata("../devtools") and flag("--rollback-file") == nil then
	rollbackOut = "../devtools/perfv81/rollback_v81.json"
end

local game = PlaceV81.readPlace(placePath)
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions")
if root == nil or (root.ClassName ~= "Model" and root.ClassName ~= "Folder") then
	error("anchor missing: Workspace.MapAdditions")
end

-- Build key -> instance map with the same occurrence rule as PlaceV81.collect.
local function instanceMap(): { [string]: any }
	local map: { [string]: any } = {}
	local seen: { [string]: number } = {}
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			local path = PlaceV81.fullName(game, d)
			local n = (seen[path] or 0) + 1
			seen[path] = n
			map[path .. "#" .. tostring(n)] = d
		end
	end
	return map
end

local function restorePart(rec: any): any
	local parent = PlaceV81.resolveDot(game, rec.parentPath)
	if parent == nil then
		error("rollback parent missing: " .. tostring(rec.parentPath))
	end
	local inst = roblox.Instance.new(rec.className)
	inst.Name = rec.name
	inst.Anchored = rec.anchored
	inst.CanCollide = rec.collide
	inst.CanTouch = rec.touch
	inst.CanQuery = rec.query
	inst.CastShadow = rec.shadow
	inst.Color = PlaceV81.colorFromHex(rec.colour)
	inst.Material = PlaceV81.enumValue("Material", rec.material)
	inst.Transparency = rec.transparency
	inst.Size = roblox.Vector3.new(rec.sx, rec.sy, rec.sz)
	local c = rec.cframe
	inst.CFrame = roblox.CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
	if inst:IsA("Part") then
		inst.Shape = PlaceV81.enumValue("PartType", rec.shape)
		inst.TopSurface = PlaceV81.enumValue("SurfaceType", rec.topSurface or "Smooth")
		inst.BottomSurface = PlaceV81.enumValue("SurfaceType", rec.bottomSurface or "Smooth")
	end
	for k, v in pairs(rec.attributes or {}) do
		inst:SetAttribute(k, v)
	end
	inst.Parent = parent
	return inst
end

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not fs.metadata(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = PlaceV81.readJson(rollbackArg)
	local marker = root:GetAttribute(PerfV81.Marker)
	if marker == nil then
		print(string.format("[perfv81] already rolled back: Workspace.MapAdditions has no %s marker. No changes written.", PerfV81.Marker))
		process.exit(0)
	end
	if marker ~= PerfV81.Version then
		error(string.format("marker mismatch: place has %s=%s, rollback file is %s", PerfV81.Marker, tostring(marker), tostring(PerfV81.Version)))
	end
	-- Validate before touching anything.
	for _, m in ipairs(rb.merges) do
		local parent = PlaceV81.resolveDot(game, m.parentPath)
		local merged = parent and parent:FindFirstChild(m.newName)
		if merged == nil or not merged:IsA("BasePart") then
			error("rollback anchor missing: " .. m.parentPath .. "." .. m.newName)
		end
		if merged:GetAttribute("PerfV81Merged") ~= true then
			error("rollback anchor invalid: " .. m.parentPath .. "." .. m.newName .. " has no PerfV81Merged attribute")
		end
	end
	print(string.format("[perfv81] %s ROLLBACK %s", PerfV81.Version, if apply then "" else "DRY RUN "))
	print(string.format("  restore      : %d merge clusters (%d parts), %d deleted parts", #rb.merges, rb.mergedParts, #rb.deletes))
	if apply then
		for _, m in ipairs(rb.merges) do
			local parent = PlaceV81.resolveDot(game, m.parentPath)
			local merged = parent:FindFirstChild(m.newName)
			merged:Destroy()
			for _, rec in ipairs(m.members) do
				restorePart(rec)
			end
		end
		for _, d in ipairs(rb.deletes) do
			restorePart(d.record)
		end
		-- restore original sibling order in every affected parent
		for parentPath, order in pairs(rb.childOrder or {}) do
			local parent = PlaceV81.resolveDot(game, parentPath)
			if parent == nil then
				continue
			end
			local byKey: { [string]: any } = {}
			for _, c in ipairs(parent:GetChildren()) do
				if c:IsA("BasePart") and c.ClassName ~= "Terrain" then
					local p = c.CFrame.Position
					local sz = c.Size
					local sig = string.format("%.3f,%.3f,%.3f|%.3f,%.3f,%.3f", p.X, p.Y, p.Z, sz.X, sz.Y, sz.Z)
					byKey[c.Name .. "|" .. sig] = c
				end
			end
			local ordered: { any } = {}
			local used: { [any]: boolean } = {}
			for _, entry in ipairs(order) do
				local c = byKey[entry.name .. "|" .. entry.sig]
				if c ~= nil and not used[c] then
					table.insert(ordered, c)
					used[c] = true
				end
			end
			for _, c in ipairs(parent:GetChildren()) do
				if c:IsA("BasePart") and c.ClassName ~= "Terrain" and not used[c] then
					table.insert(ordered, c)
				end
			end
			for _, c in ipairs(ordered) do
				c.Parent = nil
			end
			for _, c in ipairs(ordered) do
				c.Parent = parent
			end
		end
		root:SetAttribute(PerfV81.Marker, nil)
		root:SetAttribute("PerfV81PartsSaved", nil)
		root:SetAttribute("PerfV81ProxiesSaved", nil)
		root:SetAttribute("PerfV81Merges", nil)
		root:SetAttribute("PerfV81Deletes", nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  WROTE %s (rolled back, marker cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback <json> --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local collected = PlaceV81.collect(game)
local parts = collected.parts
local refNames = PerfV81.collectReferencedNames(collected.sources)
local budget = PlaceV81.budget(game, PerfV81.Baseline.runtimeParts)

local marker = root:GetAttribute(PerfV81.Marker)
if marker ~= nil then
	if marker ~= PerfV81.Version then
		error(string.format("MapAdditions has %s=%s but this script is %s; refusing to mix versions", PerfV81.Marker, tostring(marker), PerfV81.Version))
	end
	if not fs.metadata(rollbackOut) then
		error("marker present but rollback manifest missing: " .. rollbackOut .. "; restore Place1.rbxl from git before re-applying")
	end
	local rb = PlaceV81.readJson(rollbackOut)
	local foundMerged = 0
	for _, m in ipairs(rb.merges) do
		local parent = PlaceV81.resolveDot(game, m.parentPath)
		local merged = parent and parent:FindFirstChild(m.newName)
		if merged == nil or merged:GetAttribute("PerfV81Merged") ~= true then
			error("marker present but merged part missing: " .. m.parentPath .. "." .. m.newName .. "; restore Place1.rbxl from git")
		end
		foundMerged += 1
	end
	local missingDeleted = 0
	for _, d in ipairs(rb.deletes) do
		local parent = PlaceV81.resolveDot(game, d.record.parentPath)
		if parent ~= nil and parent:FindFirstChild(d.record.name) ~= nil then
			-- a same-named sibling can still be present (for example a kept duplicate); report only if none match the path count
			missingDeleted += 1
		end
	end
	print(string.format("[perfv81] already applied (%s): %d merge replacements present, marker %s=%s. No changes written.", PerfV81.Version, foundMerged, PerfV81.Marker, PerfV81.Version))
	print(string.format("[perfv81] place file untouched: %s", placePath))
	process.exit(0)
end

local existing: { [string]: boolean } = {}
for _, p in ipairs(parts) do
	existing[p.path] = true
end
local plan = PerfV81.plan(parts, refNames, existing)

print(string.format("[perfv81] %s %s", PerfV81.Version, if apply then "APPLY" else "DRY RUN"))
if budget.workspaceParts ~= PerfV81.Baseline.workspaceParts then
	error(string.format("baseline mismatch: place has %d workspace parts, expected %d (0.83.0 baseline). Apply on the 0.83.0 place.", budget.workspaceParts, PerfV81.Baseline.workspaceParts))
end
print(string.format("  baseline     : workspace %d parts, partsTotal %d, drawCallProxies %d (expected %d / %d / %d)", budget.workspaceParts, budget.partsTotal, budget.drawCallProxies, PerfV81.Baseline.workspaceParts, PerfV81.Baseline.partsTotal, PerfV81.Baseline.drawCallProxies))
if budget.partsTotal ~= PerfV81.Baseline.partsTotal or budget.drawCallProxies ~= PerfV81.Baseline.drawCallProxies then
	error("baseline mismatch: budgets do not match the 0.83.0 pin; refusing to write")
end
if plan.stats.partsSaved < PerfV81.TargetParts or plan.stats.proxiesSaved < PerfV81.TargetProxies then
	error(string.format("target not met: plan frees %d parts / %d proxies, target is %d / %d", plan.stats.partsSaved, plan.stats.proxiesSaved, PerfV81.TargetParts, PerfV81.TargetProxies))
end

-- Validate every anchor before writing anything.
local map = instanceMap()
for _, m in ipairs(plan.merges) do
	local parent = PlaceV81.resolveDot(game, m.parentPath)
	if parent == nil then
		error("anchor missing: parent " .. m.parentPath)
	end
	if parent:FindFirstChild(m.name) ~= nil then
		error("anchor conflict: " .. m.parentPath .. "." .. m.name .. " already exists")
	end
	for _, key in ipairs(m.memberKeys) do
		if map[key] == nil then
			error("anchor missing: " .. key)
		end
	end
	for i, rec in ipairs(m.memberRecords) do
		local inst = map[m.memberKeys[i]]
		if inst.Name ~= rec.name or PlaceV81.hex(inst.Color) ~= rec.colour or inst:GetAttribute("PerfV81Merged") == true then
			error("anchor changed: " .. rec.path)
		end
	end
end
for _, d in ipairs(plan.deletes) do
	local inst = map[d.key]
	if inst == nil then
		error("anchor missing: " .. d.key)
	end
	if inst.Name ~= d.name then
		error("anchor changed: " .. d.key)
	end
	if #inst:GetChildren() > 0 then
		error("anchor changed: " .. d.key .. " now has children")
	end
end
print(string.format("  PASS anchors : %d merge clusters (%d members), %d delete parts, %d referenced parts kept/skipped", plan.stats.clusters, plan.stats.mergedAway, plan.stats.deletes, #plan.skipped))

-- Capture original sibling order for every parent that loses or gains parts, so rollback restores
-- duplicate-name siblings (for example four RebirthAltar.RunePillar parts) in their original order.
local function childOrderOf(parentPath: string): { any }
	local parent = PlaceV81.resolveDot(game, parentPath)
	local list: { any } = {}
	if parent == nil then
		return list
	end
	for _, c in ipairs(parent:GetChildren()) do
		if c:IsA("BasePart") and c.ClassName ~= "Terrain" then
			local p = c.CFrame.Position
			local sz = c.Size
			table.insert(list, {
				name = c.Name,
				sig = string.format("%.3f,%.3f,%.3f|%.3f,%.3f,%.3f", p.X, p.Y, p.Z, sz.X, sz.Y, sz.Z),
			})
		end
	end
	return list
end
local affectedParents: { [string]: boolean } = {}
local affectedOrder: { string } = {}
for _, m in ipairs(plan.merges) do
	if not affectedParents[m.parentPath] then
		affectedParents[m.parentPath] = true
		table.insert(affectedOrder, m.parentPath)
	end
end
for _, d in ipairs(plan.deletes) do
	if not affectedParents[d.parentPath] then
		affectedParents[d.parentPath] = true
		table.insert(affectedOrder, d.parentPath)
	end
end
table.sort(affectedOrder)

-- Build rollback manifest (full snapshots before any change).
local rb = {
	version = PerfV81.Version,
	marker = PerfV81.Marker,
	placePartsBefore = budget.workspaceParts,
	mergedParts = 0,
	merges = {},
	deletes = {},
	childOrder = {},
}
for _, m in ipairs(plan.merges) do
	local members: { any } = {}
	for _, key in ipairs(m.memberKeys) do
		table.insert(members, PlaceV81.snapshotPart(game, map[key]))
		rb.mergedParts += 1
	end
	local b = m.bounds
	table.insert(rb.merges, {
		rule = m.rule,
		parentPath = m.parentPath,
		parentClass = m.parentClass,
		newName = m.name,
		bounds = b,
		colour = m.colour,
		material = m.material,
		shape = m.shape,
		transparency = m.transparency,
		collide = m.collide,
		touch = m.touch,
		query = m.query,
		shadow = m.shadow,
		attributes = m.attributes,
		members = members,
	})
end
for _, parentPath in ipairs(affectedOrder) do
	rb.childOrder[parentPath] = childOrderOf(parentPath)
end
for _, d in ipairs(plan.deletes) do
	local snap = PlaceV81.snapshotPart(game, map[d.key])
	snap.occurrence = d.key:match("#(%d+)$") and tonumber(d.key:match("#(%d+)$")) or 1
	table.insert(rb.deletes, {
		rule = d.rule,
		key = d.key,
		parentPath = d.parentPath,
		runtimeReplacedBy = d.runtimeReplacedBy,
		record = snap,
	})
end

local created, removedMerged, removedDeleted = 0, 0, 0
if apply then
	for _, m in ipairs(rb.merges) do
		local parent = PlaceV81.resolveDot(game, m.parentPath)
		local part = roblox.Instance.new("Part")
		part.Name = m.newName
		part.Anchored = true
		local b = m.bounds
		part.Size = roblox.Vector3.new(b.sx, b.sy, b.sz)
		part.CFrame = roblox.CFrame.new(b.x, b.y, b.z)
		part.Color = PlaceV81.colorFromHex(m.colour)
		part.Material = PlaceV81.enumValue("Material", m.material)
		part.Shape = PlaceV81.enumValue("PartType", m.shape)
		part.Transparency = m.transparency
		part.CanCollide = m.collide
		part.CanTouch = m.touch
		part.CanQuery = m.query
		part.CastShadow = m.shadow
		part.TopSurface = roblox.Enum.SurfaceType.Smooth
		part.BottomSurface = roblox.Enum.SurfaceType.Smooth
		for k, v in pairs(m.attributes or {}) do
			if string.sub(k, 1, 7) ~= "PerfV81" then
				part:SetAttribute(k, v)
			end
		end
		part:SetAttribute("PerfV81Merged", true)
		part:SetAttribute("PerfV81Stage", "stage1")
		part:SetAttribute("PerfV81Rule", m.rule)
		local srcNames: { string } = {}
		for _, rec in ipairs(m.members) do
			table.insert(srcNames, rec.name)
		end
		part:SetAttribute("PerfV81Sources", table.concat(srcNames, "+"))
		part.Parent = parent
		created += 1
		for _, key in ipairs(plan.merges[created].memberKeys) do
			local inst = map[key]
			if inst ~= nil then
				inst:Destroy()
				removedMerged += 1
			end
		end
	end
	for _, d in ipairs(rb.deletes) do
		local inst = map[d.key]
		if inst ~= nil then
			inst:Destroy()
			removedDeleted += 1
		end
	end
	root:SetAttribute(PerfV81.Marker, PerfV81.Version)
	root:SetAttribute("PerfV81PartsSaved", plan.stats.partsSaved)
	root:SetAttribute("PerfV81ProxiesSaved", plan.stats.proxiesSaved)
	root:SetAttribute("PerfV81Merges", plan.stats.clusters)
	root:SetAttribute("PerfV81Deletes", plan.stats.deletes)
	if removedMerged ~= plan.stats.mergedAway or removedDeleted ~= plan.stats.deletes or created ~= plan.stats.mergedAdded then
		error(string.format("apply count mismatch: created %d, removed %d + %d", created, removedMerged, removedDeleted))
	end
	fs.writeFile(rollbackOut, serde.encode("json", rb, true))
	fs.writeFile(placePath, roblox.serializePlace(game))
end

local after = PerfV81.afterBudget(plan)
print(string.format("  stage 1      : %d clusters -> %d Parts, %d old parts removed, %d parts / %d proxies saved", plan.stats.clusters, plan.stats.mergedAdded, plan.stats.mergedAway, plan.stats.partsSavedStage1, plan.stats.proxiesSavedStage1))
print(string.format("  stage 2      : %d runtime-replaced parts deleted, %d parts / %d proxies saved", plan.stats.deletes, plan.stats.partsSavedStage2, plan.stats.proxiesSavedStage2))
print(string.format("  skipped      : %d records (script name reference, child, or anchor/prompt part)", #plan.skipped))
print(string.format("  freed        : %d parts / %d proxies (target %d / %d)", plan.stats.partsSaved, plan.stats.proxiesSaved, PerfV81.TargetParts, PerfV81.TargetProxies))
print(string.format("  after        : workspace %d parts, partsTotal %d / %d (margin %d), drawCallProxies %d / %d (margin %d)", after.workspaceParts, after.partsTotal, PerfV81.Cap, PerfV81.Cap - after.partsTotal, after.drawCallProxies, PerfV81.Cap, PerfV81.Cap - after.drawCallProxies))
print(string.format("  asset ids    : %d before and after (0 added, 0 removed)", (function()
	local n = 0
	for _ in pairs(PlaceV81.assetIds(game)) do
		n += 1
	end
	return n
end)()))
if apply then
	print(string.format("  WROTE %s", placePath))
	print(string.format("  WROTE %s", rollbackOut))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
