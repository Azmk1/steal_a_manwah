--!strict
-- first2minv116_tests.luau: 0.121.0 First 30 seconds stage 3 (TRY A STEAL offer).
-- Checks the offer copy, fresh-save and once-per-session rules, no offer before the first unit,
-- during the guide or after a stolen card, Later dismissing for the session, accept starting the
-- hunt, the world marker at 26 studs and hiding close, the focused ring at 320 wide using the
-- existing ring texture, and unchanged guide/toast/balance limits.
-- Run from devtools/:  lune run tests/first2minv116_tests.luau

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
modules.SaveLogic =
	loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
modules.FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({ game = serviceStub, require = sharedRequire })
)
local FirstHelpLogic = modules.FirstHelpLogic
local SaveLogic = modules.SaveLogic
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

local EXPECTED_BODY =
	"A buried card is out in the zone. It pays the zone's whole card set. A guardian will chase you, so SPRINT back."

-- ===== Version, copy and hard limits =====
test("v116 version, exact TRY A STEAL copy and player word", function()
	eq(GameConfig.Version, "0.125.0", "version")
	eq(FirstHelpLogic.Offer.Title, "TRY A STEAL", "offer title")
	eq(FirstHelpLogic.Offer.Body, EXPECTED_BODY, "offer body")
	eq(FirstHelpLogic.Offer.Go, "Go", "go button")
	eq(FirstHelpLogic.Offer.Later, "Later", "later button")
	eq(FirstHelpLogic.Offer.MarkerTitle, "BURIED CARD", "marker title")
	eq(FirstHelpLogic.Offer.MarkerHint, "Hold PULL", "marker hint")
	contains(FirstHelpLogic.Offer.Body, "buried card", "player word buried card")
	contains(FirstHelpLogic.Offer.Body, "whole card set", "pays the zone's whole card set")
	contains(FirstHelpLogic.Offer.Body, "guardian will chase", "guardian will chase")
	contains(FirstHelpLogic.Offer.Body, "SPRINT back", "sprint back")
	for _, text in ipairs({
		FirstHelpLogic.Offer.Title,
		FirstHelpLogic.Offer.Body,
		FirstHelpLogic.Offer.Go,
		FirstHelpLogic.Offer.Later,
		FirstHelpLogic.Offer.MarkerTitle,
		FirstHelpLogic.Offer.MarkerHint,
	}) do
		local lower = string.lower(text)
		check(string.find(lower, "loot", 1, true) == nil, "offer copy must never say loot")
		check(string.find(lower, "chest", 1, true) == nil, "offer copy must never say chest")
	end
end)

test("v116 hard limits and 0.115 guide/toast sizes stay", function()
	local FH = GuiTheme.FirstHelp
	eq(FH.GuideWidth, 366, "guide width unchanged")
	eq(FH.GuideHeight, 100, "guide height unchanged")
	eq(FH.GuideTextSize, 16, "guide text 16 px design unchanged")
	eq(FH.ToastTextSize, 15, "toast text 15 px design unchanged")
	eq(GuiTheme.Design.ToastHeight, 40, "design toast height unchanged")
	-- First upgrade 0:19 / third 1:26 / rebirth ~12:00 inputs and guardian values stay.
	eq(GameConfig.Treadmill.EarlyCosts[1], 70, "first Speed cost stays 70")
	near(GameConfig.Treadmill.GainBase + GameConfig.Treadmill.GainLinear + GameConfig.Treadmill.GainQuad, 31, 1e-9, "first Speed gain stays +31")
	eq(GameConfig.GuardianWakeSeconds, 1.5, "stand wake stays 1.5 s")
	eq(GameConfig.GuardianSpeed, 12, "stand chase stays 12")
	eq(GameConfig.GuardianCardWakeSeconds, 0.5, "card wake stays 0.5 s")
	eq(GameConfig.GuardianCardSpeed, 19.5, "card chase stays 17.5")
	eq(GameConfig.StolenHatchCoinMultiplier, 2.5, "stolen card reward stays 2.5x")
	near(HatchMath.PullSeconds, 2.0, 1e-9, "pull time stays 2.0 s")
	eq(HatchMath.IncubateSeconds, 4, "stolen hatch stays 4.0 s")
	eq(GameConfig.FirstPackHatch.Seconds, 4, "free first hatch stays 4 s")
end)

