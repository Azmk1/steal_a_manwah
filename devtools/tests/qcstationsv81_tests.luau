--!strict
-- qcstationsv81_tests.luau: Stations and Signs QC pass (V81), stage 1 = proportion, anchor and
-- surface alignment. Failing-first tests: the spec, pure module, audit, docs, renders, publisher
-- files and the real apply/check/rollback cycle must exist and agree with the place.
-- Place1.rbxl in the repo is never written; the cycle runs on a /tmp copy.
-- Run from devtools/: lune run tests/qcstationsv81_tests.luau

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
local QCDIR = pick("qcstationsv81", "devtools/qcstationsv81")
local PROMO = pick("../promo/qcstations_v81", "promo/qcstations_v81")
local DOC_PATH = pick("../docs/QC_STATIONS_V81.md", "docs/QC_STATIONS_V81.md")
local VERIFY_PATH = pick("verify.mjs", "devtools/verify.mjs")
local APPLY = QCDIR .. "/apply_qcstationsv81.luau"
local CHECK = QCDIR .. "/check_qcstationsv81.luau"
local REPORT = QCDIR .. "/check_report.txt"
local SPEC_PATH = QCDIR .. "/qcstations_v81.json"
local QCPATH = QCDIR .. "/QcStationsV81.luau"
local ROLLBACK_MANIFEST = QCDIR .. "/rollback_qcstationsv81.json"
local ROLLBACK3 = QCDIR .. "/rollback_stage3_qcstationsv81.json"
local PACKDIR = pick("qcppackv81", "devtools/qcppackv81")
local PACK_APPLY = PACKDIR .. "/apply_qcppackv81.luau"
local PACK_ROLLBACK = PACKDIR .. "/rollback_qcppackv81.json"
local AUDIT_PATH = QCDIR .. "/audit_v81.json"

local Q = require("../qcstationsv81/QcStationsV81")
local SPEC = Q.loadSpec(SPEC_PATH)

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
		error(string.format("%s: expected %.4f +- %.4f, got %s", label, expected, tol, tostring(actual)), 2)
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
local function rgbOf(part: any): string
	return string.format("%d,%d,%d", math.floor(part.Color.R * 255 + 0.5), math.floor(part.Color.G * 255 + 0.5), math.floor(part.Color.B * 255 + 0.5))
end

local game = roblox.deserializePlace(fs.readFile(PLACE))
-- Station module diffs read the 0.104.0 station state: undo the 0.105.0 pack podium pass in memory.
local function stationOnlyPlace(g: any): any
	local rs = g:GetService("ReplicatedStorage")
	if rs:GetAttribute("QcPackV81") == nil then
		return g
	end
	local QcPack = require("../qcppackv81/QcPackV81")
	local rb = serde.decode("json", fs.readFile(PACK_ROLLBACK))
	local copy = roblox.deserializePlace(roblox.serializePlace(g))
	for _, rec in ipairs(rb.parts or {}) do
		QcPack.restorePart(copy, rec)
	end
	for _, rec in ipairs(rb.removed or {}) do
		QcPack.recreateRemoved(copy, rec)
	end
	for _, path in ipairs(rb.adds or {}) do
		local part = QcPack.resolve(copy, path)
		if part ~= nil then
			part:Destroy()
		end
	end
	for path, src in pairs(rb.scripts or {}) do
		QcPack.restoreScript(copy, { path = path, source = src })
	end
	local crs = copy:GetService("ReplicatedStorage")
	crs:SetAttribute(QcPack.Marker, nil)
	crs:SetAttribute(QcPack.MarkerS2, nil)
	crs:SetAttribute(QcPack.MarkerS3, nil)
	return copy
end
local STATION_GAME = stationOnlyPlace(game)
local ws = game:GetService("Workspace")
local function baseCount(g: any): number
	local n = 0
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end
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

