--!strict
-- check_qcterrainv81.luau: read-only proof for the Ground and Terrain QC pass V81 (stage 1).
-- Run from the repo root (or devtools/):
--   lune run devtools/qcterrainv81/check_qcterrainv81.luau
--   lune run devtools/qcterrainv81/check_qcterrainv81.luau --baseline Place1.rbxl --place /tmp/Place_qct.rbxl
-- Defaults: --baseline Place1.rbxl, --place Place1.rbxl (pending state on an unapplied place
-- fails the marker check by design).
-- Proves:
--   * marker Workspace.MapAdditions.QcTerrainV81 = "V81-QC"; GameConfig.Version unchanged
--   * every one of the 383 stage 1 edits is in place (new number present, old gone)
--   * pure validators pass on the after place: seams touch, paths span lanes, curbs touch the
--     road, textures are whole tiles (and square), nest grounded, p5 wall clear, plots seated
--   * changed BaseParts are exactly the 303 stage 1 parts; no other part moves
--   * no class count, BasePart count, script source or asset id changes
--   * budget under 3,000 proxies, equal to baseline (0 parts added, 0 removed)
-- Exit code 0 = PASS, 1 = FAIL. Writes devtools/qcterrainv81/check_report.txt only.

local fs = require("@lune/fs")
local process = require("@lune/process")

local PlaceV81 = require("../perfv81/PlaceV81")
local QcTerrainV81 = require("./QcTerrainV81")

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
local outDir = pick("devtools/qcterrainv81")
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

local function snapshot(game: any): { [string]: any }
	local ws = game:GetService("Workspace")
	local root = ws:FindFirstChild("MapAdditions")
	local snap: { [string]: any } = {}
	if root == nil then
		return snap
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			local rel = string.gsub(PlaceV81.fullName(game, d), "^Workspace%.", "")
			local pos, size = d.CFrame.Position, d.Size
			local rec: any = {
				name = d.Name,
				x = pos.X,
				y = pos.Y,
				z = pos.Z,
				sx = size.X,
				sy = size.Y,
				sz = size.Z,
			}
			local tex = d:FindFirstChildWhichIsA("Texture")
			if tex ~= nil then
				rec.tex = { u = tex.StudsPerTileU, v = tex.StudsPerTileV, ou = tex.OffsetStudsU, ov = tex.OffsetStudsV }
			end
			snap[rel] = rec
		end
	end
	return snap
end

local function scriptSources(game: any): string
	local out: { string } = {}
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			local ok, src = pcall(function()
				return (d :: any).Source
			end)
			if ok and type(src) == "string" then
				table.insert(out, src)
			end
		end
	end
	return table.concat(out, "\n")
end

local function classCounts(game: any): { [string]: number }
	local counts: { [string]: number } = {}
	for _, d in ipairs(game:GetDescendants()) do
		counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	end
	return counts
end

local baseSnap = snapshot(baseGame)
local afterSnap = snapshot(afterGame)
local afterMap = PlaceV81.resolveDot(afterGame, "Workspace.MapAdditions")
local afterMarker = if afterMap ~= nil then afterMap:GetAttribute(QcTerrainV81.Marker) else nil

-- ===== 1. marker and version =====
check(afterMarker == QcTerrainV81.MarkerValue, string.format("marker Workspace.MapAdditions.%s = %s (got %s)", QcTerrainV81.Marker, QcTerrainV81.MarkerValue, tostring(afterMarker)))

local baseSrc = scriptSources(baseGame)
local afterSrc = scriptSources(afterGame)
local baseVersion = string.match(baseSrc, 'GameConfig%.Version%s*=%s*"([^"]+)"')
local afterVersion = string.match(afterSrc, 'GameConfig%.Version%s*=%s*"([^"]+)"')
check(baseVersion ~= nil and baseVersion == afterVersion, string.format("GameConfig.Version unchanged (%s -> %s)", tostring(baseVersion), tostring(afterVersion)))
check(baseSrc == afterSrc, "no script source changed")

-- ===== 2. every edit landed =====
local edits = QcTerrainV81.Edits
local counts = QcTerrainV81.editCounts(edits)
local landed, missing, oldLeft = 0, 0, 0
local firstMissing: string? = nil
for _, e in ipairs(edits) do
	local rec = afterSnap[e.path]
	local val = if rec ~= nil then QcTerrainV81.getValue(rec, e.prop) else nil
	if val ~= nil and math.abs(val - e.new) <= 0.001 then
		landed += 1
	else
		missing += 1
		if firstMissing == nil then
			firstMissing = string.format("%s.%s expected %.4f got %s", e.path, e.prop, e.new, tostring(val))
		end
		if val ~= nil and math.abs(val - e.old) <= 0.002 then
			oldLeft += 1
		end
	end
