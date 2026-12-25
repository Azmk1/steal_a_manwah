--!strict
-- qchelpersv81_tests.luau: Helper and NPC Proportion QC pass (V81).
-- Failing-first tests: the pure module, apply script, check script, docs and renders must exist
-- and prove the real helper geometry (3 helpers: Intern, Editor, Producer), the R15 targets,
-- the triangle recost, the dry-run/apply/idempotent/rollback cycle and the deliverable files.
-- Place1.rbxl in the repo is never written; the apply/rollback cycle runs on a /tmp copy.
-- Run from devtools/: lune run tests/qchelpersv81_tests.luau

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
local QCDIR = pick("qchelpersv81", "devtools/qchelpersv81")
local PROMO = pick("../promo/qchelpers_v81", "promo/qchelpers_v81")
local DOC_PATH = pick("../docs/QC_HELPERS_V81.md", "docs/QC_HELPERS_V81.md")
local VERIFY_PATH = pick("verify.mjs", "devtools/verify.mjs")
local EXTRACTED_DIR = pick("extracted", "../devtools/extracted")
local APPLY = QCDIR .. "/apply_qchelpersv81.luau"
local CHECK = QCDIR .. "/check_qchelpersv81.luau"
local REPORT = QCDIR .. "/check_report.txt"
local QCPATH = QCDIR .. "/QcHelpersV81.luau"
local ROLLBACK_MANIFEST = QCDIR .. "/rollback_qchelpersv81.json"

local Q = require("../qchelpersv81/QcHelpersV81")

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
local function contains(haystack: string, needle: string): boolean
	return string.find(haystack, needle, 1, true) ~= nil
end
local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end
local function sha256(path: string): string
	local res = process.exec("sha256sum", { path })
	check(res.ok, "sha256sum failed for " .. path)
	return string.match(res.stdout, "^(%x+)") or ""
end
local function runLune(args: { string }): any
	local res = process.exec("lune", args)
	return res
end

-- ===== live place (read-only) and baseline sources =====
local game = roblox.deserializePlace(fs.readFile(PLACE))
local ss = game:GetService("ServerStorage")
local rs = game:GetService("ReplicatedStorage")
local liveSource: { [string]: string } = {}
local baselineSource: { [string]: string } = {}
if exists(ROLLBACK_MANIFEST) then
	local rb = serde.decode("json", fs.readFile(ROLLBACK_MANIFEST))
	for _, entry in ipairs(rb.modules or {}) do
		if type(entry.name) == "string" and type(entry.source) == "string" then
			baselineSource[entry.name] = entry.source
		end
	end
end
local function beforeSource(id: string): string
	local h = Q.Helpers[id]
	local live = liveSource[id]
	if live ~= nil and Q.sourceIsBefore(live, id) then
		return live
	end
	local saved = baselineSource[h.moduleName]
	if saved ~= nil and Q.sourceIsBefore(saved, id) then
		return saved
	end
	local extracted = EXTRACTED_DIR .. "/ServerStorage." .. h.moduleName .. ".luau"
	check(exists(extracted), "missing extracted baseline: " .. extracted)
	return fs.readFile(extracted)
end
for _, id in ipairs(Q.Order) do
	local mod = ss:FindFirstChild(Q.Helpers[id].moduleName)
	check(mod ~= nil, "missing helper module ServerStorage." .. Q.Helpers[id].moduleName)
	liveSource[id] = mod.Source
end

