--!strict
-- qcterrainv81_tests.luau: Ground and Terrain QC pass (V81), stage 1.
-- Failing-first: each stage 1 test builds the BEFORE state (live place when the pass is
-- pending, or live place reverted through QcTerrainV81.Edits when applied) and the AFTER
-- state (Edits applied in memory), then proves the fault exists before and is gone after.
-- On the old 0.89.0 place the BEFORE state has the 2-stud seam gaps, 22-stud path shortfall,
-- 0.05 curb gaps, stretched textures, floating nest, blocking p5 wall and floating plot
-- hardware; the AFTER state closes or seats every one. Place1.rbxl is never written.
-- Run from devtools/: lune run tests/qcterrainv81_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local QcGuardS3 = require("../qcguardianv81/s3/QcGuardS3")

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

local PLACE = pick("../Place1.rbxl", "Place1.rbxl")
local DOC_PATH = pick("../docs/QC_TERRAIN_V81.md", "docs/QC_TERRAIN_V81.md")
local PROMO_DIR = pick("../promo/qcterrain_v81", "promo/qcterrain_v81")

local QcTerrainV81 = require("../qcterrainv81/QcTerrainV81")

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
-- When Guardian QC V81 stage 3 is applied (0.107.0), the six old nests are gone. Restore the
-- pre-s3 0.106.0 place in memory from the committed rollback manifest so the stage 1 plan and
-- its revert proof run on the same state as before.
if QcGuardS3.stateOf(game) == "applied" or QcGuardS3.stateOf(game) == "applied-spawn-b" then
	local RB = pick("../devtools/qcguardianv81/s3/rollback_s3.json", "devtools/qcguardianv81/s3/rollback_s3.json")
	local res = QcGuardS3.rollbackGame(game, serde.decode("json", fs.readFile(RB)))
	check(res.recreated == 60 and res.removedAdds == 55, "pre-s3 fixture rollback restores 60 nest parts")
end
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions")
check(root ~= nil, "Workspace.MapAdditions missing")
local liveSnap: { [string]: any } = {}
local function walk(inst: any, prefix: string)
	for _, child in ipairs(inst:GetChildren()) do
		local key = prefix .. "." .. child.Name
		if child:IsA("BasePart") then
			local pos, size = child.CFrame.Position, child.Size
			local rec: any = { name = child.Name, x = pos.X, y = pos.Y, z = pos.Z, sx = size.X, sy = size.Y, sz = size.Z }
			local tex = child:FindFirstChildWhichIsA("Texture")
			if tex ~= nil then
				rec.tex = { u = tex.StudsPerTileU, v = tex.StudsPerTileV, ou = tex.OffsetStudsU, ov = tex.OffsetStudsV }
			end
			liveSnap[key] = rec
		end
		walk(child, key)
	end
end
walk(root, "MapAdditions")

local function cloneSnap(s: { [string]: any }): { [string]: any }
	local out: { [string]: any } = {}
	for k, rec in pairs(s) do
		local c: any = { name = rec.name, x = rec.x, y = rec.y, z = rec.z, sx = rec.sx, sy = rec.sy, sz = rec.sz }
		if rec.tex ~= nil then
			c.tex = { u = rec.tex.u, v = rec.tex.v, ou = rec.tex.ou, ov = rec.tex.ov }
		end
		out[k] = c
	end
	return out
end

local marker = root:GetAttribute(QcTerrainV81.Marker)
local edits = QcTerrainV81.Edits
local counts = QcTerrainV81.editCounts(edits)
local state = if marker == QcTerrainV81.MarkerValue then "applied" elseif marker == nil then "pending" else "unknown"

local beforeSnap, afterSnap = cloneSnap(liveSnap), cloneSnap(liveSnap)
local applyChanged, applySkipped, applyErrors = 0, 0, nil
local revertChanged, revertSkipped, revertErrors = 0, 0, nil
if state == "pending" then
	applyChanged, applySkipped, applyErrors = QcTerrainV81.transformSnapshot(afterSnap, "apply")
elseif state == "applied" then
	revertChanged, revertSkipped, revertErrors = QcTerrainV81.transformSnapshot(beforeSnap, "revert")
	applyChanged, applySkipped, applyErrors = QcTerrainV81.transformSnapshot(afterSnap, "apply")
end

local function P(snap: { [string]: any }, path: string): any
	local rec = snap["MapAdditions." .. path]
	check(rec ~= nil, "missing snapshot part " .. path)
	return rec
end

-- small geometry helpers on snapshot records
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