end
check(
	landed == counts.total,
	string.format("all %d stage 1 edits in place on %d parts (%d missing, %d still at old value%s)", counts.total, counts.parts, missing, oldLeft, if firstMissing ~= nil then "; first: " .. firstMissing else "")
)

-- ===== 3. pure validators on the after snapshot =====
local results = QcTerrainV81.validate(afterSnap)
local validOk, validBad = 0, 0
local badMsgs: { string } = {}
for _, r in ipairs(results) do
	if r.ok then
		validOk += 1
	else
		validBad += 1
		table.insert(badMsgs, r.msg)
	end
end
check(validBad == 0, string.format("validators: %d passed, %d failed", validOk, validBad))
for _, m in ipairs(badMsgs) do
	table.insert(lines, "      " .. m)
end

-- ===== 4. change scope: only the 303 touched parts differ =====
local touched: { [string]: boolean } = {}
for _, e in ipairs(edits) do
	touched[e.path] = true
end
local function sameRec(a: any, b: any): boolean
	if a == nil or b == nil then
		return a == b
	end
	if a.name ~= b.name or a.x ~= b.x or a.y ~= b.y or a.z ~= b.z or a.sx ~= b.sx or a.sy ~= b.sy or a.sz ~= b.sz then
		return false
	end
	local ta, tb = a.tex, b.tex
	if (ta == nil) ~= (tb == nil) then
		return false
	end
	if ta ~= nil then
		if ta.u ~= tb.u or ta.v ~= tb.v or ta.ou ~= tb.ou or ta.ov ~= tb.ov then
			return false
		end
	end
	return true
end
local changed, unexpected, changedTouched = 0, 0, 0
for key, rec in pairs(afterSnap) do
	local before = baseSnap[key]
	if not sameRec(before, rec) then
		changed += 1
		if touched[key] then
			changedTouched += 1
		else
			unexpected += 1
			table.insert(lines, "      unexpected change: " .. key)
		end
	end
end
local vanished = 0
for key in pairs(baseSnap) do
	if afterSnap[key] == nil then
		vanished += 1
	end
end
check(changed == counts.parts and unexpected == 0 and vanished == 0, string.format("exactly %d of %d changed parts are stage 1 parts (changed %d, unexpected %d, vanished %d)", counts.parts, counts.total, changed, unexpected, vanished))

-- ===== 5. no structural change =====
local baseClasses, afterClasses = classCounts(baseGame), classCounts(afterGame)
local classDiff = 0
for name, n in pairs(afterClasses) do
	if baseClasses[name] ~= n then
		classDiff += 1
	end
end
for name, n in pairs(baseClasses) do
	if afterClasses[name] ~= n then
		classDiff += 1
	end
end
check(classDiff == 0, "no instance class count changed (no new part, texture, GUI, mesh or script)")

local function countParts(game: any): number
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end
local baseParts, afterParts = countParts(baseGame), countParts(afterGame)
check(baseParts == afterParts, string.format("BasePart count unchanged (%d -> %d)", baseParts, afterParts))

local baseIds, afterIds = PlaceV81.assetIds(baseGame), PlaceV81.assetIds(afterGame)
local idAdded, idRemoved = PlaceV81.assetDelta(baseIds, afterIds)
check(idAdded == 0 and idRemoved == 0, string.format("asset ids unchanged (added %d, removed %d)", idAdded, idRemoved))

-- ===== 6. budget =====
local baseBudget = PlaceV81.budget(baseGame, 893)
local afterBudget = PlaceV81.budget(afterGame, 893)
check(
	afterBudget.drawCallProxies == baseBudget.drawCallProxies and afterBudget.drawCallProxies <= 3000,
	string.format("budget: %d proxies of 3000 (baseline %d), parts total %d (workspace %d + runtime 893)", afterBudget.drawCallProxies, baseBudget.drawCallProxies, afterBudget.partsTotal, afterBudget.workspaceParts)
)

-- ===== report =====
local summary = string.format("QC_TERRAIN_V81 CHECK: %d passed, %d failed -> %s", passed, failed, if failed == 0 then "PASS" else "FAIL")
table.insert(lines, summary)
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
for _, line in ipairs(lines) do
	print(line)
end
if failed > 0 then
	process.exit(1)
end
process.exit(0)