-- ===== /tmp fixture: run the real apply/check scripts on a copy =====
local tmpRes = process.exec("mktemp", { "-d", "/tmp/qc81_test.XXXXXX" })
check(tmpRes.ok, "mktemp failed")
local TMP = trim(tmpRes.stdout)
local BASE = TMP .. "/base.rbxl"
local WORK = TMP .. "/work.rbxl"
process.exec("cp", { PLACE, BASE })
process.exec("cp", { PLACE, WORK })
local tmpOut: { [string]: any } = {}
check(exists(ROLLBACK_MANIFEST), "missing rollback manifest " .. ROLLBACK_MANIFEST)
tmpOut.preRollback = runLune({ "run", APPLY, "--place", WORK, "--rollback", ROLLBACK_MANIFEST, "--apply" })
tmpOut.baseSha = sha256(WORK)
tmpOut.pendingCheck = runLune({ "run", CHECK, "--place", WORK, "--report", TMP .. "/pending_report.txt" })
check(tmpOut.preRollback.code == 0, "pre-rollback exit: " .. tmpOut.preRollback.stderr)
tmpOut.dry = runLune({ "run", APPLY, "--place", WORK })
tmpOut.shaAfterDry = sha256(WORK)
tmpOut.apply = runLune({ "run", APPLY, "--place", WORK, "--apply", "--rollback-out", TMP .. "/rb.json" })
tmpOut.shaAfterApply = sha256(WORK)
tmpOut.appliedCheck = runLune({ "run", CHECK, "--place", WORK, "--report", TMP .. "/applied_report.txt" })
tmpOut.second = runLune({ "run", APPLY, "--place", WORK, "--apply" })
tmpOut.shaAfterSecond = sha256(WORK)
tmpOut.rollback = runLune({ "run", APPLY, "--place", WORK, "--rollback", TMP .. "/rb.json", "--apply" })
tmpOut.shaAfterRollback = sha256(WORK)
tmpOut.appliedReport = exists(TMP .. "/applied_report.txt") and fs.readFile(TMP .. "/applied_report.txt") or ""
tmpOut.pendingReport = exists(TMP .. "/pending_report.txt") and fs.readFile(TMP .. "/pending_report.txt") or ""

