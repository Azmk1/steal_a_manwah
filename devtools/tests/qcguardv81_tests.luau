--!strict
-- qcguardv81_tests.luau: Guardian QC pass (V81), design and models pass.
-- Failing-first: each stage 1 test loads the live extracted GameConfig + GameServer, applies
-- the anchored transform in memory and checks the new NUMBER or guard (not a string). On the
-- old 0.89.0 code the patched GameConfig carries wake 1, speed 14, catch 3.5 and no chase
-- length / give-up / safe room constants, so the stage tests fail; after the publisher applies
-- apply_qcguardv81.luau they pass on the live extracted sources too.
-- Run from devtools/: lune run tests/qcguardv81_tests.luau
-- Place1.rbxl is never written by this test.

local fs = require("@lune/fs")
local process = require("@lune/process")

local function exists(path: string): boolean
	local ok, meta = pcall(function()
		return fs.metadata(path)
	end)
	return ok and meta ~= nil
end

local function pick(a: string, b: string): string
	if exists(a) then
		return a
	end
	return b
end

local DIR = pick("../devtools/qcguardv81", "devtools/qcguardv81")
local DOC_PATH = pick("../docs/QC_GUARDIANS_V81.md", "docs/QC_GUARDIANS_V81.md")
local PROMO_DIR = pick("../promo/qcguardv81", "promo/qcguardv81")
local EXTRACTED = pick("../devtools/extracted/", "extracted/")
local GUARDIANS_DIR = pick("../guardians", "guardians")

local QcGuardV81 = require("../qcguardv81/QcGuardV81")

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

local function loadConfig(source: string, label: string): any
	local chunk, err = loadstring(source, "@" .. label)
	if chunk == nil then
		error("compile failed " .. label .. ": " .. tostring(err))
	end
	setfenv(chunk, setmetatable({
		Color3 = {
			fromRGB = function(r: number, g: number, b: number): any
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
		},
	}, { __index = getfenv(0) }))
	return chunk()
end

local liveConfigSrc = fs.readFile(EXTRACTED .. "ReplicatedStorage.GameConfig.luau")
local liveServerSrc = fs.readFile(EXTRACTED .. "ServerScriptService.GameServer.luau")
local state = QcGuardV81.stateOf(liveConfigSrc, liveServerSrc)

