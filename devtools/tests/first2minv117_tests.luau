--!strict
-- first2minv117_tests.luau: 0.117.0 First 30 seconds stage 4 (show the loot).
-- Checks the display sort (rarest first), the BEST tag on the top card, the plain summary
-- line and its fit on a 320-wide phone, the HATCH UNIT button on the first pack only, and
-- that the earlier guide/toast/offer/marker/ring and hard balance limits stay unchanged.
-- Run from devtools/:  lune run tests/first2minv117_tests.luau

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
modules.HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
modules.Funnel = loadModule(OUT_DIR .. "ReplicatedStorage.Funnel.luau", sandbox({}))
modules.GameLogic =
	loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
modules.FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({ game = serviceStub, require = sharedRequire })
)
local FirstHelpLogic = modules.FirstHelpLogic
local GameConfig = modules.GameConfig
local HatchMath = modules.HatchMath
local GuiTheme = loadModule(OUT_DIR .. "ReplicatedStorage.GuiTheme.luau", sandbox({ Color3 = color3 }))
local GuiLayout = loadModule("layout/ReplicatedStorage.GuiLayout.luau", sandbox({}))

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

local function card(rarity, id)
	return { id = id or rarity, name = "Card " .. (id or rarity), rarity = rarity, genre = "Action", income = 1 }
end

-- ===== Version, copy and hard limits =====
test("v117 version, stage 4 copy and player words", function()
	eq(GameConfig.Version, "0.117.0", "version")
	eq(FirstHelpLogic.HatchPanel.BestTag, "BEST", "BEST tag")
	eq(FirstHelpLogic.HatchPanel.HatchUnit, "HATCH UNIT", "HATCH UNIT button")
	eq(FirstHelpLogic.HatchPanel.SummaryMany, "You got %d cards. Best: %s.", "multi-card summary")
	eq(FirstHelpLogic.HatchPanel.SummarySingle, "You got 1 card. Best: %s.", "single-card summary")
	for _, text in ipairs({
		FirstHelpLogic.HatchPanel.BestTag,
		FirstHelpLogic.HatchPanel.HatchUnit,
		FirstHelpLogic.HatchPanel.SummaryMany,
		FirstHelpLogic.HatchPanel.SummarySingle,
	}) do
		local lower = string.lower(text)
		check(string.find(lower, "loot", 1, true) == nil, "stage 4 copy must never say loot")
		check(string.find(lower, "chest", 1, true) == nil, "stage 4 copy must never say chest")
	end
end)

test("v117 hard limits and earlier first-two-minute builds stay", function()
	local treadmill = GameConfig.Treadmill
	eq(treadmill.EarlyCosts[1], 70, "first Speed cost stays 70")
	near(treadmill.GainBase + treadmill.GainLinear + treadmill.GainQuad, 31, 1e-9, "first Speed gain stays +31")
	eq(GameConfig.GuardianWakeSeconds, 1.5, "stand wake stays 1.5 s")
	eq(GameConfig.GuardianSpeed, 12, "stand chase stays 12")
	eq(GameConfig.GuardianCardWakeSeconds, 0.5, "card wake stays 0.5 s")
	eq(GameConfig.GuardianCardSpeed, 17.5, "card chase stays 17.5")
	eq(GameConfig.StolenHatchCoinMultiplier, 2.0, "stolen card reward stays 2.0x")
	near(HatchMath.PullSeconds, 2.0, 1e-9, "pull time stays 2.0 s")
	eq(HatchMath.IncubateSeconds, 4, "stolen hatch stays 4.0 s")
	eq(GameConfig.FirstPackHatch.Seconds, 4, "free first hatch stays 4 s")
	eq(GuiTheme.FirstHelp.GuideTextSize, 16, "guide text size stays 16")
	eq(GuiTheme.FirstHelp.ToastTextSize, 15, "toast text size stays 15")
	eq(FirstHelpLogic.Offer.Title, "TRY A STEAL", "TRY A STEAL offer stays")
	eq(FirstHelpLogic.Offer.MarkerTitle, "BURIED CARD", "marker title stays")
	eq(FirstHelpLogic.Offer.MarkerHint, "Hold PULL", "marker hint stays")
	eq(GameConfig.StealOffer.MarkerMaxDistance, 26, "marker 26 studs stays")
	eq(GameConfig.StealOffer.MarkerHideDistance, 10, "marker hide 10 studs stays")
	eq(GameConfig.StealOffer.FocusRingMinPixels, 110, "ring 110 px stays")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, 'text = "FIRST HATCH +$" .. formatCoins(income) .. "/s"', "FIRST HATCH notice stays")
	contains(hs, "hatchLandingCue", "landing ring cue stays")
