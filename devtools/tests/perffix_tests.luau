-- perffix_tests.luau: pure logic tests for the three phone performance fixes.
-- Loads StateDelta, UnitsPanelState and AssetCache from extracted/ (the same code the place runs),
-- checks source wiring in the exported scripts, and measures the new StateChanged delta payload size.
-- Run from devtools/:  lune run tests/perffix_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local OUT_DIR = "extracted/"

local function loadModule(path, ...)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	local env = setmetatable({ ... }, { __index = getfenv(0) })
	setfenv(chunk, env)
	return chunk()
end

local StateDelta = loadModule(OUT_DIR .. "ReplicatedStorage.StateDelta.luau")
local UnitsPanelState = loadModule(OUT_DIR .. "ReplicatedStorage.UnitsPanelState.luau")
local AssetCache = loadModule(OUT_DIR .. "ReplicatedStorage.AssetCache.luau")

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	label = label or "value"
	check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
end

local function deepEqual(a, b)
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in pairs(a) do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in pairs(b) do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, item in pairs(value) do
		out[key] = deepCopy(item)
	end
	return out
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

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local function count(haystack, needle)
	local _, total = string.gsub(haystack, needle, "")
	return total
end

-- ===== StateDelta: delta merge =====
local function makeMaxState()
	local state = {
		coins = 1234567890,
		speed = 4200,
		rebirths = 12,
		rebirthMultiplier = 2.44,
		helperTier = 3,
		helperIncome = 2500,
		cards = {},
		upgrades = { Treadmill = 10, Grip = 10, Luck = 10, Shelf = 10 },
		helpers = { tier = 3 },
		packsOpened = 500,
		incomePerSecond = 150000,
		speedPerSecond = 900,
		carrying = nil,
		carried = {},
		plot = 3,
		plotShared = false,
		treadmillLevel = 12,
		units = {},
		unitIncome = 123456,
		carryingCard = nil,
		carryingCardRarity = nil,
		openLuck = 1.5,
		audioMuted = false,
		audioVolume = 0.5,
	}
	for i = 1, 55 do
		state.cards[i] = true
	end
	for i = 1, 200 do
		table.insert(state.units, {
			uid = i,
			cardId = "card_" .. tostring((i % 55) + 1),
			rarity = "Legendary",
			rank = (i % 5) + 1,
			dx = i * 0.125,
			dz = -i * 0.0625,
			hidden = i % 7 == 0,
		})
	end
	return state
end

test("StateDelta: applying a delta sequence gives the exact full state", function()
	local previous = makeMaxState()
	local full = deepCopy(previous)
	local merged = deepCopy(previous)
	local deltas = 0
	local maxPayloadBytes = 0
	for tick = 1, 360 do
		full.coins = full.coins + 123456.25
		if tick % 3 == 0 then
			full.speed = full.speed + 7
		end
		local delta = StateDelta.diff(previous, full)
		check(delta ~= nil, "tick " .. tick .. " must produce a delta")
		local payload = StateDelta.message(delta)
		check(payload ~= nil, "tick " .. tick .. " message must be valid")
		check(StateDelta.isDelta(payload), "tick payload is tagged as a delta")
		check(payload.delta.coins == full.coins, "coins delta is the absolute new value")
		check(
			payload.delta.units == nil and payload.delta.cards == nil and payload.delta.upgrades == nil,
			"delta only carries scalar tick fields"
		)
		local encoded = serde.encode("json", payload)
		if #encoded > maxPayloadBytes then
			maxPayloadBytes = #encoded
		end
		merged = StateDelta.apply(merged, payload)
		check(deepEqual(merged, full), "tick " .. tick .. " merged state must equal the full table")
		check(merged ~= full, "apply returns a new table, not the full state reference")
		previous = deepCopy(full)
		deltas += 1
	end
	eq(deltas, 360, "delta count")
	check(merged.coins == full.coins, "coins did not drift over 360 ticks")
	check(merged.speed == full.speed, "speed did not drift over 120 training gains")
	check(
		maxPayloadBytes > 0 and maxPayloadBytes <= 48,
		"delta payload stays tiny: " .. tostring(maxPayloadBytes) .. " bytes"
	)
	eq(merged.units[200].uid, 200, "non-tick fields stay intact")
	eq(merged.upgrades.Shelf, 10, "upgrades stay intact")
end)

