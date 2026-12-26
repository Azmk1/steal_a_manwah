--!strict
-- min2to12v118_tests.luau: 0.121.0 First 30 seconds stages 1 and 2.
-- Checks the goal card never hiding, the next gate and next rebirth goals, the altar arrow
-- only when rebirth is possible, the new copy strings, the goal card size and fit at 320
-- wide, and the five zone chapters firing once per session and never saving.
-- Run from devtools/:  lune run tests/min2to12v118_tests.luau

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
local GameLogic = modules.GameLogic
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

local oneUnit = { { cardId = "p1-01" } }
local function state(speed: number, rebirths: number, treadmillLevel: number?)
	return {
		units = oneUnit,
		speed = speed,
		rebirths = rebirths,
		treadmillLevel = treadmillLevel or 0,
	}
end

-- ===== Version and copy =====
test("v118 version and exact goal copy strings", function()
	eq(GameConfig.Version, "0.124.0", "version")
	eq(FirstHelpLogic.Texts.GoalGate, "Next gate: %s Speed · Zone %d", "gate template")
	eq(FirstHelpLogic.gateGoalTitle(5), "Next gate: 400 Speed · Zone 5", "gate copy")
	eq(FirstHelpLogic.gateGoalTitle(2), "Next gate: 100 Speed · Zone 2", "first gate copy")
	eq(FirstHelpLogic.Texts.GoalRebirthReady, "Rebirth ready!", "rebirth ready copy")
	eq(FirstHelpLogic.Texts.GoalRebirthReadyDetail, "Go to the Rebirth Altar.", "rebirth ready detail")
	eq(FirstHelpLogic.Texts.GoalRebirth, "Next rebirth: ×%s income", "next rebirth template")
	eq(string.format(FirstHelpLogic.Texts.GoalRebirth, "1.50"), "Next rebirth: ×1.50 income", "next rebirth copy")
	eq(FirstHelpLogic.Texts.GoalRebirthDetail, "Next Speed ring: %s coins", "ring cost template")
end)

test("v118 hard limits and earlier builds stay unchanged", function()
	local treadmill = GameConfig.Treadmill
	eq(treadmill.EarlyCosts[1], 70, "first Speed cost stays 70")
	near(treadmill.GainBase + treadmill.GainLinear + treadmill.GainQuad, 31, 1e-9, "first Speed gain stays +31")
	eq(GameConfig.ZoneSpeedRequirements[2], 100, "gate 2 stays 100")
	eq(GameConfig.ZoneSpeedRequirements[6], 500, "gate 6 stays 500")
	eq(GameConfig.RebirthSpeedRequired, 1000, "rebirth Speed stays 1,000")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "rebirth bonus stays 0.25")
	eq(GameConfig.StolenHatchCoinMultiplier, 2.5, "stolen card reward stays 2.5x")
	eq(GameConfig.GuardianWakeSeconds, 1.5, "stand wake stays 1.5 s")
	eq(GameConfig.GuardianSpeed, 12, "stand chase stays 12")
	eq(GameConfig.GuardianCardWakeSeconds, 0.5, "card wake stays 0.5 s")
	eq(GameConfig.GuardianCardSpeed, 19.5, "card chase stays 17.5")
	near(modules.HatchMath.PullSeconds, 2.0, 1e-9, "pull time stays 2.0 s")
	eq(modules.HatchMath.IncubateSeconds, 4, "stolen hatch stays 4.0 s")
	eq(GameConfig.FirstPackHatch.Seconds, 4, "free first hatch stays 4 s")
	eq(FirstHelpLogic.Offer.Title, "TRY A STEAL", "TRY A STEAL offer stays")
	eq(GuiTheme.FirstHelp.GuideTextSize, 16, "guide text size stays 16")
	eq(GuiTheme.FirstHelp.ToastTextSize, 15, "toast text size stays 15")
	local slow = readExtracted("StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")
	absent(slow, "MoveTo", "slow mode stays graphics-only")
	contains(readExtracted("ReplicatedStorage.GameConfig.luau"), "GameConfig.WalkSpeed = 16", "walk speed unchanged")