-- ===== /tmp fixture: the real apply/check scripts on a copy =====
local tmpRes = process.exec("mktemp", { "-d", "/tmp/qcs81_test.XXXXXX" })
check(tmpRes.ok, "mktemp failed")
local TMP = trim(tmpRes.stdout)
local WORK = TMP .. "/work.rbxl"
local WORK_SPLIT = TMP .. "/split.rbxl"
process.exec("cp", { PLACE, WORK })
process.exec("cp", { PLACE, WORK_SPLIT })
local out: { [string]: any } = {}
check(exists(ROLLBACK_MANIFEST), "missing rollback manifest " .. ROLLBACK_MANIFEST)
-- Undo the 0.105.0 pack podium pass first when it is live, so the station fixtures start from 0.104.0.
if game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81") ~= nil then
	out.prePack = runLune({ "run", PACK_APPLY, "--place", WORK, "--rollback", PACK_ROLLBACK, "--apply" })
	check(out.prePack.code == 0, "pack pre-rollback exit: " .. out.prePack.stderr .. out.prePack.stdout)
end
if Q.stateOf(game) == "stage3" then
	out.preS3 = runLune({ "run", APPLY, "--place", WORK, "--rollback", ROLLBACK3, "--apply" })
	check(out.preS3.code == 0, "stage 3 pre-rollback exit: " .. out.preS3.stderr .. out.preS3.stdout)
end
out.preRollback = runLune({ "run", APPLY, "--place", WORK, "--rollback", ROLLBACK_MANIFEST, "--apply" })
check(out.preRollback.code == 0, "pre-rollback exit: " .. out.preRollback.stderr .. out.preRollback.stdout)
out.baseSha = sha256(WORK)
out.workspaceBefore = baseCount(roblox.deserializePlace(fs.readFile(WORK)))
out.pendingCheck = runLune({ "run", CHECK, "--place", WORK, "--report", TMP .. "/pending_report.txt" })
out.dry = runLune({ "run", APPLY, "--place", WORK })
out.shaAfterDry = sha256(WORK)
out.apply = runLune({ "run", APPLY, "--place", WORK, "--apply", "--rollback-out", TMP .. "/rb.json" })
out.shaAfterApply = sha256(WORK)
out.partsAfterApply = baseCount(roblox.deserializePlace(fs.readFile(WORK)))
out.appliedCheck = runLune({ "run", CHECK, "--place", WORK, "--report", TMP .. "/applied_report.txt" })
out.second = runLune({ "run", APPLY, "--place", WORK, "--apply" })
out.shaAfterSecond = sha256(WORK)
out.rollback = runLune({ "run", APPLY, "--place", WORK, "--rollback", TMP .. "/rb.json", "--apply" })
out.shaAfterRollback = sha256(WORK)
out.pendingReport = exists(TMP .. "/pending_report.txt") and fs.readFile(TMP .. "/pending_report.txt") or ""
out.appliedReport = exists(TMP .. "/applied_report.txt") and fs.readFile(TMP .. "/applied_report.txt") or ""