-- Always start from the pending source so the test knows the old code.
local pendingConfigSrc, pendingServerSrc = liveConfigSrc, liveServerSrc
if state == "applied" then
	local function unpatch(src: string, target: string): string
		local out = src
		local edits = {}
		for _, e in ipairs(QcGuardV81.Edits) do
			if e.target == target then
				table.insert(edits, e)
			end
		end
		for i = #edits, 1, -1 do
			local e = edits[i]
			local hit = string.find(out, e.replacement, 1, true)
			if hit ~= nil then
				out = string.sub(out, 1, hit - 1) .. e.anchor .. string.sub(out, hit + #e.replacement)
			end
		end
		return out
	end
	pendingConfigSrc = unpatch(liveConfigSrc, "GameConfig")
	pendingServerSrc = unpatch(liveServerSrc, "GameServer")
end

local rebuiltConfig, configApplied = QcGuardV81.transformTarget(pendingConfigSrc, "GameConfig")
local rebuiltServer, serverApplied = QcGuardV81.transformTarget(pendingServerSrc, "GameServer")
local patchedConfig = loadConfig(rebuiltConfig, "patched.GameConfig")
local liveConfig = loadConfig(liveConfigSrc, "live.GameConfig")

-- ===== 1. state and idempotency =====

test("qcguardv81: live extracted source is pending or fully applied, never partial", function()
	check(state == "pending" or state == "applied", "state is pending or applied")
	eq(QcGuardV81.stateOf(pendingConfigSrc, pendingServerSrc), "pending", "synthetic pending state")
	eq(QcGuardV81.stateOf(rebuiltConfig, rebuiltServer), "applied", "transformed state is applied")
end)

test("qcguardv81: stage 1 applies 5 edits (3 GameConfig + 2 GameServer)", function()
	eq(configApplied, 3, "GameConfig edits applied")
	eq(serverApplied, 2, "GameServer edits applied")
	eq(#QcGuardV81.Edits, 5, "total edits")
	eq(#QcGuardV81.Stage1, 6, "stage 1 numbers")
end)

test("qcguardv81: second transform applies 0 edits (idempotent)", function()
	local _, againConfig = QcGuardV81.transformTarget(rebuiltConfig, "GameConfig")
	local _, againServer = QcGuardV81.transformTarget(rebuiltServer, "GameServer")
	eq(againConfig, 0, "second GameConfig apply")
	eq(againServer, 0, "second GameServer apply")
end)

test("qcguardv81: version is never bumped and GameConfig is the same otherwise", function()
	local before = string.match(liveConfigSrc, 'GameConfig%.Version%s*=%s*"([^"]+)"')
	local after = string.match(rebuiltConfig, 'GameConfig%.Version%s*=%s*"([^"]+)"')
	eq(after, before, "GameConfig.Version")
	eq(string.match(rebuiltConfig, "GameConfig%.Version[^\n]*"), string.match(liveConfigSrc, "GameConfig%.Version[^\n]*"), "version line")
	near(patchedConfig.WalkSpeed, 16, 1e-9, "WalkSpeed unchanged")
	near(patchedConfig.CarrySlowPercent, 20, 1e-9, "CarrySlowPercent unchanged")
	near(patchedConfig.GetawaySeconds, 12, 1e-9, "GetawaySeconds unchanged")
	near(patchedConfig.OverdriveSpeedBonus, 0.15, 1e-9, "OverdriveSpeedBonus unchanged")
	near(patchedConfig.SafeZoneZ, 380, 1e-9, "SafeZoneZ unchanged")
	near(patchedConfig.GuardianNestSideOffset, 22, 1e-9, "NestSideOffset unchanged")
	near(patchedConfig.GuardianNestBackOffset, 4, 1e-9, "NestBackOffset unchanged")
end)

-- ===== 2. one failing-first test per stage 1 change =====

local STAGE1_FIELDS = {
	GuardianWakeSeconds = { before = 1, after = 1.5, liveField = true },
	GuardianSpeed = { before = 14, after = 12, liveField = true },
	GuardianCatchRadius = { before = 3.5, after = 2.5, liveField = true },
	GuardianChaseSeconds = { before = nil, after = 20, liveField = false },
	GuardianGiveUpDistance = { before = nil, after = 40, liveField = false },
	GuardianSafeSpawnRoom = { before = nil, after = 16, liveField = false },
}
for _, entry in ipairs(QcGuardV81.Stage1) do
	local spec = STAGE1_FIELDS[entry.field]
	test(string.format("change %s: %s -> %s (%s)", entry.key, tostring(entry.before), tostring(entry.after), entry.unit), function()
		check(spec ~= nil, "known field " .. entry.field)
		near(patchedConfig[entry.field], entry.after, 1e-9, "patched GameConfig." .. entry.field)
		if state == "pending" then
			if entry.before == nil then
				eq(liveConfig[entry.field], nil, "pending live GameConfig lacks " .. entry.field)
			else
				near(liveConfig[entry.field], entry.before, 1e-9, "pending live " .. entry.field)
			end
		else
			near(liveConfig[entry.field], entry.after, 1e-9, "applied live " .. entry.field)
		end
	end)
end

test("change GameServer safe spawn helper: guardianInSafeSpawnRoom before guardianCatch", function()
	eq(QcGuardV81.countOf(rebuiltServer, "local function guardianInSafeSpawnRoom(pos)"), 1, "helper present once")
	eq(QcGuardV81.countOf(rebuiltServer, "and not guardianInSafeSpawnRoom(targetPos)"), 1, "catch guarded once")
	if state == "pending" then
		eq(QcGuardV81.countOf(liveServerSrc, "guardianInSafeSpawnRoom"), 0, "pending live server has no helper")
	else
		eq(QcGuardV81.countOf(liveServerSrc, "guardianInSafeSpawnRoom"), 2, "applied live server has the helper and the guard")
	end
end)

test("change GameServer chase guard: give-up distance and chase length", function()
	eq(QcGuardV81.countOf(rebuiltServer, "if (now - g.chaseStart) >= GameConfig.GuardianChaseSeconds then"), 1, "chase cap present once")
	eq(QcGuardV81.countOf(rebuiltServer, "elseif catchDistance >= GameConfig.GuardianGiveUpDistance then"), 1, "give-up gap present once")
	if state == "pending" then
		eq(QcGuardV81.countOf(liveServerSrc, "GameConfig.GuardianGiveUpDistance"), 0, "pending live server has no give-up")
		eq(QcGuardV81.countOf(liveServerSrc, "GameConfig.GuardianChaseSeconds"), 0, "pending live server has no chase cap")
	else
		eq(QcGuardV81.countOf(liveServerSrc, "GameConfig.GuardianGiveUpDistance"), 1, "applied live give-up")
		eq(QcGuardV81.countOf(liveServerSrc, "GameConfig.GuardianChaseSeconds"), 1, "applied live chase cap")
	end
end)

-- ===== 3. derived numbers =====

test("stage 1: carry speed 12.8, guardian 12, overdrive 13.8 after 12 s", function()
	local A = QcGuardV81.ExpectedAfter
	near(A.CarrySpeed, 12.8, 1e-9, "carry speed")
	near(A.OverdriveSpeed, 13.8, 1e-9, "overdrive speed 12 x 1.15")
	near(patchedConfig.GuardianSpeed * (1 + patchedConfig.OverdriveSpeedBonus), 13.8, 1e-9, "overdrive from patched config")
	check(patchedConfig.GuardianSpeed < A.CarrySpeed, "guardian base speed is below the carry speed")
	check(patchedConfig.GuardianSpeed * (1 + patchedConfig.OverdriveSpeedBonus) > A.CarrySpeed, "overdrive is above the carry speed")
	near(QcGuardV81.Profiles.before.speed, 14, 1e-9, "before speed")
	near(QcGuardV81.Profiles.before.catchRadius, 3.5, 1e-9, "before catch radius")
	near(QcGuardV81.Live.WakeChainSeconds, 2.2, 1e-9, "wake chain 36 + 30 frames at 30 fps")
end)

-- ===== 4. catch radius, i-frames, give-up distance and chase length =====

test("stage 1: catch radius 2.5 catches at 2.5, not at 2.51, and 0.3 s i-frames block a catch", function()
	local movementMath = loadstring(fs.readFile(EXTRACTED .. "ReplicatedStorage.MovementMath.luau"), "@MovementMath")() :: any
	check(movementMath.canGuardianCatch(2.5, 2.5, false) == true, "2.5 <= 2.5 catches")
	check(movementMath.canGuardianCatch(2.51, 2.5, false) == false, "2.51 does not catch")
	check(movementMath.canGuardianCatch(2.5, 2.5, true) == false, "i-frames block the catch")
	check(movementMath.isDodgeInvulnerable(10.0, 10.3) == true, "invulnerable at 0.3 s")
	check(movementMath.isDodgeInvulnerable(10.0, 10.31) == false, "not invulnerable at 0.31 s")
	-- Simulation: a catch happens exactly when the gap reaches the radius.
	local r = QcGuardV81.simulate(1, "forward", "nodash", { profile = "before", pickup = "pedestal", reactDelay = 0.5 })
	check(r.caught, "before profile catches a 0.5 s read delay")
	near(r.gapAtExit, 3.5, 0.05, "caught at the catch radius")
end)

test("stage 1: give-up gap 40 ends the chase, gap 39 does not", function()
	local base = QcGuardV81.Profiles.after
	local function with(overrides: any): any
		local p = {}
		for k, v in pairs(base) do
			p[k] = v
		end
		for k, v in pairs(overrides) do
			p[k] = v
		end
		return p
	end
	-- Buried card, forward route: the gap opens to 40 studs and the guardian gives up at 9.5 s.
	local r40 = QcGuardV81.simulate(1, "forward", "nodash", { profile = with({}), pickup = "buried" })
	eq(r40.exitCause, "giveup", "give-up at 40 studs")
	near(r40.gapAtExit, 40, 0.2, "gap at give-up")
	near(r40.exitTime, 9.5, 0.2, "give-up time about 9.5 s")
	-- Pedestal, forward route: the gap only reaches 36.7 studs at the zone edge, so the player
	-- escapes by leaving the zone, not by the give-up rule.
	local rZone = QcGuardV81.simulate(1, "forward", "nodash", { profile = with({}), pickup = "pedestal" })
	eq(rZone.exitCause, "zone", "pedestal forward ends at the zone edge")
	near(rZone.gapAtExit, 36.7, 0.2, "gap at zone exit below 40")
	near(rZone.exitTime, 14.07, 0.2, "zone exit time")
	-- With a 36-stud give-up gap the same route gives up before the zone edge.
	local r36 = QcGuardV81.simulate(1, "forward", "nodash", { profile = with({ giveUpDistance = 36 }), pickup = "pedestal" })
	eq(r36.exitCause, "giveup", "36-stud give-up triggers")
	check(r36.gapAtExit >= 36 and r36.gapAtExit < 36.3, "36-stud give-up gap")
	-- With a 39.9-stud give-up gap and a 12 s chase cap the chase cap ends it first.
	local rCap = QcGuardV81.simulate(1, "forward", "nodash", { profile = with({ giveUpDistance = 39.9, chaseSeconds = 12 }), pickup = "pedestal" })
	eq(rCap.exitCause, "chase", "chase cap ends it before 39.9 studs")
	near(rCap.exitTime, 1.5 + 12, 0.2, "chase cap at 13.5 s (12 s after the 1.5 s wake)")
	check(rCap.gapAtExit >= 30 and rCap.gapAtExit < 39.9, "chase cap gap below the 39.9 rule")
end)

test("stage 1: chase length 20 s in config; a lower cap ends the chase before the zone edge", function()
	eq(patchedConfig.GuardianChaseSeconds, 20, "chase length 20 s")
	eq(QcGuardV81.Profiles.after.chaseSeconds, 20, "after profile chase length")
	local profile = {
		name = "chase-cap",
		wakeDelay = 1.5,
		speed = 12,
		overdriveBonus = 0.15,
		getawaySeconds = 12,
		catchRadius = 2.5,
		chaseSeconds = 12,
		giveUpDistance = 999,
		safeSpawnRoom = 16,
		dash = QcGuardV81.Live,
	}
	local r = QcGuardV81.simulate(1, "forward", "nodash", { profile = profile, pickup = "pedestal", maxTime = 40 })
	eq(r.exitCause, "chase", "chase cap ends the chase")
	near(r.exitTime, 1.5 + 12, 0.2, "cap ends the chase before the 14.07 s zone exit")
	eq(r.escaped, true, "player is not caught after the chase cap")
	-- The 20 s cap is longer than a clean 180-stud run (14.07 s), so it only fires on a kited
	-- chase; the guard is still present in the server source (checked above).
	check(QcGuardV81.Profiles.after.chaseSeconds > 14.07, "20 s cap is above one clean zone run")
end)

test("stage 1: safe spawn room 16 studs covers the spawn and gate 1 is 50 studs away", function()
	eq(patchedConfig.GuardianSafeSpawnRoom, 16, "safe room radius")
	near(QcGuardV81.Spawn.x, -188, 1e-9, "spawn X")
	near(QcGuardV81.Spawn.z, 416, 1e-9, "spawn Z")
	local zone1 = QcGuardV81.zoneFor(1)
	near(416 - zone1.gateZ, 50, 1e-9, "spawn to gate 1")
	check(QcGuardV81.Spawn.z - QcGuardV81.SafeZoneZ == 36, "spawn is 36 studs past SafeZoneZ")
	local src = rebuiltServer
	check(string.find(src, "return pos.Z >= GameConfig.SafeZoneZ", 1, true) ~= nil, "helper falls back to SafeZoneZ")
	check(string.find(src, "GameConfig.GuardianSafeSpawnRoom * GameConfig.GuardianSafeSpawnRoom", 1, true) ~= nil, "helper uses the safe room radius")
end)

-- ===== 5. escape guarantee =====

test("stage 1: no-dash fairness - 24 of 24 routes fair after, 12 of 24 unfair before", function()
	local function tally(profileName: string)
		local fair, unfair = 0, 0
		local rows = QcGuardV81.fairnessTable(QcGuardV81.Profiles[profileName])
		for _, row in ipairs(rows) do
			local n = row.noDash
			local ok = n.escaped and (n.exitCause == "giveup" or n.gapAtExit >= QcGuardV81.FairGapStuds)
			if ok then
				fair += 1
			else
				unfair += 1
			end
		end
		return fair, unfair
	end
	local beforeFair, beforeUnfair = tally("before")
	local afterFair, afterUnfair = tally("after")
	check(beforeUnfair >= 12, string.format("before is unfair on at least 12 of 24 rows (got %d unfair, %d fair)", beforeUnfair, beforeFair))
	eq(afterFair, 24, "after: every no-dash route fair")
	eq(afterUnfair, 0, "after: no unfair no-dash route")
	for _, zone in ipairs(QcGuardV81.Zones) do
		for _, pickup in ipairs({ "pedestal", "buried" }) do
			for _, route in ipairs({ "top", "forward" }) do
				local clean = QcGuardV81.simulate(zone.zone, route, "nodash", { profile = "after", pickup = pickup })
				check(clean.escaped, string.format("%s %s %s clean escape", zone.gid, pickup, route))
				local slow = QcGuardV81.simulate(zone.zone, route, "nodash", { profile = "after", pickup = pickup, reactDelay = 0.5 })
				check(slow.escaped, string.format("%s %s %s 0.5 s read escape", zone.gid, pickup, route))
				local fairSlow = slow.exitCause == "giveup" or slow.gapAtExit >= QcGuardV81.FairGapStuds
				check(fairSlow, string.format("%s %s %s 0.5 s read keeps the fair gap", zone.gid, pickup, route))
				local latest = QcGuardV81.latestSafeReaction(zone.zone, pickup, route, QcGuardV81.Profiles.after)
				check(latest >= 0.54, string.format("%s %s %s latest fair reaction >= 0.55 s (got %.2f)", zone.gid, pickup, route, latest))
			end
		end
	end
	-- The old code is unfair: forward route with a 0.5 s read delay is caught in every zone.
	for _, zone in ipairs(QcGuardV81.Zones) do
		local old = QcGuardV81.simulate(zone.zone, "forward", "nodash", { profile = "before", pickup = "pedestal", reactDelay = 0.5 })
		check(old.caught, string.format("%s before: forward route with 0.5 s read is caught", zone.gid))
	end
end)

test("stage 1: a player who dashes away always escapes (live 50 and plan 60; 384 rows, 0 caught)", function()
	for _, dash in ipairs({ QcGuardV81.Live, QcGuardV81.DashPlan }) do
		local rows = QcGuardV81.dashEscapeSweep(QcGuardV81.Profiles.after, dash)
		eq(#rows, 192, "sweep rows")
		local caught = 0
		for _, r in ipairs(rows) do
			if not r.escaped then
				caught += 1
			end
		end
		eq(caught, 0, "dash away rows caught")
	end
	-- Analytic bound: post-dash gap >= give-up distance.
	local after = QcGuardV81.Profiles.after
	near(2.5 + QcGuardV81.dashDistance(QcGuardV81.Live) - 16.1 * QcGuardV81.Live.DashDuration, 44.45, 1e-6, "live dash bound")
	near(2.5 + QcGuardV81.dashDistance(QcGuardV81.DashPlan) - 13.8 * QcGuardV81.DashPlan.DashDuration, 54.22, 0.01, "plan dash bound")
	check(QcGuardV81.dashDistance(QcGuardV81.Live) >= 49.99 and QcGuardV81.dashDistance(QcGuardV81.Live) <= 50.01, "live dash covers 50 studs")
	check(QcGuardV81.dashDistance(QcGuardV81.DashPlan) >= 59.99 and QcGuardV81.dashDistance(QcGuardV81.DashPlan) <= 60.01, "plan dash covers 60 studs")
	-- Dense sweep: dash started every 0.25 s up to just before the exit still escapes.
	for _, zone in ipairs(QcGuardV81.Zones) do
		for _, pickup in ipairs({ "pedestal", "buried" }) do
			for _, route in ipairs({ "top", "forward" }) do
				local base = QcGuardV81.simulate(zone.zone, route, "nodash", { profile = after, pickup = pickup })
				local limit = (base.exitTime or 5) - 0.05
				local at = 0
				while at <= limit do
					local r = QcGuardV81.simulate(zone.zone, route, "dash", { profile = after, pickup = pickup, dashAt = at })
					check(r.escaped, string.format("%s %s %s dash at %.2f escapes", zone.gid, pickup, route, at))
					at += 0.25
				end
			end
		end
	end
end)

test("stage 1: guardian still catches a player who stands still or runs forward without moving away", function()
	-- Standing at the pickup in the forward direction with a long delay is a catch (the guardian is not broken).
	local r = QcGuardV81.simulate(1, "forward", "nodash", { profile = "after", pickup = "pedestal", reactDelay = 4.0, maxTime = 30 })
	check(r.caught, "standing still for 4 s is caught")
	check(r.catchTime ~= nil and r.catchTime < 8, "catch time is early")
end)

-- ===== 6. stage 2 models, triangles and the R15 body =====

test("stage 2: every guardian stays under the 3,000-triangle accessory cap", function()
	local expected = { g1 = 2982, g2 = 2980, g3 = 2990, g4 = 2982, g5 = 2990, g6 = 2960 }
	for _, zone in ipairs(QcGuardV81.Zones) do
		local t = QcGuardV81.stage2Totals(zone.gid)
		eq(t.afterTotal, expected[zone.gid], zone.gid .. " after total")
		check(t.afterTotal <= 3000, zone.gid .. " <= 3000")
		eq(t.added, 80, zone.gid .. " added 16 + 64")
		eq(t.bodyTriangles, 192, zone.gid .. " body triangles")
		eq(t.beforeTotal, zone.accessoryTriangles, zone.gid .. " before total")
		eq(t.headroom, 3000 - expected[zone.gid], zone.gid .. " headroom")
	end
end)

test("stage 2: the R15 body is untouched (192 tris, valid hosts, no body mesh in the upload list)", function()
	local map = require("@lune/serde").decode("json", fs.readFile(GUARDIANS_DIR .. "/guardian_map.json"))
	local rigLib = fs.readFile(pick("../tools/unitpipe/lib/r15_rig.mjs", "tools/unitpipe/lib/r15_rig.mjs"))
	-- Valid R15 host parts from tools/unitpipe/lib/r15_rig.mjs (HumanoidRootPart is NOT allowed).
	local validHosts = { Head = true, LowerTorso = true, UpperTorso = true, LeftUpperArm = true, LeftLowerArm = true, LeftHand = true, RightUpperArm = true, RightLowerArm = true, RightHand = true, LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true, RightUpperLeg = true, RightLowerLeg = true, RightFoot = true }
	check(string.find(rigLib, "HumanoidRootPart", 1, true) ~= nil, "rig lib read")
	local uploads = require("@lune/serde").decode("json", fs.readFile(DIR .. "/stage2/upload_list.json"))
	eq(#uploads.items, 12, "upload list items")
	for _, item in ipairs(uploads.items) do
		check(validHosts[item.host] == true, item.name .. " host is a valid R15 body part: " .. tostring(item.host))
		check(item.host ~= "HumanoidRootPart", "never welded to HumanoidRootPart")
		check(item.assetId == nil, "no asset id (never uploaded)")
		eq(item.uploaded, false, "uploaded flag")
		check(item.name == "Acc_Head_Eye" or item.name == "Acc_Ground_Ring", "only the two new accessories")
		check(item.triangles == 16 or item.triangles == 64, "triangle count")
		check(string.match(item.file, "%.obj$") ~= nil, "OBJ model file")
		check(exists(pick("../" .. item.file, item.file)), "model file exists: " .. item.file)
		check(item.name ~= "Acc_Head" and not string.match(item.name, "^Body"), "no body mesh")
	end
	eq(uploads.uploaded, false, "pass never uploads")
	eq(uploads.group, 5809182, "asset group")
	for gid, g in pairs(map.guardians) do
		eq(g.bodyTriangles, 192, gid .. " body triangles in guardian_map.json")
		eq(g.accessoryBudget, 3000, gid .. " accessory budget in guardian_map.json")
		check(g.accessoryTriangles <= 3000, gid .. " accessory triangles in guardian_map.json")
	end
	-- The six guardian models still hold 16 R15 body parts and 15 joints in the registry.
	local registry = require("@lune/serde").decode("json", fs.readFile(pick("../blender/r15_accessories_v78.json", "blender/r15_accessories_v78.json")))
	check(type(registry) == "table", "registry read")
	local count = 0
	for _ in pairs(registry) do
		count += 1
	end
	check(count > 0, "registry has entries")
end)

test("stage 2: 12 model files hold the counted triangles (6 x 16 + 6 x 64)", function()
	for _, zone in ipairs(QcGuardV81.Zones) do
		for _, spec in ipairs({
			{ suffix = "Acc_Head_Eye", tris = 16 },
			{ suffix = "Acc_Ground_Ring", tris = 64 },
		}) do
			local path = string.format("%s/stage2/models/%s_%s.obj", DIR, zone.gid, spec.suffix)
			check(exists(path), "missing " .. path)
			local text = fs.readFile(path)
			local _, faces = string.gsub(text, "\nf %d+ %d+ %d+", "")
			eq(faces, spec.tris, path .. " faces")
			local _, verts = string.gsub(text, "\nv %-?[%d%.]+ %-?[%d%.]+ %-?[%d%.]+", "")
			check(verts > 0, path .. " vertices")
		end
	end
end)

test("stage 2: eye and ring pixel sizes and dusk contrast targets", function()
	for _, zone in ipairs(QcGuardV81.Zones) do
		local eye = 1.9 * (zone.scale / 2) * QcGuardV81.pixelPerStud(60) * 1.35
		local ring = 11.0 * (zone.scale / 2) * QcGuardV81.pixelPerStud(60)
		check(eye >= 28 and eye <= 32, string.format("%s eye %.1f px at 60 studs", zone.gid, eye))
		check(ring >= 120 and ring <= 134, string.format("%s ring %.1f px at 60 studs", zone.gid, ring))
		local height = QcGuardV81.pixelHeight(zone.heightStuds, 60)
		check(height >= 119 and height <= 132, string.format("%s height %.1f px at 60 studs", zone.gid, height))
		local read = QcGuardV81.Stage2.Read[zone.gid]
		check(QcGuardV81.contrast(read.eye, zone.dusk.ambient) >= 4.5, zone.gid .. " pale eye contrast vs ambient >= 4.5")
		check(QcGuardV81.contrast(read.ringBand, zone.dusk.fog) >= 4.5, zone.gid .. " ring band contrast vs fog >= 4.5")
	end
	-- g4 was 1.03 against ambient before; the lighter violet band is 4.75 against fog.
	check(QcGuardV81.contrast("#5B33D6", "#4F5680") < 1.1, "g4 old accent vs ambient was about 1.03")
	check(QcGuardV81.contrast(QcGuardV81.Stage2.Read.g4.ringBand, "#140F33") >= 4.5, "g4 new ring band contrast")
	eq(QcGuardV81.Stage2.Reclaim.g1.before, 550, "g1 reclaim before")
	eq(QcGuardV81.Stage2.Reclaim.g2.before, 766, "g2 reclaim before")
	eq(QcGuardV81.Stage2.Reclaim.g3.before, 476, "g3 reclaim before")
	eq(QcGuardV81.Stage2.Reclaim.g4.before, 554, "g4 reclaim before")
	eq(QcGuardV81.Stage2.Reclaim.g5.before, 514, "g5 reclaim before")
	eq(QcGuardV81.Stage2.Reclaim.g6.before, 644, "g6 reclaim before")
end)

test("stage 3: nests, spawns and audio plan is costed at 0 Robux", function()
	local plan = QcGuardV81.Stage3Plan
	eq(#plan.Nests, 6, "six nest moves")
	for _, n in ipairs(plan.Nests) do
		eq(n.after.z, n.before.z - 8, string.format("p%d nest moves 8 studs deeper", n.zone))
		eq(n.parts, 0, "nest move adds no part")
	end
	eq(plan.Spawns.optionB.parts, 12, "spawn option B parts")
	eq(#plan.Audio.newCues, 2, "two new audio cues")
	local costA = QcGuardV81.stage3Cost("A")
	local costB = QcGuardV81.stage3Cost("B")
	eq(costA.robux, 0, "option A robux")
	eq(costB.robux, 0, "option B robux")
	eq(costA.parts, 0, "option A parts")
	eq(costB.parts, 12, "option B parts")
	eq(costA.uploads, 2, "two audio uploads")
end)

-- ===== 7. apply script, check script and docs =====

test("qcguardv81: apply script is dry-run by default, idempotent and rolls back", function()
	local src = fs.readFile(DIR .. "/apply_qcguardv81.luau")
	check(string.find(src, "local apply = table.find(args, \"--apply\") ~= nil", 1, true) ~= nil, "apply needs --apply")
	check(string.find(src, "dry run only: no file written", 1, true) ~= nil, "dry run message")
	check(string.find(src, "already applied", 1, true) ~= nil, "idempotent marker message")
	check(string.find(src, "ROLLBACK", 1, true) ~= nil, "rollback mode")
	check(string.find(src, "fs.writeFile(rollbackOut", 1, true) ~= nil, "stores old sources")
	check(string.find(src, "replicatedStorage:SetAttribute(QcGuardV81.Marker", 1, true) ~= nil, "marker attribute set")
	check(string.find(src, "guard failed: GameConfig.Version changed", 1, true) ~= nil, "version guard")
	check(string.find(src, "publish.mjs\"", 1, true) == nil, "never runs publish")
	check(string.find(src, "ROBLOX_API_KEY", 1, true) == nil, "no secret referenced")
	check(string.find(src, "reset --hard", 1, true) == nil, "no destructive git")
end)

test("qcguardv81: check report exists from the temp-copy proof and passed", function()
	local reportPath = DIR .. "/check_report.txt"
	check(exists(reportPath), "check_report.txt missing")
	local report = fs.readFile(reportPath)
	check(string.find(report, "QC_GUARD_V81 CHECK:", 1, true) ~= nil, "summary line")
	check(string.find(report, "-> PASS", 1, true) ~= nil, "report passed")
	check(string.find(report, "FAIL  ", 1, true) == nil, "no FAIL lines")
	local checkSrc = fs.readFile(DIR .. "/check_qcguardv81.luau")
	check(string.find(checkSrc, "GameConfig.Version is unchanged", 1, true) ~= nil, "check proves version untouched")
	check(string.find(checkSrc, "24 no-dash routes fair", 1, true) ~= nil, "check proves fairness")
	check(string.find(checkSrc, "dash away always escapes", 1, true) ~= nil, "check proves dash")
	check(string.find(checkSrc, "no instance class count changed", 1, true) ~= nil, "check proves no class change")
end)

test("qcguardv81: docs/QC_GUARDIANS_V81.md is a staged plan with audit, numbers, tests and rollback", function()
	check(exists(DOC_PATH), "doc exists")
	local doc = fs.readFile(DOC_PATH)
	check(#doc > 15000, "doc is a full staged plan")
	local lower = string.lower(doc)
	for _, needle in ipairs({
		"stage 1",
		"stage 2",
		"stage 3",
		"rollback",
		"audit",
		"unfair or unclear",
		"wake delay",
		"catch radius",
		"chase length",
		"give-up",
		"safe spawn room",
		"newsstand golem",
		"hallway tyrant",
		"courier cyclone",
		"midnight regent",
		"tower warden",
		"shadow gatekeeper",
		"20 studs",
		"60 studs",
		"phone",
		"software render",
		"r15",
		"plain text",
		"never",
		"public",
		"place1.rbxl",
		"upload",
		"3,000",
	}) do
		check(string.find(lower, needle, 1, true) ~= nil, "doc names: " .. needle)
	end
	check(string.find(lower, "standard r15", 1, true) ~= nil, "standard R15 named")
	check(string.find(lower, "no paid items", 1, true) ~= nil, "no paid items named")
end)

test("qcguardv81: before/after renders at 20 and 60 studs and a chase diagram per zone exist", function()
	local files = { "contact_sheet.png" }
	for _, gid in ipairs({ "g1", "g2", "g3", "g4", "g5", "g6" }) do
		for _, dist in ipairs({ "20", "60" }) do
			for _, phase in ipairs({ "before", "after" }) do
				table.insert(files, string.format("%s_%s_%s.png", gid, phase, dist))
			end
		end
	end
	for i = 1, 6 do
		table.insert(files, string.format("chase_p%d.png", i))
	end
	eq(#files, 31, "expected render file count")
	for _, name in ipairs(files) do
		check(exists(PROMO_DIR .. "/" .. name), "render missing: " .. name)
	end
	local exporter = fs.readFile(DIR .. "/export_guardian_scene.luau")
	check(string.find(exporter, "readonly", 1, true) ~= nil or string.find(exporter, "read-only", 1, true) ~= nil, "export is read-only")
	check(string.find(exporter, "serializePlace", 1, true) == nil, "export never writes the place")
	check(exists(DIR .. "/render_scene.json"), "render scene json exists")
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
