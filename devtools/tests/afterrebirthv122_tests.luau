--!strict
-- afterrebirthv122_tests.luau: 0.122.0 After Rebirth stages 1, 2 and 3.
-- Checks every Collector Rank tier and its exact title and detail copy, the rank goal at 55 of
-- 55 cards, the carrying countdown numbers, the collection-complete banner firing once per
-- save and never twice (save v3 migration), and every new string fitting at 320 wide at 15
-- design px.
-- Run from devtools/:  lune run tests/afterrebirthv122_tests.luau

local fs = require("@lune/fs")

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

local color3 = {
	fromRGB = function(r, g, b)
		return { r, g, b }
	end,
}

local modules = {}
modules.GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({ Color3 = color3 }))
local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}
local function sharedRequire(name)
	return modules[name]
end

modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
modules.FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({ game = serviceStub, require = sharedRequire })
)
local FirstHelpLogic = modules.FirstHelpLogic
local CardData = modules.CardData
local SaveLogic = modules.SaveLogic
local GameConfig = modules.GameConfig
local GuiTheme = loadModule(OUT_DIR .. "ReplicatedStorage.GuiTheme.luau", sandbox({ Color3 = color3 }))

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

local function near(actual, expected, tol, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%s: expected %.6f +- %.6f, got %s", label or "value", expected, tol, tostring(actual)), 2)
	end
end

local function test(name, fn)
	local ok, okRes = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(okRes))
		print("FAIL  " .. name .. " -> " .. tostring(okRes))
	end
end

local function contains(haystack, needle, label)
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil,
		(label or "text") .. ": missing " .. tostring(needle)
	)
end

local function absent(haystack, needle, label)
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) == nil,
		(label or "text") .. ": still present " .. tostring(needle)
	)
end

local function countOf(haystack: string, needle: string): number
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

local TIERS = {
	{ name = "Rookie", units = 0 },
	{ name = "Reader", units = 3 },
	{ name = "Scout", units = 6 },
	{ name = "Collector", units = 10 },
	{ name = "Curator", units = 15 },
	{ name = "Archivist", units = 21 },
	{ name = "Chronicler", units = 28 },
	{ name = "Legend", units = 36 },
	{ name = "Manhwa Master", units = 45 },
}

local function unitsFromFirst(n: number)
	local units = {}
	for i = 1, n do
		table.insert(units, { uid = i, cardId = CardData.cards[i].id, rank = 1 })
	end
	return units
end

local function allCardsOwned()
	local cards = {}
	for _, card in ipairs(CardData.cards) do
		cards[card.id] = 1
	end
	return cards
end

-- Independent zone count for the missing units, used as the expected best zone.
local function expectedBestZone(units)
	local owned = {}
	for _, unit in ipairs(units) do
		owned[unit.cardId] = true
	end
	local missing = {}
	for _, card in ipairs(CardData.cards) do
		if not owned[card.id] then
			local zone = tonumber(string.match(card.id, "^p(%d+)")) or 0
			missing[zone] = (missing[zone] or 0) + 1
		end
	end
	local bestZone, bestCount = nil, 0
	for zone, count in pairs(missing) do
		if count > bestCount or (count == bestCount and (bestZone == nil or zone > bestZone)) then
			bestZone = zone
			bestCount = count
		end
	end
	return bestZone
end

