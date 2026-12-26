--!strict
-- qcstationsv81_s3_tests.luau: Stations and Signs QC pass (V81), stage 3 = sign and board text /
-- plate size polish for phone legibility at 11 studs + absorption of 12 invisible billboard anchor
-- parts (32 part edits, 103 GUI edits, 12 removals, 0 adds, 0 textures, 0 scripts, 0 uploads).
-- Runs the real scripts on /tmp copies; never writes Place1.rbxl.
-- Run from devtools/: lune run tests/qcstationsv81_s3_tests.luau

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
local APPLY = QCDIR .. "/apply_qcstationsv81.luau"
local CHECK = QCDIR .. "/check_qcstationsv81.luau"
local SPEC_PATH = QCDIR .. "/qcstations_v81.json"
local ROLLBACK_MANIFEST = QCDIR .. "/rollback_qcstationsv81.json"
local ROLLBACK3 = QCDIR .. "/rollback_stage3_qcstationsv81.json"
local PACKDIR = pick("qcppackv81", "devtools/qcppackv81")
local PACK_APPLY = PACKDIR .. "/apply_qcppackv81.luau"
local PACK_ROLLBACK = PACKDIR .. "/rollback_qcppackv81.json"
local DOC = pick("../docs/QC_STATIONS_V81.md", "docs/QC_STATIONS_V81.md")
local PROMO = pick("../promo/qcstations_v81/stage3", "promo/qcstations_v81/stage3")
local VERIFY = "verify.mjs"

local Q = require("../qcstationsv81/QcStationsV81")
local SPEC = Q.loadSpec(SPEC_PATH)
local S3 = SPEC.stage3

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
local function runLune(args: { string }): any
	return process.exec("lune", args)
end
local function baseCount(g: any): number
	local n = 0
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end
local function part(g: any, path: string): any
	local i = Q.resolve(g, path)
	if i == nil or not i:IsA("BasePart") then
		error("missing part " .. path, 2)
	end
	return i
end

local WS = "Workspace.MapAdditions."
local HELPER = WS .. "HelperStand"
local ALTAR = WS .. "RebirthAltar"
local UPGRADE = WS .. "Yard.Props.UpgradeBoardModel"
local STATIONS = WS .. "SectionsV78.Stations"
local SPAWN = WS .. "SectionsV78.SafeZone.SpawnFrame"
local GATE1 = WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart."
local GATE2 = WS .. "Gates.ZoneGate_2_Lookism."

local game = roblox.deserializePlace(fs.readFile(PLACE))
local state = Q.stateOf(game)

-- ===== /tmp fixture: stage 3 applied on a copy of the repo place =====
local tmpRes = process.exec("mktemp", { "-d", "/tmp/qcs81s3_test.XXXXXX" })
check(tmpRes.ok, "mktemp failed")
local TMP = trim(tmpRes.stdout)
local S3PLACE = TMP .. "/stage3.rbxl"
process.exec("cp", { PLACE, S3PLACE })
check(exists(ROLLBACK3), "missing stage 3 rollback manifest " .. ROLLBACK3)
local out: { [string]: any } = {}
-- Undo the 0.105.0 pack podium pass first when it is live, so the stage 3 fixtures start from 0.104.0.
local packOn = game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81") ~= nil
if packOn then
	out.prePackS3 = runLune({ "run", PACK_APPLY, "--place", S3PLACE, "--rollback", PACK_ROLLBACK, "--apply" })
	check(out.prePackS3.code == 0, "pack pre-rollback (stage3 copy) failed: " .. out.prePackS3.stdout .. out.prePackS3.stderr)
end
if state ~= "stage3" then
	out.apply = runLune({ "run", APPLY, "--place", S3PLACE, "--stage", "3", "--apply", "--rollback-out", TMP .. "/rb_stage3.json" })
	check(out.apply.code == 0, "stage 3 apply failed: " .. out.apply.stdout .. out.apply.stderr)
else
	process.exec("cp", { ROLLBACK3, TMP .. "/rb_stage3.json" })
end
local gS3 = roblox.deserializePlace(fs.readFile(S3PLACE))
-- 0.103.0 (stage 1 + 2 applied, stage 3 not applied) copy, for the failing-first proof.
local REVERTED = TMP .. "/reverted.rbxl"
process.exec("cp", { PLACE, REVERTED })
if packOn then
	out.prePackReverted = runLune({ "run", PACK_APPLY, "--place", REVERTED, "--rollback", PACK_ROLLBACK, "--apply" })
	check(out.prePackReverted.code == 0, "pack pre-rollback (reverted copy) failed: " .. out.prePackReverted.stdout .. out.prePackReverted.stderr)
end
if state == "stage3" then
	out.revert = runLune({ "run", APPLY, "--place", REVERTED, "--rollback", ROLLBACK3, "--apply" })
	check(out.revert.code == 0, "stage 3 rollback for failing-first fixture failed: " .. out.revert.stdout .. out.revert.stderr)
end
local gReverted = roblox.deserializePlace(fs.readFile(REVERTED))
out.revertedCheck = runLune({ "run", CHECK, "--place", REVERTED, "--report", TMP .. "/report_reverted.txt" })
out.apply2 = runLune({ "run", APPLY, "--place", S3PLACE, "--stage", "3", "--apply", "--rollback-out", TMP .. "/rb_stage3.json" })
out.checkS3 = runLune({ "run", CHECK, "--place", S3PLACE, "--report", TMP .. "/report_stage3.txt", "--rollback-stage3-file", TMP .. "/rb_stage3.json" })
out.repoCheck = runLune({ "run", CHECK, "--report", TMP .. "/report_repo.txt" })

