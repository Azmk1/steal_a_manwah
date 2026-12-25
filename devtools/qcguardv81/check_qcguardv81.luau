--!strict
-- check_qcguardv81.luau: read-only proof for the Guardian QC pass V81 (stage 1).
-- Run from the repo root (or devtools/):
--   lune run devtools/qcguardv81/check_qcguardv81.luau --baseline /tmp/place_before.rbxl --place /tmp/place_after.rbxl
-- Defaults: --baseline Place1.rbxl, --place Place1.rbxl.
-- Proves:
--   * marker ReplicatedStorage.QcGuardV81 = "V81-QC"; GameConfig.Version unchanged
--   * GameConfig and GameServer after sources equal the staged data transform (5 edits)
--   * stage 1 numbers load from the after GameConfig and match QcGuardV81.ExpectedAfter
--   * the old numbers (wake 1, speed 14, catch 3.5) are gone; untouched numbers are unchanged
--   * every no-dash route is fair after stage 1 and a dash away always escapes
--   * stage 2 accessory totals stay under the 3,000-triangle cap and the R15 body stays 192
--   * no other script source, part, GUI, class, asset id or rig changes
-- Exit code 0 = PASS, 1 = FAIL. Writes devtools/qcguardv81/check_report.txt only.

local fs = require("@lune/fs")
local process = require("@lune/process")

local PlaceV81 = require("../perfv81/PlaceV81")
local QcGuardV81 = require("./QcGuardV81")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function pick(path: string): string
	if fs.metadata(path) then
		return path
	end
	if fs.metadata("../" .. path) then
		return "../" .. path
	end
	return path
end

local baselinePath = flag("--baseline") or pick("Place1.rbxl")
local afterPath = flag("--place") or pick("Place1.rbxl")
local outDir = pick("devtools/qcguardv81")
local reportPath = outDir .. "/check_report.txt"

local passed, failed = 0, 0
local lines: { string } = {}
local function check(cond: any, msg: string)
	if cond then
		passed += 1
		table.insert(lines, "PASS  " .. msg)
	else
		failed += 1
		table.insert(lines, "FAIL  " .. msg)
	end
end

local baseGame = PlaceV81.readPlace(baselinePath)
local afterGame = PlaceV81.readPlace(afterPath)

local function scriptSource(game: any, path: string): string?
	local inst = PlaceV81.resolveDot(game, path)
	if inst == nil then
		return nil
	end
	local ok, source = pcall(function()
		return (inst :: any).Source
	end)
	if ok and type(source) == "string" then
		return source
	end
	return nil
end

local function sourceMap(game: any): { [string]: string }
	local map: { [string]: string } = {}
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			local ok, source = pcall(function()
				return (d :: any).Source
			end)
			if ok and type(source) == "string" then
				map[PlaceV81.fullName(game, d)] = source
			end
		end
	end
	return map
end

local function classCounts(game: any): { [string]: number }
	local counts: { [string]: number } = {}
	for _, d in ipairs(game:GetDescendants()) do
		counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	end
	return counts
end

local baseSources = sourceMap(baseGame)
local afterSources = sourceMap(afterGame)
local afterRoot = afterGame:GetService("ReplicatedStorage")
local afterMarker = afterRoot:GetAttribute(QcGuardV81.Marker)

-- ===== 1. marker, version, script diff =====
check(afterMarker == QcGuardV81.MarkerValue, string.format("marker ReplicatedStorage.%s = %s (got %s)", QcGuardV81.Marker, QcGuardV81.MarkerValue, tostring(afterMarker)))

local changedScripts: { string } = {}
for path, src in pairs(afterSources) do
	if baseSources[path] ~= src then
		table.insert(changedScripts, path)
	end
end
table.sort(changedScripts)
check(
	#changedScripts == 2
		and changedScripts[1] == "ReplicatedStorage.GameConfig"
		and changedScripts[2] == "ServerScriptService.GameServer",
	string.format("exactly 2 script sources changed: %s", table.concat(changedScripts, ", "))
)

local baseConfig = baseSources["ReplicatedStorage.GameConfig"] or ""
local afterConfig = afterSources["ReplicatedStorage.GameConfig"] or ""
local baseServer = baseSources["ServerScriptService.GameServer"] or ""
local afterServer = afterSources["ServerScriptService.GameServer"] or ""

