--!strict
-- check_helpers_s2.luau: read-only check for the Helper QC V81 stage 2 rebuild.
-- Verifies the pure mapping, the 3 uploaded helper models (Intern, Editor, Producer), the
-- standard R15 body, the per-helper accessory caps, the legacy fallback ids, the module
-- sources, the renders, the docs, the test registration and the apostrophe-free apply script.
-- Place1.rbxl is never written; the check works in pending (main, before the publisher applies)
-- and applied (after apply_qchelpersv81_s2.luau) states.
--
-- Run from devtools/: lune run qchelpersv81/s2/check_helpers_s2.luau [--report <txt>]
-- Run from repo root: lune run devtools/qchelpersv81/s2/check_helpers_s2.luau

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

local function repoFile(rel: string): string
	return pick(rel, "../" .. rel)
end

local function rigBlock(src: string): string
	local a = string.find(src, "\trig = {", 1, true)
	local b = string.find(src, "\n\taccessories = {", 1, true)
	if a == nil or b == nil or b <= a then
		return ""
	end
	return string.sub(src, a, b - 1)
end

local PLACE: string = pick("../Place1.rbxl", "Place1.rbxl")
local S2 = pick("qchelpersv81/s2", "devtools/qchelpersv81/s2")
local PROMO = pick("../promo/qchelpers_v81/s2", "promo/qchelpers_v81/s2")
local DOC = pick("../docs/QC_HELPERS_V81.md", "docs/QC_HELPERS_V81.md")
local VERIFY = pick("verify.mjs", "devtools/verify.mjs")
local TESTS = pick("tests/qchelpersv81_s2_tests.luau", "devtools/tests/qchelpersv81_s2_tests.luau")

local mappingPath = S2 .. "/QcHelpersV81S2.luau"
local Q = require("." .. ((S2 == "qchelpersv81/s2") and "/QcHelpersV81S2" or "/devtools/qchelpersv81/s2/QcHelpersV81S2"))

local args = process.args
local reportPath: string? = nil
local placeOverride: string? = nil
for i, a in ipairs(args) do
	if a == "--report" then
		reportPath = args[i + 1]
	elseif a == "--place" then
		placeOverride = args[i + 1]
	end
end
if placeOverride ~= nil then
	PLACE = placeOverride :: string
end

local passed, failed = 0, 0
local lines: { string } = {}
local function out(line: string)
	table.insert(lines, line)
	print(line)
end
local function checkCase(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		out("PASS  " .. name)
	else
		failed += 1
		out("FAIL  " .. name .. " -> " .. tostring(err))
	end
end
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
local function contains(hay: string, needle: string): boolean
	return string.find(hay, needle, 1, true) ~= nil
end
local function sha256(path: string): string
	local res = process.exec("sha256sum", { path })
	check(res.ok, "sha256sum failed for " .. path)
	return string.match(res.stdout, "^(%x+)") or ""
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
	helper_intern = { new = "137422559062990", old = "131820464673726", cap = 2400, tris = 2360, before = 15452 },
	helper_editor = { new = "126501349164833", old = "72667551717722", cap = 2600, tris = 2008, before = 15220 },
	helper_producer = { new = "123389423812832", old = "126150266012387", cap = 2800, tris = 2142, before = 15696 },
}
local VALID_HOSTS = {
	Head = true, UpperTorso = true, LowerTorso = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
	RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
	RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
}

-- ------------------------------------------------------------------ mapping module
checkCase("mapping: QcHelpersV81S2.luau exists and is pure (no Roblox APIs, no require, no task)", function()
	check(exists(mappingPath), "missing " .. mappingPath)
	local src = fs.readFile(mappingPath)
	for _, banned in ipairs({ "GetService", "Instance.new", "require(", "task.", "script.", "game:", "workspace:", "HttpService", "publish.mjs" }) do
		check(not contains(src, banned), "mapping contains banned token: " .. banned)
	end
	eq(Q.Pass, "QC Helpers V81 Stage 2", "pass")
	eq(Q.Marker, "QcHelpersV81S2", "marker")
	eq(Q.MarkerValue, "V81-QC-H-S2", "marker value")
	eq(Q.GroupId, "5809182", "group")
	eq(Q.TriBudget, 3000, "tri budget")
	eq(Q.BodyTriangles, 192, "body triangles")
end)

