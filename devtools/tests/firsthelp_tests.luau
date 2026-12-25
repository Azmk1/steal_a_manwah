--!strict
-- firsthelp_tests.luau: tests for the 0.35.0 first-session help: guide steps, goal card, plain
-- empty-state text, phone layout fit, the Funnel module and its real code-path wiring.
-- Loads the exported copies from extracted/ so it checks what is in Place1.rbxl.
-- Run from devtools/:  lune run tests/firsthelp_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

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
	local ok, okSrc = pcall(fs.readFile, OUT_DIR .. name)
	if ok and okSrc then
		return okSrc
	end
	return ""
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
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
local function sharedRequire(name)
	return modules[name]
end

modules.GameLogic =
	loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.SaveLogic =
	loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({ game = serviceStub, require = sharedRequire }))
modules.FirstHelpLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.FirstHelpLogic.luau",
	sandbox({ game = serviceStub, require = sharedRequire })
)
modules.Funnel = loadModule(OUT_DIR .. "ReplicatedStorage.Funnel.luau", sandbox({}))
modules.GuiTheme = loadModule(
	OUT_DIR .. "ReplicatedStorage.GuiTheme.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
modules.GuiLayout = loadModule("layout/ReplicatedStorage.GuiLayout.luau", sandbox({}))

local FirstHelpLogic = modules.FirstHelpLogic
local Funnel = modules.Funnel
local SaveLogic = modules.SaveLogic
local GuiTheme = modules.GuiTheme
local GuiLayout = modules.GuiLayout

local passed, failed = 0, 0
local failures = {}

local function approx(a, b, eps)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= (eps or 1e-9) * scale
end

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	label = label or "value"
	if type(expected) == "number" then
		check(
			approx(actual, expected),
			string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual))
		)
	else
		check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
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

local function contains(haystack, needle, label)
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil,
		(label or "text") .. ": missing " .. tostring(needle)
	)
end