local baseVersion = string.match(baseConfig, 'GameConfig%.Version%s*=%s*"([^"]+)"')
local afterVersion = string.match(afterConfig, 'GameConfig%.Version%s*=%s*"([^"]+)"')
check(baseVersion ~= nil and baseVersion == afterVersion, string.format("GameConfig.Version is unchanged (%s)", tostring(afterVersion)))

-- ===== 2. after sources equal the staged transform =====
local baseTransformConfig = QcGuardV81.transformTarget(baseConfig, "GameConfig")
local baseTransformServer = QcGuardV81.transformTarget(baseServer, "GameServer")
check(baseTransformConfig == afterConfig, "GameConfig after source equals the staged data transform")
check(baseTransformServer == afterServer, "GameServer after source equals the staged data transform")
local _, applyAgainConfig, skipAgainConfig = QcGuardV81.transformTarget(afterConfig, "GameConfig")
local _, applyAgainServer, skipAgainServer = QcGuardV81.transformTarget(afterServer, "GameServer")
check(applyAgainConfig == 0 and applyAgainServer == 0, "second transform changes 0 edits (idempotent)")
check(skipAgainConfig + skipAgainServer == #QcGuardV81.Edits, string.format("all %d edits are present exactly once", #QcGuardV81.Edits))
check(QcGuardV81.stateOf(afterConfig, afterServer) == "applied", "after place is fully applied (no partial state)")

-- ===== 3. numbers in the after GameConfig =====
local function loadPure(source: string, label: string): any
	local chunk, err = loadstring(source, "@" .. label)
	if chunk == nil then
		error("could not compile " .. label .. ": " .. tostring(err))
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
local okLoad, configModule = pcall(loadPure, afterConfig, "after.GameConfig")
check(okLoad and type(configModule) == "table", "after GameConfig loads as Luau")
if okLoad and type(configModule) == "table" then
	local C = configModule
	local A = QcGuardV81.ExpectedAfter
	local function near(actual: any, expected: number): boolean
		return type(actual) == "number" and math.abs(actual - expected) <= 1e-9
	end
	check(near(C.GuardianWakeSeconds, A.GuardianWakeSeconds), string.format("after GuardianWakeSeconds = %s", tostring(C.GuardianWakeSeconds)))
	check(near(C.GuardianSpeed, A.GuardianSpeed), string.format("after GuardianSpeed = %s", tostring(C.GuardianSpeed)))
	check(near(C.GuardianCatchRadius, A.GuardianCatchRadius), string.format("after GuardianCatchRadius = %s", tostring(C.GuardianCatchRadius)))
	check(near(C.GuardianChaseSeconds, A.GuardianChaseSeconds), string.format("after GuardianChaseSeconds = %s", tostring(C.GuardianChaseSeconds)))
	check(near(C.GuardianGiveUpDistance, A.GuardianGiveUpDistance), string.format("after GuardianGiveUpDistance = %s", tostring(C.GuardianGiveUpDistance)))
	check(near(C.GuardianSafeSpawnRoom, A.GuardianSafeSpawnRoom), string.format("after GuardianSafeSpawnRoom = %s", tostring(C.GuardianSafeSpawnRoom)))
	check(near(C.GetawaySeconds, 12), "GetawaySeconds stays 12")
	check(near(C.OverdriveSpeedBonus, 0.15), "OverdriveSpeedBonus stays 0.15")
	check(near(C.WalkSpeed, 16), "WalkSpeed stays 16")
	check(near(C.CarrySlowPercent, 20), "CarrySlowPercent stays 20")
	check(near(C.SafeZoneZ, 380), "SafeZoneZ stays 380")
	check(near(C.GuardianNestSideOffset, 22) and near(C.GuardianNestBackOffset, 4), "nest offsets stay 22 / 4")
end

-- ===== 4. GameServer chase guard =====
check(string.find(afterServer, "local function guardianInSafeSpawnRoom(pos)", 1, true) ~= nil, "GameServer has the safe spawn room helper")
check(string.find(afterServer, "elseif catchDistance >= GameConfig.GuardianGiveUpDistance then", 1, true) ~= nil, "GameServer gives up at the give-up distance")
check(string.find(afterServer, "if (now - g.chaseStart) >= GameConfig.GuardianChaseSeconds then", 1, true) ~= nil, "GameServer gives up at the chase length")
check(string.find(afterServer, "and not guardianInSafeSpawnRoom(targetPos)", 1, true) ~= nil, "GameServer never catches inside the safe spawn room")
check(string.find(afterServer, "MovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable)", 1, true) ~= nil, "catch still uses canGuardianCatch with the new radius")
check(string.find(afterServer, "MovementMath.isDodgeInvulnerable(p:GetAttribute(\"DodgeIFrameStart\"), now)", 1, true) ~= nil, "dash i-frames are still checked")
check(string.find(afterServer, "g.wakeAt = os.clock() + GameConfig.GuardianWakeSeconds", 1, true) ~= nil, "wake still uses GuardianWakeSeconds")

-- ===== 5. fairness proof on the after numbers =====
local fairRows = QcGuardV81.fairnessTable(QcGuardV81.Profiles.after)
local fairOk, fairBad = 0, 0
for _, row in ipairs(fairRows) do
	local n = row.noDash
	if n.escaped and (n.exitCause == "giveup" or n.gapAtExit >= QcGuardV81.FairGapStuds) then
		fairOk += 1
	else
		fairBad += 1
	end
	if row.withDash.escaped then
		fairOk += 1
	else
		fairBad += 1
	end
end
check(fairOk == 48 and fairBad == 0, string.format("after: 24 no-dash routes fair and 24 first-dash routes escape (%d ok, %d bad)", fairOk, fairBad))
local sweepLive = QcGuardV81.dashEscapeSweep(QcGuardV81.Profiles.after, QcGuardV81.Live)
local sweepPlan = QcGuardV81.dashEscapeSweep(QcGuardV81.Profiles.after, QcGuardV81.DashPlan)
local catched = 0
for _, r in ipairs(sweepLive) do
	if not r.escaped then
		catched += 1
	end
end
for _, r in ipairs(sweepPlan) do
	if not r.escaped then
		catched += 1
	end
end
check(catched == 0, string.format("after: dash away always escapes (live dash 50, plan dash 60; %d caught)", catched))

-- ===== 6. stage 2 triangles and R15 body =====
local triOk = true
for _, z in ipairs(QcGuardV81.Zones) do
	local t = QcGuardV81.stage2Totals(z.gid)
	if t.afterTotal > 3000 or t.bodyTriangles ~= 192 then
		triOk = false
	end
end
check(triOk, "stage 2: every guardian stays <= 3000 accessory triangles with the 192-tri R15 body")

-- ===== 7. no other place change =====
local baseClasses = classCounts(baseGame)
local afterClasses = classCounts(afterGame)
local classDiff = false
for name, count in pairs(afterClasses) do
	if baseClasses[name] ~= count then
		classDiff = true
	end
end
for name, count in pairs(baseClasses) do
	if afterClasses[name] ~= count then
		classDiff = true
	end
end
check(not classDiff, "no instance class count changed (no new part, GUI, mesh or rig)")
local baseParts, afterParts = 0, 0
for _, d in ipairs(baseGame:GetDescendants()) do
	if d:IsA("BasePart") then
		baseParts += 1
	end
end
for _, d in ipairs(afterGame:GetDescendants()) do
	if d:IsA("BasePart") then
		afterParts += 1
	end
end
check(baseParts == afterParts, string.format("BasePart count unchanged (%d -> %d)", baseParts, afterParts))
local baseAssetIds = 0
for _, src in pairs(baseSources) do
	local _, n = string.gsub(src, "rbxassetid://", "")
	baseAssetIds += n
end
local afterAssetIds = 0
for _, src in pairs(afterSources) do
	local _, n = string.gsub(src, "rbxassetid://", "")
	afterAssetIds += n
end
check(baseAssetIds == afterAssetIds, string.format("asset id count in scripts unchanged (%d)", afterAssetIds))

-- ===== report =====
local summary = string.format("QC_GUARD_V81 CHECK: %d passed, %d failed -> %s", passed, failed, if failed == 0 then "PASS" else "FAIL")
table.insert(lines, summary)
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
for _, line in ipairs(lines) do
	print(line)
end
if failed > 0 then
	process.exit(1)
end
process.exit(0)