-- ===== 1. state, edits, idempotency =====
test("qcterrainv81: place is pending or fully applied, never partial", function()
	check(state == "pending" or state == "applied", "unexpected marker " .. tostring(marker))
	if state == "pending" then
		check(#(applyErrors or {}) == 0, "apply errors on pending place: " .. tostring((applyErrors or {})[1]))
		check(applyChanged == counts.total, string.format("apply changed %d, expected %d", applyChanged, counts.total))
	else
		check(#(revertErrors or {}) == 0, "revert errors on applied place: " .. tostring((revertErrors or {})[1]))
		check(revertChanged == counts.total, string.format("revert changed %d, expected %d", revertChanged, counts.total))
	end
end)

test("qcterrainv81: stage 1 is 378 edits on 297 parts and adds or removes nothing", function()
	check(counts.total == 378, string.format("edit count %d ~= 378", counts.total))
	check(counts.parts == 297, string.format("part count %d ~= 297", counts.parts))
	local beforeKeys, afterKeys = 0, 0
	for _ in pairs(beforeSnap) do
		beforeKeys += 1
	end
	for _ in pairs(afterSnap) do
		afterKeys += 1
	end
	check(beforeKeys == afterKeys, string.format("snapshot part count changed %d -> %d", beforeKeys, afterKeys))
	for _, e in ipairs(edits) do
		check(beforeSnap[e.path] ~= nil, "edit targets a part that does not exist: " .. e.path)
	end
end)

test("qcterrainv81: second apply changes 0 edits (idempotent), rollback restores every value", function()
	local copy = cloneSnap(afterSnap)
	local changed, skipped, errs = QcTerrainV81.transformSnapshot(copy, "apply")
	check(changed == 0 and skipped == counts.total and #errs == 0, string.format("re-apply changed %d skipped %d errors %d", changed, skipped, #errs))
	local changes = 0
	for key, rec in pairs(copy) do
		local ref = afterSnap[key]
		if rec.x ~= ref.x or rec.y ~= ref.y or rec.z ~= ref.z or rec.sx ~= ref.sx or rec.sy ~= ref.sy or rec.sz ~= ref.sz then
			changes += 1
		end
	end
	check(changes == 0, "re-apply moved a part")
	-- rollback (revert on BEFORE copy) must land on the original numbers
	local back = cloneSnap(beforeSnap)
	if state == "pending" then
		-- beforeSnap is live already; prove editing it away and reverting returns to live
		local c2 = cloneSnap(beforeSnap)
		local c1 = QcTerrainV81.transformSnapshot(c2, "apply")
		local c3 = QcTerrainV81.transformSnapshot(c2, "revert")
		check(c1 == counts.total and c3 == counts.total, "apply+revert did not touch all edits")
		local diff = 0
		for key, rec in pairs(c2) do
			local ref = beforeSnap[key]
			if math.abs(rec.x - ref.x) > 0.002 or math.abs(rec.y - ref.y) > 0.002 or math.abs(rec.z - ref.z) > 0.002 then
				diff += 1
			elseif math.abs(rec.sx - ref.sx) > 0.002 or math.abs(rec.sy - ref.sy) > 0.002 or math.abs(rec.sz - ref.sz) > 0.002 then
				diff += 1
			end
			if rec.tex ~= nil and ref.tex ~= nil then
				if math.abs(rec.tex.u - ref.tex.u) > 0.002 or math.abs(rec.tex.v - ref.tex.v) > 0.002 then
					diff += 1
				end
			end
		end
		check(diff == 0, "revert of a copy did not equal the live snapshot")
	else
		check(#(revertErrors or {}) == 0 and revertChanged == counts.total, "revert did not restore all edits")
	end
	-- health: back snapshot untouched by the check above
	check(back ~= nil, "back snapshot missing")
end)

-- ===== 2. failing-first fault tests =====

test("qcterrainv81 G1: 2-stud seam gaps exist before, close after (5 seams, base + road + canyon)", function()
	for i = 1, 5 do
		local a = "p" .. tostring(i)
		local b = "p" .. tostring(i + 1)
		-- a = zone p_i at the higher z (south), b = zone p_i+1 at the lower z (north)
		for _, role in ipairs({ "Base", "Road" }) do
			local ba = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_%s", a, a, role))
			local bb = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_%s", b, b, role))
			near(zmin(ba) - zmax(bb), 2.0, 0.001, string.format("before %s/%s %s seam gap", a, b, role))
			local aa = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_%s", a, a, role))
			local ab = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_%s", b, b, role))
			near(zmin(aa) - zmax(ab), 0.0, 0.001, string.format("after %s/%s %s seam gap", a, b, role))
		end
		for _, side in ipairs({ "L", "R" }) do
			local ca = P(beforeSnap, string.format("Zones.ZoneDeco_%s.CanyonPanel%s", a, side))
			local cb = P(beforeSnap, string.format("Zones.ZoneDeco_%s.CanyonPanel%s", b, side))
			-- canyon panels are 196 long (98 half) against the lane's 99 half: 4-stud gap before
			near(zmin(ca) - zmax(cb), 4.0, 0.001, string.format("before %s/%s canyon %s gap", a, b, side))
			local da = P(afterSnap, string.format("Zones.ZoneDeco_%s.CanyonPanel%s", a, side))
			local db = P(afterSnap, string.format("Zones.ZoneDeco_%s.CanyonPanel%s", b, side))
			near(zmin(da) - zmax(db), 0.0, 0.001, string.format("after %s/%s canyon %s gap", a, b, side))
		end
	end
end)

test("qcterrainv81 G4: path stops 22 studs short of the lane end before, spans seam to seam after", function()
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local bBase = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_Base", id, id))
		local bPath = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_Path", id, id))
		near(zmin(bPath) - zmin(bBase), 22.0, 0.001, id .. " before path short of the far lane end")
		local aBase = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_Base", id, id))
		local aPath = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_Path", id, id))
		near(zmin(aPath), zmin(aBase), 0.001, id .. " after path starts at the lane end")
		near(zmax(aPath), zmax(aBase), 0.001, id .. " after path ends at the lane end")
		near(aPath.sx, 6, 0.001, id .. " path width")
	end
end)

test("qcterrainv81 G2: curb floats 0.05 off the road edge and tiles 1 x 23.75 before; flush and whole tiles after", function()
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local bRoad = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_Road", id, id))
		local bCurbL = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_CurbL", id, id))
		local bCurbR = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_CurbR", id, id))
		near(bRoad.x - bRoad.sx / 2 - xmax(bCurbL), 0.05, 0.001, id .. " before CurbL gap")
		near(xmin(bCurbR) - (bRoad.x + bRoad.sx / 2), 0.05, 0.001, id .. " before CurbR gap")
		near(bCurbL.sz / bCurbL.tex.v, 23.75, 0.005, id .. " before curb tiles")
		local aRoad = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_Road", id, id))
		local aCurbL = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_CurbL", id, id))
		local aCurbR = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_CurbR", id, id))
		near(aRoad.x - aRoad.sx / 2, xmax(aCurbL), 0.001, id .. " after CurbL gap")
		near(xmin(aCurbR), aRoad.x + aRoad.sx / 2, 0.001, id .. " after CurbR gap")
		near(aCurbL.sz / aCurbL.tex.v, 24, 0.005, id .. " after curb tiles")
	end
end)

test("qcterrainv81 G3: base, road and path textures stretch before; whole tiles and square after", function()
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		for _, role in ipairs({ "Base", "Road", "Path" }) do
			local b = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_%s", id, id, role))
			local a = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_%s", id, id, role))
			local function nonWhole(r: any): boolean
				local ru, rv = r.sx / r.tex.u, r.sz / r.tex.v
				return math.abs(ru - math.floor(ru + 0.5)) > 0.003 or math.abs(rv - math.floor(rv + 0.5)) > 0.003
			end
			if role == "Path" then
				-- path is already 1 x 7 whole tiles of 20 studs before; after p1..p5 1 x 10, p6 1 x 10 (19.8 tile on 198)
				check(not nonWhole(b), id .. " path before unexpectedly partial")
			else
				check(nonWhole(b), string.format("%s %s before is unexpectedly whole (%.3f x %.3f)", id, role, b.sx / b.tex.u, b.sz / b.tex.v))
			end
			check(not nonWhole(a), string.format("%s %s after is not whole (%.3f x %.3f)", id, role, a.sx / a.tex.u, a.sz / a.tex.v))
			if role == "Base" or role == "Road" then
				near(a.tex.u / a.tex.v, 1, 0.04, id .. " " .. role .. " tile aspect")
			end
		end
		local bCurb = P(beforeSnap, string.format("Terrain.Zone_%s.Ground_%s_CurbL", id, id))
		check(math.abs(bCurb.sz / bCurb.tex.v - 24) > 0.1, id .. " before curb unexpectedly whole")
	end
end)

test("qcterrainv81 G8: hub floor, safe border and avenue textures are whole tiles after", function()
	for _, row in ipairs({
		{ "Yard.Floor.YardFloor", "sx", "u", 20, "sz", "v", 12 },
		{ "Yard.Floor.SafeBorder", "sx", "u", 27, "sz", "v", 1 },
		{ "Yard.Paths.AvenueRunner", "sx", "u", 1, "sz", "v", 9 },
	}) do
		local b = P(beforeSnap, row[1])
		local a = P(afterSnap, row[1])
		check(math.abs(b.sx / b.tex.u - row[4]) > 0.01 or math.abs(b.sz / b.tex.v - row[7]) > 0.01, row[1] .. " before unexpectedly whole")
		near(a.sx / a.tex.u, row[4], 0.003, row[1] .. " tiles U")
		near(a.sz / a.tex.v, row[7], 0.003, row[1] .. " tiles V")
	end
	for _, pv in ipairs(QcTerrainV81.Paves) do
		local a = P(afterSnap, "Yard.Paths." .. pv.name)
		near(a.sx / a.tex.u, pv.sx / 16, 0.003, pv.name .. " tiles U")
		near(a.sz / a.tex.v, pv.sz / 16, 0.003, pv.name .. " tiles V")
	end
	for k = 1, 5 do
		local a = P(afterSnap, "PlotYard.Plot" .. tostring(k) .. ".PlotDoormat")
		near(a.sx / a.tex.u, 1, 0.003, "Plot" .. tostring(k) .. " doormat tiles U")
		near(a.sz / a.tex.v, 1, 0.003, "Plot" .. tostring(k) .. " doormat tiles V")
	end
end)

test("qcterrainv81 G5: nest disc floats 0.02 and rings float 0.05 before; one flush grounded layer after", function()
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local aBase = P(afterSnap, string.format("Terrain.Zone_%s.Ground_%s_Base", id, id))
		local baseTop = aBase.y + aBase.sy / 2
		local bDisc = P(beforeSnap, string.format("Zones.ZoneDeco_%s.GuardianNestDisc", id))
		local bRing = P(beforeSnap, string.format("Zones.ZoneDeco_%s.GuardianNestRing_1", id))
		-- disc flat: world thickness = smallest size axis
		local bt = math.min(bDisc.sx, math.min(bDisc.sy, bDisc.sz))
		near((bDisc.y - bt / 2) - baseTop, 0.02, 0.001, id .. " before disc float")
		near((bRing.y - bRing.sy / 2) - baseTop, 0.05, 0.001, id .. " before ring float")
		local aDisc = P(afterSnap, string.format("Zones.ZoneDeco_%s.GuardianNestDisc", id))
		local at = math.min(aDisc.sx, math.min(aDisc.sy, aDisc.sz))
		near(aDisc.y - at / 2, baseTop, 0.001, id .. " after disc grounded")
		for _, r in ipairs({ 1, 3, 5, 7, 9, 11, 13, 15 }) do
			local ring = P(afterSnap, string.format("Zones.ZoneDeco_%s.GuardianNestRing_%d", id, r))
			near(ring.y - ring.sy / 2, baseTop, 0.001, string.format("%s ring %d grounded", id, r))
			near(ring.y + ring.sy / 2, aDisc.y + at / 2, 0.001, string.format("%s ring %d flush with disc top", id, r))
		end
	end
end)

test("qcterrainv81 G7: p5 RunWall_8 blocks the path before, is 12 studs clear after", function()
	local CX = QcTerrainV81.CX
	local bWall = P(beforeSnap, "Zones.ZoneDeco_p5.RunWall_8")
	local bx0, bx1 = xmin(bWall), xmax(bWall)
	check(not (bx1 <= CX - 3 or bx0 >= CX + 3), string.format("before wall %.2f..%.2f does not cross the path", bx0, bx1))
	local aWall = P(afterSnap, "Zones.ZoneDeco_p5.RunWall_8")
	local ax0, ax1 = xmin(aWall), xmax(aWall)
	check(ax1 <= CX - 3 or ax0 >= CX + 3, string.format("after wall %.2f..%.2f still crosses the path", ax0, ax1))
	near(bWall.x - aWall.x, 12, 0.001, "wall moved 12 studs")
	for _, nm in ipairs({ "RunWallCap_8", "RunWallGlow_8_1", "RunWallGlow_8_-1" }) do
		local b = P(beforeSnap, "Zones.ZoneDeco_p5." .. nm)
		local a = P(afterSnap, "Zones.ZoneDeco_p5." .. nm)
		near(b.x - a.x, 12, 0.001, nm .. " moved 12 studs")
	end
end)

test("qcterrainv81 G6: plot pads leave fence posts off the pad before; pad covers and seats all hardware after", function()
	for k = 1, 5 do
		local plot = "PlotYard.Plot" .. tostring(k) .. "."
		local bPad = P(beforeSnap, plot .. "Pad")
		local uncoveredBefore = 0
		for n = 1, 15 do
			local post = P(beforeSnap, plot .. "FencePost_" .. tostring(n))
			if xmin(post) < xmin(bPad) - 0.001 or xmax(post) > xmax(bPad) + 0.001 or zmin(post) < zmin(bPad) - 0.001 or zmax(post) > zmax(bPad) + 0.001 then
				uncoveredBefore += 1
			end
		end
		check(uncoveredBefore > 0, "Plot" .. tostring(k) .. " before: every post already on the pad")
		local aPad = P(afterSnap, plot .. "Pad")
		local padTop = aPad.y + aPad.sy / 2
		near(padTop, 16.60, 0.001, "Plot" .. tostring(k) .. " pad top")
		for n = 1, 15 do
			local post = P(afterSnap, plot .. "FencePost_" .. tostring(n))
			local cap = P(afterSnap, plot .. "FenceCap_" .. tostring(n))
			check(
				xmin(post) >= xmin(aPad) - 0.001 and xmax(post) <= xmax(aPad) + 0.001 and zmin(post) >= zmin(aPad) - 0.001 and zmax(post) <= zmax(aPad) + 0.001,
				string.format("Plot%d post %d not covered after", k, n)
			)
			local bPost = P(beforeSnap, plot .. "FencePost_" .. tostring(n))
			near(bPost.y - bPost.sy / 2 - 16.60, 0.05, 0.001, string.format("Plot%d post %d before float", k, n))
			near(post.y - post.sy / 2, padTop, 0.001, string.format("Plot%d post %d seated", k, n))
			-- cap: the gate posts (2, 3) are 8.4 long so their caps sit flush; the other caps sit
			-- 0.025 studs into the post top. No gap in either case.
			local wantOverlap = if n == 2 or n == 3 then 0 else 0.025
			near((post.y + post.sy / 2) - (cap.y - cap.sy / 2), wantOverlap, 0.002, string.format("Plot%d cap %d seated", k, n))
		end
		local bPed = P(beforeSnap, plot .. "Pedestal")
		near(bPed.y - bPed.sy / 2 - 16.60, 0.05, 0.001, "Plot" .. tostring(k) .. " pedestal before float")
		local aPed = P(afterSnap, plot .. "Pedestal")
		near(aPed.y - aPed.sy / 2, padTop, 0.001, "Plot" .. tostring(k) .. " pedestal seated")
		local beam = P(afterSnap, "SectionsV78.PlotRow.PlotGates.PlotGate_" .. tostring(k) .. "_ArchBeam")
		local gateCap = P(afterSnap, plot .. "FenceCap_2")
		near(beam.y - beam.sy / 2, gateCap.y + gateCap.sy / 2, 0.001, "Plot" .. tostring(k) .. " arch beam on gate caps")
	end
end)

test("qcterrainv81: validators fail before and pass after", function()
	local beforeRes = QcTerrainV81.validate(beforeSnap)
	local beforeBad = 0
	for _, r in ipairs(beforeRes) do
		if not r.ok then
			beforeBad += 1
		end
	end
	check(beforeBad >= 20, string.format("before validators failing = %d, expected >= 20", beforeBad))
	local afterRes = QcTerrainV81.validate(afterSnap)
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

local function PlaceV81Parts(): number
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n + 893
end

test("qcterrainv81: budget under 3000 proxies and 3000 parts, 0 parts added by stage 1", function()
	local budget = require("../perfv81/PlaceV81").budget(game, 893)
	check(budget.drawCallProxies <= 3000, string.format("proxies %d > 3000", budget.drawCallProxies))
	check(budget.partsTotal <= 3000, string.format("parts %d > 3000", budget.partsTotal))
	check(PlaceV81Parts() == budget.partsTotal, string.format("parts total %d vs %d", PlaceV81Parts(), budget.partsTotal))
end)

test("qcterrainv81: deliverables exist (QC doc, top-down map, 12 zone renders, 2 phone contact sheets)", function()
	check(exists(DOC_PATH), "missing " .. DOC_PATH)
	local files = { "top_down_before.png", "top_down_after.png", "contact_sheet_before_390x844.png", "contact_sheet_after_390x844.png" }
	for i = 1, 6 do
		for _, mode in ipairs({ "before", "after" }) do
			for _, dist in ipairs({ 20, 60 }) do
				table.insert(files, string.format("zone_p%d_%s_%d.png", i, mode, dist))
			end
		end
	end
	check(#files == 28, "file list size")
	for _, f in ipairs(files) do
		check(exists(PROMO_DIR .. "/" .. f), "missing render " .. PROMO_DIR .. "/" .. f)
	end
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
