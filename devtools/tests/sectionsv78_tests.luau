--!strict
-- sectionsv78_tests.luau: 0.78.0 Safe Zone and Plots Pass (models and design pass).
-- Checks the patched place against sections_v78/sections_v78.json and the live extracted logic.
-- Copy to devtools/tests/sectionsv78_tests.luau and add join("tests", "sectionsv78_tests.luau") to
-- TEST_FILES in devtools/verify.mjs. Run from devtools/:
--   lune run tests/sectionsv78_tests.luau                       (reads ../Place1.rbxl)
--   lune run tests/sectionsv78_tests.luau /tmp/preview.rbxl     (explicit place path)

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local serde = require("@lune/serde")

local PLACE = process.args[1] or "../Place1.rbxl"
local DATA_PATH = "../sections_v78/sections_v78.json"
local data: any = serde.decode("json", fs.readFile(DATA_PATH))
local game = roblox.deserializePlace(fs.readFile(PLACE))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions") :: any

-- QC_TERRAIN_V81 pin branch: when MapAdditions.QcTerrainV81 = "V81-QC" is present (stage 1
-- applied: plots 1..5 fence hardware lowered 0.05 onto the pad top, plots 1..3 pad widened),
-- these gate pins read the new numbers. Without the marker the old 0.78.0 pins apply.
-- See docs/QC_TERRAIN_V81.md.
local QcTerrainV81 = require("../qcterrainv81/QcTerrainV81")
local QC_APPLIED = root:GetAttribute(QcTerrainV81.Marker) == QcTerrainV81.MarkerValue
local GATE_POST_Y = if QC_APPLIED then 20.80 else 20.85
local QcTerrainV81S2 = require("../qcterrainv81/QcTerrainV81S2")
local QC_S2_APPLIED = game:GetService("ReplicatedStorage"):GetAttribute(QcTerrainV81S2.Marker) == QcTerrainV81S2.MarkerValue
local DIVIDER_Y = if QC_S2_APPLIED then QcTerrainV81S2.DividerNewY else 16.13
local STATIONS_APPLIED = game:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S2") == "V81-QC-S2"
-- QC Pack V81 (0.105.0) stage 1 removes the 20 PerfV81_HatchPadMark parts.
local PACK_APPLIED = game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81") == "V81-QC-P"
-- Guardian QC V81 stage 3 (0.107.0) adds 1 safe-room board part with its own SurfaceGui.
local GUARDIAN_S3_APPLIED = game:GetService("ReplicatedStorage"):GetAttribute("QcGuardianV81S3") == "V81-QC-G3"
-- QcStationsV81S2 stage 1 / 2 edits keyed by SectionsV78-relative slash path.
local SEC_OVERRIDE: { [string]: any } = {}
if STATIONS_APPLIED then
	local serde = require("@lune/serde")
	local sspec: any = serde.decode("json", fs.readFile("qcstationsv81/qcstations_v81.json"))
	local function secRel(path: string): string
		local rel = string.gsub(path, "^Workspace%.MapAdditions%.", "MapAdditions.")
		return (string.gsub(rel, "%.", "/"))
	end
	for _, e in ipairs(sspec.stage1.partEdits) do
		local rel = secRel(e.path)
		local ov = SEC_OVERRIDE[rel] or {}
		if e.pos ~= nil then
			ov.pos = e.pos
		end
		if e.size ~= nil then
			ov.size = e.size
		end
		SEC_OVERRIDE[rel] = ov
	end
	for _, e in ipairs(sspec.stage3.partEdits) do
		local rel = secRel(e.path)
		local ov = SEC_OVERRIDE[rel] or {}
		if e.pos ~= nil then
			ov.pos = e.pos
		end
		if e.size ~= nil then
			ov.size = e.size
		end
		SEC_OVERRIDE[rel] = ov
	end
	for _, e in ipairs(sspec.stage2.partEdits) do
		local rel = secRel(e.path)
		local ov = SEC_OVERRIDE[rel] or {}
		if e.rgb ~= nil then
			ov.rgb = e.rgb
		end
		if e.material ~= nil then
			ov.material = e.material
		end
		SEC_OVERRIDE[rel] = ov
	end
end
local GATE_CAP_Y = if QC_APPLIED then 25.25 else 25.30
local ARCH_BEAM_Y = if QC_APPLIED then 26.10 else 26.15
-- Applied stage 1 edits keyed by slash path (data uses "A/B/C", edits use "A.B.C").
local qcBySlash: { [string]: { [string]: number } } = {}
if QC_APPLIED then
	for _, e in ipairs(QcTerrainV81.Edits) do
		local slash = string.gsub(e.path, "%.", "/")
		local m = qcBySlash[slash] or {}
		m[e.prop] = e.new
		qcBySlash[slash] = m
	end
end
local function qcExpected(rel: string, pos: any, size: any): (any, any)
	local ov = qcBySlash[rel]
	if ov == nil then
		return pos, size
	end
	local p = { pos[1], pos[2], pos[3] }
	local s = { size[1], size[2], size[3] }
	if ov.PosX ~= nil then p[1] = ov.PosX end
	if ov.PosY ~= nil then p[2] = ov.PosY end
	if ov.PosZ ~= nil then p[3] = ov.PosZ end
	if ov.SizeX ~= nil then s[1] = ov.SizeX end
	if ov.SizeY ~= nil then s[2] = ov.SizeY end
	if ov.SizeZ ~= nil then s[3] = ov.SizeZ end
	return p, s
end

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

local function posOf(part: any): any
	return part.CFrame.Position
end

local function v3eq(v: any, t: { number }, eps: number?): boolean
	return approx(v.X, t[1], eps) and approx(v.Y, t[2], eps) and approx(v.Z, t[3], eps)
end

local function colorEq(c: any, t: { number }, eps: number?): boolean
	local e = eps or 0.6
	return approx(c.R * 255, t[1], e) and approx(c.G * 255, t[2], e) and approx(c.B * 255, t[3], e)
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

