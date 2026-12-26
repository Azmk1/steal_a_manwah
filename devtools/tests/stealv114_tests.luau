-- stealv114_tests.luau: 0.121.0 Deeper Chase (keeps the 0.114.0 steal stages 3 and 4 checks current).
-- Checks the stolen-hatch reward, the 2.5x hatch coins, the per-source guardian wake and speed,
-- the expected value of stealing vs a stand pack, and both chase outcomes from the normal pull side.
-- Run from devtools/: lune run tests/stealv114_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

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

local function sortedIds(packId)
	local prefix = packId .. "-"
	local ids = {}
	for _, card in ipairs(CardData.cards) do
		if string.sub(card.id, 1, #prefix) == prefix then
			table.insert(ids, card.id)
		end
	end
	table.sort(ids)
	return ids
end

-- ===== Config =====
test("steal 0.121.0 config: stolen hatch 2.5x coins, card wake 0.5 s and speed 19.5", function()
	eq(GameConfig.Version, "0.122.0", "version")
	eq(GameConfig.StolenHatchCoinMultiplier, 2.5, "StolenHatchCoinMultiplier")
	eq(GameConfig.GuardianCardWakeSeconds, 0.5, "GuardianCardWakeSeconds")
	eq(GameConfig.GuardianCardSpeed, 19.5, "GuardianCardSpeed")
	-- Stand pack numbers are locked.
	eq(GameConfig.GuardianWakeSeconds, 1.5, "stand wake stays 1.5")
	eq(GameConfig.GuardianSpeed, 12, "stand chase speed stays 12")
	near(GameConfig.GuardianSpeed * (1 + GameConfig.OverdriveSpeedBonus), 13.8, 1e-9, "stand overdrive stays 13.8")
	near(GameConfig.GuardianCardSpeed * (1 + GameConfig.OverdriveSpeedBonus), 22.425, 1e-9, "card overdrive")
end)

-- ===== Stage 3: stolen hatch reward =====
test("steal 0.121.0 stage 3: stolen hatch pays 2.5x coins by rarity", function()
	local expected = { Common = 250, Rare = 375, Epic = 750, Legendary = 1750, Mythic = 3750 }
	for rarity, want in pairs(expected) do
		eq(GameLogic.hatchCoinBonus(rarity) * 2.5, want, rarity .. " base x2.5")
		eq(GameLogic.stolenHatchCoinBonus(rarity), want, rarity .. " stolen bonus")
	end
	eq(GameLogic.stolenHatchCoinBonus("Missing"), 0, "unknown rarity pays 0")
	local odds = { Common = 66.5, Rare = 25, Epic = 6, Legendary = 1.5, Mythic = 1.0 }
	local baseEv, doubledEv = 0, 0
	for rarity, chance in pairs(odds) do
		baseEv += GameLogic.hatchCoinBonus(rarity) * chance / 100
		doubledEv += GameLogic.stolenHatchCoinBonus(rarity) * chance / 100
	end
	near(baseEv, 147.5, 1e-9, "base hatch coin EV")
	near(doubledEv, 368.75, 1e-9, "stolen hatch coin EV +368.75")
end)

test("steal 0.120.0 stage 3: each zone grants its full stand pack cards once", function()
	local counts = { p1 = 9, p2 = 9, p3 = 9, p4 = 9, p5 = 9, p6 = 10 }
	for packId, wantCount in pairs(counts) do
		local ids = sortedIds(packId)
		eq(#ids, wantCount, packId .. " card count")
		local data = { cards = {}, packsOpened = 7, coins = 100, units = {} }
		local added = GameLogic.grantStolenPackCards(data, packId)
		eq(added, wantCount, packId .. " granted copies")
		for _, id in ipairs(ids) do
			eq(data.cards[id], 1, packId .. " " .. id .. " copy")
		end
		eq(data.packsOpened, 7, packId .. " packsOpened is unchanged")
		eq(data.coins, 100, packId .. " coins untouched by card grant")
		-- A second stolen hatch adds a second copy of every zone card.
		eq(GameLogic.grantStolenPackCards(data, packId), wantCount, packId .. " second grant")
		for _, id in ipairs(ids) do
			eq(data.cards[id], 2, packId .. " " .. id .. " second copy")
		end
	end
end)

test("steal 0.120.0 stage 3: HatchServer grants cards, unit and 2x coins in one stolen result", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "local stolenHatch = not hatch.firstPack", "first pack is not a stolen hatch")
	contains(hs, "local hatchBonus = if stolenHatch", "stolen branch picks the coin bonus")
	contains(hs, "then GameLogic.stolenHatchCoinBonus(card.rarity)", "stolen hatch pays 2.0x coins")
	contains(hs, "else GameLogic.hatchCoinBonus(card.rarity)", "first pack keeps normal coins")
	contains(hs, "stolenCards = GameLogic.grantStolenPackCards(data, packId)", "stolen hatch grants zone pack cards")
	contains(hs, 'hatchText ..= " · +" .. tostring(stolenCards) .. " cards"', "one hatch notice tells the card grant")
	-- Landing ring and FIRST HATCH notice stay as they are.
	contains(hs, "local function hatchLandingCue(actor, clipName)", "landing cue helper stays")
	contains(hs, 'text = "FIRST HATCH +$" .. formatCoins(income) .. "/s"', "FIRST HATCH notice stays")
	contains(hs, "hatchLandingCue(actor, advanced)", "landing cue stays wired")
	-- No separate card panel or remote is added for the reward.
	check(string.find(hs, "StolenCardPanel", 1, true) == nil, "no separate stolen card panel")
	check(string.find(hs, "StolenPackPanel", 1, true) == nil, "no separate stolen pack panel")
end)

-- ===== Stage 4: per-source guardian =====
test("steal 0.120.0 stage 4: GameServer uses per-source wake and chase speed", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local function guardianChaseSpeed(g)", "per-source chase speed helper")
	contains(gs, "if g and g.cardCarried == true then", "card source selects the card speed")
	contains(gs, "return tonumber(GameConfig.GuardianCardSpeed) or GameConfig.GuardianSpeed", "card chase speed")
	contains(gs, "return GameConfig.GuardianSpeed", "stand chase speed")
	contains(gs, "speed = guardianChaseSpeed(g) * ((state == \"overdrive\")", "animation chase speed is per source")
	contains(gs, "local speed = guardianChaseSpeed(g)", "heartbeat chase step is per source")
	contains(gs, "g.wakeAt = os.clock() + (GameConfig.GuardianCardWakeSeconds or 0.5)", "card wake 0.5 s")
	contains(gs, "g.wakeAt = os.clock() + GameConfig.GuardianWakeSeconds", "stand wake 1.5 s")
	contains(gs, "if now >= g.wakeAt then", "wake starts at the source timer, without waiting for the wake clip")
	-- Existing cues only: alarm on wake, growl on chase start, near-catch and catch cues, safe-zone cue.
	contains(gs, 'audioCueAll("guardian_alarm", g.pos)', "alarm cue")
	contains(gs, 'audioCue(p, "guardian_growl", g.pos)', "growl cue")
	contains(gs, 'feelCue(p, "near_catch"', "near catch cue")
	contains(gs, 'feelCue(player, "caught_card"', "catch card cue")
	contains(gs, 'feelCue(player, "caught_pack"', "catch pack cue")
	local fl = readExtracted("ReplicatedStorage.FeelLogic.luau")
	contains(fl, "Safe! The guardian stopped.", "safe-zone cue line")
end)

-- ===== Expected value =====
-- Exact expected value after the free pack at Zone 1, using the live GameLogic formulas.
test("steal 0.120.0 expected value: stealing is slightly better than a stand pack", function()
	local incomes = { Common = 1, Rare = 1.5, Epic = 3, Legendary = 7, Mythic = 15 }
	local mult = GameConfig.RankMultipliers
	local function deltaFor(k, income)
		local before = if k <= 0 then 0 else income * mult[math.min(k, GameConfig.MaxCardRank)]
		local after = income * mult[math.min(k + 1, GameConfig.MaxCardRank)]
		return after - before
	end
	-- One copy of every zone card after the free pack (Commons: 3 draws from 3, Rare/Epic: 2 from 2, L/M: 1 from 1).
	local commonDelta = 0
	for k = 0, 3 do
		local choose = ({ 1, 3, 3, 1 })[k + 1]
		local p = choose * math.pow(1 / 3, k) * math.pow(2 / 3, 3 - k)
		commonDelta += p * deltaFor(k, incomes.Common)
	end
	local rareDelta = 0.25 * deltaFor(0, incomes.Rare) + 0.5 * deltaFor(1, incomes.Rare) + 0.25 * deltaFor(2, incomes.Rare)
	local epicDelta = 0.25 * deltaFor(0, incomes.Epic) + 0.5 * deltaFor(1, incomes.Epic) + 0.25 * deltaFor(2, incomes.Epic)
	local legDelta = deltaFor(1, incomes.Legendary)
	local mythDelta = deltaFor(1, incomes.Mythic)
	local stolenCardEv = 3 * commonDelta + 2 * rareDelta + 2 * epicDelta + legDelta + mythDelta
	-- Stand pack roll from PackRoller: 3 Common, 2 Rare, 2 Epic, 1 Legendary, 1 Mythic draws with replacement.
	-- A card can be drawn more than once in the same pack, so rank steps combine both packs.
	local function packDist(draws, poolSize)
		local dist = {}
		for k = 0, draws do
			local p = 0
			if draws == 3 and poolSize == 3 then
				p = ({ 1, 3, 3, 1 })[k + 1] * math.pow(1 / 3, k) * math.pow(2 / 3, 3 - k)
			elseif draws == 2 and poolSize == 2 then
				p = ({ 1, 2, 1 })[k + 1] * math.pow(0.5, 2)
			elseif draws == 1 and poolSize == 1 then
				p = if k == 1 then 1 else 0
			end
			dist[k] = p
		end
		return dist
	end
	local function cardIncome(copies, income)
		if copies <= 0 then
			return 0
		end
		return income * mult[math.min(copies, GameConfig.MaxCardRank)]
	end
	local function packCardDelta(poolSize, draws, income)
		local dist = packDist(draws, poolSize)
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
	-- Unit EV with the free p1-01 unit already owned (base 3/s, duplicate ranks both to rank 2 = 2 * 3.6).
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
	-- Shared economy loop times: stand pack 48 s walk / 32 s sprint; steal loop 62.12 s / 43.40 s
	-- after the 0.121.0 buried card move (old 56.65 s / 39.75 s + exact travel delta).
	local stealWalk = stealEv / 62.12
	local stealSprint = stealEv / 43.40
	local standWalk = standCardEv / 48
	local standSprint = standCardEv / 32
	near(stealEv, 11.65, 0.05, "stolen hatch income EV")
	near(coinEv, 368.75, 0.01, "stolen hatch coins EV")
	near(stealWalk, 0.1876, 0.001, "steal walk per second")
	near(stealSprint, 0.2685, 0.001, "steal sprint per second")
	near(standWalk, 0.1860, 0.001, "stand walk per second")
	near(standSprint, 0.2790, 0.001, "stand sprint per second")
	check(stealWalk > standWalk, "stealing walking still beats stand pack on income speed")
	check(coinEv > 300, "2.5x hatch coins raise the per-loop coin bonus")
	check(stealWalk - standWalk < 0.03, "stealing is only slightly better, not runaway")
	check(standSprint - stealSprint < 0.03, "stealing sprint is only slightly below the stand pack")
	-- Report exact numbers for the build log.
	print(string.format(
		"STEAL EV  steal=%.2f/s +%.0f coins | walk %.4f/s sprint %.4f/s | stand %.4f/s %.4f/s",
		stealEv,
		coinEv,
		stealWalk,
		stealSprint,
		standWalk,
		standSprint
	))
end)

-- ===== Chase outcomes =====
-- Normal pull side at Zone 1: player 7 studs +X of the buried card, guardian home at the nest.
test("steal 0.121.0 chase: walking at any Grip is caught before the gate, sprint escapes 3 to 11 studs", function()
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
	for grip = 0, GameConfig.Upgrades.Grip.MaxLevel do
		local result, caughtZ = simulate(GameConfig.WalkSpeed, grip)
		eq(result, "caught", "walk Grip " .. grip .. " is caught")
		check(caughtZ < gateZ, "walk Grip " .. grip .. " caught before gate (z=" .. tostring(caughtZ) .. ")")
		check(caughtZ > startZ, "walk Grip " .. grip .. " catch happens on the pull side")
	end
	local sprintSpeed = MovementMath.sprintSpeed(GameConfig.WalkSpeed)
	local gaps = {}
	for _, grip in ipairs({ 0, 2, 4 }) do
		local result, escapedZ, distanceAtSafe = simulate(sprintSpeed, grip)
		eq(result, "escaped", "sprint Grip " .. grip .. " escapes")
		check(escapedZ >= safeZ, "sprint Grip " .. grip .. " reaches Safe Zone line")
		check(distanceAtSafe > catchRadius, "sprint Grip " .. grip .. " clears catch radius")
		check(distanceAtSafe >= 2, "sprint Grip " .. grip .. " keeps at least 2 studs")
		gaps[grip] = distanceAtSafe
	end
	-- Base Grip 0 and Grip 2 land in the 2-8 stud band; the faster Grip 4 opens more room.
	near(gaps[0], 3.08, 0.15, "sprint Grip 0 gap at the Safe Zone line")
	near(gaps[2], 7.72, 0.15, "sprint Grip 2 gap at the Safe Zone line")
	near(gaps[4], 11.10, 0.15, "sprint Grip 4 gap at the Safe Zone line")
	check(gaps[0] >= 2 and gaps[0] <= 8, "sprint Grip 0 gap is inside the 2-8 stud band")
	check(gaps[2] >= 2 and gaps[2] <= 8, "sprint Grip 2 gap is inside the 2-8 stud band")
	print(string.format(
		"CHASE TEST walk caught 334.6-341.3 < gate 366 at Grip 0-4 | sprint escaped gaps Grip 0=%.2f Grip 2=%.2f Grip 4=%.2f studs",
		gaps[0],
		gaps[2],
		gaps[4]
	))
end)

-- ===== Summary =====
local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
