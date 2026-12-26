--!strict
-- qcterrainv81s2_tests.luau: Ground and Terrain QC pass (V81), stage 2 (G9..G13).
-- Failing-first: builds the BEFORE state (live place when the pass is pending, or live place
-- reverted through QcTerrainV81S2.Edits when applied) and the AFTER state (Edits applied in
-- memory), then proves each fault exists before and is gone after. Place1.rbxl is never written.
-- Run from devtools/: lune run tests/qcterrainv81s2_tests.luau [place path]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local function exists(path: string): boolean
	local ok, meta = pcall(function()
		return fs.metadata(path)
	end)
	if not ok or meta == nil then
		return false
	end
	if type(meta) == "table" and meta.exists == false then
		return false
	end
	return true
end

local function pick(a: string, b: string): string
	if exists(a) then
		return a
	end
	return b
end

local argPlace: string? = nil
for _, a in ipairs(process.args) do
	if string.sub(a, 1, 1) ~= "-" then
		argPlace = a
	end
end
local PLACE = argPlace or pick("../Place1.rbxl", "Place1.rbxl")
local DOC_PATH = pick("../docs/QC_TERRAIN_V81.md", "docs/QC_TERRAIN_V81.md")
local QCDIR = pick("../devtools/qcterrainv81", "devtools/qcterrainv81")
if not exists(QCDIR .. "/QcTerrainV81S2.luau") then
	QCDIR = pick("../qcterrainv81", "qcterrainv81")
end

local QcTerrainV81 = require("../qcterrainv81/QcTerrainV81")
local QcTerrainV81S2 = require("../qcterrainv81/QcTerrainV81S2")

local passed, failed = 0, 0
local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end
local function near(actual: any, expected: number, tol: number, label: string)
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%s: expected %.6f +- %.6f, got %s", label, expected, tol, tostring(actual)), 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

-- ===== build the live snapshot (all BaseParts under Workspace.MapAdditions) =====
local game = roblox.deserializePlace(fs.readFile(PLACE))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions")
check(root ~= nil, "Workspace.MapAdditions missing")
local rs = game:GetService("ReplicatedStorage")
local function faceName(face: any): string
	return (string.gsub(tostring(face), "^Enum%.[A-Za-z]+%.", ""))
end
local liveSnap: { [string]: any } = {}
local function walk(inst: any, prefix: string)
	for _, child in ipairs(inst:GetChildren()) do
		local key = prefix .. "." .. child.Name
		if child:IsA("BasePart") then
			local pos, size = child.CFrame.Position, child.Size
			local rec: any = {
				name = child.Name,
				x = pos.X,
				y = pos.Y,
				z = pos.Z,
				sx = size.X,
				sy = size.Y,
				sz = size.Z,
				color = QcTerrainV81S2.rgbToHex(child.Color),
				canCollide = child.CanCollide,
			}
			local tex = child:FindFirstChildWhichIsA("Texture")
			if tex ~= nil then
				rec.tex = {
					name = tex.Name,
					face = faceName(tex.Face),
					u = tex.StudsPerTileU,
					v = tex.StudsPerTileV,
					ou = tex.OffsetStudsU,
					ov = tex.OffsetStudsV,
					color = QcTerrainV81S2.rgbToHex(tex.Color3),
					content = tostring(tex.TextureContent),
				}
			end
			liveSnap[key] = rec
		end
		walk(child, key)
	end
end
walk(root, "MapAdditions")
-- QcStationsV81S2 (0.103.0) stage 2 recolours DividerPath_1..4 to navy3 #142C56 after the terrain pass.
-- Rebuild the terrain-pass state for this pass's revert/apply proof; qcstationsv81 check owns the final colour.
if rs:GetAttribute("QcStationsV81S2") == "V81-QC-S2" then
	for k = 1, 4 do
		local rec = liveSnap["MapAdditions.SectionsV78.PlotRow.PlotDividers.DividerPath_" .. tostring(k)]
		if rec ~= nil then
			rec.color = QcTerrainV81S2.PlotNavy
		end
	end
end

local function cloneSnap(s: { [string]: any }): { [string]: any }
	local out: { [string]: any } = {}
	for k, rec in pairs(s) do
		local c: any = {
			name = rec.name,
			x = rec.x,
			y = rec.y,
			z = rec.z,
			sx = rec.sx,
			sy = rec.sy,
			sz = rec.sz,
			color = rec.color,
			canCollide = rec.canCollide,
		}
		if rec.tex ~= nil then
			c.tex = {
				name = rec.tex.name,
				face = rec.tex.face,
				u = rec.tex.u,
				v = rec.tex.v,
				ou = rec.tex.ou,
				ov = rec.tex.ov,
				color = rec.tex.color,
				content = rec.tex.content,
			}
		end
		out[k] = c
	end
	return out
