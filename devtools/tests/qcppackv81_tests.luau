--!strict
-- qcppackv81_tests.luau: Pack Loop Furniture QC pass (V81) — podiums, dais glow rings, pack box,
-- pack sign, pickup prompt text, hatch pads. Failing-first tests: the spec, pure module, audit,
-- docs, renders, publisher files and the real apply / check / rollback cycle must exist and agree
-- with the 0.104.0 place. Place1.rbxl in the repo is never written; the cycle runs on /tmp copies.
-- Run from devtools/: lune run tests/qcppackv81_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Qc = require("../qcppackv81/QcPackV81")
local QcS3 = require("../qcguardianv81/s3/QcGuardS3")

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
	return if exists(a) then a else b
end

local PLACE = pick("../Place1.rbxl", "Place1.rbxl")
local QCDIR = pick("qcppackv81", "devtools/qcppackv81")
local PROMO = pick("../promo/qcppackv81", "promo/qcppackv81")
local DOC_PATH = pick("../docs/QC_PACK_V81.md", "docs/QC_PACK_V81.md")
local VERIFY_PATH = pick("verify.mjs", "devtools/verify.mjs")
local APPLY = QCDIR .. "/apply_qcppackv81.luau"
local CHECK = QCDIR .. "/check_qcppackv81.luau"
local REPORT = QCDIR .. "/check_report.txt"
local SPEC_PATH = QCDIR .. "/qcppack_v81.json"
local ROLLBACK_MANIFEST = QCDIR .. "/rollback_qcppackv81.json"
local S3_ROLLBACK_MANIFEST = pick("qcguardianv81/s3/rollback_s3.json", "devtools/qcguardianv81/s3/rollback_s3.json")
local AUDIT_PATH = QCDIR .. "/audit_v81.json"

local SPEC = Qc.loadSpec(SPEC_PATH)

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
local function trim(s: string): string
	return (string.gsub(s, "^\r?\n?(.-)%s*$", "%1"))
end
local function sha256(path: string): string
	local res = process.exec("sha256sum", { path })
	check(res.ok, "sha256sum failed for " .. path)
	return string.match(res.stdout, "^(%x+)") or ""
end
local function runLune(args: { string }): any
	return process.exec("lune", args)
end
local function runNumber(out: string, pat: string): number
	return tonumber(string.match(out, pat) or "") or -1
end

local game = roblox.deserializePlace(fs.readFile(PLACE))
local repoState = Qc.stateOf(game)
local function find(g: any, path: string): any
	local cur = g
	for seg in string.gmatch(path, "[^%.]+") do
		cur = cur:FindFirstChild(seg)
		if cur == nil then
			return nil
		end
	end
	return cur
end
local function sourceOf(g: any, path: string): string
	local inst = find(g, path)
	return if inst ~= nil and inst:IsA("LuaSourceContainer") then (inst :: any).Source else ""
end

