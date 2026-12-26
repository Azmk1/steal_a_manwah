--!strict
-- qcguardianv81_s3_tests.luau: Guardian QC pass V81, stage 3 (nests, spawn A, summary board).
-- Failing-first tests: the applied assertions fail on the old pending place (no new nests, no
-- board) and pass after apply_s3.luau applies the spec to an in-memory or /tmp copy. Never writes
-- Place1.rbxl. Run from devtools/: lune run tests/qcguardianv81_s3_tests.luau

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
local DIR = pick("../devtools/qcguardianv81/s3", "qcguardianv81/s3")
local SPEC_PATH = DIR .. "/spec_s3.json"
local APPLY = DIR .. "/apply_s3.luau"
local CHECK = DIR .. "/check_s3.luau"
local ROLLBACK_MANIFEST = DIR .. "/rollback_s3.json"
local DOC = pick("../docs/QC_GUARDIAN_V81.md", "docs/QC_GUARDIAN_V81.md")
local PROMO = pick("../promo/qcguardianv81/s3", "promo/qcguardianv81/s3")
local Qc = require("../qcguardianv81/s3/QcGuardS3")

local spec = Qc.loadSpec(SPEC_PATH)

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
		table.insert(failures, name .. " -> " .. tostring(err))
	end
end

local placeBytes = fs.readFile(PLACE)
local placeHash = Qc.hashText(placeBytes)
-- When the repo place already carries stage 3 (0.107.0), rebuild the pre-pass 0.106.0 state in
-- memory from the committed rollback manifest and run the apply / check cycle on that fixture.
local repoState = Qc.stateOf(roblox.deserializePlace(placeBytes))
local pendingBytes = placeBytes
if repoState ~= "pending" then
	local rb = serde.decode("json", fs.readFile(ROLLBACK_MANIFEST))
	local rg = roblox.deserializePlace(placeBytes)
	local rr = Qc.rollbackGame(rg, rb)
	eq(rr.recreated, 60, "pending fixture recreated old nest parts")
	eq(Qc.stateOf(rg), "pending", "pending fixture state")
	pendingBytes = roblox.serializePlace(rg)
end
local stamp = tostring(os.time()) .. "_" .. tostring(math.floor(os.clock() * 1000) % 100000)
local tmpDir = "/tmp/qcguardianv81_s3_" .. stamp
fs.writeDir(tmpDir)
local PENDING_PLACE = tmpDir .. "/pending.rbxl"
fs.writeFile(PENDING_PLACE, pendingBytes)

local function freshGame(): any
	local g = roblox.deserializePlace(pendingBytes)
	return g
end

local function appliedGame(opts: any?): any
	local g = freshGame()
	local res = Qc.applyToGame(g, spec, opts or {})
	return g, res
end