-- ===== Version and exact copy strings =====
test("v122 version and exact new copy strings", function()
	eq(GameConfig.Version, "0.125.0", "version")
	eq(#CardData.cards, 55, "card set stays 55 cards")
	eq(FirstHelpLogic.TotalCards, 55, "rank total is 55 cards")
	eq(FirstHelpLogic.Texts.RankTitle, "%s · %d / %d units", "rank title template")
	eq(FirstHelpLogic.Texts.RankNext, "Next: %s · best zone: Zone %d", "rank detail template")
	eq(FirstHelpLogic.Texts.RankTopDetail, "Top rank reached", "top rank detail")
	eq(FirstHelpLogic.Texts.CarryTitle, "Run back to the Safe Zone", "carry title")
	eq(FirstHelpLogic.Texts.CarryDetail, "%s studs to the Safe Zone", "carry detail template")
	eq(FirstHelpLogic.RankBanner.Banner, "COLLECTOR RANK", "rank banner line")
	eq(FirstHelpLogic.RankBanner.Line, "New rank. %d / %d units.", "rank banner title template")
	eq(FirstHelpLogic.RankBanner.Chime, "level_up", "rank chime uses the existing cue")
	eq(FirstHelpLogic.RankBanner.Seconds, 4.5, "rank banner time")
	eq(FirstHelpLogic.CollectionBanner.Banner, "COLLECTION COMPLETE", "collection banner line")
	eq(FirstHelpLogic.CollectionBanner.Title, "All 55 cards owned!", "collection banner title")
	eq(FirstHelpLogic.CollectionBanner.Line, "Every card found. Collector Rank is next.", "collection banner detail")
	eq(FirstHelpLogic.CollectionBanner.Chime, "level_up", "collection chime uses the existing cue")
	eq(FirstHelpLogic.CollectionBanner.Seconds, 4.5, "collection banner time")
	eq(#FirstHelpLogic.RankTiers, 9, "nine Collector Rank tiers")
end)

-- ===== Collector Rank tiers =====
test("v122 every Collector Rank tier: name, threshold, title and detail copy", function()
	local expectedThresholds = { 0, 3, 6, 10, 15, 21, 28, 36, 45 }
	for i, want in ipairs(TIERS) do
		local tier = FirstHelpLogic.RankTiers[i]
		eq(tier.name, want.name, "tier " .. tostring(i) .. " name")
		eq(tier.units, want.units, "tier " .. tostring(i) .. " threshold")
		eq(want.units, expectedThresholds[i], "owner threshold " .. tostring(i))
		eq(FirstHelpLogic.rankIndexFor(want.units), i, "rank at threshold " .. tostring(want.units))
		eq(FirstHelpLogic.rankNameForIndex(i), want.name, "rank name for index " .. tostring(i))
		-- Just below the threshold stays in the previous tier (except the first tier at 0).
		if i > 1 then
			eq(FirstHelpLogic.rankIndexFor(want.units - 1), i - 1, "tier below threshold " .. tostring(want.units))
		end
		local units = unitsFromFirst(want.units)
		local info = FirstHelpLogic.rankGoalInfo({ units = units })
		eq(info.visible, true, "rank goal visible at " .. tostring(want.units))
		eq(info.kind, "rank", "rank goal kind at " .. tostring(want.units))
		eq(info.title, string.format("%s · %d / 55 units", want.name, want.units), "rank goal title at " .. tostring(want.units))
		local nextTier = TIERS[i + 1]
		if nextTier then
			local zone = expectedBestZone(units)
			eq(info.detail, string.format("Next: %s · best zone: Zone %d", nextTier.name, zone), "rank goal detail at " .. tostring(want.units))
			near(info.progress, 0, 1e-9, "rank goal progress at tier start " .. tostring(want.units))
		else
			eq(info.detail, "Top rank reached", "top rank detail copy")
			near(info.progress, 1, 1e-9, "top rank progress is full")
		end
	end
	-- Progress inside a tier runs from 0 to 1 toward the next threshold.
	local legend = FirstHelpLogic.rankGoalInfo({ units = unitsFromFirst(44) })
	eq(legend.title, "Legend · 44 / 55 units", "Legend title at 44 units")
	eq(legend.detail, "Next: Manhwa Master · best zone: Zone 6", "Legend detail at 44 units")
	near(legend.progress, (44 - 36) / (45 - 36), 1e-9, "Legend progress at 44 units")
	local top = FirstHelpLogic.rankGoalInfo({ units = unitsFromFirst(50) })
	eq(top.title, "Manhwa Master · 50 / 55 units", "top rank title at 50 units")
	eq(top.detail, "Top rank reached", "top rank detail at 50 units")
	near(top.progress, 1, 1e-9, "top rank progress at 50 units")
	eq(FirstHelpLogic.rankIndexFor(54), 9, "55 cards max still Manhwa Master")
	eq(FirstHelpLogic.rankIndexFor(-5), 1, "negative units stays Rookie")
	eq(FirstHelpLogic.rankIndexFor(nil), 1, "nil units is Rookie")
	eq(FirstHelpLogic.rankIndexFor("bad"), 1, "bad units is Rookie")
end)

test("v122 distinct units only: duplicate card ids count once", function()
	local dup = {
		{ cardId = "p1-01", rank = 1 },
		{ cardId = "p1-01", rank = 2 },
		{ cardId = "p1-01", rank = 3 },
		{ cardId = "p1-02", rank = 1 },
	}
	eq(FirstHelpLogic.distinctUnitCount(dup), 2, "duplicate ids count once")
	local info = FirstHelpLogic.rankGoalInfo({ units = dup })
	eq(info.title, "Rookie · 2 / 55 units", "rank uses distinct units")
	eq(info.detail, "Next: Reader · best zone: Zone 6", "Rookie detail")
end)

test("v122 best zone: most missing units wins, a tie goes to the higher zone", function()
	-- Own every zone 6 card: zones 1 to 5 each miss 9, so the tie goes to Zone 5.
	local zone6Only = {}
	for _, card in ipairs(CardData.cards) do
		if tonumber(string.match(card.id, "^p(%d+)")) == 6 then
			table.insert(zone6Only, { cardId = card.id })
		end
	end
	eq(FirstHelpLogic.bestZoneForMissingUnits(zone6Only), 5, "tie goes to the higher zone")
	-- Own every zone 5 and 6 card: zones 1 to 4 miss 9, tie goes to Zone 4.
	local zone56 = {}
	for _, card in ipairs(CardData.cards) do
		local zone = tonumber(string.match(card.id, "^p(%d+)"))
		if zone == 5 or zone == 6 then
			table.insert(zone56, { cardId = card.id })
		end
	end
	eq(FirstHelpLogic.bestZoneForMissingUnits(zone56), 4, "next tie goes to Zone 4")
	-- Own 45 first cards: Zone 6 misses all 10, more than any other zone.
	eq(FirstHelpLogic.bestZoneForMissingUnits(unitsFromFirst(45)), 6, "Zone 6 misses the most")
	-- All 55 units owned: no missing unit.
	local all = {}
	for _, card in ipairs(CardData.cards) do
		table.insert(all, { cardId = card.id })
	end
	eq(FirstHelpLogic.bestZoneForMissingUnits(all), nil, "no missing unit at 55 of 55")
end)

test("v122 goal card shows the rank goal at 55 of 55 cards instead of gate or rebirth", function()
	local cards55 = allCardsOwned()
	local units = unitsFromFirst(20)
	-- Before the first rebirth at Speed 0 the normal goal would be the next gate.
	local before = FirstHelpLogic.goalInfo({ units = units, cards = cards55, speed = 0, rebirths = 0 })
	eq(before.kind, "rank", "rank goal before first rebirth")
	eq(before.title, "Curator · 20 / 55 units", "rank goal title at 55 of 55 cards")
	eq(before.detail, "Next: Archivist · best zone: Zone 6", "rank goal detail at 55 of 55 cards")
	-- After rebirths at high Speed the normal goal would be the next rebirth.
	local after = FirstHelpLogic.goalInfo({ units = units, cards = cards55, speed = 9000, rebirths = 4, treadmillLevel = 3 })
	eq(after.kind, "rank", "rank goal after rebirth")
	eq(after.title, "Curator · 20 / 55 units", "rank goal title after rebirth")
	-- Rebirth ready is also replaced by the rank goal once all 55 cards are owned.
	local ready = FirstHelpLogic.goalInfo({ units = units, cards = cards55, speed = 1000, rebirths = 0 })
	eq(ready.kind, "rank", "rank goal replaces Rebirth ready at 55 of 55 cards")
	-- 54 of 55 cards keeps the normal gate and rebirth goals.
	local gate = FirstHelpLogic.goalInfo({ units = units, cards = allCardsOwned(), speed = 0, rebirths = 0 })
	eq(gate.kind, "rank", "rank goal at 55 cards")
	local cards54 = allCardsOwned()
	cards54[CardData.cards[1].id] = nil
	local notYet = FirstHelpLogic.goalInfo({ units = units, cards = cards54, speed = 0, rebirths = 0 })
	eq(notYet.kind, "gate", "54 of 55 cards keeps the gate goal")
	-- Before the first unit the hatch goal still comes first.
	local fresh = FirstHelpLogic.goalInfo({ units = {}, cards = {}, speed = 0, rebirths = 0 })
	eq(fresh.kind, "hatch", "no unit yet keeps the hatch goal")
	-- The HUD reads the same pure goal logic and the goal card bar uses the rank progress.
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "lastGoal = FirstHelpLogic.goalInfo(", "HUD goal uses rank, carry and live Z")
	contains(hud, 'player:GetAttribute("CarryingCardId") or ""', "HUD goal passes the carried card")
	contains(hud, "currentPlayerZ()", "HUD goal passes live Z")
	contains(hud, "currentPlayerInBase()", "HUD goal passes base entry")
	contains(hud, "lastGoal.progress", "goal bar uses the goal progress")
end)

test("v122 rank-up banner reuses the chapter banner and chime, session only", function()
	for i, want in ipairs(TIERS) do
		for _, count in ipairs({ want.units, want.units + 2 }) do
			local info = FirstHelpLogic.rankBannerInfo(i, count)
			eq(info.banner, "COLLECTOR RANK", "rank banner line")
			eq(info.title, want.name, "rank banner title")
			eq(info.line, string.format("New rank. %d / 55 units.", math.min(55, count)), "rank banner line copy")
		end
	end
	eq(FirstHelpLogic.rankBannerInfo(0, 3), nil, "no rank index 0")
	eq(FirstHelpLogic.rankBannerInfo(10, 3), nil, "no rank index 10")
	eq(FirstHelpLogic.rankBannerInfo(nil, 3), nil, "no nil rank index")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local rankBannerShown = {}", "rank banner table is session only")
	contains(gs, "rankBannerShown[player] = rankNow", "server records the rank announced this session")
	contains(gs, "rankBannerShown[player] = nil", "rank banner session state cleared on leave")
	contains(gs, 'player:SetAttribute("RankBanner", rankIndex)', "server tells the HUD the rank-up banner")
	contains(gs, "audioCue(player, FirstHelpLogic.RankBanner.Chime or \"level_up\")", "rank-up plays the existing chime")
	contains(gs, "FirstHelpLogic.RankBanner.Seconds", "rank-up uses the banner time")
	contains(gs, "showRankBanner(player, rankNow)", "rank-up fires on rank change")
	absent(gs, "data.rankBanner", "rank banner is never saved")
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	absent(save, "RankBanner", "save module never stores the rank banner")
	absent(save, "rankBanner", "save module never stores the rank banner")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'GetAttributeChangedSignal("RankBanner")', "HUD listens for the rank-up banner")
	contains(hud, "local function showRankUpBanner", "HUD rank-up banner handler")
	contains(hud, "showSharedBanner(info.banner, info.title, info.line", "rank-up reuses the chapter banner card")
end)

