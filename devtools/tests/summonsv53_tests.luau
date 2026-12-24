--!strict
-- summonsv53_tests.luau: 0.53.0 (Roblox v53) summons.
-- Covers prices, reused uploaded models, ownership, cooldown, one-at-a-time, double-call
-- rejection, leave cleanup, guardian pick/retarget/release, Slow Mode effects, save shape,
-- old-save load, NetGuard schema and server/HUD wiring. Run from devtools/:
-- lune run tests/summonsv53_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local OUT_DIR = "extracted/"
local BASE = getfenv(0)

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

local SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
local CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
local GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({
	Color3 = {
		fromRGB = function(r, g, b)
			return { r, g, b }
		end,
	},
}))

local modules = {}
modules.CardData = CardData
modules.GameConfig = GameConfig
modules.SummonsLogic = SummonsLogic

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

modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({
	game = serviceStub,
	require = sharedRequire,
}))
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({
	game = serviceStub,
	require = sharedRequire,
}))

local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic

local cardById = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end

-- ===== 1. Summons, prices and reused uploaded models =====
test("v53 summons: three summons in tier order with exact prices and tier colours", function()
	local expected = {
		{ id = "merc", tier = "Rare", color = "#4A8BE0", price = 5000 },
		{ id = "gosu", tier = "Epic", color = "#9B5CF0", price = 60000 },
		{ id = "breaker", tier = "Legendary", color = "#F2B93B", price = 260000 },
	}
	eq(SummonsLogic.Count, 3, "three summons")
	eq(#SummonsLogic.Summons, 3, "ordered list length")
	for i, row in ipairs(expected) do
		local def = SummonsLogic.Summons[i]
		eq(def.id, row.id, "summon id " .. i)
		eq(def.tier, row.tier, row.id .. " tier")
		eq(def.colorHex, row.color, row.id .. " tier colour")
		eq(def.price, row.price, row.id .. " price")
		eq(SummonsLogic.TierColors[row.tier], row.color, row.tier .. " tier colour table")
		check(type(def.name) == "string" and #def.name > 2, row.id .. " name")
		check(SummonsLogic.getSummon(row.id) == def, row.id .. " lookup")
	end
	eq(SummonsLogic.getSummon("nope"), nil, "unknown id lookup")
	eq(SummonsLogic.getSummon(nil), nil, "nil id lookup")
	eq(SummonsLogic.getSummon(12 :: any), nil, "number id lookup")
	eq(SummonsLogic.Summons[3].tier, "Legendary", "one higher tier included")
end)

test("v53 summons: reuse existing uploaded unit models and card titles, no new asset ids", function()
	local manifest = readExtracted("ServerStorage.UnitManifest.luau")
	local seenCards = {}
	local seenModels = {}
	local seenTiers = {}
	for _, def in ipairs(SummonsLogic.Summons) do
		check(not seenCards[def.cardId], def.id .. " card id is unique")
		seenCards[def.cardId] = true
		check(not seenModels[def.modelAssetId], def.id .. " model id is unique")
		seenModels[def.modelAssetId] = true
		check(not seenTiers[def.tier], def.id .. " tier is unique")
		seenTiers[def.tier] = true
		local card = cardById[def.cardId]
		check(card ~= nil, def.id .. " card exists in CardData")
		eq(card.name, def.name, def.id .. " plain-text card name")
		eq(card.rarity, def.tier, def.id .. " card tier")
		contains(manifest, '["' .. def.cardId .. '"] = {', def.id .. " manifest entry")
		contains(manifest, 'modelAssetId = "' .. def.modelAssetId .. '"', def.id .. " model id in manifest")
		check(fs.isFile(OUT_DIR .. "ServerStorage.Unit_" .. def.modelAssetId .. ".luau"), def.id .. " unit module exists")
		local rgb = SummonsLogic.rgb(def.colorHex)
		eq(string.format("#%02X%02X%02X", rgb.r, rgb.g, rgb.b), def.colorHex, def.id .. " hex parser")
		check(#def.blurb > 5 and #def.role > 10, def.id .. " card text")
		check(def.price > 0 and def.price == math.floor(def.price), def.id .. " whole coin price")
		eq(def.price % 100, 0, def.id .. " price in coins")
	end
	-- The only asset id in SummonsLogic is the existing Glow texture already used by 0.52 trails.
	contains(SummonsLogic.EffectTexture, "rbxassetid://74585671190847", "existing Glow vanish texture")
	local src = readExtracted("ReplicatedStorage.SummonsLogic.luau")
	for _, bad in ipairs({ "Robux", "robux", "DeveloperProduct", "GamePass", "MarketplaceService", "Purchase" }) do
		check(string.find(src, bad, 1, true) == nil, "no paid hook in SummonsLogic: " .. bad)
	end
end)

test("v53 summons: timings and movement numbers match the approved sheet", function()
	eq(SummonsLogic.DurationSeconds, 20, "20 s active")
	eq(SummonsLogic.CooldownSeconds, 60, "60 s cooldown")
	eq(SummonsLogic.RunSpeed, 22, "summon runs faster than base guardian 14")
	eq(SummonsLogic.HoldDistance, 8, "hold distance")
	eq(SummonsLogic.SpawnOffset, 4, "spawn beside player")
	eq(SummonsLogic.VanishSeconds, 0.5, "vanish burst")
	check(SummonsLogic.RunSpeed > GameConfig.GuardianSpeed, "summon can kite the guardian")
end)

-- ===== 2. Save shape and old-save load =====
test("v53 save: summons is one schema field with a clean default and round-trips", function()
	local fresh = SaveLogic.defaults()
	check(type(fresh.summons) == "table", "defaults have summons table")
	eq(#fresh.summons.owned, 0, "default owns nothing")
	eq(#SaveLogic.Fields, 23, "SaveLogic field count with summons")
	local hasSummons = false
	for _, name in ipairs(SaveLogic.Fields) do
		if name == "summons" then
			hasSummons = true
		end
	end
	check(hasSummons, "summons is a schema field")
	local saved = {
		coins = 1234.5,
		speed = 421,
		trails = { owned = { "dust", "tide" }, equipped = "tide" },
		summons = { owned = { "breaker", "merc", "gosu" }, activeId = "merc", activeUntil = 999, cooldowns = { merc = 999 } },
	}
	local clean = SaveLogic.sanitize(saved)
	eq(clean.summons.owned[1], "merc", "owned sorted in tier order (merc)")
	eq(clean.summons.owned[2], "gosu", "owned sorted in tier order (gosu)")
	eq(clean.summons.owned[3], "breaker", "owned sorted in tier order (breaker)")
	eq(clean.summons.activeUntil, nil, "runtime timers are not saved")
	eq(clean.summons.cooldowns.merc, 999, "0.68.0 fair play: cooldown ends are saved in the summons field")
	local again = SaveLogic.sanitize(clean)
	eq(#again.summons.owned, 3, "round trip keeps owned")
	eq(again.summons.owned[3], "breaker", "round trip keeps order")
	eq(again.summons.cooldowns.merc, 999, "round trip keeps the cooldown end")
	eq(again.trails.equipped, "tide", "0.52 trails field untouched")
	eq(clean.coins, 1234.5, "other fields untouched")
	eq(clean.speed, 421, "speed untouched")
end)

test("v53 save: old saves without summons load fine with nothing owned", function()
	local old = SaveLogic.sanitize({
		coins = 500,
		speed = 50,
		rebirths = 1,
		cards = { ["p1-09"] = 2 },
		helpers = { tier = 2 },
		slowMode = true,
		units = { { uid = 1, cardId = "p1-09", rank = 1 } },
		trails = { owned = { "solar" }, equipped = "solar" },
	})
	eq(#old.summons.owned, 0, "old save owns no summons")
	eq(old.coins, 500, "old coins kept")
	eq(old.helpers.tier, 2, "old helper kept")
	eq(old.slowMode, true, "old slow mode kept")
	eq(old.trails.equipped, "solar", "0.52 trails kept")
	eq(#SaveLogic.sanitize(nil).summons.owned, 0, "nil save owns no summons")
	eq(#SaveLogic.sanitize("bad").summons.owned, 0, "corrupt save owns no summons")
	eq(#SaveLogic.sanitize({ summons = "bad" }).summons.owned, 0, "text summons state")
	eq(#SummonsLogic.sanitizeState(nil).owned, 0, "nil summon state")
	eq(#SummonsLogic.sanitizeState({ owned = "merc" }).owned, 0, "string owned rejected")
	eq(#SummonsLogic.sanitizeState({ owned = { "nope", 5, false } }).owned, 0, "junk owned rejected")
	eq(GameLogic.sanitizeData({ summons = { owned = { "nope", "merc" } } }).summons.owned[1], "merc", "GameLogic sanitize")
end)

test("v53 save: buy rules charge once and reject a fast double buy", function()
	local start = { owned = {} }
	local poor = SummonsLogic.buy(start, "merc", 4999)
	eq(poor.ok, false, "short balance rejected")
	eq(#poor.summons.owned, 0, "no ownership on reject")
	eq(poor.balance, 4999, "balance unchanged on reject")
	local unknown = SummonsLogic.buy(start, "nope", 100000)
	eq(unknown.ok, false, "unknown rejected")
	local ok = SummonsLogic.buy(start, "gosu", 70000)
	eq(ok.ok, true, "buy accepted")
	eq(ok.cost, 60000, "cost is the price")
	eq(ok.balance, 10000, "balance after buy")
	eq(ok.summons.owned[1], "gosu", "owned after buy")
	eq(#start.owned, 0, "input not mutated")
	local again = SummonsLogic.buy(ok.summons, "gosu", ok.balance)
	eq(again.ok, false, "second buy rejected")
	eq(again.balance, 10000, "second buy charges nothing")
	eq(#again.summons.owned, 1, "no duplicate ownership")
end)

-- ===== 3. Call, cooldown, one-at-a-time and double-tap =====
test("v53 call: only owned summons can be called", function()
	local rt = SummonsLogic.newRuntime()
	local none = SummonsLogic.canCall(rt, "merc", { owned = {} }, 100)
	eq(none.ok, false, "unowned rejected")
	eq(none.code, "not_owned", "unowned code")
	local unknown = SummonsLogic.canCall(rt, "nope", { owned = { "merc" } }, 100)
	eq(unknown.code, "unknown", "unknown rejected")
	local ok = SummonsLogic.canCall(rt, "merc", { owned = { "merc" } }, 100)
	eq(ok.ok, true, "owned accepted")
end)

test("v53 call: 20 s active window and 60 s cooldown per summon", function()
	local owned = { owned = { "merc" } }
	local rt0 = SummonsLogic.newRuntime()
	eq(SummonsLogic.canCall(rt0, "merc", owned, 100).ok, true, "ready at call time")
	local rt1 = SummonsLogic.beginCall(rt0, "merc", 100)
	eq(rt1.activeId, "merc", "active id reserved")
	eq(rt1.activeUntil, 120, "active for 20 s")
	eq(rt1.cooldowns.merc, 160, "cooldown for 60 s from call")
	eq(rt0.activeId, "", "input runtime not mutated")
	eq(SummonsLogic.activeRemaining(rt1, 100), 20, "active remaining at start")
	eq(SummonsLogic.activeRemaining(rt1, 119.5), 0.5, "active remaining near end")
	eq(SummonsLogic.cooldownRemaining(rt1, "merc", 100), 60, "cooldown remaining at start")
	local during = SummonsLogic.canCall(rt1, "merc", owned, 110)
	eq(during.ok, false, "call while active rejected")
	eq(during.code, "active", "active code")
	local rt2 = SummonsLogic.finishCall(rt1, "merc")
	eq(rt2.activeId, "", "active cleared at end")
	eq(rt2.activeUntil, 0, "active deadline cleared")
	eq(SummonsLogic.cooldownRemaining(rt2, "merc", 120), 40, "40 s cooldown left at end")
	eq(SummonsLogic.canCall(rt2, "merc", owned, 159).code, "cooldown", "still cooling at 59 s")
	eq(SummonsLogic.canCall(rt2, "merc", owned, 160).ok, true, "ready at 60 s")
end)

test("v53 call: one summon active per player and a fast double tap spawns only one", function()
	local owned = { owned = { "merc", "gosu" } }
	local rt1 = SummonsLogic.beginCall(SummonsLogic.newRuntime(), "merc", 100)
	local secondSame = SummonsLogic.canCall(rt1, "merc", owned, 100.01)
	eq(secondSame.ok, false, "same double tap rejected")
	eq(secondSame.code, "active", "double tap sees active")
	local secondOther = SummonsLogic.canCall(rt1, "gosu", owned, 100.02)
	eq(secondOther.ok, false, "second owned summon rejected while one is active")
	eq(secondOther.code, "active", "one at a time code")
	local rt2 = SummonsLogic.finishCall(rt1, "wrong_id")
	eq(rt2.activeId, "merc", "wrong finish id does not clear")
	local rt3 = SummonsLogic.finishCall(rt1, "merc")
	eq(SummonsLogic.canCall(rt3, "gosu", owned, 120).ok, true, "other summon ready after active ends")
	eq(SummonsLogic.cooldownRemaining(rt3, "gosu", 120), 0, "other summon has its own cooldown")
	eq(SummonsLogic.canCall(rt3, "merc", owned, 120).code, "cooldown", "called summon still cooling")
end)

test("v53 call: rowView shows OWNED/BUY readiness, active timer and cooldown timer", function()
	local state = { owned = { "merc", "gosu" }, activeId = "", activeUntil = 0, cooldowns = {} }
	local locked = SummonsLogic.rowView(state, "breaker", 50000, 100)
	eq(locked.owned, false, "breaker unowned")
	eq(locked.affordable, false, "50k is short of 100k")
	eq(locked.callable, false, "unowned cannot call")
	eq(locked.statusText, "LOCKED", "unowned status")
	local ready = SummonsLogic.rowView(state, "merc", 5000, 100)
	eq(ready.owned, true, "merc owned")
	eq(ready.callable, true, "merc ready")
	eq(ready.statusText, "READY", "ready status")
	local activeRt = SummonsLogic.beginCall(SummonsLogic.newRuntime(), "merc", 100)
	local activeState = SummonsLogic.stateFor(state, activeRt)
	local active = SummonsLogic.rowView(activeState, "merc", 0, 100)
	eq(active.active, true, "active flag")
	eq(active.callable, false, "active cannot call")
	eq(active.statusText, "ACTIVE 20s", "active timer text")
	local other = SummonsLogic.rowView(activeState, "gosu", 0, 100)
	eq(other.callable, false, "other owned summon cannot call while active")
	eq(other.statusText, "SUMMON ACTIVE", "other row status")
	local ended = SummonsLogic.rowView(SummonsLogic.stateFor(state, SummonsLogic.finishCall(activeRt, "merc")), "merc", 0, 120)
	eq(ended.callable, false, "cooling after active")
	eq(ended.statusText, "READY IN 40s", "cooldown timer text")
	local done = SummonsLogic.rowView(SummonsLogic.stateFor(state, SummonsLogic.finishCall(activeRt, "merc")), "merc", 0, 160)
	eq(done.callable, true, "ready again at 60 s")
	eq(done.statusText, "READY", "ready text after cooldown")
end)

local function cooldownCount(rt)
	local n = 0
	for _ in pairs(rt.cooldowns) do
		n += 1
	end
	return n
end

test("v53 call: leave cleanup drops the active summon; 0.68.0 keeps the cooldown for the save", function()
	local rt = SummonsLogic.beginCall(SummonsLogic.newRuntime(), "merc", 100)
	eq(SummonsLogic.isActive(rt, 100.5), true, "active before leave")
	local cleared = SummonsLogic.clearOnLeave(rt)
	eq(cleared.activeId, "", "active cleared on leave")
	eq(cooldownCount(cleared), 1, "0.68.0 fair play: cooldown kept on leave")
	eq(SummonsLogic.canCall(cleared, "merc", { owned = { "merc" } }, 100.5).ok, false, "still on cooldown after leave")
	local saved = SummonsLogic.savedState({ owned = { "merc" } }, cleared, 100.5)
	local rejoined = SummonsLogic.runtimeFromSaved(saved, 100.5)
	eq(SummonsLogic.canCall(rejoined, "merc", { owned = { "merc" } }, 100.5).ok, false, "rejoin does not skip the cooldown")
end)

-- ===== 4. Guardian pick, retarget and release =====
test("v53 guardian: pick nearest, skip busy, prefer the guardian chasing this player", function()
	local list = {
		{ zone = 1, x = 10, z = 0, state = "sleeping", ownerId = 0, distracted = false },
		{ zone = 2, x = 5, z = 0, state = "sleeping", ownerId = 0, distracted = true },
		{ zone = 3, x = 12, z = 0, state = "chasing", ownerId = 42, distracted = false },
		{ zone = 4, x = 30, z = 0, state = "chasing", ownerId = 7, distracted = false },
	}
	local mine = SummonsLogic.pickGuardian(list, 0, 0, 42)
	check(mine ~= nil, "guardian picked")
	eq(mine.zone, 3, "prefers awake guardian chasing this player")
	eq(mine.x, 12, "picked entry is the returned table")
	local idle = SummonsLogic.pickGuardian(list, 0, 0, 99)
	check(idle ~= nil, "fallback guardian picked")
	eq(idle.zone, 1, "falls back to nearest non-distracted guardian")
	local busy = SummonsLogic.pickGuardian(list, 6, 0, 99)
	eq(busy.zone, 1, "distracted guardian at x=5 is skipped")
	local none = SummonsLogic.pickGuardian({}, 0, 0, 1)
	eq(none, nil, "no guardians returns nil")
	eq(SummonsLogic.pickGuardian(list, 0 / 0, 0, 1), nil, "NaN position rejected")
end)

test("v53 guardian: distraction keeps prior target and resumes chase or returns home", function()
	eq(SummonsLogic.resumeState("chasing", true, true), "chasing", "still carrying resumes chase")
	eq(SummonsLogic.resumeState("waking", true, true), "chasing", "woken guardian resumes chase")
	eq(SummonsLogic.resumeState("sleeping", true, true), "chasing", "guardian woken by a new steal resumes chase")
	eq(SummonsLogic.resumeState("overdrive", true, true), "overdrive", "prior overdrive resumes overdrive")
	eq(SummonsLogic.resumeState("chasing", false, true), "return", "secured pack sends guardian home")
	eq(SummonsLogic.resumeState("chasing", true, false), "return", "player outside zone sends guardian home")
	eq(SummonsLogic.resumeState("sleeping", false, true), "return", "sleeping guardian returns home")
end)

test("v53 Slow Mode: rig still spawns, particle effects are capped", function()
	eq(SummonsLogic.effectsAllowed(false), true, "effects on normally")
	eq(SummonsLogic.effectsAllowed(true), false, "effects off in Slow Mode")
	eq(SummonsLogic.effectRate(SummonsLogic.EffectRate, false), 24, "normal effect rate")
	eq(SummonsLogic.effectRate(SummonsLogic.EffectRate, true), 0, "Slow Mode effect rate zero")
	check(#SummonsLogic.Summons > 0, "summons exist")
end)

-- ===== 5. Save, GameLogic, NetGuard and server wiring =====
test("v53 save and GameLogic sanitize summons alongside trails", function()
	contains(readExtracted("ReplicatedStorage.SaveLogic.luau"), 'require(ReplicatedStorage:WaitForChild("SummonsLogic"))', "SaveLogic requires SummonsLogic")
	contains(readExtracted("ReplicatedStorage.SaveLogic.luau"), '"summons",', "summons schema field")
	contains(readExtracted("ReplicatedStorage.SaveLogic.luau"), "data.summons = SummonsLogic.sanitizeState(saved.summons)", "SaveLogic sanitize")
	contains(readExtracted("ReplicatedStorage.SaveLogic.luau"), "doc.summons.owned", "hasProgress counts owned summons")
	contains(
		readExtracted("ReplicatedStorage.GameLogic.luau"),
		'require(ReplicatedStorage:WaitForChild("SaveLogic")).sanitize(saved)',
		"GameLogic sanitize delegates to SaveLogic"
	)
end)

test("v53 server: SummonAction is NetGuard guarded, server checked and saved", function()
	local net = readExtracted("ReplicatedStorage.NetGuard.luau")
	contains(net, "SummonAction = { Rate = 5, Burst = 8 }", "NetGuard rate limit")
	contains(net, "SummonAction = {", "NetGuard schema starts")
	contains(net, '{ Kind = "enum", Values = { "buy", "call" } }', "NetGuard action enum")
	contains(net, '{ Kind = "enum", Values = { "merc", "gosu", "breaker" } }', "NetGuard summon enum")
	local server = readExtracted("ServerScriptService.GameServer.luau")
	contains(server, 'local SummonAction = Remotes:FindFirstChild("SummonAction")', "finds SummonAction remote")
	contains(server, 'SummonAction.Name = "SummonAction"', "creates SummonAction remote")
	contains(server, 'require(ReplicatedStorage:WaitForChild("SummonsLogic"))', "server requires SummonsLogic")
	contains(server, 'NetGuard.check(player, "SummonAction", action, summonId)', "NetGuard check")
	contains(server, "SummonsLogic.buy(owned, summonId, data.coins)", "buy uses pure logic")
	contains(server, "SummonsLogic.canCall(currentRt, summonId, owned, now)", "call uses pure check")
	contains(server, "SummonsLogic.beginCall(currentRt, summonId, now)", "call reserves before spawn")
	contains(server, 'reason = "summon_buy"', "buy saves")
	contains(server, "summons = SummonsLogic.stateFor(data.summons", "state carries summons")
	contains(server, "SummonAction.OnServerInvoke", "SummonAction handler")
	contains(server, 'action == "call"', "call branch")
	local netModule = loadModule(OUT_DIR .. "ReplicatedStorage.NetGuard.luau", sandbox({ warn = function() end }))
	local player = { Name = "SummonTester" }
	eq(netModule.check(player, "SummonAction", "buy", "merc"), true, "valid buy accepted")
	eq(netModule.check(player, "SummonAction", "call", "breaker"), true, "valid call accepted")
	eq(netModule.check(player, "SummonAction", "buy", "nope"), false, "unknown summon id rejected")
	eq(netModule.check(player, "SummonAction", "equip", "merc"), false, "unknown action rejected")
	eq(netModule.check(player, "SummonAction", "call", 5), false, "wrong type rejected")
	eq(netModule.check(player, "SummonAction", "call"), false, "missing arg rejected")
end)

test("v53 server: spawns a server-owned R15 NPC, distracts one guardian and releases it", function()
	local server = readExtracted("ServerScriptService.GameServer.luau")
	contains(server, "UnitCatalog.loadModule", "reuses uploaded unit module loader")
	contains(server, "AssetCache.unitKey(def.cardId, false)", "reuses unit RigCache template")
	contains(server, "SummonsLogic.SpawnOffset", "spawn beside player")
	contains(server, "prepareSummonRig", "server-owned anchored rig")
	contains(server, "summonFolder", "summon models live in a server folder")
	contains(server, "SummonsLogic.pickGuardian", "picks nearest free guardian")
	contains(server, 'g.state = "distracted"', "guardian enters distracted state")
	contains(server, "g.distractedBy = summon", "one guardian tracks one summon")
	contains(server, 'g.state == "distracted"', "guardian Heartbeat chases the summon")
	contains(server, "SummonsLogic.resumeState", "guardian resumes normal chase")
	contains(server, "SummonsLogic.finishCall", "clears active window when summon ends")
	contains(server, "endSummonFor", "end function")
	contains(server, "SummonsLogic.effectsAllowed", "Slow Mode effect gate")
	contains(server, "EffectTexture", "vanish burst uses existing texture")
	contains(server, "PlayerRemoving:Connect", "leave cleanup hook")
	contains(server, "endSummonFor(player, false)", "summon disappears when the player leaves")
	-- guardianOnTake / guardianOnCardTake must not overwrite a live distraction.
	local distractAt = string.find(server, "local function guardianDistract", 1, true)
	local endSummonAt = string.find(server, "local function endSummonFor", 1, true)
	local heartbeatAt = string.find(server, "stepSummons = function(dt)", 1, true)
	check(distractAt ~= nil and endSummonAt ~= nil and heartbeatAt ~= nil, "summon blocks exist")
	local onTakeAt = string.find(server, "function guardianOnTake", 1, true)
	check(onTakeAt ~= nil and onTakeAt < distractAt, "guardianOnTake defined before summon helpers")
	local takeBlock = string.sub(server, onTakeAt :: number, (distractAt :: number) - 1)
	contains(takeBlock, "if g.distractedBy then", "guardianOnTake preserves distraction while player steals")
	local slowAt = string.find(server, "summonParticleBurst", 1, true)
	local slowGateAt = string.find(server, "SummonsLogic.effectsAllowed", 1, true)
	check(slowAt ~= nil and slowGateAt ~= nil, "particle burst and Slow Mode gate exist")
end)

-- ===== 6. HUD wiring =====
test("v53 HUD: SUMMON button, navy panel, OWNED/BUY, CALL and cooldown timer", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'require(ReplicatedStorage:WaitForChild("SummonsLogic"))', "HUD requires SummonsLogic")
	contains(hud, 'local SummonAction = Remotes:WaitForChild("SummonAction")', "HUD remote")
	contains(hud, '"SummonButton"', "HUD SUMMON button")
	contains(hud, 'openPanel("summons")', "button opens the summons panel")
	contains(hud, 'summons = "SUMMON"', "panel title")
	contains(hud, "local function buildSummonsPanel()", "panel builder")
	contains(hud, 'elseif kind == "summons" then', "openPanel case")
	contains(hud, '"BUY $"', "BUY label")
	contains(hud, '"OWNED"', "OWNED label")
	contains(hud, '"CALL"', "CALL label")
	contains(hud, '"BuySummon_"', "BUY button name")
	contains(hud, '"CallSummon_"', "CALL button name")
	contains(hud, "summonActionFlow", "summon action flow")
	contains(hud, "SummonAction:InvokeServer(action, summonId)", "invokes the server")
	contains(hud, "SummonsLogic.rowView", "rows use pure view state")
	contains(hud, "summonTickToken", "cooldown timer task token")
	contains(hud, "READY IN", "cooldown timer text")
	local startAt = string.find(hud, "local function buildSummonsPanel()", 1, true)
	check(startAt ~= nil, "summons builder block found")
	local startPos = startAt :: number
	local endPos = string.find(hud, "\nlocal UPGRADE_ICONS", startPos, true)
	check(endPos ~= nil, "summons builder end found")
	local block = string.sub(hud, startPos, (endPos :: number) - 1)
	check(string.find(block, "Robux", 1, true) == nil, "no Robux in summons panel")
	check(string.find(block, "GamePass", 1, true) == nil, "no GamePass in summons panel")
	check(string.find(block, "glassCard", 1, true) ~= nil, "uses the navy glass style")
end)

print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAILED: " .. f)
	end
	process.exit(1)
end