end)

-- ===== Goal card never hides =====
test("v118 goal card never hides while a goal exists", function()
	local cases = {
		{ name = "no unit", st = { units = {}, speed = 0, rebirths = 0 }, kind = "hatch" },
		{ name = "gate 2", st = state(0, 0), kind = "gate" },
		{ name = "gate 5", st = state(350, 0), kind = "gate" },
		{ name = "first rebirth", st = state(600, 0), kind = "rebirth" },
		{ name = "ready", st = state(1000, 0), kind = "rebirth_ready" },
		{ name = "after rebirth", st = state(0, 1), kind = "rebirth" },
		{ name = "after rebirth ready", st = state(1000, 3), kind = "rebirth_ready" },
	}
	for _, c in ipairs(cases) do
		local info = FirstHelpLogic.goalInfo(c.st)
		eq(info.visible, true, c.name .. " visible")
		eq(info.kind, c.kind, c.name .. " kind")
		check(type(info.title) == "string" and #info.title > 0, c.name .. " has a title")
		check(info.progress >= 0 and info.progress <= 1, c.name .. " progress in range")
	end
	eq(FirstHelpLogic.goalInfo(nil).visible, true, "missing state still shows the first hatch goal")
	eq(FirstHelpLogic.goalInfo(nil).kind, "hatch", "missing state asks for the first hatch")
end)

test("v118 pre-rebirth goal shows the next gate, then first rebirth", function()
	local g2 = FirstHelpLogic.goalInfo(state(0, 0))
	eq(g2.title, "Next gate: 100 Speed · Zone 2", "first gate title")
	eq(g2.detail, "0 / 100 Speed", "first gate detail")
	near(g2.progress, 0, 1e-9, "first gate progress at 0")
	local g5 = FirstHelpLogic.goalInfo(state(350, 0))
	eq(g5.title, "Next gate: 400 Speed · Zone 5", "zone 5 gate title")
	eq(g5.detail, "350 / 400 Speed", "zone 5 gate detail")
	near(g5.progress, 350 / 400, 1e-9, "zone 5 gate progress")
	local g6 = FirstHelpLogic.goalInfo(state(500, 0))
	eq(g6.kind, "rebirth", "after the last gate the goal is the first rebirth")
	eq(g6.title, "Next rebirth: ×1.25 income", "first rebirth multiplier")
	eq(g6.detail, "Next Speed ring: 70 coins", "first rebirth shows next ring cost")
	near(g6.progress, 0.5, 1e-9, "first rebirth progress at 500 / 1,000")
	local ready = FirstHelpLogic.goalInfo(state(1000, 0))
	eq(ready.title, "Rebirth ready!", "rebirth ready title")
	eq(ready.detail, "Go to the Rebirth Altar.", "rebirth ready detail")
	eq(ready.progress, 1, "rebirth ready progress")
end)

test("v118 after the first rebirth the goal shows the NEXT rebirth and never hides", function()
	local first = FirstHelpLogic.goalInfo(state(0, 1, 0))
	eq(first.kind, "rebirth", "post-rebirth goal kind")
	eq(first.title, "Next rebirth: ×1.50 income", "post-rebirth next multiplier")
	eq(first.detail, "Next Speed ring: 70 coins", "post-rebirth next ring cost")
	eq(first.visible, true, "post-rebirth goal visible")
	near(first.progress, 0, 1e-9, "post-rebirth progress at 0")
	local later = FirstHelpLogic.goalInfo(state(250, 1, 0))
	eq(later.title, "Next rebirth: ×1.50 income", "same next rebirth goal mid-run")
	near(later.progress, 0.25, 1e-9, "post-rebirth progress at 250")
	local second = FirstHelpLogic.goalInfo(state(0, 2, 3))
	eq(second.title, "Next rebirth: ×1.75 income", "second next multiplier")
	eq(second.detail, "Next Speed ring: 190 coins", "next ring cost follows the ring level")
	-- The ring cost helper matches GameLogic.treadmillCost for every level.
	for lvl = 0, GameConfig.Treadmill.MaxLevel do
		eq(FirstHelpLogic.nextRingCost(lvl), GameLogic.treadmillCost(lvl), "ring cost at level " .. lvl)
	end
	eq(FirstHelpLogic.nextRingCost(GameConfig.Treadmill.MaxLevel), nil, "no ring cost at max level")
	local maxed = FirstHelpLogic.goalInfo(state(0, 1, GameConfig.Treadmill.MaxLevel))
	eq(maxed.detail, "Max Speed ring", "max ring detail")
end)

test("v118 HUD goal card uses the new sizes and keeps showing the goal", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "lastGoal = FirstHelpLogic.goalInfo(", "HUD reads goal state from live logic")
	contains(hud, 'player:GetAttribute("CarryingCardId") or ""', "HUD passes player Z and carried card")
	contains(hud, "currentPlayerInBase()", "HUD passes base entry")
	contains(hud, "FH.GoalTitleSize", "goal title uses the shared 15 px size")
	contains(hud, "FH.GoalDetailSize", "goal detail uses the shared 15 px size")
	eq(GuiTheme.FirstHelp.GoalHeight, 72, "goal card height is 72 design px")
	eq(GuiTheme.FirstHelp.GoalTitleSize, 15, "goal title size is 15 design px")
	eq(GuiTheme.FirstHelp.GoalDetailSize, 15, "goal detail size is 15 design px")
	eq(GuiTheme.FirstHelp.GoalBarY, 56, "goal bar sits under the 15 px lines")
	contains(hud, "goalCard.Visible = showGoal", "goal card visibility comes from the goal rule")
	-- Only the overlapping guide, hatch prompt and TRY A STEAL offer yield the card.
	contains(
		hud,
		"local showGoal = lastGoal.visible == true and guideStep == 0 and not promptUp and not offerUp",
		"goal card only yields to overlapping HUD cards"
	)
end)