-- ===== Collection complete banner =====
test("v122 collection-complete banner fires once per save and never twice", function()
	eq(SaveLogic.SaveVersion, 3, "save schema v3")
	eq(SaveLogic.defaults().collectionCompleteShown, false, "default flag false")
	local cards55 = allCardsOwned()
	local cards54 = allCardsOwned()
	cards54[CardData.cards[1].id] = nil
	eq(FirstHelpLogic.collectionCompletePending(cards54, false), false, "54 of 55 cards does not fire")
	eq(FirstHelpLogic.collectionCompletePending(cards55, false), true, "55 of 55 cards fires when not shown")
	eq(FirstHelpLogic.collectionCompletePending(cards55, true), false, "never fires a second time when shown")
	eq(FirstHelpLogic.collectionCompletePending(cards55, nil), true, "missing flag on an old save fires once")
	eq(FirstHelpLogic.collectionCompletePending({}, false), false, "no cards does not fire")
	-- One save round trip: the server marks the flag before it saves.
	local data = SaveLogic.sanitize({ cards = cards55, units = unitsFromFirst(30) })
	eq(data.collectionCompleteShown, false, "sanitize defaults the flag to false")
	eq(FirstHelpLogic.collectionCompletePending(data.cards, data.collectionCompleteShown), true, "first update fires")
	data.collectionCompleteShown = true
	local saved = SaveLogic.sanitize(data)
	eq(saved.collectionCompleteShown, true, "flag survives save and reload")
	for _ = 1, 5 do
		eq(FirstHelpLogic.collectionCompletePending(saved.cards, saved.collectionCompleteShown), false, "never twice after reload")
	end
	-- Migration: an old save (no saveVersion, no flag) with 55 cards loads as false then fires once.
	local oldSave = SaveLogic.sanitize({ cards = cards55, units = unitsFromFirst(30) })
	eq(oldSave.saveVersion, 3, "old save migrates to v3")
	eq(oldSave.collectionCompleteShown, false, "old save migrates the flag to false")
	eq(FirstHelpLogic.collectionCompletePending(oldSave.cards, oldSave.collectionCompleteShown), true, "old 55-card save fires once")
	oldSave.collectionCompleteShown = true
	eq(FirstHelpLogic.collectionCompletePending(oldSave.cards, SaveLogic.sanitize(oldSave).collectionCompleteShown), false, "then never again")
	-- A true flag counts as progress so an empty-looking save is never wiped.
	eq(SaveLogic.hasProgress({ collectionCompleteShown = true }), true, "true flag counts as save progress")
	eq(SaveLogic.hasProgress({ collectionCompleteShown = false }), false, "false flag is not progress")
	check(table.find(SaveLogic.Fields, "collectionCompleteShown") ~= nil, "save Fields lists collectionCompleteShown")
	do
		local seen = 0
		for _, field in ipairs(SaveLogic.Fields) do
			if field == "collectionCompleteShown" then
				seen += 1
			end
		end
		eq(seen, 1, "collectionCompleteShown listed once")
	end
	local info = FirstHelpLogic.collectionBannerInfo()
	eq(info.banner, "COLLECTION COMPLETE", "collection banner line")
	eq(info.title, "All 55 cards owned!", "collection banner title")
	eq(info.line, "Every card found. Collector Rank is next.", "collection banner detail")
	-- Server wiring: one banner attribute set, saved critical, then the rank banner hand-off.
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	eq(countOf(gs, 'SetAttribute("CollectionBanner", true)'), 1, "one collection banner trigger only")
	contains(gs, "if FirstHelpLogic.collectionCompletePending(data.cards, data.collectionCompleteShown) then", "server uses the pure once-per-save helper")
	contains(gs, "data.collectionCompleteShown = true", "server marks the flag before showing")
	contains(gs, 'saveData(player, { critical = true, reason = "collection_complete" })', "flag is saved right away")
	contains(gs, "audioCue(player, FirstHelpLogic.CollectionBanner.Chime or \"level_up\")", "collection banner plays the existing chime")
	contains(gs, "showRankBanner(player, finalRank)", "collection banner hands off to Collector Rank")
	contains(gs, "FirstHelpLogic.CollectionBanner.Seconds", "collection banner uses the banner time")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'GetAttributeChangedSignal("CollectionBanner")', "HUD listens for the collection banner")
	contains(hud, "local function showCollectionCompleteBanner", "HUD collection banner handler")
	contains(hud, "FirstHelpLogic.collectionBannerInfo()", "collection copy comes from shared logic")