checkCase("mapping: 3 real helpers only (Intern, Editor, Producer) in order", function()
	eq(#Q.Order, 3, "helper count")
	eq(Q.Order[1], "helper_intern", "order 1")
	eq(Q.Order[2], "helper_editor", "order 2")
	eq(Q.Order[3], "helper_producer", "order 3")
	eq(Q.Helpers.helper_intern.name, "Intern", "intern name")
	eq(Q.Helpers.helper_editor.name, "Editor", "editor name")
	eq(Q.Helpers.helper_producer.name, "Producer", "producer name")
end)

checkCase("mapping: new ids, legacy fallback ids, caps and triangle counts match the QC doc", function()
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
		eq(h.totalTriangles, e.tris + 192, key .. " total tris")
		eq(h.trianglesBefore.accessories, e.before, key .. " before tris")
		check(h.legacyModelAssetId ~= h.modelAssetId, key .. " new id equals legacy id")
		check(string.match(h.modelAssetId, "^%d+$") ~= nil, key .. " new id is not numeric")
		check(string.match(h.legacyModelAssetId, "^%d+$") ~= nil, key .. " legacy id is not numeric")
	end
end)

checkCase("mapping: every helper accessory count is at or under its cap and total <= 3000", function()
	for _, key in ipairs(Q.Order) do
		check(Q.withinCap(key), key .. " over accessory cap")
		check(Q.within3000(key), key .. " total over 3000")
		eq(Q.helperKeyForModelId(Q.Helpers[key].modelAssetId), key, key .. " reverse lookup")
		eq(Q.helperKeyForLegacyId(Q.Helpers[key].legacyModelAssetId), key, key .. " legacy lookup")
		eq(Q.legacyId(key), EXPECT[key].old, key .. " legacyId")
		check(Q.reduction(key) > 0, key .. " no reduction")
	end
	eq(Q.Helpers.helper_intern.accessoryCap, 2400, "intern cap")
	eq(Q.Helpers.helper_editor.accessoryCap, 2600, "editor cap")
	eq(Q.Helpers.helper_producer.accessoryCap, 2800, "producer cap")
end)

-- ------------------------------------------------------------------ uploaded asset ids
local assetData: any = nil
checkCase("assets: asset_ids_s2.json lists 3 uploaded Approved models in group 5809182", function()
	local p = S2 .. "/asset_ids_s2.json"
	check(exists(p), "missing " .. p)
	assetData = serde.decode("json", fs.readFile(p))
	eq(assetData.uploaded, true, "uploaded")
	eq(assetData.groupId, "5809182", "groupId")
	eq(assetData.count, 3, "count")
	eq(#assetData.items, 3, "items")
	for _, item in ipairs(assetData.items) do
		local e = EXPECT[item.id]
		check(e ~= nil, "unknown helper " .. tostring(item.id))
		eq(item.modelAssetId, e.new, item.id .. " modelAssetId")
		eq(item.previousModelAssetId, e.old, item.id .. " previousModelAssetId")
		eq(item.moderationState, "Approved", item.id .. " moderationState")
		eq(item.state, "Active", item.id .. " state")
		eq(item.groupId, "5809182", item.id .. " group")
		eq(item.uploaded, true, item.id .. " uploaded")
		eq(item.assetType, "Model", item.id .. " assetType")
		eq(item.accessoryTriangles, e.tris, item.id .. " accessoryTriangles")
		eq(item.accessoryCap, e.cap, item.id .. " accessoryCap")
		eq(item.bodyTriangles, 192, item.id .. " bodyTriangles")
		eq(item.withinCap, true, item.id .. " withinCap")
		eq(item.within3000, true, item.id .. " within3000")
		check(#item.displayName <= 32, item.id .. " display name not short")
		check(contains(item.displayName, "Helper"), item.id .. " display name")
		check(exists(repoFile(item.glb)), "missing glb " .. item.glb)
		eq(sha256(repoFile(item.glb)), item.glbSha256, item.id .. " glb sha256")
	end
end)

-- ------------------------------------------------------------------ built models
checkCase("models: build.json for each helper is standard R15 body (192) plus accessories under the cap", function()
	for _, key in ipairs(Q.Order) do
		local e = EXPECT[key]
		local p = S2 .. "/models/" .. key .. "/build.json"
		check(exists(p), "missing " .. p)
		local b = serde.decode("json", fs.readFile(p))
		eq(b.rigType, "R15", key .. " rigType")
		eq(b.body_triangles, 192, key .. " body tris")
		eq(b.accessory_triangles, e.tris, key .. " accessory tris")
		eq(b.triangles, e.tris + 192, key .. " total tris")
		eq(b.accessory_budget, e.cap, key .. " budget")
		eq(b.within_budget, true, key .. " within_budget")
		eq(b.parts, 16, key .. " parts")
		eq(b.bones, 15, key .. " bones")
		eq(b.scale, 1, key .. " scale")
		check(math.abs(b.height_studs - 5.4572) < 0.001, key .. " height")
		check(#b.accessories > 0, key .. " no accessories")
		local seen: { [string]: boolean } = {}
		for _, a in ipairs(b.accessories) do
			check(string.sub(a.name, 1, 4) == "Acc_", key .. " bad accessory name " .. tostring(a.name))
			check(VALID_HOSTS[a.host] == true, key .. " bad host " .. tostring(a.host))
			check(not seen[a.name], key .. " duplicate accessory " .. a.name)
			seen[a.name] = true
		end
		check(seen["Acc_Head_Face"] and seen["Acc_Head_Hair"] and seen["Acc_Head_Extras"], key .. " head accessories missing")
		check(seen["Acc_RightHand_Extras"] == true, key .. " right hand accessories missing")
		if key == "helper_intern" then
			check(seen["Acc_LeftHand_Extras"] == true, key .. " left hand accessories missing")
		end
		local parts = b.part_tris
		local accSum = 0
		for name, n in pairs(parts) do
			if string.sub(name, 1, 4) == "Acc_" then
				accSum += n
			end
		end
		eq(accSum, e.tris, key .. " part_tris accessory sum")
	end
end)

checkCase("models: clips JSON has 16 R15 rest parts, 15 joints and welded accessories", function()
	for _, key in ipairs(Q.Order) do
		local p = S2 .. "/models/" .. key .. "/" .. key .. ".clips.json"
		check(exists(p), "missing " .. p)
		local c = serde.decode("json", fs.readFile(p))
		eq(c.rigType, "R15", key .. " clips rigType")
		local parts, joints = 0, 0
		for _ in pairs(c.rest) do
			parts += 1
		end
		for _ in ipairs(c.joints) do
			joints += 1
		end
		eq(parts, 16, key .. " rest parts")
		eq(joints, 15, key .. " joints")
		check(#c.accessories > 0, key .. " clips accessories")
	end
end)

-- ------------------------------------------------------------------ module sources
checkCase("modules: Unit_<newId>.luau exists, matches build.json and keeps the standard R15 body", function()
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
		check(contains(src, "Enum.HumanoidRigType.R15"), key .. " RigType R15")
		local clip = S2 .. "/models/" .. key .. "/build.json"
		local b = serde.decode("json", fs.readFile(clip))
		for _, a in ipairs(b.accessories) do
			check(contains(src, '"' .. a.name .. '"'), key .. " module missing accessory " .. a.name)
		end
	end
end)

-- ------------------------------------------------------------------ place state (read-only)
local placeState = "unknown"
checkCase("place: helpers pending or applied, old helper modules kept as legacy fallback", function()
	check(exists(PLACE), "missing place " .. PLACE)
	local game = roblox.deserializePlace(fs.readFile(PLACE))
	local ss = game:GetService("ServerStorage")
	local rs = game:GetService("ReplicatedStorage")
	local manifestInst = ss:FindFirstChild("PropManifest")
	check(manifestInst ~= nil and manifestInst:IsA("ModuleScript"), "missing PropManifest")
	local manifest = (manifestInst :: any).Source
	local marker = rs:GetAttribute(Q.Marker)
	local activeNew, activeOld, legacyOk, legacyMods = 0, 0, 0, 0
	for _, key in ipairs(Q.Order) do
		local e = EXPECT[key]
		local startNeedle = "\t" .. key .. " = {\n"
		check(countOccurrences(manifest, startNeedle) == 1, key .. " manifest anchor")
		local s = string.find(manifest, startNeedle, 1, true) :: number
		local stop = string.find(manifest, "\n\t},\n", s, true) :: number
		local block = string.sub(manifest, s, stop + 4)
		if contains(block, 'modelAssetId = "' .. e.new .. '"') then
			activeNew += 1
		end
		if contains(block, 'modelAssetId = "' .. e.old .. '"') then
			activeOld += 1
		end
		if contains(block, 'legacy = { modelAssetId = "' .. e.old .. '", moduleName = "Unit_' .. e.old .. '"') then
			legacyOk += 1
		end
		local oldInst = ss:FindFirstChild("Unit_" .. e.old)
		check(oldInst ~= nil and oldInst:IsA("ModuleScript"), key .. " old legacy module missing")
		legacyMods += 1
	end
	if activeNew == #Q.Order then
		placeState = "applied"
		check(marker == Q.MarkerValue, "applied but marker is " .. tostring(marker))
		eq(legacyOk, #Q.Order, "legacy field count")
	elseif activeOld == #Q.Order then
		placeState = "pending"
		check(marker == nil, "pending but marker is set: " .. tostring(marker))
	else
		error(string.format("unexpected place state: activeNew=%d activeOld=%d", activeNew, activeOld))
	end
	-- Module presence depends on the whole place state, so check it after the counts.
	for _, key in ipairs(Q.Order) do
		local e = EXPECT[key]
		local newInst = ss:FindFirstChild("Unit_" .. e.new)
		if placeState == "applied" then
			check(newInst ~= nil and newInst:IsA("ModuleScript"), key .. " new module missing in applied state")
			check((newInst :: any).Source == fs.readFile(S2 .. "/modules/Unit_" .. e.new .. ".luau"), key .. " new module source mismatch")
		else
			check(newInst == nil, key .. " new module present in pending state")
		end
	end
	eq(legacyMods, #Q.Order, "legacy modules")
	-- no new model asset module may exist for any other helper
	for _, other in ipairs({ "131820464673726", "72667551717722", "126150266012387" }) do
		local inst = ss:FindFirstChild("Unit_" .. other)
		check(inst ~= nil, "old module removed: Unit_" .. other)
	end
end)

-- ------------------------------------------------------------------ renders
checkCase("renders: 18 frames 800x800 + 3 reference sheets + contact sheet + README + report", function()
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
	check(exists(S2 .. "/render_report_s2.json"), "missing render report")
	local report = serde.decode("json", fs.readFile(S2 .. "/render_report_s2.json"))
	eq(report.notStudio, true, "notStudio")
	eq(report.frameSize[1], 800, "report width")
	eq(report.frameSize[2], 800, "report height")
	for _, key in ipairs(Q.Order) do
		check(report.helpers[key] ~= nil, "report missing " .. key)
		eq(report.helpers[key].views.front.before, key .. "_before_front.png", key .. " front before")
		eq(report.helpers[key].views.three_quarter.after, key .. "_after_three_quarter.png", key .. " 3/4 after")
	end
	check(exists(S2 .. "/render_helpers_s2.py"), "missing render script")
	check(exists(S2 .. "/compose_helpers_s2.py"), "missing compose script")
end)

-- ------------------------------------------------------------------ docs, tests, gate, apply script
checkCase("docs: QC_HELPERS_V81.md records the stage 2 rebuild, new ids, caps and renders", function()
	check(exists(DOC), "missing " .. DOC)
	local d = fs.readFile(DOC)
	for _, needle in ipairs({
		"Stage 2", "137422559062990", "126501349164833", "123389423812832",
		"2,360", "2,008", "2,142", "promo/qchelpers_v81/s2", "apply_qchelpersv81_s2.luau",
		"QcHelpersV81S2", "V81-QC-H-S2",
	}) do
		check(contains(d, needle), "doc missing " .. needle)
	end
end)

checkCase("tests: qchelpersv81_s2_tests.luau exists and verify.mjs registers it plus the helpers-s2 gate", function()
	check(exists(TESTS), "missing " .. TESTS)
	local t = fs.readFile(TESTS)
	check(contains(t, "LUNE TESTS:"), "tests missing LUNE TESTS summary")
	local v = fs.readFile(VERIFY)
	check(contains(v, "qchelpersv81_s2_tests.luau"), "verify.mjs missing test registration")
	check(contains(v, "helpers-s2"), "verify.mjs missing helpers-s2 gate entry")
	check(contains(v, "check_helpers_s2.luau"), "verify.mjs missing check script reference")
end)

checkCase("apply script: dry run by default, marker, idempotent, rollback and safety guards", function()
	local p = S2 .. "/apply_qchelpersv81_s2.luau"
	check(exists(p), "missing " .. p)
	local s = fs.readFile(p)
	check(contains(s, "--apply"), "no --apply flag")
	check(contains(s, "--rollback"), "no --rollback flag")
	check(contains(s, "--place"), "no --place flag")
	check(contains(s, "dry run only: no file written."), "no dry run message")
	check(contains(s, "already applied"), "no idempotent message")
	check(contains(s, "ROLLBACK complete"), "no rollback message")
	check(contains(s, "partial apply"), "no partial-state guard")
	check(contains(s, "V81-QC-H-S2"), "no marker value")
	for _, banned in ipairs({ "publish.mjs", "HttpService", "GameConfig.Version =", "rbxasset", ".env", "apiKey", "api_key" }) do
		check(not contains(s, banned), "apply script contains banned token: " .. banned)
	end
	local applyLine = string.match(s, "local apply = ([^\n]+)") or ""
	check(contains(applyLine, "--apply"), "apply flag does not gate writes")
end)

local summary = string.format("HELPERS S2 CHECK: %s (%d passed, %d failed, state=%s)", failed == 0 and "PASS" or "FAIL", passed, failed, placeState)
out(summary)
if reportPath ~= nil then
	fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
end
if failed > 0 then
	process.exit(1)
end