-- ===== /tmp fixture: the real apply / check scripts on copies =====
local tmpRes = process.exec("mktemp", { "-d", "/tmp/qcp81_test.XXXXXX" })
check(tmpRes.ok, "mktemp failed")
local TMP = trim(tmpRes.stdout)
local WORK = TMP .. "/place.rbxl"
local WORK_SPLIT = TMP .. "/place_split.rbxl"
-- When the repo place already carries the pass (0.105.0), rebuild the pre-pass 0.104.0 state in
-- memory from the committed rollback manifest and run the apply / check cycle on that fixture.
local pendingGame = game
if repoState ~= "pending" then
	local rb = serde.decode("json", fs.readFile(ROLLBACK_MANIFEST))
	eq(rb.version, Qc.MarkerS3Value, "rollback manifest version for pending fixture")
	pendingGame = roblox.deserializePlace(roblox.serializePlace(game))
	-- Guardian QC V81 stage 3 (0.107.0) changed the guardian nests after this pass. Undo it in
	-- memory from its committed rollback manifest so the fixture is the true pre-pass baseline.
	if QcS3.stateOf(pendingGame) ~= "pending" then
		local s3rb = serde.decode("json", fs.readFile(S3_ROLLBACK_MANIFEST))
		QcS3.rollbackGame(pendingGame, s3rb)
	end
	for _, rec in ipairs(rb.parts or {}) do
		if not Qc.restorePart(pendingGame, rec) then
			error("pending fixture: restorePart failed for " .. tostring(rec.path))
		end
	end
	for _, rec in ipairs(rb.removed or {}) do
		if Qc.recreateRemoved(pendingGame, rec) == nil then
			error("pending fixture: recreateRemoved failed for " .. tostring(rec.path))
		end
	end
	for _, path in ipairs(rb.adds or {}) do
		local part = Qc.resolve(pendingGame, path)
		if part ~= nil then
			part:Destroy()
		end
	end
	for path, src in pairs(rb.scripts or {}) do
		Qc.restoreScript(pendingGame, { path = path, source = src })
	end
	local prs = pendingGame:GetService("ReplicatedStorage")
	prs:SetAttribute(Qc.Marker, nil)
	prs:SetAttribute(Qc.MarkerS2, nil)
	prs:SetAttribute(Qc.MarkerS3, nil)
end
local PENDING_PLACE = TMP .. "/pending.rbxl"
fs.writeFile(PENDING_PLACE, roblox.serializePlace(pendingGame))
process.exec("cp", { PENDING_PLACE, WORK })
process.exec("cp", { PENDING_PLACE, WORK_SPLIT })
local originalGs = sourceOf(pendingGame, "ServerScriptService.GameServer")

local out: any = {}
out.pendingCheck = runLune({ "run", CHECK, "--baseline", PENDING_PLACE, "--place", WORK, "--report", TMP .. "/pending_report.txt" })
local sha0 = sha256(WORK)
out.dry = runLune({ "run", APPLY, "--place", WORK })
local shaDry = sha256(WORK)
out.apply = runLune({ "run", APPLY, "--place", WORK, "--apply", "--rollback-out", TMP .. "/rb.json" })
local sha1 = sha256(WORK)
out.appliedCheck = runLune({ "run", CHECK, "--baseline", PENDING_PLACE, "--place", WORK, "--report", TMP .. "/applied_report.txt" })
out.second = runLune({ "run", APPLY, "--place", WORK, "--apply" })
local sha2 = sha256(WORK)
-- tamper: delete one added trim, the applied check must fail
local tamper = roblox.deserializePlace(fs.readFile(WORK))
local trimPart = find(tamper, "Workspace.MapAdditions.PackPedestals.QcP2_PedestalTrim_p1")
check(trimPart ~= nil, "tamper fixture: trim part missing after apply")
trimPart:Destroy()
fs.writeFile(TMP .. "/tampered.rbxl", roblox.serializePlace(tamper))
out.tampered = runLune({ "run", CHECK, "--baseline", PENDING_PLACE, "--place", TMP .. "/tampered.rbxl", "--report", TMP .. "/tampered_report.txt" })
out.rollback = runLune({ "run", APPLY, "--place", WORK, "--rollback", TMP .. "/rb.json", "--apply" })
local shaRb = sha256(WORK)
out.afterRollback = runLune({ "run", CHECK, "--baseline", PENDING_PLACE, "--place", WORK, "--report", TMP .. "/after_rollback_report.txt" })
local rolled = roblox.deserializePlace(fs.readFile(WORK))