end)

-- ===== Carrying countdown =====
test("v122 carrying countdown numbers and exact copy", function()
	-- 0.125.0 Fresh session stage 2: at 0 studs (or in the base) the card switches to the plot
	-- pad copy. The studs countdown stays while the player is far out.
	local function carryText(z: number): string
		local info = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3), speed = 0, rebirths = 0 }, z, "p1-01")
		eq(info.kind, "carry", "carry goal kind at Z " .. tostring(z))
		eq(info.visible, true, "carry goal visible")
		return info.title .. "|" .. info.detail
	end
	eq(GameConfig.SafeZoneZ, 380, "Safe Zone line stays Z 380")
	eq(carryText(380), "Take the card to your plot|Tap the ground on your plot pad.", "at the Safe Zone line switches to the plot pad")
	eq(carryText(400), "Take the card to your plot|Tap the ground on your plot pad.", "past the Safe Zone line never goes negative")
	eq(carryText(370), "Run back to the Safe Zone|10 studs to the Safe Zone", "10 studs out")
	eq(carryText(360), "Run back to the Safe Zone|20 studs to the Safe Zone", "20 studs out")
	eq(carryText(300), "Run back to the Safe Zone|80 studs to the Safe Zone", "80 studs out")
	eq(carryText(190), "Run back to the Safe Zone|190 studs to the Safe Zone", "halfway")
	eq(carryText(100), "Run back to the Safe Zone|280 studs to the Safe Zone", "280 studs out")
	eq(carryText(0), "Run back to the Safe Zone|380 studs to the Safe Zone", "at Z 0")
	eq(carryText(-60), "Run back to the Safe Zone|440 studs to the Safe Zone", "deep out shows the real distance")
	local deepOut = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3) }, -60, "p1-01")
	near(deepOut.progress, 0, 1e-9, "deep out progress clamps to 0")
	eq(carryText(305), "Run back to the Safe Zone|75 studs to the Safe Zone", "buried card p1 spot")
	eq(carryText(379.4), "Run back to the Safe Zone|1 studs to the Safe Zone", "rounds to a whole stud")
	eq(carryText(379.6), "Take the card to your plot|Tap the ground on your plot pad.", "rounds down to 0 at the line and switches")
	-- Progress fills as the player gets closer.
	local nearSafe = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3) }, 190, "p1-01")
	near(nearSafe.progress, 0.5, 1e-9, "halfway progress")
	local atLine = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3) }, 380, "p1-01")
	near(atLine.progress, 1, 1e-9, "at the line progress full")
	local deep = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3) }, 0, "p1-01")
	near(deep.progress, 0, 1e-9, "at Z 0 progress empty")
	-- Without a carried card the normal goal stays. An empty string is not a carried card.
	local normal = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3), speed = 0, rebirths = 0 }, 100, "")
	eq(normal.kind, "gate", "empty carry keeps the gate goal")
	local normalNil = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3), speed = 0, rebirths = 0 }, 100, nil)
	eq(normalNil.kind, "gate", "nil carry keeps the gate goal")
	-- Without a player Z the countdown cannot show, so the normal goal stays.
	local noZ = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3), speed = 0, rebirths = 0 }, nil, "p1-01")
	eq(noZ.kind, "gate", "missing player Z keeps the normal goal")
	eq(FirstHelpLogic.carryGoalInfo(nil), nil, "carry goal needs a player Z")
	eq(FirstHelpLogic.carryDistance(nil), nil, "carry distance needs a player Z")
	eq(FirstHelpLogic.carryDistance(360), 20, "carry distance helper")
	-- Carrying wins over the rank goal and the hatch goal while it lasts.
	local carryingRank = FirstHelpLogic.goalInfo({ units = unitsFromFirst(30), cards = allCardsOwned() }, 360, "p2-01")
	eq(carryingRank.kind, "carry", "carrying wins over the rank goal")
	local carryingHatch = FirstHelpLogic.goalInfo({ units = {}, cards = {} }, 360, "p1-01")
	eq(carryingHatch.kind, "carry", "carrying wins over the hatch goal")