test("StateDelta: unchanged, bad and full payloads are handled safely", function()
	local state = makeMaxState()
	eq(StateDelta.diff(state, deepCopy(state)), nil, "unchanged state has no delta")
	eq(StateDelta.diff(state, nil), nil, "nil new state has no delta")
	eq(StateDelta.message({}), nil, "empty message is nil")
	eq(StateDelta.message({ coins = 0 / 0 }), nil, "NaN scalar is dropped")
	eq(StateDelta.message({ coins = math.huge }), nil, "infinite scalar is dropped")
	eq(StateDelta.message({ coins = "10" }), nil, "string scalar is dropped")
	check(not StateDelta.isDelta(state), "a full state table is not a delta")
	local merged = StateDelta.apply(state, { delta = { coins = 99, speed = 10, units = "bad", extra = 1 } })
	eq(merged.coins, 99, "valid coins delta applied")
	eq(merged.speed, 10, "valid speed delta applied")
	eq(merged.units, state.units, "full-state field in a delta is ignored")
	eq(merged.extra, nil, "unknown field is ignored")
	eq(StateDelta.apply(state, { delta = { coins = 0 / 0 } }).coins, state.coins, "NaN delta leaves coins unchanged")
	eq(StateDelta.apply(nil, { delta = { coins = 1 } }), nil, "nil state returns nil")
end)

-- ===== UnitsPanelState: 2D tiles + single shared preview selection =====
local function sampleUnits()
	return {
		{ uid = 11, cardId = "c_solo", rank = 3, hidden = false },
		{ uid = 12, cardId = "c_lookism", rank = 1, hidden = true },
		{ uid = 13, cardId = "c_solo", rank = 2, hidden = false },
		{ uid = 14, cardId = "c_noblesse", rank = 4, hidden = false },
		{ uid = 15, cardId = "c_tower", rank = 1, hidden = false },
	}
end

test("UnitsPanelState: open selects the first unit and starts on the card grid", function()
	local units = sampleUnits()
	local st = UnitsPanelState.open(UnitsPanelState.new(), units)
	eq(st.open, true, "panel open")
	eq(st.selectedUid, 11, "first unit selected")
	eq(st.selectedCardId, "c_solo", "first card id")
	eq(st.detailOpen, false, "open lands on the grid")
	check(not UnitsPanelState.needsPreview(st), "grid open needs no detail viewer")
	eq(UnitsPanelState.previewCardId(st), nil, "no detail card while on the grid")
	st = UnitsPanelState.select(st, 14, units)
	eq(st.detailOpen, true, "select opens the detail page")
	eq(UnitsPanelState.previewCardId(st), "c_noblesse", "detail preview card id")
end)

test("UnitsPanelState: select opens the detail page and keeps the index", function()
	local units = sampleUnits()
	local st = UnitsPanelState.open(UnitsPanelState.new(), units)
	st = UnitsPanelState.select(st, 14, units)
	eq(st.selectedUid, 14, "selected uid")
	eq(st.selectedCardId, "c_noblesse", "selected card id")
	eq(st.selectedIndex, 4, "selected index")
	st = UnitsPanelState.select(st, 999, units)
	eq(st.selectedUid, 14, "unknown uid leaves selection alone")
	-- Two units of the same card share one preview card id but keep their own uid.
	st = UnitsPanelState.select(st, 13, units)
	eq(st.selectedUid, 13, "duplicate card selects its own uid")
	eq(UnitsPanelState.previewCardId(st), "c_solo", "preview uses the card id")
	st = UnitsPanelState.back(st)
	eq(st.detailOpen, false, "back returns to the grid")
	eq(st.selectedUid, 13, "back keeps the selection")
	eq(UnitsPanelState.previewCardId(st), nil, "back releases the detail viewer")
end)

