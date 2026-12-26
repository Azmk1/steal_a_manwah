--!strict
-- qcpickupv81_tests.luau: QC Pickup V81 (design and tooling only) — carried pack model, pickup
-- feel and plot hatch pad hookup. Failing-first tests: the shared module, spec, audit, apply, check,
-- rollback manifest, docs and renders must exist and agree with the 0.105.0 place. Place1.rbxl in
-- the repo is never written; every apply / check / rollback cycle runs on /tmp copies.
-- Run from devtools/: lune run tests/qcpickupv81_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Qc = require("../qcpickupv81/QcPickupV81")
local PackCarry = require("../qcpickupv81/PackCarryV81")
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
local QCDIR = pick("qcpickupv81", "devtools/qcpickupv81")
local PROMO = pick("../promo/qcpickupv81", "promo/qcpickupv81")
local DOC_PATH = pick("../docs/QC_PICKUP_V81.md", "docs/QC_PICKUP_V81.md")
local VERIFY_PATH = pick("verify.mjs", "devtools/verify.mjs")
local APPLY = QCDIR .. "/apply_qcpickupv81.luau"
local CHECK = QCDIR .. "/check_qcpickupv81.luau"
local REPORT = QCDIR .. "/check_report.txt"
local SPEC_PATH = QCDIR .. "/qcpickup_v81.json"
local ROLLBACK_MANIFEST = QCDIR .. "/rollback_qcpickupv81.json"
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
local function count(hay: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local a, b = string.find(hay, needle, pos, true)
		if a == nil then
			break
		end
		n += 1
		pos = b + 1
	end
	return n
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

local game = roblox.deserializePlace(fs.readFile(PLACE))
local repoState = Qc.stateOf(game)

-- ===== /tmp fixture: the real apply / check scripts on copies =====
local tmpRes = process.exec("mktemp", { "-d", "/tmp/qcpk81_test.XXXXXX" })
check(tmpRes.ok, "mktemp failed")
local TMP = trim(tmpRes.stdout)
local WORK = TMP .. "/place.rbxl"
local WORK_SPLIT = TMP .. "/place_split.rbxl"
-- When the repo place already carries the pass (0.106.0), rebuild the pre-pass 0.105.0 state in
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
	for path, src in pairs(rb.scripts or {}) do
		if not Qc.restoreScript(pendingGame, { path = path, source = src }) then
			error("pending fixture: restoreScript failed for " .. tostring(path))
		end
	end
	for _, path in ipairs(rb.adds or {}) do
		Qc.removeAdd(pendingGame, path)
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
out.pendingCheck = runLune({ "run", CHECK, "--place", WORK, "--baseline", PENDING_PLACE, "--report", TMP .. "/pending_report.txt" })
local sha0 = sha256(WORK)
out.dry = runLune({ "run", APPLY, "--place", WORK })
local shaDry = sha256(WORK)
out.apply = runLune({ "run", APPLY, "--place", WORK, "--apply", "--rollback-out", TMP .. "/rb.json" })
local sha1 = sha256(WORK)
out.appliedCheck = runLune({ "run", CHECK, "--place", WORK, "--baseline", PENDING_PLACE, "--report", TMP .. "/applied_report.txt" })
out.second = runLune({ "run", APPLY, "--place", WORK, "--apply" })
local sha2 = sha256(WORK)
-- tamper: delete one added script, the applied check must fail
local tamper = roblox.deserializePlace(fs.readFile(WORK))
local addedModule = find(tamper, "ReplicatedStorage.PackCarryV81")
check(addedModule ~= nil, "tamper fixture: PackCarryV81 module missing after apply")
addedModule:Destroy()
fs.writeFile(TMP .. "/tampered.rbxl", roblox.serializePlace(tamper))
out.tampered = runLune({ "run", CHECK, "--place", TMP .. "/tampered.rbxl", "--baseline", PENDING_PLACE, "--report", TMP .. "/tampered_report.txt" })
out.rollback = runLune({ "run", APPLY, "--place", WORK, "--rollback", TMP .. "/rb.json", "--apply" })
local shaRb = sha256(WORK)
out.afterRollback = runLune({ "run", CHECK, "--place", WORK, "--baseline", PENDING_PLACE, "--report", TMP .. "/after_rollback_report.txt" })
local rolled = roblox.deserializePlace(fs.readFile(WORK))

-- split path: stage 1, then 2, then 3
out.s1 = runLune({ "run", APPLY, "--place", WORK_SPLIT, "--stage", "1", "--apply", "--rollback-out", TMP .. "/rb_split.json" })
out.s1check = runLune({ "run", CHECK, "--place", WORK_SPLIT, "--baseline", PENDING_PLACE, "--report", TMP .. "/s1_report.txt" })
out.s2 = runLune({ "run", APPLY, "--place", WORK_SPLIT, "--stage", "2", "--apply", "--rollback-out", TMP .. "/rb_split.json" })
out.s2check = runLune({ "run", CHECK, "--place", WORK_SPLIT, "--baseline", PENDING_PLACE, "--report", TMP .. "/s2_report.txt" })
out.s3 = runLune({ "run", APPLY, "--place", WORK_SPLIT, "--stage", "3", "--apply", "--rollback-out", TMP .. "/rb_split.json" })
out.s3check = runLune({ "run", CHECK, "--place", WORK_SPLIT, "--baseline", PENDING_PLACE, "--report", TMP .. "/s3_report.txt" })

-- ===== 1. spec, audit and files =====
test("qcpickupv81: spec stage counts, defect table (D13, D14, D15) and budget projection", function()
	eq(#SPEC.stage1.scripts, 13, "stage 1 script edits")
	eq(#SPEC.stage1.adds, 2, "stage 1 added scripts")
	eq(#SPEC.stage2.scripts, 2, "stage 2 script edits")
	eq(#SPEC.stage2.adds or {}, 0, "stage 2 added scripts")
	eq(#SPEC.stage3.scripts, 1, "stage 3 script edits")
	eq(#SPEC.stage3.adds, 1, "stage 3 added scripts")
	eq(#SPEC.defects, 3, "defects")
	local ids = {}
	for _, d in ipairs(SPEC.defects) do
		ids[d.id] = d.stage
	end
	eq(ids.D13, 2, "D13 stage")
	eq(ids.D14, 1, "D14 stage")
	eq(ids.D15, 3, "D15 stage")
	eq(SPEC.liveVersion, "0.105.0", "live version")
	eq(SPEC.passVersion, "0.0.0", "pass version label")
	eq(SPEC.budget.before.workspaceParts, 1972, "before ws parts")
	eq(SPEC.budget.before.totalParts, 2865, "before total parts")
	eq(SPEC.budget.before.drawCallProxies, 2888, "before proxies")
	eq(SPEC.budget.after.workspaceParts, 1972, "after ws parts")
	eq(SPEC.budget.after.totalParts, 2868, "after total parts")
	eq(SPEC.budget.after.drawCallProxies, 2892, "after peak proxies")
	eq(SPEC.budget.carriedPackParts, 3, "carried pack parts")
	eq(SPEC.budget.pickupParts, 1, "pickup parts")
	eq(SPEC.budget.newScripts, 3, "new scripts")
	eq(SPEC.rules.gameplayNumbersFrozen.hatchSeconds, 30, "hatch frozen")
	eq(SPEC.rules.gameplayNumbersFrozen.pullSeconds, 2.5, "pull frozen")
	eq(SPEC.rules.gameplayNumbersFrozen.restockSeconds, 5, "restock frozen")
	eq(SPEC.rules.gameplayNumbersFrozen.reachDistance, 30, "reach frozen")
	check(SPEC.budget.after.drawCallProxies <= SPEC.budget.cap, "proxies over cap")
end)

test("qcpickupv81: audit records the live 0.105.0 place facts (packup, carry, feedback, hatch pad)", function()
	local audit = serde.decode("json", fs.readFile(AUDIT_PATH))
	eq(audit.gameConfigVersion, "0.105.0", "audit version")
	eq(audit.workspaceParts, 1972, "audit ws parts")
	eq(audit.partsTotal, 2865, "audit total parts")
	eq(audit.drawCallProxies, 2888, "audit proxies")
	eq(audit.assetIdCount, 133, "audit asset ids")
	eq(#audit.pedestals, 6, "audit pedestals")
	eq(#audit.plots, 5, "audit plots")
	for _, p in ipairs(audit.pedestals) do
		eq(p.packVisual.rgb[1], 215, "podium pack body red zone " .. tostring(p.zone))
		eq(p.packVisual.rgb[2], 215, "podium pack body green zone " .. tostring(p.zone))
		eq(p.packVisual.rgb[3], 222, "podium pack body blue zone " .. tostring(p.zone))
	end
	for _, pl in ipairs(audit.plots) do
		eq(pl.ringCount, 16, "hatch pad rings plot " .. tostring(pl.plot))
		check(math.abs(pl.core.diameter - 9.6) < 0.05, "hatch pad core diameter plot " .. tostring(pl.plot))
		check(math.abs(pl.core.top - 16.70) < 0.02, "hatch pad core top plot " .. tostring(pl.plot))
	end
	eq(audit.script.carryingWrites, 5, "CarryingPackId writes")
	eq(audit.script.carryingReads, 8, "CarryingPackId reads")
	eq(audit.script.clientCarryRefs, 0, "client scripts read 0 times before the pass")
	eq(audit.script.takePackAudioCalls, 0, "takePack audio calls")
	eq(audit.script.takePackVfxCalls, 0, "takePack vfx calls")
	eq(audit.script.hatchPadRefs, 0, "hatch pad script refs")
	eq(audit.script.restockSeconds, 5, "restock seconds")
	eq(audit.script.reachDistance, 30, "reach distance")
	check(audit.script.prompt.actionText == "Take Pack", "prompt action text")
	eq(audit.audio.whoosh, "rbxassetid://114293279859922", "reused whoosh id")
	eq(audit.vfx.hatch_land_ring_v81, "rbxassetid://120891337225639", "reused ripple ring id")
end)

test("qcpickupv81: delivered files exist (module, clients, apply, check, build, report, manifest, doc, renders)", function()
	for _, p in ipairs({
		QCDIR .. "/PackCarryV81.luau",
		QCDIR .. "/PackCarryClient.luau",
		QCDIR .. "/HatchPadClient.luau",
		QCDIR .. "/QcPickupV81.luau",
		QCDIR .. "/audit_qcpickupv81.luau",
		QCDIR .. "/build_qcpickupv81.py",
		APPLY,
		CHECK,
		REPORT,
		QCDIR .. "/check_report_applied.txt",
		ROLLBACK_MANIFEST,
		AUDIT_PATH,
		SPEC_PATH,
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
	for _, name in ipairs({ "carry_r15_8_before", "carry_r15_8_after", "pickup_effect_before", "pickup_effect_after", "hatch_pad_before", "hatch_pad_idle", "hatch_pad_ready", "hatch_pad_hatching" }) do
		check(exists(PROMO .. "/" .. name .. ".png"), "missing render frame: " .. name)
	end
	local ver = fs.readFile(VERIFY_PATH)
	check(contains(ver, 'join("tests", "qcpickupv81_tests.luau")'), "qcpickupv81_tests.luau not registered in verify.mjs")
end)

test("qcpickupv81: rollback manifest commits the applied state (GameServer source + 3 added scripts)", function()
	local rb = serde.decode("json", fs.readFile(ROLLBACK_MANIFEST))
	eq(rb.version, Qc.MarkerS3Value, "manifest version")
	local n = 0
	for _ in pairs(rb.scripts or {}) do
		n += 1
	end
	eq(n, 1, "script snapshots")
	check(rb.scripts["ServerScriptService.GameServer"] ~= nil, "GameServer source snapshot missing")
	check(contains(rb.scripts["ServerScriptService.GameServer"], 'player:SetAttribute("CarryingPackId", packId)'), "snapshot is not the pre-pass source")
	check(not contains(rb.scripts["ServerScriptService.GameServer"], "PackCarry"), "snapshot already contains pass code")
	eq(#rb.adds, 3, "added script paths")
	local set = {}
	for _, p in ipairs(rb.adds) do
		set[p] = true
	end
	check(set["ReplicatedStorage.PackCarryV81"] == true, "PackCarryV81 add path")
	check(set["StarterPlayer.StarterPlayerScripts.PackCarryClient"] == true, "PackCarryClient add path")
	check(set["StarterPlayer.StarterPlayerScripts.HatchPadClient"] == true, "HatchPadClient add path")
end)

-- ===== 2. shared module: carry state, model spec, pickup cue, pad state =====
local function fakePlayer()
	local p: any = { attrs = {} }
	function p:GetAttribute(name: string): any
		return self.attrs[name]
	end
	function p:SetAttribute(name: string, value: any): ()
		self.attrs[name] = value
	end
	return p
end

test("qcpickupv81: shared module carry state enforces one pack at a time and reads the id", function()
	local p = fakePlayer()
	eq(PackCarry.getCarriedPack(p), nil, "empty start")
	eq(PackCarry.hasPack(p), false, "no pack")
	eq(PackCarry.setCarriedPack(p, "p1"), true, "take p1")
	eq(PackCarry.getCarriedPack(p), "p1", "id read back")
	eq(PackCarry.hasPack(p), true, "has pack")
	eq(PackCarry.setCarriedPack(p, "p2"), false, "second pack refused")
	eq(PackCarry.getCarriedPack(p), "p1", "first pack kept")
	eq(PackCarry.setCarriedPack(p, ""), false, "empty id refused")
	eq(PackCarry.setCarriedPack(p, nil), true, "drop")
	eq(PackCarry.getCarriedPack(p), nil, "cleared")
	eq(PackCarry.Attribute, "CarryingPackId", "shared attribute name")
end)

test("qcpickupv81: carried pack model is 3 stock parts, R15-sized, podium pack colours only", function()
	local m = PackCarry.Model
	eq(m.host, "UpperTorso", "R15 host part")
	eq(#m.parts, 3, "part count")
	local podium = { 215, 215, 222 }
	local body = m.parts[1]
	eq(body.name, "PackBody", "body part")
	for i = 1, 3 do
		eq(body.rgb[i], podium[i], "podium pack colour " .. tostring(i))
	end
	eq(m.parts[2].rgb[1], 10, "band navy2 red")
	eq(m.parts[2].rgb[2], 25, "band navy2 green")
	eq(m.parts[2].rgb[3], 50, "band navy2 blue")
	eq(m.parts[3].rgb[1], 0, "glow cyan red")
	eq(m.parts[3].rgb[2], 212, "glow cyan green")
	eq(m.parts[3].rgb[3], 255, "glow cyan blue")
	local r15 = PackCarry.R15
	eq(r15.heightStuds, 5.4572, "R15 height")
	eq(r15.bodyTris, 192, "R15 body tris")
	check(m.heightStuds > 0.35 * r15.heightStuds and m.heightStuds < 0.65 * r15.heightStuds, "pack height against R15")
	check(m.widthStuds <= 2.4 and m.heightStuds <= 3.0 and m.depthStuds <= 1.0, "pack stays compact on the back")
	local backZ = r15.upperTorsoSize[3] / 2 + m.depthStuds / 2
	check(math.abs(body.offset[3] - backZ) < 0.06, "pack body sits on the R15 torso back")
	for _, def in ipairs(m.parts) do
		eq(#def.size, 3, def.name .. " size")
		eq(#def.offset, 3, def.name .. " offset")
		eq(#def.rgb, 3, def.name .. " rgb")
		check(def.material == "SmoothPlastic" or def.material == "Neon", def.name .. " material")
	end
end)

test("qcpickupv81: pickup cue reuses the existing whoosh sound and hatch_land_ring_v81 effect", function()
	local p = PackCarry.Pickup
	eq(p.soundCue, "whoosh", "sound cue name")
	eq(p.effect, "hatch_land_ring_v81", "effect id")
	eq(p.partCost, 1, "one part")
	eq(p.particleCost, 0, "zero particles (beam)")
	check(p.partCost <= 3, "pickup part budget")
	check(p.particleCost <= 60, "pickup particle budget")
	check(math.abs(p.offset[2] - 1.02) < 0.001, "ring height at the pack")
	eq(p.newIds, 0, "new asset ids")
	eq(p.uploads, 0, "uploads")
end)

test("qcpickupv81: hatch pad state machine and plot palette look (not zone accents)", function()
	eq(PackCarry.padState(false, false, false), "idle", "idle")
	eq(PackCarry.padState(true, true, false), "ready", "ready")
	eq(PackCarry.padState(true, true, true), "hatching", "hatching beats ready")
	eq(PackCarry.padState(false, false, true), "hatching", "hatching alone")
	eq(PackCarry.padState(true, false, false), "idle", "standing without a pack is idle")
	local idle = PackCarry.padLook("idle")
	local ready = PackCarry.padLook("ready")
	local hatching = PackCarry.padLook("hatching")
	eq(idle.coreRgb[1], 5, "idle core navy1 r")
	eq(idle.coreRgb[2], 20, "idle core navy1 g")
	eq(idle.coreRgb[3], 40, "idle core navy1 b")
	eq(ready.coreRgb[1], 0, "ready core cyan r")
	eq(ready.coreRgb[2], 212, "ready core cyan g")
	eq(ready.coreRgb[3], 255, "ready core cyan b")
	eq(hatching.ringRgb[1], 30, "hatching ring blue r")
	eq(hatching.ringRgb[2], 144, "hatching ring blue g")
	eq(hatching.ringRgb[3], 255, "hatching ring blue b")
	local accents = { [1] = true, [140] = true, [168] = true, [255] = false, [247] = false }
	local seen = {}
	for _, state in ipairs(PackCarry.Pad.states) do
		local look = PackCarry.padLook(state)
		for _, rgb in ipairs({ look.coreRgb, look.ringRgb }) do
			check(rgb[1] == 5 or rgb[1] == 10 or rgb[1] == 20 or rgb[1] == 0 or rgb[1] == 30, state .. " uses the plot palette")
			seen[rgb[1] .. "," .. rgb[2] .. "," .. rgb[3]] = true
		end
	end
	eq(seen["140,255,210"], nil, "no mint zone accent")
	eq(seen["168,85,247"], nil, "no purple zone accent")
	eq(seen["255,190,60"], nil, "no gold zone accent")
	eq(PackCarry.isOnPad(0, 0, 0, 0), true, "centre is on pad")
	eq(PackCarry.isOnPad(0, 0, 4.0, 0), true, "4 studs is on pad")
	eq(PackCarry.isOnPad(0, 0, 5.0, 0), false, "5 studs is off pad")
	eq(PackCarry.Pad.standRadius, 4.5, "stand radius inside the 4.8 core")
	eq(PackCarry.Pad.attribute, "HatchPadState", "pad state attribute")
end)

-- ===== 3. repo place is pending 0.105.0 or applied =====
test("qcpickupv81: repo Place1.rbxl state is pending or applied with 1,972 parts and unchanged GameConfig", function()
	local rs = game:GetService("ReplicatedStorage")
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	local gc = sourceOf(game, "ReplicatedStorage.GameConfig")
	check(contains(gc, 'GameConfig.Version = "0.107.0"'), "GameConfig must carry 0.107.0")
	eq(n, 1967, "repo workspace parts")
	if repoState == "pending" then
		eq(rs:GetAttribute(Qc.Marker), nil, "marker 1")
		eq(rs:GetAttribute(Qc.MarkerS2), nil, "marker 2")
		eq(rs:GetAttribute(Qc.MarkerS3), nil, "marker 3")
		eq(sourceOf(game, "ReplicatedStorage.PackCarryV81"), "", "no PackCarryV81 module in repo place")
	else
		eq(repoState, "applied", "repo state")
		check(contains(sourceOf(game, "ReplicatedStorage.PackCarryV81"), "PackCarryV81"), "applied module missing")
	end
end)

test("qcpickupv81: pending diffs are 13 + 2 + 1 script edits and 3 script adds", function()
	eq(Qc.stateOf(pendingGame), "pending", "pending fixture state")
	check(contains(sourceOf(pendingGame, "ReplicatedStorage.GameConfig"), 'GameConfig.Version = "0.107.0"'), "pending fixture GameConfig not 0.107.0")
	local s1 = Qc.scriptDiff(pendingGame, SPEC.stage1.scripts)
	eq(#s1.pending, 13, "stage 1 pending")
	eq(#s1.missing, 0, "stage 1 missing")
	local s2 = Qc.scriptDiff(pendingGame, SPEC.stage2.scripts)
	eq(#s2.pending, 2, "stage 2 pending")
	eq(#s2.missing, 0, "stage 2 missing")
	local s3 = Qc.scriptDiff(pendingGame, SPEC.stage3.scripts)
	eq(#s3.pending, 1, "stage 3 pending")
	eq(#s3.missing, 0, "stage 3 missing")
	local a1 = Qc.addDiff(pendingGame, SPEC.stage1.adds)
	eq(#a1.missing, 2, "stage 1 adds missing")
	eq(a1.present, 0, "stage 1 adds present")
	local a3 = Qc.addDiff(pendingGame, SPEC.stage3.adds)
	eq(#a3.missing, 1, "stage 3 adds missing")
	eq(Qc.totalEdits(SPEC), 16, "total script edits")
	eq(Qc.totalAdds(SPEC), 3, "total added scripts")
end)

test("qcpickupv81: script edits add no asset id and keep gameplay numbers and locked words", function()
	for _, stage in ipairs({ SPEC.stage1, SPEC.stage2, SPEC.stage3 }) do
		for _, ed in ipairs(stage.scripts) do
			check(not contains(ed.new, "rbxassetid"), ed.name .. ": new block adds an asset id")
			check(not contains(ed.new, "RESTOCK_SECONDS ="), ed.name .. ": touches restock")
			check(not contains(ed.new, "REACH_DISTANCE ="), ed.name .. ": touches reach")
			check(not contains(ed.new, "IncubateSeconds"), ed.name .. ": touches hatch time")
			check(not contains(ed.new, "PullSeconds"), ed.name .. ": touches pull time")
		end
		for _, add in ipairs(stage.adds or {}) do
			check(not contains(add.source, "rbxassetid"), add.name .. ": source contains an asset id")
			check(contains(add.source, "--!strict"), add.name .. ": source must start with --!strict")
		end
	end
	local s2 = SPEC.stage2.scripts[1]
	check(contains(s2.new, 'audioCue(player, PackCarry.Pickup.soundCue, ped.Position)'), "grab sound cue")
	check(contains(s2.new, 'AudioCue:FireClient(player, "vfx81"'), "pickup vfx cue")
	check(contains(s2.new, "PackCarry.Pickup.effect"), "pickup effect from shared module")
	local s2b = SPEC.stage2.scripts[2]
	check(contains(s2b.new, "prompt.Enabled = not taken"), "prompt toggles with taken")
	check(contains(s2b.new, "visual.Transparency = taken and 1 or 0"), "pack visual toggles with taken")
	check(contains(s2b.new, "packSign.Enabled = not taken"), "pack sign toggles with taken")
	check(string.find(s2b.new, "prompt.Enabled") < string.find(s2b.new, "visual.Transparency"), "prompt hides first")
	local s3 = SPEC.stage3.scripts[1]
	check(contains(s3.new, "HatchPadCore"), "pad reads HatchPadCore")
	check(contains(s3.new, "openPackAtPlot(player, plotIndex)"), "pad opens the carried pack")
	check(contains(s3.new, "PackCarry.isOnPad"), "pad uses shared stand check")
	check(contains(s3.new, "PackCarry.padState"), "pad uses shared state machine")
	local addPad = SPEC.stage3.adds[1]
	check(contains(addPad.source, "HatchPadRing_"), "pad client reads hatch pad rings")
	check(contains(addPad.source, "PackCarry.padLook"), "pad client uses shared look")
	check(not contains(addPad.source, 'Instance.new("Part")'), "pad client adds no parts")
	local addCarry = SPEC.stage1.adds[2]
	check(contains(addCarry.source, "PackCarry.getCarriedPack"), "carry client reads the id through the module")
	check(contains(addCarry.source, "WeldConstraint"), "carry client welds stock parts to the R15 torso")
	check(contains(addCarry.source, "PackCarry.Model"), "carry client builds from the shared model")
	check(contains(addCarry.source, "destroyModel"), "carry client cleans up")
end)

-- ===== 4. apply / check / idempotent / rollback cycle on the /tmp copy =====
test("qcpickupv81: pending check PASS on the untouched copy", function()
	check(out.pendingCheck.ok, "pending check exit: " .. out.pendingCheck.stdout:sub(-300))
	check(contains(out.pendingCheck.stdout, "PASS ("), "pending check PASS line")
	check(contains(out.pendingCheck.stdout, "state=pending"), "pending check state")
	check(contains(out.pendingCheck.stdout, "workspace parts 1972, total 2865, proxies 2888 of 3000"), "pending summary")
end)

test("qcpickupv81: dry run reports 19 changes and leaves the file bytes unchanged", function()
	check(out.dry.ok, "dry run exit")
	check(contains(out.dry.stdout, "changes      : 19"), "dry run change count: " .. out.dry.stdout:sub(-300))
	check(contains(out.dry.stdout, "dry run only: no file written"), "dry run note")
	eq(sha0, shaDry, "sha256 after dry run")
end)

test("qcpickupv81: --apply adds 3 scripts, edits 16 blocks, keeps 1,972 parts, check PASS", function()
	check(out.apply.ok, "apply exit: " .. out.apply.stderr:sub(-300))
	check(contains(out.apply.stdout, "workspace    : 1972 -> 1972 parts"), "stage all part count")
	check(contains(out.apply.stdout, "rollback manifest 1 script source(s), 3 added scripts"), "manifest counts")
	check(sha0 ~= sha1, "place bytes did not change")
	check(out.appliedCheck.ok, "applied check exit: " .. out.appliedCheck.stdout:sub(-500))
	check(contains(out.appliedCheck.stdout, "SUMMARY: state=applied, workspace parts 1972, total 2868, proxies 2892 peak of 3000"), "applied summary")
	check(contains(out.appliedCheck.stdout, "defects 3/3 fixed"), "defects fixed")
	check(contains(out.appliedCheck.stdout, "new scripts 3, script edits 16"), "applied edit counts")
	local applied = roblox.deserializePlace(fs.readFile(WORK_SPLIT))
	check(find(applied, "ReplicatedStorage.PackCarryV81") ~= nil, "PackCarryV81 in applied copy")
	check(find(applied, "StarterPlayer.StarterPlayerScripts.PackCarryClient") ~= nil, "PackCarryClient in applied copy")
	check(find(applied, "StarterPlayer.StarterPlayerScripts.HatchPadClient") ~= nil, "HatchPadClient in applied copy")
	check(sourceOf(applied, "ReplicatedStorage.PackCarryV81") == SPEC.stage1.adds[1].source, "module source matches spec")
end)

test("qcpickupv81: second --apply writes nothing", function()
	check(out.second.ok, "second apply exit")
	check(contains(out.second.stdout, "already applied (V81-QC-PK3)"), "second apply note")
	eq(sha1, sha2, "sha256 after second apply")
end)

test("qcpickupv81: check fails on a tampered applied copy (PackCarryV81 removed)", function()
	check(not out.tampered.ok, "tampered copy must fail the check")
	check(contains(out.tampered.stdout, "FAIL ("), "tampered report has no FAIL line")
end)

test("qcpickupv81: --rollback restores GameServer source, removes added scripts, clears markers", function()
	check(out.rollback.ok, "rollback exit: " .. out.rollback.stderr:sub(-200))
	check(contains(out.rollback.stdout, "workspace parts now 1972"), "rollback part count")
	eq(Qc.stateOf(rolled), "pending", "state after rollback")
	local rs = rolled:GetService("ReplicatedStorage")
	eq(rs:GetAttribute(Qc.Marker), nil, "marker 1 cleared")
	eq(rs:GetAttribute(Qc.MarkerS2), nil, "marker 2 cleared")
	eq(rs:GetAttribute(Qc.MarkerS3), nil, "marker 3 cleared")
	eq(sourceOf(rolled, "ServerScriptService.GameServer"), originalGs, "GameServer source restored exactly")
	eq(sourceOf(rolled, "ReplicatedStorage.GameConfig"), sourceOf(game, "ReplicatedStorage.GameConfig"), "GameConfig untouched")
	eq(sourceOf(rolled, "ReplicatedStorage.HatchMath"), sourceOf(game, "ReplicatedStorage.HatchMath"), "HatchMath untouched")
	check(find(rolled, "ReplicatedStorage.PackCarryV81") == nil, "PackCarryV81 add still present")
	check(find(rolled, "StarterPlayer.StarterPlayerScripts.PackCarryClient") == nil, "PackCarryClient add still present")
	check(find(rolled, "StarterPlayer.StarterPlayerScripts.HatchPadClient") == nil, "HatchPadClient add still present")
	check(out.afterRollback.ok, "pending check after rollback exit")
	check(contains(out.afterRollback.stdout, "PASS (") and contains(out.afterRollback.stdout, "state=pending"), "pending check after rollback")
	check(shaRb ~= sha1, "rollback did not rewrite the place")
end)

test("qcpickupv81: split path stage 1 -> stage 2 -> stage 3 with a PASS check at every step", function()
	check(out.s1.ok and contains(out.s1.stdout, "workspace    : 1972 -> 1972 parts"), "stage 1 apply/parts")
	check(out.s1check.ok and contains(out.s1check.stdout, "state=stage1"), "stage 1 check: " .. out.s1check.stdout:sub(-300))
	check(out.s1check.ok and contains(out.s1check.stdout, "defects 1/3 fixed"), "stage 1 fixes D14 only")
	check(out.s2.ok and contains(out.s2.stdout, "changes      : 2"), "stage 2 apply/changes: " .. out.s2.stdout:sub(-300))
	check(out.s2check.ok and contains(out.s2check.stdout, "state=stage2"), "stage 2 check: " .. out.s2check.stdout:sub(-300))
	check(out.s2check.ok and contains(out.s2check.stdout, "defects 2/3 fixed"), "stage 2 fixes D13")
	check(out.s3.ok and contains(out.s3.stdout, "changes      : 2"), "stage 3 apply/changes: " .. out.s3.stdout:sub(-300))
	check(out.s3check.ok and contains(out.s3check.stdout, "state=applied"), "stage 3 check: " .. out.s3check.stdout:sub(-300))
	check(out.s3check.ok and contains(out.s3check.stdout, "defects 3/3 fixed"), "stage 3 fixes D15")
end)

test("qcpickupv81: stage 2 refuses to run before stage 1 and stage 3 refuses before stages 1 + 2", function()
	local bad2 = runLune({ "run", APPLY, "--place", WORK, "--stage", "2" })
	check(not bad2.ok, "stage 2 on pending must fail")
	check(contains(bad2.stderr, "stage 2 needs stage 1"), "stage 2 gate message")
	local bad3 = runLune({ "run", APPLY, "--place", WORK, "--stage", "3" })
	check(not bad3.ok, "stage 3 on pending must fail")
	check(contains(bad3.stderr, "stage 3 needs stages 1 and 2"), "stage 3 gate message")
end)

-- ===== 5. docs and renders =====
test("qcpickupv81: docs/QC_PICKUP_V81.md has audit, defects, 3 stages, counts, budget, commands, rollback and phone list", function()
	local doc = fs.readFile(DOC_PATH)
	check(doc ~= nil and #doc > 4000, "doc too small")
	for _, needle in ipairs({
		"QC Pickup V81",
		"0.105.0",
		"D13",
		"D14",
		"D15",
		"Stage 1",
		"Stage 2",
		"Stage 3",
		"1,972",
		"2,865",
		"2,868",
		"2,888",
		"2,892",
		"whoosh",
		"114293279859922",
		"hatch_land_ring_v81",
		"120891337225639",
		"Phone check list",
		"rollback_qcpickupv81.json",
		"not Roblox Studio screenshots",
		"promo/qcpickupv81/",
		"Software renders",
		"not tested in Studio",
	}) do
		check(contains(doc, needle), "doc missing: " .. needle)
	end
end)

test("qcpickupv81: renders report 8 software frames, reference sheet and contact sheet", function()
	local rr = serde.decode("json", fs.readFile(QCDIR .. "/render_report.json"))
	eq(rr.frames, 8, "render frames")
	eq(rr.softwareRender, true, "software render flag")
	eq(rr.studioScreenshots, false, "not Studio screenshots")
	eq(rr.referenceSheet, true, "reference sheet")
	eq(rr.contactSheet, true, "contact sheet")
	eq(rr.uploads, 0, "uploads")
	local names: any = {}
	for _, f in ipairs(rr.files) do
		names[f] = true
	end
	for _, n in ipairs({ "carry_r15_8_before.png", "carry_r15_8_after.png", "pickup_effect_before.png", "pickup_effect_after.png", "hatch_pad_before.png", "hatch_pad_idle.png", "hatch_pad_ready.png", "hatch_pad_hatching.png" }) do
		check(names[n] == true, "render report missing " .. n)
		check(exists(PROMO .. "/" .. n), "promo missing " .. n)
	end
	local metrics = serde.decode("json", fs.readFile(QCDIR .. "/render_metrics.json"))
	eq(#metrics.views, 8, "metrics views")
	eq(metrics.views[1].standStuds, 8, "carry view at 8 studs")
	check(metrics.carriedPackParts == 3, "carried pack parts in metrics")
end)

process.exec("rm", { "-rf", TMP })

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
