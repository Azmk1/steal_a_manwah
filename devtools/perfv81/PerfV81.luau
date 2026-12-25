--!strict
-- PerfV81: pure plan logic for the Performance Headroom Pass V81 (0.87.0).
-- No Roblox APIs, so the Lune tests, audit, apply and check scripts all load this exact file.
-- Stages:
--   stage 1  merge static clusters into one Part (same colour/material/shape/transparency, anchored,
--            no children, name not referenced by any script): palm nuts, sky clouds, plot fence rails,
--            plot hatch-pad mark pairs.
--   stage 2  delete parts that are invisible from every player angle because PropServer replaces the
--            whole model at server start (RebirthAltar, plain Treadmill, UpgradeBoardModel, HelperStand).
-- A part a script or a touch handler points at by name is never merged or deleted; it is listed in
-- plan.skipped with the reason.

local PerfV81: any = {}

PerfV81.Version = "0.87.0"
PerfV81.Marker = "PerfV81"
PerfV81.TargetParts = 150
PerfV81.TargetProxies = 150
PerfV81.Cap = 3000

-- 0.86.0 baseline on main, measured by devtools/perfv67/measure_v67.luau and this pass's audit.
PerfV81.Baseline = {
	workspaceParts = 2071,
	visibleParts = 1976,
	surfaceGui = 61,
	billboardGui = 24,
	images = 12,
	fixedProxies = 9,
	runtimeParts = 893,
	partsTotal = 2964,
	drawCallProxies = 2975,
	regionParts = 5, -- Workspace.steal_an_egg legacy block group (kept, see docs)
	zoneDressParts = 36,
}

-- Stage 1: the only accepted merge families. Each rule matches parts in one parent by name pattern;
-- a cluster is valid only when every member has the same colour, material, shape and transparency,
-- no children, is anchored, is not referenced by any script name, and the cluster size hits `size`.
PerfV81.MergeRules = {
	{
		key = "PalmNut",
		parentSuffix = ".Yard.Trees",
		parentPattern = nil,
		namePattern = "^PalmNut_(%d+)_(%d+)$",
		groupIndex = 1,
		size = 3,
		mergedPrefix = "PerfV81_PalmNut_",
		description = "3 coconut balls at one palm crown -> 1 Ball",
		risk = "low",
		allowRotation = false,
	},
	{
		key = "Cloud",
		parentSuffix = ".SkyClouds",
		parentPattern = nil,
		namePattern = "^Cloud_(%d+)_(%d+)$",
		groupIndex = 1,
		size = 3,
		mergedPrefix = "PerfV81_Cloud_",
		description = "3 overlapping cloud balls -> 1 Ball",
		risk = "low",
		allowRotation = false,
	},
	{
		key = "GuardianNestSpike",
		parentSuffix = nil,
		parentPattern = "^Workspace%.MapAdditions%.Zones%.ZoneDeco_p%d+$",
		namePattern = "^GuardianNestSpike(%d+)$",
		groupIndex = nil,
		size = 6,
		mergedPrefix = "PerfV81_GuardianNestSpike_",
		description = "6 floor spikes around one guardian nest -> 1 translucent block",
		risk = "medium",
		allowRotation = false,
	},
	{
		key = "HatchPadCross",
		parentSuffix = nil,
		parentPattern = "^Workspace%.MapAdditions%.PlotYard%.Plot%d+$",
		namePattern = "^HatchPadMark[AB]_(%d+)$",
		groupIndex = 1,
		size = 2,
		mergedPrefix = "PerfV81_HatchPadMark_",
		description = "2 crossed hatch-pad marks (A bar + B bar at one point) -> 1 small square mark",
		risk = "medium-low",
		allowRotation = false,
	},
	{
		key = "FenceRail",
		parentSuffix = nil,
		parentPattern = "^Workspace%.MapAdditions%.PlotYard%.Plot%d+$",
		namePattern = "^FenceRail_%d+$",
		groupIndex = nil,
		size = 2,
		mergedPrefix = "PerfV81_FenceRail_",
		description = "2 stacked fence rails on one plot side -> 1 taller rail",
		risk = "medium",
		allowRotation = false,
	},
}

