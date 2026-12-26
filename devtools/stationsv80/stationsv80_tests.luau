--!strict
-- stationsv80_tests.luau: 0.80.0 Economy Stations Look Pass (STATIONS_V80).
-- Reads ../Place1.rbxl read-only (or arg[1]) and applies the 0.80.0 spec IN MEMORY on a copy.
-- Works before the publisher applies (in-memory apply) and after (the place is already marked).
-- Run from devtools/:
--   lune run stationsv80/stationsv80_tests.luau                  (reads ../Place1.rbxl)
--   lune run stationsv80/stationsv80_tests.luau /tmp/copy.rbxl   (explicit place path)

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Apply = require("./StationsV80Apply")

local PLACE = process.args[1] or "../Place1.rbxl"
local DATA: any = serde.decode("json", fs.readFile("stationsv80/stations_v80.json"))
local BEFORE: any = serde.decode("json", fs.readFile("stationsv80/scene_before.json"))
local VERSION = DATA.version
local MARKER = DATA.marker
local R15_HEIGHT = 5.4572
local CAP = 3000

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

local function approx(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.02)
end

local function resolve(base: any, rel: string): any?
	local cur: any = base
	for seg in string.gmatch(rel, "[^/]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function under(container: any, name: string): { any }
	local out = {}
	for _, c in ipairs(container:GetChildren()) do
		if c.Name == name then
			table.insert(out, c)
		end
	end
	return out
end

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function fresh(): any
	return roblox.deserializePlace(fs.readFile(PLACE))
end

local function wsOf(g: any): any
	return g:GetService("Workspace")
end

local function applyInMemory(g: any, data: any?): any
	return Apply.apply(g, data or DATA, { dryRun = false })
end

-- Station parts: home direct/indirect BaseParts + companion BaseParts, each tagged with its full path.
type Tagged = { part: any, path: string, rel: string, hidden: boolean }
local function stationParts(ws: any, st: any): { Tagged }
	local out: { Tagged } = {}
	local home = resolve(ws, st.home)
	if home ~= nil then
		for _, d in ipairs(home:GetDescendants()) do
			if d:IsA("BasePart") then
				local rel = string.sub(d:GetFullName(), #home:GetFullName() + 2)
				table.insert(out, {
					part = d,
					path = st.home .. "/" .. string.gsub(rel, "%.", "/"),
					rel = rel,
					hidden = table.find(st.hiddenFromBounds, rel) ~= nil,
				})
			end
		end
	end
	for _, comp in ipairs(st.companions) do
		local c = resolve(ws, comp)
		if c ~= nil then
			if c:IsA("BasePart") then
				table.insert(out, { part = c, path = comp, rel = "", hidden = false })
			end
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("BasePart") then
					local rel = string.sub(d:GetFullName(), #c:GetFullName() + 2)
					table.insert(out, {
						part = d,
						path = comp .. "/" .. string.gsub(rel, "%.", "/"),
						rel = rel,
						hidden = false,
					})
				end
			end
		end
	end
	return out
end

type Box = { min: { number }, max: { number } }
local function aabbOf(part: any): Box
	local cf, s = part.CFrame, part.Size
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * s.X * 0.5 + math.abs(u.X) * s.Y * 0.5 + math.abs(l.X) * s.Z * 0.5
	local ey = math.abs(r.Y) * s.X * 0.5 + math.abs(u.Y) * s.Y * 0.5 + math.abs(l.Y) * s.Z * 0.5
	local ez = math.abs(r.Z) * s.X * 0.5 + math.abs(u.Z) * s.Y * 0.5 + math.abs(l.Z) * s.Z * 0.5
	local p = cf.Position
	return {
		min = { p.X - ex, p.Y - ey, p.Z - ez },
		max = { p.X + ex, p.Y + ey, p.Z + ez },
	}
end

local function boundsOf(tagged: { Tagged }): any
	local lo = { 1e9, 1e9, 1e9 }
	local hi = { -1e9, -1e9, -1e9 }
	local count = 0
	for _, t in ipairs(tagged) do
		local b = aabbOf(t.part)
		for i = 1, 3 do
			lo[i] = math.min(lo[i], b.min[i])
			hi[i] = math.max(hi[i], b.max[i])
		end
		count += 1
	end
	return { min = lo, max = hi, size = { hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3] }, count = count }
end

-- Perf Headroom V81 (0.87.0) removes these runtime-replaced fallback parts (76 total).
-- The 0.80 markers and surviving station parts stay; only the fallback copies are gone.
local PERF_DELETED: { [string]: boolean } = {}
local function addPerfDeleted(prefix: string, names: { string })
	for _, n in ipairs(names) do
		PERF_DELETED[prefix .. n] = true
	end
end
addPerfDeleted("MapAdditions/RebirthAltar/", {
	"AltarBowlRim", "AltarDaisHigh", "AltarDaisLow", "AltarStem", "ApproachLanternL", "ApproachLanternR",
	"DaisStep2", "DaisTrimHigh", "DaisTrimLow", "ShrineLanternSeatL", "ShrineLanternSeatR", "ShrineLintel",
	"ShrinePillarGlowL", "ShrinePillarGlowR", "ShrinePillarL", "ShrinePillarR", "ShrineRoofBeam", "ShrineRoofGlow",
})
addPerfDeleted("MapAdditions/HelperStand/", {
	"CounterTrim", "CounterTrimLow", "HelpAwning", "HelpPostL", "HelpPostR", "HelpRoof", "HelpRoofTrim",
	"TierOrb1", "TierOrb2", "TierOrb3",
})
for plot = 1, 5 do
	addPerfDeleted(string.format("MapAdditions/PlotYard/Plot%d/Treadmill/", plot), {
		"Console", "ConsoleScreen", "RailL", "RailPostL", "RailPostR", "RailR", "Slat1", "Slat2",
	})
end
addPerfDeleted("MapAdditions/Yard/Props/UpgradeBoardModel/", {
	"BoardFrameTop", "BoardGlow", "BoardGlow2", "BoardLegL", "BoardLegR", "BoardSlab", "BoardStep", "BoardTop",
})

-- Bounds/counts after PerfV81 removes the fallback parts inside the station envelopes.
local PERF_AFTER: { [string]: any } = {
	rebirth_altar = { tagged = 6, visible = 4, size = { 4.27, 8.09, 5.54 }, top = 27.40, maxHeight = 11.24 },
	helper_stand = { tagged = 4, visible = 4, size = { 8.60, 9.24, 3.35 }, top = 25.40, maxHeight = 9.24 },
	upgrade_board = { tagged = 4, visible = 3, size = { 1.40, 12.90, 6.20 }, top = 29.00, maxHeight = 12.90 },
}
for plot = 1, 5 do
	PERF_AFTER["treadmill_deck_" .. plot] = { tagged = 10, visible = 3, size = { 9.00, 0.60, 5.36 }, top = 16.70, maxHeight = 0.60 }
end

-- Shared state: the place as read, and the applied result (in memory).
local readGame = fresh()
local readRoot = wsOf(readGame):FindFirstChild("MapAdditions") :: any
local preApplied = readRoot ~= nil and readRoot:GetAttribute(MARKER) == VERSION
local PERF_V81 = readRoot ~= nil and readRoot:GetAttribute("PerfV81") ~= nil
-- Guardian QC V81 stage 3 (0.107.0): nests rebuilt 10 -> 9 parts each plus 1 safe-room board (-5 parts net).
local GUARDIAN_S3 = readGame:GetService("ReplicatedStorage"):GetAttribute("QcGuardianV81S3") == "V81-QC-G3"
local function perfDeleted(path: string): boolean
	return PERF_V81 and PERF_DELETED[path] == true
end

-- QcStationsV81S2 (0.103.0) edits and adds stock trim parts on the same station homes.
local STATIONS_APPLIED = readGame:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S2") == "V81-QC-S2"
local STATION_OVERRIDE: { [string]: any } = {}
local STATION_EDITED: { [string]: boolean } = {}
local STATION_ADD = {
	helper_stand = 8,
	rebirth_altar = 5,
	upgrade_board = 4,
	treadmill_deck_1 = 2,
	treadmill_deck_2 = 2,
	treadmill_deck_3 = 2,
	treadmill_deck_4 = 2,
	treadmill_deck_5 = 2,
}
local function stationSlash(path: string): string
	local rel = string.gsub(path, "^Workspace%.MapAdditions%.", "MapAdditions.")
	return (string.gsub(rel, "%.", "/"))
end
if STATIONS_APPLIED then
	local sspec: any = serde.decode("json", fs.readFile("qcstationsv81/qcstations_v81.json"))
	for _, e in ipairs(sspec.stage1.partEdits) do
		local rel = stationSlash(e.path)
		STATION_EDITED[rel] = true
		local ov = STATION_OVERRIDE[rel] or {}
		if e.pos ~= nil then
			ov.x, ov.y, ov.z = e.pos[1], e.pos[2], e.pos[3]
		end
		if e.size ~= nil then
			ov.sx, ov.sy, ov.sz = e.size[1], e.size[2], e.size[3]
		end
		STATION_OVERRIDE[rel] = ov
	end
	for _, e in ipairs(sspec.stage2.partEdits) do
		local rel = stationSlash(e.path)
		STATION_EDITED[rel] = true
		local ov = STATION_OVERRIDE[rel] or {}
		if e.rgb ~= nil then
			ov.r, ov.g, ov.b = e.rgb[1], e.rgb[2], e.rgb[3]
		end
		if e.material ~= nil then
			ov.material = e.material
		end
		STATION_OVERRIDE[rel] = ov
	end
end

-- For marker-present idempotency checks, Apply validates every spec add part. Filter the
-- PerfV81-deleted fallback copies out of the idempotency copy of the spec only.
local APPLY_DATA = DATA
if PERF_V81 then
	local stations = {}
	for _, st in ipairs(DATA.stations) do
		local ns = table.clone(st)
		local adds, edits, locked = {}, {}, {}
		for _, a in ipairs(st.add) do
			if not PERF_DELETED[st.home .. "/" .. a.name] then
				table.insert(adds, a)
			end
		end
		for _, e in ipairs(st.edits) do
			if not PERF_DELETED[st.home .. "/" .. e.name] then
				table.insert(edits, e)
			end
		end
		for _, l in ipairs(st.locked or {}) do
			if not PERF_DELETED[l] then
				table.insert(locked, l)
			end
		end
		ns.add = adds
		ns.edits = edits
		ns.locked = locked
		ns.counts = table.clone(st.counts)
		ns.counts.new = #adds
		ns.counts.edited = #edits
		stations[#stations + 1] = ns
	end
	APPLY_DATA = table.clone(DATA)
	APPLY_DATA.stations = stations
end

local appliedGame = fresh()
local appliedRes = applyInMemory(appliedGame, APPLY_DATA)
local appliedWs = wsOf(appliedGame)
local appliedRoot = appliedWs:FindFirstChild("MapAdditions") :: any

local function partFile(path: string): any?
	for _, p in ipairs(BEFORE.parts) do
		if p.path == path then
			return p
		end
	end
	return nil
end

-- collected sums from the spec
local sumAdd, sumRem, sumEdit = 0, 0, 0
local families: { [string]: boolean } = {}
local keys: { [string]: boolean } = {}
for _, st in ipairs(DATA.stations) do
	sumAdd += #st.add
	sumRem += #st.remove
	sumEdit += #st.edits
	families[st.family] = true
	keys[st.key] = true
end
local familyCount = 0
for _ in pairs(families) do
	familyCount += 1
end
local attrSum = 0
for _, st in ipairs(DATA.stations) do
	for _ in pairs(st.attrs or {}) do
		attrSum += 1
	end
end
-- station attrs + 17 station markers + 1 root marker + 3 container markers
local expectedAttrs = attrSum + 17 + 1 + #DATA.newContainers
local expectedChanges = sumAdd + sumRem + sumEdit + expectedAttrs + #DATA.newContainers

test("spec: 17 stations in 9 families, palette, under 60 new parts each", function()
	eq(#DATA.stations, 17, "station entries")
	eq(familyCount, 9, "station families")
	eq(#DATA.newContainers, 3, "new containers")
	eq(DATA.palette.navy1.hex, "#051428", "navy1 hex")
	eq(DATA.palette.navy2.hex, "#0a1932", "navy2 hex")
	eq(DATA.palette.cyan.hex, "#00d4ff", "cyan hex")
	eq(DATA.palette.blue.hex, "#1e90ff", "blue hex")
	eq(DATA.palette.navy1.rgb[1], 5, "navy1 r")
	eq(DATA.palette.navy1.rgb[2], 20, "navy1 g")
	eq(DATA.palette.navy1.rgb[3], 40, "navy1 b")
	eq(DATA.palette.navy2.rgb[1], 10, "navy2 r")
	eq(DATA.palette.navy2.rgb[2], 25, "navy2 g")
	eq(DATA.palette.navy2.rgb[3], 50, "navy2 b")

	local allowed: { [string]: boolean } = {}
	for _, v in pairs(DATA.palette) do
		if type(v) == "table" and type(v.rgb) == "table" then
			allowed[string.format("%d,%d,%d", v.rgb[1], v.rgb[2], v.rgb[3])] = true
		end
	end
	for _, key in ipairs({ "tier_common", "tier_rare", "tier_epic", "tier_legendary", "tier_mythic" }) do
		check(DATA.palette[key] ~= nil, "missing tier colour " .. key)
	end
	local validMat = { SmoothPlastic = true, Neon = true, Marble = true, Glass = true, Metal = true }

	for _, st in ipairs(DATA.stations) do
		check(keys[st.key], "duplicate key " .. st.key)
		keys[st.key] = nil
		check(#st.add <= 60, st.key .. " has more than 60 new parts")
		eq(st.counts.new, #st.add, st.key .. " counts.new")
		eq(st.counts.removed, #st.remove, st.key .. " counts.removed")
		eq(st.counts.edited, #st.edits, st.key .. " counts.edited")
		eq(st.counts.after, st.before.parts - #st.remove + #st.add, st.key .. " counts.after formula")
		eq(st.counts.net, st.counts.after - st.before.parts, st.key .. " counts.net formula")
		eq(st.after.parts, st.counts.after, st.key .. " after.parts")
		for _, a in ipairs(st.add) do
			local key = string.format("%d,%d,%d", a.r, a.g, a.b)
			check(allowed[key], string.format("%s/%s colour %s is outside the palette", st.key, a.name, key))
			check(validMat[a.material or "SmoothPlastic"], st.key .. "/" .. a.name .. " material")
			check((a.shape or "Block") == "Block" or a.shape == "Cylinder", st.key .. "/" .. a.name .. " shape")
		end
	end
	eq(sumAdd, DATA.budget.newParts, "budget newParts")
	eq(sumRem, DATA.budget.removedParts, "budget removedParts")
	eq(sumEdit, DATA.budget.editedParts, "budget editedParts")
	eq(sumAdd - sumRem, DATA.budget.netParts, "budget netParts")
end)

test("spec: budget arithmetic fits the 3,000 cap and 0.83.0 baseline", function()
	local b = DATA.budget
	eq(b.wsPartsBefore, 2086, "wsPartsBefore")
	eq(b.partsTotalBefore, 2979, "partsTotalBefore")
	eq(b.wsPartsAfter, b.wsPartsBefore + b.netParts, "wsPartsAfter")
	eq(b.partsTotalAfter, b.wsPartsAfter + b.runtimeParts, "partsTotalAfter")
	eq(b.drawCallProxiesAfter - b.drawCallProxiesBefore, b.netParts, "proxy delta = net parts (no new GUI)")
	eq(b.newSurfaceGuis, 0, "no new SurfaceGui")
	eq(b.newBillboardGuis, 0, "no new BillboardGui")
	eq(b.newAssetIds, 0, "no new asset ids")
	check(b.partsTotalAfter <= CAP, "partsTotalAfter over cap")
	check(b.drawCallProxiesAfter <= CAP, "proxiesAfter over cap")
	eq(b.headroomParts, CAP - b.partsTotalAfter, "headroomParts")
	eq(b.headroomProxies, CAP - b.drawCallProxiesAfter, "headroomProxies")
	check(b.headroomParts >= 10, "keep at least 10 parts headroom")
end)

test("dry run plans the pass and leaves the place untouched", function()
	local g = fresh()
	local ws = wsOf(g)
	local res = Apply.apply(g, APPLY_DATA, { dryRun = true })
	check(res.ok, "dry run errors: " .. table.concat(res.errors, "; "))
	if preApplied then
		eq(res.changes, 0, "already applied changes")
		eq(res.alreadyStations, 17, "already applied stations")
		eq(res.appliedStations, 0, "already applied new stations")
	else
		eq(res.created, sumAdd, "planned new parts")
		eq(res.removed, sumRem, "planned removed parts")
		eq(res.edited, sumEdit, "planned edited parts")
		eq(res.containers, 3, "planned containers")
		eq(res.appliedStations, 17, "planned stations")
		eq(res.alreadyStations, 0, "planned already")
		eq(res.attrs, expectedAttrs, "planned attrs")
		eq(res.changes, expectedChanges, "planned changes")
		check(resolve(ws, "MapAdditions/StationsV80") == nil, "dry run created StationsV80")
		check(resolve(ws, "MapAdditions/HelperStand/HelpPad") ~= nil, "dry run removed HelpPad")
		local hsStand = resolve(ws, "MapAdditions/HelperStand")
		check(hsStand ~= nil and hsStand:GetAttribute(MARKER) == nil, "dry run marked HelperStand")
	end
end)

test("apply in memory is exact and the second run writes nothing", function()
	if preApplied then
		check(appliedRes.ok, "apply errors: " .. table.concat(appliedRes.errors, "; "))
		eq(appliedRes.changes, 0, "place already marked, changes")
		eq(appliedRes.alreadyStations, 17, "already stations")
	else
		check(appliedRes.ok, "apply errors: " .. table.concat(appliedRes.errors, "; "))
		eq(appliedRes.created, sumAdd, "applied new parts")
		eq(appliedRes.removed, sumRem, "applied removed parts")
		eq(appliedRes.edited, sumEdit, "applied edited parts")
		eq(appliedRes.containers, 3, "applied containers")
		eq(appliedRes.appliedStations, 17, "applied stations")
		eq(appliedRes.alreadyStations, 0, "applied already")
		eq(appliedRes.attrs, expectedAttrs, "applied attrs")
		eq(appliedRes.changes, expectedChanges, "applied changes")
		local second = applyInMemory(appliedGame, APPLY_DATA)
		check(second.ok, "second apply errors: " .. table.concat(second.errors, "; "))
		eq(second.changes, 0, "second run changes")
		eq(second.created + second.removed + second.edited + second.containers, 0, "second run edits")
		eq(second.alreadyStations, 17, "second run already stations")
		eq(second.appliedStations, 0, "second run new stations")
	end
	local third = Apply.apply(appliedGame, APPLY_DATA, { dryRun = true })
	eq(third.changes, 0, "dry run after apply changes")
	eq(third.alreadyStations, 17, "dry run after apply already stations")
end)

test("every station sits at its exact path with its spec parts", function()
	for _, st in ipairs(DATA.stations) do
		local home = resolve(appliedWs, st.home)
		check(home ~= nil, "station home missing: " .. st.home)
		local wantClass = if st.kind == "Folder" then "Folder" else "Model"
		eq(home.ClassName, wantClass, st.home .. " class")
		eq(home:GetAttribute(MARKER), VERSION, st.home .. " marker")
		for _, a in ipairs(st.add) do
			local path = st.home .. "/" .. a.name
			if perfDeleted(path) then
				eq(#under(home, a.name), 0, st.key .. " fallback part removed by PerfV81: " .. a.name)
			else
				eq(#under(home, a.name), 1, st.key .. " part count " .. a.name)
				local p = home:FindFirstChild(a.name)
				check(p ~= nil and p:IsA("BasePart"), st.key .. " part is not a BasePart: " .. a.name)
				eq(p:GetAttribute(MARKER), VERSION, st.key .. "/" .. a.name .. " marker")
			end
		end
		for _, rn in ipairs(st.remove) do
			local left = under(home, rn)
			-- names that are also re-added keep exactly one new part
			local readd = false
			for _, a in ipairs(st.add) do
				if a.name == rn then
					readd = true
				end
			end
			local keptReadd = readd and not perfDeleted(st.home .. "/" .. rn)
			eq(#left, if keptReadd then 1 else 0, st.key .. " removed part still present: " .. rn)
		end
		for _, e in ipairs(st.edits) do
			local hits = under(home, e.name)
			if perfDeleted(st.home .. "/" .. e.name) then
				eq(#hits, 0, st.key .. " fallback edit part removed by PerfV81: " .. e.name)
			else
				eq(#hits, 1, st.key .. " edit part count " .. e.name)
				eq(hits[1]:GetAttribute(MARKER), VERSION, st.key .. "/" .. e.name .. " marker")
			end
		end
		for k, v in pairs(st.attrs or {}) do
			local want: any = v
			if v == "true" then
				want = true
			elseif v == "false" then
				want = false
			end
			eq(home:GetAttribute(k), want, st.key .. " attr " .. k)
		end
		for _, c in ipairs(st.companions) do
			check(resolve(appliedWs, c) ~= nil, "companion missing: " .. c)
		end
		for _, l in ipairs(st.locked) do
			if perfDeleted(l) then
				check(resolve(appliedWs, l) == nil, "locked fallback removed by PerfV81: " .. l)
			else
				check(resolve(appliedWs, l) ~= nil, "locked anchor missing: " .. l)
			end
		end
	end
	for _, c in ipairs(DATA.newContainers) do
		local inst = resolve(appliedWs, c.path)
		check(inst ~= nil, "new container missing: " .. c.path)
		eq(inst.ClassName, c.kind, c.path .. " class")
		eq(inst:GetAttribute(MARKER), VERSION, c.path .. " marker")
	end
end)

test("new parts match the spec: size, position, colour, material, shape, collide", function()
	for _, st in ipairs(DATA.stations) do
		local home = resolve(appliedWs, st.home)
		for _, a in ipairs(st.add) do
			local label = st.key .. "/" .. a.name
			if perfDeleted(st.home .. "/" .. a.name) then
				eq(home:FindFirstChild(a.name), nil, label .. " fallback removed by PerfV81")
				continue
			end
			local p = home:FindFirstChild(a.name)
			local ov = if STATIONS_APPLIED then STATION_OVERRIDE[st.home .. "/" .. a.name] else nil
			local ex, ey, ez = a.x, a.y, a.z
			local esx, esy, esz = a.sx, a.sy, a.sz
			local er, eg, eb = a.r, a.g, a.b
			local ematerial = a.material or "SmoothPlastic"
			if ov ~= nil then
				ex, ey, ez = ov.x or ex, ov.y or ey, ov.z or ez
				esx, esy, esz = ov.sx or esx, ov.sy or esy, ov.sz or esz
				er, eg, eb = ov.r or er, ov.g or eg, ov.b or eb
				ematerial = ov.material or ematerial
			end
			check(
				approx(p.Size.X, esx, 0.01) and approx(p.Size.Y, esy, 0.01) and approx(p.Size.Z, esz, 0.01),
				string.format(
					"%s size: expected %s got %s",
					label,
					tostring(roblox.Vector3.new(esx, esy, esz)),
					tostring(p.Size)
				)
			)
			local pos = p.CFrame.Position
			check(
				approx(pos.X, ex, 0.01) and approx(pos.Y, ey, 0.01) and approx(pos.Z, ez, 0.01),
				string.format(
					"%s position: expected (%.2f, %.2f, %.2f) got (%.2f, %.2f, %.2f)",
					label,
					ex,
					ey,
					ez,
					pos.X,
					pos.Y,
					pos.Z
				)
			)
			local c = p.Color
			check(
				approx(c.R * 255, er, 0.6) and approx(c.G * 255, eg, 0.6) and approx(c.B * 255, eb, 0.6),
				string.format("%s colour: expected (%d, %d, %d)", label, er, eg, eb)
			)
			eq(tostring(p.Material), "Enum.Material." .. ematerial, label .. " material")
			eq(tostring(p.Shape), "Enum.PartType." .. (a.shape or "Block"), label .. " shape")
			check(approx(p.Transparency, a.transparency or 0, 0.01), label .. " transparency")
			eq(p.CanCollide, a.collide == true, label .. " CanCollide")
			eq(p.Anchored, true, label .. " Anchored")
			eq(#p:GetChildren(), 0, label .. " must not carry children (no new prompts or GUIs)")
		end
	end
end)

test("bounding size and part count after match the spec for every station", function()
	for _, st in ipairs(DATA.stations) do
		local tagged = stationParts(appliedWs, st)
		local eff = if PERF_V81 and PERF_AFTER[st.key] ~= nil
			then PERF_AFTER[st.key]
			else { tagged = st.counts.after, visible = st.after.bounds.visibleParts, size = st.after.bounds.size, top = st.after.bounds.top, maxHeight = st.counts.maxHeightAboveGround }
		local extra = if STATIONS_APPLIED then (STATION_ADD[st.key] or 0) else 0
		eq(#tagged, eff.tagged + extra, st.key .. " part count after")
		eq(#tagged, eff.tagged + extra, st.key .. " after.parts")
		local visible: { Tagged } = {}
		for _, t in ipairs(tagged) do
			if not t.hidden and t.part.Transparency < 1 then
				table.insert(visible, t)
			end
		end
		eq(#visible, eff.visible + extra, st.key .. " visible part count")
		if STATIONS_APPLIED and extra > 0 then
			-- QcStationsV81S2 rebuilds these station envelopes; qcstationsv81/check_qcstationsv81.luau proves the new bounds and contacts.
			continue
		end
		local b = boundsOf(visible)
		for i = 1, 3 do
			check(
				approx(b.size[i], eff.size[i], 0.06),
				string.format("%s bounds axis %d: expected %.2f got %.2f", st.key, i, eff.size[i], b.size[i])
			)
		end
		check(
			approx(b.max[2], eff.top, 0.06),
			string.format("%s top: expected %.2f got %.2f", st.key, eff.top, b.max[2])
		)
		check(approx(b.max[2] - st.ground, eff.maxHeight, 0.06), st.key .. " max height above ground")
	end
end)

test("every station stays under 12 studs above its ground (locked 0.78 finial excepted)", function()
	-- 0.78 landmarks on the upgrade board are unchanged and taller than 12 studs above ground;
	-- every 0.80 part (new or edited) stays at or under ground + 12.
	local allowedTop: { [string]: number } = {
		["MapAdditions/SectionsV78/Stations/BoardFinial/BoardFinial"] = 29.0,
		["MapAdditions/Yard/Props/UpgradeBoardModel/BoardTop"] = 28.4,
	}
	for _, st in ipairs(DATA.stations) do
		for _, t in ipairs(stationParts(appliedWs, st)) do
			if t.part.Transparency < 1 and not t.hidden then
				local top = aabbOf(t.part).max[2]
				local cap = st.ground + 12.0 + 0.001
				local allowed = allowedTop[t.path]
				if allowed ~= nil then
					check(top <= allowed + 0.001, string.format("%s kept 0.78 part top %.2f", t.path, top))
					check(st.key == "upgrade_board", "unexpected allowed top on " .. t.path)
				else
					check(
						top <= cap,
						string.format("%s: %s top %.2f is over ground+12 (%.2f)", st.key, t.path, top, cap)
					)
				end
			end
		end
	end
end)

test("R15 scale: hand, eye and walk-under clearances", function()
	local function topOf(ws: any, path: string): number
		local p = resolve(ws, path)
		check(p ~= nil, "missing " .. path)
		return aabbOf(p).max[2]
	end
	local function bottomOf(ws: any, path: string): number
		local p = resolve(ws, path)
		check(p ~= nil, "missing " .. path)
		return aabbOf(p).min[2]
	end
	local function yOf(ws: any, path: string): number
		local p = resolve(ws, path)
		check(p ~= nil, "missing " .. path)
		return p.CFrame.Position.Y
	end
	local gAltar, gStand, gPlot, gBoard, gTrail, gStall = 16.16, 16.16, 16.10, 16.10, 16.16, 16.10

	-- helper stand: counter top and board bottom at R15 hand height (~3 studs above ground)
	check(topOf(appliedWs, "MapAdditions/HelperStand/CounterTop") - gStand >= 2.4, "helper counter top too low")
	check(topOf(appliedWs, "MapAdditions/HelperStand/CounterTop") - gStand <= 3.3, "helper counter top too high")
	check(bottomOf(appliedWs, "MapAdditions/HelperStand/Board") - gStand >= 2.4, "helper board bottom too low")
	check(bottomOf(appliedWs, "MapAdditions/HelperStand/Board") - gStand <= 3.3, "helper board bottom too high")
	-- treadmill: console screen at R15 eye line (~5 studs), console top below 5 studs above the deck.
	-- PerfV81 removes the static fallback Console/ConsoleScreen; runtime replaces them.
	for plot = 1, 5 do
		local base = string.format("MapAdditions/PlotYard/Plot%d/Treadmill/", plot)
		if perfDeleted(base .. "ConsoleScreen") then
			check(resolve(appliedWs, base .. "ConsoleScreen") == nil, "treadmill " .. plot .. " fallback ConsoleScreen removed")
			check(resolve(appliedWs, base .. "Console") == nil, "treadmill " .. plot .. " fallback Console removed")
		else
			local eye = yOf(appliedWs, base .. "ConsoleScreen") - gPlot
			check(eye >= 4.2 and eye <= 5.2, string.format("treadmill %d console screen at %.2f above ground", plot, eye))
			local consoleTop = topOf(appliedWs, base .. "Console") - gPlot
			check(consoleTop <= 5.0, string.format("treadmill %d console top %.2f above ground", plot, consoleTop))
		end
	end
	-- rebirth altar: orb centre near eye height, prompt sits on the orb
	local orb = yOf(appliedWs, "MapAdditions/RebirthAltar/CrystalOrb") - gAltar
	if STATIONS_APPLIED then
		-- QcStationsV81S2 seats the bowl on the flat dais and hovers the orb 0.25 studs over the bowl (centre 18.22).
		check(orb >= 1.9 and orb <= 2.3, string.format("altar orb at %.2f above ground", orb))
	else
		check(orb >= 4.5 and orb <= 6.0, string.format("altar orb at %.2f above ground", orb))
	end
	-- upgrade board: status window bottom above head height, readable from the lane
	check(
		bottomOf(appliedWs, "MapAdditions/Yard/Props/UpgradeBoardModel/BoardScreen") - gBoard >= R15_HEIGHT + 0.5,
		"board screen too low"
	)
	-- walk-under clearance: every roof, awning and lintel leaves room for a 5.4572-stud R15 + helmet
	local walkUnder = {
		{ "MapAdditions/HelperStand/HelpAwning", gStand },
		{ "MapAdditions/RebirthAltar/ShrineLintel", gAltar },
		{ "MapAdditions/StationsV80/TrailsStop/TrailRoof", gTrail },
		{ "MapAdditions/LaneProps/ManhwaStall_1/RoofRidge", gStall },
		{ "MapAdditions/LaneProps/ManhwaStall_2/RoofRidge", gStall },
	}
	for _, w in ipairs(walkUnder) do
		if perfDeleted(w[1]) then
			check(resolve(appliedWs, w[1]) == nil, w[1] .. " fallback removed by PerfV81")
		else
			local clear = bottomOf(appliedWs, w[1]) - w[2]
			check(
				clear >= R15_HEIGHT + 0.4,
				string.format("%s underside %.2f above ground, need %.2f", w[1], clear, R15_HEIGHT + 0.4)
			)
		end
	end
	-- helper station feet pad: locked Base top stays at 17.10 (1.0 above ground)
	for plot = 1, 5 do
		local base = string.format("MapAdditions/PlotYard/Plot%d/HelperStation/Base", plot)
		check(approx(topOf(appliedWs, base) - gPlot, 1.0, 0.02), "helper station base top " .. plot)
	end
end)

test("script contracts keep working: prompts, GUIs, treadmill parts, board screen, stalls", function()
	-- rebirth altar
	local orb = resolve(appliedWs, "MapAdditions/RebirthAltar/CrystalOrb")
	local orbPrompt = orb:FindFirstChild("RebirthAltarPrompt")
	check(orbPrompt ~= nil and orbPrompt.ClassName == "ProximityPrompt", "RebirthAltarPrompt missing")
	local anchor = resolve(appliedWs, "MapAdditions/RebirthAltar/AltarSignAnchor")
	check(
		anchor:FindFirstChild("AltarSign") ~= nil and anchor:FindFirstChild("AltarSign").ClassName == "BillboardGui",
		"AltarSign missing"
	)
	-- helper stand
	local hsBoard = resolve(appliedWs, "MapAdditions/HelperStand/Board")
	local hsPrompt, sgCount = nil, 0
	for _, c in ipairs(hsBoard:GetChildren()) do
		if c.ClassName == "ProximityPrompt" and c.Name == "HelperStandPrompt" then
			hsPrompt = c
		elseif c.ClassName == "SurfaceGui" then
			sgCount += 1
		end
	end
	check(hsPrompt ~= nil, "HelperStandPrompt on Board missing")
	eq(sgCount, 2, "HelperStand Board WindowGuis")
	local counter = resolve(appliedWs, "MapAdditions/HelperStand/Counter")
	local cPrompt = counter:FindFirstChild("HelperStandPrompt")
	check(cPrompt ~= nil and cPrompt.ClassName == "ProximityPrompt", "HelperStandPrompt on Counter missing")
	-- helper station
	for plot = 1, 5 do
		local base = string.format("MapAdditions/PlotYard/Plot%d/HelperStation/", plot)
		check(resolve(appliedWs, base .. "Base") ~= nil, "HelperStation Base missing " .. plot)
		check(resolve(appliedWs, base .. "BackPanel") ~= nil, "HelperStation BackPanel missing " .. plot)
		check(resolve(appliedWs, base .. "BoothHood") ~= nil, "HelperStation BoothHood missing " .. plot)
	end
	-- upgrade board
	local ub = "MapAdditions/Yard/Props/UpgradeBoardModel/"
	local post = resolve(appliedWs, ub .. "BoardPost")
	local upPrompt = post:FindFirstChild("UpgradeBoardPrompt")
	check(upPrompt ~= nil and upPrompt.ClassName == "ProximityPrompt", "UpgradeBoardPrompt missing")
	local sign = resolve(appliedWs, ub .. "BoardSign")
	check(
		sign:FindFirstChild("Label") ~= nil and sign:FindFirstChild("Label").ClassName == "BillboardGui",
		"BoardSign Label missing"
	)
	local screen = resolve(appliedWs, ub .. "BoardScreen")
	check(screen ~= nil and screen:IsA("BasePart"), "BoardScreen missing")
	eq(#screen:GetChildren(), 0, "BoardScreen must stay empty (PropClient adds BoardScreenGui at runtime)")
	check(screen.CFrame.LookVector.X > 0.9, "BoardScreen Front must face east (+X) toward the lane")
	-- treadmill (each plot)
	for plot = 1, 5 do
		local base = string.format("MapAdditions/PlotYard/Plot%d/Treadmill/", plot)
		local deck = resolve(appliedWs, base .. "TreadmillDeck")
		check(deck:FindFirstChild("TreadmillUpgradePrompt") ~= nil, "TreadmillUpgradePrompt missing " .. plot)
		check(resolve(appliedWs, base .. "PlateAnchor") ~= nil, "PlateAnchor missing " .. plot)
		for i = 1, 2 do
			local slat = resolve(appliedWs, base .. "Slat" .. i)
			if perfDeleted(base .. "Slat" .. i) then
				check(slat == nil, "Slat" .. i .. " fallback removed by PerfV81 " .. plot)
			else
				check(slat ~= nil, "Slat" .. i .. " missing " .. plot)
			end
		end
		for _, n in ipairs({
			"SideStripL",
			"SideStripR",
			"SpeedLine1",
			"SpeedLine2",
			"SpeedLine3",
			"SpeedLine4",
			"SpeedLine5",
			"SpeedLine6",
		}) do
			local p = resolve(appliedWs, base .. n)
			check(p ~= nil, n .. " missing " .. plot)
			eq(p:GetAttribute("V78Touched"), true, n .. " V78Touched " .. plot)
		end
		local console = resolve(appliedWs, base .. "Console")
		local cscreen = resolve(appliedWs, base .. "ConsoleScreen")
		if perfDeleted(base .. "Console") then
			check(console == nil and cscreen == nil, "treadmill fallback Console/ConsoleScreen removed by PerfV81 " .. plot)
		else
			check(cscreen.CFrame.Position.X < console.CFrame.Position.X, "ConsoleScreen must sit west of Console " .. plot)
			check(console.CFrame.Position.X > deck.CFrame.Position.X, "Console must sit east of the deck " .. plot)
			check(approx(aabbOf(console).min[2], aabbOf(deck).max[2], 0.03), "Console must stand on the deck top " .. plot)
		end
	end
	-- trails stop keeps its 0.78 SurfaceGui board
	local trail = resolve(appliedWs, "MapAdditions/SectionsV78/Stations/TrailsStop/TrailsStop")
	check(trail ~= nil, "TrailsStop board missing")
	local tGui = trail:FindFirstChild("V78TrailsStop")
	check(tGui ~= nil and tGui.ClassName == "SurfaceGui", "V78TrailsStop SurfaceGui missing")
	-- summon pads keep their 0.78 board and pads
	local summonBoard = resolve(appliedWs, "MapAdditions/SectionsV78/Stations/SummonPads/SummonBoard")
	check(summonBoard ~= nil and summonBoard:FindFirstChild("V78SummonBoard") ~= nil, "V78SummonBoard missing")
	for i = 1, 3 do
		check(
			resolve(appliedWs, "MapAdditions/SectionsV78/Stations/SummonPads/SummonPad_" .. i) ~= nil,
			"SummonPad_" .. i .. " missing"
		)
	end
	-- stalls keep their 0.78 shop signs and V78Touched on the 4 edited parts
	for _, pair in ipairs({ { "ManhwaStall_1", "V78MartSign" }, { "ManhwaStall_2", "V78BookSign" } }) do
		local back = resolve(appliedWs, "MapAdditions/LaneProps/" .. pair[1] .. "/BackPanel")
		local g = back:FindFirstChild(pair[2])
		check(g ~= nil and g.ClassName == "SurfaceGui", pair[2] .. " missing on " .. pair[1])
		for _, n in ipairs({ "BackPanel", "CounterBase", "CounterTop", "RoofRidge" }) do
			local p = resolve(appliedWs, "MapAdditions/LaneProps/" .. pair[1] .. "/" .. n)
			check(p ~= nil, pair[1] .. "/" .. n .. " missing")
		end
		for _, n in ipairs({ "BackPanel", "CounterBase", "CounterTop" }) do
			local p = resolve(appliedWs, "MapAdditions/LaneProps/" .. pair[1] .. "/" .. n)
			eq(p:GetAttribute("V78Touched"), true, pair[1] .. "/" .. n .. " V78Touched")
		end
	end
	-- PropReplaced = true on the six stations PropServer would otherwise swap
	local replaced = {
		"MapAdditions/RebirthAltar",
		"MapAdditions/HelperStand",
		"MapAdditions/PlotYard/Plot1/Treadmill",
		"MapAdditions/PlotYard/Plot2/Treadmill",
		"MapAdditions/PlotYard/Plot3/Treadmill",
		"MapAdditions/PlotYard/Plot4/Treadmill",
		"MapAdditions/PlotYard/Plot5/Treadmill",
		"MapAdditions/Yard/Props/UpgradeBoardModel",
		"MapAdditions/LaneProps/ManhwaStall_1",
		"MapAdditions/LaneProps/ManhwaStall_2",
	}
	for _, p in ipairs(replaced) do
		eq(resolve(appliedWs, p):GetAttribute("PropReplaced"), true, p .. " PropReplaced")
	end
end)

test("0.78 locked anchors are unchanged against scene_before.json", function()
	local n = 0
	for _, st in ipairs(DATA.stations) do
		for _, l in ipairs(st.locked) do
			if perfDeleted(l) then
				check(resolve(appliedWs, l) == nil, "PerfV81-deleted locked anchor still present: " .. l)
				continue
			end
			if STATIONS_APPLIED and STATION_EDITED[l] then
				-- QcStationsV81S2 stage 1 re-seats this station part; qcstationsv81 check proves the new position.
				check(resolve(appliedWs, l) ~= nil, "station-edited part missing: " .. l)
				n += 1
				continue
			end
			local before = partFile("Workspace/" .. l)
			check(before ~= nil, "locked anchor not in scene_before: " .. l)
			local cur = resolve(appliedWs, l)
			check(cur ~= nil, "locked anchor missing: " .. l)
			local pos, s = cur.CFrame.Position, cur.Size
			check(
				approx(pos.X, before.x, 0.01)
					and approx(pos.Y, before.y, 0.01)
					and approx(pos.Z, before.z, 0.01)
					and approx(s.X, before.sx, 0.01)
					and approx(s.Y, before.sy, 0.01)
					and approx(s.Z, before.sz, 0.01),
				"locked anchor moved or resized: " .. l
			)
			eq(cur:GetAttribute(MARKER), nil, "locked anchor must not be touched by 0.80: " .. l)
			n += 1
		end
	end
	check(n >= 30, "locked anchor list too small: " .. n)
end)

test("S78 counts and GUI totals stay untouched; only spec parts carry the 0.80 marker", function()
	local s78 = resolve(appliedWs, "MapAdditions/SectionsV78")
	local s78Parts = 0
	for _, d in ipairs(s78:GetDescendants()) do
		if d:IsA("BasePart") then
			s78Parts += 1
		end
	end
	eq(s78Parts, 74 + (if STATIONS_APPLIED then 3 else 0) + (if GUARDIAN_S3 then 1 else 0), "SectionsV78 BasePart count (0.78 test expects 74 + 3 QcStationsV81S2 spawn parts + 1 Guardian S3 board when applied)")
	eq(
		resolve(appliedWs, "MapAdditions/SectionsV78/Stations/TrailsStop"):GetAttribute(MARKER),
		nil,
		"S78 TrailsStop must stay unmarked"
	)
	eq(
		resolve(appliedWs, "MapAdditions/SectionsV78/Stations/SummonPads"):GetAttribute(MARKER),
		nil,
		"S78 SummonPads must stay unmarked"
	)

	-- every marked instance is either MapAdditions, a new container, a station home, a spec add part or a spec edit part
	local allowed: { [string]: boolean } = {}
	for _, c in ipairs(DATA.newContainers) do
		allowed[c.path] = true
	end
	for _, st in ipairs(DATA.stations) do
		allowed[st.home] = true
		for _, a in ipairs(st.add) do
			allowed[st.home .. "/" .. a.name] = true
		end
		for _, e in ipairs(st.edits) do
			allowed[st.home .. "/" .. e.name] = true
		end
	end
	local allowedFull: { [string]: boolean } = {}
	for path in pairs(allowed) do
		if not perfDeleted(path) then
			allowedFull["Workspace." .. string.gsub(path, "/", ".")] = true
		end
	end
	local marked, expectedMarked = 0, 0
	for _ in pairs(allowedFull) do
		expectedMarked += 1
	end
	for _, d in ipairs(appliedRoot:GetDescendants()) do
		if d:GetAttribute(MARKER) ~= nil then
			marked += 1
			local full = d:GetFullName()
			check(allowedFull[full] == true, "unexpected 0.80 marker on: " .. full)
		end
	end
	eq(appliedRoot:GetAttribute(MARKER), VERSION, "MapAdditions marker")
	eq(marked, expectedMarked, "marked instance count")
end)

test("budget recomputed on the applied place stays under 3,000", function()
	local wsParts, wsVisible, wsSurfaceGui, wsBillboardGui, wsImages = 0, 0, 0, 0, 0
	for _, d in ipairs(appliedWs:GetDescendants()) do
		local cn = d.ClassName
		if d:IsA("BasePart") and cn ~= "Terrain" then
			wsParts += 1
			if d.Transparency < 1 then
				wsVisible += 1
			end
		elseif cn == "SurfaceGui" then
			wsSurfaceGui += 1
		elseif cn == "BillboardGui" then
			wsBillboardGui += 1
		elseif cn == "ImageLabel" or cn == "ImageButton" then
			wsImages += 1
		end
	end
	-- QCTreesV80 (0.86.0) replaces 251 old Yard.Trees parts with 236 new visible parts (-15).
	-- PerfV81 (0.87.0) frees 163 parts/proxies; QCTreesS3 (0.82.0 layer) adds 18 parts.
	local qctreesDelta = -15
	local perfDelta = if PERF_V81 then -163 else 0
	local nature = appliedRoot:FindFirstChild("ZoneNatureV80")
	local s3Delta = if nature ~= nil and nature:GetAttribute("QCTreesS3") == "0.82.0" then 18 else 0
	local stationDelta = if STATIONS_APPLIED then (if readGame:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S3") == "V81-QC-S3" then 54 else 66) else 0
	-- QC Pack V81 (0.105.0): stage 2 adds 12 visible trim / beacon parts, stage 1 removes 20 visible marks.
	local packDelta = 0
	if readGame:GetService("ReplicatedStorage"):GetAttribute("QcPackV81") == "V81-QC-P" then
		packDelta = if readGame:GetService("ReplicatedStorage"):GetAttribute("QcPackV81S2") == "V81-QC-P2" then -8 else -20
	end
	-- Guardian QC V81 stage 3 (0.107.0): 60 old nest parts out, 54 new nest parts + 1 board in (-5 parts, -4 proxies).
	local guardianDelta = if GUARDIAN_S3 then -5 else 0
	local guardianProxyDelta = if GUARDIAN_S3 then -4 else 0
	local delta = qctreesDelta + perfDelta + s3Delta + stationDelta + packDelta + guardianDelta
	eq(wsParts, DATA.budget.wsPartsAfter + delta, "wsPartsAfter recomputed")
	local stationVisibleDelta = if STATIONS_APPLIED and readGame:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S3") == "V81-QC-S3" then 12 else 0
	-- QC Pack V81 adds 12 visible parts and removes 20 visible marks, so parts and visible move together.
	eq(wsVisible, DATA.budget.wsVisibleAfter + delta + stationVisibleDelta, "wsVisibleAfter recomputed")
	local partsTotal = wsParts + DATA.budget.runtimeParts
	eq(partsTotal, DATA.budget.partsTotalAfter + delta, "partsTotalAfter recomputed")
	check(partsTotal <= CAP, "parts total over cap: " .. partsTotal)
	-- workspace-only proxy formula (same as the sections_v78 budget test): + 9 constant
	local drawCalls = wsVisible + DATA.budget.runtimeParts + wsSurfaceGui + wsBillboardGui + wsImages + 9
	check(drawCalls <= CAP, "draw calls over cap: " .. drawCalls)
	eq(
		drawCalls,
		DATA.budget.drawCallProxiesAfter - 2 + delta + stationVisibleDelta + guardianProxyDelta - guardianDelta,
		"workspace proxy formula differs from the spec (2 GUI live outside Workspace)"
	)
	eq(wsSurfaceGui, 61 + (if GUARDIAN_S3 then 1 else 0), "workspace SurfaceGui count (61 + 1 Guardian S3 board SurfaceGui)")
	eq(wsBillboardGui, 24, "BillboardGui count unchanged")
	eq(wsImages, 12, "image count unchanged")
	print(
		string.format(
			"  [budget] wsParts=%d runtime=%d total=%d | wsVisible=%d SurfaceGui=%d Billboard=%d images=%d proxies=%d (cap %d)",
			wsParts,
			DATA.budget.runtimeParts,
			partsTotal,
			wsVisible,
			wsSurfaceGui,
			wsBillboardGui,
			wsImages,
			drawCalls,
			CAP
		)
	)
end)

test("missing anchor fails loudly and nothing is applied", function()
	local g = fresh()
	local ws = wsOf(g)
	local root = resolve(ws, "MapAdditions")
	if preApplied then
		-- place already carries 0.80: the failure is a marked station with a missing spec part
		local part = resolve(ws, "MapAdditions/RebirthAltar/AltarBowl")
		check(part ~= nil, "AltarBowl missing on applied place")
		part.Parent = nil
		local res = Apply.apply(g, APPLY_DATA, { dryRun = false })
		eq(res.ok, false, "apply must fail")
		eq(res.changes, 0, "failed apply must change nothing")
		local msg = table.concat(res.errors, " | ")
		check(string.find(msg, "AltarBowl", 1, true) ~= nil, "error must name AltarBowl: " .. msg)
	else
		local pad = resolve(ws, "MapAdditions/HelperStand/HelpPad")
		check(pad ~= nil, "HelpPad missing on 0.83.0 place")
		pad.Parent = nil
		local res = Apply.apply(g, APPLY_DATA, { dryRun = false })
		eq(res.ok, false, "apply must fail")
		eq(res.changes, 0, "failed apply must change nothing")
		eq(res.appliedStations, 0, "failed apply must not touch stations")
		local msg = table.concat(res.errors, " | ")
		check(string.find(msg, "HelpPad", 1, true) ~= nil, "error must name HelpPad: " .. msg)
		check(resolve(ws, "MapAdditions/StationsV80") == nil, "failed apply created StationsV80")
		check(root:GetAttribute(MARKER) == nil, "failed apply marked MapAdditions")
		check(resolve(ws, "MapAdditions/HelperStand/HelpPostL") ~= nil, "failed apply removed HelpPostL")
		check(resolve(ws, "MapAdditions/RebirthAltar/AltarHalo_1") ~= nil, "failed apply removed AltarHalo_1")
	end
end)

test("missing companion, missing home and wrong version marker fail loudly", function()
	-- companion
	local g1 = fresh()
	local ws1 = wsOf(g1)
	local comp = resolve(ws1, "MapAdditions/SectionsV78/Stations/AltarFlames")
	check(comp ~= nil, "AltarFlames companion missing in place")
	comp.Parent = nil
	local r1 = Apply.apply(g1, DATA, { dryRun = false })
	eq(r1.ok, false, "missing companion must fail")
	local m1 = table.concat(r1.errors, " | ")
	check(string.find(m1, "companion anchor missing", 1, true) ~= nil, "companion error text: " .. m1)
	check(string.find(m1, "AltarFlames", 1, true) ~= nil, "companion error must name AltarFlames: " .. m1)

	-- missing home
	local g2 = fresh()
	local ws2 = wsOf(g2)
	local home = resolve(ws2, "MapAdditions/RebirthAltar")
	check(home ~= nil, "RebirthAltar missing in place")
	home.Parent = nil
	local r2 = Apply.apply(g2, DATA, { dryRun = false })
	eq(r2.ok, false, "missing home must fail")
	local m2 = table.concat(r2.errors, " | ")
	check(
		string.find(m2, "anchor missing: Workspace/MapAdditions/RebirthAltar", 1, true) ~= nil,
		"home error text: " .. m2
	)

	-- wrong marker version
	local g3 = fresh()
	local ws3 = wsOf(g3)
	local root3 = resolve(ws3, "MapAdditions")
	root3:SetAttribute(MARKER, "0.79.0")
	local r3 = Apply.apply(g3, DATA, { dryRun = false })
	eq(r3.ok, false, "version mismatch must fail")
	local m3 = table.concat(r3.errors, " | ")
	check(string.find(m3, "refusing to mix versions", 1, true) ~= nil, "version error text: " .. m3)
	eq(root3:GetAttribute(MARKER), "0.79.0", "failed run must not rewrite the marker")
end)

test("PropReplaced is set only where PropServer would swap the model", function()
	local want = {
		"MapAdditions/RebirthAltar",
		"MapAdditions/HelperStand",
		"MapAdditions/PlotYard/Plot1/Treadmill",
		"MapAdditions/PlotYard/Plot2/Treadmill",
		"MapAdditions/PlotYard/Plot3/Treadmill",
		"MapAdditions/PlotYard/Plot4/Treadmill",
		"MapAdditions/PlotYard/Plot5/Treadmill",
		"MapAdditions/Yard/Props/UpgradeBoardModel",
		"MapAdditions/LaneProps/ManhwaStall_1",
		"MapAdditions/LaneProps/ManhwaStall_2",
	}
	for _, p in ipairs(want) do
		eq(resolve(appliedWs, p):GetAttribute("PropReplaced"), true, p)
	end
	local notReplaced = {
		"MapAdditions/PlotYard/Plot1/HelperStation",
		"MapAdditions/PlotYard/Plot2/HelperStation",
		"MapAdditions/PlotYard/Plot3/HelperStation",
		"MapAdditions/PlotYard/Plot4/HelperStation",
		"MapAdditions/PlotYard/Plot5/HelperStation",
	}
	for _, p in ipairs(notReplaced) do
		eq(resolve(appliedWs, p):GetAttribute("PropReplaced"), nil, p .. " must not set PropReplaced")
	end
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, item in ipairs(failures) do
		print("  FAILED: " .. item)
	end
	process.exit(1)
end