end

local marker = rs:GetAttribute(QcTerrainV81S2.Marker)
local edits = QcTerrainV81S2.Edits
local counts = QcTerrainV81S2.editCounts(edits)
local state = if marker == QcTerrainV81S2.MarkerValue then "applied" elseif marker == nil then "pending" else "unknown"

local beforeSnap, afterSnap = cloneSnap(liveSnap), cloneSnap(liveSnap)
local applyChanged, applySkipped, applyErrors = 0, 0, nil
local revertChanged, revertSkipped, revertErrors = 0, 0, nil
if state == "pending" then
	applyChanged, applySkipped, applyErrors = QcTerrainV81S2.transformSnapshot(afterSnap, "apply")
elseif state == "applied" then
	revertChanged, revertSkipped, revertErrors = QcTerrainV81S2.transformSnapshot(beforeSnap, "revert")
	applyChanged, applySkipped, applyErrors = QcTerrainV81S2.transformSnapshot(afterSnap, "apply")
end

local function P(snap: { [string]: any }, path: string): any
	local rec = snap["MapAdditions." .. path]
	check(rec ~= nil, "missing snapshot part " .. path)
	return rec
end
local function zmin(r: any): number
	return r.z - r.sz / 2
end
local function zmax(r: any): number
	return r.z + r.sz / 2
end
local function xmin(r: any): number
	return r.x - r.sx / 2
end
local function xmax(r: any): number
	return r.x + r.sx / 2
end
local function gridOk(rec: any): boolean
	local gx = xmin(rec) + rec.tex.ou - QcTerrainV81.PaveGridX0
	local gz = zmin(rec) + rec.tex.ov - QcTerrainV81.PaveGridZ0
	return math.abs(gx - math.floor(gx / 16 + 0.5) * 16) < 0.01 and math.abs(gz - math.floor(gz / 16 + 0.5) * 16) < 0.01
end