-- Stage 2: runtime-replaced fallback models. PropServer destroys the whole model at server start
-- (before any player joins), so these parts are never seen from any player angle in a live server.
-- Parts listed in keepNames hold an anchor, prompt, sign or script reference and always stay.
PerfV81.DeleteRules = {
	{
		key = "RebirthAltar",
		parent = "Workspace.MapAdditions.RebirthAltar",
		parentPattern = nil,
		keepNames = { DaisStep1 = true, CrystalOrb = true, AltarSignAnchor = true },
		skipNamePatterns = {},
		runtimeReplacedBy = "PropServer.replaceAltar() -> Pack_113303151954593",
	},
	{
		key = "Treadmill",
		parent = nil,
		parentPattern = "^Workspace%.MapAdditions%.PlotYard%.Plot%d+%.Treadmill$",
		keepNames = { TreadmillDeck = true, PlateAnchor = true, SideStripL = true, SideStripR = true },
		skipNamePatterns = { "^SpeedLine%d+$" },
		runtimeReplacedBy = "PropServer.replacePlotTreadmills() -> treadmill pack (PropCatalog key treadmill)",
	},
	{
		key = "UpgradeBoard",
		parent = "Workspace.MapAdditions.Yard.Props.UpgradeBoardModel",
		parentPattern = nil,
		keepNames = { BoardPost = true },
		skipNamePatterns = {},
		runtimeReplacedBy = "PropServer.replaceUpgradeBoard() -> upgrade_board",
	},
	{
		key = "HelperStand",
		parent = "Workspace.MapAdditions.HelperStand",
		parentPattern = nil,
		keepNames = { Counter = true, Board = true, CounterTop = true },
		skipNamePatterns = {},
		runtimeReplacedBy = "PropServer.replaceHelperStand() -> manhwa_stall",
	},
}

-- Models that are also replaced at runtime but whose parts stay because scripts name their parts.
PerfV81.SkippedRuntimeModels = {
	{
		parentPattern = "^Workspace%.MapAdditions%.LaneProps%.LampPost_%d+$",
		runtimeReplacedBy = "PropServer.placeLaneProps() -> lamp_post pack",
		reason = "child names LampArm, LampBase, LampHead_L, LampHead_R and Post are named in PropServer/PropManifest; rule says skip",
	},
	{
		parentPattern = "^Workspace%.MapAdditions%.LaneProps%.ManhwaStall_%d+$",
		runtimeReplacedBy = "PropServer.placeLaneProps() -> manhwa_stall pack",
		reason = "child names BackPanel, CounterBase, CounterTop and RoofRidge are named in PropServer/PropManifest; rule says skip",
	},
}

-- ===== helpers =====

local function matchOne(text: string, pattern: string): string?
	return string.match(text, pattern)
end

local function ruleMatchesParent(rule: any, parentPath: string): boolean
	if rule.parent ~= nil then
		return parentPath == rule.parent
	end
	if rule.parentPattern ~= nil then
		return string.match(parentPath, rule.parentPattern) ~= nil
	end
	return false
end

