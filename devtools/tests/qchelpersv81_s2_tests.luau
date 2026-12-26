--!strict
-- qchelpersv81_s2_tests.luau: Helper QC V81 stage 2 rebuild (3 helpers: Intern, Editor, Producer).
-- Failing-first tests: the pure mapping module, uploaded asset ids, built models, R15 body,
-- accessory caps, legacy fallback ids, check script, apply/rollback cycle, renders, docs and gate.
-- Place1.rbxl in the repo is never written; apply/rollback runs on a /tmp copy.
-- Run from devtools/: lune run tests/qchelpersv81_s2_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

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
local S2 = pick("qchelpersv81/s2", "devtools/qchelpersv81/s2")
local PROMO = pick("../promo/qchelpers_v81/s2", "promo/qchelpers_v81/s2")
local DOC = pick("../docs/QC_HELPERS_V81.md", "docs/QC_HELPERS_V81.md")
local VERIFY = pick("verify.mjs", "devtools/verify.mjs")
local APPLY = S2 .. "/apply_qchelpersv81_s2.luau"
local CHECK = S2 .. "/check_helpers_s2.luau"
local MAPPING = S2 .. "/QcHelpersV81S2.luau"
local ASSETS = S2 .. "/asset_ids_s2.json"

local Q = require("../qchelpersv81/s2/QcHelpersV81S2")

local passed, failed = 0, 0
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
local function contains(hay: string, needle: string): boolean
	return string.find(hay, needle, 1, true) ~= nil
end
local function sha256(path: string): string
	local res = process.exec("sha256sum", { path })
	check(res.ok, "sha256sum failed for " .. path)
	return string.match(res.stdout, "^(%x+)") or ""
end
local function runLune(args: { string }): any
	return process.exec("lune", args)
end
local function rigBlock(src: string): string
	local a = string.find(src, "\trig = {", 1, true)
	local b = string.find(src, "\n\taccessories = {", 1, true)
	if a == nil or b == nil or b <= a then
		return ""
	end
	return string.sub(src, a, b - 1)
