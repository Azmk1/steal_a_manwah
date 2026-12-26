-- deeperchasev121_tests.luau: 0.121.0 Deeper Chase.
-- Checks the moved buried card distance and geometry, the honest chase outcomes and gap band,
-- the coins-per-second comparison, and the separate buried guardian speed and Z 340 growl.
-- Run from devtools/:  lune run tests/deeperchasev121_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local passed, failed = 0, 0
local failures = {}

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual, expected, tolerance, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
		error(string.format("%s: expected %.6f +- %.6f, got %s", label, expected, tolerance, tostring(actual)), 2)
	end
end

local function check(cond, label)
	if not cond then
		error(label, 2)
	end
end

local function contains(haystack, needle, label)
	if string.find(haystack, needle, 1, true) == nil then
		error((label or "source") .. ": missing '" .. needle .. "'", 2)
	end
end

local function countOf(haystack, needle)
	local count, start = 0, 1
	while true do
		local at = string.find(haystack, needle, start, true)
		if not at then
			break
		end
		count += 1
		start = at + #needle
	end
	return count
end

local GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
local CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
local TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
local SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
local function gameLogicRequire(name)
	if name == "GameConfig" then
		return GameConfig
	elseif name == "CardData" then
		return CardData
	elseif name == "TrailsLogic" then
		return TrailsLogic
	elseif name == "SummonsLogic" then
		return SummonsLogic
	end
	return nil
end
local GameLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameLogic.luau",
	sandbox({
		game = {
			GetService = function()
				return {
					WaitForChild = function(_, name)
						return name
					end,
				}
			end,
		},
		require = gameLogicRequire,
	})
)
local MovementMath = loadModule(OUT_DIR .. "ReplicatedStorage.MovementMath.luau", sandbox({}))

-- ===== Config and separate buried guardian speed =====
test("deeperchase 0.121.0 config and separate buried guardian speed", function()
	eq(GameConfig.Version, "0.124.0", "version")
	eq(GameConfig.StolenHatchCoinMultiplier, 2.5, "stolen hatch coin multiplier")
	eq(GameConfig.GuardianCardSpeed, 19.5, "buried guardian speed")
	eq(GameConfig.GuardianSpeed, 12, "stand-pack guardian speed stays 12")
	eq(GameConfig.GuardianWakeSeconds, 1.5, "stand-pack wake stays 1.5")
	eq(GameConfig.GuardianCardWakeSeconds, 0.5, "buried wake stays 0.5")
	eq(GameConfig.BuriedGrowlZ, 340, "last-stretch growl line Z 340")
	near(GameConfig.GuardianCardSpeed * (1 + GameConfig.OverdriveSpeedBonus), 22.425, 1e-9, "buried overdrive speed")
	near(GameConfig.GuardianSpeed * (1 + GameConfig.OverdriveSpeedBonus), 13.8, 1e-9, "stand overdrive speed unchanged")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local function guardianChaseSpeed(g)", "per-source speed helper")
	contains(gs, "return tonumber(GameConfig.GuardianCardSpeed) or GameConfig.GuardianSpeed", "buried speed uses GuardianCardSpeed")
	contains(gs, "return GameConfig.GuardianSpeed", "stand speed uses GuardianSpeed")
	contains(gs, "if g.cardCarried then", "per-source speed branch")
end)