test("UnitsPanelState: sync keeps, moves or clears the selection after list changes", function()
	local units = sampleUnits()
	local st = UnitsPanelState.open(UnitsPanelState.new(), units)
	st = UnitsPanelState.select(st, 13, units)
	-- Hide/show only flips a flag: same uid keeps the selection and stays on the detail page.
	local hiddenUnits = deepCopy(units)
	hiddenUnits[3].hidden = true
	st = UnitsPanelState.sync(st, hiddenUnits)
	eq(st.selectedUid, 13, "hide keeps selection")
	eq(st.selectedCardId, "c_solo", "hide keeps preview card")
	eq(st.detailOpen, true, "hide keeps the detail page open")
	check(UnitsPanelState.needsPreview(st), "detail page still needs its viewer")
	-- Sell the selected unit (slot 3 of 5): the next unit at the same slot becomes selected.
	local sold = { units[1], units[2], units[4], units[5] }
	st = UnitsPanelState.sync(st, sold)
	eq(st.selectedUid, 14, "sell picks the unit at the same slot")
	eq(st.selectedCardId, "c_noblesse", "sell updates preview card")
	eq(st.selectedIndex, 3, "sell keeps slot index")
	-- Add a new unit at the front while the selected one is still there: selection stays on it.
	local withNew = deepCopy(sold)
	table.insert(withNew, 1, { uid = 10, cardId = "c_wind", rank = 1, hidden = false })
	st = UnitsPanelState.sync(st, withNew)
	eq(st.selectedUid, 14, "new unit does not steal selection")
	eq(st.selectedIndex, 4, "index follows the moved unit")
	-- Sell the last selected unit at the end of the list: falls back to the new last slot.
	st = UnitsPanelState.select(st, 15, withNew)
	local soldLast = { withNew[1], withNew[2], withNew[3], withNew[4] }
	st = UnitsPanelState.sync(st, soldLast)
	eq(st.selectedUid, 14, "selling the last slot falls back to the new last unit")
	-- Empty list clears the preview target and closes the detail page.
	st = UnitsPanelState.sync(st, {})
	eq(st.selectedUid, nil, "empty list clears uid")
	eq(st.selectedCardId, nil, "empty list clears card id")
	eq(st.detailOpen, false, "empty list closes the detail page")
	check(not UnitsPanelState.needsPreview(st), "empty list needs no preview")
end)

test("UnitsPanelState: close clears everything and reopen starts on the first tile", function()
	local units = sampleUnits()
	local st = UnitsPanelState.open(UnitsPanelState.new(), units)
	st = UnitsPanelState.select(st, 13, units)
	st = UnitsPanelState.close(st)
	eq(st.open, false, "closed flag")
	eq(st.selectedUid, nil, "close clears uid")
	eq(st.selectedCardId, nil, "close clears card id")
	eq(st.detailOpen, false, "close clears detail page")
	eq(UnitsPanelState.previewCardId(st), nil, "closed panel has no preview target")
	check(not UnitsPanelState.needsPreview(st), "closed panel needs no preview")
	st = UnitsPanelState.open(st, units)
	eq(st.selectedUid, 11, "reopen selects first tile")
	st = UnitsPanelState.open(UnitsPanelState.new(), {})
	eq(st.selectedUid, nil, "open with no units selects nothing")
	check(not UnitsPanelState.needsPreview(st), "nothing to preview")
end)

-- ===== AssetCache: keying, timeout and join load plan =====
test("AssetCache: keys are stable, distinct per kind and reject bad input", function()
	eq(AssetCache.key("unit", "u_1"), "unit:u_1", "unit key")
	eq(AssetCache.key("unit", "  u_1  "), "unit:u_1", "trimmed id")
	eq(AssetCache.key("unit", 135232626548054), "unit:135232626548054", "numeric id")
	eq(AssetCache.unitKey("u_1", false), "unit:u_1", "unitKey")
	eq(AssetCache.unitKey("u_1", true), "unit_legacy:u_1", "legacy unit key")
	eq(AssetCache.guardianKey(3), "guardian:3", "guardian key")
	eq(AssetCache.guardianKey(3, true), "guardian_legacy:3", "legacy guardian key")
	eq(AssetCache.helperKey("helper_intern"), "helper:helper_intern", "helper key")
	eq(AssetCache.propKey("treadmill"), "prop:treadmill", "prop key")
	eq(AssetCache.packKey("p1"), "pack:p1", "pack key")
	eq(AssetCache.previewKey("u_1"), "preview:u_1", "preview key")
	check(AssetCache.key("unit", "u_1") ~= AssetCache.key("preview", "u_1"), "preview key is separate from unit key")
	check(AssetCache.key("unit", "u_1") ~= AssetCache.key("unit_legacy", "u_1"), "fallback template has its own key")
	eq(AssetCache.key("bogus", "u_1"), nil, "unknown kind rejected")
	eq(AssetCache.key("unit", ""), nil, "empty id rejected")
	eq(AssetCache.key("unit", "   "), nil, "blank id rejected")
	eq(AssetCache.key("unit", 0 / 0), nil, "NaN id rejected")
	eq(AssetCache.key("unit", math.huge), nil, "infinite id rejected")
	eq(AssetCache.key("unit", 2.5), nil, "fractional id rejected")
	eq(AssetCache.key("unit", {}), nil, "table id rejected")
	local kind, id = AssetCache.parse("preview:card:with:colons")
	eq(kind, "preview", "parse kind")
	eq(id, "card:with:colons", "parse keeps colons in the id")
	eq(AssetCache.parse("bogus:x"), nil, "parse rejects unknown kind")
end)