-- ===== Guide steps =====
test("guide: new save starts at step 1, guided save stays hidden", function()
	eq(FirstHelpLogic.initialStep(false), 1, "new player step")
	eq(FirstHelpLogic.initialStep(nil), 1, "nil guided step")
	eq(FirstHelpLogic.initialStep(true), 0, "guided player step")
	eq(FirstHelpLogic.GuideCount, 4, "four steps")
	eq(#FirstHelpLogic.Steps, 4, "four step rows")
end)

test("guide: steps advance only on the matching real action", function()
	local wrong = {
		{ 1, "pull" },
		{ 1, "carry" },
		{ 1, "place" },
		{ 2, "lane" },
		{ 2, "carry" },
		{ 3, "pull" },
		{ 3, "place" },
		{ 4, "lane" },
		{ 4, "carry" },
	}
	for _, row in ipairs(wrong) do
		local newStep, completed, skipped = FirstHelpLogic.advance(row[1], row[2])
		eq(newStep, row[1], "step " .. row[1] .. " ignores " .. row[2])
		eq(completed, false, "step " .. row[1] .. " not completed by " .. row[2])
		eq(skipped, false, "step " .. row[1] .. " not skipped by " .. row[2])
	end
	local step = 1
	local step1, done1, skip1 = FirstHelpLogic.advance(step, "lane")
	eq(step1, 2, "lane advances 1 -> 2")
	eq(done1, false, "step 1 not done")
	eq(skip1, false, "step 1 not skipped")
	local step2, done2 = FirstHelpLogic.advance(step1, "pull")
	eq(step2, 3, "pull advances 2 -> 3")
	eq(done2, false, "step 2 not done")
	local step3, done3 = FirstHelpLogic.advance(step2, "carry")
	eq(step3, 4, "carry advances 3 -> 4")
	eq(done3, false, "step 3 not done")
	local step4, done4, skip4 = FirstHelpLogic.advance(step3, "place")
	eq(step4, 0, "place completes the guide")
	eq(done4, true, "step 4 done")
	eq(skip4, false, "step 4 not skipped")
	-- Inactive steps never move.
	eq(FirstHelpLogic.advance(0, "lane"), 0, "step 0 stays hidden")
	eq(FirstHelpLogic.advance(5, "place"), 5, "step 5 stays inactive")
end)

test("guide: skip works from every active step", function()
	for step = 1, 4 do
		local newStep, completed, skipped = FirstHelpLogic.advance(step, "skip")
		eq(newStep, 0, "skip hides the guide at step " .. step)
		eq(completed, false, "skip is not a completion at step " .. step)
		eq(skipped, true, "skip flag at step " .. step)
	end
end)

test("guide: step texts are short and plain", function()
	for i, info in ipairs(FirstHelpLogic.Steps) do
		eq(FirstHelpLogic.actionForStep(i), info.action, "step " .. i .. " action")
		check(#info.text > 0 and #info.text <= 40, "step " .. i .. " text length")
		check(string.sub(info.text, -1) == ".", "step " .. i .. " ends with a period")
		local words = 0
		for _ in string.gmatch(info.text, "%S+") do
			words += 1
		end
		check(words <= 7, "step " .. i .. " has short words")
	end
end)

test("guide: zone lane and plot checks use the real map bounds", function()
	check(FirstHelpLogic.inZoneLane(-200, 300), "inside the lane corridor")
	check(FirstHelpLogic.inZoneLane(-200, 380), "at the safe zone edge")
	check(not FirstHelpLogic.inZoneLane(-200, 381), "inside the safe base")
	check(not FirstHelpLogic.inZoneLane(0, 300), "outside the lane corridor")
	check(not FirstHelpLogic.inZoneLane(0 / 0, 300), "NaN position")
	check(FirstHelpLogic.inOwnPlot(0, 0, 0, 0), "plot center")
	check(FirstHelpLogic.inOwnPlot(20, -20, 0, 0), "plot pad edge")
	check(not FirstHelpLogic.inOwnPlot(20.5, 0, 0, 0), "outside the pad")
	check(not FirstHelpLogic.inOwnPlot(nil, 0, 0, 0), "missing position")
end)

test("guide: shows once per save and saves Guided", function()
	eq(SaveLogic.defaults().guided, false, "new profile guided false")
	eq(SaveLogic.sanitize({}).guided, false, "empty save guided false")
	eq(SaveLogic.sanitize({ guided = false }).guided, false, "saved guided false kept")
	eq(SaveLogic.sanitize({ guided = true }).guided, true, "saved guided true kept")
	eq(SaveLogic.sanitize({ coins = 10, packsOpened = 1 }).guided, true, "legacy save counts as guided")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "data.guided = true", "GameServer sets Guided")
	contains(gs, 'saveData(player, { critical = true, reason = "guide" })', "GameServer saves Guided")
	contains(gs, 'player:SetAttribute("GuideStep", 1)', "GameServer starts the guide once")
	contains(gs, "data.guided ~= true", "GameServer checks Guided on join")
	contains(gs, "FirstHelpLogic.advance(step, action)", "GameServer advances only through FirstHelpLogic")
end)

test("guide: skip and show are wired through the guarded GuideAction remote", function()
	local netGuard = readExtracted("ReplicatedStorage.NetGuard.luau")
	contains(netGuard, 'GuideAction = { { Kind = "enum", Values = { "show", "skip" } } }', "NetGuard schema")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'NetGuard.check(player, "GuideAction", action)', "server validates GuideAction")
	contains(gs, 'advanceGuide(player, "skip")', "server handles skip")
	contains(gs, "startGuide(player, true)", "server handles show")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'WaitForChild("GuideAction")', "HUD uses GuideAction")
	contains(hud, '"ShowHelpAgain"', "SETTINGS has the Show help again button")
	contains(hud, 'GuideAction:FireServer("show")', "Show help again asks the server to replay")
	local client = readExtracted("StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau")
	contains(client, 'GetAttributeChangedSignal("GuideStep")', "guide listens to the server step")
	contains(client, 'GuideAction:FireServer("skip")', "skip button fires the server skip")
	contains(client, "GuideArrow", "thin arrow hint exists")
	contains(client, "GuiTheme.Fonts.Heading", "guide uses the existing heading font")
	contains(client, "GuiTheme.Fonts.Body", "guide uses the existing body font")
	check(string.find(client, "Font.fromName", 1, true) == nil, "guide adds no new font")
	check(string.find(client, "rbxassetid", 1, true) == nil, "guide adds no new asset")
