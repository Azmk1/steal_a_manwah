-- fairplayv68_tests.luau: 0.68.0 (Roblox v61) Exploit and Fair Play Audit.
-- First group: failing-first tests for the holes closed in 0.68.0 (these fail on the 0.67.0
-- source and pass after apply_fairplayv68.luau).
-- Second group: regression guards for the holes that were already closed in 0.67.0 (these pass
-- on both sources and prove the closure still holds).
-- Run from devtools/: lune run tests/fairplayv68_tests.luau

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

local modules = {}
modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
modules.GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))

local function sharedRequire(name)
	return modules[name]
end

local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}

modules.GameLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)
modules.SaveLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.SaveLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)
modules.NetGuard = loadModule(
	OUT_DIR .. "ReplicatedStorage.NetGuard.luau",
	sandbox({
		os = {
			clock = function()
				return 1000
			end,
		},
		warn = function() end,
	})
)

local CardData = modules.CardData
local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic
local SummonsLogic = modules.SummonsLogic
local TrailsLogic = modules.TrailsLogic
local DailyLogic = modules.DailyLogic
local NetGuard = modules.NetGuard

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function contains(haystack, needle, label)
	if type(haystack) ~= "string" or string.find(haystack, needle, 1, true) == nil then
		error((label or "text") .. ": missing " .. tostring(needle), 2)
	end
end

local function countOf(haystack, needle)
	local n = 0
	local at = 1
	while true do
		local hit = string.find(haystack, needle, at, true)
		if not hit then
			break
		end
		n += 1
		at = hit + #needle
	end
	return n
end

local function between(text, from, to, label)
	local a = string.find(text, from, 1, true)
	check(a ~= nil, (label or "block") .. ": missing start " .. tostring(from))
	local b = string.find(text, to, a, true)
	check(b ~= nil, (label or "block") .. ": missing end " .. tostring(to))
	return string.sub(text, a, b)
end

local function test(name, fn)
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

-- ===== 1. Failing-first: holes found on the 0.67.0 source and closed in 0.68.0 =====

test("fairplay v68: summon cooldown survives a rejoin (cooldown bypass closed)", function()
	eq(type(SummonsLogic.savedState), "function", "SummonsLogic.savedState exists")
	eq(type(SummonsLogic.runtimeFromSaved), "function", "SummonsLogic.runtimeFromSaved exists")
	local now = 1700000000
	local owned = { owned = { "merc" } }
	local rt = SummonsLogic.beginCall(SummonsLogic.newRuntime(), "merc", now)
	local saved = SummonsLogic.savedState(owned, rt, now)
	eq(saved.cooldowns.merc, now + 60, "cooldown end written to the save view")
	local clean = SaveLogic.sanitize({ summons = saved, coins = 10 })
	eq(clean.summons.cooldowns.merc, now + 60, "save sanitize keeps the cooldown end")
	local rejoined = SummonsLogic.runtimeFromSaved(clean.summons, now + 10)
	eq(SummonsLogic.cooldownRemaining(rejoined, "merc", now + 10), 50, "rejoin 10 s later: 50 s left")
	local blocked = SummonsLogic.canCall(rejoined, "merc", clean.summons, now + 10)
	eq(blocked.ok, false, "call blocked right after rejoin")
	eq(blocked.code, "cooldown", "blocked by the saved cooldown")
	eq(rejoined.activeId, "", "active window is not restored on rejoin")
	local later = SummonsLogic.runtimeFromSaved(clean.summons, now + 61)
	eq(SummonsLogic.canCall(later, "merc", clean.summons, now + 61).ok, true, "free again after 60 s")
end)