end
local function countOccurrences(hay: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local i = string.find(hay, needle, pos, true)
		if i == nil then
			break
		end
		n += 1
		pos = i + #needle
	end
	return n
end

local EXPECT = {
	helper_intern = { new = "137422559062990", old = "131820464673726", cap = 2400, tris = 2360, total = 2552, before = 15644, beforeAcc = 15452 },
	helper_editor = { new = "126501349164833", old = "72667551717722", cap = 2600, tris = 2008, total = 2200, before = 15412, beforeAcc = 15220 },
	helper_producer = { new = "123389423812832", old = "126150266012387", cap = 2800, tris = 2142, total = 2334, before = 15888, beforeAcc = 15696 },
}

-- ===== 1. pure mapping module =====
test("qchelpersv81 s2: pure mapping module exists, no Roblox APIs, 3 real helpers only", function()
	check(exists(MAPPING), "missing " .. MAPPING)
	local src = fs.readFile(MAPPING)
	for _, banned in ipairs({ "GetService", "Instance.new", "require(", "task.", "script.", "game:", "workspace:", "HttpService", "publish.mjs" }) do
		check(not contains(src, banned), "mapping contains banned token: " .. banned)
	end
	eq(Q.Pass, "QC Helpers V81 Stage 2", "pass")
	eq(Q.Id, "qc_helpers_v81_s2", "id")
	eq(Q.Marker, "QcHelpersV81S2", "marker")
	eq(Q.MarkerValue, "V81-QC-H-S2", "marker value")
	eq(Q.TriBudget, 3000, "tri budget")
	eq(Q.BodyTriangles, 192, "body tris")
	eq(Q.GroupId, "5809182", "group")
	eq(#Q.Order, 3, "helper count")
	eq(Q.Order[1], "helper_intern", "order 1")
	eq(Q.Order[2], "helper_editor", "order 2")
	eq(Q.Order[3], "helper_producer", "order 3")
	local n = 0
	for _ in pairs(Q.Helpers) do
		n += 1
	end
	eq(n, 3, "helper table length")
end)

-- ===== 2. ids, caps, tris, legacy fallback =====
test("qchelpersv81 s2: new ids, legacy ids, caps 2400/2600/2800 and triangle counts", function()
	for _, key in ipairs(Q.Order) do
		local h = Q.Helpers[key]
		local e = EXPECT[key]
		eq(h.modelAssetId, e.new, key .. " new id")
		eq(h.legacyModelAssetId, e.old, key .. " legacy id")
		eq(h.legacyModuleName, "Unit_" .. e.old, key .. " legacy module")
		eq(h.moduleName, "Unit_" .. e.new, key .. " module")
		eq(h.accessoryCap, e.cap, key .. " cap")
		eq(h.accessoryTriangles, e.tris, key .. " accessory tris")
		eq(h.bodyTriangles, 192, key .. " body tris")
		eq(h.totalTriangles, e.total, key .. " total tris")
		eq(h.trianglesBefore.total, e.before, key .. " before total")
		eq(h.trianglesBefore.accessories, e.beforeAcc, key .. " before accessories")
		check(h.legacyModelAssetId ~= h.modelAssetId, key .. " new id equals legacy")
		check(h.legacyModelAssetId == e.old, key .. " legacy id lost")
		check(h.accessoryTriangles <= h.accessoryCap, key .. " over cap")
		check(h.totalTriangles <= 3000, key .. " total over 3000")
	end
	eq(Q.Helpers.helper_intern.legacyModelAssetId, "131820464673726", "intern legacy")
	eq(Q.Helpers.helper_editor.legacyModelAssetId, "72667551717722", "editor legacy")
	eq(Q.Helpers.helper_producer.legacyModelAssetId, "126150266012387", "producer legacy")
end)

-- ===== 3. mapping helpers =====
test("qchelpersv81 s2: withinCap, within3000, legacyId, reverse lookups and reduction", function()
	for _, key in ipairs(Q.Order) do
		local e = EXPECT[key]
		check(Q.withinCap(key), key .. " withinCap")
		check(Q.within3000(key), key .. " within3000")
		eq(Q.legacyId(key), e.old, key .. " legacyId")
		eq(Q.helperKeyForModelId(e.new), key, key .. " model lookup")
		eq(Q.helperKeyForLegacyId(e.old), key, key .. " legacy lookup")
		eq(Q.reduction(key), e.beforeAcc - e.tris, key .. " reduction")
		check(Q.withinCap(key .. "_unknown") == false, "unknown key withinCap")
		check(Q.within3000(key .. "_unknown") == false, "unknown key within3000")
		check(Q.legacyId(key .. "_unknown") == nil, "unknown key legacyId")
	end
	eq(Q.helperKeyForModelId("0"), nil, "unknown model id")
end)

-- ===== 4. built models: R15 body + accessories under the cap =====
test("qchelpersv81 s2: built models are standard R15 body (192 tris) plus accessories under each cap", function()
	for _, key in ipairs(Q.Order) do
		local e = EXPECT[key]
		local b = serde.decode("json", fs.readFile(S2 .. "/models/" .. key .. "/build.json"))
		eq(b.rigType, "R15", key .. " rigType")
		eq(b.body_triangles, 192, key .. " body tris")
		eq(b.accessory_triangles, e.tris, key .. " accessory tris")
		eq(b.accessory_triangles <= e.cap, true, key .. " over cap")
		eq(b.triangles, e.total, key .. " total")
		check(b.triangles <= 3000, key .. " total over 3000")
		eq(b.within_budget, true, key .. " within budget")
		eq(b.accessory_budget, e.cap, key .. " budget")
		eq(b.parts, 16, key .. " parts")
		eq(b.bones, 15, key .. " bones")
		eq(b.scale, 1, key .. " scale")
		check(#b.accessories > 0, key .. " no accessories")
		local accSum = 0
		for name, n in pairs(b.part_tris) do
			if string.sub(name, 1, 4) == "Acc_" then
				accSum += n
			end
		end
		eq(accSum, e.tris, key .. " part_tris sum")
		for _, a in ipairs(b.accessories) do
			check(a.host ~= "HumanoidRootPart", key .. " accessory on HumanoidRootPart")
			check(string.sub(a.name, 1, 4) == "Acc_", key .. " bad accessory name")
			check(a.host ~= nil and a.host ~= "", key .. " accessory without host")
		end
	end
end)

-- ===== 5. asset ids file =====
test("qchelpersv81 s2: asset_ids_s2.json records 3 uploaded Approved ids in group 5809182 with old ids as previous", function()
	check(exists(ASSETS), "missing " .. ASSETS)
	local d = serde.decode("json", fs.readFile(ASSETS))
	eq(d.uploaded, true, "uploaded")
	eq(d.count, 3, "count")
	eq(d.groupId, "5809182", "groupId")
	eq(#d.items, 3, "items")
	local seen: { [string]: boolean } = {}
	for _, item in ipairs(d.items) do
		local e = EXPECT[item.id]
		check(e ~= nil, "unknown helper " .. tostring(item.id))
		check(not seen[item.modelAssetId], "duplicate new id")
		seen[item.modelAssetId] = true
		eq(item.modelAssetId, e.new, item.id .. " modelAssetId")
		eq(item.previousModelAssetId, e.old, item.id .. " previousModelAssetId")
		eq(item.moderationState, "Approved", item.id .. " moderation")
		eq(item.state, "Active", item.id .. " state")
		eq(item.groupId, "5809182", item.id .. " group")
		eq(item.uploaded, true, item.id .. " uploaded")
		eq(item.accessoryTriangles, e.tris, item.id .. " tris")
		eq(item.accessoryCap, e.cap, item.id .. " cap")
		eq(item.bodyTriangles, 192, item.id .. " body")
		eq(item.withinCap, true, item.id .. " withinCap")
		eq(item.within3000, true, item.id .. " within3000")
		check(#item.displayName <= 32, item.id .. " display name not short")
		eq(item.glbSha256, sha256(pick(item.glb, "../" .. item.glb)), item.id .. " glb sha256")
	end
end)

-- ===== 6. module sources =====
test("qchelpersv81 s2: Unit_<newId>.luau modules keep the standard R15 body and list every accessory", function()
	for _, key in ipairs(Q.Order) do
		local e = EXPECT[key]
		local p = S2 .. "/modules/Unit_" .. e.new .. ".luau"
		check(exists(p), "missing " .. p)
		local src = fs.readFile(p)
		check(contains(src, 'modelAssetId = "' .. e.new .. '"'), key .. " modelAssetId")
		check(contains(src, 'rigType = "R15"'), key .. " rigType")
		check(contains(src, "size = { 1.159, 1.182, 1.161 }"), key .. " head size not standard R15")
		check(contains(src, "size = { 1.001, 1.242, 1.002 }"), key .. " arm size not standard R15")
		check(contains(src, "size = { 0.984, 0.316, 1.028 }"), key .. " hand size not standard R15")
		check(contains(src, "size = { 1.009, 0.312, 1.001 }"), key .. " foot size not standard R15")
		check(contains(src, "hipHeight = 2.192"), key .. " hipHeight")
		check(contains(src, "rootHeight = 3.192"), key .. " rootHeight")
		local rig = rigBlock(src)
		check(rig ~= "", key .. " rig block missing")
		eq(countOccurrences(rig, "{ name = \""), 16, key .. " rig rows")
		eq(countOccurrences(rig, "joint = \""), 15, key .. " joints")
		local b = serde.decode("json", fs.readFile(S2 .. "/models/" .. key .. "/build.json"))
		for _, a in ipairs(b.accessories) do
			check(contains(src, '"' .. a.name .. '"'), key .. " missing accessory " .. a.name)
		end
	end
end)

-- ===== 7. check script (applied repo place and pending rollback copy, read-only) =====
test("qchelpersv81 s2: check script passes on the applied place and on a rolled-back pending copy, and writes no place changes", function()
	local before = sha256(PLACE)
	local res = runLune({ "run", CHECK })
	check(res.code == 0, "check script exit " .. tostring(res.code) .. ": " .. res.stdout .. res.stderr)
	check(contains(res.stdout, "HELPERS S2 CHECK: PASS"), "check summary: " .. res.stdout)
	check(contains(res.stdout, "state=applied"), "check state not applied: " .. res.stdout)
	check(not contains(res.stdout, "\nFAIL"), "check printed FAIL lines")
	eq(sha256(PLACE), before, "check script changed the place")
	local r = process.exec("mktemp", { "-d", "/tmp/qchelpers_s2_chk.XXXXXX" })
	check(r.ok, "mktemp failed")
	local dir = string.gsub(r.stdout, "%s+$", "")
	local pend = dir .. "/pending.rbxl"
	process.exec("cp", { PLACE, pend })
	local rb = runLune({ "run", APPLY, "--place", pend, "--rollback", S2 .. "/rollback_qchelpersv81_s2.json", "--apply" })
	check(rb.code == 0, "rollback copy failed: " .. rb.stdout .. rb.stderr)
	local res2 = runLune({ "run", CHECK, "--place", pend })
	check(res2.code == 0, "pending check exit " .. tostring(res2.code) .. ": " .. res2.stdout .. res2.stderr)
	check(contains(res2.stdout, "HELPERS S2 CHECK: PASS"), "pending check summary: " .. res2.stdout)
	check(contains(res2.stdout, "state=pending"), "check state not pending: " .. res2.stdout)
	eq(sha256(PLACE), before, "pending check changed the repo place")
	process.exec("rm", { "-rf", dir })
end)

-- ===== 8. real apply / rollback on a /tmp copy =====
local tmpRes = process.exec("mktemp", { "-d", "/tmp/qchelpers_s2_test.XXXXXX" })
check(tmpRes.ok, "mktemp failed")
local TMP = string.gsub(tmpRes.stdout, "%s+$", "")
local WORK = TMP .. "/work.rbxl"
local PENDING_BASE = TMP .. "/pending_base.rbxl"
process.exec("cp", { PLACE, PENDING_BASE })
local rbBase = runLune({ "run", APPLY, "--place", PENDING_BASE, "--rollback", S2 .. "/rollback_qchelpersv81_s2.json", "--apply" })
check(rbBase.code == 0, "pending base rollback failed: " .. rbBase.stdout .. rbBase.stderr)
local BASE_SHA = sha256(PENDING_BASE)
process.exec("cp", { PENDING_BASE, WORK })

local function snapshot(path: string): any
	local game = roblox.deserializePlace(fs.readFile(path))
	local ss = game:GetService("ServerStorage")
	local rs = game:GetService("ReplicatedStorage")
	local snap: any = {
		marker = rs:GetAttribute("QcHelpersV81S2"),
		manifest = (ss:FindFirstChild("PropManifest") :: any).Source,
		gameConfig = ((rs:FindFirstChild("GameConfig") or ss:FindFirstChild("GameConfig")) :: any).Source,
		modules = {},
		legacy = {},
	}
	for _, key in ipairs(Q.Order) do
		local e = EXPECT[key]
		local m = ss:FindFirstChild("Unit_" .. e.new)
		snap.modules[key] = m ~= nil and m:IsA("ModuleScript") and (m :: any).Source or nil
		snap.modules[key .. "_marker"] = m ~= nil and (m :: any):GetAttribute("QcHelpersV81S2") or nil
		snap.legacy[key] = ss:FindFirstChild("Unit_" .. e.old) ~= nil
	end
	return snap
end

local baseSnap = snapshot(PENDING_BASE)
local dry = runLune({ "run", APPLY, "--place", WORK })
local shaAfterDry = sha256(WORK)
local apply = runLune({ "run", APPLY, "--place", WORK, "--apply", "--rollback-file", TMP .. "/rb.json" })
local shaAfterApply = sha256(WORK)
local appliedSnap = snapshot(WORK)
local second = runLune({ "run", APPLY, "--place", WORK, "--apply" })
local shaAfterSecond = sha256(WORK)
local rollback = runLune({ "run", APPLY, "--place", WORK, "--rollback", TMP .. "/rb.json", "--apply" })
local shaAfterRollback = sha256(WORK)
local rolledSnap = snapshot(WORK)

test("qchelpersv81 s2: apply dry run exits 0 and writes nothing", function()
	eq(dry.code, 0, "dry run exit: " .. dry.stderr)
	check(contains(dry.stdout, "dry run only: no file written."), "dry run message: " .. dry.stdout)
	eq(shaAfterDry, BASE_SHA, "dry run changed the place")
end)

test("qchelpersv81 s2: apply inserts 3 modules, swaps PropManifest helper ids, keeps old ids as legacy, sets marker", function()
	eq(apply.code, 0, "apply exit: " .. apply.stdout .. apply.stderr)
	check(contains(apply.stdout, "WROTE 3 new Unit_<id> module(s)"), "apply message: " .. apply.stdout)
	check(contains(apply.stdout, "marker QcHelpersV81S2=V81-QC-H-S2"), "marker line")
	check(shaAfterApply ~= BASE_SHA, "apply did not change the place")
	eq(appliedSnap.marker, "V81-QC-H-S2", "marker attribute")
	for _, key in ipairs(Q.Order) do
		local e = EXPECT[key]
		eq(appliedSnap.modules[key], fs.readFile(S2 .. "/modules/Unit_" .. e.new .. ".luau"), key .. " module source")
		eq(appliedSnap.modules[key .. "_marker"], "V81-QC-H-S2", key .. " module marker")
		check(appliedSnap.legacy[key], key .. " old module removed")
		check(contains(appliedSnap.manifest, 'modelAssetId = "' .. e.new .. '"'), key .. " manifest active id")
		check(contains(appliedSnap.manifest, 'legacy = { modelAssetId = "' .. e.old .. '", moduleName = "Unit_' .. e.old .. '"'), key .. " manifest legacy id")
	end
	check(contains(appliedSnap.manifest, 'price = 1000'), "intern price lost")
	check(contains(appliedSnap.manifest, 'price = 15000'), "editor price lost")
	check(contains(appliedSnap.manifest, 'price = 280000'), "producer price lost")
	check(contains(appliedSnap.manifest, 'income = 30'), "producer income lost")
	eq(appliedSnap.gameConfig, baseSnap.gameConfig, "GameConfig changed")
	check(contains(appliedSnap.gameConfig, 'Version = "0.116.0"'), "GameConfig.Version changed")
end)

test("qchelpersv81 s2: second apply is a no-op and rollback restores PropManifest, clears marker and removes new modules", function()
	eq(second.code, 0, "second apply exit: " .. second.stderr)
	check(contains(second.stdout, "already applied (V81-QC-H-S2)"), "second apply message: " .. second.stdout)
	eq(shaAfterSecond, shaAfterApply, "second apply changed the file")
	eq(rollback.code, 0, "rollback exit: " .. rollback.stdout .. rollback.stderr)
	check(contains(rollback.stdout, "ROLLBACK complete"), "rollback message")
	eq(rolledSnap.manifest, baseSnap.manifest, "PropManifest not restored")
	eq(rolledSnap.marker, nil, "marker not cleared")
	eq(rolledSnap.gameConfig, baseSnap.gameConfig, "GameConfig changed by rollback")
	for _, key in ipairs(Q.Order) do
		check(rolledSnap.modules[key] == nil, key .. " new module still present after rollback")
		check(rolledSnap.legacy[key], key .. " old legacy module lost after rollback")
	end
	-- rollback restores every script and instance; the file differs from the baseline only by the
	-- cleared ReplicatedStorage attribute block (10 bytes in Lune's rbx serialization).
	check(math.abs(#fs.readFile(WORK) - #fs.readFile(PENDING_BASE)) <= 16, "rollback file size drifted")
end)

test("qchelpersv81 s2: applied state fails closed on tampered module (R15 body not standard) and on wrong id", function()
	local game = roblox.deserializePlace(fs.readFile(PLACE))
	local ss = game:GetService("ServerStorage")
	local bad = (ss:FindFirstChild("Unit_137422559062990"))
	check(bad ~= nil, "repo place should be applied")
	-- tampered module source: scaled head is not standard R15
	local modSrc = fs.readFile(S2 .. "/modules/Unit_137422559062990.luau")
	local tampered = string.gsub(modSrc, "size = { 1.159, 1.182, 1.161 }", "size = { 1.217, 1.241, 1.219 }", 1)
	check(tampered ~= modSrc, "tamper did not change source")
	local tmpMod = TMP .. "/Unit_137422559062990.luau"
	fs.writeFile(tmpMod, tampered)
	local data = serde.decode("json", fs.readFile(ASSETS))
	for _, item in ipairs(data.items) do
		if item.id == "helper_intern" then
			item.moduleSource = tmpMod
		end
	end
	local tmpData = TMP .. "/asset_ids_tampered.json"
	fs.writeFile(tmpData, serde.encode("json", data, true))
	process.exec("cp", { PENDING_BASE, TMP .. "/tamper.rbxl" })
	local res = runLune({ "run", APPLY, "--place", TMP .. "/tamper.rbxl", "--data", tmpData, "--apply" })
	check(res.code ~= 0, "tampered module was accepted")
	check(contains(res.stdout .. res.stderr, "missing R15 body anchor"), "tamper error message: " .. res.stdout .. res.stderr)
	-- wrong id in data file
	local data2 = serde.decode("json", fs.readFile(ASSETS))
	data2.items[1].modelAssetId = "1"
	local tmpData2 = TMP .. "/asset_ids_wrongid.json"
	fs.writeFile(tmpData2, serde.encode("json", data2, true))
	local res2 = runLune({ "run", APPLY, "--place", TMP .. "/tamper.rbxl", "--data", tmpData2, "--apply" })
	check(res2.code ~= 0, "wrong id was accepted")
	check(contains(res2.stdout .. res2.stderr, "does not match QcHelpersV81S2.luau"), "wrong id message: " .. res2.stdout .. res2.stderr)
end)

-- ===== 9. renders =====
test("qchelpersv81 s2: 18 renders 800x800 + 3 reference sheets + contact sheet + README + render report", function()
	local frames = 0
	for _, key in ipairs(Q.Order) do
		for _, tag in ipairs({ "before", "after" }) do
			for _, view in ipairs({ "front", "side", "three_quarter" }) do
				local p = PROMO .. "/" .. key .. "_" .. tag .. "_" .. view .. ".png"
				check(exists(p), "missing render " .. p)
				local png = fs.readFile(p)
				check(string.byte(png, 1, 8) == 137 and string.byte(png, 2) == 80 and string.byte(png, 3) == 78 and string.byte(png, 4) == 71, "not a PNG: " .. p)
				local b1, b2, b3, b4 = string.byte(png, 17, 20)
				local c1, c2, c3, c4 = string.byte(png, 21, 24)
				eq(b1 * 16777216 + b2 * 65536 + b3 * 256 + b4, 800, p .. " width")
				eq(c1 * 16777216 + c2 * 65536 + c3 * 256 + c4, 800, p .. " height")
				frames += 1
			end
		end
		check(exists(PROMO .. "/" .. key .. "_refsheet_s2.png"), "missing refsheet " .. key)
	end
	eq(frames, 18, "frame count")
	check(exists(PROMO .. "/contact_sheet_s2.png"), "missing contact sheet")
	check(exists(PROMO .. "/README.md"), "missing promo README")
	check(contains(fs.readFile(PROMO .. "/README.md"), "SOFTWARE RENDER"), "README missing software render note")
	local report = serde.decode("json", fs.readFile(S2 .. "/render_report_s2.json"))
	eq(report.notStudio, true, "notStudio")
	eq(report.sameCameraForBeforeAfter, true, "same camera")
	eq(report.frameSize[1], 800, "report width")
	eq(report.frameSize[2], 800, "report height")
	for _, key in ipairs(Q.Order) do
		check(report.helpers[key] ~= nil, "report missing " .. key)
		eq(report.helpers[key].views.front.before, key .. "_before_front.png", key .. " front before")
		eq(report.helpers[key].views.side.after, key .. "_after_side.png", key .. " side after")
		eq(report.helpers[key].views.three_quarter.after, key .. "_after_three_quarter.png", key .. " 3/4 after")
	end
	check(exists(S2 .. "/render_helpers_s2.py"), "missing render script")
	check(exists(S2 .. "/compose_helpers_s2.py"), "missing compose script")
end)

-- ===== 10. docs, gate and apply script guards =====
test("qchelpersv81 s2: doc records stage 2 ids, caps, tri counts, renders and commands", function()
	check(exists(DOC), "missing " .. DOC)
	local d = fs.readFile(DOC)
	for _, needle in ipairs({
		"Stage 2", "137422559062990", "126501349164833", "123389423812832",
		"2,360", "2,008", "2,142", "promo/qchelpers_v81/s2", "apply_qchelpersv81_s2.luau",
		"QcHelpersV81S2", "V81-QC-H-S2", "15,452", "15,220", "15,696",
	}) do
		check(contains(d, needle), "doc missing " .. needle)
	end
end)

test("qchelpersv81 s2: verify.mjs registers the test and the helpers-s2 gate entry", function()
	check(exists(VERIFY), "missing " .. VERIFY)
	local v = fs.readFile(VERIFY)
	check(contains(v, 'join("tests", "qchelpersv81_s2_tests.luau")'), "test file not registered")
	check(contains(v, 'id: "helpers-s2"'), "helpers-s2 gate entry missing")
	check(contains(v, "qchelpersv81/s2/check_helpers_s2.luau"), "check script not referenced")
	check(contains(v, "HELPERS S2 CHECK:"), "check summary not parsed")
end)

test("qchelpersv81 s2: apply script is dry-run by default, rollback-capable, no upload or publish", function()
	check(exists(APPLY), "missing " .. APPLY)
	local s = fs.readFile(APPLY)
	check(contains(s, "--apply"), "no --apply flag")
	check(contains(s, "--rollback"), "no --rollback flag")
	check(contains(s, "dry run only: no file written."), "no dry run message")
	check(contains(s, "already applied"), "no idempotent message")
	check(contains(s, "ROLLBACK complete"), "no rollback message")
	check(contains(s, "partial apply"), "no partial-state guard")
	check(contains(s, "V81-QC-H-S2"), "no marker value")
	for _, banned in ipairs({ "publish.mjs", "HttpService", "GameConfig.Version =", "rbxasset", ".env", "apiKey", "api_key" }) do
		check(not contains(s, banned), "apply script contains banned token: " .. banned)
	end
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