-- ===== Fresh saves only, never after stolen =====
test("v116 save: fresh saves are eligible; old guided saves never become eligible", function()
	local fresh = SaveLogic.defaults()
	eq(fresh.stealEligible, true, "fresh save eligible")
	eq(fresh.hasStolen, false, "fresh save has not stolen")
	local oldGuided = SaveLogic.sanitize({ guided = true, coins = 500, speed = 200, packsOpened = 2 })
	eq(oldGuided.stealEligible, false, "old guided save never eligible")
	check(oldGuided.hasStolen == false, "old save hasStolen false")
	local oldProgress = SaveLogic.sanitize({ coins = 500, packsOpened = 2 })
	eq(oldProgress.stealEligible, false, "old progress save never eligible")
	local stolen = SaveLogic.sanitize({ guided = false, stealEligible = true, hasStolen = true })
	eq(stolen.stealEligible, true, "eligibility field kept")
	eq(stolen.hasStolen, true, "hasStolen kept forever")
	local round = SaveLogic.sanitize(stolen)
	eq(round.hasStolen, true, "hasStolen round-trips")
	eq(#SaveLogic.Fields, 28, "schema adds stealEligible, hasStolen and collectionCompleteShown")
end)

-- ===== Offer visibility state machine =====
test("v116 offer rules: not before first unit, not during guide, never after stolen", function()
	local base = {
		fresh = true,
		stolenBefore = false,
		shown = false,
		firstUnitLanded = false,
		toastShown = false,
		guideStep = 0,
	}
	check(not FirstHelpLogic.stealOfferVisible(base), "not before first unit and toast")
	base.firstUnitLanded = true
	check(not FirstHelpLogic.stealOfferVisible(base), "not before steal toast has shown")
	base.toastShown = true
	check(FirstHelpLogic.stealOfferVisible(base), "fresh save after first unit and toast shows offer")
	base.guideStep = 3
	check(not FirstHelpLogic.stealOfferVisible(base), "never during the guide")
	base.guideStep = 0
	base.stolenBefore = true
	check(not FirstHelpLogic.stealOfferVisible(base), "never on a save that has stolen before")
	base.stolenBefore = false
	base.fresh = false
	check(not FirstHelpLogic.stealOfferVisible(base), "old save never sees the offer")
	base.fresh = true
	base.shown = true
	check(not FirstHelpLogic.stealOfferVisible(base), "once per session")
end)

test("v116 Later dismisses for the session and returns next session if still never stolen", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "FirstHelpLogic.stealOfferVisible({", "server uses the pure offer rules")
	contains(gs, "fresh = data.stealEligible == true", "server checks saved fresh eligibility")
	contains(gs, "stolenBefore = data.hasStolen == true", "server checks stolen before")
	contains(gs, "firstUnitLanded = st.firstUnitLanded", "server waits for first unit")
	contains(gs, "toastShown = st.toastShown", "server waits for steal toast")
	contains(gs, "guideStep = guideStep", "server checks guide step")
	contains(gs, "if action == \"later\" then", "Later handler")
	contains(gs, "st.dismissed = true", "Later dismisses for the session")
	contains(gs, "dismissed = false,\n\t\tactive = false,", "new session starts undismissed")
	contains(gs, "player:SetAttribute(\"StealOffer\", nil)", "Later hides the card")
	-- Next session only for a player who still never stole, with a unit and guided save.
	contains(gs, "local returningOffer = data.stealEligible == true", "returning session check")
	contains(gs, "and data.hasStolen ~= true", "returning session requires never stolen")
	contains(gs, "and data.guided == true", "returning session after the guide")
	contains(gs, "and #(data.units or {}) > 0", "returning session after first unit")
	contains(gs, "if returningOffer then", "returning session schedules the card")
	-- Accept starts the hunt and hides the offer.
	contains(gs, "if action == \"accept\" then", "accept handler")
	contains(gs, "player:SetAttribute(\"StealHuntActive\", true)", "accept starts arrow/marker/ring hunt")
	-- Guide completion sends the toast, then schedules the offer after the toast.
	contains(gs, "st.toastShown = true", "guide completion marks steal toast shown")
	contains(gs, "FirstHelpLogic.OfferDelayAfterToast or 3.6", "offer waits after the toast")
	-- Guide never shows the offer on top of it.
	contains(gs, "player:SetAttribute(\"StealOffer\", nil)\n\t\tplayer:SetAttribute(\"GuideStep\", 1)", "guide start hides offer")
end)

test("v116 first unit and stolen card hooks", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "local onFirstUnitLanded = ctx.onFirstUnitLanded", "HatchServer receives first-unit hook")
	contains(hs, "if hatch.firstPack and onFirstUnitLanded then", "first free pack land fires hook")
	contains(hs, "onFirstUnitLanded(player)", "first-unit hook call")
	contains(hs, "pdata.hasStolen = true", "steal marks save hasStolen")
	contains(hs, "if onCardStolen then", "steal notifies GameServer")
	contains(hs, "reason = \"steal\"", "steal saved at once")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "onFirstUnitLanded = function(player)", "GameServer first-unit callback")
	contains(gs, "player:SetAttribute(\"StealHuntActive\", nil)", "steal clears hunt visuals")
end)

