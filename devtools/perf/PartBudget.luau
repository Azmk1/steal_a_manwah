--!strict
-- PartBudget: pure part-budget checks over the read-only place report (inspect_place.py text output).
-- No Roblox globals live here, so the file runs in Lune for devtools/tests/perf_tests.luau.

local PartBudget = {}

-- Budgets for a mid-range phone. Only Workspace parts are rendered; ServerStorage does not replicate.
PartBudget.DEFAULT_BUDGET = {
	renderedParts = 5000,
	triangleLoad = 1000000,
	shadowCasters = 500,
	touchParts = 50,
	queryParts = 600,
	invisibleShadowCasters = 0,
	decals = 50,
	maxTextureSize = 1024,
	unions = 0,
	meshPartsInWorkspace = 0,
	legacyParts = 0,
}

PartBudget.NOTES = {
	renderedParts = "BaseParts rendered in Workspace (Terrain excluded)",
	triangleLoad = "Worst-case rendered triangles (map + NPC rigs + avatars)",
	shadowCasters = "Workspace parts with CastShadow = true",
	touchParts = "Workspace parts with CanTouch = true; only Touched handlers need this",
	queryParts = "Workspace parts with CanQuery = true; floor, walls and gates only",
	invisibleShadowCasters = "Transparency >= 0.99 parts that still cast shadows",
	decals = "Active Decals (the shared card faces are SurfaceGuis, not Decals)",
	maxTextureSize = "Largest image side in pixels among active assets",
	unions = "Rendered UnionOperations; merge into one part or one MeshPart",
	meshPartsInWorkspace = "Rendered MeshParts; merge small groups into one mesh",
	legacyParts = "Dormant parts in ServerStorage.LegacyTemplate (safe to delete)",
}

local function number(text: string?): number?
	if not text then
		return nil
	end
	return tonumber((string.gsub(text, ",", "")))
end

local function block(text: string, startPat: string, stopPat: string?): string
	local s = string.find(text, startPat)
	if not s then
		return ""
	end
	local e = stopPat and string.find(text, stopPat, s) or nil
	return string.sub(text, s, e and (e - 1) or #text)
end

-- Parse the text printed by devtools/inspect_place.py into a table.
function PartBudget.parseReport(text: string)
	assert(type(text) == "string", "report text must be a string")
	local stats: any = { parts = {}, scripts = {} }
	stats.objects = number(string.match(text, "Objects%s*:%s*([%d,]+)"))
	stats.bytes = number(string.match(text, "Size%s*:%s*([%d,]+) bytes"))
	stats.totalParts = number(string.match(text, "Total base parts:%s*([%d,]+)"))
	stats.totalScripts = number(string.match(text, "Total scripts:%s*([%d,]+)"))
	stats.remoteEvents = number(string.match(text, "RemoteEvents%s*:%s*([%d,]+)"))
	stats.remoteFunctions = number(string.match(text, "RemoteFunctions%s*:%s*([%d,]+)"))
	stats.screenGuis = number(string.match(text, "ScreenGuis%s*:%s*([%d,]+)"))
	stats.guiObjects = number(string.match(text, "GUI objects%s*:%s*([%d,]+)"))

	local partsBlock = block(text, "=== PARTS ===", "=== SCRIPTS ===")
	for line in string.gmatch(partsBlock, "[^\r\n]+") do
		local name, count = string.match(line, "^%s*([%a][%w]*)%s+([%d,]+)%s*$")
		if name then
			stats.parts[name] = number(count)
		end
	end

	local scriptsBlock = block(text, "=== SCRIPTS ===", "Largest scripts:")
	for line in string.gmatch(scriptsBlock, "[^\r\n]+") do
		local name, count, lines, chars = string.match(line, "^%s*([%a][%w]*)%s+(%d+) scripts%s+([%d,]+) lines%s+([%d,]+) chars")
		if name then
			stats.scripts[name] = { count = number(count), lines = number(lines), chars = number(chars) }
		end
	end
	local _, totalLines, totalChars = string.match(scriptsBlock, "TOTAL%s+(%d+) scripts%s+([%d,]+) lines%s+([%d,]+) chars")
	if totalLines then
		stats.totalScriptLines = number(totalLines)
		stats.totalScriptChars = number(totalChars)
	end
	return stats
end

-- Compare measured scene stats against a budget. Metrics that are missing (nil) are skipped.
-- Returns { ok, checked, breaches = { { metric, value, budget, over, note } } }.
function PartBudget.check(stats: any, budget: any?)
	local limits = budget or PartBudget.DEFAULT_BUDGET
	local keys = {}
	for key in pairs(limits) do
		table.insert(keys, key)
	end
	table.sort(keys)
	local breaches = {}
	local checked = 0
	for _, key in ipairs(keys) do
		local value = stats[key]
		local limit = limits[key]
		if type(value) == "number" and type(limit) == "number" then
			checked += 1
			if value > limit then
				table.insert(breaches, {
					metric = key,
					value = value,
					budget = limit,
					over = value - limit,
					note = PartBudget.NOTES[key] or key,
				})
			end
		end
	end
	return { ok = #breaches == 0, checked = checked, breaches = breaches }
end

return PartBudget