-- 1. spec shape and budget
test("spec: 6 guardians, 9 stock parts per nest (<=12), old 10 parts each", function()
	eq(#spec.guardians, 6, "guardian count")
	for _, g in ipairs(spec.guardians) do
		eq(g.newPartCount, 9, g.gid .. " new part count")
		check(g.newPartCount <= g.partBudgetMax, g.gid .. " <= 12 parts")
		eq(g.partBudgetMax, 12, "part budget max")
		eq(g.oldNestPartCount, 10, g.gid .. " old part count")
		eq(g.handedBack, 1, g.gid .. " parts handed back")
		eq(#g.newParts, 9, g.gid .. " part list")
	end
	eq(spec.budget.before.workspaceParts, 1972, "baseline workspace parts")
	eq(spec.budget.after.workspaceParts, 1967, "after workspace parts")
	eq(spec.budget.after.partsTotal, 2860, "after total parts")
	eq(spec.budget.after.drawCallProxies, 2884, "after proxies")
	check(spec.budget.after.peakProxies <= 2892, "after peak proxies <= 2892")
	check(spec.budget.after.peakProxies <= 3000, "under 3,000 cap")
end)

test("nests: stock Part instances only, no mesh/asset id, zone accent colours only", function()
	for _, g in ipairs(spec.guardians) do
		local allowed: { [string]: boolean } = {
			["#051428"] = true,
			["#FFF4D6"] = true,
			["#EAF6FF"] = true,
			[string.upper(g.accent)] = true,
			[string.upper(g.edge)] = true,
		}
		local ringOk = true
		local accentCount = 0
		for _, def in ipairs(g.newParts) do
			eq(def.class, "Part", "stock class")
			check(def.shape == "Block" or def.shape == "Cylinder", "stock shape only")
			check(allowed[string.upper(def.colour)] == true, g.gid .. " plot palette leak: " .. def.colour)
			if string.match(def.name, "^GuardianNest_Ring_") then
				if string.upper(def.colour) ~= string.upper(g.accent) then
					ringOk = false
				end
			end
			if string.upper(def.colour) == string.upper(g.accent) then
				accentCount += 1
			end
			eq(def.collide, false, "nest part non-colliding")
			eq(def.anchored, true, "nest part anchored")
			eq(def.castShadow, false, "nest part no shadow")
		end
		check(ringOk, g.gid .. " ring uses the zone accent")
		check(accentCount >= 3, g.gid .. " at least 3 accent parts")
		eq(g.dusk ~= nil, true, "zone dusk palette present")
	end
end)

test("nests: each guardian has a 4-part motif and the six silhouettes differ", function()
	local signatures: { [string]: boolean } = {}
	for _, g in ipairs(spec.guardians) do
		local motif = 0
		local sig = ""
		for _, def in ipairs(g.newParts) do
			if string.match(def.name, "^GuardianNest_Motif_%d$") then
				motif += 1
				sig ..= def.size[1] .. "x" .. def.size[2] .. "x" .. def.size[3] .. ";"
			end
		end
		eq(motif, 4, g.gid .. " motif part count")
		check(signatures[sig] == nil, g.gid .. " duplicate motif signature")
		signatures[sig] = true
	end
end)

test("nests: sits at live centre (gateZ - 8), 8.8 studs from exit, non-blocking, <= 5.2 studs tall", function()
	for _, g in ipairs(spec.guardians) do
		near(g.nest.z, g.gateZ - 8, 1e-6, g.gid .. " nest z")
		near(g.nestToExit, 8.8, 0.05, g.gid .. " nest to exit")
		near(g.nestToPedestal, 22.36, 0.05, g.gid .. " nest to pedestal")
		local topMax = 0
		local maxRadius = 0
		for _, def in ipairs(g.newParts) do
			local top = def.pos[2] + def.size[2] / 2 - 16.2
			if top > topMax then
				topMax = top
			end
			local dx = def.pos[1] - g.nest.x
			local dz = def.pos[3] - g.nest.z
			local r = math.sqrt(dx * dx + dz * dz)
			if r > maxRadius then
				maxRadius = r
			end
		end
		check(topMax <= 5.2 + 1e-6, g.gid .. " nest top <= 5.2 studs above floor")
		check(maxRadius <= 5.0, g.gid .. " nest stays inside the pad footprint")
	end
end)

-- 2. spawn A / B
test("spawn A: guardian home equals nest centre for all 6 zones, 0 extra parts, GameConfig offsets unchanged", function()
	eq(spec.spawn.chosen, "A", "chosen spawn")
	eq(spec.spawn.spawnA.extraParts, 0, "spawn A extra parts")
	eq(spec.lockedNumbers.GuardianNestSideOffset, 22, "nest side offset")
	eq(spec.lockedNumbers.GuardianNestBackOffset, 4, "nest back offset")
	for _, g in ipairs(spec.guardians) do
		eq(g.homeMatchesNest, true, g.gid .. " home matches nest")
		near(g.guardianHome.x, g.nest.x, 1e-6, "home x")
		near(g.guardianHome.z, g.nest.z, 1e-6, "home z")
	end
end)

test("spawn B is stored behind --spawn-b, off by default, 12 safe-yard parts, none in a zone", function()
	eq(spec.spawn.spawnB.default, false, "spawn B default off")
	eq(spec.spawn.spawnB.flag, "--spawn-b", "spawn B flag")
	eq(#spec.spawn.spawnB.parts, 12, "spawn B part count")
	eq(spec.spawn.spawnB.extraParts, 12, "spawn B extra parts")
	for _, def in ipairs(spec.spawn.spawnB.parts) do
		local x, z = def.pos[1], def.pos[3]
		check(x > -235.6 and x < -131.4 and z > 388.9 and z < 435.1, "spawn B pad inside safe yard")
		check(z >= 388, "spawn B pad Z >= 388 (safe side, no zone)")
	end
	local g = freshGame()
	check(#Qc.nestParts(g) == 60, "old nest parts present before apply")
	local res = Qc.applyToGame(g, spec, {})
	eq(res.spawnB, 0, "spawn A adds 0 spawn parts")
	for _, def in ipairs(spec.spawn.spawnB.parts) do
		eq(Qc.resolve(g, def.parent .. "." .. def.name), nil, "spawn B part absent by default")
	end
end)

test("spawn B CLI flag works on a temp copy and rolls back", function()
	local copy = tmpDir .. "/spawnb.rbxl"
	fs.writeFile(copy, pendingBytes)
	local rb = tmpDir .. "/spawnb_rb.json"
	local r = process.exec("lune", { "run", APPLY, "--apply", "--spawn-b", "--place", copy, "--rollback-out", rb })
	eq(r.code, 0, "spawn B apply exit")
	check(exists(rb), "spawn B rollback manifest")
	local g = roblox.deserializePlace(fs.readFile(copy))
	eq(Qc.stateOf(g), "applied-spawn-b", "spawn B state")
	eq(Qc.countBaseParts(g), 1979, "spawn B workspace parts 1967 + 12")
	local r2 = process.exec("lune", { "run", APPLY, "--rollback", rb, "--apply", "--place", copy })
	eq(r2.code, 0, "spawn B rollback exit")
	local g2 = roblox.deserializePlace(fs.readFile(copy))
	eq(Qc.stateOf(g2), "pending", "spawn B rolled back to pending")
	eq(Qc.countBaseParts(g2), 1972, "rolled back workspace parts")
end)

-- 3. board
test("summary board: 1 navy glass part + SurfaceGui + 19 labels, cyan/blue accents, safe room", function()
	local b = spec.summaryBoard
	eq(b.part.name, "GuardianSummaryBoard", "board name")
	eq(b.part.colour, "#051428", "navy glass colour")
	eq(b.part.parent, "Workspace.MapAdditions.SectionsV78.SafeZone", "board parent")
	eq(b.face, "Back", "board face")
	eq(#b.labels, 19, "label count (title + 6 x name/zone/tell)")
	check(b.panel.colour == "#051428" and b.panel.borderColour == "#00D4FF", "panel navy + cyan border")
	check(b.topBar.colour == "#1E90FF", "top bar blue")
	local names: { [string]: boolean } = {}
	for _, g in ipairs(spec.guardians) do
		names[g.name] = true
	end
	local foundNames, foundZones, foundTells = 0, 0, 0
	for _, lb in ipairs(b.labels) do
		if names[lb.text] then
			foundNames += 1
		end
		if string.match(lb.text, "^ZONE %d$") then
			foundZones += 1
		end
		if string.match(lb.text, "^Tell: ") then
			foundTells += 1
		end
	end
	eq(foundNames, 6, "6 guardian names")
	eq(foundZones, 6, "6 zone tags")
	eq(foundTells, 6, "6 tell lines")
	local bx, bz = b.part.pos[1], b.part.pos[3]
	check(bx > -235 and bx < -131 and bz > 388.9 and bz < 435.1, "board inside safe room")
	check(math.abs((b.part.pos[2] - b.part.size[2] / 2) - 16.14) < 0.01, "board stands on safe plaza floor")
end)

test("phone legibility (11 studs, 390 pt, FOV 70): 19/19 lines pass, 0 below, weakest >= 12 pt, title >= 16 pt", function()
	local leg = Qc.legibility(spec)
	eq(leg.total, 19, "line count")
	eq(leg.below, 0, "lines below threshold")
	local weak = leg.rows[1]
	local title
	for _, r in ipairs(leg.rows) do
		check(r.ok, "line below threshold: " .. r.id)
		if (r.cap - r.need) < (weak.cap - weak.need) then
			weak = r
		end
		if r.id == "B.Title" then
			title = r
		end
	end
	check(weak.cap >= weak.need - 0.05, "weakest line passes")
	check(title ~= nil and title.need == 16 and title.cap >= 15.95, "title is primary >= 16 pt")
	eq(spec.legibility.below, 0, "spec legibility below")
end)

test("summary board labels exist in the applied copy with matching text and geometry", function()
	local g = appliedGame()
	local geo = Qc.legibilityGeometry(g, spec)
	eq(#geo.mismatches, 0, "geometry mismatches")
	eq(geo.checked, 19, "labels checked")
	local board = Qc.resolve(g, spec.summaryBoard.parent .. "." .. spec.summaryBoard.part.name)
	check(board ~= nil and board:IsA("BasePart"), "board part created")
	local sg = board:FindFirstChild("GuardianSummaryGui")
	check(sg ~= nil and sg.ClassName == "SurfaceGui", "SurfaceGui created")
	eq(Qc.shortEnum(sg.Face), "Back", "SurfaceGui face")
	local function countGui(class_: string, inst: any): number
		local n = 0
		for _, c in ipairs(inst:GetDescendants()) do
			if c.ClassName == class_ then
				n += 1
			end
		end
		return n
	end
	eq(countGui("TextLabel", sg), 19, "TextLabels in SurfaceGui")
	eq(countGui("ImageLabel", sg), 0, "no ImageLabels")
	eq(countGui("Frame", sg), 2, "panel + top bar frames")
end)

-- 4. audio
test("audio: 2 nest cue id lists, reuse existing ids, 0 uploads, optional idle upload listed but not uploaded", function()
	local a = spec.audio
	eq(#a.nest_idle.ids, 1, "idle id count")
	eq(a.nest_idle.ids[1].id, "rbxassetid://140154812867827", "idle reuses hatch_Hum")
	eq(a.nest_idle.ids[1].reuse, true, "idle reused")
	eq(a.nest_idle.uploadsNeeded, 0, "idle uploads needed")
	check(a.nest_idle.wouldNeedUpload ~= nil and a.nest_idle.wouldNeedUpload.uploaded == false, "dedicated idle listed not uploaded")
	eq(a.nest_idle.wouldNeedUpload.assetId, nil, "dedicated idle has no asset id")
	eq(#a.nest_wake.ids, 2, "wake id count")
	eq(a.nest_wake.ids[1].id, "rbxassetid://115947976559526", "wake reuses guardian_growl")
	eq(a.nest_wake.ids[2].id, "rbxassetid://135109421614413", "wake reuses guardian_alarm")
	eq(a.nest_wake.uploadsNeeded, 0, "wake uploads needed")
	eq(a.uploadsNeededTotal, 0, "total uploads")
	local files = {
		{ pick("../audio/asset_ids_v45.json", "audio/asset_ids_v45.json"), "140154812867827" },
		{ pick("../audio/asset_ids_v2.json", "audio/asset_ids_v2.json"), "115947976559526" },
		{ pick("../audio/asset_ids.json", "audio/asset_ids.json"), "135109421614413" },
	}
	for _, f in ipairs(files) do
		check(exists(f[1]), "audio file exists: " .. f[1])
		check(string.find(fs.readFile(f[1]), f[2], 1, true) ~= nil, "audio id in file: " .. f[2])
	end
end)

-- 5. apply / rollback / budget / invariants
test("apply in memory: 60 old nest parts out, 54 new in, 1 board in, proxies 2888 -> 2884 (<= 2892), parts 2865 -> 2860", function()
	local g, res = appliedGame({})
	eq(res.removed, 60, "removed old nest parts")
	eq(res.addedNest, 54, "added nest parts")
	eq(res.board, 1, "board add")
	eq(res.spawnB, 0, "spawn B adds 0")
	eq(Qc.stateOf(g), "applied", "state")
	local budget = Qc.budgetLike(g, spec.baseline.runtimeParts)
	eq(budget.workspaceParts, 1967, "workspace parts")
	eq(budget.partsTotal, 2860, "parts total")
	eq(budget.drawCallProxies, 2884, "draw-call proxies")
	check(budget.drawCallProxies <= 2892, "proxies not above current 2,892")
	eq(#Qc.nestParts(g), 54, "54 new nest parts")
	for _, d in ipairs(Qc.nestParts(g)) do
		check(d.Name ~= "GuardianNestDisc", "old nest disc removed")
		check(string.match(d.Name, "^GuardianNest_"), "new naming only")
	end
	local hashes = Qc.scriptHashes(g)
	local gcG = appliedGame()
	local gcSrc = Qc.resolve(gcG, "ReplicatedStorage.GameConfig").Source
	local liveGc = fs.readFile("../devtools/extracted/ReplicatedStorage.GameConfig.luau")
	eq(gcSrc, liveGc, "GameConfig unchanged from the live extracted source")
	local appliedGs = Qc.resolve(g, "ServerScriptService.GameServer").Source
	local liveGs = fs.readFile("../devtools/extracted/ServerScriptService.GameServer.luau")
	eq(appliedGs, liveGs, "GameServer unchanged from the live extracted source")
	-- only +19 TextLabels in the whole place
	local count = 0
	for _, d in ipairs(g:GetDescendants()) do
		if d.ClassName == "TextLabel" then
			count += 1
		end
	end
	local base = 0
	local og = freshGame()
	for _, d in ipairs(og:GetDescendants()) do
		if d.ClassName == "TextLabel" then
			base += 1
		end
	end
	eq(count - base, 19, "only 19 new TextLabels (board)")
end)

test("apply is idempotent: second apply changes 0 parts and keeps the same budget", function()
	local g = freshGame()
	local r1 = Qc.applyToGame(g, spec, {})
	eq(r1.changed > 0, true, "first apply changes")
	local r2 = Qc.applyToGame(g, spec, {})
	eq(r2.changed, 0, "second apply changes")
	eq(r2.already, true, "second apply already")
	local b = Qc.budgetLike(g, spec.baseline.runtimeParts)
	eq(b.workspaceParts, 1967, "workspace parts unchanged")
end)

test("rollback in memory: restores 60 old nest parts, removes 55 added parts, clears marker, baseline budget", function()
	local g = freshGame()
	local res = Qc.applyToGame(g, spec, {})
	local rb = Qc.makeRollback(spec, res)
	local rr = Qc.rollbackGame(g, rb)
	eq(rr.recreated, 60, "recreated parts")
	eq(rr.removedAdds, 55, "removed added parts (54 nest + board)")
	eq(Qc.stateOf(g), "pending", "state pending")
	local b = Qc.budgetLike(g, spec.baseline.runtimeParts)
	eq(b.workspaceParts, 1972, "baseline workspace parts")
	eq(b.partsTotal, 2865, "baseline total parts")
	eq(b.drawCallProxies, 2888, "baseline proxies")
	local old = 0
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "GuardianNestDisc" or string.match(d.Name, "^GuardianNestRing_%d+$") or string.match(d.Name, "^PerfV81_GuardianNestSpike_%d+$")) then
			old += 1
		end
	end
	eq(old, 60, "old nest parts restored")
	check(Qc.resolve(g, spec.summaryBoard.parent .. "." .. spec.summaryBoard.part.name) == nil, "board removed")
end)

test("apply script dry run writes nothing; --apply on a temp copy + check PASS + rollback byte-identical place unchanged", function()
	local hashBefore = placeHash
	local copy = tmpDir .. "/apply.rbxl"
	fs.writeFile(copy, pendingBytes)
	local beforeCopy = fs.readFile(copy)
	local dry = process.exec("lune", { "run", APPLY, "--place", copy })
	eq(dry.code, 0, "dry run exit")
	eq(fs.readFile(copy), beforeCopy, "dry run did not change the copy")
	check(fs.readFile(PLACE) ~= nil and Qc.hashText(fs.readFile(PLACE)) == placeHash, "Place1.rbxl untouched")
	local rb = tmpDir .. "/apply_rb.json"
	local r = process.exec("lune", { "run", APPLY, "--apply", "--place", copy, "--rollback-out", rb })
	eq(r.code, 0, "apply exit")
	check(exists(rb), "rollback manifest written")
	local checkApplied = process.exec("lune", { "run", CHECK, "--place", copy, "--report", tmpDir .. "/check_applied.txt" })
	eq(checkApplied.code, 0, "check on applied copy exit")
	check(string.find(checkApplied.stdout, "RESULT: PASS", 1, true) ~= nil, "applied check PASS")
	local checkReport = tmpDir .. "/check_applied.txt"
	local rep = fs.readFile(checkReport)
	check(string.find(rep, "SUMMARY: state=applied, workspace parts 1967, total 2860, proxies 2884", 1, true) ~= nil, "applied summary line")
	check(string.find(rep, "legibility 19/19 0 below", 1, true) ~= nil, "legibility summary")
	local second = process.exec("lune", { "run", APPLY, "--apply", "--place", copy, "--rollback-out", rb })
	eq(second.code, 0, "second apply exit")
	check(string.find(second.stdout, "changes        : 0", 1, true) ~= nil, "second apply changes 0")
	local roll = process.exec("lune", { "run", APPLY, "--rollback", rb, "--apply", "--place", copy })
	eq(roll.code, 0, "rollback exit")
	local g = roblox.deserializePlace(fs.readFile(copy))
	eq(Qc.stateOf(g), "pending", "rolled back pending")
	eq(Qc.countBaseParts(g), 1972, "rolled back workspace parts")
	check(Qc.hashText(fs.readFile(PLACE)) == placeHash, "Place1.rbxl still byte-identical")
end)

test("check script on pending fixture (42 checks) passes and repo Place1.rbxl is byte-identical", function()
	local res = process.exec("lune", { "run", CHECK, "--place", PENDING_PLACE, "--report", tmpDir .. "/check_pending.txt" })
	eq(res.code, 0, "pending check exit")
	check(string.find(res.stdout, "RESULT: PASS", 1, true) ~= nil, "pending check PASS")
	check(string.find(res.stdout, "state=pending, workspace parts 1972, total 2865, proxies 2888", 1, true) ~= nil, "pending summary")
	eq(Qc.hashText(fs.readFile(PLACE)), placeHash, "Place1.rbxl byte-identical")
end)

test("GameServer/GameConfig untouched by the spec and the check proves the six live guardian numbers unchanged", function()
	eq(spec.baseline.scriptHashes.GameConfig.hash, "3799ce48", "baseline GameConfig hash")
	eq(spec.baseline.scriptHashes.GameServer.hash, "cd8a4646", "baseline GameServer hash")
	eq(spec.lockedNumbers.GuardianWakeSeconds, 1.5, "wake")
	eq(spec.lockedNumbers.GuardianSpeed, 12, "speed")
	eq(spec.lockedNumbers.GuardianCatchRadius, 2.5, "catch")
	near(spec.lockedNumbers.overdriveSpeed, 13.8, 1e-6, "overdrive")
	eq(spec.lockedNumbers.GuardianChaseSeconds, 20, "chase cap")
	eq(spec.lockedNumbers.GuardianGiveUpDistance, 40, "give-up")
	eq(spec.lockedNumbers.GuardianSafeSpawnRoom, 16, "safe room")
	eq(#spec.defects, 8, "defect/improvement table rows")
	eq(spec.changes.scriptEdits, 0, "script edits")
	eq(spec.changes.assetIdsAdded, 0, "asset ids added")
	eq(spec.changes.uploads, 0, "uploads")
end)

test("documentation section and software renders exist", function()
	local doc = if exists(DOC) then fs.readFile(DOC) else ""
	check(#doc > 2000, "stage 3 doc exists and has content")
	for _, needle in ipairs({ "Stage 3", "Audit", "Defect", "Plan", "Commands", "Rollback", "Phone check", "SOFTWARE RENDER" }) do
		check(string.find(string.lower(doc), string.lower(needle), 1, true) ~= nil, "doc missing section word: " .. needle)
	end
	check(string.find(doc, "not Roblox Studio", 1, true) ~= nil or string.find(doc, "not Studio", 1, true) ~= nil, "doc says software renders, not Studio")
	local files = {
		"contact_sheet.png",
		"reference_sheet.png",
		"reference_sheet.md",
		"summary_board_11.png",
		"g1_guardian_before.png",
		"g1_guardian_after.png",
	}
	for _, gid in ipairs({ "g1", "g2", "g3", "g4", "g5", "g6" }) do
		for _, dist in ipairs({ "8", "15" }) do
			table.insert(files, string.format("%s_nest_%s.png", gid, dist))
		end
	end
	for _, name in ipairs(files) do
		check(exists(PROMO .. "/" .. name), "render missing: " .. name)
	end
	local exporterPath = DIR .. "/export_s3_scene.luau"
	check(exists(exporterPath), "scene exporter exists")
	local exporter = fs.readFile(exporterPath)
	check(string.find(exporter, "roblox.serializePlace", 1, true) == nil and string.find(exporter, "fs.writeFile(PLACE", 1, true) == nil, "scene exporter never writes the place")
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