end)

test("v122 carrying countdown HUD: live distance, no new part, yields to chase banner and hatch prompt", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local function currentPlayerZ(): number?", "HUD reads the player Z from the root part")
	contains(hud, 'char:FindFirstChild("HumanoidRootPart")', "existing root part only")
	contains(hud, 'player:GetAttribute("HatchPrompt") == true or player:GetAttribute("ChaseBanner") == true', "goal card yields to the hatch prompt and the chase banner")
	contains(hud, 'local showGoal = lastGoal.visible == true and guideStep == 0 and not promptUp and not offerUp', "goal card yield line stays")
	contains(hud, 'GetAttributeChangedSignal("ChaseBanner"):Connect(updateGoalCard)', "HUD listens for the chase banner")
	contains(hud, "RunService.Heartbeat:Connect(function(dt)", "HUD live countdown loop")
	contains(hud, "carryGoalClock < 0.1", "countdown reads at most 10 times a second")
	contains(hud, 'if player:GetAttribute("CarryingCardId") == nil then', "countdown loop only runs while carrying")
	contains(hud, 'player:GetAttribute("CarryingCardId") or ""', "HUD passes the carried card to the goal logic")
	-- No new instance or part is created for the countdown; it reuses the goal card.
	absent(hud, "CarryDistancePart", "no new countdown part")
	contains(hud, "lastGoal.progress", "countdown uses the existing goal bar")
	-- The server marks the sticky chase banner on chase start and clears it on every end path.
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'p:SetAttribute("ChaseBanner", true)', "chase start sets ChaseBanner")
	contains(gs, 'p:SetAttribute("ChaseBanner", nil)', "chase end clears ChaseBanner")
	contains(gs, 'player:SetAttribute("ChaseBanner", nil)', "catch clears ChaseBanner")
	contains(gs, 'g.player:SetAttribute("ChaseBanner", nil)', "distract clears ChaseBanner")
	check(countOf(gs, 'SetAttribute("ChaseBanner", true)') >= 2, "chase start and summon resume set ChaseBanner")