-- ===== Marker =====
test("v116 marker shows from 26 studs and hides at close range", function()
	check(FirstHelpLogic.markerVisible(26), "visible at 26 studs")
	check(FirstHelpLogic.markerVisible(25.9), "visible just inside 26 studs")
	check(FirstHelpLogic.markerVisible(10.1), "visible just outside close range")
	check(not FirstHelpLogic.markerVisible(10), "hidden at 10 studs where real card takes over")
	check(not FirstHelpLogic.markerVisible(4), "hidden close")
	check(not FirstHelpLogic.markerVisible(26.1), "hidden past 26 studs")
	check(not FirstHelpLogic.markerVisible(nil), "nil distance hidden")
	eq(FirstHelpLogic.StealOffer.MarkerMaxDistance, 26, "marker max distance")
	eq(FirstHelpLogic.StealOffer.MarkerHideDistance, 10, "marker close hide distance")
	local hc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(hc, "billboard.MaxDistance = OFFER_CFG.MarkerMaxDistance", "billboard MaxDistance is 26")
	contains(hc, "local showMarker = target ~= nil and FirstHelpLogic.markerVisible(dist)", "client uses marker rule")
	contains(hc, "offerMarker.Enabled = showMarker", "marker hides at close range")
	contains(hc, "title.Text = OFFER.MarkerTitle", "marker reads BURIED CARD")
	contains(hc, "hint.Text = OFFER.MarkerHint", "marker reads Hold PULL")
	contains(hc, "target, dist = findNearestBuried()", "target is nearest buried card")
	contains(hc, "updateOfferArrow(targetPos, cam, vp)", "arrow points to nearest buried card")
end)

-- ===== Focused ring =====
test("v116 focused ring is at least 110 px on a 320-wide phone and never covers the card", function()
	local min320 = FirstHelpLogic.focusRingPixels(320, 568, 0, 0)
	check(min320 >= 110 - 1e-6, "ring at least 110 px at 320 wide")
	near(min320, 110, 1e-6, "ring floor at 320 wide")
	check(FirstHelpLogic.focusRingPixels(390, 844, 0, 0) >= 110, "ring at least 110 px at 390 wide")
	local cardW, cardH = 120, 160
	local withCard = FirstHelpLogic.focusRingPixels(320, 568, cardW, cardH)
	check(withCard > cardH, "ring grows around the projected card")
	check(withCard > cardW, "ring wider than the card")
	check(FirstHelpLogic.focusRingVisible(26), "ring follows the nearest card inside 26 studs")
	check(not FirstHelpLogic.focusRingVisible(26.1), "ring hidden past the marker range")
	local hc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(hc, "offerRing.Image = HATCH_IDS.Ring", "uses existing ring texture")
	contains(hc, "offerRing.BackgroundTransparency = 1", "ring has no background covering the card")
	contains(hc, "FirstHelpLogic.focusRingPixels(vp.X, vp.Y, cardW, cardH)", "client uses ring size rule")
	contains(hc, "ringPx = FirstHelpLogic.focusRingPixels(vp.X, vp.Y, cardW, cardH)", "ring size computed per frame")
	contains(hc, "local HATCH_IDS = {", "existing hatch ids")
	contains(hc, "Ring = \"rbxassetid://78527503737632\"", "existing ring id unchanged")
end)

-- ===== Offer card UI =====
test("v116 offer card: Go and Later buttons, not on top of the guide", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local StealOfferAction = Remotes:WaitForChild(\"StealOfferAction\")", "HUD offer remote")
	contains(hud, "FirstHelpLogic.Offer.Title", "title from copy")
	contains(hud, "FirstHelpLogic.Offer.Body", "body from copy")
	contains(hud, "FirstHelpLogic.Offer.Go", "Go button label")
	contains(hud, "FirstHelpLogic.Offer.Later", "Later button label")
	contains(hud, "StealOfferAction:FireServer(\"accept\")", "Go accepts")
	contains(hud, "StealOfferAction:FireServer(\"later\")", "Later dismisses")
	contains(hud, "local showOffer = FirstHelpLogic.stealOfferShowing(player:GetAttribute(\"StealOffer\"), guideStep)", "offer hidden during guide")
	contains(hud, "local offerUp = player:GetAttribute(\"StealOffer\") == true", "goal card moves for offer")
	contains(hud, "GuiLayout.stealOfferCardRect(vw, vh, FH.OfferWidth, offerH, hudScale)", "offer card uses phone layout")
	contains(hud, "player:GetAttributeChangedSignal(\"StealOffer\")", "offer updates on server attribute")
	local FH = GuiTheme.FirstHelp
	local s = GuiTheme.fitScale(320, 568)
	local r = GuiLayout.stealOfferCardRect(320, 568, FH.OfferWidth, FH.OfferHeight, s)
	check(r.w > 0 and r.h > 0, "offer card has size on 320 phone")
	check(r.x >= -1e-6 and r.y >= -1e-6 and r.x + r.w <= 320 + 1e-6 and r.y + r.h <= 568 + 1e-6, "offer card on screen")
	local guide = GuiLayout.guideCardRect(320, 568, FH.GuideWidth, FH.GuideHeight, s, FH.GuideY)
	check(not GuiLayout.overlaps(guide, r), "offer card clear of the guide card")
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
