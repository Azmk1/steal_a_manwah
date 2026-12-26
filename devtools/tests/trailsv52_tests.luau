--!strict
-- trailsv52_tests.luau: 0.52.0 (Roblox v52) movement trails.
-- Covers prices, buy/equip rules, double-tap no double charge, save shape, old-save load,
-- Slow Mode behaviour and server/HUD/VFX wiring. Run from devtools/:
-- lune run tests/trailsv52_tests.luau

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

local TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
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
modules.TrailsLogic = TrailsLogic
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

modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({
	game = serviceStub,
	require = sharedRequire,
}))
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({
	game = serviceStub,
	require = sharedRequire,
}))
modules.SlowModeLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SlowModeLogic.luau", sandbox({}))
modules.MovementMath = loadModule(OUT_DIR .. "ReplicatedStorage.MovementMath.luau", sandbox({}))

local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic
local SlowModeLogic = modules.SlowModeLogic
local MovementMath = modules.MovementMath

-- ===== 1. Trails, prices and colours =====
test("v52 trails: five trails in tier order with the exact locked colours and prices", function()
	local expected = {
		{ id = "dust", tier = "Common", color = "#8E98A6", price = 2500 },
		{ id = "tide", tier = "Rare", color = "#4A8BE0", price = 30000 },
		{ id = "pulse", tier = "Epic", color = "#9B5CF0", price = 100000 },
		{ id = "solar", tier = "Legendary", color = "#F2B93B", price = 220000 },
		{ id = "crimson", tier = "Mythic", color = "#E0362F", price = 380000 },
	}
	eq(TrailsLogic.Count, 5, "five trails")
	eq(#TrailsLogic.Trails, 5, "ordered list length")
	for i, row in ipairs(expected) do
		local def = TrailsLogic.Trails[i]
		eq(def.id, row.id, "trail id " .. i)
		eq(def.tier, row.tier, row.id .. " tier")
		eq(def.colorHex, row.color, row.id .. " tier colour")
		eq(def.price, row.price, row.id .. " price")
		eq(TrailsLogic.TierColors[row.tier], row.color, row.tier .. " tier colour table")
		check(type(def.name) == "string" and #def.name > 3, row.id .. " name")
		check(TrailsLogic.getTrail(row.id) == def, row.id .. " lookup")
	end
	eq(TrailsLogic.getTrail("nope"), nil, "unknown id lookup")
	eq(TrailsLogic.getTrail(nil), nil, "nil id lookup")
	eq(TrailsLogic.getTrail(12 :: any), nil, "number id lookup")
end)

test("v52 trails: looks differ in colour, texture and shape and reuse existing fx texture ids", function()
	local vfx = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau")
	local catalog = fs.readFile("../ServerStorage/VfxCatalog.lua")
	local seenTextures: { [string]: boolean } = {}
	local seenWidths: { [number]: boolean } = {}
	local seenLifetimes: { [number]: boolean } = {}
	for _, def in ipairs(TrailsLogic.Trails) do
		check(not seenTextures[def.texture], def.id .. " ribbon texture differs from earlier trails")
		seenTextures[def.texture] = true
		check(not seenWidths[def.width], def.id .. " width differs")
		seenWidths[def.width] = true
		check(not seenLifetimes[def.lifetime], def.id .. " lifetime differs")
		seenLifetimes[def.lifetime] = true
		check(def.width > 0 and def.lifetime > 0 and def.textureLength > 0, def.id .. " positive shape")
		local ribbonId = string.match(def.texture, "rbxassetid://(%d+)")
		check(ribbonId ~= nil, def.id .. " ribbon asset id")
		check(string.find(vfx, def.texture, 1, true) ~= nil, def.id .. " ribbon texture exists in MovementVfx ASSETS")
		local particleId = string.match(def.particleTexture, "rbxassetid://(%d+)")
		check(particleId ~= nil, def.id .. " particle asset id")
		check(
			string.find(vfx, def.particleTexture, 1, true) ~= nil
				or string.find(catalog, def.particleTexture, 1, true) ~= nil,
			def.id .. " particle texture exists in fx assets"
		)
		local rgb = TrailsLogic.rgb(def.colorHex)
		eq(string.format("#%02X%02X%02X", rgb.r, rgb.g, rgb.b), def.colorHex, def.id .. " hex parser")
		check(def.previewThickness >= 6, def.id .. " preview thickness")
		check(#def.blurb > 5, def.id .. " blurb")
	end
	eq(TrailsLogic.rgb("#ABCDEF").r, 171, "hex red")
	eq(TrailsLogic.rgb("#ABCDEF").g, 205, "hex green")
	eq(TrailsLogic.rgb("#ABCDEF").b, 239, "hex blue")
	eq(TrailsLogic.rgb("bad").r, 255, "bad hex gives white")
	eq(TrailsLogic.rgb(nil).g, 255, "nil hex gives white")
	local wSlow = TrailsLogic.trailWidth(TrailsLogic.Trails[1], 0)
	local wFast = TrailsLogic.trailWidth(TrailsLogic.Trails[1], 1)
	eq(wSlow, TrailsLogic.Trails[1].width * 0.45, "width 45% at 0")
	eq(wFast, TrailsLogic.Trails[1].width, "width 100% at 1")
	local keys = TrailsLogic.trailTransparency(TrailsLogic.Trails[4], 1)
	eq(#keys, 3, "three transparency keys")
	eq(keys[3].value, 1, "tail transparent")
	check(keys[1].value < keys[2].value, "head more opaque than mid")
	local colors = TrailsLogic.colorKeys(TrailsLogic.Trails[5])
	eq(colors[2].hex, "#E0362F", "mid key is tier colour")
end)

test("v52 trails: coin-only pricing has no Robux or paid hooks", function()
	for _, def in ipairs(TrailsLogic.Trails) do
		check(def.price > 0 and def.price == math.floor(def.price), def.id .. " whole coin price")
		eq(def.price % 100, 0, def.id .. " price in coins")
	end
	local src = readExtracted("ReplicatedStorage.TrailsLogic.luau")
	for _, bad in ipairs({ "Robux", "robux", "DeveloperProduct", "GamePass", "MarketplaceService", "Purchase" }) do
		check(string.find(src, bad, 1, true) == nil, "no paid hook in TrailsLogic: " .. bad)
	end
end)

-- ===== 2. Buy rules and no double charge =====
test("v52 buy: needs enough coins, unknown ids and poor balances are rejected without change", function()
	local none = TrailsLogic.defaultState()
	local unknown = TrailsLogic.buy(none, "nope", 999999)
	eq(unknown.ok, false, "unknown rejected")
	eq(unknown.reason, "Unknown trail.", "unknown reason")
	local poor = TrailsLogic.buy(none, "dust", 2499)
	eq(poor.ok, false, "short by 1 coin rejected")
	eq(poor.reason, "Needs $2,500 coins.", "short reason")
	eq(poor.trails.owned and #poor.trails.owned, 0, "poor buy changes nothing")
	eq(poor.balance, 2499, "poor balance kept")
	local nan = TrailsLogic.buy(none, "dust", 0 / 0)
	eq(nan.ok, false, "NaN coins rejected")
	local inf = TrailsLogic.buy(none, "dust", math.huge)
	eq(inf.ok, false, "infinity coins rejected")
	eq(TrailsLogic.buy(none, "dust", "2500" :: any).ok, false, "text coins rejected")
end)

test("v52 buy: success charges the exact price, adds ownership in tier order and does not equip", function()
	local none = TrailsLogic.defaultState()
	local bought = TrailsLogic.buy(none, "tide", 40000)
	eq(bought.ok, true, "tide bought")
	eq(bought.cost, 30000, "tide cost")
	eq(bought.balance, 10000, "tide balance")
	eq(#bought.trails.owned, 1, "one owned")
	eq(bought.trails.owned[1], "tide", "tide owned")
	eq(bought.trails.equipped, "", "buy does not equip")
	eq(#none.owned, 0, "input state not mutated")
	local second = TrailsLogic.buy(bought.trails, "dust", 5000)
	eq(second.ok, true, "dust bought after tide")
	eq(second.trails.owned[1], "dust", "owned kept in tier order")
	eq(second.trails.owned[2], "tide", "second owned in tier order")
	eq(second.balance, 2500, "second balance")
	local all = TrailsLogic.defaultState()
	local total = 0
	for _, def in ipairs(TrailsLogic.Trails) do
		total += def.price
		local result = TrailsLogic.buy(all, def.id, def.price)
		eq(result.ok, true, def.id .. " exact price accepted")
		eq(result.balance, 0, def.id .. " exact balance")
		all = result.trails
	end
	eq(total, 732500, "all five trails total")
	eq(#all.owned, 5, "all five owned")
end)

test("v52 buy: a fast double tap on BUY is rejected the second time and never charges twice", function()
	local state = TrailsLogic.defaultState()
	local first = TrailsLogic.buy(state, "pulse", 150000)
	eq(first.ok, true, "first tap buys")
	eq(first.balance, 50000, "first charge 100,000")
	local second = TrailsLogic.buy(first.trails, "pulse", first.balance)
	eq(second.ok, false, "second tap rejected")
	eq(second.reason, "You already own Violet Pulse.", "second tap reason")
	eq(second.balance, 50000, "second tap charges nothing")
	eq(#second.trails.owned, 1, "still one owned")
	-- The server handler mutates data before spawning the save, so two rapid calls see the owned flag.
	local server = readExtracted("ServerScriptService.GameServer.luau")
	contains(server, "TrailAction.OnServerInvoke", "TrailAction handler")
	contains(server, "TrailsLogic.buy(current, trailId, data.coins)", "handler calls pure buy")
	contains(server, "data.trails = result.trails", "handler writes owned trails before save")
	contains(server, "data.coins = result.balance", "handler writes charged balance")
	local buyAt = string.find(server, "TrailsLogic.buy(current, trailId, data.coins)", 1, true)
	local saveAt = string.find(server, 'reason = "trail_buy"', 1, true)
	check(buyAt ~= nil and saveAt ~= nil and buyAt < saveAt, "buy check/mutation comes before the save")
end)

-- ===== 3. Equip rules =====
test("v52 equip: only owned trails equip, one at a time, none clears, unknown rejected", function()
	local none = TrailsLogic.defaultState()
	local unowned = TrailsLogic.equip(none, "solar")
	eq(unowned.ok, false, "unowned equip rejected")
	eq(unowned.reason, "Buy this trail first.", "unowned reason")
	eq(TrailsLogic.equip(none, "nope").ok, false, "unknown equip rejected")
	local noId = TrailsLogic.equip({ owned = { "dust", "tide" }, equipped = "dust" }, "none")
	eq(noId.ok, true, "equip none clears")
	eq(noId.trails.equipped, "", "none gives empty equipped")
	local cleared = TrailsLogic.equip({ owned = { "dust", "tide" }, equipped = "dust" }, "")
	eq(cleared.ok, true, "empty string clears")
	eq(cleared.trails.equipped, "", "empty gives empty equipped")

	local state = { owned = { "dust", "tide", "crimson" }, equipped = "" }
	local eqDust = TrailsLogic.equip(state, "dust")
	eq(eqDust.ok, true, "equip owned dust")
	eq(eqDust.trails.equipped, "dust", "dust equipped")
	local eqCrimson = TrailsLogic.equip(eqDust.trails, "crimson")
	eq(eqCrimson.ok, true, "equip owned crimson")
	eq(eqCrimson.trails.equipped, "crimson", "one trail equipped: crimson replaces dust")
	eq(#eqCrimson.trails.owned, 3, "equip does not change ownership")
	local again = TrailsLogic.equip(eqCrimson.trails, "crimson")
	eq(again.ok, true, "re-equip same trail is idempotent")
	eq(again.trails.equipped, "crimson", "still crimson")
	local unowned2 = TrailsLogic.equip(eqCrimson.trails, "solar")
	eq(unowned2.ok, false, "owned crimson cannot equip unowned solar")
	eq(unowned2.trails.equipped, "crimson", "failed equip keeps current trail")
	local noneAgain = TrailsLogic.equip(eqCrimson.trails, "none")
	eq(noneAgain.ok, true, "unequip with none")
	eq(noneAgain.trails.equipped, "", "equipped cleared")
	eq(TrailsLogic.isEquipped(eqCrimson.trails, "crimson"), true, "isEquipped helper")
	eq(TrailsLogic.isEquipped(noneAgain.trails, "crimson"), false, "isEquipped after clear")
	eq(TrailsLogic.isOwned(eqCrimson.trails, "tide"), true, "isOwned helper")
	eq(TrailsLogic.isOwned(eqCrimson.trails, "solar"), false, "isOwned false helper")
	local row = TrailsLogic.rowView(eqCrimson.trails, "crimson", 0)
	eq(row.owned, true, "row owned")
	eq(row.equipped, true, "row equipped")
	eq(row.affordable, false, "row affordable with 0 coins")
	eq(TrailsLogic.rowView({ owned = {}, equipped = "" }, "dust", 2500).affordable, true, "row can afford dust")
end)

-- ===== 4. Save shape and old-save load =====
test("v52 save: trails is one schema field with a clean default and round-trips", function()
	local fresh = SaveLogic.defaults()
	check(type(fresh.trails) == "table", "defaults have trails table")
	eq(#fresh.trails.owned, 0, "default owns nothing")
	eq(fresh.trails.equipped, "", "default equips none")
	eq(#SaveLogic.Fields, 27, "SaveLogic field count with trails")
	local hasTrails = false
	for _, name in ipairs(SaveLogic.Fields) do
		if name == "trails" then
			hasTrails = true
		end
	end
	check(hasTrails, "trails is a schema field")
	local saved = {
		coins = 1234.5,
		speed = 421,
		trails = { owned = { "crimson", "dust", "tide" }, equipped = "tide" },
	}
	local clean = SaveLogic.sanitize(saved)
	eq(clean.trails.owned[1], "dust", "owned sorted in tier order (dust)")
	eq(clean.trails.owned[2], "tide", "owned sorted in tier order (tide)")
	eq(clean.trails.owned[3], "crimson", "owned sorted in tier order (crimson)")
	eq(clean.trails.equipped, "tide", "equipped survives")
	local again = SaveLogic.sanitize(clean)
	eq(again.trails.equipped, "tide", "round trip keeps equipped")
	eq(#again.trails.owned, 3, "round trip keeps owned")
	eq(clean.coins, 1234.5, "other fields untouched")
	eq(clean.speed, 421, "speed untouched")
end)

test("v52 save: old saves without trails load fine as none owned, none equipped", function()
	local old = SaveLogic.sanitize({
		coins = 500,
		speed = 50,
		rebirths = 1,
		cards = { ["p1-09"] = 2 },
		helpers = { tier = 2 },
		slowMode = true,
		units = { { uid = 1, cardId = "p1-09", rank = 1 } },
	})
	eq(#old.trails.owned, 0, "old save owns no trails")
	eq(old.trails.equipped, "", "old save equips none")
	eq(old.coins, 500, "old coins kept")
	eq(old.helpers.tier, 2, "old helper kept")
	eq(old.slowMode, true, "old slow mode kept")
	eq(SaveLogic.sanitize(nil).trails.equipped, "", "nil save loads none")
	eq(SaveLogic.sanitize("bad").trails.equipped, "", "corrupt save loads none")
	eq(TrailsLogic.sanitizeState(nil).equipped, "", "nil trails state")
	eq(TrailsLogic.sanitizeState("bad").equipped, "", "text trails state")
	eq(#TrailsLogic.sanitizeState({ owned = "dust" }).owned, 0, "non-table owned dropped")
end)

test("v52 save: bad trail fields drop unknown ids, duplicates and unowned equipped", function()
	local mixed = SaveLogic.sanitize({
		coins = 10,
		trails = {
			owned = { "dust", "dust", "nope", 12, "solar", "tide" },
			equipped = "crimson",
			extra = "drop",
		},
	})
	eq(#mixed.trails.owned, 3, "duplicates and unknown ids dropped")
	eq(mixed.trails.owned[1], "dust", "dust kept")
	eq(mixed.trails.owned[2], "tide", "tide kept")
	eq(mixed.trails.owned[3], "solar", "solar kept")
	eq(mixed.trails.equipped, "", "equipped trail not owned is cleared")
	eq(mixed.trails.extra, nil, "extra field dropped")
	local badEquip = SaveLogic.sanitize({ trails = { owned = { "tide" }, equipped = "nope" } })
	eq(badEquip.trails.equipped, "", "unknown equipped cleared")
	local badEquipType = SaveLogic.sanitize({ trails = { owned = { "tide" }, equipped = 5 } })
	eq(badEquipType.trails.equipped, "", "non-string equipped cleared")
	local dupEquip = SaveLogic.sanitize({ trails = { owned = { "solar", "solar" }, equipped = "solar" } })
	eq(#dupEquip.trails.owned, 1, "duplicate equipped still one owned")
	eq(dupEquip.trails.equipped, "solar", "valid equipped kept")
	local logicOld = GameLogic.sanitizeData({ coins = 100, trailers = { owned = { "dust" } } })
	eq(#logicOld.trails.owned, 0, "GameLogic old save has empty trails")
	eq(logicOld.trails.equipped, "", "GameLogic old save equips none")
	local logicNew = GameLogic.sanitizeData({
		coins = 100,
		trails = { owned = { "dust", "nope" }, equipped = "dust" },
	})
	eq(#logicNew.trails.owned, 1, "GameLogic keeps known trail")
	eq(logicNew.trails.equipped, "dust", "GameLogic keeps equipped trail")
	local logicBad = GameLogic.sanitizeData({ trails = { owned = { "tide" }, equipped = "dust" } })
	eq(logicBad.trails.equipped, "", "GameLogic clears unowned equipped")
end)

-- ===== 5. Slow Mode and movement-only visibility =====
test("v52 visibility: trail shows only on sprint, slide, dodge or wall run, never idle or walking", function()
	eq(TrailsLogic.movementActive({}), false, "idle")
	eq(TrailsLogic.movementActive({ sprinting = false, sliding = false }), false, "walking")
	eq(TrailsLogic.movementActive({ sprinting = true }), true, "sprint")
	eq(TrailsLogic.movementActive({ sliding = true }), true, "slide")
	eq(TrailsLogic.movementActive({ dashing = true }), true, "dodge dash")
	eq(TrailsLogic.movementActive({ wallRunning = true }), true, "wall run")
	eq(TrailsLogic.movementActive(nil), false, "nil flags")
	eq(TrailsLogic.trailVisible("dust", true, false), true, "equipped + moving + full = visible")
	eq(TrailsLogic.trailVisible("dust", false, false), false, "walking hides trail")
	eq(TrailsLogic.trailVisible("", true, false), false, "none equipped hides trail")
	eq(TrailsLogic.trailVisible(nil, true, false), false, "nil equipped hides trail")
	eq(TrailsLogic.trailVisible("nope", true, false), false, "unknown equipped hides trail")
	eq(TrailsLogic.trailVisible("dust", "yes", false), false, "non-boolean movement hides trail")
	eq(TrailsLogic.trailVisible("crimson", true, true), false, "Slow Mode hides trail")
	eq(TrailsLogic.trailVisible("crimson", false, true), false, "Slow Mode and walking hides trail")
	eq(SlowModeLogic.profile(true).trails, false, "Slow Mode profile drops trails")
	eq(SlowModeLogic.profile(false).trails, true, "full profile keeps trails")
end)

test("v52 visibility: Slow Mode keeps movement speed unchanged", function()
	eq(MovementMath.slowModeSpeed(16, true), 16, "walk speed 16 on")
	eq(MovementMath.slowModeSpeed(16, false), 16, "walk speed 16 off")
	eq(MovementMath.slowModeSpeed(24, true), 24, "sprint speed 24 on")
	eq(MovementMath.slowModeSpeed(12.8, true), 12.8, "carry slow on")
	eq(SlowModeLogic.walkSpeed(16, true), 16, "SlowModeLogic walk speed unchanged")
	eq(GameConfig.WalkSpeed, 16, "config walk speed 16")
	local client = readExtracted("StarterPlayer.StarterPlayerScripts.MovementClient.luau")
	contains(client, "MovementMath.slowModeSpeed(baseSpeed", "MovementClient keeps the shared speed rule")
	check(string.find(client, "TrailsLogic", 1, true) == nil, "trail logic never touches movement speed")
end)

test("v52 wiring: MovementVfx uses the equipped trail, movement-only gate and Slow Mode stop", function()
	local vfx = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau")
	contains(vfx, 'require(ReplicatedStorage:WaitForChild("TrailsLogic"))', "MovementVfx requires TrailsLogic")
	contains(vfx, 'GetAttribute("EquippedTrail")', "reads the server-published equipped trail")
	contains(vfx, "TrailsLogic.movementActive", "uses the pure movement gate")
	contains(vfx, "TrailsLogic.trailVisible", "uses the pure visibility rule")
	contains(vfx, "state.dashTrailUntil", "dodge dash window keeps the trail visible")
	contains(vfx, "trailEmitter", "particle ribbon emitter")
	contains(vfx, "updateTrail(intensity, trailOn", "trail enabled only by the gate")
	contains(vfx, "setEmitter(trailEmitter, false, 0)", "Slow Mode stops the trail emitter")
	contains(vfx, 'GetAttribute("SlowMode") == true', "MovementVfx reads Slow Mode")
	contains(vfx, "stopAllEmitters()", "Slow Mode calls stopAllEmitters")
	local slowAt = string.find(vfx, "if slowModeActive() then", 1, true)
	local stopAt = string.find(vfx, "stopAllEmitters()", 1, true)
	check(slowAt ~= nil and stopAt ~= nil, "Slow Mode branch exists")
end)

-- ===== 6. Remote and server wiring =====
test("v52 server: TrailAction is NetGuard guarded, server checked and saved", function()
	local net = readExtracted("ReplicatedStorage.NetGuard.luau")
	contains(net, "TrailAction = { Rate = 5, Burst = 8 }", "NetGuard rate limit")
	contains(net, "TrailAction = {", "NetGuard schema starts")
	contains(net, '{ Kind = "enum", Values = { "buy", "equip" } }', "NetGuard action enum")
	contains(net, '{ Kind = "enum", Values = { "none", "dust", "tide", "pulse", "solar", "crimson" } }', "NetGuard trail enum")
	local server = readExtracted("ServerScriptService.GameServer.luau")
	contains(server, 'local TrailAction = Remotes:FindFirstChild("TrailAction")', "finds TrailAction remote")
	contains(server, 'TrailAction.Name = "TrailAction"', "creates TrailAction remote")
	contains(server, 'NetGuard.check(player, "TrailAction", action, trailId)', "NetGuard check")
	contains(server, "TrailsLogic.equip(current, trailId)", "equip uses pure logic")
	contains(server, 'action == "buy"', "buy branch")
	contains(server, 'action == "equip"', "equip branch")
	contains(server, 'player:SetAttribute("EquippedTrail",', "publishes equipped trail attribute")
	contains(server, "trails = TrailsLogic.sanitizeState(data.trails)", "state carries trails")
	contains(server, 'reason = "trail_buy"', "buy saves")
	contains(server, 'reason = "trail_equip"', "equip saves")
	local netModule = loadModule(OUT_DIR .. "ReplicatedStorage.NetGuard.luau", sandbox({ warn = function() end }))
	local player = { Name = "TrailTester" }
	eq(netModule.check(player, "TrailAction", "buy", "dust"), true, "valid buy accepted")
	eq(netModule.check(player, "TrailAction", "equip", "none"), true, "valid equip none accepted")
	eq(netModule.check(player, "TrailAction", "buy", "nope"), false, "unknown trail id rejected")
	eq(netModule.check(player, "TrailAction", "sell", "dust"), false, "unknown action rejected")
	eq(netModule.check(player, "TrailAction", "buy", 5), false, "wrong type rejected")
	eq(netModule.check(player, "TrailAction", "buy"), false, "missing arg rejected")
end)

-- ===== 7. HUD wiring =====
test("v52 HUD: TRAILS button, navy panel, BUY/OWNED/EQUIP rows and live preview", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'require(ReplicatedStorage:WaitForChild("TrailsLogic"))', "HUD requires TrailsLogic")
	contains(hud, 'local TrailAction = Remotes:WaitForChild("TrailAction")', "HUD remote")
	contains(hud, '"TrailsButton"', "HUD TRAILS button")
	contains(hud, "openPanel(\"trails\")", "button opens the trails panel")
	contains(hud, 'trails = "Trails"', "panel title")
	contains(hud, "local function buildTrailsPanel()", "panel builder")
	contains(hud, 'elseif kind == "trails" then', "openPanel case")
	contains(hud, "TrailPreview", "live preview frame")
	contains(hud, "trailPreviewTweens", "live preview tween cleanup")
	contains(hud, '"BUY $"', "BUY label")
	contains(hud, '"OWNED"', "OWNED label")
	contains(hud, '"EQUIP"', "EQUIP label")
	contains(hud, '"EQUIPPED"', "EQUIPPED label")
	contains(hud, '"BuyTrail_"', "BUY button name")
	contains(hud, '"EquipTrail_"', "EQUIP button name")
	contains(hud, "trailActionFlow", "trail action flow")
	contains(hud, "TrailAction:InvokeServer(action, trailId)", "invokes the server")
	contains(hud, "TrailsLogic.rowView", "rows use pure view state")
	contains(hud, "elseif kind == \"trails\" then", "panelSig handles trails")
	local startAt = string.find(hud, "local function buildTrailsPanel()", 1, true)
	local endAt = string.find(hud, "\nend\n", startAt :: number, true)
	check(startAt ~= nil and endAt ~= nil, "trails builder block found")
	local block = string.sub(hud, startAt :: number, (endAt :: number) + 4)
	check(string.find(block, "Robux", 1, true) == nil, "no Robux in trails panel")
	check(string.find(block, "GamePass", 1, true) == nil, "no GamePass in trails panel")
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