-- ===== 320 wide goal card =====
test("v118 goal card fits at 320 wide", function()
	local vw, vh = 320, 568
	local virtualW, virtualH, scale = GuiTheme.virtualSize(vw, vh)
	check(virtualW > 0 and virtualH > 0, "virtual canvas resolves")
	local r = GuiLayout.goalCardRect(vw, vh, 366, GuiTheme.FirstHelp.GoalHeight, scale)
	check(GuiLayout.contains({ x = 0, y = 0, w = vw, h = vh }, r, 1e-6), "goal card on screen at 320 wide")
	near(r.h, 72 * scale, 1e-6, "goal card keeps 72 design px high on a 320-wide phone")
	check(r.h >= 56, "goal card is tall enough on a 320-wide phone")
	check(r.w >= 280, "goal card uses the full phone width")
	local designW = 366 - 28
	local titleH = 22
	local detailH = 20
	for _, title in ipairs({
		"Next gate: 400 Speed · Zone 5",
		"Next rebirth: ×1.50 income",
		"Rebirth ready!",
		"Next gate: 100 Speed · Zone 2",
	}) do
		check(
			GuiTheme.textFits(title, designW, titleH, GuiTheme.FirstHelp.GoalTitleSize, 0.68),
			"title fits one line at 15 px: " .. title
		)
		check(
			GuiTheme.fitTextSize(title, designW, titleH, GuiTheme.FirstHelp.GoalTitleSize, 12, 0.68) >= 15,
			"title keeps 15 px: " .. title
		)
	end
	for _, detail in ipairs({
		"Next Speed ring: 70 coins",
		"Go to the Rebirth Altar.",
		"350 / 400 Speed",
		"Max Speed ring",
	}) do
		check(
			GuiTheme.textFits(detail, designW, detailH, GuiTheme.FirstHelp.GoalDetailSize, 0.52),
			"detail fits one line at 15 px: " .. detail
		)
		check(
			GuiTheme.fitTextSize(detail, designW, detailH, GuiTheme.FirstHelp.GoalDetailSize, 12, 0.52) >= 15,
			"detail keeps 15 px: " .. detail
		)
	end
	-- Real on-screen text after the phone UIScale stays above the 12 px minimum.
	check(GuiTheme.FirstHelp.GoalTitleSize * scale >= 12, "title stays at least 12 real px on a 320 phone")
	check(GuiTheme.FirstHelp.GoalDetailSize * scale >= 12, "detail stays at least 12 real px on a 320 phone")
end)

