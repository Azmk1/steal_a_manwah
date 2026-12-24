-- unitsv49_tests.luau: 0.49.0 unit showcase + tier card art logic and source wiring.
-- Loads UnitPreviewLogic, UnitCardArt and UnitsPanelState from extracted/ and checks the
-- UNITS HUD/server source. Run from devtools/: lune run tests/unitsv49_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local OUT_DIR = "extracted/"

local function loadModule(path)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	return chunk()
end

local Preview = loadModule(OUT_DIR .. "ReplicatedStorage.UnitPreviewLogic.luau")
local CardArt = loadModule(OUT_DIR .. "ReplicatedStorage.UnitCardArt.luau")
local PanelState = loadModule(OUT_DIR .. "ReplicatedStorage.UnitsPanelState.luau")
local hud = fs.readFile(OUT_DIR .. "StarterGui.Hud.HudClient.luau")
local hatch = fs.readFile(OUT_DIR .. "ServerScriptService.HatchServer.luau")
local theme = fs.readFile(OUT_DIR .. "ReplicatedStorage.GuiTheme.luau")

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
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil,
		(label or "text") .. ": missing " .. tostring(needle)
	)
end

local function count(haystack, needle)
	local n = 0
	local at = 1
	while true do
		local found = string.find(haystack, needle, at, true)
		if not found then
			break
		end
		n += 1
		at = found + #needle
	end
	return n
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

local function sampleEntries(n)
	local entries = {}
	for i = 1, n do
		entries[i] = { uid = 100 + i, cardId = "c_" .. i }
	end
	return entries
end

