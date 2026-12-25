--!strict
-- check_qcterrainv81_s2.luau: read-only proof for Ground and Terrain QC pass V81, stage 2.
-- Run from the repo root (or devtools/):
--   lune run devtools/qcterrainv81/check_qcterrainv81_s2.luau
--   lune run devtools/qcterrainv81/check_qcterrainv81_s2.luau --baseline Place1.rbxl --place /tmp/Place_qct_s2.rbxl
-- Proves: marker ReplicatedStorage.QcTerrainV81S2 = "V81-QC-T-S2"; all 88 edits landed on
-- 56 parts; pure validators pass (Pave grid, contrast >= 1.35, curb glow 0.30, curb collision
-- 0.42 step, plot paths/dividers navy + hub_plaza grid + top 16.16); 0 BaseParts added or
-- removed; +9 Texture children only; no script or asset-id change; budget under 3,000 parts
-- and 3,000 proxies. Exit 0 = PASS, 1 = FAIL. Writes check_report_s2.txt only.

local fs = require("@lune/fs")
local process = require("@lune/process")

local PlaceV81 = require("../perfv81/PlaceV81")
local QcTerrainV81S2 = require("./QcTerrainV81S2")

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
local reportPath = outDir .. "/check_report_s2.txt"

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
				color = QcTerrainV81S2.rgbToHex(d.Color),
				canCollide = d.CanCollide,
			}
			local tex = d:FindFirstChildWhichIsA("Texture")
			if tex ~= nil then
				rec.tex = {
					name = tex.Name,
					face = PlaceV81.shortEnum(tex.Face),
					u = tex.StudsPerTileU,
					v = tex.StudsPerTileV,
					ou = tex.OffsetStudsU,
					ov = tex.OffsetStudsV,
					color = QcTerrainV81S2.rgbToHex(tex.Color3),
					content = tostring(tex.TextureContent),
				}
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

local function countParts(game: any): number
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local baseSnap = snapshot(baseGame)
local afterSnap = snapshot(afterGame)
local afterRs = afterGame:GetService("ReplicatedStorage")
local afterMarker = afterRs:GetAttribute(QcTerrainV81S2.Marker)

-- ===== 1. marker and scripts =====
check(
	afterMarker == QcTerrainV81S2.MarkerValue,
	string.format("marker ReplicatedStorage.%s = %s (got %s)", QcTerrainV81S2.Marker, QcTerrainV81S2.MarkerValue, tostring(afterMarker))
)
local baseSrc = scriptSources(baseGame)
local afterSrc = scriptSources(afterGame)
check(baseSrc == afterSrc, "no script source changed")
local baseVersion = string.match(baseSrc, 'GameConfig%.Version%s*=%s*"([^"]+)"')
local afterVersion = string.match(afterSrc, 'GameConfig%.Version%s*=%s*"([^"]+)"')
check(baseVersion ~= nil and baseVersion == afterVersion, string.format("GameConfig.Version unchanged (%s -> %s)", tostring(baseVersion), tostring(afterVersion)))

-- ===== 2. every edit landed =====
local edits = QcTerrainV81S2.Edits
local counts = QcTerrainV81S2.editCounts(edits)
local landed, missing = 0, 0
local firstMissing: string? = nil
for _, e in ipairs(edits) do
	local rec = afterSnap[e.path]
	local ok = false
	if rec ~= nil then
		if e.kind == "number" then
			local cur = QcTerrainV81S2.getValue(rec, e.prop)
			ok = cur ~= nil and math.abs(cur - e.new) <= 0.001
		elseif e.kind == "color" then
			local cur = if e.prop == "PartColor" then rec.color else (if rec.tex ~= nil then rec.tex.color else nil)
			ok = cur == e.new
		elseif e.kind == "bool" then
			ok = rec.canCollide == e.new
		elseif e.kind == "addTexture" then
			ok = rec.tex ~= nil
				and rec.tex.name == e.name
				and rec.tex.face == e.face
				and math.abs(rec.tex.u - e.u) <= 0.001
				and math.abs(rec.tex.v - e.v) <= 0.001
				and math.abs(rec.tex.ou - e.offU) <= 0.001
				and math.abs(rec.tex.ov - e.offV) <= 0.001
				and rec.tex.color == e.color
				and string.find(rec.tex.content, QcTerrainV81S2.HubTextureAsset, 1, true) ~= nil
		end
	end
	if ok then
		landed += 1
	else
		missing += 1
		if firstMissing == nil then
			firstMissing = string.format("%s (%s)", e.path, e.kind)
		end
	end