test("fairplay v68: save snapshot keeps future cooldown ends only, never the active window", function()
	local now = 1700000000
	local rt = {
		activeId = "merc",
		activeUntil = now + 20,
		cooldowns = { merc = now + 60, gosu = now - 5, breaker = now + 99999 },
	}
	local saved = SummonsLogic.savedState({ owned = { "merc", "gosu", "breaker" } }, rt, now)
	eq(saved.cooldowns.merc, now + 60, "future end kept")
	eq(saved.cooldowns.gosu, nil, "expired end dropped")
	eq(saved.cooldowns.breaker, now + 60, "far end clamped to CooldownSeconds")
	eq(saved.activeId, nil, "active id not saved")
	eq(saved.activeUntil, nil, "active window not saved")
	eq(SaveLogic.sanitize({ summons = { owned = { "merc" }, cooldowns = { merc = "soon", nope = 5 } } }).summons.cooldowns.merc, nil, "junk cooldown dropped on load")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local function profileSnapshot(player)", "snapshot helper")
	contains(gs, "SummonsLogic.savedState(data.summons, summonRuntime[player], workspace:GetServerTimeNow())", "snapshot writes cooldowns")
	check(countOf(gs, "profileSnapshot(player)") >= 4, "saveData, leave save, shutdown save and the definition all use the snapshot")
	contains(gs, "summonRuntime[player] = SummonsLogic.runtimeFromSaved(data.summons, workspace:GetServerTimeNow())", "join restores cooldowns")
end)

test("fairplay v68: rebirth requires the character at the Rebirth Altar", function()
	eq(type(GameLogic.withinReach), "function", "GameLogic.withinReach exists")
	eq(type(GameLogic.Reach), "table", "GameLogic.Reach exists")
	eq(GameLogic.Reach.RebirthAltar, 12, "altar reach 12 studs")
	eq(GameLogic.withinReach(72, 18.4, 700, 72, 21.4, 700, 12, 12), true, "on the altar dais is in reach")
	eq(GameLogic.withinReach(72, 18.4, 730, 72, 21.4, 700, 12, 12), false, "30 studs away is out of reach")
	eq(GameLogic.withinReach(0 / 0, 18, 700, 72, 21.4, 700, 12, 12), false, "NaN is out of reach")
	eq(GameLogic.withinReach(72, 40, 700, 72, 21.4, 700, 12, 12), false, "far above the altar is out of reach")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local function nearPart(player, part, maxHorizontal)", "nearPart helper")
	local body = between(gs, "local function doRebirth(player)", "local need = GameConfig.RebirthSpeedRequired", "doRebirth block")
	contains(body, "RebirthAltar", "doRebirth looks up the altar")
	contains(body, "CrystalOrb", "doRebirth uses the altar orb part")
	contains(body, "GameLogic.Reach.RebirthAltar", "doRebirth checks the altar reach")
	contains(body, "return false, \"Stand at the Rebirth Altar to rebirth.\"", "doRebirth rejects a far ask")
end)

test("fairplay v68: treadmill prompt requires the owner at their plot treadmill; SPEED panel buys anywhere", function()
	local ts = readExtracted("ServerScriptService.TreadmillServer.luau")
	contains(ts, "local function atOwnTreadmill(player, data)", "treadmill reach helper")
	contains(ts, "GameLogic.withinReach(", "reach helper used on server positions")
	contains(ts, "GameLogic.Reach.PlotMachine,", "treadmill reach radius")
	contains(ts, "GameLogic.Reach.Vertical", "treadmill reach vertical band")
	local body = between(ts, "local function upgradeTreadmill(player, fromRing, fromPanel)", "local level = GameLogic.treadmillLevel(data)", "upgradeTreadmill block")
	contains(body, "if fromRing ~= true and fromPanel ~= true and not atOwnTreadmill(player, data) then", "prompt still rejects a far ask")
	contains(body, "return false, \"Stand at the treadmill in the Safe Zone to upgrade it.\"", "far upgrade message")
	contains(ts, "return upgradeTreadmill(player, false, true)", "SPEED panel buys anywhere (0.113.0 stage 4)")
	contains(ts, "local ok = upgradeTreadmill(player, true)", "SpeedRing step-in passes its own position check")
	contains(ts, "local ok = upgradeTreadmill(player)", "treadmill prompt still uses the own-treadmill check")
	check(countOf(ts, "NetGuard.check(player, \"UpgradeTreadmill\")") >= 2, "remote and prompt path both spend NetGuard")
end)