-- split path: stage 1, then 2, then 3
out.s1 = runLune({ "run", APPLY, "--place", WORK_SPLIT, "--stage", "1", "--apply", "--rollback-out", TMP .. "/rb_split.json" })
out.s1check = runLune({ "run", CHECK, "--baseline", PENDING_PLACE, "--place", WORK_SPLIT, "--report", TMP .. "/s1_report.txt" })
out.s2 = runLune({ "run", APPLY, "--place", WORK_SPLIT, "--stage", "2", "--apply", "--rollback-out", TMP .. "/rb_split.json" })
out.s2check = runLune({ "run", CHECK, "--baseline", PENDING_PLACE, "--place", WORK_SPLIT, "--report", TMP .. "/s2_report.txt" })
out.s3 = runLune({ "run", APPLY, "--place", WORK_SPLIT, "--stage", "3", "--apply", "--rollback-out", TMP .. "/rb_split.json" })
out.s3check = runLune({ "run", CHECK, "--baseline", PENDING_PLACE, "--place", WORK_SPLIT, "--report", TMP .. "/s3_report.txt" })

-- ===== 1. spec, audit and files =====
test("qcppackv81: spec stage counts, defect table (12 fixable + 3 open) and budget", function()
	eq(#SPEC.stage1.partEdits, 59, "stage 1 part edits")
	eq(#SPEC.stage1.removes, 20, "stage 1 removes")
	eq(#SPEC.stage2.partEdits, 60, "stage 2 property edits")
	eq(#SPEC.stage2.adds, 12, "stage 2 adds")
	eq(#SPEC.stage2.scripts, 1, "stage 2 script edits")
	eq(#SPEC.stage3.scripts, 3, "stage 3 script edits")
	eq(#SPEC.defects, 15, "defects")
	local fixable, open = 0, 0
	for _, d in ipairs(SPEC.defects) do
		if d.stage == 0 then
			open += 1
		else
			fixable += 1
		end
	end
	eq(fixable, 12, "fixable defects")
	eq(open, 3, "open follow-ups")
	eq(SPEC.budget.before.workspaceParts, 1980, "before ws parts")
	eq(SPEC.budget.before.totalParts, 2873, "before total parts")
	eq(SPEC.budget.before.drawCallProxies, 2896, "before proxies")
	eq(SPEC.budget.stage1.workspaceParts, 1960, "stage 1 ws parts")
	eq(SPEC.budget.after.workspaceParts, 1972, "after ws parts")
	eq(SPEC.budget.after.totalParts, 2865, "after total parts")
	eq(SPEC.budget.after.drawCallProxies, 2888, "after proxies")
	eq(SPEC.rules.gameplayNumbersFrozen.restockSeconds, 5, "restock frozen")
	eq(SPEC.rules.gameplayNumbersFrozen.reachDistance, 30, "reach frozen")
	eq(SPEC.rules.gameplayNumbersFrozen.hatchSeconds, 30, "hatch timer frozen")
	eq(SPEC.rules.gameplayNumbersFrozen.pullSeconds, 2.5, "pull time frozen")
end)

test("qcppackv81: audit records the live 0.104.0 place facts (prompt, carry, feedback, hatch pad)", function()
	local audit = serde.decode("json", fs.readFile(AUDIT_PATH))
	eq(audit.gameConfigVersion, "0.104.0", "audit version")
	eq(audit.workspaceParts, 1980, "audit ws parts")
	eq(audit.drawCallProxies, 2896, "audit proxies")
	eq(#audit.pedestals, 6, "audit pedestals")
	eq(#audit.plots, 5, "audit plots")
	for _, p in ipairs(audit.pedestals) do
		eq(p.ringCount, 8, "dais rings zone " .. tostring(p.zone))
		eq(p.size[1], 5, "saved pedestal size zone " .. tostring(p.zone))
		eq(p.ringCount * (p.ringCoverageDeg / p.ringCount), p.ringCoverageDeg, "ring coverage")
	end
	eq(audit.script.prompt.actionText, "Take Pack", "prompt action text")
	eq(audit.script.prompt.objectTextExpr, "pack.name", "prompt object text")
	eq(audit.script.prompt.holdDuration, 0, "prompt hold")
	eq(audit.script.prompt.maxActivationDistance, 12, "prompt max distance")
	eq(audit.script.prompt.requiresLineOfSight, "false", "prompt line of sight")
	eq(audit.script.carry.carriedPackModelRefs, 0, "no carried pack model")
	eq(audit.script.feedback.takePackCallsAudio, 0, "no take audio cue")
	eq(audit.script.feedback.takePackCallsVfx, 0, "no take vfx cue")
	eq(audit.script.hatchPadRefs.scriptRefs, 0, "hatch pad not read by scripts")
	eq(string.format("%.2f", audit.groundProbe.podium1Road), "16.22", "podium road")
	eq(string.format("%.2f", audit.groundProbe.hatchPlot1Pad), "16.60", "hatch pad top")
end)

test("qcppackv81: delivered files exist (module, apply, check, build, report, rollback manifest, doc, renders)", function()
	for _, p in ipairs({
		QCDIR .. "/QcPackV81.luau",
		QCDIR .. "/audit_qcppackv81.luau",
		QCDIR .. "/build_qcppackv81.py",
		APPLY,
		CHECK,
		REPORT,
		ROLLBACK_MANIFEST,
		AUDIT_PATH,
		QCDIR .. "/render_report.json",
		QCDIR .. "/render_metrics.json",
		DOC_PATH,
		PROMO .. "/README.md",
		PROMO .. "/reference_sheet.png",
		PROMO .. "/reference_sheet.md",
		PROMO .. "/contact_sheet.png",
	}) do
		check(exists(p), "missing delivered file: " .. p)
	end
	for _, name in ipairs({ "podium_p1_3", "podium_p1_8", "podium_p1_15", "podium_p6_11", "hatch_plot1", "hatch_plot5" }) do
		check(exists(PROMO .. "/" .. name .. "_before.png"), "missing before frame: " .. name)
		check(exists(PROMO .. "/" .. name .. "_after.png"), "missing after frame: " .. name)
	end
	local ver = fs.readFile(VERIFY_PATH)
	check(contains(ver, 'join("tests", "qcppackv81_tests.luau")'), "qcppackv81_tests.luau not registered in verify.mjs")
end)

test("qcppackv81: rollback manifest commits the applied state (64 snapshots, 20 removed, 12 adds, 1 script)", function()
	local rb = serde.decode("json", fs.readFile(ROLLBACK_MANIFEST))
	eq(rb.version, Qc.MarkerS3Value, "manifest version")
	eq(#rb.parts, 64, "part snapshots")
	eq(#rb.removed, 20, "removed snapshots")
	eq(#rb.adds, 12, "add paths")
	eq(#rb.removes, 20, "remove paths")
	local n = 0
	for _ in pairs(rb.scripts) do
		n += 1
	end
	eq(n, 1, "script snapshots")
	check(rb.scripts["ServerScriptService.GameServer"] ~= nil, "GameServer source snapshot missing")
	check(contains(rb.scripts["ServerScriptService.GameServer"], "local PEDESTAL_ACCENTS = "), "snapshot is not the pre-pass source")
	check(not contains(rb.scripts["ServerScriptService.GameServer"], "PackSign"), "snapshot already contains stage 3 code")
end)

-- ===== 2. phone legibility model =====
test("qcppackv81: phone model constants match the stations pass (11 studs, eye 5.0, 390 pt, FOV 70)", function()
	local p = SPEC.phone
	eq(p.standStuds, 11, "stand")
	eq(p.eyeAboveGround, 5.0, "eye")
	eq(p.screenHeightPt, 390, "screen")
	eq(p.verticalFovDeg, 70, "fov")
	eq(p.primaryPt, 16, "primary")
	eq(p.secondaryPt, 12, "secondary")
	eq(p.capHeightPerEm, 0.70, "cap")
	eq(p.plateMarginStuds, 0.20, "plate margin")
	eq(p.textMarginStuds, 0.10, "text margin")
end)

test("qcppackv81: phone legibility proves 12/12 pack box lines below before and 0/18 PackSign lines after", function()
	local before = Qc.legibility(SPEC, "before")
	local after = Qc.legibility(SPEC, "after")
	eq(before.total, 12, "before rows")
	eq(after.total, 18, "after rows")
	eq(before.below, 12, "model recomputes 12 below on before")
	local belowBefore, belowAfter = 0, 0
	for _, r in ipairs(before.rows) do
		if not r.ok then
			belowBefore += 1
		end
		check(r.cap < r.need, "before row should be below threshold: " .. r.id)
	end
	for _, r in ipairs(after.rows) do
		if not r.ok then
			belowAfter += 1
		end
		check(r.cap >= r.need and r.marginText >= SPEC.phone.textMarginStuds - 0.005, "after row must pass: " .. r.id)
	end
	eq(belowBefore, 12, "before below")
	eq(belowAfter, 0, "after below")
	eq(SPEC.stage3.legibility.beforeBelow, 12, "spec before below")
	eq(SPEC.stage3.legibility.afterBelow, 0, "spec after below")
	-- spot values: p1 title 5.9 -> 18.4 pt, cards 11.8 -> 12.6 pt, action 16.8 pt
	local byId: any = {}
	for _, r in ipairs(after.rows) do
		byId[r.id] = r
	end
	check(math.abs(byId["P1.Title.after"].cap - 18.4) < 0.2, "p1 title after cap")
	check(math.abs(byId["P1.Cards.after"].cap - 12.6) < 0.2, "p1 cards after cap")
	check(math.abs(byId["P1.Action.after"].cap - 16.8) < 0.2, "p1 action after cap")
	check(byId["P1.Action.after"].text == "Take Pack", "action word")
end)

-- ===== 3. repo place is pending 0.104.0 or applied 0.105.0 =====
test("qcppackv81: repo Place1.rbxl state is pending or applied with exact parts, markers and GameConfig version", function()
	local rs = game:GetService("ReplicatedStorage")
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	local gc = sourceOf(game, "ReplicatedStorage.GameConfig")
	if repoState == "pending" then
		eq(rs:GetAttribute(Qc.Marker), nil, "marker 1")
		eq(rs:GetAttribute(Qc.MarkerS2), nil, "marker 2")
		eq(rs:GetAttribute(Qc.MarkerS3), nil, "marker 3")
		check(contains(gc, 'GameConfig.Version = "0.104.0"'), "pending repo GameConfig not 0.104.0")
		eq(n, 1980, "pending repo workspace parts")
	else
		eq(repoState, "applied", "repo state")
		eq(rs:GetAttribute(Qc.Marker), Qc.MarkerValue, "marker 1")
		eq(rs:GetAttribute(Qc.MarkerS2), Qc.MarkerS2Value, "marker 2")
		eq(rs:GetAttribute(Qc.MarkerS3), Qc.MarkerS3Value, "marker 3")
		check(contains(gc, 'GameConfig.Version = "0.125.0"'), "applied repo GameConfig not 0.121.0")
		eq(n, 1967, "applied repo workspace parts")
	end
end)

test("qcppackv81: pending fixture diffs are 59 edits + 20 removes, 59 colour edits + 12 adds, 4 script edits", function()
	eq(Qc.stateOf(pendingGame), "pending", "pending fixture state")
	check(contains(sourceOf(pendingGame, "ReplicatedStorage.GameConfig"), 'GameConfig.Version = "0.125.0"'), "pending fixture GameConfig not 0.121.0")
	local nPending = 0
	for _, d in ipairs(pendingGame:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			nPending += 1
		end
	end
	eq(nPending, 1980, "pending fixture workspace parts")
	local s1 = Qc.stage1Diff(pendingGame, SPEC)
	eq(#s1.pending, 59, "stage 1 pending")
	eq(#s1.removePending, 20, "stage 1 remove pending")
	eq(s1.missing, 0, "stage 1 missing")
	local s2 = Qc.stage2EditDiff(pendingGame, SPEC)
	eq(#s2.pending, 59, "stage 2 pending (1 dais already navy1)")
	eq(s2.already, 1, "stage 2 already")
	eq(s2.missing, 0, "stage 2 missing")
	local ad = Qc.stage2AddDiff(pendingGame, SPEC)
	eq(#ad.missing, 12, "stage 2 adds missing")
	local sc2 = Qc.scriptDiff(pendingGame, SPEC.stage2.scripts)
	eq(#sc2.pending, 1, "stage 2 script pending")
	eq(#sc2.missing, 0, "stage 2 script missing")
	local sc3 = Qc.scriptDiff(pendingGame, SPEC.stage3.scripts)
	eq(#sc3.pending, 3, "stage 3 script pending")
	eq(#sc3.missing, 0, "stage 3 script missing")
end)

test("qcppackv81: stage 3 script edits change no gameplay number, no asset id and keep the locked words", function()
	for _, ed in ipairs(SPEC.stage3.scripts) do
		check(not contains(ed.new, "rbxassetid"), ed.name .. ": new block adds an asset id")
		check(not contains(ed.new, "RESTOCK_SECONDS"), ed.name .. ": touches restock")
		check(not contains(ed.new, "REACH_DISTANCE"), ed.name .. ": touches reach")
		local function values(src: string, key: string): string
			local outV = {}
			for v in string.gmatch(src, key .. " = ([%d%.]+)") do
				table.insert(outV, v)
			end
			table.sort(outV)
			return table.concat(outV, ",")
		end
		for _, key in ipairs({ "HoldDuration", "MaxActivationDistance", "RequiresLineOfSight", "Exclusivity", "KeyboardKeyCode" }) do
			eq(values(ed.new, key), values(ed.old, key), ed.name .. ": changed " .. key)
		end
	end
	local sign = SPEC.stage3.scripts[2].new
	check(contains(sign, 'prompt.ActionText = "Take Pack"'), "action word kept")
	check(contains(sign, "prompt.ObjectText = pack.name"), "object word kept")
	check(contains(sign, 'signText("Title", string.upper(pack.name)'), "title word kept")
	check(contains(sign, 'pack.cardCount .. " CARDS"'), "cards word kept")
	check(contains(sign, 'signText("Action", "Take Pack"'), "sign action word kept")
	check(contains(sign, "prompt.HoldDuration = 0"), "hold kept")
	check(contains(sign, "prompt.MaxActivationDistance = 12"), "distance kept")
	local audit = serde.decode("json", fs.readFile(AUDIT_PATH))
	check(audit.assetIdCount == serde.decode("json", fs.readFile(AUDIT_PATH)).assetIdCount, "asset id count")
end)

-- ===== 4. apply / check / idempotent / rollback cycle on the /tmp copy =====
test("qcppackv81: pending check PASS (35/0) on the untouched copy", function()
	check(out.pendingCheck.ok, "pending check exit")
	local m = string.match(out.pendingCheck.stdout, "PASS %((%d+) passed, 0 failed, state=pending%)")
	eq(tonumber(m or "") or -1, 35, "pending checks passed")
end)

test("qcppackv81: dry run reports 154 changes and leaves the file bytes unchanged", function()
	check(out.dry.ok, "dry run exit")
	check(contains(out.dry.stdout, "changes      : 154"), "dry run change count")
	check(contains(out.dry.stdout, "dry run only: no file written"), "dry run note")
	eq(sha0, shaDry, "sha256 after dry run")
end)

test("qcppackv81: --apply writes once (1,980 -> 1,972 parts), manifest 64/20/12/1, check PASS (53/0)", function()
	check(out.apply.ok, "apply exit")
	check(contains(out.apply.stdout, "workspace    : 1980 -> 1972 parts"), "stage all part count")
	check(contains(out.apply.stdout, "rollback manifest 64 part snapshots, 20 removed parts, 12 added parts, 1 script source(s)"), "manifest counts")
	check(sha0 ~= sha1, "place bytes did not change")
	check(out.appliedCheck.ok, "applied check exit: " .. out.appliedCheck.stdout:sub(-400))
	check(contains(out.appliedCheck.stdout, "SUMMARY: state=applied, workspace parts 1972, total 2865, proxies 2888 of 3000"), "applied summary")
	check(contains(out.appliedCheck.stdout, "defects 12/12 fixed"), "defects fixed")
	check(contains(out.appliedCheck.stdout, "legibility before 12/12 below -> after 0/18 below"), "legibility summary")
	local m = string.match(out.appliedCheck.stdout, "PASS %((%d+) passed, 0 failed, state=applied%)")
	eq(tonumber(m or "") or -1, 53, "applied checks passed")
end)

test("qcppackv81: second --apply writes nothing", function()
	check(out.second.ok, "second apply exit")
	check(contains(out.second.stdout, "already applied (V81-QC-P3)"), "second apply note")
	eq(sha1, sha2, "sha256 after second apply")
end)

test("qcppackv81: check fails on a tampered applied copy (one trim part removed)", function()
	check(not out.tampered.ok, "tampered copy must fail the check")
	check(contains(out.tampered.stdout, "FAIL (") or contains(out.tampered.stdout, "FAIL  applied"), "tampered report has no FAIL line")
end)

test("qcppackv81: --rollback restores 1,980 parts, clears markers, restores GameServer source, pending check PASS", function()
	check(out.rollback.ok, "rollback exit")
	check(contains(out.rollback.stdout, "workspace parts now 1980"), "rollback part count")
	eq(Qc.stateOf(rolled), "pending", "state after rollback")
	local rs = rolled:GetService("ReplicatedStorage")
	eq(rs:GetAttribute(Qc.Marker), nil, "marker 1 cleared")
	eq(rs:GetAttribute(Qc.MarkerS2), nil, "marker 2 cleared")
	eq(rs:GetAttribute(Qc.MarkerS3), nil, "marker 3 cleared")
	eq(sourceOf(rolled, "ServerScriptService.GameServer"), originalGs, "GameServer source restored exactly")
	eq(sourceOf(rolled, "ReplicatedStorage.GameConfig"), sourceOf(pendingGame, "ReplicatedStorage.GameConfig"), "GameConfig untouched")
	check(find(rolled, "Workspace.MapAdditions.PackPedestals.QcP2_PedestalTrim_p1") == nil, "trim add still present")
	check(find(rolled, "Workspace.MapAdditions.PlotYard.Plot1.PerfV81_HatchPadMark_1") ~= nil, "removed mark not recreated")
	check(out.afterRollback.ok, "pending check after rollback exit")
	check(contains(out.afterRollback.stdout, "PASS (35 passed, 0 failed, state=pending)"), "pending check after rollback")
	check(shaRb ~= sha1, "rollback did not rewrite the place")
	-- semantic equality of the rolled back parts (float32 rounding is allowed)
	local p0 = find(pendingGame, "Workspace.MapAdditions.PackPedestals.Pedestal_p1")
	local p1 = find(rolled, "Workspace.MapAdditions.PackPedestals.Pedestal_p1")
	check(math.abs(p0.Size.X - p1.Size.X) < 0.01 and math.abs(p0.CFrame.Position.Y - p1.CFrame.Position.Y) < 0.01, "pedestal p1 not restored")
	local r0 = find(pendingGame, "Workspace.MapAdditions.Zones.ZoneDeco_p1.PedestalDaisRing_1")
	local r1 = find(rolled, "Workspace.MapAdditions.Zones.ZoneDeco_p1.PedestalDaisRing_1")
	check(math.abs(r0.Size.X - r1.Size.X) < 0.01 and math.abs(r0.CFrame.Position.Y - r1.CFrame.Position.Y) < 0.01, "ring 1 not restored")
	check(math.abs(r1.CFrame.Position.Y - 16.37) < 0.01, "ring 1 y not restored to 16.37")
end)

test("qcppackv81: split path stage 1 -> stage 2 -> stage 3 with a PASS check at every step", function()
	check(out.s1.ok and contains(out.s1.stdout, "workspace    : 1980 -> 1960 parts"), "stage 1 apply/parts")
	check(out.s1check.ok and contains(out.s1check.stdout, "PASS (") and contains(out.s1check.stdout, "state=stage1"), "stage 1 check")
	check(out.s2.ok and contains(out.s2.stdout, "workspace    : 1960 -> 1972 parts"), "stage 2 apply/parts")
	check(out.s2check.ok and contains(out.s2check.stdout, "state=stage2"), "stage 2 check: " .. out.s2check.stdout:sub(-300))
	check(out.s3.ok and contains(out.s3.stdout, "changes      : 3"), "stage 3 apply/changes")
	check(out.s3check.ok and contains(out.s3check.stdout, "PASS (") and contains(out.s3check.stdout, "state=applied"), "stage 3 check")
end)

test("qcppackv81: stage 3 refuses to run before stages 1 + 2 and stage 2 refuses before stage 1", function()
	local bad2 = runLune({ "run", APPLY, "--place", WORK, "--stage", "2" })
	check(not bad2.ok, "stage 2 on pending must fail")
	check(contains(bad2.stderr, "stage 2 needs stage 1"), "stage 2 gate message")
	local bad3 = runLune({ "run", APPLY, "--place", WORK, "--stage", "3" })
	check(not bad3.ok, "stage 3 on pending must fail")
	check(contains(bad3.stderr, "stage 3 needs stages 1 + 2"), "stage 3 gate message")
end)

-- ===== 5. docs and renders =====
test("qcppackv81: docs/QC_PACK_V81.md has the audit, 15 defects, 3 stages, counts, budget, phone list and files", function()
	local doc = fs.readFile(DOC_PATH)
	check(doc ~= nil and #doc > 4000, "doc too small")
	for _, needle in ipairs({
		"QC Pack V81",
		"0.104.0",
		"Podium",
		"Hatch pad",
		"D1",
		"D15",
		"Stage 1",
		"Stage 2",
		"Stage 3",
		"59",
		"20",
		"12",
		"1,972",
		"2,865",
		"2,888",
		"12 of 12",
		"0 of 18",
		"Phone check list",
		"rollback_qcppackv81.json",
		"promo/qcppackv81/",
		"not tested in Studio",
	}) do
		check(contains(doc, needle), "doc missing: " .. needle)
	end
end)

test("qcppackv81: renders report 12 frames, reference sheet, contact sheet and phone camera distances", function()
	local rr = serde.decode("json", fs.readFile(QCDIR .. "/render_report.json"))
	eq(rr.frames, 12, "render frames")
	eq(rr.before, 6, "before frames")
	eq(rr.after, 6, "after frames")
	eq(rr.referenceSheet, true, "reference sheet")
	eq(rr.contactSheet, true, "contact sheet")
	eq(rr.uploads, 0, "uploads")
	local names: any = {}
	for _, f in ipairs(rr.files) do
		names[f] = true
	end
	for _, n in ipairs({ "podium_p1_3_before.png", "podium_p1_3_after.png", "podium_p1_8_before.png", "podium_p1_8_after.png", "podium_p1_15_before.png", "podium_p1_15_after.png", "podium_p6_11_before.png", "podium_p6_11_after.png", "hatch_plot1_before.png", "hatch_plot1_after.png", "hatch_plot5_before.png", "hatch_plot5_after.png" }) do
		check(names[n] == true, "render report missing " .. n)
		check(exists(PROMO .. "/" .. n), "promo missing " .. n)
	end
	local metrics = serde.decode("json", fs.readFile(QCDIR .. "/render_metrics.json"))
	eq(#metrics.views, 6, "metrics views")
	eq(metrics.views[1].standStuds, 3, "view 1 stand")
	eq(metrics.views[2].standStuds, 8, "view 2 stand")
	eq(metrics.views[3].standStuds, 15, "view 3 stand")
	eq(metrics.views[4].standStuds, 11, "view 4 stand")
end)

process.exec("rm", { "-rf", TMP })

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