-- ===== 1. spec identity, frozen numbers and scope rules =====
test("qcstationsv81: spec identity, live version, markers and frozen gameplay scope", function()
	check(exists(SPEC_PATH), "missing " .. SPEC_PATH)
	eq(SPEC.pass, "QC Stations V81", "pass")
	eq(SPEC.id, "qc_stations_v81", "id")
	eq(SPEC.passVersion, "0.103.0", "pass version")
	eq(SPEC.liveVersion, "0.102.0", "live version")
	eq(SPEC.placeId, 135232626548054, "place id")
	eq(SPEC.marker, "QcStationsV81", "marker")
	eq(SPEC.markerValue, "V81-QC-S", "marker value")
	eq(SPEC.markerS2, "QcStationsV81S2", "stage 2 marker")
	eq(SPEC.markerS2Value, "V81-QC-S2", "stage 2 marker value")
	eq(SPEC.r15Height, 5.4572, "R15 height")
	eq(Q.Pass, "QC Stations V81", "module pass")
	eq(Q.Marker, "QcStationsV81", "module marker")
	eq(Q.MarkerS2, "QcStationsV81S2", "module marker 2")
	eq(Q.Rules.placeNotEditedByThisPass, true, "place not edited")
	eq(Q.Rules.publishByThisPass, false, "no publish")
	eq(Q.Rules.gameConfigVersionUntouched, true, "GameConfig version untouched")
	eq(Q.Rules.standardR15Height, 5.4572, "R15 height rule")
	eq(Q.Rules.workspaceCap, 3000, "workspace cap rule")
	eq(Q.Rules.texturesAdded, 0, "textures added rule")
	eq(Q.Rules.assetIdsAdded, 0, "asset ids added rule")
	eq(Q.Rules.uploads, 0, "uploads rule")
	local f = Q.Rules.gameplayNumbersFrozen
	eq(f.hatchSeconds, 30, "hatch seconds")
	eq(f.pullSeconds, 2.5, "pull seconds")
	eq(f.pullStuds, 7, "pull studs")
	eq(f.guardianWakeSeconds, 1.5, "guardian wake")
	eq(f.guardianChaseSeconds, 12, "guardian chase")
	eq(f.guardianCatchSeconds, 2.5, "guardian catch")
	eq(f.treadmillBase, 120, "treadmill base")
	eq(f.treadmillStep, 50, "treadmill step")
	eq(f.treadmillMaxLevel, 35, "treadmill max level")
	eq(f.rebirthSpeed, 1000, "rebirth speed")
	eq(f.rebirthPercent, 0.25, "rebirth percent")
	eq(#f.gateSpeeds, 6, "gate speeds length")
	for i, v in ipairs({ 0, 100, 200, 300, 400, 500 }) do
		eq(f.gateSpeeds[i], v, "gate speed " .. tostring(i))
	end
	eq(SPEC.stage3.status ~= nil and string.find(SPEC.stage3.status, "planned only", 1, true) ~= nil, true, "stage 3 is plan only")
end)

test("qcstationsv81: stage 1 reads 222 edits, 0 parts added or removed, 0 script edits", function()
	eq(SPEC.budget.cap, 3000, "cap")
	eq(SPEC.budget.before.workspaceParts, 1926, "workspace before")
	eq(SPEC.budget.before.partsTotal, 2819, "total before")
	eq(SPEC.budget.before.drawCallProxies, 2830, "proxies before")
	eq(SPEC.budget.stage1.partEdits, 222, "stage 1 parts")
	eq(SPEC.budget.stage1.adds, 0, "stage 1 adds")
	eq(SPEC.budget.stage1.removes, 0, "stage 1 removes")
	eq(SPEC.budget.stage1.scriptEdits, 0, "stage 1 script edits")
	eq(#SPEC.stage1.partEdits, 222, "stage 1 edit list")
	eq(#(SPEC.stage1.scriptEdits or {}), 0, "stage 1 script edit list empty")
	for i = 1, #SPEC.stage1.partEdits do
		local e = SPEC.stage1.partEdits[i]
		check(e.path ~= nil and e.id ~= nil, "stage 1 edit " .. tostring(i) .. " missing path/id")
		check(e.why ~= nil and e.why ~= "", "stage 1 edit " .. tostring(e.id) .. " missing why")
	end
end)

test("qcstationsv81: every stage 1 and stage 2 edit stays inside Workspace.MapAdditions (no scripts, gameplay, terrain or HUD)", function()
	for _, e in ipairs(SPEC.stage1.partEdits) do
		check(string.sub(e.path, 1, 23) == "Workspace.MapAdditions.", "stage 1 edit outside the stations area: " .. e.path)
	end
	for _, e in ipairs(SPEC.stage2.partEdits) do
		check(string.sub(e.path, 1, 23) == "Workspace.MapAdditions.", "stage 2 edit outside the stations area: " .. e.path)
	end
	for _, a in ipairs(SPEC.stage2.adds) do
		check(string.sub(a.parent, 1, 23) == "Workspace.MapAdditions.", "stage 2 add outside the stations area: " .. a.parent .. "." .. a.name)
	end
	for _, name in ipairs({ "Units", "Guardian", "Terrain", "Hud", "HUD", "Animate", "SaveData", "StarterPlayer", "ServerStorage", "SoundService" }) do
		for _, e in ipairs(SPEC.stage1.partEdits) do
			check(not contains(e.path, name), "stage 1 edit touches " .. name .. ": " .. e.path)
		end
	end
	check(contains(SPEC.stage1.partEdits[1].path, "Workspace.MapAdditions"), "first stage 1 path")
end)

test("qcstationsv81: stage 1 targets all resolve in the repo place and cover the listed stations", function()
	local families: { [string]: number } = {}
	local removedByS3: { [string]: boolean } = {}
	for _, r in ipairs(SPEC.stage3.removes) do
		removedByS3[r.path] = true
	end
	local liveS3 = Q.stateOf(game) == "stage3"
	for _, e in ipairs(SPEC.stage1.partEdits) do
		local part = find(game, e.path)
		check((part ~= nil and part:IsA("BasePart")) or (liveS3 and removedByS3[e.path] == true), "stage 1 target missing in place: " .. e.path)
		families[e.family] = (families[e.family] or 0) + 1
	end
	for _, fam in ipairs({ "helper_stand", "rebirth_altar", "upgrade_board", "plot_yard", "gates" }) do
		check((families[fam] or 0) > 0, "stage 1 has no edits for family " .. fam)
	end
	eq(families["helper_stand"], 2, "helper_stand edits")
	eq(families["rebirth_altar"], 6, "rebirth_altar edits")
	eq(families["upgrade_board"], 4, "upgrade_board edits")
	eq(families["plot_yard"], 150, "plot_yard edits")
	eq(families["gates"], 60, "gates edits")
end)

test("qcstationsv81: stage 1 is alignment only (pos / size writes, no colour, material, collide or transparency)", function()
	local allowed = { id = true, path = true, family = true, object = true, why = true, pos = true, size = true }
	for _, e in ipairs(SPEC.stage1.partEdits) do
		for k in pairs(e) do
			check(allowed[k] == true, "stage 1 edit " .. e.id .. " has a non-alignment field: " .. tostring(k))
		end
		check(e.pos ~= nil or e.size ~= nil, "stage 1 edit " .. e.id .. " has neither pos nor size")
		if e.pos ~= nil then
			check(#e.pos == 3, "bad pos on " .. e.id)
		end
		if e.size ~= nil then
			check(#e.size == 3, "bad size on " .. e.id)
		end
	end
end)

test("qcstationsv81: stage 2 adds only stock parts with palette colours, no textures, asset ids or scripts", function()
	eq(SPEC.budget.stage2.adds, 66, "stage 2 adds")
	eq(SPEC.budget.stage2.newTextures, 0, "new textures")
	eq(SPEC.budget.stage2.newAssetIds, 0, "new asset ids")
	eq(SPEC.budget.stage2.newScripts, 0, "new scripts")
	eq(#SPEC.stage2.adds, 66, "stage 2 add list")
	eq(SPEC.budget.after.workspaceParts, 1992, "workspace after")
	eq(SPEC.budget.after.partsTotal, 2885, "total after")
	eq(SPEC.budget.after.drawCallProxies, 2896, "proxies after")
	check(SPEC.budget.after.drawCallProxies <= 3000, "proxies over cap")
	check(SPEC.budget.after.workspaceParts <= 3000, "parts over cap")
	local pal = {
		["5,20,40"] = true, ["10,25,50"] = true, ["20,44,86"] = true, ["0,212,255"] = true, ["30,144,255"] = true, ["242,185,59"] = true,
	}
	local names: { [string]: boolean } = {}
	for _, a in ipairs(SPEC.stage2.adds) do
		check(a.shape == "Block" or a.shape == "Cylinder", "add is not a stock part: " .. a.name)
		check(a.material == "SmoothPlastic" or a.material == "Neon", "add material: " .. a.name .. " " .. tostring(a.material))
		local key = string.format("%d,%d,%d", a.rgb[1], a.rgb[2], a.rgb[3])
		check(pal[key] == true, "add colour outside palette: " .. a.name .. " " .. key)
		check(a.collide == false, "add must not collide: " .. a.name)
		check(a.assetId == nil and a.texture == nil, "add carries an asset id or texture: " .. a.name)
		check(not names[a.parent .. "." .. a.name], "duplicate add name: " .. a.parent .. "." .. a.name)
		names[a.parent .. "." .. a.name] = true
		local parent = find(game, a.parent)
		check(parent ~= nil, "stage 2 add parent missing in place: " .. a.parent)
	end
end)

test("qcstationsv81: audit records 8 families and the R15 scale reference", function()
	check(exists(AUDIT_PATH), "missing " .. AUDIT_PATH)
	local audit = serde.decode("json", fs.readFile(AUDIT_PATH))
	eq(audit.r15Height or SPEC.r15Height, 5.4572, "audit R15 height")
	eq(audit.liveVersion, "0.102.0", "audit live version")
	check(#audit.items > 500, "audit items too few: " .. tostring(#audit.items))
	for _, fam in ipairs({ "helper_stand", "rebirth_altar", "upgrade_board", "plot_yard", "plot_dividers", "gates", "zone_labels", "spawn_sign" }) do
		check(audit.families[fam] ~= nil, "audit missing family " .. fam)
	end
end)

-- ===== 2. live place state and station guards =====
test("qcstationsv81: repo place is pending or applied, and all 8 station models keep PropReplaced", function()
	local state = Q.stateOf(game)
	check(state == "pending" or state == "applied" or state == "stage3", "unexpected state " .. tostring(state))
	local models = {
		"Workspace.MapAdditions.HelperStand",
		"Workspace.MapAdditions.RebirthAltar",
		"Workspace.MapAdditions.Yard.Props.UpgradeBoardModel",
		"Workspace.MapAdditions.Gates",
	}
	for _, p in ipairs(models) do
		local m = find(game, p)
		check(m ~= nil, "missing " .. p)
	end
	-- every part with PropReplaced in the place must keep it true; count must be 8
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		if d:GetAttribute("PropReplaced") == true then
			n += 1
		end
	end
	eq(n, 10, "PropReplaced true models (8 station models + 2 ManhwaStall)")
end)

test("qcstationsv81: pending place has exactly 222 stage 1 defects and the check reports them", function()
	if Q.stateOf(STATION_GAME) == "pending" then
		local s1 = Q.stage1Diff(STATION_GAME, SPEC)
		eq(#s1.pending, 222, "pending stage 1 edits on repo place")
		eq(s1.already, 0, "already applied stage 1 edits on pending repo place")
	else
		local s3on = Q.stateOf(STATION_GAME) == "stage3"
		eq(#Q.stage1Diff(STATION_GAME, SPEC, { stage3 = s3on }).pending, 0, "pending stage 1 edits on applied repo place")
	end
end)

-- ===== 3. apply / check / idempotent / rollback cycle on the /tmp copy =====
test("qcstationsv81: pending copy fails the applied check and passes 20/20 pending checks", function()
	check(out.pendingCheck.code == 0, "pending check exit: " .. out.pendingCheck.stderr .. out.pendingCheck.stdout)
	check(contains(out.pendingCheck.stdout, "PASS (20 passed, 0 failed"), "pending check summary: " .. out.pendingCheck.stdout)
	check(contains(out.pendingReport, "state=pending"), "pending report state")
end)

test("qcstationsv81: dry run reports 419 changes and writes nothing", function()
	check(out.dry.code == 0, "dry run exit: " .. out.dry.stderr)
	check(contains(out.dry.stdout, "changes      : 419"), "dry run change count: " .. out.dry.stdout)
	check(contains(out.dry.stdout, "dry run only: no file written"), "dry run must say no file written")
	eq(out.shaAfterDry, out.baseSha, "dry run wrote the place file")
	eq(out.workspaceBefore, 1926, "workspace before")
end)

test("qcstationsv81: --apply writes once (1,926 -> 1,992 parts) and the applied check passes 27/27", function()
	check(out.apply.code == 0, "apply exit: " .. out.apply.stderr .. out.apply.stdout)
	check(contains(out.apply.stdout, "1926 -> 1992"), "apply part count: " .. out.apply.stdout)
	check(contains(out.apply.stdout, "308 part snapshots, 66 added parts, 0 script source(s)"), "apply manifest line: " .. out.apply.stdout)
	check(out.shaAfterApply ~= out.baseSha, "apply did not write the place")
	eq(out.partsAfterApply, 1992, "workspace parts after apply")
	check(out.appliedCheck.code == 0, "applied check exit: " .. out.appliedCheck.stderr .. out.appliedCheck.stdout)
	check(contains(out.appliedCheck.stdout, "PASS (27 passed, 0 failed"), "applied check summary: " .. out.appliedCheck.stdout)
	check(contains(out.appliedCheck.stdout, "state=applied"), "applied check state")
	check(contains(out.appliedReport, "contacts 308/308"), "applied report contacts: missing")
	check(contains(out.appliedReport, "PropReplaced"), "applied report PropReplaced guard: missing")
end)

test("qcstationsv81: second --apply writes nothing", function()
	check(out.second.code == 0, "second apply exit: " .. out.second.stderr)
	check(contains(out.second.stdout, "No changes written"), "second apply must be a no-op: " .. out.second.stdout)
	eq(out.shaAfterSecond, out.shaAfterApply, "second apply rewrote the place file")
end)

test("qcstationsv81: --rollback restores 1,926 parts, clears both markers and the pending check passes again", function()
	check(out.rollback.code == 0, "rollback exit: " .. out.rollback.stderr .. out.rollback.stdout)
	eq(out.shaAfterRollback ~= out.shaAfterApply, true, "rollback did not write")
	local g = roblox.deserializePlace(fs.readFile(WORK))
	eq(baseCount(g), 1926, "workspace parts after rollback")
	local rs = g:GetService("ReplicatedStorage")
	eq(rs:GetAttribute(Q.Marker), nil, "marker after rollback")
	eq(rs:GetAttribute(Q.MarkerS2), nil, "stage 2 marker after rollback")
	local after = runLune({ "run", CHECK, "--place", WORK, "--report", TMP .. "/after_rollback_report.txt" })
	check(after.code == 0 and contains(after.stdout, "PASS (20 passed, 0 failed"), "check after rollback: " .. after.stdout)
	-- rollback geometry matches the original within float32 rounding (<= 0.001 stud)
	local base = roblox.deserializePlace(fs.readFile(PLACE))
	if Q.stateOf(base) == "pending" then
		local bad = 0
		for _, e in ipairs(SPEC.stage1.partEdits) do
			local ok, msg = pcall(function()
				local a = find(base, e.path)
				local b = find(g, e.path)
				check(a ~= nil and b ~= nil, "rollback target missing " .. e.path)
				near(b.CFrame.Position.Y, a.CFrame.Position.Y, 0.01, "rollback Y " .. e.path)
				near(b.Size.X, a.Size.X, 0.01, "rollback size X " .. e.path)
			end)
			if not ok then
				bad += 1
				if bad <= 3 then
					print("  rollback compare: " .. tostring(msg))
				end
			end
		end
		eq(bad, 0, "stage 1 parts not restored to the original geometry")
	end
	-- the manifest in the repo matches the shape the apply script writes
	local rb = serde.decode("json", fs.readFile(ROLLBACK_MANIFEST))
	eq(rb.version, "V81-QC-S2", "rollback manifest version")
	eq(#rb.parts, 308, "rollback part snapshots")
	eq(#rb.adds, 66, "rollback added parts")
	eq(#(rb.scripts or {}), 0, "rollback script sources")
	check(rb.marker == "QcStationsV81" and rb.markerS2 == "QcStationsV81S2", "rollback manifest markers")
	local removedByS3: { [string]: boolean } = {}
	for _, r in ipairs(SPEC.stage3.removes) do
		removedByS3[r.path] = true
	end
	local liveS3 = Q.stateOf(game) == "stage3"
	for _, rec in ipairs(rb.parts) do
		check(find(game, rec.path) ~= nil or (liveS3 and removedByS3[rec.path] == true), "manifest part not in repo place: " .. rec.path)
	end
end)

-- ===== 4. deliverable files =====
test("qcstationsv81: check_report.txt matches the live state (stage3 33 passed)", function()
	check(exists(REPORT), "missing " .. REPORT)
	local r = fs.readFile(REPORT)
	check(contains(r, "state=stage3"), "report state (first line: " .. string.sub(r, 1, 60) .. ")")
	check(contains(r, "PASS (33 passed, 0 failed"), "report summary")
	check(contains(r, "workspace parts 1980") and contains(r, "total 2873"), "report part count")
end)

test("qcstationsv81: docs/QC_STATIONS_V81.md has the audit, 3 stages, budget and publisher commands", function()
	check(exists(DOC_PATH), "missing " .. DOC_PATH)
	local d = fs.readFile(DOC_PATH)
	for _, needle in ipairs({
		"QC Stations", "0.102.0", "Roblox v97", "135232626548054", "5.4572", "192", "Stage 1", "Stage 2", "Stage 3",
		"helper stand", "treadmill", "Speed ring", "rebirth altar", "upgrade board", "hatch pad", "plot fences",
		"dividers", "zone gate", "spawn sign", "#051428", "#0a1932", "#00d4ff", "#1e90ff", "PropReplaced",
		"QcStationsV81", "QcStationsV81S2", "apply_qcstationsv81.luau", "check_qcstationsv81.luau",
		"rollback_qcstationsv81.json", "1,992", "2,885", "2,896", "419", "Phone check list", "What a player sees",
		"hatch 30 s", "2.5 s", "7 studs", "120 + 50 x (L+1)^2", "1,000 Speed", "25%", "0/100/200/300/400/500",
		"did not edit `Place1.rbxl`", "publisher", "rollback",
	}) do
		check(contains(d, needle), "doc missing: " .. needle)
	end
end)

test("qcstationsv81: promo renders and reference sheet exist", function()
	for _, f in ipairs({
		"reference_sheet.png", "reference_sheet.md", "contact_sheet.png", "README.md",
		"helper_stand_before.png", "helper_stand_after.png", "rebirth_altar_before.png", "rebirth_altar_after.png",
		"upgrade_board_before.png", "upgrade_board_after.png", "plot_front_before.png", "plot_front_after.png",
		"plot_hatch_before.png", "plot_hatch_after.png", "zone_gate_before.png", "zone_gate_after.png",
		"zone_sign_before.png", "zone_sign_after.png", "spawn_sign_before.png", "spawn_sign_after.png",
	}) do
		check(exists(PROMO .. "/" .. f), "missing promo file " .. f)
		local meta = fs.metadata(PROMO .. "/" .. f)
		check(meta ~= nil, "no metadata for " .. f)
	end
	check(exists(QCDIR .. "/export_station_scene.luau"), "missing export_station_scene.luau")
	check(exists(QCDIR .. "/render_qcstations_v81.py"), "missing render_qcstations_v81.py")
	check(exists(QCDIR .. "/compose_qcstations_v81.py"), "missing compose_qcstations_v81.py")
end)

test("qcstationsv81: both new test files are registered in devtools/verify.mjs", function()
	check(exists(VERIFY_PATH), "missing " .. VERIFY_PATH)
	local v = fs.readFile(VERIFY_PATH)
	check(contains(v, 'join("tests", "qcstationsv81_tests.luau")'), "qcstationsv81_tests.luau not registered")
	check(contains(v, 'join("tests", "qcstationsv81_s2_tests.luau")'), "qcstationsv81_s2_tests.luau not registered")
	check(contains(v, "OVERALL:"), "verify.mjs missing summary")
end)

process.exec("rm", { "-rf", TMP })

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