-- ===== Place geometry =====
test("deeperchase 0.121.0 place: buried cards sit 61 studs inside each gate, off the stand-pack lane", function()
	local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local map = place:FindFirstChild("Workspace"):FindFirstChild("MapAdditions")
	check(map ~= nil, "MapAdditions exists")
	local buried = map:FindFirstChild("BuriedCards")
	check(buried ~= nil, "BuriedCards folder exists")
	local cardCount, glowCount = 0, 0
	for i = 1, 6 do
		local name = "BuriedCard_p" .. tostring(i)
		local part = buried:FindFirstChild(name)
		check(part ~= nil and part:IsA("BasePart"), "missing " .. name)
		cardCount += 1
		local pos = part.CFrame.Position
		local gateZ = GameConfig.GateZ[i]
		local zMin = GameConfig.ZoneTopZ - i * GameConfig.ZoneLengthZ
		local pastGate = gateZ - pos.Z
		near(pastGate, 61, 0.01, name .. " distance past gate")
		check(pastGate >= 55 and pastGate <= 65, name .. " inside 55-65 studs past gate")
		eq(pos.X, -195, name .. " X off the walking lane")
		check(pos.X < -186.5 or pos.X > -180.5, name .. " clear of the lane X -186.5..-180.5")
		check(pos.Z > zMin and pos.Z <= gateZ, name .. " inside the zone bounds")
		check(pos.Z < gateZ - 55, name .. " clear of the gate block")
		local glow = part:FindFirstChild("Glow")
		check(glow ~= nil and glow:IsA("BasePart"), "missing " .. name .. ".Glow")
		glowCount += 1
		local gpos = glow.CFrame.Position
		near(gpos.X, pos.X, 0.01, name .. ".Glow X")
		near(gpos.Z, pos.Z, 0.01, name .. ".Glow Z")
	end
	eq(cardCount, 6, "six buried card parts")
	eq(glowCount, 6, "six Glow children")
end)

-- ===== Chase simulation =====
test("deeperchase 0.121.0 chase: walk caught at Grip 0, 2, 4 and sprint escapes with 3 to 11 studs", function()
	local startX, startZ = -188, 305
	local homeX, homeZ = -161.5, 358
	local safeZ = GameConfig.SafeZoneZ
	local gateZ = GameConfig.GateZ[1]
	local catchRadius = GameConfig.GuardianCatchRadius
	local wake = GameConfig.GuardianCardWakeSeconds
	local chaseSpeed = GameConfig.GuardianCardSpeed
	local function simulate(baseSpeed, grip)
		local slow = GameLogic.carrySlowPercent({
			units = { { uid = 1, cardId = "p1-01", rank = 1 } },
			upgrades = { Grip = grip },
		})
		local playerSpeed = baseSpeed * (1 - slow / 100)
		local px, pz = startX, startZ
		local gx, gz = homeX, homeZ
		local dt = 1 / 600
		local t = 0
		while t < 20 do
			t += dt
			if t > wake then
				local dx, dz = px - gx, pz - gz
				local d = math.sqrt(dx * dx + dz * dz)
				if d > 1e-9 then
					local step = math.min(d, chaseSpeed * dt)
					gx += dx / d * step
					gz += dz / d * step
				end
			end
			pz = startZ + playerSpeed * t
			if t > wake then
				local d = math.sqrt((px - gx) ^ 2 + (pz - gz) ^ 2)
				if pz >= safeZ then
					return "escaped", pz, d, gx, gz
				end
				if d <= catchRadius then
					return "caught", pz, d, gx, gz
				end
			end
		end
		return "timeout", pz, 999, gx, gz
	end
	local caughtZ = {}
	for _, grip in ipairs({ 0, 2, 4 }) do
		local result, z = simulate(GameConfig.WalkSpeed, grip)
		eq(result, "caught", "walk Grip " .. grip .. " is caught")
		check(z < gateZ, "walk Grip " .. grip .. " caught before gate")
		check(z > startZ, "walk Grip " .. grip .. " caught after leaving the card")
		caughtZ[grip] = z
	end
	check(caughtZ[0] < caughtZ[2] and caughtZ[2] < caughtZ[4], "higher Grip survives deeper before the catch")
	local sprintSpeed = MovementMath.sprintSpeed(GameConfig.WalkSpeed)
	local gaps = {}
	for _, grip in ipairs({ 0, 2, 4 }) do
		local result, escapedZ, distanceAtSafe = simulate(sprintSpeed, grip)
		eq(result, "escaped", "sprint Grip " .. grip .. " escapes")
		check(escapedZ >= safeZ, "sprint Grip " .. grip .. " reaches Safe Zone line")
		check(distanceAtSafe > catchRadius, "sprint Grip " .. grip .. " clears catch radius")
		check(distanceAtSafe >= 2, "sprint Grip " .. grip .. " escapes with at least 2 studs")
		gaps[grip] = distanceAtSafe
	end
	near(gaps[0], 3.08, 0.15, "sprint Grip 0 gap")
	near(gaps[2], 7.72, 0.15, "sprint Grip 2 gap")
	near(gaps[4], 11.10, 0.15, "sprint Grip 4 gap")
	check(gaps[0] >= 2 and gaps[0] <= 8, "sprint Grip 0 gap is in the 2-8 stud band")
	check(gaps[2] >= 2 and gaps[2] <= 8, "sprint Grip 2 gap is in the 2-8 stud band")
	print(string.format(
		"DEEPER CHASE walk caught at Z %.1f / %.1f / %.1f | sprint gaps at Z380: %.2f / %.2f / %.2f studs",
		caughtZ[0], caughtZ[2], caughtZ[4], gaps[0], gaps[2], gaps[4]
	))
end)