end)

-- ===== Goal card =====
test("goal card: hatch goal, then Speed goal, then hides when both are done", function()
	local goal1 = FirstHelpLogic.goalInfo({ units = {}, speed = 0, rebirths = 0 })
	eq(goal1.visible, true, "goal 1 visible")
	eq(goal1.kind, "hatch", "goal 1 kind")
	eq(goal1.title, "Hatch your first unit", "goal 1 title")
	eq(goal1.progress, 0, "goal 1 progress")
	local goal2 = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 0, rebirths = 0 })
	eq(goal2.visible, true, "goal 2 visible")
	eq(goal2.kind, "speed", "goal 2 kind")
	eq(goal2.title, "Reach 1,000 Speed to rebirth", "goal 2 title")
	eq(goal2.progress, 0, "goal 2 progress at 0 Speed")
	local half = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 500, rebirths = 0 })
	eq(half.progress, 0.5, "goal 2 progress at half")
	eq(half.detail, "500 / 1,000 Speed", "goal 2 detail")
	local nearly = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 999, rebirths = 0 })
	check(nearly.visible, "still visible just under 1,000 Speed")
	check(nearly.progress > 0.99 and nearly.progress < 1, "progress just under 1")
	local doneSpeed = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 1000, rebirths = 0 })
	eq(doneSpeed.visible, false, "hides at 1,000 Speed")
	local doneRebirth = FirstHelpLogic.goalInfo({ units = { { cardId = "p1-01" } }, speed = 0, rebirths = 1 })
	eq(doneRebirth.visible, false, "hides after a rebirth")
	local onlyRebirth = FirstHelpLogic.goalInfo({ units = {}, speed = 0, rebirths = 1 })
	eq(onlyRebirth.kind, "hatch", "no unit still asks for the first hatch")
	eq(FirstHelpLogic.goalInfo(nil).kind, "hatch", "missing state asks for the first hatch")
end)

test("goal card: HUD builds the GoalCard and hides it from FirstHelpLogic.goalInfo", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, '"GoalCard"', "goal card instance")
	contains(hud, '"GoalTitle"', "goal title label")
	contains(hud, '"GoalDetail"', "goal detail label")
	contains(hud, '"GoalBar"', "goal progress bar")
	contains(hud, "FirstHelpLogic.goalInfo(state)", "HUD reads goal state from pure logic")
	contains(
		hud,
		"local showGoal = lastGoal.visible == true and guideStep == 0",
		"goal card shows when goals remain and the guide is done"
	)
	contains(hud, "goalCard.Visible = showGoal", "goal card hides when done")
	contains(hud, 'GetAttributeChangedSignal("GuideStep")', "goal card updates as soon as the guide ends")
	contains(hud, "goalBarFill.Size = UDim2.fromScale", "progress bar updates")
end)

