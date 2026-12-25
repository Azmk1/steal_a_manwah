--!strict
-- qcunitv81_tests.luau: Unit Look QC pass V81 (design and models only).
-- Failing-first checks for the audit table, stage 1 paint data, stage 2 built models, the
-- apply/check scripts, the 54 software renders and the staged plan. Registered in devtools/verify.mjs.
-- Run from devtools/: lune run tests/qcunitv81_tests.luau [path/to/Place1.rbxl]
-- The place read is read-only. Place1.rbxl is never written by this test.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local function exists(path: string): boolean
	local ok = pcall(function()
		return fs.metadata(path)
	end)
	return ok
end

local function pick(a: string, b: string): string
	if exists(a) then
		return a
	end
	return b
end

local DIR = pick("../devtools/qcunitv81", "devtools/qcunitv81")
local DOC_PATH = pick("../docs/QC_UNITS_V81.md", "docs/QC_UNITS_V81.md")
local PROMO_DIR = pick("../promo/qcunitv81", "promo/qcunitv81")
local EXTRACTED = pick("../devtools/extracted/", "extracted/")
local REG_PATH = pick("../blender/r15_accessories_v78.json", "blender/r15_accessories_v78.json")
local VERIFY_PATH = pick("../devtools/verify.mjs", "devtools/verify.mjs")
local PLACE_PATH = process.args[1] or pick("../Place1.rbxl", "Place1.rbxl")

local audit: any = serde.decode("json", fs.readFile(DIR .. "/audit_v81.json"))
local data: any = serde.decode("json", fs.readFile(DIR .. "/qcunit_v81.json"))
local uploadList: any = serde.decode("json", fs.readFile(DIR .. "/upload_list_v81.json"))
local reg: any = serde.decode("json", fs.readFile(REG_PATH))
local applySrc = fs.readFile(DIR .. "/apply_qcunitv81.luau")
local checkSrc = fs.readFile(DIR .. "/check_qcunitv81.luau")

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
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local function isHex(h: any): boolean
	return type(h) == "string" and string.match(h, "^#%x%x%x%x%x%x$") ~= nil
end
local function h2r(h: string): (number, number, number)
	local s = string.upper(h)
	return tonumber(string.sub(s, 2, 3), 16) :: number, tonumber(string.sub(s, 4, 5), 16) :: number, tonumber(string.sub(s, 6, 7), 16) :: number
end
local function multiply(a: string, b: string): string
	local ar, ag, ab = h2r(a)
	local br, bg, bb = h2r(b)
	return string.format("#%02X%02X%02X", math.floor(ar * br / 255 + 0.5), math.floor(ag * bg / 255 + 0.5), math.floor(ab * bb / 255 + 0.5))
end
local function withinCap(tris: number): boolean
	return tris <= data.triCap
end

local rows: { [string]: any } = {}
for _, r in ipairs(audit.rows) do
	rows[r.id] = r
end
local units: { [string]: any } = {}
for _, st in ipairs(data.stage1Units) do
	units[st.unit] = st
end

-- ===== 1. spec, cap and locked rules =====
test("qcunitv81: pass data, cap 3000, R15 body 192, locked rules", function()
	eq(data.pass, "QC Unit Look V81", "pass name")
	eq(data.marker, "QcUnitV81", "marker")
	eq(data.markerValue, "V81-QC", "marker value")
	eq(data.triCap, 3000, "accessory triangle cap")
	eq(data.bodyTriangles, 192, "standard R15 body triangles")
	check(data.versionRule == "GameConfig.Version is never touched by this pass", "version rule")
	for _, k in ipairs({ "r15BodyUntouched", "standardR15Only", "accessoryTrianglesOnly", "noPaidItems", "neverPublic", "navyGlassPaletteUntouched", "titlesPlainTextOnly", "freePacksOnly", "noPvp", "placeNotEditedByThisPass", "noUploadsByThisPass", "gameConfigVersionUntouched" }) do
		check(data.rules[k] == true, "rule " .. k)
	end
	check(withinCap(3000), "3000 is inside the cap")
	check(not withinCap(3001), "3001 fails the cap (negative)")
end)