-- ===== Altar arrow =====
test("v118 altar arrow shows only when rebirth is possible", function()
	eq(FirstHelpLogic.altarArrowVisible({ speed = 0 }), false, "no arrow at 0 Speed")
	eq(FirstHelpLogic.altarArrowVisible({ speed = 999 }), false, "no arrow under 1,000 Speed")
	eq(FirstHelpLogic.altarArrowVisible({ speed = 1000 }), true, "arrow at 1,000 Speed")
	eq(FirstHelpLogic.altarArrowVisible({ speed = 1500 }), true, "arrow above 1,000 Speed")
	eq(FirstHelpLogic.altarArrowVisible(nil), false, "no arrow without state")
	local client = readExtracted("StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau")
	contains(client, '"AltarArrow"', "altar arrow instance")
	contains(client, "FirstHelpLogic.altarArrowVisible({ speed = speedValue.Value })", "arrow uses the pure rule")
	contains(client, '"RebirthAltar"', "altar target lookup")
	contains(client, '"CrystalOrb"', "altar target is the crystal orb")
	contains(client, "if not speedReady then", "arrow hidden when rebirth is not possible")
	contains(client, "player:WaitForChild(\"leaderstats\", 30)", "client watches leaderstats Speed")
end)

-- ===== Gate toast =====
test("v118 gate toast names the next gate", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "notify(player, FirstHelpLogic.gateGoalTitle(zone))", "gate toast uses the next-gate copy")
	absent(gs, '"Needs " .. GameLogic.speedRequiredForZone(zone)', "old Needs X Speed toast gone")
end)