-- ===== 1. plan and phone model =====
test("qcstationsv81 s3: plan pins 32 part edits, 103 GUI edits, 12 removals, 64 text lines (21 below before, 0 after), 0 adds", function()
	eq(#S3.partEdits, 32, "stage 3 part edits")
	eq(#S3.guiEdits, 103, "stage 3 GUI edits")
	eq(#S3.removes, 12, "stage 3 removals")
	eq(#S3.legibility, 64, "measured text lines")
	eq(S3.legibilityBeforeBelow, 21, "lines below threshold before")
	eq(S3.legibilityAfterBelow, 0, "lines below threshold after")
	eq(S3.legibilityLines, 64, "legibility lines")
	eq(#S3.legibilityBeforeBelowIds, 21, "before-below ids")
	check(contains(S3.status, "planned only"), "stage 3 status must keep the planned-only wording (repo place untouched)")
	check(S3.marker == "QcStationsV81S3" and S3.markerValue == "V81-QC-S3", "stage 3 marker")
	-- budget: removes 12 parts, adds 0; proxies unchanged because the removed anchors are invisible
	eq(SPEC.budget.stage3.adds, 0, "stage 3 adds")
	eq(SPEC.budget.stage3.removes, 12, "stage 3 budget removes")
	eq(SPEC.budget.stage3.partEdits, 32, "stage 3 budget part edits")
	eq(SPEC.budget.stage3.guiEdits, 103, "stage 3 budget gui edits")
	eq(SPEC.budget.stage3.newTriangles, 0, "stage 3 triangles")
	eq(SPEC.budget.stage3.newTextures, 0, "stage 3 textures")
	eq(SPEC.budget.stage3.newAssetIds, 0, "stage 3 asset ids")
	eq(SPEC.budget.stage3.newScripts, 0, "stage 3 scripts")
	eq(SPEC.budget.stage3.after.workspaceParts, 1975, "workspace parts after stage 3")
	eq(SPEC.budget.stage3.after.partsTotal, 2868, "total parts after stage 3")
	eq(SPEC.budget.stage3.after.drawCallProxies, 2892, "proxies after stage 3")
	-- stage 3 sits on top of 0.103.0 and does not bump anything
	eq(SPEC.passVersion, "0.103.0", "passVersion stays 0.103.0")
	eq(SPEC.baseLiveVersion, "0.103.0", "stage 3 base live version")
	-- optional mesh follow-ups with triangle counts
	local fu = S3.mergeFollowups
	eq(#fu, 5, "merge follow-ups")
	local saves, tris = 0, 0
	for _, m in ipairs(fu) do
		saves += m.saves
		tris += m.trianglesPer
		check(m.trianglesPer > 0 and m.trianglesBefore > 0 and m.trianglesAfter > 0, "follow-up " .. m.id .. " needs triangle counts")
		check(contains(m.upload, "mesh"), "follow-up " .. m.id .. " names its upload")
		eq(m.parts - m.to, m.saves, "follow-up " .. m.id .. " saves")
	end
	eq(saves, S3.mergeFollowupSaves, "follow-up saves sum")
	check(saves == 75 + 65 + 12 + 8 + 18, "follow-up saves 178")
	eq(S3.mergeScan.stockBoxMerges, 0, "stock box merges")
	eq(S3.mergeScan.invisibleAnchorsAbsorbed, 12, "invisible anchors absorbed")
end)

test("qcstationsv81 s3: phone model pinned (11 studs, eye 5.0, 390 pt, FOV 70, DPR 3, 16 / 12 pt, cap 0.70 em)", function()
	for k, v in pairs(Q.Phone) do
		near(S3.phone[k], v, 1e-9, "spec stage3.phone." .. k)
	end
	eq(S3.phone.standStuds, 11, "stand studs")
	eq(S3.phone.eyeAboveGround, 5, "eye height")
	eq(S3.phone.screenHeightPt, 390, "screen height pt")
	eq(S3.phone.verticalFovDeg, 70, "fov")
	eq(S3.phone.dpr, 3, "dpr")
	eq(S3.phone.primaryPt, 16, "primary threshold")
	eq(S3.phone.secondaryPt, 12, "secondary threshold")
	eq(S3.phone.capHeightPerEm, 0.70, "cap per em")
	eq(S3.phone.plateMarginStuds, 0.20, "plate margin")
	eq(S3.phone.textMarginStuds, 0.10, "text margin")
	-- the module maths agrees with the spec numbers
	near(Q.ptPerStud(Q.distToText(22.22, 16.22)), 390 / (2 * math.sqrt(11 * 11 + 1) * math.tan(math.rad(35))), 1e-6, "ptPerStud at 1 stud above eye level")
	near(Q.capPt("NEEDS 100 SPEED", 15.0, 2.0, true, 18.0), 17.6, 1.0, "capPt wrapped probe")
end)

test("qcstationsv81 s3: no GUI edit touches a Text word and every prop kind is supported", function()
	local allowed: { [string]: boolean } = { Size = true, Position = true, StudsOffset = true, StudsOffsetWorldSpace = true, TextColor3 = true, BackgroundColor3 = true, TextWrapped = true, Adornee = true, Parent = true }
	local kinds: { [string]: boolean } = { udim2 = true, vec3 = true, color3 = true, bool = true, adornee = true, parent = true }
	local nFront, nBack = 0, 0
	for _, ed in ipairs(S3.guiEdits) do
		check(type(ed.path) == "string" and ed.className ~= nil, "gui edit path/class")
		for prop, want in pairs(ed.props) do
			check(prop ~= "Text", "stage 3 must not edit Text: " .. ed.path)
			check(allowed[prop] == true, "unexpected GUI prop " .. prop .. " on " .. ed.path)
			check(kinds[want.kind] == true, "unexpected GUI prop kind " .. tostring(want.kind))
		end
		if ed.face == "Front" then
			nFront += 1
		elseif ed.face == "Back" then
			nBack += 1
		end
	end
	eq(nFront, nBack, "Front and Back GUI edits come in pairs")
	check(nFront == 32, "32 Front / 32 Back label edits")
	for _, e in ipairs(S3.partEdits) do
		check(e.pos ~= nil or e.size ~= nil or e.rgb ~= nil or e.material ~= nil, "part edit has no target: " .. e.path)
	end
	for _, r in ipairs(S3.removes) do
		check(r.absorbedBy ~= nil and Q.resolve(game, r.absorbedBy) ~= nil, "removed anchor names its plate: " .. r.path)
	end
	-- texts are locked: every legibility row names the same words before and after
	for _, r in ipairs(S3.legibility) do
		check(#r.text > 0, "legibility text empty: " .. r.id)
		check(r.okAfter == true and r.okBefore == false or r.okBefore == true, "legibility flags " .. r.id)
		if r.okBefore == false then
			check(r.before < r.need, "row below before: " .. r.id)
		end
		check(r.after >= r.need - 0.05, "row below after: " .. r.id)
		check(r.marginTextAfter >= 0.095, "text runs off its plate: " .. r.id)
		if r.kind == "billboard" then
			check(r.marginPlateAfter >= 0.195, "billboard runs off its plate: " .. r.id)
		end
	end
end)

-- ===== 2. anchors and failing-first legibility on the repo place =====
test("qcstationsv81 s3: every stage 3 anchor resolves exactly once in the repo place; removed anchors are gone when stage 3 is live", function()
	for _, e in ipairs(S3.partEdits) do
		local p = part(game, e.path)
		check(p ~= nil and p:IsA("BasePart"), "part anchor: " .. e.path)
	end
	for _, r in ipairs(S3.removes) do
		local p = Q.resolve(game, r.path)
		if state == "stage3" then
			check(p == nil, "removed anchor must be gone when stage 3 is live: " .. r.path)
			check(Q.resolve(game, r.absorbedBy) ~= nil, "removed anchor plate exists: " .. r.absorbedBy)
		else
			eq(p.Transparency, 1, "removed anchor must be invisible: " .. r.path)
			near(p.Size.X, 1, 1e-3, "anchor size x " .. r.path)
			near(p.Size.Y, 1, 1e-3, "anchor size y " .. r.path)
			near(p.Size.Z, 1, 1e-3, "anchor size z " .. r.path)
			check(p:GetAttribute("PropReplaced") == nil, "anchor carries no runtime guard attribute")
			check(#p:GetAttributes() == 0, "anchor carries no attributes")
		end
	end
	for _, ed in ipairs(S3.guiEdits) do
		local inst = Q.resolveGui(game, ed)
		check(inst ~= nil, "GUI anchor must resolve: " .. ed.path)
		eq(inst.ClassName, ed.className, "GUI anchor class " .. ed.path)
		if ed.text ~= nil then
			eq(inst.Text, ed.text, "locked text selector " .. ed.path)
		end
	end
end)

test("qcstationsv81 s3: failing-first - the 0.103.0 copy fails 21 of 64 phone lines; the applied check stays 27/0", function()
	eq(Q.stateOf(gReverted), "applied", "reverted copy state (0.103.0, stage 3 not applied)")
	local L = Q.legibility(gReverted, SPEC)
	eq(L.total, 64, "measured lines")
	eq(L.below, 21, "lines below threshold on the repo place")
	local byId: { [string]: any } = {}
	for _, r in ipairs(L.rows) do
		byId[r.id] = r
	end
	near(byId["gate2.speed"].cap, 5.8, 0.25, "gate 2 speed cap before")
	near(byId["gate1.speed"].cap, 7.9, 0.25, "gate 1 speed cap before")
	near(byId["altar.Sub"].cap, 5.4, 0.25, "altar sub cap before")
	near(byId["upgrade.Label"].cap, 7.7, 0.25, "upgrade label cap before")
	near(byId["helper.Footer"].cap, 8.4, 0.25, "helper footer cap before")
	near(byId["helper.Title"].cap, 10.0, 0.25, "helper title cap before")
	near(byId["spawn.SPAWN PLAZA"].cap, 15.0, 0.25, "spawn plaza cap before")
	check(byId["zone1.Title"].ok == true and byId["zone1.Title"].cap >= 26.0, "zone sign title already passes before")
	-- the 0.103.0 reverted copy still passes the applied check 27/0
	check(out.revertedCheck.code == 0, "reverted check failed: " .. out.revertedCheck.stdout)
	check(contains(out.revertedCheck.stdout, "PASS (27 passed, 0 failed, state=applied)"), "reverted check summary: " .. out.revertedCheck.stdout)
end)

-- ===== 3. apply on /tmp copy =====
test("qcstationsv81 s3: stage 3 apply = 147 changes (32 part edits, 103 GUI edits, 12 anchor removals), 1,987 -> 1,975 parts", function()
	if out.apply ~= nil then
		check(contains(out.apply.stdout, "changes      : 147 (32 stage 3 part edits, 103 stage 3 GUI edits, 12 anchor parts removed)"), "apply changes line: " .. out.apply.stdout)
		check(contains(out.apply.stdout, "workspace    : 1987 -> 1975 parts"), "apply workspace line: " .. out.apply.stdout)
		check(contains(out.apply.stdout, "GameConfig.Version stays 0.103.0"), "no version bump: " .. out.apply.stdout)
		check(contains(out.apply.stdout, "stage 3 rollback manifest 32 part snapshots, 103 GUI anchors, 12 removed anchors"), "manifest line: " .. out.apply.stdout)
	end
	eq(baseCount(gS3), 1975, "workspace parts after stage 3")
	eq(Q.stateOf(gS3), "stage3", "state after stage 3")
	local rs = gS3:GetService("ReplicatedStorage")
	eq(rs:GetAttribute(Q.Marker), "V81-QC-S", "stage 1 marker kept")
	eq(rs:GetAttribute(Q.MarkerS2), "V81-QC-S2", "stage 2 marker kept")
	eq(rs:GetAttribute(Q.MarkerS3), "V81-QC-S3", "stage 3 marker")
	-- diffs: everything at target once stage 3 is on
	eq(#Q.stage3PartDiff(gS3, SPEC).pending, 0, "stage 3 part pending")
	eq(#Q.stage3GuiDiff(gS3, SPEC).pending, 0, "stage 3 gui pending")
	eq(#Q.stage3GuiDiff(gS3, SPEC).missing, 0, "stage 3 gui missing")
	eq(#Q.stage3RemoveDiff(gS3, SPEC).pending, 0, "stage 3 remove pending")
	eq(#Q.stage1Diff(gS3, SPEC, { stage3 = true }).pending, 0, "stage 1 diff with stage 3 overlay")
	eq(#Q.stage2AddDiff(gS3, SPEC, { stage3 = true }).missing, 0, "stage 2 adds with stage 3 overlay")
	eq(#Q.stage1Diff(gS3, SPEC).pending, 2, "plain stage 1 diff sees the 2 stage 3 board edits (helper Board, beacon)")
	check(out.apply2.code == 0 and contains(out.apply2.stdout, "already applied (V81-QC-S3)"), "second stage 3 apply must be a no-op: " .. out.apply2.stdout)
end)

test("qcstationsv81 s3: stage 3 check passes 33/0 in state=stage3; legibility 64/64 (0 below, 21 on the reverted copy); locked words kept", function()
	check(out.checkS3.code == 0, "stage 3 check failed: " .. out.checkS3.stdout)
	check(contains(out.checkS3.stdout, "PASS (33 passed, 0 failed, state=stage3)"), "stage 3 check summary: " .. out.checkS3.stdout)
	check(contains(out.checkS3.stdout, "SUMMARY: state=stage3, workspace parts 1975, total 2868, proxies 2892 of 3000"), "stage 3 summary line")
	check(contains(out.checkS3.stdout, "phone legibility 64/64 text lines pass at 11 studs, eye 5.0 (0 below"), "legibility line")
	check(contains(out.checkS3.stdout, "rebuilt from the stage-3 rollback manifest has 21 of 64 lines below threshold (state=applied)"), "reverted-copy line")
	check(contains(out.checkS3.stdout, "locked words kept, 284 of 284 TextLabel/TextButton strings identical"), "locked words line")
	check(contains(out.checkS3.stdout, "32 Front / Back label pairs carry the same target values"), "front/back pairs line")
	check(contains(out.checkS3.stdout, "stage 3 rollback manifest"), "stage 3 manifest line")
	check(contains(out.checkS3.stdout, "12 of the 1921 baseline parts removed, exactly the 12 stage-3 anchors"), "removed anchors line")
	check(contains(out.checkS3.stdout, "contact invariants 308/308"), "contacts line")
	check(contains(out.checkS3.stdout, "only class change is Part +54 (Part 1920->1974)"), "class diff line")
	local L = Q.legibility(gS3, SPEC)
	eq(L.total, 64, "measured lines after")
	eq(L.below, 0, "lines below threshold after stage 3")
	local byId: { [string]: any } = {}
	for _, r in ipairs(L.rows) do
		byId[r.id] = r
	end
	near(byId["gate2.speed"].cap, 18.8, 0.25, "gate 2 speed cap after")
	near(byId["zone1.Title"].cap, 27.3, 0.25, "zone 1 title cap after")
	near(byId["altar.Sub"].cap, 13.3, 0.25, "altar sub cap after")
	near(byId["upgrade.Label"].cap, 22.1, 0.25, "upgrade label cap after")
	near(byId["spawn.SPAWN PLAZA"].cap, 16.5, 0.25, "spawn plaza cap after")
	near(byId["helper.Title"].cap, 17.1, 0.25, "helper title cap after")
	near(byId["helper.Row1.Price"].cap, 12.3, 0.25, "helper row price cap after")
	near(byId["helper.Footer"].cap, 14.4, 0.25, "helper footer cap after")
	check(byId["gate2.speed"].wrapped == true and #byId["gate2.speed"].lines == 1, "speed line fits on one line")
	check(byId["altar.Sub"].wrapped == true and #byId["altar.Sub"].lines == 2, "altar sub wraps to two lines")
	check(byId["upgrade.Label"].wrapped == true and #byId["upgrade.Label"].lines == 2, "upgrade label wraps to two lines")
	check(byId["helper.Footer"].wrapped == true and #byId["helper.Footer"].lines == 1, "helper footer fits one line in the wrapped box")
	-- no TextLabel / TextButton Text changed against the repo place
	local function texts(g: any): any
		local t: { [string]: number } = {}
		for _, d in ipairs(g:GetDescendants()) do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				t[d.Text] = (t[d.Text] or 0) + 1
			end
		end
		return t
	end
	local bt, at = texts(gReverted), texts(gS3)
	for k, v in pairs(bt) do
		eq(at[k], v, "locked text count [" .. k .. "]")
	end
	for k, v in pairs(at) do
		eq(bt[k], v, "locked text count [" .. k .. "]")
	end
	-- no new GUI, texture or script classes
	local function cls(g: any): any
		local t: { [string]: number } = {}
		for _, d in ipairs(g:GetDescendants()) do
			local k = if d:IsA("LuaSourceContainer") then "LuaSourceContainer" else d.ClassName
			t[k] = (t[k] or 0) + 1
		end
		return t
	end
	local bc, ac = cls(gReverted), cls(gS3)
	for k, v in pairs(bc) do
		if k ~= "Part" then
			eq(ac[k], v, "class count unchanged [" .. k .. "]")
		end
	end
	eq(bc.Part - ac.Part, 12, "Part class drops by 12 (the 12 removed anchors)")
end)

test("qcstationsv81 s3: geometry after apply - plates, billboards and anchors absorbed", function()
	-- gate 1
	local plate = part(gS3, GATE1 .. "QcS2_GateSpeedPlate")
	near(plate.Size.X, 17.6, 1e-3, "gate speed plate width")
	near(plate.Size.Y, 2.4, 1e-3, "gate speed plate height")
	near(plate.CFrame.Position.Y, 32.1, 1e-3, "gate speed plate centre y")
	check(Q.resolve(gS3, GATE1 .. "SpeedReqAnchor") == nil, "gate 1 SpeedReqAnchor removed")
	local bb = Q.resolve(gS3, GATE1 .. "QcS2_GateSpeedPlate.Label")
	check(bb ~= nil and bb:IsA("BillboardGui"), "gate speed billboard hangs off the plate")
	check(bb.Parent == plate and bb.Adornee == plate, "gate speed billboard parent and adornee = plate")
	near(bb.Size.X.Scale, 16.4, 1e-4, "gate speed billboard width")
	near(bb.Size.Y.Scale, 2.0, 1e-4, "gate speed billboard height")
	near(bb.StudsOffset.Z, 0.25, 1e-4, "gate speed billboard z offset")
	near(bb.StudsOffsetWorldSpace.Z, 0.25, 1e-4, "gate speed billboard world z offset")
	-- gate banner tags (Front and Back)
	for _, face in ipairs({ "Front", "Back" }) do
		local zt = Q.resolveGui(gS3, { path = GATE1 .. "Banner.WindowGui.Window.ZoneTag", className = "TextLabel", face = face })
		local nt = Q.resolveGui(gS3, { path = GATE1 .. "Banner.WindowGui.Window.NeedTag", className = "TextLabel", face = face })
		check(zt ~= nil and nt ~= nil, "gate 1 banner tags " .. face)
		near(zt.Position.X.Scale, 0.17, 1e-4, "banner ZoneTag x " .. face)
		near(zt.Size.X.Scale, 0.34, 1e-4, "banner ZoneTag width " .. face)
		near(nt.Position.X.Scale, 0.54, 1e-4, "banner NeedTag x " .. face)
		near(nt.Size.X.Scale, 0.43, 1e-4, "banner NeedTag width " .. face)
		near(zt.TextColor3.R * 255, 0, 1, "banner ZoneTag colour R")
		check(zt.Text == "ZONE 1 · NEWSSTAND ALLEY" and nt.Text == "OPEN TO ALL", "banner words locked")
	end
	-- zone sign 1
	local zp = part(gS3, WS .. "Zones.QcS2_ZoneSignPlate_1")
	near(zp.Size.X, 29.0, 1e-3, "zone plate width")
	near(zp.Size.Y, 11.2, 1e-3, "zone plate height")
	near(zp.CFrame.Position.Y, 24.2, 1e-3, "zone plate centre y")
	local zt = part(gS3, WS .. "Zones.QcS2_ZoneSignTopBar_1")
	near(zt.CFrame.Position.Y, 29.88, 1e-3, "zone top bar y")
	near(zt.Size.X, 29.0, 1e-3, "zone top bar width")
	check(Q.resolve(gS3, WS .. "Zones.ZoneLabel_p1") == nil, "zone 1 anchor removed")
	local zbb = Q.resolve(gS3, WS .. "Signs.Label_ZoneLabel_p1")
	check(zbb ~= nil and zbb:IsA("BillboardGui") and zbb.Adornee == zp, "zone billboard adornee = plate")
	near(zbb.Size.X.Scale, 28.0, 1e-4, "zone billboard width")
	near(zbb.Size.Y.Scale, 10.4, 1e-4, "zone billboard height")
	near(zbb.StudsOffset.Z, 0.30, 1e-4, "zone billboard z offset")
	local zww = zbb:FindFirstChild("Window")
	check(zww ~= nil, "zone Window")
	local zTitle = zww:FindFirstChild("Title")
	local zSub = zww:FindFirstChild("Sub")
	check(zTitle ~= nil and zSub ~= nil, "zone Title / Sub labels")
	near(zTitle.Position.Y.Scale, 0.27, 1e-4, "zone title y")
	near(zTitle.Size.Y.Scale, 0.48, 1e-4, "zone title height")
	near(zSub.Position.Y.Scale, 0.79, 1e-4, "zone sub y")
	near(zSub.Size.Y.Scale, 0.14, 1e-4, "zone sub height")
	-- altar sign
	local ap = part(gS3, ALTAR .. ".QcS2_AltarSignPlate")
	near(ap.Size.X, 11.2, 1e-3, "altar plate width")
	near(ap.Size.Y, 6.0, 1e-3, "altar plate height")
	near(ap.CFrame.Position.Y, 24.1, 1e-3, "altar plate y")
	near(ap.CFrame.Position.X, 72, 1e-3, "altar plate x")
	local aft = part(gS3, ALTAR .. ".QcS2_AltarSignFrameTop")
	near(aft.CFrame.Position.Y, 27.18, 1e-3, "altar frame top y")
	near(aft.Size.X, 11.2, 1e-3, "altar frame top width")
	local abb = Q.resolve(gS3, ALTAR .. ".AltarSignAnchor.AltarSign")
	check(abb ~= nil and abb:IsA("BillboardGui"), "altar billboard")
	near(abb.Size.X.Scale, 10.4, 1e-4, "altar billboard width")
	near(abb.Size.Y.Scale, 5.2, 1e-4, "altar billboard height")
	near(abb.StudsOffset.Y, 0.5, 1e-4, "altar billboard y offset")
	local awin = abb:FindFirstChild("Window")
	local asub = awin ~= nil and awin:FindFirstChild("Sub") or nil
	check(asub ~= nil and asub.TextWrapped == true, "altar sub wrapped")
	near(asub.Position.Y.Scale, 0.58, 1e-4, "altar sub y")
	-- upgrade board
	local ubb = Q.resolve(gS3, UPGRADE .. ".BoardSign.Label")
	check(ubb ~= nil and ubb:IsA("BillboardGui"), "upgrade billboard")
	near(ubb.Size.X.Scale, 5.6, 1e-4, "upgrade billboard width")
	near(ubb.Size.Y.Scale, 2.8, 1e-4, "upgrade billboard height")
	check(ubb.Adornee == part(gS3, UPGRADE .. ".BoardSign"), "upgrade billboard adornee unchanged")
	-- spawn header (Front and Back)
	local sh = part(gS3, SPAWN .. ".SpawnFrame_Header")
	near(sh.Size.Y, 2.6, 1e-3, "spawn header height")
	near(sh.CFrame.Position.Y, 24.46, 1e-3, "spawn header y")
	near(part(gS3, SPAWN .. ".QcS2_SpawnHeaderGlow").CFrame.Position.Y, 25.81, 1e-3, "spawn glow y")
	for _, gui in ipairs({ "V78SpanHeaderFront", "V78SpanHeaderBack" }) do
		local base = SPAWN .. ".SpawnFrame_Header." .. gui
		local b = Q.resolve(gS3, base .. ".Bar")
		local t1 = Q.resolveGui(gS3, { path = base .. ".Text", className = "TextLabel", text = "SAFE ZONE" })
		local t2 = Q.resolveGui(gS3, { path = base .. ".Text", className = "TextLabel", text = "SPAWN PLAZA" })
		check(b ~= nil and t1 ~= nil and t2 ~= nil, "spawn GUI " .. gui)
		near(b.BackgroundColor3.R * 255, 0, 1, "spawn bar R " .. gui)
		near(b.BackgroundColor3.G * 255, 212, 1, "spawn bar G " .. gui)
		near(b.BackgroundColor3.B * 255, 255, 1, "spawn bar B " .. gui)
		near(t1.TextColor3.G * 255, 212, 1, "SAFE ZONE colour " .. gui)
		near(t1.Position.Y.Scale, 0.08, 1e-4, "SAFE ZONE y " .. gui)
		near(t1.Size.Y.Scale, 0.42, 1e-4, "SAFE ZONE height " .. gui)
		near(t2.Position.Y.Scale, 0.53, 1e-4, "SPAWN PLAZA y " .. gui)
		near(t2.Size.Y.Scale, 0.40, 1e-4, "SPAWN PLAZA height " .. gui)
	end
	-- helper stand
	local hb = part(gS3, HELPER .. ".Board")
	near(hb.Size.X, 12.6, 1e-3, "helper board width")
	near(hb.Size.Y, 5.4, 1e-3, "helper board height")
	near(hb.CFrame.Position.Y, 21.51, 1e-3, "helper board y")
	local hk = part(gS3, STATIONS .. ".HelperBeacon.HelperBeacon")
	near(hk.Size.X, 12.6, 1e-3, "beacon width")
	near(hk.CFrame.Position.Y - hk.Size.Y / 2, 24.21, 1e-3, "beacon bottom on board top")
	local roof = part(gS3, HELPER .. ".QcS2_StandRoof")
	near(roof.Size.X, 13.4, 1e-3, "roof width")
	near(roof.CFrame.Position.Y - roof.Size.Y / 2, 24.91, 1e-3, "roof bottom on beacon top")
	local postL = part(gS3, HELPER .. ".QcS2_StandPostL")
	near(postL.CFrame.Position.Y - postL.Size.Y / 2, 16.16, 1e-3, "post L on plaza")
	near(postL.CFrame.Position.Y + postL.Size.Y / 2, 24.91, 1e-3, "post L reaches roof")
	local frameL = part(gS3, HELPER .. ".QcS2_StandFrameL")
	near(frameL.CFrame.Position.X, 35.60, 1e-3, "frame L x")
	near(frameL.CFrame.Position.Y - frameL.Size.Y / 2, 16.16, 1e-3, "frame L leg on ground")
	near(part(gS3, HELPER .. ".QcS2_StandFrameTop").Size.X, 12.98, 1e-3, "frame top width")
	for _, face in ipairs({ "Front", "Back" }) do
		local wg = Q.resolveGui(gS3, { path = HELPER .. ".Board.WindowGui", className = "SurfaceGui", face = face })
		check(wg ~= nil, "helper WindowGui " .. face)
		local bd = wg:FindFirstChild("Backdrop")
		check(bd ~= nil, "helper Backdrop " .. face)
		local title = bd:FindFirstChild("Title")
		local footer = bd:FindFirstChild("Footer")
		near(title.Position.Y.Scale, 0.03, 1e-4, "helper title y " .. face)
		near(title.Size.Y.Scale, 0.19, 1e-4, "helper title height " .. face)
		check(footer.TextWrapped == true, "helper footer wrapped " .. face)
		near(footer.Position.Y.Scale, 0.70, 1e-4, "helper footer y " .. face)
		near(footer.Size.Y.Scale, 0.275, 1e-4, "helper footer height " .. face)
		local row1 = bd:FindFirstChild("Row1")
		check(row1 ~= nil, "helper Row1 " .. face)
		local nm, pr, inc = row1:FindFirstChild("Name"), row1:FindFirstChild("Price"), row1:FindFirstChild("Income")
		check(nm ~= nil and pr ~= nil and inc ~= nil, "helper Row1 cells " .. face)
		near(row1.Position.Y.Scale, 0.235, 1e-4, "helper Row1 y " .. face)
		near(row1.Size.X.Scale, 0.94, 1e-4, "helper Row1 width " .. face)
		near(row1.Size.Y.Scale, 0.14, 1e-4, "helper Row1 height " .. face)
		near(nm.Position.X.Scale, 0.01, 1e-4, "helper Name x " .. face)
		near(nm.Size.X.Scale, 0.33, 1e-4, "helper Name width " .. face)
		near(pr.Position.X.Scale, 0.35, 1e-4, "helper Price x " .. face)
		near(pr.Size.X.Scale, 0.33, 1e-4, "helper Price width " .. face)
		near(inc.Position.X.Scale, 0.70, 1e-4, "helper Income x " .. face)
		near(inc.Size.X.Scale, 0.26, 1e-4, "helper Income width " .. face)
	end
end)

-- ===== 4. failing-first on a tampered stage 3 copy =====
test("qcstationsv81 s3: stage 3 check fails when a stage 3 edit is undone (legibility and counts go red)", function()
	local TAMPER = TMP .. "/tamper.rbxl"
	local g = roblox.deserializePlace(fs.readFile(S3PLACE))
	part(g, HELPER .. ".Board").Size = roblox.Vector3.new(7.4, 4.2, 0.4)
	local bb = Q.resolve(g, GATE2 .. "QcS2_GateSpeedPlate.Label")
	Q.writeGuiProp(g, bb, "Size", { kind = "udim2", x = { 10, 0 }, y = { 2, 0 } })
	fs.writeFile(TAMPER, roblox.serializePlace(g))
	local res = runLune({ "run", CHECK, "--place", TAMPER, "--report", TMP .. "/tamper_report.txt", "--rollback-stage3-file", TMP .. "/rb_stage3.json" })
	check(res.code ~= 0, "tampered stage 3 copy must fail the check")
	check(contains(res.stdout, "FAIL"), "check prints FAIL lines")
	check(contains(res.stdout, "phone legibility") and contains(res.stdout, "FAIL  state=stage3: phone legibility"), "legibility check fails on the tampered copy")
	local L = Q.legibility(g, SPEC)
	check(L.below > 0, "tampered copy has lines below threshold again")
end)

-- ===== 5. rollback =====
test("qcstationsv81 s3: rollback restores 1,987 parts, state applied, 21 below and the 27/0 check; rollback is idempotent", function()
	local res = runLune({ "run", APPLY, "--place", S3PLACE, "--rollback", TMP .. "/rb_stage3.json", "--apply" })
	check(res.code == 0, "stage 3 rollback failed: " .. res.stdout .. res.stderr)
	check(contains(res.stdout, "V81-QC-S3 ROLLBACK"), "rollback header: " .. res.stdout)
	check(contains(res.stdout, "recreated 12 anchors, restored 103 GUI anchors; workspace parts now 1987"), "rollback summary: " .. res.stdout)
	local g = roblox.deserializePlace(fs.readFile(S3PLACE))
	eq(baseCount(g), 1987, "workspace parts restored")
	eq(Q.stateOf(g), "applied", "state after stage 3 rollback")
	eq(g:GetService("ReplicatedStorage"):GetAttribute(Q.MarkerS3), nil, "stage 3 marker cleared")
	eq(g:GetService("ReplicatedStorage"):GetAttribute(Q.MarkerS2), "V81-QC-S2", "stage 2 marker kept")
	eq(Q.legibility(g, SPEC).below, 21, "restored copy is back to 21 lines below threshold")
	eq(#Q.stage3PartDiff(g, SPEC).pending, 32, "stage 3 part edits pending again")
	eq(#Q.stage3GuiDiff(g, SPEC).pending, 103, "stage 3 GUI edits pending again")
	eq(#Q.stage3RemoveDiff(g, SPEC).pending, 12, "stage 3 anchor removals pending again")
	eq(#Q.stage1Diff(g, SPEC).pending, 0, "plain stage 1 diff clean after rollback")
	eq(#Q.stage2AddDiff(g, SPEC).missing, 0, "plain stage 2 adds clean after rollback")
	local rc = runLune({ "run", CHECK, "--place", S3PLACE, "--report", TMP .. "/after_rollback.txt" })
	check(rc.code == 0 and contains(rc.stdout, "PASS (27 passed, 0 failed, state=applied)"), "check after rollback: " .. rc.stdout)
	local rb2 = runLune({ "run", APPLY, "--place", S3PLACE, "--rollback", TMP .. "/rb_stage3.json", "--apply" })
	check(rb2.code == 0 and contains(rb2.stdout, "stage 3 is not applied (state=applied)"), "second rollback is a no-op: " .. rb2.stdout)
	-- old stage 1+2 manifest works again now that stage 3 is gone
	process.exec("cp", { S3PLACE, TMP .. "/old_rb.rbxl" })
	local oldRes = runLune({ "run", APPLY, "--place", TMP .. "/old_rb.rbxl", "--rollback", ROLLBACK_MANIFEST, "--apply" })
	check(oldRes.code == 0 and contains(oldRes.stdout, "V81-QC-S2 ROLLBACK"), "old manifest rollback: " .. oldRes.stdout)
	eq(baseCount(roblox.deserializePlace(fs.readFile(TMP .. "/old_rb.rbxl"))), 1921, "stage 1+2 rollback back to 1,921 parts")
end)

test("qcstationsv81 s3: manifest refused: stage 1+2 rollback is refused while stage 3 is applied; stage 3 needs stages 1+2", function()
	local T = TMP .. "/refuse.rbxl"
	process.exec("cp", { PLACE, T })
	if packOn then
		out.prePackRefuse = runLune({ "run", PACK_APPLY, "--place", T, "--rollback", PACK_ROLLBACK, "--apply" })
		check(out.prePackRefuse.code == 0, "pack pre-rollback (refuse copy) failed: " .. out.prePackRefuse.stdout .. out.prePackRefuse.stderr)
	end
	if state ~= "stage3" then
		local ap = runLune({ "run", APPLY, "--place", T, "--stage", "3", "--apply", "--rollback-out", TMP .. "/rb_refuse.json" })
		check(ap.code == 0, "stage 3 apply on refuse copy: " .. ap.stdout .. ap.stderr)
	end
	local old = runLune({ "run", APPLY, "--place", T, "--rollback", ROLLBACK_MANIFEST, "--apply" })
	check(old.code ~= 0 and contains(old.stderr, "stage 3 is applied"), "old rollback must be refused while stage 3 is applied: " .. old.stdout .. old.stderr)
	local P = TMP .. "/pending.rbxl"
	process.exec("cp", { PLACE, P })
	if packOn then
		out.prePackPending = runLune({ "run", PACK_APPLY, "--place", P, "--rollback", PACK_ROLLBACK, "--apply" })
		check(out.prePackPending.code == 0, "pack pre-rollback (pending copy) failed: " .. out.prePackPending.stdout .. out.prePackPending.stderr)
	end
	local rb = runLune({ "run", APPLY, "--place", P, "--rollback", ROLLBACK3, "--apply" })
	local rb2 = runLune({ "run", APPLY, "--place", P, "--rollback", ROLLBACK_MANIFEST, "--apply" })
	local pend = runLune({ "run", APPLY, "--place", P, "--stage", "3" })
	check(pend.code ~= 0 and contains(pend.stderr, "stage 3 needs stages 1 + 2 applied first"), "stage 3 on a pending place must be refused: " .. pend.stdout .. pend.stderr)
	check(rb.code == 0 and rb2.code == 0, "fixture rollback chain: " .. rb.stdout .. rb2.stdout)
	eq(baseCount(roblox.deserializePlace(fs.readFile(P))), 1921, "pending fixture at 1,921 parts")
end)

-- ===== 6. committed files =====
test("qcstationsv81 s3: committed stage 3 rollback manifest has 32 parts, 103 GUI anchors, 12 removed anchors, 0 adds, 0 scripts", function()
	local rb = serde.decode("json", fs.readFile(ROLLBACK3))
	eq(rb.version, "V81-QC-S3", "manifest version")
	eq(rb.marker, "QcStationsV81S3", "manifest marker")
	eq(#(rb.parts or {}), 32, "manifest part snapshots")
	eq(#(rb.guis or {}), 103, "manifest GUI anchors")
	eq(#(rb.removed or {}), 12, "manifest removed anchors")
	eq(#(rb.removes or {}), 12, "manifest removes list")
	eq(#(rb.adds or {}), 0, "manifest adds")
	eq(#(rb.scripts or {}), 0, "manifest scripts")
	eq(rb.gameConfigVersionAtApply, "0.103.0", "manifest GameConfig version")
	for _, rec in ipairs(rb.parts) do
		check(part(game, rec.path) ~= nil, "manifest part anchor: " .. rec.path)
	end
	for _, rec in ipairs(rb.guis) do
		local inst = Q.resolveGui(game, { path = rec.path, altPath = rec.altPath, className = rec.className, face = rec.face, text = rec.text })
		check(inst ~= nil, "manifest GUI anchor must resolve in the repo place: " .. rec.path)
		check(next(rec.props) ~= nil, "manifest GUI anchor has props: " .. rec.path)
	end
	for _, rec in ipairs(rb.removed) do
		local p = Q.resolve(game, rec.path)
		if state == "stage3" then
			check(p == nil, "manifest removed anchor is gone in the live stage3 place: " .. rec.path)
			check(Q.resolve(game, rec.parent or "") ~= nil, "manifest removed anchor parent exists: " .. rec.path)
		else
			eq(p.Transparency, 1, "manifest removed anchor invisible: " .. rec.path)
			near(p.Size.X, 1, 1e-3, "manifest removed anchor size: " .. rec.path)
		end
	end
end)

test("qcstationsv81 s3: renders exist in promo/qcstations_v81/stage3 (8 views before + after, contact sheet, README)", function()
	check(exists(PROMO), "missing " .. PROMO)
	local views = { "gate1_speed", "gate2_speed", "zone1_sign", "zone2_sign", "altar_sign", "upgrade_board", "spawn_sign", "helper_stand" }
	for _, v in ipairs(views) do
		for _, tag in ipairs({ "before", "after" }) do
			check(exists(PROMO .. "/" .. v .. "_" .. tag .. ".png"), "missing render " .. v .. "_" .. tag .. ".png")
		end
	end
	check(exists(PROMO .. "/contact_sheet.png"), "missing contact_sheet.png")
	check(exists(PROMO .. "/README.md"), "missing stage 3 README.md")
	local readme = fs.readFile(PROMO .. "/README.md")
	check(contains(readme, "## Camera (phone, 11 studs)"), "README camera note")
	check(contains(readme, "SOFTWARE") or contains(readme, "Software render only"), "README software render note")
	check(contains(readme, "| gate1.speed |") and contains(readme, "| helper.Footer |"), "README phone table")
	check(exists(QCDIR .. "/render_report_stage3.json"), "missing render_report_stage3.json")
	local rep = serde.decode("json", fs.readFile(QCDIR .. "/render_report_stage3.json"))
	eq(#rep.views, 8, "render report views")
	for _, v in ipairs(rep.views) do
		check(v.before.below12 >= v.after.below12, "render metrics move the right way for " .. v.key)
		check(v.after.below12 == 0, "no text line under 12 pt after stage 3 on " .. v.key)
	end
	-- scene exports and stage 3 builder inputs are committed
	check(exists(QCDIR .. "/stage3_scene_before.json") and exists(QCDIR .. "/stage3_scene_after.json"), "scene exports")
	check(exists(QCDIR .. "/audit_v81_s3.json"), "stage 3 audit dump")
	check(exists(QCDIR .. "/stage3_v81.py") and exists(QCDIR .. "/export_stage3_scene.luau") and exists(QCDIR .. "/render_stage3_v81.py"), "stage 3 builder / exporter / renderer")
	check(exists(QCDIR .. "/check_report_stage3.txt"), "stage 3 check report")
	local rpt = fs.readFile(QCDIR .. "/check_report_stage3.txt")
	check(contains(rpt, "PASS (33 passed, 0 failed, state=stage3)"), "stage 3 report summary")
end)

test("qcstationsv81 s3: docs/QC_STATIONS_V81.md has the stage 3 section and verify.mjs registers this test file", function()
	check(exists(DOC), "missing " .. DOC)
	local doc = fs.readFile(DOC)
	for _, needle in ipairs({ "Stage 3", "V81-QC-S3", "--stage 3", "rollback_stage3_qcstationsv81.json", "1,975", "2,868", "2,892", "11 studs", "64", "phone", "promo/qcstations_v81/stage3", "M1", "384 tris" }) do
		check(contains(doc, needle), "doc missing needle: " .. needle)
	end
	local vm = fs.readFile(VERIFY)
	local a = string.find(vm, 'join("tests", "qcstationsv81_s2_tests.luau")', 1, true)
	local b = string.find(vm, 'join("tests", "qcstationsv81_s3_tests.luau")', 1, true)
	check(a ~= nil and b ~= nil and b > a, "verify.mjs must register qcstationsv81_s3_tests.luau after qcstationsv81_s2_tests.luau")
end)

print("")
print(string.format("qcstationsv81 stage 3 tests: %d passed, %d failed", passed, failed))
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
process.exit(0)