end)

-- ===== Sort order =====
test("v117 sort: Mythic, Legendary, Epic, Rare, Common with stable ties and no input change", function()
	local cards = {
		card("Common", "c1"),
		card("Rare", "r1"),
		card("Mythic", "m1"),
		card("Common", "c2"),
		card("Legendary", "l1"),
		card("Epic", "e1"),
		card("Rare", "r2"),
		card("Legendary", "l2"),
		card("Common", "c3"),
	}
	local sorted = FirstHelpLogic.sortHatchCards(cards)
	eq(#sorted, 9, "same number of cards")
	eq(sorted[1].id, "m1", "Mythic first")
	eq(sorted[2].id, "l1", "first Legendary second")
	eq(sorted[3].id, "l2", "second Legendary third")
	eq(sorted[4].id, "e1", "Epic fourth")
	eq(sorted[5].id, "r1", "first Rare fifth")
	eq(sorted[6].id, "r2", "second Rare sixth")
	eq(sorted[7].id, "c1", "first Common seventh")
	eq(sorted[8].id, "c2", "second Common eighth")
	eq(sorted[9].id, "c3", "third Common ninth")
	-- The input rolled list is untouched: this is a display sort only.
	eq(cards[1].id, "c1", "input first card unchanged")
	eq(cards[3].id, "m1", "input third card unchanged")
	-- Zone 6 ten-card packs sort the same way.
	local ten = { card("Common", "a"), card("Epic", "b"), card("Mythic", "c") }
	local sortedTen = FirstHelpLogic.sortHatchCards(ten)
	eq(sortedTen[1].id, "c", "Mythic first in ten-card pack")
	eq(sortedTen[2].id, "b", "Epic second in ten-card pack")
	eq(#sortedTen, 3, "all cards kept")
end)

-- ===== BEST tag on the rarest card =====
test("v117 BEST tag lands on the top (rarest) card only", function()
	local cards = { card("Common", "a"), card("Legendary", "b"), card("Mythic", "c") }
	local sorted = FirstHelpLogic.sortHatchCards(cards)
	local best = FirstHelpLogic.bestRarity(cards)
	eq(best, "Mythic", "best rarity helper")
	eq(sorted[1].rarity, best, "first sorted card is the best card")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local sortedCards = FirstHelpLogic.sortHatchCards(result.cards)", "HudClient sorts the panel")
	contains(hud, "for i, card in ipairs(sortedCards) do", "render loop uses sorted cards")
	absent(hud, "for i, card in ipairs(result.cards) do", "old unsorted render loop gone")
	contains(hud, "local isBest = i == 1", "top sorted card is BEST")
	contains(hud, "if isBest then", "BEST tag only on the top card")
	contains(hud, '"BestTag"', "BEST tag instance name")
	contains(hud, "FirstHelpLogic.HatchPanel.BestTag", "BEST tag text comes from shared copy")
	contains(hud, "UDim2.new(1, -6, 0, 6)", "BEST tag sits at the top-right of the top card")
end)

-- ===== Summary line =====
test("v117 summary line is plain words with count and best rarity", function()
	local nine = {
		card("Common"),
		card("Common"),
		card("Common"),
		card("Common"),
		card("Rare"),
		card("Rare"),
		card("Rare"),
		card("Epic"),
		card("Legendary"),
	}
	eq(FirstHelpLogic.hatchSummary(nine), "You got 9 cards. Best: Legendary.", "nine-card summary")
	eq(FirstHelpLogic.hatchSummary({ card("Mythic") }), "You got 1 card. Best: Mythic.", "one-card summary")
	local ten = {
		card("Common"),
		card("Common"),
		card("Common"),
		card("Rare"),
		card("Rare"),
		card("Epic"),
		card("Epic"),
		card("Epic"),
		card("Legendary"),
		card("Legendary"),
	}
	eq(FirstHelpLogic.hatchSummary(ten), "You got 10 cards. Best: Legendary.", "ten-card summary")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "resSub.Text = FirstHelpLogic.hatchSummary(sortedCards)", "HUD shows summary line")
	contains(hud, "GuiTheme.resultSummaryWidth(rawW, resTileInset)", "HUD fits summary to real width")
end)

test("v117 summary line and cards do not clip at 320 wide", function()
	local vw, vh = 320, 568
	local virtualW, virtualH, scale = GuiTheme.virtualSize(vw, vh)
	local resW, resH = GuiTheme.panelSize(virtualW, virtualH)
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local rr = GuiLayout.centerPanel(resW * scale, resH * scale, safe)
	local rawW = rr.w
	-- Worst wording: ten cards and the longest rarity name, with the header tile on.
	local summary = FirstHelpLogic.hatchSummary({
		card("Common"),
		card("Common"),
		card("Common"),
		card("Common"),
		card("Rare"),
		card("Rare"),
		card("Epic"),
		card("Epic"),
		card("Legendary"),
		card("Legendary"),
	})
	local boxW = GuiTheme.resultSummaryWidth(rawW, 36)
	local boxH = GuiTheme.Results.SummaryHeight
	check(boxW > 0 and boxH > 0, "summary box has size on 320 phone")
	check(GuiTheme.textFits(summary, boxW, boxH, GuiTheme.Results.SummaryTextSize, 0.52), "summary fits on one 320-wide line")
	check(
		GuiTheme.fitTextSize(summary, boxW, boxH, GuiTheme.Results.SummaryTextSize, 13, 0.52) >= 13,
		"summary keeps readable 13 px text on 320 phone"
	)
	local nineSummary = FirstHelpLogic.hatchSummary({
		card("Common"),
		card("Common"),
		card("Common"),
		card("Rare"),
		card("Rare"),
		card("Epic"),
		card("Epic"),
		card("Legendary"),
		card("Mythic"),
	})
	check(GuiTheme.textFits(nineSummary, boxW, boxH, GuiTheme.Results.SummaryTextSize, 0.52), "nine-card summary fits 320 line")
	check(nineSummary == "You got 9 cards. Best: Mythic.", "nine-card summary uses best rarity")
	-- Every card stays readable at 320 wide: one column with a wide cell and 12+ px text.
	local cols = GuiTheme.resultColumns(rawW)
	eq(cols, 1, "one result column on 320 phone")
	local cellW = GuiTheme.resultCellWidth(rawW, cols)
	check(cellW >= 180, "result card cell stays wide on 320 phone")
	check(GuiTheme.Results.BestTagWidth < cellW - 60, "BEST tag leaves card title space")
	check(GuiTheme.Results.SummaryTextSize >= 12, "summary text at least 12 px")
end)

-- ===== HATCH UNIT button first pack only =====
test("v117 HATCH UNIT button exists on the first pack only", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local isFirstPack = (data.packsOpened or 0) == 0", "server marks the first pack before counting")
	contains(gs, "cards = results, isFirstPack = isFirstPack", "first-pack flag travels with the result")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, '"HatchUnitButton"', "HATCH UNIT button instance exists")
	contains(hud, "FirstHelpLogic.HatchPanel.HatchUnit", "HATCH UNIT label comes from shared copy")
	contains(hud, "local isFirstPack = result.isFirstPack == true", "HUD reads first-pack flag")
	contains(hud, "resHatchUnit.Visible = isFirstPack", "HATCH UNIT shows on first pack only")
	contains(hud, "resClose.Visible = not isFirstPack", "OK hides on first pack")
	contains(hud, "onClick = closeResultPanel", "HATCH UNIT closes the panel and starts the first hatch")
	contains(hud, "PackPanelClosed:FireServer()", "panel close still starts the first pack hatch")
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