-- ===== 2. audit table: all 61 characters =====
test("qcunitv81: audit has 61 rows (55 units + 6 guardians) with every required column", function()
	eq(audit.count, 61, "row count")
	eq(audit.units, 55, "unit count")
	eq(audit.guardians, 6, "guardian count")
	eq(#audit.rows, 61, "rows length")
	for _, r in ipairs(audit.rows) do
		check(type(r.id) == "string" and #r.id >= 2, "id " .. tostring(r.id))
		check(type(r.manhwa) == "string" and #r.manhwa > 2, r.id .. " manhwa")
		check(type(r.rarity) == "string", r.id .. " rarity")
		check(type(r.accessoryCount) == "number" and r.accessoryCount > 0, r.id .. " accessory count")
		check(type(r.accessoryTriangles) == "number" and r.accessoryTriangles > 0, r.id .. " accessory triangles")
		check(type(r.headCoveragePct) == "number" and r.headCoveragePct >= 0 and r.headCoveragePct <= 100, r.id .. " head coverage")
		check(type(r.hairShape) == "string" and #r.hairShape > 1, r.id .. " hair shape")
		check(type(r.clothingPieces) == "number" and r.clothingPieces >= 1, r.id .. " clothing pieces")
		check(type(r.colourCount) == "number" and r.colourCount >= 4, r.id .. " colour set size")
		for _, c in ipairs(r.colourSet) do
			check(isHex(c), r.id .. " colour hex " .. tostring(c))
		end
		check(type(r.read30) == "number" and r.read30 >= 0 and r.read30 <= 100, r.id .. " read at 30 studs")
		check(type(r.read100) == "number" and r.read100 >= 0 and r.read100 <= 100, r.id .. " read at 100 studs")
		check(r.band30 == "Strong" or r.band30 == "Fair" or r.band30 == "Weak", r.id .. " band30")
		check(r.band100 == "Strong" or r.band100 == "Fair" or r.band100 == "Weak", r.id .. " band100")
		check(r.plain == true or r.plain == false, r.id .. " plain flag")
		check(r.clash == true or r.clash == false, r.id .. " clash flag")
		check(isHex(r.rarityHex), r.id .. " rarity hex")
	end
	check(#audit.lookalikes.shapeGroups > 0, "lookalike groups present")
	check(#audit.lookalikes.paletteTwins > 0, "palette twins present")
	check(#audit.plain > 0, "plain characters named")
	check(#audit.rarityClash > 0, "rarity clash characters named")
end)

-- ===== 3. accessory triangle cap and body untouched (audit + registry) =====
test("qcunitv81: all 61 characters are at or under the 3,000 accessory triangle cap", function()
	for _, r in ipairs(audit.rows) do
		check(withinCap(r.accessoryTriangles), string.format("%s: %d accessory triangles over %d", r.id, r.accessoryTriangles, data.triCap))
		check(r.withinBudget == true, r.id .. " withinBudget")
	end
	eq(audit.budget.allWithin3000, true, "allWithin3000")
	check(audit.budget.maxAccessoryTriangles <= 3000, "max accessory triangles <= 3000")
	eq(audit.budget.minAccessoryTriangles, 1910, "min accessory triangles")
	eq(audit.budget.totalAccessoryTriangles, 153392, "total accessory triangles")
end)

test("qcunitv81: R15 body untouched (192 body triangles, 16 parts, 15 joints) on all 61", function()
	for _, r in ipairs(audit.rows) do
		eq(r.bodyTriangles, 192, r.id .. " body triangles")
	end
	eq(audit.budget.allBody192, true, "allBody192")
	local n = 0
	for sid, u in pairs(reg.units) do
		eq(u.bodyTriangles, 192, sid .. " registry body triangles")
		eq(u.bodyTriangles + u.accessoryTriangles, u.totalTriangles, sid .. " totals add up")
		n += 1
	end
	eq(n, 55, "55 registry units")
	for gid, g in pairs(reg.guardians) do
		eq(g.bodyTriangles, 192, gid .. " guardian body triangles")
		eq(g.bodyTriangles + g.accessoryTriangles, g.totalTriangles, gid .. " guardian totals add up")
	end
	-- extracted standard R15 modules still declare 16 rig rows and R15 rig type
	local m = fs.readFile(EXTRACTED .. "ServerStorage.Unit_" .. tostring(reg.units["p1-01"].modelAssetId) .. ".luau")
	check(string.find(m, 'rigType = "R15"', 1, true) ~= nil, "module rigType R15")
	local rigRows = 0
	for _ in string.gmatch(m, '\n\t{ name = "[%w]+", parent = ') do
		rigRows += 1
	end
	eq(rigRows, 16, "16 standard R15 rig rows in module")
	local joints = 0
	for _ in string.gmatch(m, 'joint = "[%w]+"') do
		joints += 1
	end
	eq(joints, 15, "15 Motor6D joints in module")
end)

-- ===== 4. accessory counts and colours agree with the registry =====
test("qcunitv81: accessory counts match the active registry (0.78 baseline + 0.98 unit stage 2 + 0.99 guardian stage 2) and every colour block is exact", function()
	local stage2Map: { [string]: any } = {}
	local guardianStage2Map: { [string]: any } = {}
	local s2Path = DIR .. "/asset_ids_v81_stage2.json"
	if fs.isFile(s2Path) then
		local s2Assets = serde.decode("json", fs.readFile(s2Path))
		for _, item in ipairs(s2Assets.items) do
			stage2Map[item.id] = item
		end
		for _, item in ipairs(s2Assets.guardianItems or {}) do
			guardianStage2Map[item.id] = item
		end
	end
	for sid, u in pairs(reg.units) do
		local r = rows[sid]
		check(r ~= nil, "audit row for " .. sid)
		if r then
			local s2 = stage2Map[sid]
			if s2 then
				eq(s2.accessoryCount, u.accessoryCount, sid .. " stage 2 accessory count")
				eq(s2.accessoryTriangles, u.accessoryTriangles, sid .. " stage 2 accessory triangles")
			else
				eq(r.accessoryCount, u.accessoryCount, sid .. " accessory count")
				eq(r.accessoryTriangles, u.accessoryTriangles, sid .. " accessory triangles")
			end
			eq(u.accessoryCount, #u.accessories, sid .. " accessory list length")
			local head = 0
			for _, a in ipairs(u.accessories) do
				if a.host == "Head" then
					head += 1
				end
			end
			check(head >= 2, sid .. " has at least 2 head accessories")
		end
	end
	for gid, g in pairs(reg.guardians) do
		local r = rows[gid]
		check(r ~= nil, "audit row for " .. gid)
		local g2 = guardianStage2Map[gid]
		if g2 then
			eq(g2.accessoryCount, g.accessoryCount, gid .. " stage 2 guardian accessory count")
			eq(g2.accessoryTriangles, g.accessoryTriangles, gid .. " stage 2 guardian accessory triangles")
		elseif r then
			eq(r.accessoryCount, g.accessoryCount, gid .. " accessory count")
			eq(r.accessoryTriangles, g.accessoryTriangles, gid .. " accessory triangles")
		end
	end
end)

-- ===== 5. stage 1 paint data =====
test("qcunitv81: stage 1 covers 15 worst units with 60 exact edits (recolor + material + swap)", function()
	eq(#data.stage1Units, 15, "stage 1 character count")
	eq(data.stage1ChangeCount, 60, "stage 1 change record count")
	eq(audit.stage1Ids[1], "p5-02", "worst unit is p5-02")
	for _, st in ipairs(data.stage1Units) do
		eq(st.readRank <= 15, true, st.unit .. " is in the worst 15")
		eq(#st.edits, 4, st.unit .. " edit count")
		local kinds: { [string]: number } = {}
		for _, e in ipairs(st.edits) do
			kinds[e.kind] = (kinds[e.kind] or 0) + 1
			check(isHex(e.before.color), st.unit .. " before colour")
			check(isHex(e.tint), st.unit .. " tint")
			check(isHex(e.after.color), st.unit .. " after colour")
			eq(e.after.color, multiply(e.before.color, e.tint), st.unit .. " " .. e.part .. " after = before x tint")
			check(e.after.material == "SmoothPlastic" or e.after.material == "Neon", st.unit .. " material")
		end
		eq(kinds.recolor, 2, st.unit .. " recolor count")
		eq(kinds.material, 1, st.unit .. " material count")
		eq(kinds.swap, 1, st.unit .. " swap count")
		-- paint table: one row per part, swap adds a second part row
		local n = 0
		for part, p in pairs(st.paint) do
			n += 1
			check(isHex(p.before) and isHex(p.tint) and isHex(p.color), st.unit .. " " .. part .. " paint hex")
			eq(p.color, multiply(p.before, p.tint), st.unit .. " " .. part .. " paint exact")
			check(p.material == "SmoothPlastic" or p.material == "Neon", st.unit .. " " .. part .. " paint material")
			local known = false
			for _, a in ipairs(reg.units[st.unit].accessories) do
				if a.name == part then
					known = true
					break
				end
			end
			check(known, st.unit .. " paint part exists in model: " .. part)
		end
		eq(n >= 4 and n <= 5, true, st.unit .. " paint table size")
		check(isHex(st.rarityHex), st.unit .. " rarity hex")
	end
end)

-- ===== 6. stage 2 built models =====
test("qcunitv81: 10 stage 2 units built from new specs, under 3,000, R15 body untouched, refsheet next to each", function()
	eq(#data.stage2Units, 10, "stage 2 unit count")
	local over = 0
	for _, s in ipairs(data.stage2Units) do
		local cid = s.unit
		check(exists(DIR .. "/specs/" .. cid .. ".json"), cid .. " new spec exists")
		local spec: any = serde.decode("json", fs.readFile(DIR .. "/specs/" .. cid .. ".json"))
		eq(spec.id, cid, cid .. " spec id")
		local b: any = serde.decode("json", fs.readFile(DIR .. "/models/" .. cid .. "/build.json"))
		eq(b.rigType, "R15", cid .. " rigType")
		eq(b.body_triangles, 192, cid .. " body triangles")
		eq(b.parts, 16, cid .. " parts")
		eq(b.bones, 15, cid .. " bones")
		eq(b.accessory_triangles, s.build.accessoryTriangles, cid .. " accessory triangles match data")
		eq(#b.accessories, s.build.accessoryCount, cid .. " accessory count match data")
		eq(b.within_budget, true, cid .. " within budget")
		check(b.accessory_triangles <= data.triCap, string.format("%s: %d accessory triangles over cap", cid, b.accessory_triangles))
		if b.accessory_triangles > data.triCap then
			over += 1
		end
		eq(s.build.withinBudget, true, cid .. " data withinBudget")
		check(exists(DIR .. "/models/" .. cid .. "/" .. cid .. ".glb"), cid .. " glb exists")
		check(exists(DIR .. "/models/" .. cid .. "/" .. cid .. "_refsheet.png"), cid .. " reference sheet next to model")
		local hosts: { [string]: boolean } = {}
		for _, a in ipairs(b.accessories) do
			eq(string.sub(a.name, 1, 4), "Acc_", cid .. " accessory name prefix " .. tostring(a.name))
			hosts[a.host] = true
		end
		check(hosts.HumanoidRootPart == nil, cid .. " no accessory on HumanoidRootPart")
		check(hosts.Head == true, cid .. " head accessories present")
		eq(s.build.accessoryCount, #b.accessories, cid .. " accessory count")
	end
	eq(over, 0, "stage 2 units over cap")
	eq(audit.stage2Ids[1], "p4-01", "first stage 2 unit")
end)

test("qcunitv81: 2 stage 2 guardians (g6, g4) built with new accessory meshes under 3,000", function()
	eq(#data.stage2Guardians, 2, "stage 2 guardian count")
	eq(audit.stage2GuardianIds[1], "g6", "weakest guardian is g6")
	eq(audit.stage2GuardianIds[2], "g4", "second weakest guardian is g4")
	for _, s in ipairs(data.stage2Guardians) do
		local gid = s.guardian
		check(exists(DIR .. "/guardian_stage2/guardians/specs/" .. gid .. ".json"), gid .. " staged spec exists")
		local b: any = serde.decode("json", fs.readFile(DIR .. "/models/" .. gid .. "/build.json"))
		eq(b.rigType, "R15", gid .. " rigType")
		eq(b.body_triangles, 192, gid .. " body triangles")
		eq(b.parts, 16, gid .. " parts")
		eq(b.bones, 15, gid .. " bones")
		eq(b.within_budget, true, gid .. " within budget")
		check(b.accessory_triangles <= data.triCap, gid .. " accessory triangles over cap")
		check(exists(DIR .. "/models/" .. gid .. "/" .. gid .. ".glb"), gid .. " glb exists")
		check(exists(DIR .. "/models/" .. gid .. "/" .. gid .. "_refsheet.png"), gid .. " refsheet next to model")
	end
end)

-- ===== 7. upload list (never uploaded) =====
test("qcunitv81: upload list has 12 models, no ids, uploaded=false, commands only", function()
	eq(uploadList.count, 12, "upload list count")
	eq(uploadList.uploaded, false, "nothing uploaded")
	eq(#uploadList.items, 12, "items length")
	local unitsN, guardsN = 0, 0
	for _, item in ipairs(uploadList.items) do
		eq(item.uploaded, false, item.id .. " uploaded flag")
		eq(item.modelAssetId, nil, item.id .. " carries no uploaded asset id")
		eq(item.newModelAssetId, nil, item.id .. " carries no new asset id")
		check(string.find(item.command, "import_unit.mjs", 1, true) ~= nil, item.id .. " command uses the importer")
		check(string.find(item.command, "--groupId 5809182", 1, true) ~= nil, item.id .. " command uses the group")
		check(exists("../" .. item.glb) or exists(item.glb), item.id .. " glb exists")
		check(item.accessoryTriangles <= 3000, item.id .. " upload item under cap")
		eq(item.withinBudget, true, item.id .. " upload withinBudget")
		if item.kind == "unit" then
			unitsN += 1
		else
			guardsN += 1
		end
	end
	eq(unitsN, 10, "10 unit uploads")
	eq(guardsN, 2, "2 guardian uploads")
end)

-- ===== 8. apply / check scripts =====
test("qcunitv81: apply script is dry-run default, idempotent, rollback-capable, R15-guarded, never bumps Version", function()
	check(string.sub(applySrc, 1, 9) == "--!strict", "apply starts with --!strict")
	check(string.sub(checkSrc, 1, 9) == "--!strict", "check starts with --!strict")
	check(string.find(applySrc, "--apply", 1, true) ~= nil, "apply needs explicit --apply")
	check(string.find(applySrc, "dry run only: no file written", 1, true) ~= nil, "dry run default message")
	check(string.find(applySrc, "already applied", 1, true) ~= nil, "idempotent second run")
	check(string.find(applySrc, "partial apply", 1, true) ~= nil, "fails closed on partial state")
	check(string.find(applySrc, "--rollback", 1, true) ~= nil, "rollback mode")
	check(string.find(applySrc, "rigSlice(out) ~= rigSlice(src)", 1, true) ~= nil, "apply guards the R15 rig table")
	check(string.find(applySrc, 'GameConfig.Version =', 1, true) == nil, "apply never writes GameConfig.Version")
	check(string.find(applySrc, "publish.mjs", 1, true) == nil, "apply never publishes")
	check(string.find(applySrc, "http://", 1, true) == nil and string.find(applySrc, "https://", 1, true) == nil, "no network calls")
	check(string.find(applySrc, "ROBLOX_API_KEY", 1, true) == nil, "no API key")
	check(string.find(checkSrc, "GameConfig source is unchanged", 1, true) ~= nil, "check proves Version untouched")
	check(string.find(checkSrc, "R15 rig table byte-identical", 1, true) ~= nil, "check proves R15 body untouched")
	check(string.find(applySrc, "reset --hard", 1, true) == nil, "no destructive git command")
	check(string.find(checkSrc, "reset --hard", 1, true) == nil, "no destructive git command in check")
end)

-- ===== 9. place state (read-only) =====
test("qcunitv81: place is pending or fully applied, never partial, marker matches", function()
	local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))
	local rep = game:GetService("ReplicatedStorage")
	local ss = game:GetService("ServerStorage")
	local marker = rep:GetAttribute("QcUnitV81")
	local present = 0
	for _, st in ipairs(data.stage1Units) do
		local name = string.match(st.module, "([%w_]+)%.lua$") :: string
		local inst = ss:FindFirstChild(name) :: any
		check(inst ~= nil and inst:IsA("LuaSourceContainer"), "module exists in place: " .. name)
		if inst ~= nil and string.find(inst.Source, "-- qcunitv81 begin", 1, true) ~= nil then
			present += 1
		end
	end
	check(present == 0 or present == 15, "place is pending (0) or applied (15), got " .. tostring(present))
	if present == 15 then
		eq(marker, "V81-QC", "applied marker")
	else
		eq(marker, nil, "pending marker absent")
	end
	local gc = rep:FindFirstChild("GameConfig") :: any
	check(gc ~= nil, "GameConfig present")
	local extractedGc = fs.readFile(EXTRACTED .. "ReplicatedStorage.GameConfig.luau")
	if gc ~= nil then
		eq(gc.Source, extractedGc, "GameConfig source unchanged in place")
	end
end)

-- ===== 10. renders =====
local function pngSize(path: string): (number, number)
	local bytes = fs.readFile(path)
	local w = 0
	local h = 0
	for i = 17, 20 do
		w = w * 256 + string.byte(bytes, i)
	end
	for i = 21, 24 do
		h = h * 256 + string.byte(bytes, i)
	end
	return w, h
end

test("qcunitv81: 54 software renders at 390x844, contact sheets, README and report exist", function()
	local ids: { string } = {}
	for _, st in ipairs(data.stage1Units) do
		table.insert(ids, st.unit)
	end
	for _, st in ipairs(data.stage2Units) do
		table.insert(ids, st.unit)
	end
	for _, st in ipairs(data.stage2Guardians) do
		table.insert(ids, st.guardian)
	end
	eq(#ids, 27, "27 rendered characters")
	for _, cid in ipairs(ids) do
		for _, tag in ipairs({ "before", "after" }) do
			local path = PROMO_DIR .. "/" .. cid .. "_" .. tag .. ".png"
			check(exists(path), "render missing: " .. cid .. "_" .. tag .. ".png")
			if exists(path) then
				local w, h = pngSize(path)
				eq(w, 390, cid .. " " .. tag .. " width")
				eq(h, 844, cid .. " " .. tag .. " height")
			end
		end
	end
	for _, name in ipairs({ "contact_sheet_stage1.png", "contact_sheet_stage2.png", "contact_sheet_guardians.png", "contact_sheet.png", "README.md" }) do
		check(exists(PROMO_DIR .. "/" .. name), "promo file missing: " .. name)
	end
	local readme = fs.readFile(PROMO_DIR .. "/README.md")
	check(string.find(readme, "SOFTWARE RENDER - not Roblox Studio", 1, true) ~= nil, "promo README labels software renders")
	local report: any = serde.decode("json", fs.readFile(DIR .. "/render_report.json"))
	eq(report.frames, 54, "render report frame count")
	eq(report.notStudio, true, "render report notStudio")
	eq(report.characters["p4-01"].size[2], 844, "render report size")
end)

-- ===== 10b. stage 2 uploads and apply patch (0.98.0) =====
local stage2AssetPath = DIR .. "/asset_ids_v81_stage2.json"
local stage2Assets: any = if fs.isFile(stage2AssetPath) then serde.decode("json", fs.readFile(stage2AssetPath)) else nil

local function rigSliceOf(src: string): string
	local a = string.find(src, "\trig = {", 1, true)
	local b = if a then string.find(src, "\n\taccessories = {", a :: number, true) else nil
	if not a or not b then
		return ""
	end
	return string.sub(src, a, (b :: number) - 1)
end

test("qcunitv81 s2: 10 uploaded unit ids and 2 uploaded guardian ids recorded, Approved, under 3,000, none held", function()
	check(stage2Assets ~= nil, "asset_ids_v81_stage2.json exists")
	local assets = stage2Assets :: any
	eq(assets.count, 10, "stage 2 uploaded unit count")
	eq(#assets.items, 10, "stage 2 item count")
	eq(assets.guardianCount, 2, "stage 2 uploaded guardian count")
	eq(#assets.guardianItems, 2, "stage 2 guardian item count")
	eq(#assets.held, 0, "held guardian count after 0.99.0")
	local total, seenNew, seenOld = 0, {}, {}
	for _, item in ipairs(assets.items) do
		eq(item.kind, "unit", item.id .. " kind")
		eq(item.uploaded, true, item.id .. " uploaded")
		eq(item.moderationState, "Approved", item.id .. " moderation")
		check(type(item.modelAssetId) == "string" and string.match(item.modelAssetId, "^%d+$") ~= nil, item.id .. " numeric new id")
		check(type(item.previousModelAssetId) == "string" and string.match(item.previousModelAssetId, "^%d+$") ~= nil, item.id .. " numeric old id")
		check(seenNew[item.modelAssetId] == nil, item.id .. " duplicate new id")
		check(seenOld[item.previousModelAssetId] == nil, item.id .. " duplicate old id")
		seenNew[item.modelAssetId] = true
		seenOld[item.previousModelAssetId] = true
		check(item.accessoryTriangles <= data.triCap, item.id .. " accessory triangle cap")
		eq(item.bodyTriangles, 192, item.id .. " body triangles")
		eq(item.withinBudget, true, item.id .. " within budget")
		total += item.accessoryTriangles
		local modRel = item.moduleSource
		check(fs.isFile("../" .. modRel) or fs.isFile(modRel), item.id .. " module source exists")
		check(fs.isFile(EXTRACTED .. "ServerStorage.Unit_" .. item.previousModelAssetId .. ".luau"), item.id .. " previous live module extracted")
	end
	eq(total, 27748, "stage 2 accessory triangle total")
	eq(seenNew["80318034597438"], nil, "g6 model id not uploaded as a unit")
	eq(seenNew["75975589685832"], nil, "g4 model id not uploaded as a unit")
	local gTotal = 0
	local expectGuardian = { g6 = "80318034597438", g4 = "75975589685832" }
	for _, item in ipairs(assets.guardianItems) do
		eq(item.kind, "guardian", item.id .. " kind")
		eq(item.uploaded, true, item.id .. " guardian uploaded")
		eq(item.moderationState, "Approved", item.id .. " guardian moderation")
		check(type(item.modelAssetId) == "string" and string.match(item.modelAssetId, "^%d+$") ~= nil, item.id .. " guardian numeric new id")
		check(type(item.previousModelAssetId) == "string" and string.match(item.previousModelAssetId, "^%d+$") ~= nil, item.id .. " guardian numeric old id")
		eq(item.previousModelAssetId, expectGuardian[item.id], item.id .. " old active id")
		check(seenNew[item.modelAssetId] == nil, item.id .. " guardian duplicate new id")
		check(seenNew[item.previousModelAssetId] == nil, item.id .. " guardian new id collides with a unit id")
		seenNew[item.modelAssetId] = true
		seenOld[item.previousModelAssetId] = true
		check(item.accessoryTriangles <= data.triCap, item.id .. " guardian accessory triangle cap")
		eq(item.bodyTriangles, 192, item.id .. " guardian body triangles")
		eq(item.withinBudget, true, item.id .. " guardian within budget")
		check(item.accessoryCount > 0, item.id .. " guardian accessory count")
		gTotal += item.accessoryTriangles
		local modRel = item.moduleSource
		check(fs.isFile("../" .. modRel) or fs.isFile(modRel), item.id .. " guardian module source exists")
		check(fs.isFile(EXTRACTED .. "ServerStorage.Guardian_" .. item.previousModelAssetId .. ".luau"), item.id .. " previous live guardian module extracted")
	end
	eq(gTotal, 5942, "stage 2 guardian accessory triangle total")
end)

test("qcunitv81 s2: apply script is dry-run default, idempotent, rollback-capable and guards the R15 body", function()
	local path = DIR .. "/apply_qcunitv81_s2.luau"
	check(fs.isFile(path), "apply_qcunitv81_s2.luau exists")
	local src = fs.readFile(path)
	check(string.sub(src, 1, 9) == "--!strict", "s2 apply starts with --!strict")
	check(string.find(src, "--apply", 1, true) ~= nil, "s2 apply needs explicit --apply")
	check(string.find(src, "dry run only: no file written", 1, true) ~= nil, "s2 dry run default message")
	check(string.find(src, "already applied", 1, true) ~= nil, "s2 idempotent second run")
	check(string.find(src, "--rollback", 1, true) ~= nil, "s2 rollback mode")
	check(string.find(src, "QcUnitV81S2", 1, true) ~= nil, "s2 marker")
	check(string.find(src, "V81-QC-S2", 1, true) ~= nil, "s2 marker value")
	check(string.find(src, "rigSlice(oldSrc) ~= rigSlice(source)", 1, true) ~= nil, "s2 guards R15 body bytes")
	check(string.find(src, "UnitManifest", 1, true) ~= nil, "s2 updates UnitManifest")
	check(string.find(src, "GameConfig.Version =", 1, true) == nil, "s2 never writes GameConfig.Version")
	check(string.find(src, "publish.mjs", 1, true) == nil, "s2 never publishes")
	check(string.find(src, "ROBLOX_API_KEY", 1, true) == nil, "s2 no API key")
	check(string.find(src, "http://", 1, true) == nil and string.find(src, "https://", 1, true) == nil, "s2 no network calls")
end)

test("qcunitv81 s2: place has marker, 10 swapped active ids, legacy ids and byte-identical R15 body tables", function()
	check(stage2Assets ~= nil, "asset ids file exists")
	local assets = stage2Assets :: any
	local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))
	local rep = game:GetService("ReplicatedStorage")
	local ss = game:GetService("ServerStorage")
	eq(rep:GetAttribute("QcUnitV81S2"), "V81-QC-S2", "QcUnitV81S2 marker")
	local manifest = ss:FindFirstChild("UnitManifest") :: any
	check(manifest ~= nil and manifest:IsA("LuaSourceContainer"), "UnitManifest exists")
	local msrc: string = manifest.Source
	for _, item in ipairs(assets.items) do
		local card = item.id
		check(string.find(msrc, '["' .. card .. '"] = {\n\t\tmodelAssetId = "' .. item.modelAssetId .. '",', 1, true) ~= nil, card .. " active manifest id")
		check(string.find(msrc, 'legacy = { modelAssetId = "' .. item.previousModelAssetId .. '"', 1, true) ~= nil, card .. " legacy manifest id")
		local newMod = ss:FindFirstChild("Unit_" .. item.modelAssetId) :: any
		local oldMod = ss:FindFirstChild("Unit_" .. item.previousModelAssetId) :: any
		check(newMod ~= nil and newMod:IsA("ModuleScript"), card .. " new ModuleScript exists")
		check(oldMod ~= nil and oldMod:IsA("ModuleScript"), card .. " old ModuleScript kept")
		if newMod ~= nil and oldMod ~= nil then
			check(newMod.Source == fs.readFile("../" .. item.moduleSource) or newMod.Source == fs.readFile(item.moduleSource), card .. " new module source matches stage2 source")
			check(rigSliceOf(newMod.Source) ~= "", card .. " new module has rig table")
			eq(rigSliceOf(newMod.Source), rigSliceOf(oldMod.Source), card .. " R15 body table byte-identical")
		end
	end
	local gsrc = fs.readFile(EXTRACTED .. "ServerStorage.GuardianManifest.luau")
	check(string.find(gsrc, 'modelAssetId = "80318034597438"', 1, true) ~= nil, "g6 guardian active id untouched")
	check(string.find(gsrc, 'modelAssetId = "75975589685832"', 1, true) ~= nil, "g4 guardian active id untouched")
	local gc = rep:FindFirstChild("GameConfig") :: any
	check(gc ~= nil, "GameConfig exists")
	if gc ~= nil then
		check(string.find(gc.Source, 'GameConfig.Version = "0.101.0"', 1, true) ~= nil, "GameConfig.Version 0.101.0")
	end
end)

test("qcguardv81 s2: apply script is dry-run default, idempotent, rollback-capable and guards the R15 body and gameplay", function()
	local path = DIR .. "/apply_qcguardv81_s2.luau"
	check(fs.isFile(path), "apply_qcguardv81_s2.luau exists")
	local src = fs.readFile(path)
	check(string.sub(src, 1, 9) == "--!strict", "guardian s2 apply starts with --!strict")
	check(string.find(src, "--apply", 1, true) ~= nil, "guardian s2 apply needs explicit --apply")
	check(string.find(src, "dry run only: no file written", 1, true) ~= nil, "guardian s2 dry run default message")
	check(string.find(src, "already applied", 1, true) ~= nil, "guardian s2 idempotent second run")
	check(string.find(src, "--rollback", 1, true) ~= nil, "guardian s2 rollback mode")
	check(string.find(src, "QcGuardV81S2", 1, true) ~= nil, "guardian s2 marker")
	check(string.find(src, "V81-QC-G-S2", 1, true) ~= nil, "guardian s2 marker value")
	check(string.find(src, "rigSlice(oldSrc) ~= rigSlice(source)", 1, true) ~= nil, "guardian s2 guards R15 body bytes")
	check(string.find(src, "GuardianManifest", 1, true) ~= nil, "guardian s2 updates GuardianManifest")
	check(string.find(src, "guardianItems", 1, true) ~= nil, "guardian s2 reads guardianItems")
	check(string.find(src, "GameConfig.Version =", 1, true) == nil, "guardian s2 never writes GameConfig.Version")
	check(string.find(src, "publish.mjs", 1, true) == nil, "guardian s2 never publishes")
	check(string.find(src, "ROBLOX_API_KEY", 1, true) == nil, "guardian s2 no API key")
	check(string.find(src, "http://", 1, true) == nil and string.find(src, "https://", 1, true) == nil, "guardian s2 no network calls")
end)

test("qcguardv81 s2: place has marker, 2 swapped guardian ids, old active legacy ids, unchanged fallbacks/gameplay and byte-identical R15 body tables", function()
	check(stage2Assets ~= nil, "asset ids file exists")
	local assets = stage2Assets :: any
	local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))
	local rep = game:GetService("ReplicatedStorage")
	local ss = game:GetService("ServerStorage")
	eq(rep:GetAttribute("QcGuardV81S2"), "V81-QC-G-S2", "QcGuardV81S2 marker")
	local manifest = ss:FindFirstChild("GuardianManifest") :: any
	check(manifest ~= nil and manifest:IsA("LuaSourceContainer"), "GuardianManifest exists")
	local msrc: string = manifest.Source
	local expectFallback = { g6 = "92732402737135", g4 = "124135993644760" }
	local expectPack = { g6 = "120590273623924", g4 = "104558751563171" }
	local expectScale = { g6 = "2.1", g4 = "2" }
	local expectHeight = { g6 = "11.4601", g4 = "10.9144" }
	for _, item in ipairs(assets.guardianItems) do
		local gid = item.id
		local activeNeedle = 'modelAssetId = "' .. item.modelAssetId .. '",\n\t\t\trigType = "R15",\n\t\t\tscale = ' .. expectScale[gid] .. ',\n\t\t\theightStuds = ' .. expectHeight[gid] .. ','
		check(string.find(msrc, activeNeedle, 1, true) ~= nil, gid .. " active manifest id with unchanged scale/height")
		local legacyNeedle = 'legacy = {\n\t\t\t\tmodelAssetId = "' .. item.previousModelAssetId .. '",'
		check(string.find(msrc, legacyNeedle, 1, true) ~= nil, gid .. " old active id kept as R15 legacy")
		check(string.find(msrc, 'fallback = {\n\t\t\t\tmodelAssetId = "' .. expectFallback[gid] .. '",', 1, true) ~= nil, gid .. " fallback unchanged")
		check(string.find(msrc, 'pack = {\n\t\t\tmodelAssetId = "' .. expectPack[gid] .. '",', 1, true) ~= nil, gid .. " pack unchanged")
		local newMod = ss:FindFirstChild("Guardian_" .. item.modelAssetId) :: any
		local oldMod = ss:FindFirstChild("Guardian_" .. item.previousModelAssetId) :: any
		check(newMod ~= nil and newMod:IsA("ModuleScript"), gid .. " new guardian ModuleScript exists")
		check(oldMod ~= nil and oldMod:IsA("ModuleScript"), gid .. " old guardian ModuleScript kept")
		if newMod ~= nil and oldMod ~= nil then
			check(newMod:GetAttribute("QcGuardV81S2") == "V81-QC-G-S2", gid .. " new guardian module marker")
			check(newMod.Source == fs.readFile("../" .. item.moduleSource) or newMod.Source == fs.readFile(item.moduleSource), gid .. " new guardian module source matches stage2 source")
			check(rigSliceOf(newMod.Source) ~= "", gid .. " new guardian module has rig table")
			eq(rigSliceOf(newMod.Source), rigSliceOf(oldMod.Source), gid .. " R15 body table byte-identical")
		end
	end
	check(string.find(msrc, 'roar = { clip = "guardian_roar", speed = 1.05 },', 1, true) ~= nil, "g6 roar clip/speed unchanged")
	check(string.find(msrc, 'chase = { clip = "run_fast", speed = 1.12 },', 1, true) ~= nil, "g6 chase clip/speed unchanged")
	check(string.find(msrc, 'roar = { clip = "guardian_roar", speed = 0.78 },', 1, true) ~= nil, "g4 roar clip/speed unchanged")
	local gc = rep:FindFirstChild("GameConfig") :: any
	if gc ~= nil then
		check(string.find(gc.Source, 'GameConfig.Version = "0.101.0"', 1, true) ~= nil, "GameConfig.Version 0.101.0 after 0.101.0 bump")
	end
end)

-- ===== 11. doc and registration =====
test("qcunitv81: docs/QC_UNITS_V81.md is a long staged plan with 3 stages, numbers and rollback", function()
	check(exists(DOC_PATH), "doc exists")
	local doc = fs.readFile(DOC_PATH)
	check(#doc > 12000, "doc is a long staged plan")
	local lower = string.lower(doc)
	for _, needle in ipairs({ "stage 1", "stage 2", "stage 3", "rollback", "3000", "3,000", "r15", "30 studs", "100 studs", "software render", "no paid", "never", "public", "plain text", "navy glass", "free packs", "pvp", "publisher", "upload" }) do
		check(string.find(lower, needle, 1, true) ~= nil, "doc names: " .. needle)
	end
	for _, r in ipairs(audit.rows) do
		check(string.find(doc, "| " .. r.id .. " |", 1, true) ~= nil or string.find(doc, "| " .. r.id .. " (guardian) |", 1, true) ~= nil, "audit table has row " .. r.id)
	end
	check(string.find(lower, "place1.rbxl", 1, true) ~= nil, "doc names Place1.rbxl")
end)

test("qcunitv81: tests are registered in devtools/verify.mjs", function()
	check(exists(VERIFY_PATH), "verify.mjs exists")
	local vm = fs.readFile(VERIFY_PATH)
	check(string.find(vm, "qcunitv81_tests.luau", 1, true) ~= nil, "TEST_FILES lists qcunitv81_tests.luau")
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