test("fairplay v68: helper hire requires the owner at their Helper ring", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local function nearPart(player, part, maxHorizontal)", "nearPart helper")
	local body = between(gs, "local function buyHelper(player, tier)", "tier = tonumber(tier)", "buyHelper block")
	contains(body, "plotModel:FindFirstChild(\"HelperRing\")", "buyHelper looks up the plot Helper ring")
	contains(body, "nearPart(player, glow, GameLogic.Reach.PlotMachine)", "buyHelper checks the ring reach")
	contains(body, "return false, \"Stand at your plot Helper Ring to hire or upgrade a helper.\"", "far helper ask rejected")
	contains(gs, "buyHelper(player, nextTier)", "ring step-in still buys the next tier")
end)

test("fairplay v68: pack-take prompt spends the same NetGuard token as the remote", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local prompt = between(gs, "prompt.Triggered:Connect(function(player)", "local ok, msg = takePack(player, packId)", "take prompt block")
	contains(prompt, "NetGuard.check(player, \"TakePack\", packId)", "prompt path is rate limited")
	check(type(NetGuard.RateLimits.TakePack) == "table", "TakePack bucket exists")
	contains(gs, "if not NetGuard.check(player, \"TakePack\", packId) then", "remote path keeps its check")
end)

-- ===== 2. Regression guards: holes already closed in 0.67.0, still closed in 0.68.0 =====