local function ruleMatchesParentSuffix(rule: any, parentPath: string): boolean
	if rule.parentSuffix ~= nil then
		local suffix: string = rule.parentSuffix
		return string.sub(parentPath, -#suffix) == suffix
	end
	return ruleMatchesParent(rule, parentPath)
end

local function nameIsSkipped(rule: any, name: string): boolean
	for _, pattern in ipairs(rule.skipNamePatterns or {}) do
		if string.match(name, pattern) ~= nil then
			return true
		end
	end
	return false
end

-- Collect every exact identifier that appears as a quoted string in any script source. A part whose
-- name is in this set must never be merged or deleted.
function PerfV81.collectReferencedNames(sources: { string }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, source in ipairs(sources) do
		for quoted in string.gmatch(source, "[\"']([A-Za-z0-9_%-]+)[\"']") do
			out[quoted] = true
		end
	end
	return out
end

function PerfV81.isReferenced(refNames: { [string]: boolean }, name: string): boolean
	return refNames[name] == true
end

function PerfV81.drawCallCost(rec: any): number
	-- Same accounting as devtools/perfv67/measure_v67.luau: a visible part is one draw-call proxy,
	-- each enabled SurfaceGui/BillboardGui on the part adds one, each ImageLabel/ImageButton adds one.
	local cost = 0
	if rec.transparency < 1 then
		cost += 1
	end
	cost += rec.guiCost or 0
	return cost
end

export type Bounds = { x: number, y: number, z: number, sx: number, sy: number, sz: number }

-- Union axis-aligned bounds of a cluster. Merged clusters are unrotated, so the union box is exact.
function PerfV81.clusterBounds(parts: { any }): Bounds
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, p in ipairs(parts) do
		local hx = p.sx / 2
		local hy = p.sy / 2
		local hz = p.sz / 2
		minX = math.min(minX, p.x - hx)
		maxX = math.max(maxX, p.x + hx)
		minY = math.min(minY, p.y - hy)
		maxY = math.max(maxY, p.y + hy)
		minZ = math.min(minZ, p.z - hz)
		maxZ = math.max(maxZ, p.z + hz)
	end
	return {
		x = (minX + maxX) / 2,
		y = (minY + maxY) / 2,
		z = (minZ + maxZ) / 2,
		sx = maxX - minX,
		sy = maxY - minY,
		sz = maxZ - minZ,
	}
end

local function sameStyle(a: any, b: any): boolean
	return a.colour == b.colour
		and a.material == b.material
		and a.shape == b.shape
		and math.abs(a.transparency - b.transparency) < 0.001
		and a.anchored == true
		and b.anchored == true
		and a.collide == b.collide
		and a.touch == b.touch
		and a.query == b.query
		and a.shadow == b.shadow
end

local function isUnrotated(p: any): boolean
	return math.abs(p.rx) < 0.01 and math.abs(p.ry) < 0.01 and math.abs(p.rz) < 0.01
end

local function fenceParentKey(parentPath: string): string
	return string.match(parentPath, "([^%.]+)$") or parentPath
end

-- Build the full plan from part records. Pure: the caller reads Place1.rbxl and script sources.
-- Returns:
--   merges  = { { rule, parentPath, parentClass, names = {sorted}, memberPaths, memberRecords,
--                 name, mergedName, bounds, colour, material, shape, transparency, collide, touch,
--                 query, shadow } }
--   deletes = { { rule, path, parentPath, name, runtimeReplacedBy } }
--   skipped = { { path, name, stage, reason } }
--   stats   = { clusters, mergedAway, mergedAdded, partsSavedStage1, partsSavedStage2, partsSaved,
--               proxiesSavedStage1, proxiesSavedStage2, proxiesSaved, deletes }
function PerfV81.plan(parts: { any }, refNames: { [string]: boolean }, existingPaths: { [string]: boolean }?): any
	local existing = existingPaths or {}
	local function keyOf(p: any): string
		return p.key or (p.path .. "#1")
	end
	local merges: { any } = {}
	local deletes: { any } = {}
	local skipped: { any } = {}
	local planned: { [string]: boolean } = {}

	-- ---- stage 1: cluster merge ----
	local railCounter: { [string]: number } = {}
	for _, rule in ipairs(PerfV81.MergeRules) do
		local groups: { [string]: { any } } = {}
		local order: { string } = {}
		for _, p in ipairs(parts) do
			if not ruleMatchesParentSuffix(rule, p.parentPath) then
				continue
			end
			local m = matchOne(p.name, rule.namePattern)
			if m == nil then
				continue
			end
			local key: string
			if rule.key == "GuardianNestSpike" then
				key = p.parentPath
			elseif rule.key == "FenceRail" then
				key = string.format(
					"%s|%.1f|%.1f|%s|%s|%s|%.3f|%.2f|%.2f",
					p.parentPath,
					p.x,
					p.z,
					p.colour,
					p.material,
					p.shape,
					p.transparency,
					p.sx,
					p.sz
				)
			else
				key = p.parentPath .. "|" .. m
			end
			if groups[key] == nil then
				groups[key] = {}
				table.insert(order, key)
			end
			table.insert(groups[key], p)
		end
		for _, key in ipairs(order) do
			local members = groups[key]
			local first = members[1]
			local badReason: string? = nil
			if #members ~= rule.size then
				badReason = string.format("cluster size %d, expected %d", #members, rule.size)
			else
				for _, m in ipairs(members) do
					if not sameStyle(first, m) then
						badReason = "members differ in colour/material/shape/transparency/flags"
						break
					end
					if #(m.children or {}) > 0 then
						badReason = "member has child instances: " .. tostring(m.children[1])
						break
					end
					if PerfV81.isReferenced(refNames, m.name) then
						badReason = "member name is referenced by a script: " .. m.name
						break
					end
					if PerfV81.isReferenced(refNames, m.path) then
						badReason = "member path is referenced by a script"
						break
					end
					if not rule.allowRotation and not isUnrotated(m) then
						badReason = "member is rotated"
						break
					end
					if planned[keyOf(m)] then
						badReason = "member already planned"
						break
					end
				end
			end
			if badReason ~= nil then
				table.insert(skipped, {
					path = first.path,
					name = first.name,
					stage = "stage1",
					reason = badReason,
				})
				continue
			end
			table.sort(members, function(a, b)
				return a.name < b.name
			end)
			local bounds = PerfV81.clusterBounds(members)
			local mergedName: string
			if rule.key == "FenceRail" then
				local parentName = fenceParentKey(first.parentPath)
				local n = (railCounter[first.parentPath] or 0) + 1
				railCounter[first.parentPath] = n
				mergedName = string.format("%s%s_%d", rule.mergedPrefix, parentName, n)
			else
				local m = matchOne(first.name, rule.namePattern)
				mergedName = tostring(rule.mergedPrefix) .. tostring(m)
			end
			if existing[first.parentPath .. "." .. mergedName] then
				table.insert(skipped, {
					path = first.path,
					name = first.name,
					stage = "stage1",
					reason = "merged name already exists: " .. mergedName,
				})
				continue
			end
			local names: { string } = {}
			local memberPaths: { string } = {}
			local memberKeys: { string } = {}
			for _, m in ipairs(members) do
				table.insert(names, m.name)
				table.insert(memberPaths, m.path)
				table.insert(memberKeys, keyOf(m))
				planned[keyOf(m)] = true
			end
			table.insert(merges, {
				rule = rule.key,
				parentPath = first.parentPath,
				parentClass = first.parentClass,
				names = names,
				memberPaths = memberPaths,
				memberKeys = memberKeys,
				memberRecords = members,
				name = mergedName,
				mergedName = mergedName,
				bounds = bounds,
				colour = first.colour,
				material = first.material,
				shape = first.shape,
				transparency = first.transparency,
				collide = first.collide,
				touch = first.touch,
				query = first.query,
				shadow = first.shadow,
				attributes = first.attributes or {},
			})
		end
	end

	-- ---- stage 2: delete runtime-replaced fallback parts ----
	for _, rule in ipairs(PerfV81.DeleteRules) do
		for _, p in ipairs(parts) do
			if not ruleMatchesParent(rule, p.parentPath) then
				continue
			end
			if planned[keyOf(p)] then
				continue
			end
			if rule.keepNames[p.name] == true then
				table.insert(skipped, {
					path = p.path,
					name = p.name,
					stage = "stage2",
					reason = "kept: anchor/prompt/reference part",
				})
				continue
			end
			if nameIsSkipped(rule, p.name) or PerfV81.isReferenced(refNames, p.name) or PerfV81.isReferenced(refNames, p.path) then
				table.insert(skipped, {
					path = p.path,
					name = p.name,
					stage = "stage2",
					reason = "name referenced by a script",
				})
				continue
			end
			if #(p.children or {}) > 0 then
				table.insert(skipped, {
					path = p.path,
					name = p.name,
					stage = "stage2",
					reason = "part has child instances: " .. tostring(p.children[1]),
				})
				continue
			end
			if p.anchored ~= true then
				table.insert(skipped, {
					path = p.path,
					name = p.name,
					stage = "stage2",
					reason = "part is not anchored",
				})
				continue
			end
			planned[keyOf(p)] = true
			table.insert(deletes, {
				rule = rule.key,
				path = p.path,
				key = keyOf(p),
				parentPath = p.parentPath,
				name = p.name,
				runtimeReplacedBy = rule.runtimeReplacedBy,
				record = p,
			})
		end
	end
	-- runtime-replaced models we deliberately do not touch: report them so the skip is visible
	for _, skipRule in ipairs(PerfV81.SkippedRuntimeModels) do
		for _, p in ipairs(parts) do
			if string.match(p.parentPath, skipRule.parentPattern) ~= nil then
				table.insert(skipped, {
					path = p.path,
					name = p.name,
					stage = "stage2",
					reason = skipRule.reason,
				})
			end
		end
	end

	table.sort(merges, function(a, b)
		if a.parentPath == b.parentPath then
			return a.name < b.name
		end
		return a.parentPath < b.parentPath
	end)
	table.sort(deletes, function(a, b)
		return a.key < b.key
	end)

	local mergedAway = 0
	local mergedAdded = 0
	local proxiesStage1 = 0
	local countClusters = 0
	for _, m in ipairs(merges) do
		mergedAway += #m.memberPaths
		mergedAdded += 1
		countClusters += 1
		local beforeVisible = 0
		for _, rec in ipairs(m.memberRecords) do
			if rec.transparency < 1 then
				beforeVisible += 1
			end
		end
		local afterVisible = if m.transparency < 1 then 1 else 0
		proxiesStage1 += beforeVisible - afterVisible
	end
	local partsStage1 = mergedAway - mergedAdded
	local partsStage2 = #deletes
	local proxiesStage2 = 0
	for _, d in ipairs(deletes) do
		if d.record.transparency < 1 then
			proxiesStage2 += 1
		end
	end

	return {
		merges = merges,
		deletes = deletes,
		skipped = skipped,
		stats = {
			clusters = countClusters,
			mergedAway = mergedAway,
			mergedAdded = mergedAdded,
			partsSavedStage1 = partsStage1,
			partsSavedStage2 = partsStage2,
			partsSaved = partsStage1 + partsStage2,
			proxiesSavedStage1 = proxiesStage1,
			proxiesSavedStage2 = proxiesStage2,
			proxiesSaved = proxiesStage1 + proxiesStage2,
			deletes = partsStage2,
		},
	}
end

-- What the place should measure after the plan is applied (formula from devtools/perfv67/measure_v67.luau).
function PerfV81.afterBudget(plan: any): any
	local b = PerfV81.Baseline
	local wsParts = b.workspaceParts - plan.stats.partsSaved
	local visible = b.visibleParts - plan.stats.proxiesSaved
	local runtime = b.runtimeParts
	local guis = b.surfaceGui + b.billboardGui + b.images + b.fixedProxies
	return {
		workspaceParts = wsParts,
		visibleParts = visible,
		runtimeParts = runtime,
		partsTotal = wsParts + runtime,
		drawCallProxies = visible + runtime + guis,
		partsSaved = plan.stats.partsSaved,
		proxiesSaved = plan.stats.proxiesSaved,
	}
end

-- Stable fingerprint of one part's position, size, colour and material. Used to prove nothing moved.
function PerfV81.partFingerprint(rec: any): string
	return string.format(
		"%.4f,%.4f,%.4f|%.4f,%.4f,%.4f|%s|%s|%s|%.4f|%.4f,%.4f,%.4f",
		rec.x,
		rec.y,
		rec.z,
		rec.sx,
		rec.sy,
		rec.sz,
		rec.colour,
		rec.material,
		tostring(rec.shape),
		rec.transparency,
		rec.rx,
		rec.ry,
		rec.rz
	)
end

function PerfV81.fingerprints(parts: { any }): { [string]: string }
	local out: { [string]: string } = {}
	for _, p in ipairs(parts) do
		out[p.key or p.path] = PerfV81.partFingerprint(p)
	end
	return out
end

return PerfV81