end)

-- ===== Fit at 320 wide at 15 design px =====
test("v122 every new string fits at 320 wide at 15 design px", function()
	local vw, vh = 320, 568
	local virtualW, virtualH = GuiTheme.virtualSize(vw, vh)
	check(virtualW > 0 and virtualH > 0, "virtual canvas resolves")
	local designW = 366 - 28
	local titleH = 22
	local detailH = 20
	eq(GuiTheme.FirstHelp.GoalTitleSize, 15, "goal title stays 15 design px")
	eq(GuiTheme.FirstHelp.GoalDetailSize, 15, "goal detail stays 15 design px")
	-- Rank goal titles and details for every tier and every unit count 0..55.
	local seenDetails = {}
	for units = 0, 55 do
		local info = FirstHelpLogic.rankGoalInfo({ units = unitsFromFirst(units) })
		check(
			GuiTheme.textFits(info.title, designW, titleH, 15, 0.68),
			"rank title fits one line at 15 px: " .. info.title
		)
		check(
			GuiTheme.fitTextSize(info.title, designW, titleH, 15, 12, 0.68) >= 15,
			"rank title keeps 15 px: " .. info.title
		)
		if not seenDetails[info.detail] then
			seenDetails[info.detail] = true
			check(
				GuiTheme.textFits(info.detail, designW, detailH, 15, 0.52),
				"rank detail fits one line at 15 px: " .. info.detail
			)
			check(
				GuiTheme.fitTextSize(info.detail, designW, detailH, 15, 12, 0.52) >= 15,
				"rank detail keeps 15 px: " .. info.detail
			)
		end
	end
	-- The two longest rank strings are covered.
	check(seenDetails["Top rank reached"] == true, "top rank detail checked")
	check(seenDetails["Next: Manhwa Master · best zone: Zone 6"] == true, "longest next rank detail checked")
	-- Carrying countdown strings, including the longest distance.
	for _, z in ipairs({ 380, 300, 100, 0 }) do
		local info = FirstHelpLogic.goalInfo({ units = unitsFromFirst(3) }, z, "p1-01")
		check(
			GuiTheme.textFits(info.title, designW, titleH, 15, 0.68),
			"carry title fits one line at 15 px: " .. info.title
		)
		check(
			GuiTheme.textFits(info.detail, designW, detailH, 15, 0.52),
			"carry detail fits one line at 15 px: " .. info.detail
		)
		check(
			GuiTheme.fitTextSize(info.detail, designW, detailH, 15, 12, 0.52) >= 15,
			"carry detail keeps 15 px: " .. info.detail
		)
	end
	-- Banners: the chapter banner card sizes stay the same, so only the new copy is checked.
	local chapterW = GuiTheme.FirstHelp.ChapterWidth - 28
	local collection = FirstHelpLogic.collectionBannerInfo()
	check(
		GuiTheme.textFits(collection.banner, chapterW, 18, GuiTheme.FirstHelp.ChapterBannerSize, 0.68),
		"collection banner line fits: " .. collection.banner
	)
	check(
		GuiTheme.textFits(collection.title, chapterW, 26, GuiTheme.FirstHelp.ChapterTitleSize, 0.68),
		"collection banner title fits: " .. collection.title
	)
	check(
		GuiTheme.fitTextSize(collection.line, chapterW, 30, GuiTheme.FirstHelp.ChapterLineSize, 12, 0.52) >= 12,
		"collection banner line stays readable: " .. collection.line
	)
	for i, want in ipairs(TIERS) do
		local info = FirstHelpLogic.rankBannerInfo(i, 54)
		check(
			GuiTheme.textFits(info.banner, chapterW, 18, GuiTheme.FirstHelp.ChapterBannerSize, 0.68),
			"rank banner line fits: " .. info.banner
		)
		check(
			GuiTheme.textFits(info.title, chapterW, 26, GuiTheme.FirstHelp.ChapterTitleSize, 0.68),
			"rank banner title fits: " .. info.title
		)
		check(
			GuiTheme.fitTextSize(info.line, chapterW, 30, GuiTheme.FirstHelp.ChapterLineSize, 12, 0.52) >= 12,
			"rank banner line stays readable: " .. info.line
		)
	end
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	local process = require("@lune/process")
	process.exit(1)
end