end
check(
	landed == counts.total,
	string.format("all %d stage 2 edits in place on %d parts (%d missing%s)", counts.total, counts.parts, missing, if firstMissing ~= nil then "; first: " .. firstMissing else "")
)

-- ===== 3. pure validators =====
local results = QcTerrainV81S2.validate(afterSnap)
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
check(validBad == 0, string.format("stage 2 validators: %d passed, %d failed", validOk, validBad))
for _, m in ipairs(badMsgs) do
	table.insert(lines, "      " .. m)
end

-- ===== 4. change scope =====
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
	if a.color ~= b.color or a.canCollide ~= b.canCollide then
		return false
	end
	local ta, tb = a.tex, b.tex
	if (ta == nil) ~= (tb == nil) then
		return false
	end
	if ta ~= nil then
		if ta.name ~= tb.name or ta.face ~= tb.face or ta.u ~= tb.u or ta.v ~= tb.v or ta.ou ~= tb.ou or ta.ov ~= tb.ov or ta.color ~= tb.color then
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
check(
	changed == counts.parts and unexpected == 0 and vanished == 0,
	string.format("exactly %d changed parts are the stage 2 parts (changed %d, unexpected %d, vanished %d)", counts.parts, changed, unexpected, vanished)
)

-- ===== 5. structural changes: only +9 Texture children =====
local baseClasses, afterClasses = classCounts(baseGame), classCounts(afterGame)
local classDiffOther = 0
for name, n in pairs(afterClasses) do
	local expect = if name == "Texture" then (baseClasses[name] or 0) + 9 else baseClasses[name]
	if expect ~= n then
		classDiffOther += 1
		table.insert(lines, string.format("      class %s count %s -> %s", name, tostring(baseClasses[name]), tostring(n)))
	end
end
for name, n in pairs(baseClasses) do
	if afterClasses[name] == nil and n ~= 0 then
		classDiffOther += 1
		table.insert(lines, "      class removed: " .. name)
	end
end
check(classDiffOther == 0, string.format("only Texture count increased by 9 (%d -> %d); no other class count changed", baseClasses["Texture"] or 0, afterClasses["Texture"] or 0))

local baseParts, afterParts = countParts(baseGame), countParts(afterGame)
check(baseParts == afterParts, string.format("BasePart count unchanged (%d -> %d)", baseParts, afterParts))

local addedTextureChildren, misplacedTextureChildren = 0, 0
for _, e in ipairs(edits) do
	if e.kind == "addTexture" then
		local rec = afterSnap[e.path]
		if rec ~= nil and rec.tex ~= nil then
			addedTextureChildren += 1
		end
	end
end
for key, rec in pairs(afterSnap) do
	if rec.tex ~= nil and baseSnap[key] ~= nil and baseSnap[key].tex == nil then
		if not touched[key] then
			misplacedTextureChildren += 1
		end
	end
end
check(addedTextureChildren == 9 and misplacedTextureChildren == 0, string.format("9 Texture children added on plot paths/dividers (%d/%d)", addedTextureChildren, misplacedTextureChildren))

local baseIds, afterIds = PlaceV81.assetIds(baseGame), PlaceV81.assetIds(afterGame)
local idAdded, idRemoved = PlaceV81.assetDelta(baseIds, afterIds)
check(idAdded == 0 and idRemoved == 0, string.format("asset ids unchanged (added %d, removed %d; hub_plaza id reused)", idAdded, idRemoved))

-- ===== 6. budget =====
local baseBudget = PlaceV81.budget(baseGame, 893)
local afterBudget = PlaceV81.budget(afterGame, 893)
check(
	afterBudget.workspaceParts == 1926 and afterBudget.partsTotal == 2819 and afterBudget.partsTotal <= 3000,
	string.format("budget parts: workspace %d, total %d / 3000 (baseline %d / %d)", afterBudget.workspaceParts, afterBudget.partsTotal, baseBudget.workspaceParts, baseBudget.partsTotal)
)
check(
	afterBudget.drawCallProxies == baseBudget.drawCallProxies and afterBudget.drawCallProxies <= 3000,
	string.format("budget proxies: %d / 3000 (baseline %d, formula does not count Texture children); worst case +9 = %d / 3000", afterBudget.drawCallProxies, baseBudget.drawCallProxies, afterBudget.drawCallProxies + 9)
)

-- ===== report =====
local summary = string.format("QC_TERRAIN_V81 STAGE 2 CHECK: %d passed, %d failed -> %s", passed, failed, if failed == 0 then "PASS" else "FAIL")
table.insert(lines, summary)
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
for _, line in ipairs(lines) do
	print(line)
end
if failed > 0 then
	process.exit(1)
end
process.exit(0)