-- ===== Locked tier accents + card art designs =====
test("card art: the five locked tier accents are exact and unique", function()
	local expected = {
		Common = { 142, 152, 166, "#8E98A6" },
		Rare = { 74, 139, 224, "#4A8BE0" },
		Epic = { 155, 92, 240, "#9B5CF0" },
		Legendary = { 242, 185, 59, "#F2B93B" },
		Mythic = { 224, 54, 47, "#E0362F" },
	}
	local seen = {}
	for _, tier in ipairs(CardArt.TierOrder) do
		local a = CardArt.accent(tier)
		local e = expected[tier]
		eq(a.r, e[1], tier .. " r")
		eq(a.g, e[2], tier .. " g")
		eq(a.b, e[3], tier .. " b")
		eq(a.hex, e[4], tier .. " hex")
		check(not seen[a.hex], "accent reused: " .. tier)
		seen[a.hex] = true
	end
	eq(#CardArt.TierOrder, 5, "five tiers")
	eq(CardArt.normalizeTier("mythic"), "Mythic", "tier normalizes case")
	eq(CardArt.normalizeTier("unknown"), "Common", "unknown tier falls back to Common")
end)

test("card art: every tier has a distinct frame, pattern and badge", function()
	local styles, patterns, frames, badges = {}, {}, {}, {}
	for _, tier in ipairs(CardArt.TierOrder) do
		local d = CardArt.design(tier)
		check(d ~= nil, "design missing for " .. tier)
		eq(d.tier, tier, "design tier")
		check(not styles[CardArt.styleKey(tier)], "style key reused: " .. tier)
		styles[CardArt.styleKey(tier)] = true
		check(not patterns[d.pattern], "pattern reused: " .. d.pattern)
		patterns[d.pattern] = true
		check(not frames[d.frame], "frame reused: " .. d.frame)
		frames[d.frame] = true
		check(not badges[d.badge], "badge reused: " .. d.badge)
		badges[d.badge] = true
		check(d.outerStroke >= 1, "outer stroke thickness")
		check((d.accentWash or 0) > 0 and d.accentWash < 1, "accent wash in range")
		check(#d.backTop == 3 and #d.backBottom == 3, "back colours are RGB")
	end
	eq(CardArt.design("Mythic").crownSpikes, 5, "Mythic crown spikes")
	eq(CardArt.design("Legendary").rays, 9, "Legendary sunburst rays")
	eq(CardArt.design("Epic").facets, 4, "Epic facets")
end)

test("card art: still atlas covers all 55 cards with in-bounds unique cells", function()
	local atlas = CardArt.StillAtlas
	check(string.find(CardArt.stillAssetId(), "rbxassetid://", 1, true) == 1, "atlas asset id")
	eq(atlas.cell, 256, "atlas cell size")
	local seen, n = {}, 0
	for id, cell in pairs(atlas.cards) do
		n += 1
		check(cell.x >= 0 and cell.y >= 0, id .. " cell origin")
		check(cell.x + atlas.cell <= atlas.cols * atlas.cell, id .. " x in atlas")
		check(cell.y + atlas.cell <= atlas.rows * atlas.cell, id .. " y in atlas")
		check(cell.x % atlas.cell == 0 and cell.y % atlas.cell == 0, id .. " aligned cell")
		local key = tostring(cell.x) .. ":" .. tostring(cell.y)
		check(not seen[key], id .. " shares a cell")
		seen[key] = true
	end
	eq(n, 55, "55 still cells")
	local p1 = CardArt.stillCell("p1-01")
	local p2 = CardArt.stillCell("p6-10")
	check(p1 and p2 and (p1.x ~= p2.x or p1.y ~= p2.y), "sample still cells differ")
	eq(CardArt.stillCell("missing"), nil, "unknown card has no still")
end)

-- ===== Preview selection, cap, SLOW MODE and turn =====
test("preview logic: normal cap 6, SLOW MODE cap 0 and still mode", function()
	eq(Preview.MAX_LIVE, 6, "max live previews")
	eq(Preview.capFor(false), 6, "normal cap")
	eq(Preview.capFor(true), 0, "slow mode cap")
	check(Preview.isStillMode(false) == false, "normal mode is live")
	check(Preview.isStillMode(true) == true, "slow mode is still")
	local period = Preview.turnPeriod()
	check(period >= 6 and period <= 8, "turn period in 6-8 s, got " .. tostring(period))
	eq(Preview.turnSpeed(true), 0, "slow mode does not turn")
	eq(Preview.advanceAngle(45, 1, true), 45, "slow mode keeps the angle")
end)

test("preview logic: continuous slow turn wraps with no jump", function()
	local period = Preview.turnPeriod()
	local speed = Preview.turnSpeed(false)
	check(math.abs(speed - 360 / period) < 1e-6, "speed matches period")
	eq(Preview.advanceAngle(0, period, false) % 360, 0, "one full turn returns to 0")
	-- Step across the 360 wrap in small frames: every step is the same small delta.
	local angle = 359
	local dt = 0.1
	local nextAngle = Preview.advanceAngle(angle, dt, false)
	check(nextAngle < angle, "wrapped past 360")
	local delta = (nextAngle - angle) % 360
	check(math.abs(delta - dt * speed) < 1e-4, "wrap step equals the normal step")
	eq(Preview.advanceAngle(0, 0, false), 0, "zero dt holds")
	eq(Preview.advanceAngle(5, -1, false), 5, "negative dt holds")
end)

test("preview logic: visibility only includes cards that intersect the grid viewport", function()
	local rects = {
		{ x = 0, y = 0, w = 100, h = 100 }, -- fully above (scrolled off)
		{ x = 0, y = 100, w = 100, h = 100 }, -- touching top edge of view at 200
		{ x = 0, y = 250, w = 100, h = 100 }, -- fully visible
		{ x = 0, y = 345, w = 100, h = 100 }, -- partially visible at bottom
		{ x = 0, y = 450, w = 100, h = 100 }, -- below
		{ x = 0, y = 0, w = 0, h = 0 }, -- zero size
	}
	local view = { x = 0, y = 200, w = 200, h = 200 }
	local visible = Preview.visibleIndices(rects, view)
	eq(#visible, 2, "two cards visible")
	eq(visible[1], 3, "first visible is card 3")
	eq(visible[2], 4, "second visible is partial card 4")
	eq(#Preview.visibleIndices(rects, { x = 0, y = 600, w = 200, h = 200 }), 0, "scrolled away sees none")
	eq(#Preview.visibleIndices({}, view), 0, "empty list")
end)

test("preview logic: plan caps live viewers at 6 and puts the detail viewer first", function()
	local entries = sampleEntries(10)
	local allVisible = {}
	for i = 1, 10 do
		allVisible[i] = i
	end
	local plan = Preview.buildPlan({ entries = entries, visible = allVisible, detail = false, slowMode = false })
	eq(plan.cap, 6, "cap")
	eq(#plan.live, 6, "only 6 live viewers")
	eq(plan.live[1].key, "card:101", "first visible card first")
	eq(plan.live[6].key, "card:106", "sixth visible card last")
	eq(plan.live[6].kind, "card", "card kind")
	eq(#plan.liveCardIds, 6, "unique live card ids")
	eq(#plan.still, 0, "no stills in normal mode")

	local detailPlan = Preview.buildPlan({
		entries = entries,
		visible = allVisible,
		detail = true,
		selectedUid = 109,
		slowMode = false,
	})
	eq(#detailPlan.live, 6, "detail still counted in the 6 cap")
	eq(detailPlan.live[1].key, "detail", "detail viewer first")
	eq(detailPlan.live[1].cardId, "c_9", "detail card id")
	eq(detailPlan.live[1].kind, "detail", "detail kind")
	eq(detailPlan.live[2].key, "card:101", "visible cards fill the remaining slots")
	eq(#detailPlan.liveCardIds, 6, "detail card id is unique in the request list")
end)

test("preview logic: plan only requests visible cards and dedupes card ids", function()
	local entries = {
		{ uid = 1, cardId = "c_same" },
		{ uid = 2, cardId = "c_same" },
		{ uid = 3, cardId = "c_other" },
		{ uid = 4, cardId = "c_hidden" },
	}
	local plan = Preview.buildPlan({ entries = entries, visible = { 1, 2, 3 }, detail = false, slowMode = false })
	eq(#plan.live, 3, "one viewer per visible card")
	eq(#plan.liveCardIds, 2, "duplicate card model requested once")
	eq(plan.liveCardIds[1], "c_same", "first card id")
	eq(plan.liveCardIds[2], "c_other", "second card id")
end)

test("preview logic: SLOW MODE has zero live 3D viewers and stills for detail + visible cards", function()
	local entries = sampleEntries(8)
	local plan = Preview.buildPlan({
		entries = entries,
		visible = { 2, 3, 4 },
		detail = true,
		selectedUid = 107,
		slowMode = true,
	})
	eq(plan.cap, 0, "slow cap")
	check(plan.stillMode == true, "still mode flag")
	eq(#plan.live, 0, "no live viewers in slow mode")
	eq(#plan.liveCardIds, 0, "no server preview requests in slow mode")
	eq(plan.stillCount, 4, "detail + three visible stills")
	eq(plan.still[1].key, "detail", "detail still first")
	eq(plan.still[1].cardId, "c_7", "detail still card")
	eq(plan.still[2].key, "card:102", "first visible still")
	eq(#plan.stillCardIds, 4, "still card id list")
end)

-- ===== Viewer pool + server cleanup =====
test("preview logic: reconcile releases off-screen viewers, keeps matches and creates new ones", function()
	local pool = {
		["card:1"] = { key = "card:1", uid = 1, cardId = "c_1", kind = "card" },
		["card:2"] = { key = "card:2", uid = 2, cardId = "c_2", kind = "card" },
		["detail"] = { key = "detail", uid = 9, cardId = "c_9", kind = "detail" },
	}
	local plan = {
		live = {
			{ key = "detail", uid = 9, cardId = "c_9", kind = "detail" },
			{ key = "card:2", uid = 2, cardId = "c_2", kind = "card" },
			{ key = "card:3", uid = 3, cardId = "c_3", kind = "card" },
		},
	}
	local diff = Preview.reconcile(pool, plan)
	eq(#diff.release, 1, "one stale viewer released")
	eq(diff.release[1], "card:1", "released key")
	eq(#diff.keep, 2, "two viewers kept")
	eq(#diff.create, 1, "one viewer created")
	eq(diff.create[1].key, "card:3", "created key")
	eq(diff.active, 3, "active count")
	-- Same key with a new unit: old viewer must be released and recreated.
	local changed = { live = { { key = "detail", uid = 10, cardId = "c_10", kind = "detail" } } }
	local diff2 = Preview.reconcile({ detail = { key = "detail", uid = 9, cardId = "c_9", kind = "detail" } }, changed)
	eq(#diff2.release, 1, "changed detail viewer released")
	eq(#diff2.create, 1, "changed detail viewer created")
	eq(diff2.create[1].uid, 10, "new detail uid")
end)

test("preview logic: server card requests drop old cards and request only new ones", function()
	local diff = Preview.reconcileCardIds({ "c_1", "c_2", "c_3" }, { "c_2", "c_3", "c_4", "c_4" })
	eq(#diff.keep, 2, "kept two")
	eq(diff.keep[1], "c_2", "kept first")
	eq(diff.keep[2], "c_3", "kept second")
	eq(#diff.request, 1, "one new model requested")
	eq(diff.request[1], "c_4", "new model id")
	eq(#diff.drop, 1, "one model dropped")
	eq(diff.drop[1], "c_1", "dropped model id")
	local empty = Preview.reconcileCardIds({}, {})
	eq(#empty.request, 0, "nothing requested")
	eq(#empty.drop, 0, "nothing dropped")
end)

test("preview logic: panel close releases every viewer and asks the server to clear all previews", function()
	local pool = {
		["card:1"] = { kind = "card" },
		["card:2"] = { kind = "card" },
		detail = { kind = "detail" },
	}
	local cleanup = Preview.closeCleanup(pool, { "c_1", "c_2", "c_3" })
	eq(#cleanup.release, 3, "all three viewers released")
	eq(cleanup.release[1], "card:1", "first released key")
	eq(cleanup.release[2], "card:2", "second released key")
	eq(cleanup.release[3], "detail", "detail released key")
	eq(#cleanup.dropCardIds, 3, "all preview card ids listed")
	check(cleanup.requestNone == true, "close asks server for none")
	eq(cleanup.active, 0, "no active viewer remains")
	local empty = Preview.closeCleanup({}, {})
	check(empty.requestNone == false, "nothing to clear when no viewer or request")
end)

-- ===== UnitsPanelState detail page =====
test("units panel state: open starts on the grid, select opens the detail viewer, back returns", function()
	local units = {
		{ uid = 11, cardId = "c_solo", rank = 3, hidden = false },
		{ uid = 12, cardId = "c_lookism", rank = 1, hidden = true },
	}
	local st = PanelState.open(PanelState.new(), units)
	eq(st.open, true, "panel open")
	eq(st.selectedUid, 11, "first unit selected")
	eq(st.detailOpen, false, "open lands on the grid")
	check(not PanelState.needsPreview(st), "grid open needs no detail preview")
	eq(PanelState.previewCardId(st), nil, "no detail card while on grid")
	st = PanelState.select(st, 12, units)
	eq(st.selectedUid, 12, "selected uid")
	eq(st.detailOpen, true, "select opens the detail page")
	eq(PanelState.previewCardId(st), "c_lookism", "detail page previews the selected card")
	check(PanelState.needsPreview(st), "detail page needs its live viewer")
	st = PanelState.back(st)
	eq(st.detailOpen, false, "back closes detail page")
	eq(st.selectedUid, 12, "back keeps selection")
	eq(PanelState.previewCardId(st), nil, "back releases detail preview")
	st = PanelState.select(st, 12, units)
	st = PanelState.close(st)
	eq(st.open, false, "closed")
	eq(st.detailOpen, false, "close clears detail page")
	eq(PanelState.previewCardId(st), nil, "close releases preview")
end)

test("units panel state: empty list closes the detail page", function()
	local units = { { uid = 11, cardId = "c_solo", rank = 1, hidden = false } }
	local st = PanelState.open(PanelState.new(), units)
	st = PanelState.select(st, 11, units)
	eq(st.detailOpen, true, "detail open")
	st = PanelState.sync(st, {})
	eq(st.selectedUid, nil, "empty list clears uid")
	eq(st.detailOpen, false, "empty list closes detail")
	check(not PanelState.needsPreview(st), "empty list needs no preview")
end)

-- ===== Source wiring =====
test("HUD wiring: live 3D cards, detail viewer, idle clip, slow turn and tier art", function()
	contains(hud, 'require(ReplicatedStorage:WaitForChild("UnitPreviewLogic"))', "preview logic module")
	contains(hud, 'require(ReplicatedStorage:WaitForChild("UnitCardArt"))', "card art module")
	eq(count(hud, 'Instance.new("ViewportFrame")'), 1, "one ViewportFrame builder reused by the viewer pool")
	eq(count(hud, 'Instance.new("WorldModel")'), 1, "one WorldModel builder reused by the viewer pool")
	contains(hud, "GetBoundingBox", "viewer frames the real model")
	contains(hud, "UnitPreviews", "server preview folder fallback")
	contains(hud, 'UnitPreview:InvokeServer("none")', "close clears server previews")
	contains(hud, '"drop:" .. id', "off-screen/old cards drop their server preview")
	contains(hud, "UnitPreviewLogic.buildPlan", "viewer plan comes from the pure module")
	contains(hud, "UnitPreviewLogic.visibleIndices", "only visible cards get live previews")
	contains(hud, "UnitPreviewLogic.reconcile(", "viewer pool reconciles with the plan")
	contains(hud, "UnitPreviewLogic.closeCleanup", "close cleanup comes from the pure module")
	contains(hud, "viewer.model:PivotTo", "live models turn slowly")
	contains(hud, "UnitPreviewLogic.advanceAngle", "turn uses the no-snap angle helper")
	contains(hud, "UnitPreviewLogic.isSlowMode", "SLOW MODE switches off the live turn")
	contains(hud, "drawTierBack", "tier card back drawn in code")
	contains(hud, "drawTierFrame", "tier frame drawn in code")
	contains(hud, "UnitCardArt.design", "card art reads tier designs")
	contains(hud, '"SLOW MODE · RENDERED STILL"', "slow mode shows the still label")
	contains(hud, "idleAnim.Name = UnitPreviewLogic.IDLE_CLIP", "unit idle clip is loaded")
	contains(hud, "track.Looped = true", "idle loops")
	contains(hud, "DetailBackBtn", "detail page back button")
	contains(hud, "DetailHideBtn", "detail page hide button")
	contains(hud, "DetailSellBtn", "detail page sell button")
	contains(hud, "UnitPreviewLogic.closeCleanup", "close cleanup helper")
	contains(hud, "renderUnitsPanel(state)", "SLOW MODE toggle rerenders UNITS")
	check(string.find(hud, "previewModel", 1, true) == nil, "old single shared preview is gone")
end)

test("HUD wiring: tile height and viewer cleanup pin the locked look", function()
	contains(hud, "local function unitTileHeight()", "tile height helper")
	contains(hud, "local btnH = math.ceil(GuiLayout.touchTargetSize(30, hudScale))", "44 px touch target")
	contains(hud, 'unitsGrid.Name = "UnitsGrid"', "scrolling grid stays")
	contains(hud, "UnitsIncome", "income label stays")
	contains(theme, "ViewportHeight = 96", "card viewport height")
	contains(theme, "DetailViewerMax = 196", "detail viewer max size")
	contains(theme, "DetailViewerMin = 120", "detail viewer min size")
end)

test("server wiring: keeps the real idle rig, caps previews and drops on close/leave", function()
	contains(hatch, 'require(ReplicatedStorage:WaitForChild("UnitPreviewLogic"))', "server reads the preview cap")
	contains(hatch, "return template:Clone()", "preview clones the whole rig")
	contains(hatch, "UnitPreviewLogic.MAX_LIVE", "server enforces the live preview cap")
	contains(hatch, 'string.sub(previewArg, 1, 5) == "drop:"', "server supports drop:<cardId>")
	contains(hatch, "releaseLivePreview(player, dropId)", "drop removes one preview")
	contains(hatch, 'if previewArg == "none" then', "none clears all previews")
	contains(hatch, "releaseLivePreview(player)", "leave clears all previews")
	check(string.find(hatch, 'or d:IsA("Humanoid")', 1, true) == nil, "preview no longer strips the Humanoid")
	check(string.find(hatch, 'or d:IsA("Animator")', 1, true) == nil, "preview no longer strips the Animator")
	check(string.find(hatch, 'or d:IsA("Animation")', 1, true) == nil, "preview no longer strips the idle Animation")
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