-- ===== Zone chapters =====
test("v118 five zone chapters: copy, thresholds and one-time session helper", function()
	eq(#FirstHelpLogic.ZoneChapters, 5, "five chapters")
	local expectedSpeeds = { 100, 200, 300, 400, 500 }
	for i, chapter in ipairs(FirstHelpLogic.ZoneChapters) do
		eq(chapter.zone, i + 1, "chapter zone order")
		eq(chapter.speed, expectedSpeeds[i], "chapter threshold")
		eq(chapter.speed, GameConfig.ZoneSpeedRequirements[chapter.zone], "chapter uses the real gate threshold")
		eq(chapter.title, GameConfig.ZoneNames[chapter.zone], "chapter title is the zone name")
		eq(chapter.banner, "CHAPTER " .. tostring(chapter.zone), "chapter banner")
		check(type(chapter.line) == "string" and #chapter.line > 0 and #chapter.line <= 48, "short chapter line")
		check(string.sub(chapter.line, -1) == ".", "chapter line ends with a period")
		local lower = string.lower(chapter.line)
		check(string.find(lower, "loot", 1, true) == nil, "chapter copy never says loot")
		check(string.find(lower, "chest", 1, true) == nil, "chapter copy never says chest")
		eq(FirstHelpLogic.zoneChapterFor(chapter.zone), chapter, "chapter lookup")
	end
	eq(FirstHelpLogic.zoneChapterFor(1), nil, "no chapter for zone 1")
	eq(FirstHelpLogic.zoneChapterFor(99), nil, "no chapter for unknown zone")
	eq(FirstHelpLogic.ZoneChapter.Chime, "level_up", "chime uses an existing cue")
	eq(FirstHelpLogic.ZoneChapter.Seconds, 4.5, "chapter stays on screen 4.5 s")
end)

test("v118 each chapter fires once per session and never saves", function()
	-- Long run: Speed climbs from 0 to 1,000 in steps, then falls to 0 on rebirth and climbs again.
	local shown = {}
	local fired = {}
	local prev = 0
	local function climb(from: number, to: number)
		for speed = from, to, 25 do
			for _, zone in ipairs(FirstHelpLogic.crossedChapters(prev, speed, shown)) do
				shown[zone] = true
				table.insert(fired, zone)
			end
			prev = speed
		end
	end
	climb(0, 1000)
	eq(#fired, 5, "five chapter triggers on the first climb")
	eq(fired[1], 2, "first chapter is zone 2 at 100")
	eq(fired[5], 6, "last chapter is zone 6 at 500")
	-- After a rebirth the Speed drops to 0 and climbs again: nothing fires a second time.
	prev = 0
	local countBefore = #fired
	climb(0, 1000)
	eq(#fired, countBefore, "no chapter fires twice in one session")
	-- A single big jump still lists each crossed zone once, in order.
	local jump = FirstHelpLogic.crossedChapters(0, 500, {})
	eq(#jump, 5, "jump from 0 to 500 crosses all five")
	eq(jump[1], 2, "jump order first")
	eq(jump[5], 6, "jump order last")
	eq(#FirstHelpLogic.crossedChapters(0, 99, {}), 0, "no chapter under the first gate")
	eq(#FirstHelpLogic.crossedChapters(100, 100, {}), 0, "no chapter without a new threshold")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local zoneChaptersShown = {}", "chapter table is session-only")
	contains(gs, "local zoneChapterLast = {}", "chapter Speed memory is session-only")
	contains(gs, "FirstHelpLogic.crossedChapters(prevSpeed, nowSpeed, zoneChaptersShown[player])", "server uses the pure crossing helper")
	contains(gs, 'player:SetAttribute("ZoneChapter", zone)', "server tells the HUD which chapter to show")
	contains(gs, "audioCue(player, chime)", "chapter plays the chime cue")
	contains(gs, "zoneChaptersShown[player] = nil", "chapter session state cleared on leave")
	contains(gs, "zoneChapterLast[player] = nil", "chapter Speed memory cleared on leave")
	absent(gs, "data.chapter", "no chapter field in the save")
	absent(gs, "data.zoneChapter", "no chapter field in the save")
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	absent(save, "ZoneChapter", "save module never stores chapters")
	absent(save, "zoneChapter", "save module never stores chapters")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, '"ChapterCard"', "chapter card instance")
	contains(hud, '"ChapterBanner"', "chapter banner label")
	contains(hud, "FirstHelpLogic.zoneChapterFor(zone)", "chapter copy comes from shared logic")
	contains(hud, 'GetAttributeChangedSignal("ZoneChapter")', "HUD listens for the chapter attribute")
	contains(hud, "AudioController.playMusicMoment(track, seconds)", "chapter plays the zone music")
	contains(hud, "AudioLogic :: any).ZoneLoopTracks", "chapter uses the existing zone music tracks only")
	contains(hud, "local function showChapter", "chapter show function")
end)

test("v118 chapter card fits at 320 wide", function()
	local vw = 320
	local virtualW, _, scale = GuiTheme.virtualSize(vw, 568)
	check(GuiTheme.FirstHelp.ChapterWidth <= virtualW - 24, "chapter card keeps 12 px margins")
	local designW = GuiTheme.FirstHelp.ChapterWidth - 28
	for _, chapter in ipairs(FirstHelpLogic.ZoneChapters) do
		check(
			GuiTheme.textFits(chapter.banner, designW, 18, GuiTheme.FirstHelp.ChapterBannerSize, 0.68),
			"banner fits: " .. chapter.banner
		)
		check(
			GuiTheme.textFits(chapter.title, designW, 26, GuiTheme.FirstHelp.ChapterTitleSize, 0.68),
			"title fits: " .. chapter.title
		)
		-- The chapter line wraps, so it only needs to fit its 30 px box.
		check(
			GuiTheme.fitTextSize(chapter.line, designW, 30, GuiTheme.FirstHelp.ChapterLineSize, 12, 0.52) >= 12,
			"line stays readable: " .. chapter.line
		)
	end
	check(GuiTheme.FirstHelp.ChapterTitleSize * scale >= 12, "chapter title at least 12 real px on 320 wide")
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