test("fairplay v68 guard: no remote carries coins or Speed; every price is a server table", function()
	eq(#NetGuard.RemoteNames, 22, "all 22 remotes declared")
	local allowedKinds = { boolean = true, int = true, number = true, enum = true, string = true, position = true }
	for _, name in ipairs(NetGuard.RemoteNames) do
		local schema = NetGuard.Schemas[name]
		check(type(schema) == "table", "schema for " .. name)
		for _, arg in ipairs(schema) do
			check(allowedKinds[arg.Kind] == true, name .. " known arg kind")
			if arg.Kind == "int" or arg.Kind == "number" then
				check(type(arg.Max) == "number" and arg.Max <= 1000000000, name .. " numeric arg is bounded")
			end
		end
	end
	eq(#NetGuard.Schemas.BuyUpgrade, 1, "BuyUpgrade takes only the upgrade name")
	eq(#NetGuard.Schemas.UpgradeTreadmill, 0, "UpgradeTreadmill takes no number")
	eq(#NetGuard.Schemas.Rebirth, 0, "Rebirth takes no number")
	eq(#NetGuard.Schemas.GetLeaderboard, 0, "GetLeaderboard takes no number")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local cost = GameLogic.upgradeCost(name, level)", "upgrade price from server table")
	contains(gs, "local cost = GameLogic.helperUpgradeCost(data, tier)", "helper price from server table")
	contains(gs, "TrailsLogic.buy(current, trailId, data.coins)", "trail price from server table")
	contains(gs, "SummonsLogic.buy(owned, summonId, data.coins)", "summon price from server table")
	local ts = readExtracted("ServerScriptService.TreadmillServer.luau")
	contains(ts, "local cost = GameLogic.treadmillCost(level)", "treadmill price from server table")
	eq(GameLogic.addCoins(10, -999), 10, "negative gain ignored")
	eq(GameLogic.addCoins(10, 0 / 0), 10, "NaN gain ignored")
end)

test("fairplay v68 guard: a daily claim needs server progress and pays once", function()
	local now = 1700000000
	local raw = DailyLogic.defaultState(now)
	DailyLogic.ensureDay(raw, now)
	local goal = DailyLogic.goalsForDay(raw.day)[1]
	local early = DailyLogic.claimGoal(raw, now, 1)
	eq(early.ok, false, "claim without server progress is rejected")
	eq(early.reason, "Goal not complete.", "reason names the missing progress")
	if goal.kind == "earn" then
		DailyLogic.recordEvent(raw, now, "earn", goal.target)
	elseif goal.kind == "steal" then
		DailyLogic.recordEvent(raw, now, "steal", goal.zone)
	else
		for _ = 1, goal.target do
			DailyLogic.recordEvent(raw, now, goal.kind)
		end
	end
	local first = DailyLogic.claimGoal(raw, now, 1)
	eq(first.ok, true, "claim after server progress pays")
	check(type(first.payout) == "number" and first.payout > 0, "payout is the server reward")
	local repeatClaim = DailyLogic.claimGoal(raw, now, 1)
	eq(repeatClaim.ok, false, "repeated claim rejected")
	eq(repeatClaim.reason, "Already claimed.", "reason names the repeat")
	eq(DailyLogic.claimGoal(raw, now, 4).ok, false, "slot outside 1..3 rejected")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "DailyLogic.claimGoal(data.daily, os.time(), goalIndex)", "claim uses the server daily record")
end)

test("fairplay v68 guard: sell of a unit not owned or the last copy is rejected", function()
	local units = {
		{ uid = 1, cardId = "p1-01", rank = 1 },
		{ uid = 2, cardId = "p1-01", rank = 1 },
		{ uid = 3, cardId = "p1-02", rank = 2 },
	}
	eq(GameLogic.findUnitIndex(units, 1), 1, "own unit found by uid")
	eq(GameLogic.findUnitIndex(units, 99), nil, "uid not in the list is not found")
	eq(GameLogic.findUnitIndex(units, "1"), nil, "non-number uid rejected")
	eq(GameLogic.canSellUnit(units, 1), true, "duplicate copy is sellable")
	eq(GameLogic.canSellUnit(units, 3), false, "last copy is not sellable")
	eq(GameLogic.canSellUnit(units, 4), false, "missing index is not sellable")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "local index = GameLogic.findUnitIndex(data.units, tonumber(uid))", "sell looks in the server unit list")
	contains(hs, "if not GameLogic.canSellUnit(data.units, index) then", "sell checks the last-copy rule")
	contains(hs, "local value = GameLogic.unitSellValue(record)", "sell value comes from the server record")
	contains(hs, "local index = GameLogic.findUnitIndex(data.units, tonumber(uid))", "hide looks in the server unit list")
end)

test("fairplay v68 guard: a trail equipped but not bought is rejected and dropped on load", function()
	local state = TrailsLogic.defaultState()
	local equip = TrailsLogic.equip(state, "crimson")
	eq(equip.ok, false, "equip without buying is rejected")
	eq(equip.reason, "Buy this trail first.", "reason names the missing purchase")
	local bogus = TrailsLogic.sanitizeState({ owned = {}, equipped = "crimson" })
	eq(bogus.equipped, "", "unowned equipped trail is unequipped on load")
	local bought = TrailsLogic.buy(state, "dust", 1000000000)
	eq(bought.ok, true, "buy with server balance works")
	eq(TrailsLogic.equip(bought.trails, "dust").ok, true, "owned trail equips")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local result = TrailsLogic.equip(current, trailId)", "equip uses the server trail state")
end)

test("fairplay v68 guard: a summon not bought cannot be called", function()
	local now = 1700000000
	local check1 = SummonsLogic.canCall(SummonsLogic.newRuntime(), "breaker", SummonsLogic.defaultState(), now)
	eq(check1.ok, false, "call without buying is rejected")
	eq(check1.code, "not_owned", "reason is not_owned")
	local active = SummonsLogic.beginCall(SummonsLogic.newRuntime(), "merc", now)
	local doubleCall = SummonsLogic.canCall(active, "gosu", { owned = { "merc", "gosu" } }, now + 1)
	eq(doubleCall.ok, false, "second call while one is active is rejected")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local check = SummonsLogic.canCall(currentRt, summonId, owned, now)", "call uses server ownership and runtime")
end)

test("fairplay v68 guard: carried packs and units cap at 200", function()
	eq(SaveLogic.MaxCarriedPacks, 200, "carried pack cap is 200")
	eq(SaveLogic.PlotUnitCap, 200, "unit cap is 200")
	eq(GameLogic.MaxUnits, 200, "unit runtime cap is 200")
	local carried = {}
	for i = 1, 230 do
		carried[i] = "p1"
	end
	local cleanCarried = SaveLogic.sanitize({ carried = carried })
	eq(#cleanCarried.carried, 200, "230 carried packs clamp to 200")
	local units = {}
	local cardId = CardData.cards[1].id
	for i = 1, 230 do
		units[i] = { uid = i, cardId = cardId, rank = 1 }
	end
	local cleanUnits = SaveLogic.sanitize({ units = units, nextUnitUid = 231 })
	eq(#cleanUnits.units, 200, "230 units clamp to 200")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "if #data.carried >= SaveLogic.MaxCarriedPacks then", "securePack enforces the carried cap")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "if #units >= GameLogic.MaxUnits then", "hatch placement refuses at the unit cap")
end)

test("fairplay v68 guard: hatching and pack pulls are server rolls with no client card id", function()
	eq(NetGuard.Schemas.PlaceCard[1].Kind, "position", "PlaceCard takes only a position")
	eq(#NetGuard.Schemas.PlaceCard, 1, "PlaceCard takes one arg")
	eq(NetGuard.Schemas.StealCard[1].Kind, "boolean", "StealCard takes only hold/let go")
	eq(#NetGuard.Schemas.StealCard, 1, "StealCard takes one arg")
	eq(#NetGuard.Schemas.OpenPack, 0, "OpenPack takes no args")
	eq(#NetGuard.Schemas.TrainTreadmill, 1, "TrainTreadmill takes one arg")
	eq(NetGuard.Schemas.TrainTreadmill[1].Kind, "boolean", "TrainTreadmill takes only hold/let go")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "local rarity = HatchMath.rollRarity(pack.odds, math.random())", "card pull rolled on the server")
	contains(hs, "workspace:GetServerTimeNow() < startTime + hatchSeconds", "hatch timer is server time")
	contains(hs, "local hatchSeconds = tonumber(duration) or HatchMath.IncubateSeconds", "normal hatch keeps the 30 s default")
	contains(hs, "pdata.carriedCard = card.id", "saved card comes from the server roll")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "return openPackAtPlot(player, data.plot or 0)", "open uses the server plot index")
end)

test("fairplay v68 guard: leaderboard score is only written from server income", function()
	eq(#NetGuard.Schemas.GetLeaderboard, 0, "GetLeaderboard is read-only")
	for _, name in ipairs(NetGuard.RemoteNames) do
		local lower = string.lower(name)
		check(string.find(lower, "score", 1, true) == nil, "no score submit remote: " .. name)
		check(string.find(lower, "submit", 1, true) == nil, "no submit remote: " .. name)
	end
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local income = SocialLogic.clampIncome(GameLogic.incomePerSecond(data))", "board income from server data")
	contains(gs, "local ownIncome = if data then SocialLogic.clampIncome(GameLogic.incomePerSecond(data)) else 0", "board read income from server data")
end)

test("fairplay v68 guard: save load clamps out-of-range values from the record", function()
	local clean = SaveLogic.sanitize({
		coins = -500,
		speed = 1e30,
		rebirths = 1e9,
		treadmillLevel = 9999,
		helpers = { tier = 99 },
		hacked = "drop me",
	})
	check(clean.coins >= 0, "negative coins clamp to 0")
	check(clean.speed <= GameLogic.MaxSpeed, "huge speed clamps")
	check(clean.rebirths <= GameLogic.MaxRebirths, "huge rebirths clamp")
	check(clean.treadmillLevel == 35, "huge treadmill level clamps")
	eq(clean.helpers.tier, 3, "helper tier clamps to the last helper")
	eq(clean.hacked, nil, "unknown field dropped")
	local badType = SaveLogic.sanitize({ coins = "lots", speed = 0 / 0, units = "none", summons = "bad" })
	eq(badType.coins, 0, "text coins become 0")
	eq(badType.speed, 0, "NaN speed becomes 0")
	eq(#badType.units, 0, "text units become an empty list")
	eq(#badType.summons.owned, 0, "text summons become nothing owned")
	eq(#SaveLogic.Fields, 28, "save schema field count unchanged")
end)

print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAILED: " .. f)
	end
	process.exit(1)
end