-- ===== Coins per second =====
test("deeperchase 0.121.0 coins/s: loop 62.12 s walk / 43.40 s sprint, 2.5x hatch coins vs stand pack", function()
	local incomes = { Common = 1, Rare = 1.5, Epic = 3, Legendary = 7, Mythic = 15 }
	local mult = GameConfig.RankMultipliers
	local function deltaFor(k, income)
		local before = if k <= 0 then 0 else income * mult[math.min(k, GameConfig.MaxCardRank)]
		local after = income * mult[math.min(k + 1, GameConfig.MaxCardRank)]
		return after - before
	end
	local commonDelta = 0
	for k = 0, 3 do
		local choose = ({ 1, 3, 3, 1 })[k + 1]
		local p = choose * math.pow(1 / 3, k) * math.pow(2 / 3, 3 - k)
		commonDelta += p * deltaFor(k, incomes.Common)
	end
	local rareDelta = 0.25 * deltaFor(0, incomes.Rare) + 0.5 * deltaFor(1, incomes.Rare) + 0.25 * deltaFor(2, incomes.Rare)
	local epicDelta = 0.25 * deltaFor(0, incomes.Epic) + 0.5 * deltaFor(1, incomes.Epic) + 0.25 * deltaFor(2, incomes.Epic)
	local stolenCardEv = 3 * commonDelta
		+ 2 * rareDelta
		+ 2 * epicDelta
		+ deltaFor(1, incomes.Legendary)
		+ deltaFor(1, incomes.Mythic)
	local function packCardDelta(poolSize, draws, income)
		local dist = {}
		for k = 0, draws do
			local p = 0
			if draws == 3 and poolSize == 3 then
				p = ({ 1, 3, 3, 1 })[k + 1] * math.pow(1 / 3, k) * math.pow(2 / 3, 3 - k)
			elseif draws == 2 and poolSize == 2 then
				p = ({ 1, 2, 1 })[k + 1] * 0.25
			elseif draws == 1 and poolSize == 1 then
				p = if k == 1 then 1 else 0
			end
			dist[k] = p
		end
		local function cardIncome(copies, inc)
			if copies <= 0 then
				return 0
			end
			return inc * mult[math.min(copies, GameConfig.MaxCardRank)]
		end
		local total = 0
		for x = 0, draws do
			for y = 0, draws do
				total += dist[x] * dist[y] * (cardIncome(x + y, income) - cardIncome(x, income))
			end
		end
		return total
	end
	local standCardEv = 3 * packCardDelta(3, 3, incomes.Common)
		+ 2 * packCardDelta(2, 2, incomes.Rare)
		+ 2 * packCardDelta(2, 2, incomes.Epic)
		+ packCardDelta(1, 1, incomes.Legendary)
		+ packCardDelta(1, 1, incomes.Mythic)
	local odds = { Common = 66.5, Rare = 25, Epic = 6, Legendary = 1.5, Mythic = 1.0 }
	local unitEv = (odds.Common / 100 / 3) * (2 * 3 * mult[2] - 3)
		+ (odds.Common / 100 * 2 / 3) * 1
		+ (odds.Rare / 100) * 1.5
		+ (odds.Epic / 100) * 3
		+ (odds.Legendary / 100) * 7
		+ (odds.Mythic / 100) * 15
	local stealEv = stolenCardEv + unitEv
	local coinEv = GameLogic.stolenHatchCoinBonus("Common") * (odds.Common / 100)
		+ GameLogic.stolenHatchCoinBonus("Rare") * (odds.Rare / 100)
		+ GameLogic.stolenHatchCoinBonus("Epic") * (odds.Epic / 100)
		+ GameLogic.stolenHatchCoinBonus("Legendary") * (odds.Legendary / 100)
		+ GameLogic.stolenHatchCoinBonus("Mythic") * (odds.Mythic / 100)
	local stealWalk = stealEv / 62.12
	local stealSprint = stealEv / 43.40
	local standWalk = standCardEv / 48
	local standSprint = standCardEv / 32
	near(stealEv, 11.65, 0.05, "steal income EV")
	near(coinEv, 368.75, 0.01, "2.5x stolen hatch coin EV")
	near(stealWalk, 0.1876, 0.001, "steal walk coins/s")
	near(stealSprint, 0.2685, 0.001, "steal sprint coins/s")
	near(standWalk, 0.1860, 0.001, "stand walk coins/s")
	near(standSprint, 0.2790, 0.001, "stand sprint coins/s")
	check(stealWalk > standWalk, "steal walking slightly beats stand pack")
	check(stealSprint < standSprint, "steal sprinting is slightly below stand pack after the move")
	check(coinEv >= 368.75 - 0.01, "2.5x hatch coin bonus raises the per-loop coin reward")
	-- Total per-loop rate including the hatch coin bonus: 17.59 walk / 20.15 sprint.
	near(stealEv + coinEv / 62.12, 17.59, 0.02, "steal walk with hatch coin bonus")
	near(stealEv + coinEv / 43.40, 20.15, 0.02, "steal sprint with hatch coin bonus")
	print(string.format(
		"DEEPER CHASE EV steal=%.4f/s coin=%.2f | walk %.4f/s sprint %.4f/s | stand %.4f/s %.4f/s",
		stealEv, coinEv, stealWalk, stealSprint, standWalk, standSprint
	))
end)

-- ===== Last-stretch growl =====
test("deeperchase 0.121.0 growl: existing guardian_growl plays on chase start, overdrive and at Z 340", function()
	eq(GameConfig.BuriedGrowlZ, 340, "growl line config")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local function buriedGrowlLineZ(zone)", "growl line helper")
	contains(gs, "return GameConfig.GateZ[zone] - (GameConfig.GateZ[1] - GameConfig.BuriedGrowlZ)", "zone growl line")
	contains(gs, "buriedGrowlSent = false", "growl flag reset")
	contains(gs, "g.cardCarried == true and not g.buriedGrowlSent and targetPos.Z >= buriedGrowlLineZ(zone)", "Z 340 trigger")
	contains(gs, "g.buriedGrowlSent = true", "growl sent once per chase")
	eq(countOf(gs, 'audioCue(p, "guardian_growl", g.pos)'), 3, "three existing growl calls: chase start, overdrive, Z 340")
	local feel = readExtracted("ReplicatedStorage.FeelLogic.luau")
	contains(feel, 'chase_start = { "guardian_growl" }', "chase start still uses guardian_growl")
end)

local total = passed + failed
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, failure in ipairs(failures) do
		print("FAILED: " .. failure)
	end
	process.exit(1)
end