-- ===== 1. state, edits, idempotency =====
test("qcterrainv81s2: place is pending or fully applied, never partial", function()
	check(state == "pending" or state == "applied", "unexpected stage 2 marker " .. tostring(marker))
	if state == "pending" then
		check(#(applyErrors or {}) == 0, "apply errors on pending place: " .. tostring((applyErrors or {})[1]))
		check(applyChanged == counts.total, string.format("apply changed %d, expected %d", applyChanged, counts.total))
	else
		check(#(revertErrors or {}) == 0, "revert errors on applied place: " .. tostring((revertErrors or {})[1]))
		check(revertChanged == counts.total, string.format("revert changed %d, expected %d", revertChanged, counts.total))
	end
end)

test("qcterrainv81s2: stage 2 is 88 edits on 56 parts, 0 BaseParts added or removed, +9 Texture children", function()
	check(counts.total == 88, string.format("edit count %d ~= 88", counts.total))
	check(counts.parts == 56, string.format("part count %d ~= 56", counts.parts))
	check(counts.byFault.G9 == 29, "G9 edits " .. tostring(counts.byFault.G9))
	check(counts.byFault.G10 == 13, "G10 edits " .. tostring(counts.byFault.G10))
	check(counts.byFault.G11 == 12, "G11 edits " .. tostring(counts.byFault.G11))
	check(counts.byFault.G12 == 12, "G12 edits " .. tostring(counts.byFault.G12))
	check(counts.byFault.G13 == 22, "G13 edits " .. tostring(counts.byFault.G13))
	local beforeKeys, afterKeys = 0, 0
	local beforeTex, afterTex = 0, 0
	for _, rec in pairs(beforeSnap) do
		beforeKeys += 1
		if rec.tex ~= nil then
			beforeTex += 1
		end
	end
	for _, rec in pairs(afterSnap) do
		afterKeys += 1
		if rec.tex ~= nil then
			afterTex += 1
		end
	end
	check(beforeKeys == afterKeys, string.format("snapshot part count changed %d -> %d", beforeKeys, afterKeys))
	check(afterTex == beforeTex + 9, string.format("Texture children changed %d -> %d, expected +9", beforeTex, afterTex))
	for _, e in ipairs(edits) do
		check(beforeSnap[e.path] ~= nil, "edit targets a part that does not exist: " .. e.path)
	end
end)

test("qcterrainv81s2: second apply changes 0 edits (idempotent), rollback restores every value", function()
	local copy = cloneSnap(afterSnap)
	local changed, skipped, errs = QcTerrainV81S2.transformSnapshot(copy, "apply")
	check(changed == 0 and skipped == counts.total and #errs == 0, string.format("re-apply changed %d skipped %d errors %d", changed, skipped, #errs))
	local changes = 0
	for key, rec in pairs(copy) do
		local ref = afterSnap[key]
		if rec.x ~= ref.x or rec.y ~= ref.y or rec.z ~= ref.z or rec.sx ~= ref.sx or rec.sy ~= ref.sy or rec.sz ~= ref.sz then
			changes += 1
		elseif rec.color ~= ref.color or rec.canCollide ~= ref.canCollide then
			changes += 1
		elseif (rec.tex == nil) ~= (ref.tex == nil) then
			changes += 1
		elseif rec.tex ~= nil and (rec.tex.ou ~= ref.tex.ou or rec.tex.ov ~= ref.tex.ov or rec.tex.color ~= ref.tex.color) then
			changes += 1
		end
	end
	check(changes == 0, "re-apply changed a snapshot record")
	if state == "pending" then
		local c2 = cloneSnap(beforeSnap)
		local c1 = QcTerrainV81S2.transformSnapshot(c2, "apply")
		local c3 = QcTerrainV81S2.transformSnapshot(c2, "revert")
		check(c1 == counts.total and c3 == counts.total, "apply+revert did not touch all edits")
		local diff = 0
		for key, rec in pairs(c2) do
			local ref = beforeSnap[key]
			if rec.color ~= ref.color or rec.canCollide ~= ref.canCollide or (rec.tex == nil) ~= (ref.tex == nil) then
				diff += 1
			elseif rec.tex ~= nil and (math.abs(rec.tex.ou - ref.tex.ou) > 0.002 or math.abs(rec.tex.ov - ref.tex.ov) > 0.002 or rec.tex.color ~= ref.tex.color) then
				diff += 1
			end
		end
		check(diff == 0, "revert of a copy did not equal the live snapshot")
	else
		check(#(revertErrors or {}) == 0 and revertChanged == counts.total, "revert did not restore all edits")
	end
end)

-- ===== 2. failing-first fault tests =====

test("qcterrainv81s2 G9: Pave grids out of phase before, all 16 on one 16-stud world grid after", function()
	local badBefore = 0
	for _, pv in ipairs(QcTerrainV81.Paves) do
		local b = P(beforeSnap, "Yard.Paths." .. pv.name)
		if not gridOk(b) then
			badBefore += 1
		end
		local a = P(afterSnap, "Yard.Paths." .. pv.name)
		local u, v = QcTerrainV81.paveOffset(pv.x, pv.z, pv.sx, pv.sz)
		near(a.tex.ou, u, 0.001, pv.name .. " offset U")
		near(a.tex.ov, v, 0.001, pv.name .. " offset V")
		check(gridOk(a), pv.name .. " not on the 16-stud world grid after")
		near(a.tex.u, 16, 0.001, pv.name .. " tile U")
		near(a.tex.v, 16, 0.001, pv.name .. " tile V")
	end
	check(badBefore >= 10, string.format("before only %d of 16 Paves off grid, expected >= 10", badBefore))
	local badAfter = 0
	for _, pv in ipairs(QcTerrainV81.Paves) do
		if not gridOk(P(afterSnap, "Yard.Paths." .. pv.name)) then
			badAfter += 1
		end
	end
	check(badAfter == 0, "after Paves off grid: " .. tostring(badAfter))
end)

test("qcterrainv81s2 G10: Base/Road and p4 Road/Path contrast under 1.35 before, 1.35+ after", function()
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local bBase = P(beforeSnap, "Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Base")
		local bRoad = P(beforeSnap, "Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Road")
		check(QcTerrainV81S2.contrast(bBase.color, bRoad.color) < 1.35, id .. " before Base/Road contrast unexpectedly >= 1.35")
		local aBase = P(afterSnap, "Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Base")
		local aRoad = P(afterSnap, "Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Road")
		check(QcTerrainV81S2.contrast(aBase.color, aRoad.color) >= 1.35, id .. " after Base/Road contrast below 1.35")
		check(aBase.color == QcTerrainV81S2.ZoneColors[id].base, id .. " Base colour kept")
		check(aRoad.color == QcTerrainV81S2.ZoneColors[id].roadNew, id .. " Road colour target")
		check(aRoad.tex.color == aRoad.color, id .. " Road Texture tint matches part")
	end
	local b4r = P(beforeSnap, "Terrain.Zone_p4.Ground_p4_Road")
	local b4p = P(beforeSnap, "Terrain.Zone_p4.Ground_p4_Path")
	check(QcTerrainV81S2.contrast(b4r.color, b4p.color) < 1.35, "p4 before Road/Path contrast unexpectedly >= 1.35")
	local a4r = P(afterSnap, "Terrain.Zone_p4.Ground_p4_Road")
	local a4p = P(afterSnap, "Terrain.Zone_p4.Ground_p4_Path")
	check(QcTerrainV81S2.contrast(a4r.color, a4p.color) >= 1.35, "p4 after Road/Path contrast below 1.35")
	check(a4p.color == "#B9A6FF", "p4 Path tint #B9A6FF")
	check(a4p.tex.color == "#FFFFFF", "p4 Path Texture tint kept white")
end)

test("qcterrainv81s2 G11: curb glow 0.22 wide before, 0.30 wide after (centre x, top and accent kept)", function()
	local CX = QcTerrainV81.CX
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local rootp = "Terrain.Zone_" .. id .. ".Ground_" .. id .. "_"
		for _, side in ipairs({ "L", "R" }) do
			local b = P(beforeSnap, rootp .. "CurbGlow" .. side)
			local a = P(afterSnap, rootp .. "CurbGlow" .. side)
			near(b.sx, 0.22, 0.002, id .. " CurbGlow" .. side .. " before width")
			near(a.sx, 0.30, 0.002, id .. " CurbGlow" .. side .. " after width")
			near(a.x, b.x, 0.001, id .. " CurbGlow" .. side .. " centre x kept")
			near(a.y + a.sy / 2, 16.45, 0.002, id .. " CurbGlow" .. side .. " top kept")
			check(a.color == b.color, id .. " CurbGlow" .. side .. " accent kept")
			local wantX = if side == "L" then CX - 17.22 else CX + 17.22
			near(a.x, wantX, 0.002, id .. " CurbGlow" .. side .. " centre x")
		end
	end
end)

test("qcterrainv81s2 G12: curbs do not collide before, collide after with 0.22 step above lane base", function()
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local rootp = "Terrain.Zone_" .. id .. ".Ground_" .. id .. "_"
		local road = P(afterSnap, rootp .. "Road")
		for _, side in ipairs({ "L", "R" }) do
			local b = P(beforeSnap, rootp .. "Curb" .. side)
			local a = P(afterSnap, rootp .. "Curb" .. side)
			check(b.canCollide == false, id .. " Curb" .. side .. " before unexpectedly colliding")
			check(a.canCollide == true, id .. " Curb" .. side .. " after not colliding")
			near(a.y + a.sy / 2, 16.42, 0.002, id .. " Curb" .. side .. " top")
			near(a.y + a.sy / 2 - 16.20, 0.22, 0.002, id .. " Curb" .. side .. " step above lane base")
			check(a.y + a.sy / 2 - 16.20 <= 2.4, id .. " Curb" .. side .. " step over 2.4")
			local edge = if side == "L" then road.x - road.sx / 2 else road.x + road.sx / 2
			local inner = if side == "L" then a.x + a.sx / 2 else a.x - a.sx / 2
			near(inner, edge, 0.002, id .. " Curb" .. side .. " inner face")
		end
	end
end)

test("qcterrainv81s2 G13: plot paths/dividers beige bare and divider 0.01 out of plane before; navy textured flush after", function()
	for k = 1, 5 do
		local b = P(beforeSnap, "SectionsV78.PlotRow.PlotPaths.PlotPath_" .. tostring(k))
		check(b.color == "#C8BEAA" and b.tex == nil, "PlotPath_" .. tostring(k) .. " before not beige bare")
		local a = P(afterSnap, "SectionsV78.PlotRow.PlotPaths.PlotPath_" .. tostring(k))
		check(a.color == "#3D4E78", "PlotPath_" .. tostring(k) .. " colour")
		check(a.tex ~= nil and a.tex.name == "TerrainV78_hub_plaza", "PlotPath_" .. tostring(k) .. " hub Texture missing")
		check(a.tex.face == "Top" and a.tex.color == "#3D4E78", "PlotPath_" .. tostring(k) .. " Texture face/tint")
		near(a.tex.u, 16, 0.001, "PlotPath_" .. tostring(k) .. " U")
		near(a.tex.v, 16, 0.001, "PlotPath_" .. tostring(k) .. " V")
		check(gridOk(a), "PlotPath_" .. tostring(k) .. " off the hub grid")
		check(a.tex.content ~= nil and string.find(a.tex.content, QcTerrainV81S2.HubTextureAsset, 1, true) ~= nil, "PlotPath_" .. tostring(k) .. " TextureContent")
		near(a.y + a.sy / 2, 16.16, 0.002, "PlotPath_" .. tostring(k) .. " top 16.16")
	end
	for k = 1, 4 do
		local b = P(beforeSnap, "SectionsV78.PlotRow.PlotDividers.DividerPath_" .. tostring(k))
		check(b.color == "#C8BEAA" and b.tex == nil, "DividerPath_" .. tostring(k) .. " before not beige bare")
		near(b.y + b.sy / 2, 16.17, 0.002, "DividerPath_" .. tostring(k) .. " before top 16.17")
		local a = P(afterSnap, "SectionsV78.PlotRow.PlotDividers.DividerPath_" .. tostring(k))
		check(a.color == "#3D4E78", "DividerPath_" .. tostring(k) .. " colour")
		check(a.tex ~= nil and a.tex.name == "TerrainV78_hub_plaza", "DividerPath_" .. tostring(k) .. " hub Texture missing")
		near(a.tex.u, 16, 0.001, "DividerPath_" .. tostring(k) .. " U")
		near(a.tex.v, 16, 0.001, "DividerPath_" .. tostring(k) .. " V")
		check(gridOk(a), "DividerPath_" .. tostring(k) .. " off the hub grid")
		check(a.tex.content ~= nil and string.find(a.tex.content, QcTerrainV81S2.HubTextureAsset, 1, true) ~= nil, "DividerPath_" .. tostring(k) .. " TextureContent")
		near(a.y + a.sy / 2, 16.16, 0.002, "DividerPath_" .. tostring(k) .. " after top 16.16")
	end
end)

test("qcterrainv81s2: validators fail before and pass after", function()
	local beforeRes = QcTerrainV81S2.validate(beforeSnap)
	local beforeBad = 0
	for _, r in ipairs(beforeRes) do
		if not r.ok then
			beforeBad += 1
		end
	end
	check(beforeBad >= 20, string.format("before validators failing = %d, expected >= 20", beforeBad))
	local afterRes = QcTerrainV81S2.validate(afterSnap)
	local afterBad = 0
	local sample = ""
	for _, r in ipairs(afterRes) do
		if not r.ok then
			afterBad += 1
			sample = sample .. "; " .. r.msg
		end
	end
	check(afterBad == 0, string.format("after validators failing = %d%s", afterBad, sample))
end)

test("qcterrainv81s2: budget holds (1967 workspace, 2863 total, 2887 proxies; worst case +9 = 2896)", function()
	local budget = require("../perfv81/PlaceV81").budget(game, 896)
	-- Guardian QC V81 stage 3 (0.107.0) hands back 10 old nest parts per zone and adds 9 new ones
	-- plus 1 summary board: workspace 1,972 -> 1,967 (-5).
	check(budget.workspaceParts == 1967, string.format("workspace parts %d ~= 1967", budget.workspaceParts))
	check(budget.partsTotal == 2863, string.format("parts total %d ~= 2863", budget.partsTotal))
	check(budget.drawCallProxies == 2887, string.format("proxies %d ~= 2887", budget.drawCallProxies))
	check(budget.partsTotal <= 3000 and budget.drawCallProxies <= 3000, "over 3000 cap")
	check(budget.drawCallProxies + 9 <= 3000, "worst case with 9 Texture children over 3000 cap")
	check(budget.drawCallProxies + 1 == 2888, "peak with the transient pickup ring host = 2888")
end)

test("qcterrainv81s2: deliverables exist (stage 2 module, apply script, check script, stage 2 doc text)", function()
	check(exists(QCDIR .. "/QcTerrainV81S2.luau"), "missing stage 2 module")
	check(exists(QCDIR .. "/apply_qcterrainv81_s2.luau"), "missing stage 2 apply script")
	check(exists(QCDIR .. "/check_qcterrainv81_s2.luau"), "missing stage 2 check script")
	check(exists(DOC_PATH), "missing " .. DOC_PATH)
	local doc = fs.readFile(DOC_PATH)
	check(string.find(doc, "V81-QC-T-S2", 1, true) ~= nil, "doc missing stage 2 marker")
	check(string.find(doc, "Stage 2", 1, true) ~= nil, "doc missing stage 2 section")
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