-- 0.82.0 Model Scale Pass (SCALE_V80): the static SafeZone benches (x1.66667) and bins (x1.6)
-- were scaled in place after 0.78.0. Expected pos/size follow the same ground-anchor rule as
-- devtools/scalev80/apply_scale_v80.luau (back edge of bench, bottom centre of bin; feet y 16.16).
local STATIC_SCALE_V80 = {
	{ prefix = "SectionsV78/SafeZone/Benches/Bench1_", scale = 1.66667, anchor = "minX" },
	{ prefix = "SectionsV78/SafeZone/Benches/Bench2_", scale = 1.66667, anchor = "maxZ" },
	{ prefix = "SectionsV78/SafeZone/Bins/Bin1_", scale = 1.6, anchor = "center" },
	{ prefix = "SectionsV78/SafeZone/Bins/Bin2_", scale = 1.6, anchor = "center" },
}

local function scaledSpecV80(sp: any): (any, any)
	for _, rule in ipairs(STATIC_SCALE_V80) do
		if string.sub(sp.path, 1, #rule.prefix) == rule.prefix then
			local mn = { math.huge, math.huge, math.huge }
			local mx = { -math.huge, -math.huge, -math.huge }
			for _, other in ipairs(data.parts) do
				if string.sub(other.path, 1, #rule.prefix) == rule.prefix then
					for i = 1, 3 do
						mn[i] = math.min(mn[i], other.pos[i] - other.size[i] / 2)
						mx[i] = math.max(mx[i], other.pos[i] + other.size[i] / 2)
					end
				end
			end
			local ax = if rule.anchor == "minX" then mn[1] elseif rule.anchor == "maxX" then mx[1] else (mn[1] + mx[1]) / 2
			local az = if rule.anchor == "minZ" then mn[3] elseif rule.anchor == "maxZ" then mx[3] else (mn[3] + mx[3]) / 2
			local ay = 16.16
			local s = rule.scale
			local pos = {
				ax + (sp.pos[1] - ax) * s,
				ay + (sp.pos[2] - ay) * s,
				az + (sp.pos[3] - az) * s,
			}
			local size = { sp.size[1] * s, sp.size[2] * s, sp.size[3] * s }
			return pos, size
		end
	end
	return sp.pos, sp.size
end

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

if root == nil then
	error("Workspace/MapAdditions missing")
end
local sections = root:FindFirstChild("SectionsV78")

local function guiTexts(part: any, guiName: string?): { string }
	local out: { string } = {}
	for _, c in ipairs(part:GetChildren()) do
		if c:IsA("SurfaceGui") and (guiName == nil or c.Name == guiName) then
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("TextLabel") then
					table.insert(out, d.Text)
				end
			end
		end
	end
	return out
end

local function hasText(texts: { string }, needle: string): boolean
	for _, t in ipairs(texts) do
		if t == needle or string.find(t, needle, 1, true) ~= nil then
			return true
		end
	end
	return false
end

local gcSrc = fs.readFile("extracted/ReplicatedStorage.GameConfig.luau")
local tracesSrc = fs.readFile("extracted/ReplicatedStorage.TrailsLogic.luau")
local summonsSrc = fs.readFile("extracted/ReplicatedStorage.SummonsLogic.luau")
local wake = tonumber(string.match(gcSrc, "GameConfig%.GuardianWakeSeconds = ([%d%.]+)") or "") :: number
local catch = tonumber(string.match(gcSrc, "GameConfig%.GuardianCatchRadius = ([%d%.]+)") or "") :: number
local gatesRaw = string.match(gcSrc, "GameConfig%.ZoneSpeedRequirements = {([^}]+)}") or ""

-- ============================================================================ tests
test("marker", function()
	eq(root:GetAttribute("SectionsV78"), "0.78.0", "MapAdditions.SectionsV78")
	check(sections ~= nil, "Workspace/MapAdditions/SectionsV78 missing")
	eq(root:GetAttribute("SectionsV78Parts"), 74, "marker part count")
	eq(root:GetAttribute("SectionsV78Removed"), 58, "marker removed count")
	eq(root:GetAttribute("SectionsV78Guis"), 17, "marker gui count")
end)

test("new parts are plain Parts, count matches spec", function()
	check(sections ~= nil, "SectionsV78 missing")
	local n = 0
	local guis = 0
	for _, d in ipairs(sections:GetDescendants()) do
		local cn = d.ClassName
		if d:IsA("BasePart") then
			n += 1
			check(cn == "Part", "new geometry must be a plain Part, got " .. cn .. " at " .. d:GetFullName())
		end
		local s2Texture = QC_S2_APPLIED
			and cn == "Texture"
			and d.Name == "TerrainV78_hub_plaza"
			and d.Parent ~= nil
			and (string.find(d.Parent.Name, "PlotPath_", 1, true) ~= nil or string.find(d.Parent.Name, "DividerPath_", 1, true) ~= nil)
		check(
			cn ~= "MeshPart"
				and cn ~= "UnionOperation"
				and cn ~= "SpecialMesh"
				and cn ~= "SurfaceAppearance"
				and cn ~= "Decal"
				and (cn ~= "Texture" or s2Texture)
				and cn ~= "Sound"
				and cn ~= "ImageLabel"
				and cn ~= "ImageButton"
				and cn ~= "Script"
				and cn ~= "LocalScript"
				and cn ~= "ModuleScript"
				and cn ~= "ProximityPrompt",
			"forbidden class in SectionsV78: " .. cn .. " at " .. d:GetFullName()
		)
		if cn == "SurfaceGui" then
			guis += 1
		end
	end
	eq(n, #data.parts + (if STATIONS_APPLIED then 3 else 0) + (if GUARDIAN_S3_APPLIED then 1 else 0), "SectionsV78 BasePart count")
	-- QcStationsV81S2 adds 3 spawn parts under SectionsV78.SafeZone.SpawnFrame.
	eq(n, 74 + (if STATIONS_APPLIED then 3 else 0) + (if GUARDIAN_S3_APPLIED then 1 else 0), "expected 74 new parts (+3 QcStationsV81S2 spawn parts, +1 Guardian S3 board when applied)")
	eq(guis, 15 + (if GUARDIAN_S3_APPLIED then 1 else 0), "SurfaceGuis on new parts")
end)

test("new parts match the spec (pos, size, color, material, transparency, collide)", function()
	for _, sp in ipairs(data.parts) do
		local p = resolve(root, sp.path)
		check(p ~= nil and p:IsA("BasePart"), "missing new part: " .. sp.path)
		local expPos, expSize = scaledSpecV80(sp)
		expPos, expSize = qcExpected("MapAdditions/" .. sp.path, expPos, expSize)
		local secOv = if STATIONS_APPLIED then SEC_OVERRIDE["MapAdditions/" .. sp.path] else nil
		if secOv ~= nil then
			if secOv.pos ~= nil then
				expPos = secOv.pos
			end
			if secOv.size ~= nil then
				expSize = secOv.size
			end
		end
		check(v3eq(posOf(p), expPos), string.format("%s pos mismatch: got %.2f,%.2f,%.2f", sp.path, posOf(p).X, posOf(p).Y, posOf(p).Z))
		check(v3eq(p.Size, expSize), sp.path .. " size mismatch")
		local expColor = sp.color
		if QC_S2_APPLIED and (string.find(sp.path, "PlotPath_", 1, true) ~= nil or string.find(sp.path, "DividerPath_", 1, true) ~= nil) then
			expColor = QcTerrainV81S2.hexToRgb(QcTerrainV81S2.PlotNavy)
		end
		if STATIONS_APPLIED and string.find(sp.path, "DividerPath_", 1, true) ~= nil then
			expColor = { 20, 44, 86 }
		end
		if secOv ~= nil and secOv.rgb ~= nil then
			expColor = secOv.rgb
		end
		check(colorEq(p.Color, expColor, 1.0), sp.path .. " color mismatch")
		local expMaterial = if secOv ~= nil and secOv.material ~= nil then secOv.material else sp.material
		eq(tostring(p.Material), "Enum.Material." .. expMaterial, sp.path .. " material")
		check(approx(p.Transparency, sp.transparency), sp.path .. " transparency")
		eq(p.CanCollide, sp.collide, sp.path .. " CanCollide")
		eq(p.Anchored, true, sp.path .. " Anchored")
	end
end)

test("triangle count", function()
	local n = 0
	for _, d in ipairs(sections:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	eq(n * data.budget.trianglesPerPart, (74 + (if STATIONS_APPLIED then 3 else 0) + (if GUARDIAN_S3_APPLIED then 1 else 0)) * 12, "new triangles")
	eq(data.budget.trianglesPerPart, 12, "triangles per plain Part")
	eq(data.budget.newTriangles, 888, "budget newTriangles")
end)

test("removed decorative rings (58) and safe crystal kept", function()
	for _, rel in ipairs(data.remove) do
		local inst = resolve(root, rel)
		check(inst == nil, "removed part still present: " .. rel)
	end
	eq(#data.remove, 58, "remove list length")
	local sc = resolve(root, "Yard/Floor/SafeCrystal")
	local core = resolve(root, "Yard/Floor/SafeCrystalCore")
	check(sc ~= nil and core ~= nil, "SafeCrystal / SafeCrystalCore must stay")
end)

test("locked anchors never move or resize, prompts unchanged", function()
	-- PerfV81 deletes these runtime-replaced fallback locked parts by design.
	local perfDeleted = {
		["MapAdditions/RebirthAltar/DaisStep2"] = true,
		["MapAdditions/Yard/Props/UpgradeBoardModel/BoardSlab"] = true,
		["MapAdditions/Yard/Props/UpgradeBoardModel/BoardStep"] = true,
	}
	local skippedDeleted = 0
	for _, lp in ipairs(data.locked) do
		if perfDeleted[lp.path] then
			check(resolve(ws, lp.path) == nil, "PerfV81-deleted fallback still present: " .. lp.path)
			skippedDeleted += 1
		else
			local inst = resolve(ws, lp.path)
			check(inst ~= nil, "locked part missing: " .. lp.path)
			local expPos, expSize = qcExpected(lp.path, lp.pos, lp.size)
			if STATIONS_APPLIED and lp.path == "MapAdditions/RebirthAltar/AltarSignAnchor" then
				expPos = { 72.0, 23.60, 702.85 }
			end
			local lockedSec = if STATIONS_APPLIED then SEC_OVERRIDE[lp.path] else nil
			if lockedSec ~= nil then
				if lockedSec.pos ~= nil then
					expPos = lockedSec.pos
				end
				if lockedSec.size ~= nil then
					expSize = lockedSec.size
				end
			end
			check(v3eq(posOf(inst), expPos), string.format("%s moved: got %.2f,%.2f,%.2f", lp.path, posOf(inst).X, posOf(inst).Y, posOf(inst).Z))
			check(v3eq(inst.Size, expSize), lp.path .. " resized")
		end
	end
	eq(skippedDeleted, 3, "PerfV81 deleted locked fallback anchors")
	local promptParts = {
		"HelperStand/Board", "HelperStand/Counter", "RebirthAltar/CrystalOrb",
		"Yard/Props/UpgradeBoardModel/BoardPost",
	}
	for _, rel in ipairs(promptParts) do
		local p = resolve(root, rel)
		check(p ~= nil, "prompt part missing: " .. rel)
		local found = false
		for _, c in ipairs(p:GetDescendants()) do
			if c:IsA("ProximityPrompt") then
				found = true
			end
		end
		check(found, "ProximityPrompt missing on " .. rel)
	end
	for i = 1, 5 do
		local deck = resolve(root, string.format("PlotYard/Plot%d/Treadmill/TreadmillDeck", i))
		check(deck ~= nil, "Plot " .. i .. " TreadmillDeck missing")
		local found = false
		for _, c in ipairs(deck:GetChildren()) do
			if c:IsA("ProximityPrompt") then
				found = true
			end
		end
		check(found, "Plot " .. i .. " treadmill prompt missing")
	end
	-- no new interaction prompts inside the dressing
	for _, d in ipairs(sections:GetDescendants()) do
		check(not d:IsA("ProximityPrompt"), "dressing must not add prompts: " .. d:GetFullName())
	end
end)

test("plot gates: tall posts, caps, rails, clear width, numbered arches", function()
	for i, pa in ipairs(data.plotAccents) do
		local cx = pa.x
		local p = "PlotYard/Plot" .. i .. "/"
		local postL = resolve(root, p .. "FencePost_2")
		local postR = resolve(root, p .. "FencePost_3")
		check(postL ~= nil and postR ~= nil, "gate posts missing on plot " .. i)
		check(v3eq(posOf(postL), { cx - 9.3, GATE_POST_Y, 685.0 }), "Plot " .. i .. " left post position")
		check(v3eq(posOf(postR), { cx + 9.3, GATE_POST_Y, 685.0 }), "Plot " .. i .. " right post position")
		check(v3eq(postL.Size, { 1.3, 8.4, 1.3 }), "Plot " .. i .. " left post size")
		check(v3eq(postR.Size, { 1.3, 8.4, 1.3 }), "Plot " .. i .. " right post size")
		local clear = (posOf(postR).X - 0.65) - (posOf(postL).X + 0.65)
		check(approx(clear, 17.3), string.format("Plot %d clear width %.2f", i, clear))
		check(clear > 16.1, "Plot " .. i .. " gate must be wider than the old 16.10 studs")
		for _, cn in ipairs({ "FenceCap_2", "FenceCap_3" }) do
			local cap = resolve(root, p .. cn)
			check(cap ~= nil, p .. cn .. " missing")
			check(v3eq(cap.Size, { 1.8, 0.5, 1.8 }), p .. cn .. " size")
			check(approx(posOf(cap).Y, GATE_CAP_Y), p .. cn .. " y")
			check(colorEq(cap.Color, pa.color), p .. cn .. " accent color")
		end
		-- PerfV81 merges FenceRail_1..10 into 5 parts per plot.
		check(resolve(root, p .. "FenceRail_1") == nil, p .. " old FenceRail_1 merged away")
		local mergedRails = {
			{ 1, { 10.7, 1.9, 0.38 }, { cx - 14.65, 18.275, 685.0 } },
			{ 2, { 0.38, 1.9, 40.0 }, { cx + 20.0, 18.275, 705.0 } },
			{ 3, { 10.7, 1.9, 0.38 }, { cx + 14.65, 18.275, 685.0 } },
			{ 4, { 40.0, 1.9, 0.38 }, { cx, 18.275, 725.0 } },
			{ 5, { 0.38, 1.9, 40.0 }, { cx - 20.0, 18.275, 705.0 } },
		}
		for _, mr in ipairs(mergedRails) do
			local name = string.format("PerfV81_FenceRail_Plot%d_%d", i, mr[1])
			local rail = resolve(root, p .. name)
			check(rail ~= nil, p .. name .. " missing")
			local expRailPos = mr[3]
			if STATIONS_APPLIED then
				-- QcStationsV81S2 stage 1 seats the fence rails on the plot pad (16.60 + 1.9 / 2).
				expRailPos = { mr[3][1], 17.55, mr[3][3] }
			end
			check(v3eq(rail.Size, mr[2], 0.02), p .. name .. " size")
			check(v3eq(posOf(rail), expRailPos, 0.02), p .. name .. " position")
		end
		local beam = resolve(sections, string.format("PlotRow/PlotGates/PlotGate_%d_ArchBeam", i))
		check(beam ~= nil, "arch beam missing on plot " .. i)
		check(v3eq(posOf(beam), { cx, ARCH_BEAM_Y, 685.0 }), "arch beam pos")
		check(v3eq(beam.Size, { 21.6, 1.2, 1.5 }), "arch beam size")
		eq(beam.CanCollide, false, "arch beam must not collide")
		local texts = guiTexts(beam, "V78PlotGate" .. i)
		check(hasText(texts, "PLOT " .. i), "arch " .. i .. " missing PLOT number")
		check(hasText(texts, "HOME PLOT"), "arch " .. i .. " missing HOME PLOT")
		check(hasText(texts, "SPEED") and hasText(texts, "HELPERS"), "arch " .. i .. " chips")
	end
end)

test("plot approach paths and dividers", function()
	for _, pa in ipairs(data.plotAccents) do
		local path = resolve(sections, string.format("PlotRow/PlotPaths/PlotPath_%d", pa.plot))
		check(path ~= nil, "PlotPath_" .. pa.plot .. " missing")
		check(v3eq(posOf(path), { pa.x, 16.12, 675.75 }), "PlotPath_" .. pa.plot .. " pos")
		check(v3eq(path.Size, { 5.0, 0.08, 8.5 }), "PlotPath_" .. pa.plot .. " size")
		check(approx(posOf(path).Y + path.Size.Y / 2, 16.16), "PlotPath flush with lane top 16.16")
	end
	for k = 1, 4 do
		local div = resolve(sections, "PlotRow/PlotDividers/DividerPath_" .. k)
		check(div ~= nil, "DividerPath_" .. k .. " missing")
		local wantX = data.plotAccents[k].x + 24
		check(v3eq(posOf(div), { wantX, DIVIDER_Y, 698.75 }), "DividerPath_" .. k .. " pos")
		check(v3eq(div.Size, { 2.4, 0.08, 54.5 }), "DividerPath_" .. k .. " size")
	end
end)

test("plot accent restyle, board GUI accent, helper ring blue", function()
	for i, pa in ipairs(data.plotAccents) do
		local p = "PlotYard/Plot" .. i .. "/"
		for _, nm in ipairs({ "PadEdgeN", "PadEdgeS", "PadEdgeE", "PadEdgeW", "HatchPadCore", "BoardTop", "FenceCap_1", "FenceCap_15" }) do
			local part = resolve(root, p .. nm)
			check(part ~= nil, p .. nm .. " missing")
			check(colorEq(part.Color, pa.color), p .. nm .. " should use plot accent")
		end
		for _, nm in ipairs({ "HatchPadRing_1", "HatchPadRing_8", "HatchPadRing_16", "PerfV81_HatchPadMark_1", "PerfV81_HatchPadMark_4" }) do
			local part = resolve(root, p .. nm)
			if PACK_APPLIED and string.find(nm, "PerfV81_HatchPadMark_", 1, true) == 1 then
				check(part == nil, p .. nm .. " should be removed by QC Pack V81")
			else
				check(part ~= nil, p .. nm .. " missing")
				check(colorEq(part.Color, pa.color), p .. nm .. " accent")
			end
		end
		local hr = resolve(root, p .. "HelperRing/RingGlow")
		local sr = resolve(root, p .. "SpeedRing/RingGlow")
		check(colorEq(hr.Color, { 30, 144, 255 }), p .. "HelperRing glow must be blue")
		check(colorEq(sr.Color, { 0, 212, 255 }), p .. "SpeedRing glow stays cyan")
		local board = resolve(root, p .. "Board")
		local found = 0
		for _, c in ipairs(board:GetChildren()) do
			if c:IsA("SurfaceGui") then
				local backdrop = c:FindFirstChild("Backdrop")
				check(backdrop ~= nil, p .. "Board Backdrop missing")
				local stroke = backdrop:FindFirstChild("UIStroke")
				check(stroke ~= nil, p .. "Board UIStroke missing")
				check(colorEq(stroke.Color, pa.color), p .. "Board stroke accent")
				local header = backdrop:FindFirstChild("HeaderLine")
				check(header ~= nil and colorEq(header.BackgroundColor3, pa.color), p .. "Board header accent")
				found += 1
			end
		end
		eq(found, 2, p .. "Board SurfaceGuis")
	end
end)

test("restyle old values stored and lock rule", function()
	local post = resolve(root, "PlotYard/Plot1/FencePost_2")
	eq(post:GetAttribute("V78Touched"), true, "FencePost_2 touched")
	local oldSize = post:GetAttribute("V78Old_Size")
	check(type(oldSize) == "string" and string.find(oldSize, "0.900", 1, true) ~= nil, "V78Old_Size stored: " .. tostring(oldSize))
	local oldPos = post:GetAttribute("V78Old_Position")
	check(type(oldPos) == "string" and string.find(oldPos, "-208.500", 1, true) ~= nil, "V78Old_Position stored: " .. tostring(oldPos))
	local rail = resolve(root, "PlotYard/Plot1/PerfV81_FenceRail_Plot1_1")
	check(rail ~= nil, "merged rail exists")
	eq(rail:GetAttribute("PerfV81Merged"), true, "merged rail marker")
	check(rail:GetAttribute("V78Old_Size") ~= nil, "rail old size stored")
	local board = resolve(root, "PlotYard/Plot1/Board")
	eq(board:GetAttribute("V78Old_Size"), nil, "Board must not store a moved size")
	eq(board:GetAttribute("V78Old_Position"), nil, "Board must not store a moved position")
	local sp = resolve(root, "SpawnLocation")
	eq(sp:GetAttribute("V78Touched"), nil, "SpawnLocation untouched")
end)

test("signs carry live numbers and live titles as plain text", function()
	check(wake == 1.5, "GameConfig wake parsed: " .. tostring(wake))
	check(catch == 2.5, "GameConfig catch parsed: " .. tostring(catch))
	local gateList = {}
	for n in string.gmatch(gatesRaw, "%d+") do
		table.insert(gateList, n)
	end
	eq(#gateList, 6, "ZoneSpeedRequirements parsed")

	local gantry = resolve(sections, "SafeZone/GuardianGantry/GuardianGantry_Header")
	check(gantry ~= nil, "GuardianGantry header missing")
	local warn = guiTexts(gantry, "V78GuardianWarn")
	check(hasText(warn, "GUARDIAN WARNING"), "warning title")
	check(hasText(warn, "GUARDIANS WAKE IN " .. tostring(wake) .. "s"), "warning wake seconds must match GameConfig")
	check(hasText(warn, string.format("CATCH AT %.1f STUDS", catch)), "warning catch radius must match GameConfig")
	local gatesTexts = guiTexts(gantry, "V78SpeedGates")
	check(hasText(gatesTexts, "SPEED GATES"), "speed gates title")
	for i, g in ipairs(gateList) do
		check(hasText(gatesTexts, "ZONE " .. i .. " · " .. g), "gate chip ZONE " .. i .. " · " .. g)
	end

	local gw = resolve(sections, "SafeZone/ZoneGateway/ZoneGateway_Header")
	local gwTexts = guiTexts(gw, "V78Gateway")
	check(hasText(gwTexts, "ZONE WALKWAY"), "gateway title")
	check(hasText(gwTexts, "SAFE ZONE ENDS AT THIS LINE"), "gateway safe line text")
	check(hasText(gwTexts, "GATES " .. table.concat(gateList, "/")), "gateway gate list must match GameConfig")

	local sf = resolve(sections, "SafeZone/SpawnFrame/SpawnFrame_Header")
	check(hasText(guiTexts(sf, "V78SpanHeaderFront"), "SAFE ZONE"), "spawn header front")
	check(hasText(guiTexts(sf, "V78SpanHeaderBack"), "SPAWN PLAZA"), "spawn header back")

	local prg = resolve(sections, "SafeZone/PlotRowGantry/PlotRowGantry_Header")
	check(hasText(guiTexts(prg, "V78PlotRow"), "HOME PLOTS · 1-5"), "plot row gantry title")

	local soc = resolve(sections, "SafeZone/SocialBoardDress/SocialHeader")
	check(hasText(guiTexts(soc, "V78SocialHeader"), "LEADERBOARD"), "leaderboard header")
	check(hasText(guiTexts(soc, "V78SocialHeader"), "TOP INCOME"), "leaderboard sub")

	local portal = resolve(sections, "Stations/ServicePortal/ServicePortal_Header")
	local pTexts = guiTexts(portal, "V78ServicePortal")
	check(hasText(pTexts, "STUDIO SERVICES"), "service portal title")
	check(hasText(pTexts, "HELPERS · REBIRTH ALTAR"), "service portal sub")
end)

test("summon board and trails stop use live manhwa titles", function()
	local summonNames = {}
	for name in string.gmatch(summonsSrc, 'name = "([^"]+)"') do
		table.insert(summonNames, string.upper(name))
	end
	check(#summonNames >= 3, "SummonsLogic names parsed")
	local sb = resolve(sections, "Stations/SummonPads/SummonBoard")
	local sbTexts = guiTexts(sb, "V78SummonBoard")
	check(hasText(sbTexts, "SUMMON PADS"), "summon board title")
	check(hasText(sbTexts, "OPEN THE SUMMON PANEL FROM THE HUD"), "summon board hint")
	for i, nm in ipairs(summonNames) do
		local rowHit = false
		for _, t in ipairs(sbTexts) do
			if string.find(t, nm, 1, true) ~= nil then
				rowHit = true
			end
		end
		check(rowHit, "summon board must list " .. nm)
		check(i <= 3, "summon board lists 3 tiers")
	end

	local trailNames = {}
	for name in string.gmatch(tracesSrc, 'name = "([^"]+)"') do
		table.insert(trailNames, string.upper(name))
	end
	eq(#trailNames, 5, "TrailsLogic names parsed")
	local ts = resolve(sections, "Stations/TrailsStop/TrailsStop")
	local tsTexts = guiTexts(ts, "V78TrailsStop")
	check(hasText(tsTexts, "TRAILS"), "trails stop title")
	check(hasText(tsTexts, "OPEN THE TRAILS PANEL FROM THE HUD"), "trails stop hint")
	for _, nm in ipairs(trailNames) do
		local hit = false
		for _, t in ipairs(tsTexts) do
			if string.find(t, nm, 1, true) ~= nil then
				hit = true
			end
		end
		check(hit, "trails stop must list " .. nm)
	end
end)

test("market signs on the stall back panels (plain text, 0 new parts)", function()
	local s1 = resolve(root, "LaneProps/ManhwaStall_1/BackPanel")
	local s2 = resolve(root, "LaneProps/ManhwaStall_2/BackPanel")
	check(s1 ~= nil and s2 ~= nil, "stall back panels missing")
	local t1 = guiTexts(s1, "V78MartSign")
	local t2 = guiTexts(s2, "V78BookSign")
	check(hasText(t1, "MANHWA MART"), "ManhwaStall_1 sign")
	check(hasText(t1, "STORY STALL"), "ManhwaStall_1 sub")
	check(hasText(t2, "BOOK STALL"), "ManhwaStall_2 sign")
	check(hasText(t2, "STORY STALL"), "ManhwaStall_2 sub")
end)

test("new GUIs: 17 total, navy glass, no prices, no images", function()
	local newGuiCount = 0
	local imageCount = 0
	local function scan(sg: any)
		newGuiCount += 1
		eq(sg.Face ~= nil, true, "SurfaceGui face")
		check(sg:IsA("SurfaceGui"), "must be SurfaceGui")
		local hasBackdrop = false
		for _, d in ipairs(sg:GetDescendants()) do
			local cn = d.ClassName
			if cn == "ImageLabel" or cn == "ImageButton" then
				imageCount += 1
			end
			if d:IsA("TextLabel") then
				check(string.find(d.Text, "$", 1, true) == nil, "price text not allowed on signs: " .. d.Text)
				check(d.TextScaled == true or d.Text == "", "sign text must be TextScaled: " .. d.Text)
			end
			if d:IsA("Frame") and d.Name == "Backdrop" then
				hasBackdrop = true
			end
		end
		if GUARDIAN_S3_APPLIED and sg.Name == "GuardianSummaryGui" and not hasBackdrop then
			-- Guardian QC V81 stage 3 (0.107.0) board GUI uses Panel + TopBar frames on navy glass.
			local hasPanel = sg:FindFirstChild("Panel") ~= nil and sg:FindFirstChild("TopBar") ~= nil
			check(hasPanel, "summary board GUI needs its navy glass Panel and TopBar frames: " .. sg:GetFullName())
		else
			check(hasBackdrop, "sign needs a glass Backdrop frame: " .. sg:GetFullName())
		end
	end
	for _, d in ipairs(sections:GetDescendants()) do
		if d.ClassName == "SurfaceGui" then
			scan(d)
		end
	end
	eq(newGuiCount, 15 + (if GUARDIAN_S3_APPLIED then 1 else 0), "SurfaceGuis on new parts")
	local s1 = resolve(root, "LaneProps/ManhwaStall_1/BackPanel")
	local s2 = resolve(root, "LaneProps/ManhwaStall_2/BackPanel")
	for _, part in ipairs({ s1, s2 }) do
		for _, c in ipairs(part:GetChildren()) do
			if c.ClassName == "SurfaceGui" then
				scan(c)
			end
		end
	end
	eq(newGuiCount, 17 + (if GUARDIAN_S3_APPLIED then 1 else 0), "new SurfaceGuis total")
	eq(imageCount, 0, "no images in the new signs")
end)

test("signs face the player side (spawn, avenue, plot lane)", function()
	local expect = {
		{ "SafeZone/SpawnFrame/SpawnFrame_Header", "V78SpanHeaderFront", "Front" },
		{ "SafeZone/SpawnFrame/SpawnFrame_Header", "V78SpanHeaderBack", "Back" },
		{ "SafeZone/ZoneGateway/ZoneGateway_Header", "V78Gateway", "Back" },
		{ "SafeZone/SocialBoardDress/SocialHeader", "V78SocialHeader", "Left" },
		{ "SafeZone/GuardianGantry/GuardianGantry_Header", "V78GuardianWarn", "Front" },
		{ "SafeZone/GuardianGantry/GuardianGantry_Header", "V78SpeedGates", "Back" },
		{ "SafeZone/PlotRowGantry/PlotRowGantry_Header", "V78PlotRow", "Front" },
		{ "Stations/ServicePortal/ServicePortal_Header", "V78ServicePortal", "Left" },
		{ "Stations/SummonPads/SummonBoard", "V78SummonBoard", "Right" },
		{ "Stations/TrailsStop/TrailsStop", "V78TrailsStop", "Right" },
	}
	for _, e in ipairs(expect) do
		local p = resolve(sections, e[1])
		check(p ~= nil, "sign part missing: " .. e[1])
		local sg = p:FindFirstChild(e[2])
		check(sg ~= nil and sg:IsA("SurfaceGui"), "gui missing: " .. e[2])
		eq(tostring(sg.Face), "Enum.NormalId." .. e[3], e[2] .. " face")
		check(sg.LightInfluence == 0, e[2] .. " LightInfluence must be 0")
	end
	local spawn = resolve(root, "SpawnLocation")
	local gantry = resolve(sections, "SafeZone/GuardianGantry/GuardianGantry_Header")
	local spawnZ = posOf(spawn).Z
	check(posOf(gantry).Z > spawnZ and posOf(gantry).Z - spawnZ < 30, "guardian gantry must sit just past spawn toward the plots")
	local soc = resolve(sections, "SafeZone/SocialBoardDress/SocialHeader")
	check(posOf(soc).X > posOf(spawn).X and posOf(soc).X - posOf(spawn).X < 46, "leaderboard sits east of spawn within 46 studs")
	local gw = resolve(sections, "SafeZone/ZoneGateway/ZoneGateway_Header")
	check(spawnZ - posOf(gw).Z < 40, "zone gateway within 40 studs of spawn toward the zones")
end)

test("clearance: no colliding new part in a locked walk or station zone", function()
	local rects = {
		{ "spawn pad", -192.2, -183.8, 411.8, 420.2 },
		{ "avenue", -201.0, -166.0, 436.0, 646.0 },
		{ "rebirth altar", 66.0, 78.0, 685.0, 706.0 },
		{ "helper stand", 37.5, 46.5, 685.0, 692.0 },
		{ "upgrade board", -267.0, -257.0, 648.0, 664.0 },
		{ "torii L", -198.0, -193.0, 537.5, 542.5 },
		{ "torii R", -173.0, -169.0, 537.5, 542.5 },
		{ "summon arch", -303.0, -298.0, 558.0, 574.0 },
		{ "summon pads approach", -320.5, -304.0, 555.0, 578.0 },
		{ "market lane", -166.0, 40.0, 470.0, 482.0 },
	}
	local circles = {}
	for _, pa in ipairs(data.plotAccents) do
		local cx = pa.x
		table.insert(rects, { "plot " .. pa.plot .. " gate passage", cx - 8.5, cx + 8.5, 671.55, 685.4 })
		table.insert(rects, { "plot " .. pa.plot .. " service cluster", cx + 9.0, cx + 20.0, 671.5, 685.5 })
		table.insert(rects, { "plot " .. pa.plot .. " pedestal", cx - 16.0, cx - 10.0, 713.0, 719.0 })
		table.insert(rects, { "plot " .. pa.plot .. " board", cx - 5.5, cx + 5.5, 726.0, 731.0 })
		table.insert(circles, { "plot " .. pa.plot .. " hatch pad", cx, 705.0, 8.2 })
	end
	for _, d in ipairs(sections:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide then
			local p = posOf(d)
			local s = d.Size
			if p.Y + s.Y / 2 > 16.35 then -- skip floor paving inlays
				local r = { p.X - s.X / 2, p.X + s.X / 2, p.Z - s.Z / 2, p.Z + s.Z / 2 }
				for _, k in ipairs(rects) do
					local ox = math.min(r[2], k[3]) - math.max(r[1], k[2])
					local oz = math.min(r[4], k[5]) - math.max(r[3], k[4])
					check(not (ox > 0.01 and oz > 0.01), string.format("%s collides with %s", d:GetFullName(), k[1]))
				end
				for _, c in ipairs(circles) do
					local nx = math.clamp(c[2], r[1], r[2])
					local nz = math.clamp(c[3], r[3], r[4])
					local dist = math.sqrt((c[2] - nx) ^ 2 + (c[3] - nz) ^ 2)
					check(dist >= c[4], string.format("%s collides with %s", d:GetFullName(), c[1]))
				end
			end
		end
	end
end)

test("station dressing parts are in place and non-blocking", function()
	local checks = {
		{ "Stations/HelperBeacon/HelperBeacon", { 42.0, 25.05, 688.4 } },
		{ "Stations/AltarFlames/AltarFlame_L", { 70.5, 26.85, 703.3 } },
		{ "Stations/AltarFlames/AltarFlame_R", { 73.5, 26.85, 703.3 } },
		{ "Stations/SummonPads/SummonPad_1", { -313.0, 16.2, 559.2 } },
		{ "Stations/SummonPads/SummonPad_2", { -313.0, 16.2, 566.0 } },
		{ "Stations/SummonPads/SummonPad_3", { -313.0, 16.2, 572.8 } },
		{ "Stations/SummonPads/SummonBoard", { -322.0, 18.8, 566.0 } },
		{ "Stations/TrailsStop/TrailsStop", { -203.0, 19.5, 540.0 } },
		{ "Stations/BoardFinial/BoardFinial", { -262.0, 28.7, 656.0 } },
		{ "Stations/ServicePortal/ServicePortal_PostA", { 18.5, 21.16, 651.0 } },
		{ "Stations/ServicePortal/ServicePortal_PostB", { 18.5, 21.16, 667.0 } },
		{ "SafeZone/StoryBeacon/StoryBeacon_Crystal", { -222.0, 27.36, 416.0 } },
		{ "SafeZone/ZoneWalkRunner/ZoneWalkRunner", { -183.5, 16.2, 376.5 } },
	}
	for _, e in ipairs(checks) do
		local p = resolve(sections, e[1])
		check(p ~= nil, "missing dressing: " .. e[1])
		local expPos = e[2]
		local secOv = if STATIONS_APPLIED then SEC_OVERRIDE["MapAdditions/SectionsV78/" .. e[1]] else nil
		if secOv ~= nil and secOv.pos ~= nil then
			expPos = secOv.pos
		end
		check(v3eq(posOf(p), expPos), e[1] .. " position")
	end
	for _, rel in ipairs({ "Stations/HelperBeacon/HelperBeacon", "Stations/AltarFlames/AltarFlame_L", "Stations/AltarFlames/AltarFlame_R",
		"Stations/SummonPads/SummonPad_1", "Stations/SummonPads/SummonPad_2", "Stations/SummonPads/SummonPad_3",
		"SafeZone/ZoneWalkRunner/ZoneWalkRunner", "SafeZone/ZoneGateway/ZoneGateway_OrbL", "SafeZone/ZoneGateway/ZoneGateway_OrbR" }) do
		local p = resolve(sections, rel)
		eq(p.CanCollide, false, rel .. " must not collide")
	end
	-- portal opening stays 15+ studs wide
	local pa = resolve(sections, "Stations/ServicePortal/ServicePortal_PostA")
	local pb = resolve(sections, "Stations/ServicePortal/ServicePortal_PostB")
	check((posOf(pb).Z - 0.5) - (posOf(pa).Z + 0.5) >= 15.0, "service portal opening must stay 15+ studs")
end)

test("budget: within the phone part cap (3,000 parts / 3,000 draw-call proxies)", function()
	local wsParts, wsVisible, wsSurfaceGui, wsBillboardGui, wsImages = 0, 0, 0, 0, 0
	for _, d in ipairs(ws:GetDescendants()) do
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
	-- QC Pickup V81 (0.106.0): the carried pack model adds 3 runtime parts; the pickup ring host adds 1 peak proxy.
	-- Guardian QC V81 stage 3 (0.107.0): 60 old nest parts out, 54 new nest parts + 1 board in (-5 parts, -4 proxies, peak 2,888).
	local runtimeParts = 896
	local partsTotal = wsParts + runtimeParts
	local drawCalls = wsVisible + runtimeParts + wsSurfaceGui + wsBillboardGui + wsImages + 9
	local cap = data.budget.cap
	eq(wsParts, 1967, "applied workspace parts (incl. PerfV81, QCTreesS3, QcPackV81 and QcGuardianV81S3)")
	eq(partsTotal, 2863, "applied parts total")
	eq(drawCalls, 2887, "applied draw-call proxies (plus 1 transient pickup ring host = 2,888 peak)")
	print(string.format("  [budget] wsParts=%d runtimeParts=%d partsTotal=%d | wsVisible=%d SurfaceGui=%d BillboardGui=%d images=%d drawCallProxies=%d (cap %d)", wsParts, runtimeParts, partsTotal, wsVisible, wsSurfaceGui, wsBillboardGui, wsImages, drawCalls, cap))
	check(partsTotal <= cap, string.format("parts %d over cap %d", partsTotal, cap))
	check(drawCalls <= cap, string.format("draw calls %d over cap %d", drawCalls, cap))
	eq(data.budget.afterParts, data.budget.baselineParts - data.budget.removedParts + data.budget.newParts, "budget afterParts formula")
	eq(data.budget.afterDrawCalls, data.budget.baselineDrawCalls - data.budget.removedParts + data.budget.newParts + data.budget.newSurfaceGuis, "budget afterDrawCalls formula")
	check(data.budget.afterParts <= cap and data.budget.afterDrawCalls <= cap, "spec budget must be within cap")
end)

test("restyle count and anchors", function()
	eq(#data.restyle, 354, "restyle ops")
	-- PerfV81 deletes these runtime-replaced fallback restyle anchors and merges the fence/hatch members.
	local deletedOps = {
		["HelperStand/CounterTrim"] = true,
		["HelperStand/CounterTrimLow"] = true,
		["RebirthAltar/DaisTrimLow"] = true,
		["RebirthAltar/DaisTrimHigh"] = true,
		["Yard/Props/UpgradeBoardModel/BoardGlow"] = true,
		["Yard/Props/UpgradeBoardModel/BoardGlow2"] = true,
	}
	local fenceGroup = { [1] = 1, [2] = 1, [3] = 3, [4] = 3, [5] = 4, [6] = 4, [7] = 5, [8] = 5, [9] = 2, [10] = 2 }
	local function restyleTarget(rel: string): string
		local plot, name = string.match(rel, "^(PlotYard/Plot%d+)/(.+)$")
		if plot ~= nil then
			local railIdx = tonumber(string.match(name, "^FenceRail_(%d+)$"))
			if railIdx ~= nil and fenceGroup[railIdx] ~= nil then
				local plotName = string.match(plot, "Plot%d+")
				return plot .. "/PerfV81_FenceRail_" .. plotName .. "_" .. fenceGroup[railIdx]
			end
			local hatchIdx = tonumber(string.match(name, "^HatchPadMark[AB]_(%d+)$"))
			if hatchIdx ~= nil then
				return plot .. "/PerfV81_HatchPadMark_" .. hatchIdx
			end
		end
		return rel
	end
	local touched = 0
	local skippedDeleted = 0
	local removedByPack = 0
	for _, op in ipairs(data.restyle) do
		if deletedOps[op.part] then
			check(resolve(root, op.part) == nil, "PerfV81-deleted restyle anchor still present: " .. op.part)
			skippedDeleted += 1
		else
			local target = restyleTarget(op.part)
			if PACK_APPLIED and string.find(target, "/PerfV81_HatchPadMark_", 1, true) ~= nil then
				check(resolve(root, target) == nil, "QC Pack V81 removed mark still present: " .. target)
				if next(op.set) ~= nil then
					removedByPack += 1
				end
			else
				local part = resolve(root, target)
				check(part ~= nil, "restyle anchor missing in place: " .. target .. " (from " .. op.part .. ")")
				if next(op.set) ~= nil then
					check(part:GetAttribute("V78Touched") == true, "V78Touched missing on " .. target)
					touched += 1
				end
			end
		end
	end
	eq(skippedDeleted, 6, "PerfV81 deleted restyle fallback anchors")
	eq(touched + removedByPack, 343, "parts with stored old values")
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, item in ipairs(failures) do
		print("  FAILED: " .. item)
	end
	process.exit(1)
end