-- ===== Empty states =====
test("empty states: plain one-sentence text for units, zero Speed and no helpers", function()
	local texts = FirstHelpLogic.Texts
	for _, key in ipairs({ "UnitsEmpty", "ZeroSpeed", "NoHelper" }) do
		local text = texts[key]
		check(type(text) == "string" and #text > 0, key .. " exists")
		check(#text <= 80, key .. " is short")
		check(string.sub(text, -1) == ".", key .. " ends with a period")
		local _, periods = string.gsub(text, "%.", "")
		eq(periods, 1, key .. " is one sentence")
	end
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "FirstHelpLogic.Texts.UnitsEmpty", "UNITS empty text wired")
	contains(hud, "FirstHelpLogic.Texts.ZeroSpeed", "zero Speed text wired")
	contains(hud, "FirstHelpLogic.Texts.NoHelper", "no helper text wired")
	check(
		string.find(hud, "Steal a buried card, place it in your plot, and wait 30 seconds", 1, true) == nil,
		"old units empty text is gone"
	)
end)

-- ===== Phone layout fit =====
test("layout: guide card and goal card fit 390x844 and clear HUD rows, ring, toast, PULL/TRAIN and jump", function()
	local FH = GuiTheme.FirstHelp
	local D = GuiTheme.Design
	check(type(FH) == "table", "GuiTheme.FirstHelp exists")
	local screen = { x = 0, y = 0, w = 390, h = 844 }
	local H = 844
	local guide = {
		x = (390 - FH.GuideWidth) / 2,
		y = FH.GuideY,
		w = FH.GuideWidth,
		h = FH.GuideHeight,
	}
	local goal = { x = D.Margin, y = FH.GoalY, w = 390 - D.Margin * 2, h = FH.GoalHeight }
	local safe = GuiLayout.safeBounds(390, H, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local jump = GuiLayout.jumpZone(390, H)
	local pull = { x = 390 - 14 - 88, y = H - 176 - 88, w = 88, h = 88 }
	local train = { x = 390 - 110 - 88, y = H - 176 - 88, w = 88, h = 88 }
	local ring = GuiLayout.ringRect(390, H)
	local toast = GuiLayout.toastAbovePull(390, H, math.min(D.ToastWidth, 390 - D.Margin * 2), 42, 1)
	local utilityBottom = D.UtilityY
		+ math.max(D.UtilityHeight, math.ceil(GuiLayout.touchTargetSize(D.UtilityHeight, 1)))
	for name, rect in pairs({ guide = guide, goal = goal }) do
		check(GuiLayout.contains(screen, rect, 1e-6), name .. " on screen")
		check(GuiLayout.contains(safe, rect, 1e-6), name .. " in safe area")
		check(rect.y >= utilityBottom + 2 - 1e-6, name .. " clears the HUD utility row")
		check(not GuiLayout.overlaps(rect, jump), name .. " clears the jump button")
		check(not GuiLayout.overlaps(rect, pull), name .. " clears PULL")
		check(not GuiLayout.overlaps(rect, train), name .. " clears TRAIN")
		check(not GuiLayout.overlaps(rect, ring), name .. " clears the hatch ring")
		check(not GuiLayout.overlaps(rect, toast), name .. " clears the toast")
	end
	-- The HUD hides the goal card while the guide is active, so the two cards share the free band.
	eq(FH.GoalY, FH.GuideY, "goal card uses the guide band once the guide ends")
	local skipSize = math.max(44, GuiLayout.touchTargetSize(44, 1))
	check(skipSize >= GuiLayout.MIN_TOUCH, "skip target is at least 44 px")
	eq(FH.GuideHeight, 90, "guide card height")
end)

-- ===== Funnel =====
local function eventCount(entries, event, step)
	local count = 0
	for _, entry in ipairs(entries) do
		if entry.event == event then
			if step == nil or (type(entry.data) == "table" and entry.data.step == step) then
				count += 1
			end
		end
	end
	return count
end

test("funnel: every event fires exactly once per player per session", function()
	Funnel.clearPlayer({ UserId = 1, Name = "P1" })
	local p1 = { UserId = 1, Name = "P1" }
	local p2 = { UserId = 2, Name = "P2" }
	local events = Funnel.Events
	eq(#events, 8, "eight funnel events")
	for round = 1, 2 do
		for _, name in ipairs(events) do
			if name == "guide_step" then
				for step = 1, 4 do
					Funnel.log(p1, name, { step = step })
				end
			else
				Funnel.log(p1, name, { round = round })
			end
		end
	end
	local entries = Funnel.getEvents(p1)
	for _, name in ipairs(events) do
		if name == "guide_step" then
			eq(eventCount(entries, name), 4, "guide_step once per step")
			for step = 1, 4 do
				eq(eventCount(entries, name, step), 1, "guide_step " .. step .. " once")
			end
		else
			eq(eventCount(entries, name), 1, name .. " recorded exactly once")
		end
	end
	check(Funnel.hasLogged(p1, "join"), "hasLogged join")
	check(Funnel.hasLogged(p1, "guide_step", 3), "hasLogged guide_step 3")
	check(Funnel.hasLogged(p1, "first_rebirth", 1), "hasLogged ignores the step for non-step events")
	check(not Funnel.hasLogged(p2, "join"), "other player has no events yet")
	eq(#Funnel.getEvents(p2), 0, "other player has its own table")
	Funnel.log(p2, "join", {})
	eq(eventCount(Funnel.getEvents(p2), "join"), 1, "p2 join recorded")
	eq(eventCount(entries, "join"), 1, "p1 table unaffected by p2")
	-- Invalid input is ignored and never throws.
	eq(Funnel.log(nil, "join", {}), false, "nil player ignored")
	eq(Funnel.log(p1, "not_an_event", {}), false, "unknown event ignored")
	eq(Funnel.log(p2, "not_an_event", {}), false, "unknown event ignored for p2")
	Funnel.clearPlayer(p1)
	Funnel.clearPlayer(p2)
end)

test("funnel: session_end carries a session time and bad data is dropped", function()
	Funnel.clearPlayer({ UserId = 3, Name = "P3" })
	local p = { UserId = 3, Name = "P3" }
	Funnel.log(p, "join", {})
	check(Funnel.log(p, "session_end", {}), "session_end recorded")
	local entries = Funnel.getEvents(p)
	eq(#entries, 2, "join and session_end")
	local last = entries[#entries]
	check(last.event == "session_end", "last entry is session_end")
	check(type(last.data.sessionTime) == "number" and last.data.sessionTime >= 0, "sessionTime is a number >= 0")
	eq(Funnel.log(p, "session_end", {}), false, "session_end does not repeat")
	Funnel.clearPlayer(p)
	local q = { UserId = 4, Name = "P4" }
	Funnel.log(q, "first_pull", { bad = 0 / 0, inf = math.huge, tableValue = { 1 }, packId = "p1", ok = true })
	local entry = Funnel.getEvents(q)[1]
	eq(entry.data.bad, nil, "NaN dropped")
	eq(entry.data.inf, nil, "infinity dropped")
	eq(entry.data.tableValue, nil, "nested table dropped")
	eq(entry.data.packId, "p1", "string kept")
	eq(entry.data.ok, true, "boolean kept")
	Funnel.clearPlayer(q)
end)

test("funnel: the per-player table is capped", function()
	local oldCap = Funnel.MaxEntries
	local p = { UserId = 5, Name = "P5" }
	Funnel.MaxEntries = 3
	Funnel.clearPlayer(p)
	Funnel.log(p, "join", {})
	for step = 1, 4 do
		Funnel.log(p, "guide_step", { step = step })
	end
	local entries = Funnel.getEvents(p)
	eq(#entries, 3, "table capped at MaxEntries")
	eq(entries[1].event, "guide_step", "oldest kept is guide_step 2")
	eq(entries[1].data.step, 2, "first kept step")
	eq(entries[3].data.step, 4, "last kept step")
	Funnel.MaxEntries = oldCap
	Funnel.clearPlayer(p)
end)

test("funnel: events fire from the real code paths and no web calls exist", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	for _, needle in ipairs({
		'Funnel.log(player, "join"',
		'Funnel.log(player, "first_rebirth"',
		'Funnel.log(player, "session_end"',
		'Funnel.log(player, "guide_step"',
		'Funnel.log(player, "guide_done"',
		"Funnel.clearPlayer(player)",
	}) do
		contains(gs, needle, "GameServer funnel wiring")
	end
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	for _, needle in ipairs({
		'Funnel.log(player, "first_pull"',
		'Funnel.log(player, "first_unit_placed"',
		'Funnel.log(player, "first_hatch"',
		'advanceGuide(player, "pull")',
		'advanceGuide(player, "carry")',
		'advanceGuide(player, "place")',
	}) do
		contains(hs, needle, "HatchServer funnel/guide wiring")
	end
	local funnel = readExtracted("ReplicatedStorage.Funnel.luau")
	for _, banned in ipairs({ "HttpService", "https://", "http://", "requestAsync", "GetAsync", "PostAsync" }) do
		check(string.find(funnel, banned, 1, true) == nil, "Funnel has no web call: " .. banned)
	end
	contains(funnel, "function Funnel.log(player: any, event: string, data: FunnelData?): boolean", "one log function")
end)

test("funnel: exportLines gives JSON Lines with event and player id", function()
	local p = { UserId = 77, Name = "LineTest" }
	Funnel.clearPlayer(p)
	Funnel.log(p, "join", {})
	Funnel.log(p, "first_pull", { packId = "p1" })
	local lines = Funnel.exportLines()
	check(#lines >= 2, "at least two exported lines")
	local foundJoin, foundPull = false, false
	for _, line in ipairs(lines) do
		check(string.sub(line, 1, 6) == '{"at":', "line starts like a JSON object: " .. string.sub(line, 1, 24))
		if string.find(line, '"event":"join"', 1, true) and string.find(line, '"userId":77', 1, true) then
			foundJoin = true
		end
		if string.find(line, '"event":"first_pull"', 1, true) and string.find(line, '"packId":"p1"', 1, true) then
			foundPull = true
		end
	end
	check(foundJoin, "join line exported")
	check(foundPull, "first_pull line exported")
	Funnel.clearPlayer(p)
end)

-- ===== Place wiring =====
test("place: new modules, remote, client script and version 0.42.0 are in Place1.rbxl", function()
	local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local rs = place:FindFirstChild("ReplicatedStorage")
	check(rs ~= nil, "ReplicatedStorage exists")
	local logic = rs:FindFirstChild("FirstHelpLogic")
	check(logic ~= nil and logic.ClassName == "ModuleScript", "FirstHelpLogic ModuleScript")
	contains(logic.Source, "FirstHelpLogic.goalInfo", "placed FirstHelpLogic has goalInfo")
	local funnel = rs:FindFirstChild("Funnel")
	check(funnel ~= nil and funnel.ClassName == "ModuleScript", "Funnel ModuleScript")
	local remotes = rs:FindFirstChild("Remotes")
	local guideAction = remotes and remotes:FindFirstChild("GuideAction")
	check(guideAction ~= nil and guideAction.ClassName == "RemoteEvent", "GuideAction RemoteEvent")
	local sp = place:FindFirstChild("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
	local client = sp:FindFirstChild("FirstHelpClient")
	check(client ~= nil and client.ClassName == "LocalScript", "FirstHelpClient LocalScript")
	local hud = place:FindFirstChild("StarterGui"):FindFirstChild("Hud"):FindFirstChild("HudClient")
	contains(hud.Source, "GoalCard", "placed HudClient has GoalCard")
	contains(rs:FindFirstChild("GameConfig").Source, 'GameConfig.Version = "0.105.0"', "place GameConfig version")
	contains(rs:FindFirstChild("SaveLogic").Source, '"guided"', "place SaveLogic has Guided")
	contains(rs:FindFirstChild("NetGuard").Source, "GuideAction", "place NetGuard has GuideAction")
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