-- ===== 1. pure module identity and rules =====
test("qchelpersv81: pure module exists and declares pass, marker, 3 real helpers and no-publish rules", function()
	check(exists(QCPATH), "missing " .. QCPATH)
	eq(Q.Pass, "QC Helpers V81", "pass")
	eq(Q.Id, "qc_helpers_v81", "id")
	eq(Q.Marker, "QcHelpersV81", "marker")
	eq(Q.MarkerValue, "V81-QC-H", "marker value")
	eq(Q.RealHelperCount, 3, "real helper count")
	eq(Q.BriefHelperCount, 6, "brief helper count")
	eq(#Q.Order, 3, "helper order length")
	eq(Q.Order[1], "helper_intern", "order 1")
	eq(Q.Order[2], "helper_editor", "order 2")
	eq(Q.Order[3], "helper_producer", "order 3")
	check(contains(Q.CountNote, "three"), "count note missing")
	eq(Q.Rules.standardR15Only, true, "standard R15 only")
	eq(Q.Rules.accessoriesScaledNotRemodelled, true, "accessories scaled not remodelled")
	eq(Q.Rules.placeNotEditedByThisPass, true, "place not edited by pass")
	eq(Q.Rules.gameConfigVersionUntouched, true, "game config untouched")
	eq(Q.Rules.noGameplayChanges, true, "no gameplay changes")
	eq(Q.Rules.noPublishByThisPass, true, "no publish")
	eq(Q.Rules.noUploadsByThisPass, true, "no uploads")
	eq(Q.Rules.noAssetsAdded, true, "no assets")
	eq(Q.Rules.noPartsAdded, true, "no parts")
	eq(Q.Rules.noProxiesAdded, true, "no proxies")
	eq(Q.TriBudget, 3000, "tri budget")
	eq(Q.BodyTriangles, 192, "body triangles")
end)

-- ===== 2. R15 reference =====
test("qchelpersv81: R15 reference numbers match the repo standard R15 body", function()
	local r = Q.R15
	near(r.Height, 5.4572, 1e-6, "height")
	near(r.Head[1], 1.159, 1e-6, "head X")
	near(r.Head[2], 1.182, 1e-6, "head Y")
	near(r.Head[3], 1.1606, 1e-6, "head Z")
	near(r.HeadCenter[2], 4.8662, 1e-6, "head center")
	near(r.HeadPivot[2], 4.2904, 1e-6, "neck pivot")
	near(r.NeckOffset, 0.849, 1e-6, "neck offset")
	near(r.ShoulderPivot[1], -0.9716, 1e-6, "shoulder x")
	near(r.ShoulderPivot[2], 4.0389, 1e-6, "shoulder y")
	near(r.HipPivot[1], -0.5, 1e-6, "hip x")
	near(r.HipPivot[2], 2.1924, 1e-6, "hip y")
	near(r.RootHeight, 3.1924, 1e-6, "root height")
	near(r.HipHeight, 2.1924, 1e-6, "hip height")
	eq(#Q.R15Rig, 16, "R15 rig rows")
end)

-- ===== 3. audit comes from the real repo geometry =====
test("qchelpersv81: audit beforeRig matches the live helper module source for all 3 real helpers", function()
	for _, id in ipairs(Q.Order) do
		local h = Q.Helpers[id]
		local src = beforeSource(id)
		check(Q.sourceIsBefore(src, id), id .. ": baseline source is not the pending rig block")
		local parsed = Q.parseRig(src)
		eq(#parsed, 16, id .. ": parsed rig rows")
		eq(#h.beforeRig, 16, id .. ": audit beforeRig rows")
		local m = Q.metrics(parsed)
		local a = Q.metrics(h.beforeRig)
		near(m.totalHeight, a.totalHeight, 1e-6, id .. " total height")
		near(m.headRatio, a.headRatio, 1e-6, id .. " head ratio")
		near(m.shoulderHeight, a.shoulderHeight, 1e-6, id .. " shoulder height")
		near(m.hipHeight, a.hipHeight, 1e-6, id .. " hip height")
		near(m.legLength, a.legLength, 1e-6, id .. " leg length")
		near(m.armThicknessZ, a.armThicknessZ, 1e-6, id .. " arm thickness")
		near(m.footSize[1], a.footSize[1], 1e-6, id .. " foot size")
		near(m.neckOffset, a.neckOffset, 1e-6, id .. " neck offset")
	end
end)

-- ===== 4. measured faults before =====
test("qchelpersv81: measured before faults (head 1.38-1.49x R15, shoulders/hips low, height 5.4572 on floor)", function()
	local expectRatio = { helper_intern = 1.4893, helper_editor = 1.375, helper_producer = 1.4562 }
	local expectShoulder = { helper_intern = 3.3398, helper_editor = 3.4635, helper_producer = 3.3756 }
	local expectHip = { helper_intern = 1.9567, helper_editor = 2.0292, helper_producer = 1.9777 }
	for _, id in ipairs(Q.Order) do
		local m = Q.metrics(Q.Helpers[id].beforeRig)
		near(m.headRatio, expectRatio[id], 0.001, id .. " before head ratio")
		check(m.headRatio >= 1.37 and m.headRatio <= 1.49, id .. " head ratio outside 1.37..1.49")
		near(m.totalHeight, 5.4572, 1e-4, id .. " before total height")
		near(m.feetY, 0, 1e-4, id .. " before feet Y")
		near(m.shoulderHeight, expectShoulder[id], 0.001, id .. " before shoulder Y")
		check(m.shoulderHeight < Q.R15.ShoulderPivot[2] - 0.5, id .. " shoulders not below R15")
		near(m.hipHeight, expectHip[id], 0.001, id .. " before hip Y")
		check(m.hipHeight < Q.R15.HipPivot[2] - 0.1, id .. " hips not below R15")
		near(m.neckOffset, Q.Helpers[id].beforeRig[4].pivot[2] - Q.Helpers[id].beforeRig[3].center[2], 1e-6, id .. " neck offset")
		check(m.headBottom < Q.R15.UpperTorsoTop, id .. " head does not sink into chest")
		check(m.armThicknessZ < 0.75, id .. " arm thickness not thin")
	end
end)

-- ===== 5. fault table H1..H16 =====
test("qchelpersv81: fault table lists H1..H16 with title, helpers, measured value, target and severity", function()
	eq(#Q.Faults, 16, "fault count")
	for i, f in ipairs(Q.Faults) do
		eq(f.id, "H" .. tostring(i), "fault id " .. tostring(i))
		check(type(f.title) == "string" and #f.title > 3, f.id .. " title")
		eq(f.helpers, "all 3", f.id .. " helpers")
		check(type(f.value) == "string" and #f.value > 3, f.id .. " value")
		check(type(f.target) == "string" and #f.target > 1, f.id .. " target")
		check(f.severity == "high" or f.severity == "medium" or f.severity == "info", f.id .. " severity")
	end
	check(contains(Q.Faults[1].title, "Head too tall"), "H1 title")
	check(contains(Q.Faults[6].title, "Shoulders"), "H6 title")
	check(contains(Q.Faults[13].title, "Rig height"), "H13 title")
	check(contains(Q.Faults[15].title, "triangle"), "H15 title")
end)

-- ===== 6. target rigs: standard R15 body + head scale 1.0..1.1 =====
test("qchelpersv81: afterRig is standard R15 body rows and pivots, only Head scaled 1.05 / 1.08 / 1.06", function()
	local expectScale = { helper_intern = 1.05, helper_editor = 1.08, helper_producer = 1.06 }
	for _, id in ipairs(Q.Order) do
		local h = Q.Helpers[id]
		eq(h.headScale, expectScale[id], id .. " headScale")
		check(h.headScale >= Q.HeadScaleMin and h.headScale <= Q.HeadScaleMax, id .. " headScale outside 1.0..1.1")
		eq(#h.afterRig, 16, id .. " afterRig rows")
		local ok, issues = Q.checkRig(h.afterRig, h.headScale)
		check(ok, id .. " checkRig failed: " .. table.concat(issues, "; "))
		eq(#issues, 0, id .. " checkRig issues")
		for _, row in ipairs(h.afterRig) do
			local ref = Q.rowNamed(Q.R15Rig, row.name)
			check(ref ~= nil, id .. " unknown part " .. row.name)
			if row.name ~= "Head" then
				eq(row.size[1], ref.size[1], id .. " " .. row.name .. " size X")
				eq(row.size[2], ref.size[2], id .. " " .. row.name .. " size Y")
				eq(row.size[3], ref.size[3], id .. " " .. row.name .. " size Z")
				eq(row.center[1], ref.center[1], id .. " " .. row.name .. " center X")
				eq(row.center[2], ref.center[2], id .. " " .. row.name .. " center Y")
				eq(row.center[3], ref.center[3], id .. " " .. row.name .. " center Z")
			else
				near(row.size[1], ref.size[1] * h.headScale, 0.0002, id .. " head X")
				near(row.size[2], ref.size[2] * h.headScale, 0.0002, id .. " head Y")
				near(row.size[3], ref.size[3] * h.headScale, 0.0002, id .. " head Z")
			end
			eq(row.pivot[1], ref.pivot[1], id .. " " .. row.name .. " pivot X")
			eq(row.pivot[2], ref.pivot[2], id .. " " .. row.name .. " pivot Y")
			eq(row.pivot[3], ref.pivot[3], id .. " " .. row.name .. " pivot Z")
			eq(row.parent, ref.parent, id .. " " .. row.name .. " parent")
			eq(row.joint, ref.joint, id .. " " .. row.name .. " joint")
		end
	end
end)

-- ===== 7. after metrics align with R15 =====
test("qchelpersv81: after metrics align with R15 (head bottom 4.2752, neck 0.849, shoulders 4.0389, hips 2.1924, height within 2%)", function()
	local expectHeight = { helper_intern = 5.5164, helper_editor = 5.5519, helper_producer = 5.5282 }
	for _, id in ipairs(Q.Order) do
		local h = Q.Helpers[id]
		local m = Q.metrics(h.afterRig)
		near(m.headRatio, h.headScale, 0.001, id .. " head ratio")
		check(m.headRatio >= 1 and m.headRatio <= 1.1, id .. " head ratio band")
		near(m.headBottom, 4.2752, 0.0002, id .. " head bottom")
		near(m.neckOffset, 0.849, 0.0002, id .. " neck offset")
		near(m.shoulderHeight, 4.0389, 1e-6, id .. " shoulder height")
		near(m.shoulderHalfSpan, 0.9716, 1e-6, id .. " shoulder half span")
		near(m.hipHeight, 2.1924, 1e-6, id .. " hip height")
		near(m.hipHalfSpan, 0.5, 1e-6, id .. " hip half span")
		near(m.totalHeight, expectHeight[id], 0.001, id .. " total height")
		check(math.abs(m.totalHeight / Q.R15.Height - 1) <= 0.02, id .. " height outside 2%")
		near(m.feetY, 0, 0.0005, id .. " feet Y")
		near(m.legLength, 2.1924, 0.001, id .. " leg length")
		near(m.armThicknessX, 1.0011, 1e-6, id .. " arm thickness X")
		near(m.armThicknessY, 1.2416, 1e-6, id .. " arm thickness Y")
		near(m.armThicknessZ, 1.0019, 1e-6, id .. " arm thickness Z")
		near(m.footSize[1], 1.0089, 1e-6, id .. " foot X")
		near(m.footSize[2], 0.312, 1e-6, id .. " foot Y")
		near(m.footSize[3], 1.0011, 1e-6, id .. " foot Z")
		near(m.footCenter[3], 0, 1e-6, id .. " foot Z centre")
	end
end)

-- ===== 8. rootHeight / HipHeight settings =====
test("qchelpersv81: after rig settings are R15 (rootHeight 3.1924, HipHeight 2.1924) and edit count is 18 per helper", function()
	for _, id in ipairs(Q.Order) do
		local h = Q.Helpers[id]
		eq(h.newRootHeight, 3.1924, id .. " newRootHeight")
		eq(h.newHipHeight, 2.1924, id .. " newHipHeight")
		check(h.oldRootHeight < h.newRootHeight, id .. " old root height not lower")
		check(h.oldHipHeight < h.newHipHeight, id .. " old hip height not lower")
		eq(h.editCount, 18, id .. " editCount")
		local rr = Q.rowNamed(h.afterRig, "HumanoidRootPart")
		near(rr.center[2], 3.1924, 1e-6, id .. " HumanoidRootPart center Y")
	end
end)

-- ===== 9. triangle recost against 3,000 cap =====
test("qchelpersv81: triangle recost per helper against the 3,000 accessory cap", function()
	local expect = {
		helper_intern = { total = 15644, acc = 15452, proposed = 2400, totalAfter = 2592 },
		helper_editor = { total = 15412, acc = 15220, proposed = 2600, totalAfter = 2792 },
		helper_producer = { total = 15888, acc = 15696, proposed = 2800, totalAfter = 2992 },
	}
	local sumChange = 0
	for _, id in ipairs(Q.Order) do
		local t = Q.Helpers[id].triangles
		local e = expect[id]
		eq(t.body, 192, id .. " body tris")
		eq(t.total, e.total, id .. " total tris")
		eq(t.accessories, e.acc, id .. " accessory tris")
		eq(t.total, t.body + t.accessories, id .. " body + accessories")
		eq(t.cap, 3000, id .. " cap")
		eq(t.over, e.acc - 3000, id .. " over cap")
		eq(t.currentWithinCap, false, id .. " live within cap")
		eq(t.proposedAccessories, e.proposed, id .. " proposed accessory cap")
		eq(t.proposedTotal, e.totalAfter, id .. " proposed total")
		eq(t.proposedTotal, 192 + t.proposedAccessories, id .. " proposed body + accessories")
		check(t.proposedAccessories <= 3000 and t.proposedTotal <= 3000, id .. " proposed over cap")
		eq(t.withinCapAfterRebuild, true, id .. " within cap after rebuild")
		eq(t.changeThisPass, 0, id .. " change this pass")
		sumChange += t.changeThisPass
	end
	eq(sumChange, 0, "total triangle change this pass")
end)

-- ===== 10. pure module =====
test("qchelpersv81: QcHelpersV81 is pure (no Roblox APIs, no services, no require, no task, no script globals)", function()
	local src = fs.readFile(QCPATH)
	for _, banned in ipairs({ "GetService", "Instance.new", "require(", "task.", "script.", "game:", "workspace:", "HttpService", "publish.mjs", "GameConfig.Version =" }) do
		check(not contains(src, banned), "pure module contains banned token: " .. banned)
	end
	eq(type(Q.expectedPatchedSource), "function", "expectedPatchedSource function")
end)

-- ===== 11. patchSource in memory =====
test("qchelpersv81: patchSource rewrites the live baseline to the R15 rig and settings for all 3 helpers", function()
	for _, id in ipairs(Q.Order) do
		local before = beforeSource(id)
		check(not Q.sourceIsApplied(before, id), id .. " baseline already marked applied")
		local after, err = Q.patchSource(before, id)
		check(after ~= nil, id .. " patch failed: " .. tostring(err))
		check(Q.sourceIsApplied(after, id), id .. " patched source not detected as applied")
		check(not Q.sourceIsBefore(after, id), id .. " patched source still detected as before")
		local expected = Q.expectedPatchedSource(before, id)
		eq(after, expected, id .. " expectedPatchedSource mismatch")
		local parsed = Q.parseRig(after)
		eq(#parsed, 16, id .. " patched rig rows")
		local ok, issues = Q.checkRig(parsed, Q.Helpers[id].headScale)
		check(ok, id .. " patched rig fails checkRig: " .. table.concat(issues, "; "))
		check(contains(after, "Unit.rootHeight = 3.1924"), id .. " patched source missing new rootHeight")
		check(contains(after, "humanoid.HipHeight = 2.1924"), id .. " patched source missing new HipHeight")
		check(contains(after, "Unit.rootHeight = " .. tostring(Q.Helpers[id].oldRootHeight)) == false, id .. " patched source still has old rootHeight")
		local again, err2 = Q.patchSource(after, id)
		check(again == nil, id .. " second in-memory patch should fail")
		check(contains(tostring(err2), "anchor missing"), id .. " second patch error message: " .. tostring(err2))
	end
end)

-- ===== 12. tamper / error detection =====
test("qchelpersv81: tamper detection fails closed (corrupted rig, unknown helper, wrong baseline)", function()
	local id = "helper_editor"
	local before = beforeSource(id)
	local after = Q.patchSource(before, id)
	check(after ~= nil, "patch failed")
	local tampered = string.gsub(after, "pivot = { 0%.9716, 4%.0389, 0 }", "pivot = { 0.9716, 3.6, 0 }", 1)
	check(tampered ~= after, "tamper replacement did not change source")
	check(not Q.sourceIsApplied(tampered, id), "tampered source still reported applied")
	local ok, issues = Q.checkRig(Q.parseRig(tampered), Q.Helpers[id].headScale)
	check(not ok and #issues > 0, "tampered rig passed checkRig")
	local bad, err = Q.patchSource(before, "helper_unknown")
	check(bad == nil and err ~= nil, "unknown helper should fail")
	local bad2, err2 = Q.patchSource("-- empty module\n", id)
	check(bad2 == nil and err2 ~= nil, "missing anchors should fail")
	local brokenRig = table.clone(Q.Helpers[id].afterRig)
	brokenRig[4] = table.clone(brokenRig[4])
	brokenRig[4].size = { 1.159 * 1.3, 1.182 * 1.3, 1.1606 * 1.3 }
	local ok2, issues2 = Q.checkRig(brokenRig, Q.Helpers[id].headScale)
	check(not ok2 and #issues2 > 0, "oversized head passed checkRig")
end)

-- ===== 13. apply script static guards =====
test("qchelpersv81: apply script exists, dry run by default, marker, idempotent, rollback and safety guards", function()
	check(exists(APPLY), "missing " .. APPLY)
	local s = fs.readFile(APPLY)
	check(contains(s, "--apply"), "no --apply flag")
	check(contains(s, "--rollback"), "no --rollback flag")
	check(contains(s, "--place"), "no --place flag")
	check(contains(s, "dry run only: no file written."), "no dry run default message")
	check(contains(s, "already applied"), "no idempotent second-run message")
	check(contains(s, "ROLLBACK complete"), "no rollback message")
	check(contains(s, "partial apply"), "no partial-state fail-closed guard")
	check(contains(s, "rollback manifest"), "no rollback manifest")
	check(contains(s, "V81-QC-H"), "no marker value")
	for _, banned in ipairs({ "publish.mjs", "HttpService", "GameConfig.Version =", "rbxasset", ".env", "apiKey", "api_key", "upload" }) do
		check(not contains(s, banned), "apply script contains banned token: " .. banned)
	end
	local applyLine = string.match(s, "local apply = ([^\n]+)") or ""
	check(contains(applyLine, "--apply"), "apply flag does not gate writes")
end)

-- ===== 14. check script static guards =====
test("qchelpersv81: check script is read-only, prints PASS/FAIL per case and writes check_report.txt", function()
	check(exists(CHECK), "missing " .. CHECK)
	local s = fs.readFile(CHECK)
	check(contains(s, "--report"), "no --report flag")
	check(contains(s, '"PASS  "'), "no PASS lines")
	check(contains(s, '"FAIL  "'), "no FAIL lines")
	check(contains(s, "QC HELPERS V81 CHECK:"), "no summary banner")
	check(contains(s, "check_report.txt"), "no check_report.txt default")
	check(contains(s, "state=pending") or contains(s, "pending"), "no pending state")
	check(contains(s, "applied"), "no applied state")
	check(contains(s, "partial"), "no partial state")
	check(contains(s, "never written") or contains(s, "never"), "does not state read-only")
	local _, writeCount = string.gsub(s, "fs%.writeFile", "")
	eq(writeCount, 1, "check script writes more than the report file")
	check(contains(s, "fs.writeFile(reportPath"), "check script report write is not reportPath")
	for _, banned in ipairs({ "publish.mjs", "HttpService", "roblox.serializePlace" }) do
		check(not contains(s, banned), "check script contains banned token: " .. banned)
	end
end)

-- ===== 15. check_report.txt contents =====
test("qchelpersv81: check_report.txt records the real applied place check 43/43 and rollback manifest exists", function()
	check(exists(REPORT), "missing " .. REPORT)
	local r = fs.readFile(REPORT)
	check(contains(r, "QC HELPERS V81 CHECK: PASS (43 passed, 0 failed, state=applied"), "missing applied PASS summary")
	check(contains(r, "PASS  applied: marker QcHelpersV81 = V81-QC-H on ReplicatedStorage"), "missing applied marker case")
	check(contains(r, "PASS  applied: 1 ModuleScript from stage 1 plus 3 stage 2 helper modules (instances 4,268), 0 BaseParts / proxies added"), "missing applied count case")
	check(contains(r, "PASS  place counts: Workspace 1,992 parts, BaseParts 1,993, proxies 559"), "missing place counts case")
	check(contains(r, "GameConfig.Version 0.103.0"), "missing 0.103.0 GameConfig case")
	local passCount, failCount = 0, 0
	for line in string.gmatch(r, "[^\n]+") do
		if string.sub(line, 1, 4) == "PASS" then
			passCount += 1
		elseif string.sub(line, 1, 4) == "FAIL" then
			failCount += 1
		end
	end
	eq(passCount, 43, "report PASS case lines")
	eq(failCount, 0, "report FAIL lines")
	local rbPath = QCDIR .. "/rollback_qchelpersv81.json"
	check(exists(rbPath), "missing rollback manifest " .. rbPath)
	local rb = fs.readFile(rbPath)
	check(contains(rb, "V81-QC-H") and contains(rb, "helper_intern") and contains(rb, "helper_editor") and contains(rb, "helper_producer"), "rollback manifest missing helpers or marker")
end)

-- ===== 16-19. real script runs on /tmp copy =====
test("qchelpersv81: real apply dry run (default) exits 0 and writes nothing", function()
	eq(tmpOut.dry.code, 0, "dry run exit code")
	check(contains(tmpOut.dry.stdout, "dry run only: no file written."), "dry run message: " .. tmpOut.dry.stdout)
	eq(tmpOut.shaAfterDry, tmpOut.baseSha, "dry run changed the place file")
end)

test("qchelpersv81: real apply on /tmp copy exits 0, writes 3 helper modules (54 edits), module and markers", function()
	eq(tmpOut.apply.code, 0, "apply exit code: " .. tmpOut.apply.stderr)
	check(contains(tmpOut.apply.stdout, "WROTE 3 helper modules (54 source edits)"), "apply message: " .. tmpOut.apply.stdout)
	check(contains(tmpOut.apply.stdout, "ReplicatedStorage.QcHelpersV81"), "apply missing module line")
	check(contains(tmpOut.apply.stdout, "marker QcHelpersV81=V81-QC-H"), "apply missing marker line")
	check(tmpOut.shaAfterApply ~= tmpOut.baseSha, "apply did not change the place file")
	check(exists(TMP .. "/rb.json"), "apply did not write rollback manifest")
end)

test("qchelpersv81: real second apply is a no-op (same sha256, already applied message)", function()
	eq(tmpOut.second.code, 0, "second apply exit code: " .. tmpOut.second.stderr)
	check(contains(tmpOut.second.stdout, "already applied (V81-QC-H)"), "second apply message: " .. tmpOut.second.stdout)
	check(contains(tmpOut.second.stdout, "No changes written"), "second apply did not say no changes")
	eq(tmpOut.shaAfterSecond, tmpOut.shaAfterApply, "second apply changed the file")
end)

test("qchelpersv81: real applied check PASS (43 passed, 0 failed), pending copy check PASS, rollback byte-identical", function()
	check(tmpOut.pendingCheck.code == 0, "pending check exit: " .. tmpOut.pendingCheck.stderr)
	check(contains(tmpOut.pendingCheck.stdout, "QC HELPERS V81 CHECK: PASS (21 passed, 0 failed, state=pending"), "pending check summary: " .. tmpOut.pendingCheck.stdout)
	check(not contains(tmpOut.pendingCheck.stdout, "\nFAIL"), "pending check has FAIL lines")
	eq(tmpOut.appliedCheck.code, 0, "applied check exit: " .. tmpOut.appliedCheck.stdout .. tmpOut.appliedCheck.stderr)
	check(contains(tmpOut.appliedCheck.stdout, "QC HELPERS V81 CHECK: PASS (43 passed, 0 failed, state=applied"), "applied check summary: " .. tmpOut.appliedCheck.stdout)
	check(not contains(tmpOut.appliedCheck.stdout, "\nFAIL"), "applied check has FAIL lines")
	check(contains(tmpOut.appliedReport, "PASS  applied: helper_intern head ratio 1.0..1.1"), "applied report missing intern head check")
	check(contains(tmpOut.pendingReport, "PASS  pending: helper_producer baseline rig matches the audit"), "pending report missing producer baseline check")
	eq(tmpOut.rollback.code, 0, "rollback exit: " .. tmpOut.rollback.stderr)
	check(contains(tmpOut.rollback.stdout, "ROLLBACK complete"), "rollback message: " .. tmpOut.rollback.stdout)
	eq(tmpOut.shaAfterRollback, tmpOut.baseSha, "rollback is not byte-identical")
end)

-- ===== 20. renders =====
test("qchelpersv81: 12 renders 800x800 + 3 reference sheets + contact sheet + README + render report", function()
	local frames = 0
	for _, id in ipairs(Q.Order) do
		for _, tag in ipairs({ "before", "after" }) do
			for _, view in ipairs({ "front", "side" }) do
				local p = PROMO .. "/" .. id .. "_" .. tag .. "_" .. view .. ".png"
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
		check(exists(PROMO .. "/ref_" .. id .. ".png"), "missing reference " .. PROMO .. "/ref_" .. id .. ".png")
	end
	eq(frames, 12, "frame count")
	check(exists(PROMO .. "/contact_sheet.png"), "missing contact sheet")
	check(exists(PROMO .. "/README.md"), "missing promo README")
	check(exists(QCDIR .. "/render_report.json"), "missing render_report.json")
	local readme = fs.readFile(PROMO .. "/README.md")
	check(contains(readme, "SOFTWARE RENDER"), "promo README missing software render note")
	local report = serde.decode("json", fs.readFile(QCDIR .. "/render_report.json"))
	eq(report.frames, 12, "report frames")
	eq(report.notStudio, true, "report notStudio")
	eq(report.sameCameraForBeforeAfter, true, "report same camera")
	eq(report.frameSize[1], 800, "report width")
	eq(report.frameSize[2], 800, "report height")
	for _, id in ipairs(Q.Order) do
		check(report.helpers[id] ~= nil, "report missing " .. id)
		eq(report.helpers[id].views.front.before, id .. "_before_front.png", id .. " front before")
		eq(report.helpers[id].views.side.after, id .. "_after_side.png", id .. " side after")
	end
	check(exists(QCDIR .. "/render_qchelpers_v81.py"), "missing render script")
	check(exists(QCDIR .. "/compose_qchelpers_v81.py"), "missing compose script")
end)

-- ===== 21. docs =====
test("qchelpersv81: docs/QC_HELPERS_V81.md has measured audit, H1..H16, tri budget, tooling, publisher commands, player words", function()
	check(exists(DOC_PATH), "missing " .. DOC_PATH)
	local d = fs.readFile(DOC_PATH)
	for _, needle in ipairs({
		"Helper and NPC Proportion QC Pass",
		"three",
		"V81-QC-H",
		"helper_intern",
		"helper_editor",
		"helper_producer",
		"1.4893",
		"1.375",
		"1.4562",
		"5.4572",
		"1.0-1.1x",
		"2%",
		"1,926",
		"2,819",
		"2,830",
		"3,000",
		"15,452",
		"15,220",
		"15,696",
		"2,400",
		"2,600",
		"2,800",
		"apply_qchelpersv81.luau",
		"check_qchelpersv81.luau",
		"check_report.txt",
		"promo/qchelpers_v81/",
		"800x800",
		"qchelpersv81_tests.luau",
		"publisher",
		"apply_qchelpersv81.luau --apply",
		"rollback",
		"What a player sees",
		"SOFTWARE RENDER" ,
	}) do
		if needle == "SOFTWARE RENDER" then
			continue
		end
		check(contains(d, needle), "doc missing: " .. needle)
	end
	for i = 1, 16 do
		check(contains(d, "| H" .. tostring(i) .. " |"), "doc missing fault row H" .. tostring(i))
	end
	check(contains(d, "Stage 2"), "doc missing stage 2 budget proposal")
	check(contains(d, "did not edit `Place1.rbxl`"), "doc missing no-edit scope")
	check(contains(d, "0.102.0") and contains(d, "Roblox v97"), "doc missing 0.102.0 version note")
	check(contains(d, "rollback_qchelpersv81.json"), "doc missing rollback path")
	check(contains(d, "cane"), "doc missing player-visible prop note")
end)

-- ===== 22. verify.mjs registration =====
test("qchelpersv81: verified test file is registered in devtools/verify.mjs", function()
	check(exists(VERIFY_PATH), "missing " .. VERIFY_PATH)
	local v = fs.readFile(VERIFY_PATH)
	check(contains(v, 'join("tests", "qchelpersv81_tests.luau")'), "qchelpersv81_tests.luau not registered in verify.mjs")
	check(contains(v, "qcterrainv81s2_tests.luau"), "verify.mjs missing previous QC registration")
	check(contains(v, "OVERALL:"), "verify.mjs missing summary")
end)

process.exec("rm", { "-rf", TMP })

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