test("AssetCache: hard timeout expiry is exact and has a safe default", function()
	eq(AssetCache.TimeoutSeconds, 4, "default hard timeout")
	eq(AssetCache.isExpired(100, 103.99, 4), false, "just before timeout")
	eq(AssetCache.isExpired(100, 104, 4), true, "at timeout")
	eq(AssetCache.isExpired(100, 102, 2), true, "custom timeout")
	eq(AssetCache.isExpired(100, 103, nil), false, "nil timeout uses default")
	eq(AssetCache.isExpired(100, 103, 0), false, "zero timeout uses default")
	eq(AssetCache.isExpired(nil, 104, 4), false, "bad start never expires")
	eq(AssetCache.isExpired(100, nil, 4), false, "bad now never expires")
end)

test("AssetCache: preloaded templates mean 0 join loads for 10 and 25 cards", function()
	-- Server start preloads all 55 unit rigs (HatchServer) and all 3 helper rigs (PropServer) in parallel.
	local preloaded = {}
	for i = 1, 55 do
		table.insert(preloaded, AssetCache.unitKey("card_" .. tostring(i), false))
	end
	for _, helperKey in ipairs({ "helper_intern", "helper_editor", "helper_producer" }) do
		table.insert(preloaded, AssetCache.helperKey(helperKey))
	end
	for _, countCards in ipairs({ 10, 25 }) do
		local needed = {}
		for i = 1, countCards do
			table.insert(needed, AssetCache.unitKey("card_" .. tostring(i), false))
		end
		-- A returning player with a hired helper needs the helper template too; join never asks for a preview.
		table.insert(needed, AssetCache.helperKey("helper_editor"))
		local plan = AssetCache.preloadPlan(preloaded, needed)
		eq(plan.loads, 0, tostring(countCards) .. "-card returning player needs zero loads")
		eq(plan.hits, countCards + 1, tostring(countCards) .. "-card every needed key is a cache hit")
		eq(#plan.missing, 0, tostring(countCards) .. "-card missing list is empty")
	end
	-- Without preload the same join would need one load per owned card plus the helper and preview loads.
	local cold = AssetCache.preloadPlan({}, { "unit:a", "unit:b", "helper:helper_editor", "preview:a" })
	eq(cold.loads, 4, "cold join load count")
	-- The preview template is built from the cached unit rig, so it adds no asset load after preload.
	local previewPlan =
		AssetCache.preloadPlan(preloaded, { AssetCache.unitKey("card_1", false), AssetCache.previewKey("card_1") })
	eq(previewPlan.hits, 1, "unit rig is a cache hit for the preview")
	check(AssetCache.previewKey("card_1") ~= nil, "preview template has its own cache key")
	local missingPlan = AssetCache.preloadPlan({ "unit:a", "unit:a" }, { "unit:a", "unit:b", "unit:a", "unit:c" })
	eq(missingPlan.hits, 2, "duplicate needs count as hits")
	eq(missingPlan.loads, 2, "each missing key counts once")
	eq(missingPlan.missing[1], "unit:b", "first missing key")
	eq(missingPlan.missing[2], "unit:c", "second missing key")
end)

-- ===== Source wiring: place scripts use the new modules =====
test("wiring: UNITS panel uses visible live 3D cards, a detail page and a capped viewer pool", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	eq(count(hud, 'Instance.new%("ViewportFrame"%)'), 1, "one ViewportFrame builder reused by the viewer pool")
	eq(count(hud, 'Instance.new%("WorldModel"%)'), 1, "one WorldModel builder reused by the viewer pool")
	check(string.find(hud, "UnitsPanelState", 1, true) ~= nil, "panel uses UnitsPanelState")
	check(string.find(hud, 'UnitPreview:InvokeServer("none")', 1, true) ~= nil, "close releases preview models")
	check(string.find(hud, "GetBoundingBox", 1, true) ~= nil, "viewer frames the real model")
	check(string.find(hud, "viewer.model:PivotTo", 1, true) ~= nil, "live viewers turn the real model")
	check(string.find(hud, "UnitPreviewLogic.buildPlan", 1, true) ~= nil, "viewer plan uses the pure preview logic")
	check(string.find(hud, "UnitPreviewLogic.closeCleanup", 1, true) ~= nil, "close uses the pure cleanup")
	check(string.find(hud, "DetailBackBtn", 1, true) ~= nil, "detail page Back button exists")
	check(string.find(hud, "unitSpinners", 1, true) == nil, "per-card spinner list is gone")
	check(string.find(hud, "buildUnitCard", 1, true) == nil, "old per-card builder is gone")
	check(
		string.find(hud, "HideBtn", 1, true) ~= nil and string.find(hud, "SellBtn", 1, true) ~= nil,
		"HIDE/SHOW and SELL buttons stay"
	)
	check(
		string.find(hud, "UnitsIncome", 1, true) ~= nil and string.find(hud, "unitsSigNow", 1, true) ~= nil,
		"income text and refresh keep working"
	)
	check(string.find(hud, 'unitsGrid.Name = "UnitsGrid"', 1, true) ~= nil, "scrolling grid stays")
	eq(count(hud, "GetState:InvokeServer"), 1, "HUD keeps only one join GetState call")
	check(string.find(hud, "StateDelta.apply(state, payload)", 1, true) ~= nil, "HUD merges tick deltas")
end)

test("wiring: server caches templates, preloads in parallel and sends scalar tick deltas", function()
	local hatch = readExtracted("ServerScriptService.HatchServer.luau")
	check(string.find(hatch, "RigCache.preload(", 1, true) ~= nil, "unit/pack templates preload at server start")
	check(
		string.find(hatch, "RigCache.spawn(AssetCache.unitKey", 1, true) ~= nil,
		"units clone from the template cache"
	)
	check(
		string.find(hatch, "RigCache.spawn(AssetCache.packKey", 1, true) ~= nil,
		"buried packs clone from the template cache"
	)
	check(string.find(hatch, 'ensureRemoteFunction("UnitPreview")', 1, true) ~= nil, "UnitPreview remote exists")
	check(string.find(hatch, "releaseLivePreview(player)", 1, true) ~= nil, "previews are destroyed on close and leave")
	check(
		string.find(hatch, "ensurePreview(record.cardId)", 1, true) == nil,
		"join does not build previews for every unit"
	)

	local gameServer = readExtracted("ServerScriptService.GameServer.luau")
	check(
		string.find(gameServer, "pushDelta(player, { coins = data.coins })", 1, true) ~= nil,
		"income tick sends a coins delta"
	)
	check(
		string.find(gameServer, "return RigCache.spawn(cacheKey, function(folder, buildCF)", 1, true) ~= nil
			and string.find(gameServer, "AssetCache.guardianLegacyR15Key(zone)", 1, true) ~= nil,
		"guardians clone from the template cache"
	)
	check(
		string.find(gameServer, "RigCache.preload(AssetCache.guardianKey", 1, true) ~= nil,
		"guardians preload in parallel"
	)
	check(string.find(gameServer, "task.delay(1, function()", 1, true) == nil, "duplicate delayed join push is gone")
	eq(count(gameServer, "pushDelta%(player, { coins = data.coins }%)"), 1, "income tick delta call count")

	local treadmill = readExtracted("ServerScriptService.TreadmillServer.luau")
	check(
		string.find(treadmill, "pushDelta(player, { speed = data.speed, bestSpeed = data.bestSpeed })", 1, true) ~= nil,
		"training sends a speed and bestSpeed delta"
	)
	check(
		string.find(treadmill, "session.pushAccum >= 0.25", 1, true) == nil,
		"4 Hz full-state training pushes are gone"
	)

	local propServer = readExtracted("ServerScriptService.PropServer.luau")
	check(string.find(propServer, "RigCache.preload(AssetCache.propKey", 1, true) ~= nil, "props preload in parallel")
	check(
		string.find(propServer, "RigCache.preload(AssetCache.helperKey", 1, true) ~= nil,
		"helpers preload in parallel"
	)
	check(
		string.find(propServer, "RigCache.spawn(cacheKey", 1, true) ~= nil,
		"prop and helper rigs clone from the template cache"
	)

	local propClient = readExtracted("StarterPlayer.StarterPlayerScripts.PropClient.luau")
	eq(count(propClient, "GetState:InvokeServer"), 1, "PropClient GetState is a single lazy fallback")
	check(string.find(propClient, "StateDelta.isDelta(newState)", 1, true) ~= nil, "board ignores tick deltas")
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
